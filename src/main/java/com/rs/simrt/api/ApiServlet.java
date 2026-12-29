package com.rs.simrt.api;

import com.google.gson.Gson;
import com.google.gson.GsonBuilder;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParseException;
import com.google.gson.JsonParser;
import com.rs.simrt.config.DatabaseHelper;
import com.rs.simrt.model.BookingItem;
import com.rs.simrt.model.RoomItem;
import com.rs.simrt.model.UserItem;
import com.rs.simrt.service.ParafDirectoryService;
import com.rs.simrt.service.SimrtRoomStore;
import java.io.BufferedReader;
import java.io.IOException;
import java.sql.Connection;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import javax.servlet.ServletException;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

public class ApiServlet extends HttpServlet {
    private static final long serialVersionUID = 1L;
    private static final ZoneId APP_ZONE = ZoneId.of("Asia/Jakarta");
    private static final DateTimeFormatter TIME_FORMAT = DateTimeFormatter.ofPattern("HH:mm");
    private static final int MAX_BODY_LENGTH = 1024 * 1024;
    private static final Gson GSON = new GsonBuilder().serializeNulls().create();
    private final SimrtRoomStore store = SimrtRoomStore.getInstance();

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        process(request, response);
    }

    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        process(request, response);
    }

    @Override
    protected void doPut(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        process(request, response);
    }

    @Override
    protected void doOptions(HttpServletRequest request, HttpServletResponse response) {
        response.setStatus(HttpServletResponse.SC_NO_CONTENT);
    }

    private void process(HttpServletRequest request, HttpServletResponse response) throws IOException {
        response.setCharacterEncoding("UTF-8");
        response.setContentType("application/json; charset=UTF-8");
        response.setHeader("Cache-Control", "no-store");

        try {
            route(request, response);
        } catch (ApiException e) {
            write(response, e.statusCode, false, e.getMessage(), null);
        } catch (Exception e) {
            getServletContext().log("SIMRT API request failed.", e);
            write(response, HttpServletResponse.SC_INTERNAL_SERVER_ERROR, false,
                "Terjadi kesalahan internal pada server SIMRT.", null);
        }
    }

    private void route(HttpServletRequest request, HttpServletResponse response)
            throws IOException, ApiException {
        String method = request.getMethod();
        String path = request.getPathInfo() == null ? "/" : request.getPathInfo();

        if ("POST".equals(method) && "/auth/login".equals(path)) {
            login(request, response);
            return;
        }
        if ("POST".equals(method) && "/auth/logout".equals(path)) {
            UserItem user = requireUser(request);
            ApiTokenStore.revoke(readToken(request));
            write(response, HttpServletResponse.SC_OK, true, "Logout berhasil.", userSummary(user));
            return;
        }
        if ("GET".equals(method) && "/health".equals(path)) {
            requireDatabase();
            Map<String, String> health = new LinkedHashMap<>();
            health.put("status", "UP");
            write(response, HttpServletResponse.SC_OK, true, "OK", health);
            return;
        }

        UserItem user = requireUser(request);
        requireSupportedRole(user);

        if ("GET".equals(method) && "/buildings".equals(path)) {
            requireDatabase();
            write(response, HttpServletResponse.SC_OK, true, "OK", store.getAllBuildings());
            return;
        }
        if ("GET".equals(method) && "/units".equals(path)) {
            requireDatabase();
            write(response, HttpServletResponse.SC_OK, true, "OK", store.getAllUnits());
            return;
        }
        if ("GET".equals(method) && "/users/directory".equals(path)) {
            requireDatabase();
            String namaFilter = request.getParameter("nama");
            String q = namaFilter == null ? "" : namaFilter.trim().toLowerCase(Locale.ROOT);
            List<Map<String, Object>> directory = new ArrayList<>();
            for (ParafDirectoryService.ParafStaffItem u : ParafDirectoryService.getInstance().getDirectory()) {
                if (!q.isEmpty()) {
                    String n = u.getName().toLowerCase(Locale.ROOT);
                    String un = u.getDisplayUnit().toLowerCase(Locale.ROOT);
                    if (!n.contains(q) && !un.contains(q)) continue;
                }
                Map<String, Object> item = new LinkedHashMap<>();
                item.put("id", u.getPin());
                item.put("pin", u.getPin());
                item.put("name", u.getName());
                item.put("unit", u.getDisplayUnit());
                item.put("tabel", u.getTabel());
                item.put("hasParaf", u.isHasParaf());
                directory.add(item);
            }
            write(response, HttpServletResponse.SC_OK, true, "OK", directory);
            return;
        }
        if ("GET".equals(method) && "/users/paraf".equals(path)) {
            requireDatabase();
            String pin = requiredQuery(request, "pin", 100);
            String paraf = ParafDirectoryService.getInstance().getParafBase64ByPin(pin);
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("pin", pin);
            payload.put("paraf", paraf);
            write(response, HttpServletResponse.SC_OK, true, "OK", payload);
            return;
        }
        if ("GET".equals(method) && "/rooms".equals(path)) {
            getRooms(request, response);
            return;
        }
        if ("GET".equals(method) && "/bookings".equals(path)) {
            getBookings(request, response, user);
            return;
        }
        if ("POST".equals(method) && "/bookings".equals(path)) {
            createBooking(request, response, user);
            return;
        }
        if ("PUT".equals(method) && "/bookings/action".equals(path)) {
            cancelBooking(request, response, user);
            return;
        }
        if ("GET".equals(method) && "/bookings/history".equals(path)) {
            getBookingHistory(request, response, user);
            return;
        }
        if ("GET".equals(method) && "/notifications".equals(path)) {
            requireDatabase();
            write(response, HttpServletResponse.SC_OK, true, "OK",
                store.getNotificationsForUser(user.getNip(), user.getRole()));
            return;
        }
        if ("POST".equals(method) && "/notifications/read".equals(path)) {
            requireDatabase();
            store.markAllNotificationsRead(user.getNip(), user.getRole());
            write(response, HttpServletResponse.SC_OK, true, "Notifikasi ditandai sudah dibaca.", null);
            return;
        }

        throw new ApiException(HttpServletResponse.SC_NOT_FOUND, "Endpoint tidak ditemukan.");
    }

    private void login(HttpServletRequest request, HttpServletResponse response)
            throws IOException, ApiException {
        JsonObject body = readJson(request);
        String username = requiredString(body, "username", 100);
        String password = requiredString(body, "password", 256);
        requireDatabase();

        UserItem user = store.authenticate(username, password);
        if (user == null) {
            throw new ApiException(HttpServletResponse.SC_UNAUTHORIZED,
                "Akun tidak ditemukan, nonaktif, atau kata sandi salah.");
        }

        Map<String, Object> data = userSummary(user);
        data.put("token", ApiTokenStore.issue(user));
        write(response, HttpServletResponse.SC_OK, true, "Login berhasil.", data);
    }

    private void getRooms(HttpServletRequest request, HttpServletResponse response)
            throws ApiException, IOException {
        requireDatabase();
        LocalDate date = parseDate(request.getParameter("date"),
            LocalDate.now(APP_ZONE).format(DateTimeFormatter.ISO_LOCAL_DATE));
        String startParam = request.getParameter("start");
        String endParam = request.getParameter("end");
        LocalTime start;
        LocalTime end;

        if (startParam == null && endParam == null) {
            start = LocalTime.now(APP_ZONE).withSecond(0).withNano(0);
            end = start.plusHours(2);
            if (!end.isAfter(start)) {
                date = date.plusDays(1);
                start = LocalTime.MIDNIGHT;
                end = start.plusHours(2);
            }
        } else {
            start = parseTime(startParam, LocalTime.now(APP_ZONE).withSecond(0).withNano(0));
            end = parseTime(endParam, start.plusHours(2));
        }
        if (!end.isAfter(start)) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST,
                "Jam selesai harus lebih akhir dari jam mulai dan tidak boleh melewati tengah malam.");
        }

        int minCapacity = parseMinCapacity(request.getParameter("minCapacity"));
        String building = request.getParameter("building");
        List<RoomItem> result = store.getRoomsWithEvaluatedStatus(
            date.toString(), TIME_FORMAT.format(start), TIME_FORMAT.format(end), null);
        if (minCapacity > 0 || (building != null && !building.trim().isEmpty()
                && !"ALL".equalsIgnoreCase(building.trim()))) {
            List<RoomItem> filtered = new ArrayList<>();
            for (RoomItem room : result) {
                if (room.getCapacity() < minCapacity) continue;
                if (building != null && !building.trim().isEmpty()
                        && !"ALL".equalsIgnoreCase(building.trim())
                        && !building.trim().equalsIgnoreCase(room.getBuilding())) {
                    continue;
                }
                filtered.add(room);
            }
            result = filtered;
        }
        write(response, HttpServletResponse.SC_OK, true, "OK", result);
    }

    private void getBookings(HttpServletRequest request, HttpServletResponse response, UserItem user)
            throws ApiException, IOException {
        requireDatabase();
        String scope = request.getParameter("scope");
        String dateParam = request.getParameter("date");
        if ("used".equalsIgnoreCase(scope)) {
            LocalDate today = LocalDate.now(APP_ZONE);
            boolean allDates = dateParam == null
                || dateParam.trim().isEmpty()
                || "ALL".equalsIgnoreCase(dateParam.trim());
            String isoDate = allDates ? null : parseDate(dateParam, null).toString();
            String roomId = request.getParameter("roomId");
            boolean isAdmin = "ADMIN".equalsIgnoreCase(user.getRole());
            List<Map<String, Object>> used = new ArrayList<>();
            for (BookingItem b : store.getAllBookings()) {
                if (b.getDate() == null || b.getDate().trim().isEmpty()) continue;
                if (isoDate != null) {
                    if (!isoDate.equals(b.getDate())) continue;
                } else {
                    try {
                        if (LocalDate.parse(b.getDate()).isBefore(today)) continue;
                    } catch (DateTimeParseException e) {
                        continue;
                    }
                }
                if ("DIBATALKAN".equalsIgnoreCase(b.getStatus())
                        || "DITOLAK".equalsIgnoreCase(b.getStatus())) continue;
                if (roomId != null && !roomId.equals(b.getRoomId())) continue;
                boolean owned = user.getNip() != null && user.getNip().equals(b.getBorrowerNip());
                Map<String, Object> item = new LinkedHashMap<>();
                item.put("id", b.getId());
                item.put("roomId", b.getRoomId());
                item.put("roomName", b.getRoomName());
                item.put("borrowerNip", (isAdmin || owned) ? b.getBorrowerNip() : "");
                item.put("borrowerName", b.getBorrowerName());
                item.put("title", b.getTitle());
                item.put("date", b.getDate());
                item.put("startTime", b.getStartTime());
                item.put("endTime", b.getEndTime());
                item.put("urgency", b.getUrgency());
                item.put("status", b.getStatus());
                item.put("note", (isAdmin || owned) ? b.getNote() : "");
                used.add(item);
            }
            used.sort((a, b) -> {
                int cmpDate = String.valueOf(a.get("date"))
                    .compareTo(String.valueOf(b.get("date")));
                if (cmpDate != 0) return cmpDate;
                int cmpTime = String.valueOf(a.get("startTime"))
                    .compareTo(String.valueOf(b.get("startTime")));
                if (cmpTime != 0) return cmpTime;
                return String.valueOf(a.get("roomName"))
                    .compareToIgnoreCase(String.valueOf(b.get("roomName")));
            });
            write(response, HttpServletResponse.SC_OK, true, "OK", used);
            return;
        }

        List<BookingItem> bookings = "ADMIN".equalsIgnoreCase(user.getRole())
            ? store.getAllBookings()
            : store.getBookingsByBorrowerNip(user.getNip());
        String borrowerNip = request.getParameter("borrowerNip");
        String roomId = request.getParameter("roomId");
        String status = request.getParameter("status");
        if (roomId != null || status != null
                || ("ADMIN".equalsIgnoreCase(user.getRole()) && borrowerNip != null)) {
            List<BookingItem> filtered = new ArrayList<>();
            for (BookingItem booking : bookings) {
                if ("ADMIN".equalsIgnoreCase(user.getRole())
                        && borrowerNip != null && !borrowerNip.equals(booking.getBorrowerNip())) continue;
                if (roomId != null && !roomId.equals(booking.getRoomId())) continue;
                if (status != null && !status.equalsIgnoreCase(booking.getStatus())) continue;
                filtered.add(booking);
            }
            bookings = filtered;
        }
        write(response, HttpServletResponse.SC_OK, true, "OK", bookings);
    }

    private void createBooking(HttpServletRequest request, HttpServletResponse response, UserItem user)
            throws IOException, ApiException {
        requireRole(user, "PEMINJAM");
        requireDatabase();
        JsonObject body = readJson(request);
        String roomId = requiredString(body, "roomId", 80);
        String title = requiredString(body, "title", 200);
        String note = optionalString(body, "note", "", 2000);
        String dateValue = requiredString(body, "date", 10);
        String startValue = requiredString(body, "startTime", 5);
        String endValue = requiredString(body, "endTime", 5);
        String unit = optionalString(body, "unit", "", 120);
        String urgency = optionalString(body, "urgency", "RUTIN", 20).toUpperCase(Locale.ROOT);
        if (!"RUTIN".equals(urgency) && !"DARURAT".equals(urgency)) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Prioritas peminjaman tidak valid.");
        }

        LocalDate date = parseDate(dateValue, null);
        LocalTime start = parseTime(startValue, null);
        LocalTime end = parseTime(endValue, null);
        LocalDate today = LocalDate.now(APP_ZONE);
        LocalTime now = LocalTime.now(APP_ZONE).withSecond(0).withNano(0);
        if (date.isBefore(today) || (date.equals(today) && start.isBefore(now))) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Waktu peminjaman tidak boleh di masa lalu.");
        }
        if (!end.isAfter(start)) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Jam selesai harus lebih akhir dari jam mulai.");
        }

        RoomItem room = store.getAllRooms().stream()
            .filter(candidate -> roomId.equals(candidate.getId()))
            .findFirst()
            .orElseThrow(() -> new ApiException(HttpServletResponse.SC_NOT_FOUND, "Ruangan tidak ditemukan."));
        if (room.isMaintenanceMode()) {
            throw new ApiException(HttpServletResponse.SC_CONFLICT, "Ruangan sedang dalam maintenance.");
        }
        if (store.hasApprovedRoomConflict(roomId, date.toString(), TIME_FORMAT.format(start),
                TIME_FORMAT.format(end), null)) {
            throw new ApiException(HttpServletResponse.SC_CONFLICT, "Ruangan sudah digunakan pada jam yang dipilih.");
        }

        String bookingId = "BK-" + UUID.randomUUID().toString().substring(0, 12).toUpperCase(Locale.ROOT);
        String borrowerOrUnit = !unit.isEmpty() ? unit : user.getFullName();
        BookingItem booking = new BookingItem(
            bookingId, room.getId(), room.getName(), user.getNip(), borrowerOrUnit,
            title, date.toString(), TIME_FORMAT.format(start), TIME_FORMAT.format(end),
            urgency, "DISETUJUI", note
        );
        if (!store.addBooking(booking, user.getNip(), borrowerOrUnit, user.getRole())) {
            throw new ApiException(HttpServletResponse.SC_CONFLICT,
                "Slot sudah digunakan atau ruangan sedang ditutup. Pilih waktu lain.");
        }
        write(response, HttpServletResponse.SC_CREATED, true, "Peminjaman berhasil dijadwalkan.", booking);
    }

    private void cancelBooking(HttpServletRequest request, HttpServletResponse response, UserItem user)
            throws IOException, ApiException {
        requireRole(user, "PEMINJAM");
        requireDatabase();
        JsonObject body = readJson(request);
        String bookingId = requiredString(body, "bookingId", 80);
        String action = requiredString(body, "action", 20);
        if (!"CANCEL".equalsIgnoreCase(action)) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Aksi peminjaman tidak didukung.");
        }
        String reason = optionalString(body, "reason", "Dibatalkan oleh peminjam.", 500);

        BookingItem booking = store.getBookingsByBorrowerNip(user.getNip()).stream()
            .filter(item -> bookingId.equals(item.getId()))
            .findFirst()
            .orElseThrow(() -> new ApiException(HttpServletResponse.SC_NOT_FOUND, "Peminjaman tidak ditemukan."));
        if (!"DISETUJUI".equals(booking.getStatus()) && !"BERLANGSUNG".equals(booking.getStatus())) {
            throw new ApiException(HttpServletResponse.SC_CONFLICT,
                "Status peminjaman ini tidak dapat dibatalkan.");
        }
        if (!store.cancelBookingForUser(bookingId, user.getNip(), user.getFullName(), user.getRole(), reason)) {
            throw new ApiException(HttpServletResponse.SC_CONFLICT,
                "Peminjaman tidak dapat dibatalkan. Muat ulang data dan coba lagi.");
        }
        write(response, HttpServletResponse.SC_OK, true, "Peminjaman berhasil dibatalkan.", null);
    }

    private void getBookingHistory(HttpServletRequest request, HttpServletResponse response, UserItem user)
            throws ApiException, IOException {
        requireDatabase();
        String bookingId = requiredQuery(request, "bookingId", 80);
        if ("ADMIN".equalsIgnoreCase(user.getRole())) {
            boolean exists = store.getAllBookings().stream()
                .anyMatch(booking -> bookingId.equals(booking.getId()));
            if (!exists) throw new ApiException(HttpServletResponse.SC_NOT_FOUND, "Peminjaman tidak ditemukan.");
            write(response, HttpServletResponse.SC_OK, true, "OK", store.getBookingHistory(bookingId));
            return;
        }

        boolean owned = store.getBookingsByBorrowerNip(user.getNip()).stream()
            .anyMatch(booking -> bookingId.equals(booking.getId()));
        if (!owned) throw new ApiException(HttpServletResponse.SC_NOT_FOUND, "Peminjaman tidak ditemukan.");
        write(response, HttpServletResponse.SC_OK, true, "OK",
            store.getBookingHistoryForBorrower(bookingId, user.getNip()));
    }

    private JsonObject readJson(HttpServletRequest request) throws IOException, ApiException {
        request.setCharacterEncoding("UTF-8");
        StringBuilder body = new StringBuilder();
        char[] buffer = new char[4096];
        int count;
        try (BufferedReader reader = request.getReader()) {
            while ((count = reader.read(buffer)) != -1) {
                body.append(buffer, 0, count);
                if (body.length() > MAX_BODY_LENGTH) {
                    throw new ApiException(HttpServletResponse.SC_REQUEST_ENTITY_TOO_LARGE,
                        "Ukuran request terlalu besar.");
                }
            }
        }
        if (body.toString().trim().isEmpty()) return new JsonObject();
        try {
            JsonElement parsed = JsonParser.parseString(body.toString());
            if (!parsed.isJsonObject()) {
                throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Body harus berupa objek JSON.");
            }
            return parsed.getAsJsonObject();
        } catch (JsonParseException e) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Format JSON tidak valid.");
        }
    }

    private UserItem requireUser(HttpServletRequest request) throws ApiException {
        String token = readToken(request);
        UserItem user = ApiTokenStore.findUser(token);
        if (user == null) {
            throw new ApiException(HttpServletResponse.SC_UNAUTHORIZED,
                "Sesi tidak valid atau sudah berakhir. Silakan login kembali.");
        }
        return user;
    }

    private String readToken(HttpServletRequest request) {
        String authorization = request.getHeader("Authorization");
        if (authorization == null || !authorization.startsWith("Bearer ")) return null;
        return authorization.substring("Bearer ".length()).trim();
    }

    private void requireSupportedRole(UserItem user) throws ApiException {
        if (!"ADMIN".equalsIgnoreCase(user.getRole()) && !"PEMINJAM".equalsIgnoreCase(user.getRole())) {
            throw new ApiException(HttpServletResponse.SC_FORBIDDEN, "Peran pengguna tidak mendukung aplikasi mobile.");
        }
    }

    private void requireRole(UserItem user, String role) throws ApiException {
        if (!role.equalsIgnoreCase(user.getRole())) {
            throw new ApiException(HttpServletResponse.SC_FORBIDDEN, "Aksi ini tidak diizinkan untuk peran Anda.");
        }
    }

    private void requireDatabase() throws ApiException {
        try (Connection ignored = DatabaseHelper.getConnection()) {
            // Confirm database availability before calling store methods that return empty lists on SQL errors.
        } catch (SQLException e) {
            throw new ApiException(HttpServletResponse.SC_SERVICE_UNAVAILABLE,
                "Database SIMRT tidak dapat diakses. Pastikan MySQL aktif dan konfigurasi database benar.");
        }
    }

    private Map<String, Object> userSummary(UserItem user) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("nip", user.getNip());
        data.put("fullName", user.getFullName());
        data.put("unit", user.getUnit());
        data.put("role", user.getRole());
        data.put("active", user.isActive());
        return data;
    }

    private String requiredQuery(HttpServletRequest request, String name, int maxLength) throws ApiException {
        String value = request.getParameter(name);
        if (value == null || value.trim().isEmpty()) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Parameter " + name + " wajib diisi.");
        }
        value = value.trim();
        if (value.length() > maxLength) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Parameter " + name + " terlalu panjang.");
        }
        return value;
    }

    private String requiredString(JsonObject body, String name, int maxLength) throws ApiException {
        return optionalString(body, name, null, maxLength);
    }

    private String optionalString(JsonObject body, String name, String defaultValue, int maxLength)
            throws ApiException {
        JsonElement element = body.get(name);
        if (element == null || element.isJsonNull()) {
            if (defaultValue != null) return defaultValue;
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Field " + name + " wajib diisi.");
        }
        if (!element.isJsonPrimitive()) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Field " + name + " harus berupa teks.");
        }
        String value = element.getAsString().trim();
        if (value.isEmpty() && defaultValue != null) return defaultValue;
        if (value.isEmpty()) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Field " + name + " wajib diisi.");
        }
        if (value.length() > maxLength) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Field " + name + " terlalu panjang.");
        }
        return value;
    }

    private LocalDate parseDate(String value, String defaultValue) throws ApiException {
        String dateValue = value == null || value.trim().isEmpty() ? defaultValue : value.trim();
        try {
            return LocalDate.parse(dateValue, DateTimeFormatter.ISO_LOCAL_DATE);
        } catch (DateTimeParseException e) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Tanggal harus menggunakan format YYYY-MM-DD.");
        }
    }

    private LocalTime parseTime(String value, LocalTime defaultValue) throws ApiException {
        if (value == null || value.trim().isEmpty()) {
            if (defaultValue != null) return defaultValue;
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Jam mulai dan selesai wajib diisi.");
        }
        try {
            return LocalTime.parse(value.trim(), TIME_FORMAT);
        } catch (DateTimeParseException e) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "Jam harus menggunakan format HH:mm.");
        }
    }

    private int parseMinCapacity(String value) throws ApiException {
        if (value == null || value.trim().isEmpty()) return 0;
        try {
            int capacity = Integer.parseInt(value.trim());
            if (capacity < 0) throw new NumberFormatException();
            return capacity;
        } catch (NumberFormatException e) {
            throw new ApiException(HttpServletResponse.SC_BAD_REQUEST, "minCapacity harus berupa bilangan bulat non-negatif.");
        }
    }

    private void write(HttpServletResponse response, int status, boolean success, String message, Object data)
            throws IOException {
        response.setStatus(status);
        GSON.toJson(new ApiEnvelope(success, message, data), response.getWriter());
    }

    private static final class ApiEnvelope {
        private final boolean success;
        private final String message;
        private final Object data;

        private ApiEnvelope(boolean success, String message, Object data) {
            this.success = success;
            this.message = message;
            this.data = data;
        }
    }

    private static final class ApiException extends Exception {
        private static final long serialVersionUID = 1L;
        private final int statusCode;

        private ApiException(int statusCode, String message) {
            super(message);
            this.statusCode = statusCode;
        }
    }
}
