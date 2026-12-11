class RoomModel {
  final String id;
  final String name;
  final String location;
  final String floor;
  final int capacity;
  final String statusCode;
  final String statusLabel;
  final String statusDetail;
  final bool maintenanceMode;
  final String maintenanceReason;
  final List<String> managers;

  const RoomModel({
    required this.id,
    required this.name,
    required this.location,
    required this.floor,
    required this.capacity,
    required this.statusCode,
    required this.statusLabel,
    required this.statusDetail,
    required this.maintenanceMode,
    required this.maintenanceReason,
    required this.managers,
  });

  factory RoomModel.fromJson(Map<String, dynamic> json) {
    final rawManagers = json['managers'];
    final List<String> parsedManagers = rawManagers is List
        ? rawManagers.map((e) => e.toString()).toList()
        : const [];

    return RoomModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      location: (json['location'] ?? json['building'] ?? '').toString(),
      floor: (json['floor'] ?? '').toString(),
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      statusCode: (json['statusCode'] ?? 'TERSEDIA').toString(),
      statusLabel: (json['statusLabel'] ?? 'Tersedia').toString(),
      statusDetail: (json['statusDetail'] ?? '').toString(),
      maintenanceMode:
          json['maintenanceMode'] == true || json['maintenance_mode'] == 1,
      maintenanceReason:
          (json['maintenanceReason'] ?? json['maintenance_reason'] ?? '')
              .toString(),
      managers: parsedManagers,
    );
  }
}
