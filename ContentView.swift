import SwiftUI
import UIKit
import WebKit
import AVKit
import AVFoundation
import Network

// MARK: - СИСТЕМНЫЙ МОНИТОР
class SystemMonitor: ObservableObject {
    @Published var thermalState: ProcessInfo.ThermalState = ProcessInfo.processInfo.thermalState
    @Published var networkType: String = "Wi-Fi"
    @Published var memoryUsage: Int = 0

    private var timer: Timer?
    private let monitor = NWPathMonitor()

    init() {
        startMonitoring()
    }

    func startMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                if path.usesInterfaceType(.wifi) { self?.networkType = "Wi-Fi" }
                else if path.usesInterfaceType(.cellular) { self?.networkType = "LTE/5G" }
                else { self?.networkType = "Offline" }
            }
        }
        monitor.start(queue: DispatchQueue(label: "NetworkMonitor"))

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.thermalState = ProcessInfo.processInfo.thermalState
            self?.memoryUsage = MemoryStats.snapshot().usedPercentage
        }
    }

    deinit {
        timer?.invalidate()
        monitor.cancel()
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
}

// MARK: - PIP MANAGER (Оверлей)
class PipManager: NSObject, ObservableObject, AVPictureInPictureControllerDelegate {
    private var pipController: AVPictureInPictureController?
    private var displayLayer = AVSampleBufferDisplayLayer()
    private var timer: Timer?
    private var hostingController: UIHostingController<AnyView>?

    @Published var isPipActive = false

    func startPip(with view: some View) {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: .mixWithOthers)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Audio session error: \(error)")
        }

        displayLayer.frame = CGRect(x: 0, y: 0, width: 300, height: 300)
        displayLayer.videoGravity = .resizeAspect

        let controller = AVPictureInPictureController(
            contentSource: .init(sampleBufferDisplayLayer: displayLayer, playbackDelegate: self)
        )
        self.pipController = controller
        self.pipController?.delegate = self

        let host = UIHostingController(rootView: AnyView(view))
        host.view.frame = CGRect(x: 0, y: 0, width: 300, height: 300)
        host.view.backgroundColor = .clear
        self.hostingController = host

        if AVPictureInPictureController.isPictureInPictureSupported() {
            pipController?.startPictureInPicture()
            startRenderLoop()
        }
    }

    func stopPip() {
        pipController?.stopPictureInPicture()
        timer?.invalidate()
        isPipActive = false
    }

    private func startRenderLoop() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.renderViewToBuffer()
        }
    }

    private func renderViewToBuffer() {
        guard let host = hostingController?.view else { return }

        let renderer = UIGraphicsImageRenderer(size: host.bounds.size)
        let image = renderer.image { context in
            host.layer.render(in: context.cgContext)
        }

        guard let cgImage = image.cgImage else { return }

        var pixelBuffer: CVPixelBuffer?
        let attrs = [
            kCVPixelBufferCGImageCompatibilityKey: kCFBooleanTrue,
            kCVPixelBufferCGBitmapContextCompatibilityKey: kCFBooleanTrue
        ] as CFDictionary
        CVPixelBufferCreate(
            kCFAllocatorDefault,
            Int(host.bounds.width),
            Int(host.bounds.height),
            kCVPixelFormatType_32ARGB,
            attrs,
            &pixelBuffer
        )

        guard let buffer = pixelBuffer else { return }

        CVPixelBufferLockBaseAddress(buffer, [])
        let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: Int(host.bounds.width),
            height: Int(host.bounds.height),
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        )
        context?.draw(cgImage, in: CGRect(x: 0, y: 0, width: host.bounds.width, height: host.bounds.height))
        CVPixelBufferUnlockBaseAddress(buffer, [])

        var sampleBuffer: CMSampleBuffer?
        var timingInfo = CMSampleTimingInfo()
        timingInfo.duration = CMTime(value: 1, timescale: 1)
        timingInfo.decodeTimeStamp = CMTime(value: CMTimeValue(Date().timeIntervalSince1970 * 1000), timescale: 1000)
        timingInfo.presentationTimeStamp = timingInfo.decodeTimeStamp

        var formatDescription: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: buffer,
            formatDescriptionOut: &formatDescription
        )

        if let format = formatDescription {
            CMSampleBufferCreateReadyWithImageBuffer(
                allocator: kCFAllocatorDefault,
                imageBuffer: buffer,
                formatDescription: format,
                sampleTiming: &timingInfo,
                sampleBufferOut: &sampleBuffer
            )

            if let sample = sampleBuffer {
                displayLayer.enqueue(sample)
            }
        }
    }

    func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        isPipActive = true
    }

    func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        isPipActive = false
        timer?.invalidate()
    }
}

extension PipManager: AVPictureInPictureSampleBufferPlaybackDelegate {
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, setPlaying playing: Bool) {}
    func pictureInPictureControllerTimeRangeForPlayback(_ pictureInPictureController: AVPictureInPictureController) -> CMTimeRange {
        return CMTimeRange(start: .negativeInfinity, duration: .positiveInfinity)
    }
    func pictureInPictureControllerIsPlaybackPaused(_ pictureInPictureController: AVPictureInPictureController) -> Bool { return false }
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, skipByInterval skipInterval: CMTime, completion completionHandler: @escaping () -> Void) { completionHandler() }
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

// MARK: - АНИМИРОВАННЫЙ ФОН (Liquid Glass)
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

// MARK: - ГЕОМЕТРИЯ СКОШЕННЫХ УГЛОВ
struct ChamferedBox: Shape {
    var cut: CGFloat = 12

    func path(in rect: CGRect) -> Path {
        let c = min(cut, min(rect.width, rect.height) / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + c, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - c, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + c))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - c))
        path.addLine(to: CGPoint(x: rect.maxX - c, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + c, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - c))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + c))
        path.closeSubpath()
        return path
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
                    .foregroundStyle(LinearGradient(colors: [.cyan, .blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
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
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.2), lineWidth: 1))
                    .padding(.horizontal, 30)

                Button { activateLicense() } label: {
                    HStack {
                        if isLoading {
                            ProgressView().tint(.white)
                        } else {
                            Text("Активировать").font(.system(size: 18, weight: .bold))
                        }
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
                    .background(LinearGradient(colors: [Color.blue, Color.purple], startPoint: .topLeading, endPoint: .bottomTrailing))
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
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { isCopied = false }
                        } label: {
                            Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                                .foregroundColor(.cyan)
                        }
                    }
                    .padding(16)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1))
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 30)
            }
        }
        .preferredColorScheme(.dark)
        .alert("Ошибка активации", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    private func activateLicense() {
        if licenseKey.isEmpty { errorMessage = "Введите ключ."; showError = true; return }
        isLoading = true
        LicenseManager.shared.validateLicense(key: licenseKey, hwid: deviceID) { success, errorMsg in
            isLoading = false
            if success { withAnimation { isActivated = true } }
            else { errorMessage = errorMsg ?? "Неизвестная ошибка"; showError = true }
        }
    }
}

// MARK: - ВКЛАДКИ
enum AppTab: String, CaseIterable, Identifiable {
    case ram = "RAM", net = "Net", graphics = "Graphics", pubg = "PUBG", info = "Info", config = "Config", adapter = "Adapter"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ram: return "Memory"
        case .net: return "Network"
        case .graphics: return "Graphics Overlay"
        case .pubg: return "PUBG"
        case .info: return "System Info"
        case .config: return "Config"
        case .adapter: return "Wi-Fi Setup"
        }
    }
    var icon: String {
        switch self {
        case .ram: return "memorychip"
        case .net: return "antenna.radiowaves.left.and.right"
        case .graphics: return "gauge.with.dots.needle.67percent"
        case .pubg: return "gamecontroller.fill"
        case .info: return "info.circle.fill"
        case .config: return "doc.badge.gearshape"
        case .adapter: return "wifi.router.fill"
        }
    }
}

// MARK: - ОСНОВНОЕ ПРИЛОЖЕНИЕ
struct MainAppView: View {
    @State private var selectedTab: AppTab = .ram
    @State private var isMenuOpen: Bool = false
    @StateObject private var pipManager = PipManager()

    private let barTabs: [AppTab] = [.ram, .net, .graphics, .pubg, .config]

    var body: some View {
        ZStack(alignment: .bottom) {
            ZStack(alignment: .leading) {
                LiquidBackground()

                VStack(spacing: 0) {
                    topNavigationBar
                    switch selectedTab {
                    case .ram: RAMView()
                    case .net: NetworkTestView()
                    case .graphics: GraphicsView(pipManager: pipManager)
                    case .pubg: PUBGView()
                    case .info: SystemInfoView()
                    case .config: ConfigView()
                    case .adapter: AdapterView()
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    Color.clear.frame(height: 84)
                }
                .disabled(isMenuOpen)

                if isMenuOpen {
                    Color.black.opacity(0.5)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { isMenuOpen = false }
                        }
                        .transition(.opacity)
                }

                if isMenuOpen {
                    sideMenu
                        .transition(.move(edge: .leading))
                        .zIndex(2)
                }
            }
            .gesture(DragGesture().onEnded { value in
                if value.startLocation.x < 40 && value.translation.width > 60 {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { isMenuOpen = true }
                } else if value.translation.width < -60 && isMenuOpen {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { isMenuOpen = false }
                }
            })

            if !isMenuOpen {
                bottomGlassTabBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .preferredColorScheme(.dark)
    }

    private var bottomGlassTabBar: some View {
        HStack(spacing: 4) {
            ForEach(barTabs) { tab in
                let isSelected = (selectedTab == tab)
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 17, weight: isSelected ? .bold : .medium))
                        Text(tab.rawValue)
                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundColor(isSelected ? Color(red: 0.0, green: 0.94, blue: 1.0) : .gray)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isSelected ? Color.cyan.opacity(0.14) : Color.clear)
                    )
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.55), radius: 16, y: 8)
        .padding(.horizontal, 14)
        .padding(.bottom, 6)
    }

    private var topNavigationBar: some View {
        HStack {
            Button { withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { isMenuOpen.toggle() } } label: {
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
                    .foregroundStyle(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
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
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(selectedTab == tab ? Color.blue.opacity(0.3) : Color.clear))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(selectedTab == tab ? Color.blue.opacity(0.5) : Color.clear, lineWidth: 1))
                        }
                    }
                }
                .padding(.horizontal, 12)
            }

            Spacer()
            Text("v2.6 (PiP)")
                .font(.caption)
                .foregroundColor(.gray.opacity(0.6))
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
        }
        .frame(width: 280)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .overlay(Rectangle().fill(Color.white.opacity(0.1)).frame(width: 1), alignment: .trailing)
        .ignoresSafeArea()
    }
}

// MARK: - ВКЛАДКА RAM (Киберпанк / HUD)
struct RAMView: View {
    @State private var snap = MemoryStats.snapshot()
    @State private var isCleaning = false
    @State private var statusMessage: String? = nil

    private let cyan = Color(red: 0.0, green: 0.94, blue: 1.0)
    private let acidGreen = Color(red: 0.22, green: 1.0, blue: 0.35)

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .stroke(cyan.opacity(0.15), lineWidth: 18)
                        .frame(width: 210, height: 210)

                    Circle()
                        .trim(from: 0, to: snap.progress)
                        .stroke(
                            LinearGradient(colors: [cyan, acidGreen], startPoint: .topLeading, endPoint: .bottomTrailing),
                            style: StrokeStyle(lineWidth: 18, lineCap: .round)
                        )
                        .frame(width: 210, height: 210)
                        .rotationEffect(.degrees(-90))
                        .shadow(color: cyan.opacity(0.5), radius: 12)
                        .animation(.easeInOut(duration: 0.5), value: snap.progress)

                    VStack(spacing: 4) {
                        Text("\(snap.usedPercentage)%")
                            .font(.system(size: 46, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                        Text("RAM USED")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(cyan)
                    }
                }
                .padding(.top, 8)

                HStack(spacing: 10) {
                    ramCard("FREE", MemorySnapshot.formatMB(snap.systemFreeMB), acidGreen)
                    ramCard("USED", MemorySnapshot.formatMB(snap.systemUsedMB), cyan)
                    ramCard("APP", MemorySnapshot.formatMB(snap.appMB), cyan)
                }

                Button {
                    cleanCache()
                } label: {
                    HStack(spacing: 10) {
                        if isCleaning {
                            ProgressView().tint(.black)
                        } else {
                            Image(systemName: "bolt.fill")
                        }
                        Text(isCleaning ? "CLEANING..." : "FREE APP CACHE")
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(cyan)
                    .clipShape(Capsule())
                    .shadow(color: cyan.opacity(0.45), radius: 14, y: 6)
                }
                .disabled(isCleaning)

                if let statusMessage {
                    Text(statusMessage)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundColor(acidGreen)
                }
            }
            .padding(.horizontal, 20)
        }
        .onAppear { snap = MemoryStats.snapshot() }
    }

    private func ramCard(_ title: String, _ value: String, _ accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(accent)
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(accent.opacity(0.45), lineWidth: 1))
    }

    private func cleanCache() {
        isCleaning = true
        statusMessage = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            MemoryStats.freeOwnCaches()
            withAnimation {
                snap = MemoryStats.snapshot()
                isCleaning = false
                statusMessage = "CACHE CLEARED"
            }
        }
    }
}

// MARK: - ВКЛАДКА NETWORK (Киберпанк / HUD)
struct NetworkTestView: View {
    @State private var pingMs: Int = 24
    @State private var isTesting = false
    @State private var pingPoints: [Double] = [32, 27, 36, 25, 22, 29, 24]

    private let cyan = Color(red: 0.0, green: 0.94, blue: 1.0)
    private let acidGreen = Color(red: 0.22, green: 1.0, blue: 0.35)

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("PING // LATENCY")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(cyan)
                        Spacer()
                        Text("ONLINE")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(acidGreen)
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(pingMs)")
                            .font(.system(size: 48, weight: .bold, design: .monospaced))
                            .foregroundColor(acidGreen)
                        Text("ms")
                            .font(.system(size: 18, weight: .bold, design: .monospaced))
                            .foregroundColor(cyan)
                    }

                    GeometryReader { geo in
                        let maxV = max(pingPoints.max() ?? 100, 1)
                        let step = geo.size.width / CGFloat(max(pingPoints.count - 1, 1))
                        Path { path in
                            for (i, v) in pingPoints.enumerated() {
                                let x = CGFloat(i) * step
                                let y = geo.size.height - CGFloat(v / maxV) * (geo.size.height - 12) - 6
                                if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                                else { path.addLine(to: CGPoint(x: x, y: y)) }
                            }
                        }
                        .stroke(cyan, style: StrokeStyle(lineWidth: 2.2, lineCap: .square))
                    }
                    .frame(height: 90)
                }
                .padding(20)
                .background(.ultraThinMaterial)
                .clipShape(ChamferedBox(cut: 14))
                .overlay(ChamferedBox(cut: 14).stroke(cyan.opacity(0.6), lineWidth: 1))

                Button {
                    runPing()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                        Text(isTesting ? "TESTING..." : "CHECK PING")
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(cyan)
                    .clipShape(Capsule())
                }
                .disabled(isTesting)
            }
            .padding(.horizontal, 20)
        }
    }

    private func runPing() {
        isTesting = true
        guard let url = URL(string: "https://dns.adguard-dns.com/dns-query") else {
            isTesting = false
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "HEAD"
        req.timeoutInterval = 4
        let start = Date()

        URLSession.shared.dataTask(with: req) { _, _, _ in
            let ms = max(8, Int(Date().timeIntervalSince(start) * 1000))
            DispatchQueue.main.async {
                pingMs = ms
                if !pingPoints.isEmpty { pingPoints.removeFirst() }
                pingPoints.append(Double(min(ms, 120)))
                isTesting = false
            }
        }.resume()
    }
}

// MARK: - ВКЛАДКА PUBG (Esports)
struct PUBGView: View {
    @State private var selectedMode = "90 FPS BOOST"
    @State private var statusText: String? = nil

    private let pubgYellow = Color(red: 0.96, green: 0.72, blue: 0.0)
    private let pubgOrange = Color(red: 1.0, green: 0.42, blue: 0.0)
    private let modes = ["90 FPS BOOST", "LOW PING DNS", "SMOOTH THERMAL"]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                ForEach(modes, id: \.self) { mode in
                    let active = (selectedMode == mode)
                    Button {
                        selectedMode = mode
                    } label: {
                        HStack(spacing: 0) {
                            Rectangle()
                                .fill(active ? pubgYellow : pubgOrange.opacity(0.6))
                                .frame(width: 5)
                            Text(mode)
                                .font(.system(size: 15, weight: .bold, design: .monospaced).italic())
                                .foregroundColor(.white)
                                .padding(16)
                            Spacer()
                            Image(systemName: active ? "checkmark.square.fill" : "square")
                                .foregroundColor(active ? pubgYellow : .gray)
                                .padding(.trailing, 16)
                        }
                        .background(Color(red: 0.12, green: 0.12, blue: 0.13))
                        .clipShape(ChamferedBox(cut: 8))
                        .overlay(ChamferedBox(cut: 8).stroke(active ? pubgYellow : Color.white.opacity(0.1), lineWidth: 1))
                    }
                }

                Button {
                    statusText = "ACTIVE: \(selectedMode)"
                } label: {
                    Text("APPLY")
                        .font(.system(size: 16, weight: .black, design: .monospaced).italic())
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(pubgYellow)
                        .clipShape(ChamferedBox(cut: 8))
                }
                .padding(.top, 6)

                if let statusText {
                    Text(statusText)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(pubgYellow)
                }
            }
            .padding(.horizontal, 20)
        }
    }
}

// MARK: - ВКЛАДКА SYSTEM INFO (Apple Premium)
struct SystemInfoView: View {
    @State private var info = MemoryStats.getDeviceInfo()

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                row("Model", info.modelIdentifier)
                Divider().background(Color.white.opacity(0.08))
                row("System", "\(info.systemName) \(info.systemVersion)")
                Divider().background(Color.white.opacity(0.08))
                row("Uptime", info.uptime)
                Divider().background(Color.white.opacity(0.08))
                row("Total RAM", info.totalRAM)
                Divider().background(Color.white.opacity(0.08))
                row("CPU Cores", "\(info.processorCount)")
                Divider().background(Color.white.opacity(0.08))
                row("Free Storage", info.freeStorage)
            }
            .background(Color(red: 0.11, green: 0.11, blue: 0.12))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .padding(.horizontal, 20)
        }
        .onAppear { info = MemoryStats.getDeviceInfo() }
    }

    private func row(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).foregroundColor(.white)
            Spacer()
            Text(v).foregroundColor(.gray)
        }
        .font(.system(size: 15))
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

// MARK: - ВКЛАДКА CONFIG (Apple Premium)
struct ConfigView: View {
    @State private var profileURLText = "https://raw.githubusercontent.com/YOUR_USER/YOUR_REPO/main/IOStun-Pro.mobileconfig"
    @State private var message: String? = nil

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("DNS / Privacy Profile")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white)
                    Text("Открывает .mobileconfig в Safari для установки через Настройки -> Основные -> VPN и управление устройством.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                    TextField("https://...", text: $profileURLText)
                        .textFieldStyle(PlainTextFieldStyle())
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(12)
                        .background(Color.black.opacity(0.35))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding(20)
                .background(Color(red: 0.11, green: 0.11, blue: 0.12))
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                Button {
                    openProfile()
                } label: {
                    Text("Download Profile")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.white)
                        .clipShape(Capsule())
                }

                if let message {
                    Text(message)
                        .font(.footnote)
                        .foregroundColor(.gray)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private func openProfile() {
        guard let url = URL(string: profileURLText.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https" else {
            message = "Укажите корректную HTTPS-ссылку"
            return
        }
        UIApplication.shared.open(url) { ok in
            message = ok ? "Открыто в Safari" : "Не удалось открыть ссылку"
        }
    }
}

// MARK: - ВКЛАДКА ADAPTER (Wi-Fi Setup)
struct AdapterView: View {
    @State private var selectedDNS = "AdGuard DNS"
    private let dnsList = ["AdGuard DNS", "Cloudflare 1.1.1.1", "Quad9 9.9.9.9"]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                ForEach(dnsList, id: \.self) { item in
                    Button {
                        selectedDNS = item
                    } label: {
                        HStack {
                            Image(systemName: "wifi.router.fill").foregroundColor(.cyan)
                            Text(item).foregroundColor(.white).font(.system(size: 16, weight: .medium))
                            Spacer()
                            if selectedDNS == item {
                                Image(systemName: "checkmark.circle.fill").foregroundColor(.cyan)
                            }
                        }
                        .padding(18)
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }
}

// MARK: - ВКЛАДКА GRAPHICS (Оверлей)
struct GraphicsView: View {
    @StateObject private var monitor = SystemMonitor()
    @ObservedObject var pipManager: PipManager

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 20) {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                        .font(.system(size: 50))
                        .foregroundStyle(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))

                    Text("System Overlay")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)

                    Text("Запустите оверлей, сверните приложение и откройте PUBG. Вы увидите плавающую плашку с температурой телефона, сетью и памятью.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)

                    if pipManager.isPipActive {
                        Button { pipManager.stopPip() } label: {
                            Text("Остановить оверлей")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 55)
                                .background(Color.red.opacity(0.8))
                                .clipShape(Capsule())
                        }
                        .padding(.horizontal, 20)
                    } else {
                        Button {
                            pipManager.startPip(with: OverlayView(monitor: monitor))
                        } label: {
                            Text("Запустить оверлей")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 55)
                                .background(LinearGradient(colors: [Color.blue, Color.purple], startPoint: .leading, endPoint: .trailing))
                                .clipShape(Capsule())
                        }
                        .padding(.horizontal, 20)
                    }
                }
                .padding(24)
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
                .padding(.horizontal, 20)

                VStack(alignment: .leading, spacing: 16) {
                    Text("Live Stats (в приложении)")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)

                    HStack {
                        Circle().fill(monitor.thermalColor).frame(width: 12, height: 12)
                        Text("Thermal: \(monitor.thermalString)")
                            .font(.system(.body, design: .monospaced))
                            .foregroundColor(.white)
                    }

                    HStack {
                        Image(systemName: "wifi").foregroundColor(.blue)
                        Text("Network: \(monitor.networkType)")
                            .font(.system(.body, design: .monospaced))
                            .foregroundColor(.white)
                    }

                    HStack {
                        Image(systemName: "memorychip").foregroundColor(.purple)
                        Text("RAM: \(monitor.memoryUsage)%")
                            .font(.system(.body, design: .monospaced))
                            .foregroundColor(.white)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
                .padding(.horizontal, 20)

                Spacer().frame(height: 20)
            }
        }
    }
}

// MARK: - ВНЕШНИЙ ВИД ОВЕРЛЕЯ (что видно поверх PUBG)
struct OverlayView: View {
    @ObservedObject var monitor: SystemMonitor

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Circle().fill(monitor.thermalColor).frame(width: 12, height: 12)
                Text(monitor.thermalString)
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                Spacer()
            }

            HStack {
                Image(systemName: "wifi").foregroundColor(.cyan)
                Text(monitor.networkType)
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .foregroundColor(.white)
                Spacer()
            }

            HStack {
                Image(systemName: "memorychip").foregroundColor(.purple)
                Text("\(monitor.memoryUsage)%")
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .foregroundColor(.white)
                Spacer()
            }
        }
        .padding()
        .frame(width: 200, height: 150)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.2), lineWidth: 2))
    }
}
