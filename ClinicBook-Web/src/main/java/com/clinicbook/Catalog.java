package com.clinicbook;

import org.mindrot.jbcrypt.BCrypt;
import java.sql.*;
import java.time.LocalDate;
import java.util.*;
import static com.clinicbook.ClinicService.*;
import static com.clinicbook.Database.*;

final class Catalog {
    record PatientDetails(String name, LocalDate birthday, String gender, String phone, String email, String address) {
        static PatientDetails read(Input in) {
            LocalDate birthday = in.date("dateOfBirth");
            if (birthday.isAfter(LocalDate.now(Input.ZONE))) throw Input.invalid("dateOfBirth");
            return new PatientDetails(in.text("fullName", 120), birthday,
                in.choice("gender", "FEMALE", "MALE", "OTHER", "UNSPECIFIED"),
                Catalog.phone(in), Catalog.email(in), in.optional("address", 255));
        }

        long insertProfile(Connection c, Long userId) throws SQLException {
            return insert(c, """
                INSERT INTO patients(user_id,code,full_name,date_of_birth,gender,phone,email,address)
                VALUES(?,?,?,?,?,?,?,?)""", userId, code("BN"), name, birthday, gender, phone, email, address);
        }
    }

    Object publicPortal(Connection c) throws SQLException {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("settings", settingsMap(c));
        result.put("specialties", rows(c, """
            SELECT s.id, s.code, s.name, s.description,
                   COUNT(DISTINCT d.id) AS doctor_count
            FROM specialties s
            LEFT JOIN doctors d ON d.specialty_id = s.id AND d.is_active
            WHERE s.is_active
            GROUP BY s.id, s.code, s.name, s.description
            ORDER BY s.name"""));
        result.put("doctors", rows(c, """
            SELECT d.id, d.code, d.full_name AS name, d.degree, d.experience_years,
                   d.consultation_fee, d.bio, d.avatar_color, d.avatar_url,
                   d.specialty_id, s.name AS specialty_name,
                   COALESCE(ROUND(AVG(r.rating), 1), 0) AS avg_rating,
                   COUNT(r.id) AS review_count,
                   (SELECT MIN(ds.work_date) FROM doctor_schedules ds
                    WHERE ds.doctor_id = d.id AND ds.is_active
                      AND (ds.work_date > CURRENT_DATE
                           OR (ds.work_date = CURRENT_DATE AND ds.end_time > CURRENT_TIME))) AS next_work_date
            FROM doctors d
            JOIN specialties s ON s.id = d.specialty_id
            LEFT JOIN doctor_reviews r ON r.doctor_id = d.id
            WHERE d.is_active AND s.is_active
            GROUP BY d.id, d.code, d.full_name, d.degree, d.experience_years,
                     d.consultation_fee, d.bio, d.avatar_color, d.avatar_url, d.specialty_id, s.name
            ORDER BY avg_rating DESC, d.experience_years DESC, d.full_name"""));
        result.put("stats", one(c, """
            SELECT (SELECT COUNT(*) FROM doctors WHERE is_active) AS doctor_count,
                   (SELECT COUNT(*) FROM specialties WHERE is_active) AS specialty_count,
                   (SELECT COUNT(*) FROM rooms WHERE is_active) AS room_count,
                   (SELECT COUNT(*) FROM appointments WHERE status='COMPLETED') AS completed_visits"""));
        return result;
    }

    private static final Set<String> PRIVATE_SETTINGS = Set.of(
        "gemini_api_key", "openai_api_key", "ai_provider", "ai_model",
        "smtp_host", "smtp_port", "smtp_user", "smtp_password", "smtp_from"
    );

    Map<String, String> settingsMap(Connection c) throws SQLException {
        Map<String, String> map = new LinkedHashMap<>();
        for (var row : rows(c, "SELECT setting_key, setting_value FROM clinic_settings ORDER BY setting_key")) {
            String key = str(row, "setting_key");
            if (!PRIVATE_SETTINGS.contains(key)) {
                map.put(key, str(row, "setting_value"));
            }
        }
        return map;
    }

    Map<String, String> rawSettingsMap(Connection c) throws SQLException {
        Map<String, String> map = new LinkedHashMap<>();
        for (var row : rows(c, "SELECT setting_key, setting_value FROM clinic_settings ORDER BY setting_key")) {
            map.put(str(row, "setting_key"), Objects.toString(row.get("setting_value"), ""));
        }
        return map;
    }

    Object lookups(Connection c, User u) throws SQLException {
        require(u, ADMIN, RECEPTION, DOCTOR, PATIENT, LAB);
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("settings", settingsMap(c));
        if (!u.role().equals(LAB)) {
            result.put("doctors", rows(c, """
                SELECT d.id, d.code, d.full_name AS name, d.degree, d.consultation_fee, d.specialty_id
                FROM doctors d JOIN specialties s ON s.id = d.specialty_id
                WHERE d.is_active AND s.is_active ORDER BY d.full_name"""));
            result.put("rooms", rows(c, "SELECT id,code,name FROM rooms WHERE is_active ORDER BY code"));
            result.put("specialties", rows(c, "SELECT id,code,name FROM specialties WHERE is_active ORDER BY name"));
        }
        if (Set.of(ADMIN, RECEPTION).contains(u.role())) {
            String scope = u.role().equals(RECEPTION) ? "WHERE is_active" : "";
            result.put("patients", rows(c, "SELECT id,code,full_name AS name FROM patients " + scope + " ORDER BY full_name LIMIT 300"));
        }
        if (Set.of(ADMIN, DOCTOR, LAB).contains(u.role())) {
            result.put("labTests", rows(c, "SELECT id,code,name,price,unit,reference_range FROM lab_tests WHERE is_active ORDER BY name"));
        }
        if (Set.of(ADMIN, DOCTOR).contains(u.role())) {
            result.put("medicines", rows(c, "SELECT id,code,name,unit,default_dosage,unit_price,stock_qty FROM medicines WHERE is_active ORDER BY name"));
        }
        if (u.role().equals(PATIENT)) {
            result.put("relatives", rows(c, """
                SELECT id, relationship AS code, full_name AS name
                FROM patient_relatives WHERE patient_id=? ORDER BY id DESC""", u.profileId()));
        }
        return result;
    }

    Object patients(Connection c, User u, Input in) throws SQLException {
        require(u, ADMIN, RECEPTION, PATIENT);
        String base = """
            SELECT id,code,full_name,date_of_birth,gender,phone,email,address,is_active,created_at
            FROM patients""";
        if (u.role().equals(PATIENT)) return rows(c, base + " WHERE id=?", u.profileId());
        String needle = search(in);
        return rows(c, base + " " + """
            WHERE code LIKE ? ESCAPE '!' OR full_name LIKE ? ESCAPE '!' OR phone LIKE ? ESCAPE '!'
            ORDER BY is_active DESC,full_name LIMIT 300""", needle, needle, needle);
    }

    Object list(Connection c, User u, String action, Input in) throws SQLException {
        String needle = search(in);
        if (action.equals("USER_LIST")) {
            require(u, ADMIN);
            return rows(c, """
                SELECT u.id,u.username,u.display_name,u.role,u.status,d.id AS doctor_id,p.id AS patient_id,u.created_at
                FROM users u LEFT JOIN doctors d ON d.user_id=u.id LEFT JOIN patients p ON p.user_id=u.id
                WHERE u.username LIKE ? ESCAPE '!' OR u.display_name LIKE ? ESCAPE '!' ORDER BY u.id DESC LIMIT 300
                """, needle, needle);
        }
        if (action.equals("SETTINGS_LIST")) {
            require(u, ADMIN);
            var list = rows(c, "SELECT setting_key, setting_value, label, updated_at FROM clinic_settings ORDER BY setting_key");
            List<Map<String, Object>> safe = new ArrayList<>();
            for (var row : list) {
                Map<String, Object> item = new LinkedHashMap<>(row);
                String key = str(row, "setting_key");
                String val = Objects.toString(row.get("setting_value"), "");
                if (AiAssistant.isSecretKey(key)) {
                    item.put("is_secret", true);
                    item.put("has_value", !val.isBlank());
                    item.put("setting_value", AiAssistant.maskSecret(val));
                } else {
                    item.put("is_secret", false);
                    item.put("has_value", !val.isBlank());
                }
                safe.add(item);
            }
            return safe;
        }
        if (action.equals("PASSWORD_RESET_LIST")) {
            require(u, ADMIN);
            return rows(c, """
                SELECT r.id, r.user_id, r.username, u.display_name, u.role, r.phone, r.reason,
                       r.status, r.created_at, r.resolved_at, res.display_name AS resolved_by_name
                FROM password_reset_requests r
                JOIN users u ON u.id = r.user_id
                LEFT JOIN users res ON res.id = r.resolved_by
                ORDER BY CASE r.status WHEN 'PENDING' THEN 0 ELSE 1 END, r.id DESC
                LIMIT 200""");
        }
        if (action.equals("LAB_TEST_LIST")) {
            require(u, ADMIN, DOCTOR, LAB);
            boolean admin = u.role().equals(ADMIN);
            return rows(c, """
                SELECT id, code, name, description, price, unit, reference_range, is_active
                FROM lab_tests
                WHERE (? OR is_active) AND (code LIKE ? ESCAPE '!' OR name LIKE ? ESCAPE '!')
                ORDER BY is_active DESC, name LIMIT 300""", admin, needle, needle);
        }
        if (action.equals("MEDICINE_LIST")) {
            require(u, ADMIN, DOCTOR);
            boolean admin = u.role().equals(ADMIN);
            return rows(c, """
                SELECT id, code, name, unit, default_dosage, unit_price, stock_qty, is_active
                FROM medicines
                WHERE (? OR is_active) AND (code LIKE ? ESCAPE '!' OR name LIKE ? ESCAPE '!')
                ORDER BY is_active DESC, name LIMIT 300""", admin, needle, needle);
        }
        if (action.equals("RELATIVE_LIST")) {
            require(u, PATIENT, RECEPTION, ADMIN);
            Long patientId = u.role().equals(PATIENT) ? u.profileId() : in.optionalId("patientId");
            if (patientId == null) {
                return rows(c, """
                    SELECT r.id, r.patient_id, p.full_name AS patient_name, r.full_name, r.relationship,
                           r.date_of_birth, r.gender, r.phone, r.notes, r.created_at
                    FROM patient_relatives r JOIN patients p ON p.id = r.patient_id
                    ORDER BY r.id DESC LIMIT 200""");
            }
            return rows(c, """
                SELECT id, patient_id, full_name, relationship, date_of_birth, gender, phone, notes, created_at
                FROM patient_relatives WHERE patient_id=? ORDER BY id DESC""", patientId);
        }
        require(u, ADMIN, RECEPTION, DOCTOR, PATIENT);
        boolean admin = u.role().equals(ADMIN);
        if (action.equals("SCHEDULE_LIST")) {
            Long doctor = u.role().equals(DOCTOR) ? u.profileId() : in.optionalId("doctorId");
            LocalDate day = in.optionalDate("date");
            if (day == null) {
                return rows(c, """
                    SELECT s.id,s.doctor_id,s.room_id,d.full_name AS doctor_name,r.name AS room_name,
                           s.work_date,s.start_time,s.end_time,s.is_active
                    FROM doctor_schedules s JOIN doctors d ON d.id=s.doctor_id JOIN rooms r ON r.id=s.room_id
                    JOIN specialties p ON p.id=d.specialty_id
                    WHERE s.work_date >= CURRENT_DATE AND s.work_date <= DATE_ADD(CURRENT_DATE, INTERVAL 14 DAY)
                      AND (? IS NULL OR s.doctor_id=?)
                      AND (? OR (s.is_active AND d.is_active AND r.is_active AND p.is_active))
                    ORDER BY s.work_date, s.start_time, s.id LIMIT 200""", doctor, doctor, admin);
            }
            return rows(c, """
                SELECT s.id,s.doctor_id,s.room_id,d.full_name AS doctor_name,r.name AS room_name,
                       s.work_date,s.start_time,s.end_time,s.is_active
                FROM doctor_schedules s JOIN doctors d ON d.id=s.doctor_id JOIN rooms r ON r.id=s.room_id
                JOIN specialties p ON p.id=d.specialty_id
                WHERE s.work_date=? AND (? IS NULL OR s.doctor_id=?)
                  AND (? OR (s.is_active AND d.is_active AND r.is_active AND p.is_active))
                ORDER BY s.start_time,s.id LIMIT 200""", day, doctor, doctor, admin);
        }
        if (action.equals("DOCTOR_LIST")) {
            return rows(c, """
                SELECT d.id, d.code, d.full_name, d.degree, d.experience_years, d.consultation_fee,
                       d.bio, d.avatar_color, d.avatar_url, d.specialty_id, s.name AS specialty_name, d.is_active,
                       CASE WHEN ? THEN d.phone END AS phone, CASE WHEN ? THEN d.email END AS email,
                       COALESCE(ROUND(AVG(rv.rating), 1), 0) AS avg_rating,
                       COUNT(rv.id) AS review_count
                FROM doctors d
                JOIN specialties s ON s.id = d.specialty_id
                LEFT JOIN doctor_reviews rv ON rv.doctor_id = d.id
                WHERE (? OR (d.is_active AND s.is_active))
                  AND (d.code LIKE ? ESCAPE '!' OR d.full_name LIKE ? ESCAPE '!' OR s.name LIKE ? ESCAPE '!')
                GROUP BY d.id, d.code, d.full_name, d.degree, d.experience_years, d.consultation_fee,
                         d.bio, d.avatar_color, d.avatar_url, d.specialty_id, s.name, d.is_active, d.phone, d.email
                ORDER BY d.is_active DESC, d.full_name LIMIT 200""", admin, admin, admin, needle, needle, needle);
        }
        String sql = action.equals("ROOM_LIST")
            ? "SELECT id,code,name,location,description,is_active FROM rooms"
            : "SELECT id,code,name,description,is_active FROM specialties";
        return rows(c, sql + " " + """
            WHERE (? OR is_active) AND (code LIKE ? ESCAPE '!' OR name LIKE ? ESCAPE '!')
            ORDER BY is_active DESC, name LIMIT 200""", admin, needle, needle);
    }

    long savePatient(Connection c, User u, Input in) throws SQLException {
        require(u, ADMIN, RECEPTION, PATIENT);
        if (u.role().equals(PATIENT)) {
            update(c, "UPDATE patients SET phone=?,email=?,address=? WHERE id=?",
                phone(in), email(in), in.optional("address", 255), u.profileId());
            return u.profileId();
        }
        Long id = in.optionalId("id");
        if (id != null) found(one(c, "SELECT id FROM patients WHERE id=? FOR UPDATE", id));
        String op = in.optional("operation", 20);
        if (id != null && "DISABLE".equals(op)) {
            rejectBookings(c, "patient_id", id);
            update(c, "UPDATE patients SET is_active=FALSE WHERE id=?", id);
            return id;
        }
        if (id != null && "ENABLE".equals(op)) {
            update(c, "UPDATE patients SET is_active=TRUE WHERE id=?", id);
            return id;
        }
        var details = PatientDetails.read(in);
        if (id == null) return details.insertProfile(c, null);
        update(c, """
            UPDATE patients SET full_name=?,date_of_birth=?,gender=?,phone=?,email=?,address=?
            WHERE id=?""", details.name(), details.birthday(), details.gender(), details.phone(),
            details.email(), details.address(), id);
        return id;
    }

    long saveRelative(Connection c, User u, Input in) throws SQLException {
        require(u, PATIENT, RECEPTION, ADMIN);
        long patientId = u.role().equals(PATIENT) ? u.profileId() : in.id("patientId");
        Long id = in.optionalId("id");
        String fullName = in.text("fullName", 120);
        String relationship = in.text("relationship", 50);
        LocalDate dob = in.date("dateOfBirth");
        if (dob.isAfter(LocalDate.now(Input.ZONE))) throw Input.invalid("dateOfBirth");
        String gender = in.choice("gender", "FEMALE", "MALE", "OTHER", "UNSPECIFIED");
        String phone = phone(in);
        String notes = in.optional("notes", 255);
        if (id == null) {
            return insert(c, """
                INSERT INTO patient_relatives(patient_id,full_name,relationship,date_of_birth,gender,phone,notes)
                VALUES(?,?,?,?,?,?,?)""", patientId, fullName, relationship, dob, gender, phone, notes);
        }
        var row = found(one(c, "SELECT patient_id FROM patient_relatives WHERE id=? FOR UPDATE", id));
        if (u.role().equals(PATIENT) && num(row, "patient_id") != u.profileId()) forbidden();
        update(c, """
            UPDATE patient_relatives SET full_name=?,relationship=?,date_of_birth=?,gender=?,phone=?,notes=?
            WHERE id=?""", fullName, relationship, dob, gender, phone, notes, id);
        return id;
    }

    long deleteRelative(Connection c, User u, Input in) throws SQLException {
        require(u, PATIENT, RECEPTION, ADMIN);
        long id = in.id("id");
        var row = found(one(c, "SELECT patient_id FROM patient_relatives WHERE id=? FOR UPDATE", id));
        if (u.role().equals(PATIENT) && num(row, "patient_id") != u.profileId()) forbidden();
        if (one(c, """
            SELECT id FROM appointments
            WHERE relative_id=? AND appointment_date>=CURRENT_DATE
              AND status IN ('PENDING','CONFIRMED','CHECKED_IN','IN_PROGRESS') LIMIT 1
            """, id) != null) {
            throw state("Không thể xóa hồ sơ người thân đang có lịch khám sắp tới hoặc đang khám. Vui lòng hủy hoặc hoàn thành lịch trước.");
        }
        update(c, "DELETE FROM patient_relatives WHERE id=?", id);
        return id;
    }

    long save(Connection c, User u, String action, Input in) throws SQLException {
        require(u, ADMIN);
        Long id = in.optionalId("id");
        if (action.equals("USER_SAVE")) return saveUser(c, u, in, id);
        if (action.equals("USER_RESET_PASSWORD")) return resetPassword(c, in);
        if (action.equals("CATALOG_DISABLE")) return disable(c, in);
        if (action.equals("CATALOG_ENABLE")) return enable(c, in);
        if (action.equals("SETTINGS_SAVE")) return saveSettings(c, u, in);
        if (action.equals("LAB_TEST_SAVE")) return saveLabTest(c, in, id);
        if (action.equals("MEDICINE_SAVE")) return saveMedicine(c, in, id);
        if (action.equals("DOCTOR_SAVE")) {
            String name = in.text("fullName", 120);
            long specialty = in.id("specialtyId");
            String degree = Objects.requireNonNullElse(in.optional("degree", 80), "Bác sĩ chuyên khoa");
            int exp = Objects.requireNonNullElse(in.optionalInt("experienceYears", 0, 60), 5);
            int fee = Objects.requireNonNullElse(in.optionalInt("consultationFee", 0, 50_000_000), 200_000);
            String bio = in.optional("bio", 600);
            String color = Objects.requireNonNullElse(in.optional("avatarColor", 16), "#284d36");
            if (!color.matches("#[0-9a-fA-F]{6}")) color = "#284d36";
            String avatarUrl = in.optional("avatarUrl", 500);
            if (avatarUrl != null && !(avatarUrl.startsWith("https://") || avatarUrl.startsWith("http://") || avatarUrl.startsWith("/"))) {
                throw new Fault("VALIDATION_ERROR", "Đường dẫn ảnh đại diện phải bắt đầu bằng https://, http:// hoặc /");
            }
            var before = id == null ? null : found(one(c, "SELECT specialty_id FROM doctors WHERE id=? FOR UPDATE", id));
            if (!active(found(one(c, "SELECT is_active FROM specialties WHERE id=? FOR UPDATE", specialty)))) {
                throw state("Chuyên khoa đã ngừng hoạt động.");
            }
            String phone = phone(in), email = email(in);
            if (id == null) {
                return insert(c, """
                    INSERT INTO doctors(code,full_name,degree,experience_years,consultation_fee,bio,avatar_color,avatar_url,specialty_id,phone,email)
                    VALUES(?,?,?,?,?,?,?,?,?,?,?)""",
                    code("BS"), name, degree, exp, fee, bio, color, avatarUrl, specialty, phone, email);
            }
            if (num(before, "specialty_id") != specialty) rejectBookings(c, "doctor_id", id);
            update(c, """
                UPDATE doctors SET full_name=?,degree=?,experience_years=?,consultation_fee=?,bio=?,avatar_color=?,avatar_url=?,specialty_id=?,phone=?,email=?
                WHERE id=?""", name, degree, exp, fee, bio, color, avatarUrl, specialty, phone, email, id);
            return id;
        }
        String name = in.text("name", 120), description = in.optional("description", 500);
        boolean room = action.equals("ROOM_SAVE");
        String table = room ? "rooms" : "specialties";
        String code = in.text("code", 20);
        if (id == null) {
            if (room) return insert(c, "INSERT INTO rooms(code,name,description,location) VALUES(?,?,?,?)",
                code, name, description, in.optional("location", 120));
            return insert(c, "INSERT INTO specialties(code,name,description) VALUES(?,?,?)", code, name, description);
        }
        found(one(c, "SELECT id FROM " + table + " WHERE id=? FOR UPDATE", id));
        if (room) update(c, "UPDATE rooms SET code=?,name=?,description=?,location=? WHERE id=?",
            code, name, description, in.optional("location", 120), id);
        else update(c, "UPDATE specialties SET code=?,name=?,description=? WHERE id=?", code, name, description, id);
        return id;
    }

    private static long saveLabTest(Connection c, Input in, Long id) throws SQLException {
        String code = in.text("code", 20);
        String name = in.text("name", 120);
        String description = in.optional("description", 500);
        int price = Objects.requireNonNullElse(in.optionalInt("price", 0, 50_000_000), 150_000);
        String unit = in.optional("unit", 40);
        String range = in.optional("referenceRange", 120);
        if (id == null) {
            return insert(c, "INSERT INTO lab_tests(code,name,description,price,unit,reference_range) VALUES(?,?,?,?,?,?)",
                code, name, description, price, unit, range);
        }
        found(one(c, "SELECT id FROM lab_tests WHERE id=? FOR UPDATE", id));
        update(c, "UPDATE lab_tests SET code=?,name=?,description=?,price=?,unit=?,reference_range=? WHERE id=?",
            code, name, description, price, unit, range, id);
        return id;
    }

    private static long saveMedicine(Connection c, Input in, Long id) throws SQLException {
        String code = in.text("code", 20);
        String name = in.text("name", 150);
        String unit = Objects.requireNonNullElse(in.optional("unit", 30), "Viên");
        String dosage = in.optional("defaultDosage", 200);
        int price = Objects.requireNonNullElse(in.optionalInt("unitPrice", 0, 50_000_000), 0);
        int stock = Objects.requireNonNullElse(in.optionalInt("stockQty", 0, 1_000_000), 0);
        if (id == null) {
            return insert(c, "INSERT INTO medicines(code,name,unit,default_dosage,unit_price,stock_qty) VALUES(?,?,?,?,?,?)",
                code, name, unit, dosage, price, stock);
        }
        found(one(c, "SELECT id FROM medicines WHERE id=? FOR UPDATE", id));
        update(c, "UPDATE medicines SET code=?,name=?,unit=?,default_dosage=?,unit_price=?,stock_qty=? WHERE id=?",
            code, name, unit, dosage, price, stock, id);
        return id;
    }

    private static long saveSettings(Connection c, User actor, Input in) throws SQLException {
        String key = in.text("settingKey", 64);
        boolean allowEmpty = PRIVATE_SETTINGS.contains(key);
        String val = allowEmpty ? Objects.requireNonNullElse(in.optional("settingValue", 500), "") : in.text("settingValue", 500);
        if (key.equals("slot_duration_minutes")) {
            int mins = Integer.parseInt(val);
            if (mins < 10 || mins > 120) throw Input.invalid("settingValue");
        }
        if (key.equals("ai_provider") && !Set.of("auto", "gemini", "openai").contains(val.toLowerCase(Locale.ROOT))) {
            throw new Fault("VALIDATION_ERROR", "ai_provider chỉ chấp nhận: auto, gemini hoặc openai.");
        }
        found(one(c, "SELECT setting_key FROM clinic_settings WHERE setting_key=? FOR UPDATE", key));
        update(c, "UPDATE clinic_settings SET setting_value=?, updated_by=? WHERE setting_key=?", val, actor.userId(), key);
        return actor.userId();
    }

    Map<String, Object> resolvePasswordReset(Connection c, User actor, Input in) throws SQLException {
        require(actor, ADMIN);
        long id = in.id("id");
        String decision = in.choice("decision", "RESOLVED", "REJECTED");
        var req = found(one(c, "SELECT id, user_id, username, status FROM password_reset_requests WHERE id=? FOR UPDATE", id));
        if (!"PENDING".equals(str(req, "status"))) throw state("Yêu cầu này đã được xử lý trước đó.");
        long targetUserId = num(req, "user_id");
        if ("RESOLVED".equals(decision)) {
            String newPass = in.secretField("newPassword", true);
            if (newPass.length() < 8) throw new Fault("VALIDATION_ERROR", "Mật khẩu mới cần ít nhất 8 ký tự.");
            String hash = BCrypt.hashpw(newPass, BCrypt.gensalt(12));
            update(c, "UPDATE users SET password_hash=? WHERE id=?", hash, targetUserId);
            BillingAndReviews.notifyUsers(c, Set.of(targetUserId), "PASSWORD_RESET_RESOLVED",
                "Mật khẩu của bạn đã được đặt lại",
                "Quản trị viên đã cấp lại mật khẩu cho tài khoản " + str(req, "username") + ". Hãy đổi mật khẩu sau khi đăng nhập.");
        }
        update(c, "UPDATE password_reset_requests SET status=?, resolved_by=?, resolved_at=CURRENT_TIMESTAMP WHERE id=?",
            decision, actor.userId(), id);
        return Map.of("id", id, "userId", targetUserId, "status", decision);
    }

    private static long resetPassword(Connection c, Input in) throws SQLException {
        long id = in.id("id");
        String pass = in.secret(true);
        if (pass.length() < 8) throw new Fault("VALIDATION_ERROR", "Mật khẩu mới cần ít nhất 8 ký tự.");
        found(one(c, "SELECT id FROM users WHERE id=? FOR UPDATE", id));
        String hash = BCrypt.hashpw(pass, BCrypt.gensalt(12));
        update(c, "UPDATE users SET password_hash=? WHERE id=?", hash, id);
        return id;
    }

    private static String catalogTable(String kind) {
        return switch (kind) {
            case "doctor" -> "doctors";
            case "room" -> "rooms";
            case "specialty" -> "specialties";
            case "lab_test" -> "lab_tests";
            case "medicine" -> "medicines";
            case "patient" -> "patients";
            default -> throw Input.invalid("kind");
        };
    }

    private static long disable(Connection c, Input in) throws SQLException {
        long id = in.id("id");
        String kind = in.choice("kind", "doctor", "room", "specialty", "lab_test", "medicine", "patient");
        String table = catalogTable(kind);
        found(one(c, "SELECT id FROM " + table + " WHERE id=? FOR UPDATE", id));
        if (table.equals("specialties")) {
            if (one(c, "SELECT id FROM doctors WHERE specialty_id=? AND is_active LIMIT 1", id) != null) {
                throw state("Chuyên khoa còn bác sĩ hoạt động.");
            }
        } else if (table.equals("doctors") || table.equals("rooms")) {
            String field = table.equals("doctors") ? "doctor_id" : "room_id";
            rejectBookings(c, field, id);
            if (one(c, "SELECT id FROM doctor_schedules WHERE " + field
                + "=? AND is_active AND work_date>=CURRENT_DATE LIMIT 1", id) != null) {
                throw state("Cần xử lý các ca làm đang hiệu lực trước.");
            }
        } else if (table.equals("patients")) {
            rejectBookings(c, "patient_id", id);
        }
        update(c, "UPDATE " + table + " SET is_active=FALSE WHERE id=?", id);
        return id;
    }

    private static long enable(Connection c, Input in) throws SQLException {
        long id = in.id("id");
        String kind = in.choice("kind", "doctor", "room", "specialty", "lab_test", "medicine", "patient");
        String table = catalogTable(kind);
        found(one(c, "SELECT id FROM " + table + " WHERE id=? FOR UPDATE", id));
        update(c, "UPDATE " + table + " SET is_active=TRUE WHERE id=?", id);
        return id;
    }

    private static void rejectBookings(Connection c, String field, long id) throws SQLException {
        if (one(c, "SELECT id FROM appointments WHERE " + field + """
            =? AND appointment_date>=CURRENT_DATE AND status IN ('PENDING','CONFIRMED','CHECKED_IN','IN_PROGRESS') LIMIT 1
            """, id) != null) throw state("Bản ghi còn lịch khám đang hoạt động.");
    }

    private static long saveUser(Connection c, User actor, Input in, Long id) throws SQLException {
        String login = in.text("username", 50);
        if (!login.matches("[A-Za-z0-9_.-]{3,50}")) throw Input.invalid("username");
        String name = in.text("displayName", 120);
        String role = in.choice("role", ADMIN, RECEPTION, DOCTOR, LAB, PATIENT);
        String status = in.choice("status", "ACTIVE", "LOCKED");
        if (id != null && id == actor.userId() && (!role.equals(ADMIN) || !status.equals("ACTIVE"))) {
            throw state("Không thể tự khóa hoặc đổi vai trò của tài khoản đang dùng.");
        }
        String password = in.secret(id == null);
        if (password != null && password.length() < 8) throw Input.invalid("password");
        String hash = password == null ? null : BCrypt.hashpw(password, BCrypt.gensalt(12));
        String profileTable = role.equals(DOCTOR) ? "doctors" : role.equals(PATIENT) ? "patients" : null;
        if (id == null) {
            id = insert(c, "INSERT INTO users(username,display_name,role,status,password_hash) VALUES(?,?,?,?,?)",
                login, name, role, status, hash);
        } else {
            found(one(c, "SELECT id FROM users WHERE id=? FOR UPDATE", id));
            update(c, "UPDATE users SET username=?,display_name=?,role=?,status=?,password_hash=COALESCE(?,password_hash) WHERE id=?",
                login, name, role, status, hash, id);
        }
        update(c, "UPDATE doctors SET user_id=NULL WHERE user_id=?", id);
        update(c, "UPDATE patients SET user_id=NULL WHERE user_id=?", id);
        if (profileTable != null) {
            long profile = in.id("profileId");
            var row = found(one(c, "SELECT user_id,is_active FROM " + profileTable + " WHERE id=? FOR UPDATE", profile));
            if (!active(row) || row.get("user_id") != null) throw state("Hồ sơ đã liên kết hoặc ngừng hoạt động.");
            update(c, "UPDATE " + profileTable + " SET user_id=? WHERE id=?", id, profile);
        }
        return id;
    }

    static String code(String prefix) {
        return prefix + "-" + UUID.randomUUID().toString().replace("-", "").substring(0, 10).toUpperCase(Locale.ROOT);
    }

    static String search(Input in) {
        String value = Objects.toString(in.optional("q", 120), "");
        return "%" + value.replace("!", "!!").replace("%", "!%").replace("_", "!_") + "%";
    }

    private static String phone(Input in) {
        String value = in.optional("phone", 25);
        if (value != null && !value.matches("[+0-9][0-9 .()-]{5,24}")) throw Input.invalid("phone");
        return value;
    }

    private static String email(Input in) {
        String value = in.optional("email", 254);
        if (value != null && !value.matches("[^@\\s]+@[^@\\s]+\\.[^@\\s]+")) throw Input.invalid("email");
        return value;
    }
}
