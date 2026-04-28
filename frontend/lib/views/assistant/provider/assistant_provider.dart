import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:smartstay/views/assistant/assistant_api_service.dart';
import 'package:smartstay/views/assistant/assistant_engine.dart';
import 'package:smartstay/views/assistant/assistant_memory_store.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_filter.dart';

enum AssistantMessageRole { user, assistant }

class AssistantChatMessage {
  const AssistantChatMessage({
    required this.role,
    required this.text,
    this.intent = 'general',
    this.recommendations = const [],
  });

  factory AssistantChatMessage.user({required String text}) {
    return AssistantChatMessage(role: AssistantMessageRole.user, text: text);
  }

  factory AssistantChatMessage.assistant({
    required String text,
    String intent = 'general',
    List<AssistantRecommendation> recommendations = const [],
  }) {
    return AssistantChatMessage(
      role: AssistantMessageRole.assistant,
      text: text,
      intent: intent,
      recommendations: recommendations,
    );
  }

  final AssistantMessageRole role;
  final String text;
  final String intent;
  final List<AssistantRecommendation> recommendations;

  bool get isAssistant => role == AssistantMessageRole.assistant;

  String? get intentBadge {
    const badgeByIntent = {
      'search_logements': 'Recherche',
      'create_booking': 'Reservation',
      'cancel_booking': 'Annulation',
      'read_my_bookings': 'Mes reservations',
      'recommend_logements': 'Recommandation',
    };
    return badgeByIntent[intent];
  }
}

class AssistantProvider extends ChangeNotifier {
  AssistantProvider({
    required List<Property> properties,
    required PropertyFilter activeFilter,
    required AssistantMemoryStore memoryStore,
    AssistantApiService? apiService,
    AssistantEngine? engine,
  }) : _properties = properties,
       _activeFilter = activeFilter,
       _memoryStore = memoryStore,
       _apiService = apiService ?? AssistantApiService(),
       _engine = engine ?? AssistantEngine(),
       _sessionId = _newSessionId();

  final List<Property> _properties;
  final PropertyFilter _activeFilter;
  final AssistantMemoryStore _memoryStore;
  final AssistantApiService _apiService;
  final AssistantEngine _engine;
  final stt.SpeechToText _speech = stt.SpeechToText();

  final List<AssistantChatMessage> _messages = [];
  final List<Property> _lastResults = [];
  final List<AssistantApiOption> _cancelBookingOptions = [];

  bool _isPreparing = true;
  bool _isSending = false;
  bool _isSpeechAvailable = false;
  bool _isListening = false;
  bool _isSpeechInitialized = false;
  String _speechLocaleId = 'fr_FR';
  String _sessionId;
  String _voiceTextResult = '';
  String _speechStatus = 'idle';
  String? _errorMessage;
  String? _speechErrorMessage;
  String? _lastFailedMessage;
  int? _lastFailedLogementId;
  Map<String, dynamic>? _lastFailedEntities;
  AssistantMemorySnapshot? _memory;
  int? _pendingBookingLogementId;
  int? _pendingCancelReservationId;
  String? _pendingCancelTitle;

  bool _isDisposed = false;

  List<AssistantChatMessage> get messages => List.unmodifiable(_messages);
  List<Property> get lastResults => List.unmodifiable(_lastResults);
  List<AssistantApiOption> get cancelBookingOptions =>
      List.unmodifiable(_cancelBookingOptions);
  bool get isPreparing => _isPreparing;
  bool get isSending => _isSending;
  bool get isSpeechAvailable => _isSpeechAvailable;
  bool get isListening => _isListening;
  bool get isSpeechInitialized => _isSpeechInitialized;
  String get speechLocaleId => _speechLocaleId;
  String get sessionId => _sessionId;
  String get voiceTextResult => _voiceTextResult;
  String get speechStatus => _speechStatus;
  String? get errorMessage => _errorMessage;
  String? get speechErrorMessage => _speechErrorMessage;
  bool get hasError =>
      _errorMessage != null && _errorMessage!.trim().isNotEmpty;
  bool get hasMessages => _messages.isNotEmpty;
  int? get pendingBookingLogementId => _pendingBookingLogementId;
  bool get hasPendingBooking => _pendingBookingLogementId != null;
  int? get pendingCancelReservationId => _pendingCancelReservationId;
  String? get pendingCancelTitle => _pendingCancelTitle;
  bool get hasPendingCancellation => _pendingCancelReservationId != null;
  bool get hasCancelOptions => _cancelBookingOptions.isNotEmpty;

  Property? get pendingBookingProperty {
    final logementId = _pendingBookingLogementId;
    if (logementId == null) return null;
    for (final property in _properties) {
      if (property.logementId == logementId) {
        return property;
      }
    }
    return null;
  }

  Future<void> initialize() async {
    if (!_isPreparing && _messages.isNotEmpty) {
      return;
    }

    _isPreparing = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final memory = await _memoryStore.load(_properties);
      final welcome = _engine.buildWelcome(
        properties: _properties,
        activeFilter: _activeFilter,
        memory: memory,
      );

      _memory = memory;
      _messages
        ..clear()
        ..add(
          AssistantChatMessage.assistant(
            text: welcome.message,
            recommendations: welcome.recommendations,
          ),
        );
      _lastResults
        ..clear()
        ..addAll(welcome.recommendations.map((item) => item.property));
      _pendingBookingLogementId = null;
      _pendingCancelReservationId = null;
      _pendingCancelTitle = null;
      _cancelBookingOptions.clear();
      await initSpeech();
    } catch (_) {
      _messages
        ..clear()
        ..add(
          AssistantChatMessage.assistant(
            text:
                'Impossible de preparer la conversation. Reessaie dans un instant.',
          ),
        );
      _errorMessage = 'Erreur de chargement de l\'assistant.';
    } finally {
      _isPreparing = false;
      _safeNotify();
    }
  }

  Future<void> sendMessage([String? rawMessage]) async {
    final text = (rawMessage ?? '').trim();
    if (text.isEmpty || _isSending) {
      return;
    }

    _messages.add(AssistantChatMessage.user(text: text));

    final shortcutLogementId = _resolveShortcutBookingLogementId(text);
    if (shortcutLogementId != null) {
      requestBooking(shortcutLogementId);
      return;
    }

    if (hasPendingBooking && _isPositiveConfirmation(text)) {
      await confirmBooking();
      return;
    }
    if (hasPendingCancellation && _isPositiveConfirmation(text)) {
      await confirmCancellation();
      return;
    }

    _errorMessage = null;
    _isSending = true;
    _safeNotify();

    await _memoryStore.recordSearch(text);
    _memory = await _memoryStore.load(_properties);

    final apiResult = await _sendWithRetry(
      message: text,
      entities: const <String, dynamic>{},
      maxAttempts: 2,
    );

    if (apiResult == null) {
      _appendFallbackIfNeeded(text);
      _isSending = false;
      _safeNotify();
      return;
    }

    _consumeApiResult(apiResult);
    _isSending = false;
    _safeNotify();
  }

  void requestBooking(int logementId) {
    if (_isSending) {
      return;
    }

    final property = _findPropertyByLogementId(logementId);
    if (property == null) {
      _messages.add(
        AssistantChatMessage.assistant(
          text: 'Je ne retrouve pas ce logement pour lancer la reservation.',
        ),
      );
      _safeNotify();
      return;
    }

    _pendingBookingLogementId = logementId;
    _messages.add(
      AssistantChatMessage.assistant(
        text: 'Tu veux confirmer la reservation pour "${property.nom}" ?',
        intent: 'create_booking',
      ),
    );
    _safeNotify();
  }

  Future<void> confirmBooking() async {
    final logementId = _pendingBookingLogementId;
    if (logementId == null || _isSending) {
      return;
    }

    _messages.add(AssistantChatMessage.user(text: 'Confirmer'));
    _errorMessage = null;
    _isSending = true;
    _safeNotify();

    final apiResult = await _sendWithRetry(
      message: 'confirm_booking',
      logementId: logementId,
      entities: <String, dynamic>{'logementId': logementId},
      maxAttempts: 2,
      confirmBooking: true,
    );

    if (apiResult == null) {
      _isSending = false;
      _safeNotify();
      return;
    }

    _consumeApiResult(apiResult);
    _pendingBookingLogementId = null;
    _isSending = false;
    _safeNotify();
  }

  Future<void> requestCancelReservationOption(AssistantApiOption option) async {
    if (_isSending) return;

    _messages.add(AssistantChatMessage.user(text: 'Annuler ${option.title}'));
    _errorMessage = null;
    _isSending = true;
    _safeNotify();

    final apiResult = await _sendWithRetry(
      message: 'cancel_booking',
      entities: <String, dynamic>{'reservationId': option.id},
      maxAttempts: 2,
    );

    if (apiResult == null) {
      _isSending = false;
      _safeNotify();
      return;
    }

    _consumeApiResult(apiResult);
    _isSending = false;
    _safeNotify();
  }

  Future<void> confirmCancellation() async {
    final reservationId = _pendingCancelReservationId;
    if (reservationId == null || _isSending) return;

    _messages.add(AssistantChatMessage.user(text: 'Confirmer'));
    _errorMessage = null;
    _isSending = true;
    _safeNotify();

    final apiResult = await _sendWithRetry(
      message: 'confirm_cancel_booking',
      entities: <String, dynamic>{'reservationId': reservationId},
      maxAttempts: 2,
      confirmAction: true,
    );

    if (apiResult == null) {
      _isSending = false;
      _safeNotify();
      return;
    }

    _consumeApiResult(apiResult);
    _pendingCancelReservationId = null;
    _pendingCancelTitle = null;
    _cancelBookingOptions.clear();
    _isSending = false;
    _safeNotify();
  }

  void cancelPendingCancellation() {
    if (_pendingCancelReservationId == null || _isSending) return;
    _pendingCancelReservationId = null;
    _pendingCancelTitle = null;
    _messages.add(
      AssistantChatMessage.assistant(
        text: 'Annulation abandonnee. Je garde tes reservations intactes.',
      ),
    );
    _safeNotify();
  }

  void cancelPendingBooking() {
    if (_pendingBookingLogementId == null || _isSending) {
      return;
    }

    _pendingBookingLogementId = null;
    _messages.add(
      AssistantChatMessage.assistant(
        text: 'Reservation annulee. Dis-moi si tu veux en lancer une autre.',
      ),
    );
    _safeNotify();
  }

  Future<void> retryLastMessage() async {
    if (_isSending || _lastFailedMessage == null) {
      return;
    }

    _isSending = true;
    _errorMessage = null;
    _safeNotify();

    final apiResult = await _sendWithRetry(
      message: _lastFailedMessage!,
      logementId: _lastFailedLogementId,
      entities: _lastFailedEntities ?? const <String, dynamic>{},
      maxAttempts: 1,
      confirmBooking:
          (_lastFailedEntities?['confirmBooking'] == true) ||
          (_lastFailedMessage == 'confirm_booking'),
      confirmAction:
          (_lastFailedEntities?['confirmAction'] == true) ||
          (_lastFailedMessage == 'confirm_cancel_booking'),
    );

    if (apiResult == null) {
      _isSending = false;
      _safeNotify();
      return;
    }

    _consumeApiResult(apiResult);
    _isSending = false;
    _safeNotify();
  }

  Future<void> clearChat() async {
    _messages.clear();
    _lastResults.clear();
    _cancelBookingOptions.clear();
    _pendingBookingLogementId = null;
    _pendingCancelReservationId = null;
    _pendingCancelTitle = null;
    _errorMessage = null;
    _lastFailedMessage = null;
    _lastFailedEntities = null;
    _lastFailedLogementId = null;
    _voiceTextResult = '';
    _sessionId = _newSessionId();
    _isPreparing = true;
    _safeNotify();
    await initialize();
  }

  Future<void> initSpeech() async {
    if (_isSpeechInitialized) {
      return;
    }

    try {
      final available = await _speech.initialize(
        onStatus: _onSpeechStatus,
        onError: _onSpeechError,
        debugLogging: kDebugMode,
      );
      debugPrint('Speech available: $available');
      _isSpeechAvailable = available;
      _isSpeechInitialized = true;
      _speechStatus = available ? 'ready' : 'unavailable';
      if (!available) {
        _speechErrorMessage =
            'Reconnaissance vocale indisponible sur cet appareil.';
      } else {
        _speechErrorMessage = null;
        await _resolveSpeechLocale();
      }
      _safeNotify();
    } catch (error) {
      _isSpeechAvailable = false;
      _isSpeechInitialized = true;
      _speechStatus = 'error';
      _speechErrorMessage =
          'Initialisation vocale echouee: ${_normalizeError(error)}';
      _safeNotify();
    }
  }

  Future<void> toggleListening() async {
    if (_isListening) {
      await stopListening();
      return;
    }
    await startListening();
  }

  Future<void> startListening() async {
    if (_isSending) {
      return;
    }

    final available = await _speech.initialize(
      onStatus: _onSpeechStatus,
      onError: _onSpeechError,
      debugLogging: kDebugMode,
    );
    debugPrint('Speech available: $available');

    _isSpeechInitialized = true;
    _isSpeechAvailable = available;
    if (!available) {
      _speechStatus = 'unavailable';
      _speechErrorMessage = 'Reconnaissance vocale indisponible.';
      _safeNotify();
      return;
    }
    await _resolveSpeechLocale();
    await Future<void>.delayed(const Duration(milliseconds: 500));

    _speechErrorMessage = null;
    _speechStatus = 'listening';
    _isListening = true;
    _safeNotify();

    await _speech.listen(
      localeId: _speechLocaleId,
      onResult: _onSpeechResult,
      pauseFor: const Duration(seconds: 5),
      listenFor: const Duration(seconds: 20),
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.dictation,
        partialResults: true,
        cancelOnError: false,
      ),
    );
  }

  Future<void> stopListening() async {
    if (!_isListening) {
      return;
    }
    await _speech.stop();
    _isListening = false;
    if (_speechStatus != 'error') {
      _speechStatus = 'stopped';
    }
    _safeNotify();
  }

  void setVoiceTextResult(String value) {
    _voiceTextResult = value.trim();
    _safeNotify();
  }

  Future<AssistantApiResult?> _sendWithRetry({
    required String message,
    required Map<String, dynamic> entities,
    required int maxAttempts,
    int? logementId,
    bool confirmBooking = false,
    bool confirmAction = false,
  }) async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final result = await _apiService.sendMessage(
          message,
          sessionId: _sessionId,
          logementId: logementId,
          entities: entities,
          confirmBooking: confirmBooking,
          confirmAction: confirmAction,
        );

        _lastFailedMessage = null;
        _lastFailedEntities = null;
        _lastFailedLogementId = null;
        return result;
      } catch (error) {
        if (attempt < maxAttempts - 1) {
          await Future<void>.delayed(const Duration(milliseconds: 700));
          continue;
        }

        _errorMessage = _normalizeError(error);
        _lastFailedMessage = message;
        _lastFailedEntities = Map<String, dynamic>.from(entities);
        _lastFailedLogementId = logementId;

        _messages.add(
          AssistantChatMessage.assistant(
            text:
                'Je n\'arrive pas a contacter le serveur pour le moment. Appuie sur "Reessayer".',
          ),
        );
      }
    }

    return null;
  }

  void _consumeApiResult(AssistantApiResult apiResult) {
    final text = apiResult.answer.trim().isEmpty
        ? 'Je suis pret a t\'aider. Dis-moi ce que tu veux faire.'
        : apiResult.answer.trim();

    final recommendations = _mapBackendRecommendations(
      apiResult.recommendations,
    );

    _messages.add(
      AssistantChatMessage.assistant(
        text: text,
        intent: apiResult.intent,
        recommendations: recommendations,
      ),
    );

    _cancelBookingOptions
      ..clear()
      ..addAll(apiResult.options);

    _lastResults
      ..clear()
      ..addAll(recommendations.map((item) => item.property));

    if (apiResult.requiresConfirmation &&
        (apiResult.action == 'cancel_booking' ||
            apiResult.intent == 'cancel_booking')) {
      final pendingReservationId = _extractReservationId(apiResult.entities);
      if (pendingReservationId != null) {
        _pendingCancelReservationId = pendingReservationId;
        _pendingCancelTitle = _extractReservationTitle(apiResult);
      }
      _pendingBookingLogementId = null;
      return;
    }

    if (apiResult.requiresConfirmation) {
      final pendingLogementId = _extractLogementId(apiResult.entities);
      if (pendingLogementId != null) {
        _pendingBookingLogementId = pendingLogementId;
      }
    } else if (apiResult.intent == 'cancel_booking') {
      _pendingCancelReservationId = null;
      _pendingCancelTitle = null;
    }
  }

  void _appendFallbackIfNeeded(String userText) {
    final memory = _memory;
    if (memory == null) {
      return;
    }

    final fallback = _engine.respond(
      message: userText,
      properties: _properties,
      activeFilter: _activeFilter,
      memory: memory,
    );

    _messages.add(
      AssistantChatMessage.assistant(
        text: fallback.message,
        recommendations: fallback.recommendations,
      ),
    );

    _lastResults
      ..clear()
      ..addAll(fallback.recommendations.map((item) => item.property));
  }

  List<AssistantRecommendation> _mapBackendRecommendations(
    List<AssistantApiRecommendation> apiRecommendations,
  ) {
    if (apiRecommendations.isEmpty) return const [];

    final byLogementId = <int, Property>{
      for (final property in _properties) property.logementId: property,
    };

    final mapped = <AssistantRecommendation>[];

    for (final item in apiRecommendations.take(5)) {
      final property = byLogementId[item.logementId];
      if (property == null) continue;

      mapped.add(
        AssistantRecommendation(
          property: property,
          score: item.relevanceScore ?? 0,
          reasons: item.reasons.isEmpty
              ? const ['pertinent pour ton profil']
              : item.reasons,
        ),
      );
    }

    return mapped;
  }

  int? _resolveShortcutBookingLogementId(String text) {
    final lower = _normalize(text);
    final wantsBooking =
        lower.contains('reserve') || lower.contains('reserver');
    final refersFirst =
        lower.contains('premier') ||
        lower.contains('celui-ci') ||
        lower.contains('celui ci') ||
        lower.contains('celui');

    if (!wantsBooking || !refersFirst || _lastResults.isEmpty) {
      return null;
    }

    return _lastResults.first.logementId;
  }

  Property? _findPropertyByLogementId(int logementId) {
    for (final property in _properties) {
      if (property.logementId == logementId) {
        return property;
      }
    }
    return null;
  }

  int? _extractLogementId(Map<String, dynamic> entities) {
    final raw = entities['logementId'];
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  }

  int? _extractReservationId(Map<String, dynamic> entities) {
    final raw = entities['reservationId'];
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  }

  String? _extractReservationTitle(AssistantApiResult result) {
    final firstOptionTitle = result.options.isNotEmpty
        ? result.options.first.title
        : null;
    if (firstOptionTitle != null && firstOptionTitle.trim().isNotEmpty) {
      return firstOptionTitle;
    }
    return null;
  }

  String _normalizeError(Object error) {
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    return raw.isEmpty ? 'Erreur inconnue.' : raw;
  }

  void _onSpeechStatus(String status) {
    debugPrint('STATUS: $status');
    _speechStatus = status;
    if (status == 'listening') {
      _isListening = true;
    } else if (status == 'notListening' || status == 'done') {
      _isListening = false;
    }
    _safeNotify();
  }

  void _onSpeechError(SpeechRecognitionError error) {
    debugPrint('ERROR: $error');
    _isListening = false;
    if (error.errorMsg == 'error_speech_timeout') {
      _speechStatus = 'timeout';
      _speechErrorMessage =
          'Je n’ai pas capte ta voix. Parle juste apres avoir appuye sur le micro.';
    } else {
      _speechErrorMessage = error.errorMsg;
      _speechStatus = 'error';
    }
    _safeNotify();
  }

  void _onSpeechResult(SpeechRecognitionResult result) {
    final words = result.recognizedWords.trim();
    if (words.isNotEmpty) {
      _voiceTextResult = words;
      _speechErrorMessage = null;
      _safeNotify();
    }

    if (result.finalResult && words.isNotEmpty) {
      _isListening = false;
      _speechStatus = 'done';
      _safeNotify();
      Future<void>.microtask(() => sendMessage(words));
    }
  }

  Future<void> _resolveSpeechLocale() async {
    try {
      final locales = await _speech.locales();
      if (locales.isEmpty) {
        _speechLocaleId = 'fr_FR';
        return;
      }

      final exact = locales.where((locale) => locale.localeId == 'fr_FR');
      if (exact.isNotEmpty) {
        _speechLocaleId = 'fr_FR';
        return;
      }

      final anyFrench = locales.where(
        (locale) => locale.localeId.toLowerCase().startsWith('fr'),
      );
      if (anyFrench.isNotEmpty) {
        _speechLocaleId = anyFrench.first.localeId;
        return;
      }

      _speechLocaleId = locales.first.localeId;
    } catch (_) {
      _speechLocaleId = 'fr_FR';
    }
  }

  bool _isPositiveConfirmation(String value) {
    final lower = _normalize(value);
    return RegExp(
      r'\b(oui|ok|confirmer|confirme|valider|vas-y|go)\b',
    ).hasMatch(lower);
  }

  String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll('é', 'e')
        .replaceAll('è', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('à', 'a');
  }

  void _safeNotify() {
    if (_isDisposed) return;
    notifyListeners();
  }

  static String _newSessionId() {
    final random = Random();
    final suffix = List.generate(6, (_) => random.nextInt(10)).join();
    return 'assistant-${DateTime.now().millisecondsSinceEpoch}-$suffix';
  }

  @override
  void dispose() {
    _isDisposed = true;
    _speech.stop();
    super.dispose();
  }
}
