import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../services/p2p_relay_sync_service.dart';
import '../../../services/p2p_sync_service.dart';
import '../data/p2p_pairing_model.dart';

enum SyncStatus { idle, hosting, connecting, syncing, completed, error }

/// Represents an immutable audit entry of a P2P sync exchange.
class SyncActivityEvent {
  final DateTime timestamp;
  final SyncResult result;
  final String? peerName;

  const SyncActivityEvent({
    required this.timestamp,
    required this.result,
    this.peerName,
  });
}

class P2pSyncProvider with ChangeNotifier, WidgetsBindingObserver {
  static const _storageKey = 'p2p_paired_devices_v2';
  static const _legacyStorageKey = 'p2p_paired_devices_v1';
  static const _autoSyncKey = 'p2p_auto_sync_enabled';
  static const _deviceNameKey = 'p2p_local_device_name_v1';
  static const _pairCodeKey = 'p2p_local_pair_code_v2';
  static const _webCompanionKey = 'p2p_web_companion_enabled_v1';

  final P2pSyncService _service = P2pSyncService.instance;
  List<PairedDevice> _pairedDevices = [];
  List<PairedDevice> get pairedDevices => List.unmodifiable(_pairedDevices);
  final List<SyncActivityEvent> _recentActivity = [];
  List<SyncActivityEvent> get recentActivity => List.unmodifiable(_recentActivity);
  final List<DiscoveredPeer> _discoveredPeers = [];
  List<DiscoveredPeer> get discoveredPeers => List.unmodifiable(_discoveredPeers);
  SyncStatus _status = SyncStatus.idle;
  SyncStatus get status => _status;
  bool _isAutoSyncEnabled = true;
  bool get isAutoSyncEnabled => _isAutoSyncEnabled;
  DateTime? _lastSyncedAt;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? _lastMessage;
  String? get lastMessage => _lastMessage;
  String _currentPairCode = '';
  String get currentPairCode => _currentPairCode;
  String _localDeviceId = '';
  String get localDeviceId => _localDeviceId;
  String _localDeviceName = '';
  String get localDeviceName => _localDeviceName;
  String? _localIpAddress;
  String? get localIpAddress => _localIpAddress;
  List<String> _localIpAddresses = const [];
  List<String> get localIpAddresses => List.unmodifiable(_localIpAddresses);
  SystemDiagnostics? _diagnostics;
  SystemDiagnostics? get diagnostics => _diagnostics;
  int get connectedRelayCount => P2pRelaySyncService.instance.connectedRelayCount;
  String? _customRelayUrl;
  String? get customRelayUrl => _customRelayUrl;
  bool _isWebCompanionEnabled = true;
  bool get isWebCompanionEnabled => _isWebCompanionEnabled;
  int get activeCompanionSessionCount => _service.webCompanion.activeSessionCount;

  Future<void> setWebCompanionEnabled(bool enabled) async {
    _isWebCompanionEnabled = enabled;
    _service.webCompanion.setEnabled(enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_webCompanionKey, enabled);
    notifyListeners();
  }

  void revokeCompanionSessions() {
    _service.webCompanion.revokeAllSessions();
    notifyListeners();
  }

  Future<void> setCustomRelayUrl(String? url) async {
    await P2pRelaySyncService.instance.setCustomRelayUrl(url);
    _customRelayUrl = await P2pRelaySyncService.instance.getCustomRelayUrl();
    notifyListeners();
  }

  StreamSubscription<SyncResult>? _syncResultSubscription;
  StreamSubscription<PairedDevice>? _remotePairSubscription;
  StreamSubscription<DiscoveredPeer>? _discoveredPeersSubscription;
  Timer? _eventDebounceTimer;
  Timer? _peerPruneTimer;
  static P2pSyncProvider? _activeInstance;
  static P2pSyncProvider? get activeInstance => _activeInstance;

  /// Optional callback invoked when an inbound P2P sync merges remote data into the local database,
  /// allowing domain providers (Notes, Finances, Health) to refresh their in-memory state immediately.
  VoidCallback? onInboundSyncMerged;
  final bool autoStartServer;
  bool _hostingScreenActive = false;
  bool _disposed = false;

  bool get _shouldHostServer =>
      autoStartServer && (_pairedDevices.isNotEmpty || _hostingScreenActive);

  P2pSyncProvider({this.onInboundSyncMerged, this.autoStartServer = true}) {
    _activeInstance = this;
    WidgetsBinding.instance.addObserver(this);
    unawaited(loadSettings());
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _eventDebounceTimer?.cancel();
    _eventDebounceTimer = null;
    _peerPruneTimer?.cancel();
    _peerPruneTimer = null;
    _syncResultSubscription?.cancel();
    _syncResultSubscription = null;
    _remotePairSubscription?.cancel();
    _remotePairSubscription = null;
    _discoveredPeersSubscription?.cancel();
    _discoveredPeersSubscription = null;
    unawaited(_service.stopPrimaryHostServer());
    if (identical(_activeInstance, this)) _activeInstance = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_handleAppResumed());
    }
  }

  Future<void> _handleAppResumed() async {
    if (_disposed || !_shouldHostServer) return;
    final prevIp = _localIpAddress;
    await refreshDiagnostics();
    if (_disposed) return;
    final alive = await _service.verifyLocalServerAlive();
    if (_disposed) return;
    if (!alive || _localIpAddress != prevIp) {
      await startPrimaryHostServer();
    } else {
      await _service.ensureHostServerRunning(_localDeviceName, _currentPairCode);
    }
  }

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    _isAutoSyncEnabled = prefs.getBool(_autoSyncKey) ?? true;
    _localDeviceId = await _service.getDeviceId();
    _localDeviceName = prefs.getString(_deviceNameKey) ?? _defaultDeviceName(_localDeviceId);
    await prefs.setString(_deviceNameKey, _localDeviceName);
    _currentPairCode = prefs.getString(_pairCodeKey) ?? _newPairCode();
    await prefs.setString(_pairCodeKey, _currentPairCode);
    _customRelayUrl = await P2pRelaySyncService.instance.getCustomRelayUrl();
    _isWebCompanionEnabled = prefs.getBool(_webCompanionKey) ?? true;
    _service.webCompanion.setEnabled(_isWebCompanionEnabled);

    final rawJson = prefs.getString(_storageKey) ?? prefs.getString(_legacyStorageKey);
    if (rawJson != null && rawJson.isNotEmpty) {
      try {
        final rawList = json.decode(rawJson) as List<dynamic>;
        final usedIds = <String>{};
        _pairedDevices = rawList.map((item) => PairedDevice.fromMap(Map<String, dynamic>.from(item as Map))).map((device) {
          if (usedIds.add(device.deviceId)) return device;
          final migrated = PairedDevice(
            deviceId: const Uuid().v4(),
            deviceName: device.deviceName,
            pairCode: device.pairCode,
            lastSyncedAt: device.lastSyncedAt,
            transportMode: device.transportMode,
            isPaired: device.isPaired,
            role: device.role,
            endpointId: device.endpointId,
            endpoints: device.endpoints,
            isNameCustom: device.isNameCustom,
          );
          usedIds.add(migrated.deviceId);
          return migrated;
        }).toList();
        await _saveDevicesToStorage();
      } catch (e) {
        debugPrint('[P2pSyncProvider] Failed to parse paired devices: $e');
        _pairedDevices = [];
      }
    }

    if (_disposed) return;
    _syncResultSubscription ??= _service.syncEvents.listen(_handleSyncEvent);
    _remotePairSubscription ??= _service.remoteDevicePaired.listen((device) async => _upsertDevice(device));
    _discoveredPeersSubscription ??= _service.discoveredPeers.listen(_handleDiscoveredPeer);
    _peerPruneTimer ??= Timer.periodic(const Duration(seconds: 4), (_) => _pruneStaleDiscoveredPeers());
    await refreshDiagnostics();
    if (_shouldHostServer) {
      await startPrimaryHostServer();
    }
    notifyListeners();
  }

  /// Explicitly starts local Wi-Fi hosting and subnet probing when the user opens
  /// the P2P Sync screen (avoids opening ports/relays on unpaired offline-only launches).
  Future<void> ensureHostingForPairing() async {
    _hostingScreenActive = true;
    if (_localDeviceName.isEmpty) {
      await loadSettings();
      return;
    }
    if (autoStartServer) {
      await startPrimaryHostServer();
    }
    await refreshDiagnostics(fullSubnetScan: true);
  }

  /// Releases pairing-screen hosting override when leaving the P2P Sync screen.
  void releasePairingHostingScope() {
    _hostingScreenActive = false;
    if (_pairedDevices.isEmpty && _service.isHosting) {
      unawaited(_service.stopPrimaryHostServer());
      _status = SyncStatus.idle;
      notifyListeners();
    }
  }

  void _handleDiscoveredPeer(DiscoveredPeer peer) {
    if (peer.deviceId == _localDeviceId) return;

    // 1. If this peer is already a paired device, update its endpoint in real time!
    final pairedIndex = _pairedDevices.indexWhere((p) => p.deviceId == peer.deviceId);
    if (pairedIndex != -1) {
      final existing = _pairedDevices[pairedIndex];
      final existingEndpoint = existing.endpoints.cast<DeviceEndpoint?>().firstWhere(
            (e) => e?.ipAddress == peer.ipAddress && e?.port == peer.port,
            orElse: () => null,
          );
      final newEndpoint = DeviceEndpoint(
        ipAddress: peer.ipAddress,
        port: peer.port,
        lastSeenAt: DateTime.now(),
        lastSyncedAt: existingEndpoint?.lastSyncedAt,
        networkLabel: existingEndpoint?.networkLabel,
      );
      final updated = existing.withEndpoint(newEndpoint).copyWith(lastSyncedAt: existing.lastSyncedAt);
      _pairedDevices[pairedIndex] = updated;
      // Only persist and notify UI if the IP/port was newly added or changed priority
      if (existingEndpoint == null || existing.preferredEndpoint?.ipAddress != peer.ipAddress) {
        unawaited(_saveDevicesToStorage());
        notifyListeners();
      }
    }

    // 2. Manage nearby discovered peers list with throttled notification
    final index = _discoveredPeers.indexWhere((p) => p.deviceId == peer.deviceId);
    if (index == -1) {
      _discoveredPeers.add(peer);
      notifyListeners();
    } else {
      final existing = _discoveredPeers[index];
      final changed = existing.deviceName != peer.deviceName ||
          existing.ipAddress != peer.ipAddress ||
          existing.port != peer.port;
      _discoveredPeers[index] = peer;
      if (changed) {
        notifyListeners();
      }
    }
  }

  void _pruneStaleDiscoveredPeers() {
    final cutoff = DateTime.now().subtract(const Duration(seconds: 15));
    final beforeCount = _discoveredPeers.length;
    _discoveredPeers.removeWhere((p) => p.lastSeenAt.isBefore(cutoff));
    if (_discoveredPeers.length != beforeCount) {
      notifyListeners();
    }
  }

  void _handleSyncEvent(SyncResult result) {
    final eventPeerName = result.peerName ??
        (_pairedDevices.isNotEmpty ? _pairedDevices.first.deviceName : null);

    _recentActivity.insert(
      0,
      SyncActivityEvent(
        timestamp: DateTime.now(),
        result: result,
        peerName: eventPeerName,
      ),
    );
    if (_recentActivity.length > 20) {
      _recentActivity.removeLast();
    }

    // Refresh domain providers when an inbound server sync merges changes into SQLite
    if (result.isServerInbound && result.success && result.receivedCount > 0) {
      onInboundSyncMerged?.call();
    }

    // Guard: Inbound host server merges must not overwrite an active outbound client sync session!
    if (result.isServerInbound && _status == SyncStatus.syncing) {
      _lastSyncedAt = DateTime.now();
      notifyListeners();
      return;
    }

    if (result.success) {
      _status = SyncStatus.completed;
      _lastSyncedAt = DateTime.now();
      _lastMessage = result.latencyMs != null
          ? 'Test ping succeeded (${result.latencyMs}ms)'
          : (result.syncedCount > 0 ? 'Sync complete' : result.transportUsed);
    } else {
      _status = SyncStatus.error;
      _lastMessage = result.errorMessage ?? 'Sync error';
    }
    notifyListeners();
  }

  String _newPairCode() => (100000 + Random.secure().nextInt(900000)).toString();

  String _defaultDeviceName(String deviceId) {
    return PairedDevice.generateRandomName();
  }

  Future<void> refreshDiagnostics({bool fullSubnetScan = false}) async {
    if (_disposed) return;
    _diagnostics = await _service.runDiagnostics();
    if (_disposed) return;
    _localIpAddress = _diagnostics?.localIp;
    _localIpAddresses = _diagnostics?.allLocalIps ?? const [];
    if (_shouldHostServer && _localDeviceName.isNotEmpty && _currentPairCode.isNotEmpty) {
      final alive = await _service.verifyLocalServerAlive();
      if (_disposed) return;
      if (!alive) {
        await startPrimaryHostServer();
      }
    }
    if (_disposed) return;
    if (_service.isHosting && _localDeviceName.isNotEmpty) {
      unawaited(
        _service.probeHttpDiscovery(
          _localDeviceName,
          extraTargetIps: _pairedDevices.expand((d) => d.endpoints.map((e) => e.ipAddress)),
          fullSubnetScan: fullSubnetScan,
        ),
      );
    }
    notifyListeners();
  }

  Future<void> startPrimaryHostServer() async {
    _status = SyncStatus.hosting;
    notifyListeners();
    _syncTrustedPairCodesWithService();
    await _service.startPrimaryHostServer(_localDeviceName, _currentPairCode);
  }

  void _syncTrustedPairCodesWithService() {
    _service.updateTrustedPairCodes([
      _currentPairCode,
      ..._pairedDevices.map((d) => d.pairCode),
    ]);
  }

  Future<void> renameLocalDevice(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _localDeviceName = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deviceNameKey, trimmed);
    await startPrimaryHostServer();
    notifyListeners();
  }

  Future<void> renamePairedDevice(String deviceId, String name) async {
    final index = _pairedDevices.indexWhere((device) => device.deviceId == deviceId);
    if (index == -1 || name.trim().isEmpty) return;
    _pairedDevices[index] = _pairedDevices[index].copyWith(deviceName: name.trim(), isNameCustom: true);
    await _saveDevicesToStorage();
    notifyListeners();
  }

  Future<void> setAutoSyncEnabled(bool enabled) async {
    _isAutoSyncEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoSyncKey, enabled);
    notifyListeners();
  }

  Future<void> updatePeerSyncScopes(
    String deviceId, {
    bool? syncNotes,
    bool? syncFinances,
    bool? syncHealth,
  }) async {
    final index = _pairedDevices.indexWhere((device) => device.deviceId == deviceId);
    if (index == -1) return;
    _pairedDevices[index] = _pairedDevices[index].copyWith(
      syncNotes: syncNotes,
      syncFinances: syncFinances,
      syncHealth: syncHealth,
    );
    await _saveDevicesToStorage();
    notifyListeners();
  }

  /// Prunes endpoints not seen or synced in over 30 days (always retains preferred endpoint).
  Future<int> pruneStaleEndpoints(String deviceId, {Duration maxAge = const Duration(days: 30)}) async {
    final index = _pairedDevices.indexWhere((d) => d.deviceId == deviceId);
    if (index == -1) return 0;
    final device = _pairedDevices[index];
    if (device.endpoints.length <= 1) return 0;
    final cutoff = DateTime.now().subtract(maxAge);
    final preferred = device.preferredEndpoint;
    final retained = device.endpoints.where((e) {
      if (preferred != null && e.ipAddress == preferred.ipAddress && e.port == preferred.port) {
        return true;
      }
      final latest = e.lastSeenAt ?? e.lastSyncedAt;
      return latest != null && latest.isAfter(cutoff);
    }).toList();
    final removedCount = device.endpoints.length - retained.length;
    if (removedCount > 0) {
      _pairedDevices[index] = device.copyWith(endpoints: retained);
      await _saveDevicesToStorage();
      notifyListeners();
    }
    return removedCount;
  }

  String generateNewPairCode() {
    _currentPairCode = _newPairCode();
    unawaited(_persistPairCodeAndRestart());
    notifyListeners();
    return _currentPairCode;
  }

  Future<void> _persistPairCodeAndRestart() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pairCodeKey, _currentPairCode);
    await startPrimaryHostServer();
  }

  Future<PairedDevice> pairNewDevice({
    required String deviceName,
    required String pairCode,
    String? targetIp,
    List<String>? candidateIps,
    int targetPort = P2pSyncService.httpSyncPort,
    String? remoteDeviceId,
    String role = 'PRIMARY',
  }) async {
    if (pairCode.trim().length != 6) {
      throw ArgumentError('A six-digit pair code is required.');
    }
    final rawTargetIp = (targetIp == null || targetIp.trim().isEmpty) ? 'relay' : targetIp.trim();
    final parsedTarget = P2pSyncService.parseTargetAddress(rawTargetIp, targetPort);
    var verifiedTargetIp = parsedTarget.$1;
    var verifiedTargetPort = parsedTarget.$2;
    final candidateCode = pairCode.trim();
    _status = SyncStatus.connecting;
    _lastMessage = 'Verifying ${deviceName.trim().isEmpty ? 'device' : deviceName}…';
    notifyListeners();

    var orderedTargetIps = <String>{
      verifiedTargetIp,
      if (candidateIps != null)
        ...candidateIps
            .map((ip) => P2pSyncService.sanitizeTargetIp(ip))
            .where((ip) => ip.isNotEmpty),
    }.toList();

    if (orderedTargetIps.length > 1) {
      final fastest = await _service.probeFastestReachableIp(
        orderedTargetIps,
        port: verifiedTargetPort,
      );
      if (fastest != null) {
        orderedTargetIps = [
          fastest,
          ...orderedTargetIps.where((ip) => ip != fastest),
        ];
      }
    }

    try {
      PairedDevice? verifiedRemoteDevice;
      Object? lastHandshakeError;
      for (int i = 0; i < orderedTargetIps.length; i++) {
        final candidateIp = orderedTargetIps[i];
        final isLastCandidate = i == orderedTargetIps.length - 1;
        try {
          verifiedRemoteDevice = await _service.sendPairHandshake(
            candidateCode,
            _localDeviceName,
            candidateIp,
            targetPort: verifiedTargetPort,
            allowRelayFallback: isLastCandidate,
          );
          if (verifiedRemoteDevice != null) {
            verifiedTargetIp = candidateIp;
            break;
          }
        } catch (e) {
          lastHandshakeError = e;
          final msg = e.toString().toLowerCase();
          // Stop immediately on wrong pair code or rate limit; only try alternate IPs on network reachability errors
          if (msg.contains('invalid pair code') || msg.contains('pair code mismatch') || msg.contains('rate limited')) {
            rethrow;
          }
        }
      }

      if (verifiedRemoteDevice == null) {
        if (lastHandshakeError != null) throw lastHandshakeError;
        _status = SyncStatus.error;
        _lastMessage = 'Could not verify device at $verifiedTargetIp. Confirm both devices are on the same Wi-Fi, Hotspot, or have internet for Relay sync.';
        notifyListeners();
        throw StateError(_lastMessage!);
      }

      _syncTrustedPairCodesWithService();
      if (_shouldHostServer && !_service.isHosting) {
        await startPrimaryHostServer();
      }
      final verifiedRemoteDeviceId = remoteDeviceId?.trim();
      final resolvedDeviceId = verifiedRemoteDevice.deviceId.trim().isNotEmpty
          ? verifiedRemoteDevice.deviceId.trim()
          : (verifiedRemoteDeviceId?.isNotEmpty == true ? verifiedRemoteDeviceId! : const Uuid().v4());

      final now = DateTime.now();
      final endpoints = <DeviceEndpoint>[
        ...verifiedRemoteDevice.endpoints,
        for (final extraIp in orderedTargetIps)
          if (extraIp != 'relay' && !verifiedRemoteDevice.endpoints.any((e) => e.ipAddress == extraIp))
            DeviceEndpoint(
              ipAddress: extraIp,
              port: verifiedTargetPort,
              lastSeenAt: now.subtract(const Duration(seconds: 5)),
            ),
        if (!verifiedRemoteDevice.endpoints.any((e) => e.ipAddress.startsWith('relay://')))
          DeviceEndpoint(
            ipAddress: 'relay://$resolvedDeviceId',
            port: P2pSyncService.httpSyncPort,
            networkLabel: 'Cross-Network Relay',
            lastSeenAt: now.subtract(const Duration(minutes: 1)),
          ),
      ];

      final device = PairedDevice(
        deviceId: resolvedDeviceId,
        deviceName: deviceName.trim().isEmpty ? verifiedRemoteDevice.deviceName : deviceName.trim(),
        pairCode: candidateCode,
        lastSyncedAt: null,
        transportMode: verifiedRemoteDevice.transportMode,
        endpoints: endpoints,
        role: role,
      );
      await _upsertDevice(device);
      _status = SyncStatus.completed;
      _lastMessage = 'Paired with ${device.deviceName}';
      notifyListeners();
      return device;
    } catch (e) {
      _status = SyncStatus.error;
      _lastMessage = e is StateError ? e.message : P2pSyncService.formatUserFriendlyErrorMessage(e, verifiedTargetIp);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> _upsertDevice(PairedDevice incoming) async {
    final index = _pairedDevices.indexWhere((device) => device.deviceId == incoming.deviceId);
    if (index == -1) {
      _pairedDevices.add(incoming);
    } else {
      final existing = _pairedDevices[index];
      var updated = existing.copyWith(
        deviceName: existing.isNameCustom ? existing.deviceName : incoming.deviceName,
        pairCode: incoming.pairCode.isEmpty ? existing.pairCode : incoming.pairCode,
        lastSyncedAt: incoming.lastSyncedAt ?? existing.lastSyncedAt,
        transportMode: incoming.transportMode,
        role: incoming.role,
      );
      for (final endpoint in incoming.endpoints) {
        updated = updated.withEndpoint(endpoint);
      }
      _pairedDevices[index] = updated;
    }
    await _saveDevicesToStorage();
    notifyListeners();
  }

  Future<void> unpairDevice(String deviceId) async {
    _pairedDevices.removeWhere((device) => device.deviceId == deviceId);
    await _saveDevicesToStorage();
    if (_pairedDevices.isEmpty && !_hostingScreenActive && _service.isHosting) {
      await _service.stopPrimaryHostServer();
      _status = SyncStatus.idle;
    }
    notifyListeners();
  }

  Future<void> removeEndpoint(String deviceId, String ipAddress) async {
    final index = _pairedDevices.indexWhere((device) => device.deviceId == deviceId);
    if (index == -1) return;
    final device = _pairedDevices[index];
    _pairedDevices[index] = device.copyWith(endpoints: device.endpoints.where((endpoint) => endpoint.ipAddress != ipAddress).toList());
    await _saveDevicesToStorage();
    notifyListeners();
  }

  Future<bool> sendTestPing({PairedDevice? device, String? targetIp}) async {
    final peer = device ?? (_pairedDevices.isEmpty ? null : _pairedDevices.first);
    if (peer == null) {
      _status = SyncStatus.error;
      _lastMessage = 'Test ping failed: no paired device available.';
      notifyListeners();
      return false;
    }

    final candidateCodes = <String>{
      if (peer.pairCode.trim().isNotEmpty) peer.pairCode.trim(),
      if (_currentPairCode.trim().isNotEmpty) _currentPairCode.trim(),
    }.toList();

    if (targetIp != null) {
      _lastMessage = 'Pinging $targetIp…';
      notifyListeners();
      SyncResult? result;
      for (final code in candidateCodes) {
        result = await _service.sendTestPing(targetIp, code);
        if (result.success) break;
      }
      if (result != null) {
        _handleSyncEvent(result);
        return result.success;
      }
      return false;
    }

    final endpoints = peer.sortedEndpoints;

    if (endpoints.isEmpty) {
      _status = SyncStatus.error;
      _lastMessage = 'Test ping failed: no endpoint available for ${peer.deviceName}.';
      notifyListeners();
      return false;
    }

    SyncResult? lastResult;
    for (final endpoint in endpoints) {
      _lastMessage = 'Pinging ${endpoint.ipAddress}…';
      notifyListeners();
      for (final code in candidateCodes) {
        final result = await _service.sendTestPing(endpoint.ipAddress, code, targetPort: endpoint.port);
        lastResult = result;
        if (result.success) {
          _handleSyncEvent(result);
          return true;
        }
        // Only try alternate pair codes if the failure was a pair code / auth mismatch
        final err = result.errorMessage ?? '';
        if (!err.contains('Pair Code') && !err.contains('401')) {
          break;
        }
      }
    }

    if (lastResult != null) {
      _handleSyncEvent(lastResult);
    }
    return false;
  }

  void triggerEventSync() {
    if (!_isAutoSyncEnabled || _pairedDevices.isEmpty) return;
    _eventDebounceTimer?.cancel();
    _eventDebounceTimer = Timer(const Duration(seconds: 3), () => unawaited(syncAllPairedDevices()));
  }

  Future<SyncResult> syncNow({Function()? onCompleted}) => syncAllPairedDevices(onCompleted: onCompleted);

  Future<SyncResult> syncAllPairedDevices({Function()? onCompleted}) async {
    if (_pairedDevices.isEmpty) return SyncResult(success: false, errorMessage: 'No paired devices available.');
    SyncResult? lastSuccess;
    String? lastError;
    for (final device in _pairedDevices) {
      final result = await syncDevice(device, onCompleted: onCompleted);
      if (result.success) {
        lastSuccess = result;
      } else {
        lastError = result.errorMessage;
      }
    }
    return lastSuccess ?? SyncResult(success: false, errorMessage: lastError ?? 'No paired devices were reachable.');
  }

  Future<SyncResult> syncDevice(PairedDevice device, {Function()? onCompleted}) async {
    if (device.endpoints.isEmpty) {
      return SyncResult(success: false, errorMessage: 'No saved endpoint for ${device.deviceName}. Scan its QR code again.');
    }
    _status = SyncStatus.syncing;
    notifyListeners();
    SyncResult? lastFailure;
    final candidateCodes = <String>{
      if (device.pairCode.trim().isNotEmpty) device.pairCode.trim(),
      if (_currentPairCode.trim().isNotEmpty) _currentPairCode.trim(),
    }.toList();

    try {
      var endpoints = device.sortedEndpoints;
      final lanEndpoints = endpoints
          .where((e) => !e.ipAddress.startsWith('relay') && e.ipAddress.toLowerCase() != 'relay')
          .toList();
      if (lanEndpoints.length > 1) {
        final fastestIp = await _service.probeFastestReachableIp(
          lanEndpoints.map((e) => e.ipAddress).toList(),
        );
        if (fastestIp != null) {
          endpoints = [
            ...endpoints.where((e) => e.ipAddress == fastestIp),
            ...endpoints.where((e) => e.ipAddress != fastestIp),
          ];
        }
      }

      final hasExplicitRelayEndpoint = endpoints.any(
        (e) => e.ipAddress.startsWith('relay://') || e.ipAddress.toLowerCase() == 'relay',
      );
      for (int i = 0; i < endpoints.length; i++) {
        final endpoint = endpoints[i];
        final isLastEndpoint = i == endpoints.length - 1;
        final shouldAllowRelayFallback = !hasExplicitRelayEndpoint && isLastEndpoint;
        for (final code in candidateCodes) {
          final result = await _service.syncBiDirectional(
            endpoint.ipAddress,
            code,
            targetPort: endpoint.port,
            allowRelayFallback: shouldAllowRelayFallback,
            syncNotes: device.syncNotes,
            syncFinances: device.syncFinances,
            syncHealth: device.syncHealth,
            conflictBaseline: device.lastSyncedAt,
          );
          if (result.success) {
            final index = _pairedDevices.indexWhere((item) => item.deviceId == device.deviceId);
            if (index != -1) {
              _pairedDevices[index] = _pairedDevices[index]
                  .withEndpoint(endpoint.copyWith(lastSeenAt: DateTime.now(), lastSyncedAt: DateTime.now()))
                  .copyWith(
                    pairCode: code,
                    lastSyncedAt: DateTime.now(),
                    transportMode: result.transportUsed,
                  );
              await _saveDevicesToStorage();
            }
            _status = SyncStatus.completed;
            _lastSyncedAt = DateTime.now();
            _lastMessage = 'Synced with ${device.deviceName}';
            if (onCompleted != null) onCompleted();
            notifyListeners();
            return result;
          }
          lastFailure = result;
          // Only try alternate pair codes if the failure was a pair code / auth mismatch
          final err = result.errorMessage ?? '';
          if (!err.contains('Pair Code') && !err.contains('401')) {
            break;
          }
        }
      }
      _status = SyncStatus.error;
      _lastMessage = lastFailure?.errorMessage ?? 'Sync failed';
      notifyListeners();
      return lastFailure ?? SyncResult(success: false, errorMessage: _lastMessage);
    } catch (e) {
      _status = SyncStatus.error;
      _lastMessage = P2pSyncService.formatUserFriendlyErrorMessage(e);
      notifyListeners();
      return SyncResult(success: false, errorMessage: _lastMessage);
    }
  }

  Future<SyncResult> syncBiDirectional({String? targetIp, Function()? onCompleted}) {
    if (targetIp == null) {
      return syncAllPairedDevices(onCompleted: onCompleted);
    }
    final cleanTargetIp = P2pSyncService.sanitizeTargetIp(targetIp);
    final device = _pairedDevices.cast<PairedDevice?>().firstWhere(
          (item) =>
              item?.endpoints.any(
                (endpoint) => P2pSyncService.sanitizeTargetIp(endpoint.ipAddress) == cleanTargetIp,
              ) ??
              false,
          orElse: () => null,
        );
    if (device == null) return Future.value(SyncResult(success: false, errorMessage: 'No paired device endpoint is available.'));
    return syncDevice(device, onCompleted: onCompleted);
  }

  Future<SyncResult> pullFromPrimary({String? targetIp, Function()? onCompleted}) async {
    final cleanTargetIp = targetIp == null ? null : P2pSyncService.sanitizeTargetIp(targetIp);
    final device = cleanTargetIp == null
        ? (_pairedDevices.isEmpty ? null : _pairedDevices.first)
        : _pairedDevices.cast<PairedDevice?>().firstWhere(
              (item) =>
                  item?.endpoints.any(
                    (endpoint) => P2pSyncService.sanitizeTargetIp(endpoint.ipAddress) == cleanTargetIp,
                  ) ??
                  false,
              orElse: () => null,
            );
    final endpoint = device?.preferredEndpoint;
    if (device == null || endpoint == null) return SyncResult(success: false, errorMessage: 'Primary device endpoint unavailable.');
    final result = await _service.pullMasterFromPrimary(endpoint.ipAddress, device.pairCode, targetPort: endpoint.port);
    if (result.success && onCompleted != null) onCompleted();
    return result;
  }

  Future<void> _saveDevicesToStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final unique = <String, PairedDevice>{for (final device in _pairedDevices) device.deviceId: device};
    _pairedDevices = unique.values.toList();
    _syncTrustedPairCodesWithService();
    await prefs.setString(_storageKey, json.encode(_pairedDevices.map((device) => device.toMap()).toList()));
  }
}