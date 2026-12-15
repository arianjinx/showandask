import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import Synchronization

/// Blocking Accessibility reads for one prefetch. Runs on the accessibility queue, never the main thread.
struct AccessibilityReader {
  private static let attributes = [
    kAXRoleAttribute, kAXRoleDescriptionAttribute, kAXTitleAttribute,
    kAXPositionAttribute, kAXSizeAttribute, kAXChildrenAttribute,
  ]
  private static let maximumParentSteps = 64

  let limits: ElementCandidates.Limits
  private let deadline: DispatchTime

  init(limits: ElementCandidates.Limits) {
    self.limits = limits
    deadline = .now() + limits.totalTimeout
  }

  /// The window under `point` and its elements, breadth first, or [] when nothing answers in time.
  func windowTree(at point: CGPoint) -> [ElementNode] {
    dispatchPrecondition(condition: .notOnQueue(.main))
    guard let window = window(at: point) else { return [] }
    return ElementCandidates.walk(from: window, limits: limits, read: read)
  }

  /// The app that owns the front snapping window at `point`, or nil when that window is ShowAndAsk's own.
  /// An Accessibility read of this process runs in-process on the calling thread, which is never main
  /// here, so its AppKit views would trap on their main-actor check. Its windows still snap from the window list.
  static func targetPID(at point: CGPoint, in records: [WindowRecord], ownPID: pid_t) -> pid_t? {
    guard let front = WindowCandidates.eligible(records).first(where: { $0.quartzFrame.contains(point) }),
      front.ownerPID != ownPID
    else { return nil }
    return front.ownerPID
  }

  private func window(at point: CGPoint) -> AXUIElement? {
    guard let pid = Self.targetPID(at: point, in: WindowList.onScreenRecords(), ownPID: getpid()),
      var hit = hitTest(AXUIElementCreateApplication(pid), at: point)
    else { return nil }
    if ElectronApps.enableAccessibility(pid: pid, timeout: limits.perCallTimeout),
      let fresh = hitTest(AXUIElementCreateApplication(pid), at: point) {
      hit = fresh
    }
    return containingWindow(of: hit)
  }

  private func hitTest(_ scope: AXUIElement, at point: CGPoint) -> AXUIElement? {
    AXUIElementSetMessagingTimeout(scope, Float(limits.perCallTimeout))
    var element: AXUIElement?
    guard AXUIElementCopyElementAtPosition(scope, Float(point.x), Float(point.y), &element) == .success else { return nil }
    return element
  }

  private func containingWindow(of element: AXUIElement) -> AXUIElement? {
    if let window: AXUIElement = value(of: kAXWindowAttribute, on: element) { return window }
    var current = element
    for _ in 0..<Self.maximumParentSteps {
      if let role: String = value(of: kAXRoleAttribute, on: current), role == kAXWindowRole { return current }
      guard let parent: AXUIElement = value(of: kAXParentAttribute, on: current) else { return nil }
      current = parent
    }
    return nil
  }

  private func value<T>(of attribute: String, on element: AXUIElement) -> T? {
    AXUIElementSetMessagingTimeout(element, Float(limits.perCallTimeout))
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
    return value as? T
  }

  private func read(_ element: AXUIElement) -> (attributes: ElementAttributes, children: [AXUIElement])? {
    guard DispatchTime.now() < deadline else { return nil }
    AXUIElementSetMessagingTimeout(element, Float(limits.perCallTimeout))
    var raw: CFArray?
    let status = AXUIElementCopyMultipleAttributeValues(element, Self.attributes as CFArray, AXCopyMultipleAttributeOptions(rawValue: 0), &raw)
    if status == .cannotComplete { return nil }
    guard status == .success, let values = raw as? [AnyObject], values.count == Self.attributes.count else { return (ElementAttributes(), []) }
    let attributes = ElementAttributes(
      role: values[0] as? String ?? "",
      roleDescription: values[1] as? String ?? "",
      title: values[2] as? String ?? "",
      frame: Self.frame(position: values[3], size: values[4])
    )
    let children = (values[5] as? [AnyObject] ?? []).compactMap(Self.element)
    return (attributes, children)
  }

  private static func element(_ object: AnyObject) -> AXUIElement? {
    CFGetTypeID(object) == AXUIElementGetTypeID() ? unsafeDowncast(object, to: AXUIElement.self) : nil
  }

  private static func frame(position: AnyObject, size: AnyObject) -> CGRect? {
    guard CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
    var origin = CGPoint.zero
    var extent = CGSize.zero
    guard AXValueGetValue(unsafeDowncast(position, to: AXValue.self), .cgPoint, &origin),
      AXValueGetValue(unsafeDowncast(size, to: AXValue.self), .cgSize, &extent)
    else { return nil }
    return CGRect(origin: origin, size: extent)
  }
}

/// Electron apps build their Accessibility tree only when asked through AXManualAccessibility. CAP-9.
enum ElectronApps {
  private static let enabled = Mutex<Set<pid_t>>([])
  private static let frameworkPath = "Contents/Frameworks/Electron Framework.framework"

  /// Sets the flag the first time an Electron app is seen. True when it was set just now.
  static func enableAccessibility(pid: pid_t, timeout: Double) -> Bool {
    dispatchPrecondition(condition: .notOnQueue(.main))
    guard !enabled.withLock({ $0.contains(pid) }), isElectron(pid: pid) else { return false }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, Float(timeout))
    let status = AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    guard status == .success else { return false }
    enabled.withLock { _ = $0.insert(pid) }
    return true
  }

  static func isElectron(pid: pid_t) -> Bool {
    guard let bundle = NSRunningApplication(processIdentifier: pid)?.bundleURL else { return false }
    return FileManager.default.fileExists(atPath: bundle.appendingPathComponent(frameworkPath).path)
  }
}
