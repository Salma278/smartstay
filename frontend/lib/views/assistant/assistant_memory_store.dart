/*
 * TUN (Assistant Frontend):
 * - Mémoire conversationnelle locale: stockage contexte et historique.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartstay/views/home/property.dart';

class AssistantMemorySnapshot {
  const AssistantMemorySnapshot({
    required this.searchHistory,
    required this.viewedPropertyIds,
    required this.favoritePropertyIds,
  });

  final List<String> searchHistory;
  final List<int> viewedPropertyIds;
  final List<int> favoritePropertyIds;
}

class AssistantMemoryStore {
  static const _searchHistoryKey = 'assistant.search_history';
  static const _viewedIdsKey = 'assistant.viewed_property_ids';

  Future<void> recordSearch(String query) async {
    final value = query.trim();
    if (value.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getStringList(_searchHistoryKey) ?? const [];
    final next = <String>[
      value,
      ...existing.where((item) => item.toLowerCase() != value.toLowerCase()),
    ].take(12).toList();
    await prefs.setStringList(_searchHistoryKey, next);
  }

  Future<void> recordViewedProperty(Property property) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = _decodeIntList(prefs.getString(_viewedIdsKey));
    final next = <int>[
      property.logementId,
      ...existing.where((id) => id != property.logementId),
    ].take(20).toList();
    await prefs.setString(_viewedIdsKey, jsonEncode(next));
  }

  Future<AssistantMemorySnapshot> load(List<Property> properties) async {
    final prefs = await SharedPreferences.getInstance();
    final favoriteIds = properties
        .where((property) => property.favorite)
        .map((property) => property.logementId)
        .toList();

    return AssistantMemorySnapshot(
      searchHistory: prefs.getStringList(_searchHistoryKey) ?? const [],
      viewedPropertyIds: _decodeIntList(prefs.getString(_viewedIdsKey)),
      favoritePropertyIds: favoriteIds,
    );
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_searchHistoryKey);
    await prefs.remove(_viewedIdsKey);
  }

  List<int> _decodeIntList(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const [];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .map((item) => int.tryParse(item.toString()))
            .whereType<int>()
            .toList();
      }
    } catch (_) {
      return const [];
    }

    return const [];
  }
}
