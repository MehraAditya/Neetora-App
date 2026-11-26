import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Do Not Disturb during full-length mocks (Android). A mock can't start until the student has
/// allowed BYD Prep to manage Do Not Disturb; it's switched on for the exam and the phone's own
/// mode is put back afterwards. Native side: android/.../MainActivity.kt.
///
/// iPhones don't let apps change Focus or Do Not Disturb, so there it isn't required.
abstract final class ExamFocus {
  static const _channel = MethodChannel('byd_prep/exam_focus');

  /// Whether this phone needs (and supports) the Do Not Disturb step before a mock.
  static bool get required => !kIsWeb && Platform.isAndroid;

  /// Whether the student has allowed BYD Prep to turn on Do Not Disturb.
  static Future<bool> hasAccess() async {
    if (!required) return true;
    try {
      return await _channel.invokeMethod<bool>('hasAccess') ?? false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens the system page where the student switches BYD Prep on.
  static Future<void> openAccessSettings() async {
    if (required) await _channel.invokeMethod<void>('openAccessSettings');
  }

  /// Switches Do Not Disturb on (alarms still ring). Returns false if it couldn't.
  static Future<bool> start() async {
    if (!required) return true;
    try {
      return await _channel.invokeMethod<bool>('start') ?? false;
    } on PlatformException {
      return false;
    }
  }

  /// Puts back the mode the phone was in before the exam. Safe to call any time: it does
  /// nothing unless the app switched Do Not Disturb on itself.
  static Future<void> stop() async {
    if (!required) return;
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException {
      // Nothing to restore.
    }
  }
}
