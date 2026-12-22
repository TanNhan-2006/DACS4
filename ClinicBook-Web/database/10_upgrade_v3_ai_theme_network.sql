-- ============================================================================
-- ClinicBook Web v3.0 Enterprise Upgrade Migration
-- Compatible with MariaDB 10.4+ (XAMPP) & MySQL 8.0+
-- Features:
--   1. Doctor Avatar URL (`doctors.avatar_url`)
--   2. Password Reset Requests (`password_reset_requests`) for Forgot Password
--   3. Live AI Chatbot & SMTP Email settings in `clinic_settings`
--   4. Clean up temporary E2E test records for a clean demo database
-- ============================================================================

SET NAMES utf8mb4;

-- 1. Idempotently add `avatar_url` column to `doctors`
SET @col_exists := (
  SELECT COUNT(*)
  FROM INFORMATION_SCHEMA.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE()
    AND TABLE_NAME = 'doctors'
    AND COLUMN_NAME = 'avatar_url'
);
SET @sql_avatar := IF(
  @col_exists = 0,
  'ALTER TABLE doctors ADD COLUMN avatar_url VARCHAR(500) NULL DEFAULT NULL AFTER avatar_color',
  'SELECT 1'
);
PREPARE stmt_avatar FROM @sql_avatar;
EXECUTE stmt_avatar;
DEALLOCATE PREPARE stmt_avatar;

-- 2. Create `password_reset_requests` table for Forgot Password workflow
CREATE TABLE IF NOT EXISTS password_reset_requests (
  id          BIGINT       NOT NULL AUTO_INCREMENT,
  user_id     BIGINT       NOT NULL,
  username    VARCHAR(50)  NOT NULL,
  phone       VARCHAR(25)  NULL,
  reason      VARCHAR(300) NULL,
  status      ENUM('PENDING','RESOLVED','REJECTED') NOT NULL DEFAULT 'PENDING',
  resolved_by BIGINT       NULL,
  resolved_at DATETIME     NULL DEFAULT NULL,
  created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_prr_status_created (status, created_at),
  KEY idx_prr_user (user_id),
  CONSTRAINT fk_prr_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_prr_resolver FOREIGN KEY (resolved_by) REFERENCES users (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. Seed AI Chatbot & Optional SMTP settings (Admin can edit live in Settings)
INSERT IGNORE INTO clinic_settings (setting_key, setting_value, label) VALUES
  ('ai_provider',    'auto',             'Nhà cung cấp AI Chat (auto / gemini / openai)'),
  ('gemini_api_key', '',                      'Google Gemini API Key (AIza... hoặc AQ... - nhập để bật Chat AI)'),
  ('openai_api_key', '',                      'OpenAI API Key (bắt đầu bằng sk-... - tùy chọn thay thế Gemini)'),
  ('ai_model',       'gemini-3.5-flash-lite', 'Mô hình AI Chat (VD: gemini-3.5-flash-lite hoặc gpt-4.1-mini)'),
  ('smtp_host',      '',                 'Máy chủ SMTP Email (VD: smtp.gmail.com, để trống nếu tắt)'),
  ('smtp_port',      '587',              'Cổng SMTP (587 STARTTLS / 465 SSL)'),
  ('smtp_user',      '',                 'Tài khoản Email SMTP'),
  ('smtp_password',  '',                 'Mật khẩu ứng dụng SMTP (App Password)'),
  ('smtp_from',      '',                 'Email người gửi hiển thị (From)');

-- 4. Clean up temporary E2E test artifacts from previous automated verification runs
DELETE FROM notifications
WHERE user_id IN (SELECT id FROM users WHERE username LIKE 'testuser_%');

DELETE FROM audit_logs
WHERE actor_user_id IN (SELECT id FROM users WHERE username LIKE 'testuser_%');

DELETE FROM patients
WHERE user_id IN (SELECT id FROM users WHERE username LIKE 'testuser_%')
  AND id NOT IN (SELECT DISTINCT patient_id FROM appointments);

DELETE FROM users
WHERE username LIKE 'testuser_%'
  AND id NOT IN (SELECT COALESCE(user_id, 0) FROM patients)
  AND id NOT IN (SELECT COALESCE(user_id, 0) FROM doctors);

DELETE FROM lab_tests
WHERE (code LIKE 'LAB-G%' OR code LIKE 'LAB-TEST%')
  AND id NOT IN (SELECT DISTINCT lab_test_id FROM lab_orders);

DELETE FROM medicines
WHERE (code LIKE 'TH-Z%' OR code LIKE 'TH-TEST%')
  AND id NOT IN (SELECT DISTINCT COALESCE(medicine_id, 0) FROM prescription_items);

-- Ensure clinicbook JDBC user has full DML privileges on all tables including new ones
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON clinicbook_db.* TO 'clinicbook'@'127.0.0.1';
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON clinicbook_db.* TO 'clinicbook'@'localhost';
FLUSH PRIVILEGES;
