USE clinicbook_db;
SET NAMES utf8mb4;
SET SESSION time_zone = '+07:00';

-- Chạy ngay sau 01–06 để kiểm tra bộ mẫu. Script chỉ đọc dữ liệu.
SELECT VERSION() AS database_version, @@session.time_zone AS clinic_time_zone;
SET @demo_date = (SELECT appointment_date FROM appointments WHERE code = 'LH-DEMO-002');

WITH checks AS (
    SELECT 'DB-01' AS test_id, '16 tables use InnoDB' AS test_name, 16 AS expected_value,
           (SELECT COUNT(*) FROM information_schema.tables
            WHERE table_schema = 'clinicbook_db' AND engine = 'InnoDB'
              AND table_name IN ('users','patients','doctors','specialties','rooms','doctor_schedules',
                  'appointments','queue_counters','queue_tickets','visits','lab_tests','lab_orders',
                  'lab_results','appointment_logs','notifications','audit_logs')) AS actual_value
    UNION ALL
    SELECT 'DB-02', 'Demo accounts', 10, COUNT(*)
    FROM users WHERE username IN ('admin','reception1','reception2','doctor1','doctor2','doctor3',
                                  'lab1','patient1','patient2','patient_locked')
    UNION ALL
    SELECT 'DB-03', 'Active demo roles represented', 5, COUNT(DISTINCT role)
    FROM users WHERE status = 'ACTIVE'
    UNION ALL
    SELECT 'DB-04', 'Locked demo account', 1, COUNT(*)
    FROM users WHERE username = 'patient_locked' AND status = 'LOCKED'
    UNION ALL
    SELECT 'DB-05', 'Demo BCrypt format', 10, COUNT(*)
    FROM users
    WHERE username IN ('admin','reception1','reception2','doctor1','doctor2','doctor3',
                       'lab1','patient1','patient2','patient_locked')
      AND CHAR_LENGTH(password_hash) = 60 AND LEFT(password_hash, 7) = '$2a$12$'
    UNION ALL
    SELECT 'DB-06', 'Profile role link violations', 0,
           (SELECT COUNT(*) FROM patients p JOIN users u ON u.id = p.user_id WHERE u.role <> 'PATIENT') +
           (SELECT COUNT(*) FROM doctors d JOIN users u ON u.id = d.user_id WHERE u.role <> 'DOCTOR')
    UNION ALL
    SELECT 'DB-07', 'Overlapping active shifts', 0, COUNT(*)
    FROM doctor_schedules a JOIN doctor_schedules b
      ON a.id < b.id AND a.work_date = b.work_date
      AND (a.doctor_id = b.doctor_id OR a.room_id = b.room_id)
      AND a.start_time < b.end_time AND a.end_time > b.start_time
    WHERE a.is_active AND b.is_active
    UNION ALL
    SELECT 'DB-08', 'Overlapping non-cancelled appointments', 0, COUNT(*)
    FROM appointments a JOIN appointments b
      ON a.id < b.id AND a.appointment_date = b.appointment_date
      AND (a.doctor_id = b.doctor_id OR a.room_id = b.room_id)
      AND a.start_time < b.end_time AND a.end_time > b.start_time
    WHERE a.status <> 'CANCELLED' AND b.status <> 'CANCELLED'
    UNION ALL
    SELECT 'DB-09', 'Demo bookings outside their shift', 0, COUNT(*)
    FROM appointments a
    WHERE a.code LIKE 'LH-DEMO-%' AND a.status <> 'CANCELLED'
      AND NOT EXISTS (
          SELECT 1 FROM doctor_schedules s
          WHERE s.doctor_id = a.doctor_id AND s.room_id = a.room_id
            AND s.work_date = a.appointment_date AND s.is_active
            AND s.start_time <= a.start_time AND s.end_time >= a.end_time
      )
    UNION ALL
    SELECT 'DB-10', 'Queue counters different from highest ticket', 0, COUNT(*)
    FROM queue_counters c
    WHERE c.last_number <> COALESCE(
        (SELECT MAX(q.ticket_number) FROM queue_tickets q
         WHERE q.room_id = c.room_id AND q.queue_date = c.queue_date), 0
    )
    UNION ALL
    SELECT 'DB-11', 'Queue and appointment status mismatches', 0, COUNT(*)
    FROM queue_tickets q JOIN appointments a ON a.id = q.appointment_id
    WHERE a.status <> CASE q.status
        WHEN 'WAITING' THEN 'CHECKED_IN'
        WHEN 'CALLED' THEN 'CHECKED_IN'
        WHEN 'IN_PROGRESS' THEN 'IN_PROGRESS'
        WHEN 'COMPLETED' THEN 'COMPLETED'
        WHEN 'SKIPPED' THEN 'NO_SHOW'
    END
    UNION ALL
    SELECT 'DB-12', 'Visit and ticket status mismatches', 0, COUNT(*)
    FROM queue_tickets q LEFT JOIN visits v ON v.queue_ticket_id = q.id
    WHERE (q.status IN ('IN_PROGRESS','COMPLETED') AND (v.id IS NULL OR v.status <> q.status))
       OR (q.status NOT IN ('IN_PROGRESS','COMPLETED') AND v.id IS NOT NULL)
    UNION ALL
    SELECT 'DB-13', 'Lab order and result mismatches', 0, COUNT(*)
    FROM lab_orders o LEFT JOIN lab_results r ON r.lab_order_id = o.id
    WHERE (o.status = 'COMPLETED' AND (r.id IS NULL OR r.reported_by <> o.assigned_to))
       OR (o.status <> 'COMPLETED' AND r.id IS NOT NULL)
    UNION ALL
    SELECT 'DB-14', 'Day-offset statistics sum to seven appointments', 7,
           COALESCE(SUM(appointment_count), 0)
    FROM v_daily_statistics
    WHERE activity_date BETWEEN DATE_SUB(@demo_date, INTERVAL 1 DAY) AND DATE_ADD(@demo_date, INTERVAL 1 DAY)
    UNION ALL
    SELECT 'DB-15', 'Room P101 demo waiting tickets for BS001', 2, COUNT(*)
    FROM v_queue_board
    WHERE queue_date = @demo_date AND room_code = 'P101' AND doctor_id = 1 AND queue_status = 'WAITING'
)
SELECT test_id, test_name, expected_value, actual_value,
       CASE WHEN actual_value = expected_value THEN 'PASS' ELSE 'FAIL' END AS result
FROM checks
ORDER BY test_id;

-- Dự kiến thứ tự 1, 2. Khoảng thống kê là [từ ngày, đến trước ngày).
CALL sp_queue_by_room_date(1, @demo_date, 1);
CALL sp_statistics_by_range(DATE_SUB(@demo_date, INTERVAL 1 DAY), DATE_ADD(@demo_date, INTERVAL 2 DAY));

-- Kiểm tra riêng một khoảng không có dữ liệu. Mọi số đếm dự kiến bằng 0.
CALL sp_statistics_by_range(DATE_ADD(@demo_date, INTERVAL 10 DAY), DATE_ADD(@demo_date, INTERVAL 11 DAY));
