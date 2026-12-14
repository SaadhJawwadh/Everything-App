import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/note_model.dart';
import '../features/notes/data/note_repository.dart';
import '../utils/rich_text_utils.dart';
import 'backup_service.dart';

typedef CompanionNotesLoader = Future<List<Note>> Function();
typedef CompanionBackupLoader = Future<String> Function();
typedef CompanionNoteWriter = Future<Note?> Function({
  String? id,
  required String title,
  required String body,
  List<String> tags,
  String category,
});

class _CompanionSession {
  final String token;
  final DateTime expiresAt;

  const _CompanionSession({
    required this.token,
    required this.expiresAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// Read-only local Wi-Fi browser companion served on port 8765 alongside P2P sync.
class P2pWebCompanion {
  static final P2pWebCompanion instance = P2pWebCompanion();

  static const Duration sessionTtl = Duration(minutes: 30);
  static const int maxActiveSessions = 16;

  final CompanionNotesLoader _notesLoader;
  final CompanionBackupLoader _backupLoader;
  final CompanionNoteWriter _noteWriter;
  final Random _random = Random.secure();
  final Map<String, _CompanionSession> _sessions = <String, _CompanionSession>{};
  bool _isEnabled = true;

  bool get isEnabled => _isEnabled;

  void setEnabled(bool enabled) {
    _isEnabled = enabled;
    if (!enabled) {
      _sessions.clear();
    }
  }

  int get activeSessionCount {
    _pruneExpiredSessions();
    return _sessions.length;
  }

  void revokeAllSessions() => clearSessions();

  P2pWebCompanion({
    CompanionNotesLoader? notesLoader,
    CompanionBackupLoader? backupLoader,
    CompanionNoteWriter? noteWriter,
  })  : _notesLoader = notesLoader ?? _defaultNotesLoader,
        _backupLoader = backupLoader ?? _defaultSafeBackupLoader,
        _noteWriter = noteWriter ?? _defaultNoteWriter;

  static Future<Note?> _defaultNoteWriter({
    String? id,
    required String title,
    required String body,
    List<String> tags = const [],
    String category = 'Notes',
  }) async {
    final normalizedBody = body.endsWith('\n') ? body : '$body\n';
    final deltaJson = json.encode([
      {'insert': normalizedBody},
    ]);
    final preview = RichTextUtils.contentToPlainText(deltaJson, maxLines: 6);
    final search = RichTextUtils.contentToSearchText(deltaJson);
    final now = DateTime.now();

    if (id != null && id.isNotEmpty) {
      final existing = await NoteRepository.instance.readNote(id);
      if (existing != null) {
        if (existing.isLocked || existing.deletedAt != null) {
          return null;
        }
        final updated = existing.copyWith(
          title: title.isEmpty ? existing.title : title,
          content: deltaJson,
          previewText: preview,
          searchText: search,
          dateModified: now,
          tags: tags.isEmpty ? existing.tags : tags,
          category: category.isEmpty ? existing.category : category,
        );
        await NoteRepository.instance.updateNote(updated);
        return updated;
      }
    }

    final created = Note(
      id: id != null && id.isNotEmpty ? id : 'comp_${now.millisecondsSinceEpoch}',
      title: title.isEmpty ? 'Quick Note' : title,
      content: deltaJson,
      dateCreated: now,
      dateModified: now,
      tags: tags,
      category: category.isEmpty ? 'Notes' : category,
      previewText: preview,
      searchText: search,
    );
    await NoteRepository.instance.createNote(created);
    return created;
  }

  static Future<String> _defaultSafeBackupLoader() async {
    final raw = await generateBackupJson();
    final decoded = json.decode(raw);
    if (decoded is! Map<String, dynamic>) return raw;
    return json.encode(await sanitizeBackupForCompanion(decoded));
  }

  /// Strips locked/trashed notes, health/period logs, and locked financial data
  /// before serving backup JSON over the local browser companion.
  static Future<Map<String, dynamic>> sanitizeBackupForCompanion(
    Map<String, dynamic> decoded, {
    bool? hideFinancesOverride,
  }) async {
    final sanitized = Map<String, dynamic>.from(decoded);
    final rawNotes = sanitized['notes'];
    if (rawNotes is List) {
      sanitized['notes'] = rawNotes.where((n) {
        if (n is! Map) return false;
        final isLocked = n['isLocked'] == 1 || n['isLocked'] == true;
        final deletedAt = n['deletedAt'];
        return !isLocked && (deletedAt == null || deletedAt.toString().isEmpty);
      }).toList(growable: false);
    }

    // Never expose health/period tracker logs over the browser companion
    sanitized.remove('periodLogs');
    sanitized.remove('deletedPeriodLogs');

    bool hideFinances = hideFinancesOverride ?? false;
    if (hideFinancesOverride == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        hideFinances = (prefs.getBool('appLockEnabled') ??
                prefs.getBool('app_lock_enabled') ??
                false) ||
            (prefs.getBool('lockFinances') ??
                prefs.getBool('lock_finances') ??
                false);
      } catch (_) {
        hideFinances = true;
      }
    }
    if (hideFinances) {
      sanitized.remove('transactions');
      sanitized.remove('splitBills');
      sanitized.remove('splitParticipants');
      sanitized.remove('savingsGoals');
      sanitized.remove('recurringRules');
    }
    return sanitized;
  }

  static Future<List<Note>> _defaultNotesLoader() async {
    final active = await NoteRepository.instance.readAllNotes(
      isArchived: false,
      isTrashed: false,
    );
    final archived = await NoteRepository.instance.readAllNotes(
      isArchived: true,
      isTrashed: false,
    );
    return <Note>[...active, ...archived];
  }

  /// Clears all active in-memory companion sessions.
  void clearSessions() {
    _sessions.clear();
  }

  /// Returns `true` if [path] is handled by the browser companion.
  static bool canHandlePath(String path) {
    return path == '/' ||
        path == '/api/companion/unlock' ||
        path == '/api/companion/notes' ||
        path == '/api/companion/note' ||
        path == '/api/companion/backup';
  }

  /// Handles companion HTTP routes. Returns `true` if the request was handled.
  Future<bool> handleRequest({
    required HttpRequest request,
    required String clientIp,
    required String userName,
    required List<String> trustedPairCodes,
    required Future<String?> Function() readBoundedBody,
    required void Function(String ip) onFailedAuth,
    required void Function(String ip) onClearAuth,
  }) async {
    final path = request.uri.path;
    final method = request.method.toUpperCase();
    // Closed by P2pSyncService._handlePrimaryHttpRequest's finally block.
    // ignore: close_sinks
    final response = request.response;

    if (!_isEnabled) {
      await request.drain<void>().catchError((_) {});
      response.statusCode = HttpStatus.forbidden;
      response.write(json.encode({'error': 'Web Companion is disabled on the host device.'}));
      return true;
    }

    if (path == '/' && method == 'GET') {
      await request.drain<void>().catchError((_) {});
      response.statusCode = HttpStatus.ok;
      response.headers.contentType = ContentType.html;
      response.headers.set('Cache-Control', 'no-store');
      response.headers.set('X-Content-Type-Options', 'nosniff');
      response.headers.set('X-Frame-Options', 'DENY');
      response.headers.set(
        'Content-Security-Policy',
        "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; form-action 'self'; frame-ancestors 'none'",
      );
      response.write(buildCompanionHtml(deviceName: userName));
      return true;
    }

    if (path == '/api/companion/unlock' && method == 'POST') {
      final contentType = request.headers.contentType;
      if (contentType == null || contentType.mimeType.toLowerCase() != 'application/json') {
        await request.drain<void>().catchError((_) {});
        response.statusCode = HttpStatus.unsupportedMediaType;
        response.write(json.encode({'error': 'Content-Type application/json is required.'}));
        return true;
      }
      final body = await readBoundedBody();
      if (body == null) {
        response.statusCode = HttpStatus.requestEntityTooLarge;
        response.write(json.encode({'error': 'Payload exceeds limit.'}));
        return true;
      }

      final submittedCode = _extractSubmittedCode(body);
      if (submittedCode.isEmpty || !_matchesAnyCode(submittedCode, trustedPairCodes)) {
        onFailedAuth(clientIp);
        response.statusCode = HttpStatus.unauthorized;
        response.write(json.encode({'error': 'Invalid pair code.'}));
        return true;
      }

      onClearAuth(clientIp);
      final session = _issueSession();
      response.statusCode = HttpStatus.ok;
      response.headers.set('Cache-Control', 'no-store');
      response.write(json.encode({
        'token': session.token,
        'expiresInSeconds': sessionTtl.inSeconds,
        'deviceName': userName,
      }));
      return true;
    }

    if (path == '/api/companion/notes' && method == 'GET') {
      await request.drain<void>().catchError((_) {});
      if (!_isAuthorized(request)) {
        response.statusCode = HttpStatus.unauthorized;
        response.write(json.encode({'error': 'Valid pair-code session token required.'}));
        return true;
      }

      final allNotes = await _notesLoader();
      // Defense in depth: never expose locked or trashed notes to the browser companion.
      final visibleNotes = allNotes
          .where((note) => !note.isLocked && note.deletedAt == null)
          .map(_serializeNote)
          .toList(growable: false);

      response.statusCode = HttpStatus.ok;
      response.headers.set('Cache-Control', 'no-store');
      response.write(json.encode({
        'deviceName': userName,
        'count': visibleNotes.length,
        'notes': visibleNotes,
      }));
      return true;
    }

    if (path == '/api/companion/note' && method == 'POST') {
      final contentType = request.headers.contentType;
      if (contentType == null || contentType.mimeType.toLowerCase() != 'application/json') {
        await request.drain<void>().catchError((_) {});
        response.statusCode = HttpStatus.unsupportedMediaType;
        response.write(json.encode({'error': 'Content-Type application/json is required.'}));
        return true;
      }
      if (!_isAuthorized(request)) {
        await request.drain<void>().catchError((_) {});
        response.statusCode = HttpStatus.unauthorized;
        response.write(json.encode({'error': 'Valid pair-code session token required.'}));
        return true;
      }
      final body = await readBoundedBody();
      if (body == null) {
        response.statusCode = HttpStatus.requestEntityTooLarge;
        response.write(json.encode({'error': 'Payload exceeds limit.'}));
        return true;
      }
      try {
        final decoded = json.decode(body);
        if (decoded is! Map) {
          response.statusCode = HttpStatus.badRequest;
          response.write(json.encode({'error': 'Invalid note payload.'}));
          return true;
        }
        final id = decoded['id']?.toString().trim();
        final title = (decoded['title']?.toString() ?? '').trim();
        final noteBody = decoded['body']?.toString() ?? decoded['plainText']?.toString() ?? '';
        final rawTags = decoded['tags'];
        final tags = rawTags is List
            ? rawTags.map((t) => t.toString().trim()).where((t) => t.isNotEmpty).toList()
            : <String>[];
        final category = (decoded['category']?.toString() ?? 'Notes').trim();
        if (title.isEmpty && noteBody.trim().isEmpty) {
          response.statusCode = HttpStatus.badRequest;
          response.write(json.encode({'error': 'Note title or body is required.'}));
          return true;
        }
        final saved = await _noteWriter(
          id: (id == null || id.isEmpty) ? null : id,
          title: title,
          body: noteBody,
          tags: tags,
          category: category,
        );
        if (saved == null) {
          response.statusCode = HttpStatus.forbidden;
          response.write(json.encode({'error': 'Locked or trashed notes cannot be modified.'}));
          return true;
        }
        response.statusCode = HttpStatus.ok;
        response.headers.contentType = ContentType.json;
        response.headers.set('Cache-Control', 'no-store');
        response.write(json.encode({
          'note': _serializeNote(saved),
        }));
        return true;
      } catch (_) {
        response.statusCode = HttpStatus.badRequest;
        response.write(json.encode({'error': 'Malformed JSON payload.'}));
        return true;
      }
    }

    if (path == '/api/companion/backup' && method == 'GET') {
      await request.drain<void>().catchError((_) {});
      if (!_isAuthorized(request)) {
        response.statusCode = HttpStatus.unauthorized;
        response.write(json.encode({'error': 'Valid pair-code session token required.'}));
        return true;
      }

      final backupJson = await _backupLoader();
      response.statusCode = HttpStatus.ok;
      response.headers.contentType = ContentType.json;
      response.headers.set('Cache-Control', 'no-store');
      response.headers.set(
        'Content-Disposition',
        'attachment; filename="everything-app-backup.json"',
      );
      response.write(backupJson);
      return true;
    }

    return false;
  }

  String _extractSubmittedCode(String rawBody) {
    try {
      final decoded = json.decode(rawBody);
      if (decoded is Map) {
        final raw = decoded['pairCode'] ?? decoded['code'];
        if (raw != null) {
          return raw.toString().trim();
        }
      }
    } catch (_) {}
    return '';
  }

  bool _matchesAnyCode(String submitted, List<String> trustedCodes) {
    for (final candidate in trustedCodes) {
      final clean = candidate.trim();
      if (clean.isNotEmpty && _constantTimeEquals(submitted, clean)) {
        return true;
      }
    }
    return false;
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  _CompanionSession _issueSession() {
    _pruneExpiredSessions();
    if (_sessions.length >= maxActiveSessions) {
      final oldestKey = _sessions.keys.first;
      _sessions.remove(oldestKey);
    }
    final bytes = List<int>.generate(24, (_) => _random.nextInt(256));
    final token = base64UrlEncode(bytes).replaceAll('=', '');
    final session = _CompanionSession(
      token: token,
      expiresAt: DateTime.now().add(sessionTtl),
    );
    _sessions[token] = session;
    return session;
  }

  bool _isAuthorized(HttpRequest request) {
    _pruneExpiredSessions();
    final token = _extractToken(request);
    if (token == null || token.isEmpty) return false;
    final session = _sessions[token];
    if (session == null || session.isExpired) {
      _sessions.remove(token);
      return false;
    }
    return true;
  }

  String? _extractToken(HttpRequest request) {
    final authHeader = request.headers.value(HttpHeaders.authorizationHeader);
    if (authHeader != null && authHeader.toLowerCase().startsWith('bearer ')) {
      return authHeader.substring(7).trim();
    }
    final customHeader = request.headers.value('x-companion-token');
    if (customHeader != null && customHeader.trim().isNotEmpty) {
      return customHeader.trim();
    }
    return null;
  }

  void _pruneExpiredSessions() {
    _sessions.removeWhere((_, session) => session.isExpired);
  }

  Map<String, dynamic> _serializeNote(Note note) {
    return {
      'id': note.id,
      'title': note.title,
      'previewText': note.previewText ?? '',
      'plainText': _extractPlainText(note.content),
      'contentHtml': deltaToSafeHtml(note.content),
      'tags': note.tags,
      'category': note.category,
      'isPinned': note.isPinned,
      'isArchived': note.isArchived,
      'dateCreated': note.dateCreated.toIso8601String(),
      'dateModified': note.dateModified.toIso8601String(),
    };
  }

  /// Safely converts Quill Delta JSON (or plain text) into sanitized HTML fragments.
  static String deltaToSafeHtml(String rawContent) {
    const esc = HtmlEscape(HtmlEscapeMode.element);
    final trimmed = rawContent.trim();
    if (trimmed.isEmpty) return '<p></p>';

    List<dynamic>? ops;
    if (trimmed.startsWith('[') || trimmed.startsWith('{')) {
      try {
        final decoded = json.decode(trimmed);
        ops = decoded is List
            ? decoded
            : (decoded is Map && decoded['ops'] is List ? decoded['ops'] as List<dynamic> : null);
      } catch (_) {}
    }

    if (ops == null) {
      return trimmed
          .split('\n')
          .map((line) => '<p>${esc.convert(line)}</p>')
          .join();
    }

    final linesHtml = <String>[];
    final currentLine = StringBuffer();

    String wrapInline(String text, Map<String, dynamic> attrs) {
      var out = esc.convert(text);
      if (attrs['code'] == true) out = '<code>$out</code>';
      if (attrs['bold'] == true) out = '<strong>$out</strong>';
      if (attrs['italic'] == true) out = '<em>$out</em>';
      if (attrs['underline'] == true) out = '<u>$out</u>';
      if (attrs['strike'] == true) out = '<s>$out</s>';
      return out;
    }

    void flushLine([Map<String, dynamic>? blockAttrs]) {
      final content = currentLine.toString();
      currentLine.clear();
      final header = blockAttrs?['header'];
      final list = blockAttrs?['list']?.toString();
      if (header is int && header >= 1 && header <= 3) {
        linesHtml.add('<h$header>$content</h$header>');
      } else if (list == 'checked') {
        linesHtml.add('<div class="chk">[x] $content</div>');
      } else if (list == 'unchecked') {
        linesHtml.add('<div class="chk">[ ] $content</div>');
      } else if (list == 'bullet') {
        linesHtml.add('<li>$content</li>');
      } else if (list == 'ordered') {
        linesHtml.add('<li data-ord="1">$content</li>');
      } else {
        linesHtml.add('<p>$content</p>');
      }
    }

    for (final op in ops) {
      if (op is! Map) continue;
      final insert = op['insert'];
      if (insert is! String) continue;
      final attrs = op['attributes'] is Map
          ? Map<String, dynamic>.from(op['attributes'] as Map)
          : const <String, dynamic>{};

      final parts = insert.split('\n');
      for (int i = 0; i < parts.length; i++) {
        if (parts[i].isNotEmpty) {
          currentLine.write(wrapInline(parts[i], attrs));
        }
        if (i < parts.length - 1) {
          flushLine(i == parts.length - 1 ? null : attrs);
        }
      }
    }
    if (currentLine.isNotEmpty) {
      flushLine();
    }
    return linesHtml.isEmpty ? '<p></p>' : linesHtml.join();
  }

  /// Extracts readable plain text from Quill Delta JSON or raw string content.
  static String _extractPlainText(String rawContent) {
    final trimmed = rawContent.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('[') || trimmed.startsWith('{')) {
      try {
        final decoded = json.decode(trimmed);
        final List<dynamic>? ops = decoded is List
            ? decoded
            : (decoded is Map && decoded['ops'] is List ? decoded['ops'] as List<dynamic> : null);
        if (ops != null) {
          final buffer = StringBuffer();
          for (final op in ops) {
            if (op is Map && op['insert'] is String) {
              buffer.write(op['insert']);
            }
          }
          return buffer.toString().trim();
        }
      } catch (_) {}
    }
    return trimmed;
  }

  /// Self-contained single-file HTML workspace for the local Wi-Fi browser companion.
  static String buildCompanionHtml({required String deviceName}) {
    final safeDeviceName = const HtmlEscape().convert(deviceName);
    return '''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Everything App Companion</title>
  <style>
    :root {
      --bg: #141318;
      --bg-elevated: #1D1B24;
      --bg-subtle: #262430;
      --border: rgba(242, 242, 247, 0.12);
      --text: #F2F2F7;
      --text-muted: #A7A5B4;
      --accent: #6B4EFF;
      --accent-ink: #FFFFFF;
      --danger: #FF6B6B;
      --success: #4CAF50;
      --text-heading: 1.375rem;
      --text-body: 1rem;
      --text-sm: 0.875rem;
    }

    @media (prefers-color-scheme: light) {
      :root {
        --bg: #F6F5F9;
        --bg-elevated: #FFFFFF;
        --bg-subtle: #EDEBF5;
        --border: rgba(20, 19, 24, 0.12);
        --text: #1B1A22;
        --text-muted: #5A576B;
        --accent: #5538EE;
        --accent-ink: #FFFFFF;
        --danger: #C62828;
        --success: #146C32;
      }
    }

    *, *::before, *::after { box-sizing: border-box; }

    body {
      margin: 0;
      min-height: 100dvh;
      background-color: var(--bg);
      color: var(--text);
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      font-size: var(--text-body);
      line-height: 1.55;
      font-variant-numeric: tabular-nums;
    }

    .topbar {
      border-bottom: 1px solid var(--border);
      background-color: var(--bg-elevated);
      padding: 14px 24px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 16px;
    }

    .brand {
      font-size: 1.0625rem;
      font-weight: 700;
      letter-spacing: -0.02em;
    }

    .device-meta {
      font-size: var(--text-sm);
      color: var(--text-muted);
    }

    .shell {
      width: min(1120px, 100% - 32px);
      margin: 28px auto 48px;
    }

    .unlock-panel {
      max-width: 440px;
      margin: 64px auto;
      padding: 28px;
      border-radius: 20px;
      background-color: var(--bg-elevated);
      border: 1px solid var(--border);
    }

    .unlock-panel h1 {
      margin: 0 0 8px;
      font-size: var(--text-heading);
      font-weight: 700;
      letter-spacing: -0.02em;
    }

    .unlock-panel p {
      margin: 0 0 20px;
      color: var(--text-muted);
      font-size: var(--text-body);
    }

    .field-label {
      display: block;
      margin-bottom: 8px;
      font-size: var(--text-sm);
      font-weight: 600;
    }

    .code-input, .search-input {
      width: 100%;
      min-height: 48px;
      padding: 0 14px;
      border-radius: 12px;
      border: 1px solid var(--border);
      background-color: var(--bg-subtle);
      color: var(--text);
      font-size: var(--text-body);
      font-variant-numeric: tabular-nums;
    }

    .primary-btn {
      margin-top: 16px;
      width: 100%;
      min-height: 48px;
      border: none;
      border-radius: 999px;
      background-color: var(--accent);
      color: var(--accent-ink);
      font-size: var(--text-body);
      font-weight: 600;
      cursor: pointer;
      transition: opacity 160ms cubic-bezier(0.22, 1, 0.36, 1);
    }

    .primary-btn:hover { opacity: 0.92; }

    .error-msg {
      margin: 12px 0 0;
      color: var(--danger);
      font-size: var(--text-sm);
      min-height: 20px;
    }

    .workspace-bar {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 14px;
      margin-bottom: 20px;
    }

    .workspace-bar .search-input {
      max-width: 380px;
    }

    .action-btn {
      min-height: 44px;
      padding: 0 20px;
      border-radius: 999px;
      border: 1px solid var(--border);
      background-color: var(--bg-elevated);
      color: var(--text);
      font-size: var(--text-sm);
      font-weight: 600;
      cursor: pointer;
      transition: background-color 160ms cubic-bezier(0.22, 1, 0.36, 1);
    }

    .action-btn:hover {
      background-color: var(--bg-subtle);
    }

    .workspace-grid {
      display: grid;
      grid-template-columns: 320px 1fr;
      gap: 20px;
      align-items: start;
    }

    .note-list {
      border: 1px solid var(--border);
      border-radius: 16px;
      background-color: var(--bg-elevated);
      overflow: hidden;
    }

    .note-row {
      width: 100%;
      text-align: left;
      padding: 14px 16px;
      border: none;
      border-bottom: 1px solid var(--border);
      background: transparent;
      color: var(--text);
      cursor: pointer;
      display: grid;
      gap: 4px;
      transition: background-color 140ms cubic-bezier(0.22, 1, 0.36, 1);
    }

    .note-row:last-child { border-bottom: none; }
    .note-row:hover, .note-row.is-active { background-color: var(--bg-subtle); }

    .note-row-title {
      font-size: var(--text-body);
      font-weight: 600;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .note-row-meta {
      font-size: var(--text-sm);
      color: var(--text-muted);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .reader-pane {
      border: 1px solid var(--border);
      border-radius: 16px;
      background-color: var(--bg-elevated);
      padding: 24px;
      min-height: 360px;
    }

    .reader-title {
      margin: 0 0 8px;
      font-size: var(--text-heading);
      font-weight: 700;
      letter-spacing: -0.02em;
    }

    .reader-meta {
      margin: 0 0 20px;
      font-size: var(--text-sm);
      color: var(--text-muted);
      padding-bottom: 14px;
      border-bottom: 1px solid var(--border);
    }

    .reader-body {
      margin: 0;
      white-space: pre-wrap;
      word-break: break-word;
      font-size: var(--text-body);
      max-width: 65ch;
    }

    .reader-body .chk {
      padding: 4px 8px;
      margin: 4px 0;
      border-radius: 8px;
      background-color: var(--bg-subtle);
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
      font-size: var(--text-sm);
    }

    .compose-form {
      margin-top: 16px;
      display: flex;
      flex-direction: column;
      gap: 10px;
    }

    .compose-form.hidden { display: none; }

    .status-toast {
      margin: 0 0 12px;
      font-size: var(--text-sm);
      font-weight: 600;
      color: var(--success);
    }

    .status-toast.is-error { color: var(--danger); }

    .hidden { display: none; }

    @media (max-width: 760px) {
      .workspace-grid {
        grid-template-columns: 1fr;
      }
      .workspace-bar .search-input {
        max-width: none;
      }
    }

    @media (prefers-reduced-motion: reduce) {
      .primary-btn, .action-btn, .note-row { transition: none; }
    }
  </style>
</head>
<body>
  <header class="topbar">
    <span class="brand">Everything App Companion</span>
    <span class="device-meta">Host: $safeDeviceName</span>
  </header>

  <main class="shell">
    <section id="unlock-view" class="unlock-panel">
      <h1>Unlock local notes</h1>
      <p>Enter the 6-digit pair code shown on your phone to browse unlocked notes over local Wi-Fi.</p>
      <form id="unlock-form">
        <label class="field-label" for="pair-code">Pair code</label>
        <input class="code-input" id="pair-code" type="password" inputmode="numeric" autocomplete="one-time-code" maxlength="12" placeholder="6-digit code" required>
        <button class="primary-btn" type="submit">Unlock workspace</button>
        <p class="error-msg" id="unlock-error" role="alert"></p>
      </form>
    </section>

    <section id="workspace-view" class="hidden">
      <div class="workspace-bar">
        <input class="search-input" id="search-input" type="search" placeholder="Filter unlocked notes">
        <button class="action-btn" id="new-note-btn" type="button">+ New Note</button>
        <button class="action-btn" id="download-backup-btn" type="button">Download backup JSON</button>
      </div>
      <div class="workspace-grid">
        <div class="note-list" id="note-list" role="listbox" aria-label="Unlocked notes"></div>
        <article class="reader-pane" id="reader-pane">
          <h2 class="reader-title" id="reader-title">Select a note</h2>
          <p class="reader-meta" id="reader-meta">Local Wi-Fi session. Locked notes remain hidden on device.</p>
          <p class="status-toast hidden" id="companion-toast" role="status"></p>
          <div class="reader-body" id="reader-body"></div>
          <form id="compose-form" class="compose-form hidden">
            <input class="search-input" id="compose-title" type="text" placeholder="Note title" style="max-width:none;">
            <textarea class="search-input" id="compose-body" rows="8" placeholder="Write note content..." style="max-width:none; font-family:inherit; resize:vertical;"></textarea>
            <div style="display:flex; gap:8px; flex-wrap:wrap;">
              <button class="primary-btn" id="save-note-btn" type="submit" style="margin-top:0; width:auto; padding:0 24px;">Save to Phone</button>
              <button class="action-btn" id="cancel-compose-btn" type="button">Cancel</button>
            </div>
          </form>
          <button class="action-btn hidden" id="edit-note-btn" type="button" style="margin-top:16px;">Edit in Browser</button>
        </article>
      </div>
    </section>
  </main>

  <script>
    (function () {
      var sessionToken = '';
      var allNotes = [];
      var activeNoteId = '';

      var unlockView = document.getElementById('unlock-view');
      var workspaceView = document.getElementById('workspace-view');
      var unlockForm = document.getElementById('unlock-form');
      var pairInput = document.getElementById('pair-code');
      var unlockError = document.getElementById('unlock-error');
      var searchInput = document.getElementById('search-input');
      var noteListEl = document.getElementById('note-list');
      var readerTitle = document.getElementById('reader-title');
      var readerMeta = document.getElementById('reader-meta');
      var readerBody = document.getElementById('reader-body');
      var backupBtn = document.getElementById('download-backup-btn');
      var newNoteBtn = document.getElementById('new-note-btn');
      var editNoteBtn = document.getElementById('edit-note-btn');
      var composeForm = document.getElementById('compose-form');
      var composeTitle = document.getElementById('compose-title');
      var composeBody = document.getElementById('compose-body');
      var saveNoteBtn = document.getElementById('save-note-btn');
      var cancelComposeBtn = document.getElementById('cancel-compose-btn');
      var companionToast = document.getElementById('companion-toast');
      var editingNoteId = '';

      function showToast(msg, isError) {
        companionToast.textContent = msg;
        companionToast.classList.toggle('is-error', Boolean(isError));
        companionToast.classList.remove('hidden');
      }

      function hideToast() {
        companionToast.classList.add('hidden');
      }

      unlockForm.addEventListener('submit', function (e) {
        e.preventDefault();
        unlockError.textContent = '';
        var code = pairInput.value.trim();
        fetch('/api/companion/unlock', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ pairCode: code })
        })
          .then(function (res) {
            if (!res.ok) {
              throw new Error(res.status === 429 ? 'Too many attempts. Wait a minute.' : 'Invalid pair code.');
            }
            return res.json();
          })
          .then(function (data) {
            sessionToken = data.token;
            unlockView.classList.add('hidden');
            workspaceView.classList.remove('hidden');
            return loadNotes();
          })
          .catch(function (err) {
            unlockError.textContent = err.message || 'Unable to unlock.';
          });
      });

      function loadNotes() {
        return fetch('/api/companion/notes', {
          headers: { 'Authorization': 'Bearer ' + sessionToken }
        })
          .then(function (res) {
            if (!res.ok) throw new Error('Session expired');
            return res.json();
          })
          .then(function (data) {
            allNotes = data.notes || [];
            renderList();
            if (allNotes.length > 0) {
              selectNote(allNotes[0].id);
            }
          });
      }

      function renderList() {
        var q = searchInput.value.trim().toLowerCase();
        var filtered = allNotes.filter(function (n) {
          if (!q) return true;
          return (n.title || '').toLowerCase().indexOf(q) !== -1 ||
                 (n.plainText || '').toLowerCase().indexOf(q) !== -1 ||
                 (n.tags || []).join(' ').toLowerCase().indexOf(q) !== -1;
        });

        noteListEl.innerHTML = '';
        if (filtered.length === 0) {
          var empty = document.createElement('div');
          empty.className = 'note-row';
          empty.textContent = 'No matching unlocked notes.';
          noteListEl.appendChild(empty);
          return;
        }

        filtered.forEach(function (note) {
          var btn = document.createElement('button');
          btn.type = 'button';
          btn.className = 'note-row' + (note.id === activeNoteId ? ' is-active' : '');
          btn.addEventListener('click', function () { selectNote(note.id); });

          var title = document.createElement('span');
          title.className = 'note-row-title';
          title.textContent = note.title || 'Untitled';

          var meta = document.createElement('span');
          meta.className = 'note-row-meta';
          meta.textContent = (note.category || 'All Notes') + ' · ' + (note.dateModified || '').slice(0, 10);

          btn.appendChild(title);
          btn.appendChild(meta);
          noteListEl.appendChild(btn);
        });
      }

      function selectNote(id) {
        activeNoteId = id;
        var note = allNotes.find(function (n) { return n.id === id; });
        if (!note) return;
        composeForm.classList.add('hidden');
        readerBody.classList.remove('hidden');
        editNoteBtn.classList.remove('hidden');
        readerTitle.textContent = note.title || 'Untitled';
        var tagsText = (note.tags && note.tags.length) ? ' · Tags: ' + note.tags.join(', ') : '';
        readerMeta.textContent = 'Modified ' + (note.dateModified || '').slice(0, 16).replace('T', ' ') + tagsText;
        readerBody.innerHTML = note.contentHtml || '';
        if (!readerBody.textContent.trim()) {
          readerBody.textContent = note.plainText || note.previewText || '';
        }
        renderList();
      }

      newNoteBtn.addEventListener('click', function () {
        hideToast();
        editingNoteId = '';
        composeTitle.value = '';
        composeBody.value = '';
        readerTitle.textContent = 'New Note';
        readerMeta.textContent = 'Creating a new note on device';
        readerBody.classList.add('hidden');
        composeForm.classList.remove('hidden');
        editNoteBtn.classList.add('hidden');
        composeTitle.focus();
      });

      editNoteBtn.addEventListener('click', function () {
        var note = allNotes.find(function (n) { return n.id === activeNoteId; });
        if (!note) return;
        hideToast();
        editingNoteId = note.id;
        composeTitle.value = note.title || '';
        composeBody.value = note.plainText || '';
        readerBody.classList.add('hidden');
        editNoteBtn.classList.add('hidden');
        composeForm.classList.remove('hidden');
        composeBody.focus();
      });

      cancelComposeBtn.addEventListener('click', function () {
        hideToast();
        composeForm.classList.add('hidden');
        readerBody.classList.remove('hidden');
        if (activeNoteId) {
          selectNote(activeNoteId);
        } else {
          readerTitle.textContent = 'Select a note';
          readerMeta.textContent = 'Local Wi-Fi session. Locked notes remain hidden on device.';
        }
      });

      composeForm.addEventListener('submit', function (e) {
        e.preventDefault();
        if (!sessionToken) return;
        hideToast();
        saveNoteBtn.disabled = true;
        saveNoteBtn.textContent = 'Saving...';
        fetch('/api/companion/note', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ' + sessionToken
          },
          body: JSON.stringify({
            id: editingNoteId,
            title: composeTitle.value,
            body: composeBody.value
          })
        })
          .then(function (res) {
            if (!res.ok) throw new Error('Save failed (' + res.status + ')');
            return res.json();
          })
          .then(function (data) {
            composeForm.classList.add('hidden');
            readerBody.classList.remove('hidden');
            showToast('Saved to phone successfully.', false);
            return loadNotes().then(function () {
              if (data.note && data.note.id) selectNote(data.note.id);
            });
          })
          .catch(function (err) {
            showToast(err.message || 'Unable to save note.', true);
          })
          .finally(function () {
            saveNoteBtn.disabled = false;
            saveNoteBtn.textContent = 'Save to Phone';
          });
      });

      searchInput.addEventListener('input', renderList);

      backupBtn.addEventListener('click', function () {
        if (!sessionToken) return;
        fetch('/api/companion/backup', {
          headers: { 'Authorization': 'Bearer ' + sessionToken }
        })
          .then(function (res) {
            if (!res.ok) throw new Error('Session expired');
            return res.blob();
          })
          .then(function (blob) {
            var url = URL.createObjectURL(blob);
            var a = document.createElement('a');
            a.href = url;
            a.download = 'everything-app-backup.json';
            document.body.appendChild(a);
            a.click();
            a.remove();
            setTimeout(function () { URL.revokeObjectURL(url); }, 1000);
          })
          .catch(function (err) {
            showToast(err.message || 'Download failed.', true);
          });
      });
    })();
  </script>
</body>
</html>
''';
  }
}
