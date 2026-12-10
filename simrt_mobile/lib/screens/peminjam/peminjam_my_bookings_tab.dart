import 'package:flutter/material.dart';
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
  String _filter = 'SEMUA'; // SEMUA | AKTIF | SELESAI

  List<BookingModel> _filteredList() {
    final all = widget.appState.bookings;
    if (_filter == 'AKTIF') {
      return all
          .where((b) =>
              b.status == 'DISETUJUI' ||
              b.status == 'BERLANGSUNG' ||
              b.status == 'MENUNGGU')
          .toList();
    }
    if (_filter == 'SELESAI') {
      return all
          .where((b) =>
              b.status == 'SELESAI' ||
              b.status == 'DITOLAK' ||
              b.status == 'DIBATALKAN')
          .toList();
    }
    return all;
  }

  Future<void> _showHistoryModal(BookingModel booking) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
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
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${booking.roomName} · ${booking.date} (${booking.startTime}–${booking.endTime})',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: _buildHistoryContent(snapshot, controller),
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
            style: const TextStyle(color: Color(0xFF991B1B)),
          ),
        ),
      );
    }
    final items = snapshot.data ?? const [];
    if (items.isEmpty) {
      return const Center(
        child: Text(
          'Belum ada catatan riwayat untuk peminjaman ini.',
          style: TextStyle(color: Color(0xFF64748B)),
        ),
      );
    }
    return ListView.separated(
      controller: controller,
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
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
                    StatusBadge(label: transition, code: h.toStatus),
                    const Spacer(),
                    Text(
                      h.changedAt,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(h.description, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 4),
                Text(
                  'Oleh: ${h.actorName} (${h.actorRole})',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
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
          'Yakin membatalkan "${booking.title}" di ${booking.roomName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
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
    final items = _filteredList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Semua'),
              selected: _filter == 'SEMUA',
              onSelected: (_) => setState(() => _filter = 'SEMUA'),
            ),
            ChoiceChip(
              label: const Text('Aktif'),
              selected: _filter == 'AKTIF',
              onSelected: (_) => setState(() => _filter = 'AKTIF'),
            ),
            ChoiceChip(
              label: const Text('Selesai'),
              selected: _filter == 'SELESAI',
              onSelected: (_) => setState(() => _filter = 'SELESAI'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Belum ada peminjaman pada kategori ini.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF64748B)),
              ),
            ),
          )
        else
          ...items.map(_buildBookingCard),
      ],
    );
  }

  Widget _buildBookingCard(BookingModel b) {
    // Sesuai SimrtRoomStore.updateBookingStatusDb: pembatalan berlaku untuk DISETUJUI & BERLANGSUNG
    final canCancel = b.status == 'DISETUJUI' || b.status == 'BERLANGSUNG';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      b.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(label: b.statusLabel, code: b.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${b.roomName} · ${b.date} · ${b.startTime}–${b.endTime} WIB',
                style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
              ),
              if (b.note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Ket: ${b.note}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _showHistoryModal(b),
                    icon: const Icon(Icons.history, size: 16),
                    label: const Text('Riwayat'),
                  ),
                  if (canCancel)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                      ),
                      onPressed: widget.appState.submitting
                          ? null
                          : () => _confirmCancel(b),
                      icon: const Icon(Icons.cancel_outlined, size: 16),
                      label: const Text('Batalkan'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
