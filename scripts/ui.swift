// Small remote control for the interface test. It reads the app through the accessibility API, as VoiceOver does,
// so a control without a name is also a failure here.
// Usage: ui open | press <name> | doubleclick <name> | has <text> | type <text> | quit | window | order | dump
import AppKit

func attribute(_ element: AXUIElement, _ name: String) -> Any? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

func children(_ element: AXUIElement, _ name: String = kAXChildrenAttribute) -> [AXUIElement] {
    attribute(element, name) as? [AXUIElement] ?? []
}

func role(_ element: AXUIElement) -> String { attribute(element, kAXRoleAttribute) as? String ?? "" }

func text(_ element: AXUIElement) -> String {
    [kAXTitleAttribute, kAXDescriptionAttribute, "AXAttributedDescription", kAXValueAttribute]
        .compactMap { name in
            let value = attribute(element, name)
            return (value as? String) ?? (value as? NSAttributedString)?.string
        }
        .filter { !$0.isEmpty }
        .joined(separator: " | ")
}

func descendants(_ element: AXUIElement) -> [AXUIElement] {
    children(element).flatMap { [$0] + descendants($0) }
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

/// "Clean" must not find "Cleanup preview", and a row can end with its status.
func button(named name: String, in elements: [AXUIElement]) -> AXUIElement {
    let found = elements.first { element in
        [kAXButtonRole, kAXRadioButtonRole].contains(role(element))
            && text(element).components(separatedBy: " | ").contains { $0 == name || $0.hasPrefix(name + ",") }
    }
    guard let found else { fail("There is no button named \(name)") }
    return found
}

func press(_ element: AXUIElement) {
    let result = AXUIElementPerformAction(element, kAXPressAction as CFString)
    // Opening a window can keep the app busy past the limit of the call, and that is not a failure.
    guard result == .success || result == .cannotComplete else {
        fail("The press failed with error \(result.rawValue)")
    }
}

guard AXIsProcessTrusted() else { fail("This process may not use the accessibility API") }
guard let app = NSWorkspace.shared.runningApplications.first(where: { $0.localizedName == "backSweep" }) else {
    fail("backSweep is not running")
}
let root = AXUIElementCreateApplication(app.processIdentifier)
let everything = children(root, kAXWindowsAttribute).flatMap { [$0] + descendants($0) }
let operand = CommandLine.arguments.dropFirst(2).first ?? ""

switch CommandLine.arguments.dropFirst().first {
case "open":
    guard let bar = attribute(root, "AXExtrasMenuBar"), let icon = children(bar as! AXUIElement).first else {
        fail("The icon is not in the menu bar")
    }
    press(icon)
case "press":
    press(button(named: operand, in: everything))
case "doubleclick":
    // With the mouse, near the corner where the next button appears.
    var origin = CGPoint.zero
    var size = CGSize.zero
    let element = button(named: operand, in: everything)
    guard let position = attribute(element, kAXPositionAttribute), let extent = attribute(element, kAXSizeAttribute),
        AXValueGetValue(position as! AXValue, .cgPoint, &origin), AXValueGetValue(extent as! AXValue, .cgSize, &size)
    else { fail("\(operand) has no position") }
    let point = CGPoint(x: origin.x + size.width - 30, y: origin.y + size.height - 7)
    for click in 1...2 {
        for type in [CGEventType.leftMouseDown, .leftMouseUp] {
            let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
            event?.setIntegerValueField(.mouseEventClickState, value: Int64(click))
            event?.post(tap: .cghidEventTap)
            usleep(80_000)
        }
    }
case "has":
    print(everything.contains { text($0).contains(operand) })
case "type":
    // Keys that are pressed by their code: an accent with its dead key, one with no letter after it, Command-A, which must not write anything,
    // the Enter of the keypad and Escape.
    let keys: [Character: (code: CGKeyCode, flags: [CGEventFlags])] = [
        "é": (14, [.maskAlternate, []]), "´": (14, [.maskAlternate]), "⌘": (0, [.maskCommand]), "⌤": (76, [[]]),
        "⎋": (53, [[]]),
    ]
    for character in operand {
        let key = keys[character]
        for flags in key?.flags ?? [[]] {
            for isDown in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: key?.code ?? 0, keyDown: isDown)
                event?.flags = flags
                if key == nil {
                    var codes = Array(String(character).utf16)
                    event?.keyboardSetUnicodeString(stringLength: codes.count, unicodeString: &codes)
                }
                event?.post(tap: .cghidEventTap)
                usleep(20_000)
            }
        }
    }
case "quit":
    // What macOS does when the user logs out.
    guard app.terminate() else { fail("The app did not accept the request to quit") }
case "window":
    // Number of the largest window, for screencapture.
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    let windows = list.filter { $0[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier }
    let area = { (window: [String: Any]) -> CGFloat in
        let bounds = window[kCGWindowBounds as String] as? [String: CGFloat] ?? [:]
        return (bounds["Width"] ?? 0) * (bounds["Height"] ?? 0)
    }
    guard let window = windows.max(by: { area($0) < area($1) }) else { fail("There is no window") }
    print(window[kCGWindowNumber as String] ?? "")
case "order":
    // Owner of the windows from front to back, to see what covers what. Icons and menu bars are left out.
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    for window in list {
        let bounds = window[kCGWindowBounds as String] as? [String: CGFloat] ?? [:]
        guard bounds["Height"] ?? 0 > 60, bounds["Width"] ?? 0 > 60 else { continue }
        print(window[kCGWindowOwnerName as String] ?? "", window[kCGWindowLayer as String] ?? "", bounds)
    }
case "dump":
    for element in everything {
        var names: CFArray?
        _ = AXUIElementCopyAttributeNames(element, &names)
        print(role(element), text(element), role(element) == kAXButtonRole ? "\(names as? [String] ?? [])" : "")
    }
default:
    fail("Unknown command. The first lines of this file list them.")
}
