package com.rs.simrt.vm;

import com.rs.simrt.model.BookingItem;
import com.rs.simrt.model.BookingHistoryItem;
import com.rs.simrt.model.BuildingItem;
import com.rs.simrt.model.DashboardTrendItem;
import com.rs.simrt.model.DayScheduleCard;
import com.rs.simrt.model.HourlySlotItem;
import com.rs.simrt.model.NotificationItem;
import com.rs.simrt.model.RoomItem;
import com.rs.simrt.model.UserItem;
import com.rs.simrt.service.SimrtRoomStore;
import java.io.Serializable;
import java.text.SimpleDateFormat;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.HashMap;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.Date;
import java.util.Locale;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;
import org.zkoss.bind.BindUtils;
import org.zkoss.bind.annotation.BindingParam;
import org.zkoss.bind.annotation.Command;
import org.zkoss.bind.annotation.Init;
import org.zkoss.bind.annotation.NotifyChange;
import org.zkoss.zk.ui.Executions;
import org.zkoss.zk.ui.Session;
import org.zkoss.zk.ui.Sessions;
import org.zkoss.zk.ui.util.Clients;
import org.zkoss.zul.Messagebox;

public class MainViewModel implements Serializable {

    private static final ZoneId APP_ZONE = ZoneId.of("Asia/Jakarta");

    private String currentUserName;
    private String currentUserRole; // PEMINJAM, ADMIN
    private String activeMenu = "dashboard";
    private transient List<BookingItem> adminDashboardBookingsCache;
    private transient long adminDashboardBookingsCacheAt;

    // State Top Header
    private boolean profileMenuOpen = false;

    // Filter Pencarian Ruangan
    private Date filterDate;
    private Date filterStartTime;
    private Date filterEndTime;
    private int filterMinCapacity = 0;
    private String filterBuilding = "ALL";

    // Form Pengajuan Peminjaman
    private String formRoomId;
    private Date formDate;
    private Date formStartTime;
    private Date formEndTime;
    private String formTitle;
    private String formNote;
    private String formErrorField;
    private String formErrorMessage;

    // Pop-up Daftar Penggunaan Ruangan (Per Sesi 07:00 - 16:00)
    private boolean roomScheduleModalOpen = false;
    private RoomItem selectedRoomForModal;
    private Date modalSelectedDate = new Date();
    private String modalSlotStatusFilter = "SEMUA";

    // Pop-up Reschedule Peminjaman
    private boolean rescheduleModalOpen = false;
    private BookingItem targetRescheduleBooking;
    private Date rescheduleDate;
    private Date rescheduleStart;
    private Date rescheduleEnd;

    // Pop-up Pusat Notifikasi
    private boolean notificationModalOpen = false;

    // Filter Halaman Jadwal
    private Date scheduleStartDate;
    private String scheduleRoomFilter = "ALL";
    private String scheduleViewMode = "MINGGUAN";

    // Tab Persetujuan/Monitoring Admin & Filter Riwayat Peminjam
    private String persetujuanTab = "ANTRIAN";
    private String historyStatusFilter = "SEMUA";

    // State Master Data Ruangan Admin
    private boolean roomFormModalOpen = false;
    private boolean roomEditMode = false;
    private String editRoomId;
    private String adminRoomName;
    private String adminRoomBuilding = "";
    private String adminRoomFloor = "Lantai 1";
    private int adminRoomCapacity = 15;
    private boolean maintenanceModalOpen;
    private RoomItem maintenanceRoom;
    private String maintenanceReason;
    private boolean bookingHistoryModalOpen;
    private BookingItem selectedHistoryBooking;
    private List<BookingHistoryItem> selectedBookingHistory = new ArrayList<>();

    // Form Master Gedung (Admin)
    private String newBuildingName;
    private int newBuildingFloors = 2;

    @Init
    public void init() {
        Session sess = Sessions.getCurrent();
        Object nameObj = sess.getAttribute("userName");
        Object roleObj = sess.getAttribute("userRole");

        if (nameObj == null || roleObj == null) {
            Executions.sendRedirect("/login.zul");
            return;
        }

        this.currentUserName = nameObj.toString();
        this.currentUserRole = roleObj.toString();

        this.activeMenu = "dashboard";
        this.profileMenuOpen = false;

        this.filterDate = new Date();
        LocalTime[] win = getRealtimeWindowTimes(2);
        this.filterStartTime = parseTime(win[0].format(DateTimeFormatter.ofPattern("HH:mm")));
        this.filterEndTime = parseTime(win[1].format(DateTimeFormatter.ofPattern("HH:mm")));

        List<RoomItem> dbRooms = SimrtRoomStore.getInstance().getAllRooms().stream()
            .filter(room -> !room.isMaintenanceMode()).collect(Collectors.toList());
        this.formRoomId = dbRooms.isEmpty() ? null : dbRooms.get(0).getId();
        
        // H+1 dari sekarang
        LocalDate nextDay = LocalDate.now().plusDays(1);
        this.formDate = Date.from(nextDay.atStartOfDay(ZoneId.systemDefault()).toInstant());
        this.formStartTime = parseTime("10:00");
        this.formEndTime = parseTime("12:00");

        this.scheduleStartDate = new Date();
        this.modalSelectedDate = new Date();
    }

    // ==================== HELPER KONVERSI & FORMATTING ====================

    private String formatDateToIso(Date date) {
        if (date == null) return "";
        return new SimpleDateFormat("yyyy-MM-dd").format(date);
    }

    private String formatTimeTo24h(Date time) {
        if (time == null) return "";
        return new SimpleDateFormat("HH:mm").format(time);
    }

    private Date parseDate(String isoDate) {
        try {
            if (isoDate == null || isoDate.trim().isEmpty()) return null;
            return new SimpleDateFormat("yyyy-MM-dd").parse(isoDate);
        } catch (Exception e) {
            return null;
        }
    }

    private Date parseTime(String timeStr) {
        try {
            if (timeStr == null || timeStr.trim().isEmpty()) return null;
            return new SimpleDateFormat("HH:mm").parse(timeStr);
        } catch (Exception e) {
            return null;
        }
    }

    // ==================== HELPER KONFIRMASI DIALOG ====================

    private void confirmAction(String title, String message, Runnable onConfirmed) {
        Messagebox.show(
            message,
            title,
            Messagebox.YES | Messagebox.NO,
            Messagebox.QUESTION,
            event -> {
                if (Messagebox.ON_YES.equals(event.getName())) {
                    onConfirmed.run();
                }
            }
        );
    }

    private void notifyProps(String... properties) {
        for (String prop : properties) {
            BindUtils.postNotifyChange(null, null, this, prop);
        }
    }

    // ==================== NAVIGASI & SESI ====================

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "profileMenuOpen", "selectedFormRoom", "persetujuanTab"})
    public void switchMenu(@BindingParam("menu") String menu) {
        this.activeMenu = (menu == null || menu.trim().isEmpty()) ? "dashboard" : menu;
        invalidateAdminDashboardBookings();
        if ("persetujuan".equals(this.activeMenu)) {
            this.persetujuanTab = "ANTRIAN";
        }
        this.profileMenuOpen = false;
    }

    @Command
    @NotifyChange({"pendingCount", "totalRoomCount", "adminDashboardPendingCount", "adminDashboardPendingBookings", "adminCurrentBookings", "adminNextBooking", "adminDashboardRooms", "adminTodayScheduleCount", "completedTodayCount", "weeklyBookingTrend", "mostUsedRoomNameThisMonth", "mostUsedRoomCountThisMonth", "currentDashboardTimeLabel"})
    public void refreshAdminDashboard() {
        invalidateAdminDashboardBookings();
    }

    @Command
    @NotifyChange({"myBookings", "myActiveBookings", "pendingMyBookingsCount", "ongoingBooking", "upcomingBooking", "availableRoomsNow", "currentRealtimeWindowLabel"})
    public void refreshDashboard() {
        SimrtRoomStore.getInstance().syncExpiredBookings();
    }

    @Command
    @NotifyChange({"persetujuanTab", "pendingBookings", "allSystemBookings"})
    public void setPersetujuanTab(@BindingParam("tab") String tab) {
        this.persetujuanTab = (tab == null || tab.trim().isEmpty()) ? "ANTRIAN" : tab;
    }

    @Command
    @NotifyChange({"historyStatusFilter", "filteredMyBookings"})
    public void setHistoryStatusFilter(@BindingParam("filter") String filter) {
        this.historyStatusFilter = (filter == null || filter.trim().isEmpty()) ? "SEMUA" : filter;
    }

    @Command
    @NotifyChange({"profileMenuOpen"})
    public void toggleProfileMenu() {
        this.profileMenuOpen = !this.profileMenuOpen;
    }

    @Command
    public void logout() {
        confirmAction(
            "Konfirmasi Keluar",
            "Apakah Anda yakin ingin keluar dari sesi saat ini?",
            () -> {
                Sessions.getCurrent().invalidate();
                Executions.sendRedirect("/login.zul");
            }
        );
    }

    // ==================== COMMAND NOTIFIKASI ====================

    @Command
    @NotifyChange({"notificationModalOpen", "roleNotifications", "unreadNotificationCount", "profileMenuOpen"})
    public void openNotificationModal() {
        this.profileMenuOpen = false;
        this.notificationModalOpen = true;
    }

    @Command
    @NotifyChange({"notificationModalOpen"})
    public void closeNotificationModal() {
        this.notificationModalOpen = false;
    }

    @Command
    @NotifyChange({"roleNotifications", "unreadNotificationCount"})
    public void markAllNotificationsRead() {
        SimrtRoomStore.getInstance().markAllNotificationsRead(currentUserRole);
        Clients.showNotification("Semua notifikasi ditandai sudah dibaca.", "info", null, "top_center", 1800);
    }

    // ==================== COMMAND PEMINJAM ====================

    @Command
    @NotifyChange({"filteredRooms", "ongoingBooking", "upcomingBooking"})
    public void applyRoomFilter() {
        if (filterDate == null || filterStartTime == null || filterEndTime == null) {
            Clients.showNotification("Pilih tanggal dan jam terlebih dahulu.", "warning", null, "top_center", 2800);
            return;
        }
        if (!filterEndTime.after(filterStartTime)) {
            Clients.showNotification("Jam selesai harus lebih akhir dari jam mulai.", "warning", null, "top_center", 2800);
            return;
        }
        Clients.showNotification("Menampilkan status dan jumlah peminjam ruangan", "info", null, "top_center", 1800);
    }

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "formRoomId", "selectedFormRoom", "formDate", "formStartTime", "formEndTime", "roomScheduleModalOpen", "profileMenuOpen"})
    public void openQuickBook(@BindingParam("roomId") String roomId) {
        if (SimrtRoomStore.getInstance().isRoomUnderMaintenance(roomId)) {
            Clients.showNotification("Ruangan sedang ditutup sementara.", "warning", null, "top_center", 2500);
            return;
        }
        boolean fromModal = this.roomScheduleModalOpen;
        this.roomScheduleModalOpen = false;
        this.profileMenuOpen = false;
        this.formRoomId = roomId;
        this.formDate = fromModal ? this.modalSelectedDate : (this.filterDate != null ? this.filterDate : new Date());
        this.formStartTime = (this.filterStartTime != null) ? this.filterStartTime : parseTime("09:00");
        this.formEndTime = (this.filterEndTime != null) ? this.filterEndTime : parseTime("11:00");
        this.activeMenu = "ajukan";
    }

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "formRoomId", "selectedFormRoom", "formDate", "formStartTime", "formEndTime", "roomScheduleModalOpen", "profileMenuOpen"})
    public void openQuickBookNow(@BindingParam("roomId") String roomId) {
        if (SimrtRoomStore.getInstance().isRoomUnderMaintenance(roomId)) {
            Clients.showNotification("Ruangan sedang ditutup sementara.", "warning", null, "top_center", 2500);
            return;
        }
        this.roomScheduleModalOpen = false;
        this.profileMenuOpen = false;
        this.formRoomId = roomId;
        this.formDate = new Date();
        LocalTime[] win = getRealtimeWindowTimes(1);
        this.formStartTime = parseTime(win[0].format(DateTimeFormatter.ofPattern("HH:mm")));
        this.formEndTime = parseTime(win[1].format(DateTimeFormatter.ofPattern("HH:mm")));
        this.activeMenu = "ajukan";
    }

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "formRoomId", "selectedFormRoom", "formDate", "formStartTime", "formEndTime", "roomScheduleModalOpen", "profileMenuOpen"})
    public void openQuickBookSlot(@BindingParam("slot") HourlySlotItem slot) {
        if (selectedRoomForModal == null || slot == null) return;
        if (selectedRoomForModal.isMaintenanceMode()) {
            Clients.showNotification("Ruangan sedang ditutup sementara.", "warning", null, "top_center", 2500);
            return;
        }
        this.roomScheduleModalOpen = false;
        this.profileMenuOpen = false;
        this.formRoomId = selectedRoomForModal.getId();
        this.formDate = this.modalSelectedDate;
        this.formStartTime = parseTime(slot.getStartTime());
        this.formEndTime = parseTime(slot.getEndTime());
        this.activeMenu = "ajukan";
    }

    @Command
    @NotifyChange({"roomScheduleModalOpen", "selectedRoomForModal", "modalSelectedDate", "modalSlotStatusFilter", "modalHourlySlots"})
    public void openRoomUsageModal(@BindingParam("room") RoomItem room) {
        this.selectedRoomForModal = room;
        this.modalSelectedDate = (this.filterDate != null) ? this.filterDate : new Date();
        this.modalSlotStatusFilter = "SEMUA";
        this.roomScheduleModalOpen = true;
    }

    @Command
    @NotifyChange({"roomScheduleModalOpen"})
    public void closeRoomUsageModal() {
        this.roomScheduleModalOpen = false;
    }

    @Command
    @NotifyChange({"modalSlotStatusFilter", "modalHourlySlots"})
    public void setModalSlotStatus(@BindingParam("status") String status) {
        this.modalSlotStatusFilter = status;
    }

    @Command
    @NotifyChange({"modalSelectedDate", "modalHourlySlots"})
    public void setModalToday() {
        this.modalSelectedDate = new Date();
    }

    @Command
    @NotifyChange({"modalSelectedDate", "modalHourlySlots"})
    public void refreshModalSchedules() {
        if (this.modalSelectedDate == null) {
            this.modalSelectedDate = new Date();
        }
    }

    private String getModalDateIsoString() {
        return formatDateToIso(modalSelectedDate);
    }

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "formTitle", "formNote", "formErrorMessage", "roomFieldError", "dateFieldError", "timeFieldError", "titleFieldError", "noteFieldError", "myBookings", "myActiveBookings", "pendingMyBookingsCount", "filteredMyBookings", "ongoingBooking", "upcomingBooking", "filteredRooms", "availableRoomsNow", "currentRealtimeWindowLabel", "scheduleCards", "modalHourlySlots", "roleNotifications", "unreadNotificationCount"})
    public void submitBooking() {
        clearFormErrorState();
        if (formRoomId == null || formRoomId.trim().isEmpty()) {
            setFormError("room", "Pilih ruangan terlebih dahulu.");
            return;
        }
        if (formTitle == null || formTitle.trim().isEmpty()) {
            setFormError("title", "Nama kegiatan wajib diisi.");
            return;
        }
        if (formNote == null || formNote.trim().isEmpty()) {
            setFormError("note", "Isi keterangan agar Admin dapat mempertimbangkan pengajuan.");
            return;
        }
        if (formDate == null) {
            setFormError("date", "Pilih tanggal peminjaman.");
            return;
        }
        if (formStartTime == null) {
            setFormError("start", "Pilih jam mulai.");
            return;
        }
        if (formEndTime == null) {
            setFormError("end", "Pilih jam selesai.");
            return;
        }
        
        String cleanDate = formatDateToIso(formDate);
        String cleanStart = formatTimeTo24h(formStartTime);
        String cleanEnd = formatTimeTo24h(formEndTime);

        if (!formEndTime.after(formStartTime)) {
            setFormError("end", "Jam selesai harus lebih akhir dari jam mulai.");
            return;
        }
        if (isPastSchedule(cleanDate, cleanEnd)) {
            setFormError("date", "Tanggal atau jam peminjaman sudah terlewat.");
            return;
        }

        SimrtRoomStore store = SimrtRoomStore.getInstance();
        RoomItem room = store.getAllRooms().stream()
            .filter(r -> r.getId().equals(formRoomId))
            .findFirst().orElse(null);

        if (room == null) {
            setFormError("room", "Ruangan tidak ditemukan. Pilih ruangan lain.");
            return;
        }

        if (store.hasApprovedRoomConflict(formRoomId, cleanDate, cleanStart, cleanEnd, null)) {
            setFormError("start", "Jadwal ruangan bertabrakan. Pilih waktu lain atau cek sesi ruangan.");
            return;
        }

        String id = "BK-" + (System.currentTimeMillis() % 1000000);
        BookingItem newBooking = new BookingItem(
            id, room.getId(), room.getName(), currentUserName,
            formTitle.trim(), cleanDate, cleanStart, cleanEnd,
            "RUTIN", "MENUNGGU", formNote.trim()
        );
        if (!store.addBooking(newBooking, currentUserName, currentUserRole)) {
            setFormError("room", "Ruangan sedang ditutup sementara. Pilih ruangan lain.");
            return;
        }

        store.addNotification("ADMIN", "Pengajuan Peminjaman Baru",
            currentUserName + " mengajukan " + formTitle.trim() + " di " + room.getName() + " (" + cleanDate + " " + cleanStart + "–" + cleanEnd + ").", "INFO");

        this.formTitle = "";
        this.formNote = "";
        this.activeMenu = "pengajuan_saya";
        Clients.showNotification(
            "Pengajuan tersimpan dan menunggu persetujuan Admin.",
            "info", null, "top_center", 3200
        );
    }

    private void setFormError(String field, String message) {
        this.formErrorField = field;
        this.formErrorMessage = message;
        notifyProps("formErrorMessage", "roomFieldError", "dateFieldError", "timeFieldError", "titleFieldError", "noteFieldError");
    }

    private void clearFormErrorState() {
        this.formErrorField = null;
        this.formErrorMessage = null;
    }

    @Command
    @NotifyChange({"formErrorMessage", "roomFieldError", "dateFieldError", "timeFieldError", "titleFieldError", "noteFieldError"})
    public void clearFormError(@BindingParam("field") String field) {
        if (field == null || field.equals(formErrorField)) clearFormErrorState();
    }

    public boolean isRoomFieldError() { return "room".equals(formErrorField); }
    public boolean isDateFieldError() { return "date".equals(formErrorField); }
    public boolean isTimeFieldError() { return "start".equals(formErrorField) || "end".equals(formErrorField); }
    public boolean isTitleFieldError() { return "title".equals(formErrorField); }
    public boolean isNoteFieldError() { return "note".equals(formErrorField); }

    public String getFormErrorMessage() { return formErrorMessage; }

    @Command
    @NotifyChange({"rescheduleModalOpen", "targetRescheduleBooking", "rescheduleDate", "rescheduleStart", "rescheduleEnd"})
    public void openReschedule(@BindingParam("booking") BookingItem booking) {
        this.targetRescheduleBooking = booking;
        this.rescheduleDate = parseDate(booking.getDate());
        this.rescheduleStart = parseTime(booking.getStartTime());
        this.rescheduleEnd = parseTime(booking.getEndTime());
        this.rescheduleModalOpen = true;
    }

    @Command
    @NotifyChange({"rescheduleModalOpen"})
    public void closeReschedule() {
        this.rescheduleModalOpen = false;
    }

    @Command
    @NotifyChange({"rescheduleModalOpen", "myBookings", "myActiveBookings", "pendingMyBookingsCount", "filteredMyBookings", "ongoingBooking", "upcomingBooking", "filteredRooms", "availableRoomsNow", "currentRealtimeWindowLabel", "scheduleCards", "modalHourlySlots", "roleNotifications", "unreadNotificationCount"})
    public void saveReschedule() {
        if (targetRescheduleBooking == null) return;
        if (rescheduleDate == null || rescheduleStart == null || rescheduleEnd == null) {
            Clients.showNotification("Pilih tanggal dan jam reschedule.", "warning", null, "top_center", 2500);
            return;
        }
        
        String cleanDate = formatDateToIso(rescheduleDate);
        String cleanStart = formatTimeTo24h(rescheduleStart);
        String cleanEnd = formatTimeTo24h(rescheduleEnd);

        if (!rescheduleEnd.after(rescheduleStart)) {
            Clients.showNotification("Jam selesai harus lebih akhir dari jam mulai.", "warning", null, "top_center", 2500);
            return;
        }
        if (isPastSchedule(cleanDate, cleanEnd)) {
            Clients.showNotification("Jadwal baru tidak boleh di waktu yang sudah terlewat.", "warning", null, "top_center", 2800);
            return;
        }

        SimrtRoomStore store = SimrtRoomStore.getInstance();
        if (store.isRoomUnderMaintenance(targetRescheduleBooking.getRoomId())) {
            Clients.showNotification("Ruangan sedang ditutup sementara. Jadwal tidak dapat diajukan ulang.", "error", null, "top_center", 3000);
            return;
        }
        if (store.hasApprovedRoomConflict(targetRescheduleBooking.getRoomId(), cleanDate, cleanStart, cleanEnd, targetRescheduleBooking.getId())) {
            Clients.showNotification("Jadwal baru sudah disetujui untuk peminjam lain di ruangan ini.", "error", null, "top_center", 3000);
            return;
        }

        store.updateBookingSchedule(targetRescheduleBooking.getId(), cleanDate, cleanStart, cleanEnd,
            currentUserName, currentUserRole);

        store.addNotification("ADMIN", "Perubahan Jadwal Peminjaman",
            currentUserName + " mengubah jadwal \"" + targetRescheduleBooking.getTitle() + "\" ke " + cleanDate + " (" + cleanStart + "–" + cleanEnd + ").", "INFO");

        this.rescheduleModalOpen = false;
        Clients.showNotification("Jadwal diperbarui dan diajukan ulang untuk persetujuan Admin.", "info", null, "top_center", 2600);
    }

    @Command
    public void cancelBooking(@BindingParam("booking") BookingItem booking) {
        if (booking == null) return;
        confirmAction(
            "Konfirmasi Pembatalan",
            "Apakah Anda yakin ingin membatalkan peminjaman \"" + booking.getTitle() + "\" di " + booking.getRoomName() + "?",
            () -> {
                SimrtRoomStore.getInstance().rejectBooking(booking.getId(), "DIBATALKAN", currentUserName,
                    currentUserRole, "Pengajuan dibatalkan oleh peminjam.");
                notifyProps("myBookings", "myActiveBookings", "pendingMyBookingsCount", "filteredMyBookings", "ongoingBooking", "upcomingBooking", "filteredRooms", "availableRoomsNow", "currentRealtimeWindowLabel", "scheduleCards", "modalHourlySlots");
                Clients.showNotification("Peminjaman berhasil dibatalkan.", "info", null, "top_center", 2200);
            }
        );
    }

    @Command
    @NotifyChange({"scheduleViewMode", "scheduleCards"})
    public void setScheduleMode(@BindingParam("mode") String mode) {
        this.scheduleViewMode = mode;
    }

    @Command
    @NotifyChange({"scheduleStartDate", "scheduleRoomFilter", "scheduleCards"})
    public void refreshScheduleCards() {
        if (this.scheduleStartDate == null) {
            this.scheduleStartDate = new Date();
        }
    }

    // ==================== COMMAND PERSETUJUAN (ADMIN) ====================

    @Command
    public void approveBooking(@BindingParam("booking") BookingItem booking) {
        if (booking == null) return;
        confirmAction(
            "Konfirmasi Persetujuan Prioritas",
            "Setujui pengajuan \"" + booking.getTitle() + "\" oleh " + booking.getBorrowerName() + " di " + booking.getRoomName() + "? Pengajuan lain yang bentrok di jam tersebut akan otomatis ditolak.",
            () -> {
                SimrtRoomStore store = SimrtRoomStore.getInstance();
                int rejectedCount = store.approveBookingWithCompetition(booking.getId(), currentUserName, currentUserRole);
                if (rejectedCount < 0) {
                    Clients.showNotification("Ruangan sedang ditutup sementara. Pengajuan belum dapat disetujui.", "error", null, "top_center", 3000);
                    return;
                }

                store.addNotification("PEMINJAM", "Pengajuan Disetujui",
                    "Kegiatan \"" + booking.getTitle() + "\" di " + booking.getRoomName() + " (" + booking.getDate() + " " + booking.getStartTime() + "–" + booking.getEndTime() + ") telah disetujui Admin.", "INFO");

                if (rejectedCount > 0) {
                    store.addNotification("PEMINJAM", "Pengajuan Tidak Terpilih",
                        rejectedCount + " pengajuan lain di " + booking.getRoomName() + " pada jadwal yang sama otomatis ditolak karena Admin memilih pengajuan lain yang lebih diprioritaskan.", "WARNING");
                    Clients.showNotification(
                        "Disetujui! " + rejectedCount + " pengajuan peminjam lain di jam tersebut otomatis ditolak.",
                        "info", null, "top_center", 3600
                    );
                } else {
                    Clients.showNotification("Pengajuan peminjaman disetujui dan ruangan dikunci.", "info", null, "top_center", 2400);
                }
                invalidateAdminDashboardBookings();
                notifyProps("pendingBookings", "pendingCount", "priorityBookingsToday", "allSystemBookings", "totalActiveBookingsCount", "adminDashboardPendingCount", "adminDashboardPendingBookings", "adminCurrentBookings", "adminNextBooking", "adminDashboardRooms", "adminTodayScheduleCount", "completedTodayCount", "weeklyBookingTrend", "mostUsedRoomNameThisMonth", "mostUsedRoomCountThisMonth", "currentDashboardTimeLabel", "myBookings", "myActiveBookings", "filteredMyBookings", "scheduleCards", "filteredRooms", "allRooms", "modalHourlySlots", "roleNotifications", "unreadNotificationCount");
            }
        );
    }

    @Command
    public void rejectBooking(@BindingParam("booking") BookingItem booking) {
        if (booking == null) return;
        confirmAction(
            "Konfirmasi Penolakan",
            "Apakah Anda yakin ingin menolak pengajuan \"" + booking.getTitle() + "\" oleh " + booking.getBorrowerName() + "?",
            () -> {
                SimrtRoomStore store = SimrtRoomStore.getInstance();
                store.rejectBooking(booking.getId(), "DITOLAK", currentUserName, currentUserRole,
                    "Pengajuan ditolak oleh Admin.");
                store.addNotification("PEMINJAM", "Pengajuan Ditolak",
                    "Pengajuan \"" + booking.getTitle() + "\" di " + booking.getRoomName() + " tidak dapat disetujui.", "WARNING");
                invalidateAdminDashboardBookings();
                notifyProps("pendingBookings", "pendingCount", "allSystemBookings", "totalActiveBookingsCount", "adminDashboardPendingCount", "adminDashboardPendingBookings", "adminCurrentBookings", "adminNextBooking", "adminDashboardRooms", "adminTodayScheduleCount", "completedTodayCount", "weeklyBookingTrend", "mostUsedRoomNameThisMonth", "mostUsedRoomCountThisMonth", "currentDashboardTimeLabel", "myBookings", "myActiveBookings", "filteredMyBookings", "scheduleCards", "filteredRooms", "allRooms", "modalHourlySlots", "roleNotifications", "unreadNotificationCount");
                Clients.showNotification("Pengajuan peminjaman ditolak.", "warning", null, "top_center", 2200);
            }
        );
    }

    // ==================== COMMAND MASTER DATA ADMIN ====================

    @Command
    @NotifyChange({"roomFormModalOpen", "roomEditMode", "editRoomId", "adminRoomName", "adminRoomBuilding", "adminRoomFloor", "adminRoomCapacity"})
    public void openAddRoomModal() {
        List<String> activeBld = getActiveBuildingNames();
        if (activeBld.isEmpty()) {
            Clients.showNotification("Tambahkan minimal 1 Gedung aktif terlebih dahulu di menu Gedung & Pengguna.", "warning", null, "top_center", 3000);
            return;
        }
        this.roomEditMode = false;
        this.editRoomId = null;
        this.adminRoomName = "";
        this.adminRoomBuilding = activeBld.get(0);
        this.adminRoomFloor = "Lantai 1";
        this.adminRoomCapacity = 20;
        this.roomFormModalOpen = true;
    }

    @Command
    @NotifyChange({"roomFormModalOpen", "roomEditMode", "editRoomId", "adminRoomName", "adminRoomBuilding", "adminRoomFloor", "adminRoomCapacity"})
    public void openEditRoomModal(@BindingParam("room") RoomItem room) {
        if (room == null) return;
        this.roomEditMode = true;
        this.editRoomId = room.getId();
        this.adminRoomName = room.getName();
        this.adminRoomBuilding = room.getBuilding();
        this.adminRoomFloor = room.getFloor();
        this.adminRoomCapacity = room.getCapacity();
        this.roomFormModalOpen = true;
    }

    @Command
    @NotifyChange({"roomFormModalOpen"})
    public void closeRoomFormModal() {
        this.roomFormModalOpen = false;
    }

    @Command
    @NotifyChange({"maintenanceModalOpen", "maintenanceRoom", "maintenanceReason"})
    public void openMaintenanceModal(@BindingParam("room") RoomItem room) {
        if (room == null || !"ADMIN".equals(currentUserRole)) return;
        this.maintenanceRoom = room;
        this.maintenanceReason = "";
        this.maintenanceModalOpen = true;
    }

    @Command
    @NotifyChange({"maintenanceModalOpen", "maintenanceRoom", "maintenanceReason"})
    public void closeMaintenanceModal() {
        this.maintenanceModalOpen = false;
        this.maintenanceRoom = null;
        this.maintenanceReason = "";
    }

    @Command
    @NotifyChange({"maintenanceModalOpen", "allRooms", "filteredRooms", "availableRoomsNow", "adminDashboardRooms"})
    public void saveRoomMaintenance() {
        if (maintenanceRoom == null || maintenanceReason == null || maintenanceReason.trim().isEmpty()) {
            Clients.showNotification("Alasan penutupan ruangan wajib diisi.", "warning", null, "top_center", 2500);
            return;
        }
        if (maintenanceReason.trim().length() > 500) {
            Clients.showNotification("Alasan penutupan maksimal 500 karakter.", "warning", null, "top_center", 2500);
            return;
        }
        boolean saved = SimrtRoomStore.getInstance().setRoomMaintenance(maintenanceRoom.getId(), maintenanceReason.trim());
        if (!saved) {
            Clients.showNotification("Status ruangan gagal diperbarui.", "error", null, "top_center", 2500);
            return;
        }
        this.maintenanceModalOpen = false;
        notifyProps("allRooms", "filteredRooms", "availableRoomsNow", "adminDashboardRooms", "totalRoomCount");
        Clients.showNotification("Ruangan ditutup sementara. Pengajuan baru dan persetujuan akan diblokir.", "info", null, "top_center", 3000);
    }

    @Command
    public void clearRoomMaintenance(@BindingParam("room") RoomItem room) {
        if (room == null || !"ADMIN".equals(currentUserRole)) return;
        confirmAction("Buka Kembali Ruangan", "Ruangan " + room.getName() + " akan tersedia kembali untuk pengajuan.", () -> {
            if (SimrtRoomStore.getInstance().clearRoomMaintenance(room.getId())) {
                notifyProps("allRooms", "filteredRooms", "availableRoomsNow", "adminDashboardRooms", "totalRoomCount");
                Clients.showNotification("Ruangan dibuka kembali.", "info", null, "top_center", 2200);
            } else {
                Clients.showNotification("Status ruangan gagal diperbarui.", "error", null, "top_center", 2500);
            }
        });
    }

    @Command
    @NotifyChange({"bookingHistoryModalOpen", "selectedHistoryBooking", "selectedBookingHistory"})
    public void openBookingHistory(@BindingParam("booking") BookingItem booking) {
        if (booking == null) return;
        boolean isAdmin = "ADMIN".equals(currentUserRole);
        if (!isAdmin && !currentUserName.equals(booking.getBorrowerName())) return;
        this.selectedHistoryBooking = booking;
        this.selectedBookingHistory = SimrtRoomStore.getInstance().getBookingHistory(booking.getId());
        this.bookingHistoryModalOpen = true;
    }

    @Command
    @NotifyChange({"bookingHistoryModalOpen", "selectedHistoryBooking", "selectedBookingHistory"})
    public void closeBookingHistory() {
        this.bookingHistoryModalOpen = false;
        this.selectedHistoryBooking = null;
        this.selectedBookingHistory = new ArrayList<>();
    }

    @Command
    @NotifyChange({"roomFormModalOpen", "allRooms", "filteredRooms", "totalRoomCount", "adminDashboardRooms", "formRoomId", "selectedFormRoom"})
    public void saveAdminRoom() {
        if (adminRoomName == null || adminRoomName.trim().isEmpty()) {
            Clients.showNotification("Nama ruangan wajib diisi.", "warning", null, "top_center", 2400);
            return;
        }
        if (adminRoomBuilding == null || adminRoomBuilding.trim().isEmpty()) {
            Clients.showNotification("Gedung wajib dipilih.", "warning", null, "top_center", 2400);
            return;
        }
        if (adminRoomCapacity <= 0) {
            Clients.showNotification("Kapasitas ruangan harus lebih dari 0.", "warning", null, "top_center", 2400);
            return;
        }

        SimrtRoomStore store = SimrtRoomStore.getInstance();
        if (roomEditMode && editRoomId != null) {
            store.updateRoom(editRoomId, adminRoomName.trim(), adminRoomBuilding, adminRoomFloor, adminRoomCapacity,
                Collections.emptyList());
            Clients.showNotification("Data master ruangan berhasil diperbarui.", "info", null, "top_center", 2200);
        } else {
            store.addRoom(adminRoomName.trim(), adminRoomBuilding, adminRoomFloor, adminRoomCapacity,
                Collections.emptyList());
            if (this.formRoomId == null) {
                List<RoomItem> updated = store.getAllRooms();
                updated.stream().filter(room -> !room.isMaintenanceMode()).findFirst()
                    .ifPresent(room -> this.formRoomId = room.getId());
            }
            Clients.showNotification("Ruangan baru berhasil ditambahkan.", "info", null, "top_center", 2200);
        }
        this.roomFormModalOpen = false;
    }

    @Command
    public void deleteAdminRoom(@BindingParam("room") RoomItem room) {
        if (room == null) return;
        confirmAction(
            "Konfirmasi Hapus Ruangan",
            "Apakah Anda yakin ingin menghapus \"" + room.getName() + "\" (" + room.getId() + ")? Seluruh riwayat peminjaman di ruangan ini juga akan terhapus.",
            () -> {
                SimrtRoomStore store = SimrtRoomStore.getInstance();
                store.deleteRoom(room.getId());
                if (room.getId().equals(this.formRoomId)) {
                    List<RoomItem> remaining = store.getAllRooms();
                    this.formRoomId = remaining.stream().filter(item -> !item.isMaintenanceMode())
                        .map(RoomItem::getId).findFirst().orElse(null);
                }
                notifyProps("allRooms", "filteredRooms", "totalRoomCount", "adminDashboardRooms", "formRoomId", "selectedFormRoom");
                Clients.showNotification("Ruangan " + room.getName() + " telah dihapus.", "info", null, "top_center", 2200);
            }
        );
    }

    @Command
    @NotifyChange({"newBuildingName", "newBuildingFloors", "allBuildings", "activeBuildingNames"})
    public void addAdminBuilding() {
        if (newBuildingName == null || newBuildingName.trim().isEmpty()) {
            Clients.showNotification("Nama gedung wajib diisi.", "warning", null, "top_center", 2200);
            return;
        }
        SimrtRoomStore.getInstance().addBuilding(newBuildingName.trim(), Math.max(1, newBuildingFloors));
        this.newBuildingName = "";
        this.newBuildingFloors = 2;
        Clients.showNotification("Gedung baru berhasil ditambahkan ke Master Data.", "info", null, "top_center", 2200);
    }

    @Command
    public void toggleAdminBuilding(@BindingParam("building") BuildingItem building) {
        if (building == null) return;
        String actionText = building.isActive() ? "menonaktifkan" : "mengaktifkan kembali";
        confirmAction(
            "Konfirmasi Status Gedung",
            "Apakah Anda yakin ingin " + actionText + " gedung \"" + building.getName() + "\"?",
            () -> {
                SimrtRoomStore.getInstance().toggleBuildingStatus(building.getCode());
                notifyProps("allBuildings", "activeBuildingNames");
                Clients.showNotification("Status gedung " + building.getName() + " berhasil diperbarui.", "info", null, "top_center", 2000);
            }
        );
    }

    @Command
    public void setUserRole(@BindingParam("user") UserItem user, @BindingParam("role") String role) {
        if (user == null || !("ADMIN".equals(role) || "PEMINJAM".equals(role))) return;
        if (role.equals(user.getRole())) return;

        String roleLabel = "ADMIN".equals(role) ? "Admin" : "Peminjam";
        confirmAction(
            "Konfirmasi Perubahan Peran",
            "Berikan peran " + roleLabel + " kepada " + user.getFullName() + " (" + user.getNip() + ")?",
            () -> {
                boolean updated = SimrtRoomStore.getInstance().updateUserRole(user.getNip(), role);
                if (!updated) {
                    Clients.showNotification("Peran pengguna tidak berhasil diperbarui.", "error", null, "top_center", 2600);
                    return;
                }
                user.setRole(role);
                notifyProps("allUsers");
                Clients.showNotification("Peran " + user.getFullName() + " diubah menjadi " + roleLabel + ".", "info", null, "top_center", 2200);
            }
        );
    }

    // ==================== HELPER VALIDASI FORMAT ====================

    private boolean isValidDate(String val) {
        if (val == null || val.trim().isEmpty()) return false;
        try {
            LocalDate.parse(val.trim());
            return true;
        } catch (DateTimeParseException e) {
            return false;
        }
    }

    private boolean isValidTime(String val) {
        if (val == null || val.trim().isEmpty()) return false;
        try {
            LocalTime.parse(val.trim());
            return true;
        } catch (DateTimeParseException e) {
            return false;
        }
    }

    private LocalTime[] getRealtimeWindowTimes(int hoursAhead) {
        LocalTime now = LocalTime.now(APP_ZONE).withSecond(0).withNano(0);
        if (now.equals(LocalTime.of(23, 59))) {
            now = LocalTime.of(23, 58);
        }
        LocalTime end = now.plusHours(hoursAhead);
        if (!end.isAfter(now)) {
            end = LocalTime.of(23, 59);
        }
        return new LocalTime[] { now, end };
    }

    private boolean isPastSchedule(String isoDate, String endTimeStr) {
        try {
            LocalDate targetDate = LocalDate.parse(isoDate);
            LocalDate today = LocalDate.now(APP_ZONE);
            if (targetDate.isBefore(today)) {
                return true;
            }
            if (targetDate.isEqual(today)) {
                String normalized = (endTimeStr != null && endTimeStr.trim().length() == 4)
                    ? "0" + endTimeStr.trim() : endTimeStr.trim();
                LocalTime end = LocalTime.parse(normalized);
                return !end.isAfter(LocalTime.now(APP_ZONE).withSecond(0).withNano(0));
            }
            return false;
        } catch (Exception e) {
            return false;
        }
    }

    private boolean isBookingNotExpired(BookingItem b) {
        if (b == null) return false;
        return !isPastSchedule(b.getDate(), b.getEndTime());
    }

    // ==================== GETTERS DATA TERHITUNG ====================

    public String getActivePageUri() {
        String menu = (activeMenu == null) ? "dashboard" : activeMenu;
        if ("ADMIN".equals(currentUserRole)) {
            switch (menu) {
                case "persetujuan": return "/admin/persetujuan.zul";
                case "ruangan": return "/admin/ruangan.zul";
                case "master_data": return "/admin/master_data.zul";
                case "monitoring": return "/admin/monitoring.zul";
                case "jadwal": return "/peminjam/jadwal.zul";
                default: return "/admin/dashboard.zul";
            }
        }
        switch (menu) {
            case "ruangan": return "/peminjam/ruangan.zul";
            case "ajukan": return "/peminjam/ajukan.zul";
            case "pengajuan_saya": return "/peminjam/pengajuan_saya.zul";
            case "jadwal": return "/peminjam/jadwal.zul";
            default: return "/peminjam/dashboard.zul";
        }
    }

    public String getActivePageTitle() {
        String menu = (activeMenu == null) ? "dashboard" : activeMenu;
        if ("ADMIN".equals(currentUserRole)) {
            switch (menu) {
                case "persetujuan": return "Persetujuan Peminjaman";
                case "ruangan": return "Master Ruangan";
                case "master_data": return "Gedung & Pengguna";
                case "monitoring": return "Monitoring Peminjaman";
                case "jadwal": return "Jadwal Lintas Gedung";
                default: return "Dashboard Admin";
            }
        }
        switch (menu) {
            case "ruangan": return "Daftar Ruangan";
            case "ajukan": return "Ajukan Peminjaman";
            case "pengajuan_saya": return "Pengajuan Saya";
            case "jadwal": return "Jadwal Umum Ruangan";
            default: return "Dashboard";
        }
    }

    public String getActivePageSubtitle() {
        String menu = (activeMenu == null) ? "dashboard" : activeMenu;
        if ("ADMIN".equals(currentUserRole)) {
            switch (menu) {
                case "persetujuan": return "Tinjau keterangan peminjam & setujui salah satu pengajuan";
                case "ruangan": return "Kelola data ruangan, gedung, dan kapasitas";
                case "master_data": return "Pengaturan gedung dan akun pengguna sistem";
                case "monitoring": return "Pantau seluruh aktivitas peminjaman lintas gedung";
                case "jadwal": return "Lihat agenda peminjaman seluruh ruangan";
                default: return "Ringkasan sistem dan persetujuan peminjaman ruangan";
            }
        }
        switch (menu) {
            case "ruangan": return "Lihat jumlah peminjam dan ajukan ruangan yang belum dikunci";
            case "ajukan": return "Isi formulir dan keterangan keperluan peminjaman ruangan";
            case "pengajuan_saya": return "Pantau status persetujuan Admin atau ubah jadwal Anda";
            case "jadwal": return "Jadwal semua pengguna dan ruangan; status menunjukkan proses pengajuan";
            default: return "Ringkasan jadwal aktif dan akses cepat peminjaman";
        }
    }

    public String getUserInitial() {
        if (currentUserName == null || currentUserName.trim().isEmpty()) return "U";
        String clean = currentUserName.replaceFirst("^(dr\\.|Ns\\.)\\s*", "").trim();
        return clean.isEmpty() ? "U" : clean.substring(0, 1).toUpperCase();
    }

    public boolean isProfileMenuOpen() {
        return profileMenuOpen;
    }

    public RoomItem getSelectedFormRoom() {
        if (formRoomId == null) return null;
        return SimrtRoomStore.getInstance().getAllRooms().stream()
            .filter(r -> r.getId().equals(formRoomId) && !r.isMaintenanceMode())
            .findFirst()
            .orElse(null);
    }

    public void setSelectedFormRoom(RoomItem room) {
        if (room != null) {
            this.formRoomId = room.getId();
        }
    }

    public List<NotificationItem> getRoleNotifications() {
        return SimrtRoomStore.getInstance().getNotificationsForRole(currentUserRole);
    }

    public int getUnreadNotificationCount() {
        return (int) getRoleNotifications().stream().filter(n -> !n.isRead()).count();
    }

    public BookingItem getOngoingBooking() {
        return SimrtRoomStore.getInstance().getAllBookings().stream()
            .filter(b -> b.getBorrowerName().equals(currentUserName) && "BERLANGSUNG".equals(b.getStatus()))
            .findFirst().orElse(null);
    }

    public BookingItem getUpcomingBooking() {
        return SimrtRoomStore.getInstance().getAllBookings().stream()
            .filter(b -> b.getBorrowerName().equals(currentUserName)
                && ("DISETUJUI".equals(b.getStatus()) || "MENUNGGU".equals(b.getStatus()))
                && isBookingNotExpired(b))
            .sorted(Comparator
                .comparing(BookingItem::getDate)
                .thenComparing(BookingItem::getStartTime))
            .findFirst().orElse(null);
    }

    public String getCurrentRealtimeWindowLabel() {
        DateTimeFormatter fmt = DateTimeFormatter.ofPattern("HH:mm");
        return "Sekarang · " + LocalTime.now(APP_ZONE).format(fmt) + " WIB";
    }

    public List<RoomItem> getAvailableRoomsNow() {
        DateTimeFormatter fmt = DateTimeFormatter.ofPattern("HH:mm");
        String todayIso = LocalDate.now(APP_ZONE).toString();
        String nowStr = LocalTime.now(APP_ZONE).format(fmt);

        return SimrtRoomStore.getInstance().getRoomsWithCurrentStatus(todayIso, nowStr).stream()
            .filter(r -> "TERSEDIA".equals(r.getStatusCode()) || "ANTREAN".equals(r.getStatusCode()))
            .collect(Collectors.toList());
    }

    public List<RoomItem> getFilteredRooms() {
        String safeDate = (filterDate != null) ? formatDateToIso(filterDate) : LocalDate.now().toString();
        String safeStart = (filterStartTime != null) ? formatTimeTo24h(filterStartTime) : "09:00";
        String safeEnd = (filterEndTime != null) ? formatTimeTo24h(filterEndTime) : "11:00";

        try {
            if (!LocalTime.parse(safeEnd).isAfter(LocalTime.parse(safeStart))) {
                return new ArrayList<>();
            }
        } catch (Exception e) {
             return new ArrayList<>();
        }

        SimrtRoomStore store = SimrtRoomStore.getInstance();
        return store.getRoomsWithEvaluatedStatus(
            safeDate, safeStart, safeEnd, filterMinCapacity, filterBuilding
        ).stream()
            .filter(r -> !store.hasApprovedRoomConflict(r.getId(), safeDate, safeStart, safeEnd, null))
            .collect(Collectors.toList());
    }

    private List<BookingItem> getAdminDashboardBookings() {
        long now = System.currentTimeMillis();
        if (adminDashboardBookingsCache == null || now - adminDashboardBookingsCacheAt >= 30000) {
            adminDashboardBookingsCache = SimrtRoomStore.getInstance().getAllBookings();
            adminDashboardBookingsCacheAt = now;
        }
        return adminDashboardBookingsCache;
    }

    private void invalidateAdminDashboardBookings() {
        adminDashboardBookingsCache = null;
        adminDashboardBookingsCacheAt = 0;
    }

    private LocalTime parseBookingTime(String value) {
        String normalized = (value != null && value.trim().length() == 4)
            ? "0" + value.trim() : value.trim();
        return LocalTime.parse(normalized);
    }

    private boolean isConfirmedBooking(BookingItem booking) {
        return "BERLANGSUNG".equals(booking.getStatus())
            || "DISETUJUI".equals(booking.getStatus())
            || "SELESAI".equals(booking.getStatus());
    }

    public List<BookingItem> getAdminDashboardPendingBookings() {
        return getAdminDashboardBookings().stream()
            .filter(b -> "MENUNGGU".equals(b.getStatus()))
            .sorted(Comparator
                .comparing(BookingItem::getDate)
                .thenComparing(BookingItem::getRoomName)
                .thenComparing(BookingItem::getStartTime))
            .collect(Collectors.toList());
    }

    public int getAdminDashboardPendingCount() {
        return getAdminDashboardPendingBookings().size();
    }

    public List<BookingItem> getAdminCurrentBookings() {
        String today = LocalDate.now(APP_ZONE).toString();
        LocalTime now = LocalTime.now(APP_ZONE);
        return getAdminDashboardBookings().stream()
            .filter(b -> today.equals(b.getDate()) && "BERLANGSUNG".equals(b.getStatus()))
            .filter(b -> !now.isBefore(parseBookingTime(b.getStartTime()))
                && now.isBefore(parseBookingTime(b.getEndTime())))
            .sorted(Comparator.comparing(BookingItem::getStartTime))
            .collect(Collectors.toList());
    }

    public BookingItem getAdminNextBooking() {
        String today = LocalDate.now(APP_ZONE).toString();
        LocalTime now = LocalTime.now(APP_ZONE);
        return getAdminDashboardBookings().stream()
            .filter(b -> today.equals(b.getDate()) && "DISETUJUI".equals(b.getStatus()))
            .filter(b -> parseBookingTime(b.getStartTime()).isAfter(now))
            .sorted(Comparator.comparing(BookingItem::getStartTime))
            .findFirst().orElse(null);
    }

    public int getAdminTodayScheduleCount() {
        String today = LocalDate.now(APP_ZONE).toString();
        return (int) getAdminDashboardBookings().stream()
            .filter(b -> today.equals(b.getDate()))
            .filter(b -> "BERLANGSUNG".equals(b.getStatus()) || "DISETUJUI".equals(b.getStatus()))
            .count();
    }

    public int getCompletedTodayCount() {
        String today = LocalDate.now(APP_ZONE).toString();
        return (int) getAdminDashboardBookings().stream()
            .filter(b -> today.equals(b.getDate()) && "SELESAI".equals(b.getStatus()))
            .count();
    }

    public String getCurrentDashboardTimeLabel() {
        return "Sekarang · " + LocalTime.now(APP_ZONE).format(DateTimeFormatter.ofPattern("HH:mm")) + " WIB";
    }

    public List<RoomItem> getAdminDashboardRooms() {
        String today = LocalDate.now(APP_ZONE).toString();
        String now = LocalTime.now(APP_ZONE).format(DateTimeFormatter.ofPattern("HH:mm"));
        return SimrtRoomStore.getInstance().getRoomsWithCurrentStatus(today, now, getAdminDashboardBookings()).stream()
            .sorted(Comparator
                .comparingInt((RoomItem room) -> {
                    switch (room.getStatusCode()) {
                        case "TERISI": return 0;
                        case "SUDAH_DIPINJAM": return 1;
                        case "ANTREAN": return 2;
                        default: return 3;
                    }
                })
                .thenComparing(RoomItem::getName, String.CASE_INSENSITIVE_ORDER))
            .limit(3)
            .collect(Collectors.toList());
    }

    public List<DashboardTrendItem> getWeeklyBookingTrend() {
        LocalDate today = LocalDate.now(APP_ZONE);
        DateTimeFormatter labelFormat = DateTimeFormatter.ofPattern("EEE", Locale.forLanguageTag("id-ID"));
        List<BookingItem> bookings = getAdminDashboardBookings();
        List<Integer> counts = new ArrayList<>();
        int max = 0;

        for (int i = 6; i >= 0; i--) {
            String day = today.minusDays(i).toString();
            int count = (int) bookings.stream()
                .filter(b -> day.equals(b.getDate()) && isConfirmedBooking(b))
                .count();
            counts.add(count);
            max = Math.max(max, count);
        }

        List<DashboardTrendItem> trend = new ArrayList<>();
        for (int i = 0; i < counts.size(); i++) {
            LocalDate day = today.minusDays(6 - i);
            int count = counts.get(i);
            int percentage = max == 0 ? 0 : (int) Math.round(count * 100.0 / max);
            trend.add(new DashboardTrendItem(day.format(labelFormat), count, percentage));
        }
        return trend;
    }

    private Map<String, Integer> getMonthlyRoomUsageCounts() {
        String monthPrefix = LocalDate.now(APP_ZONE).format(DateTimeFormatter.ofPattern("yyyy-MM"));
        Map<String, Integer> counts = new HashMap<>();
        for (BookingItem booking : getAdminDashboardBookings()) {
            if (booking.getDate().startsWith(monthPrefix) && isConfirmedBooking(booking)) {
                counts.merge(booking.getRoomName(), 1, Integer::sum);
            }
        }
        return counts;
    }

    public String getMostUsedRoomNameThisMonth() {
        return getMonthlyRoomUsageCounts().entrySet().stream()
            .max(Map.Entry.comparingByValue())
            .map(Map.Entry::getKey)
            .orElse(null);
    }

    public int getMostUsedRoomCountThisMonth() {
        return getMonthlyRoomUsageCounts().values().stream()
            .mapToInt(Integer::intValue)
            .max().orElse(0);
    }

    public List<BookingItem> getPendingBookings() {
        return SimrtRoomStore.getInstance().getAllBookings().stream()
            .filter(b -> "MENUNGGU".equals(b.getStatus()))
            .sorted(Comparator
                .comparing(BookingItem::getDate)
                .thenComparing(BookingItem::getRoomName)
                .thenComparing(BookingItem::getStartTime))
            .collect(Collectors.toList());
    }

    public int getPendingCount() {
        return getPendingBookings().size();
    }

    public List<BookingItem> getPriorityBookingsToday() {
        return getPendingBookings();
    }

    public List<RoomItem> getAllRooms() {
        return SimrtRoomStore.getInstance().getAllRooms();
    }

    public List<RoomItem> getBookableRooms() {
        return getAllRooms().stream().filter(r -> !r.isMaintenanceMode()).collect(Collectors.toList());
    }

    public int getTotalRoomCount() {
        return SimrtRoomStore.getInstance().getAllRooms().size();
    }

    public List<BookingItem> getAllSystemBookings() {
        return SimrtRoomStore.getInstance().getAllBookings();
    }

    public int getTotalActiveBookingsCount() {
        return (int) SimrtRoomStore.getInstance().getAllBookings().stream()
            .filter(b -> "BERLANGSUNG".equals(b.getStatus()) || "DISETUJUI".equals(b.getStatus()) || "MENUNGGU".equals(b.getStatus()))
            .count();
    }

    public List<BuildingItem> getAllBuildings() {
        return SimrtRoomStore.getInstance().getAllBuildings();
    }

    public List<String> getActiveBuildingNames() {
        return SimrtRoomStore.getInstance().getAllBuildings().stream()
            .filter(BuildingItem::isActive)
            .map(BuildingItem::getName)
            .collect(Collectors.toList());
    }

    public List<UserItem> getAllUsers() {
        return SimrtRoomStore.getInstance().getAllUsers();
    }

    public List<BookingItem> getMyBookings() {
        return SimrtRoomStore.getInstance().getAllBookings().stream()
            .filter(b -> b.getBorrowerName().equals(currentUserName))
            .collect(Collectors.toList());
    }

    public List<BookingItem> getMyActiveBookings() {
        return getMyBookings().stream()
            .filter(b -> ("BERLANGSUNG".equals(b.getStatus())
                || "DISETUJUI".equals(b.getStatus())
                || "MENUNGGU".equals(b.getStatus()))
                && isBookingNotExpired(b))
            .sorted(Comparator
                .comparing(BookingItem::getDate)
                .thenComparing(BookingItem::getStartTime))
            .collect(Collectors.toList());
    }

    public int getPendingMyBookingsCount() {
        return (int) getMyActiveBookings().stream()
            .filter(b -> "MENUNGGU".equals(b.getStatus()))
            .count();
    }

    public List<BookingItem> getFilteredMyBookings() {
        List<BookingItem> mine = getMyBookings();
        if ("AKTIF".equals(historyStatusFilter)) {
            return mine.stream()
                .filter(b -> "BERLANGSUNG".equals(b.getStatus())
                    || "DISETUJUI".equals(b.getStatus())
                    || "MENUNGGU".equals(b.getStatus()))
                .collect(Collectors.toList());
        }
        if ("SELESAI".equals(historyStatusFilter)) {
            return mine.stream()
                .filter(b -> "SELESAI".equals(b.getStatus())
                    || "DITOLAK".equals(b.getStatus())
                    || "DIBATALKAN".equals(b.getStatus()))
                .collect(Collectors.toList());
        }
        return mine;
    }

    public List<HourlySlotItem> getModalHourlySlots() {
        List<HourlySlotItem> slots = new ArrayList<>();
        if (selectedRoomForModal == null) return slots;

        if (selectedRoomForModal.isMaintenanceMode()) {
            for (int hour = 7; hour < 16; hour++) {
                String startStr = String.format("%02d:00", hour);
                String endStr = String.format("%02d:00", hour + 1);
                if ("KOSONG".equals(modalSlotStatusFilter)) continue;
                slots.add(new HourlySlotItem(startStr + " - " + endStr, startStr, endStr,
                    "Perbaikan", selectedRoomForModal.getMaintenanceReason(), true, true));
            }
            return slots;
        }

        String targetDate = getModalDateIsoString();

        List<BookingItem> roomDayBookings = SimrtRoomStore.getInstance().getBookingsByRoom(selectedRoomForModal.getId()).stream()
            .filter(b -> targetDate.equals(b.getDate()))
            .filter(b -> "DISETUJUI".equals(b.getStatus()) || "BERLANGSUNG".equals(b.getStatus()) || "MENUNGGU".equals(b.getStatus()))
            .collect(Collectors.toList());

        for (int hour = 7; hour < 16; hour++) {
            String startStr = String.format("%02d:00", hour);
            String endStr = String.format("%02d:00", hour + 1);
            String rangeLabel = startStr + " - " + endStr;

            LocalTime slotStart = LocalTime.of(hour, 0);
            LocalTime slotEnd = LocalTime.of(hour + 1, 0);

            BookingItem approvedMatch = null;
            int pendingSlotCount = 0;

            for (BookingItem b : roomDayBookings) {
                try {
                    LocalTime bStart = LocalTime.parse(b.getStartTime());
                    LocalTime bEnd = LocalTime.parse(b.getEndTime());
                    if (slotStart.isBefore(bEnd) && slotEnd.isAfter(bStart)) {
                        if ("DISETUJUI".equals(b.getStatus()) || "BERLANGSUNG".equals(b.getStatus())) {
                            approvedMatch = b;
                            break;
                        } else if ("MENUNGGU".equals(b.getStatus())) {
                            pendingSlotCount++;
                        }
                    }
                } catch (DateTimeParseException ignored) {
                }
            }

            boolean isOccupied = (approvedMatch != null);
            String borrower = isOccupied
                ? approvedMatch.getBorrowerName()
                : (pendingSlotCount > 0 ? pendingSlotCount + " Peminjam" : "—");
            String activity = isOccupied
                ? approvedMatch.getTitle() + " (Disetujui)"
                : (pendingSlotCount > 0 ? "Sudah dibooking (" + pendingSlotCount + " peminjam mengantre)" : "Kosong");

            if ("KOSONG".equals(modalSlotStatusFilter) && isOccupied) continue;
            if ("TERISI".equals(modalSlotStatusFilter) && !isOccupied) continue;

            slots.add(new HourlySlotItem(rangeLabel, startStr, endStr, borrower, activity, isOccupied, false));
        }

        return slots;
    }

    public List<DayScheduleCard> getScheduleCards() {
        SimrtRoomStore store = SimrtRoomStore.getInstance();
        List<BookingItem> all = store.getAllBookings();

        LocalDate baseDate = (scheduleStartDate != null) 
            ? LocalDate.parse(formatDateToIso(scheduleStartDate)) 
            : LocalDate.now();
        int totalDays = "HARIAN".equals(scheduleViewMode) ? 1 : ("BULANAN".equals(scheduleViewMode) ? 14 : 7);

        List<DayScheduleCard> cards = new ArrayList<>();
        for (int i = 0; i < totalDays; i++) {
            String dStr = baseDate.plusDays(i).toString();
            DayScheduleCard card = new DayScheduleCard(dStr);
            for (BookingItem b : all) {
                if ("DIBATALKAN".equals(b.getStatus()) || "DITOLAK".equals(b.getStatus())) continue;
                if (!b.getDate().equals(dStr)) continue;
                if (!"ALL".equals(scheduleRoomFilter) && !b.getRoomId().equals(scheduleRoomFilter)) continue;
                card.getItems().add(b);
            }
            cards.add(card);
        }
        return cards;
    }

    public String getRoleBadgeText() {
        if ("ADMIN".equals(currentUserRole)) return "Admin Umum / IT";
        return "Staf Peminjam";
    }

    // Standard Getters & Setters
    public String getCurrentUserName() { return currentUserName; }
    public String getCurrentUserRole() { return currentUserRole; }
    public String getActiveMenu() { return activeMenu; }
    public Date getFilterDate() { return filterDate; }
    public void setFilterDate(Date filterDate) { this.filterDate = filterDate; }
    public Date getFilterStartTime() { return filterStartTime; }
    public void setFilterStartTime(Date filterStartTime) { this.filterStartTime = filterStartTime; }
    public Date getFilterEndTime() { return filterEndTime; }
    public void setFilterEndTime(Date filterEndTime) { this.filterEndTime = filterEndTime; }
    public int getFilterMinCapacity() { return filterMinCapacity; }
    public void setFilterMinCapacity(int filterMinCapacity) { this.filterMinCapacity = filterMinCapacity; }
    public String getFilterBuilding() { return filterBuilding; }
    public void setFilterBuilding(String filterBuilding) { this.filterBuilding = filterBuilding; }
    public String getFormRoomId() { return formRoomId; }
    public void setFormRoomId(String formRoomId) { this.formRoomId = formRoomId; }
    public Date getFormDate() { return formDate; }
    public void setFormDate(Date formDate) { this.formDate = formDate; }
    public Date getFormStartTime() { return formStartTime; }
    public void setFormStartTime(Date formStartTime) { this.formStartTime = formStartTime; }
    public Date getFormEndTime() { return formEndTime; }
    public void setFormEndTime(Date formEndTime) { this.formEndTime = formEndTime; }
    public String getFormTitle() { return formTitle; }
    public void setFormTitle(String formTitle) { this.formTitle = formTitle; }
    public String getFormNote() { return formNote; }
    public void setFormNote(String formNote) { this.formNote = formNote; }
    public boolean isRoomScheduleModalOpen() { return roomScheduleModalOpen; }
    public RoomItem getSelectedRoomForModal() { return selectedRoomForModal; }
    public Date getModalSelectedDate() { return modalSelectedDate; }
    public void setModalSelectedDate(Date modalSelectedDate) { this.modalSelectedDate = modalSelectedDate; }
    public String getModalSlotStatusFilter() { return modalSlotStatusFilter; }
    public boolean isRescheduleModalOpen() { return rescheduleModalOpen; }
    public BookingItem getTargetRescheduleBooking() { return targetRescheduleBooking; }
    public Date getRescheduleDate() { return rescheduleDate; }
    public void setRescheduleDate(Date rescheduleDate) { this.rescheduleDate = rescheduleDate; }
    public Date getRescheduleStart() { return rescheduleStart; }
    public void setRescheduleStart(Date rescheduleStart) { this.rescheduleStart = rescheduleStart; }
    public Date getRescheduleEnd() { return rescheduleEnd; }
    public void setRescheduleEnd(Date rescheduleEnd) { this.rescheduleEnd = rescheduleEnd; }
    public boolean isNotificationModalOpen() { return notificationModalOpen; }
    public Date getScheduleStartDate() { return scheduleStartDate; }
    public void setScheduleStartDate(Date scheduleStartDate) { this.scheduleStartDate = scheduleStartDate; }
    public String getScheduleRoomFilter() { return scheduleRoomFilter; }
    public void setScheduleRoomFilter(String scheduleRoomFilter) { this.scheduleRoomFilter = scheduleRoomFilter; }
    public String getScheduleViewMode() { return scheduleViewMode; }
    public String getPersetujuanTab() { return persetujuanTab; }
    public String getHistoryStatusFilter() { return historyStatusFilter; }

    public boolean isRoomFormModalOpen() { return roomFormModalOpen; }
    public boolean isRoomEditMode() { return roomEditMode; }
    public String getAdminRoomName() { return adminRoomName; }
    public void setAdminRoomName(String adminRoomName) { this.adminRoomName = adminRoomName; }
    public String getAdminRoomBuilding() { return adminRoomBuilding; }
    public void setAdminRoomBuilding(String adminRoomBuilding) { this.adminRoomBuilding = adminRoomBuilding; }
    public String getAdminRoomFloor() { return adminRoomFloor; }
    public void setAdminRoomFloor(String adminRoomFloor) { this.adminRoomFloor = adminRoomFloor; }
    public int getAdminRoomCapacity() { return adminRoomCapacity; }
    public void setAdminRoomCapacity(int adminRoomCapacity) { this.adminRoomCapacity = adminRoomCapacity; }
    public boolean isMaintenanceModalOpen() { return maintenanceModalOpen; }
    public RoomItem getMaintenanceRoom() { return maintenanceRoom; }
    public String getMaintenanceReason() { return maintenanceReason; }
    public void setMaintenanceReason(String maintenanceReason) { this.maintenanceReason = maintenanceReason; }
    public boolean isBookingHistoryModalOpen() { return bookingHistoryModalOpen; }
    public BookingItem getSelectedHistoryBooking() { return selectedHistoryBooking; }
    public List<BookingHistoryItem> getSelectedBookingHistory() { return selectedBookingHistory; }

    public String getNewBuildingName() { return newBuildingName; }
    public void setNewBuildingName(String newBuildingName) { this.newBuildingName = newBuildingName; }
    public int getNewBuildingFloors() { return newBuildingFloors; }
    public void setNewBuildingFloors(int newBuildingFloors) { this.newBuildingFloors = newBuildingFloors; }
}
