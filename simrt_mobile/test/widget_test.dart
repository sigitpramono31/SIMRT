import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simrt_mobile/core/app_theme.dart';
import 'package:simrt_mobile/main.dart';
import 'package:simrt_mobile/models/booking_model.dart';
import 'package:simrt_mobile/models/room_model.dart';
import 'package:simrt_mobile/models/user_model.dart';
import 'package:simrt_mobile/screens/admin/admin_shell.dart';
import 'package:simrt_mobile/screens/peminjam/peminjam_booking_form_tab.dart';
import 'package:simrt_mobile/screens/peminjam/peminjam_shell.dart';
import 'package:simrt_mobile/state/app_state.dart';

void main() {
  testWidgets('SIMRT Mobile menampilkan layar login awal', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const SimrtMobileApp());
    await tester.pumpAndSettle();

    expect(find.text('SIMRT Mobile'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('PeminjamShell navigasi tab, quick-book, dan validasi form bekerja',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState()
      ..initialized = true
      ..currentUser = const UserModel(
        nip: 'peminjam',
        fullName: 'Staf Peminjam',
        unit: 'Unit Pelayanan',
        role: 'PEMINJAM',
        active: true,
      )
      ..rooms = const [
        RoomModel(
          id: 'R-01',
          name: 'Ruangan OK',
          building: 'Siti Bariyah',
          floor: 'Lantai 4',
          capacity: 10,
          statusCode: 'TERSEDIA',
          statusLabel: 'Tersedia',
          statusDetail: 'Belum ada peminjam',
          maintenanceMode: false,
          maintenanceReason: '',
          managers: ['Pengelola Fasilitas'],
        ),
      ]
      ..bookings = const [
        BookingModel(
          id: 'BK-100',
          roomId: 'R-01',
          roomName: 'Ruangan OK',
          borrowerNip: 'peminjam',
          borrowerName: 'Staf Peminjam',
          title: 'Rapat Evaluasi',
          date: '2026-12-10',
          startTime: '09:00',
          endTime: '11:00',
          urgency: 'RUTIN',
          status: 'DISETUJUI',
          note: 'Koordinasi unit',
        ),
      ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PeminjamShell(appState: state),
      ),
    );
    await tester.pumpAndSettle();

    // Halaman awal langsung Ruangan dengan kartu nama biru + 2 sub-tab
    expect(find.text('Staf Peminjam'), findsOneWidget);
    expect(find.text('Ruang Tersedia'), findsOneWidget);
    expect(find.text('Ruangan Terpakai'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ruangan OK'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ruangan OK'), findsOneWidget);
    expect(find.text('Cek Sesi'), findsOneWidget);

    // Cek sub-tab Ruangan Terpakai (scroll balik ke atas ke SegmentedButton)
    await tester.scrollUntilVisible(
      find.text('Ruangan Terpakai'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Ruangan Terpakai'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ruangan Terpakai ·'), findsOneWidget);

    // Pindah ke tab Peminjaman Saya dan pastikan booking & riwayat dibatalkan tampil
    await tester.tap(find.text('Peminjaman'));
    await tester.pumpAndSettle();
    expect(find.text('Rapat Evaluasi'), findsOneWidget);
    expect(find.text('Terjadwal'), findsOneWidget);
    expect(find.text('Riwayat Status'), findsOneWidget);
    expect(find.text('Batalkan'), findsOneWidget);
    expect(find.text('Riwayat dibatalkan (0)'), findsOneWidget);

    // Tes validasi form PeminjamBookingFormTab
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: PeminjamBookingFormTab(
            appState: state,
            onSubmitted: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jadwalkan Peminjaman'));
    await tester.pumpAndSettle();
    expect(find.text('Nama kegiatan wajib diisi.'), findsOneWidget);
  });

  testWidgets('Admin memantau jadwal terkonfirmasi tanpa antrean persetujuan',
      (tester) async {
    final state = AppState()
      ..initialized = true
      ..currentUser = const UserModel(
        nip: 'admin',
        fullName: 'Administrator Sistem',
        unit: 'Instalasi SIMRS & IT',
        role: 'ADMIN',
        active: true,
      )
      ..rooms = const [
        RoomModel(
          id: 'R-01',
          name: 'Ruangan OK',
          building: 'Siti Bariyah',
          floor: 'Lantai 4',
          capacity: 10,
          statusCode: 'TERSEDIA',
          statusLabel: 'Tersedia',
          statusDetail: 'Belum ada peminjam',
          maintenanceMode: false,
          maintenanceReason: '',
          managers: ['Pengelola Fasilitas'],
        ),
      ]
      ..bookings = const [
        BookingModel(
          id: 'BK-200',
          roomId: 'R-01',
          roomName: 'Ruangan OK',
          borrowerNip: 'peminjam',
          borrowerName: 'Staf Peminjam',
          title: 'Rapat Terjadwal',
          date: '2026-12-11',
          startTime: '09:00',
          endTime: '10:00',
          urgency: 'RUTIN',
          status: 'DISETUJUI',
          note: '',
        ),
        BookingModel(
          id: 'BK-201',
          roomId: 'R-01',
          roomName: 'Ruangan OK',
          borrowerNip: 'peminjam',
          borrowerName: 'Staf Peminjam',
          title: 'Pengajuan Lama',
          date: '2026-12-12',
          startTime: '09:00',
          endTime: '10:00',
          urgency: 'RUTIN',
          status: 'MENUNGGU',
          note: '',
        ),
      ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AdminShell(appState: state),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Jadwal terkonfirmasi/berlangsung: 1'), findsOneWidget);
    expect(find.text('Persetujuan'), findsNothing);

    await tester.tap(find.text('Jadwal').last);
    await tester.pumpAndSettle();
    expect(find.text('Rapat Terjadwal'), findsOneWidget);
    expect(find.text('Pengajuan Lama'), findsNothing);

    await tester.tap(find.text('Ruangan').last);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Status ruangan hanya untuk pemantauan. Pengaturan maintenance belum tersedia di aplikasi mobile.',
      ),
      findsOneWidget,
    );
  });
}
