/*
 * - State management assistant: loading, historique, envoi message, orchestration service.
 
 */

import 'dart:math';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/model/profile/domain/entities/account_profile.dart';
import 'package:smartstay/services/assistant/assistant_api_service.dart';
import 'package:smartstay/views/assistant/assistant_engine.dart';
import 'package:smartstay/views/assistant/assistant_language_detector.dart';
import 'package:smartstay/views/assistant/assistant_memory_store.dart';
import 'package:smartstay/services/assistant/binome_matching_service.dart';
import 'package:smartstay/services/assistant/gemini_assistant_service.dart';
import 'package:smartstay/services/assistant/smart_logement_filter_service.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_filter.dart';

enum AssistantMessageRole { user, assistant }
enum AssistantUiLanguage { tunisianArabic, tunisianLatin, french }
enum AssistantSearchIntent { logement, roommate, both, unknown }
enum AssistantBinomeIntent { search, best, why, compare, none }
enum AssistantIntent { outOfScope, greeting }

class AssistantChatMessage {
  AssistantChatMessage({
    required this.role,
    required this.text,
    DateTime? timestamp,
    this.intent = 'general',
    this.recommendations = const [],
    this.matches = const [],
    this.language = AssistantUiLanguage.french,
    this.feedback,
    this.feedbackReason,
  }) : timestamp = timestamp ?? DateTime.now();

  factory AssistantChatMessage.user({required String text}) {
    return AssistantChatMessage(role: AssistantMessageRole.user, text: text);
  }

  factory AssistantChatMessage.assistant({
    required String text,
    String intent = 'general',
    List<AssistantRecommendation> recommendations = const [],
    List<AssistantApiMatch> matches = const [],
    AssistantUiLanguage language = AssistantUiLanguage.french,
  }) {
    return AssistantChatMessage(
      role: AssistantMessageRole.assistant,
      text: text,
      intent: intent,
      recommendations: recommendations,
      matches: matches,
      language: language,
    );
  }

  final AssistantMessageRole role;
  final String text;
  final DateTime timestamp;
  final String intent;
  final List<AssistantRecommendation> recommendations;
  final List<AssistantApiMatch> matches;
  final AssistantUiLanguage language;
  final bool? feedback;
  final String? feedbackReason;

  AssistantChatMessage copyWith({
    AssistantMessageRole? role,
    String? text,
    DateTime? timestamp,
    String? intent,
    List<AssistantRecommendation>? recommendations,
    List<AssistantApiMatch>? matches,
    AssistantUiLanguage? language,
    bool? feedback,
    String? feedbackReason,
  }) {
    return AssistantChatMessage(
      role: role ?? this.role,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      intent: intent ?? this.intent,
      recommendations: recommendations ?? this.recommendations,
      matches: matches ?? this.matches,
      language: language ?? this.language,
      feedback: feedback ?? this.feedback,
      feedbackReason: feedbackReason ?? this.feedbackReason,
    );
  }

  bool get isAssistant => role == AssistantMessageRole.assistant;
  bool get canCopyDraftMessage {
    return isAssistant &&
        (intent == 'AFTER_MATCH_DRAFT_MESSAGE' ||
            intent == 'after_match_draft_message');
  }

  String? get intentBadge {
    const badgeByIntent = {
      'search_logements': 'Recherche',
      'search_colocation': 'Recherche Colocation',
      'recommend_roommates': 'Mode Colocation',
      'AFTER_MATCH_FOUND_SHOW': 'Mode Colocation',
      'binomeSearch': 'Mode Colocation',
      'binomeBest': 'Mode Colocation',
      'binomeWhy': 'Mode Colocation',
      'binomeCompare': 'Mode Colocation',
      'create_booking': 'Reservation',
      'cancel_booking': 'Annulation',
      'read_my_bookings': 'Mes reservations',
      'recommend_logements': 'Recommandation',
    };
    return badgeByIntent[intent];
  }
}

class AssistantProvider extends ChangeNotifier {
  static const String outOfScopeIntent = 'scope_guard';
  static const String greetingIntent = 'small_talk';
  static const _legacyChatHistoryKey = 'assistant.chat_history.v1';
  static const _legacyChatSessionKey = 'assistant.chat_session_id.v1';

  AssistantProvider({
    required List<Property> properties,
    required PropertyFilter activeFilter,
    required AssistantMemoryStore memoryStore,
    AssistantApiService? apiService,
    AssistantEngine? engine,
    GeminiAssistantService? geminiAssistantService,
    Future<AccountProfile> Function()? fetchMyProfile,
    BinomeMatchingService? binomeMatchingService,
  }) : _properties = properties,
       _activeFilter = activeFilter,
       _memoryStore = memoryStore,
       _apiService = apiService ?? AssistantApiService(),
       _engine = engine ?? AssistantEngine(),
       _geminiAssistantService = geminiAssistantService ?? GeminiAssistantService(),
       _smartLogementFilterService = SmartLogementFilterService(),
       _fetchMyProfile = fetchMyProfile ?? InjectionContainer.I.profile.fetchMyProfileUseCase.call,
       _binomeMatchingService = binomeMatchingService ?? const BinomeMatchingService(),
       _sessionId = _newSessionId();

  // Dépendances du provider (API, moteur local, mémoire, matching, speech...).
  final List<Property> _properties;
  final PropertyFilter _activeFilter;
  final AssistantMemoryStore _memoryStore;
  final AssistantApiService _apiService;
  final AssistantEngine _engine;
  final GeminiAssistantService _geminiAssistantService;
  final SmartLogementFilterService _smartLogementFilterService;
  final Future<AccountProfile> Function() _fetchMyProfile;
  final BinomeMatchingService _binomeMatchingService;
  final stt.SpeechToText _speech = stt.SpeechToText();
  final _getSavedSessionUseCase = InjectionContainer.I.auth.getSavedSessionUseCase;

  final List<AssistantChatMessage> _messages = [];
  final List<Property> _lastResults = [];
  final List<AssistantRecommendation> _lastRecommendationResults = [];
  final List<AssistantApiMatch> _matches = [];
  final List<AssistantApiProfile> _apiProfiles = [];
  final List<Property> _lastLogementResults = [];
  final List<AssistantApiMatch> _lastRoommateResults = [];
  final Map<String, List<AssistantChatMessage>> _userMessages = {};
  final Map<String, List<AssistantApiMatch>> _userMatches = {};
  final List<AssistantApiOption> _cancelBookingOptions = [];

  // Etat runtime utilisé par l'UI (chargement, envoi, voice, erreurs, pending actions).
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
  String _activeUserKey = 'guest';
  int? _pendingBookingLogementId;
  int? _pendingCancelReservationId;
  String? _pendingCancelTitle;
  String? _pendingFeedbackActionCommand;
  String? _pendingFeedbackActionLabel;
  List<String> _pendingProfileCandidates = const <String>[];
  String? _lastIntent;
  bool _forceRoommateOnlyNextApiResult = false;
  AssistantUiLanguage? _forceRoommateOnlyLanguage;
  AssistantUiLanguage? _lastResponseStyle;
  AssistantLanguage _lastDetectedLanguage = AssistantLanguage.unknown;
  Property? _lastSelectedLogement;
  AssistantApiMatch? _lastSelectedRoommate;
  AccountProfile? _lastKnownProfile;
  String? _lastMatchProfileFingerprint;
  DateTime? _lastBookingConfirmAt;
  int? _lastBookingConfirmLogementId;
  String? _pendingBookingDateIso;
  int? _pendingBookingStayMonths;
  bool _pendingBookingReadyToSubmit = false;

  bool _isDisposed = false;
  bool _historyPersistScheduled = false;
  bool _remoteHistoryPersistScheduled = false;
  bool _suspendHistoryPersistence = false;
  bool _assistantDebugMode = false;
  final Set<String> _remoteSyncedMessageKeys = <String>{};

  List<AssistantChatMessage> get messages => List.unmodifiable(_messages);
  List<Property> get properties => List.unmodifiable(_properties);
  List<Property> get lastResults => List.unmodifiable(_lastResults);
  List<AssistantApiMatch> get matches => List.unmodifiable(_matches);
  List<Property> get lastLogementResults => List.unmodifiable(_lastLogementResults);
  List<AssistantApiMatch> get lastRoommateResults => List.unmodifiable(_lastRoommateResults);
  String? get lastIntent => _lastIntent;
  AssistantUiLanguage? get lastResponseStyle => _lastResponseStyle;
  Property? get lastSelectedLogement => _lastSelectedLogement;
  AssistantApiMatch? get lastSelectedRoommate => _lastSelectedRoommate;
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
  bool get assistantDebugMode => _assistantDebugMode;
  Map<String, dynamic> get assistantDebugStats {
    final intentCount = <String, int>{};
    var helpful = 0;
    var notHelpful = 0;
    var noResult = 0;
    final reasonCount = <String, int>{};

    for (final msg in _messages) {
      if (!msg.isAssistant) continue;
      intentCount[msg.intent] = (intentCount[msg.intent] ?? 0) + 1;
      if (msg.feedback == true) helpful++;
      if (msg.feedback == false) {
        notHelpful++;
        final reason = (msg.feedbackReason ?? '').trim();
        if (reason.isNotEmpty) {
          reasonCount[reason] = (reasonCount[reason] ?? 0) + 1;
        }
      }
      final text = _normalize(msg.text);
      if (text.contains('aucun logement') ||
          text.contains('je n ai trouve aucun logement') ||
          text.contains('ma l9itech logement') ||
          text.contains('ما لقيتش logement')) {
        noResult++;
      }
    }

    final topIntents = intentCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topReasons = reasonCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return <String, dynamic>{
      'assistantMessages': _messages.where((m) => m.isAssistant).length,
      'helpful': helpful,
      'notHelpful': notHelpful,
      'noResult': noResult,
      'topIntents': topIntents
          .take(5)
          .map((e) => <String, dynamic>{'key': e.key, 'count': e.value})
          .toList(growable: false),
      'topReasons': topReasons
          .take(4)
          .map((e) => <String, dynamic>{'key': e.key, 'count': e.value})
          .toList(growable: false),
    };
  }

  String assistantDebugStatsJson() {
    final payload = <String, dynamic>{
      'generatedAt': DateTime.now().toIso8601String(),
      ...assistantDebugStats,
    };
    return jsonEncode(payload);
  }
  int? get pendingBookingLogementId => _pendingBookingLogementId;
  bool get hasPendingBooking => _pendingBookingLogementId != null;
  int? get pendingCancelReservationId => _pendingCancelReservationId;
  String? get pendingCancelTitle => _pendingCancelTitle;
  bool get hasPendingCancellation => _pendingCancelReservationId != null;
  String? get pendingFeedbackActionLabel => _pendingFeedbackActionLabel;
  bool get hasPendingFeedbackAction =>
      _pendingFeedbackActionCommand != null &&
      _pendingFeedbackActionLabel != null;
  bool get hasCancelOptions => _cancelBookingOptions.isNotEmpty;
  AssistantUiLanguage get currentUiLanguage {
    for (var i = _messages.length - 1; i >= 0; i--) {
      final message = _messages[i];
      if (message.isAssistant) return message.language;
    }
    return AssistantUiLanguage.french;
  }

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
    // Initialise la session assistant:
    // - résout utilisateur actif
    // - recharge historique (si موجود)
    // - sinon crée un message de bienvenue
    // - initialise la reconnaissance vocale
    final currentUserKey = await _resolveCurrentUserKey();
    if (_activeUserKey != currentUserKey) {
      _switchToUser(currentUserKey);
    }

    if (!_isPreparing && _messages.isNotEmpty) {
      return;
    }

    _isPreparing = true;
    _errorMessage = null;
    _suspendHistoryPersistence = true;
    _safeNotify();

    try {
      final memory = await _memoryStore.load(_properties);
      await _restoreChatHistory();
      if (_messages.isNotEmpty) {
        _memory = memory;
        await initSpeech();
        return;
      }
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
      _pendingFeedbackActionCommand = null;
      _pendingFeedbackActionLabel = null;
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
      _suspendHistoryPersistence = false;
      _isPreparing = false;
      _safeNotify();
    }
  }

  Future<void> sendMessage([String? rawMessage]) async {
    // Flux principal d'un message user:
    // 1) validation/normalisation
    // 2) intents rapides (booking, confirmation, small talk, profil)
    // 3) fallback local intelligent
    // 4) appel API + mapping du résultat vers UI state
    final text = (rawMessage ?? '').trim();
    if (text.isEmpty || _isSending) {
      return;
    }
    var outboundMessage = text;
    final outboundEntities = <String, dynamic>{};

    _messages.add(AssistantChatMessage.user(text: text));

    final normalized = _normalize(text);
    final selectedPendingProfile = _resolvePendingProfileCandidate(normalized);
    if (selectedPendingProfile != null) {
      outboundMessage = 'profile $selectedPendingProfile';
    }
    final normalizedProfileInput = _normalize(outboundMessage);
    final inferredLanguage = _resolveUiLanguage(normalized, text);
    final preDetectedIntent = _detectSearchIntent(normalizedProfileInput);
    final isRoommateLikeIntent = preDetectedIntent == AssistantSearchIntent.roommate ||
        preDetectedIntent == AssistantSearchIntent.both;
    final isProfileFollowUp =
        selectedPendingProfile != null ||
        (_isPendingProfileDisambiguation() &&
            _looksLikeProfileNameOnly(normalizedProfileInput));
    final isProfileQuery =
        (_looksLikeProfileQuery(normalizedProfileInput) || isProfileFollowUp) &&
        !isRoommateLikeIntent;

    // Booking commands must be handled before smart filtering/API fallback.
    final shortcutBookingId = _resolveShortcutBookingLogementId(text);
    if (shortcutBookingId != null) {
      requestBooking(shortcutBookingId);
      return;
    }
    final namedBookingId = _resolveNamedBookingLogementId(text);
    if (namedBookingId != null) {
      requestBooking(namedBookingId);
      return;
    }

    if (_pendingBookingLogementId == null && _isPositiveConfirmation(text)) {
      _pendingBookingLogementId = _recoverPendingBookingFromRecentPrompt();
      _pendingBookingLogementId ??= _recoverPendingBookingFromRecentUserCommand();
    }
    if (await _handlePendingBookingFlow(text, normalized, inferredLanguage)) {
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
    if (hasPendingFeedbackAction && _isPositiveConfirmation(text)) {
      await confirmPendingFeedbackAction();
      return;
    }
    if (_isPureSmallTalk(normalized)) {
      debugPrint('INTENT: ${AssistantIntent.greeting.name}');
      _messages.add(
        AssistantChatMessage.assistant(
          text: _smallTalkReply(inferredLanguage, normalized),
          intent: greetingIntent,
          language: inferredLanguage,
        ),
      );
      _rememberContext(intent: greetingIntent, responseStyle: inferredLanguage);
      _safeNotify();
      return;
    }
    final isFollowUpAdvice = _isDecisionFollowUp(normalized);
    final effectiveLanguage =
        (isFollowUpAdvice && _lastResponseStyle != null) ? _lastResponseStyle! : inferredLanguage;
    final draft = await _maybeBuildCommunicationDraftEnhanced(normalized, inferredLanguage);
    if (draft != null) {
      _messages.add(
        AssistantChatMessage.assistant(
          text: draft,
          intent: 'communication_draft',
          language: inferredLanguage,
        ),
      );
      _safeNotify();
      return;
    }
    if (!isProfileQuery) {
      final profileInsight = _maybeBuildProfileInsight(normalized, inferredLanguage);
      if (profileInsight != null) {
        _messages.add(
          AssistantChatMessage.assistant(
            text: profileInsight,
            intent: 'profile_insight',
            language: inferredLanguage,
          ),
        );
        _safeNotify();
        return;
      }
    }
    if (isProfileQuery) {
      if (_isSelfProfileQuery(normalized)) {
        try {
          final me = await _fetchMyProfile();
          _lastKnownProfile = me;
          final displayName = me.displayName.trim().isNotEmpty
              ? me.displayName.trim()
              : (me.username?.trim().isNotEmpty == true ? me.username!.trim() : 'Utilisateur');
          final role = _normalize(me.role).contains('owner') ? 'owner/proprietaire' : 'etudiant';
          final city = (me.preferredLocation ?? me.address ?? '').trim();
          final budget = me.budget?.toInt();
          final reply = inferredLanguage == AssistantUiLanguage.tunisianArabic
              ? 'هذا profil متاعك: $displayName. role: $role${city.isNotEmpty ? '، ville: $city' : ''}${budget != null ? '، budget: $budget DT' : ''}.'
              : inferredLanguage == AssistantUiLanguage.tunisianLatin
              ? 'Hedha profil mte3ek: $displayName. role: $role${city.isNotEmpty ? ', ville: $city' : ''}${budget != null ? ', budget: $budget DT' : ''}.'
              : 'Voici ton profil: $displayName. Rôle: $role${city.isNotEmpty ? ', ville: $city' : ''}${budget != null ? ', budget: $budget DT' : ''}.';
          _messages.add(
            AssistantChatMessage.assistant(
              text: reply,
              intent: 'profile_insight',
              language: inferredLanguage,
            ),
          );
          _lastIntent = 'profile_insight';
          _lastResponseStyle = inferredLanguage;
          _safeNotify();
          return;
        } catch (_) {
          // Continue with API/directory fallback below.
        }
      }

      _errorMessage = null;
      _isSending = true;
      _safeNotify();

      await _memoryStore.recordSearch(outboundMessage);
      _memory = await _memoryStore.load(_properties);

      final apiResult = await _sendWithRetry(
        message: outboundMessage,
        entities: <String, dynamic>{
          'queryMode': 'profile_lookup',
          'includeOwners': true,
          'includeStudents': true,
          ...?(() {
            final role = _extractRequestedProfileRole(normalizedProfileInput);
            return role == null ? null : <String, dynamic>{'role': role};
          })(),
          ...?(() {
            final target = _extractProfileTargetName(normalizedProfileInput);
            return target == null ? null : <String, dynamic>{'targetName': target};
          })(),
        },
        maxAttempts: 2,
      );

      if (apiResult == null) {
        _messages.add(
          AssistantChatMessage.assistant(
            text: inferredLanguage == AssistantUiLanguage.tunisianArabic
                ? 'ما نجمّتش نجيب profil هذا توا. عاود بعد شوية ولا جرّب الاسم الكامل.'
                : inferredLanguage == AssistantUiLanguage.tunisianLatin
                ? 'Ma najamtch njib hedha profile taw. 3awed ba3d chwaya wala jareb el esm el كامل.'
                : 'Je n’ai pas pu récupérer ce profil pour le moment. Réessaie avec le nom complet.',
            intent: 'profile_insight',
            language: inferredLanguage,
          ),
        );
        _isSending = false;
        _safeNotify();
        return;
      }

      // Hydrate local profile pools from backend response, then force a
      // normalized profile insight answer (owner or student with rating).
      _matches
        ..clear()
        ..addAll(apiResult.matches);
      _apiProfiles
        ..clear()
        ..addAll(apiResult.profiles);

      if (_matches.isEmpty && _apiProfiles.isEmpty) {
        try {
          var directoryProfiles = await _apiService.fetchProfileDirectory(
            query: _extractProfileTargetName(normalizedProfileInput),
            role: _extractRequestedProfileRole(normalizedProfileInput),
            limit: 200,
          );
          // Backend q filter can miss usernames like "adel.hamdi" when user types
          // "adel hamdi". Retry once without q and match locally in provider.
          if (directoryProfiles.isEmpty) {
            directoryProfiles = await _apiService.fetchProfileDirectory(
              role: _extractRequestedProfileRole(normalizedProfileInput),
              limit: 500,
            );
          }
          if (directoryProfiles.isNotEmpty) {
            _apiProfiles.addAll(directoryProfiles);
          }
        } catch (_) {
          // Keep chat flow resilient if directory lookup is unavailable.
        }
      }

      final normalizedInsight = _maybeBuildProfileInsight(
        normalizedProfileInput,
        inferredLanguage,
      );
      if (normalizedInsight != null) {
        _messages.add(
          AssistantChatMessage.assistant(
            text: normalizedInsight,
            intent: 'profile_insight',
            language: inferredLanguage,
          ),
        );
        _lastIntent = 'profile_insight';
        _lastResponseStyle = inferredLanguage;
      } else {
        final hasAnyProfileData =
            _matches.isNotEmpty || _apiProfiles.isNotEmpty;
        if (hasAnyProfileData) {
          final fallbackInsight = _maybeBuildProfileInsight(
            'profile',
            inferredLanguage,
          );
          if (fallbackInsight != null) {
            _messages.add(
              AssistantChatMessage.assistant(
                text: fallbackInsight,
                intent: 'profile_insight',
                language: inferredLanguage,
              ),
            );
            _lastIntent = 'profile_insight';
            _lastResponseStyle = inferredLanguage;
          } else {
            _consumeApiResult(apiResult);
          }
        } else {
          _consumeApiResult(apiResult);
        }
      }
      _isSending = false;
      _safeNotify();
      return;
    }
    final deterministicBinome = await _maybeBuildDeterministicBinomeResponse(
      rawInput: text,
      lower: normalized,
      language: inferredLanguage,
    );
    if (deterministicBinome != null) {
      _messages.add(
        AssistantChatMessage.assistant(
          text: deterministicBinome.text,
          intent: deterministicBinome.intent,
          language: inferredLanguage,
        ),
      );
      _rememberContext(intent: deterministicBinome.intent, responseStyle: inferredLanguage);
      _safeNotify();
      return;
    }
    final decisionHelp = await _maybeBuildDecisionHelpEnhanced(normalized, inferredLanguage);
    if (!isProfileQuery && decisionHelp != null) {
      _messages.add(
        AssistantChatMessage.assistant(
          text: decisionHelp,
          intent: 'decision_help',
          language: effectiveLanguage,
        ),
      );
      _rememberContext(
        intent: 'decision_help',
        responseStyle: effectiveLanguage,
      );
      _safeNotify();
      return;
    }
    final intent = preDetectedIntent;
    debugPrint('INTENT: ${intent.name}');

    if (_isOutsideTunisiaHousingQuery(normalized)) {
      _messages.add(
        AssistantChatMessage.assistant(
          text: _outsideTunisiaReply(effectiveLanguage),
          intent: outOfScopeIntent,
          language: effectiveLanguage,
        ),
      );
      _rememberContext(intent: outOfScopeIntent, responseStyle: effectiveLanguage);
      _safeNotify();
      return;
    }

    if (intent == AssistantSearchIntent.roommate) {
      _forceRoommateOnlyNextApiResult = true;
      _forceRoommateOnlyLanguage = inferredLanguage;
      await _refreshProfileForDistance();
      final newFingerprint = _buildMatchProfileFingerprint(_lastKnownProfile);
      if (_lastMatchProfileFingerprint != null &&
          _lastMatchProfileFingerprint != newFingerprint) {
        debugPrint(
          'MATCH_PROFILE_CHANGED: clearing cached roommate results for fresh recompute.',
        );
        _matches.clear();
        _lastRoommateResults.clear();
        _lastSelectedRoommate = null;
      }
      _lastMatchProfileFingerprint = newFingerprint;
      _debugCurrentUserMatchProfile(_lastKnownProfile);
      outboundEntities['includeMatchBreakdown'] = true;
      outboundEntities['responseLanguage'] = inferredLanguage.name;
      final explicitRoommateCity = _extractMentionedCityForRoommate(text);
      if (explicitRoommateCity.isNotEmpty) {
        outboundEntities['preferredCity'] = explicitRoommateCity;
      }
      // Always override with current backend profile for roommate scoring.
      final profileEntities = _roommateEntitiesFromProfile(_lastKnownProfile);
      outboundEntities.addAll(profileEntities);
      if (_isVagueRoommateQuery(normalized) && !_isShortRoommateApiTrigger(normalized)) {
        if (_canAutoCompleteRoommateFromProfile(_lastKnownProfile)) {
          _messages.add(
            AssistantChatMessage.assistant(
              text: _roommateProfileBootstrapReply(inferredLanguage),
              intent: 'recommend_roommates',
              language: inferredLanguage,
            ),
          );
          outboundMessage = _augmentRoommateQueryWithProfile(text, _lastKnownProfile);
          outboundEntities.addAll(_roommateEntitiesFromProfile(_lastKnownProfile));
        } else {
          _messages.add(
            AssistantChatMessage.assistant(
              text: _roommateVagueFallback(inferredLanguage),
              intent: 'recommend_roommates',
              language: inferredLanguage,
            ),
          );
          _rememberContext(intent: 'recommend_roommates', responseStyle: inferredLanguage);
          _safeNotify();
          return;
        }
      }
      // Avoid duplicate/conflicting bubbles:
      // for a clear roommate query we continue to the main flow/API
      // and let final result be the single assistant reply.
      _rememberContext(intent: 'recommend_roommates', responseStyle: inferredLanguage);
      outboundEntities['searchMode'] = 'roommate_only';
      outboundEntities['forceRoommate'] = true;
    }

    if (intent == AssistantSearchIntent.both) {
      _messages.add(
        AssistantChatMessage.assistant(
          text: inferredLanguage == AssistantUiLanguage.tunisianArabic
              ? 'باش نوريك زوز: logements مقترحين و binomes مقترحين.'
              : inferredLanguage == AssistantUiLanguage.tunisianLatin
              ? 'Bech nwarrik zouz: logements proposes w binomes proposes.'
              : 'Je vais te proposer les deux: logements et binomes.',
          intent: 'search_both',
          language: inferredLanguage,
        ),
      );
    }

    final shouldRunLocalLogement =
        intent == AssistantSearchIntent.logement ||
        intent == AssistantSearchIntent.both ||
        intent == AssistantSearchIntent.unknown;
    if (shouldRunLocalLogement) {
      await _refreshProfileForDistance();
    }
    if (shouldRunLocalLogement && _isProximityUserQuery(normalized)) {
      if (!_hasUniversityInQuery(normalized) &&
          !_hasUniversityCoordinates(_lastKnownProfile)) {
        _messages.add(
          AssistantChatMessage.assistant(
            text: inferredLanguage == AssistantUiLanguage.tunisianLatin
                ? 'Chnowa fac mte3ek bch na7sb distance b s7i7?'
                : inferredLanguage == AssistantUiLanguage.tunisianArabic
                ? 'شنوة fac متاعك باش نحسب distance بصحيح؟'
                : 'Ajoute ta fac dans ton profil pour calculer la distance exacte.',
            intent: 'clarify_university',
            language: inferredLanguage,
          ),
        );
        _rememberContext(
          intent: 'clarify_university',
          responseStyle: inferredLanguage,
        );
        _safeNotify();
        return;
      }
    }
    final smartHandled = shouldRunLocalLogement
        ? _tryHandleSmartLogementFiltering(
            text,
            userUniversityCoords: _extractUniversityCoords(_lastKnownProfile),
          )
        : false;
    if (smartHandled && intent != AssistantSearchIntent.both) {
      _safeNotify();
      return;
    }

    final reservationHelp = _maybeBuildReservationSupportReply(
      normalized,
      inferredLanguage,
    );
    if (reservationHelp != null) {
      _messages.add(
        AssistantChatMessage.assistant(
          text: reservationHelp,
          intent: 'create_booking',
          language: inferredLanguage,
        ),
      );
      _rememberContext(intent: 'create_booking', responseStyle: inferredLanguage);
      _safeNotify();
      return;
    }
    if (_isOutOfScopeQuery(normalized)) {
      debugPrint('INTENT: ${AssistantIntent.outOfScope.name}');
      _messages.add(
        AssistantChatMessage.assistant(
          text: _scopeLimitedReply(effectiveLanguage),
          intent: outOfScopeIntent,
          language: effectiveLanguage,
        ),
      );
      _rememberContext(intent: outOfScopeIntent, responseStyle: effectiveLanguage);
      _safeNotify();
      return;
    }
    if (_isAmbiguousHousingRelated(normalized)) {
      _messages.add(
        AssistantChatMessage.assistant(
          text: _ambiguousHousingClarification(effectiveLanguage, normalized),
          intent: 'clarify_housing',
          language: effectiveLanguage,
        ),
      );
      _rememberContext(intent: 'clarify_housing', responseStyle: effectiveLanguage);
      _safeNotify();
      return;
    }

    _errorMessage = null;
    _isSending = true;
    _safeNotify();

    await _memoryStore.recordSearch(text);
    _memory = await _memoryStore.load(_properties);

    final apiResult = await _sendWithRetry(
      message: outboundMessage,
      entities: outboundEntities,
      maxAttempts: 2,
    );

    if (apiResult == null) {
      if (intent == AssistantSearchIntent.roommate) {
        final noMatch = await _roommateNoResultReplyEnhanced(
          text,
          effectiveLanguage,
        );
        _messages.add(
          AssistantChatMessage.assistant(
            text: noMatch,
            intent: 'recommend_roommates',
            language: effectiveLanguage,
          ),
        );
        _rememberContext(intent: 'recommend_roommates', responseStyle: effectiveLanguage);
        _forceRoommateOnlyNextApiResult = false;
        _forceRoommateOnlyLanguage = null;
        _isSending = false;
        _safeNotify();
        return;
      }
      _appendFallbackIfNeeded(text);
      _isSending = false;
      _safeNotify();
      return;
    }

    if (intent == AssistantSearchIntent.roommate && apiResult.matches.isEmpty) {
      final relaxedEntities = Map<String, dynamic>.from(outboundEntities)
        ..remove('budget')
        ..remove('budgetMin')
        ..remove('budgetMax')
        ..['relaxBudget'] = true
        ..['searchMode'] = 'roommate_only'
        ..['forceRoommate'] = true;
      final relaxedResult = await _sendWithRetry(
        message: '$outboundMessage | relax budget',
        entities: relaxedEntities,
        maxAttempts: 1,
      );
      if (relaxedResult != null && relaxedResult.matches.isNotEmpty) {
        _consumeApiResult(relaxedResult, text);
        _isSending = false;
        _safeNotify();
        return;
      }
      final broadEntities = <String, dynamic>{
        'searchMode': 'roommate_only',
        'forceRoommate': true,
        if (outboundEntities['preferredCity'] != null)
          'preferredCity': outboundEntities['preferredCity'],
        'broadenSearch': true,
      };
      final broadResult = await _sendWithRetry(
        message: 'cherche binome disponible',
        entities: broadEntities,
        maxAttempts: 1,
      );
      if (broadResult != null && broadResult.matches.isNotEmpty) {
        _consumeApiResult(broadResult, text);
        _isSending = false;
        _safeNotify();
        return;
      }
    }

    _consumeApiResult(apiResult, text);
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
    _pendingBookingDateIso = null;
    _pendingBookingStayMonths = null;
    _pendingBookingReadyToSubmit = false;
    _pendingBookingReadyToSubmit = false;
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
    final now = DateTime.now();
    if (_lastBookingConfirmLogementId == logementId &&
        _lastBookingConfirmAt != null &&
        now.difference(_lastBookingConfirmAt!).inSeconds < 8) {
      _messages.add(
        AssistantChatMessage.assistant(
          text: _lastResponseStyle == AssistantUiLanguage.tunisianArabic
              ? 'تم إرسال تأكيد الحجز توا. نستنى ردّ السيرفر.'
              : _lastResponseStyle == AssistantUiLanguage.tunisianLatin
              ? 'Confirmation mta3 reservation tba3thet taw. Nestennaou reponse serveur.'
              : 'La confirmation de réservation vient d’être envoyée. J’attends la réponse serveur.',
          intent: 'create_booking',
          language: _lastResponseStyle ?? AssistantUiLanguage.french,
        ),
      );
      _safeNotify();
      return;
    }
    _lastBookingConfirmAt = now;
    _lastBookingConfirmLogementId = logementId;

    _messages.add(AssistantChatMessage.user(text: 'Confirmer'));
    _errorMessage = null;
    _isSending = true;
    _safeNotify();

    final apiResult = await _sendWithRetry(
      message: 'confirm_booking',
      logementId: logementId,
      entities: <String, dynamic>{
        'logementId': logementId,
        if (_pendingBookingDateIso != null) 'reservationDate': _pendingBookingDateIso,
        if (_pendingBookingStayMonths != null) 'stayDurationMonths': _pendingBookingStayMonths,
      },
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
    _pendingBookingDateIso = null;
    _pendingBookingStayMonths = null;
    _pendingBookingReadyToSubmit = false;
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
    _pendingBookingDateIso = null;
    _pendingBookingStayMonths = null;
    _pendingBookingReadyToSubmit = false;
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
    final previousSessionId = _sessionId;
    _messages.clear();
    _lastResults.clear();
    _lastRecommendationResults.clear();
    _matches.clear();
    _apiProfiles.clear();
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
    _remoteSyncedMessageKeys.clear();
    await _clearChatHistoryStorage();
    await _apiService.resetConversation(sessionId: previousSessionId);
    _isPreparing = true;
    _safeNotify();
    await initialize();
  }

  void toggleAssistantDebugMode() {
    _assistantDebugMode = !_assistantDebugMode;
    _safeNotify();
  }

  void setMessageFeedback({
    required DateTime timestamp,
    required bool isHelpful,
    String? reason,
  }) {
    for (var i = 0; i < _messages.length; i++) {
      final msg = _messages[i];
      if (msg.timestamp == timestamp && msg.isAssistant) {
        _messages[i] = msg.copyWith(
          feedback: isHelpful,
          feedbackReason: isHelpful ? null : reason,
        );
        if (!isHelpful && reason != null && reason.trim().isNotEmpty) {
          _appendAutoRecoveryAfterNegativeFeedback(reason.trim());
          final autoCommand = _autoRecoveryCommandForReason(reason.trim());
          if (autoCommand != null && autoCommand.trim().isNotEmpty) {
            _pendingFeedbackActionCommand = autoCommand;
            _pendingFeedbackActionLabel =
                _labelForFeedbackActionCommand(autoCommand);
            _messages.add(
              AssistantChatMessage.assistant(
                text:
                    'J’applique: ${_pendingFeedbackActionLabel ?? autoCommand} ?',
                intent: 'feedback_action_confirm',
                language: currentUiLanguage,
              ),
            );
          }
        }
        _safeNotify();
        return;
      }
    }
  }

  String? _autoRecoveryCommandForReason(String reason) {
    final lower = _normalize(reason);
    if (lower.contains('budget')) {
      return 'ok wassa3 budget +50dt';
    }
    if (lower.contains('distance')) {
      return 'logement proche fac moins de 3 km';
    }
    return null;
  }

  String _labelForFeedbackActionCommand(String command) {
    final lower = _normalize(command);
    if (lower.contains('budget')) return 'budget +50dt';
    if (lower.contains('3 km') || lower.contains('3km')) {
      return 'tri proximité strict (3km)';
    }
    return command;
  }

  Future<void> confirmPendingFeedbackAction() async {
    final command = _pendingFeedbackActionCommand;
    if (command == null || _isSending) return;
    _messages.add(AssistantChatMessage.user(text: 'Oui'));
    _pendingFeedbackActionCommand = null;
    _pendingFeedbackActionLabel = null;
    _safeNotify();
    await sendMessage(command);
  }

  void cancelPendingFeedbackAction() {
    if (!hasPendingFeedbackAction || _isSending) return;
    _pendingFeedbackActionCommand = null;
    _pendingFeedbackActionLabel = null;
    _messages.add(
      AssistantChatMessage.assistant(
        text: 'D’accord. Je ne change rien. Si tu veux, je peux proposer une autre option.',
        intent: 'feedback_action_cancel',
        language: currentUiLanguage,
      ),
    );
    _safeNotify();
  }

  void _appendAutoRecoveryAfterNegativeFeedback(String reason) {
    final language = currentUiLanguage;
    final lower = _normalize(reason);
    String text;

    if (lower.contains('budget')) {
      text = language == AssistantUiLanguage.tunisianArabic
          ? 'معاك حق 👌 باش نصحّحها: نجم نضيق budget أكثر (+/- 50dt) ونوريك نتائج أدق. تحب نطبّق؟'
          : language == AssistantUiLanguage.tunisianLatin
          ? 'M3ak el 7a9 👌 Bech nsala7ha: najem ندقق budget akther (+/- 50dt) w nwarik résultats أدق. T7eb nطبّق?'
          : 'Tu as raison 👌 Je peux resserrer le budget (+/- 50dt) et relancer une sélection plus précise. Tu veux que je l’applique ?';
      _messages.add(
        AssistantChatMessage.assistant(
          text: text,
          intent: 'feedback_recovery_budget',
          language: language,
        ),
      );
      return;
    }

    if (lower.contains('distance')) {
      text = language == AssistantUiLanguage.tunisianArabic
          ? 'مفهوم 👌 باش نصحّح distance: نجم نفعّل tri proximité strict ونحط radius (مثلا 3km). تحب نطبّق 3km؟'
          : language == AssistantUiLanguage.tunisianLatin
          ? 'Mechkel mawjoud 👌 Bech nsala7 distance: najem nفعّل tri proximité strict w n7ot rayon (mathalan 3km). T7eb nطبّق 3km?'
          : 'Compris 👌 Je peux corriger la distance avec un tri proximité strict et un rayon fixe (ex: 3 km). Tu veux appliquer 3 km ?';
      _messages.add(
        AssistantChatMessage.assistant(
          text: text,
          intent: 'feedback_recovery_distance',
          language: language,
        ),
      );
      return;
    }

    if (lower.contains('hors sujet')) {
      text = language == AssistantUiLanguage.tunisianArabic
          ? 'شكراً على التوضيح 👌 باش نضبطها صح: قولي فقط 1) ville 2) budget 3) type (studio/chambre/appartement).'
          : language == AssistantUiLanguage.tunisianLatin
          ? 'Merci 3al tawdhih 👌 Bech nضبطها صح: 9olli bark 1) ville 2) budget 3) type (studio/chambre/appartement).'
          : 'Merci pour le retour 👌 Pour recadrer précisément: donne-moi juste 1) la ville 2) le budget 3) le type (studio/chambre/appartement).';
      _messages.add(
        AssistantChatMessage.assistant(
          text: text,
          intent: 'feedback_recovery_scope',
          language: language,
        ),
      );
      return;
    }

    text = language == AssistantUiLanguage.tunisianArabic
        ? 'مفهوم 👌 نعاود نفسرها ببساطة: نختار logement حسب 3 حاجات: budget + distance + filtres. إذا تحب، نوريك أفضل 3 خيارات مباشرة.'
        : language == AssistantUiLanguage.tunisianLatin
        ? 'Fhemtek 👌 Nعاود نفسر ببساطة: nختار logement hasb 3 hajat: budget + distance + filtres. Ken t7eb, nwarik a7sen 3 choix direct.'
        : 'Compris 👌 Je reformule simplement: je classe les logements selon 3 axes: budget + distance + filtres. Si tu veux, je te donne directement les 3 meilleurs choix.';
    _messages.add(
      AssistantChatMessage.assistant(
        text: text,
        intent: 'feedback_recovery_clarity',
        language: language,
      ),
    );
  }

  Future<void> initSpeech() async {
    // Prépare Speech-to-Text et callbacks globaux une seule fois.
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
    // Lance l'écoute micro et la transcription progressive.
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
    // Stop écoute et remet un état cohérent pour l'UI.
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
    // Retry réseau court pour absorber erreurs temporaires backend.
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

  void _consumeApiResult(AssistantApiResult apiResult, [String userMessage = '']) {
    // Convertit la réponse API en messages/résultats exploités par l'UI.
    final rawText = apiResult.answer.trim().isEmpty
        ? 'Je suis pret a t\'aider. Dis-moi ce que tu veux faire.'
        : apiResult.answer.trim();
    final apiLanguage = _detectUiLanguage(_normalize(rawText));
    final text = _rewriteReservationAnswerIfNeeded(
      rawText,
      apiResult.intent,
      apiLanguage,
    );

    var recommendations = _mapBackendRecommendations(
      apiResult.recommendations,
    );
    var matches = apiResult.matches;
    final apiProfiles = apiResult.profiles;

    // Strict mode: backend is source of truth for roommate matching scores.
    // Do not synthesize local scored matches from generic profiles.
    // Backend is source of truth for roommate scores.
    // Recompute locally only when we fabricated local matches (profile fallback),
    // not when backend already returned match scores.
    final shouldRecomputeLocalRoommateMatches =
        _forceRoommateOnlyNextApiResult;
    if (shouldRecomputeLocalRoommateMatches) {
      matches = _recomputeRoommateMatchesFromProfile(
        matches,
        _lastKnownProfile,
        userMessage,
        apiLanguage,
      );
    }

    if (_forceRoommateOnlyNextApiResult) {
      recommendations = const <AssistantRecommendation>[];
      final lang = _forceRoommateOnlyLanguage ?? apiLanguage;
      if (matches.isEmpty) {
        final noMatchText = _roommateNoResultReply(lang);
        _messages.add(
          AssistantChatMessage.assistant(
            text: noMatchText,
            intent: 'recommend_roommates',
            recommendations: const [],
            matches: const [],
            language: lang,
          ),
        );
        _matches.clear();
        _lastRoommateResults.clear();
        _lastSelectedRoommate = null;
        _lastIntent = 'recommend_roommates';
        _lastResponseStyle = lang;
        _forceRoommateOnlyNextApiResult = false;
        _forceRoommateOnlyLanguage = null;
        return;
      }
      final summaryText = _roommateResultSummary(lang, matches.length);
      _messages.add(
        AssistantChatMessage.assistant(
          text: summaryText,
          intent: 'recommend_roommates',
          recommendations: const [],
          matches: matches,
          language: lang,
        ),
      );
      _matches
        ..clear()
        ..addAll(
          List<AssistantApiMatch>.from(matches)
            ..sort(
              (a, b) => (b.roommateMatchScore ?? b.score).compareTo(
                a.roommateMatchScore ?? a.score,
              ),
            ),
        );
      _lastRoommateResults
        ..clear()
        ..addAll(_matches);
      if (matches.isNotEmpty) {
        _lastSelectedRoommate = _matches.first;
      }
      _lastIntent = 'recommend_roommates';
      _lastResponseStyle = lang;
      _forceRoommateOnlyNextApiResult = false;
      _forceRoommateOnlyLanguage = null;
      return;
    }
    debugPrint('MATCHES RECEIVED IN PROVIDER: ${matches.length}');

    _messages.add(
      AssistantChatMessage.assistant(
        text: text,
        intent: (_forceRoommateOnlyNextApiResult || apiResult.intent == 'recommend_roommates')
            ? 'recommend_roommates'
            : apiResult.intent,
        recommendations: (_forceRoommateOnlyNextApiResult || apiResult.intent == 'recommend_roommates')
            ? const <AssistantRecommendation>[]
            : recommendations,
        matches: matches,
        language: apiLanguage,
      ),
    );

    _cancelBookingOptions
      ..clear()
      ..addAll(apiResult.options);

    _lastResults
      ..clear()
      ..addAll(recommendations.map((item) => item.property));
    _lastRecommendationResults
      ..clear()
      ..addAll(recommendations);
    _matches
      ..clear()
      ..addAll(
        List<AssistantApiMatch>.from(matches)
          ..sort(
            (a, b) => (b.roommateMatchScore ?? b.score).compareTo(
              a.roommateMatchScore ?? a.score,
            ),
          ),
      );
    _apiProfiles
      ..clear()
      ..addAll(apiProfiles);
    _lastLogementResults
      ..clear()
      ..addAll(_lastResults);
    _lastRoommateResults
      ..clear()
      ..addAll(_matches);
    _lastSelectedLogement = _lastLogementResults.isNotEmpty ? _lastLogementResults.first : null;
    _lastSelectedRoommate = _lastRoommateResults.isNotEmpty ? _lastRoommateResults.first : null;
    _lastIntent = apiResult.intent;
    _lastResponseStyle = apiLanguage;
    _forceRoommateOnlyNextApiResult = false;
    _forceRoommateOnlyLanguage = null;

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

  List<AssistantApiMatch> _recomputeRoommateMatchesFromProfile(
    List<AssistantApiMatch> input,
    AccountProfile? profile,
    String userMessage,
    AssistantUiLanguage language,
  ) {
    final local = _buildRoommateMatchesFromColocationListings(
      userMessage: userMessage,
      profile: profile,
      language: language,
    );
    if (input.isEmpty) {
      return local;
    }

    String keyOf(String name, String city, int? budget) {
      final n = _normalize(name).trim();
      final c = _normalize(city).trim();
      final b = budget ?? -1;
      return '$n|$c|$b';
    }

    final byExact = <String, AssistantApiMatch>{};
    final byName = <String, AssistantApiMatch>{};
    for (final m in local) {
      byExact[keyOf(m.name, m.city, m.budget)] = m;
      byName[_normalize(m.name).trim()] = m;
    }

    final merged = input.map((api) {
      final localMatch =
          byExact[keyOf(api.name, api.city, api.budget)] ??
          byName[_normalize(api.name).trim()];
      if (localMatch == null) {
        return api;
      }
      // Keep backend identity (userId) for direct contact,
      // overwrite only score/explanation fields from strict local logic.
      return AssistantApiMatch(
        userId: api.userId,
        name: api.name,
        city: api.city,
        budget: api.budget,
        score: localMatch.roommateMatchScore ?? localMatch.score,
        reason: localMatch.reason,
        adviceStatus: localMatch.adviceStatus,
        adviceText: localMatch.adviceText,
        confidenceStatus: localMatch.confidenceStatus,
        confidenceLabel: localMatch.confidenceLabel,
        averageRating: api.averageRating ?? localMatch.averageRating,
        reviewsCount: api.reviewsCount,
        roommateMatchScore: localMatch.roommateMatchScore ?? localMatch.score,
        matchedCriteria: localMatch.matchedCriteria,
        missingCriteria: localMatch.missingCriteria,
      );
    }).toList();

    merged.sort(
      (a, b) => (b.roommateMatchScore ?? b.score).compareTo(
        a.roommateMatchScore ?? a.score,
      ),
    );
    return merged;
  }

    String _roommateResultSummary(AssistantUiLanguage language, int count) {
      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'لقيت $count profil(s) de colocation compatible(s).';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'L9it $count profil(s) de colocation compatible(s).';
      }
      return 'J\'ai trouvé $count profil(s) de colocation compatible(s).';
    }

  List<AssistantApiMatch> _buildRoommateMatchesFromColocationListings({
    required String userMessage,
    required AccountProfile? profile,
    required AssistantUiLanguage language,
  }) {
    var explicitCity = _extractMentionedCityForRoommate(userMessage);
    if (explicitCity.isEmpty) {
      explicitCity = _normalize(
        (profile?.preferredLocation ?? profile?.address ?? '').trim(),
      );
    }

    var colocProps = _properties.where((p) {
      final t = _normalize(p.type);
      return p.isColocationPost || t.contains('coloc') || t.contains('colocation');
    }).toList();

    // Fallback data tolerance: some valid roommate listings are not tagged as
    // "colocation" in type/flag. Keep them eligible when strict pool is empty.
    if (colocProps.isEmpty) {
      colocProps = List<Property>.from(_properties);
    }

    if (explicitCity.isNotEmpty) {
      colocProps = colocProps.where((p) {
        final lieu = _normalize(p.lieu);
        final addr = _normalize(p.address ?? '');
        return lieu == explicitCity ||
            lieu.contains(explicitCity) ||
            explicitCity.contains(lieu) ||
            addr.contains(explicitCity);
      }).toList();
    }

    if (colocProps.isEmpty) return const [];

    final targetCity = explicitCity.isNotEmpty
        ? explicitCity
        : _extractTargetCityForRoommate(userMessage, profile);
    final userBudget = profile?.budget?.toInt();
    var userTypePref = _normalize(profile?.preferenceLogementType ?? '');
    if (userTypePref.isEmpty) {
      userTypePref = _normalize(profile?.roommatePreference ?? '');
    }
    var userLifestyle = _normalize(profile?.preferenceLifestyle ?? '');
    if (userLifestyle.isEmpty) {
      userLifestyle = _normalize(profile?.roommatePreference ?? '');
    }
    var userGenderPref = _normalize(profile?.preferenceGender ?? '');
    if (userGenderPref.isEmpty) {
      userGenderPref = _normalize(profile?.roommatePreference ?? '');
    }
    bool? userSmokerPref = profile?.preferenceSmoker;
    if (userSmokerPref == null) {
      final textPrefs = _normalize(profile?.roommatePreference ?? '');
      if (textPrefs.contains('non fumeur') || textPrefs.contains('no smoking')) {
        userSmokerPref = false;
      } else if (textPrefs.contains('fumeur') || textPrefs.contains('smoker')) {
        userSmokerPref = true;
      }
    }

    int budgetScore(int? candidateBudget) {
      if (userBudget == null || userBudget <= 0 || candidateBudget == null || candidateBudget <= 0) return 0;
      final gap = (candidateBudget - userBudget).abs();
      if (gap <= 50) return 20;
      if (gap <= 100) return 14;
      if (gap <= 200) return 8;
      return 0;
    }

    bool cityMatch(Property p) {
      if (targetCity.isEmpty) return false;
      final lieu = _normalize(p.lieu);
      final addr = _normalize(p.address ?? '');
      return lieu == targetCity ||
          lieu.contains(targetCity) ||
          targetCity.contains(lieu) ||
          addr.contains(targetCity);
    }

    int logementTypeScore(Property p) {
      // If user did not specify a housing type, do not penalize the match.
      if (userTypePref.isEmpty) return 10;
      final propType = _normalize(p.type);
      final blob = _normalize(
        '${p.type} ${p.description} ${p.nom} ${p.facilities.join(' ')}',
      );
      final wantsChambre = userTypePref.contains('chambre') || userTypePref.contains('room');
      final wantsStudio = userTypePref.contains('studio');
      final wantsAppartement = userTypePref.contains('appartement') || userTypePref.contains('apartment');
      final wantsColoc = userTypePref.contains('coloc') || userTypePref.contains('colocation');

      if (wantsChambre &&
          (propType.contains('chambre') || blob.contains('chambre') || blob.contains('room'))) {
        return 10;
      }
      if (wantsStudio && (propType.contains('studio') || blob.contains('studio'))) {
        return 10;
      }
      if (wantsAppartement &&
          (propType.contains('appartement') || propType.contains('apartment') || blob.contains('appartement'))) {
        return 10;
      }
      if (wantsColoc && (propType.contains('coloc') || propType.contains('colocation') || blob.contains('colocation'))) {
        return 10;
      }
      return 0;
    }

    int lifestyleSignal(Property p) {
      if (userLifestyle.isEmpty) return 0;
      final blob = _normalize(
        '${p.description} ${p.rules.join(' ')} ${p.amenities.join(' ')} ${p.facilities.join(' ')}',
      );

      final wantsCalm =
          userLifestyle.contains('calme') ||
          userLifestyle.contains('calm') ||
          userLifestyle.contains('quiet');
      final wantsSocial =
          userLifestyle.contains('social') ||
          userLifestyle.contains('sociable');
      final wantsParty =
          userLifestyle.contains('fetard') ||
          userLifestyle.contains('party');

      if (wantsCalm) {
        if (blob.contains('calme') || blob.contains('calm') || blob.contains('quiet')) return 1;
        if (blob.contains('social') || blob.contains('sociable') || blob.contains('fetard')) return -1;
        return 0;
      }
      if (wantsSocial) {
        if (blob.contains('social') || blob.contains('sociable')) return 1;
        if (blob.contains('calme') || blob.contains('calm') || blob.contains('quiet')) return -1;
        return 0;
      }
      if (wantsParty) {
        if (blob.contains('fetard') || blob.contains('party') || blob.contains('social')) return 1;
        if (blob.contains('calme') || blob.contains('calm') || blob.contains('quiet')) return -1;
        return 0;
      }
      return 0;
    }

    bool genderCompatible(Property p) {
      if (userGenderPref.isEmpty) return true;
      var g = _normalize(p.preferredGender);
      if (g.isEmpty || g == 'any' || g == 'mixte') {
        final blob = _normalize('${p.nom} ${p.description} ${p.rules.join(' ')} ${p.amenities.join(' ')}');
        if (blob.contains('femm') || blob.contains('female') || blob.contains('fille')) {
          g = 'femme';
        } else if (blob.contains('homm') || blob.contains('male') || blob.contains('gars')) {
          g = 'homme';
        }
      }
      if (g.isEmpty || g == 'any' || g == 'mixte') return false;

      final wantsFemale =
          userGenderPref.contains('femm') || userGenderPref.contains('female');
      final wantsMale =
          userGenderPref.contains('homm') || userGenderPref.contains('male');

      if (wantsFemale) return g.contains('femm') || g.contains('female');
      if (wantsMale) return g.contains('homm') || g.contains('male');
      return false;
    }

    bool smokerCompatible(Property p) {
      final blob = _normalize('${p.nom} ${p.description} ${p.rules.join(' ')} ${p.amenities.join(' ')}');
      bool? inferred;
      if (blob.contains('non fumeur') ||
          blob.contains('non-fumeur') ||
          blob.contains('no smoking') ||
          blob.contains('fumeur: non')) {
        inferred = false;
      } else if (blob.contains('fumeur') ||
          blob.contains('smoker') ||
          blob.contains('fumeur: oui')) {
        inferred = true;
      }
      final candidateSmoker = inferred ?? p.smokingAllowed;

      if (userSmokerPref == null) return true;
      return userSmokerPref == candidateSmoker;
    }

    AssistantApiMatch toMatch(Property p) {
      final sCity = cityMatch(p) ? 25 : 0;
      final sBudget = budgetScore(p.prix);
      final lifestyle = lifestyleSignal(p);
      final sLifestyle = lifestyle == 1 ? 20 : 0;
      final isGenderOk = genderCompatible(p);
      final sGender = isGenderOk ? 15 : 0;
      final isSmokerOk = smokerCompatible(p);
      final sSmoker = isSmokerOk ? 10 : 0;
      final sType = logementTypeScore(p);
      var total = sCity + sBudget + sLifestyle + sGender + sSmoker + sType;
      if (!isGenderOk) total -= 40;
      if (lifestyle == -1) total -= 20;
      total = total.clamp(0, 100);
      debugPrint(
        'ROOMMATE_MATCH_TRACE: {'
        'candidate: ${p.nom}, '
        'city: $sCity, '
        'budget: $sBudget, '
        'lifestyle: $sLifestyle, '
        'gender: $sGender, '
        'smoker: $sSmoker, '
        'type: $sType, '
        'genderPenalty: ${isGenderOk ? 0 : -40}, '
        'lifestylePenalty: ${lifestyle == -1 ? -20 : 0}, '
        'total: $total'
        '}',
      );

      final status = total >= 75 ? 'recommended' : total >= 50 ? 'caution' : 'avoid';
      final statusText = total >= 75
          ? '✅ Recommandé'
          : total >= 50
              ? '⚠️ À discuter'
              : '❌ À éviter';

      final isArabic = language == AssistantUiLanguage.tunisianArabic ||
          language == AssistantUiLanguage.tunisianLatin;

      final reasons = <String>[];
      final gaps = <String>[];
      if (isArabic) {
        if (sCity > 0) reasons.add('نفس المدينة');
        if (sCity == 0) gaps.add('ville مختلفة');
        if (sBudget > 0) reasons.add('budget قريب');
        if (sBudget == 0) gaps.add('budget بعيد');
        if (sType > 0) reasons.add('type logement مناسب');
        if (sType == 0 && userTypePref.isNotEmpty) gaps.add('type logement مختلف');
        if (sSmoker > 0) reasons.add('préférence fumeur وزوزكم');
        if (sSmoker == 0 && userSmokerPref != null) gaps.add('préférence fumeur مختلفة');
        if (sLifestyle > 0) reasons.add('تحبو نفس الستايل');
        if (lifestyle == -1) gaps.add('lifestyle مختلف');
        if (sGender > 0 && userGenderPref.isNotEmpty && isGenderOk) {
          reasons.add('نفس الجنس');
        }
        if (!isGenderOk && userGenderPref.isNotEmpty) {
          gaps.add('préférence genre غير متوافقة');
        }
      } else {
        if (sCity > 0) reasons.add('Même ville');
        if (sCity == 0) gaps.add('ville différente');
        if (sBudget > 0) reasons.add('budget proche');
        if (sBudget == 0) gaps.add('budget éloigné');
        if (sType > 0) reasons.add('type logement compatible');
        if (sType == 0 && userTypePref.isNotEmpty) gaps.add('type logement différent');
        if (sSmoker > 0) reasons.add('préférence fumeur compatible');
        if (sSmoker == 0 && userSmokerPref != null) gaps.add('préférence fumeur différente');
        if (sLifestyle > 0) reasons.add('même lifestyle');
        if (lifestyle == -1) gaps.add('lifestyle différent');
        if (sGender > 0 && userGenderPref.isNotEmpty && isGenderOk) {
          reasons.add('préférence genre compatible');
        }
        if (!isGenderOk && userGenderPref.isNotEmpty) {
          gaps.add('préférence genre incompatible');
        }
      }

      final separator = isArabic ? ' :' : ':';
      final positives = reasons.isEmpty ? '' : '${reasons.join(', ')}.';
      final negatives = gaps.isEmpty ? '' : ' Différences: ${gaps.join(', ')}.';
      final reasonText = positives.isEmpty
          ? 'Compatible avec toi à $total%.$negatives'
          : 'Compatible avec toi à $total%$separator $positives$negatives';

      return AssistantApiMatch(
        userId: p.ownerId ?? p.logementId,
        name: p.nom,
        city: p.address?.trim().isNotEmpty == true ? p.address!.trim() : p.lieu,
        budget: p.prix,
        score: total,
        reason: reasonText,
        adviceStatus: status,
        adviceText: statusText,
        confidenceStatus: total >= 75 ? 'high' : (total >= 50 ? 'medium' : 'low'),
        confidenceLabel: total >= 75 ? 'high' : (total >= 50 ? 'medium' : 'low'),
        averageRating: p.note,
        reviewsCount: p.reviewCount,
        roommateMatchScore: total,
        matchedCriteria: reasons,
        missingCriteria: gaps,
      );
    }

    final entries = colocProps.map(toMatch).toList();
    final filteredEntries = entries.where(
      (m) => (m.roommateMatchScore ?? 0) >= 20,
    ).toList();
    filteredEntries.sort((a, b) {
      final scoreDiff = (b.roommateMatchScore ?? 0).compareTo(
        a.roommateMatchScore ?? 0,
      );
      if (scoreDiff != 0) return scoreDiff;
      return b.reviewsCount.compareTo(a.reviewsCount);
    });
    return filteredEntries;
  }

    String _extractTargetCityForRoommate(String userMessage, AccountProfile? profile) {
      final normalized = _normalize(userMessage);
      final cityCandidates = _properties
          .map((p) => p.lieu.trim())
          .where((c) => c.isNotEmpty)
          .toSet();
      for (final city in cityCandidates) {
        final nCity = _normalize(city);
        if (nCity.isNotEmpty && normalized.contains(nCity)) return nCity;
      }
      return _normalize((profile?.preferredLocation ?? profile?.address ?? '').trim());
    }

    String _extractMentionedCityForRoommate(String userMessage) {
      final normalized = _normalize(userMessage);
      final cityCandidates = _properties
          .map((p) => p.lieu.trim())
          .where((c) => c.isNotEmpty)
          .toSet();
      for (final city in cityCandidates) {
        final nCity = _normalize(city);
        if (nCity.isNotEmpty && normalized.contains(nCity)) return nCity;
      }
      return '';
    }


    bool _tryHandleSmartLogementFiltering(
      String text, {
      (double, double)? userUniversityCoords,
    }) {
      final result = _smartLogementFilterService.handle(
        text: text,
        properties: _properties,
        userUniversityCoords: userUniversityCoords,
      );
      if (!result.handled) return false;
      final assistantMessage = result.message ?? 'Je suis pret a t\'aider.';
      final normalizedUserText = _normalize(text);
      final normalizedAssistantMessage = _normalize(assistantMessage);
      final isClarify = normalizedAssistantMessage.contains('ce budget est pour le logement') ||
          normalizedAssistantMessage.contains('budget hedha lel logement') ||
          normalizedAssistantMessage.contains('budget هذا للـ logement') ||
          normalizedAssistantMessage.contains('tu veux chercher un logement avec ce filtre');
      final isColocationSearch = !isClarify &&
          (normalizedUserText.contains('colocation') ||
              normalizedUserText.contains('co location'));
      final resolvedIntent = isClarify
          ? 'clarify_housing'
          : (isColocationSearch ? 'search_colocation' : 'search_logements');
      debugPrint('RAW = $text');
      debugPrint('STYLE = ${result.language}');
      debugPrint('ASSISTANT_MESSAGE = $assistantMessage');
      _messages.add(
        AssistantChatMessage.assistant(
          text: assistantMessage,
          intent: resolvedIntent,
          recommendations: result.recommendations,
          language: result.language == AssistantReplyLanguage.tunisianArabic
              ? AssistantUiLanguage.tunisianArabic
              : result.language == AssistantReplyLanguage.tunisianLatin
              ? AssistantUiLanguage.tunisianLatin
              : AssistantUiLanguage.french,
        ),
      );
      _lastResults
        ..clear()
        ..addAll(result.recommendations.map((item) => item.property));
      _lastRecommendationResults
        ..clear()
        ..addAll(result.recommendations);
      _lastLogementResults
        ..clear()
        ..addAll(_lastResults);
      _lastSelectedLogement = _lastLogementResults.isNotEmpty ? _lastLogementResults.first : null;
      _lastIntent = resolvedIntent;
      _lastResponseStyle = result.language == AssistantReplyLanguage.tunisianArabic
          ? AssistantUiLanguage.tunisianArabic
          : result.language == AssistantReplyLanguage.tunisianLatin
          ? AssistantUiLanguage.tunisianLatin
          : AssistantUiLanguage.french;
      return true;
    }

  Future<void> _refreshProfileForDistance() async {
      try {
        _lastKnownProfile = await _fetchMyProfile();
        // ignore: avoid_print
        print('USER_UNIVERSITY_ID: ${_lastKnownProfile?.universityId ?? "-"}');
        // ignore: avoid_print
        print(
          'USER_UNIVERSITY_COORDS: ${_lastKnownProfile?.universityLatitude == null ? "-" : "${_lastKnownProfile!.universityLatitude},${_lastKnownProfile!.universityLongitude}"}',
        );
      } catch (_) {
        // Keep existing assistant flow if profile loading fails.
      }
    }

  void _debugCurrentUserMatchProfile(AccountProfile? profile) {
    final p = profile;
    debugPrint(
      'CURRENT USER MATCH PROFILE: {'
      'ville: ${(p?.preferredLocation ?? p?.address ?? "").trim()}, '
      'budget: ${p?.budget?.toInt()}, '
      'lifestyle: ${(p?.preferenceLifestyle ?? "").trim()}, '
      'genrePrefere: ${(p?.preferenceGender ?? "").trim()}, '
      'fumeur: ${p?.preferenceSmoker}'
      '}',
    );
  }

  String _buildMatchProfileFingerprint(AccountProfile? profile) {
    final p = profile;
    final city = (p?.preferredLocation ?? p?.address ?? '').trim().toLowerCase();
    final budget = p?.budget?.toInt();
    final lifestyle = (p?.preferenceLifestyle ?? '').trim().toLowerCase();
    final gender = (p?.preferenceGender ?? '').trim().toLowerCase();
    final smoker = p?.preferenceSmoker;
    final roommatePref = (p?.roommatePreference ?? '').trim().toLowerCase();
    return '$city|$budget|$lifestyle|$gender|$smoker|$roommatePref';
  }

    bool _hasUniversityCoordinates(AccountProfile? profile) {
      if (profile == null) return false;
      return profile.universityLatitude != null &&
          profile.universityLongitude != null;
    }

    (double, double)? _extractUniversityCoords(AccountProfile? profile) {
      if (!_hasUniversityCoordinates(profile)) return null;
      return (profile!.universityLatitude!, profile.universityLongitude!);
    }

    bool _isProximityUserQuery(String lower) {
      return _containsAny(lower, const [
        'proche',
        'pres',
        'près',
        'near',
        'close',
        '9rib',
        'fac',
        'universite',
        'university',
        'km',
        'moins de',
        'within',
      ]);
    }

    bool _hasUniversityInQuery(String lower) {
      return _containsAny(lower, const [
        'isi',
        'universite de',
        'faculte',
        'faculté',
        'campus',
      ]);
    }

    void _rememberContext({
      required String intent,
      required AssistantUiLanguage responseStyle,
    }) {
      _lastIntent = intent;
      _lastResponseStyle = responseStyle;
      if (_lastLogementResults.isNotEmpty) {
        _lastSelectedLogement = _lastLogementResults.first;
      }
      if (_lastRoommateResults.isNotEmpty) {
        _lastSelectedRoommate = _lastRoommateResults.first;
      }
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
            filterMatchScore:
                item.filterMatchScore ??
                ((item.relevanceScore ?? 0).clamp(0, 100)).round(),
            budgetMatchScore: item.budgetMatchScore,
            locationMatchScore: item.locationMatchScore,
            globalScore: item.globalScore,
            matchedFilters: item.matchedFilters,
            missingFilters: item.missingFilters,
            shortReason: item.reasons.isEmpty
                ? item.shortReason
                : (item.shortReason ?? item.reasons.take(2).join(', ')),
          ),
        );
      }

      return mapped;
    }

    int? _resolveShortcutBookingLogementId(String text) {
      final lower = _normalize(text);
      final wantsBooking = _looksLikeBookingKeyword(lower);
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

    int? _resolveNamedBookingLogementId(String text) {
      final lower = _normalize(text);
      final wantsBooking = _looksLikeBookingKeyword(lower);
      if (!wantsBooking) return null;

      // Prefer the currently shown results for better UX.
      final candidates = _lastResults.isNotEmpty ? _lastResults : _properties;
      for (final property in candidates) {
        final propertyName = _normalize(property.nom);
        if (propertyName.isNotEmpty && lower.contains(propertyName)) {
          return property.logementId;
        }
      }

      // Fallback: infer with city + type mention.
      for (final property in candidates) {
        final hasCity = lower.contains(_normalize(property.lieu));
        final hasType = lower.contains(_normalize(property.type));
        if (hasCity && hasType) {
          return property.logementId;
        }
      }
      return null;
    }

    int? _recoverPendingBookingFromRecentPrompt() {
      for (var i = _messages.length - 1; i >= 0; i--) {
        final msg = _messages[i];
        if (!msg.isAssistant) continue;
        final lower = _normalize(msg.text);
        final asksConfirmBooking = lower.contains('confirmer la reservation pour') ||
            lower.contains('tu veux confirmer la reservation pour') ||
            lower.contains('confirm reservation for');
        if (!asksConfirmBooking) continue;

        for (final property in _properties) {
          final pn = _normalize(property.nom);
          if (pn.isNotEmpty && lower.contains(pn)) {
            return property.logementId;
          }
        }
        if (_lastResults.isNotEmpty) {
          return _lastResults.first.logementId;
        }
        return null;
      }
      return null;
    }

    int? _recoverPendingBookingFromRecentUserCommand() {
      for (var i = _messages.length - 1; i >= 0; i--) {
        final msg = _messages[i];
        if (msg.role != AssistantMessageRole.user) continue;
        final lower = _normalize(msg.text);
        if (!_looksLikeBookingKeyword(lower)) continue;

        final byShortcut = _resolveShortcutBookingLogementId(msg.text);
        if (byShortcut != null) return byShortcut;
        final byName = _resolveNamedBookingLogementId(msg.text);
        if (byName != null) return byName;
        if (_lastResults.isNotEmpty) return _lastResults.first.logementId;
        return null;
      }
      return null;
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

    // Callback STT: status runtime micro (listening/done/notListening...).
    // Ykhalina n-synciw état UI vocal en temps réel.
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

    // Callback STT erreur: timeout/no speech/device issues.
    // N7otou message user-friendly bach user yafhem chsar.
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

    // Callback STT résultat:
    // - partialResult => n'affichiw texte transcrit live
    // - finalResult => n3aytou sendMessage(words) automatiquement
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

    // Choix locale voix:
    // priorité fr_FR, sinon n'importe quel fr_*, sinon première locale dispo.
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
        r'\b(oui|ok|okey|confirm|confirmer|confirme|valider|vas-y|go|c bon|reserve|reserver|n2aked|naaked|نأكد|ايوه|اي)\b',
      ).hasMatch(lower);
    }

    Future<bool> _handlePendingBookingFlow(
      String rawText,
      String normalized,
      AssistantUiLanguage language,
    ) async {
      if (_pendingBookingLogementId == null) return false;

      if (_pendingBookingReadyToSubmit && _isPositiveConfirmation(rawText)) {
        await confirmBooking();
        return true;
      }

      final date = _extractReservationDateIso(rawText, normalized);
      if (date != null && _pendingBookingDateIso == null) {
        if (!_isFutureDateIso(date)) {
          _messages.add(
            AssistantChatMessage.assistant(
              text: language == AssistantUiLanguage.tunisianArabic
                  ? 'التاريخ لازم يكون في المستقبل. عطيني date جديدة.'
                  : language == AssistantUiLanguage.tunisianLatin
                  ? 'Date لازـم تكون fel mosta9bel. 3atini date jdida.'
                  : 'La date doit être dans le futur. Donne-moi une nouvelle date.',
              intent: 'create_booking',
              language: language,
            ),
          );
          _safeNotify();
          return true;
        }
        _pendingBookingDateIso = date;
        _messages.add(
          AssistantChatMessage.assistant(
            text: language == AssistantUiLanguage.tunisianArabic
                ? 'تاريخ الحجز تسجّل: $date. قداش باش تقعد؟ (بالشهر)'
                : language == AssistantUiLanguage.tunisianLatin
                ? 'Date mta3 reservation tetsajlet: $date. 9adeh باش t9a3ed? (bel chhar)'
                : 'Date de réservation enregistrée: $date. Tu restes combien de mois ?',
            intent: 'create_booking',
            language: language,
          ),
        );
        _safeNotify();
        return true;
      }

      final stayMonths = _extractStayDurationMonths(normalized);
      if (stayMonths != null && _pendingBookingStayMonths == null) {
        _pendingBookingStayMonths = stayMonths;
        final property = _findPropertyByLogementId(_pendingBookingLogementId!);
        final title = property?.nom ?? 'ce logement';
        _pendingBookingReadyToSubmit = true;
        _messages.add(
          AssistantChatMessage.assistant(
            text: language == AssistantUiLanguage.tunisianArabic
                ? 'تأكيد أخير:\n- logement: $title\n- date: $_pendingBookingDateIso\n- durée: $_pendingBookingStayMonths mois\nإذا موافق قول: "oui".'
                : language == AssistantUiLanguage.tunisianLatin
                ? 'Ta2kid a5er:\n- logement: $title\n- date: $_pendingBookingDateIso\n- durée: $_pendingBookingStayMonths mois\nKen موافق 9olli: "oui".'
                : 'Récapitulatif final:\n- logement: $title\n- date: $_pendingBookingDateIso\n- durée: $_pendingBookingStayMonths mois\nSi c’est bon, réponds: "oui".',
            intent: 'create_booking',
            language: language,
          ),
        );
        _safeNotify();
        return true;
      }

      if (_isPositiveConfirmation(rawText) && _pendingBookingDateIso == null) {
        _messages.add(
          AssistantChatMessage.assistant(
            text: language == AssistantUiLanguage.tunisianArabic
                ? 'ممتاز. عطيني تاريخ الحجز بصيغة YYYY-MM-DD ولا DD/MM/YYYY.'
                : language == AssistantUiLanguage.tunisianLatin
                ? 'Behi. 3atini date mta3 reservation b صيغة YYYY-MM-DD wala DD/MM/YYYY.'
                : 'Parfait. Donne-moi la date de réservation au format YYYY-MM-DD ou DD/MM/YYYY.',
            intent: 'create_booking',
            language: language,
          ),
        );
        _safeNotify();
        return true;
      }

      if (_pendingBookingDateIso != null && _pendingBookingStayMonths == null) {
        final asksDuration = _containsAny(normalized, const [
          'mois',
          'month',
          'مدة',
          'chhar',
        ]) || _isPositiveConfirmation(rawText);
        if (asksDuration) {
          _messages.add(
            AssistantChatMessage.assistant(
              text: language == AssistantUiLanguage.tunisianArabic
                  ? 'عطيني مدة الإقامة: مثال 6 mois.'
                  : language == AssistantUiLanguage.tunisianLatin
                  ? '3atini مدة el i9ama: mathalan 6 mois.'
                  : 'Donne-moi la durée de séjour, par exemple: 6 mois.',
              intent: 'create_booking',
              language: language,
            ),
          );
          _safeNotify();
          return true;
        }
      }
      return false;
    }

    String? _extractReservationDateIso(String rawText, String normalized) {
      final iso = RegExp(r'\b(20\d{2})-(\d{1,2})-(\d{1,2})\b').firstMatch(normalized);
      if (iso != null) {
        final y = int.tryParse(iso.group(1)!);
        final m = int.tryParse(iso.group(2)!);
        final d = int.tryParse(iso.group(3)!);
        if (y != null && m != null && d != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
          return '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
        }
      }

      final fr = RegExp(r'\b(\d{1,2})[/-](\d{1,2})[/-](20\d{2})\b').firstMatch(rawText);
      if (fr != null) {
        final d = int.tryParse(fr.group(1)!);
        final m = int.tryParse(fr.group(2)!);
        final y = int.tryParse(fr.group(3)!);
        if (y != null && m != null && d != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
          return '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
        }
      }
      return null;
    }

    int? _extractStayDurationMonths(String normalized) {
      final m = RegExp(r'\b(\d{1,2})\s*(mois|month|months|chhar|شهر)\b').firstMatch(normalized);
      if (m != null) {
        final n = int.tryParse(m.group(1)!);
        if (n != null && n >= 1 && n <= 36) return n;
      }
      return null;
    }

    bool _isFutureDateIso(String isoDate) {
      try {
        final parsed = DateTime.parse(isoDate);
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final picked = DateTime(parsed.year, parsed.month, parsed.day);
        return picked.isAfter(today);
      } catch (_) {
        return false;
      }
    }

    String? _maybeBuildReservationSupportReply(
      String lower,
      AssistantUiLanguage language,
    ) {
      final asksBooking = _looksLikeBookingKeyword(lower) ||
          _containsAny(lower, const ['n7eb nreserve', 'nheb nreserve']);
      if (!asksBooking) return null;

      if (hasPendingBooking) {
        final title = pendingBookingProperty?.nom ?? 'ce logement';
        if (language == AssistantUiLanguage.tunisianArabic) {
          return 'باش نكمل الحجز متاع "$title"، قولّي: "نأكد" ولا "oui".';
        }
        if (language == AssistantUiLanguage.tunisianLatin) {
          return 'Bech nkamel reservation mta3 "$title", 9olli: "n2aked" wala "oui".';
        }
        return 'Pour finaliser la réservation de "$title", réponds juste: "oui" ou "confirmer".';
      }

      if (_lastResults.isEmpty) {
        if (language == AssistantUiLanguage.tunisianArabic) {
          return 'نعاونك تعمل réservation. ابعثلي اسم logement أو قولّي "réserver le premier résultat" بعد ما نعرضلك النتائج.';
        }
        if (language == AssistantUiLanguage.tunisianLatin) {
          return 'N3awnek ta3mel reservation. Ab3athli esm logement wala 9olli "reserver le premier resultat" ba3d ma nwarik les résultats.';
        }
        return 'Je peux t’aider à réserver. Envoie le nom du logement, ou dis "réserver le premier résultat" après les recommandations.';
      }

      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'ممتاز. تنجم تقولّي: "reserve le premier" باش نبدأ الحجز.';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'Behy. Tnajem t9olli: "reserve le premier" bech نبدا réservation.';
      }
      return 'Parfait. Tu peux dire: "réserver le premier" pour lancer la réservation.';
    }

    bool _looksLikeBookingKeyword(String lower) {
      return _containsAny(lower, const [
        'reserve',
        'reserver',
        'rserver',
        'reserv',
        'reservation',
        'book',
        'booking',
        'احجز',
        'حجز',
      ]);
    }

    String _rewriteReservationAnswerIfNeeded(
      String original,
      String intent,
      AssistantUiLanguage language,
    ) {
      final lower = _normalize(original);
      final reservationIntent = intent.contains('booking') ||
          _containsAny(lower, const ['reservation', 'reserve', 'book']);
      if (!reservationIntent) return original;

      final alreadyBooked = _containsAny(lower, const [
        'deja reserve',
        'deja reserv',
        'already booked',
        'already reserved',
        'already has booking',
        'existe deja',
      ]);
      if (alreadyBooked) {
        if (language == AssistantUiLanguage.tunisianArabic) {
          return 'هذا logement متسجل déjà réservé عندك. تحب نوريك تفاصيل réservation متاعك؟';
        }
        if (language == AssistantUiLanguage.tunisianLatin) {
          return 'Hedha logement deja reservé 3andek. T7eb nwarik détails mta3 reservation?';
        }
        return 'Ce logement est déjà réservé pour toi. Tu veux que je t’affiche les détails de la réservation ?';
      }

      final dateUnavailable = _containsAny(lower, const [
        'date indisponible',
        'date non disponible',
        'date deja prise',
        'date deja reservee',
        'already booked for this date',
        'slot unavailable',
        'creneau indisponible',
      ]);
      if (dateUnavailable) {
        if (language == AssistantUiLanguage.tunisianArabic) {
          return 'Désolé، التاريخ هذا déjà réservé/indisponible. عطيني date أخرى ونكملو الحجز.';
        }
        if (language == AssistantUiLanguage.tunisianLatin) {
          return 'Désolé, date hedhi deja reservée/indisponible. 3atini date o5ra w nkamlou reservation.';
        }
        return 'Désolé, cette date est déjà réservée ou indisponible. Donne-moi une autre date et je continue la réservation.';
      }

      final bookingConfirmed = _containsAny(lower, const [
        'reservation confirmee',
        'booking confirmed',
        'reservation creee',
        'reservation enregistree',
        'confirmee avec succes',
      ]);
      if (bookingConfirmed) {
        if (language == AssistantUiLanguage.tunisianArabic) {
          return 'الحجز تأكّد، c bon.';
        }
        if (language == AssistantUiLanguage.tunisianLatin) {
          return 'Reservation t2akkdet, c bon.';
        }
        return 'La réservation est confirmée, c’est bon.';
      }

      return original;
    }

    String _normalize(String value) {
      return value
          .toLowerCase()
          .replaceAll('é', 'e')
          .replaceAll('è', 'e')
          .replaceAll('ê', 'e')
          .replaceAll('à', 'a')
          .replaceAll('ç', 'c')
          .replaceAll("'", ' ')
          .replaceAll('.', ' ')
          .replaceAll('_', ' ')
          .replaceAll('-', ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    AssistantUiLanguage _detectUiLanguage(String lower) {
      final hasArabicScript = RegExp(r'[\u0600-\u06FF]').hasMatch(lower);
      if (hasArabicScript) return AssistantUiLanguage.tunisianArabic;
      const tunisianLatin = <String>[
        'nheb',
        'n7eb',
        'dar',
        'feha',
        'fih',
        'chnowa',
        'win',
        '3andi',
        'najm',
        'l9it',
        'nlawej',
        '3lech',
        'anehi',
        'bech',
        'tansa7ni',
        'aaweni',
        'awenni',
        'nkteb',
        'ktibli',
        'lel',
      ];
      if (tunisianLatin.any((t) => lower.contains(t))) {
        return AssistantUiLanguage.tunisianLatin;
      }
      return AssistantUiLanguage.french;
    }

    AssistantUiLanguage _resolveUiLanguage(String normalized, String rawInput) {
      final shortFollowUp = AssistantLanguageDetector.isShortFollowUp(normalized);
      final previous = _lastDetectedLanguage == AssistantLanguage.unknown
          ? null
          : _lastDetectedLanguage;
      final detected = shortFollowUp && previous != null
          ? previous
          : AssistantLanguageDetector.detectAssistantLanguage(
              rawInput,
              previousLanguage: previous,
            );
      final hasArabicScript = RegExp(r'[\u0600-\u06FF]').hasMatch(rawInput);
      var tnScore = 0;
      var frScore = 0;
      // Lightweight debug counters for requested logs.
      for (final k in const ['n7eb', 'nheb', '3lech', 'chnowa', 'kifeh', 'fama', '9rib', 'barcha', 'm3aya', 'fi']) {
        if (normalized.contains(k)) tnScore++;
      }
      for (final k in const ['je', 'cherche', 'logement', 'budget', 'proche', 'universite', 'pourquoi', 'ville']) {
        if (normalized.contains(k)) frScore++;
      }
      debugPrint('RAW_INPUT: $rawInput');
      debugPrint('TN_SCORE: $tnScore');
      debugPrint('FR_SCORE: $frScore');
      debugPrint('DETECTED_LANGUAGE: ${detected.name}');
      debugPrint('LAST_LANGUAGE: ${_lastDetectedLanguage.name}');

      _lastDetectedLanguage = detected;
      final ui = switch (detected) {
        AssistantLanguage.french => AssistantUiLanguage.french,
        AssistantLanguage.tunisian => hasArabicScript
            ? AssistantUiLanguage.tunisianArabic
            : AssistantUiLanguage.tunisianLatin,
        AssistantLanguage.mixed => AssistantUiLanguage.tunisianLatin,
        AssistantLanguage.unknown => _lastResponseStyle ?? AssistantUiLanguage.french,
      };
      debugPrint('FINAL_RESPONSE_LANGUAGE: ${ui.name}');
      return ui;
    }

    AssistantSearchIntent _detectSearchIntent(String lower) {
      final roommateKeywords = <String>[
        'binome',
        'coloc',
        'colocation',
        'colocataire',
        'roommate',
        'partner',
        'partenaire',
        'شريك سكن',
        'شريك',
      ];
      final logementKeywords = <String>[
        'logement',
        'dar',
        'maison',
        'studio',
        'appartement',
        'agence',
        'agent immobilier',
        'reservation',
        'reserver',
        'visite',
        'دار',
      ];
      final hasRoommateKeyword = roommateKeywords.any(
        (k) => lower.contains(_normalize(k)),
      );
      final hasRoommate = hasRoommateKeyword;
      final hasLogement = logementKeywords.any(
        (k) => lower.contains(_normalize(k)),
      );
      if (hasRoommate && hasLogement) return AssistantSearchIntent.both;
      if (hasRoommate) return AssistantSearchIntent.roommate;
      if (hasLogement) return AssistantSearchIntent.logement;
      return AssistantSearchIntent.unknown;
    }

    bool _isOutOfScopeQuery(String lower) {
      final followUpWithContext = _isAmbiguousFollowUpWithContext(lower);
      final smallTalkScore = _smallTalkScore(lower);
      final explicitOut = _containsAny(lower, const [
        'ta9s',
        'meteo',
        'météo',
        'weather',
        'pluie',
        'temperature',
        'طقس',
        'سخانة',
        'برد',
        'manger',
        'nekel',
        'nakel',
        'restaurant',
        'ناكل',
        'acheter',
        'achat',
        'telephone',
        'phone',
        'nchri',
        'نشري',
        '9raya',
        'devoir',
        'exercice',
        'etude',
        'cours',
        'politique',
        'politics',
        'sport',
        'match',
        'coding',
        'code',
        'medecin',
        'medical',
        'recette',
        'spaghetti',
        'joke',
        'blague',
      ]);

      final score = _computeDomainScore(lower);
      final isOut = !followUpWithContext && smallTalkScore == 0 && (explicitOut || score == 0);
      debugPrint('DOMAIN_SCORE: $score');
      debugPrint('SMALL_TALK_SCORE: $smallTalkScore');
      debugPrint('IS_OUT_OF_SCOPE: $isOut');
      if (isOut) return true;
      if (_containsAny(lower, _housingScopeKeywords)) return false;
      if (_containsAny(lower, _colocationScopeKeywords)) return false;
      if (_containsAny(lower, _housingFilterKeywords)) return false;
      return _containsAny(lower, _outOfScopeKeywords);
    }

    int _computeDomainScore(String lower) {
      var score = 0;
      for (final k in _housingScopeKeywords) {
        if (lower.contains(_normalize(k))) score++;
      }
      for (final k in _colocationScopeKeywords) {
        if (lower.contains(_normalize(k))) score++;
      }
      for (final k in _housingFilterKeywords) {
        if (lower.contains(_normalize(k))) score++;
      }
      return score;
    }

    bool _isAmbiguousFollowUpWithContext(String lower) {
      final words = lower.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      if (words.length > 3) return false;
      if (_lastIntent == null) return false;
      return _containsAny(lower, const ['3lech', 'pourquoi', 'why', 'warini', 'ok', 'anehi']);
    }

    bool _isPureSmallTalk(String lower) {
      return _smallTalkScore(lower) > 0 && _computeDomainScore(lower) == 0;
    }

    int _smallTalkScore(String lower) {
      final compact = lower.trim();
      const items = <String>[
        'salut',
        'slt',
        'slm',
        'aaslema',
        'bonjour',
        'cv',
        'ca va',
        'ça va',
        'ahla',
        'ahla bik',
        'labes',
        'chnaamel',
        'chna3mel',
        'chaaml',
        'شنو عامل',
        'شلونك',
        'كيفك',
        'merci',
        'ok',
      ];
      var score = 0;
      for (final item in items) {
        if (compact == item || compact.contains(item)) {
          score++;
        }
      }
      return score;
    }

    String _smallTalkReply(AssistantUiLanguage language, String lower) {
      final userName = _displayFirstName();
      final hasUserName = userName != null && userName.trim().isNotEmpty;
      final namePart = hasUserName ? ' ${userName.trim()}' : '';
      final isGreeting = _containsAny(lower, const [
        'salut',
        'slt',
        'slm',
        'bonjour',
        'ahla',
        'aaslema',
        'اهلا',
        'السلام',
      ]);
      final isHowAreYou = _containsAny(lower, const [
        'cv',
        'ca va',
        'ça va',
        'labes',
        'chnaamel',
        'chna3mel',
        'chaaml',
        'شنو عامل',
        'كيفك',
      ]);
      final isThanks = _containsAny(lower, const [
        'merci',
        'thanks',
        'thank you',
        'chokran',
        'شكرا',
        'يعطيك الصحة',
      ]);

      if (language == AssistantUiLanguage.tunisianArabic) {
        if (isThanks) {
          return 'على راسي 🌟 إذا تحب، نجم نكملك مباشرة في logement، binome ولا réservation.';
        }
        if (isHowAreYou) {
          return 'الحمد لله، عايشك$namePart. كيفاش نجم نعاونك باش تلقى logement مناسب؟';
        }
        if (isGreeting) {
          return 'عسلامة$namePart 👋 في شنوّة نجم نعاونك؟ نجم نعاونك تلقى logement، binome، ولا logement قريب للفاك.';
        }
        return 'نجم نعاونك في recherche logement، binome، budget و proximité للفاك.';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        if (isThanks) {
          return '3la rassi 🌟 Ken t7eb, nkamlou direct fil logement, binome wala réservation.';
        }
        if (isHowAreYou) {
          return 'Hamdllah, 3aychek$namePart. Kifeh najem n3awnek b recherche logement?';
        }
        if (isGreeting) {
          return 'Aaslema$namePart 👋 Fech najem n3awnek? Najem n3awnek tal9a logement, binome, wala logement 9rib lel fac.';
        }
        return 'Najem n3awnek fil logement, binome, budget w proximité mte3 fac.';
      }
      if (isThanks) {
        return 'Avec plaisir 🌟 Si tu veux, on continue directement sur logement, binôme ou réservation.';
      }
      if (isHowAreYou) {
        return 'Merci, ca va bien$namePart. Comment je peux t’aider pour trouver un logement ?';
      }
      return 'Salut$namePart 👋 Comment je peux t’aider ? Je suis specialise dans la recherche de logement, binome et proximite fac.';
    }

    bool _isAmbiguousHousingRelated(String lower) {
      final hasHousing = _containsAny(lower, _housingScopeKeywords) ||
          _containsAny(lower, _colocationScopeKeywords) ||
          _containsAny(lower, _housingFilterKeywords);
      if (hasHousing) return false;
      final hasNearCampusHint = _containsAny(lower, const [
        'proche fac',
        'proche universite',
        'campus',
        'fac',
        'universite',
      ]);
      final hasBudgetOnlyHint = RegExp(r'\bbudget\b').hasMatch(lower) ||
          RegExp(r'(\d{2,4})\s*(dt|tnd|dinar)?').hasMatch(lower);
      return hasNearCampusHint || hasBudgetOnlyHint;
    }

    bool _isDecisionFollowUp(String lower) {
      return _containsAny(lower, const [
        '3lech',
        '3leh',
        'anehi 5ir',
        'bech tansa7ni',
        'pourquoi',
        'lequel est mieux',
        'lequel',
        'شنوة رايك',
        'شنو رايك',
        'تنصحني',
      ]);
    }

    bool _isVagueRoommateQuery(String lower) {
      final hasCity = _properties.any(
        (property) => lower.contains(property.lieu.trim().toLowerCase()),
      );
      final hasBudget = RegExp(r'(\d{2,4})\s*(dt|tnd|dinar)?').hasMatch(lower);
      return !hasCity && !hasBudget;
    }

    bool _isShortRoommateApiTrigger(String lower) {
      final compact = lower.trim();
      return compact == 'coloc' || compact == 'colocation' || compact == 'roommate';
    }

    String _roommateVagueFallback(AssistantUiLanguage language) {
      if (language == AssistantUiLanguage.tunisianLatin &&
          _lastDetectedLanguage == AssistantLanguage.mixed) {
        return 'Hani nجم n3awnek fi colocation. A3tini coordonnees colocation: ville, budget, w préférence (style de vie / non fumeur / genre).';
      }
      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'باش نلوجلك على colocation. عطيني معطيات أدق: المدينة، الbudget، و préférence (style de vie / non fumeur / genre).';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'Bech nlawjlek 3la colocation. A3tini ma3loumet ad9a9: ville, budget, w préférence (style de vie / non fumeur / genre).';
      }
      return 'Pour chercher une colocation, donne-moi tes coordonnées: ville, budget et préférence (style de vie / non-fumeur / genre).';
    }

    String _roommateNoResultReply(AssistantUiLanguage language) {
      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'سامحني، ما لقيتش colocation مطابقة لتوا. زيد معطيات أدق: المدينة، الbudget، و préférence باش نلقالك أفضل.';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'Smahni, ma l9itech colocation yotaba9 taw. Zid ma3loumet ad9a9: ville, budget, w préférence bech nal9alek a7sen.';
      }
      return 'Désolé, je n’ai pas trouvé de colocation correspondante pour le moment. Donne des coordonnées plus précises: ville, budget et préférence.';
    }

    Future<String> _roommateNoResultReplyEnhanced(
      String userMessage,
      AssistantUiLanguage language,
    ) async {
      final fallback = _roommateNoResultReply(language);
      final ai = await _geminiAssistantService.generateAdvice(
        userMessage: userMessage,
        responseStyle: _toGeminiStyle(language),
        lastLogementResults: const [],
        lastRoommateResults: const [],
      );
      if (ai == null || ai.trim().isEmpty) return fallback;
      return ai.trim();
    }

    bool _canAutoCompleteRoommateFromProfile(AccountProfile? profile) {
      if (profile == null) return false;
      final hasCity = (profile.preferredLocation ?? profile.address ?? '').trim().isNotEmpty;
      final hasBudget = profile.budget != null && profile.budget! > 0;
      final hasLifestyle = (profile.preferenceLifestyle ?? '').trim().isNotEmpty;
      return hasCity || hasBudget || hasLifestyle;
    }

    String _roommateProfileBootstrapReply(AssistantUiLanguage language) {
      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'تمام 👌 (binôme = coloc = colocataire = colocation) باش نبدأ البحث حسب profil متاعك (ville/budget/preferences) ونرجعلك بنتائج فيها نسبة matching %.';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'Tmam 👌 (binome = coloc = colocataire = colocation) bech nebda recherche bel profil mte3ek (ville/budget/preferences) w nrajja3lek résultats b matching %.';
      }
      return 'Parfait 👌 (binôme = coloc = colocataire = colocation) Je lance la recherche depuis ton profil (ville/budget/préférences) avec pourcentage de matching.';
    }

    String _augmentRoommateQueryWithProfile(String base, AccountProfile? profile) {
      if (profile == null) return base;
      final city = (profile.preferredLocation ?? profile.address ?? '').trim();
    final budget = profile.budget?.round();
    final lifestyle = (profile.preferenceLifestyle ?? '').trim();
    final extras = <String>[];
    if (city.isNotEmpty) extras.add('ville $city');
    if (budget != null && budget > 0) extras.add('budget $budget');
    if (lifestyle.isNotEmpty) extras.add('lifestyle $lifestyle');
    final canonical = <String>[
      'je cherche binome',
      if (city.isNotEmpty) 'a $city',
      if (budget != null && budget > 0) 'budget $budget',
      if (lifestyle.isNotEmpty) 'lifestyle $lifestyle',
    ].join(' ');
    if (extras.isEmpty) return canonical;
    return '$canonical | contexte profil: ${extras.join(', ')}';
  }

  Map<String, dynamic> _roommateEntitiesFromProfile(AccountProfile? profile) {
    if (profile == null) return const <String, dynamic>{};
    final city = (profile.preferredLocation ?? profile.address ?? '').trim();
    final rawBudget = profile.budget?.round();
    final budget = (rawBudget != null && rawBudget >= 100) ? rawBudget : null;
    final lifestyle = (profile.preferenceLifestyle ?? '').trim();
    final preferredGender = (profile.preferenceGender ?? '').trim();
    final roommatePreference = (profile.roommatePreference ?? '').trim();
    return <String, dynamic>{
      'searchMode': 'roommate_only',
      'forceRoommate': true,
      if (city.isNotEmpty) 'preferredCity': city,
      if (budget != null && budget > 0) 'budget': budget,
      if (rawBudget != null && rawBudget > 0 && rawBudget < 100) 'budgetTooLowHint': rawBudget,
      if (lifestyle.isNotEmpty) 'lifestyle': lifestyle,
      if (preferredGender.isNotEmpty) 'preferredGender': preferredGender,
      'preferenceSmoker': ?profile.preferenceSmoker,
      if (roommatePreference.isNotEmpty) 'roommatePreference': roommatePreference,
      if (profile.universityLatitude != null) 'universityLatitude': profile.universityLatitude,
      if (profile.universityLongitude != null) 'universityLongitude': profile.universityLongitude,
      if (profile.universityId != null) 'universityId': profile.universityId,
    };
  }

  bool _isOutsideTunisiaHousingQuery(String lower) {
    final hasHousingIntent = _containsAny(lower, const [
      'logement',
      'dar',
      'maison',
      'appartement',
      'studio',
      'location',
      'louer',
      'binome',
      'coloc',
      'colocation',
    ]);
    if (!hasHousingIntent) return false;
    return _containsAny(lower, const [
      'france',
      'italie',
      'italy',
      'paris',
      'lyon',
      'marseille',
      'rome',
      'milan',
      'algerie',
      'maroc',
      'espagne',
      'germany',
      'allemagne',
      'usa',
      'canada',
      'fransa',
      'italia',
      'فرنسا',
      'ايطاليا',
      'إيطاليا',
    ]);
  }

  String _outsideTunisiaReply(AssistantUiLanguage language) {
    if (language == AssistantUiLanguage.tunisianArabic) {
      return 'نجم نعاونك كان في تونس 👌 أنا assistant متاع application logement في تونس (villes, budget, fac, binôme).';
    }
    if (language == AssistantUiLanguage.tunisianLatin) {
      return 'Nnajem n3awnek ken fi Tounes 👌 Ena assistant mta3 appli logement fi Tounes (villes, budget, fac, binome).';
    }
    return 'Je peux t’aider uniquement pour la Tunisie 👌 Je suis l’assistant de l’application logement en Tunisie (villes, budget, fac, binôme).';
  }

  String? _maybeBuildCommunicationDraft(
    String lower,
    AssistantUiLanguage language,
  ) {
    final asksMessage = _containsAny(lower, const [
      'message',
      'texte',
      'ecrire',
      'ecris',
      'ktibli',
      'contact',
      'ncontact',
      'nb3ath',
      'owner',
      'proprietaire',
      'propriétaire',
      'propritaire',
      'proprio',
      'agent',
      'agence',
      'simsar',
      'سمسار',
      'binome',
      'colocataire',
      'aaweni',
      'formel',
      'simple',
      'court',
      'politesse',
    ]);
    if (!asksMessage) return null;

    final hasMessageVerb = _containsAny(lower, const [
      'message',
      'texte',
      'ecrire',
      'ecris',
      'ktibli',
      'contact',
      'ncontact',
      'nb3ath',
    ]);
    final asksDraftTone = _containsAny(lower, const [
      'formel',
      'simple',
      'court',
      'politesse',
      'formal',
      'short',
    ]);
    if (!hasMessageVerb) {
      if (!asksDraftTone) return null;
      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'نجم نعاونك برسالة جاهزة للـ owner، binome ولا agent. قلّي: "اكتبلي message formal/court" ونحضرهالك.';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'Najem n3awnek b message جاهز lel owner, binome wala agent. 9olli: "ktibli message formal/court" w نحضرهولك.';
      }
      return 'Je peux t’aider avec un message prêt à envoyer au propriétaire, au colocataire ou à un agent. Dis-moi: "écris-moi un message formel/court".';
    }
    final toOwner = _containsAny(lower, const [
      'owner',
      'proprietaire',
      'propriétaire',
      'propritaire',
      'proprio',
      'مالك',
      'صاحب الدار',
    ]);
    final toBinome = _containsAny(lower, const ['binome', 'colocataire', 'roommate', 'شريك سكن']);
    final toAgent = _containsAny(lower, const ['agent', 'agence', 'agent immobilier', 'simsar', 'سمسار']);
    final ownerReservationContext = _containsAny(lower, const [
      'reservation',
      'reserver',
      'reserve',
      'booking',
      'demande',
      'etudiant',
      'accept',
      'refus',
      'proposer date',
      'date',
      'owner reserve',
    ]);
    if (!toOwner && !toBinome && !toAgent) return null;

    final formal = lower.contains('formel');
    final short = lower.contains('court');
    if (toOwner && ownerReservationContext) {
      final scenario = _extractOwnerReservationScenario(lower);
      if (language == AssistantUiLanguage.tunisianLatin) {
        switch (scenario) {
          case 'accept':
            return 'Bonjour, demande de réservation acceptée pour "${_lastSelectedLogement?.nom ?? "ce logement"}". Marhbé bik. Nnajmou nathbtou wa9t visite w n2akdou التفاصيل.';
          case 'decline':
            return 'Bonjour, merci 3la demande. Malheureusement ma najamch n9بل réservation taw. Nnajem n9ترح 3lik date o5ra wala logement akher.';
          case 'reschedule':
            return 'Bonjour, wa9t/date mtlouba mahech dispo. Tnajem t9ترح date o5ra bch nثبتو réservation?';
          default:
            return 'Bonjour, wsaltni demande réservation. 9bal التأكيد, tnajem تبعثli chwaya détails: date d’entrée, durée, w disponibilité visite?';
        }
      }
      if (language == AssistantUiLanguage.tunisianArabic) {
        switch (scenario) {
          case 'accept':
            return 'Bonjour، تم قبول طلب الحجز متاع "${_lastSelectedLogement?.nom ?? "السكن"}". مرحبا بيك. ننسقو وقت الزيارة ونأكدو التفاصيل.';
          case 'decline':
            return 'Bonjour، شكراً على الطلب. للأسف ما نجمش نقبل الحجز توا. نجم نقترح عليك date أخرى ولا logement آخر.';
          case 'reschedule':
            return 'Bonjour، التاريخ/الوقت المطلوب موش disponible. تنجم تقترح date أخرى باش نكملو الحجز؟';
          default:
            return 'Bonjour، وصلني طلب الحجز. قبل التأكيد، تنجم تبعثلي date الدخول، المدة، وإمكانية الزيارة؟';
        }
      }
      switch (scenario) {
        case 'accept':
          return 'Bonjour, votre demande de réservation pour "${_lastSelectedLogement?.nom ?? "ce logement"}" est acceptée. Nous pouvons fixer une date de visite et finaliser les détails.';
        case 'decline':
          return 'Bonjour, merci pour votre demande. Je ne peux malheureusement pas accepter cette réservation pour le moment. Je peux vous proposer une autre date ou un autre logement.';
        case 'reschedule':
          return 'Bonjour, la date demandée est indisponible. Pouvez-vous proposer une autre date pour poursuivre la réservation ?';
        default:
          return 'Bonjour, j’ai bien reçu votre demande de réservation. Avant confirmation, pouvez-vous partager votre date d’entrée, la durée souhaitée et vos disponibilités de visite ?';
      }
    }

    if (toOwner) {
      if (language == AssistantUiLanguage.tunisianLatin) {
        return short
            ? 'Bonjour, ena interessé(e) bel logement mte3ek. Mazel disponible? Merci.'
            : 'Bonjour, ena intéressé(e) bel logement mte3ek. Mazel disponible? Tnajem taatini détails 3al loyer, charges w possibilité naamlou visite? Merci.';
      }
      if (language == AssistantUiLanguage.tunisianArabic) {
        return short
            ? 'Bonjour، أنا مهتم(ة) بالـ logement. مازال disponible؟'
            : 'Bonjour، أنا مهتم(ة) بالـ logement. مازال disponible؟ تنجم تعطيني تفاصيل على loyer، charges وإمكانية visite؟ شكراً.';
      }
      return formal || !short
          ? 'Bonjour, je suis intéressé(e) par votre logement. Est-il toujours disponible ? Pourriez-vous me donner plus de détails sur le loyer, les charges et la possibilité d’organiser une visite ? Merci.'
          : 'Bonjour, je suis intéressé(e) par votre logement. Est-il toujours disponible ? Merci.';
    }

    if (toAgent) {
      if (language == AssistantUiLanguage.tunisianLatin) {
        return short
            ? 'Bonjour, ena étudiant(e), nlawj 3la logement. Tnajm t9tar7 3liya offres fi ville mte3i?'
            : 'Bonjour, ena étudiant(e) w nlawj 3la logement. Budget mte3i mawjoud, w nheb studio/appartement/colocation hasb les offres. Tnajm تبعثli options compatibles w tarteb visite? Chnouma les documents matlouba? Merci.';
      }
      if (language == AssistantUiLanguage.tunisianArabic) {
        return short
            ? 'Bonjour، أنا طالب(ة) ونلوج على logement. تنجم تقترح عليا offres مناسبة؟'
            : 'Bonjour، أنا طالب(ة) ونلوج على logement. عندي budget محدد ونفضل studio/appartement/colocation حسب العروض. تنجم تبعثلي options مناسبة وترتّب visite؟ وشنوّة الوثائق المطلوبة؟ شكراً.';
      }
      return formal || !short
          ? 'Bonjour, je suis étudiant(e) et je cherche un logement. J’ai un budget défini et je suis ouvert(e) à un studio, appartement ou colocation selon les offres. Pouvez-vous me proposer des options adaptées et organiser une visite ? Quels documents sont requis ? Merci.'
          : 'Bonjour, je suis étudiant(e) et je cherche un logement. Pouvez-vous me proposer des offres adaptées ? Merci.';
    }

    if (language == AssistantUiLanguage.tunisianLatin) {
      return short
          ? 'Salut, ena nlawj 3la binome lel colocation. T7eb net3arfou?'
          : 'Salut, ena nlawj 3la binome lel colocation. Nheb naaref akther 3la rythme mte3ek, budget, w les règles eli t7ebhom fel dar.';
    }
    if (language == AssistantUiLanguage.tunisianArabic) {
      return short
          ? 'Salut، نلوج على binome للـ colocation. تحب نتعارفو؟'
          : 'Salut، نلوج على binome للـ colocation. نحب نعرف أكثر على rythme متاعك، budget، و règles إلي تحبها في الدار.';
    }
    return short
        ? 'Salut, je cherche un binôme pour une colocation. On peut échanger rapidement ?'
        : 'Bonjour, je cherche un binôme pour une colocation. J’aimerais mieux comprendre ton rythme, ton budget et les règles de vie que tu préfères.';
  }

  Future<String?> _maybeBuildCommunicationDraftEnhanced(
    String lower,
    AssistantUiLanguage language,
  ) async {
    final fallback = _maybeBuildCommunicationDraft(lower, language);
    if (fallback == null) return null;
    final targetOwner = _containsAny(lower, const [
      'owner',
      'proprietaire',
      'propriétaire',
      'propritaire',
      'proprio',
      'مالك',
      'صاحب الدار',
    ]);
    final targetBinome = _containsAny(lower, const ['binome', 'colocataire', 'roommate', 'شريك سكن']);
    final targetAgent = _containsAny(lower, const ['agent', 'agence', 'agent immobilier', 'simsar', 'سمسار']);
    final ownerReservationContext = _containsAny(lower, const [
      'reservation',
      'reserver',
      'reserve',
      'booking',
      'demande',
      'etudiant',
      'accept',
      'refus',
      'proposer date',
      'date',
    ]);
    final style = _toGeminiStyle(language);
    String? ai;
    if (targetOwner && ownerReservationContext) {
      ai = await _geminiAssistantService.generateOwnerReservationReply(
        responseStyle: style,
        scenario: _extractOwnerReservationScenario(lower),
        logementTitle: _lastSelectedLogement?.nom,
      );
    } else if (targetOwner) {
      ai = await _geminiAssistantService.generateOwnerMessage(
        responseStyle: style,
        logementTitle: _lastSelectedLogement?.nom,
      );
    } else if (targetBinome) {
      ai = await _geminiAssistantService.generateBinomeMessage(
        responseStyle: style,
        studentName: _lastSelectedRoommate?.name,
      );
    } else if (targetAgent) {
      ai = await _geminiAssistantService.generateAgentMessage(
        responseStyle: style,
        city: _lastKnownProfile?.preferredLocation ?? _lastKnownProfile?.address,
        budget: _lastKnownProfile?.budget?.toInt(),
      );
    }
    return (ai == null || ai.trim().isEmpty) ? fallback : ai.trim();
  }

  String _extractOwnerReservationScenario(String lower) {
    if (_containsAny(lower, const ['accept', 'accepte', 'confirmer', 'confirm'])) {
      return 'accept';
    }
    if (_containsAny(lower, const ['refus', 'refuse', 'decline', 'rejeter'])) {
      return 'decline';
    }
    if (_containsAny(lower, const ['date', 'reporter', 'proposer', 'autre date', 'indisponible'])) {
      return 'reschedule';
    }
    return 'request_info';
  }

  String? _maybeBuildProfileInsight(
    String lower,
    AssistantUiLanguage language,
  ) {
    final mentionsKnownName = _properties.any((p) {
      final token = _normalize(p.nom).trim();
      return token.isNotEmpty && lower.contains(token);
    }) ||
        _matches.any((m) {
          final token = _normalize(m.name).trim();
          return token.isNotEmpty && lower.contains(token);
        });

    final asksProfile = _containsAny(lower, const [
      'chkoun',
      'chkoune',
      'shkoun',
      'who is',
      'qui est',
      'ma3loumet',
      'profil',
      'profile',
      'pofile',
      'profle',
      'profille',
      'owner',
      'proprietaire',
      'propriétaire',
      'etudiant',
      'étudiant',
      'etudiante',
      'étudiante',
      'student',
      'avis',
      'avie',
      'donner ton avis',
      'donne ton avis',
      'ton avis sur',
      'rayek f',
      'rayek fi',
      'raik fi',
      'a3tini rayek',
      'شنوة رايك في',
      'رايك في',
      'شنوة تعرف',
      'a3tini ma3loumet',
      'info 3la',
    ]) ||
        ((lower.contains('رايك في') || lower.contains('raik fi')) && mentionsKnownName);
    if (!asksProfile) return null;

    final candidates = <_SimpleProfile>[];
    for (final match in _matches) {
      final normalizedReason = _normalize(match.reason);
      candidates.add(
        _SimpleProfile(
          name: match.name,
          city: match.city,
          rating: match.averageRating,
          reviewCount: match.reviewsCount,
          verified: match.averageRating != null && match.averageRating! >= 4,
          isOwner: _containsAny(normalizedReason, const [
            'owner',
            'proprietaire',
            'propriétaire',
            'agence',
          ]),
          note: match.reason,
          adviceText: match.adviceText,
          confidenceLabel: match.confidenceLabel,
          listingCount: 0,
          listingCities: const [],
          coordinates: null,
        ),
      );
    }
    for (final profile in _apiProfiles) {
      final normalizedRole = _normalize(profile.role);
      candidates.add(
        _SimpleProfile(
          name: profile.name,
          city: profile.city,
          rating: profile.averageRating,
          reviewCount: profile.reviewsCount,
          verified: profile.verified,
          isOwner: normalizedRole == 'owner' ||
              normalizedRole.contains('proprietaire') ||
              normalizedRole.contains('propriétaire'),
          note: '',
          adviceText: '',
          confidenceLabel: '',
          listingCount: 0,
          listingCities: const [],
          coordinates: null,
        ),
      );
    }
    // Important: do not synthesize profile identities from local property cards.
    // Only use real profiles already returned by backend (matches/API context).

    final extractedTarget = _extractProfileTargetName(lower);
    final nameTokens = (extractedTarget ?? lower)
        .split(RegExp(r'\s+'))
        .map((t) => t.trim())
        .where((t) => t.length >= 3)
        .toList(growable: false);
    final genericProfileWords = <String>{
      'profil',
      'profile',
      'pofile',
      'profle',
      'profille',
      'owner',
      'proprietaire',
      'propriétaire',
      'etudiant',
      'étudiant',
      'etudiante',
      'étudiante',
      'student',
      'avis',
      'rayek',
      'raik',
      'fi',
      'donne',
      'donner',
      'donnez',
      'moi',
      'ana',
      'ena',
      'svp',
      'stp',
      'te',
      'plait',
      'ton',
      'a3tini',
      'info',
      'sur',
      'ta3ref',
    };
    final specificTokens = nameTokens
        .where((t) => !genericProfileWords.contains(t))
        .toList(growable: false);
    final matched = candidates.where((p) {
      final pn = _normalize(p.name);
      if (pn.isEmpty) return false;
      if (specificTokens.isNotEmpty) {
        final overlap = specificTokens.where((t) => pn.contains(t)).length;
        if (specificTokens.length == 1) return overlap >= 1;
        // Tolerate partial names from backend (first name only, missing surname, etc.).
        return overlap >= 1;
      }
      return nameTokens.any((t) => pn.contains(t));
    }).toList();
    final asksCompare = _containsAny(lower, const [
      'compare',
      'comparer',
      '9aren',
      'n9aren',
      'فرق',
      'vs',
    ]);
    final wantsShort = _containsAny(lower, const [
      'bref',
      'court',
      'resume',
      'résumé',
      'quick',
      'short',
      'en bref',
      'مختصر',
      'بالسريع',
    ]);
    final wantsLong = _containsAny(lower, const [
      'detail',
      'détail',
      'detaille',
      'détaillé',
      'kather',
      'plus de details',
      'explique',
      'فسر',
      'بالتفصيل',
    ]);
    final roleFilter = _extractRequestedProfileRole(lower);
    final filteredByRole = roleFilter == null
        ? List<_SimpleProfile>.from(candidates)
        : candidates.where((p) => roleFilter == 'owner' ? p.isOwner : !p.isOwner).toList();
    final hasSpecificNameHint = specificTokens.isNotEmpty;
    if (matched.isEmpty && hasSpecificNameHint) {
      final rankedClosest = List<_SimpleProfile>.from(candidates);
      rankedClosest.sort((a, b) {
        int score(_SimpleProfile p) {
          final pn = _normalize(p.name);
          var s = 0;
          for (final t in specificTokens) {
            if (pn == t) s += 4;
            if (pn.contains(t)) s += 3;
            if (pn.startsWith(t)) s += 2;
          }
          return s;
        }
        return score(b).compareTo(score(a));
      });
      final closest = rankedClosest.isNotEmpty ? rankedClosest.first : null;
      if (closest != null) {
        final cityLabel = closest.city.isEmpty ? '-' : closest.city;
        final ratingLabel = closest.rating?.toStringAsFixed(1) ?? '-';
        if (language == AssistantUiLanguage.tunisianArabic) {
          return 'ما لقيتش الاسم exact، أما أقرب profil هو ${closest.name} (rating $ratingLabel، ville $cityLabel).';
        }
        if (language == AssistantUiLanguage.tunisianLatin) {
          return 'Ma l9itech el esm exact, ama a9reb profile هو ${closest.name} (rating $ratingLabel, ville $cityLabel).';
        }
        return 'Je n’ai pas trouvé ce nom exact, mais le profil le plus proche est ${closest.name} (rating $ratingLabel, ville $cityLabel).';
      }
      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'سامحني، ما نعرفوش ${nameTokens.join(' ')} حالياً.';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'Smahni, ma na3rfouch ${nameTokens.join(' ')} taw.';
      }
      return 'Désolé, je ne connais pas ${nameTokens.join(' ')} pour le moment.';
    }
    if (matched.isEmpty && filteredByRole.isNotEmpty && !hasSpecificNameHint) {
      if (roleFilter == 'owner') {
        filteredByRole.sort((a, b) => b.listingCount.compareTo(a.listingCount));
      } else {
        filteredByRole.sort((a, b) => (b.rating ?? -1).compareTo(a.rating ?? -1));
      }
      matched.add(filteredByRole.first);
    }
    if (asksCompare) {
      final pool = matched.isNotEmpty ? matched : filteredByRole;
      if (pool.length < 2) {
        return language == AssistantUiLanguage.tunisianArabic
            ? 'باش نقارن يلزمني زوز profiles على الأقل. ابعثلي اسمين.'
            : language == AssistantUiLanguage.tunisianLatin
            ? 'Bech n9aren يلزمني zouz profiles 3al a9al. Ab3athli esmeyn.'
            : 'Pour comparer, il me faut au moins 2 profils. Envoie-moi deux noms.';
      }
      final compared = List<_SimpleProfile>.from(pool);
      compared.sort((a, b) {
        final ratingDiff = (b.rating ?? -1).compareTo(a.rating ?? -1);
        if (ratingDiff != 0) return ratingDiff;
        return b.reviewCount.compareTo(a.reviewCount);
      });
      final a = compared[0];
      final b = compared[1];
      final aRole = a.isOwner ? 'owner' : 'étudiant';
      final bRole = b.isOwner ? 'owner' : 'étudiant';
      final aRating = a.rating?.toStringAsFixed(1) ?? '-';
      final bRating = b.rating?.toStringAsFixed(1) ?? '-';
      final aCity = a.city.isEmpty ? '-' : a.city;
      final bCity = b.city.isEmpty ? '-' : b.city;
      final aListings = a.isOwner ? a.listingCount.toString() : 'N/A';
      final bListings = b.isOwner ? b.listingCount.toString() : 'N/A';
      final winner = (a.rating ?? -1) >= (b.rating ?? -1) ? a : b;
      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'مقارنة profiles:\n- ${a.name}: role $aRole، rating $aRating، ville $aCity، avis ${a.reviewCount}، logements $aListings\n- ${b.name}: role $bRole، rating $bRating، ville $bCity، avis ${b.reviewCount}، logements $bListings\nالأفضل حالياً: ${winner.name}.';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'Comparaison profiles:\n- ${a.name}: role $aRole, rating $aRating, ville $aCity, avis ${a.reviewCount}, logements $aListings\n- ${b.name}: role $bRole, rating $bRating, ville $bCity, avis ${b.reviewCount}, logements $bListings\nA7sen wa7ed tawa: ${winner.name}.';
      }
      return 'Comparaison des profils:\n- ${a.name}: rôle $aRole, rating $aRating, ville $aCity, avis ${a.reviewCount}, logements $aListings\n- ${b.name}: rôle $bRole, rating $bRating, ville $bCity, avis ${b.reviewCount}, logements $bListings\nMeilleur profil actuellement: ${winner.name}.';
    }
    if (matched.isEmpty) {
      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'سامحني، ما لقيتش profil بهذا الاسم حالياً.';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'Smahni, ma l9itech profile b hedha esm taw.';
      }
      return 'Désolé, je ne connais pas ce profil pour le moment.';
    }
    if (matched.length > 1) {
      _pendingProfileCandidates = matched
          .map((e) => e.name.trim())
          .where((e) => e.isNotEmpty)
          .take(5)
          .toList(growable: false);
      final names = matched.take(4).map((e) => e.name).join(', ');
      final numbered = _pendingProfileCandidates
          .asMap()
          .entries
          .map((e) => '${e.key + 1}) ${e.value}')
          .join(' | ');
      return language == AssistantUiLanguage.tunisianArabic
          ? 'لقيت أكثر من profile بنفس الاسم: $names. اختار رقم: $numbered'
          : language == AssistantUiLanguage.tunisianLatin
          ? 'L9it akther men profile b nafs el esm: $names. Ekhtar ra9em: $numbered'
          : 'J’ai trouvé plusieurs profils avec ce nom: $names. Choisis un numéro: $numbered';
    }
    _pendingProfileCandidates = const <String>[];
    final p = matched.first;
    final roleFr = p.isOwner ? 'propriétaire' : 'étudiante';
    final roleTn = p.isOwner ? 'owner/proprietaire' : 'etudiante/binome';
    final roleAr = p.isOwner ? 'owner (صاحب logement)' : 'طالبة/étudiante';
    final cityLabel = p.city.isEmpty ? '-' : p.city;
    final ratingLabel = p.rating?.toStringAsFixed(1) ?? '-';
    final coordinatesLabel = p.coordinates ?? '-';
    final confidenceLabel = p.confidenceLabel.isEmpty ? '-' : p.confidenceLabel;
    final noteLabel = p.note.isEmpty ? '-' : p.note;
    final advice = p.adviceText.isEmpty ? '-' : p.adviceText;
    final listingInfo = p.isOwner
        ? (p.listingCount > 0
            ? '${p.listingCount} logement(s)${p.listingCities.isNotEmpty ? ' (${p.listingCities.join(', ')})' : ''}'
            : '0 logement')
        : 'N/A';
    if (wantsShort && !wantsLong) {
      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'Profile ${p.name}: $roleAr, rating $ratingLabel، ville $cityLabel${p.isOwner ? '، logements $listingInfo' : ''}.';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'Profile ${p.name}: $roleTn, rating $ratingLabel, ville $cityLabel${p.isOwner ? ', logements $listingInfo' : ''}.';
      }
      return 'Profil ${p.name}: $roleFr, rating $ratingLabel, ville $cityLabel${p.isOwner ? ', logements $listingInfo' : ''}.';
    }
    if (language == AssistantUiLanguage.tunisianArabic) {
      return 'لقيت profile ${p.name}. الدور: $roleAr. rating: $ratingLabel، ville: $cityLabel، coordonnées: $coordinatesLabel، avis: ${p.reviewCount}، vérifié: ${p.verified ? "oui" : "non"}${p.isOwner ? '، logements: $listingInfo' : ''}، confidence: $confidenceLabel. رأيي: ${advice == "-" ? noteLabel : advice}.';
    }
    if (language == AssistantUiLanguage.tunisianLatin) {
      return 'L9it profile ${p.name}. Role: $roleTn. rating: $ratingLabel, ville: $cityLabel, coordonnees: $coordinatesLabel, avis: ${p.reviewCount}, vérifié: ${p.verified ? "oui" : "non"}${p.isOwner ? ', logements: $listingInfo' : ''}, confidence: $confidenceLabel. Rayi: ${advice == "-" ? noteLabel : advice}.';
    }
    return 'J’ai trouvé le profil ${p.name}. Rôle: $roleFr. Rating: $ratingLabel, ville: $cityLabel, coordonnées: $coordinatesLabel, avis: ${p.reviewCount}, vérifié: ${p.verified ? "oui" : "non"}${p.isOwner ? ', logements: $listingInfo' : ''}, confiance: $confidenceLabel. Mon avis: ${advice == "-" ? noteLabel : advice}.';
  }

  bool _looksLikeProfileQuery(String lower) {
    return _containsAny(lower, const [
      'chkoun',
      'chkoune',
      'shkoun',
      'who is',
      'qui est',
      'a3tini ma3loumet',
      'ma3loumet 3la',
      'info 3la',
      'profil',
      'profile',
      'pofile',
      'profle',
      'profille',
      'owner',
      'proprietaire',
      'propriétaire',
      'propritaire',
      'etudiant',
      'étudiant',
      'etudiante',
      'étudiante',
      'rayek',
      'raik',
      'avis',
      'donner ton avis',
      'donne ton avis',
      'a3tini rayek',
    ]);
  }

  String? _extractRequestedProfileRole(String lower) {
    final wantsOwner = _containsAny(lower, const [
      'owner',
      'proprietaire',
      'propriétaire',
      'malek',
      'صاحب الدار',
      'مالك',
    ]);
    final wantsStudent = _containsAny(lower, const [
      'etudiant',
      'étudiant',
      'etudiante',
      'étudiante',
      'student',
      'binome',
      'colocataire',
      'طالبة',
      'طالب',
    ]);
    if (wantsOwner && !wantsStudent) return 'owner';
    if (wantsStudent && !wantsOwner) return 'student';
    return null;
  }

  String? _extractProfileTargetName(String lower) {
    final stopWords = <String>{
      'chkoun',
      'chkoune',
      'shkoun',
      'who',
      'is',
      'qui',
      'est',
      'ma3loumet',
      'profil',
      'profile',
      'profle',
      'profille',
      'owner',
      'proprietaire',
      'propriétaire',
      'etudiant',
      'étudiant',
      'etudiante',
      'étudiante',
      'student',
      'avis',
      'avie',
      'donner',
      'donne',
      'donnez',
      'moi',
      'ana',
      'ena',
      'svp',
      'stp',
      'te',
      'plait',
      'ton',
      'sur',
      'rayek',
      'raik',
      'fi',
      'info',
      '3la',
      'a3tini',
      'شنوة',
      'رايك',
      'في',
      'تعرف',
    };
    final tokens = lower
        .split(RegExp(r'\s+'))
        .map((t) => t.trim())
        .where((t) => t.length >= 3 && !stopWords.contains(t))
        .toList(growable: false);
    if (tokens.isEmpty) return null;
    return tokens.take(4).join(' ');
  }

  bool _isSelfProfileQuery(String lower) {
    return _containsAny(lower, const [
      'mon profile',
      'mon profil',
      'my profile',
      'my profil',
      'profil mte3i',
      'profile mte3i',
      'profili',
      'profilei',
      'profile mta3i',
      'profil mta3i',
    ]);
  }

  bool _isPendingProfileDisambiguation() {
    if (_pendingProfileCandidates.isNotEmpty) return true;
    for (var i = _messages.length - 1; i >= 0; i--) {
      final msg = _messages[i];
      if (!msg.isAssistant) continue;
      if (msg.intent != 'profile_insight') continue;
      final lower = _normalize(msg.text);
      return lower.contains('plusieurs profils') ||
          lower.contains('tu peux preciser lequel') ||
          lower.contains('tnajem t7aded') ||
          lower.contains('profile بنفس الاسم');
    }
    return false;
  }

  bool _looksLikeProfileNameOnly(String lower) {
    if (lower.trim().isEmpty) return false;
    if (_looksLikeProfileQuery(lower)) return true;
    if (_containsAny(lower, _outOfScopeKeywords)) return false;
    final tokens = lower
        .split(RegExp(r'\s+'))
        .map((t) => t.trim())
        .where((t) => t.length >= 2)
        .toList(growable: false);
    if (tokens.isEmpty || tokens.length > 4) return false;
    final hasDigitsOnly = tokens.every((t) => RegExp(r'^\d+$').hasMatch(t));
    if (hasDigitsOnly) return false;
    return true;
  }

  String? _resolvePendingProfileCandidate(String lower) {
    if (_pendingProfileCandidates.isEmpty) return null;
    final text = lower.trim();
    if (text.isEmpty) return null;

    final asInt = int.tryParse(text);
    if (asInt != null && asInt >= 1 && asInt <= _pendingProfileCandidates.length) {
      return _pendingProfileCandidates[asInt - 1];
    }

    final firstDigit = RegExp(r'\b(\d+)\b').firstMatch(text);
    if (firstDigit != null) {
      final n = int.tryParse(firstDigit.group(1)!);
      if (n != null && n >= 1 && n <= _pendingProfileCandidates.length) {
        return _pendingProfileCandidates[n - 1];
      }
    }

    for (final candidate in _pendingProfileCandidates) {
      final nc = _normalize(candidate);
      if (nc.isEmpty) continue;
      if (text == nc || text.contains(nc) || nc.contains(text)) {
        return candidate;
      }
    }
    return null;
  }

  Future<_AssistantDeterministicReply?> _maybeBuildDeterministicBinomeResponse({
    required String rawInput,
    required String lower,
    required AssistantUiLanguage language,
  }) async {
    final binomeIntent = _detectBinomeIntent(lower);
    if (binomeIntent == AssistantBinomeIntent.none) return null;
    if (!_containsAny(lower, const ['binome', 'coloc', 'colocataire', 'roommate', 'compatible', 'm3aya'])) {
      return null;
    }

    AccountProfile profile;
    try {
      profile = await _fetchMyProfile();
    } catch (_) {
      if (binomeIntent == AssistantBinomeIntent.search || binomeIntent == AssistantBinomeIntent.best) {
        return null;
      }
      final msg = language == AssistantUiLanguage.tunisianArabic
          ? 'باش نحسب compatibilité binôme، كمّل بروفايلك أولاً (ville، budget، lifestyle).'
          : language == AssistantUiLanguage.tunisianLatin
          ? 'Bech n7seb compatibilité binome, kamel profil mte3ek lowel (ville, budget, lifestyle).'
          : 'Pour calculer la compatibilité binôme, complète ton profil d’abord (ville, budget, lifestyle).';
      return _AssistantDeterministicReply(intent: 'binome_profile_missing', text: msg);
    }

    final currentUser = _toBinomeUserFromProfile(profile);
    if (currentUser == null) {
      if (binomeIntent == AssistantBinomeIntent.search || binomeIntent == AssistantBinomeIntent.best) {
        return null;
      }
      final msg = language == AssistantUiLanguage.tunisianArabic
          ? 'باش نحسب compatibilité binôme، كمّل بروفايلك أولاً (ville، budget، lifestyle).'
          : language == AssistantUiLanguage.tunisianLatin
          ? 'Bech n7seb compatibilité binome, kamel profil mte3ek lowel (ville, budget, lifestyle).'
          : 'Pour calculer la compatibilité binôme, complète ton profil d’abord (ville, budget, lifestyle).';
      return _AssistantDeterministicReply(intent: 'binome_profile_missing', text: msg);
    }

    final candidates = _buildBinomeCandidatesFromMatches();
    if (candidates.isEmpty) {
      _debugBinomeTrace(rawInput, binomeIntent.name, currentUser.id, 0, null);
      if (binomeIntent == AssistantBinomeIntent.search || binomeIntent == AssistantBinomeIntent.best) {
        // No local candidates yet: let the normal API roommate flow fetch matches.
        return null;
      }
      final msg = language == AssistantUiLanguage.tunisianArabic
          ? 'ما لقيتش binômes متاحين حالياً. ابعث طلب binome جديد باش نولّي نقارن.'
          : language == AssistantUiLanguage.tunisianLatin
          ? 'Ma fama hata binome disponible tawa. ابعث requête binome jdida bech nwali n9aren.'
          : 'Aucun binôme disponible pour le moment. Lance une recherche binôme et je te propose les plus compatibles.';
      return _AssistantDeterministicReply(intent: 'binome_empty', text: msg);
    }

    final filtered = _applyBinomeQueryFilters(lower, currentUser, candidates);
    final top = _binomeMatchingService.getTopMatches(currentUser, filtered);
    final topScore = top.isNotEmpty ? top.first.result.totalScore : null;
    _debugBinomeTrace(rawInput, binomeIntent.name, currentUser.id, top.length, topScore);

    switch (binomeIntent) {
      case AssistantBinomeIntent.search:
      case AssistantBinomeIntent.best:
        if (top.isEmpty) {
          final msg = language == AssistantUiLanguage.tunisianArabic
              ? 'ما لقيتش binômes مطابقين للفلتر هذا.'
              : language == AssistantUiLanguage.tunisianLatin
              ? 'Ma l9itech binomes yotab9ou filtre hedha.'
              : 'Je n’ai trouvé aucun binôme qui correspond à ce filtre.';
          return _AssistantDeterministicReply(intent: 'binomeSearch', text: msg);
        }
        _lastSelectedRoommate = _findMatchByUserId((top.first.user.id as num?)?.toInt());
        return _AssistantDeterministicReply(
          intent: binomeIntent == AssistantBinomeIntent.best ? 'binomeBest' : 'binomeSearch',
          text: _formatTopBinomeMatches(top, language),
        );
      case AssistantBinomeIntent.why:
        final selected = _selectTargetCandidateForWhy(lower, top);
        if (selected == null) {
          final ask = language == AssistantUiLanguage.tunisianArabic
              ? 'على شكون تحب الشرح؟ عطيني اسم binome.'
              : language == AssistantUiLanguage.tunisianLatin
              ? '3la chkoun t7eb chra7? 3atini esm binome.'
              : 'Tu veux l’explication pour quel binôme ? Donne-moi son nom.';
          return _AssistantDeterministicReply(intent: 'binomeWhy', text: ask);
        }
        return _AssistantDeterministicReply(
          intent: 'binomeWhy',
          text: _formatWhyBinome(selected, language),
        );
      case AssistantBinomeIntent.compare:
        final persistedTop2 = _persistedTopRoommateMatches();
        if (persistedTop2.length >= 2) {
          return _AssistantDeterministicReply(
            intent: 'binomeCompare',
            text: _formatCompareTopRoommatesFromApi(persistedTop2, language),
          );
        }
        if (top.length < 2) {
          final msg = language == AssistantUiLanguage.tunisianArabic
              ? 'ما فماش برشة binômes باش نقارن. ابعثلي بحث binome أول.'
              : language == AssistantUiLanguage.tunisianLatin
              ? 'Ma fama ch barcha binomes bech n9aren. ابعثli recherche binome lowel.'
              : 'Pas assez de binômes pour comparer. Lance d’abord une recherche binôme.';
          return _AssistantDeterministicReply(intent: 'binomeCompare', text: msg);
        }
        return _AssistantDeterministicReply(
          intent: 'binomeCompare',
          text: _formatCompareBinomes(_selectCandidatesForCompare(lower, top), language),
        );
      case AssistantBinomeIntent.none:
        return null;
    }
  }

  List<AssistantApiMatch> _persistedTopRoommateMatches() {
    final source = _lastRoommateResults.isNotEmpty
        ? _lastRoommateResults
        : _matches;
    if (source.length < 2) return const <AssistantApiMatch>[];
    final sorted = List<AssistantApiMatch>.from(source)
      ..sort(
        (a, b) => (b.roommateMatchScore ?? b.score).compareTo(
          a.roommateMatchScore ?? a.score,
        ),
      );
    return sorted.take(2).toList(growable: false);
  }

  String _formatCompareTopRoommatesFromApi(
    List<AssistantApiMatch> top2,
    AssistantUiLanguage language,
  ) {
    final a = top2[0];
    final b = top2[1];
    final aScore = a.roommateMatchScore ?? a.score;
    final bScore = b.roommateMatchScore ?? b.score;
    final winner = aScore >= bScore ? a : b;
    final winnerScore = aScore >= bScore ? aScore : bScore;
    return 'Comparaison binômes:\n'
        '- ${a.name}: $aScore% (${a.city}${a.budget != null ? ', ${a.budget}dt' : ''})\n'
        '- ${b.name}: $bScore% (${b.city}${b.budget != null ? ', ${b.budget}dt' : ''})\n'
        'Meilleur match actuel: ${winner.name} ($winnerScore%).';
  }

  AssistantBinomeIntent _detectBinomeIntent(String lower) {
    final hasBinomeKeyword = _containsAny(lower, const [
      'binome', 'coloc', 'colocataire', 'roommate', 'compatible', 'm3aya',
    ]);
    if (!hasBinomeKeyword) return AssistantBinomeIntent.none;
    if (_containsAny(lower, const ['compare', '9aren', 'n9aren'])) {
      return AssistantBinomeIntent.compare;
    }
    if ((_containsAny(lower, const ['3lech', 'pourquoi', 'why'])) &&
        _containsAny(lower, const ['compatible', 'binome', 'hedha', 'hetha'])) {
      return AssistantBinomeIntent.why;
    }
    if (_containsAny(lower, const ['anehi', '5ir', 'best', 'meilleur'])) {
      return AssistantBinomeIntent.best;
    }
    if (_containsAny(lower, const ['chkon', 'n7eb', 'cherche', 'proche budget', 'nafs ville'])) {
      return AssistantBinomeIntent.search;
    }
    return AssistantBinomeIntent.none;
  }

  BinomeUser? _toBinomeUserFromProfile(AccountProfile profile) {
    final city = profile.preferredLocation ?? profile.address;
    final budget = profile.budget?.toInt();
    if ((city == null || city.trim().isEmpty) && budget == null && profile.preferenceLifestyle == null) {
      return null;
    }
    return BinomeUser(
      id: profile.id,
      city: city,
      minBudget: budget,
      maxBudget: budget == null ? null : budget + 150,
      lifestyle: _normalizeLifestyle(profile.preferenceLifestyle),
      sleepSchedule: _extractPreferenceToken(profile.roommatePreference, const ['early', 'late', 'flexible']),
      cleanlinessLevel: _normalizeCleanliness(profile.roommatePreference),
      smoking: profile.preferenceSmoker == null ? null : (profile.preferenceSmoker! ? 'yes' : 'no'),
      pets: _extractPreferenceToken(profile.roommatePreference, const ['yes', 'no']),
      gender: profile.preferenceGender,
    );
  }

  List<BinomeUser> _buildBinomeCandidatesFromMatches() {
    final source = _lastRoommateResults.isNotEmpty
        ? _lastRoommateResults
        : _matches;
    return source
        .map(
          (m) => BinomeUser(
            id: m.userId,
            city: m.city,
            minBudget: m.budget,
            maxBudget: m.budget == null ? null : m.budget! + 150,
            lifestyle: _extractLifestyleFromMatch(m),
            sleepSchedule: _extractPreferenceToken('${m.reason} ${m.matchedCriteria.join(' ')}', const ['early', 'late', 'flexible']),
            cleanlinessLevel: _normalizeCleanliness('${m.reason} ${m.matchedCriteria.join(' ')}'),
            smoking: _extractSmokingFromMatch(m),
            pets: _extractPetsFromMatch(m),
          ),
        )
        .toList(growable: false);
  }

  List<BinomeUser> _applyBinomeQueryFilters(String lower, BinomeUser currentUser, List<BinomeUser> users) {
    var out = users;
    if (_containsAny(lower, const ['nafs ville', 'meme ville', 'same city'])) {
      final city = currentUser.city?.trim().toLowerCase();
      if (city != null && city.isNotEmpty) {
        out = out.where((u) => u.city?.trim().toLowerCase() == city).toList(growable: false);
      }
    }
    if (_containsAny(lower, const ['proche budget', 'budgeti', 'budget'])) {
      final budget = currentUser.minBudget;
      if (budget != null) {
        out = out.where((u) => u.minBudget != null && (u.minBudget! - budget).abs() <= 150).toList(growable: false);
      }
    }
    return out;
  }

  AssistantApiMatch? _findMatchByUserId(int? id) {
    if (id == null) return null;
    final source = _lastRoommateResults.isNotEmpty
        ? _lastRoommateResults
        : _matches;
    for (final item in source) {
      if (item.userId == id) return item;
    }
    return null;
  }

  BinomeScoredUser? _selectTargetCandidateForWhy(String lower, List<BinomeScoredUser> top) {
    for (final item in top) {
      final source = _findMatchByUserId((item.user.id as num?)?.toInt());
      final name = source?.name ?? '';
      final token = _normalize(name);
      if (token.isNotEmpty && lower.contains(token)) return item;
    }
    if (top.length == 1) return top.first;
    if (_lastSelectedRoommate == null) return null;
    for (final item in top) {
      if ((item.user.id as num?)?.toInt() == _lastSelectedRoommate!.userId) {
        return item;
      }
    }
    return null;
  }

  List<BinomeScoredUser> _selectCandidatesForCompare(String lower, List<BinomeScoredUser> top) {
    final picked = <BinomeScoredUser>[];
    for (final item in top) {
      final source = _findMatchByUserId((item.user.id as num?)?.toInt());
      final name = source?.name ?? '';
      final token = _normalize(name);
      if (token.isNotEmpty && lower.contains(token)) {
        picked.add(item);
      }
    }
    if (picked.length >= 2) return picked.take(3).toList(growable: false);
    return top.take(3).toList(growable: false);
  }

  String _formatTopBinomeMatches(List<BinomeScoredUser> top, AssistantUiLanguage language) {
    final lines = <String>[
      language == AssistantUiLanguage.french
          ? 'Voici les binômes les plus compatibles avec toi:'
          : language == AssistantUiLanguage.tunisianLatin
          ? 'Hedhom akther binomes compatibles m3ak:'
          : 'هاذم أكثر binômes compatible معاك:',
    ];
    final cap = top.length > 5 ? 5 : top.length;
    for (var i = 0; i < cap; i++) {
      final item = top[i];
      final source = _findMatchByUserId((item.user.id as num?)?.toInt());
      final name = source?.name ?? 'Binome ${item.user.id}';
      final reasons = item.result.reasons.take(3).join(', ');
      final warning = item.result.warnings.isNotEmpty ? item.result.warnings.first : null;
      lines.add('${i + 1}. $name — ${item.result.totalScore}% ${item.result.compatibilityLabel}');
      lines.add('Raisons: ${reasons.isEmpty ? "Compatibilité générale" : reasons}');
      if (warning != null) lines.add('Attention: $warning');
    }
    return lines.join('\n');
  }

  String _formatWhyBinome(BinomeScoredUser item, AssistantUiLanguage language) {
    final source = _findMatchByUserId((item.user.id as num?)?.toInt());
    final name = source?.name ?? 'ce binôme';
    final b = item.result.breakdown;
    final lines = <String>[
      language == AssistantUiLanguage.french
          ? 'Pourquoi $name est compatible:'
          : language == AssistantUiLanguage.tunisianLatin
          ? '3lech $name compatible m3ak:'
          : 'علاش $name compatible معاك:',
      'city +${b.city}',
      'budget +${b.budget}',
      'lifestyle +${b.lifestyle}',
      'cleanliness +${b.cleanliness}',
      'sleep +${b.sleep}',
      'rules +${b.rules}',
      'Total: ${item.result.totalScore}% (${item.result.compatibilityLabel})',
    ];
    if (item.result.warnings.isNotEmpty) {
      lines.add('Warnings: ${item.result.warnings.join(', ')}');
    }
    return lines.join('\n');
  }

  String _formatCompareBinomes(List<BinomeScoredUser> items, AssistantUiLanguage language) {
    if (items.isEmpty) return '';
    final sorted = List<BinomeScoredUser>.from(items)
      ..sort((a, b) => b.result.totalScore.compareTo(a.result.totalScore));
    final winner = sorted.first;
    final winnerMatch = _findMatchByUserId((winner.user.id as num?)?.toInt());
    final title = language == AssistantUiLanguage.french
        ? 'Comparaison des binômes:'
        : language == AssistantUiLanguage.tunisianLatin
        ? 'Comparaison binomes:'
        : 'مقارنة binômes:';
    final lines = <String>[title];
    for (final item in sorted) {
      final source = _findMatchByUserId((item.user.id as num?)?.toInt());
      final name = source?.name ?? 'Binome ${item.user.id}';
      lines.add('- $name: ${item.result.totalScore}% (${item.result.compatibilityLabel})');
    }
    lines.add(
      language == AssistantUiLanguage.french
          ? 'Le meilleur choix est ${winnerMatch?.name ?? "ce binôme"} (${winner.result.totalScore}%) grâce à: ${winner.result.reasons.take(3).join(', ')}.'
          : language == AssistantUiLanguage.tunisianLatin
          ? 'A7sen choix howa ${winnerMatch?.name ?? "hedha"} (${winner.result.totalScore}%) khater: ${winner.result.reasons.take(3).join(', ')}.'
          : 'أفضل اختيار هو ${winnerMatch?.name ?? "هذا"} (${winner.result.totalScore}%) خاطر: ${winner.result.reasons.take(3).join(', ')}.',
    );
    return lines.join('\n');
  }

  String? _normalizeLifestyle(String? value) {
    final lower = _normalize(value ?? '');
    if (lower.contains('calm') || lower.contains('calme')) return 'calm';
    if (lower.contains('social')) return 'social';
    if (lower.contains('mixed') || lower.contains('mixte')) return 'mixed';
    return null;
  }

  String? _normalizeCleanliness(String? value) {
    final lower = _normalize(value ?? '');
    if (lower.contains('high') || lower.contains('clean') || lower.contains('propre')) return 'high';
    if (lower.contains('medium') || lower.contains('moy')) return 'medium';
    if (lower.contains('low')) return 'low';
    return null;
  }

  String? _extractLifestyleFromMatch(AssistantApiMatch match) {
    final blob = '${match.reason} ${match.matchedCriteria.join(' ')}';
    return _normalizeLifestyle(blob);
  }

  String? _extractSmokingFromMatch(AssistantApiMatch match) {
    final blob = _normalize('${match.reason} ${match.matchedCriteria.join(' ')} ${match.missingCriteria.join(' ')}');
    if (blob.contains('non fumeur') || blob.contains('no smoking')) return 'no';
    if (blob.contains('fumeur') || blob.contains('smoker')) return 'yes';
    return null;
  }

  String? _extractPetsFromMatch(AssistantApiMatch match) {
    final blob = _normalize('${match.reason} ${match.matchedCriteria.join(' ')} ${match.missingCriteria.join(' ')}');
    if (blob.contains('pas d animaux') || blob.contains('no pets')) return 'no';
    if (blob.contains('animaux') || blob.contains('pets')) return 'yes';
    return null;
  }

  String? _extractPreferenceToken(String? value, List<String> allowed) {
    final lower = _normalize(value ?? '');
    for (final token in allowed) {
      if (lower.contains(token)) return token;
    }
    return null;
  }

  void _debugBinomeTrace(String rawInput, String intent, dynamic currentUserId, int matchesCount, int? topScore) {
    debugPrint('RAW_INPUT: $rawInput');
    debugPrint('INTENT: $intent');
    debugPrint('CURRENT_USER_ID: $currentUserId');
    debugPrint('MATCHES_COUNT: $matchesCount');
    debugPrint('TOP_MATCH_SCORE: ${topScore ?? "-"}');
  }

  String? _maybeBuildDecisionHelp(
    String lower,
    AssistantUiLanguage language,
  ) {
    final profileIntent = _containsAny(lower, const [
      'profil',
      'profile',
      'owner',
      'proprietaire',
      'propriétaire',
      'etudiant',
      'étudiant',
      'etudiante',
      'étudiante',
    ]);
    if (profileIntent) return null;

    final asksDecision = _containsAny(lower, const [
      'شنوة رايك',
      'هل تنصحني',
      'nchoufou behi',
      'why',
      'pourquoi',
      '3lech',
      'anehi 5ir',
      'bech tansa7ni',
      'tansa7ni',
      'lequel est mieux',
      'lequel choisir',
      'ton avis',
      'تنصحني',
      'why did you choose',
    ]);
    if (!asksDecision) return null;

    if (_lastLogementResults.isEmpty && _lastRoommateResults.isEmpty) {
      return language == AssistantUiLanguage.tunisianArabic
          ? 'باش ننصحك مليح، ابعثلي الlogement ولا الbinome اللي تحبني نقيّمو.'
          : language == AssistantUiLanguage.tunisianLatin
          ? 'Bech nansa7ek mli7, ab3athli logement wala binome eli t7eb na9يمه.'
          : 'Pour te conseiller correctement, envoie-moi le logement ou le binôme que tu veux évaluer.';
    }

    if (_lastRecommendationResults.isNotEmpty) {
      if (lower.contains('anehi') || lower.contains('lequel est mieux') || lower.contains('lequel')) {
        final top = _lastRecommendationResults.take(2).toList();
        final first = top.isNotEmpty ? top[0] : _lastRecommendationResults.first;
        final second = top.length > 1 ? top[1] : null;
        final firstMissing = first.missingFilters.join(', ');
        final secondMissing = second?.missingFilters.join(', ') ?? '';
        final firstScore = first.globalScore?.round() ?? first.filterMatchScore;
        final secondScore = second?.globalScore?.round() ?? second?.filterMatchScore ?? 0;
        if (language == AssistantUiLanguage.tunisianArabic) {
          return second == null
              ? 'النتيجة هاذي الأفضل حالياً (score $firstScore) وقريبة من budget متاعك. الناقص: ${firstMissing.isEmpty ? "ما فماش" : firstMissing}.'
              : 'الاختيار الأول أحسن (score $firstScore مقابل $secondScore) وأقرب للbudget. الأول ناقصه: ${firstMissing.isEmpty ? "ما فماش" : firstMissing}، والثاني ناقصه: ${secondMissing.isEmpty ? "ما فماش" : secondMissing}.';
        }
        if (language == AssistantUiLanguage.tunisianLatin) {
          return second == null
              ? 'El choix hedha howa l a7sen tawa (score $firstScore) w y9areb l budget mte3ek. Na9sou: ${firstMissing.isEmpty ? "ma fama chay" : firstMissing}.'
              : 'El choix louel a7sen (score $firstScore vs $secondScore) w y9areb l budget mte3ek. Louel na9sou: ${firstMissing.isEmpty ? "ma fama chay" : firstMissing}، w thenia na9sou: ${secondMissing.isEmpty ? "ma fama chay" : secondMissing}.';
        }
        return second == null
            ? 'Ce logement semble le meilleur actuellement (score $firstScore) et proche de ton budget. Manques: ${firstMissing.isEmpty ? "aucun notable" : firstMissing}.'
            : 'Le 1er choix est meilleur (score $firstScore vs $secondScore) et plus proche du budget. Manques: 1er=${firstMissing.isEmpty ? "aucun notable" : firstMissing}, 2e=${secondMissing.isEmpty ? "aucun notable" : secondMissing}.';
      }
      final rec = _lastRecommendationResults.first;
      final p = rec.property;
      final hasWifi = _containsAny(_normalize(p.facilities.join(' ')), const ['wifi']);
      final hasParking = _containsAny(_normalize(p.facilities.join(' ')), const ['parking']);
      final nearCampus = (p.campusDistanceKm ?? 99) <= 3;
      final score = rec.globalScore?.round() ?? rec.filterMatchScore;
      final missing = rec.missingFilters.join(', ');
      final bits = <String>[
        if (hasWifi) 'WIFI',
        if (hasParking) 'Parking',
        if (nearCampus) 'proche fac',
      ];
      final features = bits.isEmpty ? 'critères de base' : bits.join(', ');
      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'حسب المعطيات، هذا الاختيار مناسب (score $score): فيه $features${missing.isNotEmpty ? "، وناقص: $missing" : ""}. قبل القرار، اسأل على charges و contrat.';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'Hasb el ma3tiyet, choix hedha behi (score $score): fih $features${missing.isNotEmpty ? ", ama na9sou: $missing" : ""}. 9bal ma ta9rar, es2el 3al charges w contrat.';
      }
      return 'Selon les infos visibles, ce choix est pertinent (score $score): $features${missing.isNotEmpty ? ", mais il manque $missing" : ""}. Avant de décider, vérifie charges et contrat.';
    }

    if (language == AssistantUiLanguage.tunisianArabic) {
      return 'حسب المعطيات الظاهرة، الاختيار هذا مقبول. قبل القرار النهائي، تأكد من budget، règles و disponibilité.';
    }
    if (language == AssistantUiLanguage.tunisianLatin) {
      return 'Hasb el ma3tiyet الظاهرة, choix hedha ma9boul. 9bal decision finale, thabet budget, règles w disponibilité.';
    }
    return 'Selon les données visibles, ce profil semble cohérent. Vérifie budget, règles et disponibilité avant décision.';
  }

  Future<String?> _maybeBuildDecisionHelpEnhanced(
    String lower,
    AssistantUiLanguage language,
  ) async {
    final fallback = _maybeBuildDecisionHelp(lower, language);
    if (fallback == null) return null;
    final ai = await _geminiAssistantService.generateAdvice(
      userMessage: lower,
      responseStyle: _toGeminiStyle(language),
      lastLogementResults: _lastRecommendationResults,
      lastRoommateResults: _lastRoommateResults,
    );
    return (ai == null || ai.trim().isEmpty) ? fallback : ai.trim();
  }

  GeminiResponseStyle _toGeminiStyle(AssistantUiLanguage language) {
    switch (language) {
      case AssistantUiLanguage.tunisianArabic:
        return GeminiResponseStyle.tunisianArabic;
      case AssistantUiLanguage.tunisianLatin:
        return GeminiResponseStyle.tunisianLatin;
      case AssistantUiLanguage.french:
        return GeminiResponseStyle.french;
    }
  }

  String _scopeLimitedReply(AssistantUiLanguage language) {
    if (language == AssistantUiLanguage.tunisianLatin &&
        _lastDetectedLanguage == AssistantLanguage.mixed) {
      return 'Hedha sou2el 5arej 3la domaine mte3 l’app. Ena application logement bark: najem n3awnek tal9a dar, binome, budget wela proximité lel fac.';
    }
    if (language == AssistantUiLanguage.tunisianArabic) {
      return 'السؤال هذا خارج مجال التطبيق. أنا تطبيق logement: نجم نعاونك تلقى دار، binome، ولا logement قريب للفاك حسب budget والمدينة.';
    }
    if (language == AssistantUiLanguage.tunisianLatin) {
      return 'Hedha sou2el 5arej 3la domaine mte3i. Ena appli logement: n3awnek tal9a dar, binome, wela logement 9rib lel fac hasb budget w ville.';
    }
    return 'Cette question est hors du domaine de l’application. Je suis une app logement: je t’aide a trouver logement, binome et distance par rapport a la fac.';
  }

  String? _displayFirstName() {
    final profile = _lastKnownProfile;
    if (profile != null) {
      final full = profile.displayName.trim();
      if (full.isNotEmpty) {
        final parts = full.split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
        if (parts.isNotEmpty) return parts.first;
      }
      final username = profile.username?.trim() ?? '';
      if (username.isNotEmpty) return username;
    }
    return null;
  }

  String _ambiguousHousingClarification(
    AssistantUiLanguage language,
    String lower,
  ) {
    final budgetFocused = RegExp(r'\bbudget\b').hasMatch(lower) ||
        RegExp(r'(\d{2,4})\s*(dt|tnd|dinar)?').hasMatch(lower);
    if (budgetFocused) {
      if (language == AssistantUiLanguage.tunisianArabic) {
        return 'Budget هذا للـ logement؟ وفي أي ville تحب؟';
      }
      if (language == AssistantUiLanguage.tunisianLatin) {
        return 'Budget hedha lel logement? W fi ay ville t7eb?';
      }
      return 'Ce budget est pour le logement ? Et dans quelle ville ?';
    }
    if (language == AssistantUiLanguage.tunisianArabic) {
      return 'تحب logement قريب fac؟ وفي أي ville؟';
    }
    if (language == AssistantUiLanguage.tunisianLatin) {
      return 'T7eb logement proche fac? W fi ay ville?';
    }
    return 'Tu veux un logement proche de la fac ? Dans quelle ville ?';
  }

  bool _containsAny(String text, List<String> words) {
    return words.any((word) => text.contains(_normalize(word)));
  }

  static const List<String> _housingScopeKeywords = <String>[
    'logement',
    'maison',
    'dar',
    'appartement',
    'studio',
    'foyer',
    'chambre',
    's+1',
    's+2',
    'louer',
    'location',
    'loyer',
    'rent',
    'residence',
    'residence universitaire',
    'proprietaire',
    'annonce',
    'disponibilite',
    'visite',
    'ville',
    'quartier',
    'adresse',
    'localisation',
    'proche universite',
    'jendouba',
    'kef',
    'siliana',
    'tunis',
    'sousse',
    'sfax',
    'prix',
    'distance',
    'disponible',
    'reservation',
    'reserver',
    'booking',
    'bail',
    'contrat',
    'agent immobilier',
    'agence',
    'profil',
    'profile',
    'owner',
    'proprietaire',
    'propriétaire',
    'etudiant',
    'étudiant',
    'etudiante',
    'étudiante',
    'rayek',
    'raik',
    'avis',
  ];

  static const List<String> _colocationScopeKeywords = <String>[
    'colocation',
    'coloc',
    'colocataire',
    'binome',
    'roommate',
    'co-roommate',
    'partager',
    'partage',
    'shared room',
    'chambre partagee',
    'compatible',
    'preference',
    'non fumeur',
    'pas d animaux',
    'heures calmes',
    'mixte',
    'fumeur',
    'non fumeuse',
    'compatible budget',
    'شريك سكن',
  ];

  static const List<String> _housingFilterKeywords = <String>[
    'wifi',
    'internet',
    'parking',
    'clim',
    'climatiseur',
    'climatisation',
    'chauffage',
    'meuble',
    'balcon',
    'ascenseur',
    'cuisine equipee',
    'securite',
    'machine a laver',
    'budget',
    'dinar',
    'dt',
    'mois',
    'loyer',
    'proche fac',
    'campus',
  ];

  static const List<String> _outOfScopeKeywords = <String>[
    'manger',
    'nekel',
    'na9el',
    'restaurant',
    'acheter',
    'telephone',
    'ta9s',
    'meteo',
    'météo',
    'recette',
    'actualite',
    'actualité',
    'sport',
    'shopping',
    'transport',
    '9raya',
    'etudier',
    'study',
  ];

  void _safeNotify() {
    // Point unique de refresh UI + persistance, avec protection dispose.
    if (_isDisposed) return;
    _syncUserScopedState();
    notifyListeners();
    _scheduleHistoryPersistence();
    _scheduleRemoteHistoryPersistence();
  }

  void _scheduleHistoryPersistence() {
    // Debounce microtask pour éviter trop d'écritures local storage.
    if (_suspendHistoryPersistence) return;
    if (_historyPersistScheduled) return;
    _historyPersistScheduled = true;
    Future<void>.microtask(() async {
      _historyPersistScheduled = false;
      await _persistChatHistory();
    });
  }

  Future<void> _persistChatHistory() async {
    // Sauvegarde l'historique conversationnel scindé par utilisateur.
    try {
      _syncUserScopedState();
      final prefs = await SharedPreferences.getInstance();
      final payload = _messages
          .map(
            (message) => <String, dynamic>{
              'role': message.role.name,
              'text': message.text,
              'timestamp': message.timestamp.toIso8601String(),
              'intent': message.intent,
              'language': message.language.name,
              'feedback': message.feedback,
              'feedbackReason': message.feedbackReason,
              'recommendations': message.recommendations
                  .map(
                    (item) => <String, dynamic>{
                      'logementId': item.property.logementId,
                      'score': item.score,
                      'reasons': item.reasons,
                      'filterMatchScore': item.filterMatchScore,
                      'budgetMatchScore': item.budgetMatchScore,
                      'locationMatchScore': item.locationMatchScore,
                      'globalScore': item.globalScore,
                      'matchedFilters': item.matchedFilters,
                      'missingFilters': item.missingFilters,
                      'shortReason': item.shortReason,
                    },
                  )
                  .toList(),
              'matches': message.matches
                  .map(
                    (item) => <String, dynamic>{
                      'userId': item.userId,
                      'name': item.name,
                      'city': item.city,
                      'budget': item.budget,
                      'score': item.score,
                      'reason': item.reason,
                      'adviceStatus': item.adviceStatus,
                      'adviceText': item.adviceText,
                      'confidenceStatus': item.confidenceStatus,
                      'confidenceLabel': item.confidenceLabel,
                      'averageRating': item.averageRating,
                      'reviewsCount': item.reviewsCount,
                      'roommateMatchScore': item.roommateMatchScore,
                      'matchedCriteria': item.matchedCriteria,
                      'missingCriteria': item.missingCriteria,
                    },
                  )
                  .toList(),
            },
          )
          .toList();

      final chatHistoryKey = _chatHistoryKeyForUser(_activeUserKey);
      final chatSessionKey = _chatSessionKeyForUser(_activeUserKey);
      if (payload.isEmpty) {
        await prefs.remove(chatHistoryKey);
        await prefs.remove(chatSessionKey);
        return;
      }

      await prefs.setString(chatHistoryKey, jsonEncode(payload));
      await prefs.setString(chatSessionKey, _sessionId);
      debugPrint(
        'ASSISTANT HISTORY SAVED: ${payload.length} messages for user: $_activeUserKey',
      );
    } catch (_) {}
  }

  void _scheduleRemoteHistoryPersistence() {
    if (_suspendHistoryPersistence) return;
    if (_remoteHistoryPersistScheduled) return;
    _remoteHistoryPersistScheduled = true;
    Future<void>.microtask(() async {
      _remoteHistoryPersistScheduled = false;
      await _persistRemoteChatHistory();
    });
  }

  Future<void> _persistRemoteChatHistory() async {
    if (_messages.isEmpty) return;

    final pending = <Map<String, dynamic>>[];
    final pendingKeys = <String>[];

    for (var i = 0; i < _messages.length; i++) {
      final message = _messages[i];
      final text = message.text.trim();
      if (text.isEmpty) continue;

      final key = _remoteMessageKey(i, message);
      if (_remoteSyncedMessageKeys.contains(key)) continue;

      pending.add({
        'clientMessageKey': key,
        'interactionId': _interactionIdForMessageAt(i),
        'role': message.role.name,
        'text': text,
        'timestamp': message.timestamp.toIso8601String(),
        'intent': message.intent,
        'responseStyle': message.language.name,
        'metadata': {
          'hasRecommendations': message.recommendations.isNotEmpty,
          'hasMatches': message.matches.isNotEmpty,
          'recommendationIds': message.recommendations
              .map((item) => item.property.logementId)
              .toList(growable: false),
          'matchUserIds': message.matches
              .map((item) => item.userId)
              .toList(growable: false),
          if (message.feedback != null) 'feedback': message.feedback,
          if (message.feedbackReason != null)
            'feedbackReason': message.feedbackReason,
        },
      });
      pendingKeys.add(key);
    }

    if (pending.isEmpty) return;

    try {
      debugPrint(
        'ASSISTANT REMOTE HISTORY SYNC START: ${pending.length} messages',
      );
      await _apiService.syncMessages(pending, sessionId: _sessionId);
      _remoteSyncedMessageKeys.addAll(pendingKeys);
      debugPrint('ASSISTANT REMOTE HISTORY SAVED: ${pending.length} messages');
    } catch (error) {
      debugPrint('ASSISTANT REMOTE HISTORY FAILED: $error');
      // Retry naturally on the next state change.
    }
  }

  String _remoteMessageKey(int index, AssistantChatMessage message) {
    return [
      _activeUserKey,
      _sessionId,
      index,
      message.role.name,
      message.timestamp.toIso8601String(),
    ].join('|');
  }

  String _interactionIdForMessageAt(int index) {
    for (var i = index; i >= 0; i--) {
      if (_messages[i].role == AssistantMessageRole.user) {
        return '$_sessionId-interaction-$i';
      }
    }
    return '$_sessionId-system-$index';
  }

  Future<void> _restoreChatHistory() async {
    // Recharge historique user + compatibilité anciennes clés (legacy).
    try {
      final prefs = await SharedPreferences.getInstance();
      final chatHistoryKey = _chatHistoryKeyForUser(_activeUserKey);
      final chatSessionKey = _chatSessionKeyForUser(_activeUserKey);
      final raw =
          prefs.getString(chatHistoryKey) ??
          (_activeUserKey == 'guest' ? prefs.getString(_legacyChatHistoryKey) : null);
      final restoredSessionId =
          prefs.getString(chatSessionKey) ??
          (_activeUserKey == 'guest' ? prefs.getString(_legacyChatSessionKey) : null);
      if (raw == null || raw.trim().isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! List) return;

      final byLogementId = <int, Property>{
        for (final property in _properties) property.logementId: property,
      };

      final restoredMessages = <AssistantChatMessage>[];
      final restoredResults = <Property>[];
      final restoredMatches = <AssistantApiMatch>[];

      for (final entry in decoded.whereType<Map>()) {
        final map = Map<String, dynamic>.from(entry);
        final text = map['text']?.toString().trim() ?? '';
        if (text.isEmpty) continue;
        final timestampRaw = map['timestamp']?.toString();
        final timestamp = DateTime.tryParse(timestampRaw ?? '') ?? DateTime.now();

        final recommendations = <AssistantRecommendation>[];
        final rawRecommendations = map['recommendations'];
        if (rawRecommendations is List) {
          for (final rec in rawRecommendations.whereType<Map>()) {
            final recMap = Map<String, dynamic>.from(rec);
            final logementId = (recMap['logementId'] as num?)?.toInt();
            if (logementId == null) continue;
            final property = byLogementId[logementId];
            if (property == null) continue;
            final score = (recMap['score'] as num?)?.toDouble() ?? 0;
            final reasons = (recMap['reasons'] is List)
                ? (recMap['reasons'] as List)
                    .map((e) => e?.toString().trim() ?? '')
                    .where((e) => e.isNotEmpty)
                    .toList()
                : const <String>[];
            final matchedFilters = (recMap['matchedFilters'] is List)
                ? (recMap['matchedFilters'] as List)
                    .map((e) => e?.toString().trim() ?? '')
                    .where((e) => e.isNotEmpty)
                    .toList()
                : const <String>[];
            final missingFilters = (recMap['missingFilters'] is List)
                ? (recMap['missingFilters'] as List)
                    .map((e) => e?.toString().trim() ?? '')
                    .where((e) => e.isNotEmpty)
                    .toList()
                : const <String>[];
            recommendations.add(
              AssistantRecommendation(
                property: property,
                score: score,
                reasons: reasons.isEmpty
                    ? const ['pertinent pour ton profil']
                    : reasons,
                filterMatchScore:
                    (recMap['filterMatchScore'] as num?)?.toInt() ?? 0,
                budgetMatchScore: (recMap['budgetMatchScore'] as num?)?.toInt(),
                locationMatchScore: (recMap['locationMatchScore'] as num?)?.toInt(),
                globalScore: (recMap['globalScore'] as num?)?.toDouble(),
                matchedFilters: matchedFilters,
                missingFilters: missingFilters,
                shortReason: recMap['shortReason']?.toString(),
              ),
            );
          }
        }

        final matches = <AssistantApiMatch>[];
        final rawMatches = map['matches'];
        if (rawMatches is List) {
          for (final m in rawMatches.whereType<Map>()) {
            final mm = Map<String, dynamic>.from(m);
            final userId = (mm['userId'] as num?)?.toInt();
            if (userId == null) continue;
            matches.add(
              AssistantApiMatch(
                userId: userId,
                name: mm['name']?.toString() ?? '',
                city: mm['city']?.toString() ?? '',
                budget: (mm['budget'] as num?)?.toInt(),
                score: (mm['score'] as num?)?.toInt() ?? 0,
                reason: mm['reason']?.toString() ?? '',
                adviceStatus: mm['adviceStatus']?.toString() ?? '',
                adviceText: mm['adviceText']?.toString() ?? '',
                confidenceStatus: mm['confidenceStatus']?.toString() ?? '',
                confidenceLabel: mm['confidenceLabel']?.toString() ?? '',
                averageRating: (mm['averageRating'] as num?)?.toDouble(),
                reviewsCount: (mm['reviewsCount'] as num?)?.toInt() ?? 0,
                roommateMatchScore:
                    (mm['roommateMatchScore'] as num?)?.toInt(),
                matchedCriteria: (mm['matchedCriteria'] is List)
                    ? (mm['matchedCriteria'] as List)
                        .map((e) => e?.toString().trim() ?? '')
                        .where((e) => e.isNotEmpty)
                        .toList()
                    : const [],
                missingCriteria: (mm['missingCriteria'] is List)
                    ? (mm['missingCriteria'] as List)
                        .map((e) => e?.toString().trim() ?? '')
                        .where((e) => e.isNotEmpty)
                        .toList()
                    : const [],
              ),
            );
          }
        }

        final roleText = map['role']?.toString() ?? 'assistant';
        final role = roleText == 'user'
            ? AssistantMessageRole.user
            : AssistantMessageRole.assistant;
        final intent = map['intent']?.toString() ?? 'general';
        final languageText = map['language']?.toString() ?? 'french';
        final language = languageText == 'tunisianArabic'
            ? AssistantUiLanguage.tunisianArabic
            : languageText == 'tunisianLatin'
            ? AssistantUiLanguage.tunisianLatin
            : AssistantUiLanguage.french;
        final feedback = map['feedback'] is bool ? map['feedback'] as bool : null;
        final feedbackReason = map['feedbackReason']?.toString();

        restoredMessages.add(
          AssistantChatMessage(
            role: role,
            text: text,
            timestamp: timestamp,
            intent: intent,
            recommendations: recommendations,
            matches: matches,
            language: language,
            feedback: feedback,
            feedbackReason: feedbackReason,
          ),
        );

        if (recommendations.isNotEmpty) {
          restoredResults
            ..clear()
            ..addAll(recommendations.map((item) => item.property));
        }
        if (matches.isNotEmpty) {
          restoredMatches
            ..clear()
            ..addAll(matches);
        }
      }

      if (restoredMessages.isEmpty) return;
      _messages
        ..clear()
        ..addAll(restoredMessages);
      _lastResults
        ..clear()
        ..addAll(restoredResults);
      _lastRecommendationResults.clear();
      _matches
        ..clear()
        ..addAll(restoredMatches);
      if (restoredSessionId != null && restoredSessionId.trim().isNotEmpty) {
        _sessionId = restoredSessionId.trim();
      }
      _syncUserScopedState();
      debugPrint(
        'ASSISTANT HISTORY LOADED: ${restoredMessages.length} messages',
      );
      debugPrint('Loaded messages for user: $_activeUserKey');
    } catch (_) {}
  }

  Future<void> _clearChatHistoryStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_chatHistoryKeyForUser(_activeUserKey));
      await prefs.remove(_chatSessionKeyForUser(_activeUserKey));
      if (_activeUserKey == 'guest') {
        await prefs.remove(_legacyChatHistoryKey);
        await prefs.remove(_legacyChatSessionKey);
      }
    } catch (_) {}
  }

  Future<String> _resolveCurrentUserKey() async {
    try {
      final session = await _getSavedSessionUseCase();
      final userId = session?.userId;
      if (userId != null && userId > 0) {
        return userId.toString();
      }
    } catch (_) {}
    return 'guest';
  }

  void _switchToUser(String userKey) {
    // Bascule le contexte conversation vers un autre utilisateur.
    _activeUserKey = userKey;
    _messages
      ..clear()
      ..addAll(_userMessages[userKey] ?? const <AssistantChatMessage>[]);
    _matches
      ..clear()
      ..addAll(_userMatches[userKey] ?? const <AssistantApiMatch>[]);
    _lastResults.clear();
    _cancelBookingOptions.clear();
    _pendingBookingLogementId = null;
    _pendingBookingDateIso = null;
    _pendingBookingStayMonths = null;
    _pendingCancelReservationId = null;
    _pendingCancelTitle = null;
    _pendingFeedbackActionCommand = null;
    _pendingFeedbackActionLabel = null;
    _pendingProfileCandidates = const <String>[];
    _errorMessage = null;
    _sessionId = _newSessionId();
    _remoteSyncedMessageKeys.clear();
  }

  void _syncUserScopedState() {
    _userMessages[_activeUserKey] = List<AssistantChatMessage>.from(_messages);
    _userMatches[_activeUserKey] = List<AssistantApiMatch>.from(_matches);
  }

  String _chatHistoryKeyForUser(String userKey) => 'assistant_history_$userKey';

  String _chatSessionKeyForUser(String userKey) =>
      'assistant_session_$userKey';

  static String _newSessionId() {
    final random = Random();
    final suffix = List.generate(6, (_) => random.nextInt(10)).join();
    return 'assistant-${DateTime.now().millisecondsSinceEpoch}-$suffix';
  }

  @override
  void dispose() {
    // Nettoyage final ressources provider.
    _isDisposed = true;
    _speech.stop();
    super.dispose();
  }
}

class _SimpleProfile {
  const _SimpleProfile({
    required this.name,
    required this.city,
    required this.rating,
    required this.reviewCount,
    required this.verified,
    required this.isOwner,
    required this.note,
    required this.adviceText,
    required this.confidenceLabel,
    required this.listingCount,
    required this.listingCities,
    required this.coordinates,
  });

  final String name;
  final String city;
  final double? rating;
  final int reviewCount;
  final bool verified;
  final bool isOwner;
  final String note;
  final String adviceText;
  final String confidenceLabel;
  final int listingCount;
  final List<String> listingCities;
  final String? coordinates;
}

class _AssistantDeterministicReply {
  const _AssistantDeterministicReply({
    required this.intent,
    required this.text,
  });

  final String intent;
  final String text;
}
