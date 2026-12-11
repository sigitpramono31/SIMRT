import 'package:flutter/material.dart';
import '../../state/app_state.dart';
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

    return Scaffold(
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
            onPressed: () => widget.appState.logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => widget.appState.refreshAllData(),
        child: _buildBody(),
      ),
      bottomNavigationBar: NavigationBar(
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
    );
  }

  Widget _buildBody() {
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
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ringkasan Admin SIMRT',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Jadwal terkonfirmasi/berlangsung: ${scheduledBookings.length}',
                  ),
                  Text('Total ruangan: ${widget.appState.rooms.length}'),
                  Text('Total pengajuan: ${widget.appState.bookings.length}'),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (_index == 1) {
      if (scheduledBookings.isEmpty) {
        return ListView(
          padding: const EdgeInsets.all(24),
          children: const [
            Center(child: Text('Belum ada jadwal terkonfirmasi.')),
          ],
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: scheduledBookings.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          final b = scheduledBookings[i];
          return Card(
            child: ListTile(
              title: Text(b.title),
              subtitle: Text(
                '${b.borrowerName} · ${b.roomName}\n${b.date} (${b.startTime}–${b.endTime})',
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
        children: const [
          Text(
            'Status ruangan hanya untuk pemantauan. Pengaturan maintenance belum tersedia di aplikasi mobile.',
          ),
          SizedBox(height: 16),
          Center(child: Text('Belum ada data ruangan.')),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: widget.appState.rooms.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        if (i == 0) {
          return const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Text(
              'Status ruangan hanya untuk pemantauan. Pengaturan maintenance belum tersedia di aplikasi mobile.',
            ),
          );
        }
        final room = widget.appState.rooms[i - 1];
        return Card(
          child: ListTile(
            title: Text(room.name),
            subtitle: Text('${room.building} · ${room.floor}'),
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
