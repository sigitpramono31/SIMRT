class RoomModel {
  final String id;
  final String name;
  final String building;
  final String floor;
  final int capacity;
  final String statusCode;
  final String statusLabel;
  final String statusDetail;
  final String nextSessionStart;
  final String nextSessionEnd;
  final bool maintenanceMode;
  final String maintenanceReason;
  final List<String> managers;

  const RoomModel({
    required this.id,
    required this.name,
    required this.building,
    required this.floor,
    required this.capacity,
    required this.statusCode,
    required this.statusLabel,
    required this.statusDetail,
    this.nextSessionStart = '',
    this.nextSessionEnd = '',
    required this.maintenanceMode,
    required this.maintenanceReason,
    required this.managers,
  });

  String get location {
    final b = building.trim();
    final f = floor.trim();
    if (b.isEmpty) return f;
    if (f.isEmpty) return b;
    return '$b · $f';
  }

  String get nextSessionLabel {
    final s = nextSessionStart.trim();
    final e = nextSessionEnd.trim();
    if (s.isEmpty || e.isEmpty) return '';
    return '$s–$e';
  }

  factory RoomModel.fromJson(Map<String, dynamic> json) {
    final rawManagers = json['managers'];
    final List<String> parsedManagers = rawManagers is List
        ? rawManagers.map((e) => e.toString()).toList()
        : const [];

    return RoomModel(
      id: (json['id'] ?? '').toString(),
      name: _capitalizeFirst((json['name'] ?? '').toString()),
      building: (json['building'] ?? '').toString(),
      floor: (json['floor'] ?? '').toString(),
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      statusCode: (json['statusCode'] ?? 'TERSEDIA').toString(),
      statusLabel: (json['statusLabel'] ?? 'Tersedia').toString(),
      statusDetail: (json['statusDetail'] ?? '').toString(),
      nextSessionStart:
          (json['nextSessionStart'] ?? json['next_session_start'] ?? '')
              .toString(),
      nextSessionEnd:
          (json['nextSessionEnd'] ?? json['next_session_end'] ?? '').toString(),
      maintenanceMode:
          json['maintenanceMode'] == true || json['maintenance_mode'] == 1,
      maintenanceReason:
          (json['maintenanceReason'] ?? json['maintenance_reason'] ?? '')
              .toString(),
      managers: parsedManagers,
    );
  }

  static String _capitalizeFirst(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
  }
}
