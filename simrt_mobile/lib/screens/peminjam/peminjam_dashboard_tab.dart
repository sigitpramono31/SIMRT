import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../models/room_model.dart';
import '../../state/app_state.dart';
import '../../widgets/status_badge.dart';

class PeminjamDashboardTab extends StatelessWidget {
  final AppState appState;
  final void Function(RoomModel room) onQuickBook;
  final VoidCallback onOpenRoomsTab;
  final VoidCallback onOpenMyBookingsTab;

  const PeminjamDashboardTab({
    super.key,
    required this.appState,
    required this.onQuickBook,
    required this.onOpenRoomsTab,
    required this.onOpenMyBookingsTab,
  });

  @override
  Widget build(BuildContext context) {
    final user = appState.currentUser!;
    final nextBooking = appState.nextActiveBooking;
    final availableRooms = appState.availableRoomsNow;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: AppTheme.brandPrimary,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selamat datang, ${user.fullName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${user.unit} · ${user.roleLabel}',
                  style: const TextStyle(
                    color: Color(0xFFCCFBF1),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Lifecycle Android: ${appState.lastLifecycleEvent}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (appState.errorMessage != null) ...[
          const SizedBox(height: 12),
          Card(
            color: const Color(0xFFFEE2E2),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.wifi_off, color: Color(0xFF991B1B)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      appState.errorMessage!,
                      style: const TextStyle(
                        color: Color(0xFF991B1B),
                        fontSize: 13,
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
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Menunggu Persetujuan',
                value: '${appState.pendingBookingsCount}',
                icon: Icons.hourglass_top,
                color: const Color(0xFFD97706),
                onTap: onOpenMyBookingsTab,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiCard(
                label: 'Ruangan Siap',
                value: '${availableRooms.length}',
                icon: Icons.meeting_room,
                color: AppTheme.brandPrimary,
                onTap: onOpenRoomsTab,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Jadwal Aktif / Terdekat',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: onOpenMyBookingsTab,
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        if (nextBooking == null)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Belum ada peminjaman aktif saat ini. Pilih ruangan di bawah untuk mengajukan.',
                style: TextStyle(color: Color(0xFF64748B)),
              ),
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          nextBooking.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      StatusBadge(
                        label: nextBooking.statusLabel,
                        code: nextBooking.status,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${nextBooking.roomName} · ${nextBooking.date} · ${nextBooking.startTime}–${nextBooking.endTime} WIB',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Ruangan Tersedia Sekarang',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: onOpenRoomsTab,
              child: const Text('Filter Ruangan'),
            ),
          ],
        ),
        if (availableRooms.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Belum ada data ruangan tersedia. Tarik ke bawah untuk memuat ulang dari server.',
                style: TextStyle(color: Color(0xFF64748B)),
              ),
            ),
          )
        else
          ...availableRooms.take(5).map(
                (room) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  room.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${room.building} · ${room.floor} · ${room.capacity} org',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                StatusBadge(
                                  label: room.statusLabel,
                                  code: room.statusCode,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonal(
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

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
