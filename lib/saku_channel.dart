import 'package:flutter/services.dart';

/// Jembatan ke kode native Android (Kotlin).
class SakuChannel {
  static final MethodChannel folder = const MethodChannel('saku/folder');
  static final MethodChannel apps = const MethodChannel('saku/apps');
  static final MethodChannel widget = const MethodChannel('saku/widget');
  static final EventChannel notifStream = const EventChannel('saku/notifs');

  static Future<bool> pickFolder() async {
    try {
      final ok = await folder.invokeMethod<bool>('pick') ?? false;
      return ok;
    } on PlatformException {
      return false;
    }
  }

  static Future<String?> folderName() async =>
      folder.invokeMethod<String>('name');

  static Future<bool> folderReady() async {
    try {
      return await folder.invokeMethod<bool>('ready') ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> ensureFiles() async {
    try {
      return await folder.invokeMethod<bool>('ensure') ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<String?> readFile(String name) async {
    try {
      return await folder.invokeMethod<String>('read', {'name': name});
    } on PlatformException {
      return null;
    }
  }

  static Future<bool> writeFile(String name, String content) async {
    try {
      return await folder.invokeMethod<bool>('write', {
            'name': name,
            'content': content,
          }) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  /// Daftar aplikasi yang bisa dipilih untuk tombol notifikasi.
  static Future<List<Map<String, String>>> listInstalledApps() async {
    try {
      final raw = await apps.invokeMethod<List<dynamic>>('list');
      return (raw ?? [])
          .map((e) => (e as Map).cast<String, Object>())
          .map(
            (m) => <String, String>{
              'package': m['package']?.toString() ?? '',
              'label': m['label']?.toString() ?? '',
            },
          )
          .toList();
    } on PlatformException {
      return <Map<String, String>>[];
    }
  }

  static Future<bool> notifAccessGranted() async {
    try {
      return await apps.invokeMethod<bool>('notifAccess') ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> openNotifAccessSettings() =>
      _request('openNotifSettings');

  static Future<bool> sendTestNotification() => _request('testNotif');

  static Future<bool> listenerConnected() => _request('listenerConnected');
  static Future<bool> statusEnabled() => _request('statusEnabled');
  static Future<bool> receiptsEnabled() => _request('receiptsEnabled');
  static Future<bool> setReceiptsEnabled(bool enabled) =>
      _request('setReceiptsEnabled', {'enabled': enabled});
  static Future<bool> setStatusEnabled(bool enabled) =>
      _request('setStatusEnabled', {'enabled': enabled});
  static Future<bool> batteryUnrestricted() => _request('batteryUnrestricted');
  static Future<bool> openBatterySettings() => _request('openBatterySettings');
  static Future<bool> pinWidget() => _request('pinWidget');
  static Future<void> syncNotifications() => apps.invokeMethod<void>('sync');
  static Future<void> acknowledge(String receipt) =>
      apps.invokeMethod<void>('ack', receipt);

  static Future<bool> _request(String method, [Object? arguments]) async {
    try {
      return await apps.invokeMethod<bool>(method, arguments) ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<List<String>?> getWhitelist() async {
    try {
      return await apps.invokeListMethod<String>('getWhitelist');
    } on PlatformException {
      return null;
    }
  }

  static Future<bool> setWhitelist(List<String> packages) =>
      _request('setWhitelist', {'packages': packages});

  static Future<void> updateWidget(int totalToday) async {
    try {
      await widget.invokeMethod<void>('update', {'totalToday': totalToday});
    } on PlatformException {
      // abaikan
    }
  }
}
