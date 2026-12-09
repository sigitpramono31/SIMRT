import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/booking_history_model.dart';
import '../models/booking_model.dart';
import '../models/building_model.dart';
import '../models/notification_model.dart';
import '../models/room_model.dart';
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

  ApiService({
    required this.baseUrl,
    this.timeout = const Duration(seconds: 10),
  });

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalized = baseUrl.replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$normalized$path').replace(queryParameters: query);
  }

  Map<String, dynamic> _decodeEnvelope(http.Response response) {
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
      throw ApiException(
        (body['message'] ?? 'Terjadi kesalahan pada server.').toString(),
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

  Future<UserModel> login(String username, String password) {
    return _safeCall(() async {
      final res = await http
          .post(
            _uri('/auth/login'),
            headers: {'Content-Type': 'application/json; charset=UTF-8'},
            body: jsonEncode({'username': username, 'password': password}),
          )
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      return UserModel.fromJson(env['data'] as Map<String, dynamic>);
    });
  }

  Future<List<BuildingModel>> fetchBuildings() {
    return _safeCall(() async {
      final res = await http.get(_uri('/buildings')).timeout(timeout);
      final env = _decodeEnvelope(res);
      final list = (env['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => BuildingModel.fromJson(e as Map<String, dynamic>))
          .toList();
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
          .get(_uri('/rooms', query.isEmpty ? null : query))
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      final list = (env['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => RoomModel.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<List<BookingModel>> fetchBookings({
    String? borrowerName,
    String? roomId,
    String? status,
  }) {
    final query = <String, String>{};
    if (borrowerName != null) query['borrowerName'] = borrowerName;
    if (roomId != null) query['roomId'] = roomId;
    if (status != null) query['status'] = status;

    return _safeCall(() async {
      final res = await http
          .get(_uri('/bookings', query.isEmpty ? null : query))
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
    required String borrowerName,
    required String actorRole,
    required String title,
    required String date,
    required String startTime,
    required String endTime,
    required String note,
    String urgency = 'RUTIN',
  }) {
    return _safeCall(() async {
      final res = await http
          .post(
            _uri('/bookings'),
            headers: {'Content-Type': 'application/json; charset=UTF-8'},
            body: jsonEncode({
              'roomId': roomId,
              'borrowerName': borrowerName,
              'actorRole': actorRole,
              'title': title,
              'date': date,
              'startTime': startTime,
              'endTime': endTime,
              'urgency': urgency,
              'note': note,
            }),
          )
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      return BookingModel.fromJson(env['data'] as Map<String, dynamic>);
    });
  }

  Future<void> performBookingAction({
    required String bookingId,
    required String action, // APPROVE | REJECT | CANCEL | RESCHEDULE
    required String actorName,
    required String actorRole,
    String? reason,
    String? date,
    String? startTime,
    String? endTime,
  }) {
    return _safeCall(() async {
      final payload = <String, dynamic>{
        'bookingId': bookingId,
        'action': action,
        'actorName': actorName,
        'actorRole': actorRole,
      };
      if (reason != null) payload['reason'] = reason;
      if (date != null) payload['date'] = date;
      if (startTime != null) payload['startTime'] = startTime;
      if (endTime != null) payload['endTime'] = endTime;

      final res = await http
          .put(
            _uri('/bookings/action'),
            headers: {'Content-Type': 'application/json; charset=UTF-8'},
            body: jsonEncode(payload),
          )
          .timeout(timeout);
      _decodeEnvelope(res);
    });
  }

  Future<List<BookingHistoryModel>> fetchBookingHistory(String bookingId) {
    return _safeCall(() async {
      final res = await http
          .get(_uri('/bookings/history', {'bookingId': bookingId}))
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      final list = (env['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => BookingHistoryModel.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<List<NotificationModel>> fetchNotifications(String role) {
    return _safeCall(() async {
      final res = await http
          .get(_uri('/notifications', {'role': role}))
          .timeout(timeout);
      final env = _decodeEnvelope(res);
      final list = (env['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => NotificationModel.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<void> markAllNotificationsRead(String role) {
    return _safeCall(() async {
      final res = await http
          .post(
            _uri('/notifications/read'),
            headers: {'Content-Type': 'application/json; charset=UTF-8'},
            body: jsonEncode({'role': role}),
          )
          .timeout(timeout);
      _decodeEnvelope(res);
    });
  }
}
