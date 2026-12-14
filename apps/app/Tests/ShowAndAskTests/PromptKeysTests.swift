import AppKit
import ShowAndAskCore
import ShowAndAskMac
import Testing

@testable import ShowAndAsk

@MainActor
@Suite struct PromptKeys {
  @Test func returnCopiesAndShiftReturnAddsALine() throws {
    let view = try AnnotateFixture.view()
    var copied: [Shot] = []
    view.onCopy = { copied.append($0) }
    view.setFocus(.prompt)

    AnnotateFixture.type("ab", into: view)
    AnnotateFixture.press(.returnKey, modifiers: .shift, into: view)
    AnnotateFixture.type("c", into: view)
    #expect(view.promptPanel.text == "ab\nc")
    #expect(copied.isEmpty)

    AnnotateFixture.press(.returnKey, into: view)
    #expect(copied.map(\.prompt) == ["ab\nc"])
  }

  @Test func returnWhileComposingStaysInTheInputMethod() throws {
    let view = try AnnotateFixture.view()
    var copied: [Shot] = []
    view.onCopy = { copied.append($0) }
    view.setFocus(.prompt)

    view.promptPanel.textView.setMarkedText("にほ", selectedRange: NSRange(location: 2, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
    #expect(view.promptPanel.textView.hasMarkedText())
    AnnotateFixture.press(.returnKey, into: view)
    #expect(copied.isEmpty)
  }

  @Test func toolLettersTypeInThePrompt() throws {
    let view = try AnnotateFixture.view()
    view.setFocus(.prompt)

    AnnotateFixture.type("arhntbc", into: view)
    #expect(view.promptPanel.text == "arhntbc")
    #expect(view.shot.prompt == "arhntbc")
    #expect(view.tool == .arrow)
    #expect(view.color == .red)

    view.setFocus(.canvas)
    AnnotateFixture.type("r", into: view)
    #expect(view.tool == .box)
    AnnotateFixture.type("c", into: view)
    #expect(view.color == .yellow)
    #expect(view.shot.prompt == "arhntbc")
  }
}

@MainActor
enum AnnotateFixture {
  static func view(prompt: String = "") throws -> AnnotateView {
    let context = try #require(
      CGContext(
        data: nil, width: 80, height: 60, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.8, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 80, height: 60))
    let image = try #require(context.makeImage())
    let info = DisplayInfo(id: 1, quartzFrame: CGRect(x: 0, y: 0, width: 40, height: 30), scale: 2)
    let shot = Shot(displayID: 1, scale: 2, selection: Rect(x: 5, y: 5, width: 20, height: 10), prompt: prompt)
    return AnnotateView(frozen: FrozenDisplay(info: info, image: image), shot: shot)
  }

  private static let keyCodes: [Character: UInt16] = [
    "a": 0, "b": 11, "c": 8, "h": 4, "n": 45, "r": 15, "t": 17,
  ]

  /// Sends each letter where the keyboard would: the prompt's text view when it has focus, else the view.
  static func type(_ letters: String, into view: AnnotateView) {
    for letter in letters {
      send(event(characters: String(letter), keyCode: keyCodes[letter] ?? 0, flags: []), to: view)
    }
  }

  static func press(_ key: KeyPress.Key, modifiers: NSEvent.ModifierFlags = [], into view: AnnotateView) {
    switch key {
    case .returnKey: send(event(characters: "\r", keyCode: 36, flags: modifiers), to: view)
    case .escape: send(event(characters: "\u{1b}", keyCode: 53, flags: modifiers), to: view)
    case .tab: send(event(characters: "\t", keyCode: 48, flags: modifiers), to: view)
    case .delete: send(event(characters: "\u{7f}", keyCode: 51, flags: modifiers), to: view)
    case .character(let letter): type(String(letter), into: view)
    case .arrow(let edge):
      let (code, function): (UInt16, Int) =
        switch edge {
        case .left: (123, NSLeftArrowFunctionKey)
        case .right: (124, NSRightArrowFunctionKey)
        case .top: (126, NSUpArrowFunctionKey)
        case .bottom: (125, NSDownArrowFunctionKey)
        }
      let characters = String(Character(UnicodeScalar(UInt16(function))!))
      send(event(characters: characters, keyCode: code, flags: modifiers.union(.numericPad).union(.function)), to: view)
    }
  }

  private static func send(_ event: NSEvent, to view: AnnotateView) {
    if view.focus == .prompt { view.promptPanel.textView.keyDown(with: event) } else { view.keyDown(with: event) }
  }

  private static func event(characters: String, keyCode: UInt16, flags: NSEvent.ModifierFlags) -> NSEvent {
    NSEvent.keyEvent(
      with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil,
      characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode)!
  }
}
