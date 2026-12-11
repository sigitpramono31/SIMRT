import 'package:flutter/material.dart';
import '../../core/date_time_helper.dart';
import '../../state/app_state.dart';

class PeminjamBookingFormTab extends StatefulWidget {
  final AppState appState;
  final String? preselectedRoomId;
  final DateTime? preselectedDate;
  final TimeOfDay? preselectedStart;
  final TimeOfDay? preselectedEnd;
  final VoidCallback onSubmitted;

  const PeminjamBookingFormTab({
    super.key,
    required this.appState,
    this.preselectedRoomId,
    this.preselectedDate,
    this.preselectedStart,
    this.preselectedEnd,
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
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  String _urgency = 'RUTIN';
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
        oldWidget.preselectedStart != widget.preselectedStart ||
        oldWidget.preselectedEnd != widget.preselectedEnd) {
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
    _startTime = widget.preselectedStart ?? const TimeOfDay(hour: 10, minute: 0);
    _endTime = widget.preselectedEnd ?? const TimeOfDay(hour: 12, minute: 0);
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
        () => _validationError =
            'Isi keterangan agar Admin dapat mempertimbangkan pengajuan.',
      );
      return;
    }
    if (!DateTimeHelper.isEndAfterStart(_startTime, _endTime)) {
      setState(
        () => _validationError = 'Jam selesai harus lebih akhir dari jam mulai.',
      );
      return;
    }
    if (DateTimeHelper.isPastSchedule(_date, _endTime)) {
      setState(
        () => _validationError = 'Tanggal atau jam peminjaman sudah terlewat.',
      );
      return;
    }

    final err = await widget.appState.submitBooking(
      roomId: _roomId!,
      title: _titleCtrl.text,
      date: DateTimeHelper.toIsoDate(_date),
      startTime: DateTimeHelper.toTime24(_startTime),
      endTime: DateTimeHelper.toTime24(_endTime),
      note: _noteCtrl.text,
      urgency: _urgency,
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
    final rooms = widget.appState.bookableRooms;
    if (_roomId != null && !rooms.any((r) => r.id == _roomId)) {
      _roomId = rooms.isNotEmpty ? rooms.first.id : null;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Formulir Pengajuan Peminjaman',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Jadwal otomatis terkonfirmasi (Terjadwal) jika ruangan tersedia dan tidak bentrok.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 16),
                if (_validationError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _validationError!,
                      style: const TextStyle(
                        color: Color(0xFF991B1B),
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                DropdownButtonFormField<String>(
                  initialValue: _roomId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Ruangan',
                    prefixIcon: Icon(Icons.meeting_room_outlined),
                  ),
                  items: rooms
                      .map(
                        (r) => DropdownMenuItem(
                          value: r.id,
                          child: Text(
                            '${r.name} (${r.id} · ${r.location} · ${r.capacity} org)',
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
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(DateTimeHelper.toDisplayDate(_date)),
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
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _urgency,
                  decoration: const InputDecoration(
                    labelText: 'Urgensi Kegiatan',
                    prefixIcon: Icon(Icons.priority_high),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'RUTIN', child: Text('Rutin')),
                    DropdownMenuItem(value: 'DARURAT', child: Text('Darurat')),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _urgency = val);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Kegiatan',
                    hintText: 'Contoh: Rapat Evaluasi Pelayanan',
                    prefixIcon: Icon(Icons.title),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteCtrl,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan / Keperluan',
                    hintText: 'Jelaskan tujuan kegiatan & perkiraan peserta',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: widget.appState.submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: widget.appState.submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send),
                  label: const Text('Kirim Pengajuan'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
