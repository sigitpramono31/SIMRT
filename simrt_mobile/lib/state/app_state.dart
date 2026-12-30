import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_config.dart';
import '../core/date_time_helper.dart';
import '../models/booking_history_model.dart';
import '../models/booking_model.dart';
import '../models/building_model.dart';
import '../models/notification_model.dart';
import '../models/room_model.dart';
import '../models/staff_directory_item.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';

class AppState extends ChangeNotifier {
  final ApiService api = ApiService(baseUrl: AppConfig.defaultBaseUrl);

  AppState() {
    api.onUnauthorized = handleSessionExpired;
  }

  bool initialized = false;
  bool loading = false;
  bool submitting = false;
  String? errorMessage;
  String lastLifecycleEvent = 'init';

  UserModel? currentUser;
  List<BuildingModel> buildings = [];
  List<String> units = [];
  List<StaffDirectoryItem> staffDirectory = [];
  List<RoomModel> rooms = [];
  List<RoomModel> filteredRooms = [];
  List<BookingModel> bookings = [];
  List<NotificationModel> notifications = [];
  final Map<String, Map<String, int>> _dailyAvailableCountCache = {};
  final Map<String, List<BookingModel>> _usedBookingsCache = {};

  int get unreadNotificationCount =>
      notifications.where((n) => !n.read).length;

  List<RoomModel> get bookableRooms {
    final list = rooms.where((r) => !r.maintenanceMode).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  Future<void> bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(AppConfig.prefServerUrl);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      api.baseUrl = AppConfig.normalizeBaseUrl(savedUrl);
    }

    final savedUser = prefs.getString(AppConfig.prefUserJson);
    if (savedUser != null && savedUser.isNotEmpty) {
      try {
        final restoredUser = UserModel.fromJson(
          jsonDecode(savedUser) as Map<String, dynamic>,
        );
        if (restoredUser.accessToken.isNotEmpty) {
          currentUser = restoredUser;
          api.authToken = restoredUser.accessToken;
        } else {
          await prefs.remove(AppConfig.prefUserJson);
        }
      } catch (_) {
        await prefs.remove(AppConfig.prefUserJson);
      }
    }

    initialized = true;
    notifyListeners();

    if (currentUser != null) {
      await refreshAllData();
    }
  }

  Future<void> updateServerUrl(String rawUrl) async {
    final normalized = AppConfig.normalizeBaseUrl(rawUrl);
    api.baseUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConfig.prefServerUrl, normalized);
    notifyListeners();
  }

  Future<String?> checkServerHealth(String rawUrl) async {
    final temp = ApiService(baseUrl: AppConfig.normalizeBaseUrl(rawUrl));
    try {
      await temp.checkHealth();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<bool> login(String username, String password) async {
    api.authToken = null;
    loading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final user = await api.login(username.trim(), password.trim());
      currentUser = user;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConfig.prefUserJson, jsonEncode(user.toJson()));
      loading = false;
      notifyListeners();
      await refreshAllData();
      return true;
    } catch (e) {
      errorMessage = e.toString();
      loading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    String? logoutError;
    try {
      await api.logout();
    } on ApiException catch (e) {
      if (e.statusCode != 401) {
        logoutError = e.message;
      }
    }
    _clearSessionState(message: logoutError);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConfig.prefUserJson);
    notifyListeners();
  }

  /// Dipanggil otomatis saat server mengembalikan HTTP 401 (token tidak valid / kedaluwarsa).
  Future<void> handleSessionExpired([String? message]) async {
    if (currentUser == null && (api.authToken == null || api.authToken!.isEmpty)) {
      return;
    }
    final resolvedMessage = (message != null && message.trim().isNotEmpty)
        ? message.trim()
        : 'Sesi tidak valid atau sudah berakhir. Silakan login kembali.';
    _clearSessionState(message: resolvedMessage);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConfig.prefUserJson);
  }

  void _clearSessionState({String? message}) {
    api.authToken = null;
    currentUser = null;
    buildings = [];
    units = [];
    staffDirectory = [];
    rooms = [];
    filteredRooms = [];
    bookings = [];
    notifications = [];
    _dailyAvailableCountCache.clear();
    _usedBookingsCache.clear();
    loading = false;
    submitting = false;
    errorMessage = message;
  }

  /// Dipanggil saat aplikasi kembali aktif (AppLifecycleState.resumed)
  Future<void> handleLifecycleChange(String stateLabel) async {
    lastLifecycleEvent = stateLabel;
    if (stateLabel == 'resumed' && currentUser != null) {
      await refreshAllData(silent: true);
    } else {
      notifyListeners();
    }
  }

  Future<void> refreshAllData({bool silent = false}) async {
    final user = currentUser;
    if (user == null) return;

    if (!silent) {
      loading = true;
      errorMessage = null;
      notifyListeners();
    }

    try {
      final fetchedRooms = await api.fetchRooms();
      final fetchedBookings = await api.fetchBookings(
        borrowerNip: user.isAdmin ? null : user.nip,
      );
      final fetchedNotifs = await api.fetchNotifications(user.nip);

      List<BuildingModel> fetchedBuildings = buildings;
      try {
        fetchedBuildings = await api.fetchBuildings();
      } catch (_) {
        // Fallback otomatis memakai daftar gedung dari rooms jika /buildings belum tersedia
      }

      List<String> fetchedUnits = units;
      try {
        fetchedUnits = await api.fetchUnits();
        fetchedUnits.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      } catch (_) {
        // Fallback aman jika /units belum tersedia di server lama
      }

      List<StaffDirectoryItem> fetchedStaff = staffDirectory;
      try {
        fetchedStaff = await api.fetchStaffDirectory();
        fetchedStaff.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      } catch (_) {
        // Fallback aman jika /users/directory belum tersedia di server lama
      }

      buildings = fetchedBuildings;
      units = fetchedUnits;
      staffDirectory = fetchedStaff;
      rooms = fetchedRooms;
      filteredRooms = List<RoomModel>.from(fetchedRooms);
      bookings = fetchedBookings;
      notifications = fetchedNotifs;
      _dailyAvailableCountCache.clear();
      _usedBookingsCache.clear();
      errorMessage = null;
    } catch (e) {
      if (currentUser != null && !silent) {
        errorMessage = e.toString();
      }
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<String?> applyRoomFilter({
    required String date,
    required String start,
    required String end,
    required int minCapacity,
    required String building,
  }) async {
    loading = true;
    errorMessage = null;
    notifyListeners();
    try {
      filteredRooms = await api.fetchRooms(
        date: date,
        start: start,
        end: end,
        minCapacity: minCapacity,
        building: building,
      );
      return null;
    } catch (e) {
      final msg = e.toString();
      if (currentUser != null) {
        errorMessage = msg;
      }
      return msg;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<String?> submitBooking({
    required String roomId,
    required String title,
    required String date,
    required String startTime,
    required String endTime,
    required String note,
    String? unit,
    String urgency = 'RUTIN',
  }) async {
    final user = currentUser;
    if (user == null) return 'Sesi login berakhir. Silakan login kembali.';

    submitting = true;
    notifyListeners();
    try {
      await api.createBooking(
        roomId: roomId,
        borrowerNip: user.nip,
        borrowerName: user.fullName,
        actorRole: user.role,
        title: title.trim(),
        date: date,
        startTime: startTime,
        endTime: endTime,
        note: note.trim(),
        unit: unit,
        urgency: urgency,
      );
      await refreshAllData(silent: true);
      return null;
    } catch (e) {
      return e.toString();
    } finally {
      submitting = false;
      notifyListeners();
    }
  }

  Future<String?> cancelBooking(String bookingId) async {
    final user = currentUser;
    if (user == null) return 'Sesi login berakhir.';

    submitting = true;
    notifyListeners();
    try {
      await api.cancelBooking(
        bookingId: bookingId,
        borrowerNip: user.nip,
        actorName: user.fullName,
        actorRole: user.role,
        reason: 'Peminjaman dibatalkan oleh peminjam melalui SIMRT Mobile.',
      );
      await refreshAllData(silent: true);
      return null;
    } catch (e) {
      return e.toString();
    } finally {
      submitting = false;
      notifyListeners();
    }
  }

  Future<List<BookingHistoryModel>> fetchBookingHistory(String bookingId) {
    final user = currentUser;
    return api.fetchBookingHistory(
      bookingId,
      borrowerNip: (user != null && !user.isAdmin) ? user.nip : null,
    );
  }

  /// Mengambil seluruh jadwal terpakai semua tanggal & semua ruangan (tab Terpakai).
  List<BookingModel>? cachedAllUsedBookings() => _usedBookingsCache['ALL'];

  Future<List<BookingModel>> fetchAllUsedBookings({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _usedBookingsCache.containsKey('ALL')) {
      return _usedBookingsCache['ALL']!;
    }
    try {
      final fetched = await api.fetchBookings(scope: 'used', date: 'ALL');
      _usedBookingsCache['ALL'] = fetched;
      return fetched;
    } catch (_) {
      final todayIso = DateTimeHelper.toIsoDate(DateTime.now());
      final fallback = bookings
          .where(
            (b) =>
                b.status != 'DIBATALKAN' &&
                b.status != 'DITOLAK' &&
                b.date.compareTo(todayIso) >= 0,
          )
          .toList()
        ..sort((a, b) {
          final cmpDate = a.date.compareTo(b.date);
          if (cmpDate != 0) return cmpDate;
          final cmpTime = a.startTime.compareTo(b.startTime);
          return cmpTime != 0
              ? cmpTime
              : a.roomName.toLowerCase().compareTo(b.roomName.toLowerCase());
        });
      return fallback;
    }
  }

  /// Mengambil seluruh jadwal terpakai seharian untuk 1 tanggal.
  List<BookingModel>? cachedUsedBookings(String isoDate) =>
      _usedBookingsCache[isoDate];

  Future<List<BookingModel>> fetchUsedBookingsForDate(
    String isoDate, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _usedBookingsCache.containsKey(isoDate)) {
      return _usedBookingsCache[isoDate]!;
    }
    try {
      final fetched = await api.fetchBookings(scope: 'used', date: isoDate);
      _usedBookingsCache[isoDate] = fetched;
      return fetched;
    } catch (_) {
      final fallback = bookings
          .where(
            (b) =>
                b.date == isoDate &&
                b.status != 'DIBATALKAN' &&
                b.status != 'DITOLAK',
          )
          .toList()
        ..sort((a, b) {
          final cmp = a.startTime.compareTo(b.startTime);
          return cmp != 0
              ? cmp
              : a.roomName.toLowerCase().compareTo(b.roomName.toLowerCase());
        });
      return fallback;
    }
  }

  /// Menghitung jumlah sesi tersedia (07:00–16:00) per ruangan pada 1 tanggal.
  Map<String, int>? cachedDailyAvailableCounts(String isoDate) =>
      _dailyAvailableCountCache[isoDate];

  Future<Map<String, int>> fetchDailyAvailableCounts(
    String isoDate, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _dailyAvailableCountCache.containsKey(isoDate)) {
      return _dailyAvailableCountCache[isoDate]!;
    }
    final parsedDate = DateTimeHelper.parseIsoDate(isoDate);
    if (parsedDate == null) return const {};

    final upcomingSessions = DateTimeHelper.sessionOptions.where((session) {
      final (start, _) = DateTimeHelper.splitSession(session);
      return !DateTimeHelper.isPastSession(parsedDate, start);
    }).toList();

    final counts = <String, int>{
      for (final r in rooms) r.id: 0,
    };
    if (upcomingSessions.isEmpty) {
      _dailyAvailableCountCache[isoDate] = counts;
      return counts;
    }

    try {
      final results = await Future.wait(
        upcomingSessions.map((session) {
          final (start, end) = DateTimeHelper.splitSession(session);
          return api.fetchRooms(date: isoDate, start: start, end: end);
        }),
      );
      for (final slotRooms in results) {
        for (final r in slotRooms) {
          if (!r.maintenanceMode && r.statusCode == 'TERSEDIA') {
            counts[r.id] = (counts[r.id] ?? 0) + 1;
          } else {
            counts.putIfAbsent(r.id, () => 0);
          }
        }
      }
      _dailyAvailableCountCache[isoDate] = counts;
      return counts;
    } catch (_) {
      return const {};
    }
  }

  /// Mengecek ketersediaan 9 sesi 1 jam (07:00–16:00) untuk 1 ruangan pada tanggal tertentu.
  Future<List<RoomSessionSlot>> fetchRoomHourlySlots(
    String roomId,
    String isoDate,
  ) async {
    final sessions = DateTimeHelper.sessionOptions;
    final results = await Future.wait(
      sessions.map((session) {
        final (start, end) = DateTimeHelper.splitSession(session);
        return api.fetchRooms(date: isoDate, start: start, end: end);
      }),
    );

    final slots = <RoomSessionSlot>[];
    for (int i = 0; i < sessions.length; i++) {
      final session = sessions[i];
      final (start, end) = DateTimeHelper.splitSession(session);
      RoomModel? matched;
      for (final r in results[i]) {
        if (r.id == roomId) {
          matched = r;
          break;
        }
      }
      final code = matched == null
          ? 'TERSEDIA'
          : (matched.maintenanceMode ? 'RUSAK' : matched.statusCode);
      final label = matched == null ? 'Tersedia' : matched.statusLabel;
      final detail = matched == null
          ? ''
          : (matched.maintenanceMode
                ? matched.maintenanceReason
                : matched.statusDetail);
      slots.add(
        RoomSessionSlot(
          session: session,
          startTime: start,
          endTime: end,
          statusCode: code,
          statusLabel: label,
          detail: detail,
        ),
      );
    }
    return slots;
  }

  Future<String?> markAllNotificationsRead() async {
    final user = currentUser;
    if (user == null) return null;

    try {
      await api.markAllNotificationsRead(user.nip);
      await refreshAllData(silent: true);
      return null;
    } catch (e) {
      return e.toString();
    }
  }
}

class RoomSessionSlot {
  final String session;
  final String startTime;
  final String endTime;
  final String statusCode;
  final String statusLabel;
  final String detail;

  const RoomSessionSlot({
    required this.session,
    required this.startTime,
    required this.endTime,
    required this.statusCode,
    required this.statusLabel,
    required this.detail,
  });

  bool get isAvailable => statusCode == 'TERSEDIA';
}
