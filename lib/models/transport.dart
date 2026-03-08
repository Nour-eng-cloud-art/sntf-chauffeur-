import 'dart:typed_data';

enum TransportType { bus, metro, rer, tramway, train }

class Station {
  final String id;
  final String nom;
  final double latitude;
  final double longitude;
  final bool accessibilite;

  Station({
    required this.id,
    required this.nom,
    required this.latitude,
    required this.longitude,
    this.accessibilite = false,
  });

  /// Parse WKB (Well-Known Binary) hex string from PostGIS
  /// Format: EWKB with SRID - e.g., "0101000020E6100000..."
  static (double lat, double lng) _parseWkbHex(String wkbHex) {
    try {
      // Convert hex string to bytes
      final bytes = <int>[];
      for (int i = 0; i < wkbHex.length; i += 2) {
        bytes.add(int.parse(wkbHex.substring(i, i + 2), radix: 16));
      }
      
      // Byte order: 01 = little endian, 00 = big endian
      final isLittleEndian = bytes[0] == 1;
      
      // For EWKB with SRID (type = 0x20000001 for Point with SRID):
      // Bytes 0: byte order
      // Bytes 1-4: geometry type (with SRID flag)
      // Bytes 5-8: SRID
      // Bytes 9-16: X (longitude) as double
      // Bytes 17-24: Y (latitude) as double
      
      int coordOffset = 9; // After byte order(1) + type(4) + SRID(4)
      
      // Check if SRID flag is set (0x20000000)
      final typeBytes = bytes.sublist(1, 5);
      int geometryType;
      if (isLittleEndian) {
        geometryType = typeBytes[0] | (typeBytes[1] << 8) | (typeBytes[2] << 16) | (typeBytes[3] << 24);
      } else {
        geometryType = (typeBytes[0] << 24) | (typeBytes[1] << 16) | (typeBytes[2] << 8) | typeBytes[3];
      }
      
      // If no SRID flag, coordinates start at offset 5
      if ((geometryType & 0x20000000) == 0) {
        coordOffset = 5;
      }
      
      // Extract X (longitude) and Y (latitude) as IEEE 754 double
      final xBytes = Uint8List.fromList(bytes.sublist(coordOffset, coordOffset + 8));
      final yBytes = Uint8List.fromList(bytes.sublist(coordOffset + 8, coordOffset + 16));
      
      double x, y;
      if (isLittleEndian) {
        x = ByteData.sublistView(xBytes).getFloat64(0, Endian.little);
        y = ByteData.sublistView(yBytes).getFloat64(0, Endian.little);
      } else {
        x = ByteData.sublistView(xBytes).getFloat64(0, Endian.big);
        y = ByteData.sublistView(yBytes).getFloat64(0, Endian.big);
      }
      
      // PostGIS stores POINT(longitude latitude), so x=lng, y=lat
      return (y, x);
    } catch (e) {
      return (0.0, 0.0);
    }
  }

  /// Parse PostGIS geography point from Supabase
  /// Handles multiple formats: WKB hex, GeoJSON, WKT, and nested structures
  static (double lat, double lng) _parseLocation(dynamic location) {
    if (location == null) {
      return (0.0, 0.0);
    }
    
    if (location is String) {
      // WKB hex format: starts with "01" (little endian) or "00" (big endian)
      if (location.length >= 42 && RegExp(r'^[0-9A-Fa-f]+$').hasMatch(location)) {
        return _parseWkbHex(location);
      }
      
      // WKT format: "POINT(longitude latitude)" or "SRID=4326;POINT(lng lat)"
      String cleaned = location.replaceAll(RegExp(r'SRID=\d+;'), '');
      final regex = RegExp(r'POINT\s*\(\s*([^\s]+)\s+([^\)]+)\s*\)');
      final match = regex.firstMatch(cleaned);
      if (match != null) {
        final lng = double.tryParse(match.group(1) ?? '0') ?? 0.0;
        final lat = double.tryParse(match.group(2) ?? '0') ?? 0.0;
        return (lat, lng);
      }
    }
    
    // GeoJSON format: {"type": "Point", "coordinates": [longitude, latitude]}
    if (location is Map) {
      if (location.containsKey('coordinates')) {
        final coordinates = location['coordinates'];
        if (coordinates is List && coordinates.length >= 2) {
          final lng = (coordinates[0] as num).toDouble();
          final lat = (coordinates[1] as num).toDouble();
          return (lat, lng);
        }
      }
      
      if (location.containsKey('geometry')) {
        return _parseLocation(location['geometry']);
      }
    }
    
    return (0.0, 0.0);
  }

  factory Station.fromJson(Map<String, dynamic> json) {
    double lat = 0.0;
    double lng = 0.0;
    
    if (json.containsKey('location') && json['location'] != null) {
      final (parsedLat, parsedLng) = _parseLocation(json['location']);
      lat = parsedLat;
      lng = parsedLng;
    } else if (json.containsKey('latitude') && json.containsKey('longitude')) {
      lat = (json['latitude'] as num?)?.toDouble() ?? 0.0;
      lng = (json['longitude'] as num?)?.toDouble() ?? 0.0;
    }
    
    return Station(
      id: json['id'],
      nom: json['nom'] ?? '',
      latitude: lat,
      longitude: lng,
      accessibilite: json['accessibilite'] ?? false,
    );
  }
}

class Ligne {
  final String id;
  final String nomCourt;
  final String directionTerminus;
  final String? couleurHex;
  final TransportType type;
  final DateTime? createdAt;

  Ligne({
    required this.id,
    required this.nomCourt,
    required this.directionTerminus,
    this.couleurHex,
    required this.type,
    this.createdAt,
  });

  /// Get the color object from hex string
  int get colorValue {
    if (couleurHex == null) return 0xFF1E3A8A; // Default primary blue
    String hex = couleurHex!.replaceAll('#', '');
    if (hex.length == 6) hex = 'FF$hex';
    return int.tryParse(hex, radix: 16) ?? 0xFF1E3A8A;
  }

  factory Ligne.fromJson(Map<String, dynamic> json) {
    return Ligne(
      id: json['id'],
      nomCourt: json['nom_court'] ?? '',
      directionTerminus: json['direction_terminus'] ?? '',
      couleurHex: json['couleur_hex'],
      type: _parseTransportType(json['type']),
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at']) 
          : null,
    );
  }
  
  static TransportType _parseTransportType(dynamic type) {
    if (type == null) return TransportType.bus;
    final typeStr = type.toString().toLowerCase();
    return TransportType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => TransportType.bus,
    );
  }
}

/// Junction table for ligne-station relationship
class ArretLigne {
  final String ligneId;
  final String stationId;
  final int? ordrePassage;
  final Station? station;
  final Ligne? ligne;

  ArretLigne({
    required this.ligneId,
    required this.stationId,
    this.ordrePassage,
    this.station,
    this.ligne,
  });

  factory ArretLigne.fromJson(Map<String, dynamic> json) {
    return ArretLigne(
      ligneId: json['ligne_id'],
      stationId: json['station_id'],
      ordrePassage: json['ordre_passage'],
      station: json['stations'] != null 
          ? Station.fromJson(json['stations']) 
          : null,
      ligne: json['lignes'] != null 
          ? Ligne.fromJson(json['lignes']) 
          : null,
    );
  }
}

class Vehicule {
  final String id;
  final String? ligneId;
  final String? immatriculation;
  final DateTime? dateMiseService;
  final bool estEnService;
  final Ligne? ligne;

  Vehicule({
    required this.id,
    this.ligneId,
    this.immatriculation,
    this.dateMiseService,
    this.estEnService = true,
    this.ligne,
  });

  factory Vehicule.fromJson(Map<String, dynamic> json) {
    return Vehicule(
      id: json['id'],
      ligneId: json['ligne_id'],
      immatriculation: json['immatriculation'],
      dateMiseService: json['date_mise_service'] != null 
          ? DateTime.parse(json['date_mise_service']) 
          : null,
      estEnService: json['est_en_service'] ?? true,
      ligne: json['lignes'] != null 
          ? Ligne.fromJson(json['lignes']) 
          : null,
    );
  }
}
