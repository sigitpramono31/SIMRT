import 'package:flutter/material.dart';
import '../state/app_state.dart';

Future<void> showConfirmLogoutDialog(
  BuildContext context,
  AppState appState,
) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Konfirmasi Keluar'),
      content: const Text('Apakah Anda yakin ingin keluar dari sesi saat ini?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Keluar'),
        ),
      ],
    ),
  );
  if (yes == true) {
    await appState.logout();
  }
}
