package com.rs.simrt.model;

import java.io.Serializable;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.Locale;
import java.util.ArrayList;
import java.util.List;

public class DayScheduleCard implements Serializable {
    private String date;
    private List<BookingItem> items = new ArrayList<>();

    public DayScheduleCard(String date) {
        this.date = date;
    }

    public String getDate() { return date; }
    public String getDateLabel() {
        return LocalDate.parse(date)
            .format(DateTimeFormatter.ofPattern("EEEE, d MMMM yyyy", Locale.forLanguageTag("id-ID")));
    }
    public List<BookingItem> getItems() { return items; }
}