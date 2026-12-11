class UserModel {
  final String nip;
  final String fullName;
  final String unit;
  final String role; // PEMINJAM, ADMIN, PENGELOLA
  final bool active;
  final String accessToken;

  const UserModel({
    required this.nip,
    required this.fullName,
    required this.unit,
    required this.role,
    required this.active,
    this.accessToken = '',
  });

  bool get isAdmin => role.toUpperCase() == 'ADMIN';

  String get roleLabel {
    if (isAdmin) return 'Admin Umum / IT';
    if (role.toUpperCase() == 'PENGELOLA') return 'Pengelola Ruangan';
    return 'Staf Peminjam';
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      nip: (json['nip'] ?? '').toString(),
      fullName: (json['fullName'] ?? json['full_name'] ?? '').toString(),
      unit: (json['unit'] ?? '').toString(),
      role: (json['role'] ?? 'PEMINJAM').toString(),
      active: json['active'] == true || json['active'] == 1,
      accessToken: (json['token'] ?? json['accessToken'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'nip': nip,
        'fullName': fullName,
        'unit': unit,
        'role': role,
        'active': active,
        'token': accessToken,
      };
}
