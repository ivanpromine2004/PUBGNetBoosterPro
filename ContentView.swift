import SwiftUI
import UIKit
import WebKit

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
                Image(systemName: "lock.shield.fill").font(.system(size: 80)).foregroundStyle(LinearGradient(colors: [.cyan, .blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)).shadow(color: .blue.opacity(0.5), radius: 20)
                Text("Требуется активация").font(.system(size: 26, weight: .bold)).foregroundColor(.white)
                Text("Введите ключ, который вы получили после покупки. Он привяжется только к этому устройству.").font(.system(size: 15)).foregroundColor(.gray).multilineTextAlignment(.center).padding(.horizontal, 30).lineSpacing(3)
                TextField("XXXX-XXXX-XXXX", text: $licenseKey).textFieldStyle(PlainTextFieldStyle()).padding().background(.ultraThinMaterial).environment(\.colorScheme, .dark).cornerRadius(16).foregroundColor(.white).textInputAutocapitalization(.characters).disableAutocorrection(true).overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.2), lineWidth: 1)).padding(.horizontal, 30)
                Button { activateLicense() } label: {
                    HStack { if isLoading { ProgressView().tint(.white) } else { Text("Активировать").font(.system(size: 18, weight: .bold)) } }.foregroundColor(.white).frame(maxWidth: .infinity).frame(height: 60).background(LinearGradient(colors: [Color.blue, Color.purple], startPoint: .topLeading, endPoint: .bottomTrailing)).clipShape(Capsule()).shadow(color: .blue.opacity(0.4), radius: 15, x: 0, y: 8)
                }.disabled(isLoading).padding(.horizontal, 30)
                Spacer()
                VStack(alignment: .leading, spacing: 10) {
                    Text("Ваш Device ID (HWID)").font(.system(size: 13, weight: .bold)).foregroundColor(.gray)
                    HStack {
                        Text(deviceID).font(.system(size: 12, design: .monospaced)).foregroundColor(.white).lineLimit(1)
                        Spacer()
                        Button { UIPasteboard.general.string = deviceID; isCopied = true; DispatchQueue.main.asyncAfter(deadline: .now() + 2) { isCopied = false } } label: { Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc").foregroundColor(.cyan) }
                    }.padding(16).background(.ultraThinMaterial).environment(\.colorScheme, .dark).clipShape(RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1))
                }.padding(.horizontal, 30).padding(.bottom, 30)
            }
        }.preferredColorScheme(.dark).alert("Ошибка активации", isPresented: $showError) { Button("OK", role: .cancel) { } } message: { Text(errorMessage) }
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

    var body: some View {
        ZStack(alignment: .leading) {
            LiquidBackground()
            VStack(spacing: 0) {
                topNavigationBar
                switch selectedTab {
                case .ram: RAMView()
                case .net: NetworkTestView()
                case .pubg: PUBGView()
                case .optimization: IOSOptimizationView()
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
                Image(systemName: "line.3.horizontal").font(.system(size: 22, weight: .semibold)).foregroundColor(.white).frame(width: 44, height: 44).background(.ultraThinMaterial).clipShape(Circle()).overlay(Circle().stroke(Color.white.opacity(0.1), lineWidth: 1))
            }
            Spacer()
            Text(selectedTab.title).font(.system(size: 22, weight: .bold)).foregroundColor(.white).shadow(color: .black.opacity(0.3), radius: 5)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }.padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 10)
    }

    private var sideMenu: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                Image(systemName: "memorychip.fill").font(.system(size: 28)).foregroundStyle(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                Text("MemoryCleaner").font(.system(size: 20, weight: .bold)).foregroundColor(.white)
            }.padding(.top, 60).padding(.horizontal, 20)

            Divider().background(Color.white.opacity(0.1))

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(AppTab.allCases) { tab in
                        Button { withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { selectedTab = tab; isMenuOpen = false } } label: {
                            HStack(spacing: 16) {
                                Image(systemName: tab.icon).font(.system(size: 20, weight: .medium)).frame(width: 24)
                                Text(tab.rawValue).font(.system(size: 17, weight: .semibold))
                                Spacer()
                            }.foregroundColor(selectedTab == tab ? .white : .gray).padding(.vertical, 16).padding(.horizontal, 20).background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(selectedTab == tab ? Color.blue.opacity(0.3) : Color.clear)).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(selectedTab == tab ? Color.blue.opacity(0.5) : Color.clear, lineWidth: 1))
                        }
                    }
                }.padding(.horizontal, 12)
            }
            Spacer()
            Text("v2.8").font(.caption).foregroundColor(.gray.opacity(0.6)).padding(.horizontal, 20).padding(.bottom, 30)
        }.frame(width: 280).background(.ultraThinMaterial).environment(\.colorScheme, .dark).overlay(Rectangle().fill(Color.white.opacity(0.1)).frame(width: 1), alignment: .trailing).ignoresSafeArea()
    }
}

// MARK: - Вкладки
enum AppTab: String, CaseIterable, Identifiable {
    case ram = "RAM"
    case net = "Net"
    case pubg = "PUBG"
    case optimization = "Optimization"
    case info = "Info"
    case config = "Config"
    case adapter = "Adapter"
    
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ram: return "Memory"
        case .net: return "Network"
        case .pubg: return "PUBG"
        case .optimization: return "iOS Optimization"
        case .info: return "System Info"
        case .config: return "Config"
        case .adapter: return "Wi-Fi Setup"
        }
    }
    var icon: String {
        switch self {
        case .ram: return "memorychip"
        case .net: return "antenna.radiowaves.left.and.right"
        case .pubg: return "gamecontroller.fill"
        case .optimization: return "wand.and.stars"
        case .info: return "info.circle.fill"
        case .config: return "doc.badge.gearshape"
        case .adapter: return "wifi.router.fill"
        }
    }
}

struct ImageItem: Identifiable { let id = UUID(); let name: String }

// MARK: - НОВАЯ ВКЛАДКА: Optimization iOS
struct OptimizationStep: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let path: String
}

struct IOSOptimizationView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Заголовок
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 30))
                            .foregroundStyle(LinearGradient(colors: [.purple, .pink], startPoint: .topLeading, endPoint: .bottomTrailing))
                        Text("Полная оптимизация iOS")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.white)
                    }
                    Text("Выключи всё лишнее — система будет тратить меньше энергии, а FPS в играх станет стабильнее. Пройдись по всем шагам один раз.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .lineSpacing(3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
                .padding(.horizontal, 20)
                
                // 1. Siri
                optimizationCategory(
                    title: "Siri и ИИ",
                    subtitle: "Полностью отключи голосового помощника",
                    icon: "waveform",
                    color: .purple,
                    steps: [
                        OptimizationStep(icon: "mic.slash.fill", title: "Выключить Siri", path: "Настройки → Siri и поиск → Переключатель сверху → Выкл"),
                        OptimizationStep(icon: "ear.fill", title: "«Привет, Siri»", path: "Настройки → Siri и поиск → Слушать «Привет, Сири» → Выкл"),
                        OptimizationStep(icon: "magnifyingglass", title: "Предложения Siri в поиске", path: "Настройки → Siri и поиск → Предложения Siri → Выкл"),
                        OptimizationStep(icon: "lock.slash.fill", title: "Предложения на экране блокировки", path: "Настройки → Siri и поиск → Предложения Siri → Выкл"),
                        OptimizationStep(icon: "brain.head.profile", title: "Улучшение Siri и диктовки", path: "Настройки → Конфиденциальность → Аналитика и улучшения → Улучшение Siri → Выкл"),
                    ]
                )
                
                // 2. Аналитика
                optimizationCategory(
                    title: "Аналитика и Приватность",
                    subtitle: "Запрети Apple отправлять данные с твоего телефона",
                    icon: "chart.bar.xaxis",
                    color: .blue,
                    steps: [
                        OptimizationStep(icon: "chart.line.uptrend.xyaxis", title: "Аналитика iPhone", path: "Настройки → Конфиденциальность → Аналитика и улучшения → Поделиться аналитикой iPhone → Выкл"),
                        OptimizationStep(icon: "icloud.slash", title: "Аналитика iCloud", path: "Настройки → Конфиденциальность → Аналитика и улучшения → Поделиться аналитикой iCloud → Выкл"),
                        OptimizationStep(icon: "app.badge", title: "Аналитика приложений", path: "Настройки → Конфиденциальность → Аналитика и улучшения → Поделиться аналитикой приложений → Выкл"),
                        OptimizationStep(icon: "megaphone.slash.fill", title: "Индивидуальные объявления", path: "Настройки → Конфиденциальность → Реклама → Индивидуальные объявления → Выкл"),
                        OptimizationStep(icon: "hand.raised.fill", title: "Запретить отслеживание", path: "Настройки → Конфиденциальность → Отслеживание → Разрешить запросы → Выкл"),
                    ]
                )
                
                // 3. Фоновая активность
                optimizationCategory(
                    title: "Фоновая активность",
                    subtitle: "Приложения перестанут просыпаться в фоне",
                    icon: "pause.circle.fill",
                    color: .orange,
                    steps: [
                        OptimizationStep(icon: "arrow.triangle.2.circlepath", title: "Обновление контента", path: "Настройки → Основные → Обновление контента → Выкл (самый верхний переключатель)"),
                        OptimizationStep(icon: "location.slash.fill", title: "Геолокация приложений", path: "Настройки → Конфиденциальность → Службы геолокации → каждое приложение → «Никогда» или «При использовании»"),
                        OptimizationStep(icon: "gear.badge", title: "Системные службы геолокации", path: "Настройки → Конфиденциальность → Службы геолокации → Системные службы → отключи: Аналитика iPhone, Маршруты и движение, Популярное рядом, Предложения и поиск"),
                        OptimizationStep(icon: "bell.slash.fill", title: "Лишние уведомления", path: "Настройки → Уведомления → отключи всё, что не нужно (каждое уведомление будит процесс)"),
                    ]
                )
                
                // 4. Интерфейс
                optimizationCategory(
                    title: "Интерфейс и Анимации",
                    subtitle: "Меньше графики — больше FPS в игре",
                    icon: "sparkles",
                    color: .pink,
                    steps: [
                        OptimizationStep(icon: "figure.walk", title: "Уменьшение движения", path: "Настройки → Универсальный доступ → Движение → Уменьшение движения → Вкл"),
                        OptimizationStep(icon: "rectangle.on.rectangle.slash", title: "Уменьшение прозрачности", path: "Настройки → Универсальный доступ → Уменьшение прозрачности → Вкл"),
                        OptimizationStep(icon: "circle.dashed", title: "Уменьшение точки", path: "Настройки → Универсальный доступ → Уменьшение точки → Вкл"),
                        OptimizationStep(icon: "arrow.left.arrow.right", title: "Перекрёстный наплыв", path: "Настройки → Универсальный доступ → Движение → Предпочитать перекрёстный наплыв → Вкл"),
                    ]
                )
                
                // 5. Сеть
                optimizationCategory(
                    title: "Сеть и Wi-Fi",
                    subtitle: "Стабильный пинг без сюрпризов",
                    icon: "wifi.exclamationmark",
                    color: .cyan,
                    steps: [
                        OptimizationStep(icon: "wifi.slash", title: "Wi-Fi Assist (убийца пинга!)", path: "Настройки → Сотовая связь → Wi-Fi Assist → Выкл. Телефон перестанет переключаться на LTE, когда Wi-Fi моргнёт"),
                        OptimizationStep(icon: "lock.slash", title: "Частный адрес Wi-Fi", path: "Настройки → Wi-Fi → ⓘ рядом с твоей сетью → Частный адрес Wi-Fi → Выкл. Роутер выдаст максимальный приоритет"),
                        OptimizationStep(icon: "antenna.radiowaves.left.and.right.slash", title: "5G Auto → LTE", path: "Настройки → Сотовая связь → Параметры данных → Голос и данные → LTE. Стабильнее и меньше расход батареи"),
                    ]
                )
                
                // 6. Обновления
                optimizationCategory(
                    title: "Обновления",
                    subtitle: "Никаких фоновых загрузок гигабайтов",
                    icon: "arrow.down.circle",
                    color: .green,
                    steps: [
                        OptimizationStep(icon: "gearshape.2.fill", title: "Автообновление iOS", path: "Настройки → Основные → Обновление ПО → Автообновление → Выкл"),
                        OptimizationStep(icon: "app.badge", title: "Автообновление приложений", path: "Настройки → App Store → Автообновление приложений → Выкл"),
                        OptimizationStep(icon: "cellularbars", title: "Автозагрузки в сотовой сети", path: "Настройки → App Store → Автозагрузки → Сотовая сеть → Выкл"),
                    ]
                )
                
                Spacer().frame(height: 20)
            }
        }
    }
    
    private func optimizationCategory(title: String, subtitle: String, icon: String, color: Color, steps: [OptimizationStep]) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // Заголовок категории
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.2))
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(color)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                        .lineLimit(2)
                }
                Spacer()
            }
            
            Divider().background(Color.white.opacity(0.1))
            
            // Список шагов
            VStack(spacing: 14) {
                ForEach(steps) { step in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: step.icon)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(color)
                            .frame(width: 24, height: 24)
                            .padding(.top, 2)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(step.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                            Text(step.path)
                                .font(.system(size: 13))
                                .foregroundColor(.gray)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                    }
                }
            }
        }
        .padding(20)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(color.opacity(0.25), lineWidth: 1)
        )
        .padding(.horizontal, 20)
    }
}

// MARK: - Adapter
struct AdapterView: View {
    @State private var selectedImage: ImageItem? = nil
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                adapterStepCard(step: "1", title: "Вход в роутер", description: "Откройте Safari и введите в адресную строку 192.168.0.1. Введите логин и пароль (обычно указаны на наклейке снизу роутера).", imageName: "adapter_step1")
                adapterStepCard(step: "2", title: "Меню WLAN", description: "После входа в панель управления, ищем вкладку WLAN (или Wi-Fi) и переходим в неё.", imageName: "adapter_step2")
                adapterStepCard(step: "3", title: "Wi-Fi 5 ГГц", description: "Ищем пункт Wi-Fi 5 ГГц. Ставим страну США (если есть такой параметр), мощность передатчика 100%, канал — Авто.", imageName: "adapter_step3")
                adapterStepCard(step: "4", title: "Расширенные настройки", description: "Заходим в Расширенные настройки. Включаем: Агрегацию, Короткий защитный интервал, TX beamforming, MU MIMO, Multicast в Unicast, Поддержка WMM. Изоляция клиентов — Отключено.", imageName: "adapter_step4")
                adapterStepCard(step: "5", title: "Гостевые сети", description: "Если есть Гостевые сети, создаем новую. Стандарт: самый последний (5 GHz A+N+AC). Скорость: Авто. Трансляция SSID: Включено. Макс. клиентов: 1. Ограничение скорости: зайдите в спидтест, полученную скорость разделите на 8 и переведите в kbps. Если нет 5 ГГц — то же самое с 2.4 ГГц.", imageName: "adapter_step5")
                adapterStepCard(step: "6", title: "Настройки DHCP", description: "В левом меню переходим в раздел Сервис -> DHCP. Внизу нажимаем кнопку «На основе MAC-АДРЕС».", imageName: "adapter_step6")
                adapterStepCard(step: "7", title: "Привязка MAC и IP", description: "В открывшемся окне вводим MAC-адрес телефона и назначенный ему IP-адрес.", imageName: "adapter_step7")
                adapterStepCard(step: "8", title: "Настройки iPhone", description: "На iPhone заходим в Настройки -> Wi-Fi.", imageName: "adapter_step8")
                adapterStepCard(step: "9", title: "Свойства сети", description: "Нажимаем на синюю иконку с восклицательным знаком (i) рядом с вашей сетью.", imageName: "adapter_step9")
                adapterStepCard(step: "10", title: "IP и MAC адрес", description: "В подразделе IPv4 смотрим и копируем IP-адрес. Вставляем его в роутер (Шаг 7). ВАЖНО: на этой же странице найдите «Частный адрес Wi-Fi» и поставьте «Выключено».", imageName: "adapter_step10")
                adapterStepCard(step: "11", title: "Как узнать MAC", description: "Переходим обратно в 192.168.0.1 -> Гостевые сети -> жмем «Show» (Показать клиентов). Там будет MAC-адрес вашего телефона.", imageName: "adapter_step11")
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
                    Image(imageName).resizable().interpolation(.high).antialiased(true).scaledToFit().frame(maxWidth: .infinity, maxHeight: 350).clipShape(RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.2), lineWidth: 1)).onTapGesture { selectedImage = ImageItem(name: imageName) }
                } else {
                    VStack(spacing: 8) { Image(systemName: "photo").font(.system(size: 30)).foregroundColor(.gray); Text("Добавьте: \(imageName)").font(.system(size: 12)).foregroundColor(.gray) }
                }
            }.padding(.top, 4)
        }.padding(18).background(.ultraThinMaterial).environment(\.colorScheme, .dark).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1)).padding(.horizontal, 20)
    }
}

// MARK: - Config
struct ConfigView: View {
    private let profileURLString = "https://cdn.jsdelivr.net/gh/ivanpromine2004/PUBGNetBoosterPro@main/1ms.mobileconfig?v=3"

    var body: some View {
        VStack(spacing: 20) {
            Spacer().frame(height: 10)
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Image(systemName: "doc.badge.gearshape").font(.system(size: 40)).foregroundStyle(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Spacer()
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Configuration Profile").font(.system(size: 22, weight: .bold)).foregroundColor(.white)
                    Text("Max Boost 1ms Optimization").font(.system(size: 15, weight: .medium)).foregroundColor(.gray)
                }
                Button {
                    guard let url = URL(string: profileURLString) else { return }
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                } label: {
                    Text("Download Profile").font(.system(size: 18, weight: .bold)).foregroundColor(.white).frame(maxWidth: .infinity).frame(height: 55).background(LinearGradient(colors: [Color.blue, Color.purple], startPoint: .leading, endPoint: .trailing)).clipShape(Capsule()).shadow(color: .blue.opacity(0.4), radius: 10, x: 0, y: 5)
                }.padding(.top, 10)
                Text("After downloading, open the file in the Files app to install the profile.").font(.system(size: 12)).foregroundColor(.gray).lineSpacing(3)
            }.padding(24).background(.ultraThinMaterial).environment(\.colorScheme, .dark).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.white.opacity(0.15), lineWidth: 1)).padding(.horizontal, 20)
            Spacer()
        }
    }
}

// MARK: - RAM (метод CPU-X)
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
                Circle().trim(from: 0, to: snap.progress).stroke(AngularGradient(gradient: Gradient(colors: [.cyan, .blue, .purple, .cyan]), center: .center, startAngle: .degrees(-90), endAngle: .degrees(270)), style: StrokeStyle(lineWidth: 24, lineCap: .round)).frame(width: 240, height: 240).rotationEffect(.degrees(-90)).animation(.easeInOut(duration: 0.8), value: snap.progress).shadow(color: .blue.opacity(0.6), radius: 15, x: 0, y: 0)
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
                    Text(isCleaning ? "Очистка..." : "Очистить ОЗУ").font(.system(size: 18, weight: .semibold))
                }.foregroundColor(.white).frame(maxWidth: .infinity).frame(height: 60).background(LinearGradient(colors: [Color.blue, Color.purple], startPoint: .leading, endPoint: .trailing)).clipShape(Capsule()).shadow(color: .blue.opacity(0.4), radius: 15, x: 0, y: 8)
            }.disabled(isCleaning).padding(.horizontal, 20)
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
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 18).padding(.horizontal, 16).background(.ultraThinMaterial).environment(\.colorScheme, .dark).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
    }

    private func cleanMemory() {
        isCleaning = true
        withAnimation { statusBanner = nil }
        DispatchQueue.global(qos: .userInitiated).async {
            autoreleasepool {
                var memoryHog: [UnsafeMutableRawPointer] = []
                let chunkSize = 15 * 1024 * 1024
                for _ in 0..<12 {
                    if let ptr = malloc(chunkSize) {
                        memset(ptr, 0xAA, chunkSize)
                        memoryHog.append(ptr)
                    }
                    Thread.sleep(forTimeInterval: 0.03)
                }
                Thread.sleep(forTimeInterval: 0.5)
                for ptr in memoryHog { free(ptr) }
                memoryHog.removeAll()
            }
            URLCache.shared.removeAllCachedResponses()
            DispatchQueue.main.async {
                let dataStore = WKWebsiteDataStore.default()
                let dataTypes = WKWebsiteDataStore.allWebsiteDataTypes()
                dataStore.removeData(ofTypes: dataTypes, modifiedSince: Date.distantPast) {
                    DispatchQueue.main.async {
                        withAnimation { snap = MemoryStats.snapshot(); isCleaning = false; statusBanner = "ОЗУ и кэши очищены" }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { withAnimation { statusBanner = nil } }
                    }
                }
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
                        }.foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 16).background(LinearGradient(colors: [.blue, .purple], startPoint: .leading, endPoint: .trailing)).clipShape(Capsule())
                    }.disabled(isTesting)
                }.padding(28).background(.ultraThinMaterial).environment(\.colorScheme, .dark).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1)).padding(.horizontal, 20)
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
                    Image(imageName).resizable().interpolation(.high).antialiased(true).scaledToFit().frame(maxWidth: .infinity, maxHeight: 350).clipShape(RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.2), lineWidth: 1)).onTapGesture { selectedImage = ImageItem(name: imageName) }
                } else {
                    VStack(spacing: 8) { Image(systemName: "photo").font(.system(size: 30)).foregroundColor(.gray); Text("Нет скриншота").font(.system(size: 12)).foregroundColor(.gray) }
                }
            }.padding(.top, 4)
        }.padding(20).background(.ultraThinMaterial).environment(\.colorScheme, .dark).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1)).padding(.horizontal, 20)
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
            }.background(.ultraThinMaterial).environment(\.colorScheme, .dark).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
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
            Image(imageName).resizable().interpolation(.high).antialiased(true).scaledToFit().scaleEffect(scale).offset(offset)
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
