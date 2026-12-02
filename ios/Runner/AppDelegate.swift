import Flutter
import Photos
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate {
    private var widgetChannel: FlutterMethodChannel?
    private var deviceLockChannel: FlutterMethodChannel?
    private var storyMediaChannel: FlutterMethodChannel?

    private var pendingAction: String?
    private var pendingIntentExtras: [String: Any]?
    private var shouldHideRecents: Bool = false
    private var didScreenLockSinceLastConsume: Bool = false
    private var privacyBlurView: UIVisualEffectView?

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        GeneratedPluginRegistrant.register(with: self)

        if #available(iOS 10.0, *) {
            UNUserNotificationCenter.current().delegate = self
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleProtectedDataUnavailable),
            name: UIApplication.protectedDataWillBecomeUnavailableNotification,
            object: nil
        )

        WidgetCacheStore.mirrorAppFunctionsQueueToFlutterStandardDefaults()

        if let controller = window?.rootViewController as? FlutterViewController {
            setupChannels(messenger: controller.binaryMessenger)
        }

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    private func setupChannels(messenger: FlutterBinaryMessenger) {
        let wChannel = FlutterMethodChannel(
            name: "com.saadhjawwadh.notebook/widget",
            binaryMessenger: messenger
        )
        wChannel.setMethodCallHandler { [weak self] call, result in
            self?.handleWidgetMethod(call, result: result)
        }
        widgetChannel = wChannel

        let lockChannel = FlutterMethodChannel(
            name: "com.saadhjawwadh.notebook/device_lock",
            binaryMessenger: messenger
        )
        lockChannel.setMethodCallHandler { [weak self] call, result in
            self?.handleDeviceLockMethod(call, result: result)
        }
        deviceLockChannel = lockChannel

        let mediaChannel = FlutterMethodChannel(
            name: "com.saadhjawwadh.notebook/story_media",
            binaryMessenger: messenger
        )
        mediaChannel.setMethodCallHandler { [weak self] call, result in
            self?.handleStoryMediaMethod(call, result: result)
        }
        storyMediaChannel = mediaChannel
    }

    private func handleWidgetMethod(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]
        switch call.method {
        case "syncFinanceSnapshot":
            if let json = args?["json"] as? String {
                WidgetCacheStore.saveFinanceSnapshot(json)
                reloadWidgets()
            }
            result(true)
        case "syncTodoSnapshot":
            if let json = args?["json"] as? String {
                WidgetCacheStore.saveTodoSnapshot(json)
                reloadWidgets()
            }
            result(true)
        case "syncWidgetConfig":
            if let args = args {
                WidgetCacheStore.syncWidgetConfig(args)
                reloadWidgets()
            }
            result(true)
        case "getPendingTodoToggles":
            result(WidgetCacheStore.getPendingTodoToggles())
        case "setPendingTodoToggles":
            WidgetCacheStore.setPendingTodoToggles(args?["json"] as? String ?? "[]")
            result(true)
        case "getPendingTodoQuickAdds":
            result(WidgetCacheStore.getPendingTodoQuickAdds())
        case "setPendingTodoQuickAdds":
            WidgetCacheStore.setPendingTodoQuickAdds(args?["json"] as? String ?? "[]")
            result(true)
        case "peekPendingAction":
            result(pendingAction)
        case "getPendingAction":
            let action = pendingAction
            pendingAction = nil
            result(action)
        case "peekPendingIntentExtras":
            result(pendingIntentExtras)
        case "getPendingIntentExtras":
            let extras = pendingIntentExtras
            pendingIntentExtras = nil
            result(extras)
        case "requestPinAppWidget":
            result(false)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func handleDeviceLockMethod(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]
        switch call.method {
        case "setFlagSecure", "setRecentsHidden":
            let enabled = (args?["enabled"] as? Bool) ?? (args?["hidden"] as? Bool) ?? false
            shouldHideRecents = enabled
            result(true)
        case "consumeScreenOff":
            let locked = didScreenLockSinceLastConsume
            didScreenLockSinceLastConsume = false
            result(locked)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func handleStoryMediaMethod(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]
        guard let typedData = args?["bytes"] as? FlutterStandardTypedData else {
            result(FlutterError(code: "INVALID_ARGS", message: "Missing image bytes", details: nil))
            return
        }
        let data = typedData.data
        switch call.method {
        case "saveImageToGallery":
            guard let image = UIImage(data: data) else {
                result(["success": false])
                return
            }
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                guard status == .authorized || status == .limited else {
                    DispatchQueue.main.async { result(["success": false]) }
                    return
                }
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAsset(from: image)
                }) { success, _ in
                    DispatchQueue.main.async {
                        result(["success": success, "path": "Photos/EverythingApp"])
                    }
                }
            }
        case "copyImageToClipboard":
            if let image = UIImage(data: data) {
                UIPasteboard.general.image = image
                result(true)
            } else {
                result(false)
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func reloadWidgets() {
        if #available(iOS 14.0, *) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    @objc private func handleProtectedDataUnavailable() {
        didScreenLockSinceLastConsume = true
    }

    override func applicationWillResignActive(_ application: UIApplication) {
        super.applicationWillResignActive(application)
        guard shouldHideRecents, let window = self.window, privacyBlurView == nil else { return }
        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        blur.frame = window.bounds
        blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.addSubview(blur)
        privacyBlurView = blur
    }

    override func applicationDidBecomeActive(_ application: UIApplication) {
        super.applicationDidBecomeActive(application)
        privacyBlurView?.removeFromSuperview()
        privacyBlurView = nil
        WidgetCacheStore.mirrorAppFunctionsQueueToFlutterStandardDefaults()
    }

    override func application(
        _ app: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        if url.scheme == "everythingapp" {
            let action = url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if !action.isEmpty {
                pendingAction = action
                if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                   let queryItems = components.queryItems, !queryItems.isEmpty {
                    var extras: [String: Any] = [:]
                    for item in queryItems {
                        if let val = item.value {
                            extras[item.name] = val
                        }
                    }
                    pendingIntentExtras = extras
                }
                widgetChannel?.invokeMethod("onPendingAction", arguments: nil)
                return true
            }
        }
        return super.application(app, open: url, options: options)
    }
}
