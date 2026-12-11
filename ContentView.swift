import SwiftUI
import UIKit

enum AppTab: String, CaseIterable, Identifiable {
    case ram = "RAM"
    case systemInfo = "System Info"
    case config = "Config"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ram: return "Memory"
        case .systemInfo: return "System Info"
        case .config: return "Config"
        }
    }

    var icon: String {
        switch self {
        case .ram: return "memorychip"
        case .systemInfo: return "cpu"
        case .config: return "doc.badge.gearshape"
        }
    }
}

struct ContentView: View {
    @State private var selectedTab: AppTab = .ram
    @State private var isMenuOpen: Bool = false

    private let bgColor = Color(red: 0.04, green: 0.04, blue: 0.06)
    private let sidebarColor = Color(red: 0.08, green: 0.09, blue: 0.12)

    var body: some View {
        ZStack(alignment: .leading) {
            bgColor.ignoresSafeArea()

            VStack(spacing: 0) {
                topNavigationBar

                switch selectedTab {
                case .ram:
                    RAMView()
                case .systemInfo:
                    SystemInfoView()
                case .config:
                    ConfigView()
                }
            }
            .disabled(isMenuOpen)

            if isMenuOpen {
                Color.black.opacity(0.55)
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
                    .foregroundColor(Color(red: 0.18, green: 0.56, blue: 0.98))
                    .frame(width: 40, height: 40)
            }

            Spacer()

            Text(selectedTab.title)
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(.white)

            Spacer()

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    selectedTab = (selectedTab == .ram) ? .config : .ram
                }
            } label: {
                Image(systemName: selectedTab == .ram ? "doc.badge.gearshape" : "memorychip")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundColor(Color(red: 0.18, green: 0.56, blue: 0.98))
                    .frame(width: 40, height: 40)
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
            .padding(.top, 20)
            .padding(.horizontal, 20)

            Divider()
                .background(Color.white.opacity(0.1))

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
                                .fill(selectedTab == tab
                                      ? Color(red: 0.16, green: 0.52, blue: 0.96).opacity(0.25)
                                      : Color.clear)
                        )
                    }
                }
            }
            .padding(.horizontal, 12)

            Spacer()

            Text("v1.0")
                .font(.caption)
                .foregroundColor(.gray.opacity(0.6))
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
        }
        .frame(width: 250)
        .background(sidebarColor.ignoresSafeArea())
        .overlay(
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1),
            alignment: .trailing
        )
    }
}

// MARK: - Вкладка 3: Config (Обновленный механизм установки)
struct ConfigView: View {
    // Ссылка на ваш профиль через raw.githack (отдаёт правильный MIME-тип)
    private let profileURLString = "https://raw.githack.com/ivanpromine2004/IOStun-Game-Max.mobileconfig/main/IOStun-Game-Max.mobileconfig"
    
    @State private var statusMessage: String? = nil
    @State private var isDownloading = false
    
    // Состояния для показа системного меню установки
    @State private var showInstallMenu = false
    @State private var profileFileURL: URL? = nil

    private let cardColor = Color(red: 0.08, green: 0.09, blue: 0.12)

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Image(systemName: "arrow.down.doc.fill")
                            .font(.system(size: 24))
                            .foregroundColor(Color(red: 0.25, green: 0.85, blue: 0.98))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("IOStun Game Max")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                            Text("Формат .mobileconfig • Установка профиля")
                                .font(.system(size: 13))
                                .foregroundColor(.gray)
                        }
                    }

                    Text("Нажмите кнопку ниже. Приложение скачает профиль и откроет системное меню. Выберите «Установить профиль», чтобы перейти в Настройки.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .lineSpacing(3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(cardColor)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                Button {
                    downloadProfile()
                } label: {
                    HStack(spacing: 10) {
                        if isDownloading {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "square.and.arrow.down.fill")
                                .font(.system(size: 18, weight: .semibold))
                        }
                        
                        Text(isDownloading ? "Скачивание..." : "Установить профиль")
                            .font(.system(size: 17, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 0.22, green: 0.65, blue: 0.99),
                                Color(red: 0.14, green: 0.48, blue: 0.96)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .disabled(isDownloading)

                if let statusMessage {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundColor(Color(red: 0.25, green: 0.85, blue: 0.98))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(20)
        }
        .sheet(isPresented: $showInstallMenu) {
            if let url = profileFileURL {
                DocumentInteractionView(url: url)
            }
        }
    }

    private func downloadProfile() {
        guard let url = URL(string: profileURLString) else {
            statusMessage = "Некорректная ссылка на профиль"
            return
        }
        
        isDownloading = true
        statusMessage = nil
        
        URLSession.shared.downloadTask(with: url) { localURL, response, error in
            DispatchQueue.main.async {
                self.isDownloading = false
                
                guard let localURL = localURL, error == nil else {
                    self.statusMessage = "Ошибка сети. Проверьте интернет."
                    return
                }
                
                let destinationURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("IOStun-Game-Max.mobileconfig")
                
                try? FileManager.default.removeItem(at: destinationURL)
                
                do {
                    try FileManager.default.moveItem(at: localURL, to: destinationURL)
                    self.profileFileURL = destinationURL
                    self.showInstallMenu = true
                    self.statusMessage = "Выберите «Установить» в появившемся меню."
                } catch {
                    self.statusMessage = "Ошибка сохранения файла"
                }
            }
        }.resume()
    }
}

// MARK: - Помощник для вызова системного окна установки
struct DocumentInteractionView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIDocumentInteractionController(url: url)
        controller.name = "IOStun-Game-Max.mobileconfig"
        controller.uti = "com.apple.mobileconfig"
        
        let vc = UIViewController()
        vc.view.backgroundColor = .clear
        
        // Вызываем системное меню "Поделиться / Установить" с задержкой,
        // чтобы SwiftUI успел отобразить прозрачный экран
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            controller.presentOptionsMenu(from: vc.view.frame, in: vc.view, animated: true)
        }
        
        return vc
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

// MARK: - Вкладка 1: RAM
struct RAMView: View {
    @State private var snap = MemoryStats.snapshot()
    @State private var isCleaning = false
    @State private var statusBanner: String? = nil

    private let cardColor = Color(red: 0.08, green: 0.09, blue: 0.12)
    private let ringTrackColor = Color(red: 0.14, green: 0.15, blue: 0.19)

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            ZStack {
                Circle()
                    .stroke(ringTrackColor, lineWidth: 22)
                    .frame(width: 230, height: 230)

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
                statCard(
                    icon: "cpu",
                    iconColor: .gray,
                    title: "System Free",
                    value: MemorySnapshot.formatMB(snap.systemFreeMB)
                )

                statCard(
                    icon: "cpu",
                    iconColor: Color(red: 0.20, green: 0.60, blue: 0.98),
                    title: "System Used",
                    value: MemorySnapshot.formatMB(snap.systemUsedMB)
                )

                statCard(
                    icon: "apple.logo",
                    iconColor: Color(red: 0.48, green: 0.42, blue: 0.96),
                    title: "This App",
                    value: MemorySnapshot.formatMB(snap.appMB)
                )
            }
            .padding(.horizontal, 20)

            Spacer().frame(height: 28)

            Button {
                cleanMemory()
            } label: {
                HStack(spacing: 10) {
                    if isCleaning {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "paintbrush.pointed.fill")
                            .font(.system(size: 18, weight: .semibold))
                    }
                    Text(isCleaning ? "Cleaning..." : "Free app cache")
                        .font(.system(size: 17, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    LinearGradient(
                        colors: [
                            Color(red: 0.22, green: 0.65, blue: 0.99),
                            Color(red: 0.14, green: 0.48, blue: 0.96)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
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
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func cleanMemory() {
        isCleaning = true
        withAnimation { statusBanner = nil }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            MemoryStats.freeOwnCaches()
            withAnimation {
                snap = MemoryStats.snapshot()
                isCleaning = false
                statusBanner = "Кэш приложения очищен"
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                withAnimation {
                    statusBanner = nil
                }
            }
        }
    }
}

// MARK: - Вкладка 2: System Info
struct SystemInfoView: View {
    @State private var info = MemoryStats.getDeviceInfo()
    private let cardColor = Color(red: 0.08, green: 0.09, blue: 0.12)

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
                            .background(Color.white.opacity(0.06))
                            .padding(.leading, 52)
                    }
                }
            }
            .background(cardColor)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }
}
