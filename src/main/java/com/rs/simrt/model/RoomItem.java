package com.rs.simrt.model;

import java.io.Serializable;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;

public class RoomItem implements Serializable {
    private String id;
    private String name;
    private String building;
    private String floor;
    private int capacity;
    private String statusCode;      // TERSEDIA, TERISI, SUDAH_DIPINJAM, RUSAK
    private String statusLabel;     // Tersedia, Terisi, Sudah Dipinjam, Ditutup sementara
    private String statusDetail;    // Info jam peminjaman atau kerusakan
    private String nextSessionStart;
    private String nextSessionEnd;
    private boolean maintenanceMode;
    private String maintenanceReason;
    private List<String> managers = new ArrayList<>();

    public RoomItem(String id, String name, String building, String floor, int capacity) {
        this.id = id;
        this.name = name;
        this.building = building;
        this.floor = floor;
        this.capacity = capacity;
        this.statusCode = "TERSEDIA";
        this.statusLabel = "Tersedia";
        this.statusDetail = "Siap digunakan";
        this.maintenanceMode = false;
        this.maintenanceReason = "";
    }

    public String getId() { return id; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getBuilding() { return building; }
    public void setBuilding(String building) { this.building = building; }
    public String getFloor() { return floor; }
    public void setFloor(String floor) { this.floor = floor; }
    public String getLocation() {
        String buildingName = building == null ? "" : building.trim();
        String floorName = floor == null ? "" : floor.trim();
        if (buildingName.isEmpty()) return floorName;
        if (floorName.isEmpty()) return buildingName;
        return buildingName + " · " + floorName;
    }
    public int getCapacity() { return capacity; }
    public void setCapacity(int capacity) { this.capacity = capacity; }
    public String getStatusCode() { return statusCode; }
    public void setStatusCode(String statusCode) { this.statusCode = statusCode; }
    public String getStatusLabel() { return statusLabel; }
    public void setStatusLabel(String statusLabel) { this.statusLabel = statusLabel; }
    public String getStatusDetail() { return statusDetail; }
    public void setStatusDetail(String statusDetail) { this.statusDetail = statusDetail; }
    public String getNextSessionStart() { return nextSessionStart; }
    public void setNextSessionStart(String nextSessionStart) { this.nextSessionStart = nextSessionStart; }
    public String getNextSessionEnd() { return nextSessionEnd; }
    public void setNextSessionEnd(String nextSessionEnd) { this.nextSessionEnd = nextSessionEnd; }
    public boolean isMaintenanceMode() { return maintenanceMode; }
    public void setMaintenanceMode(boolean maintenanceMode) { this.maintenanceMode = maintenanceMode; }
    public String getMaintenanceReason() { return maintenanceReason; }
    public void setMaintenanceReason(String maintenanceReason) { this.maintenanceReason = maintenanceReason; }
    public List<String> getManagers() { return managers; }

    @Override
    public boolean equals(Object other) {
        if (this == other) return true;
        if (!(other instanceof RoomItem)) return false;
        RoomItem that = (RoomItem) other;
        return Objects.equals(id, that.id);
    }

    @Override
    public int hashCode() {
        return Objects.hashCode(id);
    }

    public String getManagersText() {
        return managers.isEmpty() ? "Belum ditentukan" : String.join(", ", managers);
    }
}
