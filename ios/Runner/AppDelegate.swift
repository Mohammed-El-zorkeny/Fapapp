import UIKit
import Flutter
import GoogleMaps

// The app uses the scene-based life cycle (UIApplicationSceneManifest in Info.plist): apps built
// with the iOS 27 SDK that do not use it are stopped by the system at launch.
// Two consequences here:
//   * `window` is nil in didFinishLaunching, the window is created later with the scene.
//   * applicationWillResignActive / applicationDidBecomeActive are not called any more, so the
//     matching notifications are observed instead.
@main
@objc class AppDelegate: FlutterAppDelegate {
    private let secureViewTag = 9999
    private let blurViewTag = 1000
    private var secureField: UITextField?
    private let screenshotChannelName = "com.fapauto.parts/screenshot_events"
    private var screenshotEventSink: FlutterEventSink?

    override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        GMSServices.provideAPIKey("AIzaSyA8NdDD7cUCWx_OIvDi0A8EApwA2Bll_sg")

        // Registered here, not when the scene connects: Firebase Messaging must be registered
        // before the launch ends to receive notifications. The engine made for this call is the
        // one the storyboard's FlutterViewController takes.
        GeneratedPluginRegistrant.register(with: self)

        if let registrar = self.registrar(forPlugin: "FapScreenshotEvents") {
            let screenshotChannel = FlutterEventChannel(
                name: screenshotChannelName,
                binaryMessenger: registrar.messenger()
            )
            screenshotChannel.setStreamHandler(self)
        }

        let center = NotificationCenter.default
        center.addObserver(
            self,
            selector: #selector(appWillResignActive),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(appDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(userDidTakeScreenshot),
            name: UIApplication.userDidTakeScreenshotNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(screenCaptureChanged),
            name: UIScreen.capturedDidChangeNotification,
            object: nil
        )

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    @objc private func appWillResignActive() {
        addBlurEffect()
    }

    @objc private func appDidBecomeActive() {
        removeBlurEffect()
        enableScreenshotProtection()
        screenCaptureChanged()
    }

    /// Hides the window's content from screenshots by placing its layer inside the layer of a
    /// secure text field. It relies on UIKit's private layer structure, so every step is checked:
    /// when the structure is not the expected one, the window is left as it is.
    private func enableScreenshotProtection() {
        guard secureField == nil,
              let window = getKeyWindow(),
              let windowParent = window.layer.superlayer else { return }

        let field = UITextField()
        field.isSecureTextEntry = true
        field.isUserInteractionEnabled = false
        window.addSubview(field)
        windowParent.addSublayer(field.layer)

        guard let secureLayer = field.layer.sublayers?.first,
              !isLayer(secureLayer, inside: window.layer) else {
            field.removeFromSuperview()
            field.layer.removeFromSuperlayer()
            return
        }
        secureLayer.addSublayer(window.layer)
        secureField = field
    }

    /// True when `layer` is `container` or is somewhere below it. Adding a layer to one of its own
    /// descendants raises CALayerInvalid, which closes the app.
    private func isLayer(_ layer: CALayer, inside container: CALayer) -> Bool {
        var current: CALayer? = layer
        while let item = current {
            if item === container { return true }
            current = item.superlayer
        }
        return false
    }

    @objc func userDidTakeScreenshot() {
        DispatchQueue.main.async {
            self.screenshotEventSink?(["source": "ios_screenshot", "type": "screenshot"])
            self.blockScreen()
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                if !self.isScreenCaptured {
                    self.unblockScreen()
                }
            }
        }
    }

    @objc func screenCaptureChanged() {
        DispatchQueue.main.async {
            if self.isScreenCaptured {
                self.blockScreen()
            } else {
                self.unblockScreen()
            }
        }
    }

    private var isScreenCaptured: Bool {
        let screen = getKeyWindow()?.windowScene?.screen ?? UIScreen.main
        return screen.isCaptured
    }

    private func blockScreen() {
        guard let window = getKeyWindow() else { return }
        if window.viewWithTag(secureViewTag) != nil { return }

        let secureView = UIView(frame: window.bounds)
        secureView.backgroundColor = .black
        secureView.tag = secureViewTag

        let label = UILabel()
        label.text = "المحتوى محمي\nلا يمكن التصوير أو التسجيل"
        label.numberOfLines = 0
        label.textColor = .white
        label.textAlignment = .center
        label.font = UIFont.boldSystemFont(ofSize: 20)
        label.frame = secureView.bounds

        secureView.addSubview(label)
        window.addSubview(secureView)
        window.bringSubviewToFront(secureView)
    }

    private func unblockScreen() {
        guard let window = getKeyWindow() else { return }
        window.viewWithTag(secureViewTag)?.removeFromSuperview()
    }

    private func addBlurEffect() {
        guard let window = getKeyWindow() else { return }
        if window.viewWithTag(blurViewTag) != nil { return }
        let blurEffect = UIBlurEffect(style: .dark)
        let blurView = UIVisualEffectView(effect: blurEffect)
        blurView.frame = window.bounds
        blurView.tag = blurViewTag
        window.addSubview(blurView)
    }

    private func removeBlurEffect() {
        guard let window = getKeyWindow() else { return }
        window.viewWithTag(blurViewTag)?.removeFromSuperview()
    }

    private func getKeyWindow() -> UIWindow? {
        return UIApplication.shared.connectedScenes
        .compactMap { ($0 as? UIWindowScene)?.keyWindow }
        .first
    }
}

extension AppDelegate: FlutterStreamHandler {
    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        screenshotEventSink = events
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        screenshotEventSink = nil
        return nil
    }
}
