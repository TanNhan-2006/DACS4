package com.clinicbook;

import java.awt.GraphicsEnvironment;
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
        String envTcpHost = System.getenv("CLINIC_TCP_HOST");
        String defaultBindHost = mode.equals("web") ? "127.0.0.1" : "0.0.0.0";
        String tcpHost = (envTcpHost != null && !envTcpHost.isBlank())
            ? envTcpHost.strip() : setting("CLINIC_TCP_HOST", defaultBindHost);
        int tcpPort = port("CLINIC_TCP_PORT", 5000);
        int webPort = port("CLINIC_WEB_PORT", 8080);
        String webListen = setting("CLINIC_WEB_HOST", "0.0.0.0");
        String origin = setting("CLINIC_WEB_ORIGIN", "http://127.0.0.1:" + webPort);
        boolean noGui = "true".equalsIgnoreCase(setting("CLINIC_NO_GUI", "false")) || GraphicsEnvironment.isHeadless();

        // MODE = WEB (Machine 2 Client Gateway -> connects via TCP to Machine 1 Server)
        if (mode.equals("web")) {
            if (!noGui) {
                ClientLauncherGui.launch(tcpHost, tcpPort, webListen, webPort, origin);
                return;
            }
            String connectTcpHost = "0.0.0.0".equals(tcpHost) ? "127.0.0.1" : tcpHost;
            List<String> lanIps = detectLanIpv4();
            var web = new WebGateway(webListen, webPort, connectTcpHost, tcpPort, origin, mode, lanIps);
            web.start();
            Runtime.getRuntime().addShutdownHook(new Thread(web::close));
            System.out.println("ClinicBook Web Client Gateway listening at " + webListen + ":" + webPort + " -> TCP " + connectTcpHost + ":" + tcpPort);
            return;
        }

        // MODE = ALL (1-Machine or Server+Web) or TCP (Machine 1 TCP Server only)
        Database db = new Database(
            setting("CLINIC_DB_URL", "jdbc:mysql://127.0.0.1:3306/clinicbook_db"),
            setting("CLINIC_DB_USER", "clinicbook"),
            setting("CLINIC_DB_PASSWORD", ""));
        db.verify();
        String openAiKey = setting("OPENAI_API_KEY", "");
        String openAiModel = setting("CLINIC_OPENAI_MODEL", "gpt-4.1-mini");
        String geminiKey = setting("GEMINI_API_KEY", "");
        String geminiModel = setting("CLINIC_GEMINI_MODEL", "gemini-3.5-flash-lite");
        var aiChat = new AiAssistant(geminiKey, geminiModel, openAiKey, openAiModel);

        String initialBindIp = "all".equals(mode) ? webListen : tcpHost;
        var runtime = new ServerRuntime(db, aiChat, mode, origin);
        Runtime.getRuntime().addShutdownHook(new Thread(runtime::close));
        runtime.start(initialBindIp, tcpPort, webPort);

        if (!noGui) {
            ServerMonitorGui.launch(runtime, initialBindIp, tcpPort, webPort);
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
        // Prioritize real Wi-Fi/Ethernet LAN IPv4 (192.168.x.x, 10.x.x.x, 172.16-31.x.x) ahead of VPN/Tailscale (100.x.x.x)
        result.sort(Comparator.comparingInt(ip -> ip.startsWith("192.168.") ? 0 : ip.startsWith("10.") ? 1 : ip.startsWith("172.") ? 2 : 3));
        return result;
    }

    private static String setting(String name, String fallback) {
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
