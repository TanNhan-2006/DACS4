package com.clinicbook;

import com.google.gson.*;
import java.io.*;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;

final class Wire {
    static final Gson JSON = new GsonBuilder().serializeNulls().create();
    static final int LIMIT = 262144;

    record Request(String requestId, String action, JsonObject data) {}
    record Response(String requestId, boolean success, String code, String message, Object data) {}
    record Event(String type, String event) {}

    static String read(InputStream input) throws IOException {
        var bytes = new ByteArrayOutputStream();
        int next;
        while ((next = input.read()) != -1) {
            if (next == '\n') {
                return StandardCharsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(bytes.toByteArray())).toString();
            }
            if (bytes.size() == LIMIT) throw new IOException("Frame exceeds maximum");
            bytes.write(next);
        }
        if (bytes.size() != 0) throw new IOException("Unterminated frame");
        return null;
    }

    static void send(OutputStream output, Object value) throws IOException {
        byte[] bytes = (JSON.toJson(value) + "\n").getBytes(StandardCharsets.UTF_8);
        if (bytes.length > LIMIT + 1) throw new IOException("Frame exceeds maximum");
        output.write(bytes);
        output.flush();
    }

    static Response ok(String id, Object value) {
        return new Response(id, true, "OK", "Thành công", value);
    }

    static Response error(String id, String code, String message) {
        return new Response(id, false, code, message, null);
    }

    private Wire() {}
}
