import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/date_time_helper.dart';
import '../../models/booking_model.dart';
import '../../models/room_model.dart';
import '../../state/app_state.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/room_session_sheet.dart';
import '../../widgets/status_badge.dart';

class PeminjamRoomsTab extends StatefulWidget {
  final AppState appState;
  final int refreshNonce;
  final void Function(
    RoomModel? room, {
    DateTime? date,
    String? session,
  }) onQuickBook;

  const PeminjamRoomsTab({
    super.key,
    required this.appState,
    this.refreshNonce = 0,
    required this.onQuickBook,
  });

  @override
  State<PeminjamRoomsTab> createState() => _PeminjamRoomsTabState();
}

class _PeminjamRoomsTabState extends State<PeminjamRoomsTab> {
  int _subTab = 0; // 0: Tersedia, 1: Terpakai
  late DateTime _selectedDate;
  late DateTime _stripStartDate;
  bool _loadingUsed = false;
  bool _hasLoadedUsed = false;
  List<BookingModel> _usedBookings = [];

  // State khusus tab Terpakai (default: semua ruangan & semua tanggal)
  bool _loadingAllUsed = false;
  List<BookingModel> _allUsedBookings = [];
  String _usedFilterRoomId = 'ALL';
  DateTime? _usedFilterDate;

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Jika jam operasional hari ini sudah selesai (>= 16:00), default ke besok
    _selectedDate = now.hour >= 16
        ? DateTime(now.year, now.month, now.day + 1)
        : today;
    _stripStartDate = today;
    _loadUsedBookings();
  }

  @override
  void didUpdateWidget(covariant PeminjamRoomsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshNonce != widget.refreshNonce) {
      _loadUsedBookings(forceRefresh: true);
      if (_subTab == 1) {
        _loadAllUsedBookings(forceRefresh: true);
      }
    }
  }

  List<DateTime> get _stripDates => List.generate(
        5,
        (i) => DateTime(
          _stripStartDate.year,
          _stripStartDate.month,
          _stripStartDate.day + i,
        ),
      );

  Future<void> _loadUsedBookings({bool forceRefresh = false}) async {
    final isoDate = DateTimeHelper.toIsoDate(_selectedDate);
    final cached = widget.appState.cachedUsedBookings(isoDate);
    if (!forceRefresh && cached != null) {
      if (mounted) {
        setState(() {
          _usedBookings = cached;
          _loadingUsed = false;
          _hasLoadedUsed = true;
        });
      }
      return;
    }

    if (mounted) {
      setState(() => _loadingUsed = true);
    }
    final list = await widget.appState.fetchUsedBookingsForDate(
      isoDate,
      forceRefresh: forceRefresh,
    );
    if (!mounted) return;
    if (DateTimeHelper.toIsoDate(_selectedDate) == isoDate) {
      setState(() {
        _usedBookings = list;
        _loadingUsed = false;
        _hasLoadedUsed = true;
      });
    }
  }

  Future<void> _loadAllUsedBookings({bool forceRefresh = false}) async {
    final cached = widget.appState.cachedAllUsedBookings();
    if (!forceRefresh && cached != null) {
      if (mounted) {
        setState(() {
          _allUsedBookings = cached;
          _loadingAllUsed = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() => _loadingAllUsed = true);
    }
    final list = await widget.appState.fetchAllUsedBookings(
      forceRefresh: forceRefresh,
    );
    if (!mounted) return;
    setState(() {
      _allUsedBookings = list;
      _loadingAllUsed = false;
    });
  }

  Future<void> _pickUsedFilterDate() async {
    final today = _today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _usedFilterDate ?? today,
      firstDate: today.subtract(const Duration(days: 90)),
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _usedFilterDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _selectDate(DateTime date) async {
    final normalized = DateTime(date.year, date.month, date.day);
    if (DateTimeHelper.isSameDay(normalized, _selectedDate)) return;

    final stripEnd = DateTime(
      _stripStartDate.year,
      _stripStartDate.month,
      _stripStartDate.day + 4,
    );
    DateTime nextStripStart = _stripStartDate;
    if (normalized.isBefore(_stripStartDate) || normalized.isAfter(stripEnd)) {
      nextStripStart = normalized.isBefore(_today)
          ? normalized
          : (DateTimeHelper.isSameDay(normalized, _today)
              ? _today
              : DateTime(
                  normalized.year,
                  normalized.month,
                  normalized.day - 1,
                ));
    }

    setState(() {
      _selectedDate = normalized;
      _stripStartDate = nextStripStart;
      _hasLoadedUsed = false;
    });

    await _loadUsedBookings();
  }

  Future<void> _pickDate() async {
    final today = _today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _subTab == 0 && _selectedDate.isBefore(today)
          ? today
          : _selectedDate,
      firstDate:
          _subTab == 0 ? today : today.subtract(const Duration(days: 30)),
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) {
      await _selectDate(picked);
    }
  }

  Future<void> _switchSubTab(int index) async {
    if (_subTab == index) return;
    setState(() => _subTab = index);
    if (index == 0 && _selectedDate.isBefore(_today)) {
      await _selectDate(_today);
    } else if (index == 1) {
      await _loadAllUsedBookings();
    }
  }

  /// Mengelompokkan ruangan per gedung urut abjad (A–Z), serta ruangan A–Z di tiap gedung (maintenance di bawah).
  Map<String, List<RoomModel>> _groupRoomsByBuilding(List<RoomModel> rooms) {
    final grouped = <String, List<RoomModel>>{};
    for (final room in rooms) {
      final key = room.building.trim().isEmpty
          ? 'Lainnya'
          : room.building.trim();
      grouped.putIfAbsent(key, () => []).add(room);
    }

    final sortedKeys = grouped.keys.toList()
      ..sort((a, b) {
        if (a == 'Lainnya') return 1;
        if (b == 'Lainnya') return -1;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });

    final sortedMap = <String, List<RoomModel>>{};
    for (final key in sortedKeys) {
      final list = grouped[key]!
        ..sort((a, b) {
          final aMaint = (a.maintenanceMode || a.statusCode == 'RUSAK') ? 1 : 0;
          final bMaint = (b.maintenanceMode || b.statusCode == 'RUSAK') ? 1 : 0;
          if (aMaint != bMaint) return aMaint.compareTo(bMaint);
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      sortedMap[key] = list;
    }
    return sortedMap;
  }

  RoomModel? _findRoomById(String roomId) {
    for (final r in widget.appState.rooms) {
      if (r.id == roomId) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final today = _today;
    final groupedRooms = _groupRoomsByBuilding(widget.appState.rooms);
    final sortedAllRooms = List<RoomModel>.from(widget.appState.rooms)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final usedFilterIso = _usedFilterDate == null
        ? null
        : DateTimeHelper.toIsoDate(_usedFilterDate!);
    final filteredUsedBookings = _allUsedBookings.where((b) {
      if (_usedFilterRoomId != 'ALL' && b.roomId != _usedFilterRoomId) {
        return false;
      }
      if (usedFilterIso != null && b.date != usedFilterIso) {
        return false;
      }
      return true;
    }).toList();
    final hasUsedFilter =
        _usedFilterRoomId != 'ALL' || _usedFilterDate != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        // Underline Sub-Tab: Tersedia | Terpakai
        Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppTheme.borderColor)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _UnderlineTabItem(
                  label: 'Tersedia',
                  selected: _subTab == 0,
                  onTap: () => _switchSubTab(0),
                ),
              ),
              Expanded(
                child: _UnderlineTabItem(
                  label: 'Terpakai',
                  selected: _subTab == 1,
                  onTap: () => _switchSubTab(1),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // KONTEN TAB 1: TERSEDIA (Date strip 5 hari + dikelompokkan per gedung urut A–Z)
        if (_subTab == 0) ...[
          // Baris Bulan & Tahun + ikon kalender
          Row(
            children: [
              Expanded(
                child: Text(
                  DateTimeHelper.toMonthYear(_selectedDate),
                  style: textTheme.titleLarge?.copyWith(
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Pilih Tanggal Lain',
                onPressed: _pickDate,
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.calendar_month_outlined,
                  color: AppTheme.brandPrimary,
                  size: 24,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Date Strip 5 Hari
          Row(
            children: [
              for (int i = 0; i < _stripDates.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _DateStripCard(
                    date: _stripDates[i],
                    isSelected:
                        DateTimeHelper.isSameDay(_stripDates[i], _selectedDate),
                    isToday: DateTimeHelper.isSameDay(_stripDates[i], today),
                    disabled: _stripDates[i].isBefore(today),
                    onTap: () => _selectDate(_stripDates[i]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          if (widget.appState.loading && groupedRooms.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (groupedRooms.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Belum ada data ruangan.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
              ),
            )
          else
            for (final entry in groupedRooms.entries) ...[
              Text(
                entry.key,
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              Card(
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppTheme.borderColor),
                ),
                child: Column(
                  children: [
                    for (int i = 0; i < entry.value.length; i++) ...[
                      if (i > 0) const Divider(indent: 16, endIndent: 16),
                      _buildGroupedRoomRow(entry.value[i], textTheme),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
        ] else ...[
          // KONTEN TAB 2: TERPAKAI (Default semua ruangan & semua tanggal + filter)
          Row(
            children: [
              Expanded(
                child: Text(
                  'Ruangan Terpakai (${filteredUsedBookings.length})',
                  style: textTheme.titleMedium?.copyWith(
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ),
              if (hasUsedFilter)
                TextButton(
                  onPressed: () => setState(() {
                    _usedFilterRoomId = 'ALL';
                    _usedFilterDate = null;
                  }),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Reset Filter'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Filter Ruangan + Filter Tanggal
          Row(
            children: [
              Expanded(
                flex: 3,
                child: AppDropdown<String>(
                  value: _usedFilterRoomId,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  textStyle: textTheme.bodySmall?.copyWith(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  items: [
                    const AppDropdownItem(
                      value: 'ALL',
                      label: 'Semua Ruangan',
                    ),
                    ...sortedAllRooms.map(
                      (r) => AppDropdownItem(value: r.id, label: r.name),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _usedFilterRoomId = val);
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: InkWell(
                  onTap: _pickUsedFilterDate,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _usedFilterDate != null
                            ? AppTheme.brandPrimary
                            : AppTheme.borderStrong.withValues(alpha: 0.75),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 16,
                          color: _usedFilterDate != null
                              ? AppTheme.brandPrimary
                              : AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _usedFilterDate == null
                                ? 'Semua Tanggal'
                                : DateTimeHelper.toDisplayDate(
                                    _usedFilterDate!,
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: _usedFilterDate != null
                                  ? AppTheme.brandPrimary
                                  : AppTheme.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loadingAllUsed && _allUsedBookings.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filteredUsedBookings.isEmpty)
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppTheme.borderColor),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  hasUsedFilter
                      ? 'Tidak ada ruangan terpakai sesuai filter.'
                      : 'Belum ada ruangan terpakai.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
              ),
            )
          else
            Card(
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppTheme.borderColor),
              ),
              child: Column(
                children: [
                  for (int i = 0; i < filteredUsedBookings.length; i++) ...[
                    if (i > 0) const Divider(indent: 16, endIndent: 16),
                    _buildUsedBookingRow(filteredUsedBookings[i], textTheme),
                  ],
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildGroupedRoomRow(RoomModel room, TextTheme textTheme) {
    final isMaintenance = room.maintenanceMode || room.statusCode == 'RUSAK';
    final roomBookings = _usedBookings
        .where(
          (b) =>
              b.roomId == room.id &&
              b.status != 'DIBATALKAN' &&
              b.status != 'DITOLAK',
        )
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    Color dotColor;
    String statusText;
    if (isMaintenance) {
      dotColor = AppTheme.dangerPrimary;
      statusText = room.maintenanceReason.isNotEmpty
          ? 'Pemeliharaan: ${room.maintenanceReason}'
          : 'Dalam pemeliharaan';
    } else if (_loadingUsed && !_hasLoadedUsed) {
      dotColor = AppTheme.textMuted;
      statusText = 'Memeriksa jadwal…';
    } else if (roomBookings.isEmpty) {
      dotColor = AppTheme.successPrimary;
      statusText = 'Tersedia 07:00–16:00';
    } else {
      dotColor = AppTheme.warningPrimary;
      final ranges = roomBookings
          .map((b) => '${b.startTime}–${b.endTime}')
          .join(', ');
      statusText = 'Terpakai $ranges';
    }

    final floorCapacity = room.floor.trim().isEmpty
        ? '${room.capacity} orang'
        : '${room.floor} · ${room.capacity} orang';

    return InkWell(
      onTap: isMaintenance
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    room.name,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isMaintenance
                          ? AppTheme.textMuted
                          : AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    floorCapacity,
                    style: textTheme.bodySmall?.copyWith(
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          statusText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: dotColor,
                            fontFeatures: AppTheme.tabularNums,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!isMaintenance) ...[
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textMuted,
                size: 22,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildUsedBookingRow(BookingModel booking, TextTheme textTheme) {
    final currentNip = widget.appState.currentUser?.nip;
    final isMine = currentNip != null &&
        currentNip.isNotEmpty &&
        currentNip == booking.borrowerNip;
    final room = _findRoomById(booking.roomId);
    final unitName = booking.borrowerName.trim().isEmpty
        ? '-'
        : booking.borrowerName.trim();

    final bookingDate = DateTimeHelper.parseIsoDate(booking.date);

    return InkWell(
      onTap: room == null
          ? null
          : () => showRoomSessionSheet(
                context: context,
                appState: widget.appState,
                room: room,
                initialDate: bookingDate ?? _selectedDate,
                onSelectSlot: (date, session) => widget.onQuickBook(
                  room,
                  date: date,
                  session: session,
                ),
              ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    booking.roomName,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                isMine
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.brandSoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppTheme.brandBorder),
                        ),
                        child: const Text(
                          'Jadwal Anda',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.brandPrimary,
                          ),
                        ),
                      )
                    : StatusBadge(
                        label: booking.statusLabel,
                        code: booking.status,
                      ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              booking.title,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.apartment_outlined,
                  size: 17,
                  color: AppTheme.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Unit: $unitName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.neutralSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.schedule_outlined,
                    size: 16,
                    color: AppTheme.brandPrimary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      DateTimeHelper.toReadableDate(booking.date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppTheme.brandDark,
                        fontWeight: FontWeight.w600,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${booking.startTime}–${booking.endTime} WIB',
                    style: textTheme.labelLarge?.copyWith(
                      fontSize: 14,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateStripCard extends StatelessWidget {
  final DateTime date;
  final bool isSelected;
  final bool isToday;
  final bool disabled;
  final VoidCallback onTap;

  const _DateStripCard({
    required this.date,
    required this.isSelected,
    required this.isToday,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isSelected ? AppTheme.brandPrimary : AppTheme.surfaceCard;
    final dayColor = isSelected
        ? Colors.white.withValues(alpha: 0.85)
        : (disabled
            ? AppTheme.textMuted.withValues(alpha: 0.45)
            : AppTheme.textMuted);
    final numColor = isSelected
        ? Colors.white
        : (disabled
            ? AppTheme.textMuted.withValues(alpha: 0.45)
            : AppTheme.textPrimary);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 78,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppTheme.brandPrimary : AppTheme.borderColor,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                DateTimeHelper.toShortWeekday(date),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: dayColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: numColor,
                  height: 1.1,
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 5,
                child: isToday
                    ? Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.white
                              : AppTheme.brandPrimary,
                          shape: BoxShape.circle,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UnderlineTabItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _UnderlineTabItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? AppTheme.brandPrimary : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? AppTheme.brandPrimary : AppTheme.textMuted,
          ),
        ),
      ),
    );
  }
}
