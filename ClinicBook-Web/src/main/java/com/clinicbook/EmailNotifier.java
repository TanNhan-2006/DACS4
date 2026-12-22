package com.clinicbook;

import javax.net.ssl.SSLSocket;
import javax.net.ssl.SSLSocketFactory;
import java.io.*;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Lightweight zero-dependency async SMTP email notifier (optional).
 * Safe no-op when `smtp_host` is not configured in `clinic_settings`.
 */
final class EmailNotifier {
    private static final ExecutorService MAIL_POOL = Executors.newSingleThreadExecutor(r -> {
        Thread t = new Thread(r, "clinic-smtp-mailer");
        t.setDaemon(true);
        return t;
    });

    private EmailNotifier() {}

    static void sendAsync(Map<String, String> settings, String toEmail, String subject, String bodyText) {
        if (settings == null || toEmail == null || toEmail.isBlank() || !toEmail.contains("@")) return;
        String host = settings.getOrDefault("smtp_host", "").strip();
        if (host.isEmpty()) return;
        int port;
        try { port = Integer.parseInt(settings.getOrDefault("smtp_port", "587").strip()); }
        catch (NumberFormatException e) { port = 587; }
        String user = settings.getOrDefault("smtp_user", "").strip();
        String pass = settings.getOrDefault("smtp_password", "").strip();
        String from = settings.getOrDefault("smtp_from", user.isEmpty() ? "noreply@clinicbook.local" : user).strip();
        final int finalPort = port;
        MAIL_POOL.submit(() -> {
            try {
                dispatch(host, finalPort, user, pass, from, toEmail.strip(), subject, bodyText);
            } catch (Exception ex) {
                System.err.println("SMTP optional dispatch skipped: " + ex.getMessage());
            }
        });
    }

    private static void dispatch(String host, int port, String user, String pass,
                                 String from, String to, String subject, String bodyText) throws IOException {
        try (Socket plain = new Socket()) {
            plain.connect(new InetSocketAddress(host, port), 5000);
            plain.setSoTimeout(8000);
            Socket active = plain;
            if (port == 465) {
                active = ((SSLSocketFactory) SSLSocketFactory.getDefault()).createSocket(plain, host, port, true);
                ((SSLSocket) active).startHandshake();
            }
            var in = new BufferedReader(new InputStreamReader(active.getInputStream(), StandardCharsets.UTF_8));
            var out = new BufferedWriter(new OutputStreamWriter(active.getOutputStream(), StandardCharsets.UTF_8));
            readReply(in);
            cmd(out, in, "EHLO clinicbook.local");
            if (port == 587) {
                cmd(out, in, "STARTTLS");
                SSLSocket tls = (SSLSocket) ((SSLSocketFactory) SSLSocketFactory.getDefault()).createSocket(active, host, port, true);
                tls.startHandshake();
                in = new BufferedReader(new InputStreamReader(tls.getInputStream(), StandardCharsets.UTF_8));
                out = new BufferedWriter(new OutputStreamWriter(tls.getOutputStream(), StandardCharsets.UTF_8));
                cmd(out, in, "EHLO clinicbook.local");
            }
            if (!user.isEmpty() && !pass.isEmpty()) {
                cmd(out, in, "AUTH LOGIN");
                cmd(out, in, Base64.getEncoder().encodeToString(user.getBytes(StandardCharsets.UTF_8)));
                cmd(out, in, Base64.getEncoder().encodeToString(pass.getBytes(StandardCharsets.UTF_8)));
            }
            cmd(out, in, "MAIL FROM:<" + from + ">");
            cmd(out, in, "RCPT TO:<" + to + ">");
            cmd(out, in, "DATA");
            String encodedSubject = "=?UTF-8?B?" + Base64.getEncoder().encodeToString(subject.getBytes(StandardCharsets.UTF_8)) + "?=";
            out.write("From: ClinicBook <" + from + ">\r\n");
            out.write("To: <" + to + ">\r\n");
            out.write("Subject: " + encodedSubject + "\r\n");
            out.write("MIME-Version: 1.0\r\n");
            out.write("Content-Type: text/plain; charset=UTF-8\r\n\r\n");
            out.write(bodyText.replace("\r\n", "\n").replace("\n", "\r\n") + "\r\n.\r\n");
            out.flush();
            readReply(in);
            cmd(out, in, "QUIT");
        }
    }

    private static void cmd(BufferedWriter out, BufferedReader in, String line) throws IOException {
        out.write(line + "\r\n");
        out.flush();
        readReply(in);
    }

    private static void readReply(BufferedReader in) throws IOException {
        String line;
        while ((line = in.readLine()) != null) {
            if (line.length() < 4 || line.charAt(3) != '-') break;
        }
    }
}
