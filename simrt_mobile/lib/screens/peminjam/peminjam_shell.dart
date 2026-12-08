import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../widgets/status_badge.dart';

class PeminjamShell extends StatefulWidget {
  final AppState appState;

  const PeminjamShell({super.key, required this.appState});

  @override
  State<PeminjamShell> createState() => _PeminjamShellState();
}

class _PeminjamShellState extends State<PeminjamShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final user = widget.appState.currentUser!;
    final titles = [
      'Dashboard',
      'Daftar Ruangan',
      'Ajukan Peminjaman',
      'Pengajuan Saya',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_index]),
        actions: [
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
        child: _buildBody(user.fullName),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.meeting_room_outlined),
            selectedIcon: Icon(Icons.meeting_room),
            label: 'Ruangan',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Ajukan',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Pengajuan',
          ),
        ],
      ),
    );
  }

  Widget _buildBody(String userName) {
    switch (_index) {
      case 0:
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halo, $userName',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Ruangan terdata: ${widget.appState.rooms.length} · Pengajuan Anda: ${widget.appState.bookings.length}',
                      style: const TextStyle(color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Status siklus hidup Android: ${widget.appState.lastLifecycleEvent}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.appState.errorMessage != null) ...[
              const SizedBox(height: 12),
              Card(
                color: const Color(0xFFFEE2E2),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    widget.appState.errorMessage!,
                    style: const TextStyle(color: Color(0xFF991B1B)),
                  ),
                ),
              ),
            ],
          ],
        );
      case 1:
        if (widget.appState.rooms.isEmpty) {
          return ListView(
            padding: const EdgeInsets.all(24),
            children: const [
              Center(
                child: Text(
                  'Belum ada data ruangan. Pastikan REST API /api/rooms sudah aktif.',
                  textAlign: TextAlign.center,
                ),
              ),
            ],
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
                title: Text(
                  room.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${room.building} · ${room.floor} · ${room.capacity} org',
                ),
                trailing: StatusBadge(
                  label: room.statusLabel,
                  code: room.statusCode,
                ),
              ),
            );
          },
        );
      case 2:
        return ListView(
          padding: const EdgeInsets.all(16),
          children: const [
            Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Form Ajukan Peminjaman (Fase 2 — Anggota 2). Akan dihubungkan ke POST /api/bookings.',
                ),
              ),
            ),
          ],
        );
      default:
        if (widget.appState.bookings.isEmpty) {
          return ListView(
            padding: const EdgeInsets.all(24),
            children: const [
              Center(child: Text('Belum ada pengajuan peminjaman.')),
            ],
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: widget.appState.bookings.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final b = widget.appState.bookings[i];
            return Card(
              child: ListTile(
                title: Text(
                  b.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${b.roomName} · ${b.date} (${b.startTime}–${b.endTime})',
                ),
                trailing: StatusBadge(label: b.statusLabel, code: b.status),
              ),
            );
          },
        );
    }
  }
}
