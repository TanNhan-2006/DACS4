package com.clinicbook;

import javax.swing.*;
import javax.swing.border.EmptyBorder;
import javax.swing.table.*;
import java.awt.*;
import java.awt.datatransfer.StringSelection;
import java.awt.event.*;
import java.net.URI;
import java.util.*;
import java.util.List;

/**
 * Native Java Swing Desktop Console for ClinicBook Server (Gói 1 + Gói 3).
 * Features live IP / Port configuration bar (Start / Stop / Re-bind on any real LAN IP) + Real-time Client/Log/Traffic Monitor.
 */
final class ServerMonitorGui extends JFrame {
    private static final Color BG_DARK = new Color(0x0F, 0x1A, 0x14);
    private static final Color BG_CARD = new Color(0x16, 0x26, 0x1D);
    private static final Color BG_SURFACE = new Color(0x1D, 0x31, 0x26);
    private static final Color BORDER_SUBTLE = new Color(0x2B, 0x47, 0x37);
    private static final Color TEXT_MAIN = new Color(0xEC, 0xF7, 0xEF);
    private static final Color TEXT_MUTED = new Color(0x9C, 0xB8, 0xA6);
    private static final Color EMERALD = new Color(0x34, 0xD3, 0x99);
    private static final Color EMERALD_DARK = new Color(0x1F, 0x5B, 0x3A);
    private static final Color BLUE = new Color(0x1D, 0x4E, 0xD8);
    private static final Color AMBER = new Color(0xFB, 0xBF, 0x24);
    private static final Color CORAL = new Color(0xF8, 0x71, 0x71);

    private final ServerRuntime runtime;

    private final JLabel statusBadge = new JLabel(" ● ĐANG HOẠT ĐỘNG ");
    private final JLabel modeBadge = new JLabel();
    private final JLabel uptimeLabel = new JLabel("Uptime: 00:00:00");
    private final JLabel dbLabel = new JLabel("MySQL: Đang kiểm tra...");

    // Top Network Config Strip (like reference screenshot: IP Lắng nghe + Port + Start + Stop + Open Browser)
    private final JComboBox<String> ipCombo;
    private final JButton refreshIpBtn = makeButton("Quét IP", BG_SURFACE);
    private final JSpinner tcpPortSpinner;
    private final JSpinner webPortSpinner;
    private final JButton startBtn = makeButton("Khởi Động Server", EMERALD_DARK);
    private final JButton stopBtn = makeButton("Dừng Server", new Color(0x99, 0x1B, 0x1B));
    private final JButton openWebBtn = makeButton("Mở Trình Duyệt", BLUE);
    private final JButton openTvBtn = makeButton("Bảng chờ TV", BG_SURFACE);
    private final JButton copyLanBtn = makeButton("Copy Link Máy 2", BG_SURFACE);

    private final JLabel networkLabel = new JLabel();
    private final JLabel kpiPeersVal = new JLabel("0 / 0");
    private final JLabel kpiReqsVal = new JLabel("0");
    private final JLabel kpiRateVal = new JLabel("100%");
    private final JLabel kpiLatencyVal = new JLabel("0 ms");

    private final DefaultTableModel peerModel;
    private final JTable peerTable;
    private final DefaultTableModel logModel;
    private final JTable logTable;
    private final JTextField logFilterField = new JTextField(18);
    private final JButton pauseBtn = makeButton("Tạm dừng nhận lệnh", new Color(0x78, 0x51, 0x14));
    private final JButton kickBtn = makeButton("Ngắt phiên (Kick)", new Color(0x7F, 0x26, 0x26));
    private final TrafficChartPanel chartPanel = new TrafficChartPanel();
    private final javax.swing.Timer refreshTimer;

    private ServerMonitorGui(ServerRuntime runtime, String initialBindIp, int initialTcpPort, int initialWebPort) {
        super("ClinicBook Server Console — Bảng Điều Khiển Client–Server (TCP + HTTP)");
        this.runtime = runtime;

        setDefaultCloseOperation(DO_NOTHING_ON_CLOSE);
        setSize(1220, 780);
        setMinimumSize(new Dimension(1020, 660));
        setLocationRelativeTo(null);
        getContentPane().setBackground(BG_DARK);
        setLayout(new BorderLayout(10, 10));

        // Build editable IP selector populated with 0.0.0.0 + real detected LAN IPv4s + 127.0.0.1
        List<String> ipChoices = new ArrayList<>();
        ipChoices.add("0.0.0.0 (Mọi card mạng - 2 Laptop / ĐT)");
        for (String lan : Main.detectLanIpv4()) {
            ipChoices.add(lan + " (Mạng LAN / Wi-Fi)");
        }
        ipChoices.add("127.0.0.1 (Chỉ máy cục bộ)");
        String cleanInit = ServerRuntime.extractBindIp(initialBindIp);
        String selectedItem = ipChoices.stream().filter(it -> it.startsWith(cleanInit + " ") || it.equals(cleanInit)).findFirst().orElse(cleanInit);
        if (!ipChoices.contains(selectedItem)) ipChoices.add(0, selectedItem);

        ipCombo = new JComboBox<>(ipChoices.toArray(new String[0]));
        ipCombo.setEditable(true);
        ipCombo.setSelectedItem(selectedItem);
        ipCombo.setPreferredSize(new Dimension(305, 32));
        ipCombo.setFont(new Font("Consolas", Font.BOLD, 12));
        ipCombo.setBackground(BG_DARK);
        ipCombo.setForeground(TEXT_MAIN);
        ipCombo.setRenderer(new DefaultListCellRenderer() {
            @Override
            public Component getListCellRendererComponent(JList<?> list, Object value, int index, boolean isSelected, boolean cellHasFocus) {
                JLabel l = (JLabel) super.getListCellRendererComponent(list, value, index, isSelected, cellHasFocus);
                l.setBackground(isSelected ? EMERALD_DARK : BG_DARK);
                l.setForeground(isSelected ? Color.WHITE : TEXT_MAIN);
                l.setBorder(new EmptyBorder(4, 8, 4, 8));
                l.setFont(new Font("Consolas", Font.BOLD, 12));
                return l;
            }
        });
        Component editorComp = ipCombo.getEditor().getEditorComponent();
        if (editorComp instanceof JTextField tf) {
            tf.setBackground(BG_DARK);
            tf.setForeground(TEXT_MAIN);
            tf.setDisabledTextColor(TEXT_MUTED);
            tf.setCaretColor(EMERALD);
            tf.setBorder(new EmptyBorder(4, 8, 4, 8));
            tf.setCaretPosition(0);
        }

        tcpPortSpinner = makePortSpinner(initialTcpPort > 0 ? initialTcpPort : 5000);
        webPortSpinner = makePortSpinner(initialWebPort > 0 ? initialWebPort : 8080);

        JPanel north = new JPanel();
        north.setLayout(new BoxLayout(north, BoxLayout.Y_AXIS));
        north.setBackground(BG_DARK);
        north.setBorder(new EmptyBorder(12, 14, 4, 14));
        north.add(buildHeaderBar());
        north.add(Box.createVerticalStrut(8));
        north.add(buildBindConfigBar());
        north.add(Box.createVerticalStrut(8));
        north.add(buildToolsBar());
        north.add(Box.createVerticalStrut(10));
        north.add(buildKpiRow());
        add(north, BorderLayout.NORTH);

        // Peers Table (Top Left) + Live Traffic Chart (Top Right)
        peerModel = new DefaultTableModel(
            new String[]{"Peer ID", "IP nguồn", "Tài khoản", "Vai trò", "Lệnh gần nhất", "Số lệnh", "Kết nối lúc"}, 0
        ) { @Override public boolean isCellEditable(int r, int c) { return false; } };
        peerTable = styleTable(new JTable(peerModel));
        peerTable.setSelectionMode(ListSelectionModel.SINGLE_SELECTION);
        peerTable.getColumnModel().getColumn(0).setPreferredWidth(62);
        peerTable.getColumnModel().getColumn(1).setPreferredWidth(115);
        peerTable.getColumnModel().getColumn(2).setPreferredWidth(120);
        peerTable.getColumnModel().getColumn(3).setPreferredWidth(110);
        peerTable.getColumnModel().getColumn(4).setPreferredWidth(145);
        peerTable.getColumnModel().getColumn(5).setPreferredWidth(65);
        peerTable.getColumnModel().getColumn(6).setPreferredWidth(85);

        JPanel peerCard = makeCard("Client & Phiên người dùng đang kết nối (TCP Socket)", new JScrollPane(peerTable));
        JPanel chartCard = makeCard("Biểu đồ lưu lượng Request (12 mốc × 10 giây)", chartPanel);

        JSplitPane topSplit = new JSplitPane(JSplitPane.HORIZONTAL_SPLIT, peerCard, chartCard);
        topSplit.setResizeWeight(0.64);
        topSplit.setBorder(null);
        topSplit.setBackground(BG_DARK);
        topSplit.setDividerSize(6);

        // Live Request Log Table (Bottom)
        logModel = new DefaultTableModel(
            new String[]{"Thời gian", "IP nguồn", "Tài khoản", "Vai trò", "Action", "Kết quả", "ms", "Chi tiết"}, 0
        ) { @Override public boolean isCellEditable(int r, int c) { return false; } };
        logTable = styleTable(new JTable(logModel));
        logTable.getColumnModel().getColumn(0).setPreferredWidth(75);
        logTable.getColumnModel().getColumn(1).setPreferredWidth(110);
        logTable.getColumnModel().getColumn(2).setPreferredWidth(105);
        logTable.getColumnModel().getColumn(3).setPreferredWidth(95);
        logTable.getColumnModel().getColumn(4).setPreferredWidth(165);
        logTable.getColumnModel().getColumn(5).setPreferredWidth(95);
        logTable.getColumnModel().getColumn(6).setPreferredWidth(52);
        logTable.getColumnModel().getColumn(7).setPreferredWidth(350);
        logTable.getColumnModel().getColumn(5).setCellRenderer(new StatusCellRenderer());

        JPanel logHeaderExtra = new JPanel(new FlowLayout(FlowLayout.RIGHT, 8, 0));
        logHeaderExtra.setOpaque(false);
        JLabel filterLbl = new JLabel("Lọc log:");
        filterLbl.setForeground(TEXT_MUTED);
        filterLbl.setFont(new Font("Segoe UI", Font.PLAIN, 12));
        logFilterField.setBackground(BG_DARK);
        logFilterField.setForeground(TEXT_MAIN);
        logFilterField.setCaretColor(EMERALD);
        logFilterField.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(BORDER_SUBTLE), new EmptyBorder(3, 7, 3, 7)));
        JButton clearLogBtn = makeButton("Xóa log", BG_SURFACE);
        clearLogBtn.addActionListener(e -> { runtime.monitor().clearLogs(); refreshNow(false); });
        logHeaderExtra.add(filterLbl);
        logHeaderExtra.add(logFilterField);
        logHeaderExtra.add(clearLogBtn);

        JPanel logCard = makeCard("Nhật ký gói tin TCP / API thời gian thực", new JScrollPane(logTable), logHeaderExtra);

        JSplitPane mainSplit = new JSplitPane(JSplitPane.VERTICAL_SPLIT, topSplit, logCard);
        mainSplit.setResizeWeight(0.46);
        mainSplit.setBorder(new EmptyBorder(4, 14, 14, 14));
        mainSplit.setBackground(BG_DARK);
        mainSplit.setDividerSize(7);
        add(mainSplit, BorderLayout.CENTER);

        addWindowListener(new WindowAdapter() {
            @Override public void windowClosing(WindowEvent e) {
                Object[] opts = {"Ẩn cửa sổ (Server vẫn chạy)", "Dừng hẳn & Thoát", "Hủy"};
                int choice = JOptionPane.showOptionDialog(ServerMonitorGui.this,
                    "Bạn muốn ẩn giao diện giám sát hay dừng toàn bộ máy chủ ClinicBook?",
                    "ClinicBook Server Console", JOptionPane.YES_NO_CANCEL_OPTION,
                    JOptionPane.QUESTION_MESSAGE, null, opts, opts[0]);
                if (choice == 0) setVisible(false);
                else if (choice == 1) exitCompletely();
            }
        });

        refreshTimer = new javax.swing.Timer(1000, e -> refreshNow(false));
        refreshTimer.start();
        refreshNow(true);
    }

    static ServerMonitorGui launch(ServerRuntime runtime, String initialBindIp, int initialTcpPort, int initialWebPort) {
        if (GraphicsEnvironment.isHeadless()) return null;
        final ServerMonitorGui[] ref = new ServerMonitorGui[1];
        try {
            SwingUtilities.invokeAndWait(() -> {
                try { UIManager.setLookAndFeel(UIManager.getCrossPlatformLookAndFeelClassName()); } catch (Exception ignored) {}
                var gui = new ServerMonitorGui(runtime, initialBindIp, initialTcpPort, initialWebPort);
                gui.setVisible(true);
                ref[0] = gui;
            });
        } catch (Exception ex) {
            System.err.println("Không thể mở giao diện Swing Server Monitor: " + ex.getMessage());
        }
        return ref[0];
    }

    private JPanel buildHeaderBar() {
        JPanel bar = new JPanel(new BorderLayout(12, 0));
        bar.setBackground(BG_CARD);
        bar.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(BORDER_SUBTLE), new EmptyBorder(10, 14, 10, 14)));

        JPanel left = new JPanel(new FlowLayout(FlowLayout.LEFT, 10, 0));
        left.setOpaque(false);
        JLabel title = new JLabel("+ ClinicBook Server Console");
        title.setForeground(TEXT_MAIN);
        title.setFont(new Font("Segoe UI", Font.BOLD, 17));
        modeBadge.setOpaque(true);
        modeBadge.setBackground(BG_SURFACE);
        modeBadge.setForeground(TEXT_MAIN);
        modeBadge.setFont(new Font("Consolas", Font.BOLD, 12));
        modeBadge.setBorder(new EmptyBorder(3, 8, 3, 8));
        left.add(title);
        left.add(modeBadge);

        JPanel right = new JPanel(new FlowLayout(FlowLayout.RIGHT, 12, 0));
        right.setOpaque(false);
        dbLabel.setForeground(EMERALD);
        dbLabel.setFont(new Font("Segoe UI", Font.BOLD, 12));
        uptimeLabel.setForeground(TEXT_MUTED);
        uptimeLabel.setFont(new Font("Consolas", Font.BOLD, 12));
        statusBadge.setOpaque(true);
        statusBadge.setBackground(new Color(0x14, 0x45, 0x2B));
        statusBadge.setForeground(EMERALD);
        statusBadge.setFont(new Font("Segoe UI", Font.BOLD, 12));
        statusBadge.setBorder(new EmptyBorder(4, 10, 4, 10));
        right.add(dbLabel);
        right.add(uptimeLabel);
        right.add(statusBadge);

        bar.add(left, BorderLayout.WEST);
        bar.add(right, BorderLayout.EAST);
        return bar;
    }

    /** Top Configuration Strip: IP Lắng nghe (chọn hoặc nhập IP mạng thật) + Port TCP + Port Web + Khởi Động + Dừng + Mở Trình Duyệt */
    private JPanel buildBindConfigBar() {
        JPanel bar = new JPanel(new FlowLayout(FlowLayout.LEFT, 8, 4));
        bar.setBackground(BG_CARD);
        bar.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(BORDER_SUBTLE), new EmptyBorder(6, 10, 6, 10)));

        JLabel ipLbl = new JLabel("IP Lắng nghe:");
        ipLbl.setForeground(TEXT_MAIN);
        ipLbl.setFont(new Font("Segoe UI", Font.BOLD, 12));

        JLabel tcpLbl = new JLabel("Port TCP:");
        tcpLbl.setForeground(TEXT_MAIN);
        tcpLbl.setFont(new Font("Segoe UI", Font.BOLD, 12));

        JLabel webLbl = new JLabel("Port Web:");
        webLbl.setForeground(TEXT_MAIN);
        webLbl.setFont(new Font("Segoe UI", Font.BOLD, 12));

        refreshIpBtn.addActionListener(e -> reloadIpChoices(String.valueOf(ipCombo.getEditor().getItem())));
        startBtn.addActionListener(e -> handleStartServer());
        stopBtn.addActionListener(e -> handleStopServer());
        openWebBtn.addActionListener(e -> openBrowser(runtime.preferredBrowserUrl()));

        bar.add(ipLbl);
        bar.add(ipCombo);
        bar.add(refreshIpBtn);
        bar.add(tcpLbl);
        bar.add(tcpPortSpinner);
        if (!"tcp".equals(runtime.mode())) {
            bar.add(webLbl);
            bar.add(webPortSpinner);
        }
        bar.add(startBtn);
        bar.add(stopBtn);
        if (!"tcp".equals(runtime.mode())) {
            bar.add(openWebBtn);
        }
        return bar;
    }

    private JPanel buildToolsBar() {
        JPanel bar = new JPanel(new BorderLayout(10, 0));
        bar.setBackground(BG_CARD);
        bar.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(BORDER_SUBTLE), new EmptyBorder(7, 14, 7, 14)));

        networkLabel.setForeground(EMERALD);
        networkLabel.setFont(new Font("Consolas", Font.BOLD, 12));
        bar.add(networkLabel, BorderLayout.WEST);

        JPanel btns = new JPanel(new FlowLayout(FlowLayout.RIGHT, 6, 0));
        btns.setOpaque(false);

        openTvBtn.addActionListener(e -> openBrowser(runtime.preferredBrowserUrl() + "/#tv-queue"));
        copyLanBtn.addActionListener(e -> {
            String c2 = runtime.preferredClient2Url();
            String target = "tcp".equals(runtime.mode())
                ? (runtime.activeBindIp() + ":" + runtime.activeTcpPort())
                : (c2 != null ? c2 : runtime.preferredBrowserUrl());
            Toolkit.getDefaultToolkit().getSystemClipboard().setContents(new StringSelection(target), null);
            JOptionPane.showMessageDialog(this, "Đã sao chép địa chỉ: " + target, "Sao chép thành công", JOptionPane.INFORMATION_MESSAGE);
        });
        JButton pingDbBtn = makeButton("Ping MySQL", BG_SURFACE);
        pingDbBtn.addActionListener(e -> refreshNow(true));
        pauseBtn.addActionListener(e -> {
            if (!runtime.isRunning()) return;
            runtime.monitor().togglePaused();
            refreshNow(false);
        });
        kickBtn.addActionListener(e -> kickSelectedPeer());

        if (!"tcp".equals(runtime.mode())) btns.add(openTvBtn);
        btns.add(copyLanBtn);
        btns.add(pingDbBtn);
        btns.add(pauseBtn);
        btns.add(kickBtn);
        bar.add(btns, BorderLayout.EAST);
        return bar;
    }

    private void handleStartServer() {
        if (runtime.isRunning()) return;
        String chosenIp = String.valueOf(ipCombo.getEditor().getItem());
        int tcpPort = ((Number) tcpPortSpinner.getValue()).intValue();
        int webPort = ((Number) webPortSpinner.getValue()).intValue();
        try {
            runtime.start(chosenIp, tcpPort, webPort);
            refreshNow(true);
        } catch (Exception ex) {
            JOptionPane.showMessageDialog(this,
                "Không thể khởi động Server tại " + ServerRuntime.extractBindIp(chosenIp) + ":\n" + ex.getMessage()
                + "\n\nGợi ý: Hãy chọn '0.0.0.0' hoặc đúng IP Wi-Fi đang có trên máy này, và kiểm tra cổng chưa bị chiếm.",
                "Lỗi khởi động Server", JOptionPane.ERROR_MESSAGE);
        }
    }

    private void handleStopServer() {
        if (!runtime.isRunning()) return;
        runtime.stop();
        reloadIpChoices(String.valueOf(ipCombo.getEditor().getItem()));
        refreshNow(false);
    }

    private void reloadIpChoices(String preferredRaw) {
        String cleanPref = ServerRuntime.extractBindIp(preferredRaw);
        List<String> choices = new ArrayList<>();
        choices.add("0.0.0.0 (Mọi card mạng - 2 Laptop / ĐT)");
        for (String lan : Main.detectLanIpv4()) {
            choices.add(lan + " (Mạng LAN / Wi-Fi)");
        }
        choices.add("127.0.0.1 (Chỉ máy cục bộ)");
        String matched = choices.stream().filter(it -> it.startsWith(cleanPref + " ") || it.equals(cleanPref)).findFirst().orElse(cleanPref);
        if (!choices.contains(matched) && !matched.isBlank()) choices.add(0, matched);
        ipCombo.setModel(new DefaultComboBoxModel<>(choices.toArray(new String[0])));
        ipCombo.setSelectedItem(matched);
        Component ed = ipCombo.getEditor().getEditorComponent();
        if (ed instanceof JTextField tf) tf.setCaretPosition(0);
    }

    private JPanel buildKpiRow() {
        JPanel row = new JPanel(new GridLayout(1, 4, 10, 0));
        row.setOpaque(false);
        row.add(makeKpi("TCP Kết nối / Đã đăng nhập", kpiPeersVal, EMERALD));
        row.add(makeKpi("Tổng yêu cầu đã xử lý", kpiReqsVal, TEXT_MAIN));
        row.add(makeKpi("Tỉ lệ xử lý thành công", kpiRateVal, EMERALD));
        row.add(makeKpi("Độ trễ trung bình", kpiLatencyVal, AMBER));
        return row;
    }

    private JPanel makeKpi(String title, JLabel val, Color accent) {
        JPanel p = new JPanel(new BorderLayout(0, 4));
        p.setBackground(BG_CARD);
        p.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(BORDER_SUBTLE), new EmptyBorder(10, 12, 10, 12)));
        JLabel t = new JLabel(title);
        t.setForeground(TEXT_MUTED);
        t.setFont(new Font("Segoe UI", Font.PLAIN, 12));
        val.setForeground(accent);
        val.setFont(new Font("Segoe UI", Font.BOLD, 21));
        p.add(t, BorderLayout.NORTH);
        p.add(val, BorderLayout.CENTER);
        return p;
    }

    private JPanel makeCard(String title, Component body) { return makeCard(title, body, null); }

    private JPanel makeCard(String title, Component body, Component headerRight) {
        JPanel card = new JPanel(new BorderLayout(0, 6));
        card.setBackground(BG_CARD);
        card.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(BORDER_SUBTLE), new EmptyBorder(8, 10, 10, 10)));
        JPanel head = new JPanel(new BorderLayout());
        head.setOpaque(false);
        JLabel lbl = new JLabel(title);
        lbl.setForeground(TEXT_MAIN);
        lbl.setFont(new Font("Segoe UI", Font.BOLD, 13));
        head.add(lbl, BorderLayout.WEST);
        if (headerRight != null) head.add(headerRight, BorderLayout.EAST);
        card.add(head, BorderLayout.NORTH);
        if (body instanceof JScrollPane sp) {
            sp.getViewport().setBackground(BG_DARK);
            sp.setBorder(BorderFactory.createLineBorder(BORDER_SUBTLE));
        }
        card.add(body, BorderLayout.CENTER);
        return card;
    }

    private static JSpinner makePortSpinner(int val) {
        JSpinner sp = new JSpinner(new SpinnerNumberModel(val, 1, 65535, 1));
        sp.setEditor(new JSpinner.NumberEditor(sp, "#"));
        sp.setPreferredSize(new Dimension(78, 30));
        if (sp.getEditor() instanceof JSpinner.DefaultEditor de) {
            de.getTextField().setBackground(BG_DARK);
            de.getTextField().setForeground(TEXT_MAIN);
            de.getTextField().setDisabledTextColor(TEXT_MUTED);
            de.getTextField().setCaretColor(EMERALD);
            de.getTextField().setFont(new Font("Consolas", Font.BOLD, 12));
        }
        return sp;
    }

    private static JTable styleTable(JTable t) {
        t.setBackground(BG_DARK);
        t.setForeground(TEXT_MAIN);
        t.setGridColor(BORDER_SUBTLE);
        t.setRowHeight(25);
        t.setSelectionBackground(EMERALD_DARK);
        t.setSelectionForeground(Color.WHITE);
        t.setFont(new Font("Consolas", Font.PLAIN, 12));
        JTableHeader h = t.getTableHeader();
        h.setBackground(BG_SURFACE);
        h.setForeground(TEXT_MAIN);
        h.setFont(new Font("Segoe UI", Font.BOLD, 12));
        h.setReorderingAllowed(false);
        h.setOpaque(true);
        h.setDefaultRenderer(new DefaultTableCellRenderer() {
            @Override
            public Component getTableCellRendererComponent(JTable table, Object value, boolean isSelected, boolean hasFocus, int row, int column) {
                JLabel lbl = (JLabel) super.getTableCellRendererComponent(table, value, isSelected, hasFocus, row, column);
                lbl.setBackground(BG_SURFACE);
                lbl.setForeground(TEXT_MAIN);
                lbl.setFont(new Font("Segoe UI", Font.BOLD, 12));
                lbl.setBorder(BorderFactory.createCompoundBorder(
                    BorderFactory.createMatteBorder(0, 0, 1, 1, BORDER_SUBTLE), new EmptyBorder(5, 8, 5, 8)));
                lbl.setHorizontalAlignment(SwingConstants.LEFT);
                lbl.setOpaque(true);
                return lbl;
            }
        });
        return t;
    }

    private static JButton makeButton(String text, Color bg) {
        JButton b = new JButton(text) {
            @Override
            public void setEnabled(boolean enabled) {
                super.setEnabled(enabled);
                setBackground(enabled ? bg : new Color(0x23, 0x33, 0x2A));
                setForeground(enabled ? Color.WHITE : new Color(0x75, 0x8F, 0x7F));
            }
        };
        b.setBackground(bg);
        b.setForeground(Color.WHITE);
        b.setFocusPainted(false);
        b.setContentAreaFilled(true);
        b.setOpaque(true);
        b.setBorderPainted(true);
        b.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(BORDER_SUBTLE), new EmptyBorder(6, 12, 6, 12)));
        b.setFont(new Font("Segoe UI", Font.BOLD, 12));
        b.setCursor(Cursor.getPredefinedCursor(Cursor.HAND_CURSOR));
        return b;
    }

    private void kickSelectedPeer() {
        if (!runtime.isRunning() || runtime.tcpServer() == null) return;
        int row = peerTable.getSelectedRow();
        if (row < 0) {
            JOptionPane.showMessageDialog(this, "Vui lòng chọn 1 dòng Client trong bảng để ngắt phiên.", "Chưa chọn phiên", JOptionPane.WARNING_MESSAGE);
            return;
        }
        long peerId = Long.parseLong(String.valueOf(peerModel.getValueAt(row, 0)));
        String uname = String.valueOf(peerModel.getValueAt(row, 2));
        boolean kicked = runtime.tcpServer().kickPeer(peerId, null, "Ngắt kết nối từ Server Console");
        if (kicked) {
            JOptionPane.showMessageDialog(this, "Đã ngắt kết nối Peer #" + peerId + " (" + uname + ").", "Đã ngắt phiên", JOptionPane.INFORMATION_MESSAGE);
        } else {
            JOptionPane.showMessageDialog(this, "Phiên #" + peerId + " đã đóng trước đó.", "Thông báo", JOptionPane.INFORMATION_MESSAGE);
        }
        refreshNow(false);
    }

    private void openBrowser(String url) {
        try {
            if (Desktop.isDesktopSupported()) Desktop.getDesktop().browse(URI.create(url));
        } catch (Exception ex) {
            JOptionPane.showMessageDialog(this, "Không mở được trình duyệt: " + ex.getMessage(), "Lỗi", JOptionPane.ERROR_MESSAGE);
        }
    }

    private void exitCompletely() {
        refreshTimer.stop();
        dispose();
        new Thread(() -> {
            runtime.close();
            System.exit(0);
        }, "clinic-gui-shutdown").start();
    }

    @SuppressWarnings("unchecked")
    private void refreshNow(boolean forceDb) {
        boolean isRun = runtime.isRunning();
        ServerMonitor mon = runtime.monitor();
        Map<String, Object> snap = mon.snapshot(runtime.tcpServer(), runtime.db(), -1L, forceDb);
        boolean paused = Boolean.TRUE.equals(snap.get("paused"));

        // Enable IP/Port editing ONLY when Server is stopped; disable while running (just like reference screenshot!)
        ipCombo.setEnabled(!isRun);
        refreshIpBtn.setEnabled(!isRun);
        tcpPortSpinner.setEnabled(!isRun);
        webPortSpinner.setEnabled(!isRun && !"tcp".equals(runtime.mode()));
        startBtn.setEnabled(!isRun);
        stopBtn.setEnabled(isRun);
        openWebBtn.setEnabled(isRun && !"tcp".equals(runtime.mode()));
        openTvBtn.setEnabled(isRun && !"tcp".equals(runtime.mode()));
        copyLanBtn.setEnabled(isRun);
        pauseBtn.setEnabled(isRun);
        kickBtn.setEnabled(isRun);

        if (!isRun) {
            statusBadge.setText(" ● TRẠNG THÁI: ĐÃ DỪNG ");
            statusBadge.setBackground(new Color(0x4A, 0x1D, 0x1D));
            statusBadge.setForeground(CORAL);
        } else if (paused) {
            statusBadge.setText(" ⏸ TẠM CHẶN YÊU CẦU ");
            statusBadge.setBackground(new Color(0x4A, 0x34, 0x0E));
            statusBadge.setForeground(AMBER);
        } else {
            String portInfo = "tcp".equals(runtime.mode())
                ? ("TCP " + runtime.activeTcpPort())
                : ("TCP " + runtime.activeTcpPort() + " · WEB " + runtime.activeWebPort());
            statusBadge.setText(" ● ĐANG CHẠY (" + portInfo + ") ");
            statusBadge.setBackground(new Color(0x14, 0x45, 0x2B));
            statusBadge.setForeground(EMERALD);
        }
        pauseBtn.setText(paused ? "Mở lại nhận lệnh" : "Tạm dừng nhận lệnh");

        modeBadge.setText("tcp".equals(runtime.mode()) ? " MODE: 2 MÁY (TCP SERVER) " : " MODE: 1 MÁY (ALL-IN-ONE) ");
        uptimeLabel.setText("Uptime: " + (isRun ? ServerMonitor.formatUptime(((Number) snap.get("uptimeSeconds")).longValue()) : "00:00:00"));

        boolean dbOk = Boolean.TRUE.equals(snap.get("dbOk"));
        long dbMs = ((Number) snap.get("dbLatencyMs")).longValue();
        dbLabel.setText(dbOk ? ("MySQL: OK (" + dbMs + " ms)") : "MySQL: MẤT KẾT NỐI!");
        dbLabel.setForeground(dbOk ? EMERALD : CORAL);

        if (!isRun) {
            networkLabel.setText("Server đang dừng — Hãy chọn/nhập IP Lắng nghe & Port rồi bấm '▶ Khởi Động Server'.");
            networkLabel.setForeground(AMBER);
        } else if ("tcp".equals(runtime.mode())) {
            networkLabel.setText("TCP Máy 1 đang nghe: " + runtime.activeBindIp() + ":" + runtime.activeTcpPort()
                + "  •  Máy 2 nhập IP này vào Client để kết nối!");
            networkLabel.setForeground(EMERALD);
        } else {
            String c2 = runtime.preferredClient2Url();
            if (c2 == null) {
                networkLabel.setText("Chỉ máy cục bộ: " + runtime.preferredBrowserUrl() + "  •  Chọn 0.0.0.0 để Máy 2 truy cập");
                networkLabel.setForeground(AMBER);
            } else {
                networkLabel.setText("Link Máy 2 / Điện thoại: " + c2 + "   •   TCP: " + runtime.activeBindIp() + ":" + runtime.activeTcpPort());
                networkLabel.setForeground(EMERALD);
            }
        }

        kpiPeersVal.setText(snap.get("activePeers") + " / " + snap.get("authenticatedPeers") + " user");
        kpiReqsVal.setText(String.valueOf(snap.get("totalRequests")));
        kpiRateVal.setText(snap.get("successRate") + "%");
        kpiLatencyVal.setText(snap.get("avgLatencyMs") + " ms");

        Long selectedPeerId = null;
        int selRow = peerTable.getSelectedRow();
        if (selRow >= 0 && selRow < peerModel.getRowCount()) {
            try { selectedPeerId = Long.parseLong(String.valueOf(peerModel.getValueAt(selRow, 0))); } catch (Exception ignored) {}
        }
        peerModel.setRowCount(0);
        int restoreIdx = -1;
        List<Map<String, Object>> peers = (List<Map<String, Object>>) snap.get("peers");
        for (int i = 0; i < peers.size(); i++) {
            Map<String, Object> p = peers.get(i);
            peerModel.addRow(new Object[]{
                p.get("peerId"), p.get("clientIp"), p.get("username"), p.get("role"),
                p.get("lastAction"), p.get("requestCount"), p.get("connectedAt")
            });
            if (selectedPeerId != null && selectedPeerId.equals(((Number) p.get("peerId")).longValue())) restoreIdx = i;
        }
        if (restoreIdx >= 0) peerTable.setRowSelectionInterval(restoreIdx, restoreIdx);

        String q = logFilterField.getText().trim().toLowerCase();
        logModel.setRowCount(0);
        List<Map<String, Object>> logs = (List<Map<String, Object>>) snap.get("logs");
        for (Map<String, Object> l : logs) {
            if (!q.isEmpty()) {
                String hay = (l.get("clientIp") + " " + l.get("username") + " " + l.get("role") + " "
                    + l.get("action") + " " + l.get("code") + " " + l.get("detail")).toLowerCase();
                if (!hay.contains(q)) continue;
            }
            boolean ok = Boolean.TRUE.equals(l.get("success"));
            logModel.addRow(new Object[]{
                l.get("time"), l.get("clientIp"), l.get("username"), l.get("role"),
                l.get("action"), ok ? "OK" : String.valueOf(l.get("code")),
                l.get("durationMs"), l.get("detail")
            });
        }

        chartPanel.setData((List<Map<String, Object>>) snap.get("traffic"));
    }

    private static final class StatusCellRenderer extends DefaultTableCellRenderer {
        @Override
        public Component getTableCellRendererComponent(JTable t, Object v, boolean sel, boolean foc, int r, int c) {
            Component comp = super.getTableCellRendererComponent(t, v, sel, foc, r, c);
            String s = String.valueOf(v);
            if (!sel) {
                comp.setBackground(BG_DARK);
                comp.setForeground("OK".equals(s) ? EMERALD : CORAL);
            }
            setHorizontalAlignment(SwingConstants.CENTER);
            return comp;
        }
    }

    private static final class TrafficChartPanel extends JPanel {
        private List<Map<String, Object>> data = List.of();

        TrafficChartPanel() {
            setBackground(BG_DARK);
            setBorder(BorderFactory.createLineBorder(BORDER_SUBTLE));
        }

        void setData(List<Map<String, Object>> next) {
            this.data = next == null ? List.of() : next;
            repaint();
        }

        @Override
        protected void paintComponent(Graphics g) {
            super.paintComponent(g);
            Graphics2D g2 = (Graphics2D) g.create();
            g2.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
            int w = getWidth(), h = getHeight();
            int padL = 34, padR = 12, padT = 22, padB = 28;
            int plotW = Math.max(40, w - padL - padR);
            int plotH = Math.max(40, h - padT - padB);

            int peak = 4;
            for (var d : data) peak = Math.max(peak, ((Number) d.get("total")).intValue());

            g2.setFont(new Font("Consolas", Font.PLAIN, 10));
            for (int i = 0; i <= 4; i++) {
                int y = padT + (int) Math.round(plotH * (1.0 - i / 4.0));
                g2.setColor(BORDER_SUBTLE);
                g2.drawLine(padL, y, w - padR, y);
                g2.setColor(TEXT_MUTED);
                g2.drawString(String.valueOf((int) Math.round(peak * i / 4.0)), 6, y + 4);
            }

            if (!data.isEmpty()) {
                double step = (double) plotW / data.size();
                int barW = Math.max(8, Math.min(24, (int) (step * 0.56)));
                for (int i = 0; i < data.size(); i++) {
                    var d = data.get(i);
                    int ok = ((Number) d.get("ok")).intValue();
                    int err = ((Number) d.get("err")).intValue();
                    int total = ok + err;
                    int x = padL + (int) Math.round(step * i + (step - barW) / 2.0);
                    int hOk = (int) Math.round((ok / (double) peak) * plotH);
                    int hErr = (int) Math.round((err / (double) peak) * plotH);
                    if (ok > 0) {
                        g2.setColor(EMERALD);
                        g2.fillRoundRect(x, padT + plotH - hOk, barW, Math.max(3, hOk), 4, 4);
                    }
                    if (err > 0) {
                        g2.setColor(CORAL);
                        g2.fillRoundRect(x, padT + plotH - hOk - hErr, barW, Math.max(3, hErr), 4, 4);
                    }
                    if (total > 0) {
                        g2.setColor(TEXT_MAIN);
                        g2.drawString(String.valueOf(total), x + 2, padT + plotH - hOk - hErr - 3);
                    }
                    if (i % 3 == 0 || i == data.size() - 1) {
                        String lbl = String.valueOf(d.get("label"));
                        if (lbl.length() >= 8) lbl = lbl.substring(3, 8);
                        g2.setColor(TEXT_MUTED);
                        g2.drawString(lbl, x - 4, h - 10);
                    }
                }
            }
            g2.setColor(EMERALD); g2.fillRect(padL, 6, 9, 9);
            g2.setColor(TEXT_MUTED); g2.drawString("OK", padL + 13, 14);
            g2.setColor(CORAL); g2.fillRect(padL + 40, 6, 9, 9);
            g2.setColor(TEXT_MUTED); g2.drawString("Lỗi", padL + 53, 14);
            g2.dispose();
        }
    }
}
