import SwiftUI
import SwiftData

struct ContentView: View {
    @StateObject private var accessibilityManager = AccessibilityManager.shared
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query private var items: [Item]

    var body: some View {
        NavigationSplitView {
            VStack {
                if !accessibilityManager.isTrusted {
                    VStack(spacing: 10) {
                        Text("Accessibility Permission Required")
                            .font(.headline)
                            .foregroundColor(.red)
                        Text("请前往 系统设置 → 隐私与安全性 → 辅助功能，打开 winter。授权后回到应用会自动刷新。")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Grant Permission") {
                            accessibilityManager.requestPermission()
                        }
                        .buttonStyle(.borderedProminent)

                        Button("Open System Settings") {
                            accessibilityManager.openAccessibilitySettings()
                        }

                        Button("Check Again") {
                            accessibilityManager.checkPermission()
                        }
                    }
                    .padding()
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(8)
                    .padding()
                } else {
                    Text("Accessibility Permission Granted")
                        .font(.headline)
                        .foregroundColor(.green)
                        .padding()
                }

                List {
                    ForEach(items) { item in
                        NavigationLink {
                            Text("Item at \(item.timestamp, format: Date.FormatStyle(date: .numeric, time: .standard))")
                        } label: {
                            Text(item.timestamp, format: Date.FormatStyle(date: .numeric, time: .standard))
                        }
                    }
                    .onDelete(perform: deleteItems)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
            .toolbar {
                ToolbarItem {
                    Button(action: addItem) {
                        Label("Add Item", systemImage: "plus")
                    }
                }
            }
        } detail: {
            Text("Select an item")
        }
        .onAppear {
            accessibilityManager.checkPermission()
            if accessibilityManager.isTrusted {
                NotesObserver.shared.startMonitoring()
            }
        }
        .onChange(of: accessibilityManager.isTrusted, perform: { isTrusted in
            if isTrusted {
                NotesObserver.shared.startMonitoring()
            } else {
                NotesObserver.shared.stopMonitoring()
            }
        })
        .onChange(of: scenePhase, perform: { phase in
            if phase == .active {
                accessibilityManager.checkPermission()
            }
        })
    }

    private func addItem() {
        withAnimation {
            let newItem = Item(timestamp: Date())
            modelContext.insert(newItem)
        }
    }

    private func deleteItems(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                modelContext.delete(items[index])
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Item.self, inMemory: true)
}
