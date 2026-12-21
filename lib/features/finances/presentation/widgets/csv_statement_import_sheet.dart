import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/expressive_shape_morph_indicator.dart';
import '../../../../data/category_constants.dart';
import '../../../../data/transaction_category.dart';
import '../../../../data/transaction_model.dart';
import '../../../../screens/app_lock_screen.dart';
import '../../data/transaction_repository.dart';

class CsvParsedTable {
  final List<String> headers;
  final List<List<String>> rows;

  const CsvParsedTable({required this.headers, required this.rows});
}

class CsvStatementParser {
  CsvStatementParser._();

  /// Parses RFC-4180 CSV content handling quoted fields and escaped quotes.
  static CsvParsedTable parse(String csvContent) {
    final rows = <List<String>>[];
    final currentRow = <String>[];
    final currentField = StringBuffer();
    bool inQuotes = false;

    final normalized = csvContent.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    for (int i = 0; i < normalized.length; i++) {
      final ch = normalized[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < normalized.length && normalized[i + 1] == '"') {
            currentField.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          currentField.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == ',') {
          currentRow.add(currentField.toString().trim());
          currentField.clear();
        } else if (ch == '\n') {
          currentRow.add(currentField.toString().trim());
          currentField.clear();
          if (currentRow.any((cell) => cell.isNotEmpty)) {
            rows.add(List<String>.from(currentRow));
          }
          currentRow.clear();
        } else {
          currentField.write(ch);
        }
      }
    }
    if (currentField.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(currentField.toString().trim());
      if (currentRow.any((cell) => cell.isNotEmpty)) {
        rows.add(List<String>.from(currentRow));
      }
    }
    if (rows.isEmpty) {
      return const CsvParsedTable(headers: [], rows: []);
    }
    return CsvParsedTable(headers: rows.first, rows: rows.skip(1).toList());
  }

  static DateTime? parseDateCell(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final iso = DateTime.tryParse(s);
    if (iso != null) return iso;
    for (final fmt in const [
      'dd/MM/yyyy',
      'MM/dd/yyyy',
      'yyyy/MM/dd',
      'dd-MM-yyyy',
      'MMM d, yyyy',
      'd MMM yyyy',
    ]) {
      try {
        return DateFormat(fmt).parseStrict(s);
      } catch (_) {}
    }
    return null;
  }

  static double? parseAmountCell(String raw) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[^\d.\-,]'), '')
        .replaceAll(',', '');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }
}

class CsvStatementImportSheet extends StatefulWidget {
  final VoidCallback onImported;

  const CsvStatementImportSheet({super.key, required this.onImported});

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onImported,
  }) {
    return AppBottomSheet.show<void>(
      context: context,
      title: 'Import CSV Bank Statement',
      isScrollControlled: true,
      child: CsvStatementImportSheet(onImported: onImported),
    );
  }

  @override
  State<CsvStatementImportSheet> createState() => _CsvStatementImportSheetState();
}

class _CsvStatementImportSheetState extends State<CsvStatementImportSheet> {
  CsvParsedTable? _table;
  int _dateCol = 0;
  int _descCol = 1;
  int _amountCol = 2;
  int? _debitCol;
  int? _creditCol;
  String _account = AccountType.daily;
  bool _isImporting = false;
  String? _fileName;

  Future<void> _pickFile() async {
    final picked = await AppLockScreen.withLockIgnored(
      () => FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv', 'txt'],
      ),
    );
    if (picked == null || picked.files.isEmpty) return;
    final path = picked.files.single.path;
    if (path == null) return;
    final raw = await File(path).readAsString();
    final parsed = CsvStatementParser.parse(raw);
    if (!mounted) return;
    setState(() {
      _fileName = picked.files.single.name;
      _table = parsed;
      _autoGuessColumns(parsed.headers);
    });
  }

  void _autoGuessColumns(List<String> headers) {
    final lower = headers.map((h) => h.toLowerCase()).toList();
    final d = lower.indexWhere((h) => h.contains('date') || h.contains('time'));
    final m = lower.indexWhere((h) => h.contains('desc') || h.contains('merchant') || h.contains('narration') || h.contains('particular'));
    final a = lower.indexWhere((h) => h.contains('amount') || h.contains('value'));
    final deb = lower.indexWhere((h) => h.contains('debit') || h.contains('withdrawal'));
    final cred = lower.indexWhere((h) => h.contains('credit') || h.contains('deposit'));
    _dateCol = d >= 0 ? d : 0;
    _descCol = m >= 0 ? m : (headers.length > 1 ? 1 : 0);
    _amountCol = a >= 0 ? a : (headers.length > 2 ? 2 : 0);
    _debitCol = deb >= 0 ? deb : null;
    _creditCol = cred >= 0 ? cred : null;
  }

  Future<void> _importRows() async {
    final table = _table;
    if (table == null || table.rows.isEmpty) return;
    setState(() => _isImporting = true);
    int imported = 0;
    int skipped = 0;

    final existing = await TransactionRepository.instance.readAllTransactions();
    final seenSignatures = existing
        .map((t) => '${t.date.year}-${t.date.month}-${t.date.day}|${t.amount.toStringAsFixed(2)}|${t.description.trim().toLowerCase()}')
        .toSet();

    for (final row in table.rows) {
      if (_dateCol >= row.length || _descCol >= row.length) continue;
      final date = CsvStatementParser.parseDateCell(row[_dateCol]) ?? DateTime.now();
      final desc = row[_descCol].trim();
      if (desc.isEmpty) continue;

      double? amount;
      bool isExpense = true;

      if (_debitCol != null || _creditCol != null) {
        final debVal = (_debitCol != null && _debitCol! < row.length)
            ? CsvStatementParser.parseAmountCell(row[_debitCol!])
            : null;
        final credVal = (_creditCol != null && _creditCol! < row.length)
            ? CsvStatementParser.parseAmountCell(row[_creditCol!])
            : null;
        if (debVal != null && debVal.abs() > 0) {
          amount = debVal.abs();
          isExpense = true;
        } else if (credVal != null && credVal.abs() > 0) {
          amount = credVal.abs();
          isExpense = false;
        }
      } else if (_amountCol < row.length) {
        final val = CsvStatementParser.parseAmountCell(row[_amountCol]);
        if (val != null && val != 0) {
          isExpense = val < 0;
          amount = val.abs();
        }
      }

      if (amount == null || amount <= 0) continue;
      final sig = '${date.year}-${date.month}-${date.day}|${amount.toStringAsFixed(2)}|${desc.toLowerCase()}';
      if (seenSignatures.contains(sig)) {
        skipped++;
        continue;
      }
      seenSignatures.add(sig);

      await TransactionRepository.instance.createTransaction(
        TransactionModel(
          amount: amount,
          description: desc,
          date: date,
          isExpense: isExpense,
          category: isExpense ? TransactionCategory.other : CategoryConstants.deposit,
          account: _account,
        ),
        updateWidgets: false,
      );
      imported++;
    }

    if (mounted) {
      setState(() => _isImporting = false);
      AppHaptics.mediumImpact();
      widget.onImported();
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Imported $imported CSV transaction${imported == 1 ? '' : 's'} ($skipped skipped)'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final table = _table;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.72),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.tonalIcon(
              onPressed: _isImporting ? null : _pickFile,
              icon: const Icon(Icons.upload_file_rounded),
              label: Text(_fileName == null ? 'Select Bank CSV File' : 'File: $_fileName'),
            ),
            if (table != null && table.headers.isNotEmpty) ...[
              const SizedBox(height: AppLayout.spaceM),
              Text(
                '${table.rows.length} rows detected • Column mapping:',
                style: theme.textTheme.labelMedium?.copyWith(color: colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text('Date: ${table.headers[_dateCol]}'),
                    selected: true,
                    onSelected: (_) => setState(() => _dateCol = (_dateCol + 1) % table.headers.length),
                  ),
                  ChoiceChip(
                    label: Text('Desc: ${table.headers[_descCol]}'),
                    selected: true,
                    onSelected: (_) => setState(() => _descCol = (_descCol + 1) % table.headers.length),
                  ),
                  ChoiceChip(
                    label: Text('Amount: ${table.headers[_amountCol]}'),
                    selected: _debitCol == null,
                    onSelected: (_) => setState(() {
                      _debitCol = null;
                      _creditCol = null;
                      _amountCol = (_amountCol + 1) % table.headers.length;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: AccountType.daily, label: Text('Daily')),
                  ButtonSegment(value: AccountType.savings, label: Text('Savings')),
                ],
                selected: {_account},
                onSelectionChanged: (s) => setState(() => _account = s.first),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _isImporting ? null : _importRows,
                icon: _isImporting
                    ? ExpressiveShapeMorphIndicator(
                        size: 16,
                        color: Theme.of(context).colorScheme.onPrimary,
                        semanticLabel: 'Importing rows',
                      )
                    : const Icon(Icons.download_done_rounded),
                label: Text(_isImporting ? 'Importing...' : 'Import ${table.rows.length} Rows'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
