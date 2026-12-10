USE db_simrt;

ALTER TABLE bookings
    ADD COLUMN borrower_nip VARCHAR(30) NULL AFTER borrower_name,
    ADD KEY idx_bookings_borrower_nip_date (borrower_nip, booking_date);

UPDATE bookings b
JOIN (
    SELECT full_name, MIN(nip) AS nip
    FROM users
    GROUP BY full_name
    HAVING COUNT(*) = 1
) u ON u.full_name = b.borrower_name
SET b.borrower_nip = u.nip
WHERE b.borrower_nip IS NULL;

ALTER TABLE booking_status_history
    ADD COLUMN actor_nip VARCHAR(30) NULL AFTER actor_name,
    ADD KEY idx_booking_history_actor_nip (actor_nip, changed_at);

UPDATE booking_status_history h
JOIN bookings b ON b.id = h.booking_id
SET h.actor_nip = b.borrower_nip
WHERE h.actor_nip IS NULL
  AND h.actor_role = 'PEMINJAM'
  AND h.actor_name COLLATE utf8mb4_unicode_ci = b.borrower_name
  AND b.borrower_nip IS NOT NULL;

ALTER TABLE notifications
    ADD COLUMN recipient_nip VARCHAR(30) NULL AFTER target_role,
    ADD KEY idx_notifications_recipient (recipient_nip, target_role, id);

-- Notifications created before this migration have no reliable user owner.
-- They are retained in storage and omitted from personal notification feeds.
