import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_config.dart';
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
      .where((r) =>
          !r.maintenanceMode &&
          (r.statusCode == 'TERSEDIA' || r.statusCode == 'ANTREAN'))
      .toList();

  int get pendingBookingsCount =>
      bookings.where((b) => b.status == 'MENUNGGU').length;

  BookingModel? get nextActiveBooking {
    final active = bookings
        .where((b) =>
            b.status == 'BERLANGSUNG' ||
            b.status == 'DISETUJUI' ||
            b.status == 'MENUNGGU')
        .toList()
      ..sort((a, b) {
        if (a.status == 'BERLANGSUNG' && b.status != 'BERLANGSUNG') return -1;
        if (b.status == 'BERLANGSUNG' && a.status != 'BERLANGSUNG') return 1;
        final cmpDate = a.date.compareTo(b.date);
        return cmpDate != 0 ? cmpDate : a.startTime.compareTo(b.startTime);
      });
    return active.isEmpty ? null : active.first;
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
        currentUser = UserModel.fromJson(
          jsonDecode(savedUser) as Map<String, dynamic>,
        );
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

  Future<bool> login(String username, String password) async {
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
    currentUser = null;
    buildings = [];
    rooms = [];
    filteredRooms = [];
    bookings = [];
    notifications = [];
    errorMessage = null;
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
        borrowerName: user.isAdmin ? null : user.fullName,
      );
      final fetchedNotifs = await api.fetchNotifications(user.role);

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

  Future<String?> rescheduleBooking({
    required String bookingId,
    required String date,
    required String startTime,
    required String endTime,
  }) async {
    final user = currentUser;
    if (user == null) return 'Sesi login berakhir.';

    submitting = true;
    notifyListeners();
    try {
      await api.performBookingAction(
        bookingId: bookingId,
        action: 'RESCHEDULE',
        actorName: user.fullName,
        actorRole: user.role,
        date: date,
        startTime: startTime,
        endTime: endTime,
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
      await api.performBookingAction(
        bookingId: bookingId,
        action: 'CANCEL',
        actorName: user.fullName,
        actorRole: user.role,
        reason: 'Pengajuan dibatalkan oleh peminjam melalui SIMRT Mobile.',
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
    return api.fetchBookingHistory(bookingId);
  }

  Future<String?> markAllNotificationsRead() async {
    final user = currentUser;
    if (user == null) return null;
    try {
      await api.markAllNotificationsRead(user.role);
      await refreshAllData(silent: true);
      return null;
    } catch (e) {
      return e.toString();
    }
  }
}
