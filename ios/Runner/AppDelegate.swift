import Flutter
import UIKit
import UserNotifications
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// The wake-up push (lot 6e4b, docs/adr/0019): `register` asks APNs for
  /// a device token, `token` gives a new one to Dart, `wake` asks Dart for
  /// one round of the family sync. A wake-up carries nothing, and nothing
  /// of it is read here.
  private var pushChannel: FlutterMethodChannel?
  private var pendingToken: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Reminders (lot 2b): shown even while the app is open.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    // The family sync in the background (lot 6e4, docs/adr/0018): the
    // handler of the app refresh task is registered before the launch ends,
    // as BGTaskScheduler requires, and the engine of the task gets the
    // plugins (the database, the secure store, libsodium).
    WorkmanagerPlugin.registerLaunchHandlers()
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "HousecairnPush")
    else { return }
    let channel = FlutterMethodChannel(
      name: "app.housecairn.mobile/push", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "register":
        // A background notification needs no permission of the person.
        self?.pendingToken = result
        UIApplication.shared.registerForRemoteNotifications()
      case "unregister":
        UIApplication.shared.unregisterForRemoteNotifications()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    pushChannel = channel
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    let token = deviceToken.map { String(format: "%02x", $0) }.joined()
    if let pending = pendingToken {
      pendingToken = nil
      pending(token)
    } else {
      pushChannel?.invokeMethod("token", arguments: token)
    }
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    // Nothing of the error in a log; the app keeps the background sync.
    if let pending = pendingToken {
      pendingToken = nil
      pending(nil)
    }
  }

  override func application(
    _ application: UIApplication,
    didReceiveRemoteNotification userInfo: [AnyHashable: Any],
    fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
  ) {
    guard let channel = pushChannel else {
      completionHandler(.noData)
      return
    }
    // One round, within the 30 seconds iOS gives: the round of the
    // background task stops at 25 (docs/adr/0018).
    channel.invokeMethod("wake", arguments: nil) { answer in
      completionHandler((answer as? Bool) == true ? .newData : .failed)
    }
  }
}
