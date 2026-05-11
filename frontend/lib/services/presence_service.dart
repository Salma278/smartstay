import 'dart:async';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:smartstay/core/constants/app_setting.dart';

class PresenceService {
  static const int heartbeatIntervalSeconds = 30; // Envoyer un heartbeat toutes les 30 secondes
  static const int presenceCacheDurationMs = 0; // Désactivé pour la présence en temps réel

  final String? authToken;
  final Map<int, _CachedPresence> _presenceCache = {};
  Timer? _heartbeatTimer;

  PresenceService({this.authToken});

  Map<String, String> _buildHeaders({bool jsonBody = true}) {
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (jsonBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (authToken != null && authToken!.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer $authToken';
    }
    return headers;
  }

  /// Démarrer le heartbeat automatique pour l'utilisateur actuel
  Future<void> startHeartbeat(int userId) async {
    // Envoyer un heartbeat immédiatement
    await heartbeat(userId);

    // Configurer le timer pour envoyer un heartbeat régulièrement
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(
      Duration(seconds: heartbeatIntervalSeconds),
      (_) => heartbeat(userId).catchError((e) {
        // Erreur heartbeat silencieuse
        return <String, dynamic>{
          'userId': userId,
          'isOnline': false,
          'lastSeen': null,
        };
      }),
    );
  }

  /// Arrêter le heartbeat et marquer comme hors ligne
  Future<void> stopHeartbeat(int userId) async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    await setOffline(userId);
  }

  /// Envoyer un heartbeat (marquer comme en ligne)
  Future<Map<String, dynamic>> heartbeat(int userId) async {
    try {
      final response = await http.post(
        Uri.parse(AppSetting.apiUrl('/presence/heartbeat')),
        headers: _buildHeaders(),
        body: jsonEncode({'userId': userId}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final presence = data['data'];

        // Mettre en cache
        _presenceCache[userId] = _CachedPresence(
          isOnline: presence['isOnline'] ?? true,
          lastSeen: presence['lastSeen'] != null
              ? DateTime.parse(presence['lastSeen'])
              : null,
          cachedAt: DateTime.now(),
        );

        return presence;
      } else {
        throw Exception('Failed to send heartbeat: ${response.statusCode}');
      }
    } catch (e) {
      // Erreur heartbeat silencieuse
      rethrow;
    }
  }

  /// Obtenir le statut en ligne d'un utilisateur
  Future<Map<String, dynamic>> getPresence(int userId) async {
    // Vérifier le cache
    if (_presenceCache.containsKey(userId)) {
      final cached = _presenceCache[userId]!;
      if (DateTime.now().difference(cached.cachedAt).inMilliseconds <
          presenceCacheDurationMs) {
        return {
          'userId': userId,
          'isOnline': cached.isOnline,
          'lastSeen': cached.lastSeen?.toIso8601String(),
        };
      }
    }

    try {
      final response = await http.get(
        Uri.parse(AppSetting.apiUrl('/presence/$userId')),
        headers: _buildHeaders(jsonBody: false),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final presence = data['data'];

        // Mettre en cache
        _presenceCache[userId] = _CachedPresence(
          isOnline: presence['isOnline'] ?? false,
          lastSeen: presence['lastSeen'] != null
              ? DateTime.parse(presence['lastSeen'])
              : null,
          cachedAt: DateTime.now(),
        );

        return presence;
      } else {
        throw Exception('Failed to get presence: ${response.statusCode}');
      }
    } catch (e) {
      // Erreur récupération présence silencieuse
      rethrow;
    }
  }

  /// Obtenir le statut en ligne de plusieurs utilisateurs
  Future<List<Map<String, dynamic>>> getPresenceMultiple(
      List<int> userIds) async {
    try {
      final response = await http.post(
        Uri.parse(AppSetting.apiUrl('/presence/batch')),
        headers: _buildHeaders(),
        body: jsonEncode({'userIds': userIds}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final presences = List<Map<String, dynamic>>.from(data['data']);

        // Mettre en cache
        for (var presence in presences) {
          final userId = presence['userId'];
          _presenceCache[userId] = _CachedPresence(
            isOnline: presence['isOnline'] ?? false,
            lastSeen: presence['lastSeen'] != null
                ? DateTime.parse(presence['lastSeen'])
                : null,
            cachedAt: DateTime.now(),
          );
        }

        return presences;
      } else {
        throw Exception(
            'Failed to get presences: ${response.statusCode}');
      }
    } catch (e) {
      // Erreur récupération présences multiples silencieuse
      rethrow;
    }
  }

  /// Marquer comme hors ligne
  Future<Map<String, dynamic>> setOffline(int userId) async {
    try {
      final response = await http.post(
        Uri.parse(AppSetting.apiUrl('/presence/offline')),
        headers: _buildHeaders(),
        body: jsonEncode({'userId': userId}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final presence = data['data'];

        // Mettre à jour le cache
        _presenceCache[userId] = _CachedPresence(
          isOnline: false,
          lastSeen: presence['lastSeen'] != null
              ? DateTime.parse(presence['lastSeen'])
              : DateTime.now(),
          cachedAt: DateTime.now(),
        );

        return presence;
      } else {
        throw Exception('Failed to set offline: ${response.statusCode}');
      }
    } catch (e) {
      // Erreur mise hors ligne silencieuse
      rethrow;
    }
  }

  /// Vider le cache
  void clearCache() {
    _presenceCache.clear();
  }

  /// Nettoyer les ressources
  void dispose() {
    _heartbeatTimer?.cancel();
    _presenceCache.clear();
  }
}

class _CachedPresence {
  final bool isOnline;
  final DateTime? lastSeen;
  final DateTime cachedAt;

  _CachedPresence({
    required this.isOnline,
    required this.lastSeen,
    required this.cachedAt,
  });
}
