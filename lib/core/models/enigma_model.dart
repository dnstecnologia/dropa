import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';
import 'package:flutter/foundation.dart';

class EnigmaModel {
  final String id;
  final String type;
  final String instruction;
  final String title;
  final String code;
  final String? imageUrl;
  final String? audioUrl;
  final ParseGeoPoint? location;
  final String? hintType;
  final String? hintData;
  final double hintPrice;
  final double prize;
  final int order;
  final List<String> characteristics;
  final String? status;
  final DateTime? closedAt;
  final double compassPrice;
  final int compassDuration;
  final String icon;
  final String difficulty;
  final String? phaseId;

  final bool hasAr;
  final bool hasCompass;
  final bool hasMap;
  final bool hasRadar;
  final double arPrice;
  final double mapPrice;
  final double radarPrice;
  final String arCoords;
  final String compassCoords;
  final String mapCoords;
  final String radarCoords;
  final bool enableToolTimer;
  final bool enableFakeTargets;
  final int? approxDistanceMeters;
  final String? approxDistanceLabel;

  EnigmaModel({
    required this.id,
    required this.type,
    required this.instruction,
    this.title = '',
    required this.code,
    this.imageUrl,
    this.audioUrl,
    this.location,
    this.hintType,
    this.hintData,
    this.hintPrice = 0.0,
    this.prize = 0.0,
    this.order = 1,
    this.characteristics = const [],
    this.status,
    this.closedAt,
    this.compassPrice = 15.0,
    this.compassDuration = 0,
    this.icon = 'skull',
    this.difficulty = 'MÉDIA',
    this.phaseId,
    this.hasAr = false,
    this.hasCompass = false,
    this.hasMap = false,
    this.hasRadar = false,
    this.arPrice = 15.0,
    this.mapPrice = 4.99,
    this.radarPrice = 2.99,
    this.arCoords = '',
    this.compassCoords = '',
    this.mapCoords = '',
    this.radarCoords = '',
    this.enableToolTimer = true,
    this.enableFakeTargets = true,
    this.approxDistanceMeters,
    this.approxDistanceLabel,
  });

  EnigmaModel copyWith({
    String? id,
    String? type,
    String? instruction,
    String? title,
    String? code,
    String? imageUrl,
    String? audioUrl,
    ParseGeoPoint? location,
    ValueGetter<String?>? hintType,
    String? hintData,
    double? prize,
    int? order,
    List<String>? characteristics,
    String? status,
    DateTime? closedAt,
    double? compassPrice,
    int? compassDuration,
    String? icon,
    String? difficulty,
    String? phaseId,
    bool? hasAr,
    bool? hasCompass,
    bool? hasMap,
    bool? hasRadar,
    double? arPrice,
    double? mapPrice,
    double? radarPrice,
    String? arCoords,
    String? compassCoords,
    String? mapCoords,
    String? radarCoords,
    bool? enableToolTimer,
    bool? enableFakeTargets,
    int? approxDistanceMeters,
    String? approxDistanceLabel,
  }) {
    return EnigmaModel(
      id: id ?? this.id,
      type: type ?? this.type,
      instruction: instruction ?? this.instruction,
      title: title ?? this.title,
      code: code ?? this.code,
      imageUrl: imageUrl ?? this.imageUrl,
      audioUrl: audioUrl ?? this.audioUrl,
      location: location ?? this.location,
      hintType: hintType != null ? hintType() : this.hintType,
      hintData: hintData ?? this.hintData,
      prize: prize ?? this.prize,
      order: order ?? this.order,
      characteristics: characteristics ?? this.characteristics,
      status: status ?? this.status,
      closedAt: closedAt ?? this.closedAt,
      compassPrice: compassPrice ?? this.compassPrice,
      compassDuration: compassDuration ?? this.compassDuration,
      icon: icon ?? this.icon,
      difficulty: difficulty ?? this.difficulty,
      phaseId: phaseId ?? this.phaseId,
      hasAr: hasAr ?? this.hasAr,
      hasCompass: hasCompass ?? this.hasCompass,
      hasMap: hasMap ?? this.hasMap,
      hasRadar: hasRadar ?? this.hasRadar,
      arPrice: arPrice ?? this.arPrice,
      mapPrice: mapPrice ?? this.mapPrice,
      radarPrice: radarPrice ?? this.radarPrice,
      arCoords: arCoords ?? this.arCoords,
      compassCoords: compassCoords ?? this.compassCoords,
      mapCoords: mapCoords ?? this.mapCoords,
      radarCoords: radarCoords ?? this.radarCoords,
      enableToolTimer: enableToolTimer ?? this.enableToolTimer,
      enableFakeTargets: enableFakeTargets ?? this.enableFakeTargets,
      approxDistanceMeters: approxDistanceMeters ?? this.approxDistanceMeters,
      approxDistanceLabel: approxDistanceLabel ?? this.approxDistanceLabel,
    );
  }

  factory EnigmaModel.fromMap(Map<String, dynamic> map) {
    ParseGeoPoint? parsedLocation;
    final dynamic rawFallbackCoords = map['arCoords'] ?? map['compassCoords'];
    if (map['location'] is ParseGeoPoint) {
      parsedLocation = map['location'];
    } else if (map['location'] is Map) {
      final locationMap = Map<String, dynamic>.from(map['location']);
      final lat = (locationMap['_latitude'] as num?)?.toDouble() ?? 0.0;
      final lon = (locationMap['_longitude'] as num?)?.toDouble() ?? 0.0;
      parsedLocation = ParseGeoPoint(latitude: lat, longitude: lon);
    } else if (rawFallbackCoords != null &&
        rawFallbackCoords.toString().isNotEmpty) {
      try {
        final parts = rawFallbackCoords.toString().split(',');
        if (parts.length == 2) {
          final lat = double.tryParse(parts[0].trim());
          final lon = double.tryParse(parts[1].trim());
          if (lat != null && lon != null) {
            parsedLocation = ParseGeoPoint(latitude: lat, longitude: lon);
          }
        }
      } catch (e) {
        // Ignora erro de parsing e deixa nulo
      }
    }

    String? parsedPhaseId = map['phaseId']?.toString();
    if (parsedPhaseId == null && map['phase'] is Map) {
      parsedPhaseId = map['phase']['objectId']?.toString();
    }

    return EnigmaModel(
      id: map['id']?.toString() ?? map['objectId']?.toString() ?? '',
      type: map['type']?.toString() ?? 'text',
      instruction: map['instruction']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      code: map['code']?.toString() ?? '',
      imageUrl: map['imageUrl']?.toString(),
      audioUrl: map['audioUrl']?.toString(),
      location: parsedLocation,
      hintType: map['hintType']?.toString(),
      hintData: map['hintData']?.toString(),
      prize: map['prize'] != null ? double.tryParse(map['prize'].toString()) ?? 0.0 : 0.0,
      order: map['order'] != null ? int.tryParse(map['order'].toString()) ?? 1 : 1,
      characteristics:
          (map['characteristics'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      status: map['status']?.toString(),
      closedAt: map['closedAt'] != null
          ? (map['closedAt'] is DateTime
                ? map['closedAt']
                : map['closedAt'] is Map
                ? DateTime.tryParse(map['closedAt']['iso']?.toString() ?? '')
                : DateTime.tryParse(map['closedAt'].toString()))
          : null,
      compassPrice: map['compassPrice'] != null ? double.tryParse(map['compassPrice'].toString()) ?? 15.0 : 15.0,
      compassDuration: map['compassDuration'] != null ? int.tryParse(map['compassDuration'].toString()) ?? 0 : 0,
      icon: map['icon']?.toString() ?? 'skull',
      difficulty: map['difficulty']?.toString() ?? 'MÉDIA',
      phaseId: parsedPhaseId,

      hasAr: map['hasAr'] == true || map['hasCompass'] == true,
      hasCompass: map['hasCompass'] == true,
      hasMap: map['hasMap'] == true,
      hasRadar: map['hasRadar'] == true,
      arPrice: (map['arPrice'] ?? map['compassPrice']) != null
          ? double.tryParse((map['arPrice'] ?? map['compassPrice']).toString()) ?? 15.0
          : 15.0,
      mapPrice: map['mapPrice'] != null ? double.tryParse(map['mapPrice'].toString()) ?? 4.99 : 4.99,
      radarPrice: map['radarPrice'] != null ? double.tryParse(map['radarPrice'].toString()) ?? 2.99 : 2.99,
      arCoords: map['arCoords']?.toString() ?? map['compassCoords']?.toString() ?? '',
      compassCoords: map['compassCoords']?.toString() ?? '',
      mapCoords: map['mapCoords']?.toString() ?? '',
      radarCoords: map['radarCoords']?.toString() ?? '',
      enableToolTimer: map['enableToolTimer'] != null ? map['enableToolTimer'] == true : true,
      enableFakeTargets: map['enableFakeTargets'] != null ? map['enableFakeTargets'] == true : true,
      approxDistanceMeters: (map['approxDistanceMeters'] as num?)?.toInt(),
      approxDistanceLabel: map['approxDistanceLabel']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type,
      'instruction': instruction,
      'title': title,
      'code': code,
      'imageUrl': imageUrl,
      'audioUrl': audioUrl,
      'location': location,
      'hintType': hintType,
      'hintData': hintData,
      'hintPrice': hintPrice,
      'prize': prize,
      'order': order,
      'characteristics': characteristics,
      'status': status,
      'closedAt': closedAt?.toIso8601String(),
      'compassPrice': compassPrice,
      'compassDuration': compassDuration,
      'icon': icon,
      'difficulty': difficulty,
      'phaseId': phaseId,

      'hasAr': hasAr,
      'hasCompass': hasCompass,
      'hasMap': hasMap,
      'hasRadar': hasRadar,
      'arPrice': arPrice,
      'mapPrice': mapPrice,
      'radarPrice': radarPrice,
      'arCoords': arCoords,
      'compassCoords': compassCoords,
      'mapCoords': mapCoords,
      'radarCoords': radarCoords,
      'enableToolTimer': enableToolTimer,
      'enableFakeTargets': enableFakeTargets,
      'approxDistanceMeters': approxDistanceMeters,
      'approxDistanceLabel': approxDistanceLabel,
    };
  }
}
