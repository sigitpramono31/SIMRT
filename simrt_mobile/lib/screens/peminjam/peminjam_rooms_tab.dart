import 'package:flutter/material.dart';
import '../../core/date_time_helper.dart';
import '../../models/room_model.dart';
import '../../state/app_state.dart';
import '../../widgets/status_badge.dart';

class PeminjamRoomsTab extends StatefulWidget {
  final AppState appState;
  final void Function(
    RoomModel room, {
    DateTime? date,
    TimeOfDay? start,
    TimeOfDay? end,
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
  final TextEditingController _searchController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 11, minute: 0);
  String _selectedLocation = 'ALL';
  String _searchQuery = '';
  int _minCapacity = 0;
  bool _filterApplied = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
      });
    }
  }

  Future<void> _applyFilter() async {
    if (!DateTimeHelper.isEndAfterStart(_startTime, _endTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jam selesai harus lebih akhir dari jam mulai.'),
        ),
      );
      return;
    }

    final err = await widget.appState.applyRoomFilter(
      date: DateTimeHelper.toIsoDate(_selectedDate),
      start: DateTimeHelper.toTime24(_startTime),
      end: DateTimeHelper.toTime24(_endTime),
      minCapacity: _minCapacity,
      location: _selectedLocation,
    );

    if (!mounted) return;
    setState(() => _filterApplied = true);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _resetFilter() async {
    setState(() {
      _selectedDate = DateTime.now();
      _startTime = const TimeOfDay(hour: 9, minute: 0);
      _endTime = const TimeOfDay(hour: 11, minute: 0);
      _selectedLocation = 'ALL';
      _searchController.clear();
      _searchQuery = '';
      _minCapacity = 0;
      _filterApplied = false;
    });
    await widget.appState.refreshAllData();
  }

  @override
  Widget build(BuildContext context) {
    final locations = ['ALL', ...widget.appState.availableLocations];
    if (!locations.contains(_selectedLocation)) {
      _selectedLocation = 'ALL';
    }

    final rooms = _filterApplied
        ? widget.appState.filteredRooms
        : widget.appState.rooms;
    final query = _searchQuery.trim().toLowerCase();
    final matchingRooms = rooms.where((room) {
      if (query.isEmpty) return true;
      return room.id.toLowerCase().contains(query) ||
          room.name.toLowerCase().contains(query) ||
          room.location.toLowerCase().contains(query) ||
          room.floor.toLowerCase().contains(query);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Filter Ketersediaan Ruangan',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: const InputDecoration(
                    labelText: 'Cari kode, nama, atau lokasi',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(DateTimeHelper.toDisplayDate(_selectedDate)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickTime(isStart: true),
                        icon: const Icon(Icons.schedule, size: 16),
                        label: Text(DateTimeHelper.toTime24(_startTime)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickTime(isStart: false),
                        icon: const Icon(Icons.schedule, size: 16),
                        label: Text(DateTimeHelper.toTime24(_endTime)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedLocation,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Lokasi',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        items: locations
                            .map(
                              (b) => DropdownMenuItem(
                                value: b,
                                child: Text(
                                  b == 'ALL' ? 'Semua Lokasi' : b,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedLocation = val);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<int>(
                        initialValue: _minCapacity,
                        decoration: const InputDecoration(
                          labelText: 'Kapasitas',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('Semua')),
                          DropdownMenuItem(value: 10, child: Text('≥ 10 org')),
                          DropdownMenuItem(value: 20, child: Text('≥ 20 org')),
                          DropdownMenuItem(value: 50, child: Text('≥ 50 org')),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _minCapacity = val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed:
                            widget.appState.loading ? null : _applyFilter,
                        icon: const Icon(Icons.search, size: 18),
                        label: const Text('Terapkan Filter'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: widget.appState.loading ? null : _resetFilter,
                      child: const Text('Reset'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (widget.appState.loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (matchingRooms.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Tidak ada ruangan yang cocok dengan pencarian atau filter.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF64748B)),
              ),
            ),
          )
        else
          ...matchingRooms.map((room) => _buildRoomCard(room)),
      ],
    );
  }

  Widget _buildRoomCard(RoomModel room) {
    final blocked = room.maintenanceMode ||
        room.statusCode == 'TERISI' ||
        room.statusCode == 'SUDAH_DIPINJAM';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Kode ${room.id}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${room.location} · ${room.floor} · Kapasitas ${room.capacity} org',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusBadge(label: room.statusLabel, code: room.statusCode),
                ],
              ),
              if (room.statusDetail.isNotEmpty ||
                  room.maintenanceReason.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  room.maintenanceMode
                      ? 'Ditutup sementara: ${room.maintenanceReason}'
                      : room.statusDetail,
                  style: TextStyle(
                    fontSize: 12,
                    color: room.maintenanceMode
                        ? const Color(0xFF991B1B)
                        : const Color(0xFF475569),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: blocked
                      ? null
                      : () => widget.onQuickBook(
                            room,
                            date: _selectedDate,
                            start: _startTime,
                            end: _endTime,
                          ),
                  icon: const Icon(Icons.event_available, size: 18),
                  label: Text(
                    room.maintenanceMode
                        ? 'Sedang Maintenance'
                        : blocked
                            ? 'Sudah Terkunci'
                            : 'Ajukan Ruangan',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
