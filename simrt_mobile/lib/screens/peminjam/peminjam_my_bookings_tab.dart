import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/date_time_helper.dart';
import '../../models/booking_history_model.dart';
import '../../models/booking_model.dart';
import '../../state/app_state.dart';
import '../../widgets/status_badge.dart';

class PeminjamMyBookingsTab extends StatefulWidget {
  final AppState appState;

  const PeminjamMyBookingsTab({super.key, required this.appState});

  @override
  State<PeminjamMyBookingsTab> createState() => _PeminjamMyBookingsTabState();
}

class _PeminjamMyBookingsTabState extends State<PeminjamMyBookingsTab> {
  /// Peminjaman aktif diurutkan: BERLANGSUNG paling atas, lalu jadwal terdekat.
  List<BookingModel> _activeBookings() {
    final list = widget.appState.bookings
        .where((b) => b.status == 'DISETUJUI' || b.status == 'BERLANGSUNG')
        .toList()
      ..sort((a, b) {
        final aLive = a.status == 'BERLANGSUNG' ? 0 : 1;
        final bLive = b.status == 'BERLANGSUNG' ? 0 : 1;
        if (aLive != bLive) return aLive.compareTo(bLive);
        final cmpDate = a.date.compareTo(b.date);
        return cmpDate != 0 ? cmpDate : a.startTime.compareTo(b.startTime);
      });
    return list;
  }

  /// Arsip selesai/dibatalkan diurutkan dari yang paling baru.
  List<BookingModel> _archivedBookings() {
    final list = widget.appState.bookings
        .where((b) => b.status == 'DIBATALKAN' || b.status == 'SELESAI')
        .toList()
      ..sort((a, b) {
        final cmpDate = b.date.compareTo(a.date);
        return cmpDate != 0 ? cmpDate : b.startTime.compareTo(a.startTime);
      });
    return list;
  }

  String _humanStatus(String raw) {
    switch (raw.toUpperCase()) {
      case 'DISETUJUI':
        return 'Terjadwal';
      case 'BERLANGSUNG':
        return 'Berlangsung';
      case 'DIBATALKAN':
        return 'Dibatalkan';
      case 'SELESAI':
        return 'Selesai';
      case 'DITOLAK':
        return 'Ditolak';
      case 'MENUNGGU':
        return 'Menunggu';
      default:
        return raw;
    }
  }

  Future<void> _showArchivedModal(List<BookingModel> archived) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          minChildSize: 0.35,
          maxChildSize: 0.85,
          builder: (_, controller) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(
                    'Selesai & Dibatalkan (${archived.length})',
                    style: textTheme.titleLarge?.copyWith(
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ),
                const Divider(),
                Expanded(
                  child: archived.isEmpty
                      ? Center(
                          child: Text(
                            'Belum ada data arsip peminjaman.',
                            style: textTheme.bodySmall,
                          ),
                        )
                      : ListView(
                          controller: controller,
                          padding: const EdgeInsets.all(16),
                          children: [
                            Card(
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  for (int i = 0; i < archived.length; i++) ...[
                                    if (i > 0) const Divider(indent: 16),
                                    Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  archived[i].title,
                                                  style: textTheme.titleSmall,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              StatusBadge(
                                                label: archived[i].statusLabel,
                                                code: archived[i].status,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${archived[i].roomName} · ${DateTimeHelper.toReadableDate(archived[i].date)} (${archived[i].startTime}–${archived[i].endTime} WIB)',
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              fontFeatures:
                                                  AppTheme.tabularNums,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showHistoryModal(BookingModel booking) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          minChildSize: 0.35,
          maxChildSize: 0.85,
          builder: (_, controller) {
            return FutureBuilder<List<BookingHistoryModel>>(
              future: widget.appState.fetchBookingHistory(booking.id),
              builder: (context, snapshot) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Log Status · ${booking.title}',
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${booking.roomName} · ${DateTimeHelper.toReadableDate(booking.date)} (${booking.startTime}–${booking.endTime} WIB)',
                            style: textTheme.labelSmall?.copyWith(
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    Expanded(
                      child: _buildHistoryContent(
                        snapshot,
                        controller,
                        textTheme,
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildHistoryContent(
    AsyncSnapshot<List<BookingHistoryModel>> snapshot,
    ScrollController controller,
    TextTheme textTheme,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Text(
            snapshot.error.toString(),
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: AppTheme.dangerPrimary),
          ),
        ),
      );
    }
    final items = snapshot.data ?? const [];
    if (items.isEmpty) {
      return Center(
        child: Text(
          'Belum ada catatan log untuk peminjaman ini.',
          style: textTheme.bodySmall,
        ),
      );
    }
    return ListView(
      controller: controller,
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (int i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(indent: 16),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: StatusBadge(
                              label: items[i].fromStatus.isEmpty
                                  ? _humanStatus(items[i].toStatus)
                                  : '${_humanStatus(items[i].fromStatus)} → ${_humanStatus(items[i].toStatus)}',
                              code: items[i].toStatus,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            items[i].changedAt,
                            style: textTheme.labelSmall?.copyWith(
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        items[i].description,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Oleh: ${items[i].actorName} (${items[i].actorRole})',
                        style: textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _confirmCancel(BookingModel booking) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Peminjaman?'),
        content: Text(
          'Yakin membatalkan “${booking.title}” di ${booking.roomName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.dangerPrimary,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (yes != true) return;
    final err = await widget.appState.cancelBooking(booking.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err ?? 'Peminjaman berhasil dibatalkan.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final items = _activeBookings();
    final archived = _archivedBookings();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text(
          'Peminjaman Aktif (${items.length})',
          style: textTheme.titleMedium?.copyWith(
            fontFeatures: AppTheme.tabularNums,
          ),
        ),
        const SizedBox(height: 10),
        if (widget.appState.loading && items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Tidak ada peminjaman aktif.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  if (i > 0) const Divider(indent: 16),
                  _buildBookingRow(items[i], textTheme),
                ],
              ],
            ),
          ),
        const SizedBox(height: 20),
        Text('Arsip', style: textTheme.titleMedium),
        const SizedBox(height: 10),
        Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _showArchivedModal(archived),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppTheme.neutralSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.archive_outlined,
                      size: 20,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Selesai & Dibatalkan (${archived.length})',
                      style: textTheme.titleSmall?.copyWith(
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    color: AppTheme.textMuted,
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBookingRow(BookingModel b, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.brandSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.event_available_outlined,
                  size: 20,
                  color: AppTheme.brandPrimary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(b.roomName, style: textTheme.titleSmall),
                              const SizedBox(height: 2),
                              Text(b.title, style: textTheme.bodySmall),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(label: b.statusLabel, code: b.status),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${DateTimeHelper.toReadableDate(b.date)} · ${b.startTime}–${b.endTime} WIB',
                      style: textTheme.labelSmall?.copyWith(
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                    if (b.note.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Keterangan: ${b.note}',
                        style: textTheme.labelSmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _showHistoryModal(b),
                  child: const Text('Log Status'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.dangerSoft,
                    foregroundColor: AppTheme.dangerPrimary,
                  ),
                  onPressed: widget.appState.submitting
                      ? null
                      : () => _confirmCancel(b),
                  child: const Text('Batalkan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
