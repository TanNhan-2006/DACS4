package com.clinicbook;

import com.google.gson.JsonObject;
import org.junit.jupiter.api.Test;
import org.mindrot.jbcrypt.BCrypt;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

class ClinicBookUnitTest {

    @Test
    void inputValidatesPrimitivesAndRanges() {
        JsonObject obj = new JsonObject();
        obj.addProperty("name", "  Nguyễn Văn A  ");
        obj.addProperty("count", "42");
        obj.addProperty("flag", true);
        obj.addProperty("day", "2026-12-25");

        Input in = new Input(obj);
        assertEquals("Nguyễn Văn A", in.text("name", 50));
        assertEquals(42, in.integer("count", 1, 100));
        assertTrue(in.flag("flag"));
        assertEquals(LocalDate.of(2026, 12, 25), in.date("day"));
        assertThrows(Fault.class, () -> in.integer("count", 50, 100));
    }

    @Test
    void wireRoundTripJsonLines() throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        Wire.send(out, Wire.ok("req-1", Map.of("status", "OK")));
        String line = Wire.read(new ByteArrayInputStream(out.toByteArray()));
        assertNotNull(line);
        assertTrue(line.contains("\"requestId\":\"req-1\""));
        assertTrue(line.contains("\"success\":true"));
    }

    @Test
    void openAiVerifyRejectsHallucinatedExcerpt() {
        Map<String, String> source = new LinkedHashMap<>();
        source.put("symptoms", "Ho khan, rát họng từ tối qua");
        source.put("onset", "Tối hôm qua");
        source.put("medications", null);
        source.put("allergies", null);

        JsonObject validOut = new JsonObject();
        validOut.addProperty("symptoms", "Ho khan, rát họng");
        validOut.addProperty("onset", "Tối hôm qua");
        validOut.add("medications", com.google.gson.JsonNull.INSTANCE);
        validOut.add("allergies", com.google.gson.JsonNull.INSTANCE);

        var draft = OpenAiIntake.verify(validOut, source);
        assertEquals("Ho khan, rát họng", draft.excerpts().get("symptoms"));
        assertEquals(List.of("medications", "allergies"), draft.missing());

        JsonObject hallucinated = validOut.deepCopy();
        hallucinated.addProperty("symptoms", "Viêm phổi nặng cần nhập viện");
        assertThrows(Fault.class, () -> OpenAiIntake.verify(hallucinated, source));
    }

    @Test
    void bookingSlicesAvailableTimeSlotsAccurately() {
        LocalDate day = LocalDate.of(2026, 12, 25);
        LocalDateTime now = LocalDateTime.of(2026, 12, 24, 10, 0);
        List<Map<String, Object>> shifts = List.of(Map.of(
            "room_id", 1L, "room_code", "P101", "room_name", "Phòng khám 101",
            "start_time", "08:00:00", "end_time", "10:00:00"
        ));
        List<Map<String, Object>> booked = List.of(Map.of(
            "id", 10L, "room_id", 1L, "start_time", "08:30:00", "end_time", "09:00:00"
        ));

        var slots = Booking.sliceSlots(shifts, booked, day, 30, now);
        assertEquals(4, slots.size());
        assertEquals(true, slots.get(0).get("available"));
        assertEquals("08:00", slots.get(0).get("startTime"));
        assertEquals(false, slots.get(1).get("available"));
        assertEquals("BOOKED", slots.get(1).get("reason"));
        assertEquals(true, slots.get(2).get("available"));
        assertEquals(true, slots.get(3).get("available"));

        List<Map<String, Object>> patientBooked = List.of(Map.of(
            "id", 20L, "start_time", "09:00:00", "end_time", "09:30:00"
        ));
        var slotsWithPatient = Booking.sliceSlots(shifts, booked, patientBooked, day, 30, now);
        assertEquals(false, slotsWithPatient.get(2).get("available"));
        assertEquals("PATIENT_CONFLICT", slotsWithPatient.get(2).get("reason"));
    }

    @Test
    void bcryptPasswordCheckWorks() {
        String hash = BCrypt.hashpw("ClinicBook@2026", BCrypt.gensalt(10));
        assertTrue(BCrypt.checkpw("ClinicBook@2026", hash));
        assertFalse(BCrypt.checkpw("WrongPass", hash));
    }

    @Test
    void aiAssistantMasksSecretsAndResolvesProviderPriority() {
        assertEquals("(Chưa nhập)", AiAssistant.maskSecret(""));
        assertEquals("AIza••••••••9999", AiAssistant.maskSecret("AIzaSyTestKey123456789999"));
        assertTrue(AiAssistant.isSecretKey("gemini_api_key"));
        assertTrue(AiAssistant.isSecretKey("openai_api_key"));
        assertFalse(AiAssistant.isSecretKey("clinic_name"));

        var ai = new AiAssistant("", "gemini-2.5-flash", "", "gpt-4.1-mini");
        var cfg1 = ai.resolveConfig(Map.of("ai_provider", "auto", "gemini_api_key", "AIzaSyDemoKey12345"));
        assertEquals("gemini", cfg1.provider());
        assertEquals("admin_settings", cfg1.source());

        var cfg2 = ai.resolveConfig(Map.of("ai_provider", "auto", "openai_api_key", "sk-proj-demo12345"));
        assertEquals("openai", cfg2.provider());

        var cfg3 = ai.resolveConfig(Map.of("ai_provider", "auto"));
        assertEquals("none", cfg3.provider());
    }

    @Test
    void aiLocalKnowledgeRepliesWithRealClinicContext() {
        Map<String, Object> snap = Map.of(
            "settings", Map.of("clinic_name", "Phòng khám ClinicBook", "working_hours", "07:30 - 17:30", "clinic_phone", "1900 6868"),
            "doctors", List.of(Map.of("degree", "ThS.BS", "full_name", "Trần Quốc Bảo", "specialty_name", "Tim mạch", "consultation_fee", 300000)),
            "labTests", List.of()
        );
        String reply = AiAssistant.localKnowledgeReply("Tôi muốn khám Tim mạch", snap, false, null);
        assertTrue(reply.contains("Trần Quốc Bảo"));
        assertTrue(reply.contains("gemini_api_key"));
    }

    @Test
    void serverMonitorTracksMetricsTrafficAndPauseState() {
        var mon = new ServerMonitor("all", "127.0.0.1:5000", 8080);
        assertFalse(mon.isPaused());
        mon.record(1L, "192.168.1.10", "patient1", "PATIENT", "APPOINTMENT_CREATE", true, "OK", 18, "Tạo lịch thành công");
        mon.record(2L, "192.168.1.20", "doctor1", "DOCTOR", "VISIT_COMPLETE", false, "INVALID_STATE", 9, "Thiếu chẩn đoán");
        mon.noteConnectionCount(4);

        var snap = mon.snapshot(null, null, -1L, false);
        assertEquals("RUNNING", snap.get("status"));
        assertEquals(2L, snap.get("totalRequests"));
        assertEquals(1L, snap.get("successRequests"));
        assertEquals(1L, snap.get("errorRequests"));
        assertEquals(50.0, snap.get("successRate"));
        assertEquals(4, snap.get("peakConnections"));

        @SuppressWarnings("unchecked")
        var traffic = (List<Map<String, Object>>) snap.get("traffic");
        assertEquals(12, traffic.size());
        assertEquals(2, traffic.get(traffic.size() - 1).get("total"));

        assertTrue(mon.togglePaused());
        assertEquals("PAUSED", mon.snapshot(null, null, -1L, false).get("status"));
        assertFalse(mon.togglePaused());

        mon.clearLogs();
        assertTrue(mon.recentLogs(10).isEmpty());
    }

    @Test
    void serverRuntimeExtractsRealBindIpCleanly() {
        assertEquals("0.0.0.0", ServerRuntime.extractBindIp("0.0.0.0 (Mọi card mạng - 2 Laptop / ĐT)"));
        assertEquals("192.168.1.8", ServerRuntime.extractBindIp("192.168.1.8 (Mạng LAN / Wi-Fi)"));
        assertEquals("192.168.101.102", ServerRuntime.extractBindIp("  192.168.101.102  "));
        assertEquals("0.0.0.0", ServerRuntime.extractBindIp("   "));
    }

    @Test
    void serverMonitorResolvesReachableUrlsByBindIp() {
        List<String> detected = List.of("192.168.1.8", "100.76.186.23");
        // 0.0.0.0 -> localhost + all detected LAN URLs
        assertEquals("http://localhost:8080", ServerMonitor.reachableLocalUrl("0.0.0.0", 8080));
        assertEquals(List.of("http://192.168.1.8:8080", "http://100.76.186.23:8080"),
            ServerMonitor.reachableLanUrls("0.0.0.0", 8080, detected));
        // 127.0.0.1 -> local only, ZERO LAN URLs!
        assertEquals("http://127.0.0.1:8080", ServerMonitor.reachableLocalUrl("127.0.0.1", 8080));
        assertTrue(ServerMonitor.reachableLanUrls("127.0.0.1", 8080, detected).isEmpty());
        // Specific LAN IP -> ONLY that exact IP, no localhost!
        assertNull(ServerMonitor.reachableLocalUrl("192.168.1.8", 9090));
        assertEquals(List.of("http://192.168.1.8:9090"),
            ServerMonitor.reachableLanUrls("192.168.1.8", 9090, detected));
    }
}
