import 'package:flutter/material.dart';
import '../core/app_theme.dart';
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
          final textTheme = Theme.of(context).textTheme;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.6,
            minChildSize: 0.4,
            maxChildSize: 0.9,
            builder: (context, scrollController) {
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Notifikasi',
                            style: textTheme.titleMedium,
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
                  const Divider(),
                  Expanded(
                    child: items.isEmpty
                        ? Center(
                            child: Text(
                              'Belum ada notifikasi.',
                              style: textTheme.bodySmall,
                            ),
                          )
                        : ListView(
                            controller: scrollController,
                            padding: const EdgeInsets.all(16),
                            children: [
                              Card(
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  children: [
                                    for (int i = 0; i < items.length; i++) ...[
                                      if (i > 0)
                                        const Divider(indent: 16, endIndent: 16),
                                      _NotificationTile(items[i]),
                                    ],
                                  ],
                                ),
                              ),
                            ],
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
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      color: item.read ? AppTheme.surfaceCard : AppTheme.brandSoft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 6, right: 12),
            decoration: BoxDecoration(
              color: item.read ? AppTheme.borderStrong : accent,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      item.timeLabel,
                      style: textTheme.labelSmall?.copyWith(
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  item.message,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppTheme.textPrimary,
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
        return AppTheme.dangerPrimary;
      case 'WARNING':
        return AppTheme.warningPrimary;
      default:
        return AppTheme.brandPrimary;
    }
  }
}
