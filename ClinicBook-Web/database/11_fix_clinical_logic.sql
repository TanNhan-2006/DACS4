-- ============================================================================
-- ClinicBook Web v3.1 — Clinical Logic & Data Integrity Upgrade
-- Compatible with MariaDB 10.4+ (XAMPP) & MySQL 8.0+
--   1. Add `appointments.relative_id` FK -> `patient_relatives(id)` (book for family)
--   2. Clean up leftover automated audit test records from 2026-12-22
--   3. Ensure upcoming 7-day doctor schedules exist for realistic booking demos
--   4. Ensure `clinicbook` user has full grants on both localhost & 127.0.0.1
-- ============================================================================

SET NAMES utf8mb4;
SET SESSION time_zone = '+07:00';

-- 1. Idempotently add `relative_id` to `appointments`
SET @col_rel := (
  SELECT COUNT(*)
  FROM INFORMATION_SCHEMA.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE()
    AND TABLE_NAME = 'appointments'
    AND COLUMN_NAME = 'relative_id'
);
SET @sql_rel := IF(
  @col_rel = 0,
  'ALTER TABLE appointments ADD COLUMN relative_id BIGINT NULL DEFAULT NULL AFTER patient_id, ADD KEY idx_appointments_relative (relative_id), ADD CONSTRAINT fk_appointments_relative FOREIGN KEY (relative_id) REFERENCES patient_relatives (id) ON DELETE SET NULL',
  'SELECT 1'
);
PREPARE stmt_rel FROM @sql_rel;
EXECUTE stmt_rel;
DEALLOCATE PREPARE stmt_rel;

-- 2. Clean up temporary automated logic-audit records from 2026-12-22
DELETE FROM prescription_items
WHERE prescription_id IN (
  SELECT id FROM prescriptions WHERE notes = 'Ke don sau khi hoan thanh kham'
);
DELETE FROM prescriptions WHERE notes = 'Ke don sau khi hoan thanh kham';

DELETE FROM lab_orders WHERE instructions = 'XN mau chua lam';

DELETE FROM invoices
WHERE appointment_id IN (
  SELECT id FROM appointments WHERE reason LIKE 'Mo phong di kham thuc te%' OR reason LIKE 'Test trung gio BN%'
);
DELETE FROM visits
WHERE queue_ticket_id IN (
  SELECT id FROM queue_tickets WHERE appointment_id IN (
    SELECT id FROM appointments WHERE reason LIKE 'Mo phong di kham thuc te%' OR reason LIKE 'Test trung gio BN%'
  )
);
DELETE FROM queue_tickets
WHERE appointment_id IN (
  SELECT id FROM appointments WHERE reason LIKE 'Mo phong di kham thuc te%' OR reason LIKE 'Test trung gio BN%'
);
DELETE FROM appointment_intakes
WHERE appointment_id IN (
  SELECT id FROM appointments WHERE reason LIKE 'Mo phong di kham thuc te%' OR reason LIKE 'Test trung gio BN%'
);
DELETE FROM appointment_logs
WHERE appointment_id IN (
  SELECT id FROM appointments WHERE reason LIKE 'Mo phong di kham thuc te%' OR reason LIKE 'Test trung gio BN%' OR reason LIKE 'Kiểm thử tranh chấp đồng thời%'
);
DELETE FROM appointments
WHERE reason LIKE 'Mo phong di kham thuc te%' OR reason LIKE 'Test trung gio BN%' OR reason LIKE 'Kiểm thử tranh chấp đồng thời%';

-- Restore stock_qty of TH-AMLO5 / medicines back to clean baseline if deducted by audit test
UPDATE medicines SET stock_qty = 200 WHERE code = 'TH-AMLO5' AND stock_qty < 200;
UPDATE medicines SET stock_qty = 500 WHERE code = 'TH-PARA500' AND stock_qty < 500;

-- 3. Seed clean upcoming shifts for the next 5 days (skipping if shift already exists)
INSERT INTO doctor_schedules (doctor_id, room_id, work_date, start_time, end_time)
SELECT d.id,
       CASE d.code WHEN 'BS001' THEN 1 WHEN 'BS002' THEN 2 WHEN 'BS003' THEN 3 WHEN 'BS004' THEN 4 ELSE 5 END,
       DATE_ADD(CURRENT_DATE, INTERVAL n.offset DAY),
       CASE WHEN n.slot = 1 THEN '08:00:00' ELSE '13:30:00' END,
       CASE WHEN n.slot = 1 THEN '12:00:00' ELSE '17:30:00' END
FROM doctors d
CROSS JOIN (
  SELECT 0 AS offset, 1 AS slot UNION ALL SELECT 0, 2 UNION ALL
  SELECT 1, 1 UNION ALL SELECT 1, 2 UNION ALL
  SELECT 2, 1 UNION ALL SELECT 2, 2 UNION ALL
  SELECT 3, 1 UNION ALL SELECT 4, 1 UNION ALL SELECT 5, 1
) n
WHERE d.is_active = TRUE
  AND NOT EXISTS (
    SELECT 1 FROM doctor_schedules ds
    WHERE ds.doctor_id = d.id
      AND ds.work_date = DATE_ADD(CURRENT_DATE, INTERVAL n.offset DAY)
      AND ds.start_time = CASE WHEN n.slot = 1 THEN '08:00:00' ELSE '13:30:00' END
  );

-- 4. Ensure clinicbook JDBC grants exist for both localhost and 127.0.0.1
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON clinicbook_db.* TO 'clinicbook'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON clinicbook_db.* TO 'clinicbook'@'127.0.0.1';
FLUSH PRIVILEGES;
