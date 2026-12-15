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
import '../models/user_model.dart';
import '../services/api_service.dart';

class AppState extends ChangeNotifier {
  final ApiService api = ApiService(baseUrl: AppConfig.defaultBaseUrl);

  bool initialized = false;
  bool loading = false;
  bool submitting = false;
  String? errorMessage;
  String lastLifecycleEvent = 'init';

  UserModel? currentUser;
  List<BuildingModel> buildings = [];
  List<RoomModel> rooms = [];
  List<RoomModel> filteredRooms = [];
  List<BookingModel> bookings = [];
  List<NotificationModel> notifications = [];

  int get unreadNotificationCount =>
      notifications.where((n) => !n.read).length;

  List<String> get activeBuildingNames {
    final fromBuildings = buildings
        .where((b) => b.active)
        .map((b) => b.name)
        .toList();
    if (fromBuildings.isNotEmpty) return fromBuildings;
    return rooms.map((r) => r.building).toSet().toList()..sort();
  }

  List<RoomModel> get bookableRooms =>
      rooms.where((r) => !r.maintenanceMode).toList();

  List<RoomModel> get availableRoomsNow => rooms
      .where((r) => !r.maintenanceMode && r.statusCode == 'TERSEDIA')
      .toList();

  int get activeBookingsCount => bookings
      .where((b) => b.status == 'DISETUJUI' || b.status == 'BERLANGSUNG')
      .length;

  BookingModel? get ongoingBooking {
    for (final b in bookings) {
      if (b.status == 'BERLANGSUNG') return b;
    }
    return null;
  }

  BookingModel? get upcomingBooking {
    final upcoming = bookings
        .where((b) => b.status == 'DISETUJUI')
        .toList()
      ..sort((a, b) {
        final cmpDate = a.date.compareTo(b.date);
        return cmpDate != 0 ? cmpDate : a.startTime.compareTo(b.startTime);
      });
    return upcoming.isEmpty ? null : upcoming.first;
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
      logoutError = e.message;
    }
    api.authToken = null;
    currentUser = null;
    buildings = [];
    rooms = [];
    filteredRooms = [];
    bookings = [];
    notifications = [];
    errorMessage = logoutError;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConfig.prefUserJson);
    notifyListeners();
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

      buildings = fetchedBuildings;
      rooms = fetchedRooms;
      filteredRooms = List<RoomModel>.from(fetchedRooms);
      bookings = fetchedBookings;
      notifications = fetchedNotifs;
      errorMessage = null;
    } catch (e) {
      if (!silent) {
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
      errorMessage = msg;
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
