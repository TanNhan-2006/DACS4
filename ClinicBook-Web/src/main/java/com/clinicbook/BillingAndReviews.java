package com.clinicbook;

import java.sql.*;
import java.time.LocalDate;
import java.util.*;
import static com.clinicbook.ClinicService.*;
import static com.clinicbook.Database.*;

final class BillingAndReviews {

    Object invoices(Connection c, User u, Input in) throws SQLException {
        require(u, ADMIN, RECEPTION, PATIENT);
        Long patient = u.role().equals(PATIENT) ? u.profileId() : in.optionalId("patientId");
        String status = in.optional("status", 20);
        LocalDate day = in.optionalDate("date");
        String q = Catalog.search(in);
        return rows(c, """
            SELECT i.id, i.code, i.appointment_id, a.code AS appointment_code, a.appointment_date,
                   i.patient_id,
                   CASE WHEN rel.id IS NOT NULL THEN CONCAT(p.full_name, ' (', rel.relationship, ': ', rel.full_name, ')') ELSE p.full_name END AS patient_name,
                   d.full_name AS doctor_name,
                   i.consultation_fee, i.lab_fee, i.medicine_fee, i.total_amount,
                   i.payment_method, i.status, i.paid_at, i.notes, i.created_at
            FROM invoices i
            JOIN appointments a ON a.id = i.appointment_id
            JOIN patients p ON p.id = i.patient_id
            LEFT JOIN patient_relatives rel ON rel.id = a.relative_id
            JOIN doctors d ON d.id = a.doctor_id
            WHERE (? IS NULL OR i.patient_id=?)
              AND (? IS NULL OR i.status=?)
              AND (? IS NULL OR a.appointment_date=?)
              AND (i.code LIKE ? ESCAPE '!' OR a.code LIKE ? ESCAPE '!' OR p.full_name LIKE ? ESCAPE '!' OR COALESCE(rel.full_name, '') LIKE ? ESCAPE '!')
            ORDER BY i.id DESC LIMIT 200""",
            patient, patient, status, status, day, day, q, q, q, q);
    }

    Object invoiceDetail(Connection c, User u, Input in) throws SQLException {
        require(u, ADMIN, RECEPTION, PATIENT);
        long id = in.id("id");
        var inv = found(one(c, """
            SELECT i.id, i.code, i.appointment_id, a.code AS appointment_code, a.appointment_date,
                   i.patient_id, p.code AS patient_code,
                   CASE WHEN rel.id IS NOT NULL THEN CONCAT(p.full_name, ' (', rel.relationship, ': ', rel.full_name, ')') ELSE p.full_name END AS patient_name,
                   p.phone AS patient_phone,
                   d.full_name AS doctor_name, d.degree AS doctor_degree, s.name AS specialty_name,
                   i.consultation_fee, i.lab_fee, i.medicine_fee, i.total_amount,
                   i.payment_method, i.status, i.paid_at, i.notes, i.created_at
            FROM invoices i
            JOIN appointments a ON a.id = i.appointment_id
            JOIN patients p ON p.id = i.patient_id
            LEFT JOIN patient_relatives rel ON rel.id = a.relative_id
            JOIN doctors d ON d.id = a.doctor_id
            JOIN specialties s ON s.id = a.specialty_id
            WHERE i.id=?""", id));
        if (u.role().equals(PATIENT) && num(inv, "patient_id") != u.profileId()) forbidden();

        long apptId = num(inv, "appointment_id");
        var labs = rows(c, """
            SELECT t.name, t.price, o.status
            FROM lab_orders o
            JOIN lab_tests t ON t.id = o.lab_test_id
            JOIN visits v ON v.id = o.visit_id
            JOIN queue_tickets q ON q.id = v.queue_ticket_id
            WHERE q.appointment_id=? AND o.status <> 'CANCELLED'""", apptId);
        var meds = rows(c, """
            SELECT pi.medicine_name AS name, pi.unit, pi.quantity, pi.unit_price,
                   (pi.quantity * pi.unit_price) AS subtotal
            FROM prescription_items pi
            JOIN prescriptions pr ON pr.id = pi.prescription_id
            JOIN visits v ON v.id = pr.visit_id
            JOIN queue_tickets q ON q.id = v.queue_ticket_id
            WHERE q.appointment_id=?""", apptId);
        var settings = new LinkedHashMap<String, String>();
        for (var s : rows(c, "SELECT setting_key, setting_value FROM clinic_settings")) {
            settings.put(str(s, "setting_key"), str(s, "setting_value"));
        }
        return Map.of("invoice", inv, "labs", labs, "medicines", meds, "clinic", settings);
    }

    static long upsertInvoiceForAppointment(Connection c, long appointmentId, long actorUserId) throws SQLException {
        var appt = found(one(c, """
            SELECT a.id, a.patient_id, d.consultation_fee
            FROM appointments a JOIN doctors d ON d.id = a.doctor_id
            WHERE a.id=?""", appointmentId));
        int consultFee = (int) num(appt, "consultation_fee");
        var labRow = one(c, """
            SELECT COALESCE(SUM(t.price), 0) AS total
            FROM lab_orders o
            JOIN lab_tests t ON t.id = o.lab_test_id
            JOIN visits v ON v.id = o.visit_id
            JOIN queue_tickets q ON q.id = v.queue_ticket_id
            WHERE q.appointment_id=? AND o.status <> 'CANCELLED'""", appointmentId);
        int labFee = labRow == null ? 0 : (int) num(labRow, "total");
        var medRow = one(c, """
            SELECT COALESCE(SUM(pi.quantity * pi.unit_price), 0) AS total
            FROM prescription_items pi
            JOIN prescriptions pr ON pr.id = pi.prescription_id
            JOIN visits v ON v.id = pr.visit_id
            JOIN queue_tickets q ON q.id = v.queue_ticket_id
            WHERE q.appointment_id=?""", appointmentId);
        int medFee = medRow == null ? 0 : (int) num(medRow, "total");
        int total = consultFee + labFee + medFee;

        var existing = one(c, "SELECT id, status FROM invoices WHERE appointment_id=? FOR UPDATE", appointmentId);
        if (existing == null) {
            return insert(c, """
                INSERT INTO invoices(code, appointment_id, patient_id, consultation_fee, lab_fee, medicine_fee, total_amount)
                VALUES(?,?,?,?,?,?,?)""",
                Catalog.code("HD"), appointmentId, num(appt, "patient_id"), consultFee, labFee, medFee, total);
        }
        long invId = num(existing, "id");
        if ("UNPAID".equals(str(existing, "status"))) {
            update(c, """
                UPDATE invoices SET consultation_fee=?, lab_fee=?, medicine_fee=?, total_amount=?
                WHERE id=?""", consultFee, labFee, medFee, total, invId);
        }
        return invId;
    }

    long generateInvoice(Connection c, User u, Input in) throws SQLException {
        require(u, ADMIN, RECEPTION);
        long apptId = in.id("appointmentId");
        var appt = Booking.appointment(c, apptId, false);
        if (!"COMPLETED".equals(str(appt, "status"))) {
            throw state("Chỉ lập hóa đơn sau khi bác sĩ đã hoàn thành lượt khám.");
        }
        return upsertInvoiceForAppointment(c, apptId, u.userId());
    }

    long payInvoice(Connection c, User u, Input in) throws SQLException {
        require(u, ADMIN, RECEPTION);
        long id = in.id("id");
        var invCheck = found(one(c, "SELECT id, appointment_id, status FROM invoices WHERE id=? FOR UPDATE", id));
        if (!"UNPAID".equals(str(invCheck, "status"))) throw state("Hóa đơn không ở trạng thái chờ thanh toán.");
        // Always sync latest lab_fee & medicine_fee right before collecting payment
        upsertInvoiceForAppointment(c, num(invCheck, "appointment_id"), u.userId());
        var inv = found(one(c, "SELECT id, appointment_id, status, total_amount, code FROM invoices WHERE id=? FOR UPDATE", id));
        String method = in.choice("paymentMethod", "CASH", "BANK_QR", "CARD", "INSURANCE");
        String notes = in.optional("notes", 500);
        update(c, """
            UPDATE invoices SET status='PAID', payment_method=?, paid_by=?, paid_at=CURRENT_TIMESTAMP, notes=?
            WHERE id=?""", method, u.userId(), notes, id);
        Booking.notifyPatientOfAppointment(c, num(inv, "appointment_id"), "INVOICE_PAID",
            "Đã thanh toán hóa đơn " + str(inv, "code"),
            "Thanh toán " + String.format("%,d", num(inv, "total_amount")) + "đ thành công.");
        return id;
    }

    long refundInvoice(Connection c, User u, Input in) throws SQLException {
        require(u, ADMIN);
        long id = in.id("id");
        var inv = found(one(c, "SELECT id, code, appointment_id, status FROM invoices WHERE id=? FOR UPDATE", id));
        if (!"PAID".equals(str(inv, "status"))) throw state("Chỉ hoàn tiền hóa đơn đã thanh toán.");
        String reason = in.text("notes", 500);
        update(c, "UPDATE invoices SET status='REFUNDED', notes=? WHERE id=?", reason, id);
        Booking.notifyPatientOfAppointment(c, num(inv, "appointment_id"), "INVOICE_REFUNDED",
            "Đã hoàn tiền hóa đơn " + str(inv, "code"),
            "Hóa đơn của bạn đã được hoàn tiền. Lý do: " + reason);
        return id;
    }

    Object reviews(Connection c, User u, Input in) throws SQLException {
        require(u, ADMIN, DOCTOR, PATIENT, RECEPTION);
        Long doctor = u.role().equals(DOCTOR) ? u.profileId() : in.optionalId("doctorId");
        Long patient = u.role().equals(PATIENT) ? u.profileId() : null;
        return rows(c, """
            SELECT r.id, r.appointment_id, a.code AS appointment_code, a.appointment_date,
                   r.doctor_id, d.full_name AS doctor_name, s.name AS specialty_name,
                   r.patient_id, p.full_name AS patient_name,
                   r.rating, r.comment, r.created_at
            FROM doctor_reviews r
            JOIN appointments a ON a.id = r.appointment_id
            JOIN doctors d ON d.id = r.doctor_id
            JOIN specialties s ON s.id = d.specialty_id
            JOIN patients p ON p.id = r.patient_id
            WHERE (? IS NULL OR r.doctor_id=?) AND (? IS NULL OR r.patient_id=?)
            ORDER BY r.id DESC LIMIT 200""", doctor, doctor, patient, patient);
    }

    long createReview(Connection c, User u, Input in) throws SQLException {
        require(u, PATIENT);
        long appointmentId = in.id("appointmentId");
        int rating = in.integer("rating", 1, 5);
        String comment = in.optional("comment", 500);
        var appt = found(one(c, """
            SELECT a.patient_id, a.doctor_id, a.status, d.user_id AS doctor_uid
            FROM appointments a JOIN doctors d ON d.id = a.doctor_id
            WHERE a.id=? FOR UPDATE""", appointmentId));
        if (num(appt, "patient_id") != u.profileId()) forbidden();
        if (!"COMPLETED".equals(str(appt, "status"))) throw state("Chỉ có thể đánh giá sau khi lượt khám đã hoàn thành.");
        if (one(c, "SELECT id FROM doctor_reviews WHERE appointment_id=?", appointmentId) != null) {
            throw state("Bạn đã đánh giá lịch khám này rồi.");
        }
        long reviewId = insert(c, """
            INSERT INTO doctor_reviews(appointment_id, doctor_id, patient_id, rating, comment)
            VALUES(?,?,?,?,?)""", appointmentId, num(appt, "doctor_id"), u.profileId(), rating, comment);
        if (appt.get("doctor_uid") instanceof Number n) {
            notifyUsers(c, Set.of(n.longValue()), "REVIEW_CREATED",
                "Đánh giá mới (" + rating + "★)",
                comment != null ? comment : "Bệnh nhân vừa đánh giá " + rating + " sao cho lượt khám.");
        }
        return reviewId;
    }

    Object notifications(Connection c, User u) throws SQLException {
        var items = rows(c, """
            SELECT id, event_type, title, message, is_read, created_at
            FROM notifications WHERE user_id=?
            ORDER BY id DESC LIMIT 30""", u.userId());
        var unread = one(c, "SELECT COUNT(*) AS cnt FROM notifications WHERE user_id=? AND NOT is_read", u.userId());
        return Map.of("unreadCount", unread == null ? 0 : num(unread, "cnt"), "items", items);
    }

    long markNotificationRead(Connection c, User u, Input in) throws SQLException {
        Long id = in.optionalId("id");
        if (id == null) {
            update(c, "UPDATE notifications SET is_read=TRUE, read_at=CURRENT_TIMESTAMP WHERE user_id=? AND NOT is_read", u.userId());
            return u.userId();
        }
        update(c, "UPDATE notifications SET is_read=TRUE, read_at=CURRENT_TIMESTAMP WHERE id=? AND user_id=?", id, u.userId());
        return id;
    }

    static Set<Long> usersByRoles(Connection c, String... roles) throws SQLException {
        Set<Long> ids = new LinkedHashSet<>();
        if (roles.length == 0) return ids;
        String placeholders = String.join(",", Collections.nCopies(roles.length, "?"));
        for (var row : rows(c, "SELECT id FROM users WHERE status='ACTIVE' AND role IN (" + placeholders + ")", (Object[]) roles)) {
            ids.add(num(row, "id"));
        }
        return ids;
    }

    static void notifyUsers(Connection c, Set<Long> userIds, String eventType, String title, String message) throws SQLException {
        for (Long uid : userIds) {
            if (uid == null) continue;
            update(c, """
                INSERT INTO notifications(user_id, event_type, title, message, payload, is_read)
                VALUES(?,?,?,?,JSON_OBJECT(),FALSE)""", uid, eventType, title, message);
        }
    }
}
