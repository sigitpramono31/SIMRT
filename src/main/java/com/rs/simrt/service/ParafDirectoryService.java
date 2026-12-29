package com.rs.simrt.service;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import com.rs.simrt.model.UserItem;
import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.Serializable;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Mengambil daftar petugas & dokter aktif beserta paraf (base64) dari service eksternal
 * GET /arsip/api/paraf dengan caching 5 menit dan fallback aman ke tabel users lokal.
 */
public class ParafDirectoryService {

    public static class ParafStaffItem implements Serializable {
        private static final long serialVersionUID = 1L;
        private final String pin;
        private final String name;
        private final String unit;
        private final String tabel;
        private final String parafBase64;

        public ParafStaffItem(String pin, String name, String unit, String tabel, String parafBase64) {
            this.pin = pin == null ? "" : pin.trim();
            this.name = name == null ? "" : name.trim();
            this.unit = unit == null ? "" : unit.trim();
            this.tabel = tabel == null ? "" : tabel.trim();
            this.parafBase64 = parafBase64 == null ? "" : parafBase64.trim();
        }

        public String getPin() { return pin; }
        public String getName() { return name; }
        public String getUnit() { return unit; }
        public String getTabel() { return tabel; }
        public String getParafBase64() { return parafBase64; }
        public boolean isHasParaf() {
            return !parafBase64.isEmpty() && parafBase64.length() != 65535;
        }

        public String getDisplayUnit() {
            if (!unit.isEmpty()) return unit;
            if ("dokter".equalsIgnoreCase(tabel)) return "Dokter";
            return "";
        }
    }

    private static final String DEFAULT_API_URL = "http://192.168.0.189:3010/arsip/api/paraf";
    private static final String DEFAULT_API_HEADER = "X-API-Key";
    private static final long CACHE_TTL_MS = 5 * 60 * 1000L; // 5 menit
    private static final long FAILURE_COOLDOWN_MS = 2 * 60 * 1000L; // 2 menit

    private static final ParafDirectoryService INSTANCE = new ParafDirectoryService();

    private volatile List<ParafStaffItem> cachedItems = Collections.emptyList();
    private volatile long cachedAtMs = 0L;
    private volatile long lastFailureAtMs = 0L;

    private ParafDirectoryService() {}

    public static ParafDirectoryService getInstance() {
        return INSTANCE;
    }

    public List<ParafStaffItem> getDirectory() {
        long now = System.currentTimeMillis();
        if (!cachedItems.isEmpty() && (now - cachedAtMs) < CACHE_TTL_MS) {
            return cachedItems;
        }
        if (lastFailureAtMs > 0 && (now - lastFailureAtMs) < FAILURE_COOLDOWN_MS) {
            return cachedItems.isEmpty() ? fallbackFromLocalUsers() : cachedItems;
        }
        synchronized (this) {
            now = System.currentTimeMillis();
            if (!cachedItems.isEmpty() && (now - cachedAtMs) < CACHE_TTL_MS) {
                return cachedItems;
            }
            if (lastFailureAtMs > 0 && (now - lastFailureAtMs) < FAILURE_COOLDOWN_MS) {
                return cachedItems.isEmpty() ? fallbackFromLocalUsers() : cachedItems;
            }
            List<ParafStaffItem> remote = fetchFromRemoteApi();
            if (remote != null && !remote.isEmpty()) {
                cachedItems = Collections.unmodifiableList(remote);
                cachedAtMs = now;
                lastFailureAtMs = 0L;
                return cachedItems;
            }
            lastFailureAtMs = now;
        }
        return cachedItems.isEmpty() ? fallbackFromLocalUsers() : cachedItems;
    }

    public String getParafBase64ByPin(String pin) {
        if (pin == null || pin.trim().isEmpty()) return "";
        String target = pin.trim();
        for (ParafStaffItem item : getDirectory()) {
            if (target.equals(item.getPin())) {
                return item.getParafBase64();
            }
        }
        return "";
    }

    public ParafStaffItem findByPin(String pin) {
        if (pin == null || pin.trim().isEmpty()) return null;
        String target = pin.trim();
        for (ParafStaffItem item : getDirectory()) {
            if (target.equals(item.getPin())) {
                return item;
            }
        }
        return null;
    }

    public void invalidateCache() {
        synchronized (this) {
            cachedItems = Collections.emptyList();
            cachedAtMs = 0L;
            lastFailureAtMs = 0L;
        }
    }

    private List<ParafStaffItem> fetchFromRemoteApi() {
        Map<String, String> env = loadDotEnv();
        String apiUrl = resolveConfig("SIMRT_PARAF_API_URL", env, DEFAULT_API_URL);
        String apiHeader = resolveConfig("SIMRT_PARAF_API_HEADER", env, DEFAULT_API_HEADER);
        String apiKey = resolveConfig("SIMRT_PARAF_API_KEY", env, "");

        if (apiUrl.isEmpty() || apiKey.isEmpty()) {
            return null;
        }

        HttpURLConnection conn = null;
        try {
            URL url = new URL(apiUrl);
            conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("GET");
            conn.setConnectTimeout(1500);
            conn.setReadTimeout(3000);
            conn.setRequestProperty("Accept", "application/json");
            conn.setRequestProperty(apiHeader, apiKey);

            int code = conn.getResponseCode();
            if (code < 200 || code >= 300) {
                return null;
            }

            StringBuilder sb = new StringBuilder();
            try (InputStream is = conn.getInputStream();
                 BufferedReader reader = new BufferedReader(new InputStreamReader(is, StandardCharsets.UTF_8))) {
                String line;
                while ((line = reader.readLine()) != null) {
                    sb.append(line);
                }
            }

            JsonElement root = JsonParser.parseString(sb.toString());
            JsonArray arr = null;
            if (root.isJsonArray()) {
                arr = root.getAsJsonArray();
            } else if (root.isJsonObject() && root.getAsJsonObject().has("data")
                    && root.getAsJsonObject().get("data").isJsonArray()) {
                arr = root.getAsJsonObject().getAsJsonArray("data");
            }
            if (arr == null) return null;

            Map<String, ParafStaffItem> deduped = new HashMap<>();
            for (JsonElement el : arr) {
                if (!el.isJsonObject()) continue;
                JsonObject obj = el.getAsJsonObject();
                String name = getString(obj, "nama");
                if (isSystemPlaceholderName(name)) continue;
                String pin = getString(obj, "pin");
                if (pin.isEmpty()) pin = name;
                String unit = getString(obj, "nama_unit");
                String tabel = getString(obj, "tabel");
                String paraf = getString(obj, "paraf");
                ParafStaffItem candidate = new ParafStaffItem(pin, name, unit, tabel, paraf);
                String personKey = normalizePersonKey(name);
                if (personKey.isEmpty()) continue;
                ParafStaffItem existing = deduped.get(personKey);
                if (existing == null || qualityScore(candidate) > qualityScore(existing)) {
                    deduped.put(personKey, candidate);
                }
            }
            List<ParafStaffItem> items = new ArrayList<>(deduped.values());
            items.sort(Comparator.comparing(a -> a.getName().toLowerCase()));
            return items;
        } catch (Exception ignored) {
            return null;
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private static boolean isSystemPlaceholderName(String raw) {
        if (raw == null) return true;
        String trimmed = raw.trim();
        if (trimmed.isEmpty()) return true;
        char first = trimmed.charAt(0);
        if (first == '-' || first == '.' || first == ':' || first == '*' || first == '/' || first == '#' || first == '_') {
            return true;
        }
        String clean = trimmed.replaceAll("[^a-zA-Z0-9]", "").toUpperCase();
        if (clean.length() < 2) return true;
        return "KOSONG".equals(clean) || "ADMIN".equals(clean) || "ADMINISTRATOR".equals(clean);
    }

    private static String normalizePersonKey(String raw) {
        if (raw == null) return "";
        String[] parts = raw.toLowerCase().replaceAll("[^a-z0-9]+", " ").trim().split("\\s+");
        StringBuilder sb = new StringBuilder();
        for (String p : parts) {
            if (p.isEmpty() || "dr".equals(p) || "drg".equals(p)) continue;
            if (sb.length() > 0) sb.append(' ');
            sb.append(p);
        }
        return sb.toString();
    }

    private static int qualityScore(ParafStaffItem item) {
        int score = 0;
        if (item.isHasParaf()) score += 10;
        if (!item.getUnit().isEmpty()) score += 4;
        if (!item.getName().equals(item.getName().toUpperCase())) score += 2;
        return score;
    }

    private List<ParafStaffItem> fallbackFromLocalUsers() {
        List<ParafStaffItem> list = new ArrayList<>();
        for (UserItem u : SimrtRoomStore.getInstance().getAllUsers()) {
            if (!u.isActive()) continue;
            list.add(new ParafStaffItem(
                u.getNip(),
                u.getFullName(),
                u.getUnit() == null ? "" : u.getUnit(),
                "petugas",
                ""
            ));
        }
        return list;
    }

    private String getString(JsonObject obj, String key) {
        if (!obj.has(key) || obj.get(key).isJsonNull()) return "";
        try {
            return obj.get(key).getAsString().trim();
        } catch (Exception e) {
            return "";
        }
    }

    private String resolveConfig(String key, Map<String, String> dotEnv, String fallback) {
        String sys = System.getProperty(key);
        if (sys != null && !sys.trim().isEmpty()) return sys.trim();
        String env = System.getenv(key);
        if (env != null && !env.trim().isEmpty()) return env.trim();
        String fromFile = dotEnv.get(key);
        if (fromFile != null && !fromFile.trim().isEmpty()) return fromFile.trim();
        return fallback;
    }

    private Map<String, String> loadDotEnv() {
        Map<String, String> map = new HashMap<>();
        String[] candidates = {
            ".env",
            "D:\\Magang\\SIMRT\\.env",
            System.getProperty("catalina.base", "") + File.separator + "conf" + File.separator + "simrt.env"
        };
        for (String path : candidates) {
            if (path == null || path.trim().isEmpty()) continue;
            File f = new File(path);
            if (!f.isFile() || !f.canRead()) continue;
            try (BufferedReader br = new BufferedReader(new InputStreamReader(new FileInputStream(f), StandardCharsets.UTF_8))) {
                String line;
                while ((line = br.readLine()) != null) {
                    String trimmed = line.trim();
                    if (trimmed.isEmpty() || trimmed.startsWith("#")) continue;
                    int eq = trimmed.indexOf('=');
                    if (eq <= 0) continue;
                    String k = trimmed.substring(0, eq).trim();
                    String v = trimmed.substring(eq + 1).trim();
                    if ((v.startsWith("\"") && v.endsWith("\"")) || (v.startsWith("'") && v.endsWith("'"))) {
                        if (v.length() >= 2) v = v.substring(1, v.length() - 1);
                    }
                    map.putIfAbsent(k, v);
                }
            } catch (Exception ignored) {
                // abaikan jika tidak bisa dibaca
            }
        }
        return map;
    }
}
