package com.rs.simrt.model;

import java.io.Serializable;

public class UserItem implements Serializable {
    private String nip;
    private String fullName;
    private String unit;
    private String role; // PEMINJAM, PENGELOLA, ADMIN
    private boolean active;

    public UserItem(String nip, String fullName, String unit, String role, boolean active) {
        this.nip = nip;
        this.fullName = fullName;
        this.unit = unit;
        this.role = role;
        this.active = active;
    }

    public String getNip() { return nip; }
    public String getFullName() { return fullName; }
    public void setFullName(String fullName) { this.fullName = fullName; }
    public String getUnit() { return unit; }
    public void setUnit(String unit) { this.unit = unit; }
    public String getRole() { return role; }
    public void setRole(String role) { this.role = role; }
    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }

    public String getRoleLabel() {
        if ("PENGELOLA".equals(role)) return "Pengelola Ruangan";
        if ("ADMIN".equals(role)) return "Admin";
        return "Staf Peminjam";
    }

    public String getStatusLabel() {
        return active ? "Aktif" : "Nonaktif";
    }
}
