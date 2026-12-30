package com.rs.simrt.vm;

import com.rs.simrt.model.BookingItem;
import com.rs.simrt.model.BookingHistoryItem;
import com.rs.simrt.model.BookingLogItem;
import com.rs.simrt.model.DashboardTrendItem;
import com.rs.simrt.model.DayScheduleCard;
import com.rs.simrt.model.HourlySlotItem;
import com.rs.simrt.model.NotificationItem;
import com.rs.simrt.model.RoomItem;
import com.rs.simrt.model.UsageReportRow;
import com.rs.simrt.model.UserItem;
import com.rs.simrt.service.ParafDirectoryService;
import com.rs.simrt.service.SimrtRoomStore;
import java.io.Serializable;
import java.text.SimpleDateFormat;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.YearMonth;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.Date;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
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
import org.zkoss.zul.Filedownload;
import org.zkoss.zul.Messagebox;

public class MainViewModel implements Serializable {

    private static final ZoneId APP_ZONE = ZoneId.of("Asia/Jakarta");

    private String currentUserName;
    private String currentUserNip;
    private String currentUserRole; // PEMINJAM, ADMIN
    private String activeMenu = "dashboard";
    private transient List<BookingItem> adminDashboardBookingsCache;
    private transient long adminDashboardBookingsCacheAt;

    // State Top Header
    private boolean profileMenuOpen = false;
    private boolean guideModalOpen = false;

    // Filter Pencarian Ruangan
    private Date filterDate;
    private Date filterStartTime;
    private Date filterEndTime;
    private String filterSession = "09:00 - 10:00";
    private String filterRoomId = "ALL";
    private String filterRoomLabel = "Semua Ruangan";

    // Form Pengajuan Peminjaman
    private String formRoomId;
    private Date formDate;
    private Date formStartTime;
    private Date formEndTime;
    private String selectedFormSession;
    private String selectedFormEndSession;
    private String formStartHour = "08";
    private String formStartMinute = "00";
    private String formDurationHour = "1";
    private String formDurationMinute = "00";
    private String peminjamRoomTab = "avail";
    private int usedPageIndex = 0;
    private final int usedPageSize = 10;
    private boolean onlyAvailableRooms = false;
    private String peminjamToastMessage;
    private String newUnitName;
    private String selectedFormUnit;
    private String roomSearchQuery;
    private String filterBookingStatus = "ALL";
    private String adminMasterTab = "ruangan";
    private String monitoringCategoryTab = "ALL";
    private String monitoringSearchQuery;
    private String monitoringRoleFilter = "ALL";
    private String monitoringStatusFilter = "ALL";
    private String monitoringDateFilter = "ALL";
    private boolean logDetailModalOpen = false;
    private BookingLogItem selectedLogDetail;
    private String formTitle;
    private String formNote;
    private String formErrorField;
    private String formErrorMessage;
    private boolean bookingConfirmModalOpen = false;
    private boolean logoutConfirmModalOpen = false;
    private boolean customConfirmOpen = false;
    private String customConfirmTitle = "";
    private String customConfirmMessage = "";
    private String customConfirmActionLabel = "Ya, Lanjutkan";
    private boolean customConfirmDanger = false;
    private transient Runnable pendingConfirmAction;

    // Pop-up Daftar Penggunaan Ruangan (Per Sesi 07:00 - 16:00)
    private boolean roomScheduleModalOpen = false;
    private RoomItem selectedRoomForModal;
    private Date modalSelectedDate = new Date();
    private String modalSlotStatusFilter = "SEMUA";

    // Pop-up Pusat Notifikasi
    private boolean notificationModalOpen = false;
    private List<NotificationItem> roleNotifications = new ArrayList<>();

    // Filter Halaman Jadwal (Admin)
    private Date scheduleStartDate;
    private String scheduleRoomFilter = "ALL";
    private String scheduleUnitFilter = "ALL";
    private String scheduleViewMode = "MINGGUAN";

    private Date usageReportStartDate;
    private Date usageReportEndDate;
    private List<UsageReportRow> roomUsageRows = new ArrayList<>();
    private List<UsageReportRow> unitUsageRows = new ArrayList<>();
    private String usageReportError;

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
    private transient List<BookingLogItem> bookingLogs = new ArrayList<>();
    private boolean bookingLogsLoading;
    private String bookingLogsLoadError;

    // Pop-up Buat Undangan Rapat (Peminjam)
    private boolean invitationModalOpen = false;
    private BookingItem invitationBooking;
    private String invitationTemplate = "resmi";
    private String invitationSignerPin = "";
    private String invitationSignerTitle = "";
    private String invitationSignerName = "";
    private String invitationSearchQuery = "";
    private Set<String> selectedInvitationNips = new LinkedHashSet<>();

    @Init
    public void init() {
        Session sess = Sessions.getCurrent();
        Object nameObj = sess.getAttribute("userName");
        Object nipObj = sess.getAttribute("userNip");
        Object roleObj = sess.getAttribute("userRole");

        if (nameObj == null || nipObj == null || roleObj == null) {
            Executions.sendRedirect("/login.zul");
            return;
        }

        this.currentUserName = nameObj.toString();
        this.currentUserNip = nipObj.toString();
        this.currentUserRole = roleObj.toString();
        refreshRoleNotifications();

        this.activeMenu = "dashboard";
        this.profileMenuOpen = false;
        this.guideModalOpen = false;

        this.filterDate = new Date();
        this.filterSession = "09:00 - 10:00";
        this.filterRoomId = "ALL";
        this.filterRoomLabel = "Semua Ruangan";
        this.filterStartTime = parseTime("09:00");
        this.filterEndTime = parseTime("10:00");

        List<RoomItem> dbRooms = SimrtRoomStore.getInstance().getAllRooms().stream()
            .filter(room -> !room.isMaintenanceMode()).collect(Collectors.toList());
        this.formRoomId = dbRooms.isEmpty() ? null : dbRooms.get(0).getId();

        // H+1 dari sekarang menggunakan zona waktu aplikasi
        LocalDate nextDay = LocalDate.now(APP_ZONE).plusDays(1);
        this.formDate = Date.from(nextDay.atStartOfDay(APP_ZONE).toInstant());
        this.selectedFormSession = "10:00 - 11:00";
        this.formStartHour = "08";
        this.formStartMinute = "00";
        this.formDurationHour = "1";
        this.formDurationMinute = "00";
        syncDefaultStartTimeForFormDate();

        this.scheduleStartDate = new Date();
        this.modalSelectedDate = new Date();
        LocalDate today = LocalDate.now(APP_ZONE);
        this.usageReportStartDate = Date.from(today.withDayOfMonth(1).atStartOfDay(APP_ZONE).toInstant());
        this.usageReportEndDate = Date.from(today.atStartOfDay(APP_ZONE).toInstant());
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

    private String resolveRoomLabel(String roomId) {
        if (roomId == null || roomId.trim().isEmpty() || "ALL".equals(roomId)) {
            return "Semua Ruangan";
        }
        return SimrtRoomStore.getInstance().getAllRooms().stream()
            .filter(r -> roomId.equals(r.getId()))
            .map(RoomItem::getName)
            .findFirst()
            .orElse("Semua Ruangan");
    }

    // ==================== HELPER KONFIRMASI DIALOG ====================

    private void confirmAction(String title, String message, Runnable onConfirmed) {
        this.customConfirmTitle = title == null ? "Konfirmasi" : title;
        this.customConfirmMessage = message == null ? "" : message;
        String lower = this.customConfirmTitle.toLowerCase();
        this.customConfirmDanger = lower.contains("batal") || lower.contains("hapus") || lower.contains("keluar");
        if (lower.contains("batal")) {
            this.customConfirmActionLabel = "Ya, Batalkan";
        } else if (lower.contains("hapus")) {
            this.customConfirmActionLabel = "Ya, Hapus";
        } else if (lower.contains("keluar")) {
            this.customConfirmActionLabel = "Keluar";
        } else {
            this.customConfirmActionLabel = "Ya, Lanjutkan";
        }
        this.pendingConfirmAction = onConfirmed;
        this.customConfirmOpen = true;
        notifyProps(
            "customConfirmOpen",
            "customConfirmTitle",
            "customConfirmMessage",
            "customConfirmActionLabel",
            "customConfirmDanger"
        );
    }

    @Command
    @NotifyChange({"customConfirmOpen"})
    public void closeCustomConfirm() {
        this.customConfirmOpen = false;
        this.pendingConfirmAction = null;
    }

    @Command
    @NotifyChange({"customConfirmOpen"})
    public void executeCustomConfirm() {
        Runnable action = this.pendingConfirmAction;
        this.customConfirmOpen = false;
        this.pendingConfirmAction = null;
        if (action != null) {
            action.run();
        }
    }

    public boolean isCustomConfirmOpen() { return customConfirmOpen; }
    public String getCustomConfirmTitle() { return customConfirmTitle; }
    public String getCustomConfirmMessage() { return customConfirmMessage; }
    public String getCustomConfirmActionLabel() { return customConfirmActionLabel; }
    public boolean isCustomConfirmDanger() { return customConfirmDanger; }

    private void notifyProps(String... properties) {
        for (String prop : properties) {
            BindUtils.postNotifyChange(null, null, this, prop);
        }
    }

    // ==================== NAVIGASI & SESI ====================

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "profileMenuOpen", "selectedFormRoom", "bookingLogsLoading", "bookingLogsLoadError", "roomUsageRows", "unitUsageRows", "usageReportError"})
    public void switchMenu(@BindingParam("menu") String menu) {
        String requestedMenu = (menu == null || menu.trim().isEmpty()) ? "dashboard" : menu;
        if (("laporan".equals(requestedMenu) || "jadwal".equals(requestedMenu)) && !"ADMIN".equals(currentUserRole)) {
            requestedMenu = "dashboard";
        }
        boolean wasMonitoring = "monitoring".equals(activeMenu);
        this.activeMenu = "persetujuan".equals(requestedMenu) ? "monitoring" : requestedMenu;
        invalidateAdminDashboardBookings();
        if ("laporan".equals(activeMenu)) loadUsageReports();
        if ("ADMIN".equals(currentUserRole) && "monitoring".equals(activeMenu) && !wasMonitoring) {
            bookingLogs = new ArrayList<>();
            bookingLogsLoading = true;
            bookingLogsLoadError = null;
        }
        this.profileMenuOpen = false;
        Clients.evalJavaScript("window.scrollTo(0, 0);");
    }

    @Command
    @NotifyChange({"totalRoomCount", "adminCurrentBookings", "adminNextBooking", "adminDashboardRooms", "adminTodayScheduleCount", "completedTodayCount", "weeklyBookingTrend", "mostUsedRoomNameThisMonth", "mostUsedRoomCountThisMonth", "currentDashboardTimeLabel", "adminAvailableRoomCount", "adminOccupiedRoomCount", "adminScheduledRoomCount", "adminMaintenanceRoomCount"})
    public void refreshAdminDashboard() {
        invalidateAdminDashboardBookings();
    }

    @Command
    @NotifyChange({"myBookings", "myActiveBookings", "pendingMyBookingsCount", "ongoingBooking", "upcomingBooking", "availableRoomsNow", "currentRealtimeWindowLabel"})
    public void refreshDashboard() {
        SimrtRoomStore.getInstance().syncExpiredBookings();
    }

    @Command
    @NotifyChange({"filteredMyBookings", "myActiveBookings", "pendingMyBookingsCount"})
    public void refreshMyBookings() {
        SimrtRoomStore.getInstance().syncExpiredBookings();
    }

    @Command
    public void refreshActivePage() {
        SimrtRoomStore.getInstance().syncExpiredBookings();
        invalidateAdminDashboardBookings();
        refreshRoleNotifications();

        if (roomScheduleModalOpen) {
            notifyProps("modalHourlySlots", "hasAvailableModalSlots");
        } else if (!roomFormModalOpen && !maintenanceModalOpen
                && !bookingHistoryModalOpen && !logDetailModalOpen
                && !notificationModalOpen && !guideModalOpen) {
            refreshActivePageBindings();
        }

        notifyProps("roleNotifications", "unreadNotificationCount");
        Clients.evalJavaScript("if (window.SIMRTPullRefresh) window.SIMRTPullRefresh.finish();");
    }

    @Command
    @NotifyChange({"roleNotifications", "unreadNotificationCount"})
    public void refreshNotifications() {
        refreshRoleNotifications();
    }

    private void refreshActivePageBindings() {
        if ("ADMIN".equals(currentUserRole)) {
            switch (activeMenu) {
                case "ruangan":
                    notifyProps("allRooms");
                    break;
                case "master_data":
                    notifyProps("allUsers");
                    break;
                case "jadwal":
                    notifyProps("allRooms", "scheduleCards", "scheduleUnits");
                    break;
                case "laporan":
                    loadUsageReports();
                    notifyProps("roomUsageRows", "unitUsageRows", "usageReportError", "usageReportBookingCount", "usageReportTotalMinutes", "usageReportTotalHoursLabel");
                    break;
                case "monitoring":
                case "persetujuan":
                    loadBookingLogs();
                    notifyProps("allBookingLogs", "filteredBookingLogs",
                        "monitoringCountAll", "monitoringCountBooking", "monitoringCountMaster",
                        "monitoringCountAccess", "monitoringCountSystem",
                        "bookingLogsLoading", "bookingLogsLoadError");
                    break;
                default:
                    notifyProps("totalRoomCount", "adminCurrentBookings", "adminNextBooking",
                        "adminDashboardRooms", "adminTodayScheduleCount", "completedTodayCount",
                        "weeklyBookingTrend", "mostUsedRoomNameThisMonth",
                        "mostUsedRoomCountThisMonth", "currentDashboardTimeLabel");
                    break;
            }
            return;
        }

        switch (activeMenu) {
            case "ruangan":
                notifyProps("filteredRooms", "sortedFilteredRooms", "groupedMobileRooms", "usedBookingsForFilterDate",
                    "pagedUsedBookings", "usedTotalCount", "usedPageNumber", "usedRangeLabel",
                    "canUsedPrev", "canUsedNext", "usedPageNumbers");
                break;
            case "pengajuan_saya":
                notifyProps("filteredMyBookings", "myActiveBookings", "pendingMyBookingsCount");
                break;
            case "ajukan":
                notifyProps("selectedRoomDayBookings", "formattedFormDate", "availableStartHours",
                    "computedTimeSummary", "timeConflictWarning");
                break;
            case "dashboard":
                notifyProps("myBookings", "myActiveBookings", "pendingMyBookingsCount",
                    "ongoingBooking", "upcomingBooking", "availableRoomsNow",
                    "currentRealtimeWindowLabel");
                break;
            default:
                break;
        }
    }

    @Command
    @NotifyChange({"profileMenuOpen"})
    public void toggleProfileMenu() {
        this.profileMenuOpen = !this.profileMenuOpen;
    }

    @Command
    @NotifyChange({"profileMenuOpen"})
    public void closeProfileMenu() {
        this.profileMenuOpen = false;
    }

    @Command
    @NotifyChange({"guideModalOpen", "profileMenuOpen"})
    public void openGuideModal() {
        this.profileMenuOpen = false;
        this.guideModalOpen = true;
    }

    @Command
    @NotifyChange({"guideModalOpen"})
    public void closeGuideModal() {
        this.guideModalOpen = false;
    }

    @Command
    @NotifyChange({"profileMenuOpen", "logoutConfirmModalOpen"})
    public void logout() {
        this.profileMenuOpen = false;
        this.logoutConfirmModalOpen = true;
    }

    @Command
    @NotifyChange({"logoutConfirmModalOpen"})
    public void closeLogoutConfirmModal() {
        this.logoutConfirmModalOpen = false;
    }

    @Command
    public void confirmLogout() {
        this.logoutConfirmModalOpen = false;
        Sessions.getCurrent().invalidate();
        Executions.sendRedirect("/login.zul");
    }

    public boolean isLogoutConfirmModalOpen() {
        return logoutConfirmModalOpen;
    }

    // ==================== COMMAND NOTIFIKASI ====================

    @Command
    @NotifyChange({"notificationModalOpen", "roleNotifications", "unreadNotificationCount", "profileMenuOpen"})
    public void openNotificationModal() {
        this.profileMenuOpen = false;
        refreshRoleNotifications();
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
        SimrtRoomStore.getInstance().markAllNotificationsRead(currentUserNip, currentUserRole);
        refreshRoleNotifications();
        Clients.showNotification("Semua notifikasi ditandai sudah dibaca.", "info", null, "top_center", 1800);
    }

    // ==================== COMMAND PEMINJAM ====================

    @Command
    @NotifyChange({"filteredRooms", "sortedFilteredRooms", "groupedMobileRooms", "usedBookingsForFilterDate",
        "pagedUsedBookings", "usedTotalCount", "usedPageNumber", "usedRangeLabel",
        "canUsedPrev", "canUsedNext", "usedPageNumbers", "ongoingBooking", "upcomingBooking"})
    public void applyRoomFilter() {
        if (filterDate == null || filterSession == null || !getSessionOptions().contains(filterSession)) {
            Clients.showNotification("Pilih tanggal dan sesi terlebih dahulu.", "warning", null, "top_center", 2800);
            return;
        }
        this.usedPageIndex = 0;
        Clients.showNotification("Daftar ruangan diperbarui.", "info", null, "top_center", 1800);
    }

    @Command
    @NotifyChange({"filterDate", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms", "usedBookingsForFilterDate",
        "pagedUsedBookings", "usedTotalCount", "usedPageNumber", "usedRangeLabel",
        "canUsedPrev", "canUsedNext", "usedPageNumbers", "formattedFilterDate"})
    public void applyRoomFilters() {
        if ("avail".equals(this.peminjamRoomTab) && this.filterDate == null) {
            this.filterDate = new Date();
        }
        this.filterRoomId = (this.filterRoomId == null || this.filterRoomId.trim().isEmpty())
            ? "ALL" : this.filterRoomId;
        this.filterRoomLabel = resolveRoomLabel(this.filterRoomId);
        this.usedPageIndex = 0;
    }

    @Command
    @NotifyChange({"roomSearchQuery", "filterDate", "filterRoomId", "filterRoomLabel",
        "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms", "usedBookingsForFilterDate",
        "pagedUsedBookings", "usedTotalCount", "usedPageNumber", "usedRangeLabel",
        "canUsedPrev", "canUsedNext", "usedPageNumbers", "formattedFilterDate"})
    public void resetRoomFilters() {
        this.roomSearchQuery = "";
        this.filterDate = "used".equals(this.peminjamRoomTab) ? null : new Date();
        this.filterRoomId = "ALL";
        this.filterRoomLabel = "Semua Ruangan";
        this.usedPageIndex = 0;
    }

    @Command
    @NotifyChange({"filteredRooms", "sortedFilteredRooms", "groupedMobileRooms", "availableRoomsNow", "formattedFilterDate",
        "usedBookingsForFilterDate", "pagedUsedBookings", "usedTotalCount",
        "usedPageNumber", "usedRangeLabel", "canUsedPrev", "canUsedNext", "usedPageNumbers"})
    public void refreshRooms() {
    }

    @Command
    @NotifyChange({"filterRoomId", "filterRoomLabel", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms",
        "usedBookingsForFilterDate", "pagedUsedBookings", "usedTotalCount",
        "usedPageNumber", "usedRangeLabel", "canUsedPrev", "canUsedNext", "usedPageNumbers"})
    public void selectFilterRoom(@BindingParam("roomId") String roomId,
                                 @BindingParam("label") String label) {
        this.filterRoomId = (roomId == null || roomId.trim().isEmpty()) ? "ALL" : roomId;
        this.filterRoomLabel = (label != null && !label.trim().isEmpty())
            ? label.trim()
            : resolveRoomLabel(this.filterRoomId);
        this.usedPageIndex = 0;
    }

    @Command
    @NotifyChange({"roomScheduleModalOpen", "selectedRoomForModal", "modalSelectedDate", "modalHourlySlots", "hasAvailableModalSlots"})
    public void openRoomScheduleModal(@BindingParam("room") RoomItem room) {
        if (room == null) return;
        this.selectedRoomForModal = room;
        this.modalSelectedDate = this.filterDate != null ? this.filterDate : new Date();
        this.roomScheduleModalOpen = true;
    }

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "formRoomId", "selectedFormRoom", "formDate", "formStartHour", "formStartMinute", "formDurationHour", "formDurationMinute", "formDurationPreset", "formStartTime", "formEndTime", "availableStartHours", "selectedRoomDayBookings", "formattedFormDate", "computedTimeSummary", "timeConflictWarning", "roomScheduleModalOpen", "profileMenuOpen"})
    public void bookRoomFromCard(@BindingParam("room") RoomItem room) {
        if (room == null) return;
        if (SimrtRoomStore.getInstance().isRoomUnderMaintenance(room.getId())) {
            Clients.showNotification("Ruangan sedang ditutup sementara.", "warning", null, "top_center", 2500);
            return;
        }
        this.roomScheduleModalOpen = false;
        this.profileMenuOpen = false;
        this.formRoomId = room.getId();
        this.formDate = this.filterDate != null ? this.filterDate : new Date();
        this.formDurationHour = "1";
        this.formDurationMinute = "00";
        syncDefaultStartTimeForFormDate();
        clearFormErrorState();
        this.activeMenu = "ajukan";
    }

    @Command
    @NotifyChange({"selectedFormRoom", "formDate", "formStartHour", "formStartMinute", "availableStartHours", "selectedRoomDayBookings", "formattedFormDate", "computedTimeSummary", "timeConflictWarning", "formErrorMessage", "roomFieldError", "dateFieldError", "timeFieldError", "unitFieldError", "titleFieldError", "noteFieldError"})
    public void onFormScheduleChange() {
        syncDefaultStartTimeForFormDate();
        clearFormErrorState();
    }

    @Command
    @NotifyChange({"formStartHour", "formStartMinute", "formDurationHour", "formDurationMinute", "formDurationPreset", "formStartTime", "formEndTime", "computedTimeSummary", "timeConflictWarning", "formErrorMessage", "timeFieldError"})
    public void onTimeSelectionChange() {
        normalizeMinutes();
        LocalTime start = getComputedStartTime();
        LocalTime end = getComputedEndTime();
        if (start != null) this.formStartTime = parseTime(start.format(DateTimeFormatter.ofPattern("HH:mm")));
        if (end != null) this.formEndTime = parseTime(end.format(DateTimeFormatter.ofPattern("HH:mm")));
        if ("start".equals(formErrorField) || "end".equals(formErrorField)) {
            clearFormErrorState();
        }
    }

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "formRoomId", "selectedFormRoom", "formDate", "formStartHour", "formStartMinute", "formDurationHour", "formDurationMinute", "formDurationPreset", "formStartTime", "formEndTime", "availableStartHours", "selectedRoomDayBookings", "formattedFormDate", "computedTimeSummary", "timeConflictWarning", "roomScheduleModalOpen", "profileMenuOpen"})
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
        this.formDurationHour = "1";
        this.formDurationMinute = "00";
        syncDefaultStartTimeForFormDate();
        clearFormErrorState();
        this.activeMenu = "ajukan";
    }

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "formRoomId", "selectedFormRoom", "formDate", "formStartHour", "formStartMinute", "formDurationHour", "formDurationMinute", "formDurationPreset", "formStartTime", "formEndTime", "availableStartHours", "selectedRoomDayBookings", "formattedFormDate", "computedTimeSummary", "timeConflictWarning", "roomScheduleModalOpen", "profileMenuOpen"})
    public void openQuickBookAvailableSlot() {
        if (selectedRoomForModal == null) return;

        HourlySlotItem nextAvailableSlot = getModalHourlySlots().stream()
            .filter(HourlySlotItem::isSelectable)
            .findFirst()
            .orElse(null);
        if (nextAvailableSlot == null) {
            Clients.showNotification("Tidak ada sesi tersedia pada tanggal dan filter ini.", "warning", null, "top_center", 2500);
            return;
        }
        openQuickBookSlot(nextAvailableSlot);
    }

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "formRoomId", "selectedFormRoom", "formDate", "formStartHour", "formStartMinute", "formDurationHour", "formDurationMinute", "formDurationPreset", "formStartTime", "formEndTime", "availableStartHours", "selectedRoomDayBookings", "formattedFormDate", "computedTimeSummary", "timeConflictWarning", "roomScheduleModalOpen", "profileMenuOpen"})
    public void openQuickBookNow(@BindingParam("roomId") String roomId) {
        if (SimrtRoomStore.getInstance().isRoomUnderMaintenance(roomId)) {
            Clients.showNotification("Ruangan sedang ditutup sementara.", "warning", null, "top_center", 2500);
            return;
        }
        this.roomScheduleModalOpen = false;
        this.profileMenuOpen = false;
        this.formRoomId = roomId;
        this.formDate = Date.from(LocalDate.now(APP_ZONE).atStartOfDay(APP_ZONE).toInstant());
        this.formDurationHour = "1";
        this.formDurationMinute = "00";
        syncDefaultStartTimeForFormDate();
        clearFormErrorState();
        this.activeMenu = "ajukan";
    }

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "formRoomId", "selectedFormRoom", "formDate", "formStartHour", "formStartMinute", "formDurationHour", "formDurationMinute", "formDurationPreset", "formStartTime", "formEndTime", "availableStartHours", "selectedRoomDayBookings", "formattedFormDate", "computedTimeSummary", "timeConflictWarning", "roomScheduleModalOpen", "profileMenuOpen"})
    public void openQuickBookSession(@BindingParam("room") RoomItem room) {
        if (room == null || room.getNextSessionStart() == null || room.getNextSessionEnd() == null) return;
        if (SimrtRoomStore.getInstance().isRoomUnderMaintenance(room.getId())) {
            Clients.showNotification("Ruangan sedang ditutup sementara.", "warning", null, "top_center", 2500);
            return;
        }
        this.roomScheduleModalOpen = false;
        this.profileMenuOpen = false;
        this.formRoomId = room.getId();
        this.formDate = Date.from(LocalDate.now(APP_ZONE).atStartOfDay(APP_ZONE).toInstant());
        LocalTime start = LocalTime.parse(room.getNextSessionStart());
        LocalTime end = LocalTime.parse(room.getNextSessionEnd());
        long diffMin = Math.max(15, Duration.between(start, end).toMinutes());
        this.formStartHour = String.format("%02d", start.getHour());
        this.formStartMinute = String.format("%02d", start.getMinute());
        this.formDurationHour = String.valueOf(diffMin / 60);
        this.formDurationMinute = String.format("%02d", diffMin % 60);
        this.formStartTime = parseTime(room.getNextSessionStart());
        this.formEndTime = parseTime(room.getNextSessionEnd());
        this.selectedFormSession = room.getNextSessionStart() + " - " + room.getNextSessionEnd();
        clearFormErrorState();
        this.activeMenu = "ajukan";
    }

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "formRoomId", "selectedFormRoom", "formDate", "formStartHour", "formStartMinute", "formDurationHour", "formDurationMinute", "formDurationPreset", "formStartTime", "formEndTime", "availableStartHours", "selectedRoomDayBookings", "formattedFormDate", "computedTimeSummary", "timeConflictWarning", "roomScheduleModalOpen", "profileMenuOpen"})
    public void openQuickBookSlot(@BindingParam("slot") HourlySlotItem slot) {
        if (selectedRoomForModal == null || slot == null
                || slot.getStartTime() == null || slot.getEndTime() == null) return;

        SimrtRoomStore store = SimrtRoomStore.getInstance();
        String roomId = selectedRoomForModal.getId();
        String targetDate = getModalDateIsoString();
        String rangeLabel = slot.getStartTime() + " - " + slot.getEndTime();

        if (store.isRoomUnderMaintenance(roomId)) {
            Clients.showNotification(
                "Ruangan sedang ditutup sementara untuk perbaikan. Silakan pilih ruangan lain.",
                "warning", null, "top_center", 2800);
            return;
        }

        if (isPastSession(targetDate, slot.getStartTime())) {
            notifyProps("modalHourlySlots", "hasAvailableModalSlots");
            Clients.showNotification(
                "Waktu sesi " + rangeLabel + " sudah lewat. Silakan pilih sesi lain yang tersedia.",
                "warning", null, "top_center", 3000);
            return;
        }

        boolean slotIsAvailable = getModalHourlySlots().stream()
            .anyMatch(currentSlot -> slot.getStartTime().equals(currentSlot.getStartTime())
                && slot.getEndTime().equals(currentSlot.getEndTime())
                && currentSlot.isSelectable());

        if (store.hasApprovedRoomConflict(roomId, targetDate, slot.getStartTime(), slot.getEndTime(), null)
                || !slotIsAvailable) {
            notifyProps("modalHourlySlots", "hasAvailableModalSlots");
            Clients.showNotification(
                "Sesi " + rangeLabel + " sudah dipinjam. Silakan cari dan pilih sesi lain yang masih kosong.",
                "warning", null, "top_center", 3000);
            return;
        }

        this.roomScheduleModalOpen = false;
        this.profileMenuOpen = false;
        this.formRoomId = roomId;
        this.formDate = this.modalSelectedDate;
        LocalTime start = LocalTime.parse(slot.getStartTime());
        LocalTime end = LocalTime.parse(slot.getEndTime());
        long diffMin = Math.max(15, Duration.between(start, end).toMinutes());
        this.formStartHour = String.format("%02d", start.getHour());
        this.formStartMinute = String.format("%02d", start.getMinute());
        this.formDurationHour = String.valueOf(diffMin / 60);
        this.formDurationMinute = String.format("%02d", diffMin % 60);
        this.formStartTime = parseTime(slot.getStartTime());
        this.formEndTime = parseTime(slot.getEndTime());
        this.selectedFormSession = rangeLabel;
        clearFormErrorState();
        this.activeMenu = "ajukan";
    }

    @Command
    @NotifyChange({"roomScheduleModalOpen", "selectedRoomForModal", "modalSelectedDate", "modalSlotStatusFilter", "modalHourlySlots", "hasAvailableModalSlots"})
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
    @NotifyChange({"modalSlotStatusFilter", "modalHourlySlots", "hasAvailableModalSlots"})
    public void setModalSlotStatus(@BindingParam("status") String status) {
        this.modalSlotStatusFilter = status;
    }

    @Command
    @NotifyChange({"modalSelectedDate", "modalHourlySlots", "hasAvailableModalSlots"})
    public void setModalToday() {
        this.modalSelectedDate = new Date();
    }

    @Command
    @NotifyChange({"modalSelectedDate", "modalHourlySlots", "hasAvailableModalSlots"})
    public void refreshModalSchedules() {
        if (this.modalSelectedDate == null) {
            this.modalSelectedDate = new Date();
        }
    }

    private String getModalDateIsoString() {
        return formatDateToIso(modalSelectedDate);
    }

    public boolean isBookingConfirmModalOpen() { return bookingConfirmModalOpen; }

    @Command
    @NotifyChange({"bookingConfirmModalOpen", "formErrorMessage", "roomFieldError", "dateFieldError", "timeFieldError", "unitFieldError", "titleFieldError", "noteFieldError", "timeConflictWarning", "computedTimeSummary"})
    public void requestSubmitBooking() {
        clearFormErrorState();
        normalizeMinutes();
        if (formRoomId == null || formRoomId.trim().isEmpty()) {
            setFormError("room", "Pilih ruangan terlebih dahulu.");
            return;
        }
        if (formDate == null) {
            setFormError("date", "Pilih tanggal peminjaman.");
            return;
        }
        String warning = getTimeConflictWarning();
        if (warning != null && !warning.isEmpty()) {
            setFormError("start", warning);
            return;
        }
        if (selectedFormUnit == null || selectedFormUnit.trim().isEmpty()) {
            setFormError("unit", "Pilih unit terlebih dahulu.");
            return;
        }
        if (formTitle == null || formTitle.trim().isEmpty()) {
            setFormError("title", "Nama kegiatan wajib diisi.");
            return;
        }
        this.bookingConfirmModalOpen = true;
    }

    @Command
    @NotifyChange({"bookingConfirmModalOpen"})
    public void closeBookingConfirmModal() {
        this.bookingConfirmModalOpen = false;
    }

    @Command
    @NotifyChange({"bookingConfirmModalOpen", "activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "formTitle", "formNote", "formErrorMessage", "roomFieldError", "dateFieldError", "timeFieldError", "unitFieldError", "titleFieldError", "noteFieldError", "myBookings", "myActiveBookings", "pendingMyBookingsCount", "filteredMyBookings", "ongoingBooking", "upcomingBooking", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms", "usedBookingsForFilterDate", "pagedUsedBookings", "usedTotalCount", "usedPageNumber", "usedRangeLabel", "canUsedPrev", "canUsedNext", "usedPageNumbers", "availableRoomsNow", "currentRealtimeWindowLabel", "scheduleCards", "modalHourlySlots", "roleNotifications", "unreadNotificationCount", "selectedRoomDayBookings"})
    public void submitBooking() {
        this.bookingConfirmModalOpen = false;
        clearFormErrorState();
        normalizeMinutes();

        if (formRoomId == null || formRoomId.trim().isEmpty()) {
            setFormError("room", "Pilih ruangan terlebih dahulu.");
            return;
        }
        if (formDate == null) {
            setFormError("date", "Pilih tanggal peminjaman.");
            return;
        }
        String warning = getTimeConflictWarning();
        if (warning != null && !warning.isEmpty()) {
            setFormError("start", warning);
            return;
        }
        if (selectedFormUnit == null || selectedFormUnit.trim().isEmpty()) {
            setFormError("unit", "Pilih unit terlebih dahulu.");
            return;
        }
        if (formTitle == null || formTitle.trim().isEmpty()) {
            setFormError("title", "Nama kegiatan wajib diisi.");
            return;
        }

        LocalTime start = getComputedStartTime();
        LocalTime end = getComputedEndTime();
        String cleanDate = formatDateToIso(formDate);
        String cleanStart = start.format(DateTimeFormatter.ofPattern("HH:mm"));
        String cleanEnd = end.format(DateTimeFormatter.ofPattern("HH:mm"));

        SimrtRoomStore store = SimrtRoomStore.getInstance();
        RoomItem room = store.getAllRooms().stream()
            .filter(r -> r.getId().equals(formRoomId))
            .findFirst().orElse(null);

        if (room == null) {
            setFormError("room", "Ruangan tidak ditemukan. Pilih ruangan lain.");
            return;
        }

        if (store.hasApprovedRoomConflict(formRoomId, cleanDate, cleanStart, cleanEnd, null)) {
            setFormError("start", "Ruangan sudah dipinjam pada rentang waktu tersebut. Pilih waktu lain.");
            return;
        }

        String id = "BK-" + (System.currentTimeMillis() % 1000000);
        String unitOrBorrower = selectedFormUnit.trim();
        String safeNote = (formNote != null) ? formNote.trim() : "";
        BookingItem newBooking = new BookingItem(
            id, room.getId(), room.getName(), currentUserNip, unitOrBorrower,
            formTitle.trim(), cleanDate, cleanStart, cleanEnd,
            "RUTIN", "DISETUJUI", safeNote
        );
        if (!store.addBooking(newBooking, currentUserNip, unitOrBorrower, currentUserRole)) {
            setFormError("start", "Jadwal sudah diambil atau ruangan sedang ditutup. Pilih waktu lain.");
            return;
        }

        refreshRoleNotifications();
        this.formTitle = "";
        this.formNote = "";
        this.activeMenu = "pengajuan_saya";
        Clients.showNotification("Peminjaman ruangan berhasil dijadwalkan.", "info", null, "top_center", 3200);
    }

    private void setFormError(String field, String message) {
        this.formErrorField = field;
        this.formErrorMessage = message;
        notifyProps("formErrorMessage", "roomFieldError", "dateFieldError", "timeFieldError", "unitFieldError", "titleFieldError", "noteFieldError");
    }

    private void clearFormErrorState() {
        this.formErrorField = null;
        this.formErrorMessage = null;
    }

    @Command
    @NotifyChange({"formErrorMessage", "roomFieldError", "dateFieldError", "timeFieldError", "unitFieldError", "titleFieldError", "noteFieldError", "availableStartSessions", "availableEndSessions"})
    public void clearFormError(@BindingParam("field") String field) {
        if (field == null || field.equals(formErrorField)) clearFormErrorState();
    }

    public boolean isRoomFieldError() { return "room".equals(formErrorField); }
    public boolean isDateFieldError() { return "date".equals(formErrorField); }
    public boolean isTimeFieldError() { return "start".equals(formErrorField) || "end".equals(formErrorField); }
    public boolean isUnitFieldError() { return "unit".equals(formErrorField); }
    public boolean isTitleFieldError() { return "title".equals(formErrorField); }
    public boolean isNoteFieldError() { return "note".equals(formErrorField); }

    public String getFormErrorMessage() { return formErrorMessage; }

    // ==================== LOGIKA WAKTU FLEKSIBEL (JAM + MENIT + DURASI) ====================

    private void syncDefaultStartTimeForFormDate() {
        LocalDate today = LocalDate.now(APP_ZONE);
        LocalDate selectedDate = formDate != null ? LocalDate.parse(formatDateToIso(formDate)) : today;
        if (selectedDate.isEqual(today)) {
            LocalTime now = LocalTime.now(APP_ZONE);
            int nextMin = ((now.getMinute() / 5) + 1) * 5;
            int nextHour = now.getHour();
            if (nextMin >= 60) {
                nextMin = 0;
                nextHour++;
            }
            if (nextHour < 7) {
                nextHour = 7;
                nextMin = 0;
            } else if (nextHour >= 17) {
                nextHour = 16;
                nextMin = 55;
            }
            this.formStartHour = String.format("%02d", nextHour);
            this.formStartMinute = String.format("%02d", nextMin);
        } else {
            this.formStartHour = "08";
            this.formStartMinute = "00";
        }
        LocalTime start = getComputedStartTime();
        LocalTime end = getComputedEndTime();
        if (start != null) this.formStartTime = parseTime(start.format(DateTimeFormatter.ofPattern("HH:mm")));
        if (end != null) this.formEndTime = parseTime(end.format(DateTimeFormatter.ofPattern("HH:mm")));
    }

    private void normalizeMinutes() {
        int sMin = parseMinuteValue(formStartMinute);
        if (sMin >= 0) this.formStartMinute = String.format("%02d", sMin);
        int dMin = parseMinuteValue(formDurationMinute);
        if (dMin >= 0) this.formDurationMinute = String.format("%02d", dMin);
    }

    private int parseMinuteValue(String val) {
        if (val == null || val.trim().isEmpty()) return -1;
        try {
            int n = Integer.parseInt(val.trim());
            return (n >= 0 && n <= 59) ? n : -1;
        } catch (NumberFormatException e) {
            return -1;
        }
    }

    private LocalTime getComputedStartTime() {
        int sMin = parseMinuteValue(formStartMinute);
        if (formStartHour == null || sMin < 0) return null;
        try {
            return LocalTime.of(Integer.parseInt(formStartHour.trim()), sMin);
        } catch (Exception e) {
            return null;
        }
    }

    private int getComputedTotalDurationMinutes() {
        int dMin = parseMinuteValue(formDurationMinute);
        if (formDurationHour == null || dMin < 0) return -1;
        try {
            return Integer.parseInt(formDurationHour.trim()) * 60 + dMin;
        } catch (Exception e) {
            return -1;
        }
    }

    private LocalTime getComputedEndTime() {
        LocalTime start = getComputedStartTime();
        int totalMin = getComputedTotalDurationMinutes();
        if (start == null || totalMin <= 0) return null;
        return start.plusMinutes(totalMin);
    }

    public List<String> getAvailableStartHours() {
        List<String> hours = new ArrayList<>();
        LocalDate today = LocalDate.now(APP_ZONE);
        LocalDate selectedDate = formDate != null ? LocalDate.parse(formatDateToIso(formDate)) : today;
        int minHour = 7;
        if (selectedDate.isEqual(today)) {
            int nowHour = LocalTime.now(APP_ZONE).getHour();
            minHour = Math.max(7, nowHour);
        }
        for (int h = minHour; h <= 16; h++) {
            hours.add(String.format("%02d", h));
        }
        return hours;
    }

    public List<String> getMinuteStepOptions() {
        List<String> mins = new ArrayList<>();
        for (int m = 0; m < 60; m += 5) {
            mins.add(String.format("%02d", m));
        }
        return mins;
    }

    public List<String> getDurationPresetOptions() {
        return java.util.Arrays.asList("1 jam", "1,5 jam", "2 jam", "2,5 jam", "3 jam", "4 jam");
    }

    public String getFormDurationPreset() {
        int total = getComputedTotalDurationMinutes();
        switch (total) {
            case 90: return "1,5 jam";
            case 120: return "2 jam";
            case 150: return "2,5 jam";
            case 180: return "3 jam";
            case 240: return "4 jam";
            default: return "1 jam";
        }
    }

    public void setFormDurationPreset(String preset) {
        if (preset == null) return;
        switch (preset.trim()) {
            case "1,5 jam":
                this.formDurationHour = "1";
                this.formDurationMinute = "30";
                break;
            case "2 jam":
                this.formDurationHour = "2";
                this.formDurationMinute = "00";
                break;
            case "2,5 jam":
                this.formDurationHour = "2";
                this.formDurationMinute = "30";
                break;
            case "3 jam":
                this.formDurationHour = "3";
                this.formDurationMinute = "00";
                break;
            case "4 jam":
                this.formDurationHour = "4";
                this.formDurationMinute = "00";
                break;
            default:
                this.formDurationHour = "1";
                this.formDurationMinute = "00";
                break;
        }
    }

    public List<String> getDurationHourOptions() {
        List<String> hours = new ArrayList<>();
        for (int h = 0; h <= 6; h++) {
            hours.add(String.valueOf(h));
        }
        return hours;
    }

    public String getFormattedFormDate() {
        if (formDate == null) return "-";
        LocalDate d = LocalDate.parse(formatDateToIso(formDate));
        return d.format(DateTimeFormatter.ofPattern("EEEE, d MMMM yyyy", Locale.forLanguageTag("id-ID")));
    }

    public List<BookingItem> getSelectedRoomDayBookings() {
        if (formRoomId == null || formDate == null) return Collections.emptyList();
        String isoDate = formatDateToIso(formDate);
        return SimrtRoomStore.getInstance().getBookingsByRoom(formRoomId).stream()
            .filter(b -> isoDate.equals(b.getDate()))
            .filter(b -> "DISETUJUI".equals(b.getStatus()) || "BERLANGSUNG".equals(b.getStatus())
                || "SELESAI".equals(b.getStatus()) || "MENUNGGU".equals(b.getStatus()))
            .sorted(Comparator.comparing(BookingItem::getStartTime))
            .collect(Collectors.toList());
    }

    public String getComputedTimeSummary() {
        LocalTime start = getComputedStartTime();
        LocalTime end = getComputedEndTime();
        int totalMin = getComputedTotalDurationMinutes();
        if (start == null || end == null || totalMin <= 0) return "-";

        int h = totalMin / 60;
        int m = totalMin % 60;
        String durLabel = (h > 0 ? h + " jam" : "") + (h > 0 && m > 0 ? " " : "") + (m > 0 ? m + " menit" : "");
        DateTimeFormatter fmt = DateTimeFormatter.ofPattern("HH:mm");
        return start.format(fmt) + " – " + end.format(fmt) + " WIB (" + durLabel + ")";
    }

    public String getTimeConflictWarning() {
        if (formDate == null) return "Pilih tanggal peminjaman terlebih dahulu.";
        LocalDate today = LocalDate.now(APP_ZONE);
        LocalDate selectedDate = LocalDate.parse(formatDateToIso(formDate));
        if (selectedDate.isBefore(today)) {
            return "Tanggal peminjaman sudah terlewat.";
        }
        int sMin = parseMinuteValue(formStartMinute);
        if (sMin < 0) return "Menit waktu mulai tidak valid (masukkan angka 00–59).";
        int dMin = parseMinuteValue(formDurationMinute);
        if (dMin < 0) return "Menit durasi tidak valid (masukkan angka 00–59).";

        LocalTime start = getComputedStartTime();
        if (start == null) return "Pilih jam mulai yang valid.";
        int totalMin = getComputedTotalDurationMinutes();
        if (totalMin <= 0) return "Durasi peminjaman minimal 1 menit.";
        if (start.isBefore(LocalTime.of(7, 0))) return "Jam mulai paling awal adalah 07:00 WIB.";
        if (selectedDate.isEqual(today) && start.isBefore(LocalTime.now(APP_ZONE).withSecond(0).withNano(0))) {
            return "Waktu mulai sudah lewat dari jam saat ini. Pilih waktu berikutnya.";
        }
        LocalTime end = getComputedEndTime();
        if (end == null || end.isAfter(LocalTime.of(17, 0)) || !end.isAfter(start)) {
            return "Waktu selesai melebihi jam operasional (maksimal 17:00 WIB).";
        }
        if (formRoomId != null) {
            String isoDate = formatDateToIso(formDate);
            String startStr = start.format(DateTimeFormatter.ofPattern("HH:mm"));
            String endStr = end.format(DateTimeFormatter.ofPattern("HH:mm"));
            if (SimrtRoomStore.getInstance().hasApprovedRoomConflict(formRoomId, isoDate, startStr, endStr, null)) {
                return "Jadwal bentrok dengan peminjaman lain pada rentang " + startStr + " – " + endStr + " WIB.";
            }
        }
        return "";
    }

    @Command
    public void cancelBooking(@BindingParam("booking") BookingItem booking) {
        if (booking == null || !currentUserNip.equals(booking.getBorrowerNip())) return;
        confirmAction(
            "Konfirmasi Pembatalan",
            "Apakah Anda yakin ingin membatalkan peminjaman \"" + booking.getTitle() + "\" di " + booking.getRoomName()
                + "? Setelah dibatalkan, buat peminjaman baru dari awal untuk memilih jadwal pengganti.",
            () -> {
                boolean cancelled = SimrtRoomStore.getInstance().cancelBookingForUser(booking.getId(), currentUserNip,
                    currentUserName, currentUserRole, "Pengajuan dibatalkan oleh peminjam.");
                if (!cancelled) {
                    Clients.showNotification("Peminjaman gagal dibatalkan. Silakan coba lagi.", "error", null, "top_center", 2600);
                    return;
                }
                refreshRoleNotifications();
                notifyProps("myBookings", "myActiveBookings", "pendingMyBookingsCount", "filteredMyBookings",
                    "ongoingBooking", "upcomingBooking", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms",
                    "usedBookingsForFilterDate", "pagedUsedBookings", "usedTotalCount",
                    "usedPageNumber", "usedRangeLabel", "canUsedPrev", "canUsedNext", "usedPageNumbers",
                    "availableRoomsNow", "currentRealtimeWindowLabel", "scheduleCards",
                    "modalHourlySlots", "roleNotifications", "unreadNotificationCount", "selectedRoomDayBookings");
                Clients.showNotification("Peminjaman dibatalkan. Buat peminjaman baru untuk jadwal pengganti.", "info", null, "top_center", 3000);
            }
        );
    }

    @Command
    @NotifyChange({"scheduleViewMode", "scheduleCards"})
    public void setScheduleMode(@BindingParam("mode") String mode) {
        if ("HARIAN".equals(mode) || "MINGGUAN".equals(mode)
                || ("BULANAN".equals(mode) && "ADMIN".equals(currentUserRole))) {
            this.scheduleViewMode = mode;
        }
    }

    @Command
    @NotifyChange({"scheduleStartDate", "scheduleRoomFilter", "scheduleCards"})
    public void refreshScheduleCards() {
        if (this.scheduleStartDate == null) {
            this.scheduleStartDate = new Date();
        }
    }

    // ==================== COMMAND MASTER DATA ADMIN ====================

    @Command
    @NotifyChange({"roomFormModalOpen", "roomEditMode", "editRoomId", "adminRoomName", "adminRoomBuilding", "adminRoomFloor", "adminRoomCapacity"})
    public void openAddRoomModal() {
        this.roomEditMode = false;
        this.editRoomId = null;
        this.adminRoomName = "";
        this.adminRoomBuilding = "";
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
    @NotifyChange({"maintenanceModalOpen", "allRooms", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms", "availableRoomsNow", "adminDashboardRooms", "adminAvailableRoomCount", "adminMaintenanceRoomCount", "roleNotifications", "unreadNotificationCount"})
    public void saveRoomMaintenance() {
        if (maintenanceRoom == null || maintenanceReason == null || maintenanceReason.trim().isEmpty()) {
            Clients.showNotification("Alasan penutupan ruangan wajib diisi.", "warning", null, "top_center", 2500);
            return;
        }
        if (maintenanceReason.trim().length() > 500) {
            Clients.showNotification("Alasan penutupan maksimal 500 karakter.", "warning", null, "top_center", 2500);
            return;
        }
        boolean saved;
        try {
            saved = SimrtRoomStore.getInstance().setRoomMaintenance(
                maintenanceRoom.getId(), maintenanceReason.trim());
        } catch (IllegalStateException e) {
            Clients.showNotification("Status ruangan dan notifikasi gagal disimpan. Coba lagi.", "error", null, "top_center", 2800);
            return;
        }
        if (!saved) {
            Clients.showNotification("Status ruangan gagal diperbarui.", "error", null, "top_center", 2500);
            return;
        }
        this.maintenanceModalOpen = false;
        refreshRoleNotifications();
        notifyProps("allRooms", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms", "availableRoomsNow", "adminDashboardRooms", "totalRoomCount");
        notifyProps("roleNotifications", "unreadNotificationCount", "adminAvailableRoomCount", "adminMaintenanceRoomCount");
        Clients.showNotification("Ruangan ditutup sementara. Peminjaman baru diblokir; jadwal yang sudah ada tetap berlaku.", "info", null, "top_center", 3000);
    }

    @Command
    public void clearRoomMaintenance(@BindingParam("room") RoomItem room) {
        if (room == null || !"ADMIN".equals(currentUserRole)) return;
        confirmAction("Buka Kembali Ruangan", "Ruangan " + room.getName() + " akan tersedia kembali untuk pengajuan.", () -> {
            boolean cleared;
            try {
                cleared = SimrtRoomStore.getInstance().clearRoomMaintenance(room.getId());
            } catch (IllegalStateException e) {
                Clients.showNotification("Status ruangan dan notifikasi gagal disimpan. Coba lagi.", "error", null, "top_center", 2800);
                return;
            }
            if (cleared) {
                refreshRoleNotifications();
                notifyProps("allRooms", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms", "availableRoomsNow", "adminDashboardRooms", "totalRoomCount");
                notifyProps("roleNotifications", "unreadNotificationCount", "adminAvailableRoomCount", "adminMaintenanceRoomCount");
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
        if (!isAdmin && !currentUserNip.equals(booking.getBorrowerNip())) return;
        this.selectedHistoryBooking = booking;
        this.selectedBookingHistory = isAdmin
            ? SimrtRoomStore.getInstance().getBookingHistory(booking.getId())
            : SimrtRoomStore.getInstance().getBookingHistoryForBorrower(booking.getId(), currentUserNip);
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
    @NotifyChange({"roomFormModalOpen", "allRooms", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms", "totalRoomCount", "adminDashboardRooms", "formRoomId", "selectedFormRoom"})
    public void saveAdminRoom() {
        if (adminRoomName == null || adminRoomName.trim().isEmpty()) {
            Clients.showNotification("Nama ruangan wajib diisi.", "warning", null, "top_center", 2400);
            return;
        }
        if (adminRoomBuilding == null || adminRoomBuilding.trim().isEmpty()) {
            Clients.showNotification("Nama gedung wajib diisi.", "warning", null, "top_center", 2400);
            return;
        }
        if (adminRoomFloor == null || adminRoomFloor.trim().isEmpty()) {
            Clients.showNotification("Lantai wajib diisi.", "warning", null, "top_center", 2400);
            return;
        }
        if (adminRoomCapacity <= 0) {
            Clients.showNotification("Kapasitas ruangan harus lebih dari 0.", "warning", null, "top_center", 2400);
            return;
        }

        SimrtRoomStore store = SimrtRoomStore.getInstance();
        if (roomEditMode && editRoomId != null) {
            store.updateRoom(editRoomId, adminRoomName.trim(), adminRoomBuilding.trim(), adminRoomFloor.trim(), adminRoomCapacity,
                Collections.emptyList());
            Clients.showNotification("Data master ruangan berhasil diperbarui.", "info", null, "top_center", 2200);
        } else {
            store.addRoom(adminRoomName.trim(), adminRoomBuilding.trim(), adminRoomFloor.trim(), adminRoomCapacity,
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
                if (room.getId().equals(this.filterRoomId)) {
                    this.filterRoomId = "ALL";
                    this.filterRoomLabel = "Semua Ruangan";
                }
                notifyProps("allRooms", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms", "totalRoomCount", "adminDashboardRooms", "formRoomId", "selectedFormRoom", "filterRoomId", "filterRoomLabel");
                Clients.showNotification("Ruangan " + room.getName() + " telah dihapus.", "info", null, "top_center", 2200);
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

    private boolean isPastSession(String isoDate, String startTimeStr) {
        try {
            LocalDate targetDate = LocalDate.parse(isoDate);
            LocalDate today = LocalDate.now(APP_ZONE);
            if (targetDate.isBefore(today)) return true;
            if (!targetDate.isEqual(today)) return false;
            LocalTime now = LocalTime.now(APP_ZONE).withSecond(0).withNano(0);
            return LocalTime.parse(startTimeStr).isBefore(now);
        } catch (Exception e) {
            return true;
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
                case "persetujuan": return "/admin/monitoring.zul";
                case "ruangan": return "/admin/ruangan.zul";
                case "master_data": return "/admin/master_data.zul";
                case "monitoring": return "/admin/monitoring.zul";
                case "jadwal": return "/peminjam/jadwal.zul";
                case "laporan": return "/admin/laporan.zul";
                case "unit": return "/admin/unit.zul";
                default: return "/admin/dashboard.zul";
            }
        }
        switch (menu) {
            case "ruangan": return "/peminjam/ruangan.zul";
            case "ajukan": return "/peminjam/ajukan.zul";
            case "pengajuan_saya": return "/peminjam/pengajuan_saya.zul";
            case "buat_undangan": return "/peminjam/buat_undangan.zul";
            default: return "/peminjam/ruangan.zul";
        }
    }

    public String getActivePageTitle() {
        String menu = (activeMenu == null) ? "dashboard" : activeMenu;
        if ("ADMIN".equals(currentUserRole)) {
            switch (menu) {
                case "persetujuan": return "Monitoring Peminjaman";
                case "ruangan": return "Master Ruangan";
                case "master_data": return "Master Data";
                case "monitoring": return "Monitoring";
                case "jadwal": return "Jadwal Lintas Gedung";
                case "laporan": return "Laporan Pemakaian Ruangan";
                case "unit": return "Master Unit";
                default: return "Dashboard Admin";
            }
        }
        switch (menu) {
            case "ruangan": return "Daftar Ruangan";
            case "ajukan": return "Ajukan Peminjaman";
            case "pengajuan_saya": return "Peminjaman Saya";
            case "buat_undangan": return "Buat Undangan";
            default: return "Dashboard";
        }
    }

    public String getActivePageSubtitle() {
        String menu = (activeMenu == null) ? "dashboard" : activeMenu;
        if ("ADMIN".equals(currentUserRole)) {
            switch (menu) {
                case "persetujuan": return "Pantau jadwal yang dikonfirmasi otomatis dan status penggunaan ruangan";
                case "ruangan": return "Kelola ruangan, nama gedung, lantai, dan kapasitas";
                case "master_data": return "Kelola data ruangan, pengguna, dan unit";
                case "monitoring": return "Telusuri perubahan status dan detail seluruh peminjaman";
                case "jadwal": return "Lihat agenda peminjaman seluruh ruangan";
                case "laporan": return "Rekap peminjaman terkonfirmasi berdasarkan ruangan dan unit";
                case "unit": return "Kelola daftar unit penanggung jawab peminjaman";
                default: return "Ringkasan sistem dan jadwal peminjaman ruangan";
            }
        }
        switch (menu) {
            case "ruangan": return "Lihat jumlah peminjam dan ajukan ruangan yang belum dikunci";
            case "ajukan": return "Lengkapi detail ruangan, tanggal, waktu mulai, durasi, dan keperluan kegiatan";
            case "pengajuan_saya": return "Lihat jadwal peminjaman aktif dan batalkan jika perlu mengajukan jadwal baru";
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

    public boolean isGuideModalOpen() {
        return guideModalOpen;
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

    private void refreshRoleNotifications() {
        this.roleNotifications = SimrtRoomStore.getInstance().getNotificationsForUser(currentUserNip, currentUserRole).stream()
            .filter(n -> !n.getPeriodLabel().isEmpty())
            .collect(Collectors.toList());
    }

    public List<NotificationItem> getRoleNotifications() {
        return roleNotifications;
    }

    public List<NotificationItem> getTodayNotifications() {
        return roleNotifications.stream().filter(n -> "Hari ini".equals(n.getPeriodLabel()))
            .collect(Collectors.toList());
    }

    public List<NotificationItem> getLast7DaysNotifications() {
        return roleNotifications.stream().filter(n -> "7 hari terakhir".equals(n.getPeriodLabel()))
            .collect(Collectors.toList());
    }

    public List<NotificationItem> getLast30DaysNotifications() {
        return roleNotifications.stream().filter(n -> "30 hari terakhir".equals(n.getPeriodLabel()))
            .collect(Collectors.toList());
    }

    public int getUnreadNotificationCount() {
        return (int) roleNotifications.stream().filter(n -> !n.isRead()).count();
    }

    public BookingItem getOngoingBooking() {
        return SimrtRoomStore.getInstance().getAllBookings().stream()
            .filter(b -> currentUserNip.equals(b.getBorrowerNip()) && "BERLANGSUNG".equals(b.getStatus()))
            .findFirst().orElse(null);
    }

    public BookingItem getUpcomingBooking() {
        return SimrtRoomStore.getInstance().getAllBookings().stream()
            .filter(b -> currentUserNip.equals(b.getBorrowerNip())
                && "DISETUJUI".equals(b.getStatus())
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
        LocalDate today = LocalDate.now(APP_ZONE);
        LocalTime now = LocalTime.now(APP_ZONE).withSecond(0).withNano(0);
        String todayIso = today.toString();
        SimrtRoomStore store = SimrtRoomStore.getInstance();
        store.syncExpiredBookings();
        List<BookingItem> bookings = store.getAllBookings();
        List<RoomItem> rooms = new ArrayList<>();

        for (RoomItem room : store.getAllRooms()) {
            if (room.isMaintenanceMode()) continue;
            for (int hour = 7; hour < 16; hour++) {
                LocalTime start = LocalTime.of(hour, 0);
                LocalTime end = start.plusHours(1);
                if (start.isBefore(now)) continue;
                String startText = start.format(DateTimeFormatter.ofPattern("HH:mm"));
                String endText = end.format(DateTimeFormatter.ofPattern("HH:mm"));
                if (store.hasApprovedRoomConflict(room.getId(), todayIso, startText, endText, null)) continue;

                int legacyScheduleCount = (int) bookings.stream()
                    .filter(b -> room.getId().equals(b.getRoomId()) && todayIso.equals(b.getDate()) && "MENUNGGU".equals(b.getStatus()))
                    .filter(b -> {
                        try {
                            return start.isBefore(parseBookingTime(b.getEndTime())) && end.isAfter(parseBookingTime(b.getStartTime()));
                        } catch (Exception e) { return false; }
                    }).count();
                room.setNextSessionStart(startText);
                room.setNextSessionEnd(endText);
                room.setStatusCode(legacyScheduleCount > 0 ? "ANTREAN" : "TERSEDIA");
                room.setStatusLabel(legacyScheduleCount > 0 ? "Menyelaraskan (" + legacyScheduleCount + ")" : "Tersedia");
                rooms.add(room);
                break;
            }
        }
        return rooms.stream()
            .sorted(Comparator.comparing(RoomItem::getNextSessionStart).thenComparing(RoomItem::getName, String.CASE_INSENSITIVE_ORDER))
            .limit(5)
            .collect(Collectors.toList());
    }

    public List<RoomItem> getFilteredRooms() {
        String safeDate = (filterDate != null) ? formatDateToIso(filterDate) : LocalDate.now().toString();
        if (filterSession == null || !getSessionOptions().contains(filterSession)) return new ArrayList<>();
        String[] sessionTimes = filterSession.split(" - ", 2);
        String safeStart = sessionTimes[0];
        String safeEnd = sessionTimes[1];

        SimrtRoomStore store = SimrtRoomStore.getInstance();
        List<RoomItem> rooms = store.getRoomsWithEvaluatedStatus(safeDate, safeStart, safeEnd, filterRoomId);
        if (!"ADMIN".equals(currentUserRole)) {
            List<BookingItem> bookings = store.getAllBookings();
            for (RoomItem room : rooms) {
                if (!"TERISI".equals(room.getStatusCode()) && !"SUDAH_DIPINJAM".equals(room.getStatusCode())) continue;
                BookingItem booking = bookings.stream()
                    .filter(b -> room.getId().equals(b.getRoomId()) && safeDate.equals(b.getDate()))
                    .filter(b -> "DISETUJUI".equals(b.getStatus()) || "BERLANGSUNG".equals(b.getStatus()))
                    .filter(b -> store.isTimeOverlap(safeStart, safeEnd, b.getStartTime(), b.getEndTime()))
                    .findFirst().orElse(null);
                if (booking == null) continue;
                if ("BERLANGSUNG".equals(booking.getStatus())) {
                    room.setStatusDetail("Sedang digunakan sampai " + booking.getEndTime() + ".");
                } else {
                    room.setStatusDetail("Sudah dipesan pukul " + booking.getStartTime() + "–" + booking.getEndTime() + ".");
                }
            }
        }
        return rooms;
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
        return getAdminDashboardRoomStates().stream()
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

    private List<RoomItem> getAdminDashboardRoomStates() {
        String today = LocalDate.now(APP_ZONE).toString();
        String now = LocalTime.now(APP_ZONE).format(DateTimeFormatter.ofPattern("HH:mm"));
        return SimrtRoomStore.getInstance().getRoomsWithCurrentStatus(today, now, getAdminDashboardBookings());
    }

    public int getAdminAvailableRoomCount() {
        return (int) getAdminDashboardRoomStates().stream()
            .filter(room -> "TERSEDIA".equals(room.getStatusCode())).count();
    }

    public int getAdminOccupiedRoomCount() {
        return (int) getAdminDashboardRoomStates().stream()
            .filter(room -> "TERISI".equals(room.getStatusCode())).count();
    }

    public int getAdminScheduledRoomCount() {
        return (int) getAdminDashboardRoomStates().stream()
            .filter(room -> "SUDAH_DIPINJAM".equals(room.getStatusCode())
                || "ANTREAN".equals(room.getStatusCode())).count();
    }

    public int getAdminMaintenanceRoomCount() {
        return (int) getAdminDashboardRoomStates().stream()
            .filter(room -> "RUSAK".equals(room.getStatusCode())).count();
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
        return "ADMIN".equals(currentUserRole)
            ? SimrtRoomStore.getInstance().getAllBookings()
            : getMyBookings();
    }

    public int getTotalActiveBookingsCount() {
        List<BookingItem> visibleBookings = "ADMIN".equals(currentUserRole)
            ? SimrtRoomStore.getInstance().getAllBookings()
            : getMyBookings();
        return (int) visibleBookings.stream()
            .filter(b -> "BERLANGSUNG".equals(b.getStatus()) || "DISETUJUI".equals(b.getStatus()) || "MENUNGGU".equals(b.getStatus()))
            .count();
    }

// ==================== MONITORING / AUDIT LOG ====================

    public List<BookingLogItem> getAllBookingLogs() {
        if (!"ADMIN".equals(currentUserRole)) return Collections.emptyList();
        return bookingLogs;
    }

    public boolean isBookingLogsLoading() {
        return bookingLogsLoading;
    }

    public String getBookingLogsLoadError() {
        return bookingLogsLoadError;
    }

    @Command
    @NotifyChange({
        "allBookingLogs", "filteredBookingLogs",
        "monitoringCountAll", "monitoringCountBooking", "monitoringCountMaster",
        "monitoringCountAccess", "monitoringCountSystem",
        "logCountAll", "logCountBooking", "logCountMaster",
        "logCountAccess", "logCountSystem",
        "bookingLogsLoading", "bookingLogsLoadError"
    })
    public void loadBookingLogs() {
        bookingLogsLoading = true;
        bookingLogsLoadError = null;
        try {
            bookingLogs = "ADMIN".equals(currentUserRole)
                ? SimrtRoomStore.getInstance().getAllBookingLogs()
                : Collections.emptyList();
        } catch (IllegalStateException e) {
            bookingLogs = new ArrayList<>();
            bookingLogsLoadError = "Log peminjaman gagal dimuat. Segarkan halaman untuk mencoba kembali.";
        } finally {
            bookingLogsLoading = false;
        }
    }

    public String getMonitoringCategoryTab() { return monitoringCategoryTab; }
    public String getMonitoringSearchQuery() { return monitoringSearchQuery; }
    public String getMonitoringRoleFilter() { return monitoringRoleFilter; }
    public String getMonitoringStatusFilter() { return monitoringStatusFilter; }
    public String getMonitoringDateFilter() { return monitoringDateFilter; }
    public boolean isLogDetailModalOpen() { return logDetailModalOpen; }
    public BookingLogItem getSelectedLogDetail() { return selectedLogDetail; }

    @NotifyChange({"monitoringSearchQuery", "filteredBookingLogs"})
    public void setMonitoringSearchQuery(String monitoringSearchQuery) {
        this.monitoringSearchQuery = monitoringSearchQuery;
    }

    @Command
    @NotifyChange({"monitoringCategoryTab", "monitoringCategory", "filteredBookingLogs"})
    public void selectMonitoringCategoryTab(@BindingParam("tab") String tab) {
        if ("BOOKING".equalsIgnoreCase(tab) || "MASTER".equalsIgnoreCase(tab)
                || "ACCESS".equalsIgnoreCase(tab) || "SYSTEM".equalsIgnoreCase(tab)) {
            this.monitoringCategoryTab = tab.toUpperCase();
        } else {
            this.monitoringCategoryTab = "ALL";
        }
    }

    @Command
    @NotifyChange({"monitoringRoleFilter", "filteredBookingLogs"})
    public void selectMonitoringRole(@BindingParam("val") String val) {
        this.monitoringRoleFilter = (val == null || val.trim().isEmpty()) ? "ALL" : val;
    }

    @Command
    @NotifyChange({"monitoringStatusFilter", "monitoringActionLabel", "filteredBookingLogs"})
    public void selectMonitoringStatus(@BindingParam("val") String val) {
        this.monitoringStatusFilter = (val == null || val.trim().isEmpty()) ? "ALL" : val;
    }

    @Command
    @NotifyChange({"monitoringDateFilter", "monitoringDateLabel", "filteredBookingLogs"})
    public void selectMonitoringDate(@BindingParam("val") String val) {
        this.monitoringDateFilter = (val == null || val.trim().isEmpty()) ? "ALL" : val;
    }

    @Command
    @NotifyChange({
        "monitoringCategoryTab", "monitoringCategory", "monitoringSearchQuery",
        "monitoringRoleFilter", "monitoringStatusFilter", "monitoringActionLabel",
        "monitoringDateFilter", "monitoringDateLabel", "filteredBookingLogs"
    })
    public void resetMonitoringFilters() {
        this.monitoringCategoryTab = "ALL";
        this.monitoringSearchQuery = "";
        this.monitoringRoleFilter = "ALL";
        this.monitoringStatusFilter = "ALL";
        this.monitoringDateFilter = "ALL";
    }

    @Command
    @NotifyChange({"logDetailModalOpen", "selectedLogDetail", "selectedLogTechInfo"})
    public void openLogDetailModal(@BindingParam("log") BookingLogItem log) {
        if (log == null) return;
        this.selectedLogDetail = log;
        this.logDetailModalOpen = true;
    }

    @Command
    @NotifyChange({"logDetailModalOpen", "selectedLogDetail", "selectedLogTechInfo"})
    public void closeLogDetailModal() {
        this.logDetailModalOpen = false;
        this.selectedLogDetail = null;
    }

    @Command
    @NotifyChange({
        "filteredBookingLogs",
        "monitoringCountAll", "monitoringCountBooking", "monitoringCountMaster",
        "monitoringCountAccess", "monitoringCountSystem",
        "logCountAll", "logCountBooking", "logCountMaster",
        "logCountAccess", "logCountSystem"
    })
    public void refreshMonitoringLogs() {
    }

    public String resolveLogCategory(BookingLogItem log) {
        if (log == null) return "SYSTEM";
        String type = log.getEventType() != null ? log.getEventType().toUpperCase() : "";
        String status = log.getToStatusLabel() != null ? log.getToStatusLabel().toLowerCase() : "";
        String desc = log.getDescription() != null ? log.getDescription().toLowerCase() : "";
        String actorRole = log.getActorRole() != null ? log.getActorRole().toUpperCase() : "";

        if ("UNIT".equals(type) || "ROOM".equals(type) || "RUANGAN".equals(type)
                || status.contains("perbaikan") || desc.contains("perbaikan")
                || desc.contains("ruangan dibuka") || desc.contains("ruangan ditutup")
                || desc.contains("master ruangan") || desc.contains("unit")) {
            return "MASTER";
        }
        if ("USER".equals(type) || "PENGGUNA".equals(type) || "ACCESS".equals(type)
                || desc.contains("peran") || desc.contains("role") || desc.contains("login")
                || desc.contains("logout") || desc.contains("akses")) {
            return "ACCESS";
        }
        if ("SYSTEM".equals(type) || "SISTEM".equals(type) || "SISTEM".equals(actorRole)) {
            return "SYSTEM";
        }
        if (log.getBookingId() != null && !log.getBookingId().trim().isEmpty()) {
            return "BOOKING";
        }
        return "BOOKING";
    }

    public String resolveLogCategoryLabel(BookingLogItem log) {
        switch (resolveLogCategory(log)) {
            case "MASTER": return "Master Data";
            case "ACCESS": return "Akses Pengguna";
            case "SYSTEM": return "Log Sistem";
            default: return "Pemesanan";
        }
    }

    public String resolveLogCategoryBadgeClass(BookingLogItem log) {
        switch (resolveLogCategory(log)) {
            case "MASTER": return "simrt-log-badge simrt-cat-master";
            case "ACCESS": return "simrt-log-badge simrt-cat-access";
            case "SYSTEM": return "simrt-log-badge simrt-cat-system";
            default: return "simrt-log-badge simrt-cat-booking";
        }
    }

    public String resolveLogActionBadgeClass(BookingLogItem log) {
        if (log == null || log.getToStatusLabel() == null) return "simrt-log-badge simrt-act-blue";
        String s = log.getToStatusLabel().toLowerCase();
        if (s.contains("batal") || s.contains("tolak") || s.contains("perbaikan") || s.contains("hapus") || s.contains("error")) {
            return "simrt-log-badge simrt-act-red";
        }
        if (s.contains("setuju") || s.contains("jadwal") || s.contains("selesai") || s.contains("berlangsung") || s.contains("tambah")) {
            return "simrt-log-badge simrt-act-green";
        }
        if (s.contains("peran") || s.contains("akses") || s.contains("login")) {
            return "simrt-log-badge simrt-act-purple";
        }
        return "simrt-log-badge simrt-act-blue";
    }

    public int getMonitoringCountAll() {
        return getAllBookingLogs().size();
    }

    public int getMonitoringCountBooking() {
        return (int) getAllBookingLogs().stream()
            .filter(log -> "BOOKING".equals(resolveLogCategory(log)))
            .count();
    }

    public int getMonitoringCountMaster() {
        return (int) getAllBookingLogs().stream()
            .filter(log -> "MASTER".equals(resolveLogCategory(log)))
            .count();
    }

    public int getMonitoringCountAccess() {
        return (int) getAllBookingLogs().stream()
            .filter(log -> "ACCESS".equals(resolveLogCategory(log)))
            .count();
    }

    public int getMonitoringCountSystem() {
        return (int) getAllBookingLogs().stream()
            .filter(log -> "SYSTEM".equals(resolveLogCategory(log)))
            .count();
    }

    private boolean matchesMonitoringAction(BookingLogItem log, String filter) {
        if (filter == null || "ALL".equalsIgnoreCase(filter)) return true;
        String f = filter.trim().toUpperCase();
        String label = log.getToStatusLabel() != null ? log.getToStatusLabel().toLowerCase() : "";
        String toStatus = log.getToStatus() != null ? log.getToStatus().toLowerCase() : "";
        String desc = log.getDescription() != null ? log.getDescription().toLowerCase() : "";
        String combined = label + " " + toStatus + " " + desc;

        if (label.equalsIgnoreCase(f) || toStatus.equalsIgnoreCase(f)) return true;
        switch (f) {
            case "CREATE":
                return combined.contains("buat") || combined.contains("tambah") || combined.contains("baru") || combined.contains("ajukan") || combined.contains("terjadwal");
            case "UPDATE":
                return combined.contains("ubah") || combined.contains("perbarui") || combined.contains("edit") || combined.contains("reschedule") || combined.contains("peran") || combined.contains("perbaikan");
            case "APPROVE":
                return combined.contains("setuju") || combined.contains("konfirmasi") || combined.contains("berlangsung") || combined.contains("selesai");
            case "REJECT":
                return combined.contains("tolak") || combined.contains("batal");
            case "DELETE":
                return combined.contains("hapus") || combined.contains("tutup");
            case "LOGIN":
                return combined.contains("login") || combined.contains("logout") || combined.contains("masuk") || combined.contains("keluar");
            case "ERROR":
                return combined.contains("error") || combined.contains("gagal");
            default:
                return label.contains(f.toLowerCase());
        }
    }

    public List<BookingLogItem> getFilteredBookingLogs() {
        List<BookingLogItem> all = getAllBookingLogs();
        String q = monitoringSearchQuery != null ? monitoringSearchQuery.trim().toLowerCase() : "";
        LocalDate today = LocalDate.now(APP_ZONE);
        DateTimeFormatter logDateFmt = DateTimeFormatter.ofPattern("dd/MM/yyyy");
        return all.stream()
            .filter(log -> "ALL".equals(monitoringCategoryTab)
                || monitoringCategoryTab.equals(resolveLogCategory(log)))
            .filter(log -> {
                if ("ALL".equals(monitoringDateFilter)) return true;
                try {
                    String raw = log.getChangedAt();
                    if (raw == null || raw.length() < 10) return false;
                    String datePart = raw.substring(0, 10);
                    LocalDate logDate = datePart.contains("-")
                        ? LocalDate.parse(datePart)
                        : LocalDate.parse(datePart, logDateFmt);
                    if ("TODAY".equals(monitoringDateFilter)) return logDate.equals(today);
                    if ("7DAYS".equals(monitoringDateFilter)) return !logDate.isBefore(today.minusDays(6));
                } catch (Exception ignored) {}
                return true;
            })
            .filter(log -> "ALL".equals(monitoringRoleFilter)
                || (log.getActorRole() != null && monitoringRoleFilter.equalsIgnoreCase(log.getActorRole())))
            .filter(log -> matchesMonitoringAction(log, monitoringStatusFilter))
            .filter(log -> q.isEmpty()
                || (log.getRoomName() != null && log.getRoomName().toLowerCase().contains(q))
                || (log.getBorrowerName() != null && log.getBorrowerName().toLowerCase().contains(q))
                || (log.getActorName() != null && log.getActorName().toLowerCase().contains(q))
                || (log.getDescription() != null && log.getDescription().toLowerCase().contains(q))
                || (log.getToStatusLabel() != null && log.getToStatusLabel().toLowerCase().contains(q)))
            .collect(Collectors.toList());
    }

    public String getAdminMasterTab() { return adminMasterTab; }

    public String getMonitoringCategory() {
        return monitoringCategoryTab == null ? "ALL" : monitoringCategoryTab;
    }

    public String getMonitoringDateLabel() {
        if ("TODAY".equals(monitoringDateFilter)) return "Hari Ini";
        if ("7DAYS".equals(monitoringDateFilter)) return "7 Hari Terakhir";
        return "Semua Waktu";
    }

    public String getMonitoringActionLabel() {
        if (monitoringStatusFilter == null || "ALL".equalsIgnoreCase(monitoringStatusFilter)) return "Semua Aksi";
        switch (monitoringStatusFilter.toUpperCase()) {
            case "CREATE": return "Create";
            case "UPDATE": return "Update";
            case "APPROVE": return "Approve";
            case "REJECT": return "Reject";
            case "DELETE": return "Delete";
            case "LOGIN": return "Login";
            case "ERROR": return "Error";
            default: return monitoringStatusFilter;
        }
    }

    public String getSelectedLogTechInfo() {
        if (selectedLogDetail == null) return "-";
        String role = selectedLogDetail.getActorRole();
        String actor = selectedLogDetail.getActorName();
        if ((actor == null || actor.trim().isEmpty()) && (role == null || role.trim().isEmpty())) {
            return "Sistem Otomatis";
        }
        return (actor == null || actor.trim().isEmpty() ? "Sistem" : actor)
            + " · " + (role == null || role.trim().isEmpty() ? "SISTEM" : role);
    }

    @Command
    @NotifyChange({"logDetailModalOpen", "selectedLogDetail", "selectedLogTechInfo"})
    public void openLogDetail(@BindingParam("log") BookingLogItem log) {
        if (log == null) return;
        this.selectedLogDetail = log;
        this.logDetailModalOpen = true;
    }

    @Command
    @NotifyChange({"logDetailModalOpen", "selectedLogDetail", "selectedLogTechInfo"})
    public void closeLogDetail() {
        this.logDetailModalOpen = false;
        this.selectedLogDetail = null;
    }

    @Command
    public void noop() {}

    @Command
    @NotifyChange({"monitoringStatusFilter", "monitoringActionLabel", "filteredBookingLogs"})
    public void selectMonitoringAction(@BindingParam("val") String val) {
        this.monitoringStatusFilter = (val == null || val.trim().isEmpty()) ? "ALL" : val;
    }

    @Command
    @NotifyChange({"monitoringCategoryTab", "monitoringCategory", "filteredBookingLogs"})
    public void selectMonitoringCategory(@BindingParam("val") String val) {
        selectMonitoringCategoryTab(val);
    }

    public int getLogCountAll() { return getMonitoringCountAll(); }
    public int getLogCountBooking() { return getMonitoringCountBooking(); }
    public int getLogCountMaster() { return getMonitoringCountMaster(); }
    public int getLogCountAccess() { return getMonitoringCountAccess(); }
    public int getLogCountSystem() { return getMonitoringCountSystem(); }

    public String getLogActionLabel(BookingLogItem log) {
        if (log == null) return "-";
        String raw = log.getToStatusLabel() != null && !log.getToStatusLabel().isEmpty()
            ? log.getToStatusLabel()
            : (log.getEventLabel() != null && !log.getEventLabel().isEmpty() ? log.getEventLabel() : "-");
        boolean isPast = log.getBookingDate() != null && log.getEndTime() != null
            && isPastSchedule(log.getBookingDate(), log.getEndTime());
        if (isPast && ("Terjadwal".equalsIgnoreCase(raw) || "Berlangsung".equalsIgnoreCase(raw) || "Menunggu".equalsIgnoreCase(raw))) {
            return "Selesai";
        }
        if ("Menunggu".equalsIgnoreCase(raw)) {
            return "Terjadwal";
        }
        return raw;
    }

    public String getLogCategoryLabel(BookingLogItem log) {
        return resolveLogCategoryLabel(log);
    }

    public String getLogCategoryBadgeClass(BookingLogItem log) {
        return resolveLogCategoryBadgeClass(log);
    }

    public String getLogActionBadgeClass(BookingLogItem log) {
        return resolveLogActionBadgeClass(log);
    }

    public String getLogTargetLabel(BookingLogItem log) {
        if (log == null) return "-";
        if (log.getRoomName() != null && !log.getRoomName().trim().isEmpty()) return log.getRoomName();
        if (log.getTitle() != null && !log.getTitle().trim().isEmpty()) return log.getTitle();
        if (log.getBorrowerName() != null && !log.getBorrowerName().trim().isEmpty()) return log.getBorrowerName();
        return "-";
    }

    public List<DashboardTrendItem> getTopScheduledRoomsThisMonth() {
        YearMonth currentMonth = YearMonth.now(APP_ZONE);
        Map<String, Integer> counts = new java.util.LinkedHashMap<>();
        for (BookingItem b : SimrtRoomStore.getInstance().getAllBookings()) {
            if ("DIBATALKAN".equals(b.getStatus()) || "DITOLAK".equals(b.getStatus())) continue;
            try {
                if (YearMonth.from(LocalDate.parse(b.getDate())).equals(currentMonth)) {
                    String name = b.getRoomName() != null ? b.getRoomName() : "-";
                    counts.put(name, counts.getOrDefault(name, 0) + 1);
                }
            } catch (Exception ignored) {}
        }
        List<Map.Entry<String, Integer>> sorted = counts.entrySet().stream()
            .sorted((a, b) -> Integer.compare(b.getValue(), a.getValue()))
            .limit(5)
            .collect(Collectors.toList());
        int max = sorted.isEmpty() ? 1 : Math.max(1, sorted.get(0).getValue());
        List<DashboardTrendItem> bars = new ArrayList<>();
        for (Map.Entry<String, Integer> entry : sorted) {
            int pct = Math.max(8, (int) Math.round((entry.getValue() * 100.0) / max));
            bars.add(new DashboardTrendItem(entry.getKey(), entry.getValue(), pct));
        }
        return bars;
    }

    @Command
    @NotifyChange({"adminMasterTab"})
    public void switchAdminMasterTab(@BindingParam("tab") String tab) {
        if ("ruangan".equals(tab) || "pengguna".equals(tab) || "unit".equals(tab)) {
            this.adminMasterTab = tab;
        }
    }

    @Command
    @NotifyChange({"filterBookingStatus", "usedBookingsForFilterDate"})
    public void selectFilterBookingStatus(@BindingParam("status") String status) {
        this.filterBookingStatus = (status == null || status.trim().isEmpty()) ? "ALL" : status;
    }

    public String getRoomSearchQuery() { return roomSearchQuery; }
    @NotifyChange({"roomSearchQuery", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms",
        "usedBookingsForFilterDate", "pagedUsedBookings", "usedTotalCount",
        "usedPageNumber", "usedRangeLabel", "canUsedPrev", "canUsedNext", "usedPageNumbers"})
    public void setRoomSearchQuery(String roomSearchQuery) {
        this.roomSearchQuery = roomSearchQuery;
        this.usedPageIndex = 0;
    }

    public String getSelectedFormUnit() { return selectedFormUnit; }
    public void setSelectedFormUnit(String selectedFormUnit) { this.selectedFormUnit = selectedFormUnit; }

    public List<String> getUnitOptions() {
        return SimrtRoomStore.getInstance().getAllUnits();
    }

    public String getNewUnitName() { return newUnitName; }
    public void setNewUnitName(String newUnitName) { this.newUnitName = newUnitName; }

    public List<String> getAllUnits() {
        return "ADMIN".equals(currentUserRole)
            ? SimrtRoomStore.getInstance().getAllUnits()
            : Collections.emptyList();
    }

    @Command
    @NotifyChange({"allUnits", "newUnitName"})
    public void addUnit() {
        if (newUnitName == null || newUnitName.trim().isEmpty()) {
            Clients.showNotification("Nama unit wajib diisi.", "warning", null, "top_center", 2500);
            return;
        }
        try {
            SimrtRoomStore.getInstance().addUnit(newUnitName);
            this.newUnitName = "";
            Clients.showNotification("Unit berhasil ditambahkan.", "info", null, "top_center", 2000);
        } catch (IllegalStateException e) {
            Clients.showNotification(e.getMessage(), "error", null, "top_center", 3000);
        }
    }

    @Command
    @NotifyChange({"allUnits"})
    public void deleteUnit(@BindingParam("unit") String unit) {
        SimrtRoomStore.getInstance().deleteUnit(unit);
        Clients.showNotification("Unit dihapus.", "info", null, "top_center", 2000);
    }

    public List<UserItem> getAllUsers() {
        return "ADMIN".equals(currentUserRole)
            ? SimrtRoomStore.getInstance().getAllUsers()
            : Collections.emptyList();
    }

    public List<BookingItem> getMyBookings() {
        return SimrtRoomStore.getInstance().getBookingsByBorrowerNip(currentUserNip);
    }

    public List<BookingItem> getMyActiveBookings() {
        return getMyBookings().stream()
            .filter(b -> ("BERLANGSUNG".equals(b.getStatus())
                || "DISETUJUI".equals(b.getStatus()))
                && isBookingNotExpired(b))
            .sorted(Comparator
                .comparing(BookingItem::getDate)
                .thenComparing(BookingItem::getStartTime))
            .collect(Collectors.toList());
    }

    public int getPendingMyBookingsCount() {
        return (int) getMyBookings().stream()
            .filter(b -> "MENUNGGU".equals(b.getStatus()) && isBookingNotExpired(b))
            .count();
    }

    public List<BookingItem> getFilteredMyBookings() {
        return getMyActiveBookings();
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
                    "Perbaikan", selectedRoomForModal.getMaintenanceReason(), true, true, false));
            }
            return slots;
        }

        String targetDate = getModalDateIsoString();
        LocalDate modalDate = LocalDate.parse(targetDate);
        LocalDate today = LocalDate.now(APP_ZONE);

        List<BookingItem> roomDayBookings = SimrtRoomStore.getInstance().getBookingsByRoom(selectedRoomForModal.getId()).stream()
            .filter(b -> targetDate.equals(b.getDate()))
            .filter(b -> "DISETUJUI".equals(b.getStatus()) || "BERLANGSUNG".equals(b.getStatus()) || "SELESAI".equals(b.getStatus()) || "MENUNGGU".equals(b.getStatus()))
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
                        if ("DISETUJUI".equals(b.getStatus()) || "BERLANGSUNG".equals(b.getStatus()) || "SELESAI".equals(b.getStatus())) {
                            approvedMatch = b;
                            break;
                        } else if ("MENUNGGU".equals(b.getStatus())) {
                            pendingSlotCount++;
                        }
                    }
                } catch (DateTimeParseException ignored) {
                }
            }

            boolean isPastSlot = modalDate.isBefore(today)
                || (modalDate.isEqual(today) && slotStart.isBefore(LocalTime.now(APP_ZONE).withSecond(0).withNano(0)));
            boolean isOccupied = (approvedMatch != null) || pendingSlotCount > 0 || isPastSlot;
            boolean canViewBookingDetails = approvedMatch != null && ("ADMIN".equals(currentUserRole)
                || currentUserNip.equals(approvedMatch.getBorrowerNip()));
            String borrower = approvedMatch != null
                ? (canViewBookingDetails ? approvedMatch.getBorrowerName() : "Terisi")
                : (isPastSlot ? "Waktu sudah lewat"
                    : (pendingSlotCount > 0 ? "Jadwal lama" : ""));
            String activity = pendingSlotCount > 0 && approvedMatch == null && !isPastSlot
                ? "Jadwal lama sedang diselaraskan"
                : (isOccupied
                    ? (isPastSlot && approvedMatch == null ? "Waktu sudah lewat"
                        : (canViewBookingDetails ? approvedMatch.getTitle() + " (Terjadwal)" : "Jadwal terisi"))
                    : "Kosong");

            if ("KOSONG".equals(modalSlotStatusFilter) && isOccupied) continue;
            if ("TERISI".equals(modalSlotStatusFilter) && !isOccupied) continue;

            slots.add(new HourlySlotItem(rangeLabel, startStr, endStr, borrower, activity, isOccupied, false, isPastSlot && approvedMatch == null));
        }

        return slots;
    }

    public boolean isHasAvailableModalSlots() {
        return getModalHourlySlots().stream().anyMatch(HourlySlotItem::isSelectable);
    }

    public List<String> getSessionOptions() {
        List<String> sessions = new ArrayList<>();
        for (int hour = 7; hour < 16; hour++) {
            sessions.add(String.format("%02d:00 - %02d:00", hour, hour + 1));
        }
        return sessions;
    }

    public List<String> getAvailableStartSessions() {
        List<String> sessions = new ArrayList<>();
        String isoDate = formDate != null ? formatDateToIso(formDate) : null;
        for (String session : getSessionOptions()) {
            String start = session.split(" - ")[0];
            if (isoDate != null && isPastSession(isoDate, start)) {
                continue;
            }
            sessions.add(session);
        }
        return sessions;
    }

    public List<String> getAvailableEndSessions() {
        List<String> sessions = new ArrayList<>();
        LocalTime minStart = null;
        if (selectedFormSession != null && selectedFormSession.contains(" - ")) {
            minStart = LocalTime.parse(selectedFormSession.split(" - ")[0]);
        }
        String isoDate = formDate != null ? formatDateToIso(formDate) : null;
        for (String session : getSessionOptions()) {
            String startStr = session.split(" - ")[0];
            if (isoDate != null && isPastSession(isoDate, startStr)) {
                continue;
            }
            if (minStart != null && !LocalTime.parse(startStr).isAfter(minStart)) {
                continue;
            }
            sessions.add(session);
        }
        return sessions;
    }

    public String getPeminjamRoomTab() { return peminjamRoomTab; }
    public boolean isOnlyAvailableRooms() { return onlyAvailableRooms; }
    public String getPeminjamToastMessage() { return peminjamToastMessage; }

    public String getUserInitials() {
        if (currentUserName == null || currentUserName.trim().isEmpty()) return "U";
        String[] parts = currentUserName.trim().split("\\s+");
        if (parts.length == 1) {
            return parts[0].substring(0, Math.min(2, parts[0].length())).toUpperCase();
        }
        return (parts[0].substring(0, 1) + parts[parts.length - 1].substring(0, 1)).toUpperCase();
    }

    @Command
    @NotifyChange({"peminjamRoomTab", "filterDate", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms",
        "usedBookingsForFilterDate", "pagedUsedBookings", "usedTotalCount",
        "usedPageNumber", "usedRangeLabel", "canUsedPrev", "canUsedNext", "usedPageNumbers"})
    public void switchPeminjamRoomTab(@BindingParam("tab") String tab) {
        if ("avail".equals(tab) || "used".equals(tab)) {
            this.peminjamRoomTab = tab;
            if ("used".equals(tab)) {
                this.filterDate = null;
            } else if (this.filterDate == null) {
                this.filterDate = new Date();
            }
            this.usedPageIndex = 0;
        }
    }

    @Command
    @NotifyChange({"onlyAvailableRooms", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms"})
    public void toggleOnlyAvailableRooms() {
        this.onlyAvailableRooms = !this.onlyAvailableRooms;
    }

    @Command
    @NotifyChange({"peminjamToastMessage"})
    public void dismissPeminjamToast() {
        this.peminjamToastMessage = null;
    }

    public String getNearestAvailableSession(RoomItem room) {
        if (room == null) return "Penuh";
        if (room.isMaintenanceMode()) return "Perbaikan";
        String isoDate = filterDate != null ? formatDateToIso(filterDate) : LocalDate.now(APP_ZONE).toString();
        List<BookingItem> dayBookings = SimrtRoomStore.getInstance().getBookingsByRoom(room.getId());
        for (String session : getSessionOptions()) {
            String[] times = session.split(" - ");
            if (isPastSession(isoDate, times[0])) continue;
            LocalTime sStart = LocalTime.parse(times[0]);
            LocalTime sEnd = LocalTime.parse(times[1]);
            boolean taken = false;
            for (BookingItem b : dayBookings) {
                if (!isoDate.equals(b.getDate())) continue;
                if (!"DISETUJUI".equals(b.getStatus()) && !"BERLANGSUNG".equals(b.getStatus()) && !"MENUNGGU".equals(b.getStatus())) continue;
                try {
                    LocalTime bStart = LocalTime.parse(b.getStartTime());
                    LocalTime bEnd = LocalTime.parse(b.getEndTime());
                    if (sStart.isBefore(bEnd) && sEnd.isAfter(bStart)) {
                        taken = true;
                        break;
                    }
                } catch (Exception ignored) {}
            }
            if (!taken) return session;
        }
        return "Penuh";
    }

    public boolean isRoomAvailableForNearest(RoomItem room) {
        return room != null && !room.isMaintenanceMode() && !"Penuh".equals(getNearestAvailableSession(room));
    }

    public String getRoomDisplayStatus(RoomItem room) {
        if (room == null) return "Penuh";
        if (room.isMaintenanceMode()) return "Perbaikan";
        return isRoomAvailableForNearest(room) ? "Tersedia" : "Penuh";
    }

    public List<RoomItem> getSortedFilteredRooms() {
        String q = roomSearchQuery != null ? roomSearchQuery.trim().toLowerCase() : "";
        return getFilteredRooms().stream()
            .filter(r -> !onlyAvailableRooms || isRoomAvailableForNearest(r))
            .filter(r -> q.isEmpty()
                || (r.getName() != null && r.getName().toLowerCase().contains(q))
                || (r.getLocation() != null && r.getLocation().toLowerCase().contains(q)))
            .sorted((a, b) -> {
                int rankA = a.isMaintenanceMode() ? 2 : (isRoomAvailableForNearest(a) ? 0 : 1);
                int rankB = b.isMaintenanceMode() ? 2 : (isRoomAvailableForNearest(b) ? 0 : 1);
                return Integer.compare(rankA, rankB);
            })
            .collect(Collectors.toList());
    }

    public static class MobileRoomGroup implements Serializable {
        private static final long serialVersionUID = 1L;
        private final String buildingTitle;
        private final List<RoomItem> rooms;

        public MobileRoomGroup(String buildingTitle, List<RoomItem> rooms) {
            this.buildingTitle = buildingTitle;
            this.rooms = rooms;
        }

        public String getBuildingTitle() { return buildingTitle; }
        public List<RoomItem> getRooms() { return rooms; }
    }

    public List<MobileRoomGroup> getGroupedMobileRooms() {
        List<RoomItem> rooms = getSortedFilteredRooms();
        Map<String, List<RoomItem>> grouped = new HashMap<>();
        for (RoomItem r : rooms) {
            String rawBuilding = r.getBuilding() == null ? "" : r.getBuilding().trim();
            String cleanBuilding = rawBuilding.replaceFirst("(?i)^gedung\\s+", "").trim().toUpperCase();
            if (cleanBuilding.isEmpty()) cleanBuilding = "LAINNYA";
            grouped.computeIfAbsent(cleanBuilding, k -> new ArrayList<>()).add(r);
        }

        List<String> keys = new ArrayList<>(grouped.keySet());
        keys.sort((a, b) -> {
            if ("LAINNYA".equals(a) && !"LAINNYA".equals(b)) return 1;
            if (!"LAINNYA".equals(a) && "LAINNYA".equals(b)) return -1;
            return a.compareToIgnoreCase(b);
        });

        List<MobileRoomGroup> result = new ArrayList<>();
        for (String key : keys) {
            List<RoomItem> list = grouped.get(key);
            list.sort((a, b) -> {
                int maintA = a.isMaintenanceMode() ? 1 : 0;
                int maintB = b.isMaintenanceMode() ? 1 : 0;
                if (maintA != maintB) return Integer.compare(maintA, maintB);
                int floorA = extractFloorNumber(a.getFloor());
                int floorB = extractFloorNumber(b.getFloor());
                if (floorA != floorB) return Integer.compare(floorA, floorB);
                String nameA = a.getName() == null ? "" : a.getName();
                String nameB = b.getName() == null ? "" : b.getName();
                return nameA.compareToIgnoreCase(nameB);
            });
            result.add(new MobileRoomGroup(key, list));
        }
        return result;
    }

    private int extractFloorNumber(String floor) {
        if (floor == null || floor.trim().isEmpty()) return 999;
        java.util.regex.Matcher m = java.util.regex.Pattern.compile("(\\d+)").matcher(floor);
        if (m.find()) {
            try {
                return Integer.parseInt(m.group(1));
            } catch (NumberFormatException ignored) {
                return 999;
            }
        }
        return 999;
    }

    public String formatCompactRoomMeta(RoomItem room) {
        if (room == null) return "";
        String floor = room.getFloor() == null ? "" : room.getFloor().trim();
        String shortFloor = floor.replaceFirst("(?i)^lantai\\s*", "LT ").replaceFirst("(?i)^lt\\.?\\s*", "LT ").trim();
        String cap = room.getCapacity() + " org";
        if (shortFloor.isEmpty()) return cap;
        return shortFloor + " · " + cap;
    }

    public String getFormattedFilterDate() {
        LocalDate d = LocalDate.now(APP_ZONE);
        return d.format(DateTimeFormatter.ofPattern("EEEE, d MMMM yyyy", Locale.forLanguageTag("id-ID")));
    }

    public List<BookingItem> getUsedBookingsForFilterDate() {
        LocalDate today = LocalDate.now(APP_ZONE);
        String selectedIso = (filterDate != null) ? formatDateToIso(filterDate) : null;
        String q = roomSearchQuery != null ? roomSearchQuery.trim().toLowerCase() : "";

        return SimrtRoomStore.getInstance().getAllBookings().stream()
            .filter(b -> !"DIBATALKAN".equals(b.getStatus()) && !"DITOLAK".equals(b.getStatus()))
            .filter(b -> {
                if (b.getDate() == null || b.getDate().trim().isEmpty()) return false;
                if (selectedIso != null) {
                    return selectedIso.equals(b.getDate());
                }
                try {
                    return !LocalDate.parse(b.getDate()).isBefore(today);
                } catch (DateTimeParseException e) {
                    return false;
                }
            })
            .filter(b -> filterRoomId == null || "ALL".equals(filterRoomId) || filterRoomId.equals(b.getRoomId()))
            .filter(b -> filterBookingStatus == null || "ALL".equals(filterBookingStatus) || filterBookingStatus.equals(b.getStatus()))
            .filter(b -> q.isEmpty()
                || (b.getRoomName() != null && b.getRoomName().toLowerCase().contains(q))
                || (b.getTitle() != null && b.getTitle().toLowerCase().contains(q))
                || (b.getBorrowerName() != null && b.getBorrowerName().toLowerCase().contains(q)))
            .sorted(Comparator.comparing(BookingItem::getDate)
                .thenComparing(BookingItem::getStartTime))
            .collect(Collectors.toList());
    }

    public int getUsedTotalCount() {
        return getUsedBookingsForFilterDate().size();
    }

    public int getUsedTotalPages() {
        int total = getUsedTotalCount();
        return total == 0 ? 1 : (int) Math.ceil((double) total / usedPageSize);
    }

    public int getUsedPageNumber() {
        return usedPageIndex + 1;
    }

    public boolean isCanUsedPrev() {
        return usedPageIndex > 0;
    }

    public boolean isCanUsedNext() {
        return usedPageIndex + 1 < getUsedTotalPages();
    }

    public String getUsedRangeLabel() {
        int total = getUsedTotalCount();
        if (total == 0) return "0";
        int start = usedPageIndex * usedPageSize + 1;
        int end = Math.min(start + usedPageSize - 1, total);
        return start + "–" + end;
    }

    public List<Integer> getUsedPageNumbers() {
        List<Integer> pages = new ArrayList<>();
        int totalPages = getUsedTotalPages();
        for (int i = 1; i <= totalPages; i++) {
            pages.add(i);
        }
        return pages;
    }

    public List<BookingItem> getPagedUsedBookings() {
        List<BookingItem> all = getUsedBookingsForFilterDate();
        int total = all.size();
        int maxPage = Math.max(0, (int) Math.ceil((double) total / usedPageSize) - 1);
        if (usedPageIndex > maxPage) {
            usedPageIndex = maxPage;
        }
        int from = usedPageIndex * usedPageSize;
        int to = Math.min(from + usedPageSize, total);
        if (from >= total) return Collections.emptyList();
        return all.subList(from, to);
    }

    public String formatShortDate(String isoDate) {
        if (isoDate == null || isoDate.trim().isEmpty()) return "-";
        try {
            LocalDate d = LocalDate.parse(isoDate);
            return d.format(DateTimeFormatter.ofPattern("d MMM yyyy", Locale.forLanguageTag("id-ID")));
        } catch (Exception e) {
            return isoDate;
        }
    }

    @Command
    @NotifyChange({"pagedUsedBookings", "usedPageNumber", "usedRangeLabel", "canUsedPrev", "canUsedNext", "usedPageNumbers"})
    public void prevUsedPage() {
        if (usedPageIndex > 0) usedPageIndex--;
    }

    @Command
    @NotifyChange({"pagedUsedBookings", "usedPageNumber", "usedRangeLabel", "canUsedPrev", "canUsedNext", "usedPageNumbers"})
    public void nextUsedPage() {
        if (usedPageIndex + 1 < getUsedTotalPages()) usedPageIndex++;
    }

    @Command
    @NotifyChange({"pagedUsedBookings", "usedPageNumber", "usedRangeLabel", "canUsedPrev", "canUsedNext", "usedPageNumbers"})
    public void goToUsedPage(@BindingParam("page") int page) {
        int target = page - 1;
        if (target >= 0 && target < getUsedTotalPages()) {
            usedPageIndex = target;
        }
    }

    public String getSelectedFormSession() { return selectedFormSession; }

    public String getSelectedFormEndSession() {
        return selectedFormEndSession != null ? selectedFormEndSession : selectedFormSession;
    }

    @NotifyChange({"selectedFormSession", "selectedFormEndSession", "formStartTime", "formEndTime", "availableEndSessions"})
    public void setSelectedFormSession(String session) {
        if (session == null || !session.matches("(?:0[7-9]|1[0-5]):00 - (?:0[8-9]|1[0-6]):00")) return;
        String[] times = session.split(" - ");
        LocalTime start = LocalTime.parse(times[0]);
        LocalTime end = LocalTime.parse(times[1]);
        if (!end.equals(start.plusHours(1))) return;
        this.selectedFormSession = session;
        this.formStartTime = parseTime(times[0]);
        this.selectedFormEndSession = null;
        this.formEndTime = parseTime(times[1]);
    }

    @NotifyChange({"selectedFormEndSession", "formEndTime"})
    public void setSelectedFormEndSession(String session) {
        if (session == null || !session.matches("(?:0[7-9]|1[0-5]):00 - (?:0[8-9]|1[0-6]):00")) return;
        String[] times = session.split(" - ");
        LocalTime start = LocalTime.parse(times[0]);
        LocalTime end = LocalTime.parse(times[1]);
        if (!end.equals(start.plusHours(1))) return;
        this.selectedFormEndSession = session;
        this.formEndTime = parseTime(times[1]);
    }

    public List<DayScheduleCard> getScheduleCards() {
        SimrtRoomStore store = SimrtRoomStore.getInstance();
        List<BookingItem> all = store.getAllBookings();
        boolean canViewAllBookingDetails = "ADMIN".equals(currentUserRole);
        LocalDate baseDate = scheduleStartDate != null
            ? LocalDate.parse(formatDateToIso(scheduleStartDate))
            : LocalDate.now(APP_ZONE);
        int totalDays;
        if ("HARIAN".equals(scheduleViewMode)) {
            totalDays = 1;
        } else if ("BULANAN".equals(scheduleViewMode) && canViewAllBookingDetails) {
            baseDate = baseDate.withDayOfMonth(1);
            totalDays = YearMonth.from(baseDate).lengthOfMonth();
        } else {
            totalDays = 7;
        }

        Map<String, String> unitsByNip = new HashMap<>();
        if (canViewAllBookingDetails) {
            for (UserItem user : store.getAllUsers()) {
                unitsByNip.put(user.getNip(), user.getUnit());
            }
            markScheduleConflicts(all, store);
        }

        List<DayScheduleCard> cards = new ArrayList<>();
        for (int i = 0; i < totalDays; i++) {
            String dStr = baseDate.plusDays(i).toString();
            DayScheduleCard card = new DayScheduleCard(dStr);
            for (BookingItem b : all) {
                if ("DIBATALKAN".equals(b.getStatus()) || "DITOLAK".equals(b.getStatus())) continue;
                if (!b.getDate().equals(dStr)) continue;
                if (!"ALL".equals(scheduleRoomFilter) && !b.getRoomId().equals(scheduleRoomFilter)) continue;
                if (!matchesScheduleUnitFilter(b, unitsByNip, canViewAllBookingDetails)) continue;
                if (canViewAllBookingDetails || currentUserNip.equals(b.getBorrowerNip())) {
                    card.getItems().add(b);
                } else {
                    card.getItems().add(new BookingItem(null, b.getRoomId(), b.getRoomName(), null, "Peminjam lain",
                        "Jadwal terisi", b.getDate(), b.getStartTime(), b.getEndTime(), b.getUrgency(), b.getStatus(), ""));
                }
            }
            cards.add(card);
        }
        return cards;
    }

    private boolean matchesScheduleUnitFilter(BookingItem booking, Map<String, String> unitsByNip,
                                              boolean canViewAllBookingDetails) {
        if (!canViewAllBookingDetails || "ALL".equals(scheduleUnitFilter)) return true;
        String unit = unitsByNip.get(booking.getBorrowerNip());
        if ("__NO_UNIT__".equals(scheduleUnitFilter)) return unit == null || unit.trim().isEmpty();
        return scheduleUnitFilter.equals(unit);
    }

    private void markScheduleConflicts(List<BookingItem> bookings, SimrtRoomStore store) {
        List<BookingItem> active = bookings.stream()
            .filter(booking -> !"DIBATALKAN".equals(booking.getStatus())
                && !"DITOLAK".equals(booking.getStatus())
                && !"SELESAI".equals(booking.getStatus()))
            .collect(Collectors.toList());
        for (BookingItem booking : bookings) booking.setScheduleConflict(false);
        for (int i = 0; i < active.size(); i++) {
            BookingItem first = active.get(i);
            for (int j = i + 1; j < active.size(); j++) {
                BookingItem second = active.get(j);
                if (first.getDate().equals(second.getDate())
                        && first.getRoomId().equals(second.getRoomId())
                        && store.isTimeOverlap(first.getStartTime(), first.getEndTime(),
                            second.getStartTime(), second.getEndTime())) {
                    first.setScheduleConflict(true);
                    second.setScheduleConflict(true);
                }
            }
        }
    }

    public List<String> getScheduleUnits() {
        if (!"ADMIN".equals(currentUserRole)) return Collections.emptyList();
        return SimrtRoomStore.getInstance().getAllUsers().stream()
            .map(UserItem::getUnit)
            .filter(unit -> unit != null && !unit.trim().isEmpty())
            .distinct()
            .sorted(String.CASE_INSENSITIVE_ORDER)
            .collect(Collectors.toList());
    }

    @Command
    @NotifyChange({"scheduleUnitFilter", "scheduleCards"})
    public void setScheduleUnitFilter(@BindingParam("unit") String unit) {
        this.scheduleUnitFilter = unit == null || unit.trim().isEmpty() ? "ALL" : unit;
    }

    @Command
    @NotifyChange({"roomUsageRows", "unitUsageRows", "usageReportError", "usageReportBookingCount", "usageReportTotalMinutes", "usageReportTotalHoursLabel"})
    public void refreshUsageReports() {
        loadUsageReports();
    }

    private void loadUsageReports() {
        roomUsageRows = new ArrayList<>();
        unitUsageRows = new ArrayList<>();
        usageReportError = null;
        if (!"ADMIN".equals(currentUserRole)) return;
        if (usageReportStartDate == null || usageReportEndDate == null) {
            usageReportError = "Pilih tanggal awal dan akhir laporan.";
            return;
        }

        LocalDate startDate = LocalDate.parse(formatDateToIso(usageReportStartDate));
        LocalDate endDate = LocalDate.parse(formatDateToIso(usageReportEndDate));
        if (startDate.isAfter(endDate)) {
            usageReportError = "Tanggal awal tidak boleh melewati tanggal akhir.";
            return;
        }

        Set<String> includedStatuses = new HashSet<>();
        includedStatuses.add("DISETUJUI");
        includedStatuses.add("BERLANGSUNG");
        includedStatuses.add("SELESAI");

        Map<String, String> unitsByNip = new HashMap<>();
        for (UserItem user : SimrtRoomStore.getInstance().getAllUsers()) {
            unitsByNip.put(user.getNip(), user.getUnit());
        }

        Map<String, long[]> roomTotals = new HashMap<>();
        Map<String, long[]> unitTotals = new HashMap<>();
        List<BookingItem> reportBookings;
        try {
            reportBookings = SimrtRoomStore.getInstance().getBookingsForUsageReport();
        } catch (IllegalStateException e) {
            usageReportError = "Data laporan gagal dimuat dari database.";
            return;
        }
        for (BookingItem booking : reportBookings) {
            if (!includedStatuses.contains(booking.getStatus())) continue;
            LocalDate bookingDate = LocalDate.parse(booking.getDate());
            if (bookingDate.isBefore(startDate) || bookingDate.isAfter(endDate)) continue;

            long minutes = Duration.between(
                LocalTime.parse(booking.getStartTime()),
                LocalTime.parse(booking.getEndTime())
            ).toMinutes();
            if (minutes <= 0) {
                usageReportError = "Durasi peminjaman " + booking.getId() + " tidak valid; laporan tidak dapat dihitung.";
                roomUsageRows = new ArrayList<>();
                unitUsageRows = new ArrayList<>();
                return;
            }

            String roomName = booking.getRoomName() == null || booking.getRoomName().trim().isEmpty()
                ? "Ruangan tanpa nama" : booking.getRoomName().trim();
            String unitName = unitsByNip.get(booking.getBorrowerNip());
            if (unitName == null || unitName.trim().isEmpty()) unitName = "Tanpa unit";
            addUsage(roomTotals, roomName, minutes);
            addUsage(unitTotals, unitName.trim(), minutes);
        }
        roomUsageRows = toUsageRows(roomTotals);
        unitUsageRows = toUsageRows(unitTotals);
    }

    private void addUsage(Map<String, long[]> totals, String label, long minutes) {
        long[] summary = totals.computeIfAbsent(label, ignored -> new long[2]);
        summary[0]++;
        summary[1] += minutes;
    }

    private List<UsageReportRow> toUsageRows(Map<String, long[]> totals) {
        return totals.entrySet().stream()
            .map(entry -> new UsageReportRow(entry.getKey(), (int) entry.getValue()[0], entry.getValue()[1]))
            .sorted(Comparator.comparingInt(UsageReportRow::getBookingCount).reversed()
                .thenComparing(UsageReportRow::getLabel, String.CASE_INSENSITIVE_ORDER))
            .collect(Collectors.toList());
    }

    @Command
    @NotifyChange({"usageReportError"})
    public void downloadUsageReport() {
        loadUsageReports();
        if (usageReportError != null) {
            Clients.showNotification(usageReportError, "warning", null, "top_center", 2800);
            return;
        }

        String start = formatDateToIso(usageReportStartDate);
        String end = formatDateToIso(usageReportEndDate);
        StringBuilder csv = new StringBuilder("\uFEFFJenis;Nama;Jumlah Peminjaman;Total Durasi (jam)\r\n");
        appendUsageRows(csv, "Ruangan", roomUsageRows);
        appendUsageRows(csv, "Unit", unitUsageRows);
        Filedownload.save(csv.toString(), "text/csv;charset=UTF-8",
            "laporan-peminjaman-" + start + "-sampai-" + end + ".csv");
    }

    private void appendUsageRows(StringBuilder csv, String type, List<UsageReportRow> rows) {
        for (UsageReportRow row : rows) {
            csv.append(csvEscape(type)).append(';')
                .append(csvEscape(row.getLabel())).append(';')
                .append(row.getBookingCount()).append(';')
                .append(row.getTotalHoursLabel()).append("\r\n");
        }
    }

    private String csvEscape(String value) {
        String safe = value == null ? "" : value;
        if (!safe.isEmpty() && "=+-@\t\r".indexOf(safe.charAt(0)) >= 0) safe = "'" + safe;
        return "\"" + safe.replace("\"", "\"\"") + "\"";
    }

    public List<UsageReportRow> getRoomUsageRows() { return roomUsageRows; }
    public List<UsageReportRow> getUnitUsageRows() { return unitUsageRows; }
    public String getUsageReportError() { return usageReportError; }
    public int getUsageReportBookingCount() {
        return roomUsageRows.stream().mapToInt(UsageReportRow::getBookingCount).sum();
    }
    public long getUsageReportTotalMinutes() {
        return roomUsageRows.stream().mapToLong(UsageReportRow::getTotalMinutes).sum();
    }
    public String getUsageReportTotalHoursLabel() {
        return String.format(Locale.forLanguageTag("id-ID"), "%.1f",
            getUsageReportTotalMinutes() / 60.0);
    }

    public String getRoleBadgeText() {
        if ("ADMIN".equals(currentUserRole)) return "Admin Umum / IT";
        return "Staf Peminjam";
    }

    // ==================== STANDARD GETTERS & SETTERS ====================

    public String getCurrentUserName() { return currentUserName; }
    public String getCurrentUserNip() { return currentUserNip; }
    public String getCurrentUserRole() { return currentUserRole; }
    public String getActiveMenu() { return activeMenu; }
    public Date getFilterDate() { return filterDate; }
    public void setFilterDate(Date filterDate) { this.filterDate = filterDate; }
    public Date getFilterStartTime() { return filterStartTime; }
    public void setFilterStartTime(Date filterStartTime) { this.filterStartTime = filterStartTime; }
    public Date getFilterEndTime() { return filterEndTime; }
    public void setFilterEndTime(Date filterEndTime) { this.filterEndTime = filterEndTime; }
    public String getFilterSession() { return filterSession; }
    @NotifyChange({"filterSession", "filterStartTime", "filterEndTime", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms",
        "usedBookingsForFilterDate", "pagedUsedBookings", "usedTotalCount",
        "usedPageNumber", "usedRangeLabel", "canUsedPrev", "canUsedNext", "usedPageNumbers"})
    public void setFilterSession(String filterSession) {
        if (filterSession == null || !getSessionOptions().contains(filterSession)) return;
        String[] times = filterSession.split(" - ", 2);
        this.filterSession = filterSession;
        this.filterStartTime = parseTime(times[0]);
        this.filterEndTime = parseTime(times[1]);
        this.usedPageIndex = 0;
    }
    public String getFilterRoomId() { return filterRoomId; }
    @NotifyChange({"filterRoomId", "filterRoomLabel", "filteredRooms", "sortedFilteredRooms", "groupedMobileRooms",
        "usedBookingsForFilterDate", "pagedUsedBookings", "usedTotalCount",
        "usedPageNumber", "usedRangeLabel", "canUsedPrev", "canUsedNext", "usedPageNumbers"})
    public void setFilterRoomId(String filterRoomId) {
        this.filterRoomId = (filterRoomId == null || filterRoomId.trim().isEmpty()) ? "ALL" : filterRoomId;
        this.filterRoomLabel = resolveRoomLabel(this.filterRoomId);
        this.usedPageIndex = 0;
    }
    public String getFilterRoomLabel() { return filterRoomLabel; }
    public void setFilterRoomLabel(String filterRoomLabel) {
        this.filterRoomLabel = (filterRoomLabel == null || filterRoomLabel.trim().isEmpty())
            ? "Semua Ruangan" : filterRoomLabel.trim();
    }
    public String getFormRoomId() { return formRoomId; }
    public void setFormRoomId(String formRoomId) { this.formRoomId = formRoomId; }
    public Date getFormDate() { return formDate; }
    public void setFormDate(Date formDate) { this.formDate = formDate; }
    public Date getFormStartTime() { return formStartTime; }
    public void setFormStartTime(Date formStartTime) { this.formStartTime = formStartTime; }
    public Date getFormEndTime() { return formEndTime; }
    public void setFormEndTime(Date formEndTime) { this.formEndTime = formEndTime; }
    public String getFormStartHour() { return formStartHour; }
    public void setFormStartHour(String formStartHour) { this.formStartHour = formStartHour; }
    public String getFormStartMinute() { return formStartMinute; }
    public void setFormStartMinute(String formStartMinute) { this.formStartMinute = formStartMinute; }
    public String getFormDurationHour() { return formDurationHour; }
    public void setFormDurationHour(String formDurationHour) { this.formDurationHour = formDurationHour; }
    public String getFormDurationMinute() { return formDurationMinute; }
    public void setFormDurationMinute(String formDurationMinute) { this.formDurationMinute = formDurationMinute; }
    public String getFormTitle() { return formTitle; }
    public void setFormTitle(String formTitle) { this.formTitle = formTitle; }
    public String getFormNote() { return formNote; }
    public void setFormNote(String formNote) { this.formNote = formNote; }
    public boolean isRoomScheduleModalOpen() { return roomScheduleModalOpen; }
    public RoomItem getSelectedRoomForModal() { return selectedRoomForModal; }
    public Date getModalSelectedDate() { return modalSelectedDate; }
    public void setModalSelectedDate(Date modalSelectedDate) { this.modalSelectedDate = modalSelectedDate; }
    public String getModalSlotStatusFilter() { return modalSlotStatusFilter; }
    public boolean isNotificationModalOpen() { return notificationModalOpen; }
    public Date getScheduleStartDate() { return scheduleStartDate; }
    public void setScheduleStartDate(Date scheduleStartDate) { this.scheduleStartDate = scheduleStartDate; }
    public String getScheduleRoomFilter() { return scheduleRoomFilter; }
    public void setScheduleRoomFilter(String scheduleRoomFilter) { this.scheduleRoomFilter = scheduleRoomFilter; }
    public String getScheduleUnitFilter() { return scheduleUnitFilter; }
    public String getScheduleViewMode() { return scheduleViewMode; }
    public Date getUsageReportStartDate() { return usageReportStartDate; }
    public void setUsageReportStartDate(Date usageReportStartDate) { this.usageReportStartDate = usageReportStartDate; }
    public Date getUsageReportEndDate() { return usageReportEndDate; }
    public void setUsageReportEndDate(Date usageReportEndDate) { this.usageReportEndDate = usageReportEndDate; }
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

    // ==================== FITUR BUAT UNDANGAN (PEMINJAM) ====================

    @Command
    @NotifyChange({
        "activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle",
        "invitationModalOpen", "invitationBooking", "invitationTemplate",
        "invitationSignerPin", "invitationSignerTitle", "invitationSignerName",
        "invitationSearchQuery", "allInvitationSigners",
        "filteredInvitationUsers", "selectedInvitationUsers", "selectedInvitationCount"
    })
    public void openInvitationModal(@BindingParam("booking") BookingItem booking) {
        if (booking == null) return;
        this.invitationBooking = booking;
        this.invitationTemplate = "resmi";
        this.invitationSignerPin = "";
        this.invitationSignerTitle = booking.getBorrowerName() != null ? booking.getBorrowerName().trim() : "";
        this.invitationSignerName = currentUserName != null ? currentUserName : "";
        this.invitationSearchQuery = "";
        this.selectedInvitationNips = new LinkedHashSet<>();
        this.invitationModalOpen = true;
        this.activeMenu = "buat_undangan";
    }

    @Command
    @NotifyChange({"invitationSignerPin", "invitationSignerName", "invitationSignerTitle"})
    public void selectInvitationSigner(@BindingParam("pin") String pin) {
        this.invitationSignerPin = pin == null ? "" : pin.trim();
        ParafDirectoryService.ParafStaffItem staff = ParafDirectoryService.getInstance().findByPin(this.invitationSignerPin);
        if (staff != null) {
            this.invitationSignerName = staff.getName();
            if (!staff.getDisplayUnit().isEmpty()) {
                this.invitationSignerTitle = staff.getDisplayUnit();
            }
        }
    }

    @Command
    @NotifyChange({"activeMenu", "activePageUri", "activePageTitle", "activePageSubtitle", "invitationModalOpen"})
    public void closeInvitationModal() {
        this.invitationModalOpen = false;
        this.activeMenu = "pengajuan_saya";
    }

    @Command
    @NotifyChange({"filteredInvitationUsers", "selectedInvitationUsers", "selectedInvitationCount"})
    public void toggleInvitationStaff(@BindingParam("nip") String nip) {
        if (nip == null || nip.trim().isEmpty()) return;
        if (selectedInvitationNips.contains(nip)) {
            selectedInvitationNips.remove(nip);
        } else {
            selectedInvitationNips.add(nip);
        }
    }

    @Command
    @NotifyChange({"filteredInvitationUsers"})
    public void filterInvitationStaff() {
        // memicu refresh daftar petugas berdasarkan invitationSearchQuery
    }

    public boolean isInvitationStaffSelected(String nip) {
        return nip != null && selectedInvitationNips.contains(nip);
    }

    public List<ParafDirectoryService.ParafStaffItem> getAllInvitationSigners() {
        if (!invitationModalOpen) return Collections.emptyList();
        return ParafDirectoryService.getInstance().getDirectory();
    }

    public List<ParafDirectoryService.ParafStaffItem> getFilteredInvitationUsers() {
        if (!invitationModalOpen) return Collections.emptyList();
        List<ParafDirectoryService.ParafStaffItem> all = ParafDirectoryService.getInstance().getDirectory();
        String q = invitationSearchQuery == null ? "" : invitationSearchQuery.trim().toLowerCase();
        List<ParafDirectoryService.ParafStaffItem> result = new ArrayList<>();
        for (ParafDirectoryService.ParafStaffItem u : all) {
            if (!q.isEmpty()) {
                String name = u.getName().toLowerCase();
                String unit = u.getDisplayUnit().toLowerCase();
                if (!name.contains(q) && !unit.contains(q)) continue;
            }
            result.add(u);
        }
        return result;
    }

    public List<ParafDirectoryService.ParafStaffItem> getSelectedInvitationUsers() {
        if (selectedInvitationNips.isEmpty()) return Collections.emptyList();
        Map<String, ParafDirectoryService.ParafStaffItem> byPin = new HashMap<>();
        for (ParafDirectoryService.ParafStaffItem u : ParafDirectoryService.getInstance().getDirectory()) {
            byPin.put(u.getPin(), u);
        }
        List<ParafDirectoryService.ParafStaffItem> selected = new ArrayList<>();
        for (String pin : selectedInvitationNips) {
            ParafDirectoryService.ParafStaffItem u = byPin.get(pin);
            if (u != null) selected.add(u);
        }
        return selected;
    }

    public int getSelectedInvitationCount() {
        return selectedInvitationNips.size();
    }

    @Command
    public void printInvitation() {
        if (invitationBooking == null) return;
        List<ParafDirectoryService.ParafStaffItem> recipients = getSelectedInvitationUsers();
        if (recipients.isEmpty()) {
            Clients.showNotification("Pilih minimal 1 nama petugas terlebih dahulu.", "warning", null, "top_center", 2600);
            return;
        }

        String dayName = resolveIndonesianDay(invitationBooking.getDate());
        String dateLong = resolveIndonesianDateLong(invitationBooking.getDate());
        String todayLong = resolveIndonesianDateLong(LocalDate.now(APP_ZONE).toString());
        String startDot = invitationBooking.getStartTime() == null ? "" : invitationBooking.getStartTime().replace(':', '.');
        String endDot = invitationBooking.getEndTime() == null ? "" : invitationBooking.getEndTime().replace(':', '.');
        String timeText = "Pukul " + startDot + " - " + endDot + " WIB";

        String placeText = invitationBooking.getRoomName() == null ? "" : invitationBooking.getRoomName();
        for (RoomItem r : SimrtRoomStore.getInstance().getAllRooms()) {
            if (r.getId().equals(invitationBooking.getRoomId()) && r.getFloor() != null && !r.getFloor().trim().isEmpty()) {
                placeText = placeText + " " + r.getFloor().trim();
                break;
            }
        }

        boolean isResmi = !"singkat".equalsIgnoreCase(invitationTemplate);
        String signerTitle = invitationSignerTitle == null ? "" : invitationSignerTitle.trim();
        String signerName = (invitationSignerName == null || invitationSignerName.trim().isEmpty())
            ? "Penyelenggara" : invitationSignerName.trim();
        String signerParafRaw = ParafDirectoryService.getInstance().getParafBase64ByPin(invitationSignerPin);
        String signerParafSrc = normalizeParafDataUri(signerParafRaw);
        String agenda = invitationBooking.getTitle() == null ? "" : invitationBooking.getTitle().trim();
        String note = invitationBooking.getNote() == null ? "" : invitationBooking.getNote().trim();

        StringBuilder recHtml = new StringBuilder();
        for (int i = 0; i < recipients.size(); i++) {
            recHtml.append("<div class='rec-row'><span class='rec-no'>")
                .append(i + 1).append(".</span><span class='rec-name'>")
                .append(escapeHtmlInv(recipients.get(i).getName()))
                .append("</span></div>");
        }

        StringBuilder html = new StringBuilder();
        html.append("<!DOCTYPE html><html><head><meta charset='UTF-8'><title>Undangan - ")
            .append(escapeHtmlInv(agenda))
            .append("</title><style>")
            .append("@page{size:A4;margin:14mm 16mm;}")
            .append("body{font-family:'Times New Roman',Times,serif;color:#000;margin:0;background:#eef3f7;}")
            .append(".toolbar{position:sticky;top:0;background:#1682ab;color:#fff;padding:10px 18px;display:flex;justify-content:space-between;align-items:center;font-family:Arial,sans-serif;}")
            .append(".toolbar button{background:#fff;color:#102a3c;border:none;border-radius:8px;padding:8px 14px;font-weight:700;cursor:pointer;margin-left:8px;}")
            .append(".sheet{width:210mm;min-height:297mm;margin:16px auto;background:#fff;padding:16mm 18mm;box-sizing:border-box;box-shadow:0 6px 24px rgba(16,42,60,.12);}")
            .append(".kop{display:flex;align-items:center;gap:14px;}")
            .append(".kop img{width:62px;height:62px;object-fit:contain;}")
            .append(".kop-title{font-family:Arial,sans-serif;font-size:18px;font-weight:700;margin:0;}")
            .append(".kop-sub{font-family:Arial,sans-serif;font-size:11px;margin:3px 0 0;}")
            .append(".line-thick{height:3px;background:#000;margin-top:8px;}")
            .append(".line-thin{height:1px;background:#000;margin-top:2px;margin-bottom:22px;}")
            .append(".cols{display:flex;gap:28px;align-items:flex-start;}")
            .append(".col-left{flex:0 0 38%;font-size:13.5px;line-height:1.5;}")
            .append(".col-right{flex:1;font-size:14.5px;line-height:1.65;}")
            .append(".rec-row{display:flex;gap:6px;margin-bottom:4px;}")
            .append(".rec-no{min-width:22px;}")
            .append(".und-title{font-size:17px;font-weight:700;font-style:italic;text-decoration:underline;margin:0 0 18px;}")
            .append(".salam{font-style:italic;margin:0 0 14px;}")
            .append(".detail-table{border-collapse:collapse;margin:14px 0 18px;width:100%;}")
            .append(".detail-table td{vertical-align:top;padding:3px 0;font-size:14.5px;}")
            .append(".detail-table td.lbl{width:76px;}")
            .append(".detail-table td.sep{width:16px;}")
            .append(".sign{margin-top:34px;}")
            .append(".sign-space{height:64px;}")
            .append("@media print{body{background:#fff;}.toolbar{display:none;}.sheet{margin:0;width:auto;min-height:auto;padding:0;box-shadow:none;}}")
            .append("</style></head><body>")
            .append("<div class='toolbar'><strong>Pratinjau Surat Undangan — RSU PKU Muhammadiyah Bantul</strong>")
            .append("<div><button onclick='window.print()'>Cetak / Simpan PDF</button><button onclick='window.close()'>Tutup</button></div></div>")
            .append("<div class='sheet'>")
            .append("<div class='kop'><img src='assets/images/logo_pku_bantul.jpg' alt='Logo PKU'/><div>")
            .append("<p class='kop-title'>RSU PKU MUHAMMADIYAH BANTUL</p>")
            .append("<p class='kop-sub'>Jl. Jend. Sudirman 124 Bantul Yogyakarta 55711 Telp: 367 437 Fax: 368586</p>")
            .append("</div></div><div class='line-thick'></div><div class='line-thin'></div>")
            .append("<div class='cols'><div class='col-left'>")
            .append("<div>Kepada yth</div><div>Bapak/Ibu/Saudara</div><div style='margin:10px 0;'>")
            .append(recHtml)
            .append("</div><div>di PKU Bantul</div></div>")
            .append("<div class='col-right'><p class='und-title'>UNDANGAN</p>");
        if (isResmi) {
            html.append("<p class='salam'>Assalaamu'alaikum wr. wb</p>");
        }
        html.append("<p style='text-align:justify;margin:0;'>")
            .append(isResmi
                ? "Mengharap kehadiran Bapak/Ibu/Saudara pada pertemuan yang Insya Allah akan kami selenggarakan pada :"
                : "Dengan hormat, kami mengharap kehadiran Bapak/Ibu/Saudara pada kegiatan koordinasi yang akan dilaksanakan pada :")
            .append("</p><table class='detail-table'>")
            .append("<tr><td class='lbl'>Hari</td><td class='sep'>:</td><td>").append(escapeHtmlInv(dayName)).append("</td></tr>")
            .append("<tr><td class='lbl'>Tanggal</td><td class='sep'>:</td><td>").append(escapeHtmlInv(dateLong)).append("</td></tr>")
            .append("<tr><td class='lbl'>Waktu</td><td class='sep'>:</td><td>").append(escapeHtmlInv(timeText)).append("</td></tr>")
            .append("<tr><td class='lbl'>Tempat</td><td class='sep'>:</td><td>").append(escapeHtmlInv(placeText)).append("</td></tr>")
            .append("<tr><td class='lbl'>Agenda</td><td class='sep'>:</td><td>").append(escapeHtmlInv(agenda)).append("</td></tr>");
        if (!note.isEmpty()) {
            html.append("<tr><td class='lbl'>Catatan</td><td class='sep'>:</td><td>").append(escapeHtmlInv(note)).append("</td></tr>");
        }
        html.append("</table><p style='text-align:justify;margin:0 0 10px;'>Atas perhatian dan kehadiran Bpk/Ibu/Sdr kami ucapkan terima kasih.</p>");
        if (isResmi) {
            html.append("<p class='salam'>Wassalaamu'alaikum wr. wb.</p>");
        }
        html.append("<div class='sign'><div>Bantul, ").append(escapeHtmlInv(todayLong)).append("</div>");
        if (!signerTitle.isEmpty()) {
            html.append("<div>").append(escapeHtmlInv(signerTitle)).append("</div>");
        }
        if (!signerParafSrc.isEmpty()) {
            html.append("<div style='height:110px;display:flex;align-items:center;margin:4px 0;'>")
                .append("<img src='").append(signerParafSrc)
                .append("' alt='Paraf' onerror='this.style.display=\"none\"' style='height:105px;max-width:240px;object-fit:contain;'/>")
                .append("</div>");
        } else {
            html.append("<div class='sign-space'></div>");
        }
        html.append("<div><strong>").append(escapeHtmlInv(signerName)).append("</strong></div></div>")
            .append("</div></div></div></body></html>");

        String js = "(function(){var w=window.open('','_blank','width=900,height=780');"
            + "if(!w){alert('Izinkan pop-up browser untuk membuka pratinjau surat undangan.');return;}"
            + "w.document.open();w.document.write('" + escapeJsInv(html.toString()) + "');w.document.close();})();";
        Clients.evalJavaScript(js);
    }

    private String resolveIndonesianDay(String isoDate) {
        try {
            LocalDate d = LocalDate.parse(isoDate);
            String[] days = {"Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu", "Minggu"};
            return days[d.getDayOfWeek().getValue() - 1];
        } catch (Exception e) {
            return "-";
        }
    }

    private String resolveIndonesianDateLong(String isoDate) {
        try {
            LocalDate d = LocalDate.parse(isoDate);
            String[] months = {"Januari", "Februari", "Maret", "April", "Mei", "Juni",
                "Juli", "Agustus", "September", "Oktober", "November", "Desember"};
            return d.getDayOfMonth() + " " + months[d.getMonthValue() - 1] + " " + d.getYear();
        } catch (Exception e) {
            return isoDate == null ? "" : isoDate;
        }
    }

    private String escapeHtmlInv(String s) {
        if (s == null) return "";
        return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
            .replace("\"", "&quot;").replace("'", "&#39;");
    }

    private String escapeJsInv(String s) {
        if (s == null) return "";
        return s.replace("\\", "\\\\").replace("'", "\\'").replace("\n", "\\n").replace("\r", "");
    }

    private String normalizeParafDataUri(String raw) {
        if (raw == null) return "";
        String cleaned = raw.trim().replaceAll("\\s+", "");
        if (cleaned.isEmpty() || cleaned.length() == 65535) return "";
        if (cleaned.startsWith("data:image/")) return cleaned;
        return "data:image/png;base64," + cleaned;
    }

    public String getInvitationSignerPin() { return invitationSignerPin; }
    public void setInvitationSignerPin(String invitationSignerPin) { this.invitationSignerPin = invitationSignerPin; }
    public boolean isInvitationModalOpen() { return invitationModalOpen; }
    public BookingItem getInvitationBooking() { return invitationBooking; }
    public String getInvitationTemplate() { return invitationTemplate; }
    public void setInvitationTemplate(String invitationTemplate) { this.invitationTemplate = invitationTemplate; }
    public String getInvitationSignerTitle() { return invitationSignerTitle; }
    public void setInvitationSignerTitle(String invitationSignerTitle) { this.invitationSignerTitle = invitationSignerTitle; }
    public String getInvitationSignerName() { return invitationSignerName; }
    public void setInvitationSignerName(String invitationSignerName) { this.invitationSignerName = invitationSignerName; }
    public String getInvitationSearchQuery() { return invitationSearchQuery; }
    public void setInvitationSearchQuery(String invitationSearchQuery) { this.invitationSearchQuery = invitationSearchQuery; }

}