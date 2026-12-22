USE clinicbook_db;

CREATE INDEX ix_users_role_status ON users (role, status);
CREATE INDEX ix_patients_name ON patients (full_name);
CREATE INDEX ix_patients_phone ON patients (phone);
CREATE INDEX ix_doctors_name ON doctors (full_name);
CREATE INDEX ix_specialties_name ON specialties (name);
CREATE INDEX ix_rooms_name ON rooms (name);

CREATE INDEX ix_schedules_doctor_date ON doctor_schedules (doctor_id, work_date, start_time, end_time);
CREATE INDEX ix_schedules_room_date ON doctor_schedules (room_id, work_date, start_time, end_time);
CREATE INDEX ix_appointments_doctor_date ON appointments (doctor_id, appointment_date, start_time, end_time, status);
CREATE INDEX ix_appointments_room_date ON appointments (room_id, appointment_date, start_time, end_time, status);
CREATE INDEX ix_appointments_patient_date ON appointments (patient_id, appointment_date, start_time);
CREATE INDEX ix_appointments_date_status ON appointments (appointment_date, status);
CREATE INDEX ix_queue_tickets_call_order ON queue_tickets (room_id, queue_date, status, ticket_number);
CREATE INDEX ix_visits_started ON visits (started_at, status);
CREATE INDEX ix_lab_orders_status_created ON lab_orders (status, created_at);
CREATE INDEX ix_appointment_logs_history ON appointment_logs (appointment_id, created_at, id);
CREATE INDEX ix_notifications_feed ON notifications (user_id, id);
CREATE INDEX ix_audit_logs_recent ON audit_logs (created_at, id);
