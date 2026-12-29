import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let key = mapsKey { GMSServices.provideAPIKey(key) }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// The Maps key comes from the same --dart-define-from-file as the Dart code.
  private var mapsKey: String? {
    let name = "GOOGLE_MAPS_API_KEY="
    let defines = Bundle.main.object(forInfoDictionaryKey: "DartDefines") as? String ?? ""
    return defines.split(separator: ",")
      .compactMap { Data(base64Encoded: String($0)) }
      .compactMap { String(data: $0, encoding: .utf8) }
      .first { $0.hasPrefix(name) }
      .map { String($0.dropFirst(name.count)) }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
