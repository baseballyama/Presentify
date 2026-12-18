import AppKit
import Carbon.HIToolbox

@MainActor
final class AppController: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let drawItem = NSMenuItem(title: "", action: #selector(toggleDrawing), keyEquivalent: "a")
    private let overlay = OverlayController()
    private var hotKeys: [HotKey] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        overlay.onDrawingChange = { [weak self] in self?.updateStatus() }

        let modifiers = UInt32(controlKey | optionKey)
        let draw = HotKey(id: 1, keyCode: UInt32(kVK_ANSI_A), modifiers: modifiers) { [weak self] in
            self?.overlay.toggleDrawing()
        }
        let clear = HotKey(id: 2, keyCode: UInt32(kVK_ANSI_C), modifiers: modifiers) { [weak self] in
            self?.overlay.clear()
        }
        hotKeys = [draw, clear].compactMap { $0 }

        buildMenu()
        updateStatus()

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    private func buildMenu() {
        let menu = NSMenu()
        let clearItem = NSMenuItem(title: "すべて消す", action: #selector(clear), keyEquivalent: "c")
        for item in [drawItem, clearItem] {
            item.target = self
            item.keyEquivalentModifierMask = [.control, .option]
            menu.addItem(item)
        }
        if hotKeys.count < 2 {
            menu.addItem(NSMenuItem(title: "⚠ ショートカットを登録できませんでした", action: nil, keyEquivalent: ""))
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    private func updateStatus() {
        drawItem.title = overlay.isDrawing ? "描画を終える（枠は残す）" : "赤い四角を描く"
        let symbol = overlay.isDrawing ? "rectangle.inset.filled" : "rectangle.dashed"
        statusItem.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "PresenterMate")
    }

    @objc private func toggleDrawing() { overlay.toggleDrawing() }
    @objc private func clear() { overlay.clear() }
    @objc private func screensChanged() { overlay.reset() }
}
