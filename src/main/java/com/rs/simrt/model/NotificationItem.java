package com.rs.simrt.model;

import java.io.Serializable;

public class NotificationItem implements Serializable {
    private String id;
    private String targetRole; // PEMINJAM, PENGELOLA, ADMIN, atau ALL
    private String title;
    private String message;
    private String timeLabel;
    private String category;   // INFO, WARNING, URGENT
    private boolean read;

    public NotificationItem(String id, String targetRole, String title, String message, String timeLabel, String category, boolean read) {
        this.id = id;
        this.targetRole = targetRole;
        this.title = title;
        this.message = message;
        this.timeLabel = timeLabel;
        this.category = category;
        this.read = read;
    }

    public String getId() { return id; }
    public String getTargetRole() { return targetRole; }
    public String getTitle() { return title; }
    public String getMessage() { return message; }
    public String getTimeLabel() { return timeLabel; }
    public String getCategory() { return category; }
    public boolean isRead() { return read; }
    public void setRead(boolean read) { this.read = read; }
}