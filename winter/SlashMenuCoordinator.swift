import Foundation
import AppKit

/// 协调斜杠菜单的显示逻辑
final class SlashMenuCoordinator {
    // MARK: - Types

    enum MenuPosition {
        case aboveCaret(CGPoint)      // 光标上方
        case belowCaret(CGPoint)      // 光标下方
        case nearBottomRight(CGPoint) // 窗口右下角附近
    }

    struct MenuLayout {
        let position: CGPoint          // 左上角位置 (Cocoa 坐标系)
        let maxHeight: CGFloat
    }

    // MARK: - Properties

    static let shared = SlashMenuCoordinator()

    private let panelController = SlashMenuPanelController()
    private var lastMenuPosition: CGPoint?
    private let menuSize = CGSize(width: 260, height: 200)
    private let padding: CGFloat = 16

    // 用于监听应用切换
    private var workspaceObservers: [NSObjectProtocol] = []

    // MARK: - Lifecycle

    private init() {}

    deinit {
        removeWorkspaceObservers()
    }

    // MARK: - Public Methods

    func start() {
        setupWindowTracker()
        setupTextDetector()
        setupWorkspaceObservers()

        Logger.info("Slash menu coordinator started", category: Logger.menu)
    }

    func stop() {
        NotesWindowTracker.shared.stopTracking()
        TextChangeDetector.shared.stopDetection()
        removeWorkspaceObservers()

        hideMenu()

        Logger.info("Slash menu coordinator stopped", category: Logger.menu)
    }

    func showMenu(at position: CGPoint) {
        let layout = calculateMenuLayout(for: position)

        panelController.show(at: layout.position, size: menuSize)
        lastMenuPosition = layout.position

        Logger.debug("Menu shown at \(layout.position)", category: Logger.menu)
    }

    func hideMenu() {
        panelController.hide()
        lastMenuPosition = nil

        Logger.debug("Menu hidden", category: Logger.menu)
    }

    func updateMenuPosition() {
        guard let lastPos = lastMenuPosition else { return }

        // 窗口变化时隐藏菜单（更简单，不会出现意外行为）
        hideMenu()
        Logger.debug("Window changed, menu hidden", category: Logger.menu)
    }

    // MARK: - Private Methods

    private func setupWorkspaceObservers() {
        removeWorkspaceObservers()

        // 监听应用激活切换
        let observer = NotificationCenter.default.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: NSWorkspace.shared,
            queue: .main
        ) { [weak self] notification in
            self?.handleAppActivation(notification)
        }
        workspaceObservers.append(observer)

        Logger.debug("Workspace observers set up", category: Logger.menu)
    }

    private func removeWorkspaceObservers() {
        for observer in workspaceObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        workspaceObservers.removeAll()
    }

    private func handleAppActivation(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
            return
        }

        // 如果 Notes 失去焦点，隐藏菜单
        if app.bundleIdentifier != "com.apple.Notes" && panelController.isMenuVisible {
            Logger.debug("Notes lost focus, hiding menu", category: Logger.menu)
            hideMenu()
        }
    }

    private func setupWindowTracker() {
        NotesWindowTracker.shared.onWindowFrameChanged = { [weak self] _ in
            self?.handleWindowChanged()
        }
        NotesWindowTracker.shared.startTracking()
    }

    private func setupTextDetector() {
        TextChangeDetector.shared.onSlashDetected = { [weak self] trigger in
            self?.handleSlashDetected(trigger)
        }
        TextChangeDetector.shared.startDetection()
    }

    private func handleSlashDetected(_ trigger: TextChangeDetector.SlashTrigger) {
        // 使用新 API：在光标下方显示菜单
        panelController.show(
            belowCaret: trigger.caretPosition,
            caretHeight: trigger.caretHeight,
            menuSize: menuSize
        )

        Logger.debug("Menu shown below caret at \(trigger.caretPosition)", category: Logger.menu)

        // TODO: 可以根据 trigger.textBeforeSlash 过滤菜单项
    }

    private func handleWindowChanged() {
        // 窗口变化时隐藏菜单
        hideMenu()
    }

    private func calculateMenuLayout(for caretPosition: CGPoint) -> MenuLayout {
        // 简化逻辑：直接放在光标位置右下方
        let padding: CGFloat = 10
        var menuX = caretPosition.x + padding
        var menuY = caretPosition.y + padding

        // 简单边界检查
        if let screen = NSScreen.main {
            let screenFrame = screen.frame
            menuX = max(padding, min(menuX, screenFrame.width - 260 - padding))
            menuY = max(padding, min(menuY, screenFrame.height - 200 - padding))
        }

        return MenuLayout(
            position: CGPoint(x: menuX, y: menuY),
            maxHeight: 200
        )
    }
}
