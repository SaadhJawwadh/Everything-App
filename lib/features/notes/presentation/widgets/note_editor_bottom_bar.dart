import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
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
  final bool isVoiceInputActive;
  final bool isDictating;
  final bool minimalEditorMode;
  final VoidCallback onToggleFormattingBar;
  final void Function({required bool byWord}) onNudgeLeft;
  final void Function({required bool byWord}) onNudgeRight;
  final VoidCallback onNudgeUp;
  final VoidCallback onNudgeDown;
  final VoidCallback onShowAiOptions;
  final VoidCallback? onToggleVoiceDictation;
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
    this.isVoiceInputActive = false,
    this.isDictating = false,
    required this.minimalEditorMode,
    required this.onToggleFormattingBar,
    required this.onNudgeLeft,
    required this.onNudgeRight,
    required this.onNudgeUp,
    required this.onNudgeDown,
    required this.onShowAiOptions,
    this.onToggleVoiceDictation,
    required this.onInsertTable,
    required this.onShowImageOptions,
    required this.onHideKeyboard,
    this.onClearEmbedSelection,
  });

  bool _hasActiveFormatting(Style style) {
    final attrs = style.attributes;
    if (attrs[Attribute.bold.key]?.value != null ||
        attrs[Attribute.italic.key]?.value != null ||
        attrs[Attribute.underline.key]?.value != null ||
        attrs[Attribute.strikeThrough.key]?.value != null ||
        attrs[Attribute.header.key]?.value != null ||
        attrs[Attribute.align.key]?.value != null ||
        attrs[Attribute.blockQuote.key]?.value != null ||
        attrs[Attribute.codeBlock.key]?.value != null) {
      return true;
    }
    final listValue = attrs[Attribute.list.key]?.value;
    return listValue == Attribute.ol.value || listValue == Attribute.ul.value;
  }

  Widget _buildHairlineDivider(Color color, {double height = 20.0}) {
    return SizedBox(
      height: height,
      child: VerticalDivider(
        width: 1.0,
        thickness: 1.0,
        color: color,
      ),
    );
  }

  List<Widget> _buildClusterDivider(Color color, {double height = 18.0}) {
    return [
      ExpressiveFloatingToolbar.spacer(width: AppLayout.spaceXS),
      _buildHairlineDivider(color, height: height),
      ExpressiveFloatingToolbar.spacer(width: AppLayout.spaceXS),
    ];
  }

  Widget _buildStepperButton({
    required String semanticLabel,
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
    VoidCallback? onWordJump,
  }) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          radius: 24,
          onTap: onTap,
          onDoubleTap: onWordJump,
          onLongPress: onWordJump,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              icon,
              color: textColor,
              size: 22,
            ),
          ),
        ),
      ),
    );
  }

  QuillIconTheme _buildToggleIconTheme(
    ColorScheme scheme,
    Color unselectedColor,
  ) {
    return QuillIconTheme(
      iconButtonUnselectedData: IconButtonData(
        style: IconButton.styleFrom(
          foregroundColor: unselectedColor,
          minimumSize: const Size(42, 42),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      iconButtonSelectedData: IconButtonData(
        style: IconButton.styleFrom(
          backgroundColor: scheme.secondaryContainer,
          foregroundColor: scheme.onSecondaryContainer,
          minimumSize: const Size(42, 42),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
    );
  }

  QuillIconTheme _buildIndentIconTheme(Color unselectedColor) {
    return QuillIconTheme(
      iconButtonUnselectedData: IconButtonData(
        style: IconButton.styleFrom(
          foregroundColor: unselectedColor,
          minimumSize: const Size(42, 42),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
    );
  }

  Widget _buildQuillToggleButton({
    required Attribute attribute,
    required IconData iconData,
    required QuillIconTheme iconTheme,
  }) {
    return QuillToolbarToggleStyleButton(
      attribute: attribute,
      controller: quillController,
      options: QuillToolbarToggleStyleButtonOptions(
        iconData: iconData,
        iconTheme: iconTheme,
        afterButtonPressed: AppHaptics.selectionClick,
      ),
    );
  }

  Widget _buildFormattingToggleTrigger({
    required ColorScheme scheme,
    required Color mainBarBg,
    required bool reduceMotion,
  }) {
    return ListenableBuilder(
      listenable: quillController,
      builder: (context, _) {
        final hasActiveStyle = !showFormattingBar &&
            _hasActiveFormatting(quillController.getSelectionStyle());

        final iconWidget = AnimatedSwitcher(
          duration: reduceMotion
              ? const Duration(milliseconds: 120)
              : AppLayout.animFast,
          transitionBuilder: (child, animation) =>
              AppLayout.scaleFadeTransitionBuilder(
            child,
            animation,
            reduceMotion: reduceMotion,
          ),
          child: showFormattingBar
              ? const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  key: ValueKey('formatting_collapse_icon'),
                )
              : Stack(
                  key: const ValueKey('formatting_expand_icon'),
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.text_format_rounded),
                    if (hasActiveStyle)
                      PositionedDirectional(
                        top: -2,
                        end: -3,
                        child: Container(
                          key: const ValueKey('active_formatting_indicator'),
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: mainBarBg,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        );

        return Semantics(
          button: true,
          toggled: showFormattingBar,
          hint: hasActiveStyle ? 'Active text formatting applied' : null,
          child: IconButton(
            key: const ValueKey('note_editor_formatting_toggle_button'),
            icon: iconWidget,
            tooltip: showFormattingBar ? 'Hide formatting' : 'Formatting',
            onPressed: () {
              AppHaptics.selectionClick();
              onToggleFormattingBar();
            },
            style: IconButton.styleFrom(
              backgroundColor:
                  showFormattingBar ? scheme.secondaryContainer : null,
              foregroundColor: showFormattingBar
                  ? scheme.onSecondaryContainer
                  : textColor,
              minimumSize: const Size(42, 42),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isOled = theme.colorScheme.surface == Colors.black;
    final reduceMotion = AppLayout.shouldReduceMotion(context);

    final effectiveScheme = isSystemDefault || color == 0
        ? noteScheme
        : (noteScheme == theme.colorScheme
            ? AppTheme.cachedSeedScheme(color, theme.brightness)
            : noteScheme);

    // Keep OLED pitch-black detection intact while harmonizing toolbar borders
    // and ink ripples with colored note palettes.
    final toolbarTheme = isSystemDefault
        ? theme
        : theme.copyWith(
            colorScheme: isOled
                ? effectiveScheme.copyWith(surface: Colors.black)
                : effectiveScheme,
          );

    // On colored light notes the canvas is `surfaceContainerHigh`, so lift the
    // floating toolbars onto brighter tiers (`Low` / `Lowest`) for clear contrast.
    final formattingBarBg = isSystemDefault
        ? theme.colorScheme.surfaceContainerHigh
        : (isDark
            ? effectiveScheme.surfaceContainerHighest
            : effectiveScheme.surfaceContainerLow);

    final mainBarBg = isSystemDefault
        ? theme.colorScheme.surfaceContainerHighest
        : (isDark
            ? effectiveScheme.surfaceContainerHighest
            : effectiveScheme.surfaceContainerLowest);

    final dividerColor = effectiveScheme.outlineVariant.withValues(
      alpha: isOled ? 0.55 : 0.40,
    );

    final toggleIconTheme = _buildToggleIconTheme(effectiveScheme, textColor);
    final indentIconTheme = _buildIndentIconTheme(textColor);

    if (isImageSelected) {
      return SafeArea(
        top: false,
        child: Theme(
          data: toolbarTheme,
          child: ExpressiveFloatingToolbar(
            backgroundColor: mainBarBg,
            margin: const EdgeInsets.symmetric(
              horizontal: AppLayout.spaceL,
              vertical: AppLayout.spaceS,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppLayout.spaceM,
              vertical: AppLayout.spaceXS,
            ),
            children: [
              Flexible(
                fit: FlexFit.loose,
                child: _ScrollAwareEdgeFade(
                  fadeColor: mainBarBg,
                  fadeExtent: 18.0,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.image_outlined,
                        size: 18,
                        color: effectiveScheme.primary,
                      ),
                      const SizedBox(width: AppLayout.spaceS),
                      Text(
                        'Image selected',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            theme.textTheme.labelLarge?.copyWith(color: textColor),
                      ),
                      if (onClearEmbedSelection != null) ...[
                        const SizedBox(width: AppLayout.spaceS),
                        TextButton.icon(
                          onPressed: () {
                            AppHaptics.selectionClick();
                            onClearEmbedSelection!();
                          },
                          icon: const Icon(Icons.edit_note_rounded, size: 18),
                          label: const Text('Continue Typing'),
                          style: TextButton.styleFrom(
                            foregroundColor: effectiveScheme.primary,
                            minimumSize: const Size(48, 48),
                            tapTargetSize: MaterialTapTargetSize.padded,
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Theme(
      data: toolbarTheme,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Floating Formatting Bar Sub-tier ──
          AnimatedSwitcher(
            duration: reduceMotion
                ? const Duration(milliseconds: 120)
                : AppLayout.animShort,
            switchInCurve: AppLayout.curveStrongEaseOut,
            switchOutCurve: AppLayout.curveEmphasizedAccelerate,
            transitionBuilder: (child, animation) {
              if (reduceMotion) {
                return AppLayout.reducedFadeTransitionBuilder(
                  child,
                  animation,
                );
              }
              return SizeTransition(
                sizeFactor: animation,
                alignment: Alignment.topCenter,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.0, 0.20),
                    end: Offset.zero,
                  ).animate(animation),
                  child: FadeTransition(
                    opacity: animation,
                    child: child,
                  ),
                ),
              );
            },
            child: showFormattingBar
                ? SafeArea(
                    key: const ValueKey('floating_formatting_bar'),
                    top: false,
                    bottom: false,
                    child: ExpressiveFloatingToolbar(
                      margin: const EdgeInsets.fromLTRB(
                        AppLayout.spaceL,
                        AppLayout.spaceXS,
                        AppLayout.spaceL,
                        AppLayout.spaceS,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppLayout.spaceXS,
                        vertical: 2,
                      ),
                      backgroundColor: formattingBarBg,
                      children: [
                        // ── FIXED LEFT: Horizontal Stepper [ ‹ ] [ › ] ──
                        _buildStepperButton(
                          semanticLabel: 'Nudge cursor left',
                          tooltip:
                              'Nudge left (Double-tap / long-press for word)',
                          icon: Icons.chevron_left_rounded,
                          onTap: () => onNudgeLeft(byWord: false),
                          onWordJump: () => onNudgeLeft(byWord: true),
                        ),
                        _buildStepperButton(
                          semanticLabel: 'Nudge cursor right',
                          tooltip:
                              'Nudge right (Double-tap / long-press for word)',
                          icon: Icons.chevron_right_rounded,
                          onTap: () => onNudgeRight(byWord: false),
                          onWordJump: () => onNudgeRight(byWord: true),
                        ),
                        ExpressiveFloatingToolbar.spacer(
                          width: AppLayout.spaceXS,
                        ),
                        _buildHairlineDivider(dividerColor),

                        // ── SCROLLABLE CENTER: Formatting Tools ──
                        Expanded(
                          child: _ScrollAwareEdgeFade(
                            fadeColor: formattingBarBg,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppLayout.spaceXS,
                              vertical: 2,
                            ),
                            child: Row(
                              children: [
                                // Cluster 1: Header Hierarchy Switcher
                                ListenableBuilder(
                                  listenable: quillController,
                                  builder: (context, _) {
                                    final style =
                                        quillController.getSelectionStyle();
                                    final headerAttr =
                                        style.attributes[Attribute.header.key];
                                    final int currentLevel;
                                    final String currentLabel;
                                    final IconData currentIcon;
                                    if (headerAttr == Attribute.h1) {
                                      currentLevel = 1;
                                      currentLabel = 'H1';
                                      currentIcon = Icons.title_rounded;
                                    } else if (headerAttr == Attribute.h2) {
                                      currentLevel = 2;
                                      currentLabel = 'H2';
                                      currentIcon = Icons.title_rounded;
                                    } else if (headerAttr == Attribute.h3) {
                                      currentLevel = 3;
                                      currentLabel = 'H3';
                                      currentIcon = Icons.title_rounded;
                                    } else {
                                      currentLevel = 0;
                                      currentLabel = 'Body';
                                      currentIcon = Icons.short_text_rounded;
                                    }

                                    return _HeadingStyleMenuButton(
                                      currentLevel: currentLevel,
                                      currentLabel: currentLabel,
                                      currentIcon: currentIcon,
                                      textColor: textColor,
                                      noteScheme: effectiveScheme,
                                      isOled: isOled,
                                      quillController: quillController,
                                    );
                                  },
                                ),
                                ..._buildClusterDivider(dividerColor),

                                // Cluster 2: Inline Styles
                                _buildQuillToggleButton(
                                  attribute: Attribute.bold,
                                  iconData: Icons.format_bold_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                                _buildQuillToggleButton(
                                  attribute: Attribute.italic,
                                  iconData: Icons.format_italic_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                                _buildQuillToggleButton(
                                  attribute: Attribute.underline,
                                  iconData: Icons.format_underlined_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                                _buildQuillToggleButton(
                                  attribute: Attribute.strikeThrough,
                                  iconData: Icons.format_strikethrough_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                                ..._buildClusterDivider(dividerColor),

                                // Cluster 3: Lists & Indentation
                                _buildQuillToggleButton(
                                  attribute: Attribute.ol,
                                  iconData: Icons.format_list_numbered_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                                _buildQuillToggleButton(
                                  attribute: Attribute.ul,
                                  iconData: Icons.format_list_bulleted_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                                QuillToolbarIndentButton(
                                  controller: quillController,
                                  isIncrease: false,
                                  options: QuillToolbarIndentButtonOptions(
                                    iconData:
                                        Icons.format_indent_decrease_rounded,
                                    iconTheme: indentIconTheme,
                                    afterButtonPressed:
                                        AppHaptics.selectionClick,
                                  ),
                                ),
                                QuillToolbarIndentButton(
                                  controller: quillController,
                                  isIncrease: true,
                                  options: QuillToolbarIndentButtonOptions(
                                    iconData:
                                        Icons.format_indent_increase_rounded,
                                    iconTheme: indentIconTheme,
                                    afterButtonPressed:
                                        AppHaptics.selectionClick,
                                  ),
                                ),
                                ..._buildClusterDivider(dividerColor),

                                // Cluster 4: Alignment
                                _buildQuillToggleButton(
                                  attribute: Attribute.leftAlignment,
                                  iconData: Icons.format_align_left_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                                _buildQuillToggleButton(
                                  attribute: Attribute.centerAlignment,
                                  iconData: Icons.format_align_center_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                                _buildQuillToggleButton(
                                  attribute: Attribute.rightAlignment,
                                  iconData: Icons.format_align_right_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                                _buildQuillToggleButton(
                                  attribute: Attribute.justifyAlignment,
                                  iconData: Icons.format_align_justify_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                                ..._buildClusterDivider(dividerColor),

                                // Cluster 5: Block Formatting
                                _buildQuillToggleButton(
                                  attribute: Attribute.blockQuote,
                                  iconData: Icons.format_quote_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                                _buildQuillToggleButton(
                                  attribute: Attribute.codeBlock,
                                  iconData: Icons.code_rounded,
                                  iconTheme: toggleIconTheme,
                                ),
                              ],
                            ),
                          ),
                        ),

                        // ── FIXED RIGHT: Vertical Stepper [ ▲ ] [ ▼ ] ──
                        _buildHairlineDivider(dividerColor),
                        ExpressiveFloatingToolbar.spacer(
                          width: AppLayout.spaceXS,
                        ),
                        _buildStepperButton(
                          semanticLabel: 'Expand selection line up',
                          tooltip: 'Expand selection line up',
                          icon: Icons.keyboard_arrow_up_rounded,
                          onTap: onNudgeUp,
                        ),
                        _buildStepperButton(
                          semanticLabel: 'Expand selection line down',
                          tooltip: 'Expand selection line down',
                          icon: Icons.keyboard_arrow_down_rounded,
                          onTap: onNudgeDown,
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(
                    key: ValueKey('empty_formatting_bar'),
                  ),
          ),

          // ── Main Bottom Toolbar (Pill) ──
          SafeArea(
            top: false,
            child: ExpressiveFloatingToolbar(
              key: const ValueKey('note_editor_main_toolbar'),
              backgroundColor: mainBarBg,
              margin: const EdgeInsets.symmetric(
                horizontal: AppLayout.spaceL,
                vertical: AppLayout.spaceS,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppLayout.spaceS,
                vertical: AppLayout.spaceXS,
              ),
              // Use scroll-aware fading below instead of unconditional static
              // trailing fade so the trailing AI button stays 100% crisp when
              // the toolbar fits without overflow.
              isScrollable: false,
              children: [
                Flexible(
                  fit: FlexFit.loose,
                  child: _ScrollAwareEdgeFade(
                    fadeColor: mainBarBg,
                    fadeExtent: 18.0,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildFormattingToggleTrigger(
                          scheme: effectiveScheme,
                          mainBarBg: mainBarBg,
                          reduceMotion: reduceMotion,
                        ),
                        if (!minimalEditorMode)
                          IconButton(
                            icon: const Icon(Icons.table_chart_outlined),
                            tooltip: 'Insert Table',
                            onPressed: () {
                              AppHaptics.lightImpact();
                              onInsertTable();
                            },
                            style: IconButton.styleFrom(
                              foregroundColor: textColor,
                              minimumSize: const Size(42, 42),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                          ),
                        QuillToolbarToggleCheckListButton(
                          controller: quillController,
                          options: QuillToolbarToggleCheckListButtonOptions(
                            iconData: Icons.check_box_outlined,
                            iconTheme: toggleIconTheme,
                            afterButtonPressed: AppHaptics.selectionClick,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.image_outlined),
                          tooltip: 'Attach Image',
                          onPressed: () {
                            AppHaptics.lightImpact();
                            onShowImageOptions();
                          },
                          style: IconButton.styleFrom(
                            foregroundColor: textColor,
                            minimumSize: const Size(42, 42),
                            tapTargetSize: MaterialTapTargetSize.padded,
                          ),
                        ),
                        if (isVoiceInputActive && !minimalEditorMode && onToggleVoiceDictation != null)
                          IconButton(
                            key: const ValueKey('note_editor_voice_button'),
                            icon: Icon(
                              isDictating ? Icons.mic_rounded : Icons.mic_none_rounded,
                            ),
                            tooltip: isDictating ? 'Stop Dictation' : 'Voice Dictation',
                            onPressed: () {
                              AppHaptics.mediumImpact();
                              onToggleVoiceDictation!();
                            },
                            style: IconButton.styleFrom(
                              backgroundColor:
                                  isDictating ? effectiveScheme.secondaryContainer : null,
                              foregroundColor: isDictating
                                  ? effectiveScheme.onSecondaryContainer
                                  : textColor,
                              minimumSize: const Size(42, 42),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                          ),
                        if (isKeyboardOpen)
                          IconButton(
                            icon: const Icon(Icons.keyboard_hide_rounded),
                            tooltip: 'Hide Keyboard',
                            onPressed: () {
                              AppHaptics.selectionClick();
                              onHideKeyboard();
                            },
                            style: IconButton.styleFrom(
                              foregroundColor: textColor,
                              minimumSize: const Size(42, 42),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                          ),
                        // Trailing accent anchor: keep Gemini AI Assist at the
                        // very end of the pill in both keyboard states so thumb
                        // muscle memory and M3 tonal crescendo remain constant.
                        if (isAiActive && !minimalEditorMode) ...[
                          ..._buildClusterDivider(dividerColor, height: 20.0),
                          IconButton.filledTonal(
                            key: const ValueKey('note_editor_ai_assist_button'),
                            icon: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 20,
                            ),
                            tooltip: 'Gemini AI Assist',
                            onPressed: () {
                              AppHaptics.mediumImpact();
                              onShowAiOptions();
                            },
                            style: IconButton.styleFrom(
                              backgroundColor: effectiveScheme.primaryContainer,
                              foregroundColor:
                                  effectiveScheme.onPrimaryContainer,
                              minimumSize: const Size(42, 42),
                              tapTargetSize: MaterialTapTargetSize.padded,
                              side: BorderSide(
                                color: effectiveScheme.primary.withValues(
                                  alpha: isDark ? 0.35 : 0.22,
                                ),
                                width: 1.0,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal scroll container that feathers its leading and trailing edges
/// *only* when hidden overflow content actually exists in that direction.
///
/// Prevents static edge fades from washing out the trailing button when all
/// toolbar controls already fit within the available viewport width.
class _ScrollAwareEdgeFade extends StatefulWidget {
  final Widget child;
  final Color fadeColor;
  final EdgeInsetsGeometry? padding;
  final double fadeExtent;

  const _ScrollAwareEdgeFade({
    required this.child,
    required this.fadeColor,
    this.padding,
    this.fadeExtent = 20.0,
  });

  @override
  State<_ScrollAwareEdgeFade> createState() => _ScrollAwareEdgeFadeState();
}

class _ScrollAwareEdgeFadeState extends State<_ScrollAwareEdgeFade> {
  final ScrollController _controller = ScrollController();
  bool _showLeading = false;
  bool _showTrailing = false;
  bool _metricsSyncScheduled = false;

  @override
  void initState() {
    super.initState();
    _scheduleMetricsSync();
  }

  @override
  void didUpdateWidget(covariant _ScrollAwareEdgeFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleMetricsSync();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _scheduleMetricsSync() {
    if (_metricsSyncScheduled) return;
    _metricsSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _metricsSyncScheduled = false;
      if (!mounted || !_controller.hasClients) return;
      _updateFromMetrics(_controller.position);
    });
  }

  void _updateFromMetrics(ScrollMetrics metrics) {
    final canScroll = metrics.maxScrollExtent > 1.0;
    final nextLeading = canScroll && metrics.pixels > 1.0;
    final nextTrailing =
        canScroll && metrics.pixels < metrics.maxScrollExtent - 1.0;
    if (nextLeading != _showLeading || nextTrailing != _showTrailing) {
      setState(() {
        _showLeading = nextLeading;
        _showTrailing = nextTrailing;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final fadeDuration = reduceMotion ? Duration.zero : AppLayout.animMicro;

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) {
        if (notification.metrics.axis == Axis.horizontal) {
          _scheduleMetricsSync();
        }
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.metrics.axis == Axis.horizontal) {
            _updateFromMetrics(notification.metrics);
          }
          return false;
        },
        child: Stack(
          children: [
            SingleChildScrollView(
              controller: _controller,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: widget.padding,
              child: widget.child,
            ),
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: widget.fadeExtent,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _showLeading ? 1.0 : 0.0,
                  duration: fadeDuration,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.centerEnd,
                        end: AlignmentDirectional.centerStart,
                        colors: [
                          widget.fadeColor.withValues(alpha: 0.0),
                          widget.fadeColor,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              end: 0,
              top: 0,
              bottom: 0,
              width: widget.fadeExtent,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _showTrailing ? 1.0 : 0.0,
                  duration: fadeDuration,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.centerStart,
                        end: AlignmentDirectional.centerEnd,
                        colors: [
                          widget.fadeColor.withValues(alpha: 0.0),
                          widget.fadeColor,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeadingStyleMenuButton extends StatefulWidget {
  final int currentLevel;
  final String currentLabel;
  final IconData currentIcon;
  final Color textColor;
  final ColorScheme noteScheme;
  final bool isOled;
  final QuillController quillController;

  const _HeadingStyleMenuButton({
    required this.currentLevel,
    required this.currentLabel,
    required this.currentIcon,
    required this.textColor,
    required this.noteScheme,
    required this.isOled,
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
    final colorScheme = widget.noteScheme;
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final isHeadingActive = widget.currentLevel > 0;
    final activeForeground =
        isHeadingActive ? colorScheme.onSecondaryContainer : widget.textColor;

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
          color: isSelected
              ? colorScheme.primary
              : colorScheme.onSurfaceVariant,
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
        backgroundColor: WidgetStateProperty.all(
          colorScheme.surfaceContainerHigh,
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppLayout.radiusXL),
            side: BorderSide(
              color: colorScheme.outlineVariant.withValues(
                alpha: widget.isOled ? 0.50 : 0.35,
              ),
              width: 1,
            ),
          ),
        ),
      ),
      builder: (context, menu, child) {
        return Tooltip(
          message: 'Text style',
          child: TextButton.icon(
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
              color: activeForeground,
            ),
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.currentLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        isHeadingActive ? FontWeight.bold : FontWeight.normal,
                    color: activeForeground,
                  ),
                ),
                AnimatedRotation(
                  turns: _isOpen ? 0.5 : 0.0,
                  duration: reduceMotion ? Duration.zero : AppLayout.animFast,
                  curve: AppLayout.curveStrongEaseOut,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: activeForeground,
                  ),
                ),
              ],
            ),
            style: TextButton.styleFrom(
              backgroundColor:
                  isHeadingActive ? colorScheme.secondaryContainer : null,
              foregroundColor: activeForeground,
              padding: const EdgeInsets.symmetric(
                horizontal: AppLayout.spaceS,
                vertical: AppLayout.spaceXS,
              ),
              minimumSize: const Size(48, 42),
              tapTargetSize: MaterialTapTargetSize.padded,
              shape: const StadiumBorder(),
            ),
          ),
        );
      },
      menuChildren: [
        buildItem(
          level: 0,
          icon: Icons.short_text_rounded,
          iconSize: 18,
          label: 'Body Text',
          attribute: Attribute.header,
        ),
        buildItem(
          level: 1,
          icon: Icons.title_rounded,
          iconSize: 18,
          label: 'Heading 1',
          attribute: Attribute.h1,
        ),
        buildItem(
          level: 2,
          icon: Icons.title_rounded,
          iconSize: 16,
          label: 'Heading 2',
          attribute: Attribute.h2,
        ),
        buildItem(
          level: 3,
          icon: Icons.title_rounded,
          iconSize: 14,
          label: 'Heading 3',
          attribute: Attribute.h3,
        ),
      ],
    );
  }
}
