import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/edge_fade_mask.dart';
import '../../../../core/ui/expressive_floating_toolbar.dart';

class NoteEditorBottomBar extends StatelessWidget {
  final QuillController quillController;
  final bool showFormattingBar;
  final bool isImageSelected;
  final bool isSystemDefault;
  final int color;
  final Color textColor;
  final ColorScheme noteScheme;
  final bool isKeyboardOpen;
  final bool isAiActive;
  final bool minimalEditorMode;
  final VoidCallback onToggleFormattingBar;
  final void Function({required bool byWord}) onNudgeLeft;
  final void Function({required bool byWord}) onNudgeRight;
  final VoidCallback onNudgeUp;
  final VoidCallback onNudgeDown;
  final VoidCallback onShowAiOptions;
  final VoidCallback onInsertTable;
  final VoidCallback onShowImageOptions;
  final VoidCallback onHideKeyboard;
  final VoidCallback? onClearEmbedSelection;

  const NoteEditorBottomBar({
    super.key,
    required this.quillController,
    required this.showFormattingBar,
    required this.isImageSelected,
    required this.isSystemDefault,
    required this.color,
    required this.textColor,
    required this.noteScheme,
    required this.isKeyboardOpen,
    required this.isAiActive,
    required this.minimalEditorMode,
    required this.onToggleFormattingBar,
    required this.onNudgeLeft,
    required this.onNudgeRight,
    required this.onNudgeUp,
    required this.onNudgeDown,
    required this.onShowAiOptions,
    required this.onInsertTable,
    required this.onShowImageOptions,
    required this.onHideKeyboard,
    this.onClearEmbedSelection,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formattingBarBg = isSystemDefault
        ? theme.colorScheme.surfaceContainerHigh
        : AppTheme.cachedSeedScheme(color, theme.brightness).surfaceContainerHigh;

    if (isImageSelected) {
      return SafeArea(
        top: false,
        child: ExpressiveFloatingToolbar(
          backgroundColor: formattingBarBg,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          children: [
            Icon(Icons.image_outlined, size: 18, color: noteScheme.primary),
            const SizedBox(width: AppLayout.spaceS),
            Text(
              'Image selected',
              style: theme.textTheme.labelLarge?.copyWith(color: textColor),
            ),
            if (onClearEmbedSelection != null) ...[
              const SizedBox(width: AppLayout.spaceM),
              TextButton.icon(
                onPressed: onClearEmbedSelection,
                icon: const Icon(Icons.edit_note_rounded, size: 18),
                label: const Text('Continue Typing'),
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Floating Formatting Bar Sub-tier ──
        AnimatedSwitcher(
          duration: AppLayout.shouldReduceMotion(context) ? Duration.zero : AppLayout.animModal,
          switchInCurve: AppLayout.curveStrongEaseOut,
          switchOutCurve: AppLayout.curveEmphasizedAccelerate,
          transitionBuilder: (child, animation) {
            return SlideTransition(
              position: Tween<Offset>(
                begin: AppLayout.shouldReduceMotion(context) ? Offset.zero : const Offset(0.0, 0.25),
                end: Offset.zero,
              ).animate(animation),
              child: FadeTransition(
                opacity: animation,
                child: child,
              ),
            );
          },
          child: showFormattingBar
              ? SafeArea(
                  key: const ValueKey('floating_formatting_bar'),
                  top: false,
                  bottom: false,
                  child: ExpressiveFloatingToolbar(
                    margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    backgroundColor: formattingBarBg,
                    children: [
                      // ── FIXED LEFT: Horizontal Stepper [ ‹ ] [ › ] ──
                      Semantics(
                        button: true,
                        label: 'Nudge cursor left',
                        child: Tooltip(
                          message: 'Nudge left (Double-tap / long-press for word)',
                          child: InkResponse(
                            radius: 24,
                            onTap: () => onNudgeLeft(byWord: false),
                            onDoubleTap: () => onNudgeLeft(byWord: true),
                            onLongPress: () => onNudgeLeft(byWord: true),
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                Icons.chevron_left_rounded,
                                color: textColor,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: 'Nudge cursor right',
                        child: Tooltip(
                          message: 'Nudge right (Double-tap / long-press for word)',
                          child: InkResponse(
                            radius: 24,
                            onTap: () => onNudgeRight(byWord: false),
                            onDoubleTap: () => onNudgeRight(byWord: true),
                            onLongPress: () => onNudgeRight(byWord: true),
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                Icons.chevron_right_rounded,
                                color: textColor,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4.0),

                      // ── SCROLLABLE CENTER: Formatting Tools ──
                      Expanded(
                        child: EdgeFadeMask(
                          axis: EdgeFadeAxis.horizontalRight,
                          fadeColor: formattingBarBg,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            child: Row(
                              children: [
                              // Cluster 1: Header Hierarchy Switcher
                              ListenableBuilder(
                                listenable: quillController,
                                builder: (context, _) {
                                  final style = quillController.getSelectionStyle();
                                  final headerAttr = style.attributes[Attribute.header.key];
                                  final int currentLevel;
                                  final String currentLabel;
                                  final IconData currentIcon;
                                  if (headerAttr == Attribute.h1) {
                                    currentLevel = 1;
                                    currentLabel = 'H1';
                                    currentIcon = Icons.title;
                                  } else if (headerAttr == Attribute.h2) {
                                    currentLevel = 2;
                                    currentLabel = 'H2';
                                    currentIcon = Icons.title;
                                  } else if (headerAttr == Attribute.h3) {
                                    currentLevel = 3;
                                    currentLabel = 'H3';
                                    currentIcon = Icons.title;
                                  } else {
                                    currentLevel = 0;
                                    currentLabel = 'Body';
                                    currentIcon = Icons.short_text;
                                  }

                                  return _HeadingStyleMenuButton(
                                    currentLevel: currentLevel,
                                    currentLabel: currentLabel,
                                    currentIcon: currentIcon,
                                    textColor: textColor,
                                    quillController: quillController,
                                  );
                                },
                              ),
                              const SizedBox(width: AppLayout.spaceS),
                              // Cluster 2: Inline Styles
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.bold,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.format_bold,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.italic,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.format_italic,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.underline,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.format_underlined,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.strikeThrough,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.format_strikethrough,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),

                              const SizedBox(width: AppLayout.spaceS),
                              // Cluster 3: Paragraph & Alignment
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.ol,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.format_list_numbered,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.ul,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.format_list_bulleted,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),
                              QuillToolbarIndentButton(
                                controller: quillController,
                                isIncrease: false,
                                options: QuillToolbarIndentButtonOptions(
                                    iconData: Icons.format_indent_decrease,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)))),
                              ),
                              QuillToolbarIndentButton(
                                controller: quillController,
                                isIncrease: true,
                                options: QuillToolbarIndentButtonOptions(
                                    iconData: Icons.format_indent_increase,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)))),
                              ),
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.leftAlignment,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.format_align_left,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.centerAlignment,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.format_align_center,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.rightAlignment,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.format_align_right,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.justifyAlignment,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.format_align_justify,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.blockQuote,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.format_quote,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),
                              QuillToolbarToggleStyleButton(
                                attribute: Attribute.codeBlock,
                                controller: quillController,
                                options: QuillToolbarToggleStyleButtonOptions(
                                    iconData: Icons.code,
                                    iconTheme: QuillIconTheme(
                                        iconButtonUnselectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: textColor)),
                                        iconButtonSelectedData:
                                            IconButtonData(
                                                style: IconButton.styleFrom(
                                                    foregroundColor: theme
                                                        .colorScheme
                                                        .onPrimary)))),
                              ),
                            ],
                          ),
                          ),
                        ),
                      ),

                      // ── FIXED RIGHT: Vertical Stepper [ ▲ ] [ ▼ ] ──
                      const SizedBox(width: 4.0),
                      Semantics(
                        button: true,
                        label: 'Expand selection line up',
                        child: Tooltip(
                          message: 'Expand selection line up',
                          child: InkResponse(
                            radius: 24,
                            onTap: onNudgeUp,
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                Icons.keyboard_arrow_up_rounded,
                                color: textColor,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: 'Expand selection line down',
                        child: Tooltip(
                          message: 'Expand selection line down',
                          child: InkResponse(
                            radius: 24,
                            onTap: onNudgeDown,
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: textColor,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(key: ValueKey('empty_formatting_bar')),
        ),

        // ── Main Bottom Toolbar (Pill) ──
        SafeArea(
          top: false,
          child: ExpressiveFloatingToolbar(
              backgroundColor: isSystemDefault
                  ? theme.colorScheme.surfaceContainerHighest
                  : AppTheme.cachedSeedScheme(color, theme.brightness)
                      .surfaceContainerHighest,
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              isScrollable: true,
              children: [
                IconButton(
                  icon: Icon(showFormattingBar
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.text_format_rounded),
                  tooltip: showFormattingBar ? 'Hide formatting' : 'Formatting',
                  onPressed: onToggleFormattingBar,
                  style: IconButton.styleFrom(
                    foregroundColor: showFormattingBar
                        ? theme.colorScheme.primary
                        : textColor,
                  ),
                ),
                if (isAiActive && !minimalEditorMode) ...[
                  IconButton.filledTonal(
                    icon: const Icon(Icons.auto_awesome_rounded, size: 20),
                    tooltip: 'Gemini AI Assist',
                    onPressed: onShowAiOptions,
                    style: IconButton.styleFrom(
                      backgroundColor: noteScheme.primaryContainer,
                      foregroundColor: noteScheme.onPrimaryContainer,
                    ),
                  ),
                  ExpressiveFloatingToolbar.spacer(),
                ],
                if (!minimalEditorMode)
                  IconButton(
                    icon: const Icon(Icons.table_chart_outlined),
                    tooltip: 'Insert Table',
                    onPressed: onInsertTable,
                    style: IconButton.styleFrom(
                      foregroundColor: textColor,
                    ),
                  ),
                QuillToolbarToggleCheckListButton(
                  controller: quillController,
                  options: QuillToolbarToggleCheckListButtonOptions(
                      iconData: Icons.check_box_outlined,
                      iconTheme: QuillIconTheme(
                          iconButtonUnselectedData:
                              IconButtonData(
                                  style: IconButton.styleFrom(
                                      foregroundColor: textColor)),
                          iconButtonSelectedData:
                              IconButtonData(
                                  style: IconButton.styleFrom(
                                      foregroundColor:
                                          theme.colorScheme.onPrimary)))),
                ),
                IconButton(
                  icon: const Icon(Icons.image_outlined),
                  tooltip: 'Attach Image',
                  onPressed: onShowImageOptions,
                  style: IconButton.styleFrom(
                    foregroundColor: textColor,
                  ),
                ),
                if (isKeyboardOpen)
                  IconButton(
                    icon: const Icon(Icons.keyboard_hide_rounded),
                    tooltip: 'Hide Keyboard',
                    onPressed: onHideKeyboard,
                    style: IconButton.styleFrom(
                      foregroundColor: textColor,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _HeadingStyleMenuButton extends StatefulWidget {
  final int currentLevel;
  final String currentLabel;
  final IconData currentIcon;
  final Color textColor;
  final QuillController quillController;

  const _HeadingStyleMenuButton({
    required this.currentLevel,
    required this.currentLabel,
    required this.currentIcon,
    required this.textColor,
    required this.quillController,
  });

  @override
  State<_HeadingStyleMenuButton> createState() =>
      _HeadingStyleMenuButtonState();
}

class _HeadingStyleMenuButtonState extends State<_HeadingStyleMenuButton> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final reduceMotion = AppLayout.shouldReduceMotion(context);

    Widget buildItem({
      required int level,
      required IconData icon,
      required double iconSize,
      required String label,
      required Attribute attribute,
    }) {
      final isSelected = widget.currentLevel == level;
      return MenuItemButton(
        leadingIcon: Icon(
          icon,
          size: iconSize,
          color: isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant,
        ),
        trailingIcon: isSelected
            ? Icon(Icons.check_rounded, size: 18, color: colorScheme.primary)
            : null,
        onPressed: () {
          AppHaptics.selectionClick();
          widget.quillController.formatSelection(attribute);
        },
        child: Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? colorScheme.primary : colorScheme.onSurface,
          ),
        ),
      );
    }

    return MenuAnchor(
      onOpen: () {
        if (mounted) setState(() => _isOpen = true);
      },
      onClose: () {
        if (mounted) setState(() => _isOpen = false);
      },
      style: MenuStyle(
        backgroundColor: WidgetStateProperty.all(colorScheme.surfaceContainerHigh),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppLayout.radiusXL),
            side: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
        ),
      ),
      builder: (context, menu, child) {
        return TextButton.icon(
          onPressed: () {
            AppHaptics.selectionClick();
            if (menu.isOpen) {
              menu.close();
            } else {
              menu.open();
            }
          },
          icon: Icon(
            widget.currentIcon,
            size: 18,
            color: widget.currentLevel > 0 ? colorScheme.primary : widget.textColor,
          ),
          label: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.currentLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      widget.currentLevel > 0 ? FontWeight.bold : FontWeight.normal,
                  color: widget.currentLevel > 0
                      ? colorScheme.primary
                      : widget.textColor,
                ),
              ),
              AnimatedRotation(
                turns: _isOpen ? 0.5 : 0.0,
                duration: reduceMotion ? Duration.zero : AppLayout.animFast,
                curve: AppLayout.curveStrongEaseOut,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: widget.textColor,
                ),
              ),
            ],
          ),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        );
      },
      menuChildren: [
        buildItem(
          level: 0,
          icon: Icons.short_text,
          iconSize: 18,
          label: 'Body Text',
          attribute: Attribute.header,
        ),
        buildItem(
          level: 1,
          icon: Icons.title,
          iconSize: 18,
          label: 'Heading 1',
          attribute: Attribute.h1,
        ),
        buildItem(
          level: 2,
          icon: Icons.title,
          iconSize: 16,
          label: 'Heading 2',
          attribute: Attribute.h2,
        ),
        buildItem(
          level: 3,
          icon: Icons.title,
          iconSize: 14,
          label: 'Heading 3',
          attribute: Attribute.h3,
        ),
      ],
    );
  }
}
