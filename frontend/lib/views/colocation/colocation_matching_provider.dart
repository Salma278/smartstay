import 'package:flutter/foundation.dart';
import 'package:smartstay/core/di/injection_container.dart';

class ColocationMatchingProvider extends ChangeNotifier {
  final _repository = InjectionContainer.I.colocationRepository;

  List<dynamic> matches = [];
  bool isLoading = false;
  String? error;
  bool _hasLoadedOnce = false;
  bool _isDisposed = false;

  Future<void> fetchMatches({bool forceRefresh = false}) async {
    if (isLoading) return;
    if (_hasLoadedOnce && !forceRefresh) return;

    isLoading = true;
    error = null;
    _safeNotify();

    try {
      final result = await _repository.fetchMatches();
      matches = result;
      _hasLoadedOnce = true;
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isLoading = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (_isDisposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
