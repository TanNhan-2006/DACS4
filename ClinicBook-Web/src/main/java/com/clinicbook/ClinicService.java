package com.clinicbook;

import org.mindrot.jbcrypt.BCrypt;
import java.sql.*;
import java.time.LocalDate;
import java.util.*;
import java.util.concurrent.Semaphore;
import static com.clinicbook.Database.*;

final class ClinicService {
    static final String ADMIN = "ADMIN", RECEPTION = "RECEPTIONIST", DOCTOR = "DOCTOR",
        LAB = "LAB_TECHNICIAN", PATIENT = "PATIENT";
    private static final String DUMMY_HASH = BCrypt.hashpw("unused", BCrypt.gensalt(12));

    record User(long userId, String username, String displayName, String role, Long profileId) {}
    record Result(Object data, String event, Set<String> roles) {}

    private final Database db;
    private final Catalog catalog;
    private final Booking booking;
    private final Workflow workflow;
    private final BillingAndReviews billing;
    private final AppointmentIntake intake;
    private final GeminiDemo geminiDemo;
    private final AiAssistant aiAssistant;
    private final Semaphore registrations = new Semaphore(4);

    ClinicService(Database db, OpenAiIntake openAi, GeminiDemo geminiDemo) {
        this(db, openAi, geminiDemo, new AiAssistant("", GeminiDemo.DEFAULT_MODEL, "", "gpt-4.1-mini"));
    }

    ClinicService(Database db, OpenAiIntake openAi, GeminiDemo geminiDemo, AiAssistant aiAssistant) {
        this.db = db;
        this.catalog = new Catalog();
        this.booking = new Booking();
        this.workflow = new Workflow();
        this.billing = new BillingAndReviews();
        this.intake = new AppointmentIntake(openAi);
        this.geminiDemo = geminiDemo;
        this.aiAssistant = aiAssistant;
    }

    Result publicExecute(String action, Input in) throws SQLException {
        return switch (action) {
            case "PUBLIC_PORTAL" -> new Result(db.read(catalog::publicPortal), null, Set.of());
            case "PUBLIC_SLOTS" -> new Result(db.read(c -> booking.availableSlots(c, in)), null, Set.of());
            case "QUEUE_DISPLAY" -> new Result(db.read(workflow::publicQueueDisplay), null, Set.of());
            case "AI_CHAT_STATUS" -> new Result(db.read(aiAssistant::status), null, Set.of());
            case "AI_CHAT" -> new Result(aiAssistant.chat(db, in, null), null, Set.of());
            case "AUTH_REQUEST_RESET" -> requestPasswordReset(in);
            default -> throw new Fault("UNKNOWN_ACTION", "Thao tác công khai không được hỗ trợ.");
        };
    }

    private Result requestPasswordReset(Input in) throws SQLException {
        String username = in.text("username", 50);
        String phone = in.optional("phone", 25);
        String reason = in.optional("reason", 300);
        boolean created = db.transaction(c -> {
            var u = one(c, "SELECT id, display_name, status FROM users WHERE username=?", username);
            if (u == null) return false;
            long uid = num(u, "id");
            // Prevent spamming duplicate pending requests
            if (one(c, "SELECT id FROM password_reset_requests WHERE user_id=? AND status='PENDING' LIMIT 1", uid) == null) {
                insert(c, """
                    INSERT INTO password_reset_requests(user_id, username, phone, reason)
                    VALUES(?,?,?,?)""", uid, username, phone, reason);
            }
            BillingAndReviews.notifyUsers(c, BillingAndReviews.usersByRoles(c, ADMIN),
                "PASSWORD_RESET_REQUESTED",
                "Yêu cầu đặt lại mật khẩu: " + username,
                "Tài khoản " + username + (phone != null ? " (SĐT: " + phone + ")" : "") + " vừa yêu cầu cấp lại mật khẩu.");
            return true;
        });
        return new Result(
            Map.of("submitted", true, "message",
                "Yêu cầu đặt lại mật khẩu đã được gửi tới Quản trị viên phòng khám. Vui lòng liên hệ hotline hoặc chờ Admin xác nhận cấp mật khẩu mới."),
            created ? "CATALOG_UPDATED" : null,
            created ? Set.of(ADMIN) : Set.of()
        );
    }

    User login(Input input) throws SQLException {
        String username = input.text("username", 50);
        String password = input.secret(true);
        var row = db.read(c -> account(c, "u.username", username));
        String hash = row == null ? DUMMY_HASH : str(row, "password_hash");
        boolean valid;
        try { valid = BCrypt.checkpw(password, hash); }
        catch (IllegalArgumentException e) { valid = false; }
        if (!valid || row == null || !"ACTIVE".equals(str(row, "status"))) {
            throw new Fault("AUTH_FAILED", "Tên đăng nhập, mật khẩu hoặc trạng thái tài khoản không hợp lệ.");
        }
        return user(row);
    }

    Result register(Input input, String requestId) throws SQLException {
        String username = input.text("username", 50);
        if (!username.matches("[A-Za-z0-9_.-]{3,50}")) {
            throw new Fault("VALIDATION_ERROR", "Tên đăng nhập cần từ 3 đến 50 ký tự, gồm chữ không dấu, số, dấu chấm, gạch ngang hoặc gạch dưới.");
        }
        String password = input.secret(true);
        if (password.length() < 8) throw new Fault("VALIDATION_ERROR", "Mật khẩu cần ít nhất 8 ký tự.");
        var profile = Catalog.PatientDetails.read(input);
        if (profile.phone() == null) throw new Fault("VALIDATION_ERROR", "Vui lòng nhập số điện thoại.");
        if (!registrations.tryAcquire()) throw new Fault("BUSY", "Hệ thống đang xử lý đăng ký khác. Hãy thử lại sau ít giây.");
        try {
            if (db.read(c -> one(c, "SELECT id FROM users WHERE username=?", username)) != null) {
                throw usernameTaken();
            }
            String hash = BCrypt.hashpw(password, BCrypt.gensalt(12));
            Map<String, String> smtpCfg = db.transaction(c -> {
                long userId;
                try {
                    userId = insert(c, """
                        INSERT INTO users(username,display_name,password_hash,role)
                        VALUES(?,?,?,'PATIENT')""", username, profile.name(), hash);
                } catch (SQLException ex) {
                    if (ex.getErrorCode() == 1062) throw usernameTaken();
                    throw ex;
                }
                profile.insertProfile(c, userId);
                update(c, """
                    INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,request_id)
                    VALUES(?,'AUTH_REGISTER','USER',?,?)""", userId, userId, requestId);
                BillingAndReviews.notifyUsers(c, Set.of(userId), "ACCOUNT_WELCOME",
                    "Chào mừng đến với ClinicBook",
                    "Tài khoản bệnh nhân của bạn đã sẵn sàng. Hãy chọn chuyên khoa và bác sĩ để đặt lịch khám.");
                return catalog.rawSettingsMap(c);
            });
            EmailNotifier.sendAsync(smtpCfg, profile.email(),
                "Chào mừng đến với ClinicBook",
                "Xin chào " + profile.name() + ",\n\nTài khoản bệnh nhân (" + username + ") tại Phòng khám ClinicBook đã được tạo thành công.");
            return new Result(Map.of("username", username), "PATIENT_UPDATED", Set.of(ADMIN, RECEPTION));
        } finally {
            registrations.release();
        }
    }

    private static Fault usernameTaken() {
        return new Fault("USERNAME_TAKEN", "Tên đăng nhập đã được sử dụng. Hãy chọn tên khác.");
    }

    private static Map<String, Object> account(Connection c, String field, Object value) throws SQLException {
        return one(c, """
            SELECT u.id, u.username, u.display_name, u.role, u.status, u.password_hash,
                   CASE u.role WHEN 'DOCTOR' THEN d.id WHEN 'PATIENT' THEN p.id END AS profile_id
            FROM users u LEFT JOIN doctors d ON d.user_id=u.id AND d.is_active
                         LEFT JOIN patients p ON p.user_id=u.id AND p.is_active
            WHERE """ + " " + field + "=?", value);
    }

    private static User user(Map<String, Object> row) {
        String role = str(row, "role");
        Long profileId = row.get("profile_id") instanceof Number n ? n.longValue() : null;
        if ((DOCTOR.equals(role) || PATIENT.equals(role)) && profileId == null) {
            throw new Fault("UNAUTHENTICATED", "Tài khoản chưa có hồ sơ hoạt động được liên kết.");
        }
        return new User(num(row, "id"), str(row, "username"), str(row, "display_name"), role, profileId);
    }

    Result execute(User session, String action, Input in, String requestId) throws SQLException {
        if (session == null) throw new Fault("UNAUTHENTICATED", "Vui lòng đăng nhập.");
        if (action.equals("AUTH_ME")) return read(session, (c, u) -> u);
        if (action.equals("AUTH_CHANGE_PASSWORD")) return changePassword(session, in, requestId);

        return switch (action) {
            case "PUBLIC_PORTAL" -> read(session, (c, u) -> catalog.publicPortal(c));
            case "PUBLIC_SLOTS" -> read(session, (c, u) -> booking.availableSlots(c, in));
            case "QUEUE_DISPLAY" -> read(session, (c, u) -> workflow.publicQueueDisplay(c));
            case "AI_CHAT_STATUS" -> read(session, (c, u) -> aiAssistant.status(c));
            case "AI_CHAT" -> {
                User verified = db.read(c -> recheck(c, session));
                yield new Result(aiAssistant.chat(db, in, verified), null, Set.of());
            }
            case "GEMINI_DEMO_LIST" -> read(session, (c, u) -> {
                require(u, ADMIN, DOCTOR, PATIENT);
                var raw = catalog.rawSettingsMap(c);
                String dbKey = raw.getOrDefault("gemini_api_key", "").strip();
                String dbModel = raw.getOrDefault("ai_model", "").strip();
                if (!dbKey.isEmpty()) {
                    return new GeminiDemo(dbKey, dbModel.startsWith("gemini-") ? dbModel : GeminiDemo.DEFAULT_MODEL).catalog();
                }
                return geminiDemo.catalog();
            });
            case "GEMINI_DEMO_RUN" -> runGeminiDemo(session, in.text("sampleId", 32));
            case "INTAKE_GET" -> read(session, (c, u) -> intake.view(c, u, in.id("appointmentId")));
            case "INTAKE_SAVE" -> write(session, requestId, action, null, Set.of(), (c, u) -> intake.save(c, u, in));
            case "INTAKE_SUMMARIZE" -> summarizeIntake(session, in.id("appointmentId"));
            case "LOOKUPS" -> read(session, (c, u) -> catalog.lookups(c, u));
            case "PATIENT_LIST" -> read(session, (c, u) -> catalog.patients(c, u, in));
            case "DOCTOR_LIST", "SPECIALTY_LIST", "ROOM_LIST", "USER_LIST", "SCHEDULE_LIST",
                 "LAB_TEST_LIST", "MEDICINE_LIST", "RELATIVE_LIST", "SETTINGS_LIST", "PASSWORD_RESET_LIST" ->
                read(session, (c, u) -> catalog.list(c, u, action, in));
            case "PASSWORD_RESET_RESOLVE" -> writeObject(session, requestId, action, "CATALOG_UPDATED",
                Set.of(ADMIN), (c, u) -> catalog.resolvePasswordReset(c, u, in));
            case "PATIENT_SAVE" -> write(session, requestId, action, "PATIENT_UPDATED",
                Set.of(ADMIN, RECEPTION, PATIENT), (c, u) -> catalog.savePatient(c, u, in));
            case "RELATIVE_SAVE" -> write(session, requestId, action, "PATIENT_UPDATED",
                Set.of(ADMIN, RECEPTION, PATIENT), (c, u) -> catalog.saveRelative(c, u, in));
            case "RELATIVE_DELETE" -> write(session, requestId, action, "PATIENT_UPDATED",
                Set.of(ADMIN, RECEPTION, PATIENT), (c, u) -> catalog.deleteRelative(c, u, in));
            case "DOCTOR_SAVE", "SPECIALTY_SAVE", "ROOM_SAVE", "USER_SAVE", "USER_RESET_PASSWORD",
                 "LAB_TEST_SAVE", "MEDICINE_SAVE", "SETTINGS_SAVE", "CATALOG_DISABLE", "CATALOG_ENABLE" ->
                write(session, requestId, action, "CATALOG_UPDATED",
                    Set.of(ADMIN, RECEPTION, DOCTOR, LAB, PATIENT), (c, u) -> catalog.save(c, u, action, in));
            case "SCHEDULE_SAVE", "SCHEDULE_DISABLE", "SCHEDULE_ENABLE" ->
                write(session, requestId, action, "SCHEDULE_UPDATED",
                    Set.of(ADMIN, RECEPTION, DOCTOR, PATIENT), (c, u) -> booking.schedule(c, u, in, action));
            case "SCHEDULE_BULK_CREATE" -> writeObject(session, requestId, action, "SCHEDULE_UPDATED",
                Set.of(ADMIN, RECEPTION, DOCTOR, PATIENT), (c, u) -> booking.bulkSchedule(c, u, in));
            case "AVAILABLE_SLOTS" -> read(session, (c, u) -> booking.availableSlots(c, in));
            case "APPOINTMENT_LIST" -> read(session, (c, u) -> booking.list(c, u, in));
            case "APPOINTMENT_CREATE", "APPOINTMENT_RESCHEDULE", "APPOINTMENT_CONFIRM", "APPOINTMENT_CANCEL" ->
                write(session, requestId, action, switch (action) {
                    case "APPOINTMENT_CREATE" -> "APPOINTMENT_CREATED";
                    case "APPOINTMENT_CANCEL" -> "APPOINTMENT_CANCELLED";
                    default -> "APPOINTMENT_UPDATED";
                }, Set.of(ADMIN, RECEPTION, DOCTOR, PATIENT), (c, u) -> booking.change(c, u, in, action));
            case "QUEUE_LIST", "VISIT_LIST", "LAB_LIST" ->
                read(session, (c, u) -> workflow.list(c, u, in, action));
            case "PATIENT_HISTORY" -> read(session, (c, u) -> workflow.patientHistory(c, u, in));
            case "PRESCRIPTION_GET" -> read(session, (c, u) -> workflow.getPrescription(c, u, in));
            case "PRESCRIPTION_SAVE" -> write(session, requestId, action, "VISIT_COMPLETED",
                Set.of(ADMIN, DOCTOR, PATIENT, RECEPTION), (c, u) -> workflow.savePrescription(c, u, in));
            case "WALKIN_CREATE" -> writeObject(session, requestId, action, "PATIENT_CHECKED_IN",
                Set.of(ADMIN, RECEPTION, DOCTOR), (c, u) -> workflow.walkIn(c, u, in));
            case "QUEUE_CHECK_IN", "QUEUE_CALL", "QUEUE_SKIP", "VISIT_START", "VISIT_SAVE", "VISIT_COMPLETE" ->
                write(session, requestId, action, switch (action) {
                    case "QUEUE_CHECK_IN" -> "PATIENT_CHECKED_IN";
                    case "VISIT_START" -> "VISIT_STARTED";
                    case "VISIT_COMPLETE" -> "VISIT_COMPLETED";
                    default -> "QUEUE_UPDATED";
                }, Set.of(ADMIN, RECEPTION, DOCTOR, PATIENT), (c, u) -> workflow.queue(c, u, in, action));
            case "LAB_CREATE", "LAB_ACCEPT", "LAB_COMPLETE", "LAB_CANCEL" ->
                write(session, requestId, action, switch (action) {
                    case "LAB_CREATE" -> "LAB_ORDER_CREATED";
                    case "LAB_COMPLETE" -> "LAB_RESULT_UPDATED";
                    default -> "LAB_ORDER_UPDATED";
                }, Set.of(ADMIN, DOCTOR, LAB, PATIENT), (c, u) -> workflow.lab(c, u, in, action));
            case "INVOICE_LIST" -> read(session, (c, u) -> billing.invoices(c, u, in));
            case "INVOICE_DETAIL" -> read(session, (c, u) -> billing.invoiceDetail(c, u, in));
            case "INVOICE_GENERATE" -> write(session, requestId, action, "INVOICE_UPDATED",
                Set.of(ADMIN, RECEPTION, PATIENT), (c, u) -> billing.generateInvoice(c, u, in));
            case "INVOICE_PAY" -> write(session, requestId, action, "INVOICE_PAID",
                Set.of(ADMIN, RECEPTION, PATIENT), (c, u) -> billing.payInvoice(c, u, in));
            case "INVOICE_REFUND" -> write(session, requestId, action, "INVOICE_UPDATED",
                Set.of(ADMIN, RECEPTION, PATIENT), (c, u) -> billing.refundInvoice(c, u, in));
            case "REVIEW_LIST" -> read(session, (c, u) -> billing.reviews(c, u, in));
            case "REVIEW_CREATE" -> write(session, requestId, action, "REVIEW_CREATED",
                Set.of(ADMIN, DOCTOR, PATIENT), (c, u) -> billing.createReview(c, u, in));
            case "NOTIFICATION_LIST" -> read(session, (c, u) -> billing.notifications(c, u));
            case "NOTIFICATION_READ" -> write(session, requestId, action, null,
                Set.of(), (c, u) -> billing.markNotificationRead(c, u, in));
            case "STATISTICS" -> read(session, (c, u) -> statistics(c, u, in));
            case "AUDIT_LIST" -> read(session, (c, u) -> {
                require(u, ADMIN);
                return rows(c, """
                    SELECT a.id,u.display_name AS actor,a.action,a.entity_type,a.entity_id,a.created_at
                    FROM audit_logs a JOIN users u ON u.id=a.actor_user_id ORDER BY a.id DESC LIMIT 250""");
            });
            default -> throw new Fault("UNKNOWN_ACTION", "Thao tác không được hỗ trợ.");
        };
    }

    private Result changePassword(User session, Input in, String requestId) throws SQLException {
        String current = in.secretField("currentPassword", true);
        String next = in.secretField("newPassword", true);
        if (next.length() < 8) throw new Fault("VALIDATION_ERROR", "Mật khẩu mới cần ít nhất 8 ký tự.");
        db.transaction(c -> {
            User u = recheck(c, session);
            var row = found(one(c, "SELECT password_hash FROM users WHERE id=? FOR UPDATE", u.userId()));
            if (!BCrypt.checkpw(current, str(row, "password_hash"))) {
                throw new Fault("AUTH_FAILED", "Mật khẩu hiện tại chưa đúng.");
            }
            String hash = BCrypt.hashpw(next, BCrypt.gensalt(12));
            update(c, "UPDATE users SET password_hash=? WHERE id=?", hash, u.userId());
            update(c, """
                INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,request_id)
                VALUES(?,'AUTH_CHANGE_PASSWORD','USER',?,?)""", u.userId(), u.userId(), requestId);
            return null;
        });
        return new Result(Map.of("changed", true), null, Set.of());
    }

    @FunctionalInterface
    interface Operation<T> { T run(Connection c, User user) throws SQLException; }

    private Result read(User user, Operation<?> work) throws SQLException {
        return new Result(db.read(c -> work.run(c, recheck(c, user))), null, Set.of());
    }

    private Result summarizeIntake(User session, long appointmentId) throws SQLException {
        var before = db.read(c -> intake.forSummary(c, recheck(c, session), appointmentId));
        var draft = intake.summarize(before);
        var after = db.read(c -> intake.forSummary(c, recheck(c, session), appointmentId));
        if (!before.equals(after)) throw state("Phiếu đã thay đổi. Hãy tải lại trước khi tạo nháp.");
        return new Result(draft, null, Set.of());
    }

    private Result runGeminiDemo(User session, String sampleId) throws SQLException {
        var raw = db.read(c -> {
            require(recheck(c, session), ADMIN, DOCTOR, PATIENT);
            return catalog.rawSettingsMap(c);
        });
        String dbKey = raw.getOrDefault("gemini_api_key", "").strip();
        String dbModel = raw.getOrDefault("ai_model", "").strip();
        GeminiDemo active = !dbKey.isEmpty()
            ? new GeminiDemo(dbKey, dbModel.startsWith("gemini-") ? dbModel : GeminiDemo.DEFAULT_MODEL)
            : geminiDemo;
        return new Result(active.run(sampleId), null, Set.of());
    }

    private Result write(User user, String requestId, String action, String event,
                         Set<String> roles, Operation<Long> work) throws SQLException {
        long id = db.transaction(c -> {
            User current = recheck(c, user);
            long entity = work.run(c, current);
            if (!action.equals("NOTIFICATION_READ")) {
                update(c, """
                    INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,request_id)
                    VALUES(?,?,?,?,?)""", current.userId(), action, action.substring(0, action.indexOf('_')), entity, requestId);
            }
            return entity;
        });
        return new Result(Map.of("id", id), event, roles);
    }

    private Result writeObject(User user, String requestId, String action, String event,
                               Set<String> roles, Operation<Map<String, Object>> work) throws SQLException {
        Map<String, Object> payload = db.transaction(c -> {
            User current = recheck(c, user);
            Map<String, Object> res = work.run(c, current);
            long entity = res.get("id") instanceof Number n ? n.longValue() : current.userId();
            update(c, """
                INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,request_id)
                VALUES(?,?,?,?,?)""", current.userId(), action, action.substring(0, action.indexOf('_')), entity, requestId);
            return res;
        });
        return new Result(payload, event, roles);
    }

    private static User recheck(Connection c, User session) throws SQLException {
        var row = account(c, "u.id", session.userId());
        if (row == null || !"ACTIVE".equals(str(row, "status")) || !session.role().equals(str(row, "role"))) {
            throw new Fault("UNAUTHENTICATED", "Phiên đã hết hiệu lực.");
        }
        return user(row);
    }

    private static Object statistics(Connection c, User user, Input in) throws SQLException {
        require(user, ADMIN);
        LocalDate from = in.date("from"), to = in.date("to");
        if (to.isBefore(from) || to.isAfter(from.plusYears(1))) throw Input.invalid("to");
        var totals = one(c, """
            SELECT (SELECT COUNT(*) FROM patients WHERE is_active) AS patient_count,
                   (SELECT COUNT(*) FROM doctors WHERE is_active) AS doctor_count,
                   (SELECT COUNT(*) FROM appointments WHERE appointment_date=CURRENT_DATE AND status<>'CANCELLED') AS today_count,
                   (SELECT COUNT(*) FROM queue_tickets WHERE queue_date=CURRENT_DATE AND status IN ('WAITING','CALLED')) AS waiting_count,
                   (SELECT COALESCE(SUM(total_amount),0) FROM invoices WHERE status='PAID' AND DATE(paid_at) BETWEEN ? AND ?) AS paid_revenue,
                   (SELECT COUNT(*) FROM invoices WHERE status='UNPAID') AS unpaid_invoices,
                   (SELECT COALESCE(ROUND(AVG(rating),1),0) FROM doctor_reviews) AS avg_rating,
                   (SELECT COUNT(*) FROM doctor_reviews) AS review_count,
                   (SELECT COUNT(*) FROM medicines WHERE is_active AND stock_qty <= 20) AS low_stock_count,
                   (SELECT COUNT(*) FROM password_reset_requests WHERE status='PENDING') AS pending_reset_count
            """, from, to);
        var days = rows(c, """
            SELECT d.activity_date, d.appointment_count, d.pending_count, d.confirmed_count,
                   d.cancelled_count, d.completed_appointment_count, d.completed_visit_count, d.lab_order_count,
                   COALESCE(r.paid_revenue, 0) AS paid_revenue
            FROM v_daily_statistics d
            LEFT JOIN v_revenue_daily r ON r.activity_date = d.activity_date
            WHERE d.activity_date BETWEEN ? AND ?
            ORDER BY d.activity_date""", from, to);
        var bySpecialty = rows(c, """
            SELECT s.name AS specialty_name, COUNT(a.id) AS appointment_count,
                   SUM(CASE WHEN a.status='COMPLETED' THEN 1 ELSE 0 END) AS completed_count
            FROM specialties s
            LEFT JOIN appointments a ON a.specialty_id = s.id AND a.appointment_date BETWEEN ? AND ?
            WHERE s.is_active
            GROUP BY s.id, s.name
            ORDER BY appointment_count DESC, s.name""", from, to);
        var lowStock = rows(c, """
            SELECT id, code, name, unit, stock_qty
            FROM medicines WHERE is_active AND stock_qty <= 20
            ORDER BY stock_qty ASC, name LIMIT 20""");
        return Map.of("totals", totals, "days", days, "bySpecialty", bySpecialty, "lowStockMedicines", lowStock);
    }

    static void require(User user, String... roles) {
        if (!Set.of(roles).contains(user.role())) forbidden();
    }

    static void forbidden() { throw new Fault("FORBIDDEN", "Bạn không có quyền thực hiện thao tác này."); }
    static Fault state(String message) { return new Fault("INVALID_STATE", message); }
    static Map<String, Object> found(Map<String, Object> row) {
        if (row == null) throw new Fault("NOT_FOUND", "Không tìm thấy bản ghi.");
        return row;
    }
    static long num(Map<String, Object> row, String key) { return ((Number) row.get(key)).longValue(); }
    static String str(Map<String, Object> row, String key) { return Objects.toString(row.get(key), null); }
    static boolean active(Map<String, Object> row) {
        Object value = row.get("is_active");
        return Boolean.TRUE.equals(value) || value instanceof Number n && n.intValue() == 1;
    }
}
