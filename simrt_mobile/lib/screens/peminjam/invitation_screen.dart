import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../../core/app_theme.dart';
import '../../core/date_time_helper.dart';
import '../../models/booking_model.dart';
import '../../models/room_model.dart';
import '../../models/staff_directory_item.dart';
import '../../services/invitation_pdf_service.dart';
import '../../state/app_state.dart';
import '../../widgets/app_dropdown.dart';

class InvitationScreen extends StatefulWidget {
  final AppState appState;
  final BookingModel booking;

  const InvitationScreen({
    super.key,
    required this.appState,
    required this.booking,
  });

  @override
  State<InvitationScreen> createState() => _InvitationScreenState();
}

class _InvitationScreenState extends State<InvitationScreen> {
  final _searchCtrl = TextEditingController();
  late final TextEditingController _signerTitleCtrl;
  late final TextEditingController _signerNameCtrl;

  InvitationTemplate _template = InvitationTemplate.resmi;
  bool _pickerExpanded = true;
  final List<StaffDirectoryItem> _selectedStaff = [];

  List<StaffDirectoryItem> get _allStaff =>
      widget.appState.staffDirectory.isNotEmpty
          ? widget.appState.staffDirectory
          : StaffDirectoryItem.placeholderList;

  RoomModel? get _room {
    for (final r in widget.appState.rooms) {
      if (r.id == widget.booking.roomId) return r;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final userUnit = widget.appState.currentUser?.unit.trim() ?? '';
    _signerTitleCtrl = TextEditingController(
      text: userUnit.isNotEmpty ? userUnit : widget.booking.borrowerName,
    );
    _signerNameCtrl = TextEditingController(
      text: widget.appState.currentUser?.fullName ?? widget.booking.borrowerName,
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _signerTitleCtrl.dispose();
    _signerNameCtrl.dispose();
    super.dispose();
  }

  bool _isSelected(StaffDirectoryItem item) =>
      _selectedStaff.any((s) => s.id == item.id);

  void _toggleStaff(StaffDirectoryItem item) {
    setState(() {
      if (_isSelected(item)) {
        _selectedStaff.removeWhere((s) => s.id == item.id);
      } else {
        _selectedStaff.add(item);
      }
    });
  }

  void _openPreview() {
    if (_selectedStaff.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih minimal 1 nama petugas terlebih dahulu.'),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _InvitationPdfPreviewScreen(
          booking: widget.booking,
          room: _room,
          recipients: List<StaffDirectoryItem>.from(_selectedStaff),
          template: _template,
          signerName: _signerNameCtrl.text.trim(),
          signerTitle: _signerTitleCtrl.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final query = _searchCtrl.text.trim().toLowerCase();
    final filteredStaff = query.isEmpty
        ? _allStaff
        : _allStaff
            .where(
              (s) =>
                  s.name.toLowerCase().contains(query) ||
                  s.unit.toLowerCase().contains(query),
            )
            .toList();

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppTheme.inputBorder),
    );

    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      appBar: AppBar(
        toolbarHeight: 56,
        title: const Text('Buat Undangan'),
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
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppTheme.maxContentWidth,
            ),
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                // 1. DETAIL JADWAL
                const Text('DETAIL JADWAL', style: AppTheme.sectionHeaderStyle),
                const SizedBox(height: 8),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.booking.roomName,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.booking.title,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.neutralSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.schedule_outlined,
                                size: 16,
                                color: AppTheme.brandPrimary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  DateTimeHelper.toReadableDate(
                                    widget.booking.date,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppTheme.brandDark,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: AppTheme.tabularNums,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${widget.booking.startTime}–${widget.booking.endTime} WIB',
                                style: textTheme.labelLarge?.copyWith(
                                  fontSize: 14,
                                  fontFeatures: AppTheme.tabularNums,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // 2. TEMPLATE & PENERIMA
                const Text(
                  'TEMPLATE & PENERIMA',
                  style: AppTheme.sectionHeaderStyle,
                ),
                const SizedBox(height: 8),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _InvFieldLabel('Template Surat', required: true),
                        AppDropdown<InvitationTemplate>(
                          value: _template,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          items: InvitationTemplate.values
                              .map(
                                (t) => AppDropdownItem(
                                  value: t,
                                  label: t.label,
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _template = val);
                          },
                        ),
                        const SizedBox(height: 16),
                        const _InvFieldLabel(
                          'Jabatan Penandatangan',
                          optional: true,
                        ),
                        TextField(
                          controller: _signerTitleCtrl,
                          textInputAction: TextInputAction.next,
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                          decoration: InputDecoration(
                            hintText: 'Contoh: Direktur Utama / Kepala Unit',
                            border: fieldBorder,
                            enabledBorder: fieldBorder,
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: AppTheme.brandPrimary,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const _InvFieldLabel(
                          'Nama Penandatangan',
                          optional: true,
                        ),
                        TextField(
                          controller: _signerNameCtrl,
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                          decoration: InputDecoration(
                            hintText: 'Contoh: dr. Fauzan, M.M',
                            border: fieldBorder,
                            enabledBorder: fieldBorder,
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: AppTheme.brandPrimary,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Nama Petugas * (Dropdown Multi-Pilih + Pencarian + Chips)
                        const _InvFieldLabel('Nama Petugas', required: true),
                        InkWell(
                          onTap: () => setState(
                            () => _pickerExpanded = !_pickerExpanded,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceCard,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _pickerExpanded
                                    ? AppTheme.brandPrimary
                                    : AppTheme.inputBorder,
                                width: _pickerExpanded ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _selectedStaff.isEmpty
                                        ? 'Pilih petugas'
                                        : '${_selectedStaff.length} petugas dipilih',
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: _selectedStaff.isEmpty
                                          ? AppTheme.textMuted
                                          : AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                Icon(
                                  _pickerExpanded
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  size: 22,
                                  color: _pickerExpanded
                                      ? AppTheme.brandPrimary
                                      : AppTheme.textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Panel Pilihan Petugas dengan Pencarian
                        if (_pickerExpanded) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceCard,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextField(
                                  controller: _searchCtrl,
                                  onChanged: (_) => setState(() {}),
                                  onTapOutside: (_) => FocusManager
                                      .instance.primaryFocus
                                      ?.unfocus(),
                                  decoration: InputDecoration(
                                    hintText: 'Cari nama atau unit...',
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(999),
                                      borderSide: const BorderSide(
                                        color: AppTheme.inputBorder,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(999),
                                      borderSide: const BorderSide(
                                        color: AppTheme.inputBorder,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(999),
                                      borderSide: const BorderSide(
                                        color: AppTheme.brandPrimary,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxHeight: 240,
                                  ),
                                  child: filteredStaff.isEmpty
                                      ? Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 16,
                                          ),
                                          child: Text(
                                            'Petugas tidak ditemukan.',
                                            textAlign: TextAlign.center,
                                            style: textTheme.bodySmall,
                                          ),
                                        )
                                      : ListView.builder(
                                          shrinkWrap: true,
                                          itemCount: filteredStaff.length,
                                          itemBuilder: (_, index) {
                                            final item = filteredStaff[index];
                                            final selected = _isSelected(item);
                                            return InkWell(
                                              onTap: () => _toggleStaff(item),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                  vertical: 8,
                                                ),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      width: 22,
                                                      height: 22,
                                                      decoration: BoxDecoration(
                                                        color: selected
                                                            ? AppTheme
                                                                .brandPrimary
                                                            : Colors
                                                                .transparent,
                                                        shape: BoxShape.circle,
                                                        border: Border.all(
                                                          color: selected
                                                              ? AppTheme
                                                                  .brandPrimary
                                                              : AppTheme
                                                                  .borderStrong,
                                                          width: 1.5,
                                                        ),
                                                      ),
                                                      alignment:
                                                          Alignment.center,
                                                      child: selected
                                                          ? const Icon(
                                                              Icons.check,
                                                              size: 14,
                                                              color:
                                                                  Colors.white,
                                                            )
                                                          : null,
                                                    ),
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            item.name,
                                                            style: textTheme
                                                                .bodyMedium
                                                                ?.copyWith(
                                                              fontSize: 15.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                          ),
                                                          if (item
                                                              .unit.isNotEmpty)
                                                            Text(
                                                              item.unit,
                                                              style: textTheme
                                                                  .bodySmall
                                                                  ?.copyWith(
                                                                fontSize: 13.5,
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                ),
                                const SizedBox(height: 10),
                                FilledButton(
                                  onPressed: () {
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                    setState(() => _pickerExpanded = false);
                                  },
                                  style: FilledButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  child: const Text('Selesai'),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Chips Petugas Terpilih
                        if (_selectedStaff.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _selectedStaff.map((s) {
                              return Container(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  6,
                                  8,
                                  6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.brandSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      s.name,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.brandDark,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    InkWell(
                                      onTap: () => _toggleStaff(s),
                                      borderRadius: BorderRadius.circular(999),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${_selectedStaff.length} petugas dipilih',
                            style: textTheme.bodySmall?.copyWith(
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // CTA Pratinjau Surat Undangan
                FilledButton.icon(
                  onPressed: _selectedStaff.isEmpty ? null : _openPreview,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.description_outlined, size: 20),
                  label: const Text('Pratinjau Surat Undangan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InvitationPdfPreviewScreen extends StatelessWidget {
  final BookingModel booking;
  final RoomModel? room;
  final List<StaffDirectoryItem> recipients;
  final InvitationTemplate template;
  final String signerName;
  final String signerTitle;

  const _InvitationPdfPreviewScreen({
    required this.booking,
    required this.room,
    required this.recipients,
    required this.template,
    required this.signerName,
    required this.signerTitle,
  });

  Future<Uint8List> _generatePdf(PdfPageFormat format) {
    return InvitationPdfService.buildPdfBytes(
      booking: booking,
      room: room,
      recipients: recipients,
      template: template,
      signerName: signerName,
      signerTitle: signerTitle,
    );
  }

  Future<void> _copyPlainText(BuildContext context) async {
    final text = InvitationPdfService.buildPlainText(
      booking: booking,
      room: room,
      recipients: recipients,
      template: template,
      signerName: signerName,
      signerTitle: signerTitle,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Teks undangan disalin. Siap ditempel ke WhatsApp.'),
      ),
    );
  }

  Future<void> _shareOrSavePdf(BuildContext context) async {
    try {
      final bytes = await _generatePdf(PdfPageFormat.a4);
      await Printing.sharePdf(
        bytes: bytes,
        filename: InvitationPdfService.buildFileName(booking),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengekspor PDF: $e')),
      );
    }
  }

  Future<void> _printOrSaveAsPdf(BuildContext context) async {
    try {
      await Printing.layoutPdf(
        name: InvitationPdfService.buildFileName(booking),
        onLayout: _generatePdf,
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuka pratinjau cetak: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      appBar: AppBar(
        toolbarHeight: 56,
        title: const Text('Pratinjau Surat Undangan'),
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
        actions: [
          IconButton(
            tooltip: 'Cetak / Simpan sebagai PDF',
            onPressed: () => _printOrSaveAsPdf(context),
            icon: const Icon(Icons.print_outlined, color: Colors.white),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PdfPreview(
              build: _generatePdf,
              useActions: false,
              allowPrinting: false,
              allowSharing: false,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              pdfFileName: InvitationPdfService.buildFileName(booking),
              loadingWidget: const Center(child: CircularProgressIndicator()),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: const BoxDecoration(
                color: AppTheme.surfaceCard,
                border: Border(top: BorderSide(color: AppTheme.borderColor)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _copyPlainText(context),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Salin Teks'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: () => _shareOrSavePdf(context),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                      label: const Text('Simpan / Bagikan PDF'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InvFieldLabel extends StatelessWidget {
  final String text;
  final bool required;
  final bool optional;

  const _InvFieldLabel(
    this.text, {
    this.required = false,
    this.optional = false,
  });

  @override
  Widget build(BuildContext context) {
    const baseStyle = TextStyle(
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
      height: 1.35,
      color: AppTheme.textPrimary,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          text: text,
          style: baseStyle,
          children: [
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: AppTheme.dangerPrimary),
              ),
            if (optional)
              const TextSpan(
                text: ' (opsional)',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontWeight: FontWeight.w400,
                  fontSize: 13,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
