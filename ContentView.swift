import SwiftUI
import UIKit
import WebKit

// MARK: - ГЛАВНЫЙ ЭКРАН (Точка входа)
struct ContentView: View {
    // Эта переменная запоминает, активирован телефон или нет. 
    // Даже если закрыть приложение, она сохранится в памяти телефона.
    @AppStorage("isActivated") var isActivated: Bool = false
    
    var body: some View {
        ZStack {
            if isActivated {
                // Если ключ введен, показываем основное приложение
                MainAppView()
                    .transition(.opacity)
            } else {
                // Если нет — показываем экран блокировки
                ActivationView()
                    .transition(.opacity)
            }
        }
    }
}

// MARK: - ЭКРАН АКТИВАЦИИ (Блокировка)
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
            // Фон
            ZStack {
                Color(red: 0.02, green: 0.02, blue: 0.04).ignoresSafeArea()
                Circle().fill(Color(red: 0.1, green: 0.3, blue: 0.8).opacity(0.4)).frame(width: 400, height: 400).blur(radius: 100).offset(x: -100, y: -200)
                Circle().fill(Color(red: 0.4, green: 0.1, blue: 0.6).opacity(0.3)).frame(width: 350, height: 350).blur(radius: 100).offset(x: 150, y: 200)
            }.ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()
                
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 70))
                    .foregroundColor(.blue)
                    .shadow(color: .blue.opacity(0.5), radius: 15)
                
                Text("Требуется активация")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)
                
                Text("Введите ключ, который вы получили после покупки. Он привяжется только к этому устройству.")
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 30)
                
                // Поле ввода ключа
                TextField("XXXX-XXXX-XXXX", text: $licenseKey)
                    .textFieldStyle(PlainTextFieldStyle())
                    .padding()
                    .background(Color.black.opacity(0.5))
                    .cornerRadius(12)
                    .foregroundColor(.white)
                    .textInputAutocapitalization(.characters)
                    .disableAutocorrection(true)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
                    .padding(.horizontal, 30)
                
                // Кнопка активации
                Button {
                    activateLicense()
                } label: {
                    HStack {
                        if isLoading {
                            ProgressView().tint(.white)
                        } else {
                            Text("Активировать").font(.system(size: 17, weight: .bold))
                        }
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 55)
                    .background(Color.blue)
                    .clipShape(Capsule())
                }
                .disabled(isLoading)
                .padding(.horizontal, 30)
                
                Spacer()
                
                // Блок с HWID (для отправки продавцу)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Ваш Device ID (HWID)").font(.system(size: 12, weight: .bold)).foregroundColor(.gray)
                    HStack {
                        Text(deviceID).font(.system(size: 11, design: .monospaced)).foregroundColor(.white).lineLimit(1)
                        Spacer()
                        Button {
                            UIPasteboard.general.string = deviceID
                            isCopied = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { isCopied = false }
                        } label: {
                            Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc").foregroundColor(.blue)
                        }
                    }
                    .padding(12).background(Color.black.opacity(0.5)).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 30)
            }
        }
        .alert("Ошибка", isPresented: $showError) {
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
        LicenseManager.shared.validateLicense(key: licenseKey, hwid: deviceID) { success in
            isLoading = false
            if success {
                // Если ключ верный — разблокируем приложение
                withAnimation { isActivated = true }
            } else {
                errorMessage = "Неверный ключ или он привязан к другому устройству."
                showError = true
            }
        }
    }
}

// MARK: - ОСНОВНОЕ ПРИЛОЖЕНИЕ (Ваши вкладки)
struct MainAppView: View {
    @State private var selectedTab: AppTab = .ram

    var body: some View {
        ZStack(alignment: .bottom) {
            // ФОН
            ZStack {
                Color(red: 0.02, green: 0.02, blue: 0.04).ignoresSafeArea()
                Circle().fill(Color(red: 0.1, green: 0.3, blue: 0.8).opacity(0.4)).frame(width: 400, height: 400).blur(radius: 100).offset(x: -100, y: -200)
                Circle().fill(Color(red: 0.4, green: 0.1, blue: 0.6).opacity(0.3)).frame(width: 350, height: 350).blur(radius: 100).offset(x: 150, y: 200)
            }.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Text(selectedTab.title).font(.system(size: 22, weight: .bold)).foregroundColor(.white)
                    Spacer()
                }
                .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 10)

                switch selectedTab {
                case .ram: RAMView()
                case .net: NetworkTestView()
                case .pubg: PUBGView()
                case .info: SystemInfoView()
                case .config: ConfigView()
                }
            }
            .padding(.bottom, 100)

            // НИЖНЕЕ МЕНЮ
            customTabBar.padding(.horizontal, 20).padding(.bottom, 20)
        }
        .preferredColorScheme(.dark)
    }

    private var customTabBar: some View {
        HStack {
            ForEach(AppTab.allCases) { tab in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { selectedTab = tab }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon).font(.system(size: 20, weight: .semibold))
                            .foregroundColor(selectedTab == tab ? .white : .gray).padding(12)
                            .background(Circle().fill(selectedTab == tab ? Color.blue.opacity(0.5) : Color.clear).blur(radius: selectedTab == tab ? 10 : 0))
                        Text(tab.rawValue).font(.system(size: 10, weight: .medium)).foregroundColor(selectedTab == tab ? .white : .gray)
                    }.frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.vertical, 12).padding(.horizontal, 10).background(.ultraThinMaterial).environment(\.colorScheme, .dark)
        .clipShape(Capsule()).overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1))
    }
}

// MARK: - Вкладки (RAM, Network, PUBG, Info, Config)
enum AppTab: String, CaseIterable, Identifiable {
    case ram = "RAM", net = "Net", pubg = "PUBG", info = "Info", config = "Config"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ram: return "Memory"; case .net: return "Network"; case .pubg: return "PUBG"; case .info: return "System Info"; case .config: return "Config"
        }
    }
    var icon: String {
        switch self {
        case .ram: return "memorychip"; case .net: return "antenna.radiowaves.left.and.right"; case .pubg: return "gamecontroller.fill"; case .info: return "info.circle.fill"; case .config: return "doc.badge.gearshape"
        }
    }
}

struct ImageItem: Identifiable { let id = UUID(); let name: String }

struct ConfigView: View {
    private let profileURLString = "https://cdn.jsdelivr.net/gh/ivanpromine2004/PUBGNetBoosterPro@main/1ms.mobileconfig"

    var body: some View {
        VStack(spacing: 20) {
            Spacer().frame(height: 20)
            VStack(alignment: .leading, spacing: 16) {
                Image(systemName: "doc.badge.gearshape").font(.system(size: 32)).foregroundColor(.white)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Profile").font(.system(size: 20, weight: .bold)).foregroundColor(.white)
                    Text("Max Boost 1ms Optimization").font(.system(size: 13, weight: .medium)).foregroundColor(.gray)
                }
                Button {
                    guard let url = URL(string: profileURLString) else { return }
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                } label: {
                    Text("Download").font(.system(size: 17, weight: .bold)).foregroundColor(.white).frame(maxWidth: .infinity).frame(height: 50).background(Color.blue).clipShape(Capsule())
                }.padding(.top, 10)
                Text("After downloading, open the file in the Files app to install the profile.").font(.system(size: 11)).foregroundColor(.gray).lineSpacing(2)
            }
            .padding(24).background(.ultraThinMaterial).environment(\.colorScheme, .dark)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
            .padding(.horizontal, 20)
            Spacer()
        }
    }
}

struct RAMView: View {
    @State private var snap = MemoryStats.snapshot()
    @State private var isCleaning = false
    @State private var statusBanner: String? = nil
    private let ringTrackColor = Color.white.opacity(0.1)

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            ZStack {
                Circle().stroke(ringTrackColor, lineWidth: 22).frame(width: 230, height: 230).background(.ultraThinMaterial).clipShape(Circle())
                Circle().trim(from: 0, to: snap.progress).stroke(AngularGradient(gradient: Gradient(colors: [Color(red: 0.25, green: 0.90, blue: 0.98), Color(red: 0.15, green: 0.52, blue: 0.98), Color(red: 0.25, green: 0.90, blue: 0.98)]), center: .center, startAngle: .degrees(-90), endAngle: .degrees(270)), style: StrokeStyle(lineWidth: 22, lineCap: .round))
                    .frame(width: 230, height: 230).rotationEffect(.degrees(-90)).animation(.easeInOut(duration: 0.6), value: snap.progress)
                    .shadow(color: Color(red: 0.15, green: 0.52, blue: 0.98).opacity(0.5), radius: 10, x: 0, y: 0)
                VStack(spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(snap.usedPercentage)").font(.system(size: 56, weight: .bold, design: .rounded)).foregroundColor(.white)
                        Text("%").font(.system(size: 28, weight: .semibold, design: .rounded)).foregroundColor(.white)
                    }
                    Text("RAM Used").font(.system(size: 16, weight: .medium)).foregroundColor(.gray)
                }
            }
            Spacer().frame(height: 30)
            HStack(spacing: 12) {
                statCard(icon: "cpu", iconColor: .gray, title: "System Free", value: MemorySnapshot.formatMB(snap.systemFreeMB))
                statCard(icon: "cpu", iconColor: Color(red: 0.20, green: 0.60, blue: 0.98), title: "System Used", value: MemorySnapshot.formatMB(snap.systemUsedMB))
                statCard(icon: "apple.logo", iconColor: Color(red: 0.48, green: 0.42, blue: 0.96), title: "This App", value: MemorySnapshot.formatMB(snap.appMB))
            }.padding(.horizontal, 20)
            Spacer().frame(height: 28)
            Button { cleanMemory() } label: {
                HStack(spacing: 10) {
                    if isCleaning { ProgressView().tint(.white) } else { Image(systemName: "paintbrush.pointed.fill").font(.system(size: 18, weight: .semibold)) }
                    Text(isCleaning ? "Очистка..." : "Очистить кэш Safari").font(.system(size: 17, weight: .semibold))
                }.foregroundColor(.white).frame(maxWidth: .infinity).frame(height: 56)
                .background(LinearGradient(colors: [Color(red: 0.22, green: 0.65, blue: 0.99), Color(red: 0.14, green: 0.48, blue: 0.96)], startPoint: .leading, endPoint: .trailing))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }.disabled(isCleaning).padding(.horizontal, 20)
            if let statusBanner { Text(statusBanner).font(.footnote).foregroundColor(.blue).padding(.top, 12) }
            Spacer()
        }.onAppear { snap = MemoryStats.snapshot() }
    }

    private func statCard(icon: String, iconColor: Color, title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon).font(.system(size: 22, weight: .medium)).foregroundColor(iconColor)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 12, weight: .medium)).foregroundColor(.gray).lineLimit(1)
                Text(value).font(.system(size: 18, weight: .bold, design: .rounded)).foregroundColor(.white).minimumScaleFactor(0.8).lineLimit(1)
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 16).padding(.horizontal, 14)
        .background(.ultraThinMaterial).environment(\.colorScheme, .dark).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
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

struct NetworkTestView: View {
    @State private var isTesting = false
    @State private var idlePing: Double? = nil
    @State private var loadPing: Double? = nil
    @State private var downloadSpeed: Double? = nil
    @State private var grade: String? = nil
    @State private var gradeColor: Color = .gray

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 20) {
                    if let grade = grade {
                        Text(grade).font(.system(size: 70, weight: .black)).foregroundColor(gradeColor).shadow(color: gradeColor.opacity(0.5), radius: 10)
                    } else {
                        Image(systemName: "waveform.path.ecg").font(.system(size: 50)).foregroundColor(.gray.opacity(0.5)).padding(.vertical, 10)
                    }

                    HStack(spacing: 20) {
                        VStack { Text("Idle").font(.caption).foregroundColor(.gray); Text(idlePing != nil ? String(format: "%.0f ms", idlePing!) : "--").font(.system(size: 18, weight: .bold)).foregroundColor(.white) }
                        VStack { Text("Load").font(.caption).foregroundColor(.gray); Text(loadPing != nil ? String(format: "%.0f ms", loadPing!) : "--").font(.system(size: 18, weight: .bold)).foregroundColor(.white) }
                        VStack { Text("Speed").font(.caption).foregroundColor(.gray); Text(downloadSpeed != nil ? String(format: "%.1f Mbps", downloadSpeed!) : "--").font(.system(size: 18, weight: .bold)).foregroundColor(.white) }
                    }.padding(.vertical, 10)

                    Button { runBufferbloatTest() } label: {
                        HStack {
                            if isTesting { ProgressView().tint(.white); Text("Testing...").font(.system(size: 16, weight: .bold)) }
                            else { Image(systemName: "bolt.fill"); Text("Start Test").font(.system(size: 16, weight: .bold)) }
                        }.foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 14).background(Color.blue).clipShape(Capsule())
                    }.disabled(isTesting)
                }
                .padding(24).background(.ultraThinMaterial).environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1)).padding(.horizontal, 20)
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Высокий пинг?").font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                    Text("Если пинг в игре внезапно вырос, попробуйте сбросить настройки сети. Это не удалит ваши данные, но очистит сетевые кэши iOS.").font(.system(size: 13)).foregroundColor(.gray).lineSpacing(2)
                    
                    Button {
                        openNetworkReset()
                    } label: {
                        HStack {
                            Image(systemName: "arrow.triangle.2.circlepath")
                            Text("Сбросить настройки сети").font(.system(size: 15, weight: .semibold))
                        }.foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 12).background(Color.red.opacity(0.8)).clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding(20).background(.ultraThinMaterial).environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1)).padding(.horizontal, 20)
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
                if bloat <= 5 { self.grade = "A+"; self.gradeColor = .green } else if bloat <= 30 { self.grade = "A"; self.gradeColor = .green } else if bloat <= 60 { self.grade = "B"; self.gradeColor = .blue } else if bloat <= 200 { self.grade = "C"; self.gradeColor = .yellow } else { self.grade = "D"; self.gradeColor = .red }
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
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Text(stepNumber).font(.system(size: 14, weight: .bold)).foregroundColor(.white).frame(width: 28, height: 28).background(Color.blue).clipShape(Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                    Text(description).font(.system(size: 14)).foregroundColor(.gray).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                }
            }
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.3)).frame(maxWidth: .infinity, minHeight: 180, maxHeight: 180)
                if UIImage(named: imageName) != nil {
                    Image(imageName).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.2), lineWidth: 1))
                        .onTapGesture { selectedImage = ImageItem(name: imageName) }
                } else {
                    VStack(spacing: 8) { Image(systemName: "photo").font(.system(size: 30)).foregroundColor(.gray); Text("Нет скриншота").font(.system(size: 12)).foregroundColor(.gray) }
                }
            }.padding(.top, 4)
        }.padding(18).background(.ultraThinMaterial).environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1)).padding(.horizontal, 20)
    }
}

struct SystemInfoView: View {
    @State private var info = MemoryStats.getDeviceInfo()
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                infoSection(title: "Устройство", items: [("Модель (ID)", info.modelIdentifier, "iphone"), ("Система", "\(info.systemName) \(info.systemVersion)", "gear"), ("Время работы", info.uptime, "clock"), ("Заряд батареи", info.batteryLevel, "battery.75")])
                infoSection(title: "Память и процессор", items: [("Всего ОЗУ", info.totalRAM, "memorychip"), ("Ядер процессора", "\(info.processorCount)", "cpu"), ("Всего памяти", info.totalStorage, "internaldrive"), ("Свободно на диске", info.freeStorage, "externaldrive")])
            }.padding(20)
        }.onAppear { info = MemoryStats.getDeviceInfo() }
    }
    private func infoSection(title: String, items: [(String, String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.system(size: 14, weight: .semibold)).foregroundColor(.gray).padding(.leading, 4)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    HStack(spacing: 12) {
                        Image(systemName: item.2).font(.system(size: 16)).foregroundColor(.blue).frame(width: 24)
                        Text(item.0).font(.system(size: 15)).foregroundColor(.white)
                        Spacer()
                        Text(item.1).font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundColor(.gray)
                    }.padding(.vertical, 14).padding(.horizontal, 16)
                    if index < items.count - 1 { Divider().background(Color.white.opacity(0.1)).padding(.leading, 52) }
                }
            }.background(.ultraThinMaterial).environment(\.colorScheme, .dark).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
        }
    }
}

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
            Image(imageName).resizable().scaledToFit().scaleEffect(scale).offset(offset)
                .gesture(MagnificationGesture().onChanged { value in let delta = value / lastScale; lastScale = value; scale *= delta }.onEnded { _ in lastScale = 1.0; if scale < 1.0 { withAnimation { scale = 1.0; offset = .zero; lastOffset = .zero } } })
                .simultaneousGesture(DragGesture().onChanged { value in if scale > 1.0 { offset = CGSize(width: lastOffset.width + value.translation.width, height: lastOffset.height + value.translation.height) } }.onEnded { _ in lastOffset = offset })
                .onTapGesture(count: 2) { withAnimation { scale = 1.0; offset = .zero; lastOffset = .zero } }
            VStack {
                HStack { Spacer(); Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 32)).foregroundColor(.white.opacity(0.8)).padding() } }
                Spacer()
            }
        }
    }
}
