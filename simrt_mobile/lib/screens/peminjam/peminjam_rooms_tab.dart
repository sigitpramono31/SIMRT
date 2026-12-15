import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/date_time_helper.dart';
import '../../models/room_model.dart';
import '../../state/app_state.dart';
import '../../widgets/room_session_sheet.dart';
import '../../widgets/status_badge.dart';

class PeminjamRoomsTab extends StatefulWidget {
  final AppState appState;
  final void Function(
    RoomModel room, {
    DateTime? date,
    String? session,
  }) onQuickBook;

  const PeminjamRoomsTab({
    super.key,
    required this.appState,
    required this.onQuickBook,
  });

  @override
  State<PeminjamRoomsTab> createState() => _PeminjamRoomsTabState();
}

class _PeminjamRoomsTabState extends State<PeminjamRoomsTab> {
  DateTime _selectedDate = DateTime.now();
  late String _selectedSession;
  String _selectedRoomId = 'ALL';
  bool _filterApplied = false;

  @override
  void initState() {
    super.initState();
    _selectedSession = DateTimeHelper.defaultSessionForDate(_selectedDate);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _applyFilter() async {
    final (start, end) = DateTimeHelper.splitSession(_selectedSession);
    final err = await widget.appState.applyRoomFilter(
      date: DateTimeHelper.toIsoDate(_selectedDate),
      start: start,
      end: end,
      minCapacity: 0,
      building: 'ALL',
    );

    if (!mounted) return;
    setState(() => _filterApplied = true);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final allRooms = widget.appState.rooms;
    if (_selectedRoomId != 'ALL' &&
        !allRooms.any((r) => r.id == _selectedRoomId)) {
      _selectedRoomId = 'ALL';
    }

    final baseList = _filterApplied ? widget.appState.filteredRooms : allRooms;
    final visibleRooms = _selectedRoomId == 'ALL'
        ? baseList
        : baseList.where((r) => r.id == _selectedRoomId).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Form Filter selaras peminjam/ruangan.zul: Tanggal, Sesi, Ruangan
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Tanggal', style: textTheme.titleSmall),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(
                    DateTimeHelper.toDisplayDate(_selectedDate),
                    style: textTheme.bodyLarge?.copyWith(
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Sesi', style: textTheme.titleSmall),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedSession,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    hintText: 'Pilih sesi satu jam…',
                    prefixIcon: Icon(Icons.schedule),
                  ),
                  items: DateTimeHelper.sessionOptions
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(
                            DateTimeHelper.formatSessionLabel(s),
                            style: const TextStyle(
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedSession = val);
                  },
                ),
                const SizedBox(height: 16),
                Text('Ruangan', style: textTheme.titleSmall),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedRoomId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.meeting_room_outlined),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'ALL',
                      child: Text('Semua Ruangan'),
                    ),
                    ...allRooms.map(
                      (r) => DropdownMenuItem(
                        value: r.id,
                        child: Text(r.name, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedRoomId = val);
                  },
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: widget.appState.loading ? null : _applyFilter,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Tampilkan Ruangan'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (widget.appState.loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (visibleRooms.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Tidak ada ruangan yang sesuai filter.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
            ),
          )
        else
          ...visibleRooms.map((r) => _buildRoomCard(r, textTheme)),
      ],
    );
  }

  Widget _buildRoomCard(RoomModel room, TextTheme textTheme) {
    final blocked = room.maintenanceMode ||
        room.statusCode == 'TERISI' ||
        room.statusCode == 'SUDAH_DIPINJAM';

    String badgeText = room.statusLabel;
    if (room.statusCode == 'RUSAK' || room.maintenanceMode) {
      badgeText = 'Pemeliharaan';
    } else if (room.statusCode == 'TERISI') {
      badgeText = 'Sedang Dipakai';
    } else if (room.statusCode == 'SUDAH_DIPINJAM') {
      badgeText = 'Sudah Dipesan';
    }

    return Padding(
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
                        Text(room.name, style: textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          '${room.location} · Kapasitas ${room.capacity} org',
                          style: textTheme.bodySmall?.copyWith(
                            fontFeatures: AppTheme.tabularNums,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(
                    label: badgeText,
                    code: room.maintenanceMode ? 'RUSAK' : room.statusCode,
                  ),
                ],
              ),
              if (blocked &&
                  (room.statusDetail.isNotEmpty ||
                      room.maintenanceReason.isNotEmpty)) ...[
                const SizedBox(height: 8),
                Text(
                  room.maintenanceMode
                      ? 'Pemeliharaan: ${room.maintenanceReason}'
                      : room.statusDetail,
                  style: textTheme.bodySmall?.copyWith(
                    color: room.maintenanceMode
                        ? AppTheme.dangerPrimary
                        : AppTheme.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => showRoomSessionSheet(
                  context: context,
                  appState: widget.appState,
                  room: room,
                  initialDate: _selectedDate,
                  onSelectSlot: (date, session) => widget.onQuickBook(
                    room,
                    date: date,
                    session: session,
                  ),
                ),
                child: const Text('Cek Jadwal Sesi'),
              ),
              if (!blocked) ...[
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => widget.onQuickBook(
                    room,
                    date: _selectedDate,
                    session: _selectedSession,
                  ),
                  child: const Text('Ajukan'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
