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
  late final TextEditingController _signerTitleCtrl;
  late final TextEditingController _signerNameCtrl;

  final List<StaffDirectoryItem> _selectedStaff = [];
  String? _selectedSignerPin;
  String? _selectedSignerDisplayName;
  String _signerParafBase64 = '';
  bool _loadingParaf = false;

  static bool _isSystemPlaceholderName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return true;
    if (RegExp(r'^[-.:*/#_]+').hasMatch(trimmed)) return true;
    final clean =
        trimmed.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
    if (clean.length < 2) return true;
    if (clean == 'KOSONG' || clean == 'ADMIN' || clean == 'ADMINISTRATOR') {
      return true;
    }
    return false;
  }

  static String _normalizePersonKey(String raw) {
    final tokens = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty && t != 'dr' && t != 'drg')
        .toList();
    return tokens.join(' ');
  }

  static int _staffQualityScore(StaffDirectoryItem item) {
    var score = 0;
    if (item.hasParaf) score += 10;
    if (item.unit.trim().isNotEmpty) score += 4;
    if (item.name != item.name.toUpperCase()) score += 2;
    return score;
  }

  List<StaffDirectoryItem> get _allStaff {
    final raw = widget.appState.staffDirectory.isNotEmpty
        ? widget.appState.staffDirectory
        : StaffDirectoryItem.placeholderList;

    final byKey = <String, StaffDirectoryItem>{};
    for (final item in raw) {
      if (_isSystemPlaceholderName(item.name)) continue;
      final key = _normalizePersonKey(item.name);
      if (key.isEmpty) continue;
      final existing = byKey[key];
      if (existing == null ||
          _staffQualityScore(item) > _staffQualityScore(existing)) {
        byKey[key] = item;
      }
    }

    final result = byKey.values.toList()
      ..sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    return result;
  }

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
    _signerTitleCtrl.dispose();
    _signerNameCtrl.dispose();
    super.dispose();
  }

  void _removeStaff(StaffDirectoryItem item) {
    setState(() {
      _selectedStaff.removeWhere((s) => s.id == item.id);
    });
  }

  void _clearSigner() {
    setState(() {
      _selectedSignerPin = null;
      _selectedSignerDisplayName = null;
      _signerParafBase64 = '';
      _loadingParaf = false;
    });
  }

  Future<void> _openSignerPicker() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final initialSelected = <StaffDirectoryItem>[];
    if (_selectedSignerPin != null) {
      for (final s in _allStaff) {
        if (s.effectivePin == _selectedSignerPin) {
          initialSelected.add(s);
          break;
        }
      }
    }
    final result = await showModalBottomSheet<List<StaffDirectoryItem>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _StaffPickerSheet(
        title: 'Pilih Penandatangan',
        items: _allStaff,
        initialSelected: initialSelected,
        multiSelect: false,
        showParafIndicator: true,
      ),
    );
    if (!mounted || result == null || result.isEmpty) return;
    await _onSelectSigner(result.first);
  }

  Future<void> _openRecipientsPicker() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await showModalBottomSheet<List<StaffDirectoryItem>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _StaffPickerSheet(
        title: 'Pilih Petugas',
        items: _allStaff,
        initialSelected: _selectedStaff,
        multiSelect: true,
        showParafIndicator: false,
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _selectedStaff
        ..clear()
        ..addAll(result);
    });
  }

  Future<void> _onSelectSigner(StaffDirectoryItem matched) async {
    final pin = matched.effectivePin;
    setState(() {
      _selectedSignerPin = pin;
      _selectedSignerDisplayName = matched.name;
      _signerParafBase64 = '';
      _signerNameCtrl.text = matched.name;
      if (matched.displayUnit.isNotEmpty) {
        _signerTitleCtrl.text = matched.displayUnit;
      }
    });
    if (pin.isEmpty) return;

    setState(() => _loadingParaf = true);
    try {
      final base64Str = await widget.appState.api.fetchStaffParafBase64(pin);
      if (!mounted) return;
      if (_selectedSignerPin == pin) {
        setState(() {
          _signerParafBase64 = base64Str;
          _loadingParaf = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      if (_selectedSignerPin == pin) {
        setState(() => _loadingParaf = false);
      }
    }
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
          template: InvitationTemplate.resmi,
          signerName: _signerNameCtrl.text.trim(),
          signerTitle: _signerTitleCtrl.text.trim(),
          signerParafBase64: _signerParafBase64,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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

                // 2. PENANDATANGAN & PENERIMA
                const Text(
                  'PENANDATANGAN & PENERIMA',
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
                        const _InvFieldLabel(
                          'Penandatangan',
                          optional: true,
                        ),
                        _PickerField(
                          label: _selectedSignerDisplayName,
                          placeholder: 'Pilih penandatangan',
                          onTap: _openSignerPicker,
                          onClear: _selectedSignerPin != null
                              ? _clearSigner
                              : null,
                        ),
                        if (_loadingParaf) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Mengambil paraf penandatangan…',
                                style: textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ] else if (_signerParafBase64.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.verified_outlined,
                                size: 16,
                                color: AppTheme.successPrimary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Paraf penandatangan siap ditampilkan di PDF',
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppTheme.successPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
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

                        // Nama Petugas * (Bottom Sheet Multi-Pilih + Chips)
                        const _InvFieldLabel('Nama Petugas', required: true),
                        _PickerField(
                          label: _selectedStaff.isEmpty
                              ? null
                              : '${_selectedStaff.length} petugas dipilih',
                          placeholder: 'Pilih petugas',
                          onTap: _openRecipientsPicker,
                        ),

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
                                      onTap: () => _removeStaff(s),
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
  final String signerParafBase64;

  const _InvitationPdfPreviewScreen({
    required this.booking,
    required this.room,
    required this.recipients,
    required this.template,
    required this.signerName,
    required this.signerTitle,
    this.signerParafBase64 = '',
  });

  Future<Uint8List> _generatePdf(PdfPageFormat format) {
    return InvitationPdfService.buildPdfBytes(
      booking: booking,
      room: room,
      recipients: recipients,
      template: template,
      signerName: signerName,
      signerTitle: signerTitle,
      signerParafBase64: signerParafBase64,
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

class _PickerField extends StatelessWidget {
  final String? label;
  final String placeholder;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _PickerField({
    required this.label,
    required this.placeholder,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasValue = label != null && label!.trim().isNotEmpty;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.inputBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                hasValue ? label! : placeholder,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  color: hasValue ? AppTheme.textPrimary : AppTheme.textMuted,
                ),
              ),
            ),
            if (onClear != null) ...[
              const SizedBox(width: 4),
              InkWell(
                onTap: onClear,
                borderRadius: BorderRadius.circular(999),
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppTheme.textMuted,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 22,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _StaffPickerSheet extends StatefulWidget {
  final String title;
  final List<StaffDirectoryItem> items;
  final List<StaffDirectoryItem> initialSelected;
  final bool multiSelect;
  final bool showParafIndicator;

  const _StaffPickerSheet({
    required this.title,
    required this.items,
    required this.initialSelected,
    required this.multiSelect,
    required this.showParafIndicator,
  });

  @override
  State<_StaffPickerSheet> createState() => _StaffPickerSheetState();
}

class _StaffPickerSheetState extends State<_StaffPickerSheet> {
  final _searchCtrl = TextEditingController();
  late final List<StaffDirectoryItem> _selected;

  @override
  void initState() {
    super.initState();
    _selected = List<StaffDirectoryItem>.from(widget.initialSelected);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _isItemSelected(StaffDirectoryItem item) =>
      _selected.any((s) => s.id == item.id);

  void _onTapItem(StaffDirectoryItem item) {
    if (!widget.multiSelect) {
      FocusManager.instance.primaryFocus?.unfocus();
      Navigator.of(context).pop(<StaffDirectoryItem>[item]);
      return;
    }
    setState(() {
      if (_isItemSelected(item)) {
        _selected.removeWhere((s) => s.id == item.id);
      } else {
        _selected.add(item);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom;
    final maxHeight = (media.size.height - bottomInset) * 0.76;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: maxHeight.clamp(280.0, 620.0),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchCtrl,
                  builder: (_, value, _) => TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Cari nama atau unit…',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppTheme.textSecondary,
                      ),
                      suffixIcon: value.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Hapus pencarian',
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: AppTheme.textMuted,
                              ),
                              onPressed: () => _searchCtrl.clear(),
                            ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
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
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchCtrl,
                  builder: (_, value, _) {
                    final q = value.text.trim().toLowerCase();
                    final list = q.isEmpty
                        ? widget.items
                        : widget.items
                            .where(
                              (s) =>
                                  s.name.toLowerCase().contains(q) ||
                                  s.displayUnit.toLowerCase().contains(q),
                            )
                            .toList();
                    if (list.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 32,
                          horizontal: 16,
                        ),
                        child: Text(
                          'Data tidak ditemukan.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall,
                        ),
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                      ),
                      itemBuilder: (_, index) {
                        final item = list[index];
                        final selected = _isItemSelected(item);
                        final showParaf =
                            widget.showParafIndicator && item.hasParaf;
                        final subtitleText = showParaf
                            ? (item.displayUnit.isEmpty
                                ? 'Ada Paraf'
                                : '${item.displayUnit} · Ada Paraf')
                            : item.displayUnit;

                        return InkWell(
                          onTap: () => _onTapItem(item),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                if (widget.multiSelect)
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? AppTheme.brandPrimary
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: selected
                                            ? AppTheme.brandPrimary
                                            : AppTheme.borderStrong,
                                        width: 1.5,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: selected
                                        ? const Icon(
                                            Icons.check_rounded,
                                            size: 15,
                                            color: Colors.white,
                                          )
                                        : null,
                                  )
                                else
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: selected
                                            ? AppTheme.brandPrimary
                                            : AppTheme.borderStrong,
                                        width: 1.8,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: selected
                                        ? Container(
                                            width: 11,
                                            height: 11,
                                            decoration: const BoxDecoration(
                                              color: AppTheme.brandPrimary,
                                              shape: BoxShape.circle,
                                            ),
                                          )
                                        : null,
                                  ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodyMedium?.copyWith(
                                          fontSize: 15.5,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: selected
                                              ? AppTheme.brandPrimary
                                              : AppTheme.textPrimary,
                                        ),
                                      ),
                                      if (subtitleText.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          subtitleText,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodySmall?.copyWith(
                                            fontSize: 13.5,
                                            color: showParaf
                                                ? AppTheme.successPrimary
                                                : AppTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              if (widget.multiSelect) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: FilledButton(
                    onPressed: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      Navigator.of(context).pop(_selected);
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Text(
                      _selected.isEmpty
                          ? 'Selesai'
                          : 'Selesai (${_selected.length})',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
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
