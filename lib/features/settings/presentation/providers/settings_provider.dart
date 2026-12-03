import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsState {
  final String networkPath;
  final String deviceId;
  final String smbUser;
  final String smbPass;
  final DateTime? lastSync;
  final bool isNetworkEnabled;
  final String lastExternalPath;       // URI SAF o path del filesystem
  final String lastExternalDisplayName; // Nombre legible del destino

  SettingsState({
    required this.networkPath,
    required this.deviceId,
    required this.smbUser,
    required this.smbPass,
    this.lastSync,
    this.isNetworkEnabled = true,
    this.lastExternalPath = '',
    this.lastExternalDisplayName = '',
  });

  SettingsState copyWith({
    String? networkPath,
    String? deviceId,
    String? smbUser,
    String? smbPass,
    DateTime? lastSync,
    bool? isNetworkEnabled,
    String? lastExternalPath,
    String? lastExternalDisplayName,
  }) {
    return SettingsState(
      networkPath: networkPath ?? this.networkPath,
      deviceId: deviceId ?? this.deviceId,
      smbUser: smbUser ?? this.smbUser,
      smbPass: smbPass ?? this.smbPass,
      lastSync: lastSync ?? this.lastSync,
      isNetworkEnabled: isNetworkEnabled ?? this.isNetworkEnabled,
      lastExternalPath: lastExternalPath ?? this.lastExternalPath,
      lastExternalDisplayName: lastExternalDisplayName ?? this.lastExternalDisplayName,
    );
  }
}

class SettingsNotifier extends Notifier<SettingsState> {
  late SharedPreferences _prefs;
  static const _keyNetworkPath = 'network_path';
  static const _keyDeviceId = 'device_id';
  static const _keySmbUser = 'smb_user';
  static const _keySmbPass = 'smb_pass';
  static const _keyLastSync = 'last_sync';
  static const _keyNetworkEnabled = 'network_enabled';
  static const _keyLastExternalPath = 'last_external_path';
  static const _keyLastExternalDisplayName = 'last_external_display_name';

  @override
  SettingsState build() {
    return SettingsState(
      networkPath: '',
      deviceId: 'TABLET-01',
      smbUser: 'mx.sfis',
      smbPass: 'TpvAoc2010',
    );
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final lastSyncStr = _prefs.getString(_keyLastSync);
    state = SettingsState(
      networkPath: _prefs.getString(_keyNetworkPath) ?? '',
      deviceId: _prefs.getString(_keyDeviceId) ?? 'TABLET-01',
      smbUser: _prefs.getString(_keySmbUser) ?? 'mx.sfis',
      smbPass: _prefs.getString(_keySmbPass) ?? 'TpvAoc2010',
      lastSync: lastSyncStr != null ? DateTime.parse(lastSyncStr) : null,
      isNetworkEnabled: _prefs.getBool(_keyNetworkEnabled) ?? true,
      lastExternalPath: _prefs.getString(_keyLastExternalPath) ?? '',
      lastExternalDisplayName: _prefs.getString(_keyLastExternalDisplayName) ?? '',
    );
  }

  Future<void> setNetworkPath(String path) async {
    await _prefs.setString(_keyNetworkPath, path);
    state = state.copyWith(networkPath: path);
  }

  Future<void> setDeviceId(String id) async {
    await _prefs.setString(_keyDeviceId, id);
    state = state.copyWith(deviceId: id);
  }

  Future<void> setCredentials(String user, String pass) async {
    await _prefs.setString(_keySmbUser, user);
    await _prefs.setString(_keySmbPass, pass);
    state = state.copyWith(smbUser: user, smbPass: pass);
  }

  Future<void> updateLastSync() async {
    final now = DateTime.now();
    await _prefs.setString(_keyLastSync, now.toIso8601String());
    state = state.copyWith(lastSync: now);
  }

  Future<void> setNetworkEnabled(bool value) async {
    await _prefs.setBool(_keyNetworkEnabled, value);
    state = state.copyWith(isNetworkEnabled: value);
  }

  Future<void> setLastExternalPath(String path) async {
    await _prefs.setString(_keyLastExternalPath, path);
    state = state.copyWith(lastExternalPath: path);
  }

  Future<void> setLastExternalDisplayName(String name) async {
    await _prefs.setString(_keyLastExternalDisplayName, name);
    state = state.copyWith(lastExternalDisplayName: name);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(() {
  return SettingsNotifier();
});
