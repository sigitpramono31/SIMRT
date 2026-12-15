import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/date_time_helper.dart';
import '../../models/booking_model.dart';
import '../../models/room_model.dart';
import '../../state/app_state.dart';
import '../../widgets/room_session_sheet.dart';
import '../../widgets/status_badge.dart';

class PeminjamDashboardTab extends StatelessWidget {
  final AppState appState;
  final void Function(
    RoomModel room, {
    DateTime? date,
    String? session,
  }) onQuickBook;
  final VoidCallback onOpenRoomsTab;
  final VoidCallback onOpenScheduleTab;
  final VoidCallback onOpenBookTab;
  final VoidCallback onOpenMyBookingsTab;

  const PeminjamDashboardTab({
    super.key,
    required this.appState,
    required this.onQuickBook,
    required this.onOpenRoomsTab,
    required this.onOpenScheduleTab,
    required this.onOpenBookTab,
    required this.onOpenMyBookingsTab,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final user = appState.currentUser!;
    final ongoing = appState.ongoingBooking;
    final upcoming = appState.upcomingBooking;
    final availableRooms = appState.availableRoomsNow;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header ringkas dengan motif lingkaran halus
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            color: AppTheme.brandPrimary,
            child: Stack(
              children: [
                Positioned(
                  right: -28,
                  top: -32,
                  child: Container(
                    width: 136,
                    height: 136,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                Positioned(
                  right: 36,
                  bottom: -48,
                  child: Container(
                    width: 108,
                    height: 108,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Selamat datang, ${user.fullName}',
                        style: textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${user.unit} · ${user.roleLabel}',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppTheme.onBrandMuted,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppTheme.brandPrimary,
                            ),
                            onPressed: onOpenBookTab,
                            child: const Text('Ajukan'),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(
                                color: AppTheme.onBrandBorder,
                              ),
                            ),
                            onPressed: onOpenScheduleTab,
                            child: const Text('Lihat Jadwal'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (appState.errorMessage != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.dangerSoft,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.dangerBorder),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.wifi_off,
                  color: AppTheme.dangerPrimary,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    appState.errorMessage!,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppTheme.dangerPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => appState.refreshAllData(),
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Jadwal Aktif',
                value: '${appState.activeBookingsCount}',
                icon: Icons.event_available,
                iconColor: AppTheme.brandPrimary,
                iconBg: AppTheme.brandSoft,
                onTap: onOpenMyBookingsTab,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _KpiCard(
                label: 'Ruangan Tersedia',
                value: '${availableRooms.length}',
                icon: Icons.meeting_room,
                iconColor: AppTheme.successPrimary,
                iconBg: AppTheme.successSoft,
                onTap: onOpenRoomsTab,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _ScheduleSummaryCard(
          title: 'Sedang Berlangsung',
          booking: ongoing,
          emptyText: 'Tidak ada penggunaan ruangan saat ini.',
          highlightPrimary: true,
        ),
        const SizedBox(height: 12),
        _ScheduleSummaryCard(
          title: 'Jadwal Terdekat',
          booking: upcoming,
          emptyText: 'Belum ada jadwal peminjaman mendatang.',
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Ruangan Tersedia (${availableRooms.length})',
                style: textTheme.titleMedium?.copyWith(
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
            ),
            TextButton(
              onPressed: onOpenRoomsTab,
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (availableRooms.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Belum ada ruangan kosong pada saat ini.',
                style: textTheme.bodySmall,
              ),
            ),
          )
        else
          ...availableRooms.take(5).map(
                (room) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      room.name,
                                      style: textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${room.location} · ${room.capacity} org',
                                      style: textTheme.bodySmall?.copyWith(
                                        fontFeatures: AppTheme.tabularNums,
                                      ),
                                    ),
                                    if (room.nextSessionLabel.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Sesi terdekat: ${room.nextSessionLabel} WIB',
                                        style: textTheme.labelMedium?.copyWith(
                                          color: AppTheme.brandPrimary,
                                          fontFeatures: AppTheme.tabularNums,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge(
                                label: room.statusCode == 'TERSEDIA'
                                    ? 'Tersedia'
                                    : room.statusLabel,
                                code: room.statusCode,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () => showRoomSessionSheet(
                              context: context,
                              appState: appState,
                              room: room,
                              onSelectSlot: (date, session) => onQuickBook(
                                room,
                                date: date,
                                session: session,
                              ),
                            ),
                            child: const Text('Jadwal Sesi'),
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: () => onQuickBook(room),
                            child: const Text('Ajukan'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ],
    );
  }
}

class _ScheduleSummaryCard extends StatelessWidget {
  final String title;
  final BookingModel? booking;
  final String emptyText;
  final bool highlightPrimary;

  const _ScheduleSummaryCard({
    required this.title,
    required this.booking,
    required this.emptyText,
    this.highlightPrimary = false,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final b = booking;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: textTheme.titleSmall,
                  ),
                ),
                if (b != null) ...[
                  const SizedBox(width: 8),
                  StatusBadge(label: b.statusLabel, code: b.status),
                ],
              ],
            ),
            const SizedBox(height: 8),
            if (b == null)
              Text(emptyText, style: textTheme.bodySmall)
            else ...[
              Text(
                '${b.roomName} · ${b.title}',
                style: textTheme.titleSmall?.copyWith(
                  color: highlightPrimary
                      ? AppTheme.brandPrimary
                      : AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${DateTimeHelper.toReadableDate(b.date)} · ${b.startTime}–${b.endTime} WIB',
                style: textTheme.bodySmall?.copyWith(
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final VoidCallback onTap;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, color: iconColor, size: 19),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    value,
                    style: textTheme.headlineSmall?.copyWith(
                      fontSize: 28,
                      height: 1.15,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(label, style: textTheme.labelSmall),
            ],
          ),
        ),
      ),
    );
  }
}
