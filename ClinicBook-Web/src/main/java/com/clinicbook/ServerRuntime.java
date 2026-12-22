package com.clinicbook;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.sql.SQLException;
import java.util.List;

/**
 * Manages live Start / Stop / Re-bind lifecycle of ClinicBook TcpServer + WebGateway.
 * Enables switching real network IP and TCP/Web ports directly from ServerMonitorGui without restarting the JVM.
 */
final class ServerRuntime implements AutoCloseable {
    private final Database db;
    private final AiAssistant aiAssistant;
    private final String mode;
    private final String originConfig;

    private volatile TcpServer tcpServer;
    private volatile WebGateway webGateway;
    private volatile ServerMonitor monitor;
    private volatile String activeBindIp;
    private volatile int activeTcpPort;
    private volatile int activeWebPort;
    private volatile boolean running;

    ServerRuntime(Database db, AiAssistant aiAssistant, String mode, String originConfig) {
        this.db = db;
        this.aiAssistant = aiAssistant;
        this.mode = mode;
        this.originConfig = originConfig;
        this.monitor = new ServerMonitor(mode, "—", 0);
    }

    synchronized void start(String rawBindIp, int tcpPort, int webPort) throws IOException, SQLException {
        if (running) return;
        String bindIp = extractBindIp(rawBindIp);
        if (tcpPort < 1 || tcpPort > 65535) throw new IOException("Cổng TCP không hợp lệ: " + tcpPort);
        if (!"tcp".equals(mode) && (webPort < 1 || webPort > 65535)) throw new IOException("Cổng Web không hợp lệ: " + webPort);
        if (!"tcp".equals(mode) && tcpPort == webPort) throw new IOException("Cổng TCP và cổng Web không được trùng nhau.");

        db.verify();
        var mon = new ServerMonitor(mode, bindIp + ":" + tcpPort, "tcp".equals(mode) ? 0 : webPort);
        TcpServer tcp = null;
        WebGateway web = null;
        try {
            tcp = new TcpServer(new ClinicService(db, aiAssistant), db, mon, bindIp, tcpPort);
            tcp.start();
            if (!"tcp".equals(mode)) {
                String connectTcpHost = ("0.0.0.0".equals(bindIp) || "::".equals(bindIp)) ? "127.0.0.1" : bindIp;
                List<String> lanIps = Main.detectLanIpv4();
                web = new WebGateway(bindIp, webPort, connectTcpHost, tcpPort, originConfig, mode, lanIps);
                web.start();
            }
            this.monitor = mon;
            this.tcpServer = tcp;
            this.webGateway = web;
            this.activeBindIp = bindIp;
            this.activeTcpPort = tcpPort;
            this.activeWebPort = "tcp".equals(mode) ? 0 : webPort;
            this.running = true;

            mon.record(0, bindIp, "system", "ADMIN", "SERVER_START", true, "OK", 0,
                "Khởi động Server tại " + bindIp + " (TCP:" + tcpPort + ("tcp".equals(mode) ? "" : ", Web:" + webPort) + ")");
            printStartupBanner(bindIp, tcpPort, webPort);
        } catch (IOException | RuntimeException ex) {
            if (web != null) try { web.close(); } catch (Exception ignored) {}
            if (tcp != null) try { tcp.close(); } catch (Exception ignored) {}
            throw ex;
        }
    }

    synchronized void stop() {
        if (!running) return;
        running = false;
        if (monitor != null) {
            monitor.record(0, activeBindIp, "system", "ADMIN", "SERVER_STOP", true, "OK", 0, "Đã dừng máy chủ theo yêu cầu");
        }
        if (webGateway != null) {
            try { webGateway.close(); } catch (Exception ignored) {}
            webGateway = null;
        }
        if (tcpServer != null) {
            try { tcpServer.close(); } catch (Exception ignored) {}
            tcpServer = null;
        }
        System.out.println("ClinicBook Server đã dừng (cổng " + activeTcpPort + (activeWebPort > 0 ? " & " + activeWebPort : "") + " đã giải phóng).");
    }

    static String extractBindIp(String raw) {
        if (raw == null || raw.isBlank()) return "0.0.0.0";
        String s = raw.strip();
        int sp = s.indexOf(' ');
        if (sp > 0) s = s.substring(0, sp).strip();
        return s.isEmpty() ? "0.0.0.0" : s;
    }

    static boolean probeTcp(String host, int port, int timeoutMs) {
        try (Socket s = new Socket()) {
            s.connect(new InetSocketAddress(host, port), timeoutMs);
            return true;
        } catch (IOException ex) {
            return false;
        }
    }

    String preferredBrowserUrl() {
        int wp = activeWebPort > 0 ? activeWebPort : 8080;
        if (activeBindIp == null || "0.0.0.0".equals(activeBindIp) || "::".equals(activeBindIp)) {
            return "http://localhost:" + wp;
        }
        return "http://" + activeBindIp + ":" + wp;
    }

    String preferredClient2Url() {
        int wp = activeWebPort > 0 ? activeWebPort : 8080;
        if ("127.0.0.1".equals(activeBindIp) || "localhost".equalsIgnoreCase(activeBindIp) || "::1".equals(activeBindIp)) {
            return null;
        }
        if (activeBindIp != null && !"0.0.0.0".equals(activeBindIp) && !"::".equals(activeBindIp)) {
            return "http://" + activeBindIp + ":" + wp;
        }
        List<String> lan = Main.detectLanIpv4();
        return lan.isEmpty() ? ("http://127.0.0.1:" + wp) : ("http://" + lan.get(0) + ":" + wp);
    }

    boolean isRunning() { return running; }
    String mode() { return mode; }
    Database db() { return db; }
    TcpServer tcpServer() { return tcpServer; }
    ServerMonitor monitor() { return monitor; }
    String activeBindIp() { return activeBindIp; }
    int activeTcpPort() { return activeTcpPort; }
    int activeWebPort() { return activeWebPort; }

    private void printStartupBanner(String bindIp, int tcpPort, int webPort) {
        List<String> lanIps = Main.detectLanIpv4();
        System.out.println("TCP ClinicBook Server : " + bindIp + ":" + tcpPort + " (mode=" + mode + ")");
        if ("0.0.0.0".equals(bindIp)) {
            for (String ip : lanIps) System.out.println("  -> LAN TCP Endpoint : " + ip + ":" + tcpPort);
        }
        if (!"tcp".equals(mode)) {
            System.out.println("============================================================");
            System.out.println("ClinicBook Web Gateway đang lắng nghe tại: " + bindIp + ":" + webPort);
            if ("0.0.0.0".equals(bindIp) || "::".equals(bindIp)) {
                System.out.println("  - Máy cục bộ : http://localhost:" + webPort + "  |  http://127.0.0.1:" + webPort);
                for (String ip : lanIps) System.out.println("  - Mạng LAN   : http://" + ip + ":" + webPort);
            } else {
                System.out.println("  - Địa chỉ    : http://" + bindIp + ":" + webPort);
            }
            System.out.println("============================================================");
        }
    }

    @Override
    public void close() {
        stop();
        db.close();
    }
}
