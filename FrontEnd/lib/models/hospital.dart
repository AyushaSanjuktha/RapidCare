/// Model representing an emergency hospital.
class Hospital {
  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final double distanceKm;
  final bool emergencyAvailable;

  Hospital({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    required this.emergencyAvailable,
  });

  factory Hospital.fromJson(Map<String, dynamic> json) {
    return Hospital(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Hospital',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0.0,
      emergencyAvailable: json['emergency_available'] as bool? ?? false,
    );
  }
}