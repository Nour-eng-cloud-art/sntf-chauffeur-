import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Singleton Supabase service for driver app
class SupabaseService {
  SupabaseService._();
  static final SupabaseService _instance = SupabaseService._();
  factory SupabaseService() => _instance;

  SupabaseClient get client => Supabase.instance.client;
  User? get currentUser => client.auth.currentUser;
  Session? get currentSession => client.auth.currentSession;
  bool get isAuthenticated => currentUser != null;
  Stream<AuthState> get authStateChanges => client.auth.onAuthStateChange;

  // ==================== AUTH ====================

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  Future<void> signOut() async {
    await client.auth.signOut();
  }

  // ==================== PROFILES ====================

  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    final response = await client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    return response;
  }

  // ==================== VEHICULES ====================

  /// Get all vehicules in service
  Future<List<Map<String, dynamic>>> getVehiculesEnService() async {
    final response = await client
        .from('vehicules')
        .select('*, lignes(*)')
        .eq('est_en_service', true);
    return List<Map<String, dynamic>>.from(response);
  }

  /// Get vehicule by ID
  Future<Map<String, dynamic>?> getVehicule(String id) async {
    final response = await client
        .from('vehicules')
        .select('*, lignes(*)')
        .eq('id', id)
        .maybeSingle();
    return response;
  }

  // ==================== LIGNES ====================

  /// Get all lignes
  Future<List<Map<String, dynamic>>> getLignes() async {
    final response = await client.from('lignes').select();
    return List<Map<String, dynamic>>.from(response);
  }

  /// Get ligne by ID
  Future<Map<String, dynamic>?> getLigne(String id) async {
    final response = await client
        .from('lignes')
        .select()
        .eq('id', id)
        .maybeSingle();
    return response;
  }

  // ==================== STATIONS & ARRETS ====================

  /// Get stations for a ligne (ordered by passage order)
  Future<List<Map<String, dynamic>>> getStationsForLigne(String ligneId) async {
    final response = await client
        .from('arrets_lignes')
        .select('*, stations(*)')
        .eq('ligne_id', ligneId)
        .order('ordre_passage');
    return List<Map<String, dynamic>>.from(response);
  }
}
