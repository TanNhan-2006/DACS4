package com.clinicbook;

import com.google.gson.JsonParseException;
import java.io.*;
import java.net.*;
import java.sql.SQLException;
import java.util.Set;
import java.util.concurrent.*;

final class TcpServer implements AutoCloseable {
    private static final Set<String> PUBLIC_ACTIONS = Set.of(
        "PUBLIC_PORTAL", "PUBLIC_SLOTS", "QUEUE_DISPLAY", "AI_CHAT", "AI_CHAT_STATUS", "AUTH_REQUEST_RESET"
    );
    private final ClinicService service;
    private final ServerSocket listener;
    private final Set<Peer> peers = ConcurrentHashMap.newKeySet();
    private final Semaphore capacity = new Semaphore(128);
    private final ExecutorService readers = Executors.newFixedThreadPool(96);
    private final ExecutorService writers = Executors.newFixedThreadPool(96);

    TcpServer(ClinicService service, String host, int port) throws IOException {
        this.service = service;
        this.listener = new ServerSocket();
        listener.bind(new InetSocketAddress(host, port), 128);
    }

    void start() {
        new Thread(this::listen, "clinic-tcp-listener").start();
    }

    private void listen() {
        while (!listener.isClosed()) {
            try {
                Socket socket = listener.accept();
                if (!capacity.tryAcquire()) {
                    socket.close();
                    continue;
                }
                var peer = new Peer(socket);
                peers.add(peer);
                writers.execute(peer::write);
                readers.execute(peer::read);
            } catch (IOException e) {
                if (!listener.isClosed()) System.err.println("TCP accept failed: " + e.getMessage());
            }
        }
    }

    private void publish(ClinicService.Result result) {
        if (result.event() == null) return;
        var event = new Wire.Event("NOTIFICATION", result.event());
        for (Peer peer : peers) {
            var user = peer.user;
            if (user != null && result.roles().contains(user.role())) peer.enqueue(event);
        }
    }

    private final class Peer {
        final Socket socket;
        final BlockingQueue<Object> outbox = new ArrayBlockingQueue<>(64);
        volatile ClinicService.User user;

        Peer(Socket socket) { this.socket = socket; }

        void read() {
            try (var input = new BufferedInputStream(socket.getInputStream())) {
                String line;
                while (!socket.isClosed()) {
                    socket.setSoTimeout(user == null ? 25_000 : 1_850_000);
                    line = Wire.read(input);
                    if (line == null) break;
                    handle(line);
                }
            } catch (IOException ignored) {
                // The connection owns the authenticated session.
            } finally {
                close();
                peers.remove(this);
                capacity.release();
            }
        }

        void write() {
            try (var output = new BufferedOutputStream(socket.getOutputStream())) {
                while (!socket.isClosed()) {
                    Object message = outbox.poll(1, TimeUnit.SECONDS);
                    if (message != null) Wire.send(output, message);
                }
            } catch (IOException ignored) {
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
            } finally { close(); }
        }

        void handle(String line) {
            String id = null;
            try {
                var request = Wire.JSON.fromJson(line, Wire.Request.class);
                if (request == null || request.requestId() == null || !request.requestId().matches("[A-Za-z0-9_-]{1,80}")
                    || request.action() == null || !request.action().matches("[A-Z_]{1,50}")) {
                    throw Input.invalid("requestId/action");
                }
                id = request.requestId();
                Input input = new Input(request.data());
                if (PUBLIC_ACTIONS.contains(request.action()) && user == null) {
                    var pubRes = service.publicExecute(request.action(), input);
                    enqueue(Wire.ok(id, pubRes.data()));
                    publish(pubRes);
                    return;
                }
                switch (request.action()) {
                    case "PING" -> enqueue(Wire.ok(id, null));
                    case "AUTH_LOGIN" -> {
                        if (user != null) throw ClinicService.state("Hãy đăng xuất trước khi đổi tài khoản.");
                        user = service.login(input);
                        enqueue(Wire.ok(id, user));
                    }
                    case "AUTH_REGISTER" -> {
                        if (user != null) throw ClinicService.state("Hãy đăng xuất trước khi tạo tài khoản.");
                        var registration = service.register(input, id);
                        enqueue(Wire.ok(id, registration.data()));
                        publish(registration);
                    }
                    case "AUTH_LOGOUT" -> {
                        user = null;
                        enqueue(Wire.ok(id, null));
                    }
                    default -> {
                        var result = service.execute(user, request.action(), input, id);
                        enqueue(Wire.ok(id, result.data()));
                        publish(result);
                        if ((request.action().equals("USER_SAVE") || request.action().equals("USER_RESET_PASSWORD")
                             || request.action().equals("PASSWORD_RESET_RESOLVE"))
                            && result.data() instanceof java.util.Map<?, ?> map) {
                            Object target = map.get("userId") != null ? map.get("userId") : map.get("id");
                            if (target instanceof Number account) revoke(account.longValue());
                        }
                    }
                }
            } catch (Fault ex) {
                if (ex.code.equals("UNAUTHENTICATED")) user = null;
                enqueue(Wire.error(id, ex.code, ex.getMessage()));
            } catch (JsonParseException | IllegalStateException ex) {
                enqueue(Wire.error(id, "BAD_JSON", "Thông điệp JSON không hợp lệ."));
            } catch (SQLException ex) {
                int error = ex.getErrorCode();
                String code = switch (error) {
                    case 1062, 1451, 1452, 3819, 4025 -> "DATA_CONFLICT";
                    case 1205, 1213 -> "RETRY";
                    default -> "DATABASE_ERROR";
                };
                if (code.equals("DATABASE_ERROR")) {
                    System.err.println("JDBC error [" + ex.getSQLState() + "/" + error + "]: " + ex.getMessage());
                }
                enqueue(Wire.error(id, code, switch (code) {
                    case "DATA_CONFLICT" -> "Dữ liệu bị trùng hoặc vi phạm liên kết.";
                    case "RETRY" -> "Dữ liệu đang được cập nhật. Vui lòng tải lại và thử lại.";
                    default -> "Máy chủ không thể xử lý yêu cầu dữ liệu.";
                }));
            } catch (RuntimeException ex) {
                System.err.println("Server handler error: " + ex.getClass().getSimpleName() + ": " + ex.getMessage());
                enqueue(Wire.error(id, "SERVER_ERROR", "Máy chủ gặp lỗi."));
            }
        }

        void enqueue(Object object) {
            if (!outbox.offer(object)) close();
        }

        void close() {
            user = null;
            try { socket.close(); } catch (IOException ignored) {}
        }
    }

    private void revoke(long account) {
        for (Peer peer : peers) {
            var user = peer.user;
            if (user != null && user.userId() == account) {
                peer.user = null;
                peer.enqueue(new Wire.Event("NOTIFICATION", "AUTH_REVOKED"));
            }
        }
    }

    @Override public void close() {
        try { listener.close(); } catch (IOException ignored) {}
        peers.forEach(Peer::close);
        readers.shutdownNow();
        writers.shutdownNow();
    }
}
