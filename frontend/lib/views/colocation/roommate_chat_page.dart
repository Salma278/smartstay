import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/core/utils/error_formatter.dart';
import 'package:smartstay/core/utils/image_picker_service.dart';
import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/views/chat/public_profile_page.dart';

class RoommateChatPage extends StatefulWidget {
  const RoommateChatPage({
    super.key,
    required this.chatId,
    required this.title,
    this.peerUserId,
    this.peerName,
    this.peerAvatarUrl,
  });

  final int chatId;
  final String title;
  final int? peerUserId;
  final String? peerName;
  final String? peerAvatarUrl;

  @override
  State<RoommateChatPage> createState() => _RoommateChatPageState();
}

class _RoommateChatPageState extends State<RoommateChatPage> {
  final TextEditingController _messageCtrl = TextEditingController();
  final ScrollController _messagesScrollCtrl = ScrollController();
  final FocusNode _messageFocusNode = FocusNode();
  final _getSavedSessionUseCase =
      InjectionContainer.I.auth.getSavedSessionUseCase;
  final _fetchMessagesUseCase =
      InjectionContainer.I.colocation.fetchRoommateChatMessagesUseCase;
  final _sendMessageUseCase =
      InjectionContainer.I.colocation.sendRoommateMessageUseCase;
  final _fetchChatsUseCase =
      InjectionContainer.I.colocation.fetchRoommateChatsUseCase;
  final _markRoommateMessagesReadUseCase =
      InjectionContainer.I.colocation.markRoommateMessagesReadUseCase;
  final _acceptRoommateChatRequestUseCase =
      InjectionContainer.I.colocation.acceptRoommateChatRequestUseCase;
  final _rejectRoommateChatRequestUseCase =
      InjectionContainer.I.colocation.rejectRoommateChatRequestUseCase;
  final _deleteRoommateChatMessageUseCase =
      InjectionContainer.I.colocation.deleteRoommateChatMessageUseCase;
  final _blockRoommateChatUseCase =
      InjectionContainer.I.colocation.blockRoommateChatUseCase;
  final _unblockRoommateChatUseCase =
      InjectionContainer.I.colocation.unblockRoommateChatUseCase;
  final _fetchPublicProfileByUserIdUseCase =
      InjectionContainer.I.chat.fetchPublicProfileByUserIdUseCase;
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _attachmentAudioPlayer = AudioPlayer();

  bool _loading = true;
  bool _sending = false;
  bool _sendingImage = false;
  bool _isRecordingAudio = false;
  PickedImageData? _pendingImage;
  PickedImageData? _pendingAudio;
  String? _error;
  List<RoommateMessage> _messages = const [];
  String _contactStatus = 'accepted';
  int? _requestedByUserId;
  int? _currentUserId;
  bool _isBlocked = false;
  int? _blockedByUserId;
  int? _blockedUserId;
  String? _resolvedPeerAvatarUrl;
  String? _resolvedPeerName;
  Timer? _refreshTimer;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _realtimeNotificationSub;
  StreamSubscription<PlayerState>? _attachmentPlayerStateSub;
  StreamSubscription<Duration>? _attachmentPositionSub;
  StreamSubscription<Duration?>? _attachmentDurationSub;
  String? _currentPlayingAudioUrl;
  Duration _currentAudioPosition = Duration.zero;
  Duration _currentAudioDuration = Duration.zero;
  final Map<String, Duration> _audioDurationCache = {};
  final Set<String> _audioDurationLoading = <String>{};
  double _audioPlaybackSpeed = 1.0;
  bool _didInitialScrollToLatest = false;

  @override
  void initState() {
    super.initState();
    _messageCtrl.addListener(() => setState(() {}));
    _messageFocusNode.addListener(() => setState(() {}));
    _attachmentPlayerStateSub = _attachmentAudioPlayer.playerStateStream.listen(
      (state) {
        if (!mounted) return;
        if (state.processingState == ProcessingState.completed) {
          _currentPlayingAudioUrl = null;
          _currentAudioPosition = Duration.zero;
        }
        setState(() {});
      },
    );
    _attachmentPositionSub = _attachmentAudioPlayer.positionStream.listen((
      position,
    ) {
      if (!mounted) return;
      setState(() => _currentAudioPosition = position);
    });
    _attachmentDurationSub = _attachmentAudioPlayer.durationStream.listen((
      duration,
    ) {
      if (!mounted || duration == null) return;
      setState(() => _currentAudioDuration = duration);
    });
    _load();
    _hydratePeerProfile();
    _attachRealtimeListener();
    _startPolling();
  }

  Future<void> _hydratePeerProfile() async {
    final userId = widget.peerUserId;
    if (userId == null || userId <= 0) return;
    try {
      final profile = await _fetchPublicProfileByUserIdUseCase(
        userId,
        profileType: 'student',
      );
      if (!mounted) return;
      setState(() {
        _resolvedPeerAvatarUrl = profile.avatarUrl;
        _resolvedPeerName = profile.displayName.trim().isEmpty
            ? null
            : profile.displayName.trim();
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _realtimeNotificationSub?.cancel();
    _attachmentPlayerStateSub?.cancel();
    _attachmentPositionSub?.cancel();
    _attachmentDurationSub?.cancel();
    _attachmentAudioPlayer.dispose();
    _audioRecorder.dispose();
    _messageCtrl.dispose();
    _messageFocusNode.dispose();
    _messagesScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final session = await _getSavedSessionUseCase();
      final chats = await _fetchChatsUseCase();
      RoommateChatPreview? currentChat;
      for (final chat in chats) {
        if (chat.id == widget.chatId) {
          currentChat = chat;
          break;
        }
      }
      final messages = await _fetchMessagesUseCase(widget.chatId);
      await _markRoommateMessagesReadUseCase(widget.chatId);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _currentUserId = session?.userId;
        _contactStatus = currentChat?.contactStatus ?? _contactStatus;
        _requestedByUserId = currentChat?.requestedByUserId;
        _isBlocked = currentChat?.isBlocked ?? false;
        _blockedByUserId = currentChat?.blockedByUserId;
        _blockedUserId = currentChat?.blockedUserId;
      });
      unawaited(_prefetchAudioDurations(messages));
      if (!silent && !_didInitialScrollToLatest) {
        _didInitialScrollToLatest = true;
        _scrollToLatestOnOpen();
      }
    } catch (error) {
      if (AuthFlow.isSessionExpiredError(error)) {
        if (!mounted) return;
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          message: 'Session expirée. Reconnecte-toi pour continuer.',
        );
        return;
      }
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  Future<void> _openPublicProfile() async {
    final peerUserId = widget.peerUserId;
    if (peerUserId == null || peerUserId <= 0) return;
    final reviewedUserId = peerUserId;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicProfilePage(
          userId: peerUserId,
          conversationId: 0,
          reviewedUserId: reviewedUserId,
          profileType: 'student',
        ),
      ),
    );
  }

  Future<void> _attachRealtimeListener() async {
    try {
      if (Firebase.apps.isEmpty) return;
      final session = await _getSavedSessionUseCase();
      final userId = session?.userId;
      if (userId == null || userId <= 0) return;
      await _realtimeNotificationSub?.cancel();
      _realtimeNotificationSub = FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: '$userId')
          .snapshots()
          .listen(
            (_) {
              if (!mounted) return;
              _load(silent: true);
            },
            onError: (Object error) {
              // Firestore realtime notifications are optional; ignore permission issues.
              debugPrint('notifications listener disabled: $error');
            },
          );
    } catch (_) {}
  }

  void _startPolling() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || _loading || _sending) return;
      _load(silent: true);
    });
  }

  Future<void> _send() async {
    final text = _messageCtrl.text.trim();
    if ((text.isEmpty && _pendingImage == null && _pendingAudio == null) ||
        _sending ||
        _sendingImage ||
        _isRecordingAudio ||
        !_isAccepted ||
        _isBlockedByOther) {
      return;
    }
    setState(() => _sending = true);
    try {
      final pending = _pendingImage ?? _pendingAudio;
      final message = await _sendMessageUseCase(
        widget.chatId,
        text,
        imageBytes: pending?.bytes,
        imageMimeType:
            pending?.mimeType ??
            (_pendingAudio != null ? 'audio/m4a' : 'image/jpeg'),
        imageFileName:
            pending?.fileName ?? (_pendingAudio != null ? 'vocal.m4a' : null),
      );
      if (!mounted) return;
      _messageCtrl.clear();
      setState(() {
        _messages = [..._messages, message];
        _pendingImage = null;
        _pendingAudio = null;
      });
      _scrollToBottom();
    } catch (error) {
      if (AuthFlow.isSessionExpiredError(error)) {
        if (!mounted) return;
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          message: 'Session expirée. Reconnecte-toi pour continuer.',
        );
        return;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickGeneralFileForMessage() async {
    if (_sending || !_isAccepted) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );
    final files = result?.files;
    if (files == null || files.isEmpty) return;
    final picked = files.first;
    if (picked.bytes == null || picked.name.trim().isEmpty) return;
    if (!mounted) return;
    setState(
      () => _pendingImage = PickedImageData(
        bytes: picked.bytes!,
        fileName: picked.name,
        mimeType: picked.extension != null
            ? 'application/${picked.extension}'
            : null,
      ),
    );
  }

  bool _isLocationMessage(String text) {
    final value = text.trim().toLowerCase();
    return value.startsWith('localisation partagée') ||
        value.contains('maps.google.com/?q=');
  }

  String? _extractMapsUrl(String text) {
    final idx = text.indexOf('https://');
    if (idx != -1) {
      return text.substring(idx).trim();
    }
    return null;
  }

  Widget _buildLocationCard(String url, bool isMine) {
    return Container(
      width: 240,
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const AppSpacingInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.hexFFF1F4FF,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.location_on_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Position en direct',
                      style: AppTextStyles.style(
                        color: AppColors.textDark,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'SmartStay Location',
                      style: AppTextStyles.style(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 36,
            child: ElevatedButton.icon(
              onPressed: () async {
                final uri = Uri.tryParse(url);
                if (uri != null) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.circular(10),
                ),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.map_rounded, size: 16),
              label: const Text(
                'Ouvrir Google Maps',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _sendCurrentLocation() async {
    if (_sending || !_isAccepted || _isBlockedByOther) return;
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        throw Exception('Active la localisation sur ton téléphone.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Permission localisation refusée.');
      }

      final pos = await Geolocator.getCurrentPosition();
      final url = 'https://maps.google.com/?q=${pos.latitude},${pos.longitude}';

      final message = await _sendMessageUseCase(
        widget.chatId,
        'Localisation partagée: $url',
      );
      if (!mounted) return;
      setState(() {
        _messages = [..._messages, message];
      });
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    }
  }

  void _openFileAndLocationMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(
                Icons.insert_drive_file_outlined,
                color: AppColors.primary,
              ),
              title: const Text(
                'Partager un fichier',
                style: AppTextStyles.style(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickGeneralFileForMessage();
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.location_on_outlined,
                color: AppColors.primary,
              ),
              title: const Text(
                'Partager ma localisation',
                style: AppTextStyles.style(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(context);
                _sendCurrentLocation();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage({required bool fromCamera}) async {
    if (_sendingImage || !_isAccepted || _isBlockedByOther) return;
    setState(() => _sendingImage = true);
    try {
      final picked = fromCamera
          ? await pickProfileImageFromCamera()
          : await pickProfileImage();
      if (!mounted || picked == null) return;
      setState(() {
        _pendingImage = picked;
        _pendingAudio = null;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _sendingImage = false);
    }
  }

  Future<void> _toggleRecordAudio() async {
    if (_isRecordingAudio) {
      await _stopAudioRecording(autoSend: false, discard: false);
      return;
    }
    await _startAudioRecording();
  }

  Future<void> _startAudioRecording() async {
    if (_sendingImage || !_isAccepted || _isBlockedByOther) return;
    try {
      final hasPermission = await _audioRecorder.hasPermission();
      if (!hasPermission) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Permission micro refusée')),
        );
        return;
      }
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/vocal_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _audioRecorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      if (!mounted) return;
      setState(() {
        _isRecordingAudio = true;
        _pendingAudio = null;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _stopAudioRecording({
    required bool autoSend,
    bool discard = false,
  }) async {
    if (!_isRecordingAudio) return;
    try {
      final path = await _audioRecorder.stop();
      if (!mounted) return;
      setState(() {
        _isRecordingAudio = false;
      });
      if (discard || path == null || path.trim().isEmpty) return;
      final file = File(path);
      if (!await file.exists()) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return;
      setState(() {
        _pendingAudio = PickedImageData(
          bytes: bytes,
          fileName: path.split(Platform.pathSeparator).last,
          mimeType: 'audio/m4a',
        );
        _pendingImage = null;
      });
      if (autoSend && _canSendMessage) {
        await _send();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isRecordingAudio = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _openPendingImagePreview() async {
    final pending = _pendingImage;
    if (pending == null) return;
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const AppSpacingInsets.all(12),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ClipRRect(
              borderRadius: AppRadius.circular(16),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: Image.memory(pending.bytes, fit: BoxFit.contain),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded, color: AppColors.white),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMessageImagePreview(String imageUrl) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => _FullScreenImageViewer(imageUrl: imageUrl),
      ),
    );
  }

  Future<void> _openAudioAttachment(String audioUrl) async {
    try {
      final isSameAudio = _currentPlayingAudioUrl == audioUrl;
      final isPlaying = _attachmentAudioPlayer.playing;
      if (isSameAudio && isPlaying) {
        await _attachmentAudioPlayer.pause();
        if (mounted) setState(() {});
        return;
      }
      if (!isSameAudio) {
        if (_attachmentAudioPlayer.playing) {
          await _attachmentAudioPlayer.pause();
        }
        await _attachmentAudioPlayer.seek(Duration.zero);
        await _attachmentAudioPlayer.setUrl(audioUrl);
        _currentPlayingAudioUrl = audioUrl;
        _currentAudioPosition = Duration.zero;
      }
      await _attachmentAudioPlayer.play();
      await _attachmentAudioPlayer.setSpeed(_audioPlaybackSpeed);
      if (mounted) setState(() {});
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de lire ce vocal')),
      );
    }
  }

  Future<void> _openAttachmentUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  bool get _isPending => _contactStatus == 'pending';
  bool get _isAccepted => _contactStatus == 'accepted';
  bool get _canSendMessage =>
      (_messageCtrl.text.trim().isNotEmpty ||
          _pendingImage != null ||
          _pendingAudio != null) &&
      !_sending &&
      !_sendingImage &&
      !_isRecordingAudio &&
      _isAccepted &&
      !_isBlockedByOther;
  bool get _isBlockedByMe =>
      _isBlocked &&
      _currentUserId != null &&
      _blockedByUserId == _currentUserId;
  bool get _isBlockedByOther =>
      _isBlocked && _currentUserId != null && _blockedUserId == _currentUserId;
  bool get _canRespondPending =>
      _isPending &&
      _currentUserId != null &&
      _requestedByUserId != _currentUserId;

  Future<void> _toggleBlock() async {
    try {
      if (_isBlockedByMe) {
        await _unblockRoommateChatUseCase(widget.chatId);
      } else {
        await _blockRoommateChatUseCase(widget.chatId);
      }
      await _load(silent: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isBlockedByMe ? 'Utilisateur debloque' : 'Utilisateur bloque',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _deleteMessage(RoommateMessage message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer le message'),
        content: const Text('Voulez-vous supprimer ce message ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _deleteRoommateChatMessageUseCase(widget.chatId, message.id);
      if (!mounted) return;
      setState(
        () => _messages = _messages.where((m) => m.id != message.id).toList(),
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Message supprime')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _acceptRequest() async {
    try {
      await _acceptRoommateChatRequestUseCase(widget.chatId);
      if (!mounted) return;
      setState(() => _contactStatus = 'accepted');
      await _load(silent: true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _rejectRequest() async {
    try {
      await _rejectRoommateChatRequestUseCase(widget.chatId);
      if (!mounted) return;
      setState(() => _contactStatus = 'rejected');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = (_resolvedPeerName ?? widget.title).trim().isEmpty
        ? 'Étudiant'
        : (_resolvedPeerName ?? widget.title);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        titleSpacing: 0,
        title: InkWell(
          onTap: _openPublicProfile,
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.hexFFE8EEFF,
                backgroundImage:
                    (_resolvedAvatarUrl(
                              _resolvedPeerAvatarUrl ?? widget.peerAvatarUrl,
                            ) ??
                            '')
                        .trim()
                        .isNotEmpty
                    ? NetworkImage(
                        _resolvedAvatarUrl(
                          _resolvedPeerAvatarUrl ?? widget.peerAvatarUrl,
                        )!,
                      )
                    : null,
                child:
                    (_resolvedAvatarUrl(
                              _resolvedPeerAvatarUrl ?? widget.peerAvatarUrl,
                            ) ??
                            '')
                        .trim()
                        .isEmpty
                    ? Text(
                        title.isNotEmpty
                            ? title.substring(0, 1).toUpperCase()
                            : 'E',
                        style: const AppTextStyles.style(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'toggle_block') {
                _toggleBlock();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'toggle_block',
                child: Text(_isBlockedByMe ? 'Debloquer' : 'Bloquer'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_isPending)
            Container(
              width: double.infinity,
              margin: const AppSpacingInsets.fromLTRB(12, 10, 12, 0),
              padding: const AppSpacingInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.hexFFFFF3D6,
                borderRadius: AppRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _canRespondPending
                        ? 'Demande de contact reçue'
                        : 'Demande de contact envoyée',
                    style: const AppTextStyles.style(
                      fontWeight: FontWeight.w700,
                      color: AppColors.hexFFB36B00,
                    ),
                  ),
                  if (_canRespondPending) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _rejectRequest,
                            child: const Text('Refuser'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _acceptRequest,
                            child: const Text('Accepter'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          if (_isBlockedByOther || _isBlockedByMe)
            Container(
              width: double.infinity,
              margin: const AppSpacingInsets.fromLTRB(12, 10, 12, 0),
              padding: const AppSpacingInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.hexFFFFF3D6,
                borderRadius: AppRadius.circular(12),
              ),
              child: Text(
                _isBlockedByOther
                    ? 'Vous etes bloque dans cette conversation.'
                    : 'Vous avez bloque cet utilisateur.',
                style: const AppTextStyles.style(
                  fontWeight: FontWeight.w700,
                  color: AppColors.hexFFB36B00,
                ),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(child: Text(ErrorFormatter.message(_error!)))
                : ListView.builder(
                    controller: _messagesScrollCtrl,
                    padding: const AppSpacingInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      return TweenAnimationBuilder<double>(
                        duration: Duration(
                          milliseconds: 170 + ((index % 6) * 25),
                        ),
                        tween: Tween(begin: 0, end: 1),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, child) {
                          return Opacity(
                            opacity: value,
                            child: Transform.translate(
                              offset: Offset(0, (1 - value) * 12),
                              child: child,
                            ),
                          );
                        },
                        child: Align(
                          alignment: message.isMine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: GestureDetector(
                            onLongPress: message.isMine
                                ? () => _deleteMessage(message)
                                : null,
                            child: Builder(
                              builder: (context) {
                                final hasAttachment =
                                    (message.attachmentUrl ?? '').isNotEmpty;
                                final isImageAttachment = _isImageAttachment(
                                  message,
                                );
                                final isAudioAttachment = _isAudioAttachment(
                                  message,
                                );
                                final isLocationOnly = _isLocationMessage(
                                  message.text,
                                );
                                final isImageOnly =
                                    hasAttachment &&
                                    isImageAttachment &&
                                    message.text.trim().isEmpty;
                                final isAudioOnly =
                                    hasAttachment &&
                                    isAudioAttachment &&
                                    message.text.trim().isEmpty;
                                final isFileOnly =
                                    hasAttachment &&
                                    !isImageAttachment &&
                                    !isAudioAttachment &&
                                    message.text.trim().isEmpty;
                                final isMediaOnly =
                                    isAudioOnly ||
                                    isImageOnly ||
                                    isFileOnly ||
                                    isLocationOnly;
                                return Container(
                                  margin: const AppSpacingInsets.only(
                                    bottom: 8,
                                  ),
                                  padding: isMediaOnly
                                      ? EdgeInsets.zero
                                      : const AppSpacingInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                  decoration: BoxDecoration(
                                    color: isMediaOnly
                                        ? Colors.transparent
                                        : message.isMine
                                        ? AppColors.hexFF2563EB
                                        : AppColors.white,
                                    borderRadius: AppRadius.circular(18),
                                    border: isMediaOnly
                                        ? null
                                        : Border.all(
                                            color: message.isMine
                                                ? AppColors.hexFF2563EB
                                                : AppColors.border,
                                          ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      if ((message.attachmentUrl ?? '')
                                          .isNotEmpty) ...[
                                        if (isAudioAttachment)
                                          _AudioAttachmentBubble(
                                            onTap: () => _openAudioAttachment(
                                              message.attachmentUrl!,
                                            ),
                                            onSpeedTap: _togglePlaybackSpeed,
                                            onSeek: (ratio) =>
                                                _seekAudioAttachment(
                                                  message.attachmentUrl!,
                                                  ratio,
                                                ),
                                            isMine: message.isMine,
                                            progress: _audioProgressFor(
                                              message.attachmentUrl!,
                                            ),
                                            positionLabel:
                                                _audioPositionLabelFor(
                                                  message.attachmentUrl!,
                                                ),
                                            durationLabel:
                                                _audioDurationLabelFor(
                                                  message.attachmentUrl!,
                                                ),
                                            speedLabel: _audioSpeedLabel,
                                            isPlaying:
                                                _currentPlayingAudioUrl ==
                                                    message.attachmentUrl &&
                                                _attachmentAudioPlayer.playing,
                                          )
                                        else if (isImageAttachment)
                                          _MessageImage(
                                            imageUrl: message.attachmentUrl!,
                                            isMine: message.isMine,
                                            onTap: () =>
                                                _openMessageImagePreview(
                                                  message.attachmentUrl!,
                                                ),
                                          )
                                        else
                                          _FileAttachmentCard(
                                            url: message.attachmentUrl!,
                                            onTap: () => _openAttachmentUrl(
                                              message.attachmentUrl!,
                                            ),
                                          ),
                                        if (message.text.trim().isNotEmpty)
                                          const SizedBox(height: 8),
                                      ],
                                      if (message.text.trim().isNotEmpty)
                                        _isLocationMessage(message.text)
                                            ? _buildLocationCard(
                                                _extractMapsUrl(message.text) ??
                                                    '',
                                                message.isMine,
                                              )
                                            : Text(
                                                message.text,
                                                style: AppTextStyles.style(
                                                  color: message.isMine
                                                      ? AppColors.white
                                                      : AppColors.textDark,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _readStatusLabel(message),
                                        style: AppTextStyles.style(
                                          color: isMediaOnly
                                              ? AppColors.textGrey
                                              : message.isMine
                                              ? AppColors.white.withValues(
                                                  alpha: 0.85,
                                                )
                                              : AppColors.textGrey,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const AppSpacingInsets.fromLTRB(12, 8, 12, 10),
              decoration: const BoxDecoration(color: AppColors.background),
              child: Column(
                children: [
                  if (_isRecordingAudio)
                    Container(
                      margin: const AppSpacingInsets.only(bottom: 8),
                      padding: const AppSpacingInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: AppRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.mic_rounded, color: AppColors.primary),
                          SizedBox(width: 8),
                          const Text(
                            'Enregistrement vocal en cours...',
                            style: AppTextStyles.style(
                              color: AppColors.textDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_pendingImage != null || _pendingAudio != null)
                    Container(
                      margin: const AppSpacingInsets.only(bottom: 8),
                      padding: const AppSpacingInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: AppRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          if (_pendingImage != null)
                            (_pendingImage!.mimeType?.startsWith('image/') ??
                                    true)
                                ? GestureDetector(
                                    onTap: _openPendingImagePreview,
                                    child: ClipRRect(
                                      borderRadius: AppRadius.circular(10),
                                      child: Image.memory(
                                        _pendingImage!.bytes,
                                        width: 52,
                                        height: 52,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  )
                                : Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEAF0FF),
                                      borderRadius: AppRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.insert_drive_file_rounded,
                                      color: AppColors.primary,
                                      size: 24,
                                    ),
                                  )
                          else
                            Expanded(
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEAF0FF),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.graphic_eq_rounded,
                                      color: AppColors.primary,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text(
                                          'Vocal prêt à envoyer',
                                          style: AppTextStyles.style(
                                            color: AppColors.textDark,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Row(
                                                children: List.generate(12, (
                                                  index,
                                                ) {
                                                  final h =
                                                      3.0 + (index % 4) * 1.5;
                                                  return Container(
                                                    width: 2,
                                                    height: h,
                                                    margin:
                                                        const EdgeInsets.only(
                                                          right: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: AppColors.primary
                                                          .withValues(
                                                            alpha: 0.55,
                                                          ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            2,
                                                          ),
                                                    ),
                                                  );
                                                }),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              _pendingAudioDurationLabel(),
                                              style: const AppTextStyles.style(
                                                color: AppColors.textGrey,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(width: 8),
                          const Spacer(),
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4F6FB),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: IconButton(
                              onPressed: () => setState(() {
                                _pendingImage = null;
                                _pendingAudio = null;
                              }),
                              icon: const Icon(Icons.close_rounded, size: 20),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      _mediaActionButton(
                        icon: Icons.add_rounded,
                        onTap: _sending || !_isAccepted || _isBlockedByOther
                            ? null
                            : _openFileAndLocationMenu,
                      ),
                      if (!_messageFocusNode.hasFocus &&
                          _messageCtrl.text.isEmpty) ...[
                        const SizedBox(width: 8),
                        _mediaActionButton(
                          icon: Icons.image_outlined,
                          onTap:
                              _sendingImage || !_isAccepted || _isBlockedByOther
                              ? null
                              : () => _pickImage(fromCamera: false),
                        ),
                        const SizedBox(width: 8),
                        _mediaActionButton(
                          icon: Icons.photo_camera_outlined,
                          onTap:
                              _sendingImage || !_isAccepted || _isBlockedByOther
                              ? null
                              : () => _pickImage(fromCamera: true),
                          isLoading: _sendingImage,
                        ),
                        const SizedBox(width: 8),
                        _voiceActionButton(),
                      ],
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const AppSpacingInsets.symmetric(
                            horizontal: 14,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: AppRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: TextField(
                            controller: _messageCtrl,
                            focusNode: _messageFocusNode,
                            enabled: _isAccepted && !_isBlockedByOther,
                            decoration: InputDecoration(
                              hintText: _isBlockedByOther
                                  ? 'Conversation bloquee'
                                  : _isAccepted
                                  ? 'Écrire un message...'
                                  : 'Le chat sera ouvert après acceptation',
                              border: InputBorder.none,
                            ),
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) =>
                                _canSendMessage ? _send() : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: _canSendMessage ? _send : null,
                        child: Container(
                          height: 48,
                          width: 48,
                          decoration: BoxDecoration(
                            color: !_canSendMessage
                                ? AppColors.hint
                                : AppColors.primary,
                            borderRadius: AppRadius.circular(16),
                          ),
                          child: _sending
                              ? const Padding(
                                  padding: AppSpacingInsets.all(12),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.send_rounded,
                                  color: AppColors.white,
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime? value) {
    if (value == null) return '';
    final local = value.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _readStatusLabel(RoommateMessage message) {
    if (!message.isMine) {
      return _formatTime(message.createdAt);
    }
    if (message.isRead) return 'Vu';
    return 'Envoyé ${_formatTime(message.createdAt)}';
  }

  String? _resolvedAvatarUrl(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    return '${AppSetting.baseUrl}${value.startsWith('/') ? '' : '/'}$value';
  }

  bool _isAudioAttachment(RoommateMessage message) {
    final mime = (message.attachmentMimeType ?? '').toLowerCase();
    if (mime.startsWith('audio/')) return true;
    final url = (message.attachmentUrl ?? '').toLowerCase();
    return url.endsWith('.m4a') ||
        url.endsWith('.aac') ||
        url.endsWith('.mp3') ||
        url.endsWith('.wav') ||
        url.endsWith('.ogg') ||
        url.endsWith('.webm');
  }

  bool _isImageAttachment(RoommateMessage message) {
    final mime = (message.attachmentMimeType ?? '').toLowerCase();
    if (mime.startsWith('image/')) return true;
    final url = (message.attachmentUrl ?? '').toLowerCase();
    return url.endsWith('.png') ||
        url.endsWith('.jpg') ||
        url.endsWith('.jpeg') ||
        url.endsWith('.webp') ||
        url.endsWith('.gif');
  }

  void _scrollToBottom({bool animated = true}) {
    if (!_messagesScrollCtrl.hasClients) return;
    final target = _messagesScrollCtrl.position.maxScrollExtent;
    if (animated) {
      _messagesScrollCtrl.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    } else {
      _messagesScrollCtrl.jumpTo(target);
    }
  }

  void _scrollToLatestOnOpen() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollToBottom(animated: false);
    });
    Future<void>.delayed(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      _scrollToBottom(animated: false);
    });
    Future<void>.delayed(const Duration(milliseconds: 320), () {
      if (!mounted) return;
      _scrollToBottom(animated: false);
    });
  }

  double _audioProgressFor(String audioUrl) {
    if (_currentPlayingAudioUrl != audioUrl) return 0;
    if (_currentAudioDuration.inMilliseconds <= 0) return 0;
    final value =
        _currentAudioPosition.inMilliseconds /
        _currentAudioDuration.inMilliseconds;
    return value.clamp(0, 1);
  }

  String _audioPositionLabelFor(String audioUrl) {
    if (_currentPlayingAudioUrl != audioUrl) return '00:00';
    return _fmtAudioDuration(_currentAudioPosition);
  }

  String _audioDurationLabelFor(String audioUrl) {
    if (_currentPlayingAudioUrl == audioUrl &&
        _currentAudioDuration > Duration.zero) {
      return _fmtAudioDuration(_currentAudioDuration);
    }
    final cached = _audioDurationCache[audioUrl];
    if (cached != null && cached > Duration.zero) {
      return _fmtAudioDuration(cached);
    }
    return '--:--';
  }

  String _fmtAudioDuration(Duration value) {
    final minutes = value.inMinutes.toString().padLeft(2, '0');
    final seconds = (value.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String _pendingAudioDurationLabel() {
    final bytes = _pendingAudio?.bytes.length ?? 0;
    if (bytes <= 0) return '--:--';
    final seconds = (bytes / 16000).round().clamp(1, 3600);
    return _fmtAudioDuration(Duration(seconds: seconds));
  }

  String get _audioSpeedLabel {
    if (_audioPlaybackSpeed == 1.0) return 'x1';
    if (_audioPlaybackSpeed == 1.5) return 'x1.5';
    return 'x2';
  }

  Future<void> _togglePlaybackSpeed() async {
    final next = _audioPlaybackSpeed == 1.0
        ? 1.5
        : (_audioPlaybackSpeed == 1.5 ? 2.0 : 1.0);
    _audioPlaybackSpeed = next;
    try {
      await _attachmentAudioPlayer.setSpeed(_audioPlaybackSpeed);
    } catch (_) {}
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _seekAudioAttachment(String audioUrl, double ratio) async {
    try {
      final targetRatio = ratio.clamp(0, 1);
      final isSameAudio = _currentPlayingAudioUrl == audioUrl;
      if (!isSameAudio) {
        await _attachmentAudioPlayer.setUrl(audioUrl);
        _currentPlayingAudioUrl = audioUrl;
        _currentAudioPosition = Duration.zero;
      }
      final duration = _attachmentAudioPlayer.duration ?? _currentAudioDuration;
      if (duration <= Duration.zero) return;
      final targetMs = (duration.inMilliseconds * targetRatio).round();
      await _attachmentAudioPlayer.seek(Duration(milliseconds: targetMs));
      if (!isSameAudio) {
        await _attachmentAudioPlayer.play();
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _prefetchAudioDurations(List<RoommateMessage> messages) async {
    final audioUrls = messages
        .where(_isAudioAttachment)
        .map((m) => m.attachmentUrl ?? '')
        .where((url) => url.isNotEmpty)
        .toSet();
    for (final audioUrl in audioUrls) {
      if (_audioDurationCache.containsKey(audioUrl) ||
          _audioDurationLoading.contains(audioUrl)) {
        continue;
      }
      _audioDurationLoading.add(audioUrl);
      try {
        final probePlayer = AudioPlayer();
        try {
          await probePlayer.setUrl(audioUrl);
          final duration = probePlayer.duration;
          if (duration != null && duration > Duration.zero && mounted) {
            setState(() {
              _audioDurationCache[audioUrl] = duration;
            });
          }
        } finally {
          await probePlayer.dispose();
        }
      } catch (_) {
        // Ignore probe errors and keep fallback '--:--'
      } finally {
        _audioDurationLoading.remove(audioUrl);
      }
    }
  }

  Widget _mediaActionButton({
    required IconData icon,
    required VoidCallback? onTap,
    bool isLoading = false,
  }) {
    final disabled = onTap == null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        width: 48,
        decoration: BoxDecoration(
          color: disabled ? AppColors.hint : AppColors.white,
          borderRadius: AppRadius.circular(16),
          border: Border.all(
            color: disabled ? AppColors.hint : AppColors.border,
          ),
        ),
        child: isLoading
            ? const Padding(
                padding: AppSpacingInsets.all(12),
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.white,
                ),
              )
            : Icon(icon, color: disabled ? AppColors.white : AppColors.primary),
      ),
    );
  }

  Widget _voiceActionButton() {
    final disabled = _sendingImage || !_isAccepted || _isBlockedByOther;
    final background = disabled ? AppColors.hint : AppColors.white;
    final iconColor = disabled ? AppColors.white : AppColors.primary;
    const recordingRed = Color(0xFFE53935);

    return GestureDetector(
      onTap: disabled ? null : _toggleRecordAudio,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 48,
        width: 48,
        decoration: BoxDecoration(
          color: _isRecordingAudio ? recordingRed : background,
          borderRadius: AppRadius.circular(16),
          border: Border.all(
            color: disabled ? AppColors.hint : AppColors.border,
          ),
        ),
        child: _isRecordingAudio
            ? const Stack(
                alignment: Alignment.center,
                children: [
                  _RecordingMicPulseIcon(),
                  Positioned(top: 4, child: _RecBadge()),
                ],
              )
            : Icon(Icons.mic_none_rounded, color: iconColor),
      ),
    );
  }
}

class _RecordingMicPulseIcon extends StatefulWidget {
  const _RecordingMicPulseIcon();

  @override
  State<_RecordingMicPulseIcon> createState() => _RecordingMicPulseIconState();
}

class _RecordingMicPulseIconState extends State<_RecordingMicPulseIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    )..repeat(reverse: true);
    _scale = Tween<double>(
      begin: 0.88,
      end: 1.08,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: const Icon(Icons.mic_rounded, color: AppColors.white),
    );
  }
}

class _RecBadge extends StatelessWidget {
  const _RecBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'REC',
        style: TextStyle(
          color: AppColors.white,
          fontSize: 8,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _MessageImage extends StatelessWidget {
  const _MessageImage({
    required this.imageUrl,
    required this.isMine,
    required this.onTap,
  });

  final String imageUrl;
  final bool isMine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: AppRadius.circular(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220, maxHeight: 240),
          child: Stack(
            alignment: Alignment.bottomRight,
            children: [
              Image.network(
                imageUrl,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Container(
                    width: 220,
                    height: 220,
                    color: const Color(0xFFEFF2F8),
                    child: const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 220,
                  height: 220,
                  color: const Color(0xFFEFF2F8),
                  alignment: Alignment.center,
                  child: Text(
                    'Image indisponible',
                    style: AppTextStyles.style(
                      color: isMine ? AppColors.white : AppColors.textDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Container(
                margin: const AppSpacingInsets.all(8),
                padding: const AppSpacingInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.black.withValues(alpha: 0.45),
                  borderRadius: AppRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.zoom_in_rounded,
                      color: AppColors.white,
                      size: 14,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Agrandir',
                      style: AppTextStyles.style(
                        color: AppColors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FileAttachmentCard extends StatelessWidget {
  const _FileAttachmentCard({required this.url, required this.onTap});

  final String url;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = Uri.tryParse(url)?.pathSegments.last;
    final label = (name == null || name.trim().isEmpty) ? 'Fichier' : name;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 240,
        padding: const AppSpacingInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              height: 38,
              width: 38,
              decoration: BoxDecoration(
                color: AppColors.hexFFF1F4FF,
                borderRadius: AppRadius.circular(12),
              ),
              child: const Icon(
                Icons.insert_drive_file_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const AppTextStyles.style(
                  color: AppColors.textDark,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.open_in_new_rounded,
              color: AppColors.primary,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}

class _FullScreenImageViewer extends StatelessWidget {
  const _FullScreenImageViewer({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.5,
                child: Center(
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.white,
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) => const Center(
                      child: Text(
                        'Impossible de charger cette image',
                        style: AppTextStyles.style(color: AppColors.white),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, color: AppColors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioAttachmentBubble extends StatelessWidget {
  const _AudioAttachmentBubble({
    required this.onTap,
    required this.onSpeedTap,
    required this.onSeek,
    required this.isMine,
    required this.isPlaying,
    required this.progress,
    required this.positionLabel,
    required this.durationLabel,
    required this.speedLabel,
  });

  final VoidCallback onTap;
  final VoidCallback onSpeedTap;
  final ValueChanged<double> onSeek;
  final bool isMine;
  final bool isPlaying;
  final double progress;
  final String positionLabel;
  final String durationLabel;
  final String speedLabel;

  @override
  Widget build(BuildContext context) {
    final borderColor = isMine
        ? const Color(0xFF5A87F1)
        : const Color(0xFFD8E4FB);
    final iconBackground = isMine
        ? AppColors.white.withValues(alpha: 0.2)
        : const Color(0xFFF8FAFF);
    final foreground = isMine ? AppColors.white : AppColors.textDark;
    final subTextColor = isMine
        ? AppColors.white.withValues(alpha: 0.86)
        : AppColors.textGrey;
    final waveCard = isMine
        ? AppColors.white.withValues(alpha: 0.14)
        : const Color(0xFFF4F7FF);
    final bubbleGradient = isMine
        ? const [Color(0xFF2E66E7), Color(0xFF2A57D6)]
        : const [Color(0xFFEEF3FF), Color(0xFFE6EEFF)];

    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 168, maxWidth: 215),
        padding: const AppSpacingInsets.symmetric(horizontal: 9, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: bubbleGradient,
          ),
          borderRadius: AppRadius.circular(18),
          border: Border.all(color: borderColor),
          boxShadow: [
            if (isPlaying)
              BoxShadow(
                color:
                    (isMine ? const Color(0xFF8FB1FF) : const Color(0xFF9DB8FF))
                        .withValues(alpha: 0.55),
                blurRadius: 16,
                spreadRadius: 1,
                offset: const Offset(0, 0),
              ),
            BoxShadow(
              color: AppColors.black.withValues(alpha: isMine ? 0.15 : 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: iconBackground,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isMine
                      ? AppColors.white.withValues(alpha: 0.26)
                      : const Color(0xFFD7E3FB),
                ),
              ),
              child: Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: isMine ? AppColors.white : AppColors.primary,
                size: 18,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Vocal',
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.style(
                            color: foreground,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.2,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: onSpeedTap,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: isMine
                                ? AppColors.white.withValues(alpha: 0.2)
                                : const Color(0xFFDCE7FF),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            speedLabel,
                            style: AppTextStyles.style(
                              color: subTextColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 8.6,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: waveCard,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: _AudioWaveform(
                      isPlaying: isPlaying,
                      color: foreground,
                    ),
                  ),
                  const SizedBox(height: 3),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (details) {
                          final width = constraints.maxWidth;
                          if (width <= 0) return;
                          final ratio = details.localPosition.dx / width;
                          onSeek(ratio);
                        },
                        onHorizontalDragUpdate: (details) {
                          final width = constraints.maxWidth;
                          if (width <= 0) return;
                          final ratio = details.localPosition.dx / width;
                          onSeek(ratio);
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            minHeight: 3,
                            value: progress,
                            backgroundColor: foreground.withValues(alpha: 0.22),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              foreground.withValues(alpha: 0.95),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Text(
                        positionLabel,
                        style: AppTextStyles.style(
                          color: subTextColor,
                          fontSize: 8.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      if (isPlaying)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: foreground.withValues(alpha: 0.9),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      Text(
                        durationLabel,
                        style: AppTextStyles.style(
                          color: subTextColor,
                          fontSize: 8.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioWaveform extends StatefulWidget {
  const _AudioWaveform({required this.isPlaying, required this.color});

  final bool isPlaying;
  final Color color;

  @override
  State<_AudioWaveform> createState() => _AudioWaveformState();
}

class _AudioWaveformState extends State<_AudioWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isPlaying) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _AudioWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(18, (index) {
            final base = 3.5;
            final animated = 7.2 + (index % 4) * 1.25;
            final phase = (index * 0.42);
            final wave = 0.5 + 0.5 * math.sin((t * math.pi * 2.2) + phase);
            final height = widget.isPlaying
                ? base + animated * wave
                : (index % 5 == 0 ? 10.0 : 5.0);
            final alpha = widget.isPlaying
                ? (0.55 + (0.45 * wave))
                : (index % 5 == 0 ? 0.82 : 0.3);
            return Container(
              width: 2.5,
              height: height,
              margin: const EdgeInsets.only(right: 2.2),
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: alpha),
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }
}
