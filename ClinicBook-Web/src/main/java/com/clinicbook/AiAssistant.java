package com.clinicbook;

import com.google.gson.*;
import java.io.IOException;
import java.net.HttpURLConnection;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.*;
import java.util.concurrent.Semaphore;
import static com.clinicbook.ClinicService.*;
import static com.clinicbook.Database.*;

final class AiAssistant {
    private static final String DEFAULT_GEMINI_MODEL = "gemini-3.5-flash-lite";
    private static final String DEFAULT_OPENAI_MODEL = "gpt-4.1-mini";
    private static final URI GEMINI_HOST = URI.create("https://generativelanguage.googleapis.com/");
    private static final URI OPENAI_CHAT = URI.create("https://api.openai.com/v1/chat/completions");
    private static final Set<String> SECRET_KEYS = Set.of("gemini_api_key", "openai_api_key", "smtp_password");

    private final String envGeminiKey;
    private final String envGeminiModel;
    private final String envOpenAiKey;
    private final String envOpenAiModel;
    private final Semaphore capacity = new Semaphore(4);

    AiAssistant(String envGeminiKey, String envGeminiModel, String envOpenAiKey, String envOpenAiModel) {
        this.envGeminiKey = clean(envGeminiKey);
        this.envGeminiModel = clean(envGeminiModel);
        this.envOpenAiKey = clean(envOpenAiKey);
        this.envOpenAiModel = clean(envOpenAiModel);
    }

    static boolean isSecretKey(String key) {
        return SECRET_KEYS.contains(key);
    }

    static String maskSecret(String value) {
        if (value == null || value.isBlank()) return "(Chưa nhập)";
        String s = value.strip();
        if (s.length() <= 8) return "••••••••";
        return s.substring(0, 4) + "••••••••" + s.substring(s.length() - 4);
    }

    record ResolvedConfig(String provider, String apiKey, String model, String source) {}

    ResolvedConfig resolveConfig(Map<String, String> settings) {
        String pref = clean(settings.getOrDefault("ai_provider", "auto")).toLowerCase(Locale.ROOT);
        String dbGemini = clean(settings.get("gemini_api_key"));
        String dbOpenAi = clean(settings.get("openai_api_key"));
        String dbModel = clean(settings.get("ai_model"));
        // Upgrade legacy deprecated default automatically
        if ("gemini-2.5-flash".equals(dbModel)) dbModel = DEFAULT_GEMINI_MODEL;

        String gemKey = !dbGemini.isEmpty() ? dbGemini : envGeminiKey;
        String gemSource = !dbGemini.isEmpty() ? "admin_settings" : (!envGeminiKey.isEmpty() ? "env_local" : "none");
        String oaiKey = !dbOpenAi.isEmpty() ? dbOpenAi : envOpenAiKey;
        String oaiSource = !dbOpenAi.isEmpty() ? "admin_settings" : (!envOpenAiKey.isEmpty() ? "env_local" : "none");

        boolean gemLooksValid = !gemKey.isEmpty();
        boolean oaiLooksValid = !oaiKey.isEmpty();

        if ("openai".equals(pref) && oaiLooksValid) {
            String m = dbModel.startsWith("gpt-") || dbModel.startsWith("o") ? dbModel
                : (!envOpenAiModel.isEmpty() ? envOpenAiModel : DEFAULT_OPENAI_MODEL);
            return new ResolvedConfig("openai", oaiKey, m, oaiSource);
        }
        if ("gemini".equals(pref) && gemLooksValid) {
            String m = dbModel.startsWith("gemini-") ? dbModel
                : (!envGeminiModel.isEmpty() ? envGeminiModel : DEFAULT_GEMINI_MODEL);
            return new ResolvedConfig("gemini", gemKey, m, gemSource);
        }
        // Auto mode: support both Google AI Studio keys (AIza... and AQ....) and OpenAI keys (sk-...)
        if (gemLooksValid) {
            String m = dbModel.startsWith("gemini-") ? dbModel
                : (!envGeminiModel.isEmpty() ? envGeminiModel : DEFAULT_GEMINI_MODEL);
            return new ResolvedConfig("gemini", gemKey, m, gemSource);
        }
        if (oaiLooksValid) {
            String m = dbModel.startsWith("gpt-") || dbModel.startsWith("o") ? dbModel
                : (!envOpenAiModel.isEmpty() ? envOpenAiModel : DEFAULT_OPENAI_MODEL);
            return new ResolvedConfig("openai", oaiKey, m, oaiSource);
        }
        return new ResolvedConfig("none", "", "local-kb", "none");
    }

    boolean isConfigured(Connection c) throws SQLException {
        return !resolveConfig(allSettings(c)).apiKey().isEmpty();
    }

    OpenAiIntake.Draft summarizeIntake(Database db, AppointmentIntake.Fields fields) throws SQLException {
        var settings = db.read(AiAssistant::allSettings);
        var cfg = resolveConfig(settings);
        if (cfg.apiKey().isEmpty()) {
            throw new Fault("AI_NOT_CONFIGURED", "Chưa cấu hình API Key AI (Gemini/OpenAI) trên máy chủ.");
        }
        var source = new LinkedHashMap<String, String>();
        source.put("symptoms", fields.symptoms());
        source.put("onset", fields.onset());
        source.put("medications", fields.medications());
        source.put("allergies", fields.allergies());
        if ("openai".equals(cfg.provider())) {
            return new OpenAiIntake(cfg.apiKey(), cfg.model()).summarize(fields);
        }
        if (!capacity.tryAcquire()) {
            throw new Fault("AI_BUSY", "Trợ lý AI đang xử lý yêu cầu khác. Hãy thử lại sau ít giây.");
        }
        try {
            String system = """
                Tạo nháp trích dẫn cho bác sĩ từ phiếu tự khai JSON.
                Với mỗi khóa (symptoms, onset, medications, allergies), trả về một đoạn nguyên văn nằm trong chuỗi gốc tương ứng (tối đa 240 ký tự) hoặc null nếu trống.
                KHÔNG bịa đặt, không sửa chữ, không chẩn đoán. Chỉ trả về đúng JSON object gồm 4 khóa đó.
                """;
            var properties = new LinkedHashMap<String, Object>();
            for (String k : source.keySet()) properties.put(k, Map.of("type", List.of("string", "null")));
            var schema = Map.of("type", "object", "required", List.copyOf(source.keySet()),
                "additionalProperties", false, "properties", properties);
            String primary = cfg.model().matches("gemini-[a-z0-9.-]{2,75}") ? cfg.model() : DEFAULT_GEMINI_MODEL;
            List<String> candidates = new ArrayList<>();
            candidates.add(primary);
            for (String fb : List.of("gemini-3.5-flash-lite", "gemini-3.5-flash", "gemini-2.5-flash-lite")) {
                if (!candidates.contains(fb)) candidates.add(fb);
            }
            Fault lastFault = null;
            for (String candidate : candidates) {
                try {
                    JsonObject jsonOut = callGeminiStructured(cfg.apiKey(), candidate, system, Wire.JSON.toJson(source), schema);
                    return OpenAiIntake.verify(jsonOut, source);
                } catch (Fault f) {
                    lastFault = f;
                    if (!"AI_MODEL".equals(f.code) && !"AI_OVERLOADED".equals(f.code)) throw f;
                }
            }
            throw lastFault != null ? lastFault : new Fault("AI_UNAVAILABLE", "Chưa tạo được bản nháp AI.");
        } finally {
            capacity.release();
        }
    }

    private JsonObject callGeminiStructured(String apiKey, String safeModel, String system, String userJson, Map<String, Object> schema) {
        URI endpoint = GEMINI_HOST.resolve("/v1beta/models/" + safeModel + ":generateContent");
        var payload = Map.of(
            "systemInstruction", Map.of("parts", List.of(Map.of("text", system))),
            "contents", List.of(Map.of("role", "user", "parts", List.of(Map.of("text", userJson)))),
            "generationConfig", Map.of("responseMimeType", "application/json", "responseJsonSchema", schema, "maxOutputTokens", 1024)
        );
        HttpURLConnection conn = null;
        try {
            conn = (HttpURLConnection) endpoint.toURL().openConnection();
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(5_000);
            conn.setReadTimeout(16_000);
            conn.setRequestMethod("POST");
            conn.setRequestProperty("x-goog-api-key", apiKey);
            conn.setRequestProperty("Content-Type", "application/json");
            conn.setDoOutput(true);
            byte[] body = Wire.JSON.toJson(payload).getBytes(StandardCharsets.UTF_8);
            conn.setFixedLengthStreamingMode(body.length);
            try (var out = conn.getOutputStream()) { out.write(body); }
            int status = conn.getResponseCode();
            if (status == 400 || status == 401 || status == 403) throw new Fault("AI_AUTH", "Gemini từ chối API Key (HTTP " + status + ").");
            if (status == 404) throw new Fault("AI_MODEL", "Mô hình '" + safeModel + "' không khả dụng.");
            if (status == 429) throw new Fault("AI_LIMIT", "Gemini đang giới hạn hạn mức (HTTP 429).");
            if (status == 500 || status == 503 || status == 504) throw new Fault("AI_OVERLOADED", "Mô hình quá tải tạm thời.");
            if (status < 200 || status >= 300) throw new Fault("AI_UNAVAILABLE", "Lỗi HTTP " + status);
            try (var in = conn.getInputStream()) {
                byte[] resp = in.readNBytes(Wire.LIMIT + 1);
                if (resp.length > Wire.LIMIT) throw new Fault("AI_UNAVAILABLE", "Phản hồi AI quá dài.");
                JsonObject root = JsonParser.parseString(new String(resp, StandardCharsets.UTF_8)).getAsJsonObject();
                var parts = root.getAsJsonArray("candidates").get(0).getAsJsonObject()
                    .getAsJsonObject("content").getAsJsonArray("parts");
                StringBuilder text = new StringBuilder();
                for (var el : parts) {
                    var p = el.getAsJsonObject();
                    if (p.has("text") && !(p.has("thought") && p.get("thought").getAsBoolean())) {
                        text.append(p.get("text").getAsString());
                    }
                }
                return JsonParser.parseString(text.toString()).getAsJsonObject();
            }
        } catch (Fault f) {
            throw f;
        } catch (IOException | JsonParseException | IllegalStateException | NullPointerException | IndexOutOfBoundsException e) {
            throw new Fault("AI_UNAVAILABLE", "Không tạo được bản nháp từ AI.");
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    Map<String, Object> status(Connection c) throws SQLException {
        var settings = allSettings(c);
        var cfg = resolveConfig(settings);
        boolean configured = !cfg.apiKey().isEmpty();
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("configured", configured);
        out.put("hasKey", configured);
        out.put("formatWarning", false);
        out.put("provider", cfg.provider());
        out.put("model", cfg.model());
        out.put("source", cfg.source());
        return out;
    }

    Map<String, Object> chat(Database db, Input in, User user) throws SQLException {
        String message = in.text("message", 1500);
        JsonArray history = in.array("history");

        var snapshot = db.read(c -> loadClinicContext(c, user));
        @SuppressWarnings("unchecked")
        Map<String, String> settings = (Map<String, String>) snapshot.get("settings");
        String clinicPrompt = (String) snapshot.get("prompt");
        ResolvedConfig cfg = resolveConfig(settings);

        if (cfg.apiKey().isEmpty()) {
            String fallback = localKnowledgeReply(message, snapshot, false, null);
            return resultPayload(fallback, "offline", "clinicbook-kb", false, true, null);
        }

        if (!capacity.tryAcquire()) {
            throw new Fault("AI_BUSY", "Trợ lý AI đang phục vụ lượt hỏi khác. Vui lòng thử lại sau vài giây.");
        }
        try {
            if ("openai".equals(cfg.provider())) {
                String reply = callOpenAi(cfg.apiKey(), cfg.model(), clinicPrompt, history, message);
                return resultPayload(reply, cfg.provider(), cfg.model(), true, false, null);
            } else {
                GeminiReply gr = callGeminiWithFallback(cfg.apiKey(), cfg.model(), clinicPrompt, history, message);
                return resultPayload(gr.text(), cfg.provider(), gr.model(), true, false, null);
            }
        } catch (Fault f) {
            // Never break the chat UX if user hasn't entered a valid API key yet: return live DB reply + clear API key guidance
            String fallback = localKnowledgeReply(message, snapshot, true, f.getMessage());
            return resultPayload(fallback, cfg.provider() + "_fallback", cfg.model(), false, true, f.getMessage());
        } finally {
            capacity.release();
        }
    }

    private static Map<String, Object> resultPayload(String reply, String provider, String model,
                                                     boolean liveAi, boolean needsApiKey, String warning) {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("reply", reply);
        map.put("provider", provider);
        map.put("model", model);
        map.put("liveAi", liveAi);
        map.put("needsApiKey", needsApiKey);
        if (warning != null) map.put("warning", warning);
        return map;
    }

    private Map<String, Object> loadClinicContext(Connection c, User user) throws SQLException {
        var settings = allSettings(c);
        var specialties = rows(c, "SELECT name, description FROM specialties WHERE is_active ORDER BY name");
        var doctors = rows(c, """
            SELECT d.full_name, d.degree, d.experience_years, d.consultation_fee, d.bio,
                   s.name AS specialty_name,
                   COALESCE(ROUND(AVG(r.rating), 1), 0) AS avg_rating,
                   (SELECT MIN(ds.work_date) FROM doctor_schedules ds
                    WHERE ds.doctor_id = d.id AND ds.is_active AND ds.work_date >= CURRENT_DATE) AS next_work_date
            FROM doctors d
            JOIN specialties s ON s.id = d.specialty_id
            LEFT JOIN doctor_reviews r ON r.doctor_id = d.id
            WHERE d.is_active AND s.is_active
            GROUP BY d.id, d.full_name, d.degree, d.experience_years, d.consultation_fee, d.bio, s.name
            ORDER BY s.name, d.full_name""");
        var labTests = rows(c, "SELECT name, price, unit, reference_range FROM lab_tests WHERE is_active ORDER BY name LIMIT 25");

        StringBuilder sb = new StringBuilder();
        sb.append("Bạn là Trợ lý AI chính thức của ").append(settings.getOrDefault("clinic_name", "Phòng khám Đa khoa ClinicBook")).append(".\n");
        sb.append("Nhiệm vụ: Trả lời thân thiện, chính xác, ngắn gọn bằng tiếng Việt về lịch khám, bác sĩ, chuyên khoa, chi phí, xét nghiệm, giờ làm việc và gợi ý chuyên khoa phù hợp theo triệu chứng.\n");
        sb.append("Quy tắc an toàn bắt buộc:\n");
        sb.append("1. CHỈ sử dụng tên bác sĩ, giá khám, giờ làm việc có trong dữ liệu phòng khám bên dưới. Không bịa đặt.\n");
        sb.append("2. Khi người dùng hỏi về triệu chứng bệnh, hãy gợi ý chuyên khoa & bác sĩ phù hợp tại phòng khám và luôn nhắc rằng thông tin chỉ mang tính tham khảo, cần bác sĩ thăm khám trực tiếp (hoặc gọi cấp cứu 115 nếu có dấu hiệu nguy hiểm như khó thở, đau ngực dữ dội, ngất).\n");
        sb.append("3. Không kê đơn thuốc liều lượng cụ thể.\n\n");
        sb.append("=== THÔNG TIN PHÒNG KHÁM ===\n");
        sb.append("- Tên: ").append(settings.getOrDefault("clinic_name", "Phòng khám Đa khoa ClinicBook")).append('\n');
        sb.append("- Địa chỉ: ").append(settings.getOrDefault("clinic_address", "")).append('\n');
        sb.append("- Hotline: ").append(settings.getOrDefault("clinic_phone", "")).append('\n');
        sb.append("- Giờ làm việc: ").append(settings.getOrDefault("working_hours", "07:30 - 17:30")).append('\n');
        sb.append("- Thời lượng mỗi khung giờ khám: ").append(settings.getOrDefault("slot_duration_minutes", "30")).append(" phút\n");
        sb.append("- Thanh toán hỗ trợ: Tiền mặt, Chuyển khoản VietQR (").append(settings.getOrDefault("bank_code", "VCB")).append("), Thẻ POS, BHYT.\n");
        if (user != null) {
            sb.append("- Người đang hỏi: ").append(user.displayName()).append(" (Vai trò: ").append(user.role()).append(")\n");
        }
        sb.append("\n=== CHUYÊN KHOA ===\n");
        for (var sp : specialties) {
            sb.append("- ").append(sp.get("name"));
            if (sp.get("description") != null) sb.append(": ").append(sp.get("description"));
            sb.append('\n');
        }
        sb.append("\n=== ĐỘI NGŨ BÁC SĨ & PHÍ KHÁM ===\n");
        for (var d : doctors) {
            sb.append("- ").append(Objects.toString(d.get("degree"), "BS")).append(" ")
              .append(d.get("full_name")).append(" | Khoa: ").append(d.get("specialty_name"))
              .append(" | KN: ").append(d.get("experience_years")).append(" năm")
              .append(" | Giá khám: ").append(String.format("%,d", ((Number) d.get("consultation_fee")).longValue())).append("đ")
              .append(" | Đánh giá: ").append(d.get("avg_rating")).append("★");
            if (d.get("next_work_date") != null) sb.append(" | Lịch gần nhất: ").append(d.get("next_work_date"));
            sb.append('\n');
        }
        sb.append("\n=== DỊCH VỤ XÉT NGHIỆM ===\n");
        for (var lt : labTests) {
            sb.append("- ").append(lt.get("name")).append(": ")
              .append(String.format("%,d", ((Number) lt.get("price")).longValue())).append("đ\n");
        }

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("settings", settings);
        out.put("specialties", specialties);
        out.put("doctors", doctors);
        out.put("labTests", labTests);
        out.put("prompt", sb.toString());
        return out;
    }

    private record GeminiReply(String text, String model) {}

    private GeminiReply callGeminiWithFallback(String apiKey, String model, String systemPrompt, JsonArray history, String message) {
        String primary = model.matches("gemini-[a-z0-9.-]{2,75}") ? model : DEFAULT_GEMINI_MODEL;
        List<String> candidates = new ArrayList<>();
        candidates.add(primary);
        for (String fb : List.of("gemini-3.5-flash-lite", "gemini-3.5-flash", "gemini-2.5-flash-lite", "gemini-flash-latest")) {
            if (!candidates.contains(fb)) candidates.add(fb);
        }
        Fault lastFault = null;
        for (String candidate : candidates) {
            try {
                return new GeminiReply(callGeminiOnce(apiKey, candidate, systemPrompt, history, message), candidate);
            } catch (Fault f) {
                lastFault = f;
                // Only fail over on model-not-found (404) or overloaded/transient unavailable (503/500)
                if (!"AI_MODEL".equals(f.code) && !"AI_OVERLOADED".equals(f.code)) {
                    throw f;
                }
            }
        }
        throw lastFault != null ? lastFault : new Fault("AI_UNAVAILABLE", "Gemini hiện đang quá tải.");
    }

    private String callGeminiOnce(String apiKey, String safeModel, String systemPrompt, JsonArray history, String message) {
        URI endpoint = GEMINI_HOST.resolve("/v1beta/models/" + safeModel + ":generateContent");

        List<Map<String, Object>> contents = new ArrayList<>();
        int start = Math.max(0, history.size() - 8);
        for (int i = start; i < history.size(); i++) {
            if (!history.get(i).isJsonObject()) continue;
            JsonObject h = history.get(i).getAsJsonObject();
            String role = h.has("role") && "assistant".equals(h.get("role").getAsString()) ? "model" : "user";
            String txt = h.has("text") ? h.get("text").getAsString().trim() : "";
            if (!txt.isEmpty()) {
                contents.add(Map.of("role", role, "parts", List.of(Map.of("text", txt.substring(0, Math.min(txt.length(), 1000))))));
            }
        }
        contents.add(Map.of("role", "user", "parts", List.of(Map.of("text", message))));

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("systemInstruction", Map.of("parts", List.of(Map.of("text", systemPrompt))));
        payload.put("contents", contents);
        payload.put("generationConfig", Map.of("temperature", 0.4, "maxOutputTokens", 900));

        HttpURLConnection conn = null;
        try {
            conn = (HttpURLConnection) endpoint.toURL().openConnection();
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(5_000);
            conn.setReadTimeout(16_000);
            conn.setRequestMethod("POST");
            conn.setRequestProperty("x-goog-api-key", apiKey);
            conn.setRequestProperty("Content-Type", "application/json");
            conn.setDoOutput(true);
            byte[] body = Wire.JSON.toJson(payload).getBytes(StandardCharsets.UTF_8);
            conn.setFixedLengthStreamingMode(body.length);
            try (var out = conn.getOutputStream()) { out.write(body); }

            int status = conn.getResponseCode();
            if (status == 400) throw new Fault("AI_AUTH", "Khóa Gemini API chưa hợp lệ (HTTP 400). Vui lòng kiểm tra lại khóa tại aistudio.google.com/apikey.");
            if (status == 401 || status == 403) throw new Fault("AI_AUTH", "Gemini từ chối API Key (HTTP " + status + "). Vui lòng kiểm tra lại khóa tại aistudio.google.com/apikey.");
            if (status == 404) throw new Fault("AI_MODEL", "Mô hình '" + safeModel + "' không khả dụng (HTTP 404). Hãy đổi sang 'gemini-3.5-flash-lite'.");
            if (status == 429) throw new Fault("AI_LIMIT", "Gemini API đã vượt hạn mức miễn phí tạm thời (HTTP 429). Vui lòng thử lại sau 1 phút.");
            if (status == 500 || status == 503 || status == 504) throw new Fault("AI_OVERLOADED", "Mô hình '" + safeModel + "' đang quá tải tạm thời (HTTP " + status + ").");
            if (status < 200 || status >= 300) throw new Fault("AI_UNAVAILABLE", "Gemini API phản hồi lỗi HTTP " + status + ".");

            try (var in = conn.getInputStream()) {
                byte[] resp = in.readNBytes(Wire.LIMIT + 1);
                if (resp.length > Wire.LIMIT) throw new Fault("AI_UNAVAILABLE", "Phản hồi AI quá dài.");
                JsonObject root = JsonParser.parseString(new String(resp, StandardCharsets.UTF_8)).getAsJsonObject();
                var parts = root.getAsJsonArray("candidates").get(0).getAsJsonObject()
                    .getAsJsonObject("content").getAsJsonArray("parts");
                StringBuilder reply = new StringBuilder();
                for (var el : parts) {
                    var p = el.getAsJsonObject();
                    if (p.has("text") && !(p.has("thought") && p.get("thought").getAsBoolean())) {
                        reply.append(p.get("text").getAsString());
                    }
                }
                String text = reply.toString().trim();
                if (text.isEmpty()) throw new Fault("AI_UNAVAILABLE", "Gemini không trả về nội dung.");
                return text;
            }
        } catch (Fault f) {
            throw f;
        } catch (IOException | JsonParseException | IllegalStateException | NullPointerException | IndexOutOfBoundsException e) {
            throw new Fault("AI_UNAVAILABLE", "Không kết nối được tới máy chủ Gemini (" + e.getClass().getSimpleName() + ").");
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private String callOpenAi(String apiKey, String model, String systemPrompt, JsonArray history, String message) {
        String safeModel = model.isBlank() ? DEFAULT_OPENAI_MODEL : model;
        List<Map<String, String>> messages = new ArrayList<>();
        messages.add(Map.of("role", "system", "content", systemPrompt));
        int start = Math.max(0, history.size() - 8);
        for (int i = start; i < history.size(); i++) {
            if (!history.get(i).isJsonObject()) continue;
            JsonObject h = history.get(i).getAsJsonObject();
            String role = h.has("role") && "assistant".equals(h.get("role").getAsString()) ? "assistant" : "user";
            String txt = h.has("text") ? h.get("text").getAsString().trim() : "";
            if (!txt.isEmpty()) {
                messages.add(Map.of("role", role, "content", txt.substring(0, Math.min(txt.length(), 1000))));
            }
        }
        messages.add(Map.of("role", "user", "content", message));

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("model", safeModel);
        payload.put("messages", messages);
        payload.put("temperature", 0.4);
        payload.put("max_tokens", 900);

        HttpURLConnection conn = null;
        try {
            conn = (HttpURLConnection) OPENAI_CHAT.toURL().openConnection();
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(5_000);
            conn.setReadTimeout(16_000);
            conn.setRequestMethod("POST");
            conn.setRequestProperty("Authorization", "Bearer " + apiKey);
            conn.setRequestProperty("Content-Type", "application/json");
            conn.setDoOutput(true);
            byte[] body = Wire.JSON.toJson(payload).getBytes(StandardCharsets.UTF_8);
            conn.setFixedLengthStreamingMode(body.length);
            try (var out = conn.getOutputStream()) { out.write(body); }

            int status = conn.getResponseCode();
            if (status == 401 || status == 403) throw new Fault("AI_AUTH", "OpenAI từ chối API Key (HTTP " + status + "). Vui lòng kiểm tra khóa 'sk-...' của bạn.");
            if (status == 429) throw new Fault("AI_LIMIT", "OpenAI API đã vượt hạn mức hoặc hết credit (HTTP 429).");
            if (status < 200 || status >= 300) throw new Fault("AI_UNAVAILABLE", "OpenAI API phản hồi lỗi HTTP " + status + ".");

            try (var in = conn.getInputStream()) {
                byte[] resp = in.readNBytes(Wire.LIMIT + 1);
                if (resp.length > Wire.LIMIT) throw new Fault("AI_UNAVAILABLE", "Phản hồi AI quá dài.");
                JsonObject root = JsonParser.parseString(new String(resp, StandardCharsets.UTF_8)).getAsJsonObject();
                String text = root.getAsJsonArray("choices").get(0).getAsJsonObject()
                    .getAsJsonObject("message").get("content").getAsString().trim();
                if (text.isEmpty()) throw new Fault("AI_UNAVAILABLE", "OpenAI không trả về nội dung.");
                return text;
            }
        } catch (Fault f) {
            throw f;
        } catch (IOException | JsonParseException | IllegalStateException | NullPointerException | IndexOutOfBoundsException e) {
            throw new Fault("AI_UNAVAILABLE", "Không kết nối được tới máy chủ OpenAI (" + e.getClass().getSimpleName() + ").");
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    @SuppressWarnings("unchecked")
    static String localKnowledgeReply(String question, Map<String, Object> snapshot, boolean keyError, String reason) {
        String q = question.toLowerCase(Locale.ROOT);
        Map<String, String> settings = (Map<String, String>) snapshot.getOrDefault("settings", Map.of());
        List<Map<String, Object>> doctors = (List<Map<String, Object>>) snapshot.getOrDefault("doctors", List.of());
        List<Map<String, Object>> labs = (List<Map<String, Object>>) snapshot.getOrDefault("labTests", List.of());

        StringBuilder sb = new StringBuilder();
        if (q.contains("giờ") || q.contains("mấy giờ") || q.contains("địa chỉ") || q.contains("ở đâu") || q.contains("hotline") || q.contains("liên hệ")) {
            sb.append("📍 **").append(settings.getOrDefault("clinic_name", "Phòng khám Đa khoa ClinicBook")).append("**\n")
              .append("• Địa chỉ: ").append(settings.getOrDefault("clinic_address", "TP. Hồ Chí Minh")).append('\n')
              .append("• Giờ làm việc: ").append(settings.getOrDefault("working_hours", "07:30 – 17:30")).append('\n')
              .append("• Hotline: ").append(settings.getOrDefault("clinic_phone", "1900 6868"));
        } else if (q.contains("giá") || q.contains("phí") || q.contains("bao nhiêu") || q.contains("tiền") || q.contains("xét nghiệm")) {
            sb.append("💳 **Bảng giá khám tham khảo tại ClinicBook:**\n");
            for (var d : doctors) {
                sb.append("• ").append(d.get("specialty_name")).append(" – ").append(Objects.toString(d.get("degree"), "BS")).append(" ")
                  .append(d.get("full_name")).append(": **")
                  .append(String.format("%,d", ((Number) d.get("consultation_fee")).longValue())).append("đ**\n");
            }
            if (!labs.isEmpty()) {
                sb.append("\n🧪 **Một số xét nghiệm phổ biến:**\n");
                for (int i = 0; i < Math.min(4, labs.size()); i++) {
                    var l = labs.get(i);
                    sb.append("• ").append(l.get("name")).append(": ")
                      .append(String.format("%,d", ((Number) l.get("price")).longValue())).append("đ\n");
                }
            }
        } else if (q.contains("tim") || q.contains("huyết áp") || q.contains("đau ngực")) {
            appendDoctorsByKeyword(sb, doctors, "tim", "Với triệu chứng liên quan tim mạch/huyết áp, bạn nên đăng ký khám **Chuyên khoa Tim mạch** (lưu ý: nếu đau ngực dữ dội hoặc khó thở cấp, hãy gọi cấp cứu 115 ngay):");
        } else if (q.contains("nhi") || q.contains("bé") || q.contains("trẻ")) {
            appendDoctorsByKeyword(sb, doctors, "nhi", "Đối với trẻ nhỏ, bạn có thể đặt lịch **Chuyên khoa Nhi khoa**:");
        } else if (q.contains("tai") || q.contains("mũi") || q.contains("họng") || q.contains("ho")) {
            appendDoctorsByKeyword(sb, doctors, "tai", "Với triệu chứng ho, đau rát họng hoặc mũi xoang, bạn nên khám **Chuyên khoa Tai – Mũi – Họng** hoặc **Nội tổng quát**:");
        } else if (q.contains("da") || q.contains("ngứa") || q.contains("mụn") || q.contains("dị ứng")) {
            appendDoctorsByKeyword(sb, doctors, "da", "Với các vấn đề về da liễu, dị ứng, bạn nên khám **Chuyên khoa Da liễu**:");
        } else if (q.contains("bác sĩ") || q.contains("chuyên khoa") || q.contains("đặt lịch")) {
            sb.append("👨‍⚕️ **Đội ngũ bác sĩ đang tiếp nhận đặt lịch:**\n");
            for (var d : doctors) {
                sb.append("• ").append(Objects.toString(d.get("degree"), "BS")).append(" ").append(d.get("full_name"))
                  .append(" (").append(d.get("specialty_name")).append(" – ")
                  .append(String.format("%,d", ((Number) d.get("consultation_fee")).longValue())).append("đ)\n");
            }
            sb.append("\nBạn có thể bấm nút **Đặt lịch** ngay trên thẻ bác sĩ để chọn khung giờ trống 30 phút.");
        } else {
            sb.append("Xin chào! Tôi là **Trợ lý ClinicBook**. Tôi có thể hỗ trợ bạn tra cứu bác sĩ, chuyên khoa, giá khám, xét nghiệm, giờ làm việc và hướng dẫn đặt lịch trực tuyến.\n")
              .append("• Giờ làm việc: ").append(settings.getOrDefault("working_hours", "07:30 – 17:30")).append('\n')
              .append("• Hotline: ").append(settings.getOrDefault("clinic_phone", "1900 6868"));
        }

        sb.append("\n\n---\n");
        if (keyError) {
            sb.append("⚠️ *Lưu ý AI trực tuyến:* ").append(reason).append('\n');
        }
        sb.append("🔑 *Để bật trả lời tự do bằng Gemini / OpenAI thật:* Đăng nhập **Admin → Cài đặt phòng khám** và dán khóa vào mục `gemini_api_key` (bắt đầu bằng `AIza...` lấy miễn phí tại `aistudio.google.com/apikey`) hoặc `openai_api_key` (`sk-...`), hoặc điền vào file `ClinicBook-Web/.env.local`.");
        return sb.toString();
    }

    private static void appendDoctorsByKeyword(StringBuilder sb, List<Map<String, Object>> doctors, String keyword, String intro) {
        sb.append(intro).append('\n');
        int matched = 0;
        for (var d : doctors) {
            String spec = Objects.toString(d.get("specialty_name"), "").toLowerCase(Locale.ROOT);
            if (spec.contains(keyword)) {
                sb.append("• ").append(Objects.toString(d.get("degree"), "BS")).append(" ").append(d.get("full_name"))
                  .append(" (").append(d.get("specialty_name")).append(" · ")
                  .append(String.format("%,d", ((Number) d.get("consultation_fee")).longValue())).append("đ)\n");
                matched++;
            }
        }
        if (matched == 0) {
            for (var d : doctors) {
                sb.append("• ").append(Objects.toString(d.get("degree"), "BS")).append(" ").append(d.get("full_name"))
                  .append(" (").append(d.get("specialty_name")).append(")\n");
            }
        }
        sb.append("⚕️ *Thông tin chỉ mang tính hướng dẫn đặt lịch, không thay thế chẩn đoán trực tiếp của bác sĩ.*");
    }

    private static Map<String, String> allSettings(Connection c) throws SQLException {
        Map<String, String> map = new LinkedHashMap<>();
        for (var row : rows(c, "SELECT setting_key, setting_value FROM clinic_settings")) {
            map.put(str(row, "setting_key"), Objects.toString(row.get("setting_value"), ""));
        }
        return map;
    }

    private static String clean(String v) {
        return v == null ? "" : v.strip();
    }
}
