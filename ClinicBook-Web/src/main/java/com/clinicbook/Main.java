package com.clinicbook;

import java.io.FileInputStream;
import java.io.IOException;
import java.net.*;
import java.util.*;

public final class Main {
    private static final Properties FILE = new Properties();

    private Main() {}

    public static void main(String[] args) throws Exception {
        try (var input = new FileInputStream(".env.local")) {
            FILE.load(input);
        } catch (java.io.FileNotFoundException ignored) {
            // Environment variables can supply the entire configuration.
        }
        String mode = args.length == 0 ? "all" : args[0];
        if (!Set.of("all", "tcp", "web").contains(mode)) {
            throw new IllegalArgumentException("Chế độ hợp lệ: all, tcp, web");
        }
        String defaultTcpHost = mode.equals("tcp") ? "0.0.0.0" : "127.0.0.1";
        String envTcpHost = System.getenv("CLINIC_TCP_HOST");
        String tcpHost = (envTcpHost != null && !envTcpHost.isBlank())
            ? envTcpHost.strip() : setting("CLINIC_TCP_HOST", defaultTcpHost);
        int tcpPort = port("CLINIC_TCP_PORT", 5000);
        int webPort = port("CLINIC_WEB_PORT", 8080);

        Database dbRef = null;
        TcpServer tcpRef = null;
        WebGateway webRef = null;
        ServerMonitor monitorRef = null;

        if (!mode.equals("web")) {
            Database db = new Database(
                setting("CLINIC_DB_URL", "jdbc:mysql://127.0.0.1:3306/clinicbook_db"),
                setting("CLINIC_DB_USER", "clinicbook"),
                setting("CLINIC_DB_PASSWORD", ""));
            db.verify();
            dbRef = db;
            String openAiKey = setting("OPENAI_API_KEY", "");
            String openAiModel = setting("CLINIC_OPENAI_MODEL", "gpt-4.1-mini");
            String geminiKey = setting("GEMINI_API_KEY", "");
            String geminiModel = setting("CLINIC_GEMINI_MODEL", "gemini-3.5-flash-lite");
            var aiChat = new AiAssistant(geminiKey, geminiModel, openAiKey, openAiModel);
            var monitor = new ServerMonitor(mode, tcpHost + ":" + tcpPort, mode.equals("tcp") ? 0 : webPort);
            monitorRef = monitor;
            var server = new TcpServer(new ClinicService(db, aiChat), db, monitor, tcpHost, tcpPort);
            tcpRef = server;
            server.start();
            Runtime.getRuntime().addShutdownHook(new Thread(() -> {
                server.close();
                db.close();
            }));
            System.out.println("TCP ClinicBook Server : " + tcpHost + ":" + tcpPort + " (mode=" + mode + ")");
            if ("0.0.0.0".equals(tcpHost)) {
                for (String ip : detectLanIpv4()) {
                    System.out.println("  -> LAN TCP Endpoint : " + ip + ":" + tcpPort);
                }
            }
        }
        if (!mode.equals("tcp")) {
            String listen = setting("CLINIC_WEB_HOST", "0.0.0.0");
            String origin = setting("CLINIC_WEB_ORIGIN", "http://127.0.0.1:" + webPort);
            String connectTcpHost = "0.0.0.0".equals(tcpHost) ? "127.0.0.1" : tcpHost;
            List<String> lanIps = detectLanIpv4();
            var web = new WebGateway(listen, webPort, connectTcpHost, tcpPort, origin, mode, lanIps);
            webRef = web;
            web.start();
            Runtime.getRuntime().addShutdownHook(new Thread(web::close));
            System.out.println("============================================================");
            System.out.println("ClinicBook Web Gateway đang lắng nghe tại: " + listen + ":" + webPort);
            System.out.println("  - Máy cục bộ : http://localhost:" + webPort + "  |  http://127.0.0.1:" + webPort);
            if ("0.0.0.0".equals(listen) || "::".equals(listen)) {
                if (lanIps.isEmpty()) {
                    System.out.println("  - Mạng LAN   : (Chưa phát hiện IP LAN IPv4 hoạt động)");
                } else {
                    for (String ip : lanIps) {
                        System.out.println("  - Mạng LAN   : http://" + ip + ":" + webPort);
                    }
                }
            } else {
                System.out.println("  - Địa chỉ    : http://" + listen + ":" + webPort);
            }
            System.out.println("============================================================");
        }
        if (!mode.equals("web") && monitorRef != null && !"true".equalsIgnoreCase(setting("CLINIC_NO_GUI", "false"))) {
            final TcpServer finalTcp = tcpRef;
            final WebGateway finalWeb = webRef;
            final Database finalDb = dbRef;
            ServerMonitorGui.launch(monitorRef, finalTcp, finalDb, () -> {
                if (finalWeb != null) finalWeb.close();
                if (finalTcp != null) finalTcp.close();
                if (finalDb != null) finalDb.close();
            });
        }
    }

    static List<String> detectLanIpv4() {
        List<String> result = new ArrayList<>();
        try {
            Enumeration<NetworkInterface> ifaces = NetworkInterface.getNetworkInterfaces();
            if (ifaces == null) return result;
            while (ifaces.hasMoreElements()) {
                NetworkInterface nif = ifaces.nextElement();
                if (!nif.isUp() || nif.isLoopback() || nif.isPointToPoint()) continue;
                String name = (nif.getDisplayName() + " " + nif.getName()).toLowerCase(Locale.ROOT);
                if (name.contains("virtual") || name.contains("vmware") || name.contains("vbox")
                    || name.contains("hyper-v") || name.contains("loopback") || name.contains("wsl")) {
                    continue;
                }
                Enumeration<InetAddress> addrs = nif.getInetAddresses();
                while (addrs.hasMoreElements()) {
                    InetAddress addr = addrs.nextElement();
                    if (addr instanceof Inet4Address && !addr.isLoopbackAddress() && !addr.isLinkLocalAddress()) {
                        String ip = addr.getHostAddress();
                        if (!result.contains(ip)) result.add(ip);
                    }
                }
            }
        } catch (SocketException ignored) {
        }
        return result;
    }

    private static String setting(String name, String fallback) {
        // Prefer explicit non-blank values in .env.local so user edits always take effect
        String prop = FILE.getProperty(name);
        if (prop != null && !prop.isBlank()) return prop.strip();
        String env = System.getenv(name);
        if (env != null && !env.isBlank()) return env.strip();
        return fallback;
    }

    private static int port(String key, int fallback) throws IOException {
        int value = Integer.parseInt(setting(key, Integer.toString(fallback)));
        if (value < 1 || value > 65535) throw new IOException("Cổng ngoài phạm vi: " + key);
        return value;
    }
}
