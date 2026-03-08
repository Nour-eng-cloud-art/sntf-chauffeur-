import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/driver_provider.dart';
import '../models/transport.dart';
import '../core/theme.dart';

class RouteMapScreen extends StatefulWidget {
  const RouteMapScreen({super.key});

  @override
  State<RouteMapScreen> createState() => _RouteMapScreenState();
}

class _RouteMapScreenState extends State<RouteMapScreen> {
  final MapController _mapController = MapController();
  int? _selectedStationIndex;

  @override
  Widget build(BuildContext context) {
    final driverProvider = context.watch<DriverProvider>();
    final ligne = driverProvider.selectedLigne;
    final stations = driverProvider.stationsOnRoute;

    final lineColor = ligne != null 
        ? Color(ligne.colorValue) 
        : AppColors.primary;

    // Get valid station coordinates
    final stationPoints = _getStationPoints(stations);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: lineColor,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.map, size: 20),
            const SizedBox(width: 8),
            Text('Carte - ${ligne?.nomCourt ?? "Trajet"}'),
          ],
        ),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (stationPoints.isNotEmpty)
            IconButton(
              icon: const Icon(LucideIcons.maximize2),
              onPressed: () => _fitBounds(stationPoints),
              tooltip: 'Voir tout le trajet',
            ),
        ],
      ),
      body: stationPoints.isEmpty
          ? _buildNoDataView(context)
          : Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _calculateCenter(stationPoints),
                    initialZoom: 13.0,
                    minZoom: 5.0,
                    maxZoom: 18.0,
                    onTap: (_, __) {
                      setState(() => _selectedStationIndex = null);
                    },
                  ),
                  children: [
                    // OpenStreetMap tiles
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.sntf.chauffeur',
                    ),
                    
                    // Route polyline
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: stationPoints,
                          color: lineColor,
                          strokeWidth: 5.0,
                        ),
                      ],
                    ),
                    
                    // Station markers
                    MarkerLayer(
                      markers: _buildStationMarkers(stations, lineColor),
                    ),
                  ],
                ),
                
                // Legend
                Positioned(
                  bottom: 16,
                  left: 16,
                  right: 16,
                  child: _buildLegend(context, stations, lineColor),
                ),
                
                // Selected station info
                if (_selectedStationIndex != null)
                  Positioned(
                    top: 16,
                    left: 16,
                    right: 16,
                    child: _buildStationInfo(
                      context, 
                      stations[_selectedStationIndex!], 
                      _selectedStationIndex!,
                      lineColor,
                    ),
                  ),
              ],
            ),
    );
  }

  List<LatLng> _getStationPoints(List<ArretLigne> stations) {
    return stations
        .where((arret) => 
            arret.station != null && 
            arret.station!.latitude != 0.0 && 
            arret.station!.longitude != 0.0)
        .map((arret) => LatLng(
            arret.station!.latitude, 
            arret.station!.longitude))
        .toList();
  }

  LatLng _calculateCenter(List<LatLng> points) {
    if (points.isEmpty) return const LatLng(36.7525, 3.0420); // Algiers default
    
    double lat = 0, lng = 0;
    for (final point in points) {
      lat += point.latitude;
      lng += point.longitude;
    }
    return LatLng(lat / points.length, lng / points.length);
  }

  void _fitBounds(List<LatLng> points) {
    if (points.isEmpty) return;
    
    final bounds = LatLngBounds.fromPoints(points);
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(50),
      ),
    );
  }

  List<Marker> _buildStationMarkers(List<ArretLigne> stations, Color lineColor) {
    final markers = <Marker>[];
    
    for (int i = 0; i < stations.length; i++) {
      final arret = stations[i];
      final station = arret.station;
      
      if (station == null || 
          station.latitude == 0.0 || 
          station.longitude == 0.0) {
        continue;
      }

      final isFirst = i == 0;
      final isLast = i == stations.length - 1;
      final isSelected = _selectedStationIndex == i;

      markers.add(
        Marker(
          point: LatLng(station.latitude, station.longitude),
          width: isFirst || isLast || isSelected ? 40 : 30,
          height: isFirst || isLast || isSelected ? 40 : 30,
          child: GestureDetector(
            onTap: () {
              setState(() => _selectedStationIndex = i);
            },
            child: Container(
              decoration: BoxDecoration(
                color: isFirst || isLast ? lineColor : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: lineColor,
                  width: isSelected ? 4 : 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: isFirst
                    ? const Icon(LucideIcons.play, size: 16, color: Colors.white)
                    : isLast
                        ? const Icon(LucideIcons.flagTriangleRight, size: 16, color: Colors.white)
                        : Text(
                            '${arret.ordrePassage ?? (i + 1)}',
                            style: TextStyle(
                              color: lineColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
              ),
            ),
          ),
        ),
      );
    }
    
    return markers;
  }

  Widget _buildNoDataView(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.mapPinOff, size: 64, color: AppColors.grey400),
          const SizedBox(height: 16),
          Text(
            'Aucune donnée GPS',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.grey600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Les stations n\'ont pas de coordonnées GPS définies',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.grey500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildLegend(BuildContext context, List<ArretLigne> stations, Color lineColor) {
    final validStations = stations.where((s) => 
        s.station != null && 
        s.station!.latitude != 0.0).length;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Departure
          _buildLegendItem(
            icon: LucideIcons.play,
            label: 'Départ',
            color: lineColor,
            filled: true,
          ),
          const SizedBox(width: 16),
          
          // Stop
          _buildLegendItem(
            icon: null,
            label: 'Arrêt',
            color: lineColor,
            filled: false,
          ),
          const SizedBox(width: 16),
          
          // Terminus
          _buildLegendItem(
            icon: LucideIcons.flagTriangleRight,
            label: 'Terminus',
            color: lineColor,
            filled: true,
          ),
          
          const Spacer(),
          
          // Station count
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: lineColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$validStations arrêts',
              style: TextStyle(
                color: lineColor,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem({
    IconData? icon,
    required String label,
    required Color color,
    required bool filled,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: filled ? color : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 2),
          ),
          child: icon != null
              ? Icon(icon, size: 10, color: filled ? Colors.white : color)
              : null,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: AppColors.grey700,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildStationInfo(
    BuildContext context, 
    ArretLigne arret, 
    int index,
    Color lineColor,
  ) {
    final station = arret.station;
    final isFirst = index == 0;
    final isLast = index == context.read<DriverProvider>().stationsOnRoute.length - 1;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: lineColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                '${arret.ordrePassage ?? (index + 1)}',
                style: TextStyle(
                  color: lineColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  station?.nom ?? 'Station inconnue',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (isFirst || isLast)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: lineColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isFirst ? 'Départ' : 'Terminus',
                          style: TextStyle(
                            color: lineColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (station?.accessibilite == true) ...[
                      if (isFirst || isLast) const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.infoLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(LucideIcons.accessibility, size: 12, color: AppColors.info),
                            const SizedBox(width: 4),
                            const Text(
                              'Accessible',
                              style: TextStyle(
                                color: AppColors.info,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(LucideIcons.x),
            onPressed: () => setState(() => _selectedStationIndex = null),
            iconSize: 20,
            color: AppColors.grey500,
          ),
        ],
      ),
    );
  }
}
