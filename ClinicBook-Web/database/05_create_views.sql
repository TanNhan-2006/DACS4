USE clinicbook_db;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_appointments_detail AS
SELECT a.id AS appointment_id, a.code AS appointment_code, a.appointment_date,
       a.start_time, a.end_time, a.status, a.version, a.reason,
       p.id AS patient_id, p.code AS patient_code, p.full_name AS patient_name,
       d.id AS doctor_id, d.full_name AS doctor_name,
       s.id AS specialty_id, s.name AS specialty_name,
       r.id AS room_id, r.code AS room_code, r.name AS room_name
FROM appointments AS a
JOIN patients AS p ON p.id = a.patient_id
JOIN doctors AS d ON d.id = a.doctor_id
JOIN specialties AS s ON s.id = a.specialty_id
JOIN rooms AS r ON r.id = a.room_id;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_queue_board AS
SELECT q.id AS queue_ticket_id, q.queue_date, q.ticket_number, q.status AS queue_status,
       a.appointment_id, a.appointment_code, a.status AS appointment_status,
       a.patient_id, a.patient_name, a.doctor_id, a.doctor_name,
       q.room_id, a.room_code, a.room_name, q.created_at AS checked_in_at
FROM queue_tickets AS q
JOIN v_appointments_detail AS a ON a.appointment_id = q.appointment_id;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_lab_order_summary AS
SELECT o.id AS lab_order_id, o.visit_id, o.status, o.assigned_to,
       o.created_at, o.updated_at, t.id AS lab_test_id, t.name AS lab_test_name,
       a.id AS appointment_id, a.doctor_id, p.id AS patient_id, p.full_name AS patient_name,
       r.id AS lab_result_id, r.reported_at
FROM lab_orders AS o
JOIN lab_tests AS t ON t.id = o.lab_test_id
JOIN visits AS v ON v.id = o.visit_id
JOIN queue_tickets AS q ON q.id = v.queue_ticket_id
JOIN appointments AS a ON a.id = q.appointment_id
JOIN patients AS p ON p.id = a.patient_id
LEFT JOIN lab_results AS r ON r.lab_order_id = o.id;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_daily_statistics AS
SELECT activity_date,
       SUM(appointment_count) AS appointment_count,
       SUM(pending_count) AS pending_count,
       SUM(confirmed_count) AS confirmed_count,
       SUM(cancelled_count) AS cancelled_count,
       SUM(completed_appointment_count) AS completed_appointment_count,
       SUM(completed_visit_count) AS completed_visit_count,
       SUM(lab_order_count) AS lab_order_count
FROM (
    SELECT appointment_date AS activity_date,
           COUNT(*) AS appointment_count,
           SUM(CASE WHEN status = 'PENDING' THEN 1 ELSE 0 END) AS pending_count,
           SUM(CASE WHEN status = 'CONFIRMED' THEN 1 ELSE 0 END) AS confirmed_count,
           SUM(CASE WHEN status = 'CANCELLED' THEN 1 ELSE 0 END) AS cancelled_count,
           SUM(CASE WHEN status = 'COMPLETED' THEN 1 ELSE 0 END) AS completed_appointment_count,
           0 AS completed_visit_count, 0 AS lab_order_count
    FROM appointments
    GROUP BY appointment_date
    UNION ALL
    SELECT DATE(ended_at), 0, 0, 0, 0, 0, COUNT(*), 0
    FROM visits
    WHERE status = 'COMPLETED'
    GROUP BY DATE(ended_at)
    UNION ALL
    SELECT DATE(created_at), 0, 0, 0, 0, 0, 0, COUNT(*)
    FROM lab_orders
    GROUP BY DATE(created_at)
) AS daily_activity
GROUP BY activity_date;
