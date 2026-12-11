package com.rs.simrt.config;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

public class DatabaseHelper {

    private static final String URL = setting(
        "SIMRT_DB_URL",
        "jdbc:mysql://localhost:3306/db_simrt?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=Asia/Jakarta"
    );
    private static final String USER = setting("SIMRT_DB_USER", "root");
    private static final String PASS = setting("SIMRT_DB_PASSWORD", "");

    private static String setting(String name, String defaultValue) {
        String value = System.getenv(name);
        return value == null ? defaultValue : value;
    }

    static {
        try {
            Class.forName("com.mysql.cj.jdbc.Driver");
        } catch (ClassNotFoundException e) {
            throw new RuntimeException("Driver MySQL JDBC tidak ditemukan! Pastikan mysql-connector-j sudah ditambahkan ke Libraries.", e);
        }
    }

    public static Connection getConnection() throws SQLException {
        return DriverManager.getConnection(URL, USER, PASS);
    }
}