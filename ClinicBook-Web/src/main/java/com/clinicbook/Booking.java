package com.clinicbook;

import java.sql.*;
import java.time.*;
import java.util.*;
import static com.clinicbook.ClinicService.*;
import static com.clinicbook.Database.*;

final class Booking {
    private static final int MIN_DURATION_MINUTES = 15;
    private static final int MAX_DURATION_MINUTES = 120;

    private record Slot(long doctor, long room, LocalDate day, LocalTime start, LocalTime end) {
        static Slot from(Input input, boolean enforceDuration) {
            var slot = new Slot(input.id("doctorId"), input.id("roomId"), input.date("date"),
                input.time("startTime"), input.time("endTime"));
            if (!slot.start.isBefore(slot.end)) throw Input.invalid("endTime");
            if (enforceDuration) {
                long mins = Duration.between(slot.start, slot.end).toMinutes();
                if (mins < MIN_DURATION_MINUTES || mins > MAX_DURATION_MINUTES) {
                    throw new Fault("VALIDATION_ERROR",
                        "Thời lượng lịch khám phải từ " + MIN_DURATION_MINUTES + " đến " + MAX_DURATION_MINUTES + " phút.");
                }
            }
            return slot;
        }
    }

    Object list(Connection c, User user, Input in) throws SQLException {
        require(user, ADMIN, RECEPTION, DOCTOR, PATIENT);
        Long doctor = user.role().equals(DOCTOR) ? user.profileId() : in.optionalId("doctorId");
        Long patient = user.role().equals(PATIENT) ? user.profileId() :
            Set.of(RECEPTION, ADMIN).contains(user.role()) ? in.optionalId("patientId") : null;
        var day = in.optionalDate("date");
        String status = in.optional("status", 24);
        String q = Catalog.search(in);
        return rows(c, """
            SELECT v.appointment_id AS id, v.appointment_code AS code, v.appointment_date, v.start_time, v.end_time,
                   v.status, v.version, v.reason, v.patient_id,
                   CASE WHEN rel.id IS NOT NULL THEN CONCAT(v.patient_name, ' (', rel.relationship, ': ', rel.full_name, ')') ELSE v.patient_name END AS patient_name,
                   v.doctor_id, v.doctor_name,
                   v.specialty_id, v.specialty_name, v.room_id, v.room_name,
                   a.relative_id, rel.full_name AS relative_name, rel.relationship AS relative_relationship,
                   i.id AS invoice_id, i.status AS invoice_status, i.total_amount AS invoice_total,
                   rv.id AS review_id, rv.rating AS review_rating
            FROM v_appointments_detail v
            JOIN appointments a ON a.id = v.appointment_id
            LEFT JOIN patient_relatives rel ON rel.id = a.relative_id
            LEFT JOIN invoices i ON i.appointment_id = v.appointment_id
            LEFT JOIN doctor_reviews rv ON rv.appointment_id = v.appointment_id
            WHERE (? IS NULL OR v.doctor_id=?) AND (? IS NULL OR v.patient_id=?)
              AND (? IS NULL OR v.appointment_date=?) AND (? IS NULL OR v.status=?)
              AND (v.appointment_code LIKE ? ESCAPE '!' OR v.patient_name LIKE ? ESCAPE '!' OR v.doctor_name LIKE ? ESCAPE '!'
                   OR COALESCE(rel.full_name, '') LIKE ? ESCAPE '!')
            ORDER BY v.appointment_date DESC, v.start_time, v.appointment_id LIMIT 300
            """, doctor, doctor, patient, patient, day, day, status, status, q, q, q, q);
    }

    Object availableSlots(Connection c, User user, Input in) throws SQLException {
        long doctorId = in.id("doctorId");
        LocalDate day = in.date("date");
        Long excludeApptId = in.optionalId("excludeAppointmentId");
        Long patientId = user == null ? null : user.role().equals(PATIENT) ? user.profileId() : in.optionalId("patientId");
        int slotMinutes = 30;
        var setting = one(c, "SELECT setting_value FROM clinic_settings WHERE setting_key='slot_duration_minutes'");
        if (setting != null) {
            try {
                int parsed = Integer.parseInt(str(setting, "setting_value"));
                if (parsed >= 15 && parsed <= 120) slotMinutes = parsed;
            } catch (NumberFormatException ignored) {}
        }
        var shifts = rows(c, """
            SELECT s.id, s.room_id, r.code AS room_code, r.name AS room_name, s.start_time, s.end_time
            FROM doctor_schedules s
            JOIN doctors d ON d.id = s.doctor_id
            JOIN rooms r ON r.id = s.room_id
            WHERE s.doctor_id=? AND s.work_date=? AND s.is_active AND d.is_active AND r.is_active
            ORDER BY s.start_time""", doctorId, day);
        var booked = rows(c, """
            SELECT id, room_id, start_time, end_time
            FROM appointments
            WHERE appointment_date=? AND status <> 'CANCELLED'
              AND (doctor_id=? OR room_id IN (SELECT room_id FROM doctor_schedules WHERE doctor_id=? AND work_date=? AND is_active))
              AND (? IS NULL OR id <> ?)""", day, doctorId, doctorId, day, excludeApptId, excludeApptId);
        List<Map<String, Object>> patientBooked = patientId == null ? List.of() : rows(c, """
            SELECT id, start_time, end_time
            FROM appointments
            WHERE appointment_date=? AND status <> 'CANCELLED'
              AND patient_id=?
              AND (? IS NULL OR id <> ?)""", day, patientId, excludeApptId, excludeApptId);
        return sliceSlots(shifts, booked, patientBooked, day, slotMinutes, LocalDateTime.now(Input.ZONE));
    }

    static List<Map<String, Object>> sliceSlots(
        List<Map<String, Object>> shifts,
        List<Map<String, Object>> booked,
        LocalDate day,
        int slotMinutes,
        LocalDateTime now
    ) {
        return sliceSlots(shifts, booked, List.of(), day, slotMinutes, now);
    }

    static List<Map<String, Object>> sliceSlots(
        List<Map<String, Object>> shifts,
        List<Map<String, Object>> booked,
        List<Map<String, Object>> patientBooked,
        LocalDate day,
        int slotMinutes,
        LocalDateTime now
    ) {
        List<Map<String, Object>> slots = new ArrayList<>();
        for (var shift : shifts) {
            long roomId = num(shift, "room_id");
            LocalTime cursor = LocalTime.parse(str(shift, "start_time"));
            LocalTime shiftEnd = LocalTime.parse(str(shift, "end_time"));
            while (!cursor.plusMinutes(slotMinutes).isAfter(shiftEnd)) {
                LocalTime next = cursor.plusMinutes(slotMinutes);
                boolean inPast = !LocalDateTime.of(day, cursor).isAfter(now);
                boolean conflict = false;
                for (var b : booked) {
                    LocalTime bs = LocalTime.parse(str(b, "start_time"));
                    LocalTime be = LocalTime.parse(str(b, "end_time"));
                    if (bs.isBefore(next) && be.isAfter(cursor)) {
                        conflict = true;
                        break;
                    }
                }
                boolean patientConflict = false;
                if (!conflict) {
                    for (var pb : patientBooked) {
                        LocalTime bs = LocalTime.parse(str(pb, "start_time"));
                        LocalTime be = LocalTime.parse(str(pb, "end_time"));
                        if (bs.isBefore(next) && be.isAfter(cursor)) {
                            patientConflict = true;
                            break;
                        }
                    }
                }
                Map<String, Object> slot = new LinkedHashMap<>();
                slot.put("roomId", roomId);
                slot.put("roomCode", shift.get("room_code"));
                slot.put("roomName", shift.get("room_name"));
                slot.put("startTime", cursor.toString().substring(0, 5));
                slot.put("endTime", next.toString().substring(0, 5));
                slot.put("available", !inPast && !conflict && !patientConflict);
                slot.put("reason", inPast ? "PAST" : conflict ? "BOOKED" : patientConflict ? "PATIENT_CONFLICT" : "OPEN");
                slots.add(slot);
                cursor = next;
            }
        }
        return slots;
    }

    long change(Connection c, User user, Input in, String action) throws SQLException {
        if (action.equals("APPOINTMENT_CONFIRM")) require(user, ADMIN, RECEPTION);
        else require(user, ADMIN, RECEPTION, PATIENT);

        boolean creating = action.equals("APPOINTMENT_CREATE");
        boolean moving = action.equals("APPOINTMENT_RESCHEDULE");
        Long id = creating ? null : in.id("id");
        var before = creating ? null : appointment(c, id, false);
        Slot slot = creating || moving ? Slot.from(in, true) : null;
        lockResources(c, before, slot);
        if (before != null) {
            before = lockedAppointment(c, id, before);
            if (user.role().equals(PATIENT) && user.profileId() != num(before, "patient_id")) forbidden();
            var status = str(before, "status");
            if (in.version() != num(before, "version")) throw state("Lịch vừa thay đổi. Hãy làm mới dữ liệu.");
            if (action.equals("APPOINTMENT_CONFIRM")) {
                if (!status.equals("PENDING") || LocalDate.parse(str(before, "appointment_date")).isBefore(LocalDate.now(Input.ZONE))) {
                    throw state("Chỉ xác nhận lịch chờ của hôm nay hoặc ngày sau.");
                }
                long confirmedId = setStatus(c, user, id, status, "CONFIRMED", "CONFIRMED");
                notifyPatientOfAppointment(c, confirmedId, "APPOINTMENT_UPDATED", "Lịch khám đã được xác nhận",
                    "Lịch khám của bạn đã được lễ tân xác nhận. Vui lòng đến đúng giờ hẹn.");
                return confirmedId;
            }
            if (action.equals("APPOINTMENT_CANCEL")) {
                boolean isStaff = Set.of(ADMIN, RECEPTION).contains(user.role());
                if ("CHECKED_IN".equals(status)) {
                    var qt = one(c, "SELECT id, status FROM queue_tickets WHERE appointment_id=? FOR UPDATE", id);
                    if (qt != null) {
                        String qtStatus = str(qt, "status");
                        if (!"WAITING".equals(qtStatus) && !(isStaff && "CALLED".equals(qtStatus))) {
                            throw state("Bệnh nhân đang được gọi hoặc đang khám, không thể hủy lịch.");
                        }
                        update(c, "UPDATE queue_tickets SET status='SKIPPED' WHERE id=?", num(qt, "id"));
                    }
                    long cancelledId = setStatus(c, user, id, status, "CANCELLED", "CANCELLED");
                    notifyPatientOfAppointment(c, cancelledId, "APPOINTMENT_CANCELLED", "Lịch khám đã hủy",
                        "Lịch khám và số thứ tự chờ của bạn đã được hủy.");
                    return cancelledId;
                }
                if (!Set.of("PENDING", "CONFIRMED").contains(status)
                    || (!isStaff && !LocalDateTime.of(LocalDate.parse(str(before, "appointment_date")), LocalTime.parse(str(before, "start_time")))
                        .isAfter(LocalDateTime.now(Input.ZONE)))) {
                    throw state("Chỉ hủy lịch trước khi bắt đầu khám và chưa qua giờ hẹn.");
                }
                long cancelledId = setStatus(c, user, id, status, "CANCELLED", "CANCELLED");
                notifyPatientOfAppointment(c, cancelledId, "APPOINTMENT_CANCELLED", "Lịch khám đã hủy",
                    "Lịch khám của bạn đã được chuyển sang trạng thái Đã hủy.");
                return cancelledId;
            }
            if (!Set.of("PENDING", "CONFIRMED").contains(status)
                || !LocalDateTime.of(LocalDate.parse(str(before, "appointment_date")), LocalTime.parse(str(before, "start_time")))
                    .isAfter(LocalDateTime.now(Input.ZONE))) {
                throw state("Chỉ đổi lịch khi chưa check-in và chưa đến giờ hẹn.");
            }
        }

        long patient = creating ? user.role().equals(PATIENT) ? user.profileId() : in.id("patientId")
            : num(before, "patient_id");
        Long relativeId = in.optionalId("relativeId");
        long specialty = in.id("specialtyId");
        if (!LocalDateTime.of(slot.day, slot.start).isAfter(LocalDateTime.now(Input.ZONE))) {
            throw Input.invalid("date/startTime");
        }
        assertActive(c, "patients", patient);
        if (relativeId != null) {
            var rel = found(one(c, "SELECT patient_id FROM patient_relatives WHERE id=?", relativeId));
            if (num(rel, "patient_id") != patient) forbidden();
        }
        var doctor = found(one(c, "SELECT specialty_id,is_active,user_id FROM doctors WHERE id=?", slot.doctor));
        if (!active(doctor) || num(doctor, "specialty_id") != specialty) throw state("Bác sĩ hoặc chuyên khoa không phù hợp.");
        assertActive(c, "rooms", slot.room);
        assertActive(c, "specialties", specialty);
        if (one(c, """
            SELECT id FROM doctor_schedules WHERE doctor_id=? AND room_id=? AND work_date=?
            AND is_active AND start_time<=? AND end_time>=? LIMIT 1
            """, slot.doctor, slot.room, slot.day, slot.start, slot.end) == null) {
            throw new Fault("OUTSIDE_SCHEDULE", "Khung giờ phải nằm trong ca của bác sĩ tại phòng đã chọn.");
        }
        if (overlap(c, "appointments", "appointment_date", "patient_id", patient, slot, id)) {
            throw new Fault("PATIENT_CONFLICT", "Bệnh nhân đã có lịch khám khác trùng khung giờ này. Vui lòng chọn khung giờ khác.");
        }
        if (overlap(c, "appointments", "appointment_date", "doctor_id", slot.doctor, slot, id)
            || overlap(c, "appointments", "appointment_date", "room_id", slot.room, slot, id)) {
            throw new Fault("APPOINTMENT_CONFLICT", "Bác sĩ hoặc phòng đã có lịch giao với khung giờ này.");
        }
        String reason = in.text("reason", 500);
        if (creating) {
            String apptCode = Catalog.code("LH");
            long created = insert(c, """
                INSERT INTO appointments(code,patient_id,relative_id,doctor_id,specialty_id,room_id,appointment_date,
                    start_time,end_time,reason,created_by) VALUES(?,?,?,?,?,?,?,?,?,?,?)
                """, apptCode, patient, relativeId, slot.doctor, specialty, slot.room, slot.day,
                slot.start, slot.end, reason, user.userId());
            log(c, created, user, "CREATED", null, snapshot(c, created));
            Set<Long> targets = BillingAndReviews.usersByRoles(c, ADMIN, RECEPTION);
            if (doctor.get("user_id") instanceof Number n) targets.add(n.longValue());
            BillingAndReviews.notifyUsers(c, targets, "APPOINTMENT_CREATED",
                "Lịch khám mới " + apptCode,
                "Có lịch đặt khám ngày " + slot.day + " lúc " + slot.start.toString().substring(0, 5) + ".");
            return created;
        }
        String original = snapshot(c, id);
        boolean keepConfirmed = Set.of(ADMIN, RECEPTION).contains(user.role()) && "CONFIRMED".equals(str(before, "status"));
        String nextStatus = keepConfirmed ? "CONFIRMED" : "PENDING";
        update(c, """
            UPDATE appointments SET relative_id=?,doctor_id=?,specialty_id=?,room_id=?,appointment_date=?,start_time=?,end_time=?,
                reason=?,status=?,version=version+1 WHERE id=?
            """, relativeId, slot.doctor, specialty, slot.room, slot.day, slot.start, slot.end, reason, nextStatus, id);
        log(c, id, user, "RESCHEDULED", original, snapshot(c, id));
        notifyPatientOfAppointment(c, id, "APPOINTMENT_UPDATED", "Lịch khám đã được đổi giờ",
            "Lịch khám đã chuyển sang " + slot.day + " lúc " + slot.start.toString().substring(0, 5)
            + (keepConfirmed ? " (đã xác nhận)." : " (chờ xác nhận)."));
        return id;
    }

    static void notifyPatientOfAppointment(Connection c, long appointmentId, String eventType, String title, String message) throws SQLException {
        var row = one(c, """
            SELECT p.user_id AS patient_uid, d.user_id AS doctor_uid
            FROM appointments a
            JOIN patients p ON p.id = a.patient_id
            JOIN doctors d ON d.id = a.doctor_id
            WHERE a.id=?""", appointmentId);
        if (row == null) return;
        Set<Long> targets = new LinkedHashSet<>();
        if (row.get("patient_uid") instanceof Number n) targets.add(n.longValue());
        if (row.get("doctor_uid") instanceof Number n) targets.add(n.longValue());
        BillingAndReviews.notifyUsers(c, targets, eventType, title, message);
    }

    long schedule(Connection c, User user, Input in, String action) throws SQLException {
        require(user, ADMIN);
        Long id = in.optionalId("id");
        boolean disabling = action.equals("SCHEDULE_DISABLE");
        boolean enabling = action.equals("SCHEDULE_ENABLE");
        if (id == null && (disabling || enabling)) throw Input.invalid("id");
        if (enabling) {
            var before = found(one(c, "SELECT * FROM doctor_schedules WHERE id=?", id));
            Slot slot = new Slot(num(before, "doctor_id"), num(before, "room_id"),
                LocalDate.parse(str(before, "work_date")),
                LocalTime.parse(str(before, "start_time")),
                LocalTime.parse(str(before, "end_time")));
            lockResources(c, before, slot);
            if (overlap(c, "doctor_schedules", "work_date", "doctor_id", slot.doctor, slot, id)
                || overlap(c, "doctor_schedules", "work_date", "room_id", slot.room, slot, id)) {
                throw new Fault("SCHEDULE_CONFLICT", "Không thể kích hoạt lại vì đã có ca trùng bác sĩ hoặc phòng.");
            }
            update(c, "UPDATE doctor_schedules SET is_active=TRUE WHERE id=?", id);
            return id;
        }
        Slot slot = disabling ? null : Slot.from(in, false);
        if (slot != null && slot.day.isBefore(LocalDate.now(Input.ZONE))) throw Input.invalid("date");
        var before = id == null ? null : found(one(c, "SELECT * FROM doctor_schedules WHERE id=?", id));
        lockResources(c, before, slot);
        if (id != null) {
            var current = found(one(c, "SELECT * FROM doctor_schedules WHERE id=? FOR UPDATE", id));
            if (!current.equals(before)) throw state("Ca làm đã được cập nhật. Hãy thử lại.");
            if (one(c, """
                SELECT id FROM appointments WHERE doctor_id=? AND room_id=? AND appointment_date=?
                  AND appointment_date>=CURRENT_DATE AND status IN ('PENDING','CONFIRMED','CHECKED_IN','IN_PROGRESS')
                  AND start_time>=? AND end_time<=?
                  AND (? IS NULL OR doctor_id<>? OR room_id<>? OR appointment_date<>? OR start_time<? OR end_time>?)
                LIMIT 1
                """, before.get("doctor_id"), before.get("room_id"), before.get("work_date"),
                before.get("start_time"), before.get("end_time"), slot == null ? null : 1,
                slot == null ? null : slot.doctor, slot == null ? null : slot.room,
                slot == null ? null : slot.day, slot == null ? null : slot.start, slot == null ? null : slot.end) != null) {
                throw state("Thay đổi này làm lịch khám đã đặt mất ca phù hợp.");
            }
        }
        if (disabling) {
            update(c, "UPDATE doctor_schedules SET is_active=FALSE WHERE id=?", id);
            return id;
        }
        assertActive(c, "doctors", slot.doctor);
        assertActive(c, "rooms", slot.room);
        if (overlap(c, "doctor_schedules", "work_date", "doctor_id", slot.doctor, slot, id)
            || overlap(c, "doctor_schedules", "work_date", "room_id", slot.room, slot, id)) {
            throw new Fault("SCHEDULE_CONFLICT", "Ca làm trùng bác sĩ hoặc phòng.");
        }
        if (id == null) return insert(c, """
            INSERT INTO doctor_schedules(doctor_id,room_id,work_date,start_time,end_time) VALUES(?,?,?,?,?)
            """, slot.doctor, slot.room, slot.day, slot.start, slot.end);
        update(c, "UPDATE doctor_schedules SET doctor_id=?,room_id=?,work_date=?,start_time=?,end_time=?,is_active=TRUE WHERE id=?",
            slot.doctor, slot.room, slot.day, slot.start, slot.end, id);
        return id;
    }

    Map<String, Object> bulkSchedule(Connection c, User user, Input in) throws SQLException {
        require(user, ADMIN);
        long doctorId = in.id("doctorId");
        long roomId = in.id("roomId");
        LocalDate from = in.date("fromDate");
        LocalDate to = in.date("toDate");
        if (from.isBefore(LocalDate.now(Input.ZONE)) || to.isBefore(from) || to.isAfter(from.plusDays(62))) {
            throw new Fault("VALIDATION_ERROR", "Khoảng ngày tạo ca hàng loạt phải từ hôm nay và tối đa 62 ngày.");
        }
        LocalTime start = in.time("startTime");
        LocalTime end = in.time("endTime");
        if (!start.isBefore(end)) throw Input.invalid("endTime");

        String weekdaysRaw = Objects.requireNonNullElse(in.optional("weekdays", 40), "1,2,3,4,5,6");
        Set<Integer> allowedDays = new HashSet<>();
        for (String token : weekdaysRaw.split(",")) {
            String t = token.trim();
            if (!t.isEmpty()) {
                int dow = Integer.parseInt(t);
                if (dow >= 1 && dow <= 7) allowedDays.add(dow);
            }
        }
        if (allowedDays.isEmpty()) throw Input.invalid("weekdays");

        lockDoctor(c, doctorId);
        found(one(c, "SELECT id FROM rooms WHERE id=? FOR UPDATE", roomId));
        assertActive(c, "doctors", doctorId);
        assertActive(c, "rooms", roomId);

        int created = 0, skipped = 0;
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            if (!allowedDays.contains(day.getDayOfWeek().getValue())) continue;
            Slot slot = new Slot(doctorId, roomId, day, start, end);
            if (overlap(c, "doctor_schedules", "work_date", "doctor_id", doctorId, slot, null)
                || overlap(c, "doctor_schedules", "work_date", "room_id", roomId, slot, null)) {
                skipped++;
                continue;
            }
            insert(c, "INSERT INTO doctor_schedules(doctor_id,room_id,work_date,start_time,end_time) VALUES(?,?,?,?,?)",
                doctorId, roomId, day, start, end);
            created++;
        }
        return Map.of("created", created, "skipped", skipped, "id", doctorId);
    }

    private static boolean overlap(Connection c, String table, String date, String field,
                                   long resource, Slot slot, Long id) throws SQLException {
        String valid = table.equals("appointments") ? "status<>'CANCELLED'" : "is_active";
        return one(c, "SELECT id FROM " + table + " WHERE " + field + "=? AND " + date
            + "=? AND start_time<? AND end_time>? AND " + valid + " AND (? IS NULL OR id<>?) LIMIT 1",
            resource, slot.day, slot.end, slot.start, id, id) != null;
    }

    private static void lockResources(Connection c, Map<String, Object> old, Slot slot) throws SQLException {
        SortedSet<Long> doctors = new TreeSet<>(), rooms = new TreeSet<>();
        if (old != null) { doctors.add(num(old, "doctor_id")); rooms.add(num(old, "room_id")); }
        if (slot != null) { doctors.add(slot.doctor); rooms.add(slot.room); }
        for (long id : doctors) lockDoctor(c, id);
        for (long id : rooms) found(one(c, "SELECT id FROM rooms WHERE id=? FOR UPDATE", id));
    }

    static void assertActive(Connection c, String table, long id) throws SQLException {
        if (!active(found(one(c, "SELECT is_active FROM " + table + " WHERE id=? FOR UPDATE", id)))) {
            throw state("Bản ghi liên quan đã ngừng hoạt động.");
        }
    }

    static void lockDoctor(Connection c, long id) throws SQLException {
        found(one(c, "SELECT id FROM doctors WHERE id=? FOR UPDATE", id));
    }

    static Map<String, Object> appointment(Connection c, long id, boolean lock) throws SQLException {
        return found(one(c, """
            SELECT id,patient_id,doctor_id,room_id,appointment_date,start_time,status,version
            FROM appointments WHERE id=?""" + (lock ? " FOR UPDATE" : ""), id));
    }

    static Map<String, Object> lockedAppointment(Connection c, long id, Map<String, Object> before) throws SQLException {
        var current = appointment(c, id, true);
        if (num(current, "doctor_id") != num(before, "doctor_id") || num(current, "room_id") != num(before, "room_id")) {
            throw state("Phân công lịch vừa thay đổi. Hãy tải lại.");
        }
        return current;
    }

    static long setStatus(Connection c, User user, long id, String before, String after, String event) throws SQLException {
        update(c, "UPDATE appointments SET status=?,version=version+1 WHERE id=?", after, id);
        log(c, id, user, event, Wire.JSON.toJson(Map.of("status", before)), Wire.JSON.toJson(Map.of("status", after)));
        return id;
    }

    private static String snapshot(Connection c, long id) throws SQLException {
        return Objects.toString(one(c, """
            SELECT JSON_OBJECT('doctorId',doctor_id,'specialtyId',specialty_id,'roomId',room_id,
                               'appointmentDate',appointment_date,'startTime',start_time,'endTime',end_time,
                               'status',status) AS snapshot FROM appointments WHERE id=?
            """, id).get("snapshot"));
    }

    static void log(Connection c, long id, User user, String event, String before, String after) throws SQLException {
        update(c, "INSERT INTO appointment_logs(appointment_id,actor_user_id,action,before_data,after_data) VALUES(?,?,?,?,?)",
            id, user.userId(), event, before, after);
    }
}
