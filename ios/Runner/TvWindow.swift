import AVKit
import Flutter
import UIKit

/// Keeps the screen lit while TV plays, and moves TV to a floating window (picture-in-picture)
/// when the user leaves the app. The Android counterpart is MainActivity.kt.
final class TvWindow: NSObject, AVPictureInPictureControllerDelegate {
  private let channel: FlutterMethodChannel
  private var pip: AVPictureInPictureController?
  private var floating = false
  private var tvShowing = false
  private var hidden = false
  private var layerWatch: Timer?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "app.bathmubashir/window", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self, call.method == "tvShowing", let showing = call.arguments as? Bool else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.setTvShowing(showing)
      result(nil)
    }
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(enteredBackground),
      name: UIApplication.didEnterBackgroundNotification, object: nil)
    center.addObserver(
      self, selector: #selector(becameActive),
      name: UIApplication.didBecomeActiveNotification, object: nil)
  }

  private func setTvShowing(_ showing: Bool) {
    tvShowing = showing
    UIApplication.shared.isIdleTimerDisabled = showing
    layerWatch?.invalidate()
    layerWatch = nil
    if showing {
      followPicture()
      // Flutter makes a new video view when a channel opens and when fullscreen toggles.
      layerWatch = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
        self?.followPicture()
      }
    } else if !floating {
      pip = nil
    }
  }

  /// Ties picture-in-picture to the video view now on screen, if there is one.
  private func followPicture() {
    guard !floating, AVPictureInPictureController.isPictureInPictureSupported(),
      UIApplication.shared.applicationState == .active
    else { return }
    let layer = visiblePlayerLayer()
    if layer === pip?.playerLayer { return }
    pip = layer.flatMap { AVPictureInPictureController(playerLayer: $0) }
    pip?.delegate = self
    pip?.canStartPictureInPictureAutomaticallyFromInline = true
  }

  private func visiblePlayerLayer() -> AVPlayerLayer? {
    var views: [UIView] = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
    while let view = views.popLast() {
      if let layer = view.layer as? AVPlayerLayer, layer.player != nil { return layer }
      views.append(contentsOf: view.subviews)
    }
    return nil
  }

  @objc private func enteredBackground() {
    if tvShowing && !floating { setHidden(true) }
  }

  @objc private func becameActive() {
    if floating { pip?.stopPictureInPicture() }
    setHidden(false)
  }

  /// Without a floating window, TV pauses until the user is back.
  private func setHidden(_ value: Bool) {
    if hidden == value { return }
    hidden = value
    channel.invokeMethod("hidden", arguments: value)
  }

  func pictureInPictureControllerWillStartPictureInPicture(_ controller: AVPictureInPictureController) {
    floating = true
  }

  func pictureInPictureController(
    _ controller: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error
  ) {
    floating = false
    if tvShowing && UIApplication.shared.applicationState == .background { setHidden(true) }
  }

  func pictureInPictureControllerDidStopPictureInPicture(_ controller: AVPictureInPictureController) {
    floating = false
    if !tvShowing { pip = nil }
  }

  func pictureInPictureController(
    _ controller: AVPictureInPictureController,
    restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
  ) {
    completionHandler(true)
  }
}
