package com.rs.simrt.model;

import java.io.Serializable;
import java.util.Locale;

public class UsageReportRow implements Serializable {
    private final String label;
    private final int bookingCount;
    private final long totalMinutes;

    public UsageReportRow(String label, int bookingCount, long totalMinutes) {
        this.label = label;
        this.bookingCount = bookingCount;
        this.totalMinutes = totalMinutes;
    }

    public String getLabel() { return label; }
    public int getBookingCount() { return bookingCount; }
    public long getTotalMinutes() { return totalMinutes; }
    public String getTotalHoursLabel() {
        return String.format(Locale.forLanguageTag("id-ID"), "%.1f", totalMinutes / 60.0);
    }
}
