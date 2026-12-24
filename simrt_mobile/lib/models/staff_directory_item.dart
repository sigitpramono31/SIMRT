class StaffDirectoryItem {
  final String id;
  final String name;
  final String unit;
  final String nip;

  const StaffDirectoryItem({
    required this.id,
    required this.name,
    required this.unit,
    this.nip = '',
  });

  factory StaffDirectoryItem.fromJson(Map<String, dynamic> json) {
    final rawName =
        (json['name'] ?? json['fullName'] ?? json['nama'] ?? '').toString();
    final rawUnit =
        (json['unit'] ?? json['bagian'] ?? json['department'] ?? '').toString();
    final rawNip = (json['nip'] ?? json['id'] ?? '').toString();
    return StaffDirectoryItem(
      id: rawNip.isNotEmpty ? rawNip : rawName,
      name: rawName.trim(),
      unit: rawUnit.trim(),
      nip: rawNip.trim(),
    );
  }

  /// Data contoh sementara sambil menunggu endpoint service nama petugas dari tim.
  static const List<StaffDirectoryItem> placeholderList = [
    StaffDirectoryItem(id: 'STF-01', name: 'Ahmad Fauzi', unit: 'IT'),
    StaffDirectoryItem(id: 'STF-02', name: 'Siti Rahmawati', unit: 'Diklat'),
    StaffDirectoryItem(
      id: 'STF-03',
      name: 'Dewi Anggraini',
      unit: 'Keperawatan',
    ),
    StaffDirectoryItem(
      id: 'STF-04',
      name: 'Budi Santoso',
      unit: 'Administrasi',
    ),
    StaffDirectoryItem(id: 'STF-05', name: 'Rina Kusuma', unit: 'Farmasi'),
    StaffDirectoryItem(id: 'STF-06', name: 'Hendra Wijaya', unit: 'IGD'),
    StaffDirectoryItem(
      id: 'STF-07',
      name: 'Nurul Hidayah',
      unit: 'Rekam Medis',
    ),
    StaffDirectoryItem(
      id: 'STF-08',
      name: 'Agus Prasetyo',
      unit: 'Umum & Fasilitas',
    ),
  ];
}
