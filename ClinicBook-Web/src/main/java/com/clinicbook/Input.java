package com.clinicbook;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.google.gson.JsonPrimitive;
import java.nio.charset.StandardCharsets;
import java.time.*;
import java.util.Set;

final class Input {
    static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private final JsonObject data;

    Input(JsonObject data) { this.data = data == null ? new JsonObject() : data; }

    JsonObject raw() { return data; }

    boolean flag(String key) {
        var value = data.get(key);
        if (value == null || value.isJsonNull()) return false;
        if (value instanceof JsonPrimitive p && p.isBoolean()) return p.getAsBoolean();
        if (value instanceof JsonPrimitive p && p.isString()) {
            String s = p.getAsString().trim().toLowerCase();
            if ("true".equals(s) || "1".equals(s) || "on".equals(s)) return true;
            if ("false".equals(s) || "0".equals(s) || s.isEmpty()) return false;
        }
        throw invalid(key);
    }

    String optional(String key, int max) {
        var value = data.get(key);
        if (value == null || value.isJsonNull()) return null;
        if (!(value instanceof JsonPrimitive p) || !(p.isString() || p.isNumber())) throw invalid(key);
        String text = p.getAsString().trim();
        if (text.length() > max) throw invalid(key);
        return text.isEmpty() ? null : text;
    }

    String text(String key, int max) {
        String result = optional(key, max);
        if (result == null) throw invalid(key);
        return result;
    }

    String secret(boolean required) {
        return secretField("password", required);
    }

    String secretField(String key, boolean required) {
        var value = data.get(key);
        if (value == null || value.isJsonNull()) {
            if (!required) return null;
            throw invalid(key);
        }
        if (!(value instanceof JsonPrimitive p) || !p.isString()) throw invalid(key);
        String pass = p.getAsString();
        if (!required && pass.isEmpty()) return null;
        if (pass.isBlank() || pass.indexOf(0) >= 0 || pass.getBytes(StandardCharsets.UTF_8).length > 72) {
            throw invalid(key);
        }
        return pass;
    }

    Long optionalId(String key) {
        var v = data.get(key);
        if (v == null || v.isJsonNull()) return null;
        if (!(v instanceof JsonPrimitive p)) throw invalid(key);
        if (p.isString() && p.getAsString().isBlank()) return null;
        try {
            long n = Long.parseLong(p.getAsString().trim());
            if (n > 0) return n;
        } catch (NumberFormatException ignored) {}
        throw invalid(key);
    }

    long id(String key) {
        Long value = optionalId(key);
        if (value == null) throw invalid(key);
        return value;
    }

    Integer optionalInt(String key, int min, int max) {
        var v = data.get(key);
        if (v == null || v.isJsonNull()) return null;
        if (!(v instanceof JsonPrimitive p)) throw invalid(key);
        if (p.isString() && p.getAsString().isBlank()) return null;
        try {
            int n = Integer.parseInt(p.getAsString().trim());
            if (n >= min && n <= max) return n;
        } catch (NumberFormatException ignored) {}
        throw invalid(key);
    }

    int integer(String key, int min, int max) {
        Integer v = optionalInt(key, min, max);
        if (v == null) throw invalid(key);
        return v;
    }

    JsonArray array(String key) {
        var v = data.get(key);
        if (v == null || v.isJsonNull()) return new JsonArray();
        if (!v.isJsonArray()) throw invalid(key);
        return v.getAsJsonArray();
    }

    int version() {
        try {
            int version = Integer.parseInt(data.get("version").getAsString());
            if (version >= 0) return version;
        } catch (RuntimeException ignored) {}
        throw invalid("version");
    }

    LocalDate optionalDate(String key) {
        String value = optional(key, 10);
        if (value == null) return null;
        try {
            LocalDate result = LocalDate.parse(value);
            if (result.getYear() < 1000 || result.getYear() > 9998) throw invalid(key);
            return result;
        } catch (DateTimeException e) { throw invalid(key); }
    }

    LocalDate date(String key) {
        LocalDate date = optionalDate(key);
        if (date == null) throw invalid(key);
        return date;
    }

    LocalTime time(String key) {
        try { return LocalTime.parse(text(key, 8)); } catch (DateTimeException e) { throw invalid(key); }
    }

    String choice(String key, String... values) {
        String value = text(key, 32);
        if (!Set.of(values).contains(value)) throw invalid(key);
        return value;
    }

    static Fault invalid(String key) {
        return new Fault("VALIDATION_ERROR", "Giá trị không hợp lệ: " + key);
    }
}
