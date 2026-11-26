import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the offline exam needs to know about the connection.
class OfflineStatus {
  const OfflineStatus({required this.airplane, required this.wifi, required this.online});
  final bool airplane;
  final bool wifi;
  final bool online;

  /// Airplane mode on, Wi-Fi off and no network of any kind (data, tethering, VPN).
  bool get ok => airplane && !wifi && !online;

  /// The first thing the student has to fix, in plain words, or null when all is well.
  String? get problem {
    if (!airplane) return 'Turn on airplane mode.';
    if (wifi) return 'Turn off Wi-Fi.';
    if (online) return 'Turn off every internet connection (mobile data, hotspot, VPN).';
    return null;
  }

  /// Short label stored with a violation.
  String get violation => !airplane ? 'airplane_off' : (wifi ? 'wifi_on' : 'online');
}

/// Device checks used by offline Full-Length Mocks. [instance] is swapped for a fake in tests.
abstract class DeviceGuard {
  static DeviceGuard instance = (!kIsWeb && Platform.isAndroid) ? _AndroidDeviceGuard() : _NoDeviceGuard();

  /// Whether this phone supports the offline exam checks (Android for now).
  bool get supported;
  Future<OfflineStatus> offlineStatus();
  Future<void> openAirplaneSettings();
  Future<void> openWifiSettings();

  /// Milliseconds since the phone booted: counts while the app is closed and can't be changed
  /// in settings. The exam clock runs on this, never on the phone's date and time.
  Future<int> elapsedRealtimeMs();

  /// Changes when the phone restarts (-1 if unknown).
  Future<int> bootCount();

  /// Blocks screenshots and screen recording (proctored mocks).
  Future<void> setSecure(bool on);
}

class _AndroidDeviceGuard implements DeviceGuard {
  static const _channel = MethodChannel('byd_prep/device');

  @override
  bool get supported => true;

  @override
  Future<OfflineStatus> offlineStatus() async {
    final m = await _channel.invokeMapMethod<String, bool>('offlineStatus') ?? const {};
    return OfflineStatus(airplane: m['airplane'] ?? false, wifi: m['wifi'] ?? false, online: m['online'] ?? false);
  }

  @override
  Future<void> openAirplaneSettings() => _channel.invokeMethod<void>('openAirplaneSettings');

  @override
  Future<void> openWifiSettings() => _channel.invokeMethod<void>('openWifiSettings');

  @override
  Future<int> elapsedRealtimeMs() async => await _channel.invokeMethod<int>('elapsedRealtime') ?? 0;

  @override
  Future<int> bootCount() async => await _channel.invokeMethod<int>('bootCount') ?? -1;

  @override
  Future<void> setSecure(bool on) => _channel.invokeMethod<void>('setSecure', on);
}

/// Platforms without the checks (iPhone design comes later). Treated as always offline-ready.
class _NoDeviceGuard implements DeviceGuard {
  final _clock = Stopwatch()..start();

  @override
  bool get supported => false;

  @override
  Future<OfflineStatus> offlineStatus() async => const OfflineStatus(airplane: true, wifi: false, online: false);

  @override
  Future<void> openAirplaneSettings() async {}

  @override
  Future<void> openWifiSettings() async {}

  @override
  Future<int> elapsedRealtimeMs() async => _clock.elapsedMilliseconds;

  @override
  Future<int> bootCount() async => -1;

  @override
  Future<void> setSecure(bool on) async {}
}
