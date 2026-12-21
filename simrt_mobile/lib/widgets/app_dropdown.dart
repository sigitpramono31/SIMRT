import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_theme.dart';

class AppDropdownItem<T> {
  final T value;
  final String label;

  const AppDropdownItem({
    required this.value,
    required this.label,
  });
}

class AppDropdown<T> extends StatefulWidget {
  final T? value;
  final List<AppDropdownItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String hintText;
  final IconData? prefixIcon;
  final TextStyle? textStyle;
  final EdgeInsetsGeometry contentPadding;
  final bool enabled;

  const AppDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hintText = 'Pilih…',
    this.prefixIcon,
    this.textStyle,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: 14,
      vertical: 13,
    ),
    this.enabled = true,
  });

  @override
  State<AppDropdown<T>> createState() => _AppDropdownState<T>();
}

class _AppDropdownState<T> extends State<AppDropdown<T>> {
  final LayerLink _layerLink = LayerLink();
  final OverlayPortalController _overlayController = OverlayPortalController();
  final GlobalKey _triggerKey = GlobalKey();

  double _triggerWidth = 0;
  double _triggerHeight = 0;
  bool _openAbove = false;
  double _maxMenuHeight = 240;

  bool get _isOpen => _overlayController.isShowing;
  bool get _canOpen =>
      widget.enabled && widget.onChanged != null && widget.items.isNotEmpty;

  String? get _selectedLabel {
    for (final item in widget.items) {
      if (item.value == widget.value) return item.label;
    }
    return null;
  }

  void _toggle() {
    if (!_canOpen) return;
    if (_isOpen) {
      _close();
      return;
    }
    final renderBox =
        _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null) {
      final size = renderBox.size;
      final offset = renderBox.localToGlobal(Offset.zero);
      final media = MediaQuery.of(context);
      final screenHeight = media.size.height;
      final spaceBelow =
          screenHeight - (offset.dy + size.height) - media.padding.bottom - 16;
      final spaceAbove = offset.dy - media.padding.top - 16;

      _triggerWidth = size.width;
      _triggerHeight = size.height;
      _openAbove = spaceBelow < 160 && spaceAbove > spaceBelow;
      final available = _openAbove ? spaceAbove : spaceBelow;
      _maxMenuHeight = math.max(120, math.min(250, available));
    }
    setState(() => _overlayController.show());
  }

  void _close() {
    if (_isOpen) {
      setState(() => _overlayController.hide());
    }
  }

  void _select(T value) {
    _close();
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final selectedLabel = _selectedLabel;
    final isOpen = _isOpen;
    final enabled = _canOpen;

    return OverlayPortal(
      controller: _overlayController,
      overlayChildBuilder: (overlayContext) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _close,
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor:
                  _openAbove ? Alignment.topLeft : Alignment.bottomLeft,
              followerAnchor:
                  _openAbove ? Alignment.bottomLeft : Alignment.topLeft,
              offset: Offset(0, _openAbove ? -6 : 6),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: _triggerWidth > 0 ? _triggerWidth : null,
                  constraints: BoxConstraints(maxHeight: _maxMenuHeight),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceCard,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.borderColor),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x140F172A),
                        blurRadius: 14,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      shrinkWrap: true,
                      itemCount: widget.items.length,
                      itemBuilder: (ctx, index) {
                        final item = widget.items[index];
                        final isSelected = item.value == widget.value;
                        return InkWell(
                          onTap: () => _select(item.value),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            color: isSelected
                                ? AppTheme.neutralSoft
                                : Colors.transparent,
                            child: Text(
                              item.label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: (widget.textStyle ?? textTheme.bodyMedium)
                                  ?.copyWith(
                                color: isSelected
                                    ? AppTheme.textPrimary
                                    : AppTheme.textSecondary,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
      child: CompositedTransformTarget(
        link: _layerLink,
        child: Material(
          key: _triggerKey,
          color: enabled ? AppTheme.surfaceCard : AppTheme.neutralSoft,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: enabled ? _toggle : null,
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              constraints: BoxConstraints(
                minHeight: _triggerHeight > 0 ? _triggerHeight : 50,
              ),
              padding: widget.contentPadding,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isOpen
                      ? AppTheme.brandPrimary
                      : AppTheme.borderStrong.withValues(alpha: 0.75),
                  width: isOpen ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  if (widget.prefixIcon != null) ...[
                    Icon(
                      widget.prefixIcon,
                      size: 20,
                      color: enabled ? AppTheme.textSecondary : AppTheme.textMuted,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      selectedLabel ?? widget.hintText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (widget.textStyle ?? textTheme.bodyMedium)
                          ?.copyWith(
                        color: selectedLabel != null && enabled
                            ? AppTheme.textPrimary
                            : AppTheme.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 150),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 22,
                      color: isOpen
                          ? AppTheme.brandPrimary
                          : AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
