package com.rs.simrt.service;

import com.rs.simrt.config.DatabaseHelper;
import com.rs.simrt.model.BookingItem;
import com.rs.simrt.model.BookingHistoryItem;
import com.rs.simrt.model.BookingLogItem;
import com.rs.simrt.model.BuildingItem;
import com.rs.simrt.model.NotificationItem;
import com.rs.simrt.model.RoomItem;
import com.rs.simrt.model.UserItem;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.logging.Level;
import java.util.logging.Logger;
import java.util.stream.Collectors;

public class SimrtRoomStore {
    private static final SimrtRoomStore INSTANCE = new SimrtRoomStore();
    private static final AtomicInteger NOTIF_SEQ = new AtomicInteger(1);
    private static final ZoneId APP_ZONE = ZoneId.of("Asia/Jakarta");
    private static final Logger LOGGER = Logger.getLogger(SimrtRoomStore.class.getName());

    private SimrtRoomStore() {
    }

    public static SimrtRoomStore getInstance() {
        return INSTANCE;
    }

    // ==================== AUTENTIKASI LOGIN ====================

    public UserItem authenticate(String nip, String password) {
        String sql = "SELECT nip, full_name, unit, role, active FROM users WHERE nip = ? AND password = ? AND active = 1 LIMIT 1";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, nip);
            ps.setString(2, password);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    return new UserItem(
                        rs.getString("nip"),
                        rs.getString("full_name"),
                        rs.getString("unit"),
                        rs.getString("role"),
                        rs.getBoolean("active")
                    );
                }
            }
        } catch (SQLException e) {
            e.printStackTrace();
        }
        return null;
    }

    // ==================== SINKRONISASI STATUS JADWAL ====================

    public synchronized void syncExpiredBookings() {
        LocalDate today = LocalDate.now(APP_ZONE);
        LocalTime now = LocalTime.now(APP_ZONE);
        for (BookingItem booking : fetchBookingsFromDb()) {
            LocalDate bookingDate = LocalDate.parse(booking.getDate());
            LocalTime start = LocalTime.parse(normalizeTime(booking.getStartTime()));
            LocalTime end = LocalTime.parse(normalizeTime(booking.getEndTime()));
            String nextStatus = null;
            String reason = null;
            if (("DISETUJUI".equals(booking.getStatus()) || "BERLANGSUNG".equals(booking.getStatus()))
                    && (bookingDate.isBefore(today) || (bookingDate.equals(today) && !end.isAfter(now)))) {
                nextStatus = "SELESAI";
                reason = "Jadwal peminjaman telah berakhir.";
            } else if ("MENUNGGU".equals(booking.getStatus())) {
                if (bookingDate.isBefore(today) || (bookingDate.equals(today) && !end.isAfter(now))) {
                    nextStatus = "DITOLAK";
                    reason = "Jadwal terlewat sebelum dapat dikonfirmasi otomatis.";
                } else {
                    autoConfirmLegacyBooking(booking, bookingDate.equals(today) && !start.isAfter(now));
                }
            } else if ("DISETUJUI".equals(booking.getStatus()) && bookingDate.equals(today)
                    && !start.isAfter(now) && end.isAfter(now)) {
                nextStatus = "BERLANGSUNG";
                reason = "Peminjaman dimulai sesuai jadwal.";
            }
            if (nextStatus != null) {
                updateBookingStatusDb(booking.getId(), nextStatus, "SISTEM", "SISTEM", null, reason, null);
            }
        }
    }

    // ==================== EVALUASI STATUS RUANGAN ====================

    public List<RoomItem> getRoomsWithEvaluatedStatus(String filterDate, String filterStart, String filterEnd,
                                                     String filterRoomId) {
        syncExpiredBookings();
        List<RoomItem> allRooms = getAllRooms();
        List<BookingItem> allBookings = fetchBookingsFromDb();
        List<RoomItem> result = new ArrayList<>();

        for (RoomItem room : allRooms) {
            if (filterRoomId != null && !"ALL".equals(filterRoomId) && !room.getId().equals(filterRoomId)) {
                continue;
            }

            if (room.isMaintenanceMode()) {
                room.setStatusCode("RUSAK");
                room.setStatusLabel("Ditutup sementara");
                room.setStatusDetail(room.getMaintenanceReason());
                result.add(room);
                continue;
            }

            BookingItem approvedConflict = null;
            int pendingCount = 0;

            for (BookingItem b : allBookings) {
                if (!b.getRoomId().equals(room.getId())) continue;
                if (!b.getDate().equals(filterDate)) continue;
                if (!isTimeOverlap(filterStart, filterEnd, b.getStartTime(), b.getEndTime())) continue;

                if ("BERLANGSUNG".equals(b.getStatus()) || "DISETUJUI".equals(b.getStatus())) {
                    approvedConflict = b;
                    break;
                } else if ("MENUNGGU".equals(b.getStatus())) {
                    pendingCount++;
                }
            }

            if (approvedConflict != null) {
                if ("BERLANGSUNG".equals(approvedConflict.getStatus())) {
                    room.setStatusCode("TERISI");
                    room.setStatusLabel("Sedang Dipakai");
                    room.setStatusDetail("Digunakan s/d " + approvedConflict.getEndTime() + " (" + approvedConflict.getTitle() + ")");
                } else {
                    room.setStatusCode("SUDAH_DIPINJAM");
                    room.setStatusLabel("Terjadwal (Terkunci)");
                    room.setStatusDetail("Sudah dipesan pukul " + approvedConflict.getStartTime() + "–" + approvedConflict.getEndTime() + " (" + approvedConflict.getBorrowerName() + ")");
                }
            } else if (pendingCount > 0) {
                room.setStatusCode("ANTREAN");
                room.setStatusLabel("Jadwal Lama (" + pendingCount + ")");
                room.setStatusDetail("Jadwal lama sedang diselaraskan pada " + filterStart + "–" + filterEnd + " WIB; sesi ini belum bisa dipinjam.");
            } else {
                room.setStatusCode("TERSEDIA");
                room.setStatusLabel("Tersedia (0 Peminjam)");
                room.setStatusDetail("Belum ada peminjam pada " + filterStart + "–" + filterEnd + " WIB");
            }
            result.add(room);
        }
        return result;
    }

    public List<RoomItem> getRoomsWithCurrentStatus(String currentDate, String currentTime) {
        syncExpiredBookings();
        return getRoomsWithCurrentStatus(currentDate, currentTime, fetchBookingsFromDb());
    }

    public List<RoomItem> getRoomsWithCurrentStatus(String currentDate, String currentTime, List<BookingItem> bookings) {
        LocalTime now = LocalTime.parse(normalizeTime(currentTime));
        List<RoomItem> rooms = getAllRooms();

        for (RoomItem room : rooms) {
            if (room.isMaintenanceMode()) {
                room.setStatusCode("RUSAK");
                room.setStatusLabel("Ditutup sementara");
                room.setStatusDetail(room.getMaintenanceReason());
                continue;
            }
            BookingItem activeBooking = null;
            int pendingCount = 0;

            for (BookingItem booking : bookings) {
                if (!room.getId().equals(booking.getRoomId())
                        || !currentDate.equals(booking.getDate())) {
                    continue;
                }

                LocalTime start = LocalTime.parse(normalizeTime(booking.getStartTime()));
                LocalTime end = LocalTime.parse(normalizeTime(booking.getEndTime()));
                if (now.isBefore(start) || !now.isBefore(end)) {
                    continue;
                }

                if ("BERLANGSUNG".equals(booking.getStatus()) || "DISETUJUI".equals(booking.getStatus())) {
                    activeBooking = booking;
                    break;
                }
                if ("MENUNGGU".equals(booking.getStatus())) {
                    pendingCount++;
                }
            }

            if (activeBooking != null) {
                String unitLabel = (activeBooking.getBorrowerName() != null
                        && !activeBooking.getBorrowerName().trim().isEmpty())
                    ? activeBooking.getBorrowerName().trim()
                    : "-";
                String titleLabel = (activeBooking.getTitle() != null
                        && !activeBooking.getTitle().trim().isEmpty())
                    ? activeBooking.getTitle().trim()
                    : "";
                String timeRange = activeBooking.getStartTime() + "–" + activeBooking.getEndTime();
                String detail = "Unit: " + unitLabel
                    + (titleLabel.isEmpty() ? "" : " · " + titleLabel)
                    + " (" + timeRange + ")";
                if ("BERLANGSUNG".equals(activeBooking.getStatus())) {
                    room.setStatusCode("TERISI");
                    room.setStatusLabel("Sedang Dipakai");
                    room.setStatusDetail(detail);
                } else {
                    room.setStatusCode("SUDAH_DIPINJAM");
                    room.setStatusLabel("Terjadwal (Terkunci)");
                    room.setStatusDetail(detail);
                }
            } else if (pendingCount > 0) {
                room.setStatusCode("ANTREAN");
                room.setStatusLabel("Jadwal Lama (" + pendingCount + ")");
                room.setStatusDetail("Jadwal lama sedang diselaraskan; perbarui daftar beberapa saat lagi.");
            } else {
                room.setStatusCode("TERSEDIA");
                room.setStatusLabel("Tersedia");
                room.setStatusDetail("Tidak ada peminjaman aktif pada saat ini.");
            }
        }
        return rooms;
    }

    public boolean isTimeOverlap(String startA, String endA, String startB, String endB) {
        try {
            LocalTime sA = LocalTime.parse(normalizeTime(startA));
            LocalTime eA = LocalTime.parse(normalizeTime(endA));
            LocalTime sB = LocalTime.parse(normalizeTime(startB));
            LocalTime eB = LocalTime.parse(normalizeTime(endB));
            return sA.isBefore(eB) && eA.isAfter(sB);
        } catch (DateTimeParseException e) {
            return false;
        }
    }

    /**
     * Mengecek bentrok pada jadwal terkonfirmasi dan data MENUNGGU lama yang belum selesai diselaraskan.
     */
    public boolean hasApprovedRoomConflict(String roomId, String date, String start, String end, String ignoreBookingId) {
        syncExpiredBookings();
        for (BookingItem b : fetchBookingsFromDb()) {
            if (ignoreBookingId != null && ignoreBookingId.equals(b.getId())) continue;
            if (!b.getRoomId().equals(roomId)) continue;
            if (!b.getDate().equals(date)) continue;
            if ("BERLANGSUNG".equals(b.getStatus()) || "DISETUJUI".equals(b.getStatus())
                    || "MENUNGGU".equals(b.getStatus())) {
                if (isTimeOverlap(start, end, b.getStartTime(), b.getEndTime())) {
                    return true;
                }
            }
        }
        return false;
    }

    private boolean hasActiveRoomConflict(Connection conn, String roomId, String date, String start,
                                           String end, String ignoreBookingId) throws SQLException {
        String sql = "SELECT start_time, end_time FROM bookings WHERE room_id = ? AND booking_date = ? "
            + "AND status IN ('DISETUJUI', 'BERLANGSUNG') AND id <> ?";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, roomId);
            ps.setString(2, date);
            ps.setString(3, ignoreBookingId == null ? "" : ignoreBookingId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    if (isTimeOverlap(start, end, rs.getString("start_time"), rs.getString("end_time"))) {
                        return true;
                    }
                }
            }
        }
        return false;
    }

    private boolean hasScheduledRoomConflict(Connection conn, String roomId, String date, String start,
                                              String end, String ignoreBookingId) throws SQLException {
        String sql = "SELECT id, start_time, end_time FROM bookings WHERE room_id = ? AND booking_date = ? "
            + "AND status IN ('DISETUJUI', 'BERLANGSUNG', 'MENUNGGU')";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, roomId);
            ps.setString(2, date);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    if (ignoreBookingId != null && ignoreBookingId.equals(rs.getString("id"))) continue;
                    if (isTimeOverlap(start, end, rs.getString("start_time"), rs.getString("end_time"))) {
                        return true;
                    }
                }
            }
        }
        return false;
    }

    private boolean lockAvailableRoom(Connection conn, String roomId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT maintenance_mode FROM rooms WHERE id = ? FOR UPDATE")) {
            ps.setString(1, roomId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() && !rs.getBoolean("maintenance_mode");
            }
        }
    }

    public boolean hasRoomConflict(String roomId, String date, String start, String end, String ignoreBookingId) {
        return hasApprovedRoomConflict(roomId, date, start, end, ignoreBookingId);
    }

    private String normalizeTime(String time) {
        if (time == null) return "00:00";
        String t = time.trim();
        return t.length() == 4 ? "0" + t : t;
    }

    // ==================== CRUD PEMINJAMAN (BOOKINGS) ====================

    public synchronized boolean addBooking(BookingItem item, String actorNip, String actorName, String actorRole) {
        syncExpiredBookings();
        String sql = "INSERT INTO bookings (id, room_id, room_name, borrower_name, borrower_nip, title, booking_date, start_time, end_time, urgency, status, note) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            conn.setAutoCommit(false);
            if (!lockAvailableRoom(conn, item.getRoomId())
                    || hasScheduledRoomConflict(conn, item.getRoomId(), item.getDate(), item.getStartTime(),
                        item.getEndTime(), null)) {
                conn.rollback();
                return false;
            }
            ps.setString(1, item.getId());
            ps.setString(2, item.getRoomId());
            ps.setString(3, item.getRoomName());
            ps.setString(4, item.getBorrowerName());
            ps.setString(5, actorNip);
            ps.setString(6, item.getTitle());
            ps.setString(7, item.getDate());
            ps.setString(8, normalizeTime(item.getStartTime()));
            ps.setString(9, normalizeTime(item.getEndTime()));
            ps.setString(10, item.getUrgency());
            ps.setString(11, "DISETUJUI");
            ps.setString(12, item.getNote());
            if (ps.executeUpdate() == 0) return false;
            recordBookingHistory(conn, item.getId(), "STATUS", null, "DISETUJUI",
                "Peminjaman otomatis dikonfirmasi saat jadwal dibuat.", actorName, actorNip, actorRole);
            insertNotification(conn, actorNip, "PEMINJAM", "Peminjaman Terjadwal",
                "Peminjaman ruangan berhasil dijadwalkan.", "INFO");
            insertNotification(conn, null, "ADMIN", "Peminjaman Baru",
                "Peminjaman " + item.getId() + " oleh " + item.getBorrowerName() + " untuk "
                    + item.getRoomName() + " pada " + item.getDate() + " pukul " + item.getStartTime() + ".",
                "INFO");
            conn.commit();
        } catch (SQLException e) {
            e.printStackTrace();
            return false;
        }
        syncExpiredBookings();
        return true;
    }

    public synchronized boolean cancelBookingForUser(String bookingId, String borrowerNip,
                                                     String actorName, String actorRole, String reason) {
        if (borrowerNip == null || borrowerNip.trim().isEmpty()) return false;
        return updateBookingStatusDb(bookingId, "DIBATALKAN", actorName, actorRole,
            borrowerNip, reason, borrowerNip);
    }

    private boolean updateBookingStatusDb(String bookingId, String status, String actorName,
                                          String actorRole, String actorNip, String reason,
                                          String requiredBorrowerNip) {
        try (Connection conn = DatabaseHelper.getConnection()) {
            conn.setAutoCommit(false);
            String oldStatus = null;
            String borrowerNip = null;
            try (PreparedStatement read = conn.prepareStatement(
                    "SELECT status, borrower_nip FROM bookings WHERE id = ? FOR UPDATE")) {
                read.setString(1, bookingId);
                try (ResultSet rs = read.executeQuery()) {
                    if (!rs.next()) return false;
                    oldStatus = rs.getString("status");
                    borrowerNip = rs.getString("borrower_nip");
                }
            }
            if (requiredBorrowerNip != null && !requiredBorrowerNip.equals(borrowerNip)) {
                conn.rollback();
                return false;
            }
            if ("DIBATALKAN".equals(status) && !("DISETUJUI".equals(oldStatus)
                    || "BERLANGSUNG".equals(oldStatus))) {
                conn.rollback();
                return false;
            }
            if (status.equals(oldStatus)) return true;
            String sql = "UPDATE bookings SET status = ? WHERE id = ?";
            try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, status);
            ps.setString(2, bookingId);
                if (ps.executeUpdate() == 0) return false;
            }
            recordBookingHistory(conn, bookingId, "STATUS", oldStatus, status, reason,
                actorName, actorNip, actorRole);
            insertBookingStatusNotification(conn, borrowerNip, bookingId, status, reason);
            if ("DIBATALKAN".equals(status)) {
                insertNotification(conn, null, "ADMIN", "Peminjaman Dibatalkan",
                    "Peminjaman " + bookingId + " dibatalkan oleh peminjam.", "WARNING");
            }
            conn.commit();
            return true;
        } catch (SQLException e) {
            e.printStackTrace();
            return false;
        }
    }

    private void autoConfirmLegacyBooking(BookingItem booking, boolean alreadyStarted) {
        try (Connection conn = DatabaseHelper.getConnection()) {
            conn.setAutoCommit(false);
            String nextStatus;
            String reason;
            if (!lockAvailableRoom(conn, booking.getRoomId())) {
                nextStatus = "DITOLAK";
                reason = "Jadwal lama tidak dapat dikonfirmasi karena ruangan sedang ditutup.";
            } else if (hasActiveRoomConflict(conn, booking.getRoomId(), booking.getDate(),
                    booking.getStartTime(), booking.getEndTime(), booking.getId())) {
                nextStatus = "DITOLAK";
                reason = "Jadwal lama ditolak otomatis karena berbenturan dengan jadwal yang lebih dahulu tercatat.";
            } else {
                nextStatus = alreadyStarted ? "BERLANGSUNG" : "DISETUJUI";
                reason = alreadyStarted
                    ? "Peminjaman lama dikonfirmasi otomatis dan langsung dimulai sesuai jadwal."
                    : "Peminjaman lama dikonfirmasi otomatis karena slot masih tersedia.";
            }
            try (PreparedStatement ps = conn.prepareStatement("UPDATE bookings SET status = ? WHERE id = ? AND status = 'MENUNGGU'")) {
                ps.setString(1, nextStatus);
                ps.setString(2, booking.getId());
                if (ps.executeUpdate() > 0) {
                    recordBookingHistory(conn, booking.getId(), "STATUS", "MENUNGGU", nextStatus,
                        reason, "SISTEM", null, "SISTEM");
                    insertBookingStatusNotification(conn, booking.getBorrowerNip(), booking.getId(), nextStatus, reason);
                }
            }
            conn.commit();
        } catch (SQLException e) {
            e.printStackTrace();
        }
    }

    private List<BookingItem> fetchBookingsFromDb() {
        List<BookingItem> list = new ArrayList<>();
        try (Connection conn = DatabaseHelper.getConnection()) {
            return fetchBookingsFromDb(conn);
        } catch (SQLException e) {
            e.printStackTrace();
        }
        return list;
    }

    private List<BookingItem> fetchBookingsFromDb(Connection conn) throws SQLException {
        List<BookingItem> list = new ArrayList<>();
        String sql = "SELECT id, room_id, room_name, borrower_name, borrower_nip, title, booking_date, start_time, end_time, urgency, status, note FROM bookings ORDER BY booking_date DESC, start_time ASC, id ASC";
        try (PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                list.add(new BookingItem(
                    rs.getString("id"),
                    rs.getString("room_id"),
                    rs.getString("room_name"),
                    rs.getString("borrower_nip"),
                    rs.getString("borrower_name"),
                    rs.getString("title"),
                    rs.getString("booking_date"),
                    rs.getString("start_time"),
                    rs.getString("end_time"),
                    rs.getString("urgency"),
                    rs.getString("status"),
                    rs.getString("note")
                ));
            }
        }
        return list;
    }

    public List<BookingItem> getBookingsForUsageReport() {
        syncExpiredBookings();
        try (Connection conn = DatabaseHelper.getConnection()) {
            return fetchBookingsFromDb(conn);
        } catch (SQLException e) {
            LOGGER.log(Level.SEVERE, "Unable to load bookings for usage reports", e);
            throw new IllegalStateException("Unable to load bookings for usage reports", e);
        }
    }

    public List<BookingItem> getAllBookings() {
        syncExpiredBookings();
        return fetchBookingsFromDb();
    }

    public List<BookingItem> getBookingsByRoom(String roomId) {
        syncExpiredBookings();
        return fetchBookingsFromDb().stream()
            .filter(b -> b.getRoomId().equals(roomId))
            .collect(Collectors.toList());
    }

    public List<BookingItem> getBookingsByBorrowerNip(String borrowerNip) {
        syncExpiredBookings();
        return fetchBookingsFromDb().stream()
            .filter(b -> borrowerNip != null && borrowerNip.equals(b.getBorrowerNip()))
            .collect(Collectors.toList());
    }

    private BookingItem findBooking(String bookingId) {
        return fetchBookingsFromDb().stream().filter(b -> bookingId.equals(b.getId())).findFirst().orElse(null);
    }

    private void recordBookingHistory(Connection conn, String bookingId, String eventType,
                                      String fromStatus, String toStatus, String description,
                                      String actorName, String actorNip, String actorRole) throws SQLException {
        String sql = "INSERT INTO booking_status_history "
            + "(booking_id, event_type, from_status, to_status, description, actor_name, actor_nip, actor_role, changed_at) "
            + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP)";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, bookingId);
            ps.setString(2, eventType);
            ps.setString(3, fromStatus);
            ps.setString(4, toStatus);
            ps.setString(5, description);
            ps.setString(6, actorName == null || actorName.trim().isEmpty() ? "SISTEM" : actorName);
            ps.setString(7, actorNip);
            ps.setString(8, actorRole == null || actorRole.trim().isEmpty() ? "SISTEM" : actorRole);
            ps.executeUpdate();
        }
    }

    public List<BookingHistoryItem> getBookingHistory(String bookingId) {
        return loadBookingHistory(bookingId, null);
    }

    public List<BookingHistoryItem> getBookingHistoryForBorrower(String bookingId, String borrowerNip) {
        if (borrowerNip == null || borrowerNip.trim().isEmpty()) return new ArrayList<>();
        return loadBookingHistory(bookingId, borrowerNip);
    }

    private List<BookingHistoryItem> loadBookingHistory(String bookingId, String borrowerNip) {
        List<BookingHistoryItem> history = new ArrayList<>();
        String sql = "SELECT h.event_type, h.from_status, h.to_status, h.description, h.actor_name, "
            + "h.actor_nip, h.actor_role, DATE_FORMAT(h.changed_at, '%d/%m/%Y %H:%i') AS changed_at "
            + "FROM ("
            + "SELECT id, booking_id, event_type, from_status, to_status, description, actor_name, "
            + "actor_nip, actor_role, changed_at FROM booking_status_history "
            + "UNION ALL "
            + "SELECT id, booking_id, event_type, from_status, to_status, description, actor_name, "
            + "actor_nip, actor_role, changed_at FROM booking_status_history_archive"
            + ") h WHERE h.booking_id = ? "
            + (borrowerNip == null ? "" : "AND EXISTS (SELECT 1 FROM bookings b WHERE b.id = h.booking_id AND b.borrower_nip = ?) ")
            + "ORDER BY h.changed_at DESC, h.id DESC";
        try (Connection conn = DatabaseHelper.getConnection(); PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, bookingId);
            if (borrowerNip != null) ps.setString(2, borrowerNip);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    history.add(new BookingHistoryItem(rs.getString("event_type"), rs.getString("from_status"),
                        rs.getString("to_status"), rs.getString("description"), rs.getString("actor_name"),
                        rs.getString("actor_nip"), rs.getString("actor_role"), rs.getString("changed_at")));
                }
            }
        } catch (SQLException e) {
            e.printStackTrace();
        }
        return history;
    }

    public int purgeExpiredBookingHistory() {
        return maintainBookingHistoryRetention();
    }

    public List<BookingLogItem> getAllBookingLogs() {
        List<BookingLogItem> logs = new ArrayList<>();
        String sql = "SELECT l.history_id, l.booking_id, l.event_type, l.from_status, l.to_status, "
            + "l.description, l.actor_name, l.actor_nip, l.actor_role, l.changed_at, l.archived, "
            + "b.room_id, b.room_name, r.building, r.floor, b.borrower_name, b.borrower_nip, "
            + "b.title, b.booking_date, b.start_time, b.end_time, b.urgency, b.status AS booking_status, b.note "
            + "FROM ("
            + "SELECT h.id AS history_id, h.booking_id, h.event_type, h.from_status, h.to_status, "
            + "h.description, h.actor_name, h.actor_nip, h.actor_role, h.changed_at, 0 AS archived "
            + "FROM booking_status_history h "
            + "UNION ALL "
            + "SELECT a.id AS history_id, a.booking_id, a.event_type, a.from_status, a.to_status, "
            + "a.description, a.actor_name, a.actor_nip, a.actor_role, a.changed_at, 1 AS archived "
            + "FROM booking_status_history_archive a"
            + ") l LEFT JOIN bookings b ON b.id = l.booking_id "
            + "LEFT JOIN rooms r ON r.id = b.room_id "
            + "ORDER BY l.changed_at DESC, l.history_id DESC";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                java.sql.Timestamp changedAt = rs.getTimestamp("changed_at");
                logs.add(new BookingLogItem(
                    rs.getLong("history_id"),
                    rs.getString("booking_id"),
                    rs.getString("event_type"),
                    rs.getString("from_status"),
                    rs.getString("to_status"),
                    rs.getString("description"),
                    rs.getString("actor_name"),
                    rs.getString("actor_nip"),
                    rs.getString("actor_role"),
                    changedAt == null ? "" : changedAt.toLocalDateTime()
                        .format(DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm")),
                    rs.getBoolean("archived"),
                    rs.getString("room_id"),
                    rs.getString("room_name"),
                    rs.getString("building"),
                    rs.getString("floor"),
                    rs.getString("borrower_name"),
                    rs.getString("borrower_nip"),
                    rs.getString("title"),
                    rs.getString("booking_date"),
                    rs.getString("start_time"),
                    rs.getString("end_time"),
                    rs.getString("urgency"),
                    rs.getString("booking_status"),
                    rs.getString("note")
                ));
            }
        } catch (SQLException e) {
            LOGGER.log(Level.SEVERE, "Unable to load booking history for admin monitoring", e);
            throw new IllegalStateException("Unable to load booking history", e);
        }
        return logs;
    }

    public int maintainBookingHistoryRetention() {
        String archiveSql = "INSERT IGNORE INTO booking_status_history_archive "
            + "(id, booking_id, event_type, from_status, to_status, description, actor_name, actor_nip, "
            + "actor_role, changed_at, archived_at) "
            + "SELECT h.id, h.booking_id, h.event_type, h.from_status, h.to_status, h.description, "
            + "h.actor_name, h.actor_nip, h.actor_role, h.changed_at, CURRENT_TIMESTAMP "
            + "FROM booking_status_history h "
            + "JOIN bookings b ON b.id = h.booking_id "
            + "WHERE b.status IN ('SELESAI','DITOLAK','DIBATALKAN') "
            + "AND h.changed_at < CURRENT_TIMESTAMP - INTERVAL 3 YEAR";
        String deleteActiveSql = "DELETE h FROM booking_status_history h "
            + "JOIN bookings b ON b.id = h.booking_id "
            + "WHERE b.status IN ('SELESAI','DITOLAK','DIBATALKAN') "
            + "AND h.changed_at < CURRENT_TIMESTAMP - INTERVAL 3 YEAR";
        String purgeArchiveSql = "DELETE FROM booking_status_history_archive "
            + "WHERE changed_at < CURRENT_TIMESTAMP - INTERVAL 5 YEAR";

        try (Connection conn = DatabaseHelper.getConnection()) {
            conn.setAutoCommit(false);
            try (PreparedStatement archive = conn.prepareStatement(archiveSql);
                 PreparedStatement deleteActive = conn.prepareStatement(deleteActiveSql);
                 PreparedStatement purgeArchive = conn.prepareStatement(purgeArchiveSql)) {
                int archived = archive.executeUpdate();
                deleteActive.executeUpdate();
                int purged = purgeArchive.executeUpdate();
                conn.commit();
                return archived + purged;
            } catch (SQLException e) {
                try {
                    conn.rollback();
                } catch (SQLException rollbackError) {
                    e.addSuppressed(rollbackError);
                }
                throw e;
            }
        } catch (SQLException e) {
            LOGGER.log(Level.SEVERE, "Unable to apply booking history retention", e);
            throw new IllegalStateException("Unable to apply booking history retention", e);
        }
    }

    // ==================== MASTER DATA RUANGAN ====================

    public List<RoomItem> getAllRooms() {
        List<RoomItem> list = new ArrayList<>();
        String sql = "SELECT id, name, building, floor, capacity, managers, maintenance_mode, maintenance_reason FROM rooms ORDER BY id ASC";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                RoomItem r = new RoomItem(
                    rs.getString("id"),
                    rs.getString("name"),
                    rs.getString("building"),
                    rs.getString("floor"),
                    rs.getInt("capacity")
                );
                r.setMaintenanceMode(rs.getBoolean("maintenance_mode"));
                r.setMaintenanceReason(rs.getString("maintenance_reason") == null ? "" : rs.getString("maintenance_reason"));
                String mgrRaw = rs.getString("managers");
                if (mgrRaw != null && !mgrRaw.trim().isEmpty()) {
                    for (String m : mgrRaw.split(",")) {
                        if (r.getManagers().size() < 2 && !m.trim().isEmpty()) {
                            r.getManagers().add(m.trim());
                        }
                    }
                }
                list.add(r);
            }
        } catch (SQLException e) {
            e.printStackTrace();
        }
        return list;
    }

    public synchronized void addRoom(String name, String building, String floor, int capacity, List<String> managerList) {
        int nextNum = getAllRooms().stream()
            .map(r -> r.getId().replaceAll("\\D+", ""))
            .filter(s -> !s.isEmpty())
            .mapToInt(Integer::parseInt)
            .max()
            .orElse(0) + 1;
        String id = "R-" + String.format("%02d", nextNum);
        String mgrStr = formatManagerList(managerList);
        String sql = "INSERT INTO rooms (id, name, building, floor, capacity, managers, maintenance_mode, maintenance_reason) VALUES (?, ?, ?, ?, ?, ?, 0, '')";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, id);
            ps.setString(2, name);
            ps.setString(3, building);
            ps.setString(4, floor);
            ps.setInt(5, capacity);
            ps.setString(6, mgrStr);
            ps.executeUpdate();
        } catch (SQLException e) {
            e.printStackTrace();
        }
    }

    public synchronized void updateRoom(String roomId, String name, String building, String floor, int capacity, List<String> managerList) {
        String mgrStr = formatManagerList(managerList);
        String sql = "UPDATE rooms SET name = ?, building = ?, floor = ?, capacity = ?, managers = ? WHERE id = ?";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, name);
            ps.setString(2, building);
            ps.setString(3, floor);
            ps.setInt(4, capacity);
            ps.setString(5, mgrStr);
            ps.setString(6, roomId);
            ps.executeUpdate();
        } catch (SQLException e) {
            e.printStackTrace();
        }
    }

    public synchronized void deleteRoom(String roomId) {
        String sql = "DELETE FROM rooms WHERE id = ?";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, roomId);
            ps.executeUpdate();
        } catch (SQLException e) {
            e.printStackTrace();
        }
    }

    public boolean isRoomUnderMaintenance(String roomId) {
        String sql = "SELECT maintenance_mode FROM rooms WHERE id = ?";
        try (Connection conn = DatabaseHelper.getConnection(); PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, roomId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() && rs.getBoolean("maintenance_mode");
            }
        } catch (SQLException e) {
            e.printStackTrace();
            return true;
        }
    }

    public synchronized boolean setRoomMaintenance(String roomId, String reason) {
        return updateRoomMaintenance(roomId, true, reason);
    }

    public synchronized boolean clearRoomMaintenance(String roomId) {
        return updateRoomMaintenance(roomId, false, "");
    }

    private boolean updateRoomMaintenance(String roomId, boolean maintenance, String reason) {
        String sql = "UPDATE rooms SET maintenance_mode = ?, maintenance_reason = ? WHERE id = ?";
        try (Connection conn = DatabaseHelper.getConnection()) {
            conn.setAutoCommit(false);
            try (PreparedStatement ps = conn.prepareStatement(sql)) {
                ps.setBoolean(1, maintenance);
                ps.setString(2, maintenance ? reason : "");
                ps.setString(3, roomId);
                if (ps.executeUpdate() == 0) {
                    conn.rollback();
                    return false;
                }
            }

            String roomName;
            try (PreparedStatement ps = conn.prepareStatement("SELECT name FROM rooms WHERE id = ?")) {
                ps.setString(1, roomId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) {
                        conn.rollback();
                        return false;
                    }
                    roomName = rs.getString("name");
                }
            }

            String title = maintenance ? "Ruangan Masuk Maintenance" : "Ruangan Dibuka Kembali";
            String detail = maintenance
                ? "Ruangan " + roomName + " ditutup sementara. Jadwal yang sudah terdaftar tetap berlaku."
                : "Ruangan " + roomName + " sudah dibuka kembali.";
            String category = maintenance ? "WARNING" : "INFO";
            insertNotification(conn, null, "ADMIN", title, detail, category);

            String borrowersSql = "SELECT DISTINCT borrower_nip FROM bookings "
                + "WHERE room_id = ? AND (booking_date > ? "
                + "OR (booking_date = ? AND start_time > ?)) "
                + "AND status IN ('DISETUJUI','BERLANGSUNG') AND borrower_nip IS NOT NULL";
            try (PreparedStatement ps = conn.prepareStatement(borrowersSql)) {
                String today = LocalDate.now(APP_ZONE).toString();
                ps.setString(1, roomId);
                ps.setString(2, today);
                ps.setString(3, today);
                ps.setString(4, LocalTime.now(APP_ZONE).format(DateTimeFormatter.ofPattern("HH:mm:ss")));
                try (ResultSet rs = ps.executeQuery()) {
                    while (rs.next()) {
                        insertNotification(conn, rs.getString("borrower_nip"), "PEMINJAM",
                            title, detail, category);
                    }
                }
            }
            conn.commit();
            return true;
        } catch (SQLException e) {
            LOGGER.log(Level.SEVERE, "Unable to update room maintenance and notify affected users", e);
            throw new IllegalStateException("Unable to update room maintenance", e);
        }
    }

    private String formatManagerList(List<String> managerList) {
        if (managerList == null) return "";
        return managerList.stream()
            .map(String::trim)
            .filter(s -> !s.isEmpty())
            .limit(2)
            .collect(Collectors.joining(", "));
    }

    // ==================== MASTER GEDUNG & PENGGUNA ====================

    public List<BuildingItem> getAllBuildings() {
        Map<String, TreeSet<String>> floorsByBuilding = new TreeMap<>();
        for (RoomItem room : getAllRooms()) {
            if (room.getBuilding() == null || room.getBuilding().trim().isEmpty()) continue;
            TreeSet<String> floors = floorsByBuilding.computeIfAbsent(room.getBuilding().trim(), name -> new TreeSet<>());
            if (room.getFloor() != null && !room.getFloor().trim().isEmpty()) {
                floors.add(room.getFloor().trim());
            }
        }

        List<BuildingItem> list = new ArrayList<>();
        floorsByBuilding.forEach((name, floors) -> {
            list.add(new BuildingItem("LOC-" + String.format("%02d", list.size() + 1),
                name, floors.size(), true));
        });
        return list;
    }

    public List<UserItem> getAllUsers() {
        List<UserItem> list = new ArrayList<>();
        String sql = "SELECT nip, full_name, unit, role, active FROM users ORDER BY full_name ASC";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                list.add(new UserItem(
                    rs.getString("nip"),
                    rs.getString("full_name"),
                    rs.getString("unit"),
                    rs.getString("role"),
                    rs.getBoolean("active")
                ));
            }
        } catch (SQLException e) {
            e.printStackTrace();
        }
        return list;
    }

    public synchronized boolean updateUserRole(String nip, String role) {
        if (!("ADMIN".equals(role) || "PEMINJAM".equals(role))) return false;
        String sql = "UPDATE users SET role = ? WHERE nip = ?";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, role);
            ps.setString(2, nip);
            return ps.executeUpdate() > 0;
        } catch (SQLException e) {
            e.printStackTrace();
            return false;
        }
    }

    // ==================== NOTIFIKASI LINTAS PERAN ====================

    public synchronized void addNotification(String recipientNip, String targetRole, String title,
                                             String message, String category) {
        try (Connection conn = DatabaseHelper.getConnection()) {
            insertNotification(conn, "ADMIN".equals(targetRole) ? null : recipientNip,
                targetRole, title, message, category);
        } catch (SQLException e) {
            LOGGER.log(Level.SEVERE, "Unable to create notification", e);
            throw new IllegalStateException("Unable to create notification", e);
        }
    }

    private void insertBookingStatusNotification(Connection conn, String recipientNip, String bookingId,
                                                 String status, String reason) throws SQLException {
        String title;
        String message;
        String category = "INFO";
        switch (status) {
            case "DISETUJUI":
                title = "Peminjaman Terjadwal";
                message = "Peminjaman " + bookingId + " berhasil dikonfirmasi otomatis.";
                break;
            case "BERLANGSUNG":
                title = "Peminjaman Dimulai";
                message = "Peminjaman " + bookingId + " mulai berlangsung sesuai jadwal.";
                break;
            case "SELESAI":
                title = "Peminjaman Selesai";
                message = "Peminjaman " + bookingId + " telah selesai.";
                break;
            case "DIBATALKAN":
                title = "Peminjaman Dibatalkan";
                message = "Peminjaman " + bookingId + " telah dibatalkan.";
                break;
            case "DITOLAK":
                title = "Peminjaman Ditolak";
                message = "Peminjaman " + bookingId + " ditolak."
                    + (reason == null || reason.trim().isEmpty() ? "" : " Alasan: " + reason.trim());
                category = "WARNING";
                break;
            case "MENUNGGU":
                title = "Peminjaman Diajukan";
                message = "Peminjaman " + bookingId + " menunggu keputusan.";
                category = "WARNING";
                break;
            default:
                title = "Status Peminjaman Berubah";
                message = "Status peminjaman " + bookingId + " berubah menjadi " + status + ".";
                break;
        }
        if (recipientNip != null && !recipientNip.trim().isEmpty()) {
            insertNotification(conn, recipientNip, "PEMINJAM", title, message, category);
        }
    }

    private void insertNotification(Connection conn, String recipientNip, String targetRole, String title,
                                    String message, String category) throws SQLException {
        insertNotification(conn, recipientNip, targetRole, title, message, category, null);
    }

    private int insertNotification(Connection conn, String recipientNip, String targetRole, String title,
                                   String message, String category, String dedupeKey) throws SQLException {
        String id = "NT-" + System.currentTimeMillis() + "-" + NOTIF_SEQ.getAndIncrement();
        String nowTime = "Hari ini, " + LocalTime.now(APP_ZONE).format(DateTimeFormatter.ofPattern("HH:mm"));
        String insertType = dedupeKey == null ? "INSERT" : "INSERT IGNORE";
        String sql = insertType + " INTO notifications "
            + "(id, target_role, recipient_nip, dedupe_key, title, message, category, is_read, time_label) "
            + "VALUES (?, ?, ?, ?, ?, ?, ?, 0, ?)";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, id);
            ps.setString(2, targetRole);
            ps.setString(3, recipientNip);
            ps.setString(4, dedupeKey);
            ps.setString(5, title);
            ps.setString(6, message);
            ps.setString(7, category);
            ps.setString(8, nowTime);
            return ps.executeUpdate();
        }
    }

    public List<NotificationItem> getNotificationsForUser(String recipientNip) {
        return getNotificationsForUser(recipientNip, "PEMINJAM");
    }

    public List<NotificationItem> getNotificationsForUser(String recipientNip, String role) {
        List<NotificationItem> result = new ArrayList<>();
        String sql = "SELECT id, target_role, title, message, category, is_read, time_label FROM notifications "
            + ("ADMIN".equals(role)
                ? "WHERE target_role = 'ADMIN' AND recipient_nip IS NULL "
                : "WHERE recipient_nip = ? ")
            + "ORDER BY id DESC";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            if (!"ADMIN".equals(role)) ps.setString(1, recipientNip);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    result.add(new NotificationItem(
                        rs.getString("id"),
                        rs.getString("target_role"),
                        rs.getString("title"),
                        rs.getString("message"),
                        rs.getString("time_label"),
                        rs.getString("category"),
                        rs.getBoolean("is_read")
                    ));
                }
            }
        } catch (SQLException e) {
            LOGGER.log(Level.SEVERE, "Unable to load notifications", e);
            throw new IllegalStateException("Unable to load notifications", e);
        }
        return result;
    }

    public synchronized void markAllNotificationsRead(String recipientNip) {
        markAllNotificationsRead(recipientNip, "PEMINJAM");
    }

    public synchronized void markAllNotificationsRead(String recipientNip, String role) {
        String sql = "UPDATE notifications SET is_read = 1 WHERE "
            + ("ADMIN".equals(role)
                ? "target_role = 'ADMIN' AND recipient_nip IS NULL"
                : "recipient_nip = ?");
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            if (!"ADMIN".equals(role)) ps.setString(1, recipientNip);
            ps.executeUpdate();
        } catch (SQLException e) {
            LOGGER.log(Level.SEVERE, "Unable to mark notifications as read", e);
            throw new IllegalStateException("Unable to mark notifications as read", e);
        }
    }

    public synchronized int createUpcomingBookingReminders(int leadMinutes) {
        if (leadMinutes <= 0) throw new IllegalArgumentException("Reminder lead time must be positive.");
        LocalDateTime now = LocalDateTime.now(APP_ZONE);
        int created = 0;
        String title = "Jadwal Akan Dimulai";
        try (Connection conn = DatabaseHelper.getConnection()) {
            for (BookingItem booking : fetchBookingsFromDb(conn)) {
                if (!"DISETUJUI".equals(booking.getStatus())) continue;
                LocalDateTime startsAt = LocalDate.parse(booking.getDate())
                    .atTime(LocalTime.parse(normalizeTime(booking.getStartTime())));
                if (!startsAt.isAfter(now) || now.isBefore(startsAt.minusMinutes(leadMinutes))) continue;

                String dedupeKey = "booking-reminder-" + leadMinutes + "-" + booking.getId();
                String message = "Peminjaman " + booking.getId() + " oleh " + booking.getBorrowerName()
                    + " di " + booking.getRoomName() + " dimulai pukul " + booking.getStartTime() + ".";
                created += insertNotification(conn, null, "ADMIN", title, message, "WARNING", dedupeKey);
            }
        } catch (SQLException e) {
            LOGGER.log(Level.SEVERE, "Unable to create shared admin booking reminders", e);
            throw new IllegalStateException("Unable to create booking reminders", e);
        }
        return created;
    }

    private void ensureUnitsTable(Connection conn) throws SQLException {
        try (java.sql.Statement st = conn.createStatement()) {
            st.execute("CREATE TABLE IF NOT EXISTS units (id INT AUTO_INCREMENT PRIMARY KEY, name VARCHAR(120) NOT NULL UNIQUE, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)");
        }
    }

    public List<String> getAllUnits() {
        List<String> units = new ArrayList<>();
        try (Connection conn = DatabaseHelper.getConnection()) {
            ensureUnitsTable(conn);
            try (PreparedStatement ps = conn.prepareStatement("SELECT name FROM units ORDER BY name ASC");
                 ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    units.add(rs.getString("name"));
                }
            }
        } catch (SQLException e) {
            LOGGER.log(Level.WARNING, "Unable to load units", e);
        }
        return units;
    }

    public void logAdminActivity(String eventType, String toStatus, String description) {
        String sql = "INSERT INTO booking_status_history (booking_id, event_type, from_status, to_status, description, actor_name, actor_nip, actor_role, changed_at) "
            + "VALUES (NULL, ?, NULL, ?, ?, 'Administrator', NULL, 'ADMIN', CURRENT_TIMESTAMP)";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, eventType);
            ps.setString(2, toStatus);
            ps.setString(3, description);
            ps.executeUpdate();
        } catch (SQLException e) {
            LOGGER.log(Level.WARNING, "Unable to log admin activity", e);
        }
    }

    public synchronized void addUnit(String name) {
        if (name == null || name.trim().isEmpty()) throw new IllegalArgumentException("Nama unit wajib diisi.");
        try (Connection conn = DatabaseHelper.getConnection()) {
            ensureUnitsTable(conn);
            try (PreparedStatement ps = conn.prepareStatement("INSERT INTO units (name) VALUES (?)")) {
                ps.setString(1, name.trim());
                ps.executeUpdate();
            }
            logAdminActivity("UNIT", "Ditambahkan", "Menambahkan unit: " + name.trim());
        } catch (SQLException e) {
            throw new IllegalStateException("Unit sudah ada atau gagal disimpan.", e);
        }
    }

    public synchronized void deleteUnit(String name) {
        if (name == null || name.trim().isEmpty()) return;
        try (Connection conn = DatabaseHelper.getConnection()) {
            ensureUnitsTable(conn);
            try (PreparedStatement ps = conn.prepareStatement("DELETE FROM units WHERE name = ?")) {
                ps.setString(1, name.trim());
                ps.executeUpdate();
            }
            logAdminActivity("UNIT", "Dihapus", "Menghapus unit: " + name.trim());
        } catch (SQLException e) {
            throw new IllegalStateException("Gagal menghapus unit.", e);
        }
    }
}
