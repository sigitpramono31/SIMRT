USE db_simrt;

CREATE TABLE booking_status_history_archive LIKE booking_status_history;

ALTER TABLE booking_status_history_archive
    ADD COLUMN archived_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP AFTER changed_at;

CREATE INDEX idx_booking_history_archive_time
    ON booking_status_history_archive (archived_at);
