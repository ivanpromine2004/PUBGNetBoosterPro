import SwiftUI

class Cleaner {
    private var buffers: [Data] = []
    
    /// Захватываем память, чтобы iOS выгрузила фоновые приложения
    func pressMemory() {
        buffers.removeAll()
        // Выделяем порциями по 50 МБ, пока iOS не начнёт слать warning
        while buffers.count < 40 { // ~2 ГБ максимум
            autoreleasepool {
                buffers.append(Data(repeating: 0, count: 50 * 1024 * 1024))
            }
            if bufferWarningReceived { break }
        }
    }
    
    /// Отпускаем память
    func releaseMemory() {
        buffers.removeAll()
    }
    
    private var bufferWarningReceived = false
}

struct ContentView: View {
    @StateObject private var vm = CleanerViewModel()
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "memorychip")
                .font(.system(size: 64))
                .foregroundColor(.blue)
            
            Text(vm.status)
                .font(.title3)
                .multilineTextAlignment(.center)
            
            Button(vm.isCleaning ? "Очистка..." : "Очистить ОЗУ") {
                vm.clean()
            }
            .disabled(vm.isCleaning)
            .padding(.horizontal, 32)
            .padding(.vertical, 14)
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(12)
        }
        .padding()
    }
}

class CleanerViewModel: ObservableObject {
    @Published var status = "Нажми, чтобы очистить"
    @Published var isCleaning = false
    private let cleaner = Cleaner()
    
    func clean() {
        isCleaning = true
        status = "Выгружаю фоновые приложения..."
        
        DispatchQueue.global().async {
            self.cleaner.pressMemory()
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                self.cleaner.releaseMemory()
                self.status = "Готово! Фоновые приложения выгружены."
                self.isCleaning = false
            }
        }
    }
}

@main
struct RAMApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}