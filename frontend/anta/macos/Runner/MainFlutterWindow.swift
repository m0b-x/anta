import Cocoa
import FlutterMacOS

/// ANTA's one window.
///
/// On the Mac layout the app's own 52 pt toolbars take the title bar's place and
/// closing only hides; with the phone-layout switch on it is in every respect the
/// stock Flutter window of the xib. `MacWindow` in `lib/services/mac_window.dart`
/// is the Dart side of the channel.
class MainFlutterWindow: NSWindow, NSWindowDelegate {
  /// Whether this launch keeps the phone's layout: the variable and the rule of
  /// `MacLayout.phoneLayoutRequested`, where anything but `1` is the Mac's.
  static let phoneLayout = ProcessInfo.processInfo.environment["ANTA_PHONE_LAYOUT"] == "1"

  private static let firstContentSize = NSSize(width: 1280, height: 800)
  private static let smallestContentSize = NSSize(width: 700, height: 480)
  private static let frameName = "MainFlutterWindow"

  /// How long a close waits for Dart: a second more than Dart gives a write
  /// (`AppConstants.unsavedWorkFlushLimit`), so only a Dart side that does not
  /// answer at all runs into it.
  private static let closePatience: TimeInterval = 4

  private var channel: FlutterMethodChannel?

  /// Whether Dart listens, known from its first call. Until then nothing can be
  /// unsaved, and a close that waited for an answer would wait in vain.
  private var dartAttached = false

  /// The latest press, which a drag starts from. Dart asks for the drag after
  /// AppKit handed the press out, for one that slipped off a control well after,
  /// and it must begin where the press was.
  private var lastPress: NSEvent?

  /// Whether the press under way began as a Control-click. Decided as it
  /// begins: Control can go down or up before the button does.
  private var pressIsSecondary = false

  /// What Dart was last told.
  private var leadingInset: CGFloat = 0

  /// Whether the three buttons are away, from the start of the way into full
  /// screen to the end of the way out: `styleMask` changes somewhere between.
  private var buttonsAway = false

  private var pendingHide: DispatchWorkItem?
  private var hidesAfterFullScreen = false

  /// Whether Dart is asking about a quit or writing before one.
  private(set) var isAnsweringQuit = false

  /// The xib's menu. Flutter replaces it with Dart's and copies the system's
  /// items out of it each time, so a title set here is the one that shows.
  private var systemMenu: NSMenu?

  /// What Dart calls the system's items, by selector, and those among them that
  /// read otherwise in full screen.
  private var systemTitles: [String: String] = [:]
  private var fullScreenTitles: [String: String] = [:]

  #if DEBUG
  /// What the last press Dart handed back came to, for the probe.
  private var lastPressOutcome: String?

  /// Set while the probe makes a press: no real button is down then, which
  /// would otherwise end it as one already let go.
  private var probePresses = false
  #endif

  override func awakeFromNib() {
    systemMenu = NSApp.mainMenu
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    let channel = FlutterMethodChannel(
      name: "com.alexzamfir.anta/mac_window",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
    self.channel = channel

    if !Self.phoneLayout {
      takeTitleBar()
      placeForLaunch()
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }

  // MARK: The title bar

  /// Gives the title bar's place to the app's toolbars and leaves the window
  /// its three buttons.
  private func takeTitleBar() {
    // Here alone: without a delegate the phone layout's window gets none of the
    // notifications below.
    delegate = self
    styleMask.insert(.fullSizeContentView)
    titlebarAppearsTransparent = true
    titleVisibility = .hidden
    titlebarSeparatorStyle = .none
    // A tab bar would take a row between the buttons and the toolbars.
    tabbingMode = .disallowed
    // Empty on purpose: a unified toolbar is what makes AppKit centre the three
    // buttons on a 52 pt line, and keep them there through every resize.
    let toolbar = NSToolbar(identifier: "main")
    // Its context menu could otherwise change the height of that line.
    if #available(macOS 15, *) { toolbar.allowsDisplayModeCustomization = false }
    self.toolbar = toolbar
    toolbarStyle = .unified
    // The window server drags a window by the whole title bar, whatever Flutter
    // draws and handles there. Taking the area out of its hands with a view, and
    // not with `isMovable`, keeps the system's own Move & Resize working.
    if let titleBar = standardWindowButton(.closeButton)?.superview {
      let cover = UndraggableView(frame: titleBar.bounds)
      cover.autoresizingMask = [.width, .height]
      titleBar.addSubview(cover, positioned: .below, relativeTo: nil)
    }
  }

  /// The first launch's size, or the frame the last one left.
  private func placeForLaunch() {
    // The frame below is the one memory of where the window was: the system's
    // restoration could bring back the phone layout's.
    isRestorable = false
    contentMinSize = Self.smallestContentSize
    if !setFrameUsingName(Self.frameName) {
      // A window that is not on the screen yet may have no screen of its own.
      let room = (screen ?? NSScreen.main)?.visibleFrame.size ?? Self.firstContentSize
      setContentSize(
        NSSize(
          width: min(Self.firstContentSize.width, room.width),
          height: min(Self.firstContentSize.height, room.height)))
      center()
    }
    setFrameAutosaveName(Self.frameName)
  }

  /// Where the last of the three buttons ends, from the window's leading edge;
  /// zero while they are away, and under the standard title bar, which keeps
  /// them out of the content.
  private var buttonsEnd: CGFloat {
    guard !Self.phoneLayout, !buttonsAway,
      let button = standardWindowButton(.zoomButton)
    else { return 0 }
    layoutIfNeeded()
    return button.convert(button.bounds, to: nil).maxX
  }

  /// Tells Dart where the buttons end when that is news to it.
  private func updateLeadingInset() {
    let inset = buttonsEnd
    guard dartAttached, inset != leadingInset else { return }
    leadingInset = inset
    channel?.invokeMethod("leadingInsetChanged", arguments: Double(inset))
  }

  override func sendEvent(_ event: NSEvent) {
    if event.type == .leftMouseDown { pressIsSecondary = isControlClick(event) }
    if pressIsSecondary, let secondary = secondary(event) {
      super.sendEvent(secondary)
      return
    }
    if !Self.phoneLayout, event.type == .leftMouseDown { lastPress = event }
    super.sendEvent(event)
  }

  /// Whether `press` asks for the context menu, as Control and a click do in
  /// every Mac app. AppKit leaves that to each view and Flutter's does not do
  /// it. The three buttons keep theirs: they lie outside the content.
  private func isControlClick(_ press: NSEvent) -> Bool {
    guard !Self.phoneLayout, press.modifierFlags.contains(.control),
      let content = contentViewController?.view,
      let hit = contentView?.superview?.hitTest(press.locationInWindow)
    else { return false }
    return hit.isDescendant(of: content)
  }

  /// `event` as the right button's, or nil for one no button makes. Control
  /// stays in its flags: Flutter reads from them which keys are down.
  private func secondary(_ event: NSEvent) -> NSEvent? {
    let type: NSEvent.EventType
    switch event.type {
    case .leftMouseDown: type = .rightMouseDown
    case .leftMouseDragged: type = .rightMouseDragged
    case .leftMouseUp: type = .rightMouseUp
    default: return nil
    }
    return NSEvent.mouseEvent(
      with: type, location: event.locationInWindow, modifierFlags: event.modifierFlags,
      timestamp: event.timestamp, windowNumber: windowNumber, context: nil,
      eventNumber: event.eventNumber, clickCount: event.clickCount, pressure: event.pressure)
  }

  /// Does what a title bar does with a press that no control wants.
  private func titleBarPressed() {
    guard let press = lastPress else { return }
    lastPress = nil
    // There is nowhere to drag to, and a zoom is not what a window without a
    // title bar does.
    guard !styleMask.contains(.fullScreen) else { return note("fullScreen") }
    if press.clickCount == 2 {
      note("doubleClick")
      doubleClicked()
      return
    }
    // A short click can be over before Dart has asked.
    guard isPressed else { return note("released") }
    note("drag")
    performDrag(with: press)
    // The window server runs the drag and may keep the release that ends it;
    // without one Flutter would hold the button down until the next click.
    if let release = NSEvent.mouseEvent(
      with: .leftMouseUp, location: press.locationInWindow,
      modifierFlags: press.modifierFlags, timestamp: ProcessInfo.processInfo.systemUptime,
      windowNumber: windowNumber, context: nil, eventNumber: press.eventNumber,
      clickCount: press.clickCount, pressure: 0)
    {
      contentViewController?.mouseUp(with: release)
    }
  }

  /// Zooms, or what System Settings says instead, as every title bar does.
  private func doubleClicked() {
    switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
    case "Minimize": performMiniaturize(nil)
    case "None": break
    default: performZoom(nil)
    }
  }

  private var isPressed: Bool {
    #if DEBUG
    if probePresses { return true }
    #endif
    return NSEvent.pressedMouseButtons & 1 != 0
  }

  private func note(_ outcome: String) {
    #if DEBUG
    lastPressOutcome = outcome
    #endif
  }

  func windowDidBecomeKey(_ notification: Notification) {
    // The system can move the buttons while the app is not looking.
    updateLeadingInset()
    giveFlutterTheKeys()
  }

  /// Hands the keys to Flutter when nothing in the window has them. AppKit does
  /// it at launch and Flutter after a text field, so this is for whatever way
  /// back those two miss; whoever holds the keys, a native field too, stays.
  private func giveFlutterTheKeys() {
    guard !Self.phoneLayout, firstResponder == nil || firstResponder === self,
      let flutter = contentViewController?.view.subviews.first(where: \.acceptsFirstResponder)
    else { return }
    makeFirstResponder(flutter)
  }

  /// Ends an Escape or a ⌘. that nothing in the app wanted, which Flutter hands
  /// back to the window. AppKit would now look for a Cancel button by a key
  /// event of its own making, and Flutter, not knowing that one, would take it
  /// for a new press and hand it back as well: over and over, for as long as
  /// the app runs, closing whatever opens next. In both layouts: the phone's on
  /// this build is for development, and the loop spins a core there as well.
  override func keyDown(with event: NSEvent) {
    let escape: UInt16 = 53
    let cancels =
      event.keyCode == escape
      || event.modifierFlags.contains(.command) && event.charactersIgnoringModifiers == "."
    guard !cancels else { return }
    super.keyDown(with: event)
  }

  func windowWillEnterFullScreen(_ notification: Notification) {
    // In full screen the empty toolbar would stay as a bar over the content.
    toolbar?.isVisible = false
    buttonsAway = true
    updateLeadingInset()
  }

  func windowDidEnterFullScreen(_ notification: Notification) {
    nameSystemItems()
  }

  func windowDidFailToEnterFullScreen(_ window: NSWindow) {
    leftFullScreen()
  }

  func windowWillExitFullScreen(_ notification: Notification) {
    toolbar?.isVisible = true
  }

  /// Still in full screen: a hide that waited for the way out is off.
  func windowDidFailToExitFullScreen(_ window: NSWindow) {
    hidesAfterFullScreen = false
    toolbar?.isVisible = false
  }

  func windowDidExitFullScreen(_ notification: Notification) {
    leftFullScreen()
    nameSystemItems()
    if hidesAfterFullScreen {
      hidesAfterFullScreen = false
      orderOut(nil)
    }
  }

  private func leftFullScreen() {
    toolbar?.isVisible = true
    buttonsAway = false
    updateLeadingInset()
  }

  // MARK: Hiding and showing

  /// Whether a close is still on its way to hiding the window: Dart is writing,
  /// or the window is leaving full screen first.
  var isHiding: Bool { pendingHide != nil || hidesAfterFullScreen }

  /// The close button hides the window, once Dart has written what is unsaved.
  ///
  /// AppKit asks the window itself when it has no delegate, so the phone layout
  /// comes through here too.
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    guard !Self.phoneLayout else { return true }
    guard !isHiding else { return false }
    guard dartAttached else {
      hide()
      return false
    }
    let hide = DispatchWorkItem { [weak self] in self?.hide() }
    pendingHide = hide
    channel?.invokeMethod("close", arguments: nil) { [weak self] _ in
      // An answer to a close that has ended, by its patience or by `reveal`,
      // must not hide the window again.
      guard let self, self.pendingHide === hide else { return }
      self.hide()
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.closePatience, execute: hide)
    return false
  }

  private func hide() {
    pendingHide?.cancel()
    pendingHide = nil
    if styleMask.contains(.fullScreen) {
      // Ordered out of its own space, the window would leave that space black.
      hidesAfterFullScreen = true
      toggleFullScreen(nil)
    } else {
      orderOut(nil)
    }
  }

  /// Brings the window back as it was, and calls off a hide on its way.
  func reveal() {
    pendingHide?.cancel()
    pendingHide = nil
    hidesAfterFullScreen = false
    // Of a hidden app no window comes forward, and a quit from the Dock leaves
    // it hidden.
    NSApp.unhide(nil)
    if isMiniaturized { deminiaturize(nil) }
    makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  // MARK: The menu bar

  /// Gives the system's items their titles, in the menu that shows and for the
  /// next one Flutter sets. AppKit retitles none of them: Flutter's menus have
  /// its own validation switched off.
  private func nameSystemItems() {
    let titles =
      styleMask.contains(.fullScreen)
      ? systemTitles.merging(fullScreenTitles) { $1 } : systemTitles
    func name(_ menu: NSMenu?) {
      for item in menu?.items ?? [] {
        if let action = item.action, let title = titles[NSStringFromSelector(action)] {
          item.title = title
        }
        name(item.submenu)
      }
    }
    name(systemMenu)
    name(NSApp.mainMenu)
  }

  /// Checks the items at `paths`, titles from the menu bar down, in the menu
  /// Flutter set last.
  private func checkMenuItems(_ paths: [[String]]) {
    for path in paths {
      var menu = NSApp.mainMenu
      var found: NSMenuItem?
      for title in path {
        found = menu?.item(withTitle: title)
        menu = found?.submenu
      }
      found?.state = .on
    }
  }

  // MARK: The channel

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    dartAttached = true
    switch call.method {
    case "show":
      reveal()
      result(nil)
    case "bringBack":
      if !isVisible || isMiniaturized || isHiding { reveal() }
      result(nil)
    case "leadingInset":
      leadingInset = buttonsEnd
      result(Double(leadingInset))
    case "titleBarPressed":
      titleBarPressed()
      result(nil)
    case "answeringQuit":
      isAnsweringQuit = call.arguments as? Bool ?? false
      result(nil)
    case "closeWindow":
      // The answer is for AppKit: on the Mac layout it is always no.
      _ = windowShouldClose(self)
      result(nil)
    case "systemTitles":
      let named = call.arguments as? [String: [String: String]] ?? [:]
      systemTitles = named["titles"] ?? [:]
      fullScreenTitles = named["inFullScreen"] ?? [:]
      nameSystemItems()
      result(nil)
    case "checkMenuItems":
      checkMenuItems(call.arguments as? [[String]] ?? [])
      result(nil)
    default:
      #if DEBUG
      if probe(call, result) { return }
      #endif
      result(FlutterMethodNotImplemented)
    }
  }
}

/// Keeps the window server from dragging the window by what lies over it, and
/// lets every click through to what lies under it.
private class UndraggableView: NSView {
  override var mouseDownCanMoveWindow: Bool { false }

  override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

#if DEBUG
/// What no test can see and the QA agent cannot reach from Dart: the native
/// window's numbers, and real AppKit events. Points are in the content, from its
/// top left, as Flutter counts them.
extension MainFlutterWindow {
  fileprivate func probe(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) -> Bool {
    let arguments = call.arguments as? [String: Any] ?? [:]
    let point: NSPoint? = (arguments["x"] as? Double).flatMap { x in
      (arguments["y"] as? Double).map { inWindow(x: x, y: $0) }
    }
    switch call.method {
    case "probe":
      result(numbers(at: point))
    case "probeClick":
      guard let point else { return false }
      // Ordered out, the window still takes a posted click, which nobody could
      // have made.
      guard isVisible else { return refuse(result, "device", "the window is hidden") }
      click(
        at: point, count: arguments["count"] as? Int ?? 1,
        holding: arguments["modifiers"] as? [String] ?? []
      ) { result(nil) }
    case "probeKey":
      let key = arguments["key"] as? String ?? ""
      let modifiers = arguments["modifiers"] as? [String] ?? []
      guard let stroke = Self.stroke(key) else {
        return refuse(result, "usage", "the probe has no code for the key \"\(key)\"")
      }
      // The menu bar takes its chords for the app, whichever window is key.
      guard isKeyWindow || modifiers.contains("metaLeft") else {
        return refuse(
          result, "device",
          "the window is not key, so no keyboard types into it: it is hidden, or another "
            + "window or app has the focus")
      }
      press(stroke, holding: modifiers, for: arguments["seconds"] as? Double ?? 0) { result(nil) }
    case "probeSize":
      guard let width = arguments["width"] as? Double, width > 0,
        let height = arguments["height"] as? Double, height > 0
      else { return refuse(result, "usage", "a size needs a width and a height above 0") }
      guard !styleMask.contains(.fullScreen) else {
        return refuse(result, "device", "a window in full screen has the screen's size")
      }
      // A pass's size is not where the person left the window: from here on
      // this launch remembers no frame.
      setFrameAutosaveName("")
      setContentSize(
        NSSize(
          width: max(width, contentMinSize.width), height: max(height, contentMinSize.height)))
      center()
      result(nil)
    case "probeClose":
      performClose(nil)
      result(nil)
    case "probeCancelPanel":
      let panels = NSApp.windows.compactMap { $0 as? NSSavePanel }.filter(\.isVisible)
      panels.forEach { $0.cancel(nil) }
      result(panels.count)
    case "probeMenu":
      result(Self.lines(of: NSApp.mainMenu))
    case "probeChoose":
      let menu = arguments["menu"] as? String ?? ""
      let title = arguments["item"] as? String ?? ""
      var owner = NSApp.mainMenu?.item(withTitle: menu)?.submenu
      var chosen: NSMenuItem?
      // Down to the item, through a submenu where the title names one.
      for (depth, part) in title.components(separatedBy: " ▸ ").enumerated() {
        if depth > 0 { owner = chosen?.submenu }
        chosen = owner?.item(withTitle: part)
        guard let chosen else {
          return refuse(result, "target", "no \"\(title)\" in the menu \"\(menu)\"")
        }
        guard chosen.isEnabled else {
          return refuse(result, "target", "\"\(part)\" in the menu \"\(menu)\" is disabled")
        }
      }
      if let owner, let chosen { owner.performActionForItem(at: owner.index(of: chosen)) }
      result(nil)
    default:
      return false
    }
    return true
  }

  /// Answers with an error whose code is the agent's kind for it
  /// (`AgentErrorKinds`); true, as the call is handled.
  private func refuse(_ result: FlutterResult, _ kind: String, _ message: String) -> Bool {
    result(FlutterError(code: kind, message: message, details: nil))
    return true
  }

  private var contentHeight: CGFloat { contentView?.bounds.height ?? 0 }

  private func inWindow(x: Double, y: Double) -> NSPoint {
    NSPoint(x: x, y: contentHeight - y)
  }

  private func numbers(at point: NSPoint?) -> [String: Any?] {
    let buttons: [(String, NSWindow.ButtonType)] = [
      ("close", .closeButton), ("minimize", .miniaturizeButton), ("zoom", .zoomButton),
    ]
    return [
      "phoneLayout": Self.phoneLayout,
      "title": title,
      "titleHidden": titleVisibility == .hidden,
      "frame": [frame.minX, frame.minY, frame.width, frame.height].map(Double.init),
      "content": [contentView?.bounds.width ?? 0, contentHeight].map(Double.init),
      "contentMin": [contentMinSize.width, contentMinSize.height].map(Double.init),
      "visible": isVisible,
      "key": isKeyWindow,
      "firstResponder": firstResponder.map { "\(type(of: $0))" },
      "fullScreen": styleMask.contains(.fullScreen),
      "movable": isMovable,
      "leadingInset": Double(leadingInset),
      "serverDrags": serverDrags,
      "lastPress": lastPressOutcome,
      "buttons": Dictionary(
        uniqueKeysWithValues: buttons.map { name, type in
          let rect = standardWindowButton(type).map { $0.convert($0.bounds, to: nil) } ?? .zero
          return (
            name,
            [rect.minX, contentHeight - rect.maxY, rect.width, rect.height].map(Double.init)
          )
        }),
      "hit": point.flatMap { contentView?.superview?.hitTest($0) }.map { "\(type(of: $0))" },
      "windows": NSApp.windows.filter(\.isVisible).map { "\(type(of: $0))" },
    ]
  }

  /// What `menu` shows, each item with its submenu's; one AppKit keeps out of
  /// sight, an alternate or its own, is left out.
  private static func lines(of menu: NSMenu?) -> [[String: Any]] {
    (menu?.items ?? []).filter { !$0.isHidden && !$0.isAlternate }.map { item in
      if item.isSeparatorItem { return ["separator": true] }
      var line: [String: Any] = [
        "title": item.title, "enabled": item.isEnabled, "checked": item.state == .on,
        "keys": keys(of: item),
      ]
      if let submenu = item.submenu { line["items"] = lines(of: submenu) }
      return line
    }
  }

  /// The shortcut of `item` as its menu draws it, or nothing. Flutter gives an
  /// item without one a null character.
  private static func keys(of item: NSMenuItem) -> String {
    guard !["", "\0"].contains(item.keyEquivalent) else { return "" }
    let signs: [(NSEvent.ModifierFlags, String)] = [
      (.function, "fn "), (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"),
    ]
    let held = signs.filter { item.keyEquivalentModifierMask.contains($0.0) }.map(\.1)
    let named = ["\u{F702}": "←", "\u{F703}": "→", " ": "Space"]
    return held.joined() + (named[item.keyEquivalent] ?? item.keyEquivalent.uppercased())
  }

  /// Whether the window server holds any area of this window to drag it by.
  ///
  /// AppKit has no public answer, hence the private name, in debug builds only;
  /// null once a system no longer knows it. A region of 12 bytes is an empty one.
  private var serverDrags: Bool? {
    let name = "_lastDragRegionData"
    guard responds(to: NSSelectorFromString(name)) else { return nil }
    return (value(forKey: name) as? Data).map { $0.count > 12 }
  }

  /// Clicks through the event queue, as the mouse does; a control that tracks
  /// the mouse itself, such as the close button, waits for its release there.
  private func click(
    at point: NSPoint, count: Int, holding modifiers: [String], then done: @escaping () -> Void
  ) {
    probePresses = true
    hold(modifiers) { flags in
      for click in 1...max(1, count) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
          guard
            let event = NSEvent.mouseEvent(
              with: type, location: point, modifierFlags: flags,
              timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: windowNumber,
              context: nil, eventNumber: 0, clickCount: click,
              pressure: type == .leftMouseDown ? 1 : 0)
          else { continue }
          NSApp.postEvent(event, atStart: false)
        }
      }
    }
    // Long enough for Dart to have answered a press.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
      self?.probePresses = false
      done()
    }
  }

  /// Presses and lets go of `key` with `modifiers` held, all through the event
  /// queue, and is `done` once Flutter has had its say: it answers a key late,
  /// and only then does AppKit hand it on to text input. Held down for `seconds`
  /// it repeats, at one pace whatever this Mac's keyboard is set to.
  private func press(
    _ key: (characters: String, code: UInt16), holding modifiers: [String],
    for seconds: TimeInterval, then done: @escaping () -> Void
  ) {
    hold(modifiers, for: seconds) { flags in
      // A capital, and the one other shifted character a menu asks for.
      let shifted = key.characters == "=" ? "+" : key.characters.uppercased()
      let characters = flags.contains(.shift) ? shifted : key.characters
      func post(_ type: NSEvent.EventType, isRepeat: Bool = false) {
        self.post(
          type, flags: flags, characters: characters, code: key.code, isRepeat: isRepeat)
      }
      post(.keyDown)
      for wait in stride(from: 0.4, to: seconds, by: 0.08) {
        after(wait) { post(.keyDown, isRepeat: true) }
      }
      after(seconds) { post(.keyUp) }
    }
    after(seconds + 0.4, done)
  }

  /// Posts `modifiers` going down, what `act` posts under their flags, and
  /// their way up, `seconds` later.
  private func hold(
    _ modifiers: [String], for seconds: TimeInterval = 0,
    while act: (NSEvent.ModifierFlags) -> Void
  ) {
    let held = modifiers.compactMap { Self.modifierKeys[$0] }
    var flags: NSEvent.ModifierFlags = []
    for modifier in held {
      flags.insert(modifier.flags)
      post(.flagsChanged, flags: flags, characters: "", code: modifier.code)
    }
    act(flags)
    after(seconds) { [self] in
      for modifier in held.reversed() {
        flags.remove(modifier.flags)
        post(.flagsChanged, flags: flags, characters: "", code: modifier.code)
      }
    }
  }

  /// Runs `act` once `seconds` have passed, and with none in this very turn, so
  /// that nothing gets between the events of one press.
  private func after(_ seconds: TimeInterval, _ act: @escaping () -> Void) {
    guard seconds > 0 else { return act() }
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: act)
  }

  /// What AppKit puts in the event of `key`, or nil for one neither table
  /// holds: any code made up for it would type another key.
  private static func stroke(_ key: String) -> (characters: String, code: UInt16)? {
    if let named = namedKeys[key] { return named }
    let letter = key.lowercased()
    return letterCodes[letter].map { (letter, $0) }
  }

  private func post(
    _ type: NSEvent.EventType, flags: NSEvent.ModifierFlags, characters: String, code: UInt16,
    isRepeat: Bool = false
  ) {
    guard
      let event = NSEvent.keyEvent(
        with: type, location: .zero, modifierFlags: flags,
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: windowNumber, context: nil,
        characters: characters, charactersIgnoringModifiers: characters, isARepeat: isRepeat,
        keyCode: code)
    else { return }
    NSApp.postEvent(event, atStart: false)
  }

  /// The left-hand modifiers by the agent's names. Each carries its side's own
  /// bit (`NX_DEVICEL…KEYMASK`), by which Flutter tells which key is down.
  private static let modifierKeys: [String: (flags: NSEvent.ModifierFlags, code: UInt16)] = [
    "metaLeft": ([.command, NSEvent.ModifierFlags(rawValue: 0x08)], 55),
    "shiftLeft": ([.shift, NSEvent.ModifierFlags(rawValue: 0x02)], 56),
    "altLeft": ([.option, NSEvent.ModifierFlags(rawValue: 0x20)], 58),
    "controlLeft": ([.control, NSEvent.ModifierFlags(rawValue: 0x01)], 59),
  ]

  /// The keys that type no letter, by the agent's names, with what AppKit puts
  /// in such an event and the key's place on the board.
  private static let namedKeys: [String: (characters: String, code: UInt16)] = [
    "escape": ("\u{1B}", 53), "enter": ("\r", 36), "tab": ("\t", 48), "space": (" ", 49),
    "backspace": ("\u{7F}", 51), "arrowLeft": ("\u{F702}", 123),
    "arrowRight": ("\u{F703}", 124), "arrowDown": ("\u{F701}", 125),
    "arrowUp": ("\u{F700}", 126), "pageUp": ("\u{F72C}", 116), "pageDown": ("\u{F72D}", 121),
  ]

  /// Where the letters and digits lie: Flutter names a key by its place, and
  /// code 0 is an A.
  private static let letterCodes: [String: UInt16] = [
    "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11,
    "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21,
    "6": 22, "5": 23, "9": 25, "7": 26, "8": 28, "0": 29, "o": 31, "u": 32, "i": 34, "p": 35,
    "l": 37, "j": 38, "k": 40, ",": 43, "n": 45, "m": 46, ".": 47, "=": 24, "-": 27,
    "]": 30, "[": 33,
  ]
}
#endif
