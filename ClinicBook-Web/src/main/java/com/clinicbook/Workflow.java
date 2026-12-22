package com.clinicbook;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import java.sql.*;
import java.time.*;
import java.util.*;
import static com.clinicbook.ClinicService.*;
import static com.clinicbook.Database.*;

final class Workflow {
    Object list(Connection c, User u, Input in, String action) throws SQLException {
        LocalDate day = in.optionalDate("date");
        if (action.equals("QUEUE_LIST")) {
            require(u, ADMIN, RECEPTION, DOCTOR);
            Long doctor = u.role().equals(DOCTOR) ? u.profileId() : in.optionalId("doctorId");
            Long room = in.optionalId("roomId");
            return rows(c, """
                SELECT q.queue_ticket_id AS id, q.ticket_number, q.queue_status AS status,
                       CASE WHEN rel.id IS NOT NULL THEN CONCAT(q.patient_name, ' (Khám cho: ', rel.full_name, ')') ELSE q.patient_name END AS patient_name,
                       q.doctor_name, q.room_name, q.room_id, q.queue_date, q.appointment_id
                FROM v_queue_board q
                JOIN appointments a ON a.id = q.appointment_id
                LEFT JOIN patient_relatives rel ON rel.id = a.relative_id
                WHERE q.queue_date=? AND (? IS NULL OR q.room_id=?) AND (? IS NULL OR q.doctor_id=?)
                ORDER BY q.room_id, q.ticket_number LIMIT 200
                """, day == null ? LocalDate.now(Input.ZONE) : day, room, room, doctor, doctor);
        }
        if (action.equals("VISIT_LIST")) {
            require(u, ADMIN, DOCTOR, PATIENT);
            Long doctor = u.role().equals(DOCTOR) ? u.profileId() : in.optionalId("doctorId");
            Long patient = u.role().equals(PATIENT) ? u.profileId() : in.optionalId("patientId");
            return rows(c, """
                SELECT v.id, v.queue_ticket_id, v.status, v.examination_content, v.diagnosis, v.icd_code,
                       v.follow_up_date, v.notes, v.started_at, v.ended_at,
                       p.id AS patient_id,
                       CASE WHEN rel.id IS NOT NULL THEN CONCAT(p.full_name, ' (', rel.relationship, ': ', rel.full_name, ')') ELSE p.full_name END AS patient_name,
                       d.id AS doctor_id, d.full_name AS doctor_name,
                       s.name AS specialty_name,
                       a.id AS appointment_id, a.code AS appointment_code, a.appointment_date,
                       pr.id AS prescription_id,
                       inv.status AS invoice_status
                FROM visits v
                JOIN queue_tickets q ON q.id = v.queue_ticket_id
                JOIN appointments a ON a.id = q.appointment_id
                JOIN patients p ON p.id = a.patient_id
                LEFT JOIN patient_relatives rel ON rel.id = a.relative_id
                JOIN doctors d ON d.id = a.doctor_id
                JOIN specialties s ON s.id = a.specialty_id
                LEFT JOIN prescriptions pr ON pr.visit_id = v.id
                LEFT JOIN invoices inv ON inv.appointment_id = a.id
                WHERE (? IS NULL OR a.doctor_id=?)
                  AND (? IS NULL OR a.patient_id=?)
                  AND (? IS NULL OR a.appointment_date=?)
                ORDER BY v.started_at DESC LIMIT 150
                """, doctor, doctor, patient, patient, day, day);
        }
        require(u, ADMIN, DOCTOR, LAB, PATIENT);
        Long doctor = u.role().equals(DOCTOR) ? u.profileId() : in.optionalId("doctorId");
        Long patient = u.role().equals(PATIENT) ? u.profileId() : in.optionalId("patientId");
        String status = in.optional("status", 24);
        return rows(c, """
            SELECT o.lab_order_id AS id, o.visit_id, o.status, o.assigned_to, o.created_at, o.lab_test_name,
                   CASE WHEN rel.id IS NOT NULL THEN CONCAT(o.patient_name, ' (', rel.relationship, ': ', rel.full_name, ')') ELSE o.patient_name END AS patient_name,
                   o.reported_at, l.instructions, l.cancellation_reason, r.result_text,
                   t.price, t.unit, t.reference_range, d.full_name AS doctor_name
            FROM v_lab_order_summary o
            JOIN lab_orders l ON l.id = o.lab_order_id
            JOIN visits v ON v.id = o.visit_id
            JOIN queue_tickets qt ON qt.id = v.queue_ticket_id
            JOIN appointments a ON a.id = qt.appointment_id
            LEFT JOIN patient_relatives rel ON rel.id = a.relative_id
            JOIN lab_tests t ON t.id = o.lab_test_id
            JOIN doctors d ON d.id = o.doctor_id
            LEFT JOIN lab_results r ON r.id = o.lab_result_id
            WHERE (? IS NULL OR o.doctor_id=?)
              AND (? IS NULL OR o.patient_id=?)
              AND (? IS NULL OR o.status=?)
              AND (? IS NULL OR DATE(o.created_at)=?)
            ORDER BY o.created_at DESC, o.lab_order_id DESC LIMIT 150
            """, doctor, doctor, patient, patient, status, status, day, day);
    }

    Object publicQueueDisplay(Connection c) throws SQLException {
        LocalDate today = LocalDate.now(Input.ZONE);
        var rooms = rows(c, "SELECT id, code, name, location FROM rooms WHERE is_active ORDER BY code");
        var tickets = rows(c, """
            SELECT queue_ticket_id AS id, ticket_number, queue_status AS status,
                   patient_name, doctor_name, room_id, room_code, room_name
            FROM v_queue_board
            WHERE queue_date=? AND queue_status IN ('WAITING','CALLED','IN_PROGRESS')
            ORDER BY room_id, ticket_number""", today);
        List<Map<String, Object>> board = new ArrayList<>();
        for (var room : rooms) {
            long roomId = num(room, "id");
            Map<String, Object> active = null;
            List<Map<String, Object>> waiting = new ArrayList<>();
            for (var t : tickets) {
                if (num(t, "room_id") != roomId) continue;
                Map<String, Object> safe = new LinkedHashMap<>();
                safe.put("ticketNumber", t.get("ticket_number"));
                safe.put("status", t.get("status"));
                safe.put("patientShort", maskName(str(t, "patient_name")));
                safe.put("doctorName", t.get("doctor_name"));
                String st = str(t, "status");
                if ("CALLED".equals(st) || "IN_PROGRESS".equals(st)) active = safe;
                else if ("WAITING".equals(st)) waiting.add(safe);
            }
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("roomId", roomId);
            item.put("roomCode", room.get("code"));
            item.put("roomName", room.get("name"));
            item.put("location", room.get("location"));
            item.put("active", active);
            item.put("waiting", waiting);
            board.add(item);
        }
        return Map.of("date", today.toString(), "updatedAt", LocalTime.now(Input.ZONE).toString().substring(0, 8), "rooms", board);
    }

    private static String maskName(String fullName) {
        if (fullName == null || fullName.isBlank()) return "Bệnh nhân";
        String[] parts = fullName.trim().split("\\s+");
        if (parts.length == 1) return parts[0];
        return parts[0] + " " + parts[parts.length - 1].charAt(0) + ".";
    }

    Object patientHistory(Connection c, User u, Input in) throws SQLException {
        require(u, DOCTOR, ADMIN);
        long patientId = in.id("patientId");
        var patient = found(one(c, """
            SELECT id, code, full_name, date_of_birth, gender, phone, email, address
            FROM patients WHERE id=?""", patientId));
        var visits = rows(c, """
            SELECT v.id, v.status, v.examination_content, v.diagnosis, v.icd_code, v.follow_up_date,
                   v.notes, v.started_at, v.ended_at, d.full_name AS doctor_name, s.name AS specialty_name,
                   a.code AS appointment_code, a.appointment_date
            FROM visits v
            JOIN queue_tickets q ON q.id = v.queue_ticket_id
            JOIN appointments a ON a.id = q.appointment_id
            JOIN doctors d ON d.id = a.doctor_id
            JOIN specialties s ON s.id = a.specialty_id
            WHERE a.patient_id=? ORDER BY v.started_at DESC LIMIT 20""", patientId);
        var labs = rows(c, """
            SELECT o.lab_order_id AS id, o.lab_test_name, o.status, o.created_at, o.reported_at,
                   r.result_text, t.unit, t.reference_range
            FROM v_lab_order_summary o
            JOIN lab_tests t ON t.id = o.lab_test_id
            LEFT JOIN lab_results r ON r.id = o.lab_result_id
            WHERE o.patient_id=? ORDER BY o.created_at DESC LIMIT 20""", patientId);
        var intakes = rows(c, """
            SELECT i.appointment_id, a.code AS appointment_code, a.appointment_date,
                   i.symptoms, i.onset, i.medications, i.allergies, i.updated_at
            FROM appointment_intakes i
            JOIN appointments a ON a.id = i.appointment_id
            WHERE a.patient_id=? ORDER BY i.updated_at DESC LIMIT 5""", patientId);
        return Map.of("patient", patient, "visits", visits, "labs", labs, "intakes", intakes);
    }

    Object getPrescription(Connection c, User u, Input in) throws SQLException {
        require(u, ADMIN, DOCTOR, PATIENT, RECEPTION);
        long visitId = in.id("visitId");
        var visit = found(one(c, """
            SELECT v.id, v.status, v.examination_content, v.diagnosis, v.icd_code, v.follow_up_date, v.notes,
                   v.started_at, v.ended_at,
                   a.id AS appointment_id, a.code AS appointment_code, a.appointment_date, a.patient_id, a.doctor_id,
                   p.code AS patient_code, p.full_name AS patient_name, p.date_of_birth, p.gender, p.phone, p.address,
                   rel.full_name AS relative_name, rel.relationship AS relative_relationship,
                   rel.date_of_birth AS relative_dob, rel.gender AS relative_gender,
                   d.full_name AS doctor_name, d.degree AS doctor_degree, s.name AS specialty_name
            FROM visits v
            JOIN queue_tickets q ON q.id = v.queue_ticket_id
            JOIN appointments a ON a.id = q.appointment_id
            JOIN patients p ON p.id = a.patient_id
            LEFT JOIN patient_relatives rel ON rel.id = a.relative_id
            JOIN doctors d ON d.id = a.doctor_id
            JOIN specialties s ON s.id = a.specialty_id
            WHERE v.id=?""", visitId));
        if (u.role().equals(PATIENT) && num(visit, "patient_id") != u.profileId()) forbidden();
        if (u.role().equals(DOCTOR) && num(visit, "doctor_id") != u.profileId()) forbidden();

        var presc = one(c, "SELECT id, notes, created_at, updated_at FROM prescriptions WHERE visit_id=?", visitId);
        List<Map<String, Object>> items = presc == null ? List.of() : rows(c, """
            SELECT id, medicine_id, medicine_name, unit, dosage, quantity, unit_price
            FROM prescription_items WHERE prescription_id=? ORDER BY id""", num(presc, "id"));
        var clinic = new LinkedHashMap<String, String>();
        for (var s : rows(c, "SELECT setting_key, setting_value FROM clinic_settings")) {
            clinic.put(str(s, "setting_key"), str(s, "setting_value"));
        }
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("visit", visit);
        result.put("prescription", presc);
        result.put("items", items);
        result.put("clinic", clinic);
        return result;
    }

    long savePrescription(Connection c, User u, Input in) throws SQLException {
        require(u, DOCTOR);
        long visitId = in.id("visitId");
        // MariaDB-compatible locking: lock visits first, then read joined metadata
        found(one(c, "SELECT id FROM visits WHERE id=? FOR UPDATE", visitId));
        var visit = found(one(c, """
            SELECT v.status, a.id AS appointment_id, a.doctor_id, a.patient_id, p.user_id AS patient_uid
            FROM visits v
            JOIN queue_tickets q ON q.id = v.queue_ticket_id
            JOIN appointments a ON a.id = q.appointment_id
            JOIN patients p ON p.id = a.patient_id
            WHERE v.id=?""", visitId));
        if (num(visit, "doctor_id") != u.profileId()) forbidden();
        long apptId = num(visit, "appointment_id");
        // Block editing prescription if invoice is already PAID or REFUNDED!
        var existingInv = one(c, "SELECT id, status FROM invoices WHERE appointment_id=? FOR UPDATE", apptId);
        if (existingInv != null && !"UNPAID".equals(str(existingInv, "status"))) {
            throw state("Hóa đơn của lượt khám này đã thanh toán/hoàn tiền. Không thể sửa đơn thuốc làm sai lệch viện phí và kho thuốc.");
        }

        String notes = in.optional("notes", 500);
        var itemsArray = in.array("items");
        if (itemsArray.isEmpty()) throw new Fault("VALIDATION_ERROR", "Vui lòng thêm ít nhất một thuốc trong đơn.");

        var existing = one(c, "SELECT id FROM prescriptions WHERE visit_id=? FOR UPDATE", visitId);
        long prescId;
        if (existing == null) {
            prescId = insert(c, "INSERT INTO prescriptions(visit_id, doctor_id, notes) VALUES(?,?,?)",
                visitId, u.profileId(), notes);
        } else {
            prescId = num(existing, "id");
            // Restore previously deducted medicine stock before re-applying updated quantities
            var prevItems = rows(c, "SELECT medicine_id, quantity FROM prescription_items WHERE prescription_id=?", prescId);
            for (var prev : prevItems) {
                if (prev.get("medicine_id") instanceof Number mid) {
                    long mId = mid.longValue();
                    int prevQty = (int) num(prev, "quantity");
                    one(c, "SELECT id FROM medicines WHERE id=? FOR UPDATE", mId);
                    update(c, "UPDATE medicines SET stock_qty = stock_qty + ? WHERE id=?", prevQty, mId);
                }
            }
            update(c, "UPDATE prescriptions SET notes=? WHERE id=?", notes, prescId);
            update(c, "DELETE FROM prescription_items WHERE prescription_id=?", prescId);
        }

        List<String> lowStockAlerts = new ArrayList<>();
        Set<Long> seenMedIds = new HashSet<>();
        for (JsonElement el : itemsArray) {
            if (!el.isJsonObject()) throw Input.invalid("items");
            Input itemIn = new Input((JsonObject) el);
            Long medId = itemIn.optionalId("medicineId");
            if (medId != null && !seenMedIds.add(medId)) {
                throw new Fault("VALIDATION_ERROR", "Thuốc bị trùng dòng trong cùng một đơn. Vui lòng gộp số lượng vào 1 dòng duy nhất.");
            }
            int qty = itemIn.integer("quantity", 1, 1000);
            String dosage = itemIn.text("dosage", 250);
            String medName;
            String unit;
            int unitPrice;
            if (medId != null) {
                var med = found(one(c, "SELECT name, unit, unit_price, stock_qty FROM medicines WHERE id=? FOR UPDATE", medId));
                medName = str(med, "name");
                unit = Objects.requireNonNullElse(itemIn.optional("unit", 30), str(med, "unit"));
                unitPrice = (int) num(med, "unit_price");
                int available = (int) num(med, "stock_qty");
                if (available < qty) {
                    throw state("Thuốc " + medName + " chỉ còn " + available + " " + unit + " trong kho (yêu cầu " + qty + ").");
                }
                int remaining = available - qty;
                update(c, "UPDATE medicines SET stock_qty=? WHERE id=?", remaining, medId);
                if (remaining <= 20) {
                    lowStockAlerts.add(medName + " (còn " + remaining + " " + unit + ")");
                }
            } else {
                medName = itemIn.text("medicineName", 150);
                unit = Objects.requireNonNullElse(itemIn.optional("unit", 30), "Viên");
                unitPrice = Objects.requireNonNullElse(itemIn.optionalInt("unitPrice", 0, 50_000_000), 0);
            }
            insert(c, """
                INSERT INTO prescription_items(prescription_id, medicine_id, medicine_name, unit, dosage, quantity, unit_price)
                VALUES(?,?,?,?,?,?,?)""", prescId, medId, medName, unit, dosage, qty, unitPrice);
        }

        if (!lowStockAlerts.isEmpty()) {
            BillingAndReviews.notifyUsers(c, BillingAndReviews.usersByRoles(c, ADMIN), "MEDICINE_LOW_STOCK",
                "Cảnh báo thuốc sắp hết tồn kho",
                "Các thuốc cần nhập thêm: " + String.join(", ", lowStockAlerts));
        }

        // Automatically synchronize UNPAID invoice medicine_fee & total_amount immediately!
        if (existingInv != null && "UNPAID".equals(str(existingInv, "status"))) {
            BillingAndReviews.upsertInvoiceForAppointment(c, apptId, u.userId());
        }

        if (visit.get("patient_uid") instanceof Number n) {
            BillingAndReviews.notifyUsers(c, Set.of(n.longValue()), "VISIT_COMPLETED",
                "Đơn thuốc điện tử đã sẵn sàng",
                "Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.");
        }
        return prescId;
    }

    Map<String, Object> walkIn(Connection c, User u, Input in) throws SQLException {
        require(u, ADMIN, RECEPTION);
        long patientId = in.id("patientId");
        Long relativeId = in.optionalId("relativeId");
        long doctorId = in.id("doctorId");
        long specialtyId = in.id("specialtyId");
        Long requestedRoom = in.optionalId("roomId");
        String reason = Objects.requireNonNullElse(in.optional("reason", 500), "Khám trực tiếp tại quầy (Walk-in)");
        LocalDate today = LocalDate.now(Input.ZONE);
        LocalTime now = LocalTime.now(Input.ZONE).withSecond(0).withNano(0);

        Booking.lockDoctor(c, doctorId);
        Booking.assertActive(c, "patients", patientId);
        if (relativeId != null) {
            var rel = found(one(c, "SELECT patient_id FROM patient_relatives WHERE id=?", relativeId));
            if (num(rel, "patient_id") != patientId) forbidden();
        }
        var doc = found(one(c, "SELECT specialty_id, is_active FROM doctors WHERE id=?", doctorId));
        if (!active(doc) || num(doc, "specialty_id") != specialtyId) throw state("Bác sĩ hoặc chuyên khoa không phù hợp.");

        // Prevent duplicate active queue ticket for same patient + doctor today
        if (one(c, """
            SELECT q.id FROM queue_tickets q JOIN appointments a ON a.id = q.appointment_id
            WHERE a.patient_id=? AND a.doctor_id=? AND q.queue_date=? AND q.status IN ('WAITING','CALLED','IN_PROGRESS') LIMIT 1
            """, patientId, doctorId, today) != null) {
            throw state("Bệnh nhân đã có số thứ tự đang chờ/khám với bác sĩ này hôm nay.");
        }
        // Prevent accidentally creating a duplicate walk-in when the patient ALREADY has a booked appointment today!
        var bookedToday = one(c, """
            SELECT code FROM appointments
            WHERE patient_id=? AND doctor_id=? AND appointment_date=? AND status IN ('PENDING','CONFIRMED') LIMIT 1
            """, patientId, doctorId, today);
        if (bookedToday != null) {
            throw state("Bệnh nhân đã có lịch hẹn hôm nay với bác sĩ này (mã " + str(bookedToday, "code")
                + "). Vui lòng bấm Check-in tại màn hình Lịch khám thay vì tạo Walk-in mới.");
        }

        // Only allow Walk-in into an active shift that STILL HAS TIME REMAINING today (never backdate into the past!)
        var shift = one(c, """
            SELECT room_id, start_time, end_time FROM doctor_schedules
            WHERE doctor_id=? AND work_date=? AND is_active
              AND (? IS NULL OR room_id=?)
              AND end_time > ?
            ORDER BY start_time LIMIT 1""", doctorId, today, requestedRoom, requestedRoom, now);
        if (shift == null) {
            throw new Fault("OUTSIDE_SCHEDULE",
                "Bác sĩ hiện không còn ca trực nào đang mở hôm nay. Vui lòng đặt lịch hẹn cho ngày tiếp theo.");
        }

        long roomId = num(shift, "room_id");
        found(one(c, "SELECT id FROM rooms WHERE id=? FOR UPDATE", roomId));
        Booking.assertActive(c, "rooms", roomId);

        LocalTime shiftStart = LocalTime.parse(str(shift, "start_time"));
        LocalTime shiftEnd = LocalTime.parse(str(shift, "end_time"));
        LocalTime slotStart = now.isBefore(shiftStart) ? shiftStart : now;
        LocalTime chosenStart = null, chosenEnd = null;
        for (LocalTime cur = slotStart; !cur.plusMinutes(15).isAfter(shiftEnd); cur = cur.plusMinutes(15)) {
            LocalTime nxt = cur.plusMinutes(15);
            boolean conflict = one(c, """
                SELECT id FROM appointments WHERE appointment_date=? AND status<>'CANCELLED'
                  AND (doctor_id=? OR room_id=? OR patient_id=?) AND start_time<? AND end_time>? LIMIT 1
                """, today, doctorId, roomId, patientId, nxt, cur) != null;
            if (!conflict) { chosenStart = cur; chosenEnd = nxt; break; }
        }
        if (chosenStart == null) throw new Fault("APPOINTMENT_CONFLICT", "Ca trực hôm nay của bác sĩ/phòng đã kín lịch.");

        String apptCode = Catalog.code("WL");
        long apptId = insert(c, """
            INSERT INTO appointments(code,patient_id,relative_id,doctor_id,specialty_id,room_id,appointment_date,
                start_time,end_time,reason,status,version,created_by)
            VALUES(?,?,?,?,?,?,?,?,?,?,'CONFIRMED',1,?)""",
            apptCode, patientId, relativeId, doctorId, specialtyId, roomId, today, chosenStart, chosenEnd, reason, u.userId());
        Booking.log(c, apptId, u, "CREATED", null, Wire.JSON.toJson(Map.of("status", "CONFIRMED", "walkIn", true)));

        update(c, """
            INSERT INTO queue_counters(room_id,queue_date,last_number) VALUES(?,?,0)
            ON DUPLICATE KEY UPDATE last_number=last_number""", roomId, today);
        var counter = one(c, "SELECT last_number FROM queue_counters WHERE room_id=? AND queue_date=? FOR UPDATE", roomId, today);
        long number = num(counter, "last_number") + 1;
        update(c, "UPDATE queue_counters SET last_number=? WHERE room_id=? AND queue_date=?", number, roomId, today);
        long ticketId = insert(c, """
            INSERT INTO queue_tickets(appointment_id,room_id,queue_date,ticket_number,checked_in_by)
            VALUES(?,?,?,?,?)""", apptId, roomId, today, number, u.userId());
        Booking.setStatus(c, u, apptId, "CONFIRMED", "CHECKED_IN", "CHECKED_IN");
        Booking.notifyPatientOfAppointment(c, apptId, "PATIENT_CHECKED_IN",
            "Tiếp đón Walk-in · Số #" + number,
            "Bạn đã được cấp số thứ tự #" + number + ". Vui lòng chờ gọi tên tại phòng khám.");

        return Map.of("id", ticketId, "appointmentId", apptId, "code", apptCode, "ticketNumber", number, "roomId", roomId);
    }

    long queue(Connection c, User u, Input in, String action) throws SQLException {
        if (action.equals("QUEUE_CHECK_IN")) {
            require(u, ADMIN, RECEPTION);
            return checkIn(c, u, in.id("appointmentId"));
        }
        if (action.equals("QUEUE_CANCEL")) {
            require(u, ADMIN, RECEPTION);
            long ticket = in.id("ticketId");
            var row = found(one(c, "SELECT id, appointment_id, status FROM queue_tickets WHERE id=? FOR UPDATE", ticket));
            String st = str(row, "status");
            if (!Set.of("WAITING", "CALLED").contains(st)) {
                throw state("Chỉ hủy được phiếu đang chờ hoặc đang gọi (chưa vào khám).");
            }
            long apptId = num(row, "appointment_id");
            var appt = Booking.appointment(c, apptId, true);
            update(c, "UPDATE queue_tickets SET status='SKIPPED' WHERE id=?", ticket);
            Booking.setStatus(c, u, apptId, str(appt, "status"), "CANCELLED", "CANCELLED");
            Booking.notifyPatientOfAppointment(c, apptId, "APPOINTMENT_CANCELLED", "Đã hủy phiếu chờ",
                "Phiếu thứ tự chờ khám của bạn đã được hủy theo yêu cầu tại quầy.");
            return ticket;
        }
        if (action.equals("QUEUE_REQUEUE")) {
            require(u, ADMIN, RECEPTION, DOCTOR);
            long ticket = in.id("ticketId");
            var row = found(one(c, """
                SELECT q.id, q.appointment_id, q.room_id, q.queue_date, q.status, a.doctor_id, a.status AS appt_status
                FROM queue_tickets q JOIN appointments a ON a.id = q.appointment_id
                WHERE q.id=?""", ticket));
            if (u.role().equals(DOCTOR) && num(row, "doctor_id") != u.profileId()) forbidden();
            found(one(c, "SELECT id FROM queue_tickets WHERE id=? FOR UPDATE", ticket));
            String st = str(row, "status");
            if (!Set.of("CALLED", "SKIPPED").contains(st)) {
                throw state("Chỉ có thể đưa lại hàng đợi phiếu đang gọi hoặc vắng mặt.");
            }
            long apptId = num(row, "appointment_id");
            if ("CANCELLED".equals(str(row, "appt_status")) || "COMPLETED".equals(str(row, "appt_status"))) {
                throw state("Lịch khám này đã đóng, không thể đưa lại hàng đợi.");
            }
            long roomId = num(row, "room_id");
            LocalDate qDate = LocalDate.parse(str(row, "queue_date"));
            var counter = one(c, "SELECT last_number FROM queue_counters WHERE room_id=? AND queue_date=? FOR UPDATE", roomId, qDate);
            long nextNum = (counter == null ? 0 : num(counter, "last_number")) + 1;
            update(c, "UPDATE queue_counters SET last_number=? WHERE room_id=? AND queue_date=?", nextNum, roomId, qDate);
            update(c, "UPDATE queue_tickets SET status='WAITING', ticket_number=? WHERE id=?", nextNum, ticket);
            Booking.setStatus(c, u, apptId, str(row, "appt_status"), "CHECKED_IN", "CHECKED_IN");
            Booking.notifyPatientOfAppointment(c, apptId, "QUEUE_UPDATED", "Đưa lại vào hàng đợi · Số #" + nextNum,
                "Bạn đã được cấp lại số #" + nextNum + " cuối hàng đợi. Vui lòng chú ý khi được gọi tên.");
            return ticket;
        }
        require(u, DOCTOR);
        Booking.lockDoctor(c, u.profileId());
        if (action.equals("QUEUE_CALL")) {
            Long room = in.optionalId("roomId");
            if (one(c, """
                SELECT q.id FROM queue_tickets q JOIN appointments a ON a.id=q.appointment_id
                WHERE a.doctor_id=? AND q.queue_date=CURRENT_DATE AND q.status IN ('CALLED','IN_PROGRESS') LIMIT 1
                """, u.profileId()) != null) throw state("Hãy xử lý phiếu đang gọi hoặc đang khám hôm nay.");
            var next = one(c, """
                SELECT q.id, q.ticket_number, q.appointment_id, q.room_id FROM queue_tickets q
                JOIN appointments a ON a.id=q.appointment_id
                WHERE a.doctor_id=? AND (? IS NULL OR q.room_id=?) AND q.queue_date=CURRENT_DATE AND q.status='WAITING'
                ORDER BY q.ticket_number LIMIT 1
                """, u.profileId(), room, room);
            if (next == null) throw state("Hiện không có bệnh nhân nào đang chờ khám của bạn hôm nay.");
            long id = num(next, "id");
            update(c, "UPDATE queue_tickets SET status='CALLED' WHERE id=?", id);
            Booking.notifyPatientOfAppointment(c, num(next, "appointment_id"), "QUEUE_UPDATED",
                "Mời vào phòng khám – Số #" + next.get("ticket_number"),
                "Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.");
            return id;
        }
        long ticket = in.id("ticketId");
        var row = found(one(c, """
            SELECT q.appointment_id,q.status,a.doctor_id,a.status AS appointment_status
            FROM queue_tickets q JOIN appointments a ON a.id=q.appointment_id WHERE q.id=?
            """, ticket));
        if (num(row, "doctor_id") != u.profileId()) forbidden();
        long appointment = num(row, "appointment_id");
        Booking.appointment(c, appointment, true);
        String current = str(row, "status"), appointmentStatus = str(row, "appointment_status");
        if (action.equals("QUEUE_SKIP")) {
            requireStatus(current, "CALLED");
            update(c, "UPDATE queue_tickets SET status='SKIPPED' WHERE id=?", ticket);
            Booking.setStatus(c, u, appointment, appointmentStatus, "NO_SHOW", "NO_SHOW");
            return ticket;
        }
        if (action.equals("VISIT_START")) {
            requireStatus(current, "CALLED");
            update(c, "UPDATE queue_tickets SET status='IN_PROGRESS' WHERE id=?", ticket);
            Booking.setStatus(c, u, appointment, appointmentStatus, "IN_PROGRESS", "VISIT_STARTED");
            return insert(c, "INSERT INTO visits(queue_ticket_id) VALUES(?)", ticket);
        }
        requireStatus(current, "IN_PROGRESS");
        var visit = found(one(c, "SELECT id, examination_content, diagnosis FROM visits WHERE queue_ticket_id=? FOR UPDATE", ticket));
        long visitId = num(visit, "id");
        if (action.equals("VISIT_SAVE")) {
            LocalDate followUp = in.optionalDate("followUpDate");
            if (followUp != null && followUp.isBefore(LocalDate.now(Input.ZONE))) {
                throw new Fault("VALIDATION_ERROR", "Ngày hẹn tái khám không thể nằm trong quá khứ.");
            }
            update(c, """
                UPDATE visits SET examination_content=?, diagnosis=?, icd_code=?, follow_up_date=?, notes=?
                WHERE id=?""",
                in.optional("content", 2000),
                in.optional("diagnosis", 500),
                in.optional("icdCode", 20),
                followUp,
                in.optional("notes", 2000),
                visitId);
            return visitId;
        }
        // STRICT CLINICAL VALIDATION BEFORE COMPLETING A VISIT!
        String examContent = str(visit, "examination_content");
        String diag = str(visit, "diagnosis");
        if (examContent == null || examContent.isBlank() || diag == null || diag.isBlank()) {
            throw state("Vui lòng bấm 'Ghi khám & Chẩn đoán' (nhập Nội dung khám và Chẩn đoán bệnh) trước khi hoàn thành lượt khám.");
        }
        var pendingLabs = one(c, """
            SELECT COUNT(*) AS cnt FROM lab_orders
            WHERE visit_id=? AND status IN ('PENDING','PROCESSING')""", visitId);
        if (pendingLabs != null && num(pendingLabs, "cnt") > 0) {
            throw state("Còn " + num(pendingLabs, "cnt") + " phiếu xét nghiệm chưa có kết quả. Vui lòng đợi KTV trả kết quả hoặc hủy chỉ định trước khi hoàn thành khám.");
        }
        update(c, "UPDATE visits SET status='COMPLETED',ended_at=CURRENT_TIMESTAMP WHERE id=?", visitId);
        update(c, "UPDATE queue_tickets SET status='COMPLETED' WHERE id=?", ticket);
        Booking.setStatus(c, u, appointment, appointmentStatus, "COMPLETED", "VISIT_COMPLETED");
        // Auto-generate or refresh UNPAID invoice for billing desk & notify both Patient and Reception!
        BillingAndReviews.upsertInvoiceForAppointment(c, appointment, u.userId());
        Booking.notifyPatientOfAppointment(c, appointment, "VISIT_COMPLETED",
            "Lượt khám đã hoàn thành",
            "Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, thanh toán hóa đơn và gửi đánh giá.");
        BillingAndReviews.notifyUsers(c, BillingAndReviews.usersByRoles(c, RECEPTION, ADMIN), "INVOICE_UPDATED",
            "Có hóa đơn mới cần thu phí",
            "Bác sĩ vừa hoàn thành lượt khám #" + visitId + ". Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.");
        return visitId;
    }

    private static long checkIn(Connection c, User u, long appointment) throws SQLException {
        var before = Booking.appointment(c, appointment, false);
        Booking.lockDoctor(c, num(before, "doctor_id"));
        var row = Booking.lockedAppointment(c, appointment, before);
        var existing = one(c, "SELECT id FROM queue_tickets WHERE appointment_id=?", appointment);
        if (existing != null) return num(existing, "id");
        String st = str(row, "status");
        if (!Set.of("PENDING", "CONFIRMED").contains(st)) {
            throw state("Chỉ check-in lịch ở trạng thái Chờ xác nhận hoặc Đã xác nhận.");
        }
        LocalDate day = LocalDate.now(Input.ZONE);
        if (!day.toString().equals(str(row, "appointment_date"))) throw state("Chỉ check-in cho lịch hôm nay.");
        long room = num(row, "room_id");
        update(c, """
            INSERT INTO queue_counters(room_id,queue_date,last_number) VALUES(?,?,0)
            ON DUPLICATE KEY UPDATE last_number=last_number
            """, room, day);
        var counter = one(c, "SELECT last_number FROM queue_counters WHERE room_id=? AND queue_date=? FOR UPDATE", room, day);
        long number = num(counter, "last_number") + 1;
        update(c, "UPDATE queue_counters SET last_number=? WHERE room_id=? AND queue_date=?", number, room, day);
        long ticket = insert(c, """
            INSERT INTO queue_tickets(appointment_id,room_id,queue_date,ticket_number,checked_in_by)
            VALUES(?,?,?,?,?)""", appointment, room, day, number, u.userId());
        Booking.setStatus(c, u, appointment, st, "CHECKED_IN", "CHECKED_IN");
        Booking.notifyPatientOfAppointment(c, appointment, "PATIENT_CHECKED_IN",
            "Đã Check-in · Số thứ tự #" + number,
            "Bạn đã được cấp số thứ tự #" + number + ". Vui lòng chờ gọi tên tại sảnh.");
        return ticket;
    }

    long lab(Connection c, User u, Input in, String action) throws SQLException {
        if (action.equals("LAB_CREATE")) {
            require(u, DOCTOR);
            long visit = in.id("visitId"), test = in.id("labTestId");
            // MariaDB 10.4 + MySQL 8 compatible locking: lock visits row directly instead of `FOR UPDATE OF v`
            found(one(c, "SELECT id FROM visits WHERE id=? FOR UPDATE", visit));
            var row = found(one(c, """
                SELECT v.status, a.doctor_id FROM visits v
                JOIN queue_tickets q ON q.id = v.queue_ticket_id
                JOIN appointments a ON a.id = q.appointment_id
                WHERE v.id=?""", visit));
            if (num(row, "doctor_id") != u.profileId()) forbidden();
            requireStatus(str(row, "status"), "IN_PROGRESS");
            if (!active(found(one(c, "SELECT is_active FROM lab_tests WHERE id=?", test)))) throw state("Loại xét nghiệm đã ngừng.");
            long orderId = insert(c, "INSERT INTO lab_orders(visit_id,lab_test_id,instructions) VALUES(?,?,?)",
                visit, test, in.optional("instructions", 500));
            BillingAndReviews.notifyUsers(c, BillingAndReviews.usersByRoles(c, LAB), "LAB_ORDER_CREATED",
                "Yêu cầu xét nghiệm mới #" + orderId, "Bác sĩ vừa tạo chỉ định xét nghiệm mới cần tiếp nhận.");
            return orderId;
        }
        require(u, ADMIN, DOCTOR, LAB);
        long id = in.id("id");
        // MariaDB 10.4 + MySQL 8 compatible locking: lock lab_orders row directly instead of `FOR UPDATE OF o`
        found(one(c, "SELECT id FROM lab_orders WHERE id=? FOR UPDATE", id));
        var row = found(one(c, """
            SELECT o.assigned_to, o.status, a.id AS appointment_id, a.doctor_id
            FROM lab_orders o
            JOIN visits v ON v.id = o.visit_id
            JOIN queue_tickets q ON q.id = v.queue_ticket_id
            JOIN appointments a ON a.id = q.appointment_id
            WHERE o.id=?""", id));
        String status = str(row, "status");
        if (action.equals("LAB_CANCEL")) {
            if (u.role().equals(ADMIN)) {
                if (!Set.of("PENDING", "PROCESSING").contains(status)) {
                    throw state("Chỉ hủy được phiếu xét nghiệm đang chờ hoặc đang xử lý.");
                }
            } else if (u.role().equals(DOCTOR)) {
                if (num(row, "doctor_id") != u.profileId()) forbidden();
                requireStatus(status, "PENDING");
            } else {
                requireStatus(status, "PROCESSING");
                assigned(u, row);
            }
            update(c, "UPDATE lab_orders SET status='CANCELLED',cancellation_reason=? WHERE id=?",
                in.text("reason", 500), id);
        } else {
            require(u, LAB);
            if (action.equals("LAB_ACCEPT")) {
                requireStatus(status, "PENDING");
                update(c, "UPDATE lab_orders SET status='PROCESSING',assigned_to=? WHERE id=?", u.userId(), id);
            } else {
                requireStatus(status, "PROCESSING");
                assigned(u, row);
                update(c, "INSERT INTO lab_results(lab_order_id,reported_by,result_text) VALUES(?,?,?)",
                    id, u.userId(), in.text("result", 2000));
                update(c, "UPDATE lab_orders SET status='COMPLETED' WHERE id=?", id);
                Booking.notifyPatientOfAppointment(c, num(row, "appointment_id"), "LAB_RESULT_UPDATED",
                    "Đã có kết quả xét nghiệm #" + id,
                    "Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.");
            }
        }
        return id;
    }

    private static void assigned(User user, Map<String, Object> order) {
        if (order.get("assigned_to") == null || num(order, "assigned_to") != user.userId()) forbidden();
    }

    private static void requireStatus(String status, String expected) {
        if (!expected.equals(status)) throw state("Trạng thái hiện tại không cho phép thao tác.");
    }
}
