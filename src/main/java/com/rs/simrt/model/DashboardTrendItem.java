package com.rs.simrt.model;

import java.io.Serializable;

public class DashboardTrendItem implements Serializable {
    private final String label;
    private final int count;
    private final int percentage;

    public DashboardTrendItem(String label, int count, int percentage) {
        this.label = label;
        this.count = count;
        this.percentage = percentage;
    }

    public String getLabel() { return label; }
    public int getCount() { return count; }
    public int getPercentage() { return percentage; }
    public String getBarStyle() { return "width:" + percentage + "%"; }
}
