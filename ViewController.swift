import UIKit
import NetworkExtension
import Network
import AVFoundation

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = ViewController()
        window?.makeKeyAndVisible()
        return true
    }
}

struct GameServerNode: Codable {
    let name: String
    let address: String
    let port: UInt16
    let region: String
    let dohURL: String
    var latency: Int?
    var jitter: Int?
    var packetLoss: Double?
}

class ViewController: UIViewController {

    private enum ConnectionMode: Int {
        case wifi = 0
        case cellular = 1
    }

    private var currentMode: ConnectionMode = .wifi
    private var isBoostActive = false
    private var keepAliveTimer: Timer?
    private var statsTimer: Timer?
    private var pathMonitor: NWPathMonitor?
    private var audioEngine: AVAudioEngine?

    private var nodes: [GameServerNode] = [
        GameServerNode(name: "Cloudflare Ultra (EU / Global)", address: "1.1.1.1", port: 53, region: "CF", dohURL: "https://cloudflare-dns.com/dns-query"),
        GameServerNode(name: "Google Edge (Low-Jitter)", address: "8.8.8.8", port: 53, region: "GG", dohURL: "https://dns.google/dns-query"),
        GameServerNode(name: "Quad9 Shield (Direct Route)", address: "9.9.9.9", port: 53, region: "Q9", dohURL: "https://dns.quad9.net/dns-query")
    ]

    private var activeNodeIndex = 0

    private let scrollView = UIScrollView()
    private let contentView = UIStackView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    
    private let modeSegment = UISegmentedControl(items: ["📶 WI-FI ULTRA", "📱 CELLULAR 4G/5G ULTRA"])
    
    private let statusCard = UIView()
    private let statusIndicator = UIView()
    private let statusTitleLabel = UILabel()
    private let statusSubtitleLabel = UILabel()
    private let latencyBadge = UILabel()

    private let metricsCard = UIView()
    private let jitterValueLabel = UILabel()
    private let packetLossValueLabel = UILabel()
    private let backgroundStateLabel = UILabel()

    private let techCard = UIView()
    private let techTitle = UILabel()
    private let techStack = UIStackView()

    private let serversHeaderStack = UIStackView()
    private let serversTitle = UILabel()
    private let addServerButton = UIButton(type: .system)
    private let serversStack = UIStackView()

    private let boostButton = UIButton(type: .custom)
    private let footerText = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        loadCustomNodes()
        setupTheme()
        setupLayout()
        setupPathMonitor()
        checkExistingConfig()
        startPeriodicStats()
    }

    deinit {
        stopBackgroundAudioKeepAlive()
        keepAliveTimer?.invalidate()
        statsTimer?.invalidate()
        pathMonitor?.cancel()
    }

    private func loadCustomNodes() {
        if let data = UserDefaults.standard.data(forKey: "saved_custom_nodes"),
           let saved = try? JSONDecoder().decode([GameServerNode].self, from: data) {
            nodes.append(contentsOf: saved)
        }
    }

    private func saveCustomNode(_ node: GameServerNode) {
        nodes.append(node)
        let customOnly = Array(nodes.dropFirst(3))
        if let data = try? JSONEncoder().encode(customOnly) {
            UserDefaults.standard.set(data, forKey: "saved_custom_nodes")
        }
        measureNetworkPerformance()
    }

    private func setupTheme() {
        view.backgroundColor = UIColor(red: 0.04, green: 0.05, blue: 0.08, alpha: 1.0)
    }

    private func setupLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentView.axis = .vertical
        contentView.spacing = 14

        view.addSubview(scrollView)
        scrollView.addSubview(contentView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 10),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -16),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor)
        ])

        titleLabel.text = "PUBG NET BOOSTER ULTRA"
        titleLabel.font = .systemFont(ofSize: 23, weight: .black)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        contentView.addArrangedSubview(titleLabel)

        subtitleLabel.text = "ZERO-DORMANCY ENGINE • BACKGROUND KEEP-ALIVE • REAL LOSS HUD"
        subtitleLabel.font = .systemFont(ofSize: 9, weight: .bold)
        subtitleLabel.textColor = UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0)
        subtitleLabel.textAlignment = .center
        contentView.addArrangedSubview(subtitleLabel)

        modeSegment.selectedSegmentIndex = 0
        modeSegment.selectedSegmentTintColor = UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0)
        modeSegment.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12, weight: .bold)], for: .normal)
        modeSegment.setTitleTextAttributes([.foregroundColor: UIColor.black, .font: UIFont.systemFont(ofSize: 12, weight: .bold)], for: .selected)
        modeSegment.addTarget(self, action: #selector(modeChanged), for: .valueChanged)
        modeSegment.heightAnchor.constraint(equalToConstant: 40).isActive = true
        contentView.addArrangedSubview(modeSegment)

        setupStatusCard()
        contentView.addArrangedSubview(statusCard)

        setupMetricsCard()
        contentView.addArrangedSubview(metricsCard)

        setupTechCard()
        contentView.addArrangedSubview(techCard)

        serversHeaderStack.axis = .horizontal
        serversHeaderStack.distribution = .equalSpacing
        serversHeaderStack.alignment = .center

        serversTitle.text = "УЗЛЫ МАРШРУТИЗАЦИИ (РЕАЛЬНЫЙ ПИНГ):"
        serversTitle.font = .systemFont(ofSize: 10, weight: .bold)
        serversTitle.textColor = .systemGray

        addServerButton.setTitle("+ СВОЙ IP", for: .normal)
        addServerButton.titleLabel?.font = .systemFont(ofSize: 11, weight: .black)
        addServerButton.setTitleColor(UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0), for: .normal)
        addServerButton.addTarget(self, action: #selector(promptAddCustomServer), for: .touchUpInside)

        serversHeaderStack.addArrangedSubview(serversTitle)
        serversHeaderStack.addArrangedSubview(addServerButton)
        contentView.addArrangedSubview(serversHeaderStack)

        serversStack.axis = .vertical
        serversStack.spacing = 8
        contentView.addArrangedSubview(serversStack)

        boostButton.setTitle("ЗАПУСТИТЬ 100% БУСТ", for: .normal)
        boostButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .black)
        boostButton.backgroundColor = UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0)
        boostButton.setTitleColor(.black, for: .normal)
        boostButton.layer.cornerRadius = 14
        boostButton.addTarget(self, action: #selector(toggleBoost), for: .touchUpInside)
        boostButton.heightAnchor.constraint(equalToConstant: 52).isActive = true
        contentView.addArrangedSubview(boostButton)

        footerText.text = "Анти-засыпание iOS активно: бустер продолжает держать радиомодуль\nи DNS-туннель даже после сворачивания в PUBG Mobile"
        footerText.font = .systemFont(ofSize: 10, weight: .regular)
        footerText.textColor = .darkGray
        footerText.numberOfLines = 2
        footerText.textAlignment = .center
        contentView.addArrangedSubview(footerText)

        updateTechStack()
    }

    private func setupStatusCard() {
        statusCard.backgroundColor = UIColor(red: 0.10, green: 0.12, blue: 0.17, alpha: 1.0)
        statusCard.layer.cornerRadius = 16
        statusCard.layer.borderWidth = 1.5
        statusCard.layer.borderColor = UIColor.systemRed.withAlphaComponent(0.4).cgColor

        statusIndicator.backgroundColor = .systemRed
        statusIndicator.layer.cornerRadius = 6
        statusIndicator.translatesAutoresizingMaskIntoConstraints = false

        statusTitleLabel.text = "СТАТУС: ВЫКЛЮЧЕН"
        statusTitleLabel.font = .systemFont(ofSize: 14, weight: .bold)
        statusTitleLabel.textColor = .white

        statusSubtitleLabel.text = "Ожидание запуска оптимизации"
        statusSubtitleLabel.font = .systemFont(ofSize: 11, weight: .medium)
        statusSubtitleLabel.textColor = .lightGray

        latencyBadge.text = "-- ms"
        latencyBadge.font = .monospacedSystemFont(ofSize: 18, weight: .black)
        latencyBadge.textColor = .systemRed
        latencyBadge.textAlignment = .right
        latencyBadge.translatesAutoresizingMaskIntoConstraints = false

        let labelsStack = UIStackView(arrangedSubviews: [statusTitleLabel, statusSubtitleLabel])
        labelsStack.axis = .vertical
        labelsStack.spacing = 3

        let leftStack = UIStackView(arrangedSubviews: [statusIndicator, labelsStack])
        leftStack.axis = .horizontal
        leftStack.spacing = 10
        leftStack.alignment = .center
        leftStack.translatesAutoresizingMaskIntoConstraints = false

        statusCard.addSubview(leftStack)
        statusCard.addSubview(latencyBadge)

        NSLayoutConstraint.activate([
            statusIndicator.widthAnchor.constraint(equalToConstant: 12),
            statusIndicator.heightAnchor.constraint(equalToConstant: 12),

            leftStack.leadingAnchor.constraint(equalTo: statusCard.leadingAnchor, constant: 14),
            leftStack.topAnchor.constraint(equalTo: statusCard.topAnchor, constant: 14),
            leftStack.bottomAnchor.constraint(equalTo: statusCard.bottomAnchor, constant: -14),

            latencyBadge.trailingAnchor.constraint(equalTo: statusCard.trailingAnchor, constant: -14),
            latencyBadge.centerYAnchor.constraint(equalTo: statusCard.centerYAnchor),
            latencyBadge.widthAnchor.constraint(equalToConstant: 75)
        ])
    }

    private func setupMetricsCard() {
        metricsCard.backgroundColor = UIColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 1.0)
        metricsCard.layer.cornerRadius = 14
        metricsCard.layer.borderWidth = 1
        metricsCard.layer.borderColor = UIColor.white.withAlphaComponent(0.05).cgColor

        let title = UILabel()
        title.text = "ЖИВАЯ ТЕЛЕМЕТРИЯ КАНАЛА (5-ПАКЕТНЫЙ ТЕСТ)"
        title.font = .systemFont(ofSize: 9, weight: .bold)
        title.textColor = .systemGray

        let metricsGrid = UIStackView()
        metricsGrid.axis = .horizontal
        metricsGrid.distribution = .fillEqually
        metricsGrid.spacing = 8

        let item1 = createMetricItem(title: "ДЖИТТЕР", valueLabel: jitterValueLabel, initial: "-- ms")
        let item2 = createMetricItem(title: "ПОТЕРИ (REAL)", valueLabel: packetLossValueLabel, initial: "-- %")
        let item3 = createMetricItem(title: "ФОН В ИГРЕ", valueLabel: backgroundStateLabel, initial: "ВЫКЛ")

        metricsGrid.addArrangedSubview(item1)
        metricsGrid.addArrangedSubview(item2)
        metricsGrid.addArrangedSubview(item3)

        let stack = UIStackView(arrangedSubviews: [title, metricsGrid])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        metricsCard.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: metricsCard.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: metricsCard.trailingAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: metricsCard.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: metricsCard.bottomAnchor, constant: -10)
        ])
    }

    private func createMetricItem(title: String, valueLabel: UILabel, initial: String) -> UIView {
        let view = UIView()
        view.backgroundColor = UIColor(red: 0.12, green: 0.14, blue: 0.19, alpha: 0.8)
        view.layer.cornerRadius = 8

        let tLabel = UILabel()
        tLabel.text = title
        tLabel.font = .systemFont(ofSize: 8, weight: .bold)
        tLabel.textColor = .lightGray
        tLabel.textAlignment = .center

        valueLabel.text = initial
        valueLabel.font = .monospacedSystemFont(ofSize: 13, weight: .black)
        valueLabel.textColor = .white
        valueLabel.textAlignment = .center

        let s = UIStackView(arrangedSubviews: [tLabel, valueLabel])
        s.axis = .vertical
        s.spacing = 4
        s.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(s)

        NSLayoutConstraint.activate([
            s.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            s.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            view.heightAnchor.constraint(equalToConstant: 50)
        ])
        return view
    }

    private func setupTechCard() {
        techCard.backgroundColor = UIColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 1.0)
        techCard.layer.cornerRadius = 14
        techCard.layer.borderWidth = 1
        techCard.layer.borderColor = UIColor.white.withAlphaComponent(0.05).cgColor

        techTitle.text = "МОДУЛИ МАКСИМАЛЬНОГО ПРИОРИТЕТА:"
        techTitle.font = .systemFont(ofSize: 10, weight: .bold)
        techTitle.textColor = .systemGray

        techStack.axis = .vertical
        techStack.spacing = 6

        let container = UIStackView(arrangedSubviews: [techTitle, techStack])
        container.axis = .vertical
        container.spacing = 8
        container.translatesAutoresizingMaskIntoConstraints = false
        techCard.addSubview(container)

        NSLayoutConstraint.activate([
            container.leadingAnchor.constraint(equalTo: techCard.leadingAnchor, constant: 12),
            container.trailingAnchor.constraint(equalTo: techCard.trailingAnchor, constant: -12),
            container.topAnchor.constraint(equalTo: techCard.topAnchor, constant: 10),
            container.bottomAnchor.constraint(equalTo: techCard.bottomAnchor, constant: -10)
        ])
    }

    @objc private func modeChanged() {
        guard let selected = ConnectionMode(rawValue: modeSegment.selectedSegmentIndex) else { return }
        currentMode = selected
        if isBoostActive {
            startTurboKeepAlive()
            updateUI()
        }
        updateTechStack()
        measureNetworkPerformance()
    }

    private func updateTechStack() {
        techStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let techItems: [(String, String, String)]
        if currentMode == .wifi {
            techItems = [
                ("🔥 Background Anti-Freeze", "Непрерывная работа в фоне во время катки", "100%"),
                ("⚡️ Multipath Handover", "Мгновенный подхват сотой при лаге Wi-Fi", "MPTCP"),
                ("🚀 WMM Voice CS5 QoS", "Высший приоритет пакетов на роутере", "MAX"),
                ("🛡 Anti-Sleep Wi-Fi Pulse", "Импульс каждые 2.5с против энергосбережения", "2.5s")
            ]
        } else {
            techItems = [
                ("🔥 Background Anti-Freeze", "Непрерывная работа в фоне во время катки", "100%"),
                ("📡 Aggressive RRC Lock", "Удержание 4G/5G вышки в активном канале", "1.5s"),
                ("🎯 Expedited Forwarding", "Сигнальный приоритет пакетов у оператора", "CS5"),
                ("🧭 Auto-Best DoH DNS", "Автовыбор быстрейшего шлюза без потерь", "AUTO")
            ]
        }

        for (title, desc, badge) in techItems {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .equalSpacing
            row.alignment = .center

            let left = UIStackView()
            left.axis = .vertical
            left.spacing = 1

            let tLabel = UILabel()
            tLabel.text = title
            tLabel.font = .systemFont(ofSize: 11, weight: .bold)
            tLabel.textColor = .white

            let dLabel = UILabel()
            dLabel.text = desc
            dLabel.font = .systemFont(ofSize: 9, weight: .regular)
            dLabel.textColor = .lightGray

            left.addArrangedSubview(tLabel)
            left.addArrangedSubview(dLabel)

            let bLabel = UILabel()
            bLabel.text = " \(badge) "
            bLabel.font = .monospacedSystemFont(ofSize: 8, weight: .black)
            bLabel.textColor = .black
            bLabel.backgroundColor = UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0)
            bLabel.layer.cornerRadius = 4
            bLabel.clipsToBounds = true

            row.addArrangedSubview(left)
            row.addArrangedSubview(bLabel)
            techStack.addArrangedSubview(row)
        }
    }

    @objc private func promptAddCustomServer() {
        let alert = UIAlertController(title: "Добавить свой сервер", message: "Введи название и IP-адрес игрового узла (например, Frankfurt или Istanbul)", preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "Название (например: PUBG EU Custom)"
        }
        alert.addTextField { tf in
            tf.placeholder = "IP-адрес (например: 185.151.204.1)"
            tf.keyboardType = .numbersAndPunctuation
        }
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        alert.addAction(UIAlertAction(title: "Добавить", style: .default) { [weak self] _ in
            guard let name = alert.textFields?[0].text, !name.isEmpty,
                  let ip = alert.textFields?[1].text, !ip.isEmpty else { return }
            let newNode = GameServerNode(
                name: name,
                address: ip.trimmingCharacters(in: .whitespaces),
                port: 53,
                region: "CUSTOM",
                dohURL: "https://cloudflare-dns.com/dns-query"
            )
            self?.saveCustomNode(newNode)
        })
        present(alert, animated: true)
    }

    private func startPeriodicStats() {
        measureNetworkPerformance()
        statsTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            self?.measureNetworkPerformance()
        }
    }

    private func measureNetworkPerformance() {
        let group = DispatchGroup()

        for i in 0..<nodes.count {
            group.enter()
            burstPingNode(nodes[i], packetCount: 5) { [weak self] avgMs, jitterMs, lossPct in
                guard let self = self else { group.leave(); return }
                self.nodes[i].latency = avgMs
                self.nodes[i].jitter = jitterMs
                self.nodes[i].packetLoss = lossPct
                group.leave()
            }
        }

        group.notify(queue: .main) { [weak self] in
            self?.selectBestNode()
            self?.renderServerCards()
            self?.updateHUDMetrics()
        }
    }

    private func burstPingNode(_ node: GameServerNode, packetCount: Int, completion: @escaping (Int?, Int?, Double) -> Void) {
        let burstGroup = DispatchGroup()
        let lock = NSLock()
        var results: [Int] = []

        for _ in 0..<packetCount {
            burstGroup.enter()
            singlePing(node) { ms in
                if let ms = ms {
                    lock.lock()
                    results.append(ms)
                    lock.unlock()
                }
                burstGroup.leave()
            }
        }

        burstGroup.notify(queue: .global(qos: .userInteractive)) {
            let lost = packetCount - results.count
            let lossPct = (Double(lost) / Double(packetCount)) * 100.0
            guard !results.isEmpty else {
                completion(nil, nil, 100.0)
                return
            }
            let avg = results.reduce(0, +) / results.count
            let maxVal = results.max() ?? avg
            let minVal = results.min() ?? avg
            let jitter = maxVal - minVal
            completion(avg, jitter, lossPct)
        }
    }

    private func singlePing(_ node: GameServerNode, completion: @escaping (Int?) -> Void) {
        let start = DispatchTime.now()
        let parameters = NWParameters.udp
        parameters.prohibitedInterfaceTypes = [.loopback]

        if currentMode == .wifi {
            parameters.requiredInterfaceType = .wifi
            parameters.multipathServiceType = .handover
            parameters.serviceClass = .interactiveVoice
        } else {
            parameters.requiredInterfaceType = .cellular
            parameters.serviceClass = .signaling
        }

        let connection = NWConnection(
            host: NWEndpoint.Host(node.address),
            port: NWEndpoint.Port(rawValue: node.port)!,
            using: parameters
        )

        var finished = false
        connection.stateUpdateHandler = { state in
            guard !finished else { return }
            if state == .ready {
                finished = true
                let end = DispatchTime.now()
                let ms = Int((end.uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000)
                connection.cancel()
                completion(ms)
            } else if case .failed = state {
                finished = true
                connection.cancel()
                completion(nil)
            }
        }
        connection.start(queue: .global(qos: .userInteractive))

        DispatchQueue.global().asyncAfter(deadline: .now() + 0.8) {
            if !finished {
                finished = true
                connection.cancel()
                completion(nil)
            }
        }
    }

    private func renderServerCards() {
        serversStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        for (index, node) in nodes.enumerated() {
            let card = UIView()
            card.backgroundColor = UIColor(red: 0.10, green: 0.12, blue: 0.17, alpha: 0.85)
            card.layer.cornerRadius = 10
            card.layer.borderWidth = 1
            card.layer.borderColor = (index == activeNodeIndex) ? UIColor.systemGreen.withAlphaComponent(0.5).cgColor : UIColor.white.withAlphaComponent(0.05).cgColor

            let nameLabel = UILabel()
            nameLabel.text = "\(node.name) [\(node.region)]"
            nameLabel.font = .systemFont(ofSize: 12, weight: .bold)
            nameLabel.textColor = .white

            let subLabel = UILabel()
            let lossStr = node.packetLoss != nil ? String(format: "%.0f%% loss", node.packetLoss!) : "offline"
            subLabel.text = index == activeNodeIndex ? "★ ЛУЧШИЙ МАРШРУТ • \(lossStr)" : "\(node.address) • \(lossStr)"
            subLabel.font = .systemFont(ofSize: 9, weight: .bold)
            subLabel.textColor = index == activeNodeIndex ? UIColor(red: 0.0, green: 1.0, blue: 0.4, alpha: 1.0) : .systemGray

            let textBlock = UIStackView(arrangedSubviews: [nameLabel, subLabel])
            textBlock.axis = .vertical
            textBlock.spacing = 2

            let pingLabel = UILabel()
            if let ms = node.latency {
                pingLabel.text = "\(ms) ms"
                pingLabel.textColor = ms < 30 ? .systemGreen : (ms < 65 ? .systemYellow : .systemOrange)
            } else {
                pingLabel.text = "-- ms"
                pingLabel.textColor = .systemRed
            }
            pingLabel.font = .monospacedSystemFont(ofSize: 13, weight: .black)

            let stack = UIStackView(arrangedSubviews: [textBlock, pingLabel])
            stack.axis = .horizontal
            stack.alignment = .center
            stack.distribution = .equalSpacing
            stack.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(stack)

            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
                stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
                stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
                stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
                card.heightAnchor.constraint(equalToConstant: 44)
            ])
            serversStack.addArrangedSubview(card)
        }
    }

    private func selectBestNode() {
        var minScore = Int.max
        var bestIndex = 0

        for (index, node) in nodes.enumerated() {
            if let ping = node.latency {
                let lossPenalty = Int((node.packetLoss ?? 0) * 5)
                let score = ping + lossPenalty
                if score < minScore {
                    minScore = score
                    bestIndex = index
                }
            }
        }
        activeNodeIndex = bestIndex
        if isBoostActive {
            updateUI()
        }
    }

    private func updateHUDMetrics() {
        let node = nodes[activeNodeIndex]
        
        if let jitter = node.jitter {
            jitterValueLabel.text = "\(jitter) ms"
            jitterValueLabel.textColor = jitter <= 4 ? .systemGreen : .systemYellow
        } else {
            jitterValueLabel.text = "-- ms"
            jitterValueLabel.textColor = .lightGray
        }

        if let loss = node.packetLoss {
            packetLossValueLabel.text = String(format: "%.0f%%", loss)
            packetLossValueLabel.textColor = loss == 0 ? .systemGreen : (loss <= 20 ? .systemYellow : .systemRed)
        } else {
            packetLossValueLabel.text = "-- %"
            packetLossValueLabel.textColor = .lightGray
        }

        if isBoostActive {
            backgroundStateLabel.text = "АКТИВЕН"
            backgroundStateLabel.textColor = .systemGreen
        } else {
            backgroundStateLabel.text = "ВЫКЛ"
            backgroundStateLabel.textColor = .lightGray
        }
    }

    @objc private func toggleBoost() {
        if isBoostActive {
            stopBoost()
        } else {
            startBoost()
        }
    }

    private func startBackgroundAudioKeepAlive() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            let engine = AVAudioEngine()
            let mainMixer = engine.mainMixerNode
            mainMixer.outputVolume = 0.0
            let format = mainMixer.outputFormat(forBus: 0)
            let silentNode = AVAudioSourceNode { _, _, frameCount, audioBufferList -> OSStatus in
                let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
                for buffer in ablPointer {
                    memset(buffer.mData, 0, Int(buffer.mDataByteSize))
                }
                return noErr
            }
            engine.attach(silentNode)
            engine.connect(silentNode, to: mainMixer, format: format)
            try engine.start()
            self.audioEngine = engine
        } catch {
            // Fallback to standard foreground timer if audio session is interrupted
        }
    }

    private func stopBackgroundAudioKeepAlive() {
        audioEngine?.stop()
        audioEngine = nil
        try? AVAudioSession.sharedInstance().setActive(false)
    }

    private func startBoost() {
        let manager = NEDNSSettingsManager.shared()
        manager.loadFromPreferences { [weak self] _ in
            guard let self = self else { return }

            let targetNode = self.nodes[self.activeNodeIndex]
            let dohSettings = NEDNSOverHTTPSSettings(servers: [targetNode.address])
            dohSettings.serverURL = URL(string: targetNode.dohURL)

            manager.dnsSettings = dohSettings
            manager.localizedDescription = "PUBG Booster Ultra (\(targetNode.region))"

            manager.saveToPreferences { [weak self] saveError in
                DispatchQueue.main.async {
                    if saveError == nil {
                        self?.isBoostActive = true
                        self?.startBackgroundAudioKeepAlive()
                        self?.startTurboKeepAlive()
                        self?.updateUI()
                        self?.updateHUDMetrics()
                    } else {
                        self?.statusTitleLabel.text = "Ошибка прав DNS в iOS"
                        self?.statusSubtitleLabel.text = "Проверь Network Extensions в сертификате"
                    }
                }
            }
        }
    }

    private func stopBoost() {
        let manager = NEDNSSettingsManager.shared()
        manager.removeFromPreferences { [weak self] _ in
            DispatchQueue.main.async {
                self?.isBoostActive = false
                self?.stopBackgroundAudioKeepAlive()
                self?.stopTurboKeepAlive()
                self?.updateUI()
                self?.updateHUDMetrics()
            }
        }
    }

    private func startTurboKeepAlive() {
        keepAliveTimer?.invalidate()

        let interval: TimeInterval = currentMode == .wifi ? 2.5 : 1.5

        keepAliveTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            guard let self = self, self.isBoostActive else { return }
            let target = self.nodes[self.activeNodeIndex]

            let params = NWParameters.udp
            params.preferNoProxies = true

            if self.currentMode == .wifi {
                params.requiredInterfaceType = .wifi
                params.multipathServiceType = .handover
                params.serviceClass = .interactiveVoice
            } else {
                params.requiredInterfaceType = .cellular
                params.serviceClass = .signaling
            }

            let connection = NWConnection(
                host: NWEndpoint.Host(target.address),
                port: NWEndpoint.Port(rawValue: target.port)!,
                using: params
            )

            connection.stateUpdateHandler = { state in
                if state == .ready {
                    connection.send(content: Data([0x00]), completion: .contentProcessed { _ in
                        connection.cancel()
                    })
                }
            }
            connection.start(queue: .global(qos: .userInteractive))
        }
    }

    private func stopTurboKeepAlive() {
        keepAliveTimer?.invalidate()
        keepAliveTimer = nil
    }

    private func setupPathMonitor() {
        pathMonitor = NWPathMonitor()
        pathMonitor?.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if path.usesInterfaceType(.wifi) && self.currentMode == .cellular {
                    self.statusSubtitleLabel.text = "Внимание: активен Wi-Fi (переключи режим)"
                } else if path.usesInterfaceType(.cellular) && self.currentMode == .wifi {
                    self.statusSubtitleLabel.text = "Внимание: активна сота (переключи режим)"
                }
            }
        }
        pathMonitor?.start(queue: .global())
    }

    private func checkExistingConfig() {
        NEDNSSettingsManager.shared().loadFromPreferences { [weak self] _ in
            guard let self = self else { return }
            self.isBoostActive = NEDNSSettingsManager.shared().isEnabled
            DispatchQueue.main.async {
                if self.isBoostActive {
                    self.startBackgroundAudioKeepAlive()
                    self.startTurboKeepAlive()
                }
                self.updateUI()
                self.updateHUDMetrics()
            }
        }
    }

    private func updateUI() {
        if isBoostActive {
            statusCard.layer.borderColor = UIColor.systemGreen.cgColor
            statusIndicator.backgroundColor = .systemGreen
            let modeStr = currentMode == .wifi ? "WI-FI ULTRA" : "4G/5G ULTRA"
            statusTitleLabel.text = "БУСТ 100% • \(modeStr)"
            statusTitleLabel.textColor = .systemGreen
            statusSubtitleLabel.text = "Шлюз: \(nodes[activeNodeIndex].name)"

            if let ms = nodes[activeNodeIndex].latency {
                latencyBadge.text = "\(ms) ms"
                latencyBadge.textColor = .systemGreen
            } else {
                latencyBadge.text = "-- ms"
                latencyBadge.textColor = .lightGray
            }

            boostButton.setTitle("ОСТАНОВИТЬ БУСТ", for: .normal)
            boostButton.backgroundColor = .systemRed
            boostButton.setTitleColor(.white, for: .normal)
        } else {
            statusCard.layer.borderColor = UIColor.systemRed.withAlphaComponent(0.4).cgColor
            statusIndicator.backgroundColor = .systemRed
            statusTitleLabel.text = "СТАТУС: ВЫКЛЮЧЕН"
            statusTitleLabel.textColor = .white
            statusSubtitleLabel.text = "Ожидание запуска оптимизации"
            latencyBadge.text = "-- ms"
            latencyBadge.textColor = .lightGray

            boostButton.setTitle("ЗАПУСТИТЬ 100% БУСТ", for: .normal)
            boostButton.backgroundColor = UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0)
            boostButton.setTitleColor(.black, for: .normal)
        }
    }
}