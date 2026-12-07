package com.rs.simrt.model;

import java.io.Serializable;
import java.util.ArrayList;
import java.util.List;

public class DayScheduleCard implements Serializable {
    private String date;
    private List<BookingItem> items = new ArrayList<>();

    public DayScheduleCard(String date) {
        this.date = date;
    }

    public String getDate() { return date; }
    public List<BookingItem> getItems() { return items; }
}