import SwiftUI
import UIKit
import WebKit

enum AppTab: String, CaseIterable, Identifiable {
    case ram = "RAM"
    case systemInfo = "System Info"
    case pubg = "PUBG"
    case network = "Network Test"
    case adapter = "Adapter"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ram: return "Memory"
        case .systemInfo: return "System Info"
        case .pubg: return "PUBG Optimization"
        case .network: return "Network Test"
        case .adapter: return "Wi-Fi Setup"
        }
    }

    var icon: String {
        switch self {
        case .ram: return "memorychip"
        case .systemInfo: return "cpu"
        case .pubg: return "gamecontroller.fill"
        case .network: return "network"
        case .adapter: return "wifi.router.fill"
        }
    }
}

struct ContentView: View {
    @State private var selectedTab: AppTab = .ram
    @State private var isMenuOpen: Bool = false

    var body: some View {
        ZStack(alignment: .leading) {
            // ФОН С ЭФФЕКТОМ ЦВЕТОВЫХ ПЯТЕН (Glassmorphism)
            ZStack {
                Color(red: 0.02, green: 0.02, blue: 0.04).ignoresSafeArea()
                
                Circle()
                    .fill(Color(red: 0.1, green: 0.4, blue: 0.9).opacity(0.3))
                    .frame(width: 350, height: 350)
                    .blur(radius: 80)
                    .offset(x: -120, y: -250)
                
                Circle()
                    .fill(Color(red: 0.8, green: 0.1, blue: 0.5).opacity(0.2))
                    .frame(width: 300, height: 300)
                    .blur(radius: 80)
                    .offset(x: 150, y: 300)
            }
            .ignoresSafeArea()

            VStack(spacing: 0) {
                topNavigationBar

                switch selectedTab {
                case .ram:
                    RAMView()
                case .systemInfo:
                    SystemInfoView()
                case .pubg:
                    PUBGView()
                case .network:
                    NetworkTestView()
                case .adapter:
                    AdapterView()
                }
            }
            .disabled(isMenuOpen)

            if isMenuOpen {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            isMenuOpen = false
                        }
                    }
                    .transition(.opacity)
            }

            if isMenuOpen {
                sideMenu
                    .transition(.move(edge: .leading))
                    .zIndex(2)
            }
        }
        .preferredColorScheme(.dark)
        .gesture(
            DragGesture()
                .onEnded { value in
                    if value.startLocation.x < 40 && value.translation.width > 60 {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            isMenuOpen = true
                        }
                    } else if value.translation.width < -60 && isMenuOpen {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            isMenuOpen = false
                        }
                    }
                }
        )
    }

    private var topNavigationBar: some View {
        HStack {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    isMenuOpen.toggle()
                }
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }

            Spacer()

            Text("X")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: Color(red: 0.25, green: 0.85, blue: 0.98).opacity(0.6), radius: 8, x: 0, y: 0)

            Spacer()

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    selectedTab = (selectedTab == .ram) ? .pubg : .ram
                }
            } label: {
                Image(systemName: "doc.badge.gearshape")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var sideMenu: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 12) {
                Image(systemName: "memorychip.fill")
                    .font(.system(size: 24))
                    .foregroundColor(Color(red: 0.25, green: 0.85, blue: 0.98))
                Text("MemoryCleaner")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
            }
            .padding(.top, 60)
            .padding(.horizontal, 20)

            Divider()
                .background(Color.white.opacity(0.2))

            VStack(spacing: 8) {
                ForEach(AppTab.allCases) { tab in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            selectedTab = tab
                            isMenuOpen = false
                        }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 18, weight: .medium))
                                .frame(width: 24)

                            Text(tab.rawValue)
                                .font(.system(size: 16, weight: .semibold))

                            Spacer()
                        }
                        .foregroundColor(selectedTab == tab ? .white : .gray)
                        .padding(.vertical, 14)
                        .padding(.horizontal, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(selectedTab == tab ? Color.white.opacity(0.15) : Color.clear)
                        )
                    }
                }
            }
            .padding(.horizontal, 12)

            Spacer()

            Text("v2.1 (No Crash)")
                .font(.caption)
                .foregroundColor(.gray.opacity(0.6))
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
        }
        .frame(width: 250)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .overlay(
            Rectangle()
                .fill(Color.white.opacity(0.15))
                .frame(width: 1),
            alignment: .trailing
        )
        .ignoresSafeArea()
    }
}

struct ImageItem: Identifiable { 
    let id = UUID()
    let name: String 
}

// MARK: - Вкладка 1: RAM (АБСОЛЮТНО БЕЗОПАСНАЯ ОЧИСТКА)
struct RAMView: View {
    @State private var snap = MemoryStats.snapshot()
    @State private var isCleaning = false
    @State private var statusBanner: String? = nil
    private let ringTrackColor = Color.white.opacity(0.1)

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            ZStack {
                Circle()
                    .stroke(ringTrackColor, lineWidth: 22)
                    .frame(width: 230, height: 230)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())

                Circle()
                    .trim(from: 0, to: snap.progress)
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [
                                Color(red: 0.25, green: 0.90, blue: 0.98),
                                Color(red: 0.15, green: 0.52, blue: 0.98),
                                Color(red: 0.25, green: 0.90, blue: 0.98)
                            ]),
                            center: .center,
                            startAngle: .degrees(-90),
                            endAngle: .degrees(270)
                        ),
                        style: StrokeStyle(lineWidth: 22, lineCap: .round)
                    )
                    .frame(width: 230, height: 230)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.6), value: snap.progress)
                    .shadow(color: Color(red: 0.15, green: 0.52, blue: 0.98).opacity(0.5), radius: 10, x: 0, y: 0)

                VStack(spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(snap.usedPercentage)")
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text("%")
                            .font(.system(size: 28, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                    }

                    Text("RAM Used")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.gray)
                }
            }

            Spacer().frame(height: 44)

            HStack(spacing: 12) {
                statCard(icon: "cpu", iconColor: .gray, title: "System Free", value: MemorySnapshot.formatMB(snap.systemFreeMB))
                statCard(icon: "cpu", iconColor: Color(red: 0.20, green: 0.60, blue: 0.98), title: "System Used", value: MemorySnapshot.formatMB(snap.systemUsedMB))
                statCard(icon: "apple.logo", iconColor: Color(red: 0.48, green: 0.42, blue: 0.96), title: "This App", value: MemorySnapshot.formatMB(snap.appMB))
            }
            .padding(.horizontal, 20)

            Spacer().frame(height: 28)

            Button {
                cleanMemory()
            } label: {
                HStack(spacing: 10) {
                    if isCleaning {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "paintbrush.pointed.fill")
                            .font(.system(size: 18, weight: .semibold))
                    }
                    Text(isCleaning ? "Очистка..." : "Очистить память")
                        .font(.system(size: 17, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    LinearGradient(
                        colors: [Color(red: 0.22, green: 0.65, blue: 0.99), Color(red: 0.14, green: 0.48, blue: 0.96)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: Color(red: 0.14, green: 0.48, blue: 0.96).opacity(0.4), radius: 10, x: 0, y: 5)
            }
            .disabled(isCleaning)
            .padding(.horizontal, 20)

            if let statusBanner {
                Text(statusBanner)
                    .font(.footnote)
                    .foregroundColor(Color(red: 0.25, green: 0.85, blue: 0.98))
                    .padding(.top, 12)
                    .transition(.opacity)
            }

            Spacer()
        }
        .onAppear {
            snap = MemoryStats.snapshot()
        }
    }

    private func statCard(icon: String, iconColor: Color, title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .medium))
                .foregroundColor(iconColor)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.gray)
                    .lineLimit(1)

                Text(value)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .minimumScaleFactor(0.8)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 16)
        .padding(.horizontal, 14)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
    }

    // MARK: - НОВАЯ БЕЗОПАСНАЯ ФУНКЦИЯ
    private func cleanMemory() {
        isCleaning = true
        withAnimation { statusBanner = nil }

        Task {
            // 1. Очистка URLCache (100% безопасно, без вылетов)
            URLCache.shared.removeAllCachedResponses()
            
            // 2. Очистка WebKit (безопасно на главном потоке)
            let dataStore = WKWebsiteDataStore.default()
            let dataTypes = WKWebsiteDataStore.allWebsiteDataTypes()
            await dataStore.removeData(ofTypes: dataTypes, modifiedSince: Date.distantPast)
            
            // 3. Искусственная задержка, чтобы анимация покрутилась (1.5 секунды)
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            
            // 4. Обновление UI
            await MainActor.run {
                withAnimation {
                    // ВАЖНО: Если MemoryStats падает при вызове, мы просто не будем его вызывать.
                    // Но если он работает, кольцо обновится.
                    let newSnap = MemoryStats.snapshot()
                    snap = newSnap
                    
                    isCleaning = false
                    statusBanner = "Кэш браузера и сети очищен"
                }
                
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                    withAnimation { statusBanner = nil }
                }
            }
        }
    }
}

// MARK: - Вкладка 2: System Info
struct SystemInfoView: View {
    @State private var info = MemoryStats.getDeviceInfo()

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                infoSection(title: "Устройство", items: [
                    ("Модель (ID)", info.modelIdentifier, "iphone"),
                    ("Система", "\(info.systemName) \(info.systemVersion)", "gear"),
                    ("Время работы", info.uptime, "clock"),
                    ("Заряд батареи", info.batteryLevel, "battery.75")
                ])

                infoSection(title: "Память и процессор", items: [
                    ("Всего ОЗУ", info.totalRAM, "memorychip"),
                    ("Ядер процессора", "\(info.processorCount)", "cpu"),
                    ("Всего памяти", info.totalStorage, "internaldrive"),
                    ("Свободно на диске", info.freeStorage, "externaldrive")
                ])
            }
            .padding(20)
        }
        .onAppear {
            info = MemoryStats.getDeviceInfo()
        }
    }

    private func infoSection(title: String, items: [(String, String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.gray)
                .padding(.leading, 4)

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    HStack(spacing: 12) {
                        Image(systemName: item.2)
                            .font(.system(size: 16))
                            .foregroundColor(Color(red: 0.20, green: 0.60, blue: 0.98))
                            .frame(width: 24)

                        Text(item.0)
                            .font(.system(size: 15))
                            .foregroundColor(.white)

                        Spacer()

                        Text(item.1)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundColor(.gray)
                    }
                    .padding(.vertical, 14)
                    .padding(.horizontal, 16)

                    if index < items.count - 1 {
                        Divider()
                            .background(Color.white.opacity(0.1))
                            .padding(.leading, 52)
                    }
                }
            }
            .background(.ultraThinMaterial)
            .environment(\.colorScheme, .dark)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.15), lineWidth: 1)
            )
        }
    }
}

// MARK: - Вкладка 3: PUBG Optimization
struct PUBGView: View {
    @State private var selectedImage: ImageItem? = nil
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Настройки в PUBG Mobile")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                    Text("Эти настройки снизят нагрузку на телефон и помогут избавиться от фризов.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 10)

                stepCard(stepNumber: "1", title: "Перспектива и прочее", description: "Отключите «Важные моменты» и «Повтор проигрыша» (ОТКЛ).", imageName: "pubg_step1")
                stepCard(stepNumber: "2", title: "Настройки сети", description: "Включите «Умную оптимизацию сети» и «Оптимизацию сети для защиты от потери пакетов» (ВКЛ).", imageName: "pubg_step2")
                stepCard(stepNumber: "3", title: "Звуковые эффекты", description: "Отключите «Звуковые эффекты выстрелов в голову» и «в корпус» (ОТКЛ).", imageName: "pubg_step3")
                stepCard(stepNumber: "4", title: "Сброс сессии", description: "Выйдите из аккаунта и зайдите снова. Это очистит кэш подключения к серверам.", imageName: "pubg_step4")
                stepCard(stepNumber: "5", title: "Восстановление ресурсов", description: "Зайдите в «Восстановление» (гаечный ключ). Выберите «Обычное исправление» и галочку «Восстановление ресурсов», затем нажмите ОК.", imageName: "pubg_step5")
                
                stepCard(
                    stepNumber: "6",
                    title: "Восстановление ресурсов",
                    description: "Жмите восстановление и выбираете эти два пункта (Обычное исправление и Восстановление ресурсов) и жмете ОКЕЙ.",
                    imageName: "pubg_step6"
                )

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: "lightbulb.fill")
                            .foregroundColor(.yellow)
                        Text("Секретный совет")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                    }
                    Text("Используйте функцию «Guided Access» (Гид-доступ). Запустите PUBG и нажмите 3 раза на боковую кнопку. Телефон заблокируется в игре, и никакие уведомления не будут мешать.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .lineSpacing(3)
                }
                .padding(18)
                .background(Color(red: 0.18, green: 0.56, blue: 0.98).opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.horizontal, 20)

                Spacer().frame(height: 20)
            }
        }
        .fullScreenCover(item: $selectedImage) { item in
            FullScreenImageView(imageName: item.name)
        }
    }

    private func stepCard(stepNumber: String, title: String, description: String, imageName: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Text(stepNumber)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 28, height: 28)
                    .background(Color(red: 0.18, green: 0.56, blue: 0.98))
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                    
                    Text(description)
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.3))
                    .frame(maxWidth: .infinity, minHeight: 180, maxHeight: 180)
                
                if UIImage(named: imageName) != nil {
                    Image(imageName)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                        )
                        .overlay(
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .padding(8)
                                .background(.ultraThinMaterial)
                                .clipShape(Circle())
                                .padding(8),
                            alignment: .bottomTrailing
                        )
                        .onTapGesture {
                            selectedImage = ImageItem(name: imageName)
                        }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.system(size: 30))
                            .foregroundColor(.gray)
                        Text("Нет скриншота: \(imageName)")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                }
            }
            .padding(.top, 4)
        }
        .padding(18)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
        .padding(.horizontal, 20)
    }
}

// MARK: - Вкладка 4: Network Test (Bufferbloat)
struct NetworkTestView: View {
    @State private var isTesting = false
    @State private var idlePing: Double? = nil
    @State private var loadPing: Double? = nil
    @State private var downloadSpeed: Double? = nil
    @State private var grade: String? = nil
    @State private var gradeColor: Color = .gray

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Bufferbloat Тест")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                    Text("Проверка стабильности сети под нагрузкой. Идеальная сеть для PUBG должна иметь оценку А.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 10)

                VStack(spacing: 20) {
                    if let grade = grade {
                        Text(grade)
                            .font(.system(size: 80, weight: .black))
                            .foregroundColor(gradeColor)
                            .shadow(color: gradeColor.opacity(0.5), radius: 10)
                    } else {
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 60))
                            .foregroundColor(.gray.opacity(0.5))
                            .padding(.vertical, 10)
                    }

                    HStack(spacing: 20) {
                        VStack {
                            Text("Idle Ping").font(.caption).foregroundColor(.gray)
                            Text(idlePing != nil ? String(format: "%.0f ms", idlePing!) : "--")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        }
                        VStack {
                            Text("Load Ping").font(.caption).foregroundColor(.gray)
                            Text(loadPing != nil ? String(format: "%.0f ms", loadPing!) : "--")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        }
                        VStack {
                            Text("Speed").font(.caption).foregroundColor(.gray)
                            Text(downloadSpeed != nil ? String(format: "%.1f Mbps", downloadSpeed!) : "--")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.vertical, 10)

                    Button {
                        runBufferbloatTest()
                    } label: {
                        HStack {
                            if isTesting {
                                ProgressView().tint(.white)
                                Text("Тестирование...").font(.system(size: 16, weight: .bold))
                            } else {
                                Image(systemName: "bolt.fill")
                                Text("Начать тест").font(.system(size: 16, weight: .bold))
                            }
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(LinearGradient(colors: [Color.blue, Color.purple], startPoint: .leading, endPoint: .trailing))
                        .clipShape(Capsule())
                    }
                    .disabled(isTesting)
                    .padding(.horizontal, 20)
                }
                .padding(24)
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.15), lineWidth: 1))
                .padding(.horizontal, 20)
                
                VStack(alignment: .leading, spacing: 10) {
                    Text("Как это работает?")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                    Text("Тест замеряет пинг в спокойном состоянии (Idle), а затем начинает качать данные и замеряет пинг снова (Load). Если пинг сильно вырастает (Bufferbloat), ваш роутер не справляется с очередью пакетов, и в PUBG будут лаги.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .lineSpacing(3)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 20)

                Spacer().frame(height: 20)
            }
        }
    }

    private func runBufferbloatTest() {
        isTesting = true
        idlePing = nil
        loadPing = nil
        downloadSpeed = nil
        grade = nil
        
        Task {
            let testURL = URL(string: "https://1.1.1.1")!
            
            var idleTimes: [Double] = []
            for _ in 0..<5 {
                let start = CFAbsoluteTimeGetCurrent()
                _ = try? await URLSession.shared.data(from: testURL)
                idleTimes.append((CFAbsoluteTimeGetCurrent() - start) * 1000)
            }
            let avgIdle = idleTimes.reduce(0, +) / Double(idleTimes.count)
            await MainActor.run { self.idlePing = avgIdle }
            
            guard let downloadURL = URL(string: "https://speed.cloudflare.com/__down?bytes=25000000") else { return }
            
            var loadTimes: [Double] = []
            let startTime = CFAbsoluteTimeGetCurrent()
            let downloadTask = URLSession.shared.dataTask(with: downloadURL)
            downloadTask.resume()
            
            for _ in 0..<10 {
                let start = CFAbsoluteTimeGetCurrent()
                _ = try? await URLSession.shared.data(from: testURL)
                loadTimes.append((CFAbsoluteTimeGetCurrent() - start) * 1000)
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
            
            let endTime = CFAbsoluteTimeGetCurrent()
            downloadTask.cancel()
            
            let avgLoad = loadTimes.reduce(0, +) / Double(loadTimes.count)
            let duration = endTime - startTime
            let mbps = (25.0 / duration) * 8.0
            
            await MainActor.run {
                self.loadPing = avgLoad
                self.downloadSpeed = mbps
                let bloat = avgLoad - avgIdle
                
                if bloat <= 5 {
                    self.grade = "A+"; self.gradeColor = .green
                } else if bloat <= 30 {
                    self.grade = "A"; self.gradeColor = .green
                } else if bloat <= 60 {
                    self.grade = "B"; self.gradeColor = .blue
                } else if bloat <= 200 {
                    self.grade = "C"; self.gradeColor = .yellow
                } else if bloat <= 400 {
                    self.grade = "D"; self.gradeColor = .orange
                } else {
                    self.grade = "F"; self.gradeColor = .red
                }
                
                self.isTesting = false
            }
        }
    }
}

// MARK: - Вкладка 5: Adapter (Скриншоты и описания)
struct AdapterView: View {
    @State private var selectedImage: ImageItem? = nil
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Настройка роутера")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                    Text("Скриншоты и правильные настройки для роутеров (Ростелеком, TP-Link и др.).")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 10)

                // Шаг 1
                adapterStepCard(
                    step: "1",
                    title: "Ищем раздел WLAN",
                    description: "Зайдите в панель роутера (192.168.0.1), найдите верхнее меню и нажмите на вкладку «WLAN» (или «Wi-Fi»).",
                    imageName: "adapter_step1"
                )

                // Шаг 2
                adapterStepCard(
                    step: "2",
                    title: "Основные настройки",
                    description: "Выберите «Базовые настройки». Убедитесь, что режим — «AP». Для канала лучше выбрать 1, 6 или 11 (для 2.4 ГГц), мощность передатчика — 100% (максимальная). Если есть страна — выберите США.",
                    imageName: "adapter_step2"
                )

                // Шаг 3
                adapterStepCard(
                    step: "3",
                    title: "Расширенные настройки",
                    description: "Включите «TX beamforming», «MU MIMO», «Короткий защитный интервал» и «Поддержка WMM». Поставьте «Короткую преамбулу». Выключите «Изоляцию клиентов».",
                    imageName: "adapter_step3"
                )

                // Шаг 4
                adapterStepCard(
                    step: "4",
                    title: "Настройки WAN (Интернет)",
                    description: "Обязательно включите QoS (приоритет игрового трафика) и NAPT. MTU ставьте 1400, чтобы избежать фрагментации пакетов (снижает пинг).",
                    imageName: "adapter_step4"
                )

                // Шаг 5
                adapterStepCard(
                    step: "5",
                    title: "Статус системы",
                    description: "Проверьте версию прошивки во вкладке «Статус». Если она старая, обновите её — это может решить проблемы с обрывами Wi-Fi.",
                    imageName: "adapter_step5"
                )

                Spacer().frame(height: 20)
            }
        }
        .fullScreenCover(item: $selectedImage) { item in
            FullScreenImageView(imageName: item.name)
        }
    }

    private func adapterStepCard(step: String, title: String, description: String, imageName: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Text(step)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 28, height: 28)
                    .background(Color.blue)
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                    
                    Text(description)
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.3))
                    .frame(maxWidth: .infinity, minHeight: 200, maxHeight: 200)
                
                if UIImage(named: imageName) != nil {
                    Image(imageName)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                        )
                        .overlay(
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .padding(8)
                                .background(.ultraThinMaterial)
                                .clipShape(Circle())
                                .padding(8),
                            alignment: .bottomTrailing
                        )
                        .onTapGesture {
                            selectedImage = ImageItem(name: imageName)
                        }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.system(size: 30))
                            .foregroundColor(.gray)
                        Text("Добавьте: \(imageName)")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                }
            }
            .padding(.top, 4)
        }
        .padding(18)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
        .padding(.horizontal, 20)
    }
}

// MARK: - Полноэкранный просмотр с зумом
struct FullScreenImageView: View {
    let imageName: String
    @Environment(\.dismiss) var dismiss
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            Image(imageName)
                .resizable()
                .scaledToFit()
                .scaleEffect(scale)
                .offset(offset)
                .gesture(
                    MagnificationGesture()
                        .onChanged { value in
                            let delta = value / lastScale
                            lastScale = value
                            scale *= delta
                        }
                        .onEnded { _ in
                            lastScale = 1.0
                            if scale < 1.0 {
                                withAnimation { scale = 1.0; offset = .zero; lastOffset = .zero }
                            }
                        }
                )
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { value in
                            if scale > 1.0 {
                                offset = CGSize(
                                    width: lastOffset.width + value.translation.width,
                                    height: lastOffset.height + value.translation.height
                                )
                            }
                        }
                        .onEnded { _ in
                            lastOffset = offset
                        }
                )
                .onTapGesture(count: 2) {
                    withAnimation {
                        scale = 1.0
                        offset = .zero
                        lastOffset = .zero
                    }
                }
            
            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.white.opacity(0.8))
                            .padding()
                    }
                }
                Spacer()
                
                Text("Двумя пальцами для зума. Двойной тап для сброса.")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.5))
                    .padding(.bottom, 20)
            }
        }
    }
}
