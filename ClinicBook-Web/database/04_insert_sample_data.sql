USE clinicbook_db;
SET NAMES utf8mb4;
SET SESSION time_zone = '+07:00';

-- Dữ liệu giả lập cho một cơ sở dữ liệu mới. Mật khẩu demo trong README.
START TRANSACTION;
SET @today = CURRENT_DATE();
SET @yesterday = DATE_SUB(@today, INTERVAL 1 DAY);
SET @tomorrow = DATE_ADD(@today, INTERVAL 1 DAY);
SET @previous_booking = TIMESTAMP(DATE_SUB(@today, INTERVAL 2 DAY), '15:00:00');

INSERT INTO users (id, username, display_name, password_hash, role, status) VALUES
    (1, 'admin', 'Quản trị viên', '$2a$12$4NHkdbG9u0z2xVIOlp957eFNGQMH62xX5ch0Tav8za/CpzzMPsVVm', 'ADMIN', 'ACTIVE'),
    (2, 'reception1', 'Lễ tân An', '$2a$12$qXKGYJG8yIOw5SOlCN8UHe59GWoJ6QBwcysrHhWPzfiFgw1btDpta', 'RECEPTIONIST', 'ACTIVE'),
    (3, 'reception2', 'Lễ tân Bình', '$2a$12$kjV/iY649yf9RhDfN0mLXu1/RloBD4QBsehjvkPYb2fHriiFkrBGW', 'RECEPTIONIST', 'ACTIVE'),
    (4, 'doctor1', 'Bác sĩ Minh', '$2a$12$G5WG8H4L5YQZ8QHrLA4io.loNJPIdM1pk.pEUW80hubfNEhljO3Dy', 'DOCTOR', 'ACTIVE'),
    (5, 'doctor2', 'Bác sĩ Hà', '$2a$12$/fDOqhdQctX.3Lqp/FLBr.H1YvPE2Zp9F04A5Ubzb0H2IEQvmDX7q', 'DOCTOR', 'ACTIVE'),
    (6, 'doctor3', 'Bác sĩ Linh', '$2a$12$mwcU7o1/hGmKsXc2s8jw6uLJtRfXDYyZ2UNS1m0wlCkLFyba1Yydi', 'DOCTOR', 'ACTIVE'),
    (7, 'lab1', 'Kỹ thuật viên Nam', '$2a$12$/W7ogFzC8NE.XCYC2HMQXuGg6fs1nW9mOj89/OTf64QPHir/ugHHC', 'LAB_TECHNICIAN', 'ACTIVE'),
    (8, 'patient1', 'Nguyễn An', '$2a$12$X5D613KEIh4b5IIdsODYeujYh7KgKaZVdV28QkUNPSrOyOOGioQaa', 'PATIENT', 'ACTIVE'),
    (9, 'patient2', 'Trần Bình', '$2a$12$G6hpuFtinWKLFS8IKl5uZ.piz5wirY7pbkaT9kPysx8x9QDPxxPMS', 'PATIENT', 'ACTIVE'),
    (10, 'patient_locked', 'Lê Chi', '$2a$12$FaiC4fMdxQDdZ/97lQMqx.RBHq4bjfECqXgTECDm1jcAHkxiWTGAi', 'PATIENT', 'LOCKED');

INSERT INTO specialties (id, code, name, description) VALUES
    (1, 'NOI', 'Nội tổng quát', 'Tiếp nhận khám tổng quát'),
    (2, 'TIM', 'Tim mạch', 'Khám chuyên khoa tim mạch'),
    (3, 'DA', 'Da liễu', 'Khám chuyên khoa da liễu'),
    (4, 'NHI', 'Nhi khoa', 'Khám nhi'),
    (5, 'TMH', 'Tai mũi họng', 'Khám tai mũi họng');

INSERT INTO rooms (id, code, name, location) VALUES
    (1, 'P101', 'Phòng khám 101', 'Tầng 1'),
    (2, 'P102', 'Phòng khám 102', 'Tầng 1'),
    (3, 'P103', 'Phòng khám 103', 'Tầng 1'),
    (4, 'P201', 'Phòng khám 201', 'Tầng 2'),
    (5, 'P202', 'Phòng khám 202', 'Tầng 2');

INSERT INTO patients (id, user_id, code, full_name, date_of_birth, gender, phone, email, address) VALUES
    (1, 8, 'BN001', 'Nguyễn An', '1994-03-12', 'FEMALE', '0900000001', 'an@example.test', 'Địa chỉ mô phỏng 1'),
    (2, 9, 'BN002', 'Trần Bình', '1988-08-07', 'MALE', '0900000002', 'binh@example.test', 'Địa chỉ mô phỏng 2'),
    (3, 10, 'BN003', 'Lê Chi', '2001-05-20', 'FEMALE', '0900000003', 'chi@example.test', 'Địa chỉ mô phỏng 3'),
    (4, NULL, 'BN004', 'Phạm Duy', '1998-11-05', 'MALE', '0900000004', 'duy@example.test', 'Địa chỉ mô phỏng 4');

INSERT INTO doctors (id, user_id, specialty_id, code, full_name, phone, email) VALUES
    (1, 4, 1, 'BS001', 'Nguyễn Minh', '0910000001', 'minh@example.test'),
    (2, 5, 2, 'BS002', 'Trần Hà', '0910000002', 'ha@example.test'),
    (3, 6, 3, 'BS003', 'Lê Linh', '0910000003', 'linh@example.test');

INSERT INTO doctor_schedules (doctor_id, room_id, work_date, start_time, end_time, created_at, updated_at) VALUES
    (1, 1, @yesterday, '08:00:00', '12:00:00', @previous_booking, @previous_booking),
    (2, 2, @yesterday, '08:00:00', '12:00:00', @previous_booking, @previous_booking),
    (1, 1, @today, '08:00:00', '12:00:00', @previous_booking, @previous_booking),
    (2, 1, @today, '13:00:00', '17:00:00', @previous_booking, @previous_booking),
    (3, 3, @today, '08:00:00', '12:00:00', @previous_booking, @previous_booking),
    (1, 1, @tomorrow, '08:00:00', '12:00:00', @previous_booking, @previous_booking),
    (2, 2, @tomorrow, '08:00:00', '12:00:00', @previous_booking, @previous_booking),
    (3, 3, @tomorrow, '13:00:00', '17:00:00', @previous_booking, @previous_booking);

SET @check_in_1 = TIMESTAMP(@yesterday, '07:55:00');
SET @visit_start = TIMESTAMP(@yesterday, '08:00:00');
SET @visit_end = TIMESTAMP(@yesterday, '08:25:00');
SET @lab_requested = TIMESTAMP(@yesterday, '08:10:00');
SET @lab_reported = TIMESTAMP(@yesterday, '09:00:00');
SET @check_in_2 = TIMESTAMP(@yesterday, '08:20:00');
SET @no_show = TIMESTAMP(@yesterday, '08:40:00');
SET @seeded_at = CURRENT_TIMESTAMP();

INSERT INTO appointments
    (id, code, patient_id, doctor_id, specialty_id, room_id, appointment_date, start_time, end_time,
     reason, status, version, created_by, created_at, updated_at) VALUES
    (1, 'LH-DEMO-001', 1, 1, 1, 1, @yesterday, '08:00:00', '08:30:00',
     'Lượt khám đã hoàn thành', 'COMPLETED', 4, 8, @previous_booking, @visit_end),
    (2, 'LH-DEMO-002', 2, 1, 1, 1, @today, '08:00:00', '08:30:00',
     'Lịch đã check-in tại quầy', 'CHECKED_IN', 2, 2, @previous_booking, @seeded_at),
    (3, 'LH-DEMO-003', 4, 1, 1, 1, @today, '08:30:00', '09:00:00',
     'Lịch đã check-in tại quầy', 'CHECKED_IN', 2, 3, @previous_booking, @seeded_at),
    (4, 'LH-DEMO-004', 2, 1, 1, 1, @tomorrow, '08:00:00', '08:30:00',
     'Lịch chờ xác nhận', 'PENDING', 0, 9, @previous_booking, @previous_booking),
    (5, 'LH-DEMO-005', 3, 2, 2, 2, @tomorrow, '09:00:00', '09:30:00',
     'Lịch đã xác nhận', 'CONFIRMED', 1, 2, @previous_booking, @seeded_at),
    (6, 'LH-DEMO-006', 4, 1, 1, 1, @tomorrow, '08:00:00', '08:30:00',
     'Lịch đã hủy trước giờ khám', 'CANCELLED', 1, 2, @previous_booking, @seeded_at),
    (7, 'LH-DEMO-007', 3, 2, 2, 2, @yesterday, '08:30:00', '09:00:00',
     'Bệnh nhân vắng khi được gọi', 'NO_SHOW', 3, 2, @previous_booking, @no_show);

INSERT INTO queue_counters (room_id, queue_date, last_number, created_at, updated_at) VALUES
    (1, @yesterday, 1, @check_in_1, @check_in_1),
    (2, @yesterday, 1, @check_in_2, @check_in_2),
    (1, @today, 2, @seeded_at, @seeded_at);

INSERT INTO queue_tickets
    (id, appointment_id, room_id, queue_date, ticket_number, status, checked_in_by, created_at, updated_at) VALUES
    (1, 1, 1, @yesterday, 1, 'COMPLETED', 2, @check_in_1, @visit_end),
    (2, 2, 1, @today, 1, 'WAITING', 2, @seeded_at, @seeded_at),
    (3, 3, 1, @today, 2, 'WAITING', 3, @seeded_at, @seeded_at),
    (4, 7, 2, @yesterday, 1, 'SKIPPED', 2, @check_in_2, @no_show);

INSERT INTO visits
    (id, queue_ticket_id, status, examination_content, notes, started_at, ended_at, created_at, updated_at) VALUES
    (1, 1, 'COMPLETED', 'Ghi nhận nội dung khám mô phỏng.', 'Dữ liệu minh họa đồ án.',
     @visit_start, @visit_end, @visit_start, @visit_end);

INSERT INTO lab_tests (id, code, name, description) VALUES
    (1, 'LAB-MAU', 'Xét nghiệm máu mô phỏng', 'Danh mục minh họa'),
    (2, 'LAB-NUOC', 'Xét nghiệm nước tiểu mô phỏng', 'Danh mục minh họa');

INSERT INTO lab_orders
    (id, visit_id, lab_test_id, assigned_to, status, instructions, created_at, updated_at) VALUES
    (1, 1, 1, 7, 'COMPLETED', 'Nhập báo cáo giả lập.', @lab_requested, @lab_reported),
    (2, 1, 2, NULL, 'PENDING', 'Yêu cầu đang chờ tiếp nhận.', @lab_requested, @lab_requested);

INSERT INTO lab_results (lab_order_id, reported_by, result_text, reported_at, created_at, updated_at) VALUES
    (1, 7, 'Kết quả minh họa phục vụ kiểm thử luồng gửi nhận.', @lab_reported, @lab_reported, @lab_reported);

INSERT INTO appointment_logs (appointment_id, actor_user_id, action, before_data, after_data, created_at)
SELECT id, created_by, 'CREATED', NULL,
       JSON_OBJECT('status', 'PENDING', 'appointmentDate', CAST(appointment_date AS CHAR),
                   'doctorId', doctor_id, 'roomId', room_id), created_at
FROM appointments
WHERE id BETWEEN 1 AND 7;

INSERT INTO appointment_logs (appointment_id, actor_user_id, action, before_data, after_data, created_at) VALUES
    (1, 2, 'CONFIRMED', JSON_OBJECT('status', 'PENDING'), JSON_OBJECT('status', 'CONFIRMED'), @previous_booking),
    (1, 2, 'CHECKED_IN', JSON_OBJECT('status', 'CONFIRMED'), JSON_OBJECT('status', 'CHECKED_IN'), @check_in_1),
    (1, 4, 'VISIT_STARTED', JSON_OBJECT('status', 'CHECKED_IN'), JSON_OBJECT('status', 'IN_PROGRESS'), @visit_start),
    (1, 4, 'VISIT_COMPLETED', JSON_OBJECT('status', 'IN_PROGRESS'), JSON_OBJECT('status', 'COMPLETED'), @visit_end),
    (2, 2, 'CONFIRMED', JSON_OBJECT('status', 'PENDING'), JSON_OBJECT('status', 'CONFIRMED'), @previous_booking),
    (2, 2, 'CHECKED_IN', JSON_OBJECT('status', 'CONFIRMED'), JSON_OBJECT('status', 'CHECKED_IN'), @seeded_at),
    (3, 3, 'CONFIRMED', JSON_OBJECT('status', 'PENDING'), JSON_OBJECT('status', 'CONFIRMED'), @previous_booking),
    (3, 3, 'CHECKED_IN', JSON_OBJECT('status', 'CONFIRMED'), JSON_OBJECT('status', 'CHECKED_IN'), @seeded_at),
    (5, 2, 'CONFIRMED', JSON_OBJECT('status', 'PENDING'), JSON_OBJECT('status', 'CONFIRMED'), @seeded_at),
    (6, 2, 'CANCELLED', JSON_OBJECT('status', 'PENDING'), JSON_OBJECT('status', 'CANCELLED'), @seeded_at),
    (7, 2, 'CONFIRMED', JSON_OBJECT('status', 'PENDING'), JSON_OBJECT('status', 'CONFIRMED'), @previous_booking),
    (7, 2, 'CHECKED_IN', JSON_OBJECT('status', 'CONFIRMED'), JSON_OBJECT('status', 'CHECKED_IN'), @check_in_2),
    (7, 5, 'NO_SHOW', JSON_OBJECT('status', 'CHECKED_IN'), JSON_OBJECT('status', 'NO_SHOW'), @no_show);

INSERT INTO notifications (user_id, event_type, payload, created_at) VALUES
    (4, 'PATIENT_CHECKED_IN', JSON_OBJECT('appointmentId', 2), @seeded_at),
    (7, 'LAB_ORDER_CREATED', JSON_OBJECT('labOrderId', 2), @lab_requested),
    (4, 'LAB_RESULT_UPDATED', JSON_OBJECT('labOrderId', 1), @lab_reported);

INSERT INTO audit_logs (actor_user_id, action, entity_type, details, created_at) VALUES
    (1, 'DEMO_DATA_IMPORTED', 'DATABASE', JSON_OBJECT('dataset', 'clinicbook-demo'), @seeded_at);

COMMIT;
