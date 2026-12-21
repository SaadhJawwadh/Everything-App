import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';

import '../../../../core/theme/app_layout.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/services/ocr_service.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/app_snack_bar.dart';
import '../../../../utils/rich_text_utils.dart';
import '../../../../core/routes/app_router.dart';

/// Custom embed builder rendering rounded, full-width responsive images
/// with full-screen zoom and long-press contextual actions.
class RoundedImageEmbedBuilder extends EmbedBuilder {
  const RoundedImageEmbedBuilder();

  @override
  String get key => BlockEmbed.imageType;

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final node = embedContext.node;
    final controller = embedContext.controller;

    final imageUrl = node.value.data;
    final isUrl = imageUrl.startsWith('http');
    final file = isUrl ? null : File(imageUrl);

    Widget imageWidget = isUrl
        ? Image.network(
            imageUrl,
            semanticLabel: 'Attached note image',
            cacheWidth: 1080,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => Container(
              height: 160,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: const Center(
                child: Icon(Icons.broken_image_outlined, size: 36),
              ),
            ),
          )
        : Image.file(
            file!,
            semanticLabel: 'Attached note image',
            cacheWidth: 1080,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => Container(
              height: 160,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: const Center(
                child: Icon(Icons.broken_image_outlined, size: 36),
              ),
            ),
          );

    return GestureDetector(
      onTap: () {
        // View Full Image
        AppRouter.push(context, _FullScreenImageViewer(
              imageProvider: isUrl
                  ? NetworkImage(imageUrl)
                  : FileImage(file!) as ImageProvider,
            ));
      },
      onLongPress: () {
        if (!embedContext.readOnly) {
          AppHaptics.mediumImpact();
          if (context.mounted) {
            _showImageActions(context, controller, node, imageUrl, isUrl, file);
          }
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        width: double.infinity,
        constraints: const BoxConstraints(maxHeight: 280),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppLayout.radiusL),
          child: imageWidget,
        ),
      ),
    );
  }

  void _showImageActions(
      BuildContext context,
      QuillController controller,
      Embed node,
      String imageUrl,
      bool isUrl,
      File? file) {
    AppBottomSheet.show(
      context: context,
      title: 'Image Options',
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
                leading: const Icon(Icons.fullscreen),
                title: const Text('View Full Image'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppLayout.radiusM),
                ),
                onTap: () {
                  Navigator.pop(context);
                  AppRouter.push(context, _FullScreenImageViewer(
                        imageProvider: isUrl
                            ? NetworkImage(imageUrl)
                            : FileImage(file!) as ImageProvider,
                      ));
                },
              ),
              if (!isUrl && file != null)
                ListTile(
                  leading: const Icon(Icons.document_scanner_outlined),
                  title: const Text('Extract Text (OCR)'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppLayout.radiusM),
                  ),
                  onTap: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final emptySnack = AppSnackBar.build(
                      context,
                      message: 'No readable text found in image',
                      type: SnackBarType.warning,
                    );
                    final offset = node.documentOffset + 1;
                    Navigator.pop(context);
                    final extracted = await OcrService.extractTextFromImage(file.path);
                    if (extracted == null || extracted.isEmpty) {
                      messenger
                        ..clearSnackBars()
                        ..showSnackBar(emptySnack);
                      return;
                    }
                    final insertPos = offset.clamp(0, controller.document.length);
                    controller.replaceText(insertPos, 0, '\n$extracted\n', null);
                  },
                ),
              ListTile(
                leading: Icon(Icons.delete_outline,
                    color: Theme.of(context).colorScheme.error),
                title: Text('Remove Image',
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppLayout.radiusM),
                ),
                onTap: () {
                  final offset = node.documentOffset;
                  controller.replaceText(offset, 1, '', null);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FullScreenImageViewer extends StatelessWidget {
  final ImageProvider imageProvider;
  const _FullScreenImageViewer({required this.imageProvider});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: InteractiveViewer(
        child: Center(
          child: Image(
            image: ResizeImage(imageProvider, width: 1920),
            errorBuilder: (context, error, stackTrace) => const Center(
              child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
            ),
          ),
        ),
      ),
    );
  }
}

/// Notification dispatched when an embedded table cell gains or loses focus.
class TableCellFocusNotification extends Notification {
  final bool isFocused;
  const TableCellFocusNotification(this.isFocused);
}

/// Custom embed builder rendering an interactive, editable table in Quill.
class TableEmbedBuilder extends EmbedBuilder {
  const TableEmbedBuilder();

  @override
  String get key => TableBlockEmbed.tableType;

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final node = embedContext.node;
    final controller = embedContext.controller;
    final readOnly = embedContext.readOnly;

    return TableWidget(
      node: node,
      rawData: node.value.data,
      controller: controller,
      readOnly: readOnly,
    );
  }
}

/// Interactive table widget inside the Quill editor allowing dynamic
/// cell editing, row/column addition, and debounced delta updates.
class TableWidget extends StatefulWidget {
  final Embed node;
  final String rawData;
  final QuillController controller;
  final bool readOnly;

  const TableWidget({
    super.key,
    required this.node,
    required this.rawData,
    required this.controller,
    required this.readOnly,
  });

  @override
  State<TableWidget> createState() => _TableWidgetState();
}

class _TableWidgetState extends State<TableWidget> {
  List<List<String>> _cells = [];
  List<List<TextEditingController>> _controllers = [];
  List<List<FocusNode>> _focusNodes = [];
  Timer? _debounce;

  static String _cleanText(String text) {
    return text
        .replaceAll('\uFFFC', '')
        .replaceAll('\uFFFD', '')
        .replaceAll('\uFEFF', '');
  }

  @override
  void initState() {
    super.initState();
    _parseData();
  }

  void _parseData() {
    try {
      final List<dynamic> outer = jsonDecode(widget.rawData);
      final parsed = outer
          .whereType<List>()
          .map((r) => r.map((c) => _cleanText(c.toString())).toList())
          .toList();
      if (parsed.isEmpty || parsed.first.isEmpty) {
        _cells = [
          ['Header 1', 'Header 2'],
          ['Cell 1', 'Cell 2']
        ];
      } else {
        _cells = parsed;
      }
    } catch (e) {
      _cells = [
        ['Header 1', 'Header 2'],
        ['Cell 1', 'Cell 2']
      ];
    }
    _initControllers();
  }

  void _initControllers() {
    for (final row in _controllers) {
      for (final controller in row) {
        controller.dispose();
      }
    }
    for (final row in _focusNodes) {
      for (final node in row) {
        node.dispose();
      }
    }
    _controllers = _cells
        .map((row) => row
            .map((cellText) => TextEditingController(text: _cleanText(cellText)))
            .toList())
        .toList();
    _focusNodes = _cells
        .map((row) => row.map((_) {
              final node = FocusNode();
              node.addListener(() {
                if (!mounted) return;
                if (node.hasFocus) {
                  const TableCellFocusNotification(true).dispatch(context);
                } else {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    final anyFocused =
                        _focusNodes.any((r) => r.any((n) => n.hasFocus));
                    if (!anyFocused) {
                      const TableCellFocusNotification(false)
                          .dispatch(context);
                    }
                  });
                }
              });
              return node;
            }).toList())
        .toList();
  }

  @override
  void didUpdateWidget(covariant TableWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rawData != widget.rawData) {
      try {
        final List<dynamic> outer = jsonDecode(widget.rawData);
        final newCells = outer
            .whereType<List>()
            .map((r) => r.map((c) => _cleanText(c.toString())).toList())
            .toList();
        if (newCells.isNotEmpty &&
            newCells.first.isNotEmpty &&
            !_areCellsEqual(_cells, newCells)) {
          _cells = newCells;
          _initControllers();
        }
      } catch (_) {}
    }
  }

  bool _areCellsEqual(List<List<String>> a, List<List<String>> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].length != b[i].length) return false;
      for (int j = 0; j < a[i].length; j++) {
        if (a[i][j] != b[i][j]) return false;
      }
    }
    return true;
  }

  @override
  void dispose() {
    if (_debounce?.isActive ?? false) {
      _debounce?.cancel();
      _commitCellsToController();
    } else {
      _debounce?.cancel();
    }
    for (final row in _controllers) {
      for (final controller in row) {
        controller.dispose();
      }
    }
    for (final row in _focusNodes) {
      for (final node in row) {
        node.dispose();
      }
    }
    super.dispose();
  }

  void _onCellChanged(int rowIndex, int colIndex, String text) {
    final cleaned = _cleanText(text);
    if (cleaned != text) {
      final controller = _controllers[rowIndex][colIndex];
      final currentSelection = controller.selection;
      final newOffset =
          currentSelection.baseOffset.clamp(0, cleaned.length);
      controller.value = TextEditingValue(
        text: cleaned,
        selection: TextSelection.collapsed(offset: newOffset),
      );
    }
    _cells[rowIndex][colIndex] = cleaned;
    _triggerSave();
  }

  void _commitCellsToController() {
    if (_cells.isEmpty || _cells.first.isEmpty) return;
    final cleanCells = _cells
        .map((r) => r.map((c) => _cleanText(c)).toList())
        .toList();
    final jsonStr = jsonEncode(cleanCells);
    final offset = widget.node.documentOffset;
    if (offset < 0 || offset >= widget.controller.document.length) return;
    widget.controller.replaceText(
      offset,
      1,
      TableBlockEmbed(jsonStr),
      null,
    );
  }

  void _triggerSave() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _commitCellsToController();
    });
  }

  void _addRow() {
    if (_cells.isEmpty || _cells.first.isEmpty) return;
    setState(() {
      final colCount = _cells[0].length;
      _cells.add(List.generate(colCount, (_) => 'Cell'));
      _initControllers();
    });
    _triggerSave();
  }

  void _removeRow() {
    if (_cells.length <= 1) return;
    setState(() {
      _cells.removeLast();
      _initControllers();
    });
    _triggerSave();
  }

  void _addColumn() {
    if (_cells.isEmpty) return;
    setState(() {
      for (int i = 0; i < _cells.length; i++) {
        _cells[i].add(i == 0 ? 'Header ${_cells[i].length + 1}' : 'Cell');
      }
      _initControllers();
    });
    _triggerSave();
  }

  void _removeColumn() {
    if (_cells.isEmpty || _cells[0].length <= 1) return;
    setState(() {
      for (int i = 0; i < _cells.length; i++) {
        _cells[i].removeLast();
      }
      _initControllers();
    });
    _triggerSave();
  }

  void _deleteTable() {
    _debounce?.cancel();
    final offset = widget.node.documentOffset;
    if (offset < 0 || offset >= widget.controller.document.length) return;
    widget.controller.replaceText(
      offset,
      1,
      '',
      TextSelection.collapsed(offset: offset),
    );
  }

  Widget _buildTableStructureActionIcon({
    required IconData structureIcon,
    required IconData actionIcon,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(structureIcon, size: 20),
        PositionedDirectional(
          end: -5,
          bottom: -5,
          child: Icon(actionIcon, size: 12),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = theme.colorScheme.outlineVariant.withValues(alpha: 0.5);

    return TextFieldTapRegion(
      onTapOutside: (event) {
        for (final row in _focusNodes) {
          for (final node in row) {
            if (node.hasFocus) {
              node.unfocus();
            }
          }
        }
      },
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppLayout.radiusM),
                border: Border.all(color: borderColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  border: TableBorder.symmetric(
                    inside: BorderSide(color: borderColor),
                  ),
                  children: List.generate(_cells.length, (rIndex) {
                    final isHeader = rIndex == 0;
                    return TableRow(
                      decoration: BoxDecoration(
                        color: isHeader
                            ? theme.colorScheme.surfaceContainerHigh
                            : (rIndex % 2 == 1
                                ? theme.colorScheme.surface
                                : theme.colorScheme.surfaceContainerLowest),
                      ),
                      children: List.generate(_cells[rIndex].length, (cIndex) {
                        return TableCell(
                          verticalAlignment: TableCellVerticalAlignment.middle,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 100, maxWidth: 240),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              child: TextField(
                                controller: _controllers[rIndex][cIndex],
                                focusNode: _focusNodes[rIndex][cIndex],
                                readOnly: widget.readOnly,
                                style: TextStyle(
                                  color: theme.colorScheme.onSurface,
                                  fontSize: 13,
                                  fontWeight: isHeader ? FontWeight.w600 : FontWeight.normal,
                                ),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  fillColor: Colors.transparent,
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                                ),
                                onChanged: (text) => _onCellChanged(rIndex, cIndex, text),
                              ),
                            ),
                          ),
                        );
                      }),
                    );
                  }),
                ),
              ),
            ),
            if (!widget.readOnly)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppLayout.radiusL),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: _buildTableStructureActionIcon(
                              structureIcon: Icons.table_rows_outlined,
                              actionIcon: Icons.add_rounded,
                            ),
                            tooltip: 'Add Row',
                            onPressed: _cells.length < 20 ? _addRow : null,
                          ),
                          IconButton(
                            icon: _buildTableStructureActionIcon(
                              structureIcon: Icons.table_rows_outlined,
                              actionIcon: Icons.remove_rounded,
                            ),
                            tooltip: 'Remove Row',
                            onPressed: _cells.length > 1 ? _removeRow : null,
                          ),
                          const SizedBox(width: AppLayout.spaceS),
                          IconButton(
                            icon: _buildTableStructureActionIcon(
                              structureIcon: Icons.view_column_outlined,
                              actionIcon: Icons.add_rounded,
                            ),
                            tooltip: 'Add Column',
                            onPressed: _cells.isNotEmpty && _cells[0].length < 10 ? _addColumn : null,
                          ),
                          IconButton(
                            icon: _buildTableStructureActionIcon(
                              structureIcon: Icons.view_column_outlined,
                              actionIcon: Icons.remove_rounded,
                            ),
                            tooltip: 'Remove Column',
                            onPressed: _cells.isNotEmpty && _cells[0].length > 1 ? _removeColumn : null,
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: theme.colorScheme.error,
                            ),
                            tooltip: 'Delete Table',
                            onPressed: _deleteTable,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
