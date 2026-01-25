import AppKit
import SwiftUI

final class SlashMenuPanelController {
    static let shared = SlashMenuPanelController()

    private var panel: NSPanel?
    private let panelSize = CGSize(width: 240, height: 180)

    private init() {}

    var isVisible: Bool {
        panel?.isVisible == true
    }

    func show(anchorRect: CGRect) {
        let panel = ensurePanel()
        position(panel: panel, anchorRect: anchorRect)
        panel.orderFrontRegardless()
    }

    func hide() {
        panel?.orderOut(nil)
    }

    private func ensurePanel() -> NSPanel {
        if let panel {
            return panel
        }

        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = false
        panel.hidesOnDeactivate = false

        let rootView = SlashMenuView { action in
            if action == "close" {
                self.hide()
            } else {
                print("SlashMenu action:", action)
                self.hide()
            }
        }

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = NSRect(origin: .zero, size: panelSize)
        panel.contentView = hostingView

        self.panel = panel
        return panel
    }

    private func position(panel: NSPanel, anchorRect: CGRect) {
        let offsetY: CGFloat = 8
        let anchorPoint = CGPoint(x: anchorRect.midX, y: anchorRect.midY)
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(anchorPoint) }) ?? NSScreen.main {
            let visible = screen.visibleFrame
            let baseX = anchorRect.midX - (panelSize.width / 2)
            let originBelow = CGPoint(x: baseX, y: anchorRect.minY - panelSize.height - offsetY)
            let originAbove = CGPoint(x: baseX, y: anchorRect.maxY + offsetY)

            let rectBelow = NSRect(origin: originBelow, size: panelSize)
            let rectAbove = NSRect(origin: originAbove, size: panelSize)

            var origin: CGPoint
            if visible.contains(rectBelow) {
                origin = originBelow
            } else if visible.contains(rectAbove) {
                origin = originAbove
            } else {
                origin = originBelow
            }

            origin.x = min(max(origin.x, visible.minX), visible.maxX - panelSize.width)
            origin.y = min(max(origin.y, visible.minY), visible.maxY - panelSize.height)
            panel.setFrame(NSRect(origin: origin, size: panelSize), display: false)
            return
        }

        let origin = CGPoint(x: anchorRect.minX, y: anchorRect.minY - panelSize.height - offsetY)
        panel.setFrame(NSRect(origin: origin, size: panelSize), display: false)
    }
}
