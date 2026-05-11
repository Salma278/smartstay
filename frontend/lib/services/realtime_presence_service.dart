import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:smartstay/services/presence_service.dart';

class PresenceSnapshot {
  const PresenceSnapshot({
    required this.userId,
    required this.isOnline,
    this.lastSeenAt,
    this.lastActivityAt,
  });

  final int userId;
  final bool isOnline;
  final DateTime? lastSeenAt;
  final DateTime? lastActivityAt;

  static const Duration onlineTtl = Duration(minutes: 6);

  factory PresenceSnapshot.offline(int userId) {
    return PresenceSnapshot(userId: userId, isOnline: false);
  }

  factory PresenceSnapshot.fromFirestore(
    int userId,
    Map<String, dynamic>? data,
  ) {
    if (data == null) return PresenceSnapshot.offline(userId);

    final lastActivityAt = _parseDate(data['lastActivityAt']);
    final lastSeenAt = _parseDate(data['lastSeenAt']) ?? lastActivityAt;
    final isOnline = data['isOnline'] == true;

    return PresenceSnapshot(
      userId: userId,
      isOnline: isOnline,
      lastSeenAt: lastSeenAt,
      lastActivityAt: lastActivityAt,
    );
  }

  factory PresenceSnapshot.fromApi(int userId, Map<String, dynamic> data) {
    final lastActivityAt = _parseDate(data['lastActivity']);
    final lastSeenAt = _parseDate(data['lastSeen']) ?? lastActivityAt;
    final isOnline = data['isOnline'] == true;

    return PresenceSnapshot(
      userId: userId,
      isOnline: isOnline,
      lastSeenAt: lastSeenAt,
      lastActivityAt: lastActivityAt,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    final text = value?.toString();
    if (text == null || text.isEmpty) return null;
    return DateTime.tryParse(text);
  }
}

class RealtimePresenceService {
  RealtimePresenceService({String? authToken})
      : _apiPresence = PresenceService(authToken: authToken);

  final PresenceService _apiPresence;
  Timer? _heartbeatTimer;
  int? _currentUserId;

  bool get _firebaseReady => Firebase.apps.isNotEmpty;

  Stream<PresenceSnapshot> watchUser(int userId) {
    if (userId <= 0) {
      return Stream.value(PresenceSnapshot.offline(userId));
    }
    if (!_firebaseReady) {
      return _watchUserFromApi(userId);
    }

    final controller = StreamController<PresenceSnapshot>();
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? subscription;
    Timer? staleTimer;

    controller.onListen = () {
      unawaited(_loadApiPresence(userId).then((presence) {
        if (!controller.isClosed) controller.add(presence);
      }).catchError((_) {}));

      subscription = FirebaseFirestore.instance
          .collection('presence')
          .doc('$userId')
          .snapshots()
          .listen((snapshot) {
        final data = snapshot.data();
        if (data == null) {
          unawaited(_loadApiPresence(userId).then((presence) {
            if (!controller.isClosed) controller.add(presence);
          }).catchError((_) {}));
          return;
        }
        final presence = PresenceSnapshot.fromFirestore(userId, data);
        controller.add(presence);

        staleTimer?.cancel();
        if (data['isOnline'] == true && presence.lastActivityAt != null) {
          final expiresAt = presence.lastActivityAt!
              .toLocal()
              .add(PresenceSnapshot.onlineTtl)
              .add(const Duration(seconds: 1));
          final delay = expiresAt.difference(DateTime.now());
          staleTimer = Timer(
            delay.isNegative ? Duration.zero : delay,
            () {
              if (!controller.isClosed) {
                controller.add(PresenceSnapshot.fromFirestore(userId, data));
              }
            },
          );
        }
      }, onError: controller.addError);
    };

    controller.onCancel = () async {
      staleTimer?.cancel();
      await subscription?.cancel();
    };

    return controller.stream;
  }

  Stream<PresenceSnapshot> _watchUserFromApi(int userId) {
    final controller = StreamController<PresenceSnapshot>();
    Timer? pollTimer;

    Future<void> load() async {
      try {
        final presence = await _loadApiPresence(userId);
        if (!controller.isClosed) controller.add(presence);
      } catch (error) {
        if (!controller.isClosed) {
          controller.add(PresenceSnapshot.offline(userId));
        }
      }
    }

    controller.onListen = () {
      unawaited(load());
      pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        unawaited(load());
      });
    };

    controller.onCancel = () async {
      pollTimer?.cancel();
    };

    return controller.stream;
  }

  Future<PresenceSnapshot> _loadApiPresence(int userId) async {
    final data = await _apiPresence.getPresence(userId);
    return PresenceSnapshot.fromApi(userId, data);
  }

  Future<void> startHeartbeat(int userId) async {
    _currentUserId = userId;
    await heartbeat(userId);
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(
      const Duration(seconds: 25),
      (_) => unawaited(heartbeat(userId)),
    );
  }

  Future<void> heartbeat(int userId) async {
    await Future.wait<void>([
      _writeFirestorePresence(userId: userId, isOnline: true).catchError(
        (_) {},
      ),
      _apiPresence.heartbeat(userId).then((_) {}).catchError((_) {}),
    ]);
  }

  Future<void> setOffline(int userId) async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    await Future.wait<void>([
      _writeFirestorePresence(userId: userId, isOnline: false).catchError(
        (_) {},
      ),
      _apiPresence.setOffline(userId).then((_) {}).catchError((_) {}),
    ]);
  }

  Future<void> dispose() async {
    _heartbeatTimer?.cancel();
    final userId = _currentUserId;
    _currentUserId = null;
    if (userId != null && userId > 0) {
      await setOffline(userId);
    }
    _apiPresence.dispose();
  }

  Future<void> _writeFirestorePresence({
    required int userId,
    required bool isOnline,
  }) async {
    if (userId <= 0 || !_firebaseReady) return;

    final payload = <String, dynamic>{
      'userId': userId,
      'isOnline': isOnline,
      'updatedAt': FieldValue.serverTimestamp(),
      'lastSeenAt': FieldValue.serverTimestamp(),
    };

    if (isOnline) {
      payload['lastActivityAt'] = FieldValue.serverTimestamp();
    }

    await FirebaseFirestore.instance
        .collection('presence')
        .doc('$userId')
        .set(payload, SetOptions(merge: true));
  }
}
