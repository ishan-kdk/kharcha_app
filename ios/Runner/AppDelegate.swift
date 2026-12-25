import Flutter
import UIKit
import LocalAuthentication
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(name: "com.kharcha.app/device", binaryMessenger: controller.binaryMessenger)
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "authenticate":
          let auth = LAContext()
          var error: NSError?
          if auth.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            auth.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock Kharcha") { success, _ in
              DispatchQueue.main.async { result(success) }
            }
          } else { result(false) }
        case "requestNotifications":
          UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { allowed, _ in
            DispatchQueue.main.async { result(allowed) }
          }
        case "scheduleReminders":
          let center = UNUserNotificationCenter.current()
          center.removeAllPendingNotificationRequests()
          let rows = call.arguments as? [[String:Any]] ?? []
          for row in rows.prefix(48) {
            guard let id = row["id"] as? String, let time = row["time"] as? NSNumber else { continue }
            let seconds = time.doubleValue/1000 - Date().timeIntervalSince1970
            if seconds <= 0 { continue }
            let content = UNMutableNotificationContent()
            content.title = "Kharcha reminder"
            let kind = row["type"] as? String
            content.body = kind == "budget" ? "Review your budget progress." : kind == "goal" ? "A savings goal needs your attention." : "A bill is due. Open Kharcha to review it."
            content.sound = .default
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1,seconds), repeats: false)))
          }
          result(true)
        default: result(FlutterMethodNotImplemented)
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
