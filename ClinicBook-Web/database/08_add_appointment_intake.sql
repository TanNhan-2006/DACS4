USE clinicbook_db;

CREATE TABLE IF NOT EXISTS appointment_intakes (
    appointment_id BIGINT PRIMARY KEY,
    symptoms VARCHAR(1500) NOT NULL,
    onset VARCHAR(300),
    medications VARCHAR(500),
    allergies VARCHAR(500),
    ai_consent BOOLEAN NOT NULL DEFAULT FALSE,
    revision INT UNSIGNED NOT NULL DEFAULT 1,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_intake_appointment FOREIGN KEY (appointment_id) REFERENCES appointments(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
