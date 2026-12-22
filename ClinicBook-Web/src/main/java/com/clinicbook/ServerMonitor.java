package com.clinicbook;

import java.time.*;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.*;

/**
 * Thread-safe telemetry & control hub for ClinicBook Client-Server runtime.
 * Shared by TcpServer, ServerMonitorGui (Desktop Swing), and Web Admin Monitor API.
 */
final class ServerMonitor {
    private static final int MAX_LOGS = 250;
    private static final int BUCKET_COUNT = 12;
    private static final long BUCKET_MS = 10_000L;
    private static final DateTimeFormatter TIME_FMT = DateTimeFormatter.ofPattern("HH:mm:ss").withZone(Input.ZONE);

    record LogEntry(
        long seq,
        String time,
        long peerId,
        String clientIp,
        String username,
        String role,
        String action,
        boolean success,
        String code,
        long durationMs,
        String detail
    ) {}

    private static final class Bucket {
        long epochBucket = -1;
        int ok = 0;
        int err = 0;
    }

    private final long startedAtMs = System.currentTimeMillis();
    private final String mode;
    private final String tcpEndpoint;
    private final int webPort;
    private final AtomicBoolean paused = new AtomicBoolean(false);
    private final AtomicLong seqGen = new AtomicLong();
    private final AtomicLong totalRequests = new AtomicLong();
    private final AtomicLong successRequests = new AtomicLong();
    private final AtomicLong errorRequests = new AtomicLong();
    private final AtomicLong totalLatencyMs = new AtomicLong();
    private final AtomicInteger peakConnections = new AtomicInteger();
    private final ConcurrentLinkedDeque<LogEntry> logs = new ConcurrentLinkedDeque<>();
    private final Bucket[] buckets = new Bucket[BUCKET_COUNT];
    private volatile boolean lastDbOk = true;
    private volatile long lastDbLatencyMs = 0;
    private volatile long lastDbCheckMs = 0;
    private volatile List<String> cachedLanIps = List.of();
    private volatile long lastLanCheckMs = 0;

    ServerMonitor(String mode, String tcpEndpoint, int webPort) {
        this.mode = mode;
        this.tcpEndpoint = tcpEndpoint;
        this.webPort = webPort;
        for (int i = 0; i < BUCKET_COUNT; i++) buckets[i] = new Bucket();
    }

    boolean isPaused() { return paused.get(); }

    boolean togglePaused() {
        boolean next = !paused.get();
        paused.set(next);
        record(0, "SERVER", "system", "ADMIN", next ? "SERVER_PAUSE" : "SERVER_RESUME",
            true, "OK", 0, next ? "Tạm dừng nhận yêu cầu từ client" : "Mở lại nhận yêu cầu bình thường");
        return next;
    }

    void setPaused(boolean value) { paused.set(value); }

    void noteConnectionCount(int current) {
        peakConnections.accumulateAndGet(current, Math::max);
    }

    void record(long peerId, String clientIp, String username, String role, String action,
                boolean success, String code, long durationMs, String detail) {
        // Ignore noisy health/monitor polling from skewing traffic counts unless it errored
        boolean noisy = ("PING".equals(action) || "AUTH_ME".equals(action) || "SERVER_MONITOR".equals(action)) && success;
        if (!noisy) {
            totalRequests.incrementAndGet();
            if (success) successRequests.incrementAndGet();
            else errorRequests.incrementAndGet();
            totalLatencyMs.addAndGet(Math.max(0, durationMs));
            recordTrafficBucket(System.currentTimeMillis(), success);
        }
        if (noisy && !"SERVER_MONITOR".equals(action)) return;
        if ("SERVER_MONITOR".equals(action) && success) return;

        long seq = seqGen.incrementAndGet();
        String safeDetail = detail == null ? "" : (detail.length() > 160 ? detail.substring(0, 160) + "…" : detail);
        logs.addFirst(new LogEntry(
            seq,
            TIME_FMT.format(Instant.now()),
            peerId,
            clientIp == null || clientIp.isBlank() ? "127.0.0.1" : clientIp,
            username == null || username.isBlank() ? "guest" : username,
            role == null || role.isBlank() ? "GUEST" : role,
            action == null ? "UNKNOWN" : action,
            success,
            code == null ? (success ? "OK" : "ERROR") : code,
            Math.max(0, durationMs),
            safeDetail
        ));
        while (logs.size() > MAX_LOGS) logs.pollLast();
    }

    private synchronized void recordTrafficBucket(long nowMs, boolean success) {
        long b = nowMs / BUCKET_MS;
        int idx = (int) Math.floorMod(b, BUCKET_COUNT);
        Bucket slot = buckets[idx];
        if (slot.epochBucket != b) {
            slot.epochBucket = b;
            slot.ok = 0;
            slot.err = 0;
        }
        if (success) slot.ok++;
        else slot.err++;
    }

    synchronized List<Map<String, Object>> trafficSeries() {
        long nowB = System.currentTimeMillis() / BUCKET_MS;
        List<Map<String, Object>> out = new ArrayList<>(BUCKET_COUNT);
        for (int offset = BUCKET_COUNT - 1; offset >= 0; offset--) {
            long targetB = nowB - offset;
            int idx = (int) Math.floorMod(targetB, BUCKET_COUNT);
            Bucket slot = buckets[idx];
            int ok = slot.epochBucket == targetB ? slot.ok : 0;
            int err = slot.epochBucket == targetB ? slot.err : 0;
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("label", TIME_FMT.format(Instant.ofEpochMilli(targetB * BUCKET_MS)));
            item.put("ok", ok);
            item.put("err", err);
            item.put("total", ok + err);
            out.add(item);
        }
        return out;
    }

    void clearLogs() {
        logs.clear();
    }

    List<LogEntry> recentLogs(int limit) {
        List<LogEntry> list = new ArrayList<>(Math.min(limit, logs.size()));
        int count = 0;
        for (LogEntry e : logs) {
            list.add(e);
            if (++count >= limit) break;
        }
        return list;
    }

    Map<String, Object> pingDatabase(Database db, boolean force) {
        long now = System.currentTimeMillis();
        if (!force && now - lastDbCheckMs < 4_000L && lastDbCheckMs > 0) {
            return Map.of("ok", lastDbOk, "latencyMs", lastDbLatencyMs);
        }
        if (db == null) {
            lastDbOk = false;
            lastDbLatencyMs = -1;
            lastDbCheckMs = now;
            return Map.of("ok", false, "latencyMs", -1);
        }
        long t0 = System.nanoTime();
        try {
            db.pingMs();
            lastDbOk = true;
            lastDbLatencyMs = Math.max(1, (System.nanoTime() - t0) / 1_000_000L);
        } catch (Exception ex) {
            lastDbOk = false;
            lastDbLatencyMs = -1;
        }
        lastDbCheckMs = now;
        return Map.of("ok", lastDbOk, "latencyMs", lastDbLatencyMs);
    }

    static List<String> reachableLanUrls(String bindIp, int webPort, List<String> detectedLanIps) {
        if (webPort <= 0) return List.of();
        String b = ServerRuntime.extractBindIp(bindIp);
        if ("127.0.0.1".equals(b) || "localhost".equalsIgnoreCase(b) || "::1".equals(b)) {
            return List.of();
        }
        if ("0.0.0.0".equals(b) || "::".equals(b)) {
            List<String> urls = new ArrayList<>();
            for (String ip : detectedLanIps) urls.add("http://" + ip + ":" + webPort);
            return urls;
        }
        return List.of("http://" + b + ":" + webPort);
    }

    static String reachableLocalUrl(String bindIp, int webPort) {
        if (webPort <= 0) return null;
        String b = ServerRuntime.extractBindIp(bindIp);
        if ("0.0.0.0".equals(b) || "::".equals(b)) return "http://localhost:" + webPort;
        if ("127.0.0.1".equals(b) || "localhost".equalsIgnoreCase(b) || "::1".equals(b)) return "http://127.0.0.1:" + webPort;
        return null;
    }

    private String bindHost() {
        if (tcpEndpoint == null || tcpEndpoint.isBlank()) return "0.0.0.0";
        int idx = tcpEndpoint.lastIndexOf(':');
        return idx > 0 ? tcpEndpoint.substring(0, idx) : tcpEndpoint;
    }

    Map<String, Object> snapshot(TcpServer server, Database db, long selfPeerId, boolean forceDbPing) {
        var dbPing = pingDatabase(db, forceDbPing);
        List<Map<String, Object>> peerList = server == null ? List.of() : server.peerSnapshots(selfPeerId);
        int authCount = 0;
        for (var p : peerList) {
            if (p.get("username") != null && !"guest".equals(p.get("username"))) authCount++;
        }
        long total = totalRequests.get();
        long ok = successRequests.get();
        long err = errorRequests.get();
        long avgMs = total == 0 ? 0 : Math.round((double) totalLatencyMs.get() / total);
        double successRate = total == 0 ? 100.0 : Math.round((ok * 1000.0) / total) / 10.0;
        long uptimeSec = Math.max(0, (System.currentTimeMillis() - startedAtMs) / 1000L);

        long nowMs = System.currentTimeMillis();
        if (nowMs - lastLanCheckMs > 30_000L || lastLanCheckMs == 0) {
            cachedLanIps = Main.detectLanIpv4();
            lastLanCheckMs = nowMs;
        }
        List<String> lanIps = cachedLanIps;
        String bHost = bindHost();
        List<String> lanUrls = reachableLanUrls(bHost, webPort, lanIps);
        String localUrl = reachableLocalUrl(bHost, webPort);

        List<Map<String, Object>> logMaps = new ArrayList<>();
        for (LogEntry e : recentLogs(120)) {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("seq", e.seq());
            m.put("time", e.time());
            m.put("peerId", e.peerId());
            m.put("clientIp", e.clientIp());
            m.put("username", e.username());
            m.put("role", e.role());
            m.put("action", e.action());
            m.put("success", e.success());
            m.put("code", e.code());
            m.put("durationMs", e.durationMs());
            m.put("detail", e.detail());
            logMaps.add(m);
        }

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("status", paused.get() ? "PAUSED" : "RUNNING");
        out.put("paused", paused.get());
        out.put("mode", mode);
        out.put("uptimeSeconds", uptimeSec);
        out.put("tcpEndpoint", tcpEndpoint);
        out.put("webPort", webPort);
        out.put("localUrl", localUrl);
        out.put("lanIps", lanIps);
        out.put("lanUrls", lanUrls);
        out.put("dbOk", dbPing.get("ok"));
        out.put("dbLatencyMs", dbPing.get("latencyMs"));
        out.put("activePeers", peerList.size());
        out.put("authenticatedPeers", authCount);
        out.put("peakConnections", peakConnections.get());
        out.put("totalRequests", total);
        out.put("successRequests", ok);
        out.put("errorRequests", err);
        out.put("successRate", successRate);
        out.put("avgLatencyMs", avgMs);
        out.put("peers", peerList);
        out.put("logs", logMaps);
        out.put("traffic", trafficSeries());
        return out;
    }

    static String formatUptime(long seconds) {
        long h = seconds / 3600;
        long m = (seconds % 3600) / 60;
        long s = seconds % 60;
        return String.format("%02d:%02d:%02d", h, m, s);
    }
}
