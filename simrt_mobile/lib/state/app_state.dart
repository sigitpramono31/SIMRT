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
  bool isDemoMode = false;
  String? errorMessage;
  String lastLifecycleEvent = 'init';

  UserModel? currentUser;
  List<BuildingModel> buildings = [];
  List<RoomModel> rooms = [];
  List<RoomModel> filteredRooms = [];
  List<BookingModel> bookings = [];
  List<NotificationModel> notifications = [];
  final Map<String, List<BookingHistoryModel>> _demoHistories = {};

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

  BookingModel? get nextActiveBooking {
    final active = bookings
        .where((b) => b.status == 'BERLANGSUNG' || b.status == 'DISETUJUI')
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

  /// Mode Preview Demo sementara (offline) sebelum REST API backend aktif
  void enterDemoMode({bool asAdmin = false}) {
    isDemoMode = true;
    api.authToken = null;
    loading = false;
    submitting = false;
    errorMessage = null;

    currentUser = asAdmin
        ? const UserModel(
            nip: 'admin',
            fullName: 'Administrator Sistem',
            unit: 'Instalasi SIMRS & IT',
            role: 'ADMIN',
            active: true,
          )
        : const UserModel(
            nip: 'peminjam',
            fullName: 'Staf Peminjam',
            unit: 'Unit Pelayanan',
            role: 'PEMINJAM',
            active: true,
          );

    buildings = const [
      BuildingModel(code: 'GD-01', name: 'Siti Bariyah', floorCount: 4, active: true),
      BuildingModel(code: 'GD-02', name: 'Baja', floorCount: 5, active: true),
      BuildingModel(code: 'GD-03', name: 'Gedung Siti Moendjijah', floorCount: 9, active: true),
    ];

    rooms = const [
      RoomModel(
        id: 'R-01',
        name: 'Ruangan OK',
        building: 'Siti Bariyah',
        floor: 'Lantai 4',
        capacity: 10,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Belum ada peminjam pada jam ini',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Pengelola Fasilitas'],
      ),
      RoomModel(
        id: 'R-02',
        name: 'masjid',
        building: 'Baja',
        floor: 'Lantai 4',
        capacity: 80,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Siap digunakan untuk kegiatan bersama',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Muh. Sigit'],
      ),
      RoomModel(
        id: 'R-03',
        name: '4.4.12',
        building: 'Gedung Siti Moendjijah',
        floor: 'Lantai 4',
        capacity: 20,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Siap digunakan untuk rapat atau diskusi unit',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Muh. Sigit'],
      ),
      RoomModel(
        id: 'R-04',
        name: 'Ruang Rapat Utama',
        building: 'Siti Bariyah',
        floor: 'Lantai 1',
        capacity: 30,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Belum ada peminjam pada jam ini',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Pengelola Fasilitas'],
      ),
      RoomModel(
        id: 'R-05',
        name: 'Ruang Diskusi Medis A',
        building: 'Siti Bariyah',
        floor: 'Lantai 1',
        capacity: 15,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Belum ada peminjam pada jam ini',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Pengelola Fasilitas'],
      ),
      RoomModel(
        id: 'R-06',
        name: 'Ruang Koordinasi IGD',
        building: 'Baja',
        floor: 'Lantai 1',
        capacity: 20,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Belum ada peminjam pada jam ini',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Muh. Sigit'],
      ),
      RoomModel(
        id: 'R-07',
        name: 'Aula Pertemuan 1',
        building: 'Gedung Siti Moendjijah',
        floor: 'Lantai 1',
        capacity: 80,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Siap digunakan untuk kegiatan skala besar',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Muh. Sigit'],
      ),
      RoomModel(
        id: 'R-08',
        name: 'Ruang Konsultasi Tim',
        building: 'Gedung Siti Moendjijah',
        floor: 'Lantai 1',
        capacity: 12,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Belum ada peminjam pada jam ini',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Pengelola Fasilitas'],
      ),
      RoomModel(
        id: 'R-09',
        name: 'Ruang Rapat Direksi',
        building: 'Siti Bariyah',
        floor: 'Lantai 2',
        capacity: 25,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Belum ada peminjam pada jam ini',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Pengelola Fasilitas'],
      ),
      RoomModel(
        id: 'R-10',
        name: 'Ruang Diklat Keperawatan',
        building: 'Siti Bariyah',
        floor: 'Lantai 2',
        capacity: 40,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Siap digunakan untuk pelatihan & rapat unit',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Muh. Sigit'],
      ),
      RoomModel(
        id: 'R-11',
        name: 'Ruang Presentasi Kasus',
        building: 'Baja',
        floor: 'Lantai 2',
        capacity: 20,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Belum ada peminjam pada jam ini',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Muh. Sigit'],
      ),
      RoomModel(
        id: 'R-12',
        name: 'Ruang Rapat Komite Medik',
        building: 'Baja',
        floor: 'Lantai 2',
        capacity: 18,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Belum ada peminjam pada jam ini',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Pengelola Fasilitas'],
      ),
      RoomModel(
        id: 'R-13',
        name: 'Ruang Seminar 2A',
        building: 'Gedung Siti Moendjijah',
        floor: 'Lantai 2',
        capacity: 50,
        statusCode: 'TERSEDIA',
        statusLabel: 'Tersedia',
        statusDetail: 'Siap digunakan untuk seminar & pertemuan',
        maintenanceMode: false,
        maintenanceReason: '',
        managers: ['Muh. Sigit'],
      ),
    ];
    filteredRooms = List<RoomModel>.from(rooms);

    bookings = [
      const BookingModel(
        id: 'BK-DEMO-01',
        roomId: 'R-04',
        roomName: 'Ruang Rapat Utama',
        borrowerNip: 'peminjam',
        borrowerName: 'Staf Peminjam',
        title: 'Rapat Koordinasi Unit',
        date: '2026-12-11',
        startTime: '09:00',
        endTime: '11:00',
        urgency: 'RUTIN',
        status: 'DISETUJUI',
        note: 'Evaluasi layanan mingguan (Mode Demo)',
      ),
      const BookingModel(
        id: 'BK-DEMO-02',
        roomId: 'R-01',
        roomName: 'Ruangan OK',
        borrowerNip: 'peminjam',
        borrowerName: 'Staf Peminjam',
        title: 'Penerimaan Mahasiswa Magang',
        date: '2026-12-08',
        startTime: '10:00',
        endTime: '12:00',
        urgency: 'RUTIN',
        status: 'SELESAI',
        note: 'Orientasi peserta magang',
      ),
    ];

    _demoHistories
      ..clear()
      ..['BK-DEMO-01'] = const [
        BookingHistoryModel(
          eventType: 'STATUS',
          fromStatus: '',
          toStatus: 'DISETUJUI',
          description: 'Peminjaman otomatis dikonfirmasi saat jadwal dibuat.',
          actorName: 'Staf Peminjam',
          actorNip: 'peminjam',
          actorRole: 'PEMINJAM',
          changedAt: '10/12/2026 09:00',
        ),
      ]
      ..['BK-DEMO-02'] = const [
        BookingHistoryModel(
          eventType: 'STATUS',
          fromStatus: 'BERLANGSUNG',
          toStatus: 'SELESAI',
          description: 'Jadwal peminjaman telah berakhir.',
          actorName: 'SISTEM',
          actorRole: 'SISTEM',
          changedAt: '08/12/2026 12:00',
        ),
      ];

    notifications = [
      NotificationModel(
        id: 'NT-DEMO-1',
        targetRole: currentUser!.role,
        title: 'Mode Preview Demo Aktif',
        message:
            'Anda sedang mencoba tampilan SIMRT Mobile secara lokal. Hubungkan ke REST API Tomcat 9 untuk data MySQL real-time.',
        timeLabel: 'Baru saja',
        category: 'INFO',
        read: false,
      ),
      NotificationModel(
        id: 'NT-DEMO-2',
        targetRole: currentUser!.role,
        title: 'Peminjaman Terjadwal',
        message:
            'Kegiatan "Rapat Koordinasi Unit" di Ruang Rapat Utama (2026-12-11 09:00–11:00) berhasil dijadwalkan.',
        timeLabel: 'Hari ini, 09:00',
        category: 'INFO',
        read: false,
      ),
    ];

    notifyListeners();
  }

  Future<void> updateServerUrl(String rawUrl) async {
    final normalized = AppConfig.normalizeBaseUrl(rawUrl);
    api.baseUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConfig.prefServerUrl, normalized);
    notifyListeners();
  }

  Future<bool> login(String username, String password) async {
    isDemoMode = false;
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
    if (!isDemoMode) {
      try {
        await api.logout();
      } on ApiException catch (e) {
        logoutError = e.message;
      }
    }
    isDemoMode = false;
    api.authToken = null;
    currentUser = null;
    buildings = [];
    rooms = [];
    filteredRooms = [];
    bookings = [];
    notifications = [];
    _demoHistories.clear();
    errorMessage = logoutError;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConfig.prefUserJson);
    notifyListeners();
  }

  /// Dipanggil saat aplikasi kembali aktif (AppLifecycleState.resumed)
  Future<void> handleLifecycleChange(String stateLabel) async {
    lastLifecycleEvent = stateLabel;
    if (stateLabel == 'resumed' && currentUser != null && !isDemoMode) {
      await refreshAllData(silent: true);
    } else {
      notifyListeners();
    }
  }

  Future<void> refreshAllData({bool silent = false}) async {
    final user = currentUser;
    if (user == null) return;
    if (isDemoMode) {
      filteredRooms = List<RoomModel>.from(rooms);
      notifyListeners();
      return;
    }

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
    if (isDemoMode) {
      filteredRooms = rooms.where((r) {
        if (r.capacity < minCapacity) return false;
        if (building != 'ALL' && r.building != building) return false;
        return true;
      }).toList();
      notifyListeners();
      return null;
    }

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

    if (isDemoMode) {
      final room = rooms.firstWhere(
        (r) => r.id == roomId,
        orElse: () => rooms.first,
      );
      final id = 'BK-DEMO-${DateTime.now().millisecondsSinceEpoch % 10000}';
      final created = BookingModel(
        id: id,
        roomId: room.id,
        roomName: room.name,
        borrowerNip: user.nip,
        borrowerName: user.fullName,
        title: title.trim(),
        date: date,
        startTime: startTime,
        endTime: endTime,
        urgency: urgency,
        status: 'DISETUJUI',
        note: note.trim(),
      );
      bookings = [created, ...bookings];
      _demoHistories[id] = [
        BookingHistoryModel(
          eventType: 'STATUS',
          fromStatus: '',
          toStatus: 'DISETUJUI',
          description: 'Peminjaman otomatis dikonfirmasi saat jadwal dibuat.',
          actorName: user.fullName,
          actorNip: user.nip,
          actorRole: user.role,
          changedAt: 'Baru saja',
        ),
      ];
      notifications = [
        NotificationModel(
          id: 'NT-DEMO-${DateTime.now().millisecondsSinceEpoch}',
          targetRole: user.role,
          title: 'Peminjaman Terjadwal',
          message:
              'Kegiatan "${created.title}" di ${created.roomName} ($date $startTime–$endTime) berhasil dijadwalkan.',
          timeLabel: 'Baru saja',
          category: 'INFO',
          read: false,
        ),
        ...notifications,
      ];
      notifyListeners();
      return null;
    }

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

    if (isDemoMode) {
      bookings = bookings.map((b) {
        if (b.id != bookingId) return b;
        return BookingModel(
          id: b.id,
          roomId: b.roomId,
          roomName: b.roomName,
          borrowerNip: b.borrowerNip,
          borrowerName: b.borrowerName,
          title: b.title,
          date: b.date,
          startTime: b.startTime,
          endTime: b.endTime,
          urgency: b.urgency,
          status: 'DIBATALKAN',
          note: b.note,
        );
      }).toList();
      _demoHistories[bookingId] = [
        BookingHistoryModel(
          eventType: 'STATUS',
          fromStatus: 'DISETUJUI',
          toStatus: 'DIBATALKAN',
          description: 'Peminjaman dibatalkan oleh peminjam (Mode Demo).',
          actorName: user.fullName,
          actorNip: user.nip,
          actorRole: user.role,
          changedAt: 'Baru saja',
        ),
        ...?_demoHistories[bookingId],
      ];
      notifyListeners();
      return null;
    }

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
    if (isDemoMode) {
      return Future.value(_demoHistories[bookingId] ?? const []);
    }
    return api.fetchBookingHistory(
      bookingId,
      borrowerNip: (user != null && !user.isAdmin) ? user.nip : null,
    );
  }

  Future<String?> markAllNotificationsRead() async {
    final user = currentUser;
    if (user == null) return null;

    if (isDemoMode) {
      notifications = notifications
          .map((n) => NotificationModel(
                id: n.id,
                targetRole: n.targetRole,
                title: n.title,
                message: n.message,
                timeLabel: n.timeLabel,
                category: n.category,
                read: true,
              ))
          .toList();
      notifyListeners();
      return null;
    }

    try {
      await api.markAllNotificationsRead(user.nip);
      await refreshAllData(silent: true);
      return null;
    } catch (e) {
      return e.toString();
    }
  }
}
