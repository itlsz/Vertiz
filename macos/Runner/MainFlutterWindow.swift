import Cocoa
import FlutterMacOS
import UserNotifications

class MainFlutterWindow: NSWindow {
  private var links: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerNotices(flutterViewController.engine.binaryMessenger)
    registerLinks(flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  /// Los enlaces que se sueltan sobre la ventana y el que se haya copiado.
  private func registerLinks(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "vertiz/links", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "copied" else { return result(FlutterMethodNotImplemented) }
      let pasteboard = NSPasteboard.general
      let copy = pasteboard.changeCount
      // Solo pregunta si parece un enlace: leerlo haría que macOS avisara.
      if #available(macOS 15.4, *) {
        Task { @MainActor in
          let found = try? await pasteboard.detectedPatterns(for: [\.probableWebURL])
          result(found?.contains(\.probableWebURL) == true ? copy : nil)
        }
      } else {
        let text = pasteboard.string(forType: .string) ?? ""
        result(text.range(of: "https?://", options: .regularExpression) == nil ? nil : copy)
      }
    }
    links = channel
    registerForDraggedTypes([.URL, .string])
  }

  @objc func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    dragged(sender) == nil ? [] : .copy
  }

  @objc func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    guard let text = dragged(sender) else { return false }
    links?.invokeMethod("dropped", arguments: text)
    return true
  }

  /// El enlace que se arrastra, o el texto que lo trae.
  private func dragged(_ sender: NSDraggingInfo) -> String? {
    let pasteboard = sender.draggingPasteboard
    let text = NSURL(from: pasteboard)?.absoluteString ?? pasteboard.string(forType: .string)
    return text?.range(of: "https?://", options: [.regularExpression, .caseInsensitive]) == nil
      ? nil : text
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
