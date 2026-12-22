USE clinicbook_db;
SET NAMES utf8mb4;
SET SESSION time_zone = '+07:00';

-- ============================================================================
-- ClinicBook V2 Enterprise Upgrade (MariaDB 10.4+ & MySQL 8.0+ Compatible)
-- Adds: Doctor rich profiles, Lab test pricing/ranges, Visits diagnosis/ICD-10,
-- Medicines & Prescriptions, Invoices & VietQR Payments, Doctor Reviews,
-- Patient Relatives, Clinic Settings, Rich Notifications, Revenue Views.
-- ============================================================================

-- 1. Enrich doctors table
ALTER TABLE doctors
    ADD COLUMN IF NOT EXISTS degree VARCHAR(80) NOT NULL DEFAULT 'Bác sĩ chuyên khoa' AFTER full_name,
    ADD COLUMN IF NOT EXISTS experience_years INT NOT NULL DEFAULT 5 AFTER degree,
    ADD COLUMN IF NOT EXISTS consultation_fee INT NOT NULL DEFAULT 200000 AFTER experience_years,
    ADD COLUMN IF NOT EXISTS bio VARCHAR(600) DEFAULT NULL AFTER consultation_fee,
    ADD COLUMN IF NOT EXISTS avatar_color VARCHAR(16) NOT NULL DEFAULT '#284d36' AFTER bio;

UPDATE doctors SET degree = 'BS.CKII', experience_years = 14, consultation_fee = 250000,
    bio = 'Chuyên gia Nội tổng quát với hơn 14 năm kinh nghiệm khám, tầm soát bệnh lý chuyển hóa và tư vấn sức khỏe định kỳ.',
    avatar_color = '#284d36' WHERE code = 'BS001';
UPDATE doctors SET degree = 'ThS.BS', experience_years = 11, consultation_fee = 300000,
    bio = 'Chuyên sâu Tim mạch – tăng huyết áp, rối loạn nhịp tim và siêu âm tim chẩn đoán sớm.',
    avatar_color = '#1e5b70' WHERE code = 'BS002';
UPDATE doctors SET degree = 'BS.CKI', experience_years = 9, consultation_fee = 220000,
    bio = 'Điều trị các bệnh lý da liễu lâm sàng, dị ứng, viêm da cơ địa và chăm sóc phục hồi da y khoa.',
    avatar_color = '#6b4c7a' WHERE code = 'BS003';

-- Add 2 additional doctors & schedules for Specialties 4 (Nhi khoa) and 5 (Tai mũi họng)
INSERT IGNORE INTO users (username, display_name, password_hash, role, status) VALUES
    ('doctor4', 'Bác sĩ Tuấn', '$2a$12$G5WG8H4L5YQZ8QHrLA4io.loNJPIdM1pk.pEUW80hubfNEhljO3Dy', 'DOCTOR', 'ACTIVE'),
    ('doctor5', 'Bác sĩ Thảo', '$2a$12$/fDOqhdQctX.3Lqp/FLBr.H1YvPE2Zp9F04A5Ubzb0H2IEQvmDX7q', 'DOCTOR', 'ACTIVE');

SET @doc4_uid = (SELECT id FROM users WHERE username = 'doctor4' LIMIT 1);
SET @doc5_uid = (SELECT id FROM users WHERE username = 'doctor5' LIMIT 1);

INSERT INTO doctors (user_id, specialty_id, code, full_name, degree, experience_years, consultation_fee, bio, avatar_color, phone, email)
SELECT @doc4_uid, 4, 'BS004', 'Phạm Quốc Tuấn', 'TS.BS', 16, 280000,
       'Tiến sĩ Nhi khoa, chuyên sâu hô hấp nhi, dinh dưỡng và theo dõi phát triển toàn diện cho trẻ nhỏ.', '#2c6e49', '0910000004', 'tuan@example.test'
FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM doctors WHERE code = 'BS004');

INSERT INTO doctors (user_id, specialty_id, code, full_name, degree, experience_years, consultation_fee, bio, avatar_color, phone, email)
SELECT @doc5_uid, 5, 'BS005', 'Võ Minh Thảo', 'BS.CKI', 8, 230000,
       'Chuyên khám nội soi Tai – Mũi – Họng, điều trị viêm xoang mạn tính và rối loạn giấc ngủ.', '#7c4d2b', '0910000005', 'thao@example.test'
FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM doctors WHERE code = 'BS005');

UPDATE doctors SET user_id = @doc4_uid WHERE code = 'BS004';
UPDATE doctors SET user_id = @doc5_uid WHERE code = 'BS005';

-- Ensure shifts exist for next 5 days for smooth Slot Picker demo
SET @d0 = CURRENT_DATE();
SET @d1 = DATE_ADD(@d0, INTERVAL 1 DAY);
SET @d2 = DATE_ADD(@d0, INTERVAL 2 DAY);
SET @d3 = DATE_ADD(@d0, INTERVAL 3 DAY);

INSERT INTO doctor_schedules (doctor_id, room_id, work_date, start_time, end_time)
SELECT 4, 4, @d0, '08:00:00', '12:00:00' FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM doctor_schedules WHERE doctor_id=4 AND work_date=@d0 AND start_time='08:00:00');

INSERT INTO doctor_schedules (doctor_id, room_id, work_date, start_time, end_time)
SELECT 5, 5, @d0, '13:00:00', '17:00:00' FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM doctor_schedules WHERE doctor_id=5 AND work_date=@d0 AND start_time='13:00:00');

INSERT INTO doctor_schedules (doctor_id, room_id, work_date, start_time, end_time)
SELECT 4, 4, @d1, '08:00:00', '12:00:00' FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM doctor_schedules WHERE doctor_id=4 AND work_date=@d1 AND start_time='08:00:00');

INSERT INTO doctor_schedules (doctor_id, room_id, work_date, start_time, end_time)
SELECT 5, 5, @d1, '08:00:00', '12:00:00' FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM doctor_schedules WHERE doctor_id=5 AND work_date=@d1 AND start_time='08:00:00');

INSERT INTO doctor_schedules (doctor_id, room_id, work_date, start_time, end_time)
SELECT 1, 1, @d2, '08:00:00', '12:00:00' FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM doctor_schedules WHERE doctor_id=1 AND work_date=@d2 AND start_time='08:00:00');

INSERT INTO doctor_schedules (doctor_id, room_id, work_date, start_time, end_time)
SELECT 2, 2, @d2, '13:00:00', '17:00:00' FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM doctor_schedules WHERE doctor_id=2 AND work_date=@d2 AND start_time='13:00:00');

INSERT INTO doctor_schedules (doctor_id, room_id, work_date, start_time, end_time)
SELECT 3, 3, @d3, '08:00:00', '12:00:00' FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM doctor_schedules WHERE doctor_id=3 AND work_date=@d3 AND start_time='08:00:00');

-- 2. Enrich lab_tests table
ALTER TABLE lab_tests
    ADD COLUMN IF NOT EXISTS price INT NOT NULL DEFAULT 150000 AFTER description,
    ADD COLUMN IF NOT EXISTS unit VARCHAR(40) DEFAULT NULL AFTER price,
    ADD COLUMN IF NOT EXISTS reference_range VARCHAR(120) DEFAULT NULL AFTER unit;

UPDATE lab_tests SET price = 120000, unit = 'G/L, g/dL', reference_range = 'WBC 4.0–10.0; HGB 12.0–16.0' WHERE code = 'LAB-MAU';
UPDATE lab_tests SET price = 80000, unit = 'SG, pH', reference_range = 'pH 5.0–7.5; Glucose âm tính' WHERE code = 'LAB-NUOC';

INSERT IGNORE INTO lab_tests (code, name, description, price, unit, reference_range) VALUES
    ('LAB-SA', 'Siêu âm ổ bụng tổng quát', 'Khảo sát gan, mật, tụy, lách, thận bằng sóng siêu âm', 250000, 'Mô tả hình ảnh', 'Cấu trúc nhu mô đồng nhất'),
    ('LAB-ECG', 'Điện tâm đồ (ECG 12 chuyển đạo)', 'Đánh giá nhịp tim và dẫn truyền điện tim', 180000, 'lần/phút', 'Nhịp xoang đều 60–100 l/p'),
    ('LAB-XQ', 'Chụp X-quang ngực thẳng', 'Kiểm tra hình thái phổi và bóng tim', 200000, 'Mô tả hình ảnh', 'Phổi sáng đều, không tổn thương');

-- 3. Enrich visits table with clinical diagnosis, ICD-10 and follow-up date
ALTER TABLE visits
    ADD COLUMN IF NOT EXISTS diagnosis VARCHAR(500) DEFAULT NULL AFTER examination_content,
    ADD COLUMN IF NOT EXISTS icd_code VARCHAR(20) DEFAULT NULL AFTER diagnosis,
    ADD COLUMN IF NOT EXISTS follow_up_date DATE DEFAULT NULL AFTER icd_code;

UPDATE visits SET diagnosis = 'Viêm đường hô hấp trên nhẹ', icd_code = 'J06.9'
WHERE id = 1 AND diagnosis IS NULL;

-- 4. Enrich notifications table for real in-app Notification Bell
ALTER TABLE notifications
    MODIFY COLUMN event_type VARCHAR(50) NOT NULL,
    ADD COLUMN IF NOT EXISTS title VARCHAR(160) NOT NULL DEFAULT 'Thông báo hệ thống' AFTER event_type,
    ADD COLUMN IF NOT EXISTS message VARCHAR(500) NOT NULL DEFAULT '' AFTER title,
    ADD COLUMN IF NOT EXISTS is_read BOOLEAN NOT NULL DEFAULT FALSE AFTER payload,
    ADD COLUMN IF NOT EXISTS read_at DATETIME DEFAULT NULL AFTER is_read;

UPDATE notifications SET title = 'Cập nhật lịch khám', message = 'Có hoạt động mới liên quan đến phòng khám.' WHERE message = '';

-- 5. Medicines catalog & Electronic Prescriptions
CREATE TABLE IF NOT EXISTS medicines (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(20) NOT NULL UNIQUE,
    name VARCHAR(150) NOT NULL,
    unit VARCHAR(30) NOT NULL DEFAULT 'Viên',
    default_dosage VARCHAR(200) DEFAULT NULL,
    unit_price INT NOT NULL DEFAULT 0,
    stock_qty INT NOT NULL DEFAULT 100,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO medicines (code, name, unit, default_dosage, unit_price, stock_qty) VALUES
    ('TH-PARA500', 'Paracetamol 500mg', 'Viên', 'Uống 1 viên x 3 lần/ngày sau ăn khi sốt > 38.5°C', 2000, 500),
    ('TH-AMOX500', 'Amoxicillin 500mg', 'Viên', 'Uống 1 viên x 3 lần/ngày sau ăn trong 5 ngày', 4500, 300),
    ('TH-VITC500', 'Vitamin C 500mg', 'Viên', 'Uống 1 viên/ngày vào buổi sáng sau ăn', 3000, 400),
    ('TH-OMEP20', 'Omeprazole 20mg', 'Viên', 'Uống 1 viên trước ăn sáng 30 phút', 5000, 250),
    ('TH-CETI10', 'Cetirizine 10mg', 'Viên', 'Uống 1 viên/ngày vào buổi tối', 3500, 350),
    ('TH-AMLO5', 'Amlodipine 5mg', 'Viên', 'Uống 1 viên/ngày vào buổi sáng theo chỉ định', 6000, 200),
    ('TH-ORESOL', 'Oresol gói pha uống', 'Gói', 'Pha 1 gói với 200ml nước sôi để nguội, uống từng ngụm', 4000, 300);

CREATE TABLE IF NOT EXISTS prescriptions (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    visit_id BIGINT NOT NULL UNIQUE,
    doctor_id BIGINT NOT NULL,
    notes VARCHAR(500) DEFAULT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_prescriptions_visit FOREIGN KEY (visit_id) REFERENCES visits (id),
    CONSTRAINT fk_prescriptions_doctor FOREIGN KEY (doctor_id) REFERENCES doctors (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS prescription_items (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    prescription_id BIGINT NOT NULL,
    medicine_id BIGINT DEFAULT NULL,
    medicine_name VARCHAR(150) NOT NULL,
    unit VARCHAR(30) NOT NULL DEFAULT 'Viên',
    dosage VARCHAR(250) NOT NULL,
    quantity INT NOT NULL DEFAULT 1,
    unit_price INT NOT NULL DEFAULT 0,
    CONSTRAINT fk_pitems_prescription FOREIGN KEY (prescription_id) REFERENCES prescriptions (id) ON DELETE CASCADE,
    CONSTRAINT fk_pitems_medicine FOREIGN KEY (medicine_id) REFERENCES medicines (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Seed sample prescription for visit #1
INSERT IGNORE INTO prescriptions (id, visit_id, doctor_id, notes) VALUES
    (1, 1, 1, 'Uống đủ nước ấm, nghỉ ngơi và tái khám nếu triệu chứng kéo dài trên 5 ngày.');
INSERT IGNORE INTO prescription_items (id, prescription_id, medicine_id, medicine_name, unit, dosage, quantity, unit_price) VALUES
    (1, 1, 1, 'Paracetamol 500mg', 'Viên', 'Uống 1 viên x 2 lần/ngày sau ăn nếu sốt hoặc đau nhức', 10, 2000),
    (2, 1, 3, 'Vitamin C 500mg', 'Viên', 'Uống 1 viên buổi sáng sau ăn', 10, 3000);

-- 6. Invoices & Billing (VietQR / Cash / Card / Insurance)
CREATE TABLE IF NOT EXISTS invoices (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(28) NOT NULL UNIQUE,
    appointment_id BIGINT NOT NULL UNIQUE,
    patient_id BIGINT NOT NULL,
    consultation_fee INT NOT NULL DEFAULT 0,
    lab_fee INT NOT NULL DEFAULT 0,
    medicine_fee INT NOT NULL DEFAULT 0,
    total_amount INT NOT NULL DEFAULT 0,
    payment_method ENUM('CASH','BANK_QR','CARD','INSURANCE') NOT NULL DEFAULT 'BANK_QR',
    status ENUM('UNPAID','PAID','REFUNDED') NOT NULL DEFAULT 'UNPAID',
    paid_by BIGINT DEFAULT NULL,
    paid_at DATETIME DEFAULT NULL,
    notes VARCHAR(500) DEFAULT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_invoices_appointment FOREIGN KEY (appointment_id) REFERENCES appointments (id),
    CONSTRAINT fk_invoices_patient FOREIGN KEY (patient_id) REFERENCES patients (id),
    CONSTRAINT fk_invoices_paid_by FOREIGN KEY (paid_by) REFERENCES users (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO invoices (id, code, appointment_id, patient_id, consultation_fee, lab_fee, medicine_fee, total_amount, payment_method, status, paid_by, paid_at, notes) VALUES
    (1, 'HD-DEMO-001', 1, 1, 250000, 120000, 50000, 420000, 'BANK_QR', 'PAID', 2, DATE_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 DAY), 'Thanh toán chuyển khoản VietQR tại quầy');

-- 7. Doctor Reviews
CREATE TABLE IF NOT EXISTS doctor_reviews (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    appointment_id BIGINT NOT NULL UNIQUE,
    doctor_id BIGINT NOT NULL,
    patient_id BIGINT NOT NULL,
    rating TINYINT NOT NULL,
    comment VARCHAR(500) DEFAULT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_reviews_appointment FOREIGN KEY (appointment_id) REFERENCES appointments (id),
    CONSTRAINT fk_reviews_doctor FOREIGN KEY (doctor_id) REFERENCES doctors (id),
    CONSTRAINT fk_reviews_patient FOREIGN KEY (patient_id) REFERENCES patients (id),
    CONSTRAINT ck_reviews_rating CHECK (rating BETWEEN 1 AND 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO doctor_reviews (id, appointment_id, doctor_id, patient_id, rating, comment) VALUES
    (1, 1, 1, 1, 5, 'Bác sĩ Minh tư vấn rất kỹ, giải thích dễ hiểu và đúng giờ hẹn.');

-- 8. Patient Relatives (Family Profiles)
CREATE TABLE IF NOT EXISTS patient_relatives (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    patient_id BIGINT NOT NULL,
    full_name VARCHAR(120) NOT NULL,
    relationship VARCHAR(50) NOT NULL,
    date_of_birth DATE NOT NULL,
    gender ENUM('FEMALE','MALE','OTHER','UNSPECIFIED') NOT NULL DEFAULT 'UNSPECIFIED',
    phone VARCHAR(25) DEFAULT NULL,
    notes VARCHAR(255) DEFAULT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_relatives_patient FOREIGN KEY (patient_id) REFERENCES patients (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO patient_relatives (id, patient_id, full_name, relationship, date_of_birth, gender, phone, notes) VALUES
    (1, 1, 'Nguyễn Văn Hùng', 'Cha', '1965-04-15', 'MALE', '0900000011', 'Tiền sử tăng huyết áp nhẹ');

-- 9. Clinic Global Settings (Admin configurable)
CREATE TABLE IF NOT EXISTS clinic_settings (
    setting_key VARCHAR(64) NOT NULL PRIMARY KEY,
    setting_value VARCHAR(500) NOT NULL,
    label VARCHAR(120) NOT NULL,
    updated_by BIGINT DEFAULT NULL,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_settings_user FOREIGN KEY (updated_by) REFERENCES users (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO clinic_settings (setting_key, setting_value, label, updated_by) VALUES
    ('clinic_name', 'Phòng khám Đa khoa ClinicBook', 'Tên phòng khám', 1),
    ('clinic_address', '123 Nguyễn Văn Cừ, Quận 5, TP. Hồ Chí Minh', 'Địa chỉ phòng khám', 1),
    ('clinic_phone', '1900 6868', 'Hotline hỗ trợ', 1),
    ('working_hours', '07:30 – 17:30 (Thứ 2 – Thứ 7)', 'Giờ làm việc', 1),
    ('slot_duration_minutes', '30', 'Thời lượng mỗi khung giờ khám (phút)', 1),
    ('bank_code', 'VCB', 'Mã ngân hàng VietQR (VD: VCB, MB, TCB, BIDV)', 1),
    ('bank_account', '0123456789', 'Số tài khoản nhận viện phí', 1),
    ('bank_owner', 'PHONG KHAM DA KHOA CLINICBOOK', 'Chủ tài khoản ngân hàng', 1);

-- 10. Revenue daily view for Admin Dashboard
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_revenue_daily AS
SELECT DATE(COALESCE(paid_at, created_at)) AS activity_date,
       COUNT(*) AS invoice_count,
       SUM(CASE WHEN status = 'PAID' THEN total_amount ELSE 0 END) AS paid_revenue,
       SUM(CASE WHEN status = 'UNPAID' THEN total_amount ELSE 0 END) AS unpaid_amount
FROM invoices
GROUP BY DATE(COALESCE(paid_at, created_at));
