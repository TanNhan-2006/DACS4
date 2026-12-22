package com.clinicbook;

import javax.swing.*;
import javax.swing.border.EmptyBorder;
import java.awt.*;
import java.awt.event.WindowAdapter;
import java.awt.event.WindowEvent;
import java.io.IOException;
import java.net.URI;
import java.util.List;

/**
 * Dedicated Desktop Launcher for Machine 2 (ClinicBook Web Gateway — Client Mode).
 * Lets the user simply type Machine 1's real LAN IP & TCP port and click "Kết nối & Mở Web Client".
 */
final class ClientLauncherGui extends JFrame {
    private static final Color BG_DARK = new Color(0x0F, 0x1A, 0x14);
    private static final Color BG_CARD = new Color(0x16, 0x26, 0x1D);
    private static final Color BG_SURFACE = new Color(0x1D, 0x31, 0x26);
    private static final Color BORDER_SUBTLE = new Color(0x2B, 0x47, 0x37);
    private static final Color TEXT_MAIN = new Color(0xEC, 0xF7, 0xEF);
    private static final Color TEXT_MUTED = new Color(0x9C, 0xB8, 0xA6);
    private static final Color EMERALD = new Color(0x34, 0xD3, 0x99);
    private static final Color EMERALD_DARK = new Color(0x1F, 0x5B, 0x3A);
    private static final Color BLUE = new Color(0x1D, 0x4E, 0xD8);
    private static final Color CRIMSON = new Color(0x99, 0x1B, 0x1B);

    private final JTextField serverIpField;
    private final JSpinner tcpPortSpinner;
    private final JSpinner webPortSpinner;
    private final JLabel statusBadge = new JLabel(" ● CHƯA KẾT NỐI ");
    private final JLabel infoLabel = new JLabel("Nhập IP Máy 1 (Server) rồi bấm Kết nối để mở giao diện Web Client.");
    private final JButton connectBtn = makeBtn("Kết Nối & Chạy Client", EMERALD_DARK);
    private final JButton disconnectBtn = makeBtn("Ngắt Kết Nối", CRIMSON);
    private final JButton openBrowserBtn = makeBtn("Mở Trình Duyệt Client", BLUE);

    private final String listenHost;
    private final String originConfig;
    private final JLabel portHintLabel = makeLbl("");
    private volatile WebGateway gateway;
    private volatile String connectedServerIp;
    private volatile int connectedTcpPort;
    private final javax.swing.Timer heartbeatTimer;

    private ClientLauncherGui(String initialServerIp, int initialTcpPort, String listenHost, int initialWebPort, String originConfig) {
        super("ClinicBook Client Gateway (Máy 2) — Kết nối tới Máy 1 Server");
        this.listenHost = listenHost;
        this.originConfig = originConfig;

        setDefaultCloseOperation(DO_NOTHING_ON_CLOSE);
        setSize(680, 310);
        setResizable(false);
        setLocationRelativeTo(null);
        getContentPane().setBackground(BG_DARK);
        setLayout(new BorderLayout(10, 10));

        JPanel root = new JPanel();
        root.setLayout(new BoxLayout(root, BoxLayout.Y_AXIS));
        root.setBackground(BG_DARK);
        root.setBorder(new EmptyBorder(14, 16, 14, 16));

        // Header
        JPanel head = new JPanel(new BorderLayout(10, 0));
        head.setBackground(BG_CARD);
        head.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(BORDER_SUBTLE), new EmptyBorder(10, 14, 10, 14)));
        JLabel title = new JLabel("+ ClinicBook Web Client (Chế độ 2 Máy)");
        title.setForeground(TEXT_MAIN);
        title.setFont(new Font("Segoe UI", Font.BOLD, 16));
        statusBadge.setOpaque(true);
        statusBadge.setBackground(new Color(0x3D, 0x26, 0x14));
        statusBadge.setForeground(new Color(0xFB, 0xBF, 0x24));
        statusBadge.setFont(new Font("Segoe UI", Font.BOLD, 12));
        statusBadge.setBorder(new EmptyBorder(4, 10, 4, 10));
        head.add(title, BorderLayout.WEST);
        head.add(statusBadge, BorderLayout.EAST);
        root.add(head);
        root.add(Box.createVerticalStrut(12));

        // Input card
        JPanel form = new JPanel(new GridBagLayout());
        form.setBackground(BG_CARD);
        form.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(BORDER_SUBTLE), new EmptyBorder(12, 14, 12, 14)));
        GridBagConstraints gc = new GridBagConstraints();
        gc.insets = new Insets(5, 6, 5, 6);
        gc.anchor = GridBagConstraints.WEST;

        serverIpField = new JTextField(initialServerIp == null || initialServerIp.isBlank() ? "127.0.0.1" : initialServerIp, 18);
        serverIpField.setBackground(BG_DARK);
        serverIpField.setForeground(TEXT_MAIN);
        serverIpField.setCaretColor(EMERALD);
        serverIpField.setFont(new Font("Consolas", Font.BOLD, 13));
        serverIpField.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(BORDER_SUBTLE), new EmptyBorder(5, 8, 5, 8)));

        tcpPortSpinner = makePortSpinner(initialTcpPort);
        webPortSpinner = makePortSpinner(initialWebPort);

        gc.gridx = 0; gc.gridy = 0; form.add(makeLbl("IP Máy 1 (Server):"), gc);
        gc.gridx = 1; gc.fill = GridBagConstraints.HORIZONTAL; gc.weightx = 1; form.add(serverIpField, gc);
        gc.gridx = 2; gc.fill = GridBagConstraints.NONE; gc.weightx = 0; form.add(makeLbl("Port TCP Máy 1:"), gc);
        gc.gridx = 3; form.add(tcpPortSpinner, gc);

        gc.gridx = 0; gc.gridy = 1; form.add(makeLbl("Port Web Máy 2:"), gc);
        gc.gridx = 1; form.add(webPortSpinner, gc);
        gc.gridx = 2; gc.gridwidth = 2;
        portHintLabel.setText("Trình duyệt máy 2 mở http://localhost:" + initialWebPort);
        portHintLabel.setForeground(TEXT_MUTED);
        webPortSpinner.addChangeListener(e -> portHintLabel.setText("Trình duyệt máy 2 mở http://localhost:" + webPortSpinner.getValue()));
        form.add(portHintLabel, gc);

        root.add(form);
        root.add(Box.createVerticalStrut(10));

        // Buttons
        JPanel actions = new JPanel(new FlowLayout(FlowLayout.LEFT, 8, 0));
        actions.setOpaque(false);
        connectBtn.addActionListener(e -> doConnect(true));
        disconnectBtn.addActionListener(e -> doDisconnect());
        openBrowserBtn.addActionListener(e -> openClientBrowser());
        disconnectBtn.setEnabled(false);
        openBrowserBtn.setEnabled(false);
        actions.add(connectBtn);
        actions.add(disconnectBtn);
        actions.add(openBrowserBtn);
        root.add(actions);
        root.add(Box.createVerticalStrut(10));

        infoLabel.setForeground(TEXT_MUTED);
        infoLabel.setFont(new Font("Segoe UI", Font.PLAIN, 12));
        root.add(infoLabel);
        add(root, BorderLayout.CENTER);

        heartbeatTimer = new javax.swing.Timer(5000, e -> checkHeartbeat());
        heartbeatTimer.start();

        addWindowListener(new WindowAdapter() {
            @Override public void windowClosing(WindowEvent e) {
                heartbeatTimer.stop();
                doDisconnect();
                dispose();
                System.exit(0);
            }
        });

        // If configured Server IP is already reachable right now, auto-connect!
        String initHost = serverIpField.getText().trim();
        if (!initHost.isEmpty() && ServerRuntime.probeTcp(initHost, initialTcpPort, 600)) {
            doConnect(false);
        }
    }

    static ClientLauncherGui launch(String serverIp, int tcpPort, String listenHost, int webPort, String originConfig) {
        if (GraphicsEnvironment.isHeadless()) return null;
        final ClientLauncherGui[] ref = new ClientLauncherGui[1];
        try {
            SwingUtilities.invokeAndWait(() -> {
                try { UIManager.setLookAndFeel(UIManager.getCrossPlatformLookAndFeelClassName()); } catch (Exception ignored) {}
                var gui = new ClientLauncherGui(serverIp, tcpPort, listenHost, webPort, originConfig);
                gui.setVisible(true);
                ref[0] = gui;
            });
        } catch (Exception ex) {
            System.err.println("Không mở được ClientLauncherGui: " + ex.getMessage());
        }
        return ref[0];
    }

    private void doConnect(boolean autoOpenBrowser) {
        if (gateway != null) return;
        String ip = ServerRuntime.extractBindIp(serverIpField.getText());
        int tcpPort = ((Number) tcpPortSpinner.getValue()).intValue();
        int webPort = ((Number) webPortSpinner.getValue()).intValue();

        if (!ServerRuntime.probeTcp(ip, tcpPort, 2000)) {
            JOptionPane.showMessageDialog(this,
                "Không kết nối được tới Máy 1 Server tại " + ip + ":" + tcpPort + ".\n"
                + "Vui lòng kiểm tra:\n"
                + "1. Máy 1 đã bấm 'Khởi Động Server' chưa?\n"
                + "2. Hai máy có cùng mạng Wi-Fi / LAN không?\n"
                + "3. Windows Firewall trên Máy 1 đã cho phép Java / cổng " + tcpPort + " chưa?",
                "Không thể kết nối Máy 1", JOptionPane.ERROR_MESSAGE);
            return;
        }
        try {
            List<String> lanIps = Main.detectLanIpv4();
            gateway = new WebGateway(listenHost, webPort, ip, tcpPort, originConfig, "web", lanIps);
            gateway.start();
            connectedServerIp = ip;
            connectedTcpPort = tcpPort;
            serverIpField.setEnabled(false);
            tcpPortSpinner.setEnabled(false);
            webPortSpinner.setEnabled(false);
            connectBtn.setEnabled(false);
            disconnectBtn.setEnabled(true);
            openBrowserBtn.setEnabled(true);
            statusBadge.setText(" ● ĐÃ KẾT NỐI TỚI " + ip + ":" + tcpPort + " ");
            statusBadge.setBackground(new Color(0x14, 0x45, 0x2B));
            statusBadge.setForeground(EMERALD);
            infoLabel.setText("Web Client đang chạy tại http://localhost:" + webPort + " → chuyển tiếp TCP tới Máy 1 (" + ip + ":" + tcpPort + ").");
            if (autoOpenBrowser) openClientBrowser();
        } catch (IOException ex) {
            JOptionPane.showMessageDialog(this, "Không mở được cổng Web " + webPort + ": " + ex.getMessage(),
                "Lỗi khởi động Client", JOptionPane.ERROR_MESSAGE);
        }
    }

    private void checkHeartbeat() {
        if (gateway == null || connectedServerIp == null) return;
        final String ip = connectedServerIp;
        final int port = connectedTcpPort;
        new Thread(() -> {
            boolean alive = ServerRuntime.probeTcp(ip, port, 1200);
            SwingUtilities.invokeLater(() -> {
                if (gateway == null) return;
                if (alive) {
                    statusBadge.setText(" ● ĐÃ KẾT NỐI TỚI " + ip + ":" + port + " ");
                    statusBadge.setBackground(new Color(0x14, 0x45, 0x2B));
                    statusBadge.setForeground(EMERALD);
                } else {
                    statusBadge.setText(" ● MẤT KẾT NỐI MÁY 1 (" + ip + ":" + port + ") ");
                    statusBadge.setBackground(new Color(0x4A, 0x1D, 0x1D));
                    statusBadge.setForeground(new Color(0xF8, 0x71, 0x71));
                    infoLabel.setText("Không liên lạc được với Máy 1! Hãy kiểm tra Máy 1 đã bật Server và chung mạng Wi-Fi chưa.");
                }
            });
        }, "clinic-client-heartbeat").start();
    }

    private void doDisconnect() {
        connectedServerIp = null;
        if (gateway != null) {
            try { gateway.close(); } catch (Exception ignored) {}
            gateway = null;
        }
        serverIpField.setEnabled(true);
        tcpPortSpinner.setEnabled(true);
        webPortSpinner.setEnabled(true);
        connectBtn.setEnabled(true);
        disconnectBtn.setEnabled(false);
        openBrowserBtn.setEnabled(false);
        statusBadge.setText(" ● ĐÃ NGẮT KẾT NỐI ");
        statusBadge.setBackground(new Color(0x4A, 0x1D, 0x1D));
        statusBadge.setForeground(new Color(0xF8, 0x71, 0x71));
        infoLabel.setText("Đã ngắt kết nối. Bạn có thể đổi IP Máy 1 và bấm Kết nối lại.");
    }

    private void openClientBrowser() {
        int webPort = ((Number) webPortSpinner.getValue()).intValue();
        try {
            if (Desktop.isDesktopSupported()) Desktop.getDesktop().browse(URI.create("http://localhost:" + webPort));
        } catch (Exception ex) {
            JOptionPane.showMessageDialog(this, "Không mở được trình duyệt: " + ex.getMessage(), "Lỗi", JOptionPane.ERROR_MESSAGE);
        }
    }

    private static JLabel makeLbl(String text) {
        JLabel l = new JLabel(text);
        l.setForeground(TEXT_MAIN);
        l.setFont(new Font("Segoe UI", Font.BOLD, 12));
        return l;
    }

    private static JSpinner makePortSpinner(int val) {
        JSpinner sp = new JSpinner(new SpinnerNumberModel(val, 1, 65535, 1));
        sp.setEditor(new JSpinner.NumberEditor(sp, "#"));
        sp.setPreferredSize(new Dimension(86, 28));
        JComponent ed = sp.getEditor();
        if (ed instanceof JSpinner.DefaultEditor de) {
            de.getTextField().setBackground(BG_DARK);
            de.getTextField().setForeground(TEXT_MAIN);
            de.getTextField().setCaretColor(EMERALD);
            de.getTextField().setFont(new Font("Consolas", Font.BOLD, 13));
        }
        return sp;
    }

    private static JButton makeBtn(String text, Color bg) {
        JButton b = new JButton(text);
        b.setBackground(bg);
        b.setForeground(Color.WHITE);
        b.setFocusPainted(false);
        b.setContentAreaFilled(true);
        b.setOpaque(true);
        b.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(BORDER_SUBTLE), new EmptyBorder(6, 12, 6, 12)));
        b.setFont(new Font("Segoe UI", Font.BOLD, 12));
        b.setCursor(Cursor.getPredefinedCursor(Cursor.HAND_CURSOR));
        return b;
    }
}
