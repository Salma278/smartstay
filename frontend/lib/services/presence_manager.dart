import 'package:smartstay/services/realtime_presence_service.dart';

/// Gestionnaire global pour la présence de l'utilisateur actuel
/// À utiliser dans main.dart pour démarrer automatiquement la synchronisation
class PresenceManager {
  static final PresenceManager _instance = PresenceManager._internal();
  RealtimePresenceService? _presenceService;
  int? _currentUserId;

  PresenceManager._internal();

  factory PresenceManager() {
    return _instance;
  }

  /// Initialiser le gestionnaire avec l'ID de l'utilisateur actuel
  Future<void> initialize(int userId, {String? authToken}) async {
    if (_currentUserId == userId && _presenceService != null) {
      return;
    }

    await dispose();
    _currentUserId = userId;
    _presenceService = RealtimePresenceService(authToken: authToken);

    // Démarrer le heartbeat automatique
    await _presenceService!.startHeartbeat(userId);
    // Gestionnaire initialisé
  }

  /// Arrêter le gestionnaire et nettoyer
  Future<void> dispose() async {
    await _presenceService?.dispose();
    _presenceService = null;
    _currentUserId = null;
  }

  /// Accéder au service pour utilisation manuelle
  RealtimePresenceService? get service => _presenceService;

  /// Vérifier si l'utilisateur est actuellement suivi
  bool get isInitialized => _currentUserId != null;
}
