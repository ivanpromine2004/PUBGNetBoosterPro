import SwiftUI
import UIKit
import WebKit

enum AppTab: String, CaseIterable, Identifiable {
    case ram = "RAM"
    case systemInfo = "System Info"
    case pubg = "PUBG"
    case adapter = "Adapter"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ram: return "Memory"
        case .systemInfo: return "System Info"
        case .pubg: return "PUBG Optimization"
        case .adapter: return "Wi-Fi Adapter Setup"
        }
    }

    var icon: String {
        switch self {
        case .ram: return "memorychip"
        case .systemInfo: return "cpu"
        case .pubg: return "gamecontroller.fill"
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

            // Буква X по центру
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

            Text("v1.7 (Stable & Full)")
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

// MARK: - Вкладка 1: RAM (Безопасная очистка)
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

    private func cleanMemory() {
        isCleaning = true
        withAnimation { statusBanner = nil }

        DispatchQueue.global(qos: .background).async {
            URLCache.shared.removeAllCachedResponses()
            
            let dataStore = WKWebsiteDataStore.default()
            dataStore.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: Date.distantPast) {}
            
            let fileManager = FileManager.default
            if let cachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first {
                do {
                    let files = try fileManager.contentsOfDirectory(at: cachesURL, includingPropertiesForKeys: nil, options: [])
                    for file in files {
                        try? fileManager.removeItem(at: file)
                    }
                } catch {}
            }
            
            Thread.sleep(forTimeInterval: 1.0)

            DispatchQueue.main.async {
                withAnimation {
                    snap = MemoryStats.snapshot()
                    isCleaning = false
                    statusBanner = "Кэши успешно очищены"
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

// MARK: - Вкладка 3: PUBG Optimization (С умным Deep Link)
struct PUBGView: View {
    @State private var selectedImage: ImageItem? = nil
    @Environment(\.openURL) var openURL
    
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
                stepCard(stepNumber: "5", title: "Восстановление ресурсов", description: "Зайдите в «Восстановление» и выберите «Обычное исправление» + «Восстановление ресурсов».", imageName: "pubg_step5")
                
                stepCard(
                    stepNumber: "6",
                    title: "Отключите обновление контента",
                    description: "Настройки iOS → Основные → Обновление контента → Выкл.",
                    imageName: "pubg_step6",
                    deepLinkTitle: "Открыть настройки",
                    deepLinkAction: {
                        openSettings(path: "General")
                    }
                )
                
                stepCard(
                    stepNumber: "7",
                    title: "Уменьшение движения",
                    description: "Настройки iOS → Универсальный доступ → Движение → Уменьшение движения (Вкл).",
                    imageName: "pubg_step7",
                    deepLinkTitle: "Открыть настройки",
                    deepLinkAction: {
                        openSettings(path: "ACCESSIBILITY")
                    }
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

    private func stepCard(stepNumber: String, title: String, description: String, imageName: String, deepLinkTitle: String? = nil, deepLinkAction: (() -> Void)? = nil) -> some View {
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
                    
                    if let deepLinkTitle = deepLinkTitle, let action = deepLinkAction {
                        Button(action: action) {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.up.forward.app.fill")
                                Text(deepLinkTitle)
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                            .background(Color(red: 0.2, green: 0.5, blue: 0.9))
                            .clipShape(Capsule())
                        }
                        .padding(.top, 6)
                    }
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

    private func openSettings(path: String) {
        let deepLinkString = "App-Prefs:root=\(path)"
        if let deepLinkURL = URL(string: deepLinkString), UIApplication.shared.canOpenURL(deepLinkURL) {
            openURL(deepLinkURL)
            return
        }
        if let appSettingsURL = URL(string: UIApplication.openSettingsURLString) {
            openURL(appSettingsURL)
        }
    }
}

// MARK: - Вкладка 4: Adapter (Тест сети)
struct AdapterView: View {
    @State private var isTesting = false
    @State private var pingResult: Double? = nil
    @State private var jitterResult: Double? = nil
    @State private var packetLossResult: Double? = nil
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Настройка роутера")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                    Text("Гайд по настройке Wi-Fi через 192.168.0.1 для снижения пинга.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 10)

                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Image(systemName: "network")
                            .font(.system(size: 20))
                            .foregroundColor(Color(red: 0.25, green: 0.85, blue: 0.98))
                        Text("Тест сети (Cloudflare)")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                    }
                    
                    if let ping = pingResult, let jitter = jitterResult, let loss = packetLossResult {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading) {
                                Text("Ping").font(.caption).foregroundColor(.gray)
                                Text(String(format: "%.0f ms", ping))
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundColor(ping < 60 ? .green : (ping < 100 ? .yellow : .red))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            
                            VStack(alignment: .leading) {
                                Text("Jitter").font(.caption).foregroundColor(.gray)
                                Text(String(format: "%.0f ms", jitter))
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundColor(jitter < 10 ? .green : (jitter < 30 ? .yellow : .red))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            
                            VStack(alignment: .leading) {
                                Text("Loss").font(.caption).foregroundColor(.gray)
                                Text(String(format: "%.0f %%", loss))
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundColor(loss == 0 ? .green : (loss < 5 ? .yellow : .red))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.vertical, 8)
                    }
                    
                    Button {
                        runNetworkTest()
                    } label: {
                        HStack {
                            if isTesting {
                                ProgressView().tint(.white)
                                Text("Замер...").font(.system(size: 14, weight: .semibold))
                            } else {
                                Image(systemName: "bolt.horizontal.fill")
                                Text("Проверить сеть").font(.system(size: 14, weight: .semibold))
                            }
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color(red: 0.2, green: 0.5, blue: 0.9))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(isTesting)
                }
                .padding(18)
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.15), lineWidth: 1))
                .padding(.horizontal, 20)

                glassCard(icon: "safari.fill", title: "1. Вход в панель роутера", description: "Откройте Safari и введите адрес 192.168.0.1 (или 192.168.1.1). Введите логин и пароль.")
                glassCard(icon: "wifi", title: "2. Выбор канала Wi-Fi", description: "Зайдите в настройки беспроводной сети (Wireless). Для 2.4 ГГц выберите канал 1, 6 или 11.")
                glassCard(icon: "antenna.radiowaves.left.and.right", title: "3. Ширина канала", description: "Для 2.4 ГГц установите ширину 20 МГц. Для 5 ГГц — 40 или 80 МГц.")
                
                Spacer().frame(height: 20)
            }
        }
    }
    
    private func runNetworkTest() {
        isTesting = true
        pingResult = nil
        jitterResult = nil
        packetLossResult = nil
        
        Task {
            let url = URL(string: "https://1.1.1.1")!
            var times: [Double] = []
            var lost = 0
            let attempts = 10
            
            for _ in 0..<attempts {
                let start = CFAbsoluteTimeGetCurrent()
                do {
                    let (_, _) = try await URLSession.shared.data(from: url)
                    times.append((CFAbsoluteTimeGetCurrent() - start) * 1000)
                } catch {
                    lost += 1
                }
            }
            
            await MainActor.run {
                if !times.isEmpty {
                    let average = times.reduce(0, +) / Double(times.count)
                    packetLossResult = (Double(lost) / Double(attempts)) * 100
                    
                    var jitterSum: Double = 0
                    if times.count > 1 {
                        for i in 1..<times.count {
                            jitterSum += abs(times[i] - times[i-1])
                        }
                    }
                    jitterResult = times.count > 1 ? jitterSum / Double(times.count - 1) : 0
                    pingResult = average
                } else {
                    pingResult = 0
                    jitterResult = 0
                    packetLossResult = 100
                }
                isTesting = false
            }
        }
    }
    
    private func glassCard(icon: String, title: String, description: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundColor(Color(red: 0.25, green: 0.85, blue: 0.98))
                    .frame(width: 28, height: 28)
                    .background(Color.white.opacity(0.1))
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
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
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
