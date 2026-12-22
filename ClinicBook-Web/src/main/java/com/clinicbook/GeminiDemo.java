package com.clinicbook;

import com.google.gson.JsonObject;
import com.google.gson.JsonParseException;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.net.HttpURLConnection;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.Semaphore;

final class GeminiDemo {
    static final String DEFAULT_MODEL = "gemini-3.5-flash-lite";
    private static final URI HOST = URI.create("https://generativelanguage.googleapis.com/");
    private static final List<Sample> SAMPLES = List.of(
        new Sample("cough", "Ho và rát họng", "Ho khan, rát họng khi nuốt, đôi lúc mệt.", "Từ tối hôm qua.", null, null),
        new Sample("headache", "Đau đầu sau giờ làm", "Nhức đầu nhẹ sau khi nhìn màn hình lâu.", "Thỉnh thoảng trong ba ngày gần đây.",
            "Chưa dùng thuốc cho triệu chứng này.", null),
        new Sample("stomach", "Đầy bụng sau bữa ăn", "Cảm thấy đầy bụng sau bữa tối.", "Khoảng hai giờ sau khi ăn.", null,
            "Chưa ghi nhận dị ứng.")
    );
    private final String apiKey;
    private final String model;
    private final URI endpoint;
    private final Semaphore capacity = new Semaphore(2);

    record Sample(String id, String title, String symptoms, String onset, String medications, String allergies) {
        Map<String, String> fields() {
            var fields = new LinkedHashMap<String, String>();
            fields.put("symptoms", symptoms);
            fields.put("onset", onset);
            fields.put("medications", medications);
            fields.put("allergies", allergies);
            return fields;
        }
    }
    record Catalog(boolean configured, String model, List<Sample> samples) {}

    GeminiDemo(String apiKey, String model) {
        this(apiKey, model, HOST);
    }

    GeminiDemo(String apiKey, String model, URI host) {
        this.apiKey = apiKey.strip();
        this.model = model.isBlank() ? DEFAULT_MODEL : model.strip();
        if (!this.model.matches("gemini-[a-z0-9.-]{2,75}")) {
            throw new IllegalArgumentException("CLINIC_GEMINI_MODEL không hợp lệ.");
        }
        this.endpoint = host.resolve("/v1beta/models/" + this.model + ":generateContent");
    }

    Catalog catalog() { return new Catalog(!apiKey.isEmpty(), model, SAMPLES); }

    OpenAiIntake.Draft run(String sampleId) {
        var sample = SAMPLES.stream().filter(s -> s.id().equals(sampleId)).findFirst()
            .orElseThrow(() -> new Fault("INVALID_SAMPLE", "Hãy chọn một ca giả lập có sẵn."));
        if (apiKey.isEmpty()) throw new Fault("AI_NOT_CONFIGURED", "Hãy cấu hình GEMINI_API_KEY trên máy chủ.");
        if (!capacity.tryAcquire()) throw new Fault("AI_BUSY", "Gemini đang xử lý ca mẫu khác. Hãy thử lại.");
        try {
            // Request values come exclusively from the fixed demo catalog.
            var source = sample.fields();
            return OpenAiIntake.verify(extract(post(source)), source);
        } finally {
            capacity.release();
        }
    }

    private JsonObject post(Map<String,String> source) {
        try {
            return postTo(endpoint, source);
        } catch (Fault f) {
            if (("AI_MODEL".equals(f.code) || "AI_OVERLOADED".equals(f.code)) && !DEFAULT_MODEL.equals(this.model)) {
                return postTo(HOST.resolve("/v1beta/models/" + DEFAULT_MODEL + ":generateContent"), source);
            }
            throw f;
        }
    }

    private JsonObject postTo(URI targetEndpoint, Map<String,String> source) {
        var properties = new LinkedHashMap<String,Object>();
        for (String key : source.keySet()) properties.put(key, Map.of("type", List.of("string", "null")));
        var schema = Map.of("type", "object", "required", List.copyOf(source.keySet()),
            "additionalProperties", false, "properties", properties);
        var payload = Map.of(
            "systemInstruction", content("""
                Đây là bài mô phỏng trích dẫn. Mỗi trường chỉ trả một đoạn nguyên văn, tối đa 240 ký tự,
                từ trường nguồn tương ứng hoặc null nếu trống. Không thêm nhận định hoặc lời khuyên.
                """),
            "contents", List.of(content(Wire.JSON.toJson(source))),
            "generationConfig", Map.of("responseMimeType", "application/json", "responseJsonSchema", schema,
                "maxOutputTokens", 1024));
        HttpURLConnection connection = null;
        try {
            connection = (HttpURLConnection) targetEndpoint.toURL().openConnection();
            connection.setInstanceFollowRedirects(false);
            connection.setConnectTimeout(4_000);
            connection.setReadTimeout(16_000);
            connection.setRequestMethod("POST");
            connection.setRequestProperty("x-goog-api-key", apiKey);
            connection.setRequestProperty("Content-Type", "application/json");
            connection.setDoOutput(true);
            byte[] body = Wire.JSON.toJson(payload).getBytes(StandardCharsets.UTF_8);
            connection.setFixedLengthStreamingMode(body.length);
            try (var stream = connection.getOutputStream()) { stream.write(body); }
            int status = connection.getResponseCode();
            switch (status) {
                case 400 -> throw new Fault("AI_REQUEST", "Gemini từ chối yêu cầu. Kiểm tra khóa và cấu hình mô hình.");
                case 401, 403 -> throw new Fault("AI_AUTH", "Gemini từ chối khóa API hoặc quyền truy cập.");
                case 404 -> throw new Fault("AI_MODEL", "Mô hình Gemini không khả dụng với khóa này.");
                case 429 -> throw new Fault("AI_LIMIT", "Gemini đang giới hạn yêu cầu hoặc đã hết hạn mức.");
                case 500, 503, 504 -> throw new Fault("AI_OVERLOADED", "Mô hình Gemini đang quá tải tạm thời.");
                default -> { if (status < 200 || status >= 300) throw unavailable(); }
            }
            try (var stream = connection.getInputStream()) {
                byte[] response = stream.readNBytes(Wire.LIMIT + 1);
                if (response.length > Wire.LIMIT) throw unavailable();
                return JsonParser.parseString(new String(response, StandardCharsets.UTF_8)).getAsJsonObject();
            }
        } catch (IOException | JsonParseException | IllegalStateException e) {
            throw unavailable();
        } finally {
            if (connection != null) connection.disconnect();
        }
    }

    private static Map<String,Object> content(String text) {
        return Map.of("parts", List.of(Map.of("text", text)));
    }

    private static JsonObject extract(JsonObject response) {
        try {
            var candidate = response.getAsJsonArray("candidates").get(0).getAsJsonObject();
            if (!"STOP".equals(candidate.get("finishReason").getAsString())) throw unavailable();
            var text = new StringBuilder();
            for (var element : candidate.getAsJsonObject("content").getAsJsonArray("parts")) {
                var part = element.getAsJsonObject();
                if (part.has("text") && !(part.has("thought") && part.get("thought").getAsBoolean())) {
                    text.append(part.get("text").getAsString());
                }
            }
            return JsonParser.parseString(text.toString()).getAsJsonObject();
        } catch (JsonParseException | IllegalStateException | NullPointerException | IndexOutOfBoundsException e) {
            throw unavailable();
        }
    }

    private static Fault unavailable() {
        return new Fault("AI_UNAVAILABLE", "Gemini chưa trả về bản nháp phù hợp. Hãy thử lại sau.");
    }
}
