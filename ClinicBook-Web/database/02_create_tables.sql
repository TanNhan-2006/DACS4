USE clinicbook_db;
SET NAMES utf8mb4;
SET SESSION time_zone = '+07:00';

CREATE TABLE users (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL UNIQUE,
    display_name VARCHAR(120) NOT NULL,
    password_hash CHAR(60) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    role ENUM('ADMIN','RECEPTIONIST','DOCTOR','LAB_TECHNICIAN','PATIENT') NOT NULL,
    status ENUM('ACTIVE','LOCKED') NOT NULL DEFAULT 'ACTIVE',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT ck_users_password_hash CHECK (
        LEFT(password_hash, 4) IN ('$2a$', '$2b$', '$2y$') AND CHAR_LENGTH(password_hash) = 60
    )
) ENGINE=InnoDB;

CREATE TABLE specialties (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(20) NOT NULL UNIQUE,
    name VARCHAR(120) NOT NULL,
    description VARCHAR(500),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT ck_specialties_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB;

CREATE TABLE rooms (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(20) NOT NULL UNIQUE,
    name VARCHAR(120) NOT NULL,
    location VARCHAR(120),
    description VARCHAR(500),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT ck_rooms_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB;

CREATE TABLE patients (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNIQUE,
    code VARCHAR(20) NOT NULL UNIQUE,
    full_name VARCHAR(120) NOT NULL,
    date_of_birth DATE NOT NULL,
    gender ENUM('FEMALE','MALE','OTHER','UNSPECIFIED') NOT NULL DEFAULT 'UNSPECIFIED',
    phone VARCHAR(25),
    email VARCHAR(254),
    address VARCHAR(255),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_patients_user FOREIGN KEY (user_id) REFERENCES users (id),
    CONSTRAINT ck_patients_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB;

CREATE TABLE doctors (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNIQUE,
    specialty_id BIGINT NOT NULL,
    code VARCHAR(20) NOT NULL UNIQUE,
    full_name VARCHAR(120) NOT NULL,
    phone VARCHAR(25),
    email VARCHAR(254),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_doctors_user FOREIGN KEY (user_id) REFERENCES users (id),
    CONSTRAINT fk_doctors_specialty FOREIGN KEY (specialty_id) REFERENCES specialties (id),
    CONSTRAINT ck_doctors_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB;

CREATE TABLE doctor_schedules (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    doctor_id BIGINT NOT NULL,
    room_id BIGINT NOT NULL,
    work_date DATE NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_schedules_doctor FOREIGN KEY (doctor_id) REFERENCES doctors (id),
    CONSTRAINT fk_schedules_room FOREIGN KEY (room_id) REFERENCES rooms (id),
    CONSTRAINT ck_schedules_window CHECK (start_time >= '00:00:00' AND start_time < end_time AND end_time < '24:00:00'),
    CONSTRAINT ck_schedules_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB;

CREATE TABLE appointments (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(24) NOT NULL UNIQUE,
    patient_id BIGINT NOT NULL,
    doctor_id BIGINT NOT NULL,
    specialty_id BIGINT NOT NULL,
    room_id BIGINT NOT NULL,
    appointment_date DATE NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    reason VARCHAR(500) NOT NULL,
    status ENUM('PENDING','CONFIRMED','CHECKED_IN','IN_PROGRESS','COMPLETED','CANCELLED','NO_SHOW')
        NOT NULL DEFAULT 'PENDING',
    version INT NOT NULL DEFAULT 0,
    created_by BIGINT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_appointments_room_date UNIQUE (id, room_id, appointment_date),
    CONSTRAINT fk_appointments_patient FOREIGN KEY (patient_id) REFERENCES patients (id),
    CONSTRAINT fk_appointments_doctor FOREIGN KEY (doctor_id) REFERENCES doctors (id),
    CONSTRAINT fk_appointments_specialty FOREIGN KEY (specialty_id) REFERENCES specialties (id),
    CONSTRAINT fk_appointments_room FOREIGN KEY (room_id) REFERENCES rooms (id),
    CONSTRAINT fk_appointments_creator FOREIGN KEY (created_by) REFERENCES users (id),
    CONSTRAINT ck_appointments_window CHECK (start_time >= '00:00:00' AND start_time < end_time AND end_time < '24:00:00'),
    CONSTRAINT ck_appointments_version CHECK (version >= 0)
) ENGINE=InnoDB;

CREATE TABLE queue_counters (
    room_id BIGINT NOT NULL,
    queue_date DATE NOT NULL,
    last_number INT NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (room_id, queue_date),
    CONSTRAINT fk_queue_counters_room FOREIGN KEY (room_id) REFERENCES rooms (id),
    CONSTRAINT ck_queue_counters_number CHECK (last_number >= 0)
) ENGINE=InnoDB;

CREATE TABLE queue_tickets (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    appointment_id BIGINT NOT NULL UNIQUE,
    room_id BIGINT NOT NULL,
    queue_date DATE NOT NULL,
    ticket_number INT NOT NULL,
    status ENUM('WAITING','CALLED','IN_PROGRESS','COMPLETED','SKIPPED') NOT NULL DEFAULT 'WAITING',
    checked_in_by BIGINT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT uq_queue_tickets_number UNIQUE (room_id, queue_date, ticket_number),
    CONSTRAINT fk_queue_tickets_appointment FOREIGN KEY (appointment_id, room_id, queue_date)
        REFERENCES appointments (id, room_id, appointment_date),
    CONSTRAINT fk_queue_tickets_counter FOREIGN KEY (room_id, queue_date)
        REFERENCES queue_counters (room_id, queue_date),
    CONSTRAINT fk_queue_tickets_user FOREIGN KEY (checked_in_by) REFERENCES users (id),
    CONSTRAINT ck_queue_tickets_number CHECK (ticket_number > 0)
) ENGINE=InnoDB;

CREATE TABLE visits (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    queue_ticket_id BIGINT NOT NULL UNIQUE,
    status ENUM('IN_PROGRESS','COMPLETED') NOT NULL DEFAULT 'IN_PROGRESS',
    examination_content TEXT,
    notes TEXT,
    started_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ended_at DATETIME,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_visits_queue_ticket FOREIGN KEY (queue_ticket_id) REFERENCES queue_tickets (id),
    CONSTRAINT ck_visits_end CHECK (
        (status = 'IN_PROGRESS' AND ended_at IS NULL) OR
        (status = 'COMPLETED' AND ended_at IS NOT NULL AND ended_at >= started_at)
    )
) ENGINE=InnoDB;

CREATE TABLE lab_tests (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(20) NOT NULL UNIQUE,
    name VARCHAR(120) NOT NULL,
    description VARCHAR(500),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT ck_lab_tests_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB;

CREATE TABLE lab_orders (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    visit_id BIGINT NOT NULL,
    lab_test_id BIGINT NOT NULL,
    assigned_to BIGINT,
    status ENUM('PENDING','PROCESSING','COMPLETED','CANCELLED') NOT NULL DEFAULT 'PENDING',
    instructions VARCHAR(500),
    cancellation_reason VARCHAR(500),
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_lab_orders_visit FOREIGN KEY (visit_id) REFERENCES visits (id),
    CONSTRAINT fk_lab_orders_test FOREIGN KEY (lab_test_id) REFERENCES lab_tests (id),
    CONSTRAINT fk_lab_orders_technician FOREIGN KEY (assigned_to) REFERENCES users (id),
    CONSTRAINT ck_lab_orders_assignee CHECK (status NOT IN ('PROCESSING','COMPLETED') OR assigned_to IS NOT NULL),
    CONSTRAINT ck_lab_orders_cancellation CHECK (
        (status = 'CANCELLED' AND cancellation_reason IS NOT NULL AND CHAR_LENGTH(TRIM(cancellation_reason)) > 0) OR
        (status <> 'CANCELLED' AND cancellation_reason IS NULL)
    )
) ENGINE=InnoDB;

CREATE TABLE lab_results (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    lab_order_id BIGINT NOT NULL UNIQUE,
    reported_by BIGINT NOT NULL,
    result_text TEXT NOT NULL,
    reported_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_lab_results_order FOREIGN KEY (lab_order_id) REFERENCES lab_orders (id),
    CONSTRAINT fk_lab_results_reporter FOREIGN KEY (reported_by) REFERENCES users (id)
) ENGINE=InnoDB;

CREATE TABLE appointment_logs (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    appointment_id BIGINT NOT NULL,
    actor_user_id BIGINT NOT NULL,
    action ENUM('CREATED','CONFIRMED','RESCHEDULED','CANCELLED','CHECKED_IN','VISIT_STARTED','VISIT_COMPLETED','NO_SHOW') NOT NULL,
    before_data JSON,
    after_data JSON NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_appointment_logs_appointment FOREIGN KEY (appointment_id) REFERENCES appointments (id),
    CONSTRAINT fk_appointment_logs_actor FOREIGN KEY (actor_user_id) REFERENCES users (id)
) ENGINE=InnoDB;

CREATE TABLE notifications (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    event_type ENUM(
        'APPOINTMENT_CREATED','APPOINTMENT_UPDATED','APPOINTMENT_CANCELLED','QUEUE_UPDATED',
        'PATIENT_CHECKED_IN','VISIT_STARTED','VISIT_COMPLETED','LAB_ORDER_CREATED',
        'LAB_ORDER_UPDATED','LAB_RESULT_UPDATED','SCHEDULE_UPDATED'
    ) NOT NULL,
    payload JSON NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_notifications_user FOREIGN KEY (user_id) REFERENCES users (id)
) ENGINE=InnoDB;

CREATE TABLE audit_logs (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    actor_user_id BIGINT NOT NULL,
    action VARCHAR(50) NOT NULL,
    entity_type VARCHAR(50) NOT NULL,
    entity_id BIGINT,
    request_id VARCHAR(80),
    details JSON,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_audit_logs_actor FOREIGN KEY (actor_user_id) REFERENCES users (id)
) ENGINE=InnoDB;
