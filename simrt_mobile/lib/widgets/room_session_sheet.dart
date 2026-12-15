import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/date_time_helper.dart';
import '../models/room_model.dart';
import '../state/app_state.dart';
import 'status_badge.dart';

Future<void> showRoomSessionSheet({
  required BuildContext context,
  required AppState appState,
  required RoomModel room,
  DateTime? initialDate,
  required void Function(DateTime date, String session) onSelectSlot,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _RoomSessionSheetBody(
      appState: appState,
      room: room,
      initialDate: initialDate ?? DateTime.now(),
      onSelectSlot: onSelectSlot,
    ),
  );
}

class _RoomSessionSheetBody extends StatefulWidget {
  final AppState appState;
  final RoomModel room;
  final DateTime initialDate;
  final void Function(DateTime date, String session) onSelectSlot;

  const _RoomSessionSheetBody({
    required this.appState,
    required this.room,
    required this.initialDate,
    required this.onSelectSlot,
  });

  @override
  State<_RoomSessionSheetBody> createState() => _RoomSessionSheetBodyState();
}

class _RoomSessionSheetBodyState extends State<_RoomSessionSheetBody> {
  late DateTime _selectedDate;
  String _statusFilter = 'ALL'; // ALL | AVAILABLE | OCCUPIED
  late Future<List<RoomSessionSlot>> _slotsFuture;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
    _reloadSlots();
  }

  void _reloadSlots() {
    _slotsFuture = widget.appState.fetchRoomHourlySlots(
      widget.room.id,
      DateTimeHelper.toIsoDate(_selectedDate),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _reloadSlots();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (_, scrollController) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Jadwal Sesi · ${widget.room.name}', style: textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.room.location} · Kapasitas ${widget.room.capacity} org',
                    style: textTheme.bodySmall?.copyWith(
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickDate,
                          style: OutlinedButton.styleFrom(
                            alignment: Alignment.centerLeft,
                          ),
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: Text(
                            DateTimeHelper.toReadableDate(
                              DateTimeHelper.toIsoDate(_selectedDate),
                            ),
                            style: const TextStyle(
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _selectedDate = DateTime.now();
                            _reloadSlots();
                          });
                        },
                        child: const Text('Hari Ini'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      _FilterPill(
                        label: 'Semua',
                        selected: _statusFilter == 'ALL',
                        onTap: () => setState(() => _statusFilter = 'ALL'),
                      ),
                      _FilterPill(
                        label: 'Tersedia',
                        selected: _statusFilter == 'AVAILABLE',
                        onTap: () => setState(() => _statusFilter = 'AVAILABLE'),
                      ),
                      _FilterPill(
                        label: 'Terisi',
                        selected: _statusFilter == 'OCCUPIED',
                        onTap: () => setState(() => _statusFilter = 'OCCUPIED'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: FutureBuilder<List<RoomSessionSlot>>(
                future: _slotsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              snapshot.error.toString(),
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppTheme.dangerPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () => setState(_reloadSlots),
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final rawSlots = snapshot.data ?? const [];
                  final filtered = rawSlots.where((s) {
                    if (_statusFilter == 'AVAILABLE') return s.isAvailable;
                    if (_statusFilter == 'OCCUPIED') return !s.isAvailable;
                    return true;
                  }).toList();

                  if (filtered.isEmpty) {
                    return Center(
                      child: Text(
                        'Tidak ada sesi yang sesuai filter.',
                        style: textTheme.bodySmall,
                      ),
                    );
                  }

                  return ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final slot = filtered[i];
                      final past = DateTimeHelper.isPastSession(
                        _selectedDate,
                        slot.startTime,
                      );
                      final canBook = slot.isAvailable && !past;

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      DateTimeHelper.formatSessionLabel(
                                        slot.session,
                                      ),
                                      style: textTheme.titleSmall?.copyWith(
                                        fontFeatures: AppTheme.tabularNums,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        StatusBadge(
                                          label: past && slot.isAvailable
                                              ? 'Terlewat'
                                              : (slot.isAvailable
                                                    ? 'Tersedia'
                                                    : slot.statusLabel),
                                          code: past && slot.isAvailable
                                              ? 'SELESAI_LEWAT'
                                              : slot.statusCode,
                                        ),
                                      ],
                                    ),
                                    if (!slot.isAvailable &&
                                        slot.detail.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        slot.detail,
                                        style: textTheme.labelSmall,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (canBook) ...[
                                const SizedBox(width: 12),
                                FilledButton(
                                  onPressed: () {
                                    Navigator.pop(context);
                                    widget.onSelectSlot(
                                      _selectedDate,
                                      slot.session,
                                    );
                                  },
                                  child: const Text('Pinjam'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: AppTheme.brandSoft,
      backgroundColor: AppTheme.surfaceCard,
      side: BorderSide(
        color: selected ? AppTheme.brandBorder : AppTheme.borderColor,
      ),
      labelStyle: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: selected ? AppTheme.brandPrimary : AppTheme.textSecondary,
      ),
    );
  }
}
