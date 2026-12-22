package com.clinicbook;

import java.sql.Connection;
import java.sql.SQLException;
import java.util.Map;
import java.util.Set;
import static com.clinicbook.ClinicService.*;
import static com.clinicbook.Database.*;

final class AppointmentIntake {
    private static final Set<String> EDITABLE = Set.of("PENDING", "CONFIRMED", "CHECKED_IN");
    private static final Set<String> CLOSED = Set.of("CANCELLED", "NO_SHOW");
    private final AiAssistant aiAssistant;

    AppointmentIntake(AiAssistant aiAssistant) { this.aiAssistant = aiAssistant; }

    record Fields(String symptoms, String onset, String medications, String allergies) {}
    record Form(Fields fields, boolean aiConsent, int revision) {}
    record View(Form form, boolean editable, boolean aiConfigured) {}

    View view(Connection c, User u, long id) throws SQLException {
        var a = appointment(c, u, id, false);
        return new View(form(c, id), u.role().equals(PATIENT) && EDITABLE.contains(str(a, "status")),
            u.role().equals(DOCTOR) && aiAssistant.isConfigured(c) && !CLOSED.contains(str(a, "status")));
    }

    long save(Connection c, User u, Input in) throws SQLException {
        require(u, PATIENT);
        long id = in.id("appointmentId");
        var a = appointment(c, u, id, true);
        if (!EDITABLE.contains(str(a, "status"))) throw state("Phiếu chỉ sửa được trước khi bắt đầu khám.");
        var existing = form(c, id);
        if (in.version() != (existing == null ? 0 : existing.revision())) {
            throw state("Phiếu vừa thay đổi. Hãy mở lại để xem phiên bản mới.");
        }
        String symptoms = in.text("symptoms", 1500), onset = in.optional("onset", 300);
        String meds = in.optional("medications", 500), allergy = in.optional("allergies", 500);
        boolean consent = in.flag("aiConsent");
        if (existing == null) {
            update(c, """
                INSERT INTO appointment_intakes(appointment_id,symptoms,onset,medications,allergies,ai_consent)
                VALUES(?,?,?,?,?,?)""", id, symptoms, onset, meds, allergy, consent);
        } else {
            update(c, """
                UPDATE appointment_intakes SET symptoms=?,onset=?,medications=?,allergies=?,ai_consent=?,revision=revision+1
                WHERE appointment_id=?""", symptoms, onset, meds, allergy, consent, id);
        }
        return id;
    }

    Form forSummary(Connection c, User u, long id) throws SQLException {
        require(u, DOCTOR);
        var a = appointment(c, u, id, false);
        if (CLOSED.contains(str(a, "status"))) throw state("Lịch hẹn đã đóng.");
        Form form = form(c, id);
        if (form == null) throw state("Bệnh nhân chưa gửi phiếu.");
        if (!form.aiConsent()) throw new Fault("AI_CONSENT_REQUIRED", "Bệnh nhân chưa đồng ý dùng Trợ lý AI tóm tắt cho phiếu này.");
        return form;
    }

    OpenAiIntake.Draft summarize(Database db, Form form) throws SQLException {
        return aiAssistant.summarizeIntake(db, form.fields());
    }

    private static Map<String,Object> appointment(Connection c, User u, long id, boolean lock) throws SQLException {
        require(u, PATIENT, DOCTOR);
        var a = Booking.appointment(c, id, lock);
        String owner = u.role().equals(PATIENT) ? "patient_id" : "doctor_id";
        if (num(a, owner) != u.profileId()) forbidden();
        return a;
    }

    private static Form form(Connection c, long id) throws SQLException {
        var row = one(c, "SELECT symptoms,onset,medications,allergies,ai_consent,revision FROM appointment_intakes WHERE appointment_id=?", id);
        if (row == null) return null;
        Object consent = row.get("ai_consent");
        return new Form(new Fields(str(row, "symptoms"), str(row, "onset"), str(row, "medications"), str(row, "allergies")),
            Boolean.TRUE.equals(consent) || consent instanceof Number n && n.intValue() == 1,
            (int)num(row, "revision"));
    }
}
