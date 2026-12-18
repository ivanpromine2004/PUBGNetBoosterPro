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
        
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.thermalState = ProcessInfo.processInfo.thermalState
            self?.memoryUsage = MemoryStats.snapshot().usedPercentage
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

// MARK: - PIP MANAGER (Оверлей поверх игр)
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
        } catch { print("Audio session error: \(error)") }
        
        displayLayer.frame = CGRect(x: 0, y: 0, width: 300, height: 300)
        displayLayer.videoGravity = .resizeAspect
        
        let contentSource = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: displayLayer,
            playbackDelegate: self
        )
        
        if let controller = AVPictureInPictureController(contentSource: contentSource) {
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
    }
    
    func stopPip() {
        pipController?.stopPictureInPicture()
        timer?.invalidate()
        isPipActive = false
    }
    
    private func startRenderLoop() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.renderViewToBuffer()
        }
    }
    
    private func renderViewToBuffer() {
        guard let host = hostingController?.view else { return }
        host.layoutIfNeeded()
        
        let size = host.bounds.size
        guard size.width > 0 && size.height > 0 else { return }
        
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            host.layer.render(in: context.cgContext)
        }
        
        guard let cgImage = image.cgImage else { return }
        
        var pixelBuffer: CVPixelBuffer?
        let attrs = [kCVPixelBufferCGImageCompatibilityKey: kCFBooleanTrue, kCVPixelBufferCGBitmapContextCompatibilityKey: kCFBooleanTrue] as CFDictionary
        CVPixelBufferCreate(kCFAllocatorDefault, Int(size.width), Int(size.height), kCVPixelFormatType_32ARGB, attrs, &pixelBuffer)
        
        guard let buffer = pixelBuffer else { return }
        
        CVPixelBufferLockBaseAddress(buffer, [])
        let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)
        context?.draw(cgImage, in: CGRect(x: 0, y: 0, width: size.width, height: size.height))
        CVPixelBufferUnlockBaseAddress(buffer, [])
        
        var sampleBuffer: CMSampleBuffer?
        var timingInfo = CMSampleTimingInfo()
        timingInfo.duration = CMTime(value: 1, timescale: 1)
        timingInfo.decodeTimeStamp = CMTime(value: CMTimeValue(Date().timeIntervalSince1970 * 1000), timescale: 1000)
        timingInfo.presentationTimeStamp = timingInfo.decodeTimeStamp
        
        var formatDescription: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: buffer, formatDescriptionOut: &formatDescription)
        
        if let format = formatDescription {
            CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: buffer, formatDescription: format, sampleTiming: &timingInfo, sampleBufferOut: &sampleBuffer)
            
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
            if isActivated { MainAppView().transition(.opacity) }
            else { ActivationView().transition(.opacity) }
        }
    }
}

// MARK: - ФОН
struct LiquidBackground: View {
    @State private var animate = false
    var body: some View {
        ZStack {
            Color(red: 0.02, green: 0.02, blue: 0.04).ignoresSafeArea()
            Circle().fill(Color(red: 0.1, green: 0.4, blue: 0.9).opacity(0.4)).frame(width: 350, height: 350).blur(radius: 80).offset(x: animate ? -120 : 120, y: animate ? -200 : -350)
            Circle().fill(Color(red: 0.6, green: 0.1, blue: 0.8).opacity(0.3)).frame(width: 300, height: 300).blur(radius: 80).offset(x: animate ? 150 : -50, y: animate ? 300 : 150)
            Circle().fill(Color(red: 0.9, green: 0.2, blue: 0.4).opacity(0.15)).frame(width: 250, height: 250).blur(radius: 70).offset(x: animate ? -80 : 80, y: animate ? 100 : -100)
        }.ignoresSafeArea().onAppear { withAnimation(.easeInOut(duration: 8.0).repeatForever(autoreverses: true)) { animate = true } }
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
                
                Text("Введите ключ, который вы получили после покупки. Он привяжется только к этому устройству.")
                    .font(.system(size: 15))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 30)
                    .lineSpacing(3)
                
                TextField("XXXX-XXXX-XXXX", text: $licenseKey)
                    .textFieldStyle(PlainTextFieldStyle())
                    .padding()
                    .background(.ultraThinMaterial)
                    .environment(\.colorScheme, .dark)
                    .cornerRadius(16)
                    .foregroundColor(.white)
                    .textInputAutocapitalization(.characters)
                    .disableAutocorrection(true)
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.2), lineWidth: 1))
                    .padding(.horizontal, 30)
                
                Button { activateLicense() } label: {
                    HStack {
                        if isLoading { ProgressView().tint(.white) }
                        else { Text("Активировать").font(.system(size: 18, weight: .bold)) }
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
                    Text("Ваш Device ID (HWID)").font(.system(size: 13, weight: .bold)).foregroundColor(.gray)
                    HStack {
                        Text(deviceID).font(.system(size: 12, design: .monospaced)).foregroundColor(.white).lineLimit(1)
                        Spacer()
                        Button {
                            UIPasteboard.general.string = deviceID
                            isCopied = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { isCopied = false }
                        } label: {
                            Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc").foregroundColor(.cyan)
                        }
                    }
                    .padding(16)
                    .background(.ultraThinMaterial)
                    .environment(\.colorScheme, .dark)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1))
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 30)
            }
        }
        .preferredColorScheme(.dark)
        .alert("Ошибка активации", isPresented: $showError) { Button("OK", role: .cancel) { } } message: { Text(errorMessage) }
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
                case .ram: RAMView()
                case .net: NetworkTestView()
                case .graphics: GraphicsView(pipManager: pipManager)
                case .pubg: PUBGView()
                case .info: SystemInfoView()
                case .config: ConfigView()
                case .adapter: AdapterView()
                }
            }.disabled(isMenuOpen)

            if isMenuOpen {
                Color.black.opacity(0.5).ignoresSafeArea().onTapGesture {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { isMenuOpen = false }
                }.transition(.opacity)
            }
            if isMenuOpen { sideMenu.transition(.move(edge: .leading)).zIndex(2) }
        }
        .preferredColorScheme(.dark)
        .gesture(DragGesture().onEnded { value in
            if value.startLocation.x < 40 && value.translation.width > 60 {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { isMenuOpen = true }
            } else if value.translation.width < -60 && isMenuOpen {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { isMenuOpen = false }
            }
        })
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
        }.padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 10)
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
            }.padding(.top, 60).padding(.horizontal, 20)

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
                                Image(systemName: tab.icon).font(.system(size: 20, weight: .medium)).frame(width: 24)
                                Text(tab.rawValue).font(.system(size: 17, weight: .semibold))
                                Spacer()
                            }
                            .foregroundColor(selectedTab == tab ? .white : .gray)
                            .padding(.vertical, 16)
                            .padding(.horizontal, 20)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(selectedTab == tab ? Color.blue.opacity(0.3) : Color.clear))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(selectedTab == tab ? Color.blue.opacity(0.5) : Color.clear, lineWidth: 1))
                        }
                    }
                }.padding(.horizontal, 12)
            }

            Spacer()
            Text("v2.6 (PiP)").font(.caption).foregroundColor(.gray.opacity(0.6)).padding(.horizontal, 20).padding(.bottom, 30)
        }
        .frame(width: 280)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .overlay(Rectangle().fill(Color.white.opacity(0.1)).frame(width: 1), alignment: .trailing)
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

struct ImageItem: Identifiable { let id = UUID(); let name: String }

// MARK: - Вкладка Graphics (PiP Overlay)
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
                        .lineSpacing(3)
                    
                    if pipManager.isPipActive {
                        Button { pipManager.stopPip() } label: {
                            Text("Остановить оверлей")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 55)
                                .background(Color.red.opacity(0.8))
                                .clipShape(Capsule())
                        }.padding(.horizontal, 20)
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
                                .shadow(color: .blue.opacity(0.4), radius: 10, x: 0, y: 5)
                        }.padding(.horizontal, 20)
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
                        Text("Thermal: \(monitor.thermalString)").foregroundColor(.white)
                    }
                    
                    HStack {
                        Image(systemName: "wifi").foregroundColor(.cyan)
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
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
                .padding(.horizontal, 20)
                
                Spacer().frame(height: 20)
            }
        }
    }
}

// MARK: - Внешний вид Оверлея
struct OverlayView: View {
    @ObservedObject var monitor: SystemMonitor
    
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Circle().fill(monitor.thermalColor).frame(width: 12, height: 12)
                Text(monitor.thermalString).font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                Spacer()
            }
            
            HStack {
                Image(systemName: "wifi").foregroundColor(.cyan)
                Text(monitor.networkType).font(.system(size: 14, weight: .medium)).foregroundColor(.white)
                Spacer()
            }
            
            HStack {
                Image(systemName: "memorychip").foregroundColor(.purple)
                Text("\(monitor.memoryUsage)%").font(.system(size: 14, weight: .medium)).foregroundColor(.white)
                Spacer()
            }
        }
        .padding(16)
        .frame(width: 200, height: 150)
        .background(Color.black.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.2), lineWidth: 2))
    }
}

// MARK: - Adapter (11 шагов)
struct AdapterView: View {
    @State private var selectedImage: ImageItem? = nil
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                adapterStepCard(step: "1", title: "Вход в роутер", description: "Откройте Safari и введите в адресную строку 192.168.0.1. Введите логин и пароль (обычно указаны на наклейке снизу роутера).", imageName: "adapter_step1")
                adapterStepCard(step: "2", title: "Меню WLAN", description: "После входа в панель управления, ищем вкладку WLAN (или Wi-Fi) и переходим в неё.", imageName: "adapter_step2")
                adapterStepCard(step: "3", title: "Wi-Fi 5 ГГц", description: "Ищем пункт Wi-Fi 5 ГГц. Ставим страну США (если есть такой параметр), мощность передатчика 100%, канал — Авто.", imageName: "adapter_step3")
                adapterStepCard(step: "4", title: "Расширенные настройки", description: "Заходим в Расширенные настройки. Включаем: Агрегацию, Короткий защитный интервал, TX beamforming, MU MIMO, Multicast в Unicast, Поддержка WMM. Изоляция клиентов — Отключено.", imageName: "adapter_step4")
                adapterStepCard(step: "5", title: "Гостевые сети", description: "Если есть Гостевые сети, создаем новую (название по желанию). Стандарт: самый последний (5 GHz A+N+AC). Скорость: Авто. Трансляция SSID: Включено. Макс. клиентов: 1. Ограничение скорости: зайдите в спидтест, полученную скорость разделите на 8 и переведите в kbps. Введите это значение. Если нет 5 ГГц, делаем то же самое с 2.4 ГГц.", imageName: "adapter_step5")
                adapterStepCard(step: "6", title: "Настройки DHCP", description: "В левом меню переходим в раздел Сервис -> DHCP. Внизу нажимаем кнопку «На основе MAC-АДРЕС».", imageName: "adapter_step6")
                adapterStepCard(step: "7", title: "Привязка MAC и IP", description: "В открывшемся окне вводим MAC-адрес телефона и назначенный ему IP-адрес (как их получить — в следующих шагах).", imageName: "adapter_step7")
                adapterStepCard(step: "8", title: "Настройки iPhone", description: "На iPhone заходим в Настройки -> Wi-Fi.", imageName: "adapter_step8")
                adapterStepCard(step: "9", title: "Свойства сети", description: "Нажимаем на синюю иконку с восклицательным знаком (i) рядом с вашей сетью.", imageName: "adapter_step9")
                adapterStepCard(step: "10", title: "IP и MAC адрес", description: "В подразделе IPv4 смотрим и копируем IP-адрес. Вставляем его в роутер (в Шаг 7). ВАЖНО: на этой же странице найдите «Частный адрес Wi-Fi» и поставьте «Выключено».", imageName: "adapter_step10")
                adapterStepCard(step: "11", title: "Как узнать MAC", description: "Переходим обратно в 192.168.0.1 -> Гостевые сети -> жмем «Show» (Показать клиентов). Там будет MAC-адрес вашего телефона. Копируем его для Шага 7.", imageName: "adapter_step11")
                Spacer().frame(height: 20)
            }
        }.fullScreenCover(item: $selectedImage) { item in FullScreenImageView(imageName: item.name) }
    }

    private func adapterStepCard(step: String, title: String, description: String, imageName: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Text(step).font(.system(size: 14, weight: .bold)).foregroundColor(.white).frame(width: 28, height: 28).background(Color.blue).clipShape(Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                    Text(description).font(.system(size: 14)).foregroundColor(.gray).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                }
            }
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.3)).frame(maxWidth: .infinity, minHeight: 250, maxHeight: 350)
                if UIImage(named: imageName) != nil {
                    Image(imageName)
                        .resizable()
                        .interpolation(.high)
                        .antialiased(true)
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 350)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.2), lineWidth: 1))
                        .onTapGesture { selectedImage = ImageItem(name: imageName) }
                } else {
                    VStack(spacing: 8) { Image(systemName: "photo").font(.system(size: 30)).foregroundColor(.gray); Text("Добавьте: \(imageName)").font(.system(size: 12)).foregroundColor(.gray) }
                }
            }.padding(.top, 4)
        }
        .padding(18)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
        .padding(.horizontal, 20)
    }
}

// MARK: - Config
struct ConfigView: View {
    private let profileURLString = "https://cdn.jsdelivr.net/gh/ivanpromine2004/PUBGNetBoosterPro@main/1ms.mobileconfig"

    var body: some View {
        VStack(spacing: 20) {
            Spacer().frame(height: 10)
            
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Image(systemName: "doc.badge.gearshape")
                        .font(.system(size: 40))
                        .foregroundStyle(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Spacer()
                }
                
                VStack(alignment: .leading, spacing: 6) {
                    Text("Configuration Profile")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                    Text("Max Boost 1ms Optimization")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.gray)
                }
                
                Button {
                    guard let url = URL(string: profileURLString) else { return }
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                } label: {
                    Text("Download Profile")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .background(LinearGradient(colors: [Color.blue, Color.purple], startPoint: .leading, endPoint: .trailing))
                        .clipShape(Capsule())
                        .shadow(color: .blue.opacity(0.4), radius: 10, x: 0, y: 5)
                }
                .padding(.top, 10)
                
                Text("After downloading, open the file in the Files app to install the profile.")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
                    .lineSpacing(3)
            }
            .padding(24)
            .background(.ultraThinMaterial)
            .environment(\.colorScheme, .dark)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.white.opacity(0.15), lineWidth: 1))
            .padding(.horizontal, 20)
            
            Spacer()
        }
    }
}

// MARK: - RAM
struct RAMView: View {
    @State private var snap = MemoryStats.snapshot()
    @State private var isCleaning = false
    @State private var statusBanner: String? = nil
    private let ringTrackColor = Color.white.opacity(0.08)

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            ZStack {
                Circle().stroke(ringTrackColor, lineWidth: 24).frame(width: 240, height: 240)
                Circle().trim(from: 0, to: snap.progress)
                    .stroke(AngularGradient(gradient: Gradient(colors: [.cyan, .blue, .purple, .cyan]), center: .center, startAngle: .degrees(-90), endAngle: .degrees(270)), style: StrokeStyle(lineWidth: 24, lineCap: .round))
                    .frame(width: 240, height: 240)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.8), value: snap.progress)
                    .shadow(color: .blue.opacity(0.6), radius: 15, x: 0, y: 0)
                VStack(spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(snap.usedPercentage)").font(.system(size: 64, weight: .bold, design: .rounded)).foregroundColor(.white)
                        Text("%").font(.system(size: 30, weight: .semibold, design: .rounded)).foregroundColor(.gray)
                    }
                    Text("RAM Used").font(.system(size: 16, weight: .medium)).foregroundColor(.gray)
                }
            }
            Spacer().frame(height: 40)
            
            HStack(spacing: 12) {
                statCard(icon: "cpu", iconColor: .cyan, title: "System Free", value: MemorySnapshot.formatMB(snap.systemFreeMB))
                statCard(icon: "cpu", iconColor: .blue, title: "System Used", value: MemorySnapshot.formatMB(snap.systemUsedMB))
                statCard(icon: "apple.logo", iconColor: .purple, title: "This App", value: MemorySnapshot.formatMB(snap.appMB))
            }.padding(.horizontal, 20)
            
            Spacer().frame(height: 30)
            
            Button { cleanMemory() } label: {
                HStack(spacing: 12) {
                    if isCleaning { ProgressView().tint(.white) } else { Image(systemName: "paintbrush.pointed.fill").font(.system(size: 20, weight: .semibold)) }
                    Text(isCleaning ? "Очистка..." : "Очистить кэш Safari").font(.system(size: 18, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 60)
                .background(LinearGradient(colors: [Color.blue, Color.purple], startPoint: .leading, endPoint: .trailing))
                .clipShape(Capsule())
                .shadow(color: .blue.opacity(0.4), radius: 15, x: 0, y: 8)
            }
            .disabled(isCleaning)
            .padding(.horizontal, 20)
            
            if let statusBanner { Text(statusBanner).font(.footnote).foregroundColor(.cyan).padding(.top, 16).transition(.opacity) }
            Spacer()
        }.onAppear { snap = MemoryStats.snapshot() }
    }

    private func statCard(icon: String, iconColor: Color, title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: icon).font(.system(size: 24, weight: .medium)).foregroundColor(iconColor)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 13, weight: .medium)).foregroundColor(.gray).lineLimit(1)
                Text(value).font(.system(size: 20, weight: .bold, design: .rounded)).foregroundColor(.white).minimumScaleFactor(0.8).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 18)
        .padding(.horizontal, 16)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
    }

    private func cleanMemory() {
        isCleaning = true
        withAnimation { statusBanner = nil }
        Task {
            URLCache.shared.removeAllCachedResponses()
            let dataStore = WKWebsiteDataStore.default()
            let dataTypes = WKWebsiteDataStore.allWebsiteDataTypes()
            await dataStore.removeData(ofTypes: dataTypes, modifiedSince: Date.distantPast)
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            await MainActor.run {
                withAnimation { snap = MemoryStats.snapshot(); isCleaning = false; statusBanner = "Кэш Safari и сети успешно очищен" }
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { withAnimation { statusBanner = nil } }
            }
        }
    }
}

// MARK: - Network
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
                VStack(spacing: 24) {
                    if let grade = grade {
                        Text(grade).font(.system(size: 80, weight: .black)).foregroundColor(gradeColor).shadow(color: gradeColor.opacity(0.6), radius: 15)
                    } else {
                        Image(systemName: "waveform.path.ecg").font(.system(size: 60)).foregroundColor(.gray.opacity(0.4)).padding(.vertical, 10)
                    }

                    HStack(spacing: 20) {
                        VStack { Text("Idle").font(.caption).foregroundColor(.gray); Text(idlePing != nil ? String(format: "%.0f ms", idlePing!) : "--").font(.system(size: 20, weight: .bold, design: .rounded)).foregroundColor(.white) }
                        VStack { Text("Load").font(.caption).foregroundColor(.gray); Text(loadPing != nil ? String(format: "%.0f ms", loadPing!) : "--").font(.system(size: 20, weight: .bold, design: .rounded)).foregroundColor(.white) }
                        VStack { Text("Speed").font(.caption).foregroundColor(.gray); Text(downloadSpeed != nil ? String(format: "%.1f Mbps", downloadSpeed!) : "--").font(.system(size: 20, weight: .bold, design: .rounded)).foregroundColor(.white) }
                    }.padding(.vertical, 10)

                    Button { runBufferbloatTest() } label: {
                        HStack {
                            if isTesting { ProgressView().tint(.white); Text("Testing...").font(.system(size: 17, weight: .bold)) }
                            else { Image(systemName: "bolt.fill"); Text("Start Test").font(.system(size: 17, weight: .bold)) }
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(LinearGradient(colors: [.blue, .purple], startPoint: .leading, endPoint: .trailing))
                        .clipShape(Capsule())
                    }.disabled(isTesting)
                }
                .padding(28)
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
                .padding(.horizontal, 20)
                
                VStack(alignment: .leading, spacing: 14) {
                    Text("Высокий пинг?").font(.system(size: 18, weight: .bold)).foregroundColor(.white)
                    Text("Если пинг в игре внезапно вырос, попробуйте сбросить настройки сети. Это не удалит ваши данные, но очистит сетевые кэши iOS.").font(.system(size: 14)).foregroundColor(.gray).lineSpacing(3)
                    Button { openNetworkReset() } label: {
                        HStack {
                            Image(systemName: "arrow.triangle.2.circlepath")
                            Text("Сбросить настройки сети").font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.red.opacity(0.8))
                        .clipShape(Capsule())
                    }.padding(.top, 10)
                }
                .padding(24)
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
                .padding(.horizontal, 20)
                
                Spacer().frame(height: 20)
            }
        }
    }

    private func runBufferbloatTest() {
        isTesting = true; idlePing = nil; loadPing = nil; downloadSpeed = nil; grade = nil
        Task {
            let testURL = URL(string: "https://1.1.1.1")!
            var idleTimes: [Double] = []
            for _ in 0..<5 { let start = CFAbsoluteTimeGetCurrent(); _ = try? await URLSession.shared.data(from: testURL); idleTimes.append((CFAbsoluteTimeGetCurrent() - start) * 1000) }
            let avgIdle = idleTimes.reduce(0, +) / Double(idleTimes.count)
            await MainActor.run { self.idlePing = avgIdle }
            guard let downloadURL = URL(string: "https://speed.cloudflare.com/__down?bytes=25000000") else { return }
            var loadTimes: [Double] = []
            let startTime = CFAbsoluteTimeGetCurrent()
            let downloadTask = URLSession.shared.dataTask(with: downloadURL); downloadTask.resume()
            for _ in 0..<10 { let start = CFAbsoluteTimeGetCurrent(); _ = try? await URLSession.shared.data(from: testURL); loadTimes.append((CFAbsoluteTimeGetCurrent() - start) * 1000); try? await Task.sleep(nanoseconds: 200_000_000) }
            let endTime = CFAbsoluteTimeGetCurrent(); downloadTask.cancel()
            let avgLoad = loadTimes.reduce(0, +) / Double(loadTimes.count)
            let duration = endTime - startTime; let mbps = (25.0 / duration) * 8.0
            await MainActor.run {
                self.loadPing = avgLoad; self.downloadSpeed = mbps
                let bloat = avgLoad - avgIdle
                if bloat <= 5 { self.grade = "A+"; self.gradeColor = .green }
                else if bloat <= 30 { self.grade = "A"; self.gradeColor = .green }
                else if bloat <= 60 { self.grade = "B"; self.gradeColor = .blue }
                else if bloat <= 200 { self.grade = "C"; self.gradeColor = .yellow }
                else { self.grade = "D"; self.gradeColor = .red }
                self.isTesting = false
            }
        }
    }
    
    private func openNetworkReset() {
        if let url = URL(string: "App-Prefs:root=General&path=Reset") {
            UIApplication.shared.open(url) { success in
                if !success { if let fallbackUrl = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(fallbackUrl) } }
            }
        }
    }
}

// MARK: - PUBG
struct PUBGView: View {
    @State private var selectedImage: ImageItem? = nil
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                stepCard(stepNumber: "1", title: "Перспектива и прочее", description: "Отключите «Важные моменты» и «Повтор проигрыша» (ОТКЛ).", imageName: "pubg_step1")
                stepCard(stepNumber: "2", title: "Настройки сети", description: "Включите «Умную оптимизацию сети» и «Оптимизацию сети для защиты от потери пакетов» (ВКЛ).", imageName: "pubg_step2")
                stepCard(stepNumber: "3", title: "Звуковые эффекты", description: "Отключите «Звуковые эффекты выстрелов в голову» и «в корпус» (ОТКЛ).", imageName: "pubg_step3")
                stepCard(stepNumber: "4", title: "Сброс сессии", description: "Выйдите из аккаунта и зайдите снова. Это очистит кэш подключения к серверам.", imageName: "pubg_step4")
                stepCard(stepNumber: "5", title: "Восстановление ресурсов", description: "Зайдите в «Восстановление» (гаечный ключ). Выберите «Обычное исправление» и галочку «Восстановление ресурсов», затем нажмите ОК.", imageName: "pubg_step5")
                stepCard(stepNumber: "6", title: "Восстановление ресурсов", description: "Жмите восстановление и выбираете эти два пункта (Обычное исправление и Восстановление ресурсов) и жмете ОКЕЙ.", imageName: "pubg_step6")
                Spacer().frame(height: 20)
            }
        }.fullScreenCover(item: $selectedImage) { item in FullScreenImageView(imageName: item.name) }
    }

    private func stepCard(stepNumber: String, title: String, description: String, imageName: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                Text(stepNumber).font(.system(size: 16, weight: .bold)).foregroundColor(.white).frame(width: 32, height: 32).background(LinearGradient(colors: [.cyan, .blue], startPoint: .top, endPoint: .bottom)).clipShape(Circle()).shadow(color: .blue.opacity(0.4), radius: 5)
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.system(size: 18, weight: .bold)).foregroundColor(.white)
                    Text(description).font(.system(size: 15)).foregroundColor(.gray).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                }
            }
            ZStack {
                RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.2)).frame(maxWidth: .infinity, minHeight: 250, maxHeight: 350)
                if UIImage(named: imageName) != nil {
                    Image(imageName)
                        .resizable()
                        .interpolation(.high)
                        .antialiased(true)
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 350)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.2), lineWidth: 1))
                        .onTapGesture { selectedImage = ImageItem(name: imageName) }
                } else {
                    VStack(spacing: 8) { Image(systemName: "photo").font(.system(size: 30)).foregroundColor(.gray); Text("Нет скриншота").font(.system(size: 12)).foregroundColor(.gray) }
                }
            }.padding(.top, 4)
        }
        .padding(20)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
        .padding(.horizontal, 20)
    }
}

// MARK: - Info
struct SystemInfoView: View {
    @State private var info = MemoryStats.getDeviceInfo()
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                infoSection(title: "Устройство", items: [("Модель (ID)", info.modelIdentifier, "iphone"), ("Система", "\(info.systemName) \(info.systemVersion)", "gear"), ("Время работы", info.uptime, "clock"), ("Заряд батареи", info.batteryLevel, "battery.75")])
                infoSection(title: "Память и процессор", items: [("Всего ОЗУ", info.totalRAM, "memorychip"), ("Ядер процессора", "\(info.processorCount)", "cpu"), ("Всего памяти", info.totalStorage, "internaldrive"), ("Свободно на диске", info.freeStorage, "externaldrive")])
            }.padding(20)
        }.onAppear { info = MemoryStats.getDeviceInfo() }
    }
    private func infoSection(title: String, items: [(String, String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.system(size: 15, weight: .semibold)).foregroundColor(.gray).padding(.leading, 4)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    HStack(spacing: 16) {
                        Image(systemName: item.2).font(.system(size: 18)).foregroundColor(.cyan).frame(width: 28)
                        Text(item.0).font(.system(size: 16)).foregroundColor(.white)
                        Spacer()
                        Text(item.1).font(.system(size: 16, weight: .semibold, design: .rounded)).foregroundColor(.gray)
                    }.padding(.vertical, 16).padding(.horizontal, 20)
                    if index < items.count - 1 { Divider().background(Color.white.opacity(0.1)).padding(.leading, 64) }
                }
            }
            .background(.ultraThinMaterial)
            .environment(\.colorScheme, .dark)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
        }
    }
}

// MARK: - FullScreenImage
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
                .interpolation(.high)
                .antialiased(true)
                .scaledToFit()
                .scaleEffect(scale)
                .offset(offset)
                .gesture(MagnificationGesture().onChanged { value in let delta = value / lastScale; lastScale = value; scale *= delta }.onEnded { _ in lastScale = 1.0; if scale < 1.0 { withAnimation { scale = 1.0; offset = .zero; lastOffset = .zero } } })
                .simultaneousGesture(DragGesture().onChanged { value in if scale > 1.0 { offset = CGSize(width: lastOffset.width + value.translation.width, height: lastOffset.height + value.translation.height) } }.onEnded { _ in lastOffset = offset })
                .onTapGesture(count: 2) { withAnimation { scale = 1.0; offset = .zero; lastOffset = .zero } }
            VStack {
                HStack { Spacer(); Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 36)).foregroundColor(.white.opacity(0.8)).padding() } }
                Spacer()
            }
        }
    }
}
