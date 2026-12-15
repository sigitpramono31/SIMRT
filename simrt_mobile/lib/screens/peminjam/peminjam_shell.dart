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

  Future<void> _openBookingForm(
    RoomModel? room, {
    DateTime? date,
    String? session,
  }) async {
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('Ajukan Peminjaman')),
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
      setState(() => _index = 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'Ruangan',
      'Peminjaman Saya',
    ];
    final unread = widget.appState.unreadNotificationCount;

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) {
          setState(() => _index = 0);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titles[_index]),
          actions: [
            IconButton(
              tooltip: 'Notifikasi',
              onPressed: () => showNotificationSheet(context, widget.appState),
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: () => widget.appState.refreshAllData(),
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: 'Keluar',
              onPressed: () =>
                  showConfirmLogoutDialog(context, widget.appState),
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () => widget.appState.refreshAllData(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppTheme.maxContentWidth,
              ),
              child: _buildBody(),
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppTheme.borderColor)),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.meeting_room_outlined),
                selectedIcon: Icon(Icons.meeting_room),
                label: 'Ruangan',
              ),
              NavigationDestination(
                icon: Icon(Icons.assignment_outlined),
                selectedIcon: Icon(Icons.assignment),
                label: 'Peminjaman',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_index == 0) {
      return PeminjamRoomsTab(
        appState: widget.appState,
        onQuickBook: _openBookingForm,
      );
    }
    return PeminjamMyBookingsTab(appState: widget.appState);
  }
}
