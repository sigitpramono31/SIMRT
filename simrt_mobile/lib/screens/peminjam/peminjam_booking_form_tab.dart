import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/date_time_helper.dart';
import '../../models/booking_model.dart';
import '../../models/room_model.dart';
import '../../state/app_state.dart';
import '../../widgets/app_dropdown.dart';

class PeminjamBookingFormTab extends StatefulWidget {
  final AppState appState;
  final String? preselectedRoomId;
  final DateTime? preselectedDate;
  final String? preselectedSession;
  final VoidCallback onSubmitted;

  const PeminjamBookingFormTab({
    super.key,
    required this.appState,
    this.preselectedRoomId,
    this.preselectedDate,
    this.preselectedSession,
    required this.onSubmitted,
  });

  @override
  State<PeminjamBookingFormTab> createState() => _PeminjamBookingFormTabState();
}

class _PeminjamBookingFormTabState extends State<PeminjamBookingFormTab> {
  final _scrollCtrl = ScrollController();
  final _titleCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String? _roomId;
  String? _selectedUnit;
  late DateTime _date;
  late String _startHour;
  late String _startMinute;
  int _durationMinutes = 60;
  String? _validationError;
  List<BookingModel> _roomUsedBookings = [];
  bool _loadingTimeline = false;

  static const List<(int, String)> _durationPresets = [
    (60, '1 jam'),
    (90, '1,5 jam'),
    (120, '2 jam'),
    (150, '2,5 jam'),
    (180, '3 jam'),
    (240, '4 jam'),
  ];

  String get _startTime =>
      DateTimeHelper.formatHourMinute(_startHour, _startMinute);

  int get _totalDurationMinutes => _durationMinutes;

  int get _computedEndTotalMinutes =>
      DateTimeHelper.toTotalMinutes(_startTime) + _totalDurationMinutes;

  String get _computedEndTime {
    final total = _computedEndTotalMinutes.clamp(0, 23 * 60 + 59);
    final h = (total ~/ 60).toString().padLeft(2, '0');
    final m = (total % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  void initState() {
    super.initState();
    _syncPreselected();
    _loadRoomTimeline();
  }

  @override
  void didUpdateWidget(covariant PeminjamBookingFormTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preselectedRoomId != widget.preselectedRoomId ||
        oldWidget.preselectedDate != widget.preselectedDate ||
        oldWidget.preselectedSession != widget.preselectedSession) {
      _syncPreselected();
      _loadRoomTimeline();
    }
  }

  Future<void> _loadRoomTimeline({bool forceRefresh = false}) async {
    final roomId = _roomId;
    if (roomId == null || roomId.isEmpty) {
      if (mounted) {
        setState(() {
          _roomUsedBookings = [];
          _loadingTimeline = false;
        });
      }
      return;
    }
    final isoDate = DateTimeHelper.toIsoDate(_date);
    final cached = widget.appState.cachedUsedBookings(isoDate);
    if (!forceRefresh && cached != null) {
      if (mounted) {
        setState(() {
          _roomUsedBookings = _filterRoomBookings(cached, roomId);
          _loadingTimeline = false;
        });
      }
      return;
    }
    if (mounted) setState(() => _loadingTimeline = true);
    final list = await widget.appState.fetchUsedBookingsForDate(
      isoDate,
      forceRefresh: forceRefresh,
    );
    if (!mounted) return;
    if (_roomId == roomId && DateTimeHelper.toIsoDate(_date) == isoDate) {
      setState(() {
        _roomUsedBookings = _filterRoomBookings(list, roomId);
        _loadingTimeline = false;
      });
    }
  }

  List<BookingModel> _filterRoomBookings(
    List<BookingModel> all,
    String roomId,
  ) {
    return all
        .where(
          (b) =>
              b.roomId == roomId &&
              b.status != 'DIBATALKAN' &&
              b.status != 'DITOLAK',
        )
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  BookingModel? _findConflictingBooking(int startMin, int endMin) {
    if (endMin <= startMin) return null;
    for (final b in _roomUsedBookings) {
      final bStart = DateTimeHelper.toTotalMinutes(b.startTime);
      final bEnd = DateTimeHelper.toTotalMinutes(b.endTime);
      if (startMin < bEnd && endMin > bStart) {
        return b;
      }
    }
    return null;
  }

  void _syncPreselected() {
    final rooms = widget.appState.bookableRooms;
    if (widget.preselectedRoomId != null &&
        rooms.any((r) => r.id == widget.preselectedRoomId)) {
      _roomId = widget.preselectedRoomId;
    } else if (_roomId == null || !rooms.any((r) => r.id == _roomId)) {
      _roomId = rooms.isNotEmpty ? rooms.first.id : null;
    }

    _date = widget.preselectedDate ?? DateTime.now().add(const Duration(days: 1));
    if (widget.preselectedSession != null &&
        widget.preselectedSession!.contains(' - ')) {
      final (start, _) = DateTimeHelper.splitSession(
        widget.preselectedSession!,
      );
      final sp = start.split(':');
      _startHour = sp.length == 2 && DateTimeHelper.startHourValues.contains(sp[0])
          ? sp[0]
          : '09';
      _startMinute = sp.length == 2 && DateTimeHelper.minuteValues.contains(sp[1])
          ? sp[1]
          : '00';
    } else {
      final (sh, sm, _, _) = DateTimeHelper.defaultTimeRangeForDate(_date);
      _startHour = sh;
      _startMinute = sm;
    }
    _durationMinutes = 60;

    final units = widget.appState.units;
    final userUnit = widget.appState.currentUser?.unit.trim();
    if (_selectedUnit == null &&
        userUnit != null &&
        userUnit.isNotEmpty &&
        units.contains(userUnit)) {
      _selectedUnit = userUnit;
    } else if (_selectedUnit != null && !units.contains(_selectedUnit)) {
      _selectedUnit = null;
    }
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _setErrorAndScrollTop(String message) {
    setState(() => _validationError = message);
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _showSubmitErrorDialog(String message) async {
    final lower = message.toLowerCase();
    final isConflict = lower.contains('bentur') ||
        lower.contains('terpakai') ||
        lower.contains('terisi') ||
        lower.contains('sudah digunakan') ||
        lower.contains('slot');
    final displayMessage = lower.contains('bentur')
        ? 'Ruangan sudah digunakan pada jam yang dipilih.'
        : message;
    final title = isConflict ? 'Jadwal Sudah Terisi' : 'Gagal Menjadwalkan';
    final helperText = isConflict
        ? 'Silakan pilih jam mulai, durasi, tanggal, atau ruangan lain yang masih tersedia.'
        : null;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return Dialog(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.dangerBorder),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                  decoration: const BoxDecoration(
                    color: AppTheme.dangerSoft,
                    border: Border(
                      bottom: BorderSide(color: AppTheme.dangerBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isConflict
                            ? Icons.event_busy_rounded
                            : Icons.error_outline_rounded,
                        color: AppTheme.dangerPrimary,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          style: textTheme.titleMedium?.copyWith(
                            color: AppTheme.dangerPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.close,
                          size: 20,
                          color: AppTheme.dangerPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayMessage,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      if (helperText != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          helperText,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(isConflict ? 'Ubah Waktu' : 'Mengerti'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _date = picked;
        _validationError = null;
      });
      _loadRoomTimeline();
    }
  }

  Future<void> _pickRoomSheet(List<RoomModel> rooms) async {
    if (rooms.isEmpty) return;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text('Pilih Ruangan', style: textTheme.titleMedium),
                ),
                const Divider(),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: rooms.length,
                    separatorBuilder: (_, _) => const Divider(indent: 16),
                    itemBuilder: (_, i) {
                      final r = rooms[i];
                      final selected = r.id == _roomId;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        title: Text(
                          r.name,
                          style: textTheme.titleSmall?.copyWith(
                            color: selected
                                ? AppTheme.brandPrimary
                                : AppTheme.textPrimary,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${r.location} · ${r.capacity} org',
                          style: textTheme.bodySmall?.copyWith(
                            fontFeatures: AppTheme.tabularNums,
                          ),
                        ),
                        trailing: selected
                            ? const Icon(
                                Icons.check_circle,
                                color: AppTheme.brandPrimary,
                              )
                            : null,
                        onTap: () => Navigator.of(ctx).pop(r.id),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (chosen != null && chosen != _roomId) {
      setState(() {
        _roomId = chosen;
        _validationError = null;
      });
      _loadRoomTimeline();
    }
  }

  Future<void> _submit() async {
    setState(() => _validationError = null);

    if (_roomId == null || _roomId!.isEmpty) {
      _setErrorAndScrollTop('Pilih ruangan terlebih dahulu.');
      return;
    }
    if (widget.appState.units.isNotEmpty &&
        (_selectedUnit == null || _selectedUnit!.trim().isEmpty)) {
      _setErrorAndScrollTop('Unit wajib dipilih.');
      return;
    }
    if (_titleCtrl.text.trim().isEmpty) {
      _setErrorAndScrollTop('Nama kegiatan wajib diisi.');
      return;
    }

    if (DateTimeHelper.isPastSession(_date, _startTime)) {
      _setErrorAndScrollTop('Tanggal atau jam mulai sudah terlewat.');
      return;
    }

    if (_totalDurationMinutes <= 0) {
      _setErrorAndScrollTop('Isi durasi peminjaman minimal 1 menit.');
      return;
    }
    if (_computedEndTotalMinutes > 16 * 60) {
      _setErrorAndScrollTop(
        'Jam selesai ($_computedEndTime WIB) melebihi batas operasional 16:00 WIB.',
      );
      return;
    }

    final endTime = _computedEndTime;
    final selectedRoom = widget.appState.bookableRooms
        .where((r) => r.id == _roomId)
        .firstOrNull;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return Dialog(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.brandBorder),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                  decoration: const BoxDecoration(
                    color: AppTheme.neutralSoft,
                    border: Border(
                      bottom: BorderSide(color: AppTheme.brandBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Konfirmasi Peminjaman',
                          style: textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close, size: 20),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Pastikan data peminjaman sudah benar sebelum dijadwalkan:',
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.neutralSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.brandBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ConfirmRow(
                              label: 'Ruangan',
                              value: selectedRoom?.name ?? _roomId!,
                            ),
                            const SizedBox(height: 6),
                            _ConfirmRow(
                              label: 'Waktu',
                              value:
                                  '${DateTimeHelper.toFullReadableDate(_date)}, $_startTime–$endTime WIB',
                            ),
                            const SizedBox(height: 6),
                            _ConfirmRow(
                              label: 'Kegiatan',
                              value: _titleCtrl.text.trim(),
                            ),
                            if (_selectedUnit != null &&
                                _selectedUnit!.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              _ConfirmRow(
                                label: 'Unit',
                                value: _selectedUnit!,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: const Text('Ya, Jadwalkan'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (confirmed != true || !mounted) return;

    final err = await widget.appState.submitBooking(
      roomId: _roomId!,
      title: _titleCtrl.text,
      date: DateTimeHelper.toIsoDate(_date),
      startTime: _startTime,
      endTime: endTime,
      note: _noteCtrl.text,
      unit: _selectedUnit,
    );

    if (!mounted) return;
    if (err != null) {
      final friendlyErr = err.toLowerCase().contains('bentur')
          ? 'Ruangan sudah digunakan pada jam yang dipilih.'
          : err;
      _setErrorAndScrollTop(friendlyErr);
      await _showSubmitErrorDialog(friendlyErr);
      return;
    }

    _titleCtrl.clear();
    _noteCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Peminjaman berhasil dijadwalkan (Terjadwal).'),
      ),
    );
    widget.onSubmitted();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final rooms = widget.appState.bookableRooms;
    if (_roomId != null && !rooms.any((r) => r.id == _roomId)) {
      _roomId = rooms.isNotEmpty ? rooms.first.id : null;
    }
    final units = widget.appState.units;
    if (_selectedUnit != null && !units.contains(_selectedUnit)) {
      _selectedUnit = null;
    }

    final durationMinutes = _totalDurationMinutes;
    final endTime = _computedEndTime;
    final startMin = DateTimeHelper.toTotalMinutes(_startTime);
    final endMin = _computedEndTotalMinutes;
    final zeroDuration = durationMinutes <= 0;
    final exceedsClose = !zeroDuration && endMin > 16 * 60;
    final conflictBooking = (!zeroDuration && !exceedsClose)
        ? _findConflictingBooking(startMin, endMin)
        : null;
    final isPast = DateTimeHelper.isPastSession(_date, _startTime);
    final selectedRoom = rooms.where((r) => r.id == _roomId).firstOrNull;
    final roomMaintenance = selectedRoom?.maintenanceMode == true;
    final canSubmitNow = _roomId != null &&
        !isPast &&
        !zeroDuration &&
        !exceedsClose &&
        conflictBooking == null &&
        !roomMaintenance;

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppTheme.inputBorder),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: ListView(
        controller: _scrollCtrl,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          if (_validationError != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.dangerSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.dangerBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.error_outline_rounded,
                      size: 20,
                      color: AppTheme.dangerPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _validationError!,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppTheme.dangerPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // ==================== 1. INFORMASI RUANGAN ====================
          const _SectionHeader('INFORMASI RUANGAN'),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppTheme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(15, 14, 10, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selectedRoom?.name ?? 'Belum ada ruangan',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              selectedRoom != null
                                  ? '${selectedRoom.location} · ${selectedRoom.capacity} org'
                                  : 'Ketuk Ubah untuk memilih ruangan',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                fontFeatures: AppTheme.tabularNums,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (rooms.length > 1)
                        TextButton(
                          onPressed: () => _pickRoomSheet(rooms),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Ubah'),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                InkWell(
                  onTap: _pickDate,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            DateTimeHelper.toFullReadableDate(_date),
                            style: textTheme.bodyMedium?.copyWith(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: AppTheme.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
                  child: _AvailabilityTimelineSection(
                    usedBookings: _roomUsedBookings,
                    loading: _loadingTimeline,
                    selectedStartMin: startMin,
                    selectedEndMin: endMin,
                    hasConflict: conflictBooking != null,
                    showSelection: !zeroDuration && !exceedsClose,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ==================== 2. WAKTU PEMINJAMAN ====================
          const _SectionHeader('WAKTU PEMINJAMAN'),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppTheme.borderColor),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 11,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _FieldLabel('Jam Mulai', required: true),
                            Row(
                              children: [
                                Expanded(
                                  child: AppDropdown<String>(
                                    value: _startHour,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 13,
                                    ),
                                    textStyle: textTheme.bodyMedium?.copyWith(
                                      fontSize: 15,
                                      color: AppTheme.textPrimary,
                                      fontWeight: FontWeight.w500,
                                      fontFeatures: AppTheme.tabularNums,
                                    ),
                                    items: DateTimeHelper.startHourValues
                                        .map(
                                          (h) => AppDropdownItem(
                                            value: h,
                                            label: h,
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() {
                                          _startHour = val;
                                          _validationError = null;
                                        });
                                      }
                                    },
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    ':',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: AppDropdown<String>(
                                    value: _startMinute,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 13,
                                    ),
                                    textStyle: textTheme.bodyMedium?.copyWith(
                                      fontSize: 15,
                                      color: AppTheme.textPrimary,
                                      fontWeight: FontWeight.w500,
                                      fontFeatures: AppTheme.tabularNums,
                                    ),
                                    items: DateTimeHelper.minuteValues
                                        .map(
                                          (m) => AppDropdownItem(
                                            value: m,
                                            label: m,
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() {
                                          _startMinute = val;
                                          _validationError = null;
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 9,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _FieldLabel('Durasi', required: true),
                            AppDropdown<int>(
                              value: _durationMinutes,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 13,
                              ),
                              textStyle: textTheme.bodyMedium?.copyWith(
                                fontSize: 15,
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.w500,
                                fontFeatures: AppTheme.tabularNums,
                              ),
                              items: _durationPresets
                                  .map(
                                    (p) => AppDropdownItem(
                                      value: p.$1,
                                      label: p.$2,
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _durationMinutes = val;
                                    _validationError = null;
                                  });
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Banner Ringkasan Jadwal (Jam Selesai otomatis + cek konflik real-time)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: canSubmitNow
                          ? AppTheme.successSoft
                          : (conflictBooking != null
                              ? AppTheme.dangerSoft
                              : AppTheme.warningSoft),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: canSubmitNow
                            ? AppTheme.successBorder
                            : (conflictBooking != null
                                ? AppTheme.dangerBorder
                                : AppTheme.warningBorder),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            canSubmitNow
                                ? Icons.check_circle_outline_rounded
                                : (conflictBooking != null
                                    ? Icons.event_busy_rounded
                                    : Icons.info_outline_rounded),
                            size: 19,
                            color: canSubmitNow
                                ? AppTheme.successPrimary
                                : (conflictBooking != null
                                    ? AppTheme.dangerPrimary
                                    : AppTheme.warningPrimary),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                canSubmitNow
                                    ? '$_startTime–$endTime WIB (${DateTimeHelper.formatDurationMinutes(durationMinutes)})'
                                    : (conflictBooking != null
                                        ? '$_startTime–$endTime WIB'
                                        : (zeroDuration
                                            ? 'Durasi belum dipilih'
                                            : (exceedsClose
                                                ? '$_startTime–$endTime WIB'
                                                : (isPast
                                                    ? 'Jam mulai $_startTime sudah terlewat'
                                                    : 'Ruangan dalam pemeliharaan')))),
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: canSubmitNow
                                      ? AppTheme.successPrimary
                                      : (conflictBooking != null
                                          ? AppTheme.dangerPrimary
                                          : AppTheme.warningPrimary),
                                  fontFeatures: AppTheme.tabularNums,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                canSubmitNow
                                    ? 'Waktu peminjaman tersedia'
                                    : (conflictBooking != null
                                        ? 'Ruangan sudah digunakan pada ${conflictBooking.startTime}–${conflictBooking.endTime} WIB'
                                        : (zeroDuration
                                            ? 'Pilih durasi minimal 5 menit untuk melihat jam selesai.'
                                            : (exceedsClose
                                                ? 'Melebihi batas jam operasional 16:00 WIB.'
                                                : (isPast
                                                    ? 'Pilih jam mulai yang belum terlewat.'
                                                    : 'Pilih ruangan lain yang tersedia.')))),
                                style: textTheme.bodySmall?.copyWith(
                                  color: canSubmitNow
                                      ? AppTheme.successPrimary
                                      : (conflictBooking != null
                                          ? AppTheme.dangerPrimary
                                          : AppTheme.warningPrimary),
                                  fontFeatures: AppTheme.tabularNums,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // ==================== 3. DETAIL KEGIATAN ====================
          const _SectionHeader('DETAIL KEGIATAN'),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppTheme.borderColor),
            ),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _FieldLabel('Unit', required: true),
                  AppDropdown<String>(
                    value: _selectedUnit,
                    hintText: units.isEmpty
                        ? 'Belum ada data unit'
                        : 'Pilih unit…',
                    enabled: units.isNotEmpty,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    items: units
                        .map((u) => AppDropdownItem(value: u, label: u))
                        .toList(),
                    onChanged: (val) => setState(() {
                      _selectedUnit = val;
                      _validationError = null;
                    }),
                  ),
                  const SizedBox(height: 16),
                  const _FieldLabel('Nama Kegiatan', required: true),
                  TextField(
                    controller: _titleCtrl,
                    textInputAction: TextInputAction.next,
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    onChanged: (_) {
                      if (_validationError != null) {
                        setState(() => _validationError = null);
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'Contoh: Rapat Koordinasi Unit',
                      border: fieldBorder,
                      enabledBorder: fieldBorder,
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppTheme.brandPrimary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _FieldLabel('Keterangan', optional: true),
                  TextField(
                    controller: _noteCtrl,
                    minLines: 3,
                    maxLines: 5,
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    onChanged: (_) {
                      if (_validationError != null) {
                        setState(() => _validationError = null);
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'Tulis keterangan tambahan',
                      alignLabelWithHint: true,
                      border: fieldBorder,
                      enabledBorder: fieldBorder,
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppTheme.brandPrimary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Tombol Submit
          FilledButton(
            onPressed:
                (widget.appState.submitting || !canSubmitNow) ? null : _submit,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: widget.appState.submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Jadwalkan Peminjaman'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Text(title, style: AppTheme.sectionHeaderStyle);
  }
}

class _AvailabilityTimelineSection extends StatelessWidget {
  final List<BookingModel> usedBookings;
  final bool loading;
  final int selectedStartMin;
  final int selectedEndMin;
  final bool hasConflict;
  final bool showSelection;

  const _AvailabilityTimelineSection({
    required this.usedBookings,
    required this.loading,
    required this.selectedStartMin,
    required this.selectedEndMin,
    required this.hasConflict,
    required this.showSelection,
  });

  static const int _dayStartMin = 7 * 60; // 07:00
  static const int _dayEndMin = 16 * 60; // 16:00
  static const int _totalMin = _dayEndMin - _dayStartMin; // 540 menit
  static const Color _availableTrackColor = AppTheme.timelineFree;
  static const Color _usedBarColor = AppTheme.timelineUsed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final selectionColor =
        hasConflict ? AppTheme.dangerPrimary : AppTheme.brandPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Ketersediaan ruangan',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (loading)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final fullWidth = constraints.maxWidth;
            final clampedSelStart =
                selectedStartMin.clamp(_dayStartMin, _dayEndMin);
            final clampedSelEnd =
                selectedEndMin.clamp(_dayStartMin, _dayEndMin);
            final hasValidSelection =
                showSelection && clampedSelEnd > clampedSelStart;
            final selLeft =
                ((clampedSelStart - _dayStartMin) / _totalMin) * fullWidth;
            final selWidth = hasValidSelection
                ? (((clampedSelEnd - clampedSelStart) / _totalMin) * fullWidth)
                    .clamp(8.0, fullWidth - selLeft)
                : 0.0;

            return SizedBox(
              height: 16,
              width: fullWidth,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  // Track hijau lembut = tersedia 07:00–16:00
                  Container(
                    height: 10,
                    width: fullWidth,
                    decoration: BoxDecoration(
                      color: _availableTrackColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  // Balok Terpakai
                  for (final b in usedBookings) ...[
                    Builder(
                      builder: (_) {
                        final rawStart =
                            DateTimeHelper.toTotalMinutes(b.startTime);
                        final rawEnd = DateTimeHelper.toTotalMinutes(b.endTime);
                        final cStart = rawStart.clamp(_dayStartMin, _dayEndMin);
                        final cEnd = rawEnd.clamp(_dayStartMin, _dayEndMin);
                        if (cEnd <= cStart) return const SizedBox.shrink();
                        final left =
                            ((cStart - _dayStartMin) / _totalMin) * fullWidth;
                        final width =
                            (((cEnd - cStart) / _totalMin) * fullWidth)
                                .clamp(6.0, fullWidth - left);
                        return Positioned(
                          left: left,
                          width: width,
                          height: 10,
                          child: Container(
                            decoration: BoxDecoration(
                              color: _usedBarColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  // Balok Pilihan Anda (sedikit lebih tinggi agar menonjol)
                  if (hasValidSelection)
                    Positioned(
                      left: selLeft,
                      width: selWidth,
                      height: 14,
                      child: Container(
                        decoration: BoxDecoration(
                          color: selectionColor,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: Colors.white, width: 1),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 5),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '07:00',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
                fontFeatures: AppTheme.tabularNums,
              ),
            ),
            Text(
              '12:00',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
                fontFeatures: AppTheme.tabularNums,
              ),
            ),
            Text(
              '16:00',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
                fontFeatures: AppTheme.tabularNums,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const _TimelineLegendItem(
              color: _availableTrackColor,
              label: 'Tersedia',
            ),
            const _TimelineLegendItem(
              color: _usedBarColor,
              label: 'Terpakai',
            ),
            _TimelineLegendItem(
              color: selectionColor,
              label: 'Pilihan Anda',
            ),
          ],
        ),
      ],
    );
  }
}

class _TimelineLegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _TimelineLegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppTheme.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _ConfirmRow extends StatelessWidget {
  final String label;
  final String value;

  const _ConfirmRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(label, style: textTheme.labelSmall),
        ),
        Expanded(
          child: Text(
            value,
            style: textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  final bool required;
  final bool optional;

  const _FieldLabel(
    this.text, {
    this.required = false,
    this.optional = false,
  });

  @override
  Widget build(BuildContext context) {
    const baseStyle = TextStyle(
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
      height: 1.35,
      color: AppTheme.textPrimary,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          text: text,
          style: baseStyle,
          children: [
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: AppTheme.dangerPrimary),
              ),
            if (optional)
              const TextSpan(
                text: ' (opsional)',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontWeight: FontWeight.w400,
                  fontSize: 13,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
