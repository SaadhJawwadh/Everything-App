import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../../core/theme/app_layout.dart';
import '../../../../../core/ui/expressive_sliver_app_bar.dart';
import '../../../../../core/routes/app_router.dart';
import '../../../../../widgets/settings_widgets.dart';
import '../../../../notes/presentation/screens/manage_tags_screen.dart';
import '../../../../notes/presentation/widgets/note_migration_sheet.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../providers/settings_provider.dart';
import '../settings_dialogs.dart';

class NotesSettingsScreen extends StatefulWidget {
  final String? highlightSettingId;

  const NotesSettingsScreen({super.key, this.highlightSettingId});

  @override
  State<NotesSettingsScreen> createState() => _NotesSettingsScreenState();
}

class _NotesSettingsScreenState extends State<NotesSettingsScreen> {
  String? _activeHighlightId;
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    _activeHighlightId = widget.highlightSettingId;
    if (_activeHighlightId != null) {
      _highlightTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) {
          setState(() => _activeHighlightId = null);
        }
      });
    }
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPad = math.max(
      AppLayout.spaceXL,
      (screenWidth - AppLayout.maxContentWidth) / 2,
    );

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              ExpressiveSliverAppBar(
                titleText: l10n?.notesAndEditorWorkspace ?? 'Notes & Writing',
                showBackButton: true,
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  AppLayout.spaceL,
                  horizontalPad,
                  AppLayout.bottomScrollClearance(context, hasFab: false),
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    SettingsSection(
                      title: 'Organization & Tags',
                      icon: Icons.label_outline_rounded,
                      accentColor: colorScheme.tertiary,
                      children: [
                        SettingsTile(
                          icon: Icons.label_outline_rounded,
                          iconColor: colorScheme.tertiary,
                          title: l10n?.manageTags ?? 'Manage Tags',
                          subtitle: 'Rename, colorize, or delete tags across all notes',
                          isHighlighted: _activeHighlightId == 'manage_tags',
                          showArrow: true,
                          onTap: () => AppRouter.push(context, const ManageTagsScreen()),
                        ),
                        SettingsSwitchTile(
                          icon: Icons.tag_rounded,
                          iconColor: colorScheme.tertiary,
                          title: 'Tag Filter Bar',
                          subtitle: 'Show quick tag pills at the top of your notes list',
                          isHighlighted: _activeHighlightId == 'tag_filter_bar',
                          value: settings.showTagFilterBar,
                          onChanged: settings.setShowTagFilterBar,
                        ),
                      ],
                    ),
                    SettingsSection(
                      title: 'Writing & Smart Tools',
                      icon: Icons.edit_note_rounded,
                      accentColor: colorScheme.secondary,
                      children: [
                        SettingsSwitchTile(
                          icon: Icons.border_color_outlined,
                          iconColor: colorScheme.secondary,
                          title: 'Minimal Editor Mode',
                          subtitle: 'Keep the writing toolbar uncluttered for distraction-free notes',
                          isHighlighted: _activeHighlightId == 'minimal_editor',
                          value: settings.minimalEditorMode,
                          onChanged: settings.setMinimalEditorMode,
                        ),
                        SettingsSwitchTile(
                          icon: Icons.checklist_rtl_rounded,
                          iconColor: colorScheme.secondary,
                          title: 'Collapse Completed Checklists',
                          subtitle: 'Group finished tasks at the bottom of each note',
                          isHighlighted: _activeHighlightId == 'collapse_completed_checklists',
                          value: settings.moveCompletedChecklistsToBottom,
                          onChanged: settings.setMoveCompletedChecklistsToBottom,
                        ),
                        SettingsSwitchTile(
                          icon: Icons.calendar_view_week_rounded,
                          iconColor: colorScheme.primary,
                          title: 'Days of Clarity Strip',
                          subtitle: 'Calm 14-day activity mosaic with no stressful streak counters',
                          isHighlighted: _activeHighlightId == 'clarity_mosaic',
                          value: settings.showClarityMosaic,
                          onChanged: settings.setShowClarityMosaic,
                        ),
                        if (settings.isDeviceAiSupported)
                          SettingsSwitchTile(
                            icon: Icons.auto_awesome_outlined,
                            iconColor: colorScheme.primary,
                            title: l10n?.onDeviceSmartAi ?? 'On-Device Smart AI',
                            subtitle: 'Private offline summaries, tag suggestions & smart SMS cleanup',
                            isHighlighted: _activeHighlightId == 'gemini_nano_ai',
                            value: settings.useOnDeviceAi,
                            onChanged: settings.setUseOnDeviceAi,
                          ),
                      ],
                    ),
                    SettingsSection(
                      title: 'Trash & Import',
                      icon: Icons.auto_delete_outlined,
                      accentColor: colorScheme.primary,
                      children: [
                        SettingsTile(
                          icon: Icons.auto_delete_outlined,
                          iconColor: colorScheme.primary,
                          title: 'Trash Auto-Delete',
                          subtitle: 'Choose how long deleted notes stay before removal',
                          valueBadge: settings.trashAutoPurgeDays <= 0
                              ? 'Off'
                              : '${settings.trashAutoPurgeDays} Days',
                          isHighlighted: _activeHighlightId == 'trash_auto_purge',
                          showArrow: true,
                          onTap: () => SettingsDialogs.showTrashPurgeDialog(context, settings),
                        ),
                        SettingsTile(
                          icon: Icons.import_contacts_rounded,
                          iconColor: colorScheme.tertiary,
                          title: 'Import & Migrate Notes',
                          subtitle: 'Bring in notes from Google Keep, Markdown, or text files',
                          isHighlighted: _activeHighlightId == 'google_keep_import',
                          showArrow: true,
                          onTap: () => NoteMigrationSheet.show(context),
                        ),
                      ],
                    ),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
