import Cocoa
import FlutterMacOS
import UserNotifications

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerNotices(flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  /// Avisos del sistema. macOS pide permiso la primera vez.
  private func registerNotices(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "vertiz/notice", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "show", let text = call.arguments as? [String: String] else {
        return result(FlutterMethodNotImplemented)
      }
      let center = UNUserNotificationCenter.current()
      center.requestAuthorization(options: [.alert, .sound]) { allowed, _ in
        if allowed {
          let content = UNMutableNotificationContent()
          content.title = text["title"] ?? ""
          content.body = text["body"] ?? ""
          content.sound = .default
          center.add(
            UNNotificationRequest(
              identifier: UUID().uuidString, content: content, trigger: nil))
        }
        DispatchQueue.main.async { result(allowed) }
      }
    }
  }
}
