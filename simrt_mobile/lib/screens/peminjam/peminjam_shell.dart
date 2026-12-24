import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../models/room_model.dart';
import '../../state/app_state.dart';
import '../../widgets/confirm_logout_dialog.dart';
import '../../widgets/notification_sheet.dart';
import 'peminjam_booking_form_tab.dart';
import 'peminjam_my_bookings_tab.dart';
import 'peminjam_rooms_tab.dart';

class PeminjamShell extends StatefulWidget {
  final AppState appState;

  const PeminjamShell({super.key, required this.appState});

  @override
  State<PeminjamShell> createState() => _PeminjamShellState();
}

class _PeminjamShellState extends State<PeminjamShell> {
  int _index = 0; // 0: Ruangan, 1: Peminjaman Saya
  int _refreshNonce = 0;

  String _initialsFor(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'P';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _openBookingForm(
    RoomModel? room, {
    DateTime? date,
    String? session,
  }) async {
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(
            toolbarHeight: 56,
            title: const Text('Pinjam Ruangan'),
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            titleTextStyle: const TextStyle(
              fontSize: 18.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: 0.2,
            ),
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.brandPrimary, AppTheme.brandAccent],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                border: Border(bottom: BorderSide(color: AppTheme.brandDark)),
              ),
            ),
            shape: const Border(),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppTheme.maxContentWidth,
              ),
              child: PeminjamBookingFormTab(
                appState: widget.appState,
                preselectedRoomId: room?.id,
                preselectedDate: date,
                preselectedSession: session,
                onSubmitted: () => Navigator.of(ctx).pop(true),
              ),
            ),
          ),
        ),
      ),
    );
    if (submitted == true && mounted) {
      setState(() {
        _index = 1;
        _refreshNonce++;
      });
    }
  }

  Future<void> _showGuideDialog() async {
    await showDialog<void>(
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
            constraints: const BoxConstraints(maxWidth: 480),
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
                          'Panduan Peminjaman Ruangan',
                          style: textTheme.titleMedium?.copyWith(
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close, size: 20),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.neutralSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.brandBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Alur Cepat Peminjaman',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const _GuideStep(
                          number: '1',
                          text:
                              'Pilih tab Tersedia lalu pilih tanggal pada strip tanggal atau ikon kalender.',
                        ),
                        const SizedBox(height: 8),
                        const _GuideStep(
                          number: '2',
                          text:
                              'Ruangan tanpa peminjam tersedia 07:00–16:00 WIB. Ketuk ruangan untuk melihat jadwal terpakai atau langsung meminjam.',
                        ),
                        const SizedBox(height: 8),
                        const _GuideStep(
                          number: '3',
                          text:
                              'Pilih jam & menit mulai serta durasi, lengkapi Unit dan Nama Kegiatan, lalu konfirmasi peminjaman.',
                        ),
                        const SizedBox(height: 8),
                        const _GuideStep(
                          number: '4',
                          text:
                              'Pantau riwayat atau batalkan jadwal aktif di tab Peminjaman.',
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Mengerti'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showProfileSheet() async {
    final user = widget.appState.currentUser;
    if (user == null) {
      await showConfirmLogoutDialog(context, widget.appState);
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: AppTheme.brandSoft,
                      child: Text(
                        _initialsFor(user.fullName),
                        style: textTheme.titleMedium?.copyWith(
                          color: AppTheme.brandPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.fullName, style: textTheme.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            'NIP: ${user.nip}',
                            style: textTheme.bodySmall?.copyWith(
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.unit.isEmpty
                                ? user.roleLabel
                                : '${user.unit} · ${user.roleLabel}',
                            style: textTheme.labelMedium?.copyWith(
                              color: AppTheme.brandPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: const Icon(
                    Icons.help_outline_rounded,
                    color: AppTheme.brandPrimary,
                  ),
                  title: Text(
                    'Panduan Peminjaman',
                    style: textTheme.titleSmall,
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textMuted,
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showGuideDialog();
                  },
                ),
                const Divider(),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    showConfirmLogoutDialog(context, widget.appState);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.dangerPrimary,
                    side: const BorderSide(color: AppTheme.dangerBorder),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  icon: const Icon(Icons.logout, size: 20),
                  label: const Text('Keluar'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleRefresh() async {
    await widget.appState.refreshAllData();
    if (mounted) {
      setState(() => _refreshNonce++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.appState.currentUser;
    final unread = widget.appState.unreadNotificationCount;
    final error = widget.appState.errorMessage;

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) {
          setState(() => _index = 0);
        }
      },
      child: Scaffold(
        backgroundColor: AppTheme.surfaceBg,
        body: Column(
          children: [
            // Header Medical Cerulean seragam Web SIMRT (tanpa teks sapaan)
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.brandPrimary, AppTheme.brandAccent],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                border: Border(
                  bottom: BorderSide(color: AppTheme.brandDark),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x2E1682AB),
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppTheme.maxContentWidth,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          // Judul SIMRT beserta kepanjangannya
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'SIMRT',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 0.4,
                                    height: 1.1,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Sistem Informasi Manajemen Ruangan Terpadu',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                    height: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            tooltip: 'Notifikasi',
                            onPressed: () => showNotificationSheet(
                              context,
                              widget.appState,
                            ),
                            icon: Badge(
                              isLabelVisible: unread > 0,
                              label: Text('$unread'),
                              child: const Icon(
                                Icons.notifications_outlined,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Tooltip(
                            message: 'Menu Akun',
                            child: Material(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                              child: InkWell(
                                onTap: _showProfileSheet,
                                borderRadius: BorderRadius.circular(999),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    4,
                                    4,
                                    8,
                                    4,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        radius: 16,
                                        backgroundColor: Colors.white,
                                        child: Text(
                                          _initialsFor(user?.fullName ?? 'P'),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.brandPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 18,
                                        color: Colors.white,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Konten utama
            Expanded(
              child: RefreshIndicator(
                color: AppTheme.brandPrimary,
                onRefresh: _handleRefresh,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppTheme.maxContentWidth,
                    ),
                    child: Column(
                      children: [
                        if (error != null) _buildErrorBanner(context, error),
                        Expanded(child: _buildBody()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _PeminjamBottomNav(
          selectedIndex: _index,
          onSelected: (i) => setState(() => _index = i),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context, String message) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.dangerSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.dangerBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off, color: AppTheme.dangerPrimary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: textTheme.bodySmall?.copyWith(
                color: AppTheme.dangerPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: _handleRefresh,
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_index == 0) {
      return PeminjamRoomsTab(
        appState: widget.appState,
        refreshNonce: _refreshNonce,
        onQuickBook: _openBookingForm,
      );
    }
    return PeminjamMyBookingsTab(appState: widget.appState);
  }
}

class _GuideStep extends StatelessWidget {
  final String number;
  final String text;

  const _GuideStep({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          margin: const EdgeInsets.only(top: 1),
          decoration: const BoxDecoration(
            color: AppTheme.brandPrimary,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: textTheme.bodySmall?.copyWith(color: AppTheme.textPrimary),
          ),
        ),
      ],
    );
  }
}

class _PeminjamBottomNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const _PeminjamBottomNav({
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceCard,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.borderColor)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(
              children: [
                Expanded(
                  child: _BottomNavItem(
                    icon: Icons.meeting_room_outlined,
                    selectedIcon: Icons.meeting_room,
                    label: 'Ruangan',
                    selected: selectedIndex == 0,
                    onTap: () => onSelected(0),
                  ),
                ),
                Expanded(
                  child: _BottomNavItem(
                    icon: Icons.assignment_outlined,
                    selectedIcon: Icons.assignment,
                    label: 'Peminjaman',
                    selected: selectedIndex == 1,
                    onTap: () => onSelected(1),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.brandPrimary : AppTheme.textMuted;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(selected ? selectedIcon : icon, size: 26, color: color),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
