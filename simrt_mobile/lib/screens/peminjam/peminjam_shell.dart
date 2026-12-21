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

  String _initialFor(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'P';
    return trimmed[0].toUpperCase();
  }

  Future<void> _openBookingForm(
    RoomModel? room, {
    DateTime? date,
    String? session,
  }) async {
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('Pinjam Ruangan')),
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
                        _initialFor(user.fullName),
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
                            user.unit.isEmpty
                                ? '${user.roleLabel} · NIP ${user.nip}'
                                : '${user.unit} · ${user.roleLabel}',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 14),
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
                  label: const Text('Keluar dari Akun'),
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
    final textTheme = Theme.of(context).textTheme;

    final headerTitle = _index == 0
        ? (user != null ? 'Halo, ${user.fullName}' : 'Ruangan')
        : 'Peminjaman Saya';
    final headerSubtitle = _index == 0
        ? (user == null
            ? ''
            : (user.unit.isEmpty
                ? user.roleLabel
                : '${user.unit} · ${user.roleLabel}'))
        : 'Jadwal aktif & riwayat peminjaman';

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
            // Header bersih menyatu dengan profil pengguna
            Material(
              color: AppTheme.surfaceCard,
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppTheme.maxContentWidth,
                    ),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppTheme.borderColor),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  headerTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleLarge,
                                ),
                                if (headerSubtitle.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    headerSubtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Notifikasi',
                            onPressed: () =>
                                showNotificationSheet(context, widget.appState),
                            icon: Badge(
                              isLabelVisible: unread > 0,
                              label: Text('$unread'),
                              child: const Icon(
                                Icons.notifications_outlined,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Tooltip(
                            message: 'Profil & Keluar',
                            child: InkWell(
                              onTap: _showProfileSheet,
                              borderRadius: BorderRadius.circular(22),
                              child: CircleAvatar(
                                radius: 21,
                                backgroundColor: AppTheme.brandSoft,
                                child: Text(
                                  _initialFor(user?.fullName ?? 'P'),
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.brandPrimary,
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
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
