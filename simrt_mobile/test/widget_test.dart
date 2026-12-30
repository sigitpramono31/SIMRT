import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simrt_mobile/core/app_config.dart';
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

    expect(find.text('SIMRT'), findsOneWidget);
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
      ..units = const ['Diklat', 'IGD', 'Unit Pelayanan']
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

    // Halaman awal langsung Ruangan dengan header SIMRT + subjudul (tanpa sapaan) + 2 tab Tersedia/Terpakai + grup gedung
    expect(find.text('SIMRT'), findsOneWidget);
    expect(find.text('Manajemen Ruangan Terpadu'), findsOneWidget);
    expect(find.text('Halo, Staf Peminjam'), findsNothing);
    expect(find.text('Tersedia'), findsOneWidget);
    expect(find.text('Terpakai'), findsOneWidget);
    expect(find.text('SITI BARIYAH'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ruangan OK'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ruangan OK'), findsOneWidget);
    expect(find.text('Tersedia 07:00–16:00'), findsOneWidget);

    // Cek sub-tab Terpakai (default semua ruangan & semua tanggal + filter)
    await tester.scrollUntilVisible(
      find.text('Terpakai'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Terpakai'));
    await tester.pumpAndSettle();
    expect(find.textContaining('RUANGAN TERPAKAI ('), findsOneWidget);
    expect(find.text('Semua Ruangan'), findsOneWidget);
    expect(find.text('Semua Tanggal'), findsOneWidget);

    // Pindah ke tab Peminjaman Saya dan pastikan booking & arsip tampil
    await tester.tap(find.text('Peminjaman'));
    await tester.pumpAndSettle();
    expect(find.text('Rapat Evaluasi'), findsOneWidget);
    expect(find.text('Terjadwal'), findsOneWidget);
    expect(find.text('Riwayat Status'), findsOneWidget);
    expect(find.text('Batalkan'), findsOneWidget);
    expect(find.text('Selesai & Dibatalkan (0)'), findsOneWidget);

    // Tes validasi form PeminjamBookingFormTab
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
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
    expect(find.text('Jam Mulai *', findRichText: true), findsOneWidget);
    expect(find.text('Durasi *', findRichText: true), findsOneWidget);
    expect(find.text('Unit *', findRichText: true), findsOneWidget);
    expect(find.text('Unit Pelayanan'), findsOneWidget);

    // Uji buka dropdown Unit dan pilih opsi lain
    await tester.ensureVisible(find.text('Unit Pelayanan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unit Pelayanan'));
    await tester.pumpAndSettle();
    expect(find.text('IGD'), findsOneWidget);
    await tester.tap(find.text('IGD'));
    await tester.pumpAndSettle();
    expect(find.text('IGD'), findsOneWidget);

    await tester.ensureVisible(find.text('Jadwalkan Peminjaman'));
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

  test('AppState auto-logout saat sesi berakhir (HTTP 401)', () async {
    SharedPreferences.setMockInitialValues({
      AppConfig.prefUserJson: '{"nip":"peminjam","accessToken":"tok-lama"}',
    });
    final state = AppState()
      ..initialized = true
      ..currentUser = const UserModel(
        nip: 'peminjam',
        fullName: 'Staf Peminjam',
        unit: 'Unit Pelayanan',
        role: 'PEMINJAM',
        active: true,
        accessToken: 'tok-lama',
      );
    state.api.authToken = 'tok-lama';

    await state.handleSessionExpired(
      'Sesi tidak valid atau sudah berakhir. Silakan login kembali.',
    );

    expect(state.currentUser, isNull);
    expect(state.api.authToken, isNull);
    expect(
      state.errorMessage,
      'Sesi tidak valid atau sudah berakhir. Silakan login kembali.',
    );

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AppConfig.prefUserJson), isNull);
  });
}
