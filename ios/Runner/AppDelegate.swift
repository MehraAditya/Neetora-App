import Flutter
import Network
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let deviceGuard = DeviceGuard()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NeetoraDeviceGuard") {
      deviceGuard.attach(to: registrar.messenger())
    }
  }
}

/// Device checks for offline Full-Length Mocks on iPhone and iPad (docs/offline-mock-ios.md).
/// Dart side: lib/platform/device.dart, channel "neetora/device". The app polls `offlineStatus`
/// every second, so state is read on demand rather than pushed.
final class DeviceGuard {
  private let monitor = NWPathMonitor()
  /// Latest path from the monitor; nil until its first update (treated as online).
  private var path: NWPath?
  private var channel: FlutterMethodChannel?

  init() {
    monitor.pathUpdateHandler = { [weak self] path in self?.path = path }
    monitor.start(queue: .main)
  }

  deinit {
    monitor.cancel()
  }

  func attach(to messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "neetora/device", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(FlutterMethodNotImplemented) }
      self.handle(call, result: result)
    }
    self.channel = channel
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "offlineStatus":
      result(offlineStatus())
    case "elapsedRealtime":
      result(Self.elapsedRealtimeMs())
    case "bootCount":
      result(Self.bootTimeSec())
    case "openAirplaneSettings", "openWifiSettings", "setSecure":
      // iOS has no public link to these settings and can't block screenshots.
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// `airplane` here means "no network at all": iOS doesn't let apps read the switch.
  private func offlineStatus() -> [String: Bool] {
    let offline = path.map(Self.isOffline) ?? false
    return [
      "airplane": offline,
      "wifi": !offline && (path?.usesInterfaceType(.wifi) ?? false),
      "online": !offline,
      "guidedAccess": UIAccessibility.isGuidedAccessEnabled,
      "captured": Self.screenCaptured(),
    ]
  }

  /// Offline only when the path is unsatisfied for every interface. Mobile data or Wi-Fi turned
  /// off for Neetora alone doesn't count: the rest of the phone is still online.
  private static func isOffline(_ path: NWPath) -> Bool {
    guard path.status == .unsatisfied else { return false }
    switch path.unsatisfiedReason {
    case .cellularDenied, .wifiDenied:
      return false
    default:
      return true
    }
  }

  /// Screen recording, AirPlay or mirroring in any of the app's scenes.
  private static func screenCaptured() -> Bool {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    return scenes.contains { scene in
      if #available(iOS 17.0, *) {
        return scene.traitCollection.sceneCaptureState == .active
      }
      return scene.screen.isCaptured
    }
  }

  /// Milliseconds since boot, counting while the phone sleeps (like Android's elapsedRealtime).
  private static func elapsedRealtimeMs() -> Int {
    var info = mach_timebase_info_data_t()
    mach_timebase_info(&info)
    let ns = Double(mach_continuous_time()) * Double(info.numer) / Double(info.denom)
    return Int(ns / 1_000_000)
  }

  /// Boot time in seconds since 1970, which changes when the phone restarts; -1 if unknown.
  /// Stands in for Android's boot count. Note: iOS shifts it when the clock is set by hand.
  private static func bootTimeSec() -> Int {
    var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]
    var boot = timeval()
    var size = MemoryLayout<timeval>.size
    guard sysctl(&mib, 2, &boot, &size, nil, 0) == 0, boot.tv_sec > 0 else { return -1 }
    return Int(boot.tv_sec)
  }
}
