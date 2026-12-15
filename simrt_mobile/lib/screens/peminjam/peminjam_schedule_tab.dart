import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/date_time_helper.dart';
import '../../models/booking_model.dart';
import '../../state/app_state.dart';
import '../../widgets/status_badge.dart';

class PeminjamScheduleTab extends StatefulWidget {
  final AppState appState;

  const PeminjamScheduleTab({super.key, required this.appState});

  @override
  State<PeminjamScheduleTab> createState() => _PeminjamScheduleTabState();
}

class _PeminjamScheduleTabState extends State<PeminjamScheduleTab> {
  String _mode = 'HARIAN'; // HARIAN | MINGGUAN
  DateTime _startDate = DateTime.now();
  String _selectedRoomId = 'ALL';

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _startDate = picked);
    }
  }

  List<DateTime> _daysForMode() {
    final base = DateTime(_startDate.year, _startDate.month, _startDate.day);
    final count = _mode == 'MINGGUAN' ? 7 : 1;
    return List.generate(count, (i) => base.add(Duration(days: i)));
  }

  List<BookingModel> _bookingsForDay(DateTime day) {
    final iso = DateTimeHelper.toIsoDate(day);
    final list = widget.appState.bookings.where((b) {
      final activeStatus = b.status == 'DISETUJUI' || b.status == 'BERLANGSUNG';
      final matchDate = b.date == iso;
      final matchRoom =
          _selectedRoomId == 'ALL' || b.roomId == _selectedRoomId;
      return activeStatus && matchDate && matchRoom;
    }).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final allRooms = widget.appState.rooms;
    if (_selectedRoomId != 'ALL' &&
        !allRooms.any((r) => r.id == _selectedRoomId)) {
      _selectedRoomId = 'ALL';
    }
    final days = _daysForMode();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'HARIAN', label: Text('Harian')),
            ButtonSegment(value: 'MINGGUAN', label: Text('Mingguan')),
          ],
          selected: {_mode},
          onSelectionChanged: (s) => setState(() => _mode = s.first),
        ),
        const SizedBox(height: 12),
        Text(
          'Jadwal peminjaman Anda. Detail peminjaman hanya terlihat oleh pemilik dan admin.',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Mulai Tanggal', style: textTheme.titleSmall),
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
                    DateTimeHelper.toDisplayDate(_startDate),
                    style: textTheme.bodyLarge?.copyWith(
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ),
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
        ...days.map((day) {
          final items = _bookingsForDay(day);
          final iso = DateTimeHelper.toIsoDate(day);
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      DateTimeHelper.toReadableDate(iso),
                      style: textTheme.titleSmall?.copyWith(
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (items.isEmpty)
                      Text(
                        'Tidak ada jadwal peminjaman.',
                        style: textTheme.bodySmall,
                      )
                    else
                      ...items.map((b) => _buildScheduleItem(b, textTheme)),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildScheduleItem(BookingModel b, TextTheme textTheme) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(b.roomName, style: textTheme.titleSmall)),
              const SizedBox(width: 8),
              StatusBadge(label: b.statusLabel, code: b.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${b.startTime}–${b.endTime} WIB',
            style: textTheme.labelMedium?.copyWith(
              color: AppTheme.brandPrimary,
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
          const SizedBox(height: 4),
          Text(b.title, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}
