import SwiftUI

struct ContentView: View {
    @State private var snap = MemoryStats.snapshot()
    @State private var lastAction = ""

    var body: some View {
        NavigationView {
            List {
                Section("Система") {
                    row("Свободно", String(format: "%.0f MB", snap.systemFreeMB))
                    row("Занято", String(format: "%.0f MB", snap.systemUsedMB))
                }
                Section("Это приложение") {
                    row("Использует", String(format: "%.1f MB", snap.appMB))
                }
                Section {
                    Button("Освободить кэш приложения") {
                        MemoryStats.freeOwnCaches()
                        snap = MemoryStats.snapshot()
                        lastAction = "Кэш приложения очищен"
                    }
                    Button("Обновить") { snap = MemoryStats.snapshot() }
                }
                if !lastAction.isEmpty {
                    Section { Text(lastAction).foregroundColor(.secondary) }
                }
            }
            .navigationTitle("Memory")
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).foregroundColor(.secondary) }
    }
}
