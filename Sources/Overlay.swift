import AppKit
import Carbon.HIToolbox

/// 各ディスプレイに透明なパネルを重ねる。パネルは描画中か枠が残っている間だけ存在する。
@MainActor
final class OverlayController {
    private(set) var isDrawing = false
    var onDrawingChange: () -> Void = {}
    private var panels: [OverlayPanel] = []

    func toggleDrawing() {
        isDrawing ? stopDrawing() : startDrawing()
    }

    /// 枠を消す。描画中なら描画は続ける。
    func clear() {
        panels.forEach { $0.canvas.removeAll() }
        if !isDrawing { closeEmptyPanels() }
    }

    /// 枠を消して描画も終える。
    func reset() {
        panels.forEach { $0.canvas.removeAll() }
        stopDrawing()
    }

    private func startDrawing() {
        isDrawing = true
        for screen in NSScreen.screens where !panels.contains(where: { $0.frame == screen.frame }) {
            let panel = OverlayPanel(frame: screen.frame)
            panel.canvas.onEscape = { [weak self] in self?.reset() }
            panels.append(panel)
        }
        for panel in panels {
            panel.setDrawing(true)
            panel.orderFrontRegardless()
        }
        let mouse = NSEvent.mouseLocation
        (panels.first { NSMouseInRect(mouse, $0.frame, false) } ?? panels.first)?.makeKey()
        onDrawingChange()
    }

    private func stopDrawing() {
        isDrawing = false
        panels.forEach { $0.setDrawing(false) }
        closeEmptyPanels()
        onDrawingChange()
    }

    private func closeEmptyPanels() {
        panels.removeAll { panel in
            guard panel.canvas.isEmpty else { return false }
            panel.close()
            return true
        }
    }
}

/// 下のアプリ（スライドショーなど）を非アクティブにせずに、キーとマウスを受け取るパネル。
final class OverlayPanel: NSPanel {
    let canvas = CanvasView()

    init(frame: NSRect) {
        super.init(
            contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        animationBehavior = .none
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        contentView = canvas
        setDrawing(false)
    }

    override var canBecomeKey: Bool { !ignoresMouseEvents }

    func setDrawing(_ drawing: Bool) {
        if !drawing { canvas.finishDrag() }
        ignoresMouseEvents = !drawing
        // 完全に透明な部分はクリックが下へ抜けるので、描画中だけ見えない程度に色を付ける。
        backgroundColor = drawing ? NSColor.black.withAlphaComponent(0.01) : .clear
        if !drawing && isKeyWindow {
            // キー入力を下のアプリへ返す。
            orderOut(nil)
            if !canvas.isEmpty { orderFrontRegardless() }
        }
    }
}

/// 枠は CALayer の border だけで表す。ビットマップを持たず、ドラッグ中も CPU で描き直さない。
final class CanvasView: NSView {
    var onEscape: () -> Void = {}
    private var boxes: [CALayer] = []
    private var dragStart: NSPoint?

    var isEmpty: Bool { boxes.isEmpty }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.cursorUpdate, .activeAlways, .inVisibleRect], owner: self))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func cursorUpdate(with event: NSEvent) { NSCursor.crosshair.set() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    override func mouseDown(with event: NSEvent) {
        finishDrag()
        dragStart = convert(event.locationInWindow, from: nil)
        let box = CALayer()
        box.borderColor = NSColor.systemRed.cgColor
        box.borderWidth = 4
        box.cornerRadius = 4
        // 位置や大きさの暗黙のアニメーションを止める。
        box.actions = ["position": NSNull(), "bounds": NSNull()]
        layer?.addSublayer(box)
        boxes.append(box)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = dragStart, let box = boxes.last else { return }
        let end = convert(event.locationInWindow, from: nil)
        box.frame = NSRect(
            x: min(start.x, end.x), y: min(start.y, end.y),
            width: abs(end.x - start.x), height: abs(end.y - start.y)
        ).intersection(bounds)
    }

    override func mouseUp(with event: NSEvent) { finishDrag() }

    override func keyDown(with event: NSEvent) {
        switch Int(event.keyCode) {
        case kVK_Escape: onEscape()
        case kVK_Delete: undo()
        default: break
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
              event.charactersIgnoringModifiers == "z"
        else { return false }
        undo()
        return true
    }

    /// ドラッグを確定する。クリックだけの小さすぎる枠は残さない。
    func finishDrag() {
        guard dragStart != nil else { return }
        dragStart = nil
        if let box = boxes.last, box.frame.width < 8 || box.frame.height < 8 { undo() }
    }

    func removeAll() {
        dragStart = nil
        boxes.forEach { $0.removeFromSuperlayer() }
        boxes.removeAll()
    }

    private func undo() {
        dragStart = nil
        boxes.popLast()?.removeFromSuperlayer()
    }
}
