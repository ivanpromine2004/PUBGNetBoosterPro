import SwiftUI
import UIKit

enum AppTab: String, CaseIterable, Identifiable {
    case ram = "RAM"
    case systemInfo = "System Info"
    case pubg = "PUBG"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ram: return "Memory"
        case .systemInfo: return "System Info"
        case .pubg: return "PUBG Optimization"
        }
    }

    var icon: String {
        switch self {
        case .ram: return "memorychip"
        case .systemInfo: return "cpu"
        case .pubg: return "gamecontroller.fill"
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
                case .pubg:
                    PUBGView()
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
                    selectedTab = (selectedTab == .ram) ? .pubg : .ram
                }
            } label: {
                Image(systemName: selectedTab == .ram ? "gamecontroller.fill" : "memorychip")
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

// Вспомогательная структура для полноэкранного просмотра картинок
struct ImageItem: Identifiable {
    let id = UUID()
    let name: String
}

// MARK: - Вкладка 3: PUBG Optimization
struct PUBGView: View {
    private let cardColor = Color(red: 0.08, green: 0.09, blue: 0.12)
    
    // Состояние для открытия картинки на весь экран
    @State private var selectedImage: ImageItem? = nil
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                
                // Введение
                VStack(alignment: .leading, spacing: 8) {
                    Text("Настройки в PUBG Mobile")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                    
                    Text("Эти настройки снизят нагрузку на телефон, улучшат сеть и помогут избавиться от фризов.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 10)

                // Шаг 1
                stepCard(
                    stepNumber: "1",
                    title: "Перспектива и прочее",
                    description: "Отключите «Важные моменты» и «Повтор проигрыша» (ОТКЛ). Это отключит фоновую запись видео и снимет нагрузку с процессора.",
                    imageName: "pubg_step1"
                )

                // Шаг 2
                stepCard(
                    stepNumber: "2",
                    title: "Настройки сети",
                    description: "Включите «Умную оптимизацию сети» и «Оптимизацию сети для защиты от потери пакетов» (ВКЛ). Это поможет снизить пинг и избежать лагов.",
                    imageName: "pubg_step2"
                )

                // Шаг 3
                stepCard(
                    stepNumber: "3",
                    title: "Звуковые эффекты",
                    description: "В настройках «Поддержка и бой» отключите «Звуковые эффекты выстрелов в голову», «в корпус» и «вырубания/уничтожения» (ОТКЛ). Это разгрузит аудиодвижок.",
                    imageName: "pubg_step3"
                )

                // Шаг 4
                stepCard(
                    stepNumber: "4",
                    title: "Сброс сессии",
                    description: "Выйдите из аккаунта и зайдите снова. Это очистит кэш подключения к серверам и может исправить проблемы с пингом.",
                    imageName: "pubg_step4"
                )

                // Шаг 5
                stepCard(
                    stepNumber: "5",
                    title: "Восстановление ресурсов",
                    description: "Зайдите в меню «Восстановление» (гаечный ключ). Выберите «Обычное исправление» и галочку «Восстановление ресурсов», затем нажмите ОК.",
                    imageName: "pubg_step5"
                )

                // Шаг 6 (Системный)
                stepCard(
                    stepNumber: "6",
                    title: "Отключите обновление контента",
                    description: "Настройки iOS → Основные → Обновление контента → Выкл. Это запретит другим приложениям работать в фоне.",
                    imageName: "pubg_step6"
                )

                // Шаг 7 (Системный)
                stepCard(
                    stepNumber: "7",
                    title: "Уменьшение движения",
                    description: "Настройки iOS → Универсальный доступ → Движение → Уменьшение движения (Вкл). Отключает тяжелые анимации системы.",
                    imageName: "pubg_step7"
                )

                // Совет
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: "lightbulb.fill")
                            .foregroundColor(.yellow)
                        Text("Секретный совет")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                    }
                    
                    Text("Используйте функцию «Guided Access» (Гид-доступ). Зайдите в Настройки → Универсальный доступ → Гид-доступ. Запустите PUBG и нажмите 3 раза на боковую кнопку. Телефон заблокируется в игре, и никакие уведомления не будут мешать.")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .lineSpacing(3)
                }
                .padding(18)
                .background(Color(red: 0.18, green: 0.56, blue: 0.98).opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.horizontal, 20)

                Spacer().frame(height: 20)
            }
        }
        // Открытие картинки на весь экран
        .fullScreenCover(item: $selectedImage) { item in
            FullScreenImageView(imageName: item.name)
        }
    }

    // Карточка шага (с возможностью нажать на картинку)
    private func stepCard(stepNumber: String, title: String, description: String, imageName: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                // Кружок с цифрой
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
                        .fixedSize(horizontal: false, vertical: true) // Защита от обрезки текста
                }
            }
            
            // Блок для картинки
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.3))
                    .frame(maxWidth: .infinity, minHeight: 180, maxHeight: 180) // Жесткие рамки
                
                if UIImage(named: imageName) != nil {
                    Image(imageName)
                        .resizable()
                        .scaledToFit() // Картинка видна целиком
                        .frame(maxWidth: .infinity, maxHeight: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white.opacity(0.1), lineWidth: 1)
                        )
                        // Иконка "Лупа" в углу, показывающая что картинку можно нажать
                        .overlay(
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .padding(8)
                                .background(Color.black.opacity(0.6))
                                .clipShape(Circle())
                                .padding(8),
                            alignment: .bottomTrailing
                        )
                        .onTapGesture {
                            // Открываем на весь экран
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
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 20)
    }
}

// MARK: - Полноэкранный просмотр с зумом
struct FullScreenImageView: View {
    let imageName: String
    @Environment(\.dismiss) var dismiss
    
    // Состояния для жестов зума и перетаскивания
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
                // Жест "щипок" (зум)
                .gesture(
                    MagnificationGesture()
                        .onChanged { value in
                            let delta = value / lastScale
                            lastScale = value
                            scale *= delta
                        }
                        .onEnded { _ in
                            lastScale = 1.0
                            // Защита от слишком сильного уменьшения
                            if scale < 1.0 {
                                withAnimation { scale = 1.0; offset = .zero; lastOffset = .zero }
                            }
                        }
                )
                // Жест перетаскивания (когда приблизили)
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
                // Двойной тап для сброса зума
                .onTapGesture(count: 2) {
                    withAnimation {
                        scale = 1.0
                        offset = .zero
                        lastOffset = .zero
                    }
                }
            
            // Кнопка закрытия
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
                
                // Подсказка внизу
                Text("Двумя пальцами для зума. Двойной тап для сброса.")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.5))
                    .padding(.bottom, 20)
            }
        }
    }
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
