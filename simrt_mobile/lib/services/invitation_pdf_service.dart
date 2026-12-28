import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../core/date_time_helper.dart';
import '../models/booking_model.dart';
import '../models/room_model.dart';
import '../models/staff_directory_item.dart';

enum InvitationTemplate {
  resmi('Undangan Resmi RSU PKU Bantul'),
  singkat('Undangan Koordinasi Singkat');

  final String label;
  const InvitationTemplate(this.label);
}

class InvitationPdfService {
  static const List<String> _weekdays = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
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

  static String _dayName(String isoDate) {
    final parsed = DateTimeHelper.parseIsoDate(isoDate);
    if (parsed == null) return '-';
    return _weekdays[parsed.weekday - 1];
  }

  static String _dateOnlyLong(String isoDate) {
    final parsed = DateTimeHelper.parseIsoDate(isoDate);
    if (parsed == null) return isoDate;
    return '${parsed.day} ${_fullMonths[parsed.month - 1]} ${parsed.year}';
  }

  static String _todayDateOnlyLong() {
    final now = DateTime.now();
    return '${now.day} ${_fullMonths[now.month - 1]} ${now.year}';
  }

  static String _formatDotTime(String hhmm) => hhmm.replaceAll(':', '.');

  static String _roomLocationText(BookingModel booking, RoomModel? room) {
    if (room != null && room.floor.trim().isNotEmpty) {
      return '${booking.roomName} ${room.floor.trim()}';
    }
    return booking.roomName;
  }

  static String buildFileName(BookingModel booking) {
    final safeTitle = booking.title
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final slug = safeTitle.isEmpty ? 'Rapat' : safeTitle;
    return 'Undangan_${slug}_${booking.date}.pdf';
  }

  /// Teks undangan siap salin (misalnya untuk WhatsApp / pesan internal).
  static String buildPlainText({
    required BookingModel booking,
    RoomModel? room,
    required List<StaffDirectoryItem> recipients,
    required InvitationTemplate template,
    required String signerName,
    required String signerTitle,
  }) {
    final day = _dayName(booking.date);
    final dateOnly = _dateOnlyLong(booking.date);
    final timeText =
        'Pukul ${_formatDotTime(booking.startTime)} - ${_formatDotTime(booking.endTime)} WIB';
    final placeText = _roomLocationText(booking, room);
    final recipientLines = recipients
        .asMap()
        .entries
        .map((e) => '${e.key + 1}. ${e.value.name}')
        .join('\n');
    final noteSection = booking.note.trim().isNotEmpty
        ? '\nCatatan : ${booking.note.trim()}'
        : '';

    if (template == InvitationTemplate.singkat) {
      return '''*UNDANGAN*
Kepada yth Bapak/Ibu/Saudara:
$recipientLines
di PKU Bantul

• Hari    : $day
• Tanggal : $dateOnly
• Waktu   : $timeText
• Tempat  : $placeText
• Agenda  : ${booking.title}$noteSection

Atas perhatian dan kehadiran Bpk/Ibu/Sdr kami ucapkan terima kasih.
${signerTitle.trim().isNotEmpty ? '${signerTitle.trim()}\n' : ''}$signerName''';
    }

    return '''*UNDANGAN*

Kepada yth
Bapak/Ibu/Saudara
$recipientLines
di PKU Bantul

_Assalaamu'alaikum wr. wb._

Mengharap kehadiran Bapak/Ibu/Saudara pada pertemuan yang Insya Allah akan kami selenggarakan pada :

Hari    : $day
Tanggal : $dateOnly
Waktu   : $timeText
Tempat  : $placeText
Agenda  : ${booking.title}$noteSection

Atas perhatian dan kehadiran Bpk/Ibu/Sdr kami ucapkan terima kasih.
_Wassalaamu'alaikum wr. wb._

Bantul, ${_todayDateOnlyLong()}
${signerTitle.trim().isNotEmpty ? '${signerTitle.trim()}\n' : ''}$signerName''';
  }

  static Uint8List? _decodeParafBase64(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.length == 65535) return null;
    try {
      final commaIdx = trimmed.indexOf(',');
      final payload =
          (trimmed.startsWith('data:image') && commaIdx >= 0)
              ? trimmed.substring(commaIdx + 1)
              : trimmed;
      final normalized = payload.replaceAll(RegExp(r'\s+'), '');
      if (normalized.isEmpty) return null;
      return base64Decode(normalized);
    } catch (_) {
      return null;
    }
  }

  /// Membuat dokumen PDF A4 format 2 kolom sesuai surat resmi RSU PKU Muhammadiyah Bantul.
  static Future<Uint8List> buildPdfBytes({
    required BookingModel booking,
    RoomModel? room,
    required List<StaffDirectoryItem> recipients,
    required InvitationTemplate template,
    required String signerName,
    required String signerTitle,
    String signerParafBase64 = '',
  }) async {
    pw.MemoryImage? logoImage;
    try {
      final data = await rootBundle.load('assets/images/logo_pku_bantul.jpg');
      logoImage = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      logoImage = null;
    }

    pw.MemoryImage? parafImage;
    final parafBytes = _decodeParafBase64(signerParafBase64);
    if (parafBytes != null && parafBytes.isNotEmpty) {
      try {
        parafImage = pw.MemoryImage(parafBytes);
      } catch (_) {
        parafImage = null;
      }
    }

    final serif = pw.Font.times();
    final serifBold = pw.Font.timesBold();
    final serifItalic = pw.Font.timesItalic();
    final serifBoldItalic = pw.Font.timesBoldItalic();
    final sans = pw.Font.helvetica();
    final sansBold = pw.Font.helveticaBold();

    final day = _dayName(booking.date);
    final dateOnly = _dateOnlyLong(booking.date);
    final timeText =
        'Pukul ${_formatDotTime(booking.startTime)} - ${_formatDotTime(booking.endTime)} WIB';
    final placeText = _roomLocationText(booking, room);
    final isResmi = template == InvitationTemplate.resmi;

    final doc = pw.Document(
      title: 'Undangan ${booking.title}',
      author: signerName,
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 28, 36, 36),
        build: (context) => [
          // ==================== KOP SURAT ====================
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logoImage != null)
                pw.Image(logoImage, width: 54, height: 54)
              else
                pw.Container(
                  width: 50,
                  height: 50,
                  decoration: pw.BoxDecoration(
                    shape: pw.BoxShape.circle,
                    border: pw.Border.all(color: PdfColors.black, width: 1.5),
                  ),
                  alignment: pw.Alignment.center,
                  child: pw.Text(
                    'PKU',
                    style: pw.TextStyle(font: sansBold, fontSize: 12),
                  ),
                ),
              pw.SizedBox(width: 14),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'RSU PKU MUHAMMADIYAH BANTUL',
                      style: pw.TextStyle(
                        font: sansBold,
                        fontSize: 14.5,
                        color: PdfColors.black,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Jl. Jend. Sudirman 124 Bantul Yogyakarta 55711 Telp: 367 437 Fax: 368586',
                      style: pw.TextStyle(
                        font: sans,
                        fontSize: 8.8,
                        color: PdfColors.black,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          // Garis ganda kop surat
          pw.Container(height: 2.2, color: PdfColors.black),
          pw.SizedBox(height: 1.8),
          pw.Container(height: 0.7, color: PdfColors.black),
          pw.SizedBox(height: 20),

          // ==================== ISI 2 KOLOM ====================
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // KOLOM KIRI: Daftar Penerima
              pw.Expanded(
                flex: 40,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Kepada yth',
                      style: pw.TextStyle(font: serif, fontSize: 10.5),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Bapak/Ibu/Saudara',
                      style: pw.TextStyle(font: serif, fontSize: 10.5),
                    ),
                    pw.SizedBox(height: 10),
                    for (int i = 0; i < recipients.length; i++)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 5),
                        child: pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.SizedBox(
                              width: 20,
                              child: pw.Text(
                                '${i + 1}.',
                                style: pw.TextStyle(font: serif, fontSize: 10),
                              ),
                            ),
                            pw.Expanded(
                              child: pw.Text(
                                recipients[i].name,
                                style: pw.TextStyle(font: serif, fontSize: 10),
                              ),
                            ),
                          ],
                        ),
                      ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      'di PKU Bantul',
                      style: pw.TextStyle(font: serif, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 22),

              // KOLOM KANAN: Isi Undangan & Tanda Tangan
              pw.Expanded(
                flex: 60,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'UNDANGAN',
                      style: pw.TextStyle(
                        font: serifBoldItalic,
                        fontSize: 13.5,
                        decoration: pw.TextDecoration.underline,
                      ),
                    ),
                    pw.SizedBox(height: 18),
                    if (isResmi) ...[
                      pw.Text(
                        "Assalaamu'alaikum wr. wb",
                        style: pw.TextStyle(font: serifItalic, fontSize: 11.5),
                      ),
                      pw.SizedBox(height: 14),
                    ],
                    pw.Text(
                      isResmi
                          ? 'Mengharap kehadiran Bapak/Ibu/Saudara pada pertemuan yang Insya Allah akan kami selenggarakan pada :'
                          : 'Dengan hormat, kami mengharap kehadiran Bapak/Ibu/Saudara pada kegiatan koordinasi yang akan dilaksanakan pada :',
                      textAlign: pw.TextAlign.justify,
                      style: pw.TextStyle(
                        font: serif,
                        fontSize: 11.5,
                        lineSpacing: 4,
                      ),
                    ),
                    pw.SizedBox(height: 14),

                    // Detail Hari, Tanggal, Waktu, Tempat, Agenda
                    _detailLine('Hari', day, serif),
                    _detailLine('Tanggal', dateOnly, serif),
                    _detailLine('Waktu', timeText, serif),
                    _detailLine('Tempat', placeText, serif),
                    _detailLine('Agenda', booking.title, serif),
                    if (booking.note.trim().isNotEmpty)
                      _detailLine('Catatan', booking.note.trim(), serif),

                    pw.SizedBox(height: 18),
                    pw.Text(
                      'Atas perhatian dan kehadiran Bpk/Ibu/Sdr kami ucapkan terima kasih.',
                      textAlign: pw.TextAlign.justify,
                      style: pw.TextStyle(
                        font: serif,
                        fontSize: 11.5,
                        lineSpacing: 4,
                      ),
                    ),
                    if (isResmi) ...[
                      pw.SizedBox(height: 10),
                      pw.Text(
                        "Wassalaamu'alaikum wr. wb.",
                        style: pw.TextStyle(font: serifItalic, fontSize: 11.5),
                      ),
                    ],

                    pw.SizedBox(height: 30),
                    pw.Text(
                      'Bantul, ${_todayDateOnlyLong()}',
                      style: pw.TextStyle(font: serif, fontSize: 11.5),
                    ),
                    if (signerTitle.trim().isNotEmpty) ...[
                      pw.SizedBox(height: 4),
                      pw.Text(
                        signerTitle.trim(),
                        style: pw.TextStyle(font: serif, fontSize: 11.5),
                      ),
                    ],
                    if (parafImage != null) ...[
                      pw.SizedBox(height: 4),
                      pw.Container(
                        height: 88,
                        alignment: pw.Alignment.centerLeft,
                        child: pw.Image(
                          parafImage,
                          height: 84,
                          width: 190,
                          fit: pw.BoxFit.contain,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                    ] else
                      pw.SizedBox(height: 52),
                    pw.Text(
                      signerName.trim().isEmpty
                          ? 'Penyelenggara'
                          : signerName.trim(),
                      style: pw.TextStyle(font: serifBold, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _detailLine(String label, String value, pw.Font font) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 7),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 58,
            child: pw.Text(
              label,
              style: pw.TextStyle(font: font, fontSize: 11.5),
            ),
          ),
          pw.Text(
            ':  ',
            style: pw.TextStyle(font: font, fontSize: 11.5),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                font: font,
                fontSize: 11.5,
                lineSpacing: 3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
