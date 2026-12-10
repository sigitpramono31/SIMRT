package com.rs.simrt.model;

import java.io.Serializable;

public class HourlySlotItem implements Serializable {
    private String timeRange;      // Contoh: "07:00 - 08:00"
    private String startTime;      // Contoh: "07:00"
    private String endTime;        // Contoh: "08:00"
    private String borrowerName;
    private String activityTitle;  // Nama kegiatan atau "Tersedia (Kosong)"
    private boolean occupied;
    private boolean maintenance;
    private boolean past;

    public HourlySlotItem(String timeRange, String startTime, String endTime,
                          String borrowerName, String activityTitle, boolean occupied, boolean maintenance,
                          boolean past) {
        this.timeRange = timeRange;
        this.startTime = startTime;
        this.endTime = endTime;
        this.borrowerName = borrowerName;
        this.activityTitle = activityTitle;
        this.occupied = occupied;
        this.maintenance = maintenance;
        this.past = past;
    }

    public String getTimeRange() { return timeRange; }
    public String getStartTime() { return startTime; }
    public String getEndTime() { return endTime; }
    public String getBorrowerName() { return borrowerName; }
    public String getActivityTitle() { return activityTitle; }
    public boolean isOccupied() { return occupied; }
    public boolean isMaintenance() { return maintenance; }
    public boolean isPast() { return past; }
    public boolean isSelectable() { return !occupied && !maintenance; }
}
