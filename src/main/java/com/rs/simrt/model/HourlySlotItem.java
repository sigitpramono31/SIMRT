package com.rs.simrt.model;

import java.io.Serializable;

public class HourlySlotItem implements Serializable {
    private String timeRange;      // Contoh: "07:00 - 08:00"
    private String startTime;      // Contoh: "07:00"
    private String endTime;        // Contoh: "08:00"
    private String borrowerName;   // Nama peminjam atau "—"
    private String activityTitle;  // Nama kegiatan atau "Tersedia (Kosong)"
    private boolean occupied;
    private boolean maintenance;

    public HourlySlotItem(String timeRange, String startTime, String endTime,
                          String borrowerName, String activityTitle, boolean occupied, boolean maintenance) {
        this.timeRange = timeRange;
        this.startTime = startTime;
        this.endTime = endTime;
        this.borrowerName = borrowerName;
        this.activityTitle = activityTitle;
        this.occupied = occupied;
        this.maintenance = maintenance;
    }

    public String getTimeRange() { return timeRange; }
    public String getStartTime() { return startTime; }
    public String getEndTime() { return endTime; }
    public String getBorrowerName() { return borrowerName; }
    public String getActivityTitle() { return activityTitle; }
    public boolean isOccupied() { return occupied; }
    public boolean isMaintenance() { return maintenance; }
}
