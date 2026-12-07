package com.rs.simrt.model;

import java.io.Serializable;

public class BuildingItem implements Serializable {
    private String code;
    private String name;
    private int floorCount;
    private boolean active;

    public BuildingItem(String code, String name, int floorCount, boolean active) {
        this.code = code;
        this.name = name;
        this.floorCount = floorCount;
        this.active = active;
    }

    public String getCode() { return code; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public int getFloorCount() { return floorCount; }
    public void setFloorCount(int floorCount) { this.floorCount = floorCount; }
    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }

    public String getStatusLabel() {
        return active ? "Aktif" : "Nonaktif";
    }
}