import Foundation
import AppKit
import SwiftUI

/// 负责 Slash 菜单面板的创建、显示和定位
final class SlashMenuPanelController {
    // MARK: - Types

    /// 菜单面板配置
    struct PanelConfig {
        static let offsetY: CGFloat = 8
        static let maxMenuWidth: CGFloat = 320
        static let maxMenuHeight: CGFloat = 400
    }

    // MARK: - Properties

    private var panel: NSPanel?
    private var hostingController: NSHostingController<SlashMenuView>?

    var isMenuVisible: Bool {
        panel?.isVisible ?? false
    }

    // MARK: - Public Methods

    /// 在指定位置显示菜单
    func show(at position: CGPoint, size: CGSize) {
        Logger.debug("Panel.show at \(position)", category: Logger.menu)
        hide()

        let view = SlashMenuView { [weak self] action in
            Logger.debug("Menu action: \(action)", category: Logger.menu)
            if action == "close" {
                self?.hide()
            }
        }

        let hosting = NSHostingController(rootView: view)
        hostingController = hosting

        let panel = getOrCreatePanel()
        panel.contentViewController = hosting
        panel.setFrame(NSRect(origin: position, size: size), display: true)
        panel.orderFrontRegardless()
    }

    /// 在光标下方显示菜单
    func show(belowCaret caretPosition: CGPoint, caretHeight: CGFloat, menuSize: CGSize) {
        Logger.debug("Panel.show below caret at \(caretPosition)", category: Logger.menu)

        let menuOrigin = calculateMenuOrigin(
            caretPosition: caretPosition,
            caretHeight: caretHeight,
            menuSize: menuSize
        )

        Logger.debug("Menu origin: \(menuOrigin)", category: Logger.menu)
        show(at: menuOrigin, size: menuSize)
    }

    func hide() {
        panel?.orderOut(nil)
        Logger.debug("Menu hidden", category: Logger.menu)
    }

    // MARK: - Private Methods

    /// 计算菜单在光标下方显示的坐标
    private func calculateMenuOrigin(
        caretPosition: CGPoint,
        caretHeight: CGFloat,
        menuSize: CGSize
    ) -> CGPoint {
        // Core Graphics 坐标系 (原点左下角) -> Cocoa 坐标系 (原点左上角)
        let screenHeight = NSScreen.main?.frame.height ?? 1080
        let cocoaY = screenHeight - AXTextCaret.getCursorScreenPosition()!.y

        // 光标正下方，水平居中
        let menuX = AXTextCaret.getCursorScreenPosition()!.x
        let menuY = cocoaY - 160 - 60

        return CGPoint(x: menuX, y: menuY)
    }

    private func getOrCreatePanel() -> NSPanel {
        if let existingPanel = panel {
            return existingPanel
        }

        let newPanel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        newPanel.isReleasedWhenClosed = false
        newPanel.backgroundColor = .clear
        newPanel.isOpaque = false
        newPanel.hasShadow = true
        newPanel.level = .floating
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        newPanel.hidesOnDeactivate = false
        newPanel.ignoresMouseEvents = false

        panel = newPanel
        Logger.debug("Panel created", category: Logger.menu)

        return newPanel
    }
}
