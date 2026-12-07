USE db_simrt;

ALTER TABLE rooms
    DROP COLUMN facilities,
    ADD COLUMN maintenance_reason VARCHAR(500) NOT NULL DEFAULT '';

CREATE TABLE booking_status_history (
    id BIGINT NOT NULL AUTO_INCREMENT,
    booking_id VARCHAR(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL,
    event_type VARCHAR(20) NOT NULL,
    from_status VARCHAR(32) NULL,
    to_status VARCHAR(32) NOT NULL,
    description VARCHAR(500) NOT NULL,
    actor_name VARCHAR(120) NOT NULL,
    actor_role VARCHAR(32) NOT NULL,
    changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_booking_history_booking_time (booking_id, changed_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO booking_status_history
    (booking_id, event_type, from_status, to_status, description, actor_name, actor_role, changed_at)
SELECT id, 'STATUS', NULL, status, 'Status saat fitur riwayat diaktifkan.', 'Sistem', 'MIGRASI', CURRENT_TIMESTAMP
FROM bookings;
