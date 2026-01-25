import Foundation
import AppKit

/// 协调斜杠菜单的显示逻辑
final class SlashMenuCoordinator {
    // MARK: - Properties

    static let shared = SlashMenuCoordinator()

    private let panelController = SlashMenuPanelController()
    private let menuSize = CGSize(width: 260, height: 200)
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

    // MARK: - Private Methods

    private func setupWorkspaceObservers() {
        removeWorkspaceObservers()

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

        if app.bundleIdentifier != "com.apple.Notes" && panelController.isMenuVisible {
            Logger.debug("Notes lost focus, hiding menu", category: Logger.menu)
            hideMenu()
        }
    }

    private func setupWindowTracker() {
        NotesWindowTracker.shared.onWindowFrameChanged = { [weak self] _ in
            self?.hideMenu()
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
        panelController.show(
            belowCaret: trigger.caretPosition,
            caretHeight: trigger.caretHeight,
            menuSize: menuSize
        )

        Logger.debug("Menu shown below caret at \(trigger.caretPosition)", category: Logger.menu)
    }

    private func hideMenu() {
        panelController.hide()
    }
}
