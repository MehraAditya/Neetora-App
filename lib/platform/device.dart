import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the offline exam needs to know about the phone: the connection, and on iPhone and iPad
/// also Guided Access and screen capture (docs/offline-mock-ios.md).
class OfflineStatus {
  const OfflineStatus({
    required this.airplane,
    required this.wifi,
    required this.online,
    this.ios = false,
    this.guidedAccess = false,
    this.captured = false,
  });

  /// Android: the airplane-mode switch. iOS can't read it, so there it means "no network at all".
  final bool airplane;
  final bool wifi;

  /// Any way online. On iOS this also covers mobile data or Wi-Fi switched off for Neetora only,
  /// since other apps on the phone stay online.
  final bool online;

  /// Status from an iPhone or iPad: Guided Access and screen capture apply.
  final bool ios;

  /// iOS: Guided Access is on (the app can't start it itself).
  final bool guidedAccess;

  /// iOS: the screen is being recorded, mirrored or sent over AirPlay.
  final bool captured;

  /// No internet: Android needs airplane mode on, Wi-Fi off and no network of any kind
  /// (data, tethering, VPN); iOS needs every interface to be down.
  bool get offline => airplane && !wifi && !online;

  /// Everything the exam needs.
  bool get ok => offline && (!ios || (guidedAccess && !captured));

  /// The first thing the student has to fix, in plain words, or null when all is well.
  String? get problem {
    if (ios) {
      if (!offline) return 'Turn on airplane mode, or turn off Wi-Fi and mobile data for the whole phone (not only for Neetora).';
      if (!guidedAccess) return 'Turn on Guided Access: Settings → Accessibility → Guided Access, then triple-click the side or Home button here in Neetora.';
      if (captured) return 'Stop screen recording, AirPlay or screen mirroring.';
      return null;
    }
    if (!airplane) return 'Turn on airplane mode.';
    if (wifi) return 'Turn off Wi-Fi.';
    if (online) return 'Turn off every internet connection (mobile data, hotspot, VPN).';
    return null;
  }

  /// Short label stored with a violation.
  String get violation {
    if (ios) return !offline ? 'online' : (!guidedAccess ? 'guided_access_off' : 'screen_captured');
    return !airplane ? 'airplane_off' : (wifi ? 'wifi_on' : 'online');
  }
}

/// Device checks used by offline Full-Length Mocks. [instance] is swapped for a fake in tests.
abstract class DeviceGuard {
  static DeviceGuard instance = kIsWeb
      ? _NoDeviceGuard()
      : Platform.isAndroid
          ? _AndroidDeviceGuard()
          : Platform.isIOS
              ? _IosDeviceGuard()
              : _NoDeviceGuard();

  /// Running on an iPhone or iPad: Guided Access instead of Do Not Disturb, no settings links.
  static bool get ios => !kIsWeb && Platform.isIOS;

  /// Whether this phone supports the offline exam checks (Android, iPhone and iPad).
  bool get supported;
  Future<OfflineStatus> offlineStatus();

  /// Android only: iOS has no public link to these pages, so there they do nothing.
  Future<void> openAirplaneSettings();
  Future<void> openWifiSettings();

  /// Milliseconds since the phone booted: counts while the app is closed and can't be changed
  /// in settings. The exam clock runs on this, never on the phone's date and time.
  Future<int> elapsedRealtimeMs();

  /// Changes when the phone restarts (-1 if unknown).
  Future<int> bootCount();

  /// Blocks screenshots and screen recording (proctored mocks). Android only: iOS can't block
  /// them, so there the paper is hidden while the screen is captured instead.
  Future<void> setSecure(bool on);
}

class _AndroidDeviceGuard implements DeviceGuard {
  static const _channel = MethodChannel('neetora/device');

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

/// iPhone and iPad. Native side: ios/Runner/AppDelegate.swift. No Do Not Disturb step and no
/// settings links (iOS allows neither); Guided Access and screen capture are checked instead.
class _IosDeviceGuard implements DeviceGuard {
  static const _channel = MethodChannel('neetora/device');

  @override
  bool get supported => true;

  @override
  Future<OfflineStatus> offlineStatus() async {
    final m = await _channel.invokeMapMethod<String, bool>('offlineStatus') ?? const {};
    return OfflineStatus(
      airplane: m['airplane'] ?? false,
      wifi: m['wifi'] ?? false,
      online: m['online'] ?? true,
      ios: true,
      guidedAccess: m['guidedAccess'] ?? false,
      captured: m['captured'] ?? false,
    );
  }

  @override
  Future<void> openAirplaneSettings() async {}

  @override
  Future<void> openWifiSettings() async {}

  /// `mach_continuous_time()`: keeps counting while the phone sleeps.
  @override
  Future<int> elapsedRealtimeMs() async => await _channel.invokeMethod<int>('elapsedRealtime') ?? 0;

  /// iOS has no boot counter: the boot time (`sysctl kern.boottime`, seconds) changes on restart.
  @override
  Future<int> bootCount() async => await _channel.invokeMethod<int>('bootCount') ?? -1;

  @override
  Future<void> setSecure(bool on) async {}
}

/// Platforms without the checks (web, desktop). Treated as always offline-ready.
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
