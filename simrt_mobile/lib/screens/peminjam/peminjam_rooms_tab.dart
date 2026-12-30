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
    final filterIso = _usedFilterDate == null
        ? null
        : DateTimeHelper.toIsoDate(_usedFilterDate!);
    final cached = filterIso == null
        ? widget.appState.cachedAllUsedBookings()
        : widget.appState.cachedUsedBookings(filterIso);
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
    final list = filterIso == null
        ? await widget.appState.fetchAllUsedBookings(forceRefresh: forceRefresh)
        : await widget.appState.fetchUsedBookingsForDate(
            filterIso,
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
      await _loadAllUsedBookings();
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

  int _extractFloorNumber(String floor) {
    final match = RegExp(r'\d+').firstMatch(floor);
    if (match == null) return 999;
    return int.tryParse(match.group(0)!) ?? 999;
  }

  /// Mengelompokkan ruangan per gedung urut abjad (A–Z), serta urut Lantai 1→atas lalu A–Z (maintenance di bawah).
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
          final floorCmp = _extractFloorNumber(a.floor)
              .compareTo(_extractFloorNumber(b.floor));
          if (floorCmp != 0) return floorCmp;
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
    final todayIso = DateTimeHelper.toIsoDate(today);
    final usedFilterIso = _usedFilterDate == null
        ? null
        : DateTimeHelper.toIsoDate(_usedFilterDate!);
    final filteredUsedBookings = _allUsedBookings.where((b) {
      if (_usedFilterRoomId != 'ALL' && b.roomId != _usedFilterRoomId) {
        return false;
      }
      if (usedFilterIso != null) {
        return b.date == usedFilterIso;
      }
      return b.date.compareTo(todayIso) >= 0;
    }).toList()
      ..sort((a, b) {
        final cmpDate = a.date.compareTo(b.date);
        if (cmpDate != 0) return cmpDate;
        final cmpTime = a.startTime.compareTo(b.startTime);
        return cmpTime != 0
            ? cmpTime
            : a.roomName.toLowerCase().compareTo(b.roomName.toLowerCase());
      });
    final hasUsedFilter =
        _usedFilterRoomId != 'ALL' || _usedFilterDate != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
        const SizedBox(height: 10),

        // KONTEN TAB 1: TERSEDIA (Date strip 5 hari + dikelompokkan per gedung urut A–Z)
        if (_subTab == 0) ...[
          // Baris Bulan & Tahun + ikon kalender
          Row(
            children: [
              Expanded(
                child: Text(
                  DateTimeHelper.toStripMonthRange(
                    _stripDates.first,
                    _stripDates.last,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Pilih Tanggal Lain',
                onPressed: _pickDate,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: const Icon(
                  Icons.calendar_month_outlined,
                  color: AppTheme.brandPrimary,
                  size: 22,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Date Strip 5 Hari (kompak)
          Row(
            children: [
              for (int i = 0; i < _stripDates.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _DateStripCard(
                    date: _stripDates[i],
                    isSelected:
                        DateTimeHelper.isSameDay(_stripDates[i], _selectedDate),
                    isToday: DateTimeHelper.isSameDay(_stripDates[i], today),
                    showMonthTag: _stripDates[i].day == 1 ||
                        (i > 0 &&
                            _stripDates[i].month != _stripDates[i - 1].month),
                    disabled: _stripDates[i].isBefore(today),
                    onTap: () => _selectDate(_stripDates[i]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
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
                entry.key.toUpperCase(),
                style: AppTheme.sectionHeaderStyle,
              ),
              const SizedBox(height: 8),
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
                  'RUANGAN TERPAKAI (${filteredUsedBookings.length})',
                  style: AppTheme.sectionHeaderStyle.copyWith(
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ),
              if (hasUsedFilter)
                TextButton(
                  onPressed: () {
                    setState(() {
                      _usedFilterRoomId = 'ALL';
                      _usedFilterDate = null;
                    });
                    _loadAllUsedBookings();
                  },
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
      final shown = roomBookings
          .take(2)
          .map((b) => '${b.startTime}–${b.endTime}')
          .join(', ');
      final extra = roomBookings.length > 2
          ? ' (+${roomBookings.length - 2} lainnya)'
          : '';
      statusText = 'Terpakai $shown$extra';
    }

    final floorCapacity = room.floor.trim().isEmpty
        ? '${room.capacity} org'
        : '${room.floor} · ${room.capacity} org';

    return InkWell(
      onTap: isMaintenance
          ? null
          : () {
              if (roomBookings.isEmpty) {
                widget.onQuickBook(room, date: _selectedDate);
              } else {
                showRoomSessionSheet(
                  context: context,
                  appState: widget.appState,
                  room: room,
                  initialDate: _selectedDate,
                  onSelectSlot: (date, session) => widget.onQuickBook(
                    room,
                    date: date,
                    session: session,
                  ),
                );
              }
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Baris 1: Nama ruangan + Lantai & Kapasitas
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          room.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isMaintenance
                                ? AppTheme.textMuted
                                : AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        floorCapacity,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textSecondary,
                          fontFeatures: AppTheme.tabularNums,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  // Baris 2: Status dot + teks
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
                  // Mini Timeline Bar 07:00–16:00 hanya tampil bila ada jadwal terpakai
                  if (!isMaintenance && roomBookings.isNotEmpty) ...[
                    const SizedBox(height: 7),
                    _RoomTimelineBar(bookings: roomBookings),
                  ],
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
                    ? const StatusBadge(
                        label: 'Jadwal Anda',
                        code: 'JADWAL_ANDA',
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
  final bool showMonthTag;
  final bool disabled;
  final VoidCallback onTap;

  const _DateStripCard({
    required this.date,
    required this.isSelected,
    required this.isToday,
    this.showMonthTag = false,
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
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isSelected
                  ? AppTheme.brandPrimary
                  : (showMonthTag
                      ? AppTheme.brandBorder
                      : AppTheme.borderColor),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                DateTimeHelper.toShortWeekday(date),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: dayColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: numColor,
                  height: 1.1,
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 12,
                child: Center(
                  child: showMonthTag
                      ? Text(
                          DateTimeHelper.toShortMonth(date),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            height: 1.0,
                            color: isSelected
                                ? Colors.white
                                : AppTheme.brandPrimary,
                          ),
                        )
                      : (isToday
                          ? Container(
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.white
                                    : AppTheme.brandPrimary,
                                shape: BoxShape.circle,
                              ),
                            )
                          : null),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomTimelineBar extends StatelessWidget {
  final List<BookingModel> bookings;

  const _RoomTimelineBar({required this.bookings});

  static const int _dayStartMin = 7 * 60; // 07:00
  static const int _dayEndMin = 16 * 60; // 16:00
  static const int _totalMin = _dayEndMin - _dayStartMin; // 540 menit

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fullWidth = constraints.maxWidth;
        return ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 6,
            width: fullWidth,
            child: Stack(
              children: [
                // Dasar hijau lembut = tersedia 07:00–16:00
                Positioned.fill(
                  child: Container(
                    color: AppTheme.timelineFree,
                  ),
                ),
                // Penanda tengah 12:00
                Positioned(
                  left: fullWidth * ((12 * 60 - _dayStartMin) / _totalMin),
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: 1,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
                // Balok oranye untuk tiap jadwal terpakai
                for (final b in bookings) ...[
                  Builder(
                    builder: (_) {
                      final rawStart =
                          DateTimeHelper.toTotalMinutes(b.startTime);
                      final rawEnd = DateTimeHelper.toTotalMinutes(b.endTime);
                      final clampedStart =
                          rawStart.clamp(_dayStartMin, _dayEndMin);
                      final clampedEnd = rawEnd.clamp(_dayStartMin, _dayEndMin);
                      if (clampedEnd <= clampedStart) {
                        return const SizedBox.shrink();
                      }
                      final left =
                          ((clampedStart - _dayStartMin) / _totalMin) *
                              fullWidth;
                      final width = (((clampedEnd - clampedStart) / _totalMin) *
                              fullWidth)
                          .clamp(4.0, fullWidth - left);
                      return Positioned(
                        left: left,
                        top: 0,
                        bottom: 0,
                        width: width,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppTheme.timelineUsed,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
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
