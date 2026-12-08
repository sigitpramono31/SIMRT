import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_config.dart';
import '../models/booking_model.dart';
import '../models/notification_model.dart';
import '../models/room_model.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';

class AppState extends ChangeNotifier {
  final ApiService api = ApiService(baseUrl: AppConfig.defaultBaseUrl);

  bool initialized = false;
  bool loading = false;
  String? errorMessage;
  String lastLifecycleEvent = 'init';

  UserModel? currentUser;
  List<RoomModel> rooms = [];
  List<BookingModel> bookings = [];
  List<NotificationModel> notifications = [];

  int get unreadNotificationCount =>
      notifications.where((n) => !n.read).length;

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
    rooms = [];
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

      rooms = fetchedRooms;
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
}
