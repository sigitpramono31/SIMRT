package com.rs.simrt.model;

import java.io.Serializable;

public class BookingLogItem implements Serializable {
    private final long historyId;
    private final String bookingId;
    private final String eventType;
    private final String fromStatus;
    private final String toStatus;
    private final String description;
    private final String actorName;
    private final String actorNip;
    private final String actorRole;
    private final String changedAt;
    private final boolean archived;
    private final String roomId;
    private final String roomName;
    private final String building;
    private final String floor;
    private final String borrowerName;
    private final String borrowerNip;
    private final String title;
    private final String bookingDate;
    private final String startTime;
    private final String endTime;
    private final String urgency;
    private final String bookingStatus;
    private final String note;

    public BookingLogItem(long historyId, String bookingId, String eventType, String fromStatus,
                          String toStatus, String description, String actorName, String actorNip,
                          String actorRole, String changedAt, boolean archived, String roomId,
                          String roomName, String building, String floor, String borrowerName,
                          String borrowerNip, String title, String bookingDate, String startTime,
                          String endTime, String urgency, String bookingStatus, String note) {
        this.historyId = historyId;
        this.bookingId = bookingId;
        this.eventType = eventType;
        this.fromStatus = fromStatus;
        this.toStatus = toStatus;
        this.description = description;
        this.actorName = actorName;
        this.actorNip = actorNip;
        this.actorRole = actorRole;
        this.changedAt = changedAt;
        this.archived = archived;
        this.roomId = roomId;
        this.roomName = roomName;
        this.building = building;
        this.floor = floor;
        this.borrowerName = borrowerName;
        this.borrowerNip = borrowerNip;
        this.title = title;
        this.bookingDate = bookingDate;
        this.startTime = startTime;
        this.endTime = endTime;
        this.urgency = urgency;
        this.bookingStatus = bookingStatus;
        this.note = note;
    }

    public long getHistoryId() { return historyId; }
    public String getBookingId() { return bookingId; }
    public String getEventType() { return eventType; }
    public String getEventLabel() {
        return "STATUS".equals(eventType) ? "Perubahan status" : eventType;
    }
    public String getFromStatus() { return fromStatus; }
    public String getToStatus() { return toStatus; }
    public String getFromStatusLabel() { return statusLabel(fromStatus); }
    public String getToStatusLabel() { return statusLabel(toStatus); }
    public String getDescription() { return description; }
    public String getActorName() { return actorName; }
    public String getActorNip() { return actorNip; }
    public String getActorRole() { return actorRole; }
    public String getChangedAt() { return changedAt; }
    public boolean isArchived() { return archived; }
    public String getRoomId() { return roomId; }
    public String getRoomName() { return roomName; }
    public String getBuilding() { return building; }
    public String getFloor() { return floor; }
    public String getLocation() {
        String buildingName = building == null ? "" : building.trim();
        String floorName = floor == null ? "" : floor.trim();
        if (buildingName.isEmpty()) return floorName;
        if (floorName.isEmpty()) return buildingName;
        return buildingName + " · " + floorName;
    }
    public String getBorrowerName() { return borrowerName; }
    public String getBorrowerNip() { return borrowerNip; }
    public String getTitle() { return title; }
    public String getBookingDate() { return bookingDate; }
    public String getStartTime() { return startTime; }
    public String getEndTime() { return endTime; }
    public String getUrgency() { return urgency; }
    public String getBookingStatus() { return bookingStatus; }
    public String getBookingStatusLabel() { return statusLabel(bookingStatus); }
    public String getNote() { return note; }

    private String statusLabel(String status) {
        if (status == null || status.isEmpty()) return "-";
        switch (status) {
            case "MENUNGGU": return "Menunggu";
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
