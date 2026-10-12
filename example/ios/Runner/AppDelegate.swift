import Flutter
import OSLog
import Security
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RevFoxExampleHarness") {
      Harness.register(with: registrar.messenger())
    }
  }
}

/// What the Dart harness needs natively: logging under the same subsystem as
/// the native example, and wiping the SDK's storage, which it has no API for.
enum Harness {
  static let log = Logger(subsystem: "com.revfox.example", category: "Harness")

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.revfox.example/harness",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "resetLocalState":
        resetLocalState()
        result(nil)
      case "log":
        let message = args["message"] as? String ?? ""
        switch args["level"] as? String {
        case "error": log.error("\(message, privacy: .public)")
        case "warn": log.warning("\(message, privacy: .public)")
        default: log.notice("\(message, privacy: .public)")
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Wipes what the SDK persists, so an anonymous first launch can be
  /// reproduced without reinstalling the app.
  private static func resetLocalState() {
    let defaults = UserDefaults.standard
    for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("revfox.") {
      defaults.removeObject(forKey: key)
    }

    SecItemDelete(
      [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.revfox.sdk",
      ] as CFDictionary
    )
  }
}
