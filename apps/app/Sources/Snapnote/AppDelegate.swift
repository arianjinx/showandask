import AppKit
import SnapnoteCore
import SnapnoteMac

final class AppDelegate: NSObject, NSApplicationDelegate {
  private var hotkeys: HotkeyCenter?

  func applicationDidFinishLaunching(_ notification: Notification) {
    OverlayCoordinator.shared.prepare()
    OverlayCoordinator.shared.onCopied = { exported, frozen in
      ThumbnailPanel.shared.show(exported, frozen: frozen)
    }
    ThumbnailPanel.shared.onReopen = { shot, frozen in
      OverlayCoordinator.shared.reopen(shot, frozen: frozen)
    }
    hotkeys = HotkeyCenter { action in
      switch action {
      case .captureArea: OverlayCoordinator.shared.begin(.area)
      case .captureFullScreen: OverlayCoordinator.shared.begin(.fullScreen)
      case .openTray, .repeatLastArea: break
      }
    }
    hotkeys?.apply(SettingsStore.shared.settings.shortcuts)
    ShotOutput.shared.cleanTemporaryFiles()
    Signature.shared.enableLoginOnFirstRun()
  }

  func applicationWillTerminate(_ notification: Notification) {
    ShotOutput.shared.flush()
  }
}
