package com.rs.simrt.service;

import com.rs.simrt.config.DatabaseHelper;
import com.rs.simrt.model.BookingItem;
import com.rs.simrt.model.BookingHistoryItem;
import com.rs.simrt.model.BuildingItem;
import com.rs.simrt.model.NotificationItem;
import com.rs.simrt.model.RoomItem;
import com.rs.simrt.model.UserItem;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.stream.Collectors;

public class SimrtRoomStore {
    private static final SimrtRoomStore INSTANCE = new SimrtRoomStore();
    private static final AtomicInteger NOTIF_SEQ = new AtomicInteger(1);
    private static final ZoneId APP_ZONE = ZoneId.of("Asia/Jakarta");

    private SimrtRoomStore() {
    }

    public static SimrtRoomStore getInstance() {
        return INSTANCE;
    }

    // ==================== AUTENTIKASI LOGIN ====================

    public UserItem authenticate(String nipOrName, String password) {
        String sql = "SELECT nip, full_name, unit, role, active FROM users WHERE (nip = ? OR full_name = ?) AND password = ? AND active = 1 LIMIT 1";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, nipOrName);
            ps.setString(2, nipOrName);
            ps.setString(3, password);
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
            } else if ("MENUNGGU".equals(booking.getStatus())
                    && (bookingDate.isBefore(today) || (bookingDate.equals(today) && !end.isAfter(now)))) {
                nextStatus = "DITOLAK";
                reason = "Jadwal terlewat sebelum pengajuan disetujui.";
            } else if ("DISETUJUI".equals(booking.getStatus()) && bookingDate.equals(today)
                    && !start.isAfter(now) && end.isAfter(now)) {
                nextStatus = "BERLANGSUNG";
                reason = "Peminjaman dimulai sesuai jadwal.";
            }
            if (nextStatus != null) {
                updateBookingStatusDb(booking.getId(), nextStatus, "SISTEM", "SISTEM", reason);
            }
        }
    }

    // ==================== EVALUASI STATUS RUANGAN ====================

    public List<RoomItem> getRoomsWithEvaluatedStatus(String filterDate, String filterStart, String filterEnd,
                                                     int minCapacity, String filterBuilding) {
        syncExpiredBookings();
        List<RoomItem> allRooms = getAllRooms();
        List<BookingItem> allBookings = fetchBookingsFromDb();
        List<RoomItem> result = new ArrayList<>();

        for (RoomItem room : allRooms) {
            if (room.getCapacity() < minCapacity) continue;
            if (filterBuilding != null && !"ALL".equals(filterBuilding) && !room.getBuilding().equals(filterBuilding)) {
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
                    room.setStatusLabel("Disetujui (Terkunci)");
                    room.setStatusDetail("Sudah disetujui pukul " + approvedConflict.getStartTime() + "–" + approvedConflict.getEndTime() + " (" + approvedConflict.getBorrowerName() + ")");
                }
            } else if (pendingCount > 0) {
                room.setStatusCode("ANTREAN");
                room.setStatusLabel("Sudah Dibooking (" + pendingCount + " Peminjam)");
                room.setStatusDetail("Sudah ada " + pendingCount + " peminjam menunggu persetujuan pada " + filterStart + "–" + filterEnd + " WIB (masih bisa diajukan)");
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
                if ("BERLANGSUNG".equals(activeBooking.getStatus())) {
                    room.setStatusCode("TERISI");
                    room.setStatusLabel("Sedang Dipakai");
                    room.setStatusDetail("Digunakan s/d " + activeBooking.getEndTime() + " (" + activeBooking.getTitle() + ")");
                } else {
                    room.setStatusCode("SUDAH_DIPINJAM");
                    room.setStatusLabel("Disetujui (Terkunci)");
                    room.setStatusDetail("Sudah disetujui pukul " + activeBooking.getStartTime() + "–" + activeBooking.getEndTime());
                }
            } else if (pendingCount > 0) {
                room.setStatusCode("ANTREAN");
                room.setStatusLabel("Menunggu (" + pendingCount + ")");
                room.setStatusDetail(pendingCount + " pengajuan menunggu persetujuan untuk waktu ini; ruangan masih dapat diajukan.");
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
     * Mengecek bentrok HANYA terhadap jadwal yang sudah DISETUJUI atau BERLANGSUNG.
     * Pengajuan berstatus MENUNGGU tidak memblokir ruangan agar peminjam lain tetap bisa mendaftar.
     */
    public boolean hasApprovedRoomConflict(String roomId, String date, String start, String end, String ignoreBookingId) {
        syncExpiredBookings();
        for (BookingItem b : fetchBookingsFromDb()) {
            if (ignoreBookingId != null && ignoreBookingId.equals(b.getId())) continue;
            if (!b.getRoomId().equals(roomId)) continue;
            if (!b.getDate().equals(date)) continue;
            if ("BERLANGSUNG".equals(b.getStatus()) || "DISETUJUI".equals(b.getStatus())) {
                if (isTimeOverlap(start, end, b.getStartTime(), b.getEndTime())) {
                    return true;
                }
            }
        }
        return false;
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

    public synchronized boolean addBooking(BookingItem item, String actorName, String actorRole) {
        if (isRoomUnderMaintenance(item.getRoomId())) return false;
        String sql = "INSERT INTO bookings (id, room_id, room_name, borrower_name, title, booking_date, start_time, end_time, urgency, status, note) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            conn.setAutoCommit(false);
            ps.setString(1, item.getId());
            ps.setString(2, item.getRoomId());
            ps.setString(3, item.getRoomName());
            ps.setString(4, item.getBorrowerName());
            ps.setString(5, item.getTitle());
            ps.setString(6, item.getDate());
            ps.setString(7, normalizeTime(item.getStartTime()));
            ps.setString(8, normalizeTime(item.getEndTime()));
            ps.setString(9, item.getUrgency());
            ps.setString(10, item.getStatus());
            ps.setString(11, item.getNote());
            if (ps.executeUpdate() == 0) return false;
            recordBookingHistory(conn, item.getId(), "STATUS", null, item.getStatus(),
                "Pengajuan dibuat.", actorName, actorRole);
            conn.commit();
        } catch (SQLException e) {
            e.printStackTrace();
            return false;
        }
        syncExpiredBookings();
        return true;
    }

    public synchronized void updateBookingSchedule(String bookingId, String newDate, String newStart, String newEnd,
                                                    String actorName, String actorRole) {
        BookingItem before = findBooking(bookingId);
        if (before == null || isRoomUnderMaintenance(before.getRoomId())) return;
        String sql = "UPDATE bookings SET booking_date = ?, start_time = ?, end_time = ?, status = 'MENUNGGU' WHERE id = ?";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            conn.setAutoCommit(false);
            ps.setString(1, newDate);
            ps.setString(2, normalizeTime(newStart));
            ps.setString(3, normalizeTime(newEnd));
            ps.setString(4, bookingId);
            if (ps.executeUpdate() > 0) {
                String description = "Jadwal diubah dari " + before.getDate() + " " + before.getStartTime() + "–" + before.getEndTime()
                    + " menjadi " + newDate + " " + newStart + "–" + newEnd + ". Diajukan ulang untuk persetujuan.";
                recordBookingHistory(conn, bookingId, "JADWAL", before.getStatus(), "MENUNGGU", description, actorName, actorRole);
                conn.commit();
            }
        } catch (SQLException e) {
            e.printStackTrace();
        }
        syncExpiredBookings();
    }

    public synchronized void updateBookingStatus(String bookingId, String status, String actorName,
                                                 String actorRole, String reason) {
        updateBookingStatusDb(bookingId, status, actorName, actorRole, reason);
    }

    /**
     * Menyetujui 1 pengajuan prioritas (DISETUJUI) dan otomatis menolak (DITOLAK)
     * pengajuan MENUNGGU lain yang bentrok di ruangan, tanggal, dan jam yang sama.
     */
    public synchronized int approveBookingWithCompetition(String bookingId, String actorName, String actorRole) {
        List<BookingItem> allBookings = fetchBookingsFromDb();
        BookingItem target = allBookings.stream()
            .filter(b -> b.getId().equals(bookingId))
            .findFirst().orElse(null);
        if (target == null) return 0;
        if (isRoomUnderMaintenance(target.getRoomId())) return -1;

        int rejectedCompetitors = 0;
        for (BookingItem b : allBookings) {
            if (b.getId().equals(target.getId())) continue;
            if (!"MENUNGGU".equals(b.getStatus())) continue;
            if (!b.getRoomId().equals(target.getRoomId())) continue;
            if (!b.getDate().equals(target.getDate())) continue;

            if (isTimeOverlap(target.getStartTime(), target.getEndTime(), b.getStartTime(), b.getEndTime())) {
                updateBookingStatusDb(b.getId(), "DITOLAK", "SISTEM", "SISTEM",
                    "Pengajuan ditolak otomatis karena jadwal bentrok dengan pengajuan yang disetujui.");
                rejectedCompetitors++;
            }
        }

        updateBookingStatusDb(target.getId(), "DISETUJUI", actorName, actorRole, "Pengajuan disetujui Admin.");
        syncExpiredBookings();
        return rejectedCompetitors;
    }

    public synchronized void rejectBooking(String bookingId, String status, String actorName,
                                           String actorRole, String reason) {
        updateBookingStatusDb(bookingId, status, actorName, actorRole, reason);
    }

    private boolean updateBookingStatusDb(String bookingId, String status, String actorName,
                                          String actorRole, String reason) {
        try (Connection conn = DatabaseHelper.getConnection()) {
            conn.setAutoCommit(false);
            String oldStatus = null;
            try (PreparedStatement read = conn.prepareStatement("SELECT status FROM bookings WHERE id = ?")) {
                read.setString(1, bookingId);
                try (ResultSet rs = read.executeQuery()) {
                    if (!rs.next()) return false;
                    oldStatus = rs.getString("status");
                }
            }
            if (status.equals(oldStatus)) return true;
            String sql = "UPDATE bookings SET status = ? WHERE id = ?";
            try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, status);
            ps.setString(2, bookingId);
                if (ps.executeUpdate() == 0) return false;
            }
            recordBookingHistory(conn, bookingId, "STATUS", oldStatus, status, reason, actorName, actorRole);
            conn.commit();
            return true;
        } catch (SQLException e) {
            e.printStackTrace();
            return false;
        }
    }

    private List<BookingItem> fetchBookingsFromDb() {
        List<BookingItem> list = new ArrayList<>();
        String sql = "SELECT id, room_id, room_name, borrower_name, title, booking_date, start_time, end_time, urgency, status, note FROM bookings ORDER BY booking_date DESC, start_time ASC";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                list.add(new BookingItem(
                    rs.getString("id"),
                    rs.getString("room_id"),
                    rs.getString("room_name"),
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
        } catch (SQLException e) {
            e.printStackTrace();
        }
        return list;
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

    private BookingItem findBooking(String bookingId) {
        return fetchBookingsFromDb().stream().filter(b -> bookingId.equals(b.getId())).findFirst().orElse(null);
    }

    private void recordBookingHistory(Connection conn, String bookingId, String eventType,
                                      String fromStatus, String toStatus, String description,
                                      String actorName, String actorRole) throws SQLException {
        String sql = "INSERT INTO booking_status_history "
            + "(booking_id, event_type, from_status, to_status, description, actor_name, actor_role, changed_at) "
            + "VALUES (?, ?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP)";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, bookingId);
            ps.setString(2, eventType);
            ps.setString(3, fromStatus);
            ps.setString(4, toStatus);
            ps.setString(5, description);
            ps.setString(6, actorName == null || actorName.trim().isEmpty() ? "SISTEM" : actorName);
            ps.setString(7, actorRole == null || actorRole.trim().isEmpty() ? "SISTEM" : actorRole);
            ps.executeUpdate();
        }
    }

    public List<BookingHistoryItem> getBookingHistory(String bookingId) {
        List<BookingHistoryItem> history = new ArrayList<>();
        String sql = "SELECT event_type, from_status, to_status, description, actor_name, actor_role, "
            + "DATE_FORMAT(changed_at, '%d/%m/%Y %H:%i') AS changed_at "
            + "FROM booking_status_history WHERE booking_id = ? ORDER BY booking_status_history.changed_at DESC, id DESC";
        try (Connection conn = DatabaseHelper.getConnection(); PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, bookingId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    history.add(new BookingHistoryItem(rs.getString("event_type"), rs.getString("from_status"),
                        rs.getString("to_status"), rs.getString("description"), rs.getString("actor_name"),
                        rs.getString("actor_role"), rs.getString("changed_at")));
                }
            }
        } catch (SQLException e) {
            e.printStackTrace();
        }
        return history;
    }

    public int purgeExpiredBookingHistory() {
        String sql = "DELETE h FROM booking_status_history h "
            + "JOIN bookings b ON b.id = h.booking_id "
            + "JOIN (SELECT booking_id, MAX(changed_at) AS terminal_at FROM booking_status_history "
            + "WHERE to_status IN ('SELESAI','DITOLAK','DIBATALKAN') GROUP BY booking_id) t ON t.booking_id = b.id "
            + "WHERE b.status IN ('SELESAI','DITOLAK','DIBATALKAN') "
            + "AND t.terminal_at < CURRENT_TIMESTAMP - INTERVAL 365 DAY";
        try (Connection conn = DatabaseHelper.getConnection(); PreparedStatement ps = conn.prepareStatement(sql)) {
            return ps.executeUpdate();
        } catch (SQLException e) {
            e.printStackTrace();
            return 0;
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
        String sql = "UPDATE rooms SET maintenance_mode = 1, maintenance_reason = ? WHERE id = ?";
        try (Connection conn = DatabaseHelper.getConnection(); PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, reason);
            ps.setString(2, roomId);
            return ps.executeUpdate() > 0;
        } catch (SQLException e) {
            e.printStackTrace();
            return false;
        }
    }

    public synchronized boolean clearRoomMaintenance(String roomId) {
        String sql = "UPDATE rooms SET maintenance_mode = 0, maintenance_reason = '' WHERE id = ?";
        try (Connection conn = DatabaseHelper.getConnection(); PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, roomId);
            return ps.executeUpdate() > 0;
        } catch (SQLException e) {
            e.printStackTrace();
            return false;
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
        List<BuildingItem> list = new ArrayList<>();
        String sql = "SELECT code, name, floors, active FROM buildings ORDER BY code ASC";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                list.add(new BuildingItem(
                    rs.getString("code"),
                    rs.getString("name"),
                    rs.getInt("floors"),
                    rs.getBoolean("active")
                ));
            }
        } catch (SQLException e) {
            e.printStackTrace();
        }
        return list;
    }

    public synchronized void addBuilding(String name, int floorCount) {
        int nextNum = getAllBuildings().stream()
            .map(b -> b.getCode().replaceAll("\\D+", ""))
            .filter(s -> !s.isEmpty())
            .mapToInt(Integer::parseInt)
            .max()
            .orElse(0) + 1;
        String code = "GD-" + String.format("%02d", nextNum);
        String sql = "INSERT INTO buildings (code, name, floors, active) VALUES (?, ?, ?, 1)";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, code);
            ps.setString(2, name);
            ps.setInt(3, floorCount);
            ps.executeUpdate();
        } catch (SQLException e) {
            e.printStackTrace();
        }
    }

    public synchronized void toggleBuildingStatus(String code) {
        String sql = "UPDATE buildings SET active = NOT active WHERE code = ?";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, code);
            ps.executeUpdate();
        } catch (SQLException e) {
            e.printStackTrace();
        }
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

    public synchronized void addNotification(String targetRole, String title, String message, String category) {
        String id = "NT-" + System.currentTimeMillis() + "-" + NOTIF_SEQ.getAndIncrement();
        String nowTime = "Hari ini, " + LocalTime.now().format(DateTimeFormatter.ofPattern("HH:mm"));
        String sql = "INSERT INTO notifications (id, target_role, title, message, category, is_read, time_label) VALUES (?, ?, ?, ?, ?, 0, ?)";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, id);
            ps.setString(2, targetRole);
            ps.setString(3, title);
            ps.setString(4, message);
            ps.setString(5, category);
            ps.setString(6, nowTime);
            ps.executeUpdate();
        } catch (SQLException e) {
            e.printStackTrace();
        }
    }

    public List<NotificationItem> getNotificationsForRole(String role) {
        List<NotificationItem> result = new ArrayList<>();
        String sql = "SELECT id, target_role, title, message, category, is_read, time_label FROM notifications WHERE target_role = ? OR target_role = 'ALL' ORDER BY id DESC";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, role);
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
            e.printStackTrace();
        }
        return result;
    }

    public synchronized void markAllNotificationsRead(String role) {
        String sql = "UPDATE notifications SET is_read = 1 WHERE target_role = ? OR target_role = 'ALL'";
        try (Connection conn = DatabaseHelper.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, role);
            ps.executeUpdate();
        } catch (SQLException e) {
            e.printStackTrace();
        }
    }
}
