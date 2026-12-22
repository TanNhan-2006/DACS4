USE clinicbook_db;

-- Mỗi procedure có thân là một SELECT. Có thể import trực tiếp qua phpMyAdmin.
-- Server kiểm tra vai trò và phạm vi bản ghi trước khi gọi procedure.
DROP PROCEDURE IF EXISTS sp_queue_by_room_date;
CREATE PROCEDURE sp_queue_by_room_date(
    IN p_room_id BIGINT,
    IN p_queue_date DATE,
    IN p_doctor_id BIGINT
)
READS SQL DATA
SQL SECURITY INVOKER
SELECT queue_ticket_id, queue_date, ticket_number, queue_status, appointment_id,
       appointment_status, patient_id, patient_name, doctor_id, doctor_name,
       room_id, room_code, room_name, checked_in_at
FROM v_queue_board
WHERE room_id = p_room_id
  AND queue_date = p_queue_date
  AND (p_doctor_id IS NULL OR doctor_id = p_doctor_id)
ORDER BY ticket_number;

DROP PROCEDURE IF EXISTS sp_statistics_by_range;
CREATE PROCEDURE sp_statistics_by_range(
    IN p_from_date DATE,
    IN p_to_date_exclusive DATE
)
READS SQL DATA
SQL SECURITY INVOKER
SELECT COALESCE(SUM(appointment_count), 0) AS appointment_count,
       COALESCE(SUM(pending_count), 0) AS pending_count,
       COALESCE(SUM(confirmed_count), 0) AS confirmed_count,
       COALESCE(SUM(cancelled_count), 0) AS cancelled_count,
       COALESCE(SUM(completed_appointment_count), 0) AS completed_appointment_count,
       COALESCE(SUM(completed_visit_count), 0) AS completed_visit_count,
       COALESCE(SUM(lab_order_count), 0) AS lab_order_count
FROM v_daily_statistics
WHERE activity_date >= p_from_date AND activity_date < p_to_date_exclusive;
