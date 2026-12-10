package com.rs.simrt.model;

import java.io.Serializable;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.Locale;

public class NotificationItem implements Serializable {
    private static final ZoneId APP_ZONE = ZoneId.of("Asia/Jakarta");
    private static final DateTimeFormatter TIME_FORMAT = DateTimeFormatter.ofPattern("HH:mm", new Locale("id", "ID"));
    private static final DateTimeFormatter DATE_TIME_FORMAT = DateTimeFormatter.ofPattern("d MMM yyyy, HH:mm", new Locale("id", "ID"));

    private String id;
    private String targetRole; // PEMINJAM, PENGELOLA, ADMIN, atau ALL
    private String title;
    private String message;
    private String timeLabel;
    private String category;   // INFO, WARNING, URGENT
    private boolean read;
    private long createdAtMillis;

    public NotificationItem(String id, String targetRole, String title, String message, String timeLabel, String category, boolean read) {
        this.id = id;
        this.targetRole = targetRole;
        this.title = title;
        this.message = message;
        this.timeLabel = timeLabel;
        this.category = category;
        this.read = read;
        this.createdAtMillis = extractCreatedAtMillis(id);
    }

    private static long extractCreatedAtMillis(String id) {
        if (id == null || !id.startsWith("NT-")) return 0L;
        int separator = id.indexOf('-', 3);
        if (separator < 0) return 0L;
        try {
            return Long.parseLong(id.substring(3, separator));
        } catch (NumberFormatException e) {
            return 0L;
        }
    }

    private LocalDate getCreatedDate() {
        return createdAtMillis > 0
            ? Instant.ofEpochMilli(createdAtMillis).atZone(APP_ZONE).toLocalDate()
            : null;
    }

    public String getPeriodLabel() {
        LocalDate createdDate = getCreatedDate();
        if (createdDate == null) return "";
        LocalDate today = LocalDate.now(APP_ZONE);
        if (createdDate.equals(today)) return "Hari ini";
        if (!createdDate.isBefore(today.minusDays(7))) return "7 hari terakhir";
        return !createdDate.isBefore(today.minusDays(30)) ? "30 hari terakhir" : "";
    }

    public String getTimeLabel() {
        if (createdAtMillis <= 0) return timeLabel;
        Instant createdAt = Instant.ofEpochMilli(createdAtMillis);
        LocalDate createdDate = createdAt.atZone(APP_ZONE).toLocalDate();
        LocalDate today = LocalDate.now(APP_ZONE);
        String time = TIME_FORMAT.format(createdAt.atZone(APP_ZONE));
        if (createdDate.equals(today)) return "Hari ini, " + time;
        if (createdDate.equals(today.minusDays(1))) return "Kemarin, " + time;
        return DATE_TIME_FORMAT.format(createdAt.atZone(APP_ZONE));
    }

    public long getCreatedAtMillis() { return createdAtMillis; }

    public String getId() { return id; }
    public String getTargetRole() { return targetRole; }
    public String getTitle() { return title; }
    public String getMessage() { return message; }
    public String getCategory() { return category; }
    public boolean isRead() { return read; }
    public void setRead(boolean read) { this.read = read; }
}
