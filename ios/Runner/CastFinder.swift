import Flutter
import Foundation

/// Finds TVs with Google Cast on the network, and tells lib/cast/cast_finder.dart about each one.
/// The Android counterpart is CastFinder.kt.
final class CastFinder: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
  private let channel: FlutterMethodChannel
  private var browser: NetServiceBrowser?
  /// Services have to be kept while their address is looked up.
  private var services: [NetService] = []

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "app.bathmubashir/cast", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "start":
        self?.start()
        result(nil)
      case "stop":
        self?.stop()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func start() {
    stop()
    let browser = NetServiceBrowser()
    browser.delegate = self
    browser.searchForServices(ofType: "_googlecast._tcp.", inDomain: "local.")
    self.browser = browser
  }

  private func stop() {
    browser?.delegate = nil
    browser?.stop()
    browser = nil
    for service in services {
      service.delegate = nil
      service.stop()
    }
    services = []
  }

  func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
    services.append(service)
    service.delegate = self
    service.resolve(withTimeout: 10)
  }

  func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
    services.removeAll { $0 == service }
    channel.invokeMethod("lost", arguments: service.name)
  }

  func netServiceDidResolveAddress(_ service: NetService) {
    guard let host = service.hostName else { return }
    let texts = service.txtRecordData().map(NetService.dictionary(fromTXTRecord:)) ?? [:]
    func text(_ key: String) -> String? { texts[key].flatMap { String(data: $0, encoding: .utf8) } }
    var found: [String: Any] = ["service": service.name, "host": host, "port": service.port]
    found["id"] = text("id")
    found["name"] = text("fn")
    found["model"] = text("md")
    channel.invokeMethod("found", arguments: found)
  }
}
