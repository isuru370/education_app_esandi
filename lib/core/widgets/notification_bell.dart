import 'package:flutter/material.dart';

import '../services/notification_service.dart';

/// Bell icon with a red unread-count badge.
class NotificationBell extends StatelessWidget {
  final VoidCallback onPressed;

  const NotificationBell({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DateTime?>(
      stream: NotificationService.readAtStream(),
      builder: (context, readAtSnap) {
        return StreamBuilder<List<AppNotification>>(
          stream: NotificationService.streamForCurrentUser(),
          builder: (context, snap) {
            final ready = snap.hasData &&
                readAtSnap.connectionState != ConnectionState.waiting;
            final count = ready
                ? NotificationService.unreadCount(snap.data!, readAtSnap.data)
                : 0;
            return IconButton(
              onPressed: onPressed,
              tooltip: 'Notifications',
              icon: Badge(
                isLabelVisible: count > 0,
                label: Text(count > 9 ? '9+' : '$count'),
                child: const Icon(
                  Icons.notifications_outlined,
                  color: Color(0xFF4B5563),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
