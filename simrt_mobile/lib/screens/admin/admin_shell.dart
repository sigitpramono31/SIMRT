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
    final titles = ['Dashboard Admin', 'Persetujuan', 'Ruangan & Maintenance'];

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
            icon: Icon(Icons.check_circle_outline),
            selectedIcon: Icon(Icons.check_circle),
            label: 'Persetujuan',
          ),
          NavigationDestination(
            icon: Icon(Icons.build_outlined),
            selectedIcon: Icon(Icons.build),
            label: 'Ruangan',
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final pending = widget.appState.bookings
        .where((b) => b.status == 'MENUNGGU')
        .toList();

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
                  Text('Antrean menunggu persetujuan: ${pending.length}'),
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
      if (pending.isEmpty) {
        return ListView(
          padding: const EdgeInsets.all(24),
          children: const [
            Center(child: Text('Tidak ada pengajuan yang menunggu persetujuan.')),
          ],
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: pending.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          final b = pending[i];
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

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: widget.appState.rooms.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final room = widget.appState.rooms[i];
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
