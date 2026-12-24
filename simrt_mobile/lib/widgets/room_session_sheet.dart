import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/date_time_helper.dart';
import '../models/booking_model.dart';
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
    builder: (ctx) => _RoomScheduleSheetBody(
      appState: appState,
      room: room,
      initialDate: initialDate ?? DateTime.now(),
      onBookRoom: (date) => onSelectSlot(date, ''),
    ),
  );
}

class _RoomScheduleSheetBody extends StatefulWidget {
  final AppState appState;
  final RoomModel room;
  final DateTime initialDate;
  final void Function(DateTime date) onBookRoom;

  const _RoomScheduleSheetBody({
    required this.appState,
    required this.room,
    required this.initialDate,
    required this.onBookRoom,
  });

  @override
  State<_RoomScheduleSheetBody> createState() => _RoomScheduleSheetBodyState();
}

class _RoomScheduleSheetBodyState extends State<_RoomScheduleSheetBody> {
  late DateTime _selectedDate;
  late Future<List<BookingModel>> _bookingsFuture;

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime(
      widget.initialDate.year,
      widget.initialDate.month,
      widget.initialDate.day,
    );
    _reloadBookings();
  }

  void _reloadBookings({bool forceRefresh = false}) {
    _bookingsFuture = widget.appState
        .fetchUsedBookingsForDate(
          DateTimeHelper.toIsoDate(_selectedDate),
          forceRefresh: forceRefresh,
        )
        .then(
          (all) => all
              .where(
                (b) =>
                    b.roomId == widget.room.id &&
                    b.status != 'DIBATALKAN' &&
                    b.status != 'DITOLAK',
              )
              .toList()
            ..sort((a, b) => a.startTime.compareTo(b.startTime)),
        );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isPastDate = _selectedDate.isBefore(_today);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.68,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      builder: (_, scrollController) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.room.name, style: textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.room.location} · Kapasitas ${widget.room.capacity} org',
                    style: textTheme.bodySmall?.copyWith(
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 16,
                        color: AppTheme.brandPrimary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          DateTimeHelper.toFullReadableDate(_selectedDate),
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                            fontFeatures: AppTheme.tabularNums,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: FutureBuilder<List<BookingModel>>(
                future: _bookingsFuture,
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
                              onPressed: () => setState(
                                () => _reloadBookings(forceRefresh: true),
                              ),
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final used = snapshot.data ?? const [];
                  if (used.isEmpty) {
                    return ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(16),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.successSoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppTheme.successBorder),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.check_circle_outline_rounded,
                                color: AppTheme.successPrimary,
                                size: 22,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Tersedia 07:00–16:00 WIB',
                                      style: textTheme.titleSmall?.copyWith(
                                        color: AppTheme.successPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: AppTheme.tabularNums,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Belum ada peminjam pada tanggal ini. Anda bebas memilih jam dan menit mulai maupun selesai.',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }

                  return ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        'Jadwal Terpakai (${used.length})',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Jam di luar daftar berikut masih tersedia dalam jam operasional 07:00–16:00 WIB.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: AppTheme.borderColor),
                        ),
                        child: Column(
                          children: [
                            for (int i = 0; i < used.length; i++) ...[
                              if (i > 0)
                                const Divider(indent: 16, endIndent: 16),
                              _buildUsedRow(used[i], textTheme),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                decoration: const BoxDecoration(
                  color: AppTheme.surfaceCard,
                  border: Border(top: BorderSide(color: AppTheme.borderColor)),
                ),
                child: FilledButton(
                  onPressed: isPastDate
                      ? null
                      : () {
                          Navigator.pop(context);
                          widget.onBookRoom(_selectedDate);
                        },
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    isPastDate
                        ? 'Tanggal Sudah Terlewat'
                        : 'Pinjam Ruangan Ini',
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildUsedRow(BookingModel booking, TextTheme textTheme) {
    final currentNip = widget.appState.currentUser?.nip;
    final isMine = currentNip != null &&
        currentNip.isNotEmpty &&
        currentNip == booking.borrowerNip;
    final unitName = booking.borrowerName.trim().isEmpty
        ? '-'
        : booking.borrowerName.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.schedule_outlined,
                size: 16,
                color: AppTheme.warningPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                '${booking.startTime}–${booking.endTime} WIB',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
              const Spacer(),
              isMine
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.brandSoft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppTheme.brandBorder),
                      ),
                      child: const Text(
                        'Jadwal Anda',
                        style: TextStyle(
                          fontSize: 12,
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
          const SizedBox(height: 6),
          Text(
            booking.title,
            style: textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Unit: $unitName',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
