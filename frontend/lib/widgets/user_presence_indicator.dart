import 'package:flutter/material.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/services/realtime_presence_service.dart';
import 'package:smartstay/services/presence_manager.dart';

class UserPresenceIndicator extends StatelessWidget {
  const UserPresenceIndicator({
    super.key,
    required this.userId,
    this.textStyle,
    this.dotSize = 10.0,
  });

  final int userId;
  final TextStyle? textStyle;
  final double dotSize;

  @override
  Widget build(BuildContext context) {
    if (userId <= 0) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<PresenceSnapshot>(
      stream: (PresenceManager().service ?? RealtimePresenceService()).watchUser(userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return SizedBox(
            height: dotSize,
            width: dotSize,
            child: const CircularProgressIndicator(strokeWidth: 1),
          );
        }

        if (snapshot.hasError) {
          return Text(
            'Erreur',
            style: textStyle ??
                AppTextStyles.style(
                  color: AppColors.textGrey,
                  fontSize: 12,
                ),
          );
        }

        final presence = snapshot.data ?? PresenceSnapshot.offline(userId);
        final isOnline = presence.isOnline;
        final lastSeen = presence.lastSeenAt;

        if (isOnline) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: dotSize,
                height: dotSize,
                decoration: const BoxDecoration(
                  color: Color(0xFF22C55E), // Vert succès
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'En ligne',
                style: textStyle ??
                    AppTextStyles.style(
                      color: const Color(0xFF22C55E),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
              ),
            ],
          );
        } else {
          if (lastSeen == null) {
            return Text(
              'Hors ligne',
              style: textStyle ??
                  AppTextStyles.style(
                    color: AppColors.textGrey,
                    fontSize: 12,
                  ),
            );
          }

          final timeString = timeago.format(lastSeen, locale: 'fr');

          return Text(
            'En ligne $timeString',
            style: textStyle ??
                AppTextStyles.style(
                  color: AppColors.textGrey,
                  fontSize: 12,
                ),
          );
        }
      },
    );
  }
}
