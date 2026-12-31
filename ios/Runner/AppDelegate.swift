import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let center = UNUserNotificationCenter.current()
  private var reminders: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    center.delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "freshkeep/reminders",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    reminders = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      switch call.method {
      case "permission":
        self.center.getNotificationSettings { settings in
          let state: String
          switch settings.authorizationStatus {
          case .notDetermined: state = "미결정"
          case .denied: state = "거부됨"
          default: state = "허용됨"
          }
          DispatchQueue.main.async { result(state) }
        }
      case "request":
        self.center.requestAuthorization(options: [.alert, .sound]) { ok, _ in
          DispatchQueue.main.async { result(ok ? "허용됨" : "거부됨") }
        }
      case "settings":
        if let url = URL(string: UIApplication.openSettingsURLString) {
          UIApplication.shared.open(url)
        }
        result(nil)
      case "schedule":
        guard let jobs = call.arguments as? [[String: Any]] else {
          result(FlutterError(code: "ARGUMENT", message: nil, details: nil))
          return
        }
        self.replace(jobs, result)
      case "test":
        let content = UNMutableNotificationContent()
        content.title = "FreshKeep"
        content.body = "테스트 알림이 도착했어요."
        content.sound = .default
        self.center.add(UNNotificationRequest(identifier: "test", content: content, trigger: nil)) { error in
          DispatchQueue.main.async {
            if error != nil { result(FlutterError(code: "TEST", message: nil, details: nil)) }
            else { result(nil) }
          }
        }
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private func replace(_ jobs: [[String: Any]], _ result: @escaping FlutterResult) {
    var requests = [UNNotificationRequest]()
    for job in jobs {
      guard let id = job["id"] as? NSNumber, let at = job["at"] as? NSNumber,
        let title = job["title"] as? String, let body = job["body"] as? String else { continue }
      let date = Date(timeIntervalSince1970: at.doubleValue / 1000)
      guard date > Date() else { continue }
      let components = Calendar.current.dateComponents([.year,.month,.day,.hour,.minute], from: date)
      let content = UNMutableNotificationContent()
      content.title = title
      content.body = body
      content.sound = .default
      let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
      requests.append(UNNotificationRequest(identifier: "stock-\(id)", content: content, trigger: trigger))
    }
    let desired = requests
    center.getPendingNotificationRequests { [center] old in
      let ids = Set(desired.map { $0.identifier })
      let obsolete = old.map { $0.identifier }.filter { $0.hasPrefix("stock-") && !ids.contains($0) }
      center.removePendingNotificationRequests(withIdentifiers: obsolete)
      let group = DispatchGroup()
      for request in desired {
        group.enter()
        center.add(request) { _ in group.leave() }
      }
      group.notify(queue: .main) {
        center.getPendingNotificationRequests { pending in
          let valid = desired.allSatisfy { request in
            pending.contains { $0.identifier == request.identifier &&
              $0.content.body == request.content.body &&
              ($0.trigger as? UNCalendarNotificationTrigger)?.dateComponents ==
              (request.trigger as? UNCalendarNotificationTrigger)?.dateComponents }
          }
          DispatchQueue.main.async {
            if valid { result(nil) }
            else { result(FlutterError(code: "SCHEDULE", message: nil, details: nil)) }
          }
        }
      }
    }
  }

  override func userNotificationCenter(_ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
    if #available(iOS 14.0, *) { completionHandler([.banner, .sound]) }
    else { completionHandler([.alert, .sound]) }
  }
}
