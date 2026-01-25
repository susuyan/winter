import SwiftUI
import AppKit

struct ContentView: View {
    @StateObject private var accessibilityManager = AccessibilityManager.shared

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "pencil.tip")
                .resizable()
                .frame(width: 60, height: 60)
                .foregroundStyle(.blue)

            Text("Winter")
                .font(.largeTitle)
                .fontWeight(.bold)

            accessibilityStatusView

            Spacer()
        }
        .padding(40)
        .frame(width: 400, height: 400)
        .onAppear {
            startSlashMenuMonitoring()
        }
    }

    @ViewBuilder
    private var accessibilityStatusView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("可访问性权限", systemImage: accessibilityManager.isTrusted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundColor(accessibilityManager.isTrusted ? .green : .orange)

            if accessibilityManager.isTrusted {
                Text("已授权，可以监控 Notes 应用中的斜杠命令")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Text("需要授权才能使用斜杠命令功能")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button("打开系统设置") {
                    AccessibilityManager.shared.openAccessibilitySettings()
                }
                .buttonStyle(.borderedProminent)

                Button("刷新状态") {
                    accessibilityManager.checkPermission()
                }
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func startSlashMenuMonitoring() {
        guard accessibilityManager.isTrusted else {
            Logger.info("Slash menu monitoring not started: Accessibility not trusted", category: Logger.menu)
            return
        }

        SlashMenuCoordinator.shared.start()
    }
}

#Preview {
    ContentView()
}
