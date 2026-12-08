import 'package:flutter/material.dart';
import '../models/notification_model.dart';
import '../state/app_state.dart';

Future<void> showNotificationSheet(BuildContext context, AppState appState) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      return AnimatedBuilder(
        animation: appState,
        builder: (context, _) {
          final items = appState.notifications;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.65,
            minChildSize: 0.4,
            maxChildSize: 0.9,
            builder: (context, scrollController) {
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Pusat Notifikasi',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (appState.unreadNotificationCount > 0)
                          TextButton.icon(
                            onPressed: () async {
                              final err =
                                  await appState.markAllNotificationsRead();
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    err ?? 'Semua notifikasi ditandai dibaca.',
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.done_all, size: 18),
                            label: const Text('Tandai dibaca'),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: items.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada notifikasi.',
                              style: TextStyle(color: Color(0xFF64748B)),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.all(16),
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, i) => _NotificationTile(items[i]),
                          ),
                  ),
                ],
              );
            },
          );
        },
      );
    },
  );
}

class _NotificationTile extends StatelessWidget {
  final NotificationModel item;

  const _NotificationTile(this.item);

  @override
  Widget build(BuildContext context) {
    final accent = _accentColor(item.category);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: item.read ? Colors.white : const Color(0xFFF0FDFA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.read ? const Color(0xFFE2E8F0) : const Color(0xFF99F6E4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(top: 5, right: 10),
            decoration: BoxDecoration(
              color: item.read ? const Color(0xFFCBD5E1) : accent,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Text(
                      item.timeLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  item.message,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF334155),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _accentColor(String category) {
    switch (category.toUpperCase()) {
      case 'URGENT':
        return const Color(0xFFDC2626);
      case 'WARNING':
        return const Color(0xFFD97706);
      default:
        return const Color(0xFF0F766E);
    }
  }
}
