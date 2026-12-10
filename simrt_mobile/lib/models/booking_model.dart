class BookingModel {
  final String id;
  final String roomId;
  final String roomName;
  final String borrowerNip;
  final String borrowerName;
  final String title;
  final String date; // YYYY-MM-DD
  final String startTime; // HH:mm
  final String endTime; // HH:mm
  final String urgency; // RUTIN | DARURAT
  final String status; // DISETUJUI (Terjadwal) | BERLANGSUNG | SELESAI | DITOLAK | DIBATALKAN
  final String note;

  const BookingModel({
    required this.id,
    required this.roomId,
    required this.roomName,
    this.borrowerNip = '',
    required this.borrowerName,
    required this.title,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.urgency,
    required this.status,
    required this.note,
  });

  String get statusLabel {
    switch (status) {
      case 'BERLANGSUNG':
        return 'Berlangsung';
      case 'DISETUJUI':
        return 'Terjadwal';
      case 'MENUNGGU':
        return 'Menunggu (data lama)';
      case 'DITOLAK':
        return 'Ditolak';
      case 'DIBATALKAN':
        return 'Dibatalkan';
      case 'SELESAI':
        return 'Selesai';
      default:
        return status;
    }
  }

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    return BookingModel(
      id: (json['id'] ?? '').toString(),
      roomId: (json['roomId'] ?? json['room_id'] ?? '').toString(),
      roomName: (json['roomName'] ?? json['room_name'] ?? '').toString(),
      borrowerNip:
          (json['borrowerNip'] ?? json['borrower_nip'] ?? '').toString(),
      borrowerName:
          (json['borrowerName'] ?? json['borrower_name'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      date: (json['date'] ?? json['booking_date'] ?? '').toString(),
      startTime: (json['startTime'] ?? json['start_time'] ?? '').toString(),
      endTime: (json['endTime'] ?? json['end_time'] ?? '').toString(),
      urgency: (json['urgency'] ?? 'RUTIN').toString(),
      status: (json['status'] ?? 'DISETUJUI').toString(),
      note: (json['note'] ?? '').toString(),
    );
  }
}
