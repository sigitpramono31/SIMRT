import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../models/room_model.dart';
import '../../state/app_state.dart';
import '../../widgets/confirm_logout_dialog.dart';
import '../../widgets/notification_sheet.dart';
import 'peminjam_booking_form_tab.dart';
import 'peminjam_dashboard_tab.dart';
import 'peminjam_my_bookings_tab.dart';
import 'peminjam_rooms_tab.dart';
import 'peminjam_schedule_tab.dart';

class PeminjamShell extends StatefulWidget {
  final AppState appState;

  const PeminjamShell({super.key, required this.appState});

  @override
  State<PeminjamShell> createState() => _PeminjamShellState();
}

class _PeminjamShellState extends State<PeminjamShell> {
  int _index = 0;
  String? _preselectedRoomId;
  DateTime? _preselectedDate;
  String? _preselectedSession;

  void _openQuickBook(
    RoomModel room, {
    DateTime? date,
    String? session,
  }) {
    setState(() {
      _preselectedRoomId = room.id;
      _preselectedDate = date;
      _preselectedSession = session;
      _index = 3;
    });
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'Dashboard',
      'Daftar Ruangan',
      'Jadwal',
      'Ajukan Peminjaman',
      'Pengajuan Saya',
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
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Dashboard',
              ),
              NavigationDestination(
                icon: Icon(Icons.meeting_room_outlined),
                selectedIcon: Icon(Icons.meeting_room),
                label: 'Ruangan',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month),
                label: 'Jadwal',
              ),
              NavigationDestination(
                icon: Icon(Icons.add_circle_outline),
                selectedIcon: Icon(Icons.add_circle),
                label: 'Ajukan',
              ),
              NavigationDestination(
                icon: Icon(Icons.assignment_outlined),
                selectedIcon: Icon(Icons.assignment),
                label: 'Pengajuan',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_index) {
      case 0:
        return PeminjamDashboardTab(
          appState: widget.appState,
          onQuickBook: _openQuickBook,
          onOpenRoomsTab: () => setState(() => _index = 1),
          onOpenScheduleTab: () => setState(() => _index = 2),
          onOpenBookTab: () => setState(() => _index = 3),
          onOpenMyBookingsTab: () => setState(() => _index = 4),
        );
      case 1:
        return PeminjamRoomsTab(
          appState: widget.appState,
          onQuickBook: _openQuickBook,
        );
      case 2:
        return PeminjamScheduleTab(appState: widget.appState);
      case 3:
        return PeminjamBookingFormTab(
          appState: widget.appState,
          preselectedRoomId: _preselectedRoomId,
          preselectedDate: _preselectedDate,
          preselectedSession: _preselectedSession,
          onSubmitted: () => setState(() => _index = 4),
        );
      default:
        return PeminjamMyBookingsTab(appState: widget.appState);
    }
  }
}
