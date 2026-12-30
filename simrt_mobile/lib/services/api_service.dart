import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/booking_history_model.dart';
import '../models/booking_model.dart';
import '../models/building_model.dart';
import '../models/notification_model.dart';
import '../models/room_model.dart';
import '../models/staff_directory_item.dart';
import '../models/user_model.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiService {
  String baseUrl;
  final Duration timeout;
  String? authToken;
  void Function(String message)? onUnauthorized;

  ApiService({
    required this.baseUrl,
    this.timeout = const Duration(seconds: 10),
    this.onUnauthorized,
  });

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalized = baseUrl.replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$normalized$path').replace(queryParameters: query);
  }

  Map<String, String> _headers({bool json = false}) {
    final headers = <String, String>{'Accept': 'application/json'};
    if (json) headers['Content-Type'] = 'application/json; charset=UTF-8';
    final token = authToken;
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Map<String, dynamic> _decodeEnvelope(
    http.Response response, {
    bool notifyUnauthorized = true,
  }) {
    Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException(
        'Respons server tidak valid (HTTP ${response.statusCode}). Pastikan REST API SIMRT sudah aktif.',
        statusCode: response.statusCode,
      );
    }

    final ok = body['success'] == true &&
        response.statusCode >= 200 &&
        response.statusCode < 300;
    if (!ok) {
      final message =
          (body['message'] ?? 'Terjadi kesalahan pada server.').toString();
      if (notifyUnauthorized &&
          response.statusCode == 401 &&
          authToken != null &&
          authToken!.isNotEmpty) {
        onUnauthorized?.call(message);
      }
      throw ApiException(
        message,
        statusCode: response.statusCode,
      );
    }
    return body;
  }

  Future<T> _safeCall<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException(
        'Koneksi ke server SIMRT timeout. Periksa server Tomcat 9 dan jaringan Wi-Fi.',
      );
    } catch (_) {
      throw ApiException(
        'Tidak dapat terhubung ke server ($baseUrl). Pastikan Tomcat 9 berjalan & endpoint /api aktif.',
      );
    }
  }

  Future<bool> checkHealth() {
    return _safeCall(() async {
      final res = await http
          .get(_uri('/health'), headers: _headers())
          .timeout(timeout);
      _decodeEnvelope(res);
      return true;
    });
  }

  Future<UserModel> login(String username, String password) {
    return _safeCall(() async {
      final res = await http
          .post(
            _uri('/auth/login'),
            headers: _headers(json: true),
            body: jsonEncode({'username': username, 'password': password}),
          )
          .timeout(timeout);
      final env = _decodeEnvelope(res, notifyUnauthorized: false);
      final user = UserModel.fromJson(env['data'] as Map<String, dynamic>);
      authToken = user.accessToken;
      return user;
    });
  }

  Future<void> logout() async {
    final token = authToken;
    if (token == null || token.isEmpty) return;
    try {
      await _safeCall(() async {
        final res = await http
            .post(_uri('/auth/logout'), headers: _headers())
            .timeout(timeout);
        _decodeEnvelope(res, notifyUnauthorized: false);
      });
    } finally {
      authToken = null;
    }
  }

  Future<List<BuildingModel>> fetchBuildings() {
    return _safeCall(() async {
      final res = await http
          .get(_uri('/buildings'), headers: _headers())
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      final list = (env['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => BuildingModel.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<List<String>> fetchUnits() {
    return _safeCall(() async {
      final res = await http
          .get(_uri('/units'), headers: _headers())
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      final list = (env['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    });
  }

  Future<List<StaffDirectoryItem>> fetchStaffDirectory() {
    return _safeCall(() async {
      final res = await http
          .get(_uri('/users/directory'), headers: _headers())
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      final list = (env['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => StaffDirectoryItem.fromJson(e as Map<String, dynamic>))
          .where((s) => s.name.isNotEmpty)
          .toList();
    });
  }

  Future<String> fetchStaffParafBase64(String pin) {
    return _safeCall(() async {
      final res = await http
          .get(_uri('/users/paraf', {'pin': pin}), headers: _headers())
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      final data = env['data'] as Map<String, dynamic>? ?? const {};
      return (data['paraf'] ?? '').toString().trim();
    });
  }

  Future<List<RoomModel>> fetchRooms({
    String? date,
    String? start,
    String? end,
    int? minCapacity,
    String? building,
  }) {
    final query = <String, String>{};
    if (date != null) query['date'] = date;
    if (start != null) query['start'] = start;
    if (end != null) query['end'] = end;
    if (minCapacity != null && minCapacity > 0) {
      query['minCapacity'] = '$minCapacity';
    }
    if (building != null && building != 'ALL') query['building'] = building;

    return _safeCall(() async {
      final res = await http
          .get(
            _uri('/rooms', query.isEmpty ? null : query),
            headers: _headers(),
          )
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      final list = (env['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => RoomModel.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<List<BookingModel>> fetchBookings({
    String? borrowerNip,
    String? roomId,
    String? status,
    String? scope,
    String? date,
  }) {
    final query = <String, String>{};
    if (borrowerNip != null) query['borrowerNip'] = borrowerNip;
    if (roomId != null) query['roomId'] = roomId;
    if (status != null) query['status'] = status;
    if (scope != null) query['scope'] = scope;
    if (date != null) query['date'] = date;

    return _safeCall(() async {
      final res = await http
          .get(
            _uri('/bookings', query.isEmpty ? null : query),
            headers: _headers(),
          )
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      final list = (env['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => BookingModel.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<BookingModel> createBooking({
    required String roomId,
    required String borrowerNip,
    required String borrowerName,
    required String actorRole,
    required String title,
    required String date,
    required String startTime,
    required String endTime,
    required String note,
    String? unit,
    String urgency = 'RUTIN',
  }) {
    final payload = <String, dynamic>{
      'roomId': roomId,
      'borrowerNip': borrowerNip,
      'borrowerName': borrowerName,
      'actorRole': actorRole,
      'title': title,
      'date': date,
      'startTime': startTime,
      'endTime': endTime,
      'urgency': urgency,
      'note': note,
    };
    if (unit != null && unit.trim().isNotEmpty) {
      payload['unit'] = unit.trim();
    }
    return _safeCall(() async {
      final res = await http
          .post(
            _uri('/bookings'),
            headers: _headers(json: true),
            body: jsonEncode(payload),
          )
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      return BookingModel.fromJson(env['data'] as Map<String, dynamic>);
    });
  }

  Future<void> cancelBooking({
    required String bookingId,
    required String borrowerNip,
    required String actorName,
    required String actorRole,
    required String reason,
  }) {
    return _safeCall(() async {
      final res = await http
          .put(
            _uri('/bookings/action'),
            headers: _headers(json: true),
            body: jsonEncode({
              'bookingId': bookingId,
              'action': 'CANCEL',
              'borrowerNip': borrowerNip,
              'actorName': actorName,
              'actorRole': actorRole,
              'reason': reason,
            }),
          )
          .timeout(timeout);
      _decodeEnvelope(res);
    });
  }

  Future<List<BookingHistoryModel>> fetchBookingHistory(
    String bookingId, {
    String? borrowerNip,
  }) {
    final query = <String, String>{'bookingId': bookingId};
    if (borrowerNip != null) query['borrowerNip'] = borrowerNip;

    return _safeCall(() async {
      final res = await http
          .get(_uri('/bookings/history', query), headers: _headers())
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      final list = (env['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => BookingHistoryModel.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<List<NotificationModel>> fetchNotifications(String nip) {
    return _safeCall(() async {
      final res = await http
          .get(_uri('/notifications', {'nip': nip}), headers: _headers())
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      final list = (env['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => NotificationModel.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<void> markAllNotificationsRead(String nip) {
    return _safeCall(() async {
      final res = await http
          .post(
            _uri('/notifications/read'),
            headers: _headers(json: true),
            body: jsonEncode({'nip': nip}),
          )
          .timeout(timeout);
      _decodeEnvelope(res);
    });
  }
}
