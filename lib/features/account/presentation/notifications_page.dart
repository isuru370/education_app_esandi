import 'package:flutter/material.dart';

import '../../../core/services/notification_service.dart';

/// Notification list. Opening it marks everything as read.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  /// Read time when the page opened, so new items stay highlighted
  /// while the user is looking at them.
  DateTime? _readAtOnOpen;
  bool _readAtLoaded = false;

  @override
  void initState() {
    super.initState();
    NotificationService.readAtStream().first.then((value) {
      if (!mounted) return;
      setState(() {
        _readAtOnOpen = value;
        _readAtLoaded = true;
      });
      NotificationService.markAllRead().catchError((_) {});
    });
  }

  String _ago(DateTime? time) {
    if (time == null) return '';
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes} min ago';
    if (diff.inDays < 1) return '${diff.inHours} h ago';
    if (diff.inDays < 7) return '${diff.inDays} d ago';
    return '${time.day}/${time.month}/${time.year}';
  }

  IconData _icon(String type) {
    switch (type) {
      case 'order':
        return Icons.local_shipping_outlined;
      case 'exam':
        return Icons.description_outlined;
      case 'premium':
        return Icons.workspace_premium_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: StreamBuilder<List<AppNotification>>(
        stream: NotificationService.streamForCurrentUser(),
        builder: (context, snapshot) {
          if (!snapshot.hasData && !snapshot.hasError || !_readAtLoaded) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data ?? const <AppNotification>[];
          if (items.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_none,
                    size: 64,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    snapshot.hasError
                        ? 'Could not load notifications'
                        : 'No notifications yet',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            );
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final n = items[index];
              final isNew = _readAtOnOpen == null ||
                  (n.createdAt != null && n.createdAt!.isAfter(_readAtOnOpen!));
              return Container(
                color: isNew
                    ? const Color(0xFF4F46E5).withValues(alpha: 0.05)
                    : null,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(
                      0xFF4F46E5,
                    ).withValues(alpha: 0.1),
                    child: Icon(_icon(n.type), color: const Color(0xFF4F46E5)),
                  ),
                  title: Text(
                    n.title,
                    style: TextStyle(
                      fontWeight: isNew ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(n.body),
                  isThreeLine: n.body.length > 40,
                  trailing: Text(
                    _ago(n.createdAt),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
