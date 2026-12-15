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
  /// Selaras SIMRT Desktop V5: menampilkan peminjaman aktif
  List<BookingModel> _activeBookings() {
    return widget.appState.bookings
        .where((b) => b.status == 'DISETUJUI' || b.status == 'BERLANGSUNG')
        .toList();
  }

  List<BookingModel> _cancelledBookings() {
    return widget.appState.bookings
        .where((b) => b.status == 'DIBATALKAN' || b.status == 'SELESAI')
        .toList();
  }

  Future<void> _showCancelledModal(List<BookingModel> archived) async {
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
                    'Riwayat Dibatalkan / Selesai (${archived.length})',
                    style: textTheme.titleLarge,
                  ),
                ),
                const Divider(),
                Expanded(
                  child: archived.isEmpty
                      ? Center(
                          child: Text(
                            'Belum ada data riwayat.',
                            style: textTheme.bodySmall,
                          ),
                        )
                      : ListView.separated(
                          controller: controller,
                          padding: const EdgeInsets.all(16),
                          itemCount: archived.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, i) {
                            final b = archived[i];
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            b.title,
                                            style: textTheme.titleSmall,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        StatusBadge(
                                          label: b.statusLabel,
                                          code: b.status,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${b.roomName} · ${DateTimeHelper.toReadableDate(b.date)} (${b.startTime}–${b.endTime} WIB)',
                                      style: textTheme.labelSmall?.copyWith(
                                        fontFeatures: AppTheme.tabularNums,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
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
                            'Riwayat Status · ${booking.title}',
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
          'Belum ada catatan riwayat untuk peminjaman ini.',
          style: textTheme.bodySmall,
        ),
      );
    }
    return ListView.separated(
      controller: controller,
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final h = items[i];
        final transition = h.fromStatus.isEmpty
            ? h.toStatus
            : '${h.fromStatus} → ${h.toStatus}';
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: StatusBadge(label: transition, code: h.toStatus),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      h.changedAt,
                      style: textTheme.labelSmall?.copyWith(
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  h.description,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Oleh: ${h.actorName} (${h.actorRole})',
                  style: textTheme.labelSmall,
                ),
              ],
            ),
          ),
        );
      },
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
    final archived = _cancelledBookings();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Daftar ini hanya menampilkan peminjaman yang terjadwal atau sedang berlangsung.',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Tidak ada peminjaman aktif. Peminjaman selesai, ditolak, atau dibatalkan tidak ditampilkan.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
            ),
          )
        else
          ...items.map((b) => _buildBookingCard(b, textTheme)),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _showCancelledModal(archived),
          icon: const Icon(Icons.archive_outlined, size: 18),
          label: Text('Riwayat dibatalkan (${archived.length})'),
        ),
      ],
    );
  }

  Widget _buildBookingCard(BookingModel b, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.roomName, style: textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(b.title, style: textTheme.titleSmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(label: b.statusLabel, code: b.status),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${DateTimeHelper.toReadableDate(b.date)} · ${b.startTime}–${b.endTime} WIB',
                style: textTheme.bodySmall?.copyWith(
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Keterangan: ${b.note.isEmpty ? '—' : b.note}',
                style: textTheme.labelSmall,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _showHistoryModal(b),
                icon: const Icon(Icons.history, size: 16),
                label: const Text('Riwayat Status'),
              ),
              const SizedBox(height: 8),
              FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.dangerSoft,
                  foregroundColor: AppTheme.dangerPrimary,
                  side: const BorderSide(color: AppTheme.dangerBorder),
                ),
                onPressed: widget.appState.submitting
                    ? null
                    : () => _confirmCancel(b),
                child: const Text('Batalkan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
