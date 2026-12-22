package com.clinicbook;

import com.google.gson.*;
import java.io.*;
import java.net.*;
import java.util.UUID;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicLong;

final class TcpLink implements AutoCloseable {
    private final Socket socket = new Socket();
    private final InputStream input;
    private final OutputStream output;
    private final ConcurrentMap<String, CompletableFuture<JsonObject>> pending = new ConcurrentHashMap<>();
    private final AtomicLong revision = new AtomicLong();
    private volatile boolean revoked;

    TcpLink(String host, int port) throws IOException {
        try {
            socket.connect(new InetSocketAddress(host, port), 3000);
            input = new BufferedInputStream(socket.getInputStream());
            output = new BufferedOutputStream(socket.getOutputStream());
            var reader = new Thread(this::listen, "clinic-gateway-reader");
            reader.setDaemon(true);
            reader.start();
        } catch (IOException ex) {
            close();
            throw ex;
        }
    }

    JsonObject request(String action, JsonObject data) throws IOException {
        String id = UUID.randomUUID().toString();
        var response = new CompletableFuture<JsonObject>();
        pending.put(id, response);
        try {
            synchronized (output) { Wire.send(output, new Wire.Request(id, action, data)); }
            boolean aiRequest = "INTAKE_SUMMARIZE".equals(action) || "GEMINI_DEMO_RUN".equals(action) || "AI_CHAT".equals(action);
            return response.get(aiRequest ? 45 : 15, TimeUnit.SECONDS);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new IOException(ex);
        } catch (ExecutionException | TimeoutException ex) {
            close();
            throw new IOException(ex);
        } finally { pending.remove(id); }
    }

    private void listen() {
        try {
            String frame;
            while ((frame = Wire.read(input)) != null) {
                var message = JsonParser.parseString(frame).getAsJsonObject();
                if (message.has("type") && message.get("type").getAsString().equals("NOTIFICATION")) {
                    if (message.get("event").getAsString().equals("AUTH_REVOKED")) revoked = true;
                    revision.incrementAndGet();
                } else if (message.has("requestId") && !message.get("requestId").isJsonNull()) {
                    var waiting = pending.get(message.get("requestId").getAsString());
                    if (waiting != null) waiting.complete(message);
                }
            }
        } catch (IOException | RuntimeException ignored) {
        } finally { close(); }
    }

    boolean alive() { return !socket.isClosed() && !revoked; }
    long revision() { return revision.get(); }

    @Override public void close() {
        try { socket.close(); } catch (IOException ignored) {}
        pending.values().forEach(waiting -> waiting.completeExceptionally(new IOException("TCP link closed")));
    }
}
