USE db_simrt;

-- Destructive reset requested for booking data; take a database backup before running.
START TRANSACTION;

DELETE FROM booking_status_history;
DELETE FROM notifications
WHERE title LIKE 'Peminjaman%'
   OR title = 'Status Peminjaman Berubah'
   OR message LIKE 'Status peminjaman % berubah menjadi %';
DELETE FROM bookings;

COMMIT;
