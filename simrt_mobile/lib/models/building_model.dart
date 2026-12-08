class BuildingModel {
  final String code;
  final String name;
  final int floorCount;
  final bool active;

  const BuildingModel({
    required this.code,
    required this.name,
    required this.floorCount,
    required this.active,
  });

  factory BuildingModel.fromJson(Map<String, dynamic> json) {
    return BuildingModel(
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      floorCount: (json['floorCount'] as num?)?.toInt() ??
          (json['floors'] as num?)?.toInt() ??
          1,
      active: json['active'] == true || json['active'] == 1,
    );
  }
}
