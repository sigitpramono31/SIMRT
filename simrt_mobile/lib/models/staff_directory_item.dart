class StaffDirectoryItem {
  final String id;
  final String pin;
  final String name;
  final String unit;
  final String tabel;
  final bool hasParaf;

  const StaffDirectoryItem({
    required this.id,
    required this.name,
    required this.unit,
    this.pin = '',
    this.tabel = 'petugas',
    this.hasParaf = false,
  });

  String get effectivePin => pin.isNotEmpty ? pin : id;

  String get displayUnit {
    if (unit.isNotEmpty) return unit;
    if (tabel.toLowerCase() == 'dokter') return 'Dokter';
    return '';
  }

  factory StaffDirectoryItem.fromJson(Map<String, dynamic> json) {
    final rawName =
        (json['name'] ?? json['fullName'] ?? json['nama'] ?? '').toString();
    final rawUnit =
        (json['unit'] ?? json['nama_unit'] ?? json['bagian'] ?? '').toString();
    final rawPin =
        (json['pin'] ?? json['nip'] ?? json['id'] ?? '').toString().trim();
    final rawTabel = (json['tabel'] ?? 'petugas').toString().trim();
    final rawHasParaf = json['hasParaf'] == true ||
        (json['paraf'] is String && (json['paraf'] as String).trim().isNotEmpty);

    return StaffDirectoryItem(
      id: rawPin.isNotEmpty ? rawPin : rawName.trim(),
      pin: rawPin,
      name: rawName.trim(),
      unit: rawUnit.trim(),
      tabel: rawTabel,
      hasParaf: rawHasParaf,
    );
  }

  /// Data contoh sementara jika server /api/paraf & /api/users/directory belum aktif.
  static const List<StaffDirectoryItem> placeholderList = [
    StaffDirectoryItem(id: 'STF-01', pin: 'STF-01', name: 'Ahmad Fauzi', unit: 'IT'),
    StaffDirectoryItem(id: 'STF-02', pin: 'STF-02', name: 'Siti Rahmawati', unit: 'Diklat'),
    StaffDirectoryItem(
      id: 'STF-03',
      pin: 'STF-03',
      name: 'Dewi Anggraini',
      unit: 'Keperawatan',
    ),
    StaffDirectoryItem(
      id: 'STF-04',
      pin: 'STF-04',
      name: 'Budi Santoso',
      unit: 'Administrasi',
    ),
    StaffDirectoryItem(id: 'STF-05', pin: 'STF-05', name: 'Rina Kusuma', unit: 'Farmasi'),
    StaffDirectoryItem(id: 'STF-06', pin: 'STF-06', name: 'Hendra Wijaya', unit: 'IGD'),
    StaffDirectoryItem(
      id: 'STF-07',
      pin: 'STF-07',
      name: 'Nurul Hidayah',
      unit: 'Rekam Medis',
    ),
    StaffDirectoryItem(
      id: 'STF-08',
      pin: 'STF-08',
      name: 'Agus Prasetyo',
      unit: 'Umum & Fasilitas',
    ),
  ];
}
