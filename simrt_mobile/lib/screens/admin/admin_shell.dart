import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/date_time_helper.dart';
import '../../state/app_state.dart';
import '../../widgets/confirm_logout_dialog.dart';
import '../../widgets/notification_sheet.dart';
import '../../widgets/status_badge.dart';

/// Modul Admin (area kerja Anggota 1 pada branch `feat/mobile-admin`)
class AdminShell extends StatefulWidget {
  final AppState appState;

  const AdminShell({super.key, required this.appState});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final titles = ['Dashboard Admin', 'Jadwal', 'Status Ruangan'];

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) {
          setState(() => _index = 0);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titles[_index]),
          actions: [
            IconButton(
              tooltip: 'Notifikasi',
              onPressed: () => showNotificationSheet(context, widget.appState),
              icon: Badge(
                isLabelVisible: widget.appState.unreadNotificationCount > 0,
                label: Text('${widget.appState.unreadNotificationCount}'),
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: () => widget.appState.refreshAllData(),
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: 'Keluar',
              onPressed: () =>
                  showConfirmLogoutDialog(context, widget.appState),
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () => widget.appState.refreshAllData(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppTheme.maxContentWidth,
              ),
              child: _buildBody(Theme.of(context).textTheme),
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppTheme.borderColor)),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: 'Dashboard',
              ),
              NavigationDestination(
                icon: Icon(Icons.event_available_outlined),
                selectedIcon: Icon(Icons.event_available),
                label: 'Jadwal',
              ),
              NavigationDestination(
                icon: Icon(Icons.meeting_room_outlined),
                selectedIcon: Icon(Icons.meeting_room),
                label: 'Ruangan',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(TextTheme textTheme) {
    final scheduledBookings = widget.appState.bookings
        .where((b) => b.status == 'DISETUJUI' || b.status == 'BERLANGSUNG')
        .toList()
      ..sort((a, b) {
        final dateComparison = a.date.compareTo(b.date);
        return dateComparison != 0
            ? dateComparison
            : a.startTime.compareTo(b.startTime);
      });

    if (_index == 0) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppTheme.brandPrimary,
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ringkasan Admin SIMRT',
                  style: textTheme.titleLarge?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 8),
                Text(
                  'Jadwal terkonfirmasi/berlangsung: ${scheduledBookings.length}',
                  style: textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Total ruangan: ${widget.appState.rooms.length} · Total pengajuan: ${widget.appState.bookings.length}',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppTheme.onBrandMuted,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (_index == 1) {
      if (scheduledBookings.isEmpty) {
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: Text(
                'Belum ada jadwal terkonfirmasi.',
                style: textTheme.bodySmall,
              ),
            ),
          ],
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: scheduledBookings.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          final b = scheduledBookings[i];
          return Card(
            child: ListTile(
              title: Text(b.title, style: textTheme.titleSmall),
              subtitle: Text(
                '${b.borrowerName} · ${b.roomName}\n${DateTimeHelper.toReadableDate(b.date)} (${b.startTime}–${b.endTime} WIB)',
                style: textTheme.bodySmall?.copyWith(
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
              isThreeLine: true,
              trailing: StatusBadge(label: b.statusLabel, code: b.status),
            ),
          );
        },
      );
    }

    if (widget.appState.rooms.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Status ruangan hanya untuk pemantauan. Pengaturan maintenance belum tersedia di aplikasi mobile.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Center(
            child: Text('Belum ada data ruangan.', style: textTheme.bodySmall),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: widget.appState.rooms.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'Status ruangan hanya untuk pemantauan. Pengaturan maintenance belum tersedia di aplikasi mobile.',
              style: textTheme.bodySmall,
            ),
          );
        }
        final room = widget.appState.rooms[i - 1];
        return Card(
          child: ListTile(
            title: Text(room.name, style: textTheme.titleSmall),
            subtitle: Text(
              '${room.building} · ${room.floor}',
              style: textTheme.bodySmall,
            ),
            trailing: StatusBadge(
              label: room.maintenanceMode ? 'Maintenance' : room.statusLabel,
              code: room.maintenanceMode ? 'RUSAK' : room.statusCode,
            ),
          ),
        );
      },
    );
  }
}
