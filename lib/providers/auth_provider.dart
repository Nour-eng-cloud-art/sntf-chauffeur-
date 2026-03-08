import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';

enum AuthStatus { initial, loading, authenticated, unauthenticated, error }

class AuthProvider extends ChangeNotifier {
  final SupabaseService _supabase = SupabaseService();
  
  AuthStatus _status = AuthStatus.initial;
  String? _errorMessage;
  Map<String, dynamic>? _userProfile;
  StreamSubscription<AuthState>? _authSubscription;

  AuthStatus get status => _status;
  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get userProfile => _userProfile;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get isLoading => _status == AuthStatus.loading;
  String? get userId => _supabase.currentUser?.id;
  String get driverName => '${_userProfile?['prenom'] ?? ''} ${_userProfile?['nom'] ?? ''}'.trim();
  String? get driverEmail => _userProfile?['email'];

  AuthProvider() {
    _initialize();
  }

  /// Check auth state on app start
  Future<void> checkAuthState() async {
    final session = _supabase.currentSession;
    if (session != null) {
      await _loadUserProfile(session.user.id);
    } else {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
    }
  }

  void _initialize() {
    final session = _supabase.currentSession;
    if (session != null) {
      _loadUserProfile(session.user.id);
    } else {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
    }

    _authSubscription = _supabase.authStateChanges.listen((AuthState state) {
      final event = state.event;
      final session = state.session;

      switch (event) {
        case AuthChangeEvent.signedIn:
          if (session != null) {
            _loadUserProfile(session.user.id);
          }
          break;
        case AuthChangeEvent.signedOut:
          _userProfile = null;
          _status = AuthStatus.unauthenticated;
          notifyListeners();
          break;
        default:
          break;
      }
    });
  }

  Future<void> _loadUserProfile(String userId) async {
    try {
      _status = AuthStatus.loading;
      notifyListeners();

      final profile = await _supabase.getUserProfile(userId);
      
      if (profile == null) {
        _errorMessage = 'Profil non trouvé';
        _status = AuthStatus.error;
        notifyListeners();
        return;
      }

      // Check if user is a chauffeur (driver)
      final role = profile['role']?.toString().toLowerCase();
      if (role != 'chauffeur') {
        _errorMessage = 'Accès refusé. Cette application est réservée aux chauffeurs.';
        await _supabase.signOut();
        _status = AuthStatus.error;
        notifyListeners();
        return;
      }

      _userProfile = profile;
      _status = AuthStatus.authenticated;
      _errorMessage = null;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading profile: $e');
      _errorMessage = 'Erreur lors du chargement du profil';
      _status = AuthStatus.error;
      notifyListeners();
    }
  }

  Future<bool> signIn({required String email, required String password}) async {
    try {
      _status = AuthStatus.loading;
      _errorMessage = null;
      notifyListeners();

      final response = await _supabase.signIn(
        email: email,
        password: password,
      );

      if (response.user != null) {
        await _loadUserProfile(response.user!.id);
        return _status == AuthStatus.authenticated;
      } else {
        _errorMessage = 'Échec de la connexion';
        _status = AuthStatus.error;
        notifyListeners();
        return false;
      }
    } on AuthException catch (e) {
      _errorMessage = _translateAuthError(e.message);
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Une erreur inattendue s\'est produite';
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    await _supabase.signOut();
    _userProfile = null;
    _status = AuthStatus.unauthenticated;
    _errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  String _translateAuthError(String message) {
    if (message.contains('Invalid login credentials')) {
      return 'Email ou mot de passe incorrect';
    }
    if (message.contains('Email not confirmed')) {
      return 'Veuillez confirmer votre email';
    }
    return message;
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
