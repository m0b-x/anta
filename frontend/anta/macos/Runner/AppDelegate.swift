import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  /// Closing hides on the Mac layout, so only a quit ends the app there.
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return MainFlutterWindow.phoneLayout
  }

  /// Holds a quit off while Dart still answers an earlier one. Flutter's own
  /// delegate takes the earlier one as settled once it is asked, and would end
  /// the app under the question or in the middle of a write.
  override func applicationShouldTerminate(
    _ sender: NSApplication
  ) -> NSApplication.TerminateReply {
    guard let window = mainFlutterWindow as? MainFlutterWindow, window.isAnsweringQuit
    else { return super.applicationShouldTerminate(sender) }
    window.reveal()
    return .terminateCancel
  }

  /// A click on the Dock icon brings a hidden window back, and keeps one that is
  /// still visible because its hide waits for Dart or for full screen to end.
  override func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    guard !MainFlutterWindow.phoneLayout,
      let window = mainFlutterWindow as? MainFlutterWindow,
      !flag || window.isHiding
    else { return true }
    window.reveal()
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
