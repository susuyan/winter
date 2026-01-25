import Foundation
import AppKit
import SwiftUI

/// 负责 Slash 菜单面板的创建、显示和定位
final class SlashMenuPanelController {
    // MARK: - Types

    /// 菜单面板配置
    struct PanelConfig {
        static let offsetX: CGFloat = 0
        static let offsetY: CGFloat = 8        // 菜单与光标的垂直间距
        static let maxMenuWidth: CGFloat = 320
        static let maxMenuHeight: CGFloat = 400
        static let cornerRadius: CGFloat = 8
        static let shadowRadius: CGFloat = 12
    }

    // MARK: - Properties

    private var panel: NSPanel?
    private var hostingController: NSHostingController<SlashMenuView>?

    var isMenuVisible: Bool {
        panel?.isVisible ?? false
    }

    // MARK: - Public Methods

    /// 在指定位置显示菜单
    /// - Parameters:
    ///   - position: 菜单左上角的屏幕坐标
    ///   - size: 菜单的尺寸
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

        let frame = NSRect(origin: position, size: size)
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()

        Logger.debug("Menu displayed at \(position)", category: Logger.menu)
    }

    /// 在光标下方显示菜单
    /// - Parameters:
    ///   - caretPosition: 光标在屏幕上的位置（通常为光标底部中心）
    ///   - caretHeight: 光标的高度（用于计算基准位置）
    ///   - menuSize: 菜单的尺寸
    func show(belowCaret caretPosition: CGPoint, caretHeight: CGFloat, menuSize: CGSize) {
        Logger.debug("Panel.show below caret at \(caretPosition)", category: Logger.menu)

        // 计算菜单位置：光标正下方
        let menuOrigin = calculateMenuOrigin(
            caretPosition: caretPosition,
            caretHeight: caretHeight,
            menuSize: menuSize
        )

        Logger.debug("Menu origin calculated: \(menuOrigin)", category: Logger.menu)

        show(at: menuOrigin, size: menuSize)
    }

    func hide() {
        panel?.orderOut(nil)
        Logger.debug("Menu hidden", category: Logger.menu)
    }

    // MARK: - Private Methods

    /// 计算菜单在光标下方显示的坐标
    /// - Parameters:
    ///   - caretPosition: 光标位置
    ///   - caretHeight: 光标高度
    ///   - menuSize: 菜单尺寸
    /// - Returns: 菜单左上角的屏幕坐标
    private func calculateMenuOrigin(
        caretPosition: CGPoint,
        caretHeight: CGFloat,
        menuSize: CGSize
    ) -> CGPoint {
        // DEBUG: 写死坐标为 (0, 0) 来排查问题
        Logger.debug("DEBUG: caretPosition=\(caretPosition), caretHeight=\(caretHeight), menuSize=\(menuSize)", category: Logger.menu)
        
        // 转换坐标
        let cocoaPoint = convertToCocoaCoordinate(from: AXTextCaret.getCursorScreenPosition()!)

        let finalPoint = CGPoint(x: cocoaPoint.x, y: cocoaPoint.y)
        
        return finalPoint
    }


    func convertToCocoaCoordinate(from screenPoint: CGPoint) -> CGPoint {
    // 1. 获取主屏幕（或者当前光标所在的屏幕）
    guard let mainScreen = NSScreen.main else { return screenPoint }
    
    // 2. 转换 Y 轴：窗口 Y = 屏幕总高度 - 物理 Y
    let screenHeight = mainScreen.frame.height

    // 菜单高度    
    let menuHeight = 160.0
    // 内容菜单高度
    let contentMenuHeight = 80.0
        
        let cocoaY = screenHeight - screenPoint.y - menuHeight - contentMenuHeight
    
    return CGPoint(x: screenPoint.x, y: cocoaY)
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
