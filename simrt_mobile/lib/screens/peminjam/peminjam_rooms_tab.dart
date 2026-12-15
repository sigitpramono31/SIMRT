import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/date_time_helper.dart';
import '../../models/booking_model.dart';
import '../../models/room_model.dart';
import '../../state/app_state.dart';
import '../../widgets/room_session_sheet.dart';
import '../../widgets/status_badge.dart';

class PeminjamRoomsTab extends StatefulWidget {
  final AppState appState;
  final void Function(
    RoomModel? room, {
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
  int _subTab = 0; // 0: Ruang Tersedia, 1: Ruangan Terpakai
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
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      if (_subTab == 0) {
        await _applyFilter();
      }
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
    final user = widget.appState.currentUser;
    final allRooms = widget.appState.rooms;
    if (_selectedRoomId != 'ALL' &&
        !allRooms.any((r) => r.id == _selectedRoomId)) {
      _selectedRoomId = 'ALL';
    }

    final (startTime, _) = DateTimeHelper.splitSession(_selectedSession);
    final pastSession = DateTimeHelper.isPastSession(_selectedDate, startTime);

    final baseList = _filterApplied ? widget.appState.filteredRooms : allRooms;
    final visibleRooms = (_selectedRoomId == 'ALL'
            ? List<RoomModel>.from(baseList)
            : baseList.where((r) => r.id == _selectedRoomId).toList())
      ..sort((a, b) {
        final aMaint = (a.maintenanceMode || a.statusCode == 'RUSAK') ? 1 : 0;
        final bMaint = (b.maintenanceMode || b.statusCode == 'RUSAK') ? 1 : 0;
        return aMaint.compareTo(bMaint);
      });

    final selectedIsoDate = DateTimeHelper.toIsoDate(_selectedDate);
    final usedBookings = widget.appState.bookings.where((b) {
      final active = b.status != 'DIBATALKAN';
      final matchDate = b.date == selectedIsoDate;
      final matchRoom =
          _selectedRoomId == 'ALL' || b.roomId == _selectedRoomId;
      return active && matchDate && matchRoom;
    }).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (user != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: double.infinity,
              color: AppTheme.brandPrimary,
              child: Stack(
                children: [
                  Positioned(
                    right: -24,
                    top: -30,
                    child: Container(
                      width: 144,
                      height: 144,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 42,
                    bottom: -48,
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.fullName,
                          style: textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          user.unit.isEmpty
                              ? user.roleLabel
                              : '${user.unit} · ${user.roleLabel}',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppTheme.onBrandMuted,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppTheme.neutralSoft,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Row(
            children: [
              Expanded(
                child: _SubTabButton(
                  label: 'Ruang Tersedia',
                  selected: _subTab == 0,
                  onTap: () => setState(() => _subTab = 0),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _SubTabButton(
                  label: 'Ruangan Terpakai',
                  selected: _subTab == 1,
                  onTap: () => setState(() => _subTab = 1),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_subTab == 0) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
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
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                              ),
                              icon: const Icon(Icons.calendar_today, size: 16),
                              label: Text(
                                DateTimeHelper.toDisplayDate(_selectedDate),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontFeatures: AppTheme.tabularNums,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Sesi 1 jam', style: textTheme.titleSmall),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedSession,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                                hintText: 'Pilih sesi…',
                              ),
                              items: DateTimeHelper.sessionOptions
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(
                                        s.replaceAll(' - ', '–'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFeatures: AppTheme.tabularNums,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) async {
                                if (val != null) {
                                  setState(() => _selectedSession = val);
                                  await _applyFilter();
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ] else ...[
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
                      DateTimeHelper.toReadableDate(selectedIsoDate),
                      style: textTheme.bodyLarge?.copyWith(
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text('Filter Ruangan', style: textTheme.titleSmall),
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
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_subTab == 0) ...[
          Text('Daftar Ruangan', style: textTheme.titleMedium),
          if (pastSession) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.warningSoft,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.warningBorder),
              ),
              child: Text(
                'Waktu mulai sesi sudah lewat. Pilih sesi berikutnya untuk meminjam.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppTheme.warningPrimary,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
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
            ...visibleRooms.map(
              (r) => _buildRoomCard(r, textTheme, pastSession),
            ),
        ] else ...[
          Text(
            'Ruangan Terpakai · ${DateTimeHelper.toReadableDate(selectedIsoDate)}',
            style: textTheme.titleMedium?.copyWith(
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
          const SizedBox(height: 12),
          if (usedBookings.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Tidak ada jadwal pada tanggal ini.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
              ),
            )
          else
            ...usedBookings.map((b) => _buildUsedBookingCard(b, textTheme)),
        ],
      ],
    );
  }

  Widget _buildRoomCard(
    RoomModel room,
    TextTheme textTheme,
    bool pastSession,
  ) {
    final isMaintenance = room.maintenanceMode || room.statusCode == 'RUSAK';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(room.name, style: textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                '${room.location} · Kapasitas ${room.capacity} org',
                style: textTheme.bodySmall?.copyWith(
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
              if (isMaintenance) ...[
                const SizedBox(height: 8),
                Text(
                  room.maintenanceReason.isNotEmpty
                      ? 'Pemeliharaan: ${room.maintenanceReason}'
                      : 'Ruangan sedang dalam pemeliharaan.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppTheme.dangerPrimary,
                  ),
                ),
              ] else if (!pastSession &&
                  room.statusCode != 'TERSEDIA' &&
                  room.statusDetail.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  room.statusDetail,
                  style: textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: isMaintenance
                    ? null
                    : () => showRoomSessionSheet(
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
                child: Text(isMaintenance ? 'Dalam Pemeliharaan' : 'Cek Sesi'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUsedBookingCard(BookingModel b, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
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
                        Text(b.roomName, style: textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(b.title, style: textTheme.titleSmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(label: b.statusLabel, code: b.status),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${b.startTime}–${b.endTime} WIB · ${b.borrowerName}',
                style: textTheme.bodySmall?.copyWith(
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SubTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.brandPrimary : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? Colors.white : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
