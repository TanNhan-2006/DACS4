package com.clinicbook;

import com.google.gson.*;
import com.sun.net.httpserver.*;
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.concurrent.*;

final class WebGateway implements AutoCloseable {
    private static final String COOKIE = "clinic_session";
    private static final String TAB_HEADER = "X-Clinic-Tab";
    private static final String TOKEN_HEADER = "X-Clinic-Token";
    private static final long MAX_IDLE = TimeUnit.MINUTES.toNanos(30);
    private static final Set<String> GUEST_ACTIONS = Set.of(
        "PUBLIC_PORTAL", "PUBLIC_SLOTS", "QUEUE_DISPLAY", "AI_CHAT", "AI_CHAT_STATUS", "AUTH_REQUEST_RESET"
    );
    private static final byte[] FAVICON_SVG = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
          <rect width="64" height="64" rx="16" fill="#284d36"/>
          <path d="M27 16h10v11h11v10H37v11H27V37H16V27h11z" fill="#f8fcf1"/>
        </svg>
        """.getBytes(StandardCharsets.UTF_8);

    private final HttpServer server;
    private final ExecutorService requests = Executors.newFixedThreadPool(32);
    private final ScheduledExecutorService cleanup = Executors.newSingleThreadScheduledExecutor();
    private final ConcurrentMap<String, Session> sessions = new ConcurrentHashMap<>();
    private final ConcurrentMap<String, Deque<Long>> loginFailures = new ConcurrentHashMap<>();
    private final String listenHost;
    private final int listenPort;
    private final String tcpHost;
    private final int tcpPort;
    private final String mode;
    private final List<String> lanIps;
    private final Set<String> allowedOrigins;
    private final boolean secureCookie;

    private static final class Session {
        final TcpLink link;
        volatile long seen = System.nanoTime();
        Session(TcpLink link) { this.link = link; }
    }

    WebGateway(String host, int port, String tcpHost, int tcpPort, String originConfig) throws IOException {
        this(host, port, tcpHost, tcpPort, originConfig, "all", List.of());
    }

    WebGateway(String host, int port, String tcpHost, int tcpPort, String originConfig,
               String mode, List<String> lanIps) throws IOException {
        this.listenHost = host;
        this.listenPort = port;
        this.tcpHost = tcpHost;
        this.tcpPort = tcpPort;
        this.mode = mode;
        this.lanIps = List.copyOf(lanIps);

        Set<String> origins = new LinkedHashSet<>();
        for (String item : originConfig.split(",")) {
            String trimmed = item.strip();
            if (!trimmed.isEmpty()) origins.add(trimmed);
        }
        origins.add("http://127.0.0.1:" + port);
        origins.add("http://localhost:" + port);
        for (String ip : lanIps) {
            origins.add("http://" + ip + ":" + port);
        }
        this.allowedOrigins = Set.copyOf(origins);
        this.secureCookie = origins.stream().allMatch(o -> o.startsWith("https://"));

        server = HttpServer.create(new InetSocketAddress(host, port), 128);
        server.setExecutor(requests);
        server.createContext("/api/action", this::action);
        server.createContext("/api/session", this::sessionStatus);
        server.createContext("/api/revision", this::revision);
        server.createContext("/api/network-info", this::networkInfo);
        server.createContext("/", this::staticFile);
    }

    void start() {
        server.start();
        cleanup.scheduleWithFixedDelay(this::maintain, 15, 15, TimeUnit.SECONDS);
    }

    private boolean isOriginAllowed(HttpExchange exchange) {
        String reqOrigin = exchange.getRequestHeaders().getFirst("Origin");
        if (reqOrigin == null) return false;
        if (allowedOrigins.contains(reqOrigin)) return true;
        String hostHeader = exchange.getRequestHeaders().getFirst("Host");
        // Dynamically allow ANY LAN/Wi-Fi IPv4 or hostname that matches the exact Host header!
        return hostHeader != null && (reqOrigin.equals("http://" + hostHeader) || reqOrigin.equals("https://" + hostHeader));
    }

    private void networkInfo(HttpExchange exchange) throws IOException {
        try (exchange) {
            if (!exchange.getRequestMethod().equals("GET")) {
                fail(exchange, 405, "METHOD", "Phương thức không được hỗ trợ.");
                return;
            }
            List<String> currentIps = Main.detectLanIpv4();
            if (currentIps.isEmpty()) currentIps = lanIps;
            List<String> lanUrls = ServerMonitor.reachableLanUrls(listenHost, listenPort, currentIps);
            String localUrl = ServerMonitor.reachableLocalUrl(listenHost, listenPort);
            Map<String, Object> info = new LinkedHashMap<>();
            info.put("mode", mode);
            info.put("listenHost", listenHost);
            info.put("webPort", listenPort);
            info.put("tcpEndpoint", tcpHost + ":" + tcpPort);
            info.put("localUrl", localUrl);
            info.put("lanUrls", lanUrls);
            info.put("activeSessions", sessions.size());
            json(exchange, 200, info);
        }
    }

    private void sessionStatus(HttpExchange exchange) throws IOException {
        try (exchange) {
            if (!exchange.getRequestMethod().equals("GET")) {
                fail(exchange, 405, "METHOD", "Phương thức không được hỗ trợ.");
                return;
            }
            boolean tabMode = isTabClient(exchange);
            String key = tokenId(exchange);
            Session session = key.isEmpty() ? null : sessions.get(key);
            if (session == null || !session.link.alive() || System.nanoTime() - session.seen > MAX_IDLE) {
                if (!key.isEmpty()) remove(key);
                json(exchange, 200, Map.of("authenticated", false));
                return;
            }
            session.seen = System.nanoTime();
            try {
                JsonObject res = session.link.request("AUTH_ME", new JsonObject());
                if (res.get("success").getAsBoolean()) {
                    json(exchange, 200, Map.of("authenticated", true, "user", res.get("data")));
                } else {
                    remove(key);
                    if (!tabMode) cookie(exchange, "");
                    json(exchange, 200, Map.of("authenticated", false));
                }
            } catch (IOException ex) {
                remove(key);
                if (!tabMode) cookie(exchange, "");
                json(exchange, 200, Map.of("authenticated", false));
            }
        }
    }

    private boolean checkRateLimit(String key) {
        long now = System.currentTimeMillis();
        long windowMs = 5 * 60_000L;
        Deque<Long> q = loginFailures.computeIfAbsent(key, k -> new ConcurrentLinkedDeque<>());
        while (!q.isEmpty() && now - q.peekFirst() > windowMs) q.pollFirst();
        return q.size() >= 8;
    }

    private void recordLoginFailure(String key) {
        loginFailures.computeIfAbsent(key, k -> new ConcurrentLinkedDeque<>()).addLast(System.currentTimeMillis());
    }

    private void clearLoginFailures(String key) {
        loginFailures.remove(key);
    }

    private void action(HttpExchange exchange) throws IOException {
        try (exchange) {
            if (!exchange.getRequestURI().getPath().equals("/api/action") || !exchange.getRequestMethod().equals("POST")) {
                fail(exchange, 405, "METHOD", "Phương thức không được hỗ trợ.");
                return;
            }
            if (!isOriginAllowed(exchange)) {
                fail(exchange, 403, "ORIGIN", "Nguồn yêu cầu không hợp lệ.");
                return;
            }
            String type = exchange.getRequestHeaders().getFirst("Content-Type");
            if (type == null || !type.toLowerCase(Locale.ROOT).startsWith("application/json")) {
                fail(exchange, 415, "BAD_JSON", "Yêu cầu phải dùng JSON.");
                return;
            }
            byte[] body = exchange.getRequestBody().readNBytes(Wire.LIMIT + 1);
            if (body.length > Wire.LIMIT) {
                fail(exchange, 413, "FRAME_TOO_LARGE", "Yêu cầu quá dài.");
                return;
            }
            Wire.Request request;
            try {
                request = Wire.JSON.fromJson(new String(body, StandardCharsets.UTF_8), Wire.Request.class);
                if (request == null || request.action() == null || !request.action().matches("[A-Z_]{1,50}")) {
                    throw new JsonSyntaxException("action");
                }
            } catch (JsonParseException ex) {
                fail(exchange, 400, "BAD_JSON", "Yêu cầu JSON không hợp lệ.");
                return;
            }

            boolean tabMode = isTabClient(exchange);
            String key = tokenId(exchange);
            String clientIp = exchange.getRemoteAddress() == null ? "127.0.0.1"
                : exchange.getRemoteAddress().getAddress().getHostAddress();
            JsonObject payload = request.data() == null ? new JsonObject() : request.data().deepCopy();
            payload.addProperty("_clientIp", clientIp);
            TcpLink fresh = null;
            JsonObject response;
            try {
                if (GUEST_ACTIONS.contains(request.action())) {
                    // For AI_CHAT, if caller is authenticated, run through their live session so AI knows their role/name
                    Session active = key.isEmpty() ? null : sessions.get(key);
                    if ((request.action().equals("AI_CHAT") || request.action().equals("AI_CHAT_STATUS"))
                        && active != null && active.link.alive() && System.nanoTime() - active.seen <= MAX_IDLE) {
                        active.seen = System.nanoTime();
                        response = active.link.request(request.action(), payload);
                    } else {
                        try (var guest = new TcpLink(tcpHost, tcpPort)) {
                            response = guest.request(request.action(), payload);
                        } catch (IOException ex) {
                            fail(exchange, 503, "TCP_UNAVAILABLE", "Máy chủ chưa sẵn sàng.");
                            return;
                        }
                    }
                } else if (request.action().equals("AUTH_LOGIN")) {
                    String remote = clientIp;
                    String uname = payload.has("username")
                        ? payload.get("username").getAsString().trim().toLowerCase(Locale.ROOT) : "";
                    String rateKey = remote + "|" + uname;
                    if (checkRateLimit(rateKey)) {
                        fail(exchange, 429, "RATE_LIMITED", "Đăng nhập sai quá nhiều lần. Vui lòng thử lại sau 5 phút.");
                        return;
                    }
                    if (sessions.size() >= 120) {
                        fail(exchange, 503, "BUSY", "Đã đạt giới hạn số phiên đồng thời.");
                        return;
                    }
                    // Only close the previous token of THIS tab, never affecting other open browser tabs!
                    if (!key.isEmpty()) remove(key);
                    fresh = new TcpLink(tcpHost, tcpPort);
                    response = fresh.request(request.action(), payload);
                    if (response.get("success").getAsBoolean()) {
                        clearLoginFailures(rateKey);
                        String id = UUID.randomUUID().toString();
                        sessions.put(id, new Session(fresh));
                        fresh = null;
                        if (response.has("data") && response.get("data").isJsonObject()) {
                            response.getAsJsonObject("data").addProperty("token", id);
                        }
                        if (!tabMode) cookie(exchange, id);
                    } else {
                        recordLoginFailure(rateKey);
                        if (!tabMode) cookie(exchange, "");
                    }
                } else if (request.action().equals("AUTH_REGISTER")) {
                    Session existing = key.isEmpty() ? null : sessions.get(key);
                    if (existing != null && existing.link.alive() && System.nanoTime() - existing.seen <= MAX_IDLE) {
                        fail(exchange, 409, "INVALID_STATE", "Hãy đăng xuất trước khi tạo tài khoản.");
                        return;
                    }
                    try (var guest = new TcpLink(tcpHost, tcpPort)) {
                        response = guest.request(request.action(), payload);
                    } catch (IOException ex) {
                        fail(exchange, 503, "TCP_UNAVAILABLE", "Máy chủ chưa sẵn sàng. Hãy thử đăng ký lại.");
                        return;
                    }
                } else {
                    Session session = key.isEmpty() ? null : sessions.get(key);
                    if (session == null || !session.link.alive() || System.nanoTime() - session.seen > MAX_IDLE) {
                        if (!key.isEmpty()) remove(key);
                        if (!tabMode) cookie(exchange, "");
                        fail(exchange, 401, "UNAUTHENTICATED", "Phiên hết hiệu lực. Hãy đăng nhập lại.");
                        return;
                    }
                    session.seen = System.nanoTime();
                    response = session.link.request(request.action(), payload);
                    if (request.action().equals("AUTH_LOGOUT") || response.get("code").getAsString().equals("UNAUTHENTICATED")) {
                        remove(key);
                        if (!tabMode) cookie(exchange, "");
                    }
                }
            } catch (IOException ex) {
                if (!key.isEmpty()) remove(key);
                if (!tabMode) cookie(exchange, "");
                fail(exchange, 503, "TCP_UNAVAILABLE", "Mất kết nối với máy chủ ClinicBook. Hãy đăng nhập lại.");
                return;
            } finally { if (fresh != null) fresh.close(); }
            json(exchange, 200, response);
        }
    }

    private void revision(HttpExchange exchange) throws IOException {
        try (exchange) {
            if (!exchange.getRequestMethod().equals("GET") || !exchange.getRequestURI().getPath().equals("/api/revision")) {
                fail(exchange, 405, "METHOD", "Phương thức không được hỗ trợ.");
                return;
            }
            String key = tokenId(exchange);
            Session session = key.isEmpty() ? null : sessions.get(key);
            if (session == null || !session.link.alive() || System.nanoTime() - session.seen > MAX_IDLE) {
                fail(exchange, 401, "UNAUTHENTICATED", "Phiên hết hiệu lực.");
                return;
            }
            json(exchange, 200, Map.of("revision", session.link.revision()));
        }
    }

    private void staticFile(HttpExchange exchange) throws IOException {
        try (exchange) {
            String path = exchange.getRequestURI().getPath();
            if (path.equals("/favicon.ico") || path.equals("/favicon.svg")) {
                send(exchange, 200, "image/svg+xml", FAVICON_SVG);
                return;
            }
            if (path.equals("/")) path = "/index.html";
            var assets = Map.of(
                "/index.html", "text/html",
                "/styles.css", "text/css",
                "/app.js", "text/javascript",
                "/screens.js", "text/javascript",
                "/icons.js", "text/javascript",
                "/portal.js", "text/javascript",
                "/chat.js", "text/javascript"
            );
            if (!exchange.getRequestMethod().equals("GET") || !assets.containsKey(path)) {
                fail(exchange, 404, "NOT_FOUND", "Trang không tồn tại.");
                return;
            }
            try (InputStream resource = WebGateway.class.getResourceAsStream("/web" + path)) {
                if (resource == null) throw new IOException("Missing bundled asset: " + path);
                send(exchange, 200, assets.get(path), resource.readAllBytes());
            }
        }
    }

    private void maintain() {
        for (var entry : sessions.entrySet()) {
            Session session = entry.getValue();
            if (!session.link.alive() || System.nanoTime() - session.seen > MAX_IDLE) remove(entry.getKey());
        }
        long now = System.currentTimeMillis();
        loginFailures.entrySet().removeIf(e -> {
            e.getValue().removeIf(ts -> now - ts > 5 * 60_000L);
            return e.getValue().isEmpty();
        });
    }

    private static boolean isTabClient(HttpExchange exchange) {
        return "1".equals(exchange.getRequestHeaders().getFirst(TAB_HEADER));
    }

    static String tokenId(HttpExchange exchange) {
        String headerToken = exchange.getRequestHeaders().getFirst(TOKEN_HEADER);
        if (isTabClient(exchange)) {
            return headerToken == null ? "" : headerToken.strip();
        }
        if (headerToken != null && !headerToken.isBlank()) return headerToken.strip();
        return cookieId(exchange);
    }

    private static String cookieId(HttpExchange exchange) {
        for (String header : exchange.getRequestHeaders().getOrDefault("Cookie", List.of())) {
            for (String field : header.split(";")) {
                String item = field.strip();
                if (item.startsWith(COOKIE + "=")) return item.substring(COOKIE.length() + 1);
            }
        }
        return "";
    }

    private void cookie(HttpExchange exchange, String token) {
        exchange.getResponseHeaders().add("Set-Cookie", COOKIE + "=" + token + "; Path=/; SameSite=Strict; HttpOnly"
            + (secureCookie ? "; Secure" : "") + (token.isEmpty() ? "; Max-Age=0" : ""));
    }

    private void remove(String key) {
        if (key == null || key.isEmpty()) return;
        Session removed = sessions.remove(key);
        if (removed != null) removed.link.close();
    }

    private static void fail(HttpExchange exchange, int status, String code, String message) throws IOException {
        json(exchange, status, Wire.error(null, code, message));
    }

    private static void json(HttpExchange exchange, int status, Object message) throws IOException {
        send(exchange, status, "application/json", Wire.JSON.toJson(message).getBytes(StandardCharsets.UTF_8));
    }

    private static void send(HttpExchange exchange, int status, String type, byte[] body) throws IOException {
        var headers = exchange.getResponseHeaders();
        headers.set("Content-Type", type + "; charset=utf-8");
        headers.set("Cache-Control", "no-store");
        headers.set("X-Content-Type-Options", "nosniff");
        headers.set("Content-Security-Policy",
            "default-src 'self'; img-src 'self' data: https: http:; style-src 'self' 'unsafe-inline'; object-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'");
        exchange.sendResponseHeaders(status, body.length);
        try (var output = exchange.getResponseBody()) { output.write(body); }
    }

    @Override public void close() {
        server.stop(0);
        cleanup.shutdownNow();
        requests.shutdownNow();
        sessions.keySet().forEach(this::remove);
    }
}
