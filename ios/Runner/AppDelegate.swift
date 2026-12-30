import Flutter
import PhotosUI
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, PHPickerViewControllerDelegate, UIAdaptivePresentationControllerDelegate {
  private var deepLinkChannel: FlutterMethodChannel?
  private var initialDeepLink: String?
  private var pendingMediaResult: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
    }
    application.registerForRemoteNotifications()
    if let url = launchOptions?[.url] as? URL {
      initialDeepLink = url.absoluteString
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()

    deepLinkChannel = FlutterMethodChannel(
      name: "slps.vapi/deeplink",
      binaryMessenger: messenger
    )
    deepLinkChannel?.setMethodCallHandler { [weak self] call, result in
      if call.method == "getInitialLink" {
        let link = self?.initialDeepLink
        self?.initialDeepLink = nil
        result(link)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }

    let mediaChannel = FlutterMethodChannel(
      name: "slps.vapi/media",
      binaryMessenger: messenger
    )
    mediaChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      switch call.method {
      case "pickImageBase64":
        self.handlePickImageBase64(result: result)
      case "shareImageToWhatsApp", "shareImage":
        let args = call.arguments as? [String: Any]
        self.handleShareImage(args: args, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func handleIncomingDeepLink(_ url: URL) {
    let raw = url.absoluteString
    guard !raw.isEmpty else { return }
    initialDeepLink = raw
    deepLinkChannel?.invokeMethod("onDeepLink", arguments: raw)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    handleIncomingDeepLink(url)
    return super.application(app, open: url, options: options)
  }

  override func application(
    _ application: UIApplication,
    continue userActivity: NSUserActivity,
    restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void
  ) -> Bool {
    if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
       let url = userActivity.webpageURL {
      handleIncomingDeepLink(url)
    }
    return super.application(application, continue: userActivity, restorationHandler: restorationHandler)
  }

  private func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }
    let root = scenes.flatMap { $0.windows }.first { $0.isKeyWindow }?.rootViewController
      ?? scenes.flatMap { $0.windows }.first?.rootViewController
    var current = root
    while let presented = current?.presentedViewController {
      current = presented
    }
    return current
  }

  private func handlePickImageBase64(result: @escaping FlutterResult) {
    if let existing = pendingMediaResult {
      existing(nil)
      pendingMediaResult = nil
    }
    guard let presenter = topViewController() else {
      result(nil)
      return
    }
    pendingMediaResult = result
    var config = PHPickerConfiguration(photoLibrary: .shared())
    config.filter = .images
    config.selectionLimit = 1
    let picker = PHPickerViewController(configuration: config)
    picker.delegate = self
    picker.presentationController?.delegate = self
    presenter.present(picker, animated: true)
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    if let pending = pendingMediaResult {
      pendingMediaResult = nil
      pending(nil)
    }
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let pending = pendingMediaResult else { return }
    pendingMediaResult = nil

    guard let provider = results.first?.itemProvider,
          provider.canLoadObject(ofClass: UIImage.self) else {
      pending(nil)
      return
    }

    provider.loadObject(ofClass: UIImage.self) { object, error in
      if let error = error {
        DispatchQueue.main.async {
          pending(FlutterError(code: "PICKER_ERROR", message: error.localizedDescription, details: nil))
        }
        return
      }
      guard let image = object as? UIImage,
            let dataUri = Self.encodeCompressedDataUri(image: image) else {
        DispatchQueue.main.async { pending(nil) }
        return
      }
      DispatchQueue.main.async { pending(dataUri) }
    }
  }

  private static func encodeCompressedDataUri(image: UIImage) -> String? {
    let maxDim: CGFloat = 1280
    let size = image.size
    let largest = max(size.width, size.height)
    let targetSize: CGSize
    if largest > maxDim && largest > 0 {
      let scale = maxDim / largest
      targetSize = CGSize(
        width: max(1, (size.width * scale).rounded()),
        height: max(1, (size.height * scale).rounded())
      )
    } else {
      targetSize = size
    }

    let format = UIGraphicsImageRendererFormat.default()
    format.scale = 1
    let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
    let rendered = renderer.image { _ in
      image.draw(in: CGRect(origin: .zero, size: targetSize))
    }

    guard let jpegData = rendered.jpegData(compressionQuality: 0.88) else {
      return nil
    }
    return "data:image/jpeg;base64,\(jpegData.base64EncodedString())"
  }

  private func handleShareImage(args: [String: Any]?, result: @escaping FlutterResult) {
    guard let typedData = args?["bytes"] as? FlutterStandardTypedData,
          !typedData.data.isEmpty,
          let presenter = topViewController() else {
      result(false)
      return
    }

    let rawName = (args?["fileName"] as? String) ?? "slps_share"
    let safeName = rawName.replacingOccurrences(
      of: "[^a-zA-Z0-9_-]",
      with: "_",
      options: .regularExpression
    )
    let finalName = safeName.isEmpty ? "slps_share" : safeName
    let tempUrl = FileManager.default.temporaryDirectory
      .appendingPathComponent("\(finalName).png")

    do {
      try typedData.data.write(to: tempUrl, options: .atomic)
    } catch {
      result(false)
      return
    }

    var items: [Any] = [tempUrl]
    if let text = args?["text"] as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      items.append(text)
    }

    let activityVC = UIActivityViewController(activityItems: items, applicationActivities: nil)
    if let popover = activityVC.popoverPresentationController {
      popover.sourceView = presenter.view
      popover.sourceRect = CGRect(
        x: presenter.view.bounds.midX,
        y: presenter.view.bounds.midY,
        width: 0,
        height: 0
      )
      popover.permittedArrowDirections = []
    }
    presenter.present(activityVC, animated: true) {
      result(true)
    }
  }
}
