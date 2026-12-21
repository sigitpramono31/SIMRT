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
  final _titleCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String? _roomId;
  String? _selectedUnit;
  late DateTime _date;
  late String _startTime;
  int _durationHours = 1;
  String? _validationError;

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
    final initialSession = (widget.preselectedSession != null &&
            DateTimeHelper.sessionOptions.contains(widget.preselectedSession))
        ? widget.preselectedSession!
        : DateTimeHelper.defaultSessionForDate(_date);
    final (start, _) = DateTimeHelper.splitSession(initialSession);
    _startTime = DateTimeHelper.startHourOptions.contains(start)
        ? start
        : DateTimeHelper.startHourOptions.first;
    _durationHours = 1;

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
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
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
      setState(() => _validationError = 'Pilih ruangan terlebih dahulu.');
      return;
    }
    if (_titleCtrl.text.trim().isEmpty) {
      setState(() => _validationError = 'Nama kegiatan wajib diisi.');
      return;
    }
    if (_noteCtrl.text.trim().isEmpty) {
      setState(
        () => _validationError = 'Keterangan / keperluan wajib diisi.',
      );
      return;
    }

    if (DateTimeHelper.isPastSession(_date, _startTime)) {
      setState(
        () => _validationError = 'Tanggal atau jam mulai sudah terlewat.',
      );
      return;
    }

    final endTime = DateTimeHelper.addHours(_startTime, _durationHours);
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
      setState(() => _validationError = err);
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

    final maxDuration = DateTimeHelper.maxDurationHours(_startTime);
    if (_durationHours > maxDuration) {
      _durationHours = maxDuration;
    }
    final endTime = DateTimeHelper.addHours(_startTime, _durationHours);
    final isPast = DateTimeHelper.isPastSession(_date, _startTime);
    final selectedRoom = rooms.where((r) => r.id == _roomId).firstOrNull;
    final roomMaintenance = selectedRoom?.maintenanceMode == true;
    final canSubmitNow = _roomId != null && !isPast && !roomMaintenance;

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(
        color: AppTheme.borderStrong.withValues(alpha: 0.75),
      ),
    );

    return ListView(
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
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppTheme.brandSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.meeting_room_outlined,
                        color: AppTheme.brandPrimary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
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
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.dangerSoft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.dangerBorder),
            ),
            child: Text(
              _validationError!,
              style: textTheme.bodySmall?.copyWith(
                color: AppTheme.dangerPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],

        const SizedBox(height: 20),

        // 2. Jam Mulai & Durasi
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _FieldLabel('Jam Mulai', required: true),
                  AppDropdown<String>(
                    value: _startTime,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    textStyle: textTheme.bodyMedium?.copyWith(
                      fontFeatures: AppTheme.tabularNums,
                    ),
                    items: DateTimeHelper.startHourOptions
                        .map((h) => AppDropdownItem(value: h, label: h))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _startTime = val;
                          final maxD = DateTimeHelper.maxDurationHours(val);
                          if (_durationHours > maxD) {
                            _durationHours = maxD;
                          }
                          _validationError = null;
                        });
                      }
                    },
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
                  AppDropdown<int>(
                    value: _durationHours,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    textStyle: textTheme.bodyMedium?.copyWith(
                      fontFeatures: AppTheme.tabularNums,
                    ),
                    items: List.generate(maxDuration, (i) => i + 1)
                        .map((h) => AppDropdownItem(value: h, label: '$h Jam'))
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
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // 3. Banner Ringkasan Jadwal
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
                      ? '$_startTime–$endTime WIB ($_durationHours jam)'
                      : (isPast
                          ? 'Jam mulai $_startTime sudah terlewat. Pilih jam berikutnya.'
                          : 'Ruangan sedang dalam pemeliharaan.'),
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
        const _FieldLabel('Unit'),
        AppDropdown<String>(
          value: _selectedUnit,
          hintText: units.isEmpty
              ? 'Belum ada data unit (opsional)'
              : 'Pilih unit…',
          prefixIcon: Icons.apartment_outlined,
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
          onChanged: (_) {
            if (_validationError != null) {
              setState(() => _validationError = null);
            }
          },
          decoration: InputDecoration(
            hintText: 'Contoh: Rapat Koordinasi Unit',
            prefixIcon: const Icon(Icons.title),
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

        // 6. Keterangan / Keperluan
        const _FieldLabel('Keterangan / Keperluan', required: true),
        TextField(
          controller: _noteCtrl,
          minLines: 3,
          maxLines: 5,
          onChanged: (_) {
            if (_validationError != null) {
              setState(() => _validationError = null);
            }
          },
          decoration: InputDecoration(
            hintText: 'Jelaskan keperluan peminjaman',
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
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  final bool required;

  const _FieldLabel(this.text, {this.required = false});

  @override
  Widget build(BuildContext context) {
    final baseStyle = Theme.of(context).textTheme.titleSmall;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          text: text,
          style: baseStyle,
          children: required
              ? const [
                  TextSpan(
                    text: ' *',
                    style: TextStyle(color: AppTheme.dangerPrimary),
                  ),
                ]
              : null,
        ),
      ),
    );
  }
}
