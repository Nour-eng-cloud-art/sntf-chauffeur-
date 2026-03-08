import 'package:flutter/foundation.dart';
import '../models/transport.dart';
import '../services/supabase_service.dart';

enum DriverStatus { initial, loading, loaded, error }

class DriverProvider extends ChangeNotifier {
  final SupabaseService _supabase = SupabaseService();

  DriverStatus _status = DriverStatus.initial;
  String? _errorMessage;

  // Available vehicules
  List<Vehicule> _vehicules = [];
  
  // Selected vehicule and its ligne
  Vehicule? _selectedVehicule;
  Ligne? _selectedLigne;
  List<ArretLigne> _stationsOnRoute = [];

  // Getters
  DriverStatus get status => _status;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _status == DriverStatus.loading;
  
  List<Vehicule> get vehicules => _vehicules;
  Vehicule? get selectedVehicule => _selectedVehicule;
  Ligne? get selectedLigne => _selectedLigne;
  List<ArretLigne> get stationsOnRoute => _stationsOnRoute;
  
  bool get hasSelectedVehicule => _selectedVehicule != null;

  /// Load all available vehicules for selection
  Future<void> loadVehicules() async {
    try {
      _status = DriverStatus.loading;
      _errorMessage = null;
      notifyListeners();

      final data = await _supabase.getVehiculesEnService();
      _vehicules = data.map((json) => Vehicule.fromJson(json)).toList();

      _status = DriverStatus.loaded;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading vehicules: $e');
      _errorMessage = 'Erreur lors du chargement des véhicules';
      _status = DriverStatus.error;
      notifyListeners();
    }
  }

  /// Select a vehicule and load its route
  Future<void> selectVehicule(Vehicule vehicule) async {
    try {
      _status = DriverStatus.loading;
      notifyListeners();

      _selectedVehicule = vehicule;
      _selectedLigne = vehicule.ligne;

      // Load stations for this ligne
      if (vehicule.ligneId != null) {
        await _loadStationsForLigne(vehicule.ligneId!);
      } else {
        _stationsOnRoute = [];
      }

      _status = DriverStatus.loaded;
      notifyListeners();
    } catch (e) {
      debugPrint('Error selecting vehicule: $e');
      _errorMessage = 'Erreur lors de la sélection du véhicule';
      _status = DriverStatus.error;
      notifyListeners();
    }
  }

  /// Load stations for the selected ligne
  Future<void> _loadStationsForLigne(String ligneId) async {
    final data = await _supabase.getStationsForLigne(ligneId);
    
    _stationsOnRoute = data.map((json) => ArretLigne.fromJson(json)).toList();
    
    // Debug: Print parsed station coordinates
    for (final arret in _stationsOnRoute) {
      final s = arret.station;
      if (s != null) {
        debugPrint('Parsed: ${s.nom} -> lat: ${s.latitude}, lng: ${s.longitude}');
      }
    }
    
    // Sort by ordre_passage
    _stationsOnRoute.sort((a, b) {
      final orderA = a.ordrePassage ?? 999;
      final orderB = b.ordrePassage ?? 999;
      return orderA.compareTo(orderB);
    });
  }

  /// Clear selection and go back to vehicle selection
  void clearSelection() {
    _selectedVehicule = null;
    _selectedLigne = null;
    _stationsOnRoute = [];
    notifyListeners();
  }

  /// Refresh current route data
  Future<void> refreshRoute() async {
    if (_selectedVehicule?.ligneId == null) return;
    
    try {
      _status = DriverStatus.loading;
      notifyListeners();

      await _loadStationsForLigne(_selectedVehicule!.ligneId!);

      _status = DriverStatus.loaded;
      notifyListeners();
    } catch (e) {
      debugPrint('Error refreshing route: $e');
      _errorMessage = 'Erreur lors de l\'actualisation';
      _status = DriverStatus.error;
      notifyListeners();
    }
  }
}
