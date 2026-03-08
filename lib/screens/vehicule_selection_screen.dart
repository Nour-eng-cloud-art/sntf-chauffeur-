import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/driver_provider.dart';
import '../models/transport.dart';
import '../core/theme.dart';

class VehiculeSelectionScreen extends StatefulWidget {
  const VehiculeSelectionScreen({super.key});

  @override
  State<VehiculeSelectionScreen> createState() => _VehiculeSelectionScreenState();
}

class _VehiculeSelectionScreenState extends State<VehiculeSelectionScreen> {
  @override
  void initState() {
    super.initState();
    // Load vehicules when screen opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DriverProvider>().loadVehicules();
    });
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Êtes-vous sûr de vouloir vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await context.read<AuthProvider>().signOut();
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
  }

  Future<void> _selectVehicule(Vehicule vehicule) async {
    final driverProvider = context.read<DriverProvider>();
    await driverProvider.selectVehicule(vehicule);
    
    if (mounted && driverProvider.hasSelectedVehicule) {
      Navigator.of(context).pushReplacementNamed('/route');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final driverProvider = context.watch<DriverProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sélection du Véhicule'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.logOut),
            onPressed: _handleLogout,
            tooltip: 'Déconnexion',
          ),
        ],
      ),
      body: Column(
        children: [
          // Driver info header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  child: const Icon(
                    LucideIcons.user,
                    size: 32,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  authProvider.driverName.isNotEmpty 
                      ? authProvider.driverName 
                      : 'Chauffeur',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (authProvider.driverEmail != null) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      authProvider.driverEmail!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          
          // Title
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const Icon(LucideIcons.bus, color: AppColors.primary),
                const SizedBox(width: 12),
                Text(
                  'Choisissez votre véhicule',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          // Vehicules list
          Expanded(
            child: _buildVehiculesList(driverProvider),
          ),
        ],
      ),
    );
  }

  Widget _buildVehiculesList(DriverProvider driverProvider) {
    if (driverProvider.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (driverProvider.errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.messageCircleWarning, size: 48, color: AppColors.error),
            const SizedBox(height: 16),
            Text(
              driverProvider.errorMessage!,
              style: TextStyle(color: AppColors.error),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => driverProvider.loadVehicules(),
              icon: const Icon(LucideIcons.refreshCw),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    if (driverProvider.vehicules.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.bus, size: 64, color: AppColors.grey400),
            const SizedBox(height: 16),
            Text(
              'Aucun véhicule disponible',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.grey600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Contactez votre administration',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.grey500,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => driverProvider.loadVehicules(),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: driverProvider.vehicules.length,
        itemBuilder: (context, index) {
          final vehicule = driverProvider.vehicules[index];
          return _buildVehiculeCard(vehicule);
        },
      ),
    );
  }

  Widget _buildVehiculeCard(Vehicule vehicule) {
    final ligne = vehicule.ligne;
    final color = ligne != null 
        ? Color(ligne.colorValue) 
        : AppColors.primary;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _selectVehicule(vehicule),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Ligne badge
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    ligne?.nomCourt ?? '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vehicule.immatriculation ?? 'Sans immatriculation',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (ligne != null)
                      Text(
                        ligne.directionTerminus,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.grey600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.successLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.check, size: 12, color: AppColors.success),
                              const SizedBox(width: 4),
                              Text(
                                'En service',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.success,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (ligne != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              ligne.type.name.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                color: color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              
              // Arrow
              Icon(
                LucideIcons.chevronRight,
                color: AppColors.grey400,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
