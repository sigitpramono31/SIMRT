USE db_simrt;

ALTER TABLE notifications
    ADD COLUMN dedupe_key VARCHAR(100) NULL AFTER recipient_nip,
    ADD UNIQUE KEY uq_notifications_dedupe_key (dedupe_key);

UPDATE notifications
SET recipient_nip = NULL
WHERE target_role = 'ADMIN';
