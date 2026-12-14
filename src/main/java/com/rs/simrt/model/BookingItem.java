package com.rs.simrt.model;

import java.io.Serializable;

public class BookingItem implements Serializable {
    private String id;
    private String roomId;
    private String roomName;
    private String borrowerNip;
    private String borrowerName;
    private String title;
    private String date;       // Format YYYY-MM-DD
    private String startTime;  // Format HH:mm
    private String endTime;    // Format HH:mm
    private String urgency;    // RUTIN atau DARURAT
    private String status;     // BERLANGSUNG, DISETUJUI, MENUNGGU (data lama), SELESAI, DITOLAK, DIBATALKAN
    private String note;
    private boolean damageReported;
    private boolean scheduleConflict;

    public BookingItem(String id, String roomId, String roomName, String borrowerName,
                       String title, String date, String startTime, String endTime,
                       String urgency, String status, String note) {
        this(id, roomId, roomName, null, borrowerName, title, date, startTime, endTime, urgency, status, note);
    }

    public BookingItem(String id, String roomId, String roomName, String borrowerNip, String borrowerName,
                       String title, String date, String startTime, String endTime,
                       String urgency, String status, String note) {
        this.id = id;
        this.roomId = roomId;
        this.roomName = roomName;
        this.borrowerNip = borrowerNip;
        this.borrowerName = borrowerName;
        this.title = title;
        this.date = date;
        this.startTime = startTime;
        this.endTime = endTime;
        this.urgency = urgency;
        this.status = status;
        this.note = note;
        this.damageReported = false;
    }

    public String getStatusDisplay() {
        switch (status) {
            case "BERLANGSUNG": return "Sedang Berlangsung";
            case "DISETUJUI": return "Terjadwal";
            case "MENUNGGU": return "Menunggu (data lama)";
            case "SELESAI": return "Selesai";
            case "DITOLAK": return "Ditolak";
            case "DIBATALKAN": return "Dibatalkan";
            case "RESCHEDULE_REQUIRED": return "Perlu Reschedule";
            default: return status;
        }
    }
    
    public String getStatusLabel() {
        if (status == null) return "-";
        switch (status) {
            case "BERLANGSUNG": return "Berlangsung";
            case "DISETUJUI": return "Terjadwal";
            case "MENUNGGU": return "Menunggu (data lama)";
            case "DITOLAK": return "Ditolak";
            case "DIBATALKAN": return "Dibatalkan";
            case "SELESAI": return "Selesai";
            case "RESCHEDULE_REQUIRED": return "Perlu Jadwal Ulang";
            default: return status;
        }
    }

    public String getId() { return id; }
    public String getRoomId() { return roomId; }
    public void setRoomId(String roomId) { this.roomId = roomId; }
    public String getRoomName() { return roomName; }
    public void setRoomName(String roomName) { this.roomName = roomName; }
    public String getBorrowerNip() { return borrowerNip; }
    public String getBorrowerName() { return borrowerName; }
    public String getTitle() { return title; }
    public String getDate() { return date; }
    public void setDate(String date) { this.date = date; }
    public String getStartTime() { return startTime; }
    public void setStartTime(String startTime) { this.startTime = startTime; }
    public String getEndTime() { return endTime; }
    public void setEndTime(String endTime) { this.endTime = endTime; }
    public String getUrgency() { return urgency; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public String getNote() { return note; }
    public void setNote(String note) { this.note = note; }
    public boolean isDamageReported() { return damageReported; }
    public void setDamageReported(boolean damageReported) { this.damageReported = damageReported; }
    public boolean isScheduleConflict() { return scheduleConflict; }
    public void setScheduleConflict(boolean scheduleConflict) { this.scheduleConflict = scheduleConflict; }
}
