import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../screens/app_lock_screen.dart';
import 'dart:math';
import 'dart:async';
import '../../data/note_repository.dart';
import '../../../../data/note_model.dart';
import 'package:uuid/uuid.dart';
import 'package:provider/provider.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../utils/rich_text_utils.dart';
import '../../../../utils/quill_checklist_helper.dart';
import 'package:local_auth/local_auth.dart';
import '../../../../services/local_ai_service.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import '../../../../utils/widget_helper.dart';
import '../widgets/note_tag_picker_sheet.dart';
import '../widgets/note_slash_command_overlay.dart';
import '../widgets/note_ai_options_sheet.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/services/ocr_service.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/app_snack_bar.dart';

import '../widgets/note_locked_gate.dart';
import '../widgets/note_editor_top_bar.dart';
import '../widgets/note_ai_summary_panel.dart';
import '../widgets/note_editor_bottom_bar.dart';
import '../widgets/note_editor_canvas.dart';
import '../widgets/note_editor_actions.dart';
import '../../../../utils/quill_cursor_helper.dart';
import '../widgets/note_media_coordinator.dart';
import '../../../voice/presentation/widgets/voice_dictation_bar.dart';
import '../../../voice/providers/voice_dictation_provider.dart';


class NoteEditorScreen extends StatefulWidget {
  final Note? note;

  /// Text shared into the app (share sheet / text-selection menu) to prefill a new note.
  final String? initialSharedText;

  /// Image paths shared into the app to embed into a new note.
  final List<String>? initialSharedImagePaths;

  /// Starting title/content (Delta JSON) when creating from a template.
  final String? templateTitle;
  final String? templateContent;
  final String? initialFolder;
  final int? targetLineIndex;
  final String? targetChecklistText;
  final bool refreshOnPop;

  const NoteEditorScreen({
    super.key,
    this.note,
    this.initialSharedText,
    this.initialSharedImagePaths,
    this.templateTitle,
    this.templateContent,
    this.initialFolder,
    this.targetLineIndex,
    this.targetChecklistText,
    this.refreshOnPop = true,
  });

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen>
    with WidgetsBindingObserver {
  late TextEditingController _titleController;
  late QuillController _quillController;
  bool isPinned = false;
  bool isArchived = false;
  int color = 0; // 0 = System Default
  List<String> tags = [];
  List<String> _allTags = [];
  Timer? _debounce;
  late String _noteId;
  late DateTime _dateCreated;

  Map<String, int> _tagColors = {}; // Cache for tag colors

  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  bool isNoteSaved = false;
  Note? _lastSavedNote;
  bool _isSaving = false;
  bool _pendingSave = false;
  Future<void>? _activeSaveFuture;
  bool _isPopping = false;
  bool _isDeleting = false;
  bool _isImageSelected = false;
  List<String> _noteUrls = [];
  DateTime? _reminderAt;
  bool _isNoteLocked = false;
  bool _isNoteInTrash = false;
  bool _hasChanges = false;
  DateTime? _lastScheduledReminder;
  String _folder = 'All Notes';

  bool get _isCustomFolder =>
      _folder.isNotEmpty &&
      _folder != 'All Notes' &&
      _folder != 'Notes' &&
      _folder != 'notes';

  /// True once the user has authenticated to view a locked note this session.
  bool _lockAuthPassed = false;

  // AI summary and selection states
  String? _aiSummary;
  final Set<String> _dismissedUrls = {};
  bool _isUpdatingProgrammatically = false;
  StreamSubscription? _docSubscription;
  Timer? _scrollToCursorDebounce;

  // Search and formatting panel state
  bool _showFormattingBar = false;
  bool _isFormattingBarPinnedManually = false;
  bool _isSearching = false;
  bool _isCaseSensitive = false;
  List<int> _searchOffsets = [];
  int _currentSearchIndex = -1;
  bool _isEditingTableCell = false;
  bool _isKeyboardOpen = false;

  // Slash commands & checklist collapse state
  bool _showSlashMenu = false;
  String _slashQuery = '';
  int _slashLineStart = 0;
  bool _isCompletedCollapsed = true;
  final List<String> _completedItems = [];

  late TextEditingController _searchController;
  late TextEditingController _replaceController;
  late FocusNode _searchFocusNode;
  bool _wikiPickerShownForBracket = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchController = TextEditingController();
    _replaceController = TextEditingController();
    _searchFocusNode = FocusNode();
    _lastSavedNote = widget.note;
    _noteId = widget.note?.id ?? const Uuid().v4();
    _dateCreated = widget.note?.dateCreated ?? DateTime.now();
    _titleController = TextEditingController(
        text: widget.note?.title ?? widget.templateTitle ?? '');

    // Convert Markdown to Delta for Quill
    final initialContent = widget.note?.content ?? '';
    var delta = RichTextUtils.contentToDelta(initialContent);
    if (widget.note == null) {
      delta = NoteEditorCanvas.buildSharedContentDelta(
            initialSharedText: widget.initialSharedText,
            initialSharedImagePaths: widget.initialSharedImagePaths,
          ) ??
          (widget.templateContent != null
              ? RichTextUtils.contentToDelta(widget.templateContent!)
              : delta);
    }

    // Sanitize delta: ensure inline attributes are safely separated from block newlines
    delta = RichTextUtils.sanitizeDelta(delta);

    _quillController = QuillController(
      document: Document.fromDelta(delta),
      selection: const TextSelection.collapsed(offset: 0),
    );

    isPinned = widget.note?.isPinned ?? false;
    isArchived = widget.note?.isArchived ?? false;
    color = widget.note?.color ?? 0;
    tags = List.from(widget.note?.tags ?? []);
    _reminderAt = widget.note?.reminderAt;
    _isNoteLocked = widget.note?.isLocked ?? false;
    _isNoteInTrash = widget.note?.deletedAt != null;
    if (_isNoteInTrash) {
      _quillController.readOnly = true;
    }
    _folder = widget.note?.category ?? widget.initialFolder ?? 'All Notes';
    _lastScheduledReminder = _reminderAt;
    _lockAuthPassed = !_isNoteLocked;
    if (!_lockAuthPassed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _authenticateForLockedNote();
      });
    } else if (widget.targetLineIndex != null || widget.targetChecklistText != null) {
      _jumpToTargetChecklist();
    } else if (widget.note == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_focusNode.hasFocus) {
          _focusNode.requestFocus();
        }
      });
    }
    _loadTags();

    _noteUrls = _extractUrls();

    // Initial checklist extraction (only if moveCompletedChecklistsToBottom is enabled)
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (settings.moveCompletedChecklistsToBottom && !_isNoteInTrash) {
      final initialCompleted = QuillChecklistHelper.extractAndRemoveCheckedLines(_quillController);
      if (initialCompleted.isNotEmpty) {
        _completedItems.addAll(initialCompleted);
      }
    }

    // Auto-save & change listeners
    _titleController.addListener(_onContentChanged);
    _quillController.addListener(_onSelectionChanged); // Add selection listener

    _docSubscription = _quillController.document.changes.listen((event) {
      if (event.source == ChangeSource.local) {
        _onContentChanged();
      }
      if (_isUpdatingProgrammatically) return;

      final hasListOrNewlineChange = event.change.operations.any((op) =>
          (op.attributes != null && op.attributes!.containsKey('list')) ||
          (op.data is String && (op.data as String).contains('\n')));

      if (hasListOrNewlineChange) {
        if (!mounted) return;
        final currentSettings = Provider.of<SettingsProvider>(context, listen: false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _isUpdatingProgrammatically) return;
          _isUpdatingProgrammatically = true;
          try {
            NoteEditorCanvas.syncChecklistOnDocumentChange(
              quillController: _quillController,
              moveCompletedChecklistsToBottom:
                  currentSettings.moveCompletedChecklistsToBottom,
              completedItems: _completedItems,
              onStateChanged: () {
                if (mounted) setState(() {});
              },
            );
          } catch (e) {
            debugPrint('Error syncing checklists: $e');
          } finally {
            _isUpdatingProgrammatically = false;
          }
        });
      }
      if (event.source == ChangeSource.local) {
        NoteEditorCanvas.checkCodeBlockAutoExit(_quillController, event.change);
      }
    });
  }

  void _onSelectionChanged() {
    if (!mounted) return;

    final selection = _quillController.selection;
    final newIsImageSelected =
        NoteEditorCanvas.isImageSelected(_quillController);
    final newShowFormattingBar =
        !selection.isCollapsed || _isFormattingBarPinnedManually;

    if (newIsImageSelected != _isImageSelected ||
        newShowFormattingBar != _showFormattingBar) {
      setState(() {
        _isImageSelected = newIsImageSelected;
        _showFormattingBar = newShowFormattingBar;
      });
    }

    _debounceScrollToCursor();
  }

  void _debounceScrollToCursor() {
    _scrollToCursorDebounce?.cancel();
    _scrollToCursorDebounce = Timer(const Duration(milliseconds: 100), () {
      if (mounted) _scrollToCursorIfNeeded();
    });
  }

  void _scrollToCursorIfNeeded() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      QuillCursorHelper.scrollToCursorIfNeeded(
        focusNode: _focusNode,
        scrollController: _scrollController,
        quillController: _quillController,
      );
    });
  }

  (int start, int length) _getNormalizedSelectionRange() {
    final selection = _quillController.selection;
    if (!selection.isValid) return (0, 0);
    final docLen = _quillController.document.length;
    final start = min(selection.baseOffset, selection.extentOffset).clamp(0, docLen > 0 ? docLen - 1 : 0);
    final end = max(selection.baseOffset, selection.extentOffset).clamp(0, docLen > 0 ? docLen - 1 : 0);
    return (start, end - start);
  }

  void _nudgeSelectionLeft({bool byWord = false}) =>
      QuillCursorHelper.nudgeLeft(
        controller: _quillController,
        focusNode: _focusNode,
        byWord: byWord,
        isEditingTableCell: _isEditingTableCell,
      );

  void _nudgeSelectionRight({bool byWord = false}) =>
      QuillCursorHelper.nudgeRight(
        controller: _quillController,
        focusNode: _focusNode,
        byWord: byWord,
        isEditingTableCell: _isEditingTableCell,
      );

  void _nudgeSelectionUp() =>
      QuillCursorHelper.nudgeUp(
        controller: _quillController,
        focusNode: _focusNode,
        isEditingTableCell: _isEditingTableCell,
      );

  void _nudgeSelectionDown() =>
      QuillCursorHelper.nudgeDown(
        controller: _quillController,
        focusNode: _focusNode,
        isEditingTableCell: _isEditingTableCell,
      );

  void _selectAllText() =>
      QuillCursorHelper.selectAll(_quillController);

  Future<void> _loadTags() async {
    final t = await NoteRepository.instance.getAllTags();
    final c = await NoteRepository.instance.getAllTagColors();
    if (mounted) {
      setState(() {
        _allTags = t;
        _tagColors = c;
      });
    }
  }

  /// Up to three distinct links in the note, for rich preview cards.
  List<String> _extractUrls() => NoteEditorActions.extractUrls(
        _quillController.document.toPlainText(),
        _dismissedUrls,
      );

  void _onContentChanged() {
    if (_isNoteInTrash) return;
    _checkSlashCommands();

    if (_debounce?.isActive ?? false) _debounce?.cancel();

    _debounce = Timer(const Duration(seconds: 2), () {
      final urls = _extractUrls();
      if (!listEquals(urls, _noteUrls)) {
        if (mounted) setState(() => _noteUrls = urls);
      }
      saveNote(isAutoSave: true);
    });
  }

  void _checkSlashCommands() {
    final (show, query, lineStart) =
        NoteEditorActions.evaluateSlashCommand(_quillController);
    if (show) {
      if (!_showSlashMenu || _slashQuery != query) {
        setState(() {
          _showSlashMenu = true;
          _slashQuery = query;
          _slashLineStart = lineStart;
        });
      }
    } else if (_showSlashMenu) {
      setState(() => _showSlashMenu = false);
    }

    final sel = _quillController.selection;
    if (sel.isValid && sel.isCollapsed) {
      final offset = sel.extentOffset;
      final plain = _quillController.document.toPlainText();
      if (offset >= 2 &&
          offset <= plain.length &&
          plain.substring(offset - 2, offset) == '[[') {
        if (!_wikiPickerShownForBracket) {
          _wikiPickerShownForBracket = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              NoteEditorActions.showWikiLinkPicker(
                context,
                quillController: _quillController,
                currentNoteId: _noteId,
                stripTrigger: true,
              );
            }
          });
        }
      } else {
        _wikiPickerShownForBracket = false;
      }
    }
  }

  void _executeSlashCommand(String command) {
    setState(() => _showSlashMenu = false);
    NoteEditorActions.executeSlashCommand(
      command: command,
      quillController: _quillController,
      slashLineStart: _slashLineStart,
      selectionRange: _getNormalizedSelectionRange(),
      onShowAiOptions: _showAiOptionsSheet,
      onScanText: _showScanTextOptions,
      onStartVoiceDictation: _toggleVoiceDictation,
    );
  }

  Future<void> _toggleVoiceDictation() async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final voice = Provider.of<VoiceDictationProvider>(context, listen: false);
    if (!settings.isVoiceInputActive) return;

    if (voice.isDictating) {
      await _finishAndInsertVoiceTranscript();
      return;
    }

    final started = await voice.startDictation(
      settings: settings,
      contextTitle: _titleController.text.trim(),
    );
    if (!mounted) return;
    if (!started && voice.errorMessage != null) {
      AppSnackBar.show(
        context,
        message: voice.errorMessage!,
        icon: Icons.mic_off_outlined,
      );
    }
  }

  Future<void> _finishAndInsertVoiceTranscript() async {
    final voice = Provider.of<VoiceDictationProvider>(context, listen: false);
    final text = await voice.stopAndFinalize();
    if (!mounted || text.isEmpty) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final docLen = _quillController.document.length;
      final maxOffset = docLen > 0 ? docLen - 1 : 0;
      final (rawStart, rawLen) = _getNormalizedSelectionRange();
      final safeStart = rawStart.clamp(0, maxOffset);
      final safeLen = rawLen.clamp(0, maxOffset - safeStart);

      final before = safeStart > 0
          ? _quillController.document.getPlainText(safeStart - 1, 1)
          : '';
      final needsLeadingSpace =
          before.isNotEmpty && !RegExp(r'[\s\n]').hasMatch(before);
      final insertion = needsLeadingSpace ? ' $text' : text;

      _quillController.replaceText(
        safeStart,
        safeLen,
        insertion,
        TextSelection.collapsed(
          offset: (safeStart + insertion.length).clamp(0, maxOffset + insertion.length),
        ),
      );
      _onContentChanged();
      unawaited(saveNote(isAutoSave: true));
    });
  }



  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (!_isNoteInTrash && (_debounce?.isActive ?? false)) {
        _debounce?.cancel();
        unawaited(saveNote());
      }
    }
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!mounted) return;
    final view = View.of(context);
    final bottomInset = view.viewInsets.bottom / view.devicePixelRatio;
    final nowOpen = bottomInset > 100;
    if (nowOpen != _isKeyboardOpen) {
      setState(() => _isKeyboardOpen = nowOpen);
      if (nowOpen) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollToCursorIfNeeded();
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _titleController.removeListener(_onContentChanged);
    _quillController.removeListener(_onSelectionChanged);
    _docSubscription?.cancel();
    _debounce?.cancel();
    _scrollToCursorDebounce?.cancel();
    _titleController.dispose();
    _quillController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    _replaceController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _updateColorFromTags() {
    setState(() {
      color = NoteEditorActions.resolveColorFromTags(tags, _tagColors);
    });
  }

  void _showTagPicker() {
    if (_isNoteInTrash) return;
    NoteTagPickerSheet.show(
      context,
      currentTags: tags,
      allTags: _allTags,
      tagColors: _tagColors,
      onTagToggled: (t, isSelected) {
        setState(() {
          if (isSelected) {
            tags.add(t);
          } else {
            tags.remove(t);
          }
          _updateColorFromTags();
        });
        _debounce?.cancel();
        unawaited(saveNote(isAutoSave: true));
      },
      onTagCreated: (newTag, colorVal) {
        setState(() {
          if (colorVal != 0) {
            _tagColors[newTag] = colorVal;
          }
          if (!tags.contains(newTag)) {
            tags.add(newTag);
          }
          if (!_allTags.contains(newTag)) {
            _allTags.add(newTag);
          }
          _updateColorFromTags();
        });
        _debounce?.cancel();
        unawaited(saveNote(isAutoSave: true));
      },
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isNoteInTrash) return;
    final imagePath = await NoteMediaCoordinator.pickAndSaveImage(source);
    if (imagePath != null && mounted) {
      final (index, length) = _getNormalizedSelectionRange();
      _quillController.replaceText(
          index, length, BlockEmbed.image(imagePath), null);
    }
  }

  void _showImageOptions() =>
      NoteMediaCoordinator.showImageOptions(
        context: context,
        onPickImage: _pickImage,
        onScanText: _scanTextFromImage,
      );

  Future<void> _showScanTextOptions() async {
    await AppBottomSheet.show(
      context: context,
      title: 'Scan Text (OCR)',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Scan with Camera'),
                onTap: () {
                  Navigator.pop(context);
                  _scanTextFromImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Extract from Gallery'),
                onTap: () {
                  Navigator.pop(context);
                  _scanTextFromImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _scanTextFromImage(ImageSource source) async {
    final extracted = await OcrService.pickAndExtractText(source);
    if (!mounted) return;
    if (extracted == null || extracted.isEmpty) {
      AppSnackBar.showWarning(
        context,
        message: 'No readable text found in image',
      );
      return;
    }
    final (index, length) = _getNormalizedSelectionRange();
    final safeIndex = index >= 0 && index < _quillController.document.length
        ? index
        : (_quillController.document.length - 1).clamp(0, _quillController.document.length);
    _quillController.replaceText(
      safeIndex,
      length,
      '$extracted\n',
      TextSelection.collapsed(offset: safeIndex + extracted.length + 1),
    );
  }

  Future<void> saveNote({bool isAutoSave = false}) async {
    if (_isNoteInTrash || _isDeleting) return;
    if (_isSaving) {
      _pendingSave = true;
      if (_activeSaveFuture != null) {
        await _activeSaveFuture;
      }
      return;
    }
    _isSaving = true;
    final future = _runSaveLoop(isAutoSave: isAutoSave);
    _activeSaveFuture = future;
    try {
      await future;
    } finally {
      if (identical(_activeSaveFuture, future)) {
        _activeSaveFuture = null;
      }
      _isSaving = false;
    }
  }

  Future<void> _runSaveLoop({bool isAutoSave = false}) async {
    do {
      _pendingSave = false;
      if (!mounted || _isNoteInTrash || _isDeleting) break;
      final settings = Provider.of<SettingsProvider>(context, listen: false);
      final (nextHasChanges, nextIsSaved, nextReminder, savedNote) =
          await NoteEditorActions.persistNote(
        noteId: _noteId,
        initialNote: _lastSavedNote,
        isNoteSaved: isNoteSaved,
        currentHasChanges: _hasChanges,
        dateCreated: _dateCreated,
        title: _titleController.text.trim(),
        quillController: _quillController,
        moveCompletedChecklistsToBottom:
            settings.moveCompletedChecklistsToBottom,
        completedItems: _completedItems,
        isPinned: isPinned,
        isArchived: isArchived,
        color: color,
        folder: _folder,
        tags: tags,
        reminderAt: _reminderAt,
        lastScheduledReminder: _lastScheduledReminder,
        isNoteLocked: _isNoteLocked,
        isAutoSave: isAutoSave,
      );
      _hasChanges = nextHasChanges;
      isNoteSaved = nextIsSaved;
      _lastScheduledReminder = nextReminder;
      if (savedNote != null) {
        _lastSavedNote = savedNote;
      } else if (!nextIsSaved) {
        _lastSavedNote = null;
      }
    } while (_pendingSave);
  }

  void _jumpToTargetChecklist() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      NoteEditorActions.jumpToTargetChecklist(
        quillController: _quillController,
        focusNode: _focusNode,
        targetLineIndex: widget.targetLineIndex,
        targetChecklistText: widget.targetChecklistText,
        onScrollToCursor: _debounceScrollToCursor,
      );
    });
  }

  /// Authenticates before revealing a locked note's content.
  Future<void> _authenticateForLockedNote() async {
    try {
      final didAuthenticate = await AppLockScreen.withLockIgnored(
        () => LocalAuthentication().authenticate(
          localizedReason: 'This note is locked',
          options: const AuthenticationOptions(stickyAuth: true),
        ),
      );
      if (didAuthenticate) {
        await AppLockScreen.resetNativeLockFlag();
        if (!mounted) return;
        setState(() => _lockAuthPassed = true);
        if (widget.targetLineIndex != null || widget.targetChecklistText != null) {
          _jumpToTargetChecklist();
        }
      }
    } catch (e) {
      debugPrint('Locked-note auth error: $e');
    }
  }

  Future<void> _pickReminder() async {
    if (_isNoteInTrash) return;
    final picked = await NoteEditorActions.pickReminder(context, _reminderAt);
    if (picked == null || !mounted) return;
    setState(() => _reminderAt = picked);
    _debounce?.cancel();
    unawaited(saveNote(isAutoSave: true));
  }

  void _clearReminder() {
    if (_isNoteInTrash) return;
    AppHaptics.selectionClick();
    setState(() => _reminderAt = null);
    _debounce?.cancel();
    unawaited(saveNote(isAutoSave: true));
  }

  void _performSearch(String query) {
    final offsets = NoteEditorActions.findSearchOffsets(
      quillController: _quillController,
      query: query,
      isCaseSensitive: _isCaseSensitive,
    );
    setState(() {
      _searchOffsets = offsets;
      _currentSearchIndex = offsets.isNotEmpty ? 0 : -1;
    });
  }

  void _toggleCaseSensitive() {
    AppHaptics.selectionClick();
    setState(() => _isCaseSensitive = !_isCaseSensitive);
    _performSearch(_searchController.text);
  }

  void _nextSearchMatch() {
    if (_searchOffsets.isEmpty) return;
    AppHaptics.selectionClick();
    setState(() {
      _currentSearchIndex = (_currentSearchIndex + 1) % _searchOffsets.length;
      NoteEditorActions.jumpToMatch(
        _quillController,
        _searchOffsets[_currentSearchIndex],
        _searchController.text.length,
      );
    });
  }

  void _previousSearchMatch() {
    if (_searchOffsets.isEmpty) return;
    AppHaptics.selectionClick();
    setState(() {
      _currentSearchIndex =
          (_currentSearchIndex - 1 + _searchOffsets.length) %
              _searchOffsets.length;
      NoteEditorActions.jumpToMatch(
        _quillController,
        _searchOffsets[_currentSearchIndex],
        _searchController.text.length,
      );
    });
  }

  void _closeSearch() {
    setState(() {
      _isSearching = false;
      _searchController.clear();
      _replaceController.clear();
      _searchOffsets = [];
      _currentSearchIndex = -1;
    });
    final sel = _quillController.selection;
    if (sel.isValid) {
      _quillController.updateSelection(
        TextSelection.collapsed(offset: sel.extentOffset),
        ChangeSource.local,
      );
    }
  }

  void _replaceCurrentMatch() {
    final query = _searchController.text;
    if (query.isEmpty || _searchOffsets.isEmpty || _currentSearchIndex < 0) return;
    final offset = _searchOffsets[_currentSearchIndex];
    final replacement = _replaceController.text;
    _quillController.replaceText(
      offset,
      query.length,
      replacement,
      TextSelection.collapsed(offset: offset + replacement.length),
    );
    _performSearch(query);
  }

  void _replaceAllMatches() {
    final query = _searchController.text;
    if (query.isEmpty || _searchOffsets.isEmpty) return;
    final replacement = _replaceController.text;
    for (int i = _searchOffsets.length - 1; i >= 0; i--) {
      _quillController.replaceText(_searchOffsets[i], query.length, replacement, null);
    }
    AppHaptics.mediumImpact();
    _performSearch(query);
  }

  void _togglePin() {
    if (_isNoteInTrash) return;
    AppHaptics.selectionClick();
    setState(() => isPinned = !isPinned);
    _debounce?.cancel();
    unawaited(saveNote(isAutoSave: true));
    AppSnackBar.showInfo(
      context,
      icon: isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
      message: isPinned ? 'Note pinned' : 'Note unpinned',
    );
  }

  Future<void> _pickColor() async {
    if (_isNoteInTrash) return;
    final chosen = await NoteEditorActions.pickNoteColor(context, color);
    if (chosen == null || !mounted) return;
    setState(() => color = chosen);
    _debounce?.cancel();
    unawaited(saveNote(isAutoSave: true));
  }

  Future<void> _toggleArchive() async {
    if (_isNoteInTrash) return;
    AppHaptics.mediumImpact();
    setState(() => isArchived = !isArchived);
    _debounce?.cancel();
    await saveNote(isAutoSave: false);
    if (!mounted) return;
    AppSnackBar.showInfo(
      context,
      icon: isArchived ? Icons.archive_outlined : Icons.unarchive_outlined,
      message: isArchived ? 'Note archived' : 'Note unarchived',
    );
  }

  Future<void> _showVersions() async {
    final version = await NoteEditorActions.pickVersionToRestore(
      context,
      noteId: _noteId,
    );
    if (version == null || !mounted) return;
    if (_lastSavedNote != null) {
      await NoteRepository.instance.saveNoteVersion(_lastSavedNote!);
    }
    _isUpdatingProgrammatically = true;
    try {
      _titleController.text = version.title;
      final restoredDoc = Document.fromDelta(RichTextUtils.contentToDelta(version.content));
      _quillController.replaceText(
        0,
        _quillController.document.length - 1,
        restoredDoc.toDelta(),
        const TextSelection.collapsed(offset: 0),
      );
      _hasChanges = true;
    } finally {
      _isUpdatingProgrammatically = false;
    }
    await saveNote(isAutoSave: false);
    if (!mounted) return;
    AppSnackBar.showSuccess(
      context,
      message: 'Version restored',
    );
  }

  Future<void> _showTableInsertionDialog() {
    if (_isNoteInTrash) return Future.value();
    return NoteEditorActions.showTableInsertionDialog(context, _quillController);
  }

  void _showNoteDetailsSheet() => NoteEditorActions.showNoteDetailsSheet(
        context: context,
        quillController: _quillController,
        noteId: _noteId,
        noteTitle: _titleController.text.trim(),
        folder: _folder,
        createdAt: _lastSavedNote?.dateCreated ?? widget.note?.dateCreated ?? _dateCreated,
        updatedAt: _lastSavedNote?.dateModified ?? widget.note?.dateModified,
      );

  void _showShareExportSheet() => NoteEditorActions.showShareExportSheet(
        context: context,
        title: _titleController.text.trim(),
        quillController: _quillController,
        onOpenStoryCard: () => _openStoryCardStudio(selectedOnly: false),
      );

  void _openStoryCardStudio({bool selectedOnly = false}) =>
      NoteEditorActions.openStoryCardStudio(
        context: context,
        title: _titleController.text.trim(),
        quillController: _quillController,
        isCustomFolder: _isCustomFolder,
        folder: _folder,
        noteTags: tags,
        colorValue: color,
        noteDate: _dateCreated,
        selectedOnly: selectedOnly,
      );

  Future<void> _pickFolder() async {
    if (_isNoteInTrash) return;
    final chosen = await NoteEditorActions.pickFolder(context, _folder);
    if (chosen == null || !mounted) return;
    setState(() => _folder = chosen);
    _debounce?.cancel();
    unawaited(saveNote(isAutoSave: true));
  }

  Future<void> _toggleNoteLock() async {
    if (_isNoteInTrash) return;
    final nextLocked =
        await NoteEditorActions.toggleNoteLock(context, _isNoteLocked);
    if (nextLocked == null || !mounted) return;
    setState(() => _isNoteLocked = nextLocked);
    _debounce?.cancel();
    unawaited(saveNote(isAutoSave: true));
  }

  Future<void> _restoreNoteFromTrash() async {
    await NoteRepository.instance.restoreNote(_noteId);
    if (!mounted) return;
    setState(() {
      _isNoteInTrash = false;
      _quillController.readOnly = false;
    });
    _hasChanges = true;
    await context.read<NoteProvider>().refreshNotes();
    if (!mounted) return;
    AppSnackBar.showSuccess(
      context,
      message: 'Note restored from Trash',
    );
  }

  Future<void> _deleteNote() async {
    _debounce?.cancel();
    setState(() => _isDeleting = true);
    final deleted = await NoteEditorActions.confirmAndDeleteNote(
      context: context,
      noteId: _noteId,
      isNoteInTrash: _isNoteInTrash,
    );
    if (!deleted && mounted) {
      setState(() => _isDeleting = false);
    }
  }

  void _showAiOptionsSheet() {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (!settings.isAiActive) return;
    final aiService = Provider.of<LocalAiService>(context, listen: false);

    final existingTags = context.read<NoteProvider>().allTags;

    NoteAiOptionsSheet.showOptions(
      context: context,
      quillController: _quillController,
      aiService: aiService,
      settings: settings,
      existingTags: existingTags,
      onTitleSuggested: (newTitle) {
        if (mounted) {
          setState(() {
            _titleController.text = newTitle;
          });
          _onContentChanged();
          saveNote();
        }
      },
      onTagsSuggested: (newTags) {
        if (mounted) {
          setState(() {
            for (final tag in newTags) {
              if (!tags.any((t) => t.toLowerCase() == tag.toLowerCase())) {
                tags.add(tag);
              }
            }
            _updateColorFromTags();
          });
          _onContentChanged();
          saveNote();
        }
      },
      onSummaryGenerated: (summary) {
        if (mounted) {
          setState(() {
            _aiSummary = summary;
          });
          _onContentChanged();
          saveNote();
        }
      },
      onContentModified: () {
        if (mounted) {
          _onContentChanged();
          saveNote();
        }
      },
    );
  }

  Widget _buildSlashMenuOverlay(ThemeData theme, ColorScheme colorScheme) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    return NoteSlashCommandOverlay(
      query: _slashQuery,
      isAiActive: settings.isAiActive,
      isVoiceInputActive: settings.isVoiceInputActive,
      onCommandSelected: _executeSlashCommand,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_lockAuthPassed) {
      return NoteLockedGate(
        onUnlockPressed: _authenticateForLockedNote,
        onBackPressed: () => Navigator.maybePop(context),
      );
    }

    final editorSettings = context.select<
        SettingsProvider,
        ({bool minimalEditorMode, bool isAiActive, bool isVoiceInputActive, String activeVoiceLanguage})>(
      (s) => (
        minimalEditorMode: s.minimalEditorMode,
        isAiActive: s.isAiActive,
        isVoiceInputActive: s.isVoiceInputActive,
        activeVoiceLanguage: s.activeVoiceLanguage,
      ),
    );
    final voiceProvider = context.watch<VoiceDictationProvider>();
    final theme = Theme.of(context);
    final isSystemDefault = color == 0;
    final (noteScheme, backgroundColor, onBackground) =
        NoteEditorCanvas.resolveNoteTheme(theme, color);

    final textColor = onBackground;
    final hintColor = onBackground.withValues(alpha: 0.6);
    final isKeyboardOpen = _isKeyboardOpen;
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final plainText = _quillController.document.toPlainText().trim();
    final wordCount = plainText.isEmpty
        ? 0
        : plainText.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final lastEditedAt = _lastSavedNote?.dateModified ?? widget.note?.dateModified;

    final isIos = defaultTargetPlatform == TargetPlatform.iOS;

    return PopScope(
      canPop: _isDeleting || isIos,
      onPopInvokedWithResult: (didPop, result) async {
        if (_isPopping || _isDeleting) return;
        if (didPop) {
          _isPopping = true;
          _debounce?.cancel();
          final noteProvider = widget.refreshOnPop && context.mounted
              ? context.read<NoteProvider>()
              : null;
          if (!_isNoteInTrash) {
            unawaited(
              saveNote(isAutoSave: false).then((_) async {
                if (noteProvider != null) {
                  await noteProvider.refreshNotes();
                }
                await WidgetHelper.updateTodoWidgetData();
              }),
            );
          } else {
            unawaited(WidgetHelper.updateTodoWidgetData());
          }
          return;
        }
        _isPopping = true;
        try {
          _debounce?.cancel();
          if (!_isNoteInTrash) {
            await saveNote(isAutoSave: false);
          }
          if (widget.refreshOnPop && context.mounted) {
            await context.read<NoteProvider>().refreshNotes();
          }
        } catch (e) {
          debugPrint('Error saving note on pop: $e');
        } finally {
          unawaited(WidgetHelper.updateTodoWidgetData());
          if (context.mounted) Navigator.pop(context, _hasChanges);
        }
      },
      child: Scaffold(
        // The AnimatedContainer below owns the color so switching note
        // colors eases instead of snapping.
        backgroundColor: Colors.transparent,
        body: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : AppLayout.animShort,
          curve: AppLayout.curveStrongEaseOut,
          color: backgroundColor,
            child: SafeArea(
              bottom: false,
              child: Stack(
                children: [
                  Column(
                    children: [
                      // Top Bar
                      TextFieldTapRegion(
                        child: NoteEditorTopBar(
                        isSearching: _isSearching,
                        searchController: _searchController,
                        searchFocusNode: _searchFocusNode,
                        isCaseSensitive: _isCaseSensitive,
                        searchOffsets: _searchOffsets,
                        currentSearchIndex: _currentSearchIndex,
                        onCloseSearch: _closeSearch,
                        onSearchChanged: _performSearch,
                        onSearchSubmitted: (_) => _nextSearchMatch(),
                        onToggleCaseSensitive: _toggleCaseSensitive,
                        onPreviousSearchMatch: _previousSearchMatch,
                        onNextSearchMatch: _nextSearchMatch,
                        onBackPressed: () => Navigator.maybePop(context),
                        textColor: textColor,
                        quillController: _quillController,
                        onTagPicker: _showTagPicker,
                        reminderAt: _reminderAt,
                        isNoteLocked: _isNoteLocked,
                        isNoteInTrash: _isNoteInTrash,
                        isPinned: isPinned,
                        isArchived: isArchived,
                        minimalEditorMode: editorSettings.minimalEditorMode,
                        onMenuSelected: (value) =>
                            NoteEditorActions.handleTopBarMenuSelection(
                          value: value,
                          onTogglePin: _togglePin,
                          onPickColor: _pickColor,
                          onInsertWikiLink: () => NoteEditorActions.showWikiLinkPicker(
                            context,
                            quillController: _quillController,
                            currentNoteId: _noteId,
                          ),
                          onShowVersions: _showVersions,
                          onSaveAsTemplate: () => NoteEditorActions.promptSaveAsTemplate(
                            context,
                            initialTitle: _titleController.text.trim(),
                            quillController: _quillController,
                            folder: _folder,
                            color: color,
                          ),
                          onToggleArchive: _toggleArchive,
                          onPickReminder: _pickReminder,
                          onClearReminder: _clearReminder,
                          onPickFolder: _pickFolder,
                          onShowDetails: _showNoteDetailsSheet,
                          onShowShare: _showShareExportSheet,
                          onToggleLock: _toggleNoteLock,
                          onShowTableDialog: _showTableInsertionDialog,
                          onDeleteNote: _deleteNote,
                          onStartSearch: () {
                            setState(() => _isSearching = true);
                            _searchFocusNode.requestFocus();
                          },
                        ),
                        ),
                      ),
                      if (_isSearching && !_isNoteInTrash)
                        NoteEditorActions.buildFindReplaceBar(
                          context,
                          replaceController: _replaceController,
                          hasMatches: _searchOffsets.isNotEmpty,
                          onReplaceOne: _replaceCurrentMatch,
                          onReplaceAll: _replaceAllMatches,
                        ),
                      // Trash Warning Banner
                      if (_isNoteInTrash)
                        NoteEditorActions.buildTrashWarningBanner(
                          context: context,
                          onRestore: _restoreNoteFromTrash,
                        ),
                      // Editor Area
                      Expanded(
                        child: NoteEditorCanvas(
                          scrollController: _scrollController,
                          focusNode: _focusNode,
                          quillController: _quillController,
                          titleController: _titleController,
                          isNoteInTrash: _isNoteInTrash,
                          textColor: textColor,
                          hintColor: hintColor,
                          noteScheme: noteScheme,
                          reminderAt: _reminderAt,
                          isNoteLocked: _isNoteLocked,
                          isCustomFolder: _isCustomFolder,
                          folder: _folder,
                          tags: tags,
                          tagColors: _tagColors,
                          completedItems: _completedItems,
                          isCompletedCollapsed: _isCompletedCollapsed,
                          isEditingTableCell: _isEditingTableCell,
                          noteUrls: _noteUrls,
                          isKeyboardOpen: isKeyboardOpen,
                          wordCount: wordCount,
                          lastEditedAt: lastEditedAt,
                          onPickReminder: _pickReminder,
                          onClearReminder: _clearReminder,
                          onPickFolder: _pickFolder,
                          onDeleteTag: (tag) {
                            if (_isNoteInTrash) return;
                            setState(() {
                              tags.remove(tag);
                              _updateColorFromTags();
                            });
                            saveNote(isAutoSave: true);
                          },
                          onToggleCompletedCollapse: () {
                            setState(() {
                              _isCompletedCollapsed = !_isCompletedCollapsed;
                            });
                          },
                          onUncheckAllCompleted: () {
                            if (!context.mounted) return;
                            final itemsToRestore =
                                List<String>.from(_completedItems);
                            setState(() => _completedItems.clear());
                            NoteEditorActions.restoreChecklistItemsToEditor(
                              quillController: _quillController,
                              itemsToRestore: itemsToRestore,
                              setUpdatingProgrammatically: (v) =>
                                  _isUpdatingProgrammatically = v,
                              onSave: saveNote,
                              onComplete: () {
                                if (mounted) setState(() {});
                              },
                            );
                          },
                          onDeleteAllCompleted: () async {
                            if (!context.mounted) return;
                            final confirm = await NoteEditorCanvas
                                .confirmDeleteAllCompleted(
                              context,
                              _completedItems.length,
                            );
                            if (confirm) {
                              _completedItems.clear();
                              await saveNote();
                              if (context.mounted) setState(() {});
                            }
                          },
                          onRestoreCompletedItem: (item) {
                            setState(() => _completedItems.remove(item));
                            NoteEditorActions.restoreChecklistItemsToEditor(
                              quillController: _quillController,
                              itemsToRestore: [item],
                              setUpdatingProgrammatically: (v) =>
                                  _isUpdatingProgrammatically = v,
                              onSave: saveNote,
                              onComplete: () {
                                if (mounted) setState(() {});
                              },
                            );
                          },
                          onDeleteCompletedItem: (item) async {
                            _completedItems.remove(item);
                            await saveNote();
                            if (context.mounted) setState(() {});
                          },
                          onTableCellFocusChanged: (isFocused) {
                            setState(() {
                              _isEditingTableCell = isFocused;
                            });
                          },
                          onSelectAllText: _selectAllText,
                          onOpenStoryCardSelected: () =>
                              _openStoryCardStudio(selectedOnly: true),
                          onDismissUrl: (url) {
                            setState(() {
                              _dismissedUrls.add(url);
                              _noteUrls.remove(url);
                            });
                          },
                        ),
                      ),
                      // Slash Commands Overlay Card
                      if (_showSlashMenu && !_isImageSelected && !_isNoteInTrash)
                        _buildSlashMenuOverlay(theme, noteScheme),

                      // AI Summary Panel (docked cleanly above bottom bar to prevent overlap)
                      if (_aiSummary != null)
                        TextFieldTapRegion(
                          child: NoteAiSummaryPanel(
                            summary: _aiSummary!,
                            noteScheme: noteScheme,
                            onClose: () => setState(() => _aiSummary = null),
                            onCopy: () => NoteEditorActions.copyAiSummary(
                              context,
                              _aiSummary!,
                            ),
                            onAppend: () {
                              NoteEditorActions.appendAiSummary(
                                _quillController,
                                _aiSummary!,
                              );
                              _onContentChanged();
                              setState(() => _aiSummary = null);
                            },
                          ),
                        ),

                      // Live Offline Voice Dictation Bar
                      if (!_isNoteInTrash && voiceProvider.isDictating)
                        TextFieldTapRegion(
                          child: AnimatedSwitcher(
                            duration: reduceMotion ? Duration.zero : AppLayout.animShort,
                            child: VoiceDictationBar(
                              key: const ValueKey('note_editor_voice_dictation_bar'),
                              status: voiceProvider.status,
                              audioLevel: voiceProvider.audioLevel,
                              transcript: voiceProvider.fullText,
                              activeLanguage: voiceProvider.detectedLanguage ??
                                  editorSettings.activeVoiceLanguage,
                              installedLanguages: voiceProvider.installedLanguages(
                                context.read<SettingsProvider>(),
                              ),
                              onSelectLanguage: (code) async {
                                await context
                                    .read<SettingsProvider>()
                                    .setActiveVoiceLanguage(code);
                              },
                              onCancel: () => voiceProvider.cancelDictation(),
                              onDone: _finishAndInsertVoiceTranscript,
                            ),
                          ),
                        ),

                      // Note Editor Bottom Bar (Formatting sub-tier + Main Pill Toolbar)
                      if (!_isNoteInTrash)
                        TextFieldTapRegion(
                          child: NoteEditorBottomBar(
                        quillController: _quillController,
                        showFormattingBar: _showFormattingBar,
                        isImageSelected: _isImageSelected,
                        isSystemDefault: isSystemDefault,
                        color: color,
                        textColor: textColor,
                        noteScheme: noteScheme,
                        isKeyboardOpen: isKeyboardOpen,
                        isAiActive: editorSettings.isAiActive,
                        isVoiceInputActive: editorSettings.isVoiceInputActive,
                        isDictating: voiceProvider.isDictating,
                        minimalEditorMode: editorSettings.minimalEditorMode,
                        onToggleFormattingBar: () {
                          setState(() {
                            _isFormattingBarPinnedManually = !_isFormattingBarPinnedManually;
                            _showFormattingBar = _isFormattingBarPinnedManually;
                          });
                        },
                        onNudgeLeft: _nudgeSelectionLeft,
                        onNudgeRight: _nudgeSelectionRight,
                        onNudgeUp: _nudgeSelectionUp,
                        onNudgeDown: _nudgeSelectionDown,
                        onShowAiOptions: _showAiOptionsSheet,
                        onToggleVoiceDictation: _toggleVoiceDictation,
                        onInsertTable: _showTableInsertionDialog,
                        onShowImageOptions: _showImageOptions,
                        onHideKeyboard: () {
                          FocusScope.of(context).unfocus();
                        },
                        onClearEmbedSelection: () {
                          final len = _quillController.document.length;
                          final nextOffset = (_quillController.selection.extentOffset + 1)
                              .clamp(0, len > 0 ? len - 1 : 0);
                          _quillController.updateSelection(
                            TextSelection.collapsed(offset: nextOffset),
                            ChangeSource.local,
                          );
                          _focusNode.requestFocus();
                        },
                      ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
  }
}

