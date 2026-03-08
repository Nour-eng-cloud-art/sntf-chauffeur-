import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/driver_provider.dart';
import '../models/transport.dart';
import '../core/theme.dart';

class RouteDisplayScreen extends StatelessWidget {
  const RouteDisplayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final driverProvider = context.watch<DriverProvider>();
    
    final vehicule = driverProvider.selectedVehicule;
    final ligne = driverProvider.selectedLigne;
    final stations = driverProvider.stationsOnRoute;

    final lineColor = ligne != null 
        ? Color(ligne.colorValue) 
        : AppColors.primary;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: lineColor,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                ligne?.nomCourt ?? '?',
                style: TextStyle(
                  color: lineColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                ligne?.directionTerminus ?? 'Mon trajet',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => _handleBackToSelection(context, driverProvider),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.map),
            onPressed: () => Navigator.pushNamed(context, '/map'),
            tooltip: 'Voir sur la carte',
          ),
          IconButton(
            icon: const Icon(LucideIcons.refreshCw),
            onPressed: () => driverProvider.refreshRoute(),
            tooltip: 'Actualiser',
          ),
        ],
      ),
      body: Column(
        children: [
          // Vehicle info header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: lineColor.withValues(alpha: 0.1),
              border: Border(
                bottom: BorderSide(color: lineColor.withValues(alpha: 0.3)),
              ),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.bus, color: lineColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vehicule?.immatriculation ?? 'Véhicule',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Chauffeur: ${authProvider.driverName}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.grey600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: ligne != null 
                        ? lineColor.withValues(alpha: 0.2)
                        : AppColors.grey200,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    ligne?.type.name.toUpperCase() ?? 'BUS',
                    style: TextStyle(
                      color: lineColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Stations header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(LucideIcons.mapPin, color: lineColor, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Arrêts du trajet',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: lineColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${stations.length} arrêts',
                    style: TextStyle(
                      color: lineColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Stations list
          Expanded(
            child: _buildStationsList(context, stations, lineColor),
          ),
        ],
      ),
    );
  }

  void _handleBackToSelection(BuildContext context, DriverProvider driverProvider) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Changer de véhicule'),
        content: const Text('Voulez-vous sélectionner un autre véhicule ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      driverProvider.clearSelection();
      Navigator.of(context).pushReplacementNamed('/vehicule-selection');
    }
  }

  Widget _buildStationsList(BuildContext context, List<ArretLigne> stations, Color lineColor) {
    if (stations.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.mapPinOff, size: 64, color: AppColors.grey400),
            const SizedBox(height: 16),
            Text(
              'Aucun arrêt configuré',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.grey600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Cette ligne n\'a pas encore d\'arrêts définis',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.grey500,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: stations.length,
      itemBuilder: (context, index) {
        final arret = stations[index];
        final station = arret.station;
        final isFirst = index == 0;
        final isLast = index == stations.length - 1;

        return _buildStationTile(
          context,
          station: station,
          order: arret.ordrePassage ?? (index + 1),
          isFirst: isFirst,
          isLast: isLast,
          lineColor: lineColor,
        );
      },
    );
  }

  Widget _buildStationTile(
    BuildContext context, {
    required Station? station,
    required int order,
    required bool isFirst,
    required bool isLast,
    required Color lineColor,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Timeline
          SizedBox(
            width: 40,
            child: Column(
              children: [
                // Top line
                if (!isFirst)
                  Expanded(
                    child: Container(
                      width: 4,
                      color: lineColor,
                    ),
                  )
                else
                  const Expanded(child: SizedBox()),
                
                // Station dot
                Container(
                  width: isFirst || isLast ? 24 : 16,
                  height: isFirst || isLast ? 24 : 16,
                  decoration: BoxDecoration(
                    color: isFirst || isLast ? lineColor : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: lineColor,
                      width: 3,
                    ),
                  ),
                  child: isFirst || isLast
                      ? Icon(
                          isFirst ? LucideIcons.play : LucideIcons.flagTriangleRight,
                          size: 12,
                          color: Colors.white,
                        )
                      : null,
                ),
                
                // Bottom line
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 4,
                      color: lineColor,
                    ),
                  )
                else
                  const Expanded(child: SizedBox()),
              ],
            ),
          ),
          
          const SizedBox(width: 12),
          
          // Station info
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isFirst || isLast 
                    ? lineColor.withValues(alpha: 0.1)
                    : AppColors.grey50,
                borderRadius: BorderRadius.circular(12),
                border: isFirst || isLast
                    ? Border.all(color: lineColor.withValues(alpha: 0.3))
                    : null,
              ),
              child: Row(
                children: [
                  // Order number
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: lineColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        '$order',
                        style: TextStyle(
                          color: lineColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  
                  // Station name
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          station?.nom ?? 'Station inconnue',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: isFirst || isLast 
                                ? FontWeight.bold 
                                : FontWeight.w500,
                          ),
                        ),
                        if (isFirst || isLast) ...[
                          const SizedBox(height: 4),
                          Text(
                            isFirst ? 'Départ' : 'Terminus',
                            style: TextStyle(
                              color: lineColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  
                  // Accessibility icon
                  if (station?.accessibilite == true)
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.infoLight,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.accessibility,
                        size: 16,
                        color: AppColors.info,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
