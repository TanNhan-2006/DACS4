package com.clinicbook;

import com.google.gson.JsonObject;
import com.google.gson.JsonParseException;
import java.io.*;
import java.net.*;
import java.sql.SQLException;
import java.time.Instant;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicLong;

final class TcpServer implements AutoCloseable {
    private static final DateTimeFormatter TIME_FMT = DateTimeFormatter.ofPattern("HH:mm:ss").withZone(Input.ZONE);
    private static final Set<String> PUBLIC_ACTIONS = Set.of(
        "PUBLIC_PORTAL", "PUBLIC_SLOTS", "QUEUE_DISPLAY", "AI_CHAT", "AI_CHAT_STATUS", "AUTH_REQUEST_RESET"
    );
    private final ClinicService service;
    private final Database db;
    private final ServerMonitor monitor;
    private final ServerSocket listener;
    private final Set<Peer> peers = ConcurrentHashMap.newKeySet();
    private final AtomicLong peerIdGen = new AtomicLong();
    private final Semaphore capacity = new Semaphore(128);
    private final ExecutorService readers = Executors.newFixedThreadPool(96);
    private final ExecutorService writers = Executors.newFixedThreadPool(96);

    TcpServer(ClinicService service, Database db, ServerMonitor monitor, String host, int port) throws IOException {
        this.service = service;
        this.db = db;
        this.monitor = monitor;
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
                var peer = new Peer(peerIdGen.incrementAndGet(), socket);
                peers.add(peer);
                if (monitor != null) monitor.noteConnectionCount(peers.size());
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

    List<Map<String, Object>> peerSnapshots(long selfPeerId) {
        List<Map<String, Object>> out = new ArrayList<>();
        for (Peer p : peers) {
            if (p.socket.isClosed()) continue;
            var u = p.user;
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("peerId", p.peerId);
            m.put("clientIp", p.effectiveIp());
            m.put("remotePort", p.socket.getPort());
            m.put("username", u == null ? "guest" : u.username());
            m.put("displayName", u == null ? "Chưa đăng nhập" : u.displayName());
            m.put("role", u == null ? "GUEST" : u.role());
            m.put("connectedAt", p.connectedAt);
            m.put("lastSeenAt", p.lastSeenAt);
            m.put("lastAction", p.lastAction);
            m.put("requestCount", p.requestCount.get());
            m.put("isSelf", p.peerId == selfPeerId);
            out.add(m);
        }
        out.sort(Comparator.comparingLong(a -> ((Number) a.get("peerId")).longValue()));
        return out;
    }

    boolean kickPeer(long targetPeerId, Peer requester, String reason) {
        for (Peer p : peers) {
            if (p.peerId == targetPeerId) {
                if (requester != null && p == requester) {
                    throw ClinicService.state("Không thể tự ngắt phiên đang thao tác của chính bạn.");
                }
                String uname = p.user == null ? "guest" : p.user.username();
                String role = p.user == null ? "GUEST" : p.user.role();
                String ip = p.effectiveIp();
                p.user = null;
                p.enqueue(new Wire.Event("NOTIFICATION", "AUTH_REVOKED"));
                p.close();
                if (monitor != null) {
                    monitor.record(targetPeerId, ip, uname, role, "SERVER_KICK", true, "OK", 0,
                        reason != null ? reason : "Đã ngắt phiên kết nối");
                }
                return true;
            }
        }
        return false;
    }

    private final class Peer {
        final long peerId;
        final Socket socket;
        final String socketIp;
        final String connectedAt;
        final BlockingQueue<Object> outbox = new ArrayBlockingQueue<>(64);
        final AtomicLong requestCount = new AtomicLong();
        volatile ClinicService.User user;
        volatile String forwardedIp;
        volatile String lastAction = "CONNECTED";
        volatile String lastSeenAt;

        Peer(long peerId, Socket socket) {
            this.peerId = peerId;
            this.socket = socket;
            this.socketIp = socket.getInetAddress() == null ? "127.0.0.1" : socket.getInetAddress().getHostAddress();
            this.connectedAt = TIME_FMT.format(Instant.now());
            this.lastSeenAt = this.connectedAt;
        }

        String effectiveIp() {
            if (forwardedIp != null && !forwardedIp.isBlank() && !isLoopback(forwardedIp)) return forwardedIp;
            if (!isLoopback(socketIp)) return socketIp;
            return forwardedIp != null && !forwardedIp.isBlank() ? forwardedIp : socketIp;
        }

        private static boolean isLoopback(String ip) {
            return "127.0.0.1".equals(ip) || "0:0:0:0:0:0:0:1".equals(ip) || "::1".equals(ip);
        }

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
            String action = "UNKNOWN";
            long startNs = System.nanoTime();
            boolean ok = false;
            String resCode = "ERROR";
            String detail = "";
            try {
                var request = Wire.JSON.fromJson(line, Wire.Request.class);
                if (request == null || request.requestId() == null || !request.requestId().matches("[A-Za-z0-9_-]{1,80}")
                    || request.action() == null || !request.action().matches("[A-Z_]{1,50}")) {
                    throw Input.invalid("requestId/action");
                }
                id = request.requestId();
                action = request.action();
                JsonObject rawData = request.data();
                if (rawData != null && rawData.has("_clientIp") && rawData.get("_clientIp").isJsonPrimitive()) {
                    String ip = rawData.get("_clientIp").getAsString().strip();
                    if (!ip.isEmpty() && ip.length() <= 64) this.forwardedIp = ip;
                    rawData.remove("_clientIp");
                }
                this.lastSeenAt = TIME_FMT.format(Instant.now());
                if (!"PING".equals(action) && !"AUTH_ME".equals(action) && !"SERVER_MONITOR".equals(action)) {
                    this.lastAction = action;
                    this.requestCount.incrementAndGet();
                }

                // Maintenance pause gate: keep ADMIN & Auth & Server controls always reachable!
                if (monitor != null && monitor.isPaused()
                    && !Set.of("PING", "AUTH_LOGIN", "AUTH_LOGOUT", "AUTH_ME",
                        "SERVER_MONITOR", "SERVER_KICK", "SERVER_TOGGLE_PAUSE", "SERVER_CLEAR_LOGS").contains(action)
                    && (user == null || !ClinicService.ADMIN.equals(user.role()))) {
                    throw new Fault("SERVER_PAUSED", "Máy chủ ClinicBook đang tạm dừng bảo trì theo lệnh Quản trị viên. Vui lòng thử lại sau.");
                }

                Input input = new Input(rawData);
                if (PUBLIC_ACTIONS.contains(action) && user == null) {
                    var pubRes = service.publicExecute(action, input);
                    enqueue(Wire.ok(id, pubRes.data()));
                    publish(pubRes);
                    ok = true; resCode = "OK";
                    return;
                }
                switch (action) {
                    case "PING" -> { enqueue(Wire.ok(id, null)); ok = true; resCode = "OK"; }
                    case "AUTH_LOGIN" -> {
                        if (user != null) throw ClinicService.state("Hãy đăng xuất trước khi đổi tài khoản.");
                        var candidate = service.login(input);
                        if (monitor != null && monitor.isPaused() && !ClinicService.ADMIN.equals(candidate.role())) {
                            throw new Fault("SERVER_PAUSED", "Hệ thống đang tạm dừng bảo trì theo lệnh Quản trị viên. Vui lòng quay lại sau.");
                        }
                        user = candidate;
                        detail = "Đăng nhập: " + user.username() + " (" + user.role() + ")";
                        enqueue(Wire.ok(id, user));
                        ok = true; resCode = "OK";
                    }
                    case "AUTH_REGISTER" -> {
                        if (user != null) throw ClinicService.state("Hãy đăng xuất trước khi tạo tài khoản.");
                        var registration = service.register(input, id);
                        enqueue(Wire.ok(id, registration.data()));
                        publish(registration);
                        ok = true; resCode = "OK";
                    }
                    case "AUTH_LOGOUT" -> {
                        detail = user == null ? "Đăng xuất" : ("Đăng xuất: " + user.username());
                        user = null;
                        enqueue(Wire.ok(id, null));
                        ok = true; resCode = "OK";
                    }
                    case "SERVER_MONITOR" -> {
                        if (user == null) throw new Fault("UNAUTHENTICATED", "Vui lòng đăng nhập.");
                        ClinicService.require(user, ClinicService.ADMIN);
                        boolean pingDb = input.flag("pingDb");
                        enqueue(Wire.ok(id, monitor.snapshot(TcpServer.this, db, this.peerId, pingDb)));
                        ok = true; resCode = "OK";
                    }
                    case "SERVER_KICK" -> {
                        if (user == null) throw new Fault("UNAUTHENTICATED", "Vui lòng đăng nhập.");
                        ClinicService.require(user, ClinicService.ADMIN);
                        long targetId = input.id("peerId");
                        boolean kicked = kickPeer(targetId, this, "Admin ngắt phiên từ Web Giám sát");
                        if (!kicked) throw new Fault("NOT_FOUND", "Không tìm thấy phiên kết nối #" + targetId + ".");
                        detail = "Ngắt phiên #" + targetId;
                        enqueue(Wire.ok(id, Map.of("kicked", true, "peerId", targetId)));
                        ok = true; resCode = "OK";
                    }
                    case "SERVER_TOGGLE_PAUSE" -> {
                        if (user == null) throw new Fault("UNAUTHENTICATED", "Vui lòng đăng nhập.");
                        ClinicService.require(user, ClinicService.ADMIN);
                        boolean nowPaused = monitor.togglePaused();
                        detail = nowPaused ? "Tạm dừng máy chủ" : "Mở lại máy chủ";
                        enqueue(Wire.ok(id, Map.of("paused", nowPaused)));
                        ok = true; resCode = "OK";
                    }
                    case "SERVER_CLEAR_LOGS" -> {
                        if (user == null) throw new Fault("UNAUTHENTICATED", "Vui lòng đăng nhập.");
                        ClinicService.require(user, ClinicService.ADMIN);
                        monitor.clearLogs();
                        enqueue(Wire.ok(id, Map.of("cleared", true)));
                        ok = true; resCode = "OK";
                    }
                    default -> {
                        var result = service.execute(user, action, input, id);
                        enqueue(Wire.ok(id, result.data()));
                        publish(result);
                        if ((action.equals("USER_SAVE") || action.equals("USER_RESET_PASSWORD")
                             || action.equals("PASSWORD_RESET_RESOLVE"))
                            && result.data() instanceof java.util.Map<?, ?> map) {
                            Object target = map.get("userId") != null ? map.get("userId") : map.get("id");
                            if (target instanceof Number account) revoke(account.longValue());
                        }
                        ok = true; resCode = "OK";
                    }
                }
            } catch (Fault ex) {
                resCode = ex.code; detail = ex.getMessage();
                if (ex.code.equals("UNAUTHENTICATED")) user = null;
                enqueue(Wire.error(id, ex.code, ex.getMessage()));
            } catch (JsonParseException | IllegalStateException ex) {
                resCode = "BAD_JSON"; detail = "Thông điệp JSON không hợp lệ.";
                enqueue(Wire.error(id, "BAD_JSON", detail));
            } catch (SQLException ex) {
                int error = ex.getErrorCode();
                String code = switch (error) {
                    case 1062, 1451, 1452, 3819, 4025 -> "DATA_CONFLICT";
                    case 1205, 1213 -> "RETRY";
                    default -> "DATABASE_ERROR";
                };
                resCode = code; detail = ex.getMessage();
                if (code.equals("DATABASE_ERROR")) {
                    System.err.println("JDBC error [" + ex.getSQLState() + "/" + error + "]: " + ex.getMessage());
                }
                enqueue(Wire.error(id, code, switch (code) {
                    case "DATA_CONFLICT" -> "Dữ liệu bị trùng hoặc vi phạm liên kết.";
                    case "RETRY" -> "Dữ liệu đang được cập nhật. Vui lòng tải lại và thử lại.";
                    default -> "Máy chủ không thể xử lý yêu cầu dữ liệu.";
                }));
            } catch (RuntimeException ex) {
                resCode = "SERVER_ERROR"; detail = ex.getMessage();
                System.err.println("Server handler error: " + ex.getClass().getSimpleName() + ": " + ex.getMessage());
                enqueue(Wire.error(id, "SERVER_ERROR", "Máy chủ gặp lỗi."));
            } finally {
                if (monitor != null) {
                    long durMs = (System.nanoTime() - startNs) / 1_000_000L;
                    var u = this.user;
                    monitor.record(this.peerId, effectiveIp(),
                        u == null ? "guest" : u.username(),
                        u == null ? "GUEST" : u.role(),
                        action, ok, resCode, durMs, detail);
                }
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
