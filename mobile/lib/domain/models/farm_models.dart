class UserSession {
  const UserSession({
    required this.id,
    this.email = '',
    required this.phone,
    required this.name,
    required this.role,
    required this.isProfileComplete,
  });

  final String id;
  final String email;
  final String phone;
  final String name;
  final String role;
  final bool isProfileComplete;

  factory UserSession.fromJson(Map<String, dynamic> json) {
    return UserSession(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      role: (json['role'] ?? 'farmer').toString(),
      isProfileComplete: (json['is_profile_complete'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'phone': phone,
        'name': name,
        'role': role,
        'is_profile_complete': isProfileComplete,
      };
}

class FarmPlot {
  const FarmPlot({
    required this.id,
    required this.name,
    required this.areaValue,
    required this.areaUnit,
    required this.waterSource,
    required this.irrigationMethod,
    this.lat,
    this.lng,
    this.village,
    this.taluka,
    this.district,
    this.state,
    this.currentCropName,
    this.sowingDate,
    this.growthStage,
    this.pumpHp = 5.0,
    this.powerHoursStart = '22:00',
    this.powerHoursEnd = '06:00',
  });

  final String id;
  final String name;
  final double areaValue;
  final String areaUnit;
  final String waterSource;
  final String irrigationMethod;
  final double? lat;
  final double? lng;
  final String? village;
  final String? taluka;
  final String? district;
  final String? state;
  final String? currentCropName;
  final String? sowingDate;
  final String? growthStage;
  final double pumpHp;
  final String powerHoursStart;
  final String powerHoursEnd;

  factory FarmPlot.fromJson(Map<String, dynamic> json) {
    return FarmPlot(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'My Farm').toString(),
      areaValue: (json['area_value'] as num?)?.toDouble() ?? 1.0,
      areaUnit: (json['area_unit'] ?? 'acre').toString(),
      waterSource: (json['water_source'] ?? 'Borewell').toString(),
      irrigationMethod: (json['irrigation_method'] ?? 'Drip').toString(),
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      village: json['village']?.toString(),
      taluka: json['taluka']?.toString(),
      district: json['district']?.toString(),
      state: json['state']?.toString(),
      currentCropName: json['current_crop_name']?.toString(),
      sowingDate: json['sowing_date']?.toString(),
      growthStage: json['growth_stage']?.toString(),
      pumpHp: (json['pump_hp'] as num?)?.toDouble() ?? 5.0,
      powerHoursStart: (json['power_hours_start'] ?? '22:00').toString(),
      powerHoursEnd: (json['power_hours_end'] ?? '06:00').toString(),
    );
  }
}

class UrgentItem {
  const UrgentItem({
    required this.id,
    required this.source,
    required this.severity,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.route,
  });

  final String id;
  final String source;
  final String severity;
  final String title;
  final String subtitle;
  final String actionLabel;
  final String route;

  factory UrgentItem.fromJson(Map<String, dynamic> json) {
    return UrgentItem(
      id: (json['id'] ?? '').toString(),
      source: (json['source'] ?? 'task').toString(),
      severity: (json['severity'] ?? 'medium').toString(),
      title: (json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      actionLabel: (json['action_label'] ?? 'Open').toString(),
      route: (json['route'] ?? '/today').toString(),
    );
  }
}
