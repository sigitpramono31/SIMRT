import 'package:flutter/material.dart';
import '../core/app_theme.dart';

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
    final (bg, fg) = _styleFor(code);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: fg,
          fontSize: 13,
          height: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// (background, text) — soft tinted pill seragam tanpa garis tepi tebal
  (Color, Color) _styleFor(String status) {
    switch (status.toUpperCase()) {
      case 'TERSEDIA':
      case 'DISETUJUI':
      case 'SELESAI':
        return (AppTheme.successSoft, AppTheme.successPrimary);
      case 'BERLANGSUNG':
      case 'JADWAL_ANDA':
        return (AppTheme.brandSoft, AppTheme.brandPrimary);
      case 'MENUNGGU':
      case 'ANTREAN':
      case 'TERISI':
      case 'SUDAH_DIPINJAM':
        return (AppTheme.warningSoft, AppTheme.warningPrimary);
      case 'RUSAK':
      case 'DITOLAK':
      case 'DIBATALKAN':
        return (AppTheme.dangerSoft, AppTheme.dangerPrimary);
      default:
        return (AppTheme.neutralSoft, AppTheme.textSecondary);
    }
  }
}
