package com.rs.simrt.model;

import java.io.Serializable;

public class BookingHistoryItem implements Serializable {
    private final String eventType;
    private final String fromStatus;
    private final String toStatus;
    private final String description;
    private final String actorName;
    private final String actorNip;
    private final String actorRole;
    private final String changedAt;

    public BookingHistoryItem(String eventType, String fromStatus, String toStatus,
                              String description, String actorName, String actorNip, String actorRole,
                              String changedAt) {
        this.eventType = eventType;
        this.fromStatus = fromStatus;
        this.toStatus = toStatus;
        this.description = description;
        this.actorName = actorName;
        this.actorNip = actorNip;
        this.actorRole = actorRole;
        this.changedAt = changedAt;
    }

    public String getEventType() { return eventType; }
    public String getFromStatus() { return fromStatus; }
    public String getToStatus() { return toStatus; }
    public String getFromStatusLabel() { return statusLabel(fromStatus); }
    public String getToStatusLabel() { return statusLabel(toStatus); }
    public String getDescription() { return description; }
    public String getActorName() { return actorName; }
    public String getActorNip() { return actorNip; }
    public String getActorRole() { return actorRole; }
    public String getChangedAt() { return changedAt; }

    private String statusLabel(String status) {
        if (status == null || status.isEmpty()) return "";
        switch (status) {
            case "MENUNGGU": return "Menunggu (data lama)";
            case "DISETUJUI": return "Terjadwal";
            case "BERLANGSUNG": return "Berlangsung";
            case "SELESAI": return "Selesai";
            case "DITOLAK": return "Ditolak";
            case "DIBATALKAN": return "Dibatalkan";
            case "RESCHEDULE_REQUIRED": return "Perlu jadwal ulang";
            default: return status;
        }
    }
}
