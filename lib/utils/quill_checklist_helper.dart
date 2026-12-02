import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';

class QuillChecklistHelper {
  /// Returns a list of all Line nodes in the document.
  static List<Line> getDocumentLines(Document doc) {
    final lines = <Line>[];
    for (final child in doc.root.children) {
      if (child is Line) {
        lines.add(child);
      } else if (child is Block) {
        for (final subChild in child.children) {
          if (subChild is Line) {
            lines.add(subChild);
          }
        }
      }
    }
    return lines;
  }

  /// Returns statistics about the checklists in the document.
  static ChecklistStats getChecklistStats(Document doc) {
    int checked = 0;
    int unchecked = 0;
    for (final line in getDocumentLines(doc)) {
      final listAttr = line.style.attributes['list']?.value;
      if (listAttr == 'checked') {
        checked++;
      } else if (listAttr == 'unchecked') {
        unchecked++;
      }
    }
    return ChecklistStats(
      totalCount: checked + unchecked,
      checkedCount: checked,
      uncheckedCount: unchecked,
    );
  }

  /// Extracts all completed (checked) checklist items from the controller's document,
  /// removes them from the document, and returns their text contents.
  static List<String> extractAndRemoveCheckedLines(QuillController controller) {
    final doc = controller.document;
    final lines = getDocumentLines(doc);

    // Check if there are any checked checklist lines
    final hasChecked = lines.any((l) => l.style.attributes['list']?.value == 'checked');
    if (!hasChecked) return [];

    final extracted = <String>[];
    final originalDelta = doc.toDelta();
    final plainText = doc.toPlainText();
    var remainingDelta = Delta();

    for (final line in lines) {
      final start = line.documentOffset;
      final len = line.length;
      final isChecked = line.style.attributes['list']?.value == 'checked';

      if (isChecked) {
        String text = '';
        if (start < plainText.length) {
          final end = (start + len).clamp(0, plainText.length);
          text = plainText.substring(start, end).replaceAll('\n', '').trim();
        }
        if (text.isNotEmpty) {
          extracted.add(text);
        }
      } else {
        // Retain this line exactly in remainingDelta
        final lineDelta = originalDelta.slice(start, start + len);
        remainingDelta = remainingDelta.concat(lineDelta);
      }
    }

    // Quill documents must never be empty and must always terminate with '\n'
    if (remainingDelta.isEmpty) {
      remainingDelta = Delta()..insert('\n');
    } else {
      final lastOp = remainingDelta.last;
      if (lastOp.data is! String || !(lastOp.data as String).endsWith('\n')) {
        remainingDelta.insert('\n');
      }
    }

    // Atomically compose the diff between original and remaining delta
    final diff = originalDelta.diff(remainingDelta);
    final sel = controller.selection;
    controller.compose(diff, sel, ChangeSource.local);

    // Clamp selection offset so it never exceeds doc.length - 1
    final maxOffset = (controller.document.length - 1).clamp(0, double.infinity).toInt();
    if (controller.selection.baseOffset > maxOffset || controller.selection.extentOffset > maxOffset) {
      controller.updateSelection(
        TextSelection.collapsed(offset: maxOffset),
        ChangeSource.local,
      );
    }

    return extracted;
  }

  /// Preserves any trailing block attributes on the previous final line when inserting below it.
  static void _preserveTrailingNewlineAttributes(
    Document doc,
    List<Line> previousLines,
    int insertPos,
  ) {
    if (previousLines.isEmpty) return;
    final lastLine = previousLines.last;
    if (lastLine.length <= 1 || lastLine.style.attributes.isEmpty) return;
    for (final attr in lastLine.style.attributes.values) {
      if (attr.scope == AttributeScope.block && insertPos < doc.length) {
        doc.format(insertPos, 1, attr);
      }
    }
  }

  /// Restores a text string back into the controller document as an unchecked checklist item.
  static void restoreUncheckedItem(QuillController controller, String text) {
    final doc = controller.document;
    final plainText = doc.toPlainText();
    final isDocEmpty = plainText.trim().isEmpty;
    if (isDocEmpty) {
      // Document is completely blank: insert text directly at 0
      doc.insert(0, text);
      final lineEndPos = text.length;
      if (lineEndPos < doc.length) {
        doc.format(lineEndPos, 1, Attribute.unchecked);
      }
      final clearStrike = Attribute.clone(Attribute.strikeThrough, null);
      if (text.isNotEmpty) {
        doc.format(0, text.length, clearStrike);
      }
      controller.updateSelection(
        TextSelection.collapsed(offset: text.length.clamp(0, doc.length - 1)),
        ChangeSource.local,
      );
      return;
    }

    final previousLines = getDocumentLines(doc);
    int lastNewlinePos = plainText.lastIndexOf('\n');
    if (lastNewlinePos <= 0) {
      lastNewlinePos = plainText.length > 1 ? plainText.length - 1 : 0;
    }
    if (lastNewlinePos > 0 && plainText[lastNewlinePos - 1] == '\n') {
      lastNewlinePos--;
    }

    // 1. Insert leading newline + item text
    doc.insert(lastNewlinePos, '\n$text');
    _preserveTrailingNewlineAttributes(doc, previousLines, lastNewlinePos);

    // 2. Format line-ending newline with Attribute.unchecked (block attribute)
    final lineEndPos = lastNewlinePos + 1 + text.length;
    if (lineEndPos < doc.length) {
      doc.format(lineEndPos, 1, Attribute.unchecked);
    }

    // 3. Clear strikethrough from text characters (inline attribute) if present
    final clearStrike = Attribute.clone(Attribute.strikeThrough, null);
    if (text.isNotEmpty) {
      doc.format(lastNewlinePos + 1, text.length, clearStrike);
    }

    // 4. Safely update selection to avoid stale node cursor exceptions
    controller.updateSelection(
      TextSelection.collapsed(offset: (lastNewlinePos + 1 + text.length).clamp(0, doc.length - 1)),
      ChangeSource.local,
    );
  }

  /// Extracts structured checklist items with line indices and completion states.
  static List<ChecklistItemData> extractChecklistData(Document doc) {
    final items = <ChecklistItemData>[];
    final lines = getDocumentLines(doc);
    final plainText = doc.toPlainText();

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final listAttr = line.style.attributes['list']?.value;
      if (listAttr == 'checked' || listAttr == 'unchecked') {
        final start = line.documentOffset;
        final len = line.length;
        String text = '';
        if (start < plainText.length) {
          final end = (start + len).clamp(0, plainText.length);
          text = plainText.substring(start, end).replaceAll('\n', '').trim();
        }
        if (text.isNotEmpty) {
          items.add(ChecklistItemData(
            lineIndex: i,
            text: text,
            isDone: listAttr == 'checked',
            documentOffset: start,
          ));
        }
      }
    }
    return items;
  }

  /// Toggles a checklist line at [lineIndex] (or by matching [expectedText]) in [doc] to [isDone].
  static bool toggleChecklistLine(Document doc, int lineIndex, bool isDone, {String? expectedText}) {
    final lines = getDocumentLines(doc);
    final plainText = doc.toPlainText();

    // 1. Try direct lineIndex match if it's a valid checklist line
    if (lineIndex >= 0 && lineIndex < lines.length) {
      final line = lines[lineIndex];
      final listAttr = line.style.attributes['list']?.value;
      if (listAttr == 'checked' || listAttr == 'unchecked') {
        if (expectedText == null || expectedText.trim().isEmpty) {
          return _applyToggle(doc, line, isDone);
        }
        final start = line.documentOffset;
        final end = (start + line.length).clamp(0, plainText.length);
        final lineStr = plainText.substring(start, end).replaceAll('\n', '').trim();
        if (lineStr == expectedText.trim()) {
          return _applyToggle(doc, line, isDone);
        }
      }
    }

    // 2. Fallback: Search for checklist line by matching expectedText
    if (expectedText != null && expectedText.trim().isNotEmpty) {
      final target = expectedText.trim();
      for (final line in lines) {
        final listAttr = line.style.attributes['list']?.value;
        if (listAttr == 'checked' || listAttr == 'unchecked') {
          final start = line.documentOffset;
          final end = (start + line.length).clamp(0, plainText.length);
          final lineStr = plainText.substring(start, end).replaceAll('\n', '').trim();
          if (lineStr == target) {
            return _applyToggle(doc, line, isDone);
          }
        }
      }
    }

    // 3. Fallback to direct lineIndex if expectedText was not found
    if (lineIndex >= 0 && lineIndex < lines.length) {
      final line = lines[lineIndex];
      final listAttr = line.style.attributes['list']?.value;
      if (listAttr == 'checked' || listAttr == 'unchecked') {
        return _applyToggle(doc, line, isDone);
      }
    }

    return false;
  }

  static bool _applyToggle(Document doc, Line line, bool isDone) {
    final targetAttr = isDone ? Attribute.checked : Attribute.unchecked;
    doc.format(line.documentOffset, 0, targetAttr);

    final clearStrike = isDone
        ? Attribute.strikeThrough
        : Attribute.clone(Attribute.strikeThrough, null);
    final textLen = (line.length - 1).clamp(0, double.infinity).toInt();
    if (textLen > 0) {
      doc.format(line.documentOffset, textLen, clearStrike);
    }
    return true;
  }

  /// Appends a new unchecked checklist item to the end of [doc].
  static void appendChecklistItem(Document doc, String text) {
    final plainText = doc.toPlainText();
    final isDocEmpty = plainText.trim().isEmpty;
    if (isDocEmpty) {
      doc.insert(0, '$text\n');
      doc.format(text.length, 1, Attribute.unchecked);
      return;
    }

    final previousLines = getDocumentLines(doc);
    int insertPos = plainText.length;
    if (plainText.endsWith('\n')) {
      insertPos = plainText.length - 1;
    }
    doc.insert(insertPos, '\n$text');
    _preserveTrailingNewlineAttributes(doc, previousLines, insertPos);
    final lineEndPos = insertPos + 1 + text.length;
    if (lineEndPos < doc.length) {
      doc.format(lineEndPos, 1, Attribute.unchecked);
    }
  }

  /// Reorders the checklist lines in [doc] according to [newOrderIndices].
  /// [newOrderIndices] maps the destination position to the original checklist index.
  static void reorderChecklistLines(Document doc, List<int> newOrderIndices) {
    final lines = getDocumentLines(doc);
    final originalDelta = doc.toDelta();

    final checklistLineIndices = <int>[];
    for (int i = 0; i < lines.length; i++) {
      final listAttr = lines[i].style.attributes['list']?.value;
      if (listAttr == 'checked' || listAttr == 'unchecked') {
        checklistLineIndices.add(i);
      }
    }

    if (checklistLineIndices.length <= 1 || newOrderIndices.length != checklistLineIndices.length) {
      return;
    }

    final checklistSlices = <Delta>[];
    for (final lineIdx in checklistLineIndices) {
      final line = lines[lineIdx];
      checklistSlices.add(originalDelta.slice(line.documentOffset, line.documentOffset + line.length));
    }

    final reorderedSlices = <Delta>[];
    for (final origIdx in newOrderIndices) {
      reorderedSlices.add(checklistSlices[origIdx]);
    }

    var newDelta = Delta();
    int checklistCounter = 0;
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (checklistLineIndices.contains(i)) {
        newDelta = newDelta.concat(reorderedSlices[checklistCounter]);
        checklistCounter++;
      } else {
        newDelta = newDelta.concat(originalDelta.slice(line.documentOffset, line.documentOffset + line.length));
      }
    }

    if (newDelta.isEmpty) {
      newDelta.insert('\n');
    } else {
      final lastOp = newDelta.last;
      if (lastOp.data is! String || !(lastOp.data as String).endsWith('\n')) {
        newDelta.insert('\n');
      }
    }

    final diff = originalDelta.diff(newDelta);
    doc.compose(diff, ChangeSource.local);
  }
}

class ChecklistItemData {
  final int lineIndex;
  final String text;
  final bool isDone;
  final int documentOffset;

  const ChecklistItemData({
    required this.lineIndex,
    required this.text,
    required this.isDone,
    required this.documentOffset,
  });

  Map<String, dynamic> toJson() => {
    'lineIndex': lineIndex,
    'text': text,
    'isDone': isDone,
    'documentOffset': documentOffset,
  };

  factory ChecklistItemData.fromJson(Map<String, dynamic> json) => ChecklistItemData(
    lineIndex: json['lineIndex'] as int? ?? 0,
    text: json['text'] as String? ?? '',
    isDone: json['isDone'] as bool? ?? false,
    documentOffset: json['documentOffset'] as int? ?? 0,
  );
}

class ChecklistStats {
  final int totalCount;
  final int checkedCount;
  final int uncheckedCount;

  const ChecklistStats({
    required this.totalCount,
    required this.checkedCount,
    required this.uncheckedCount,
  });

  double get completionPercentage =>
      totalCount == 0 ? 0.0 : (checkedCount / totalCount);

  int get completionPercentInt => (completionPercentage * 100).round();
}
