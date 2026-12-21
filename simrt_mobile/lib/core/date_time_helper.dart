import 'package:flutter/material.dart';

class DateTimeHelper {
  /// Daftar jam mulai (07:00 - 15:00) untuk peminjaman kelipatan 1 jam hingga 16:00
  static final List<String> startHourOptions = List.generate(9, (index) {
    final hour = 7 + index;
    return '${hour.toString().padLeft(2, '0')}:00';
  });

  /// Menghitung jam selesai dari jam mulai + durasi (jam), maksimal 16:00
  static String addHours(String startTime, int hours) {
    final start = parseTime24(startTime);
    if (start == null) return '10:00';
    final endHour = (start.hour + hours).clamp(8, 16);
    return '${endHour.toString().padLeft(2, '0')}:00';
  }

  /// Maksimal durasi (jam) yang tersedia dari jam mulai hingga 16:00
  static int maxDurationHours(String startTime) {
    final start = parseTime24(startTime);
    if (start == null) return 1;
    return (16 - start.hour).clamp(1, 9);
  }

  /// Daftar sesi 1 jam (07:00 - 16:00) selaras MainViewModel.getSessionOptions()
  static final List<String> sessionOptions = List.generate(9, (index) {
    final startHour = 7 + index;
    final endHour = startHour + 1;
    return '${startHour.toString().padLeft(2, '0')}:00 - ${endHour.toString().padLeft(2, '0')}:00';
  });

  static const List<String> _weekdays = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> _shortWeekdays = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  static const List<String> _fullMonths = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _shortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  /// Mengubah "2026-12-12" menjadi "Sabtu, 12 Des 2026"
  static String toReadableDate(String isoDate) {
    final parsed = parseIsoDate(isoDate);
    if (parsed == null) return isoDate;
    final dayName = _weekdays[parsed.weekday - 1];
    final monthName = _shortMonths[parsed.month - 1];
    return '$dayName, ${parsed.day} $monthName ${parsed.year}';
  }

  /// Mengubah DateTime menjadi "Kamis, 17 Desember 2026"
  static String toFullReadableDate(DateTime date) {
    final dayName = _weekdays[date.weekday - 1];
    final monthName = _fullMonths[date.month - 1];
    return '$dayName, ${date.day} $monthName ${date.year}';
  }

  /// Mengubah DateTime menjadi "Desember 2026"
  static String toMonthYear(DateTime date) {
    return '${_fullMonths[date.month - 1]} ${date.year}';
  }

  /// Mengubah DateTime menjadi singkatan hari 3 huruf: "Sen", "Sel", ...
  static String toShortWeekday(DateTime date) {
    return _shortWeekdays[date.weekday - 1];
  }

  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Format label tampilan sesi dengan en dash tipografis: "09:00–10:00 WIB"
  static String formatSessionLabel(String session) {
    final (start, end) = splitSession(session);
    return '$start–$end WIB';
  }

  /// Mengambil pasangan (startTime, endTime) dari string sesi "09:00 - 10:00"
  static (String, String) splitSession(String session) {
    final parts = session.split(' - ');
    if (parts.length == 2) {
      return (parts[0].trim(), parts[1].trim());
    }
    return ('09:00', '10:00');
  }

  /// Memilih sesi default terdekat yang belum lewat untuk tanggal hari ini
  static String defaultSessionForDate(DateTime date) {
    final now = DateTime.now();
    final isToday = date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
    if (!isToday) return sessionOptions[2]; // 09:00 - 10:00
    for (final session in sessionOptions) {
      final (startStr, _) = splitSession(session);
      final start = parseTime24(startStr);
      if (start != null && start.hour > now.hour) {
        return session;
      }
    }
    return sessionOptions.first;
  }

  static String toIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String toDisplayDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString().padLeft(4, '0');
    return '$d/$m/$y';
  }

  static String toTime24(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  static DateTime? parseIsoDate(String raw) {
    final parts = raw.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  static TimeOfDay? parseTime24(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  static bool isPastSession(DateTime date, String startTimeStr) {
    final start = parseTime24(startTimeStr);
    if (start == null) return false;
    final now = DateTime.now();
    final sessionStart = DateTime(
      date.year,
      date.month,
      date.day,
      start.hour,
      start.minute,
    );
    return sessionStart.isBefore(now);
  }
}
