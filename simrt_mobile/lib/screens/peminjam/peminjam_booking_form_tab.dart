import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/date_time_helper.dart';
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
  int _durationHours = 1;
  int _durationMinutes = 0;
  String? _validationError;

  static const List<int> _durationHourOptions = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9];
  static const List<int> _durationMinuteOptions = [
    0,
    5,
    10,
    15,
    20,
    25,
    30,
    35,
    40,
    45,
    50,
    55,
  ];

  String get _startTime =>
      DateTimeHelper.formatHourMinute(_startHour, _startMinute);

  int get _totalDurationMinutes => _durationHours * 60 + _durationMinutes;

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
  }

  @override
  void didUpdateWidget(covariant PeminjamBookingFormTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preselectedRoomId != widget.preselectedRoomId ||
        oldWidget.preselectedDate != widget.preselectedDate ||
        oldWidget.preselectedSession != widget.preselectedSession) {
      _syncPreselected();
    }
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
    _durationHours = 1;
    _durationMinutes = 0;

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
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppTheme.dangerBorder),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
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
                  child: Text('Pilih Ruangan', style: textTheme.titleLarge),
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
                          '${r.location} · ${r.capacity} orang',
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
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppTheme.brandBorder),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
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
    final zeroDuration = durationMinutes <= 0;
    final exceedsClose = !zeroDuration && _computedEndTotalMinutes > 16 * 60;
    final isPast = DateTimeHelper.isPastSession(_date, _startTime);
    final selectedRoom = rooms.where((r) => r.id == _roomId).firstOrNull;
    final roomMaintenance = selectedRoom?.maintenanceMode == true;
    final canSubmitNow = _roomId != null &&
        !isPast &&
        !zeroDuration &&
        !exceedsClose &&
        !roomMaintenance;

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(
        color: AppTheme.borderStrong.withValues(alpha: 0.75),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: ListView(
        controller: _scrollCtrl,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        // 1. Kartu Ringkasan Ruangan & Tanggal
        Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppTheme.borderColor),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 15, 10, 15),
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
                                ? '${selectedRoom.location} · ${selectedRoom.capacity} orang'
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
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 19,
                        color: AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          DateTimeHelper.toFullReadableDate(_date),
                          style: textTheme.bodyMedium?.copyWith(
                            fontSize: 16,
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
            ],
          ),
        ),

        if (_validationError != null) ...[
          const SizedBox(height: 16),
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
        ],

        const SizedBox(height: 20),

        // 2. Jam Mulai (kiri: 2 dropdown Jam : Menit) & Durasi Manual (kanan: Jam & Menit) dalam 1 baris
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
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
                            vertical: 14,
                          ),
                          textStyle: textTheme.bodyMedium?.copyWith(
                            fontFeatures: AppTheme.tabularNums,
                          ),
                          items: DateTimeHelper.startHourValues
                              .map((h) => AppDropdownItem(value: h, label: h))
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
                            vertical: 14,
                          ),
                          textStyle: textTheme.bodyMedium?.copyWith(
                            fontFeatures: AppTheme.tabularNums,
                          ),
                          items: DateTimeHelper.minuteValues
                              .map((m) => AppDropdownItem(value: m, label: m))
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
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _FieldLabel('Durasi', required: true),
                  Row(
                    children: [
                      Expanded(
                        child: AppDropdown<int>(
                          value: _durationHours,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                          textStyle: textTheme.bodyMedium?.copyWith(
                            fontFeatures: AppTheme.tabularNums,
                          ),
                          items: _durationHourOptions
                              .map(
                                (h) => AppDropdownItem(value: h, label: '${h}j'),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _durationHours = val;
                                _validationError = null;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: AppDropdown<int>(
                          value: _durationMinutes,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                          textStyle: textTheme.bodyMedium?.copyWith(
                            fontFeatures: AppTheme.tabularNums,
                          ),
                          items: _durationMinuteOptions
                              .map(
                                (m) => AppDropdownItem(value: m, label: '${m}m'),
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
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // 3. Banner Ringkasan Jadwal (Jam Selesai otomatis)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: canSubmitNow ? AppTheme.successSoft : AppTheme.warningSoft,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: canSubmitNow
                  ? AppTheme.successBorder
                  : AppTheme.warningBorder,
            ),
          ),
          child: Row(
            children: [
              Icon(
                canSubmitNow
                    ? Icons.check_circle_outline_rounded
                    : Icons.info_outline_rounded,
                size: 20,
                color: canSubmitNow
                    ? AppTheme.successPrimary
                    : AppTheme.warningPrimary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  canSubmitNow
                      ? '$_startTime–$endTime WIB (${DateTimeHelper.formatDurationMinutes(durationMinutes)})'
                      : (zeroDuration
                          ? 'Isi durasi minimal 1 menit untuk melihat jam selesai.'
                          : (exceedsClose
                              ? 'Jam selesai ($endTime WIB) melebihi batas operasional 16:00 WIB.'
                              : (isPast
                                  ? 'Jam mulai $_startTime sudah terlewat. Pilih jam berikutnya.'
                                  : 'Ruangan sedang dalam pemeliharaan.'))),
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: canSubmitNow
                        ? AppTheme.successPrimary
                        : AppTheme.warningPrimary,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // 4. Unit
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
          items: units.map((u) => AppDropdownItem(value: u, label: u)).toList(),
          onChanged: (val) => setState(() {
            _selectedUnit = val;
            _validationError = null;
          }),
        ),

        const SizedBox(height: 20),

        // 5. Nama Kegiatan
        const _FieldLabel('Nama Kegiatan', required: true),
        TextField(
          controller: _titleCtrl,
          textInputAction: TextInputAction.next,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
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

        const SizedBox(height: 20),

        // 6. Keterangan
        const _FieldLabel('Keterangan', optional: true),
        TextField(
          controller: _noteCtrl,
          minLines: 3,
          maxLines: 5,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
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

        const SizedBox(height: 24),

        // 7. Tombol Submit
        FilledButton(
          onPressed:
              (widget.appState.submitting || !canSubmitNow) ? null : _submit,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 15),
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
    final baseStyle = Theme.of(context).textTheme.titleSmall;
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
