import SwiftUI
import UIKit
import Network

// MARK: - СИСТЕМНЫЙ МОНИТОР
@MainActor
final class SystemMonitor: ObservableObject {
    @Published var thermalState: ProcessInfo.ThermalState = ProcessInfo.processInfo.thermalState
    @Published var networkType: String = "—"
    @Published var memoryUsage: Int = 0

    private var timer: Timer?
    private let monitor = NWPathMonitor()

    init() {
        startMonitoring()
    }

    func startMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            let type: String
            if path.usesInterfaceType(.wifi) {
                type = "Wi-Fi"
            } else if path.usesInterfaceType(.cellular) {
                type = "LTE/5G"
            } else if path.status == .satisfied {
                type = "Ethernet"
            } else {
                type = "Offline"
            }
            Task { @MainActor in
                self?.networkType = type
            }
        }
        monitor.start(queue: DispatchQueue(label: "NetworkMonitor"))

        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.thermalState = ProcessInfo.processInfo.thermalState
                self?.memoryUsage = MemoryStats.snapshot().usedPercentage
            }
        }
    }

    var thermalString: String {
        switch thermalState {
        case .nominal: return "Normal"
        case .fair: return "Warm"
        case .serious: return "Hot"
        case .critical: return "Critical"
        @unknown default: return "Unknown"
        }
    }

    var thermalColor: Color {
        switch thermalState {
        case .nominal: return .green
        case .fair: return .yellow
        case .serious: return .orange
        case .critical: return .red
        @unknown default: return .gray
        }
    }

    var thermalProgress: CGFloat {
        switch thermalState {
        case .nominal: return 0.25
        case .fair: return 0.5
        case .serious: return 0.75
        case .critical: return 1.0
        @unknown default: return 0
        }
    }
}

// MARK: - ГЛАВНЫЙ ЭКРАН
struct ContentView: View {
    @AppStorage("isActivated") var isActivated: Bool = false

    var body: some View {
        ZStack {
            if isActivated {
                MainAppView().transition(.opacity)
            } else {
                ActivationView().transition(.opacity)
            }
        }
    }
}

// MARK: - ФОН
struct LiquidBackground: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            Color(red: 0.02, green: 0.02, blue: 0.04).ignoresSafeArea()
            Circle()
                .fill(Color(red: 0.1, green: 0.4, blue: 0.9).opacity(0.4))
                .frame(width: 350, height: 350)
                .blur(radius: 80)
                .offset(x: animate ? -120 : 120, y: animate ? -200 : -350)
            Circle()
                .fill(Color(red: 0.6, green: 0.1, blue: 0.8).opacity(0.3))
                .frame(width: 300, height: 300)
                .blur(radius: 80)
                .offset(x: animate ? 150 : -50, y: animate ? 300 : 150)
            Circle()
                .fill(Color(red: 0.9, green: 0.2, blue: 0.4).opacity(0.15))
                .frame(width: 250, height: 250)
                .blur(radius: 70)
                .offset(x: animate ? -80 : 80, y: animate ? 100 : -100)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 8.0).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }
}

// MARK: - ЭКРАН АКТИВАЦИИ
struct ActivationView: View {
    @AppStorage("isActivated") var isActivated: Bool = false
    @State private var deviceID: String = HWIDManager.shared.getHWID()
    @State private var licenseKey: String = ""
    @State private var isCopied: Bool = false
    @State private var isLoading: Bool = false
    @State private var showError: Bool = false
    @State private var errorMessage: String = ""

    var body: some View {
        ZStack {
            LiquidBackground()
            VStack(spacing: 24) {
                Spacer()

                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(LinearGradient(
                        colors: [.cyan, .blue, .purple],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .shadow(color: .blue.opacity(0.5), radius: 20)

                Text("Требуется активация")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)

                Text("Введите ключ, который вы получили после покупки.")
                    .font(.system(size: 15))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 30)

                TextField("XXXX-XXXX-XXXX", text: $licenseKey)
                    .textFieldStyle(PlainTextFieldStyle())
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(16)
                    .foregroundColor(.white)
                    .textInputAutocapitalization(.characters)
                    .disableAutocorrection(true)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
                    .padding(.horizontal, 30)

                Button {
                    activateLicense()
                } label: {
                    HStack {
                        if isLoading {
                            ProgressView().tint(.white)
                        } else {
                            Text("Активировать")
                                .font(.system(size: 18, weight: .bold))
                        }
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
                    .background(LinearGradient(
                        colors: [Color.blue, Color.purple],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .clipShape(Capsule())
                    .shadow(color: .blue.opacity(0.4), radius: 15, x: 0, y: 8)
                }
                .disabled(isLoading)
                .padding(.horizontal, 30)

                Spacer()

                VStack(alignment: .leading, spacing: 10) {
                    Text("Ваш Device ID (HWID)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.gray)

                    HStack {
                        Text(deviceID)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Spacer()
                        Button {
                            UIPasteboard.general.string = deviceID
                            isCopied = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                isCopied = false
                            }
                        } label: {
                            Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                                .foregroundColor(.cyan)
                        }
                    }
                    .padding(16)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 30)
            }
        }
        .preferredColorScheme(.dark)
        .alert("Ошибка активации", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }

    private func activateLicense() {
        if licenseKey.isEmpty {
            errorMessage = "Введите ключ."
            showError = true
            return
        }
        isLoading = true
        LicenseManager.shared.validateLicense(key: licenseKey, hwid: deviceID) { success, errorMsg in
            isLoading = false
            if success {
                withAnimation { isActivated = true }
            } else {
                errorMessage = errorMsg ?? "Неизвестная ошибка"
                showError = true
            }
        }
    }
}

// MARK: - ОСНОВНОЕ ПРИЛОЖЕНИЕ
struct MainAppView: View {
    @State private var selectedTab: AppTab = .ram
    @State private var isMenuOpen: Bool = false

    var body: some View {
        ZStack(alignment: .leading) {
            LiquidBackground()

            VStack(spacing: 0) {
                topNavigationBar
                switch selectedTab {
                case .ram:      RAMView()
                case .net:      NetworkTestView()
                case .pubg:     PUBGView()
                case .info:     SystemInfoView()
                case .config:   ConfigView()
                case .adapter:  AdapterView()
                case .graphics: GraphicsView()
                }
            }
            .disabled(isMenuOpen)

            if isMenuOpen {
                Color.black.opacity(0.5)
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
            DragGesture().onEnded { value in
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
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.1), lineWidth: 1))
            }
            Spacer()
            Text(selectedTab.title)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.3), radius: 5)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    private var sideMenu: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                Image(systemName: "memorychip.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(LinearGradient(
                        colors: [.cyan, .blue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                Text("MemoryCleaner")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
            }
            .padding(.top, 60)
            .padding(.horizontal, 20)

            Divider().background(Color.white.opacity(0.1))

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(AppTab.allCases) { tab in
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                selectedTab = tab
                                isMenuOpen = false
                            }
                        } label: {
                            HStack(spacing: 16) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 20, weight: .medium))
                                    .frame(width: 24)
                                Text(tab.rawValue)
                                    .font(.system(size: 17, weight: .semibold))
                                Spacer()
                            }
                            .foregroundColor(selectedTab == tab ? .white : .gray)
                            .padding(.vertical, 16)
                            .padding(.horizontal, 20)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(selectedTab == tab ? Color.blue.opacity(0.3) : Color.clear)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(
                                        selectedTab == tab ? Color.blue.opacity(0.5) : Color.clear,
                                        lineWidth: 1
                                    )
                            )
                        }
                    }
                }
                .padding(.horizontal, 12)
            }

            Spacer()

            Text("v2.7")
                .font(.caption)
                .foregroundColor(.gray.opacity(0.6))
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
        }
        .frame(width: 280)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .overlay(
            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(width: 1),
            alignment: .trailing
        )
        .ignoresSafeArea()
    }
}

// MARK: - Вкладки
enum AppTab: String, CaseIterable, Identifiable {
    case ram = "RAM"
    case net = "Net"
    case graphics = "Graphics"
    case pubg = "PUBG"
    case info = "Info"
    case config = "Config"
    case adapter = "Adapter"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ram:      return "Memory"
        case .net:      return "Network"
        case .graphics: return "System Monitor"
        case .pubg:     return "PUBG"
        case .info:     return "System Info"
        case .config:   return "Config"
        case .adapter:  return "Wi-Fi Setup"
        }
    }

    var icon: String {
        switch self {
        case .ram:      return "memorychip"
        case .net:      return "antenna.radiowaves.left.and.right"
        case .graphics: return "gauge.with.dots.needle.67percent"
        case .pubg:     return "gamecontroller.fill"
        case .info:     return "info.circle.fill"
        case .config:   return "doc.badge.gearshape"
        case .adapter:  return "wifi.router.fill"
        }
    }
}

// MARK: - Вкладка Graphics (только системные графики, без PiP)
struct GraphicsView: View {
    @StateObject private var monitor = SystemMonitor()

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                header
                thermalCard
                memoryCard
                networkCard
                Spacer().frame(height: 20)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 50))
                .foregroundStyle(LinearGradient(
                    colors: [.cyan, .blue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))

            Text("System Monitor")
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.white)

            Text("Живые показатели устройства")
                .font(.system(size: 14))
                .foregroundColor(.gray)
        }
        .padding(.bottom, 10)
    }

    private var thermalCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "thermometer.medium")
                    .font(.system(size: 24))
                    .foregroundColor(monitor.thermalColor)
                Text("Температура")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Text(monitor.thermalString)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(monitor.thermalColor)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.1))
                    Capsule()
                        .fill(LinearGradient(
                            colors: [.green, .yellow, .orange, .red],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(width: geo.size.width * monitor.thermalProgress)
                        .animation(.easeInOut(duration: 0.4), value: monitor.thermalProgress)
                }
            }
            .frame(height: 12)
        }
        .padding(24)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }

    private var memoryCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "memorychip")
                    .font(.system(size: 24))
                    .foregroundColor(.purple)
                Text("RAM")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Text("\(monitor.memoryUsage)%")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.1))
                    Capsule()
                        .fill(LinearGradient(
                            colors: [.cyan, .purple],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(width: geo.size.width * CGFloat(monitor.memoryUsage) / 100.0)
                        .animation(.easeInOut(duration: 0.4), value: monitor.memoryUsage)
                }
            }
            .frame(height: 12)
        }
        .padding(24)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }

    private var networkCard: some View {
        HStack(spacing: 16) {
            Image(systemName: networkIcon)
                .font(.system(size: 24))
                .foregroundColor(.blue)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                Text("Сеть")
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
                Text(monitor.networkType)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
            }

            Spacer()

            Circle()
                .fill(monitor.networkType == "Offline" ? Color.red : Color.green)
                .frame(width: 12, height: 12)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }

    private var networkIcon: String {
        switch monitor.networkType {
        case "Wi-Fi":    return "wifi"
        case "LTE/5G":   return "antenna.radiowaves.left.and.right"
        case "Ethernet": return "network"
        default:         return "wifi.slash"
        }
    }
}

// MARK: - ЗАГЛУШКИ (замени на свои исходные реализации, если они у тебя есть)
struct RAMView: View {
    var body: some View {
        PlaceholderView(
            icon: "memorychip",
            title: "Memory",
            message: "Здесь будет очистка памяти.\nЗамени RAMView на свою реализацию."
        )
    }
}

struct NetworkTestView: View {
    var body: some View {
        PlaceholderView(
            icon: "antenna.radiowaves.left.and.right",
            title: "Network",
            message: "Здесь будет тест сети.\nЗамени NetworkTestView на свою реализацию."
        )
    }
}

struct PUBGView: View {
    var body: some View {
        PlaceholderView(
            icon: "gamecontroller.fill",
            title: "PUBG",
            message: "Здесь будет настройка PUBG.\nЗамени PUBGView на свою реализацию."
        )
    }
}

struct SystemInfoView: View {
    var body: some View {
        PlaceholderView(
            icon: "info.circle.fill",
            title: "System Info",
            message: "Здесь будет информация о системе.\nЗамени SystemInfoView на свою реализацию."
        )
    }
}

struct ConfigView: View {
    var body: some View {
        PlaceholderView(
            icon: "doc.badge.gearshape",
            title: "Config",
            message: "Здесь будет конфигурация.\nЗамени ConfigView на свою реализацию."
        )
    }
}

struct AdapterView: View {
    var body: some View {
        PlaceholderView(
            icon: "wifi.router.fill",
            title: "Wi-Fi Setup",
            message: "Здесь будет настройка Wi-Fi.\nЗамени AdapterView на свою реализацию."
        )
    }
}

// MARK: - УНИВЕРСАЛЬНАЯ ЗАГЛУШКА
struct PlaceholderView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: icon)
                .font(.system(size: 60))
                .foregroundStyle(LinearGradient(
                    colors: [.cyan, .blue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))

            Text(title)
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.white)

            Text(message)
                .font(.system(size: 14))
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
        }
    }
}
