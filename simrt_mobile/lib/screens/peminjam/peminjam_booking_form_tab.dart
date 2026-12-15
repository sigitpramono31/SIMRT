import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/date_time_helper.dart';
import '../../state/app_state.dart';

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
  late DateTime _date;
  late String _selectedSession;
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
    if (widget.preselectedSession != null &&
        DateTimeHelper.sessionOptions.contains(widget.preselectedSession)) {
      _selectedSession = widget.preselectedSession!;
    } else {
      _selectedSession = DateTimeHelper.defaultSessionForDate(_date);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _date = picked;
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

    final (startTime, endTime) = DateTimeHelper.splitSession(_selectedSession);
    if (DateTimeHelper.isPastSession(_date, startTime)) {
      setState(
        () => _validationError = 'Tanggal atau sesi peminjaman sudah terlewat.',
      );
      return;
    }

    final err = await widget.appState.submitBooking(
      roomId: _roomId!,
      title: _titleCtrl.text,
      date: DateTimeHelper.toIsoDate(_date),
      startTime: startTime,
      endTime: endTime,
      note: _noteCtrl.text,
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

    final (selectedStart, _) = DateTimeHelper.splitSession(_selectedSession);
    final isPast = DateTimeHelper.isPastSession(_date, selectedStart);
    final selectedRoom = rooms.where((r) => r.id == _roomId).firstOrNull;
    final roomMaintenance = selectedRoom?.maintenanceMode == true;
    final canSubmitNow = _roomId != null && !isPast && !roomMaintenance;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Form selaras peminjam/ajukan.zul: Ruangan, Tanggal, Pilih Sesi, Nama Kegiatan, Keterangan
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_validationError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.dangerSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.dangerBorder),
                    ),
                    child: Text(
                      _validationError!,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppTheme.dangerPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                const _FieldLabel('Ruangan', required: true),
                DropdownButtonFormField<String>(
                  initialValue: _roomId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    hintText: 'Pilih ruangan…',
                    prefixIcon: Icon(Icons.meeting_room_outlined),
                  ),
                  items: rooms
                      .map(
                        (r) => DropdownMenuItem(
                          value: r.id,
                          child: Text(
                            '${r.name} · ${r.location} (${r.capacity} org)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: rooms.isEmpty
                      ? null
                      : (val) => setState(() {
                            _roomId = val;
                            _validationError = null;
                          }),
                ),
                const SizedBox(height: 16),
                const _FieldLabel('Tanggal', required: true),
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
                    DateTimeHelper.toDisplayDate(_date),
                    style: textTheme.bodyLarge?.copyWith(
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const _FieldLabel('Pilih Sesi', required: true),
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
                      if (val != null) {
                        setState(() {
                          _selectedSession = val;
                          _validationError = null;
                        });
                      }
                    },
                  ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: canSubmitNow
                        ? AppTheme.successSoft
                        : AppTheme.warningSoft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: canSubmitNow
                          ? AppTheme.successBorder
                          : AppTheme.warningBorder,
                    ),
                  ),
                  child: Text(
                    canSubmitNow
                        ? '✓ Siap dijadwalkan pada sesi ini.'
                        : (isPast
                            ? 'Waktu mulai sesi sudah lewat. Pilih sesi berikutnya.'
                            : 'Ruangan sedang dalam pemeliharaan.'),
                    style: textTheme.bodySmall?.copyWith(
                      color: canSubmitNow
                          ? AppTheme.successPrimary
                          : AppTheme.warningPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const _FieldLabel('Nama Kegiatan', required: true),
                TextField(
                  controller: _titleCtrl,
                  onChanged: (_) {
                    if (_validationError != null) {
                      setState(() => _validationError = null);
                    }
                  },
                  decoration: const InputDecoration(
                    hintText: 'Contoh: Rapat Koordinasi Unit',
                    prefixIcon: Icon(Icons.title),
                  ),
                ),
                const SizedBox(height: 16),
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
                  decoration: const InputDecoration(
                    hintText: 'Jelaskan keperluan peminjaman',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: widget.appState.submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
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
          ),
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
