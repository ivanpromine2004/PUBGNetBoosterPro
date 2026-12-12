import SwiftUI
import UIKit
import WebKit
import AVKit
import AVFoundation
import Network

// MARK: - СИСТЕМНЫЙ МОНИТОР
// FIX: класс помечен @MainActor — все @Published обновляются на главном потоке
@MainActor
final class SystemMonitor: ObservableObject {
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
            // FIX: сначала считаем тип сети вне актора, потом обновляем на MainActor
            let type: String
            if path.usesInterfaceType(.wifi) {
                type = "Wi-Fi"
            } else if path.usesInterfaceType(.cellular) {
                type = "LTE/5G"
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
}

// MARK: - PIP MANAGER (Оверлей)
// FIX: класс помечен @MainActor — UIHostingController, AVPictureInPictureController,
// AVAudioSession и т.п. требуют main-actor изоляции в Xcode 16 SDK.
@MainActor
final class PipManager: NSObject, ObservableObject {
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

        // FIX: сначала создаём contentSource, потом контроллер — так проще читать и
        // избегаем длинного выражения, которое могло ломать type-checker в WMO.
        let contentSource = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: displayLayer,
            playbackDelegate: self
        )
        let controller = AVPictureInPictureController(contentSource: contentSource)
        controller.delegate = self
        self.pipController = controller

        let host = UIHostingController(rootView: AnyView(view))
        host.view.frame = CGRect(x: 0, y: 0, width: 300, height: 300)
        host.view.backgroundColor = .clear
        self.hostingController = host

        if AVPictureInPictureController.isPictureInPictureSupported() {
            controller.startPictureInPicture()
            startRenderLoop()
        }
    }

    func stopPip() {
        pipController?.stopPictureInPicture()
        timer?.invalidate()
        timer = nil
        isPipActive = false
    }

    private func startRenderLoop() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.renderViewToBuffer()
            }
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
        context?.draw(
            cgImage,
            in: CGRect(x: 0, y: 0, width: host.bounds.width, height: host.bounds.height)
        )
        CVPixelBufferUnlockBaseAddress(buffer, [])

        var sampleBuffer: CMSampleBuffer?
        var timingInfo = CMSampleTimingInfo()
        timingInfo.duration = CMTime(value: 1, timescale: 1)
        timingInfo.decodeTimeStamp = CMTime(
            value: CMTimeValue(Date().timeIntervalSince1970 * 1000),
            timescale: 1000
        )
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
}

// FIX: делегаты вынесены в отдельные extension'ы и помечены nonisolated.
// Работает и когда протокол @MainActor-аннотирован в SDK, и когда нет
// (в Swift 5 режиме это допустимо с предупреждением, но не ошибкой).
extension PipManager: AVPictureInPictureControllerDelegate {
    nonisolated func pictureInPictureControllerDidStartPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        Task { @MainActor in
            self.isPipActive = true
        }
    }

    nonisolated func pictureInPictureControllerDidStopPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        Task { @MainActor in
            self.isPipActive = false
            self.timer?.invalidate()
            self.timer = nil
        }
    }
}

extension PipManager: AVPictureInPictureSampleBufferPlaybackDelegate {
    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        setPlaying playing: Bool
    ) {}

    nonisolated func pictureInPictureControllerTimeRangeForPlayback(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> CMTimeRange {
        CMTimeRange(start: .negativeInfinity, duration: .positiveInfinity)
    }

    nonisolated func pictureInPictureControllerIsPlaybackPaused(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> Bool {
        false
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        didTransitionToRenderSize newRenderSize: CMVideoDimensions
    ) {}

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        skipByInterval skipInterval: CMTime,
        completion completionHandler: @escaping () -> Void
    ) {
        completionHandler()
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
                            Text("Активировать").font(.system(size: 18, weight: .bold))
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
    @StateObject private var pipManager = PipManager()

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
                case .graphics: GraphicsView(pipManager: pipManager)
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

            Text("v2.6 (PiP)")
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
        case .graphics: return "Graphics Overlay"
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

// MARK: - Вкладка Graphics (Оверлей)
struct GraphicsView: View {
    @StateObject private var monitor = SystemMonitor()
    @ObservedObject var pipManager: PipManager

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {

                // Карточка статуса
                VStack(spacing: 20) {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                        .font(.system(size: 50))
                        .foregroundStyle(LinearGradient(
                            colors: [.cyan, .blue],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))

                    Text("System Overlay")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)

                    Text("Запустите оверлей, сверните приложение и откройте PUBG. Вы увидите плавающую плашку с температурой телефона, сетью и памятью.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)

                    if pipManager.isPipActive {
                        Button {
                            pipManager.stopPip()
                        } label: {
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
                                .background(LinearGradient(
                                    colors: [Color.blue, Color.purple],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ))
                                .clipShape(Capsule())
                        }
                        .padding(.horizontal, 20)
                    }
                }
                .padding(24)
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
                .padding(.horizontal, 20)

                // Живые графики
                VStack(alignment: .leading, spacing: 16) {
                    Text("Live Stats (в приложении)")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)

                    HStack {
                        Circle().fill(monitor.thermalColor).frame(width: 12, height: 12)
                        Text("Thermal: \(monitor.thermalString)").foregroundColor(.white)
                    }

                    HStack {
                        Image(systemName: "wifi").foregroundColor(.blue)
                        Text("Network: \(monitor.networkType)").foregroundColor(.white)
                    }

                    HStack {
                        Image(systemName: "memorychip").foregroundColor(.purple)
                        Text("RAM: \(monitor.memoryUsage)%").foregroundColor(.white)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
                .padding(.horizontal, 20)

                Spacer().frame(height: 20)
            }
        }
    }
}

// MARK: - Внешний вид Оверлея (что видно поверх PUBG)
struct OverlayView: View {
    @ObservedObject var monitor: SystemMonitor

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Circle().fill(monitor.thermalColor).frame(width: 12, height: 12)
                Text(monitor.thermalString)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
            }

            HStack {
                Image(systemName: "wifi").foregroundColor(.cyan)
                Text(monitor.networkType)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
                Spacer()
            }

            HStack {
                Image(systemName: "memorychip").foregroundColor(.purple)
                Text("\(monitor.memoryUsage)%")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
                Spacer()
            }
        }
        .padding()
        .frame(width: 200, height: 150)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.white.opacity(0.2), lineWidth: 2)
        )
    }
}

// ... (Ниже оставь все остальные вьюхи: Adapter, Config, RAM, Network, PUBG, Info, FullScreenImage) ...
// Они остаются точно такими же, как в прошлом сообщении, — править их не нужно.
// ВАЖНО: если среди них есть обращения к SystemMonitor / PipManager вне SwiftUI-вью,
// просто убедись, что вызов идёт с главного потока (внутри View или Task { @MainActor in ... }).
