import 'package:flutter/material.dart';

class StatusBadge extends StatelessWidget {
  final String label;
  final String code;

  const StatusBadge({
    super.key,
    required this.label,
    required this.code,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _colorsFor(code);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colors.$1,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.$2,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  (Color, Color) _colorsFor(String status) {
    switch (status.toUpperCase()) {
      case 'TERSEDIA':
      case 'DISETUJUI':
      case 'SELESAI':
        return (const Color(0xFFDCFCE7), const Color(0xFF166534));
      case 'MENUNGGU':
      case 'ANTREAN':
        return (const Color(0xFFFEF3C7), const Color(0xFF92400E));
      case 'BERLANGSUNG':
      case 'TERISI':
      case 'SUDAH_DIPINJAM':
        return (const Color(0xFFDBEAFE), const Color(0xFF1E40AF));
      case 'RUSAK':
      case 'DITOLAK':
      case 'DIBATALKAN':
        return (const Color(0xFFFEE2E2), const Color(0xFF991B1B));
      default:
        return (const Color(0xFFF1F5F9), const Color(0xFF334155));
    }
  }
}
