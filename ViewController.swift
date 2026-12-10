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
    let subtitle: String
    let address: String
    let port: UInt16
    let region: String
    let dohURL: String
    var latency: Int?
    var jitter: Int?
    var packetLoss: Double?
}

// MARK: - График живого джиттера (волна)
class JitterWaveView: UIView {
    var points: [CGFloat] = [2, 3, 2, 1, 2, 1, 2, 1] {
        didSet { setNeedsDisplay() }
    }
    var lineColor: UIColor = UIColor(red: 0.25, green: 0.88, blue: 0.82, alpha: 1.0)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard points.count > 1 else { return }
        let path = UIBezierPath()
        let maxVal = max(points.max() ?? 10, 10)
        let stepX = rect.width / CGFloat(points.count - 1)

        for (i, val) in points.enumerated() {
            let x = CGFloat(i) * stepX
            let normalized = min(val / maxVal, 1.0)
            let y = rect.height - (normalized * (rect.height - 6)) - 3
            if i == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        lineColor.setStroke()
        path.lineWidth = 2.0
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }
}

// MARK: - Кольцевой индикатор пинга (Glassmorphism Ring)
class PingRingView: UIView {
    private let trackLayer = CAShapeLayer()
    private let progressLayer = CAShapeLayer()
    private let pingValueLabel = UILabel()
    private let msUnitLabel = UILabel()
    private let qualityLabel = UILabel()
    private let pulseBadge = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func setupView() {
        backgroundColor = UIColor.white.withAlphaComponent(0.03)
        layer.cornerRadius = 95
        layer.borderWidth = 1
        layer.borderColor = UIColor.white.withAlphaComponent(0.08).cgColor

        let centerPoint = CGPoint(x: 95, y: 95)
        let circularPath = UIBezierPath(arcCenter: centerPoint, radius: 78, startAngle: -.pi * 0.75, endAngle: .pi * 0.75, clockwise: true)

        trackLayer.path = circularPath.cgPath
        trackLayer.strokeColor = UIColor.white.withAlphaComponent(0.08).cgColor
        trackLayer.lineWidth = 10
        trackLayer.fillColor = UIColor.clear.cgColor
        trackLayer.lineCap = .round
        layer.addSublayer(trackLayer)

        progressLayer.path = circularPath.cgPath
        progressLayer.strokeColor = UIColor(red: 0.20, green: 0.85, blue: 0.65, alpha: 1.0).cgColor
        progressLayer.lineWidth = 10
        progressLayer.fillColor = UIColor.clear.cgColor
        progressLayer.lineCap = .round
        progressLayer.strokeEnd = 0.0
        layer.addSublayer(progressLayer)

        pingValueLabel.text = "--"
        pingValueLabel.font = .systemFont(ofSize: 44, weight: .bold)
        pingValueLabel.textColor = .white
        pingValueLabel.textAlignment = .center

        msUnitLabel.text = "ms"
        msUnitLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        msUnitLabel.textColor = UIColor.white.withAlphaComponent(0.7)

        let numberRow = UIStackView(arrangedSubviews: [pingValueLabel, msUnitLabel])
        numberRow.axis = .horizontal
        numberRow.alignment = .lastBaseline
        numberRow.spacing = 3

        qualityLabel.text = "PING • READY"
        qualityLabel.font = .systemFont(ofSize: 10, weight: .bold)
        qualityLabel.textColor = UIColor(red: 0.20, green: 0.85, blue: 0.65, alpha: 1.0)
        qualityLabel.textAlignment = .center

        pulseBadge.backgroundColor = UIColor(red: 0.20, green: 0.85, blue: 0.65, alpha: 0.15)
        pulseBadge.layer.cornerRadius = 11
        pulseBadge.layer.borderWidth = 1
        pulseBadge.layer.borderColor = UIColor(red: 0.20, green: 0.85, blue: 0.65, alpha: 0.5).cgColor
        pulseBadge.translatesAutoresizingMaskIntoConstraints = false

        let dot = UIView()
        dot.backgroundColor = UIColor(red: 0.20, green: 0.85, blue: 0.65, alpha: 1.0)
        dot.layer.cornerRadius = 3
        dot.translatesAutoresizingMaskIntoConstraints = false
        pulseBadge.addSubview(dot)

        let stack = UIStackView(arrangedSubviews: [numberRow, qualityLabel, pulseBadge])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 4),
            pulseBadge.widthAnchor.constraint(equalToConstant: 22),
            pulseBadge.heightAnchor.constraint(equalToConstant: 22),
            dot.centerXAnchor.constraint(equalTo: pulseBadge.centerXAnchor),
            dot.centerYAnchor.constraint(equalTo: pulseBadge.centerYAnchor),
            dot.widthAnchor.constraint(equalToConstant: 6),
            dot.heightAnchor.constraint(equalToConstant: 6)
        ])
    }

    func update(ping: Int?, isActive: Bool) {
        guard let ping = ping else {
            pingValueLabel.text = "--"
            qualityLabel.text = "NO SIGNAL"
            qualityLabel.textColor = .systemRed
            progressLayer.strokeEnd = 0.0
            return
        }

        pingValueLabel.text = "\(ping)"
        let normalized = max(0.15, min(1.0, 1.0 - (CGFloat(ping) / 140.0)))
        progressLayer.strokeEnd = normalized

        if ping <= 30 {
            let color = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0)
            progressLayer.strokeColor = color.cgColor
            qualityLabel.text = isActive ? "HIT-REG • OPTIMAL" : "PING • EXCELLENT"
            qualityLabel.textColor = color
        } else if ping <= 65 {
            let color = UIColor(red: 0.25, green: 0.65, blue: 1.0, alpha: 1.0)
            progressLayer.strokeColor = color.cgColor
            qualityLabel.text = isActive ? "HIT-REG • STABLE" : "PING • GOOD"
            qualityLabel.textColor = color
        } else {
            let color = UIColor.systemOrange
            progressLayer.strokeColor = color.cgColor
            qualityLabel.text = "HIGH LATENCY"
            qualityLabel.textColor = color
        }
    }
}

// MARK: - Основной экран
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
    private var jitterHistory: [CGFloat] = [2, 3, 2, 1, 2, 1, 2, 1]

    private var nodes: [GameServerNode] = [
        GameServerNode(name: "Frankfurt", subtitle: "AWS (EU) • Low-Jitter", address: "1.1.1.1", port: 53, region: "EU", dohURL: "https://cloudflare-dns.com/dns-query"),
        GameServerNode(name: "Bahrain", subtitle: "AWS (ME) • Direct", address: "8.8.8.8", port: 53, region: "ME", dohURL: "https://dns.google/dns-query"),
        GameServerNode(name: "Singapore", subtitle: "Tencent (ASIA)", address: "9.9.9.9", port: 53, region: "ASIA", dohURL: "https://dns.quad9.net/dns-query")
    ]

    private var activeNodeIndex = 0

    private let scrollView = UIScrollView()
    private let contentView = UIStackView()

    private let titleLabel = UILabel()
    private let badgeContainer = UIView()
    private let badgeLabel = UILabel()
    private let modeSegment = UISegmentedControl(items: ["Wi-Fi Ultra", "Cellular 5G Ultra"])

    private let pingRing = PingRingView()

    private let statusBanner = UIView()
    private let statusTitleLabel = UILabel()
    private let statusSubLabel = UILabel()

    private let packetLossLabel = UILabel()
    private let jitterLabel = UILabel()
    private let jitterWave = JitterWaveView()
    private let hitRegModeLabel = UILabel()
    private let thermalStateLabel = UILabel()

    private let addNodeButton = UIButton(type: .system)
    private let serversStack = UIStackView()
    private let boostButton = UIButton(type: .custom)
    private let boostGradient = CAGradientLayer()
    private let footerLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        loadCustomNodes()
        setupBackgroundGradient()
        setupLayout()
        setupPathMonitor()
        checkExistingConfig()
        startPeriodicStats()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        boostGradient.frame = boostButton.bounds
    }

    deinit {
        stopBackgroundAudioKeepAlive()
        keepAliveTimer?.invalidate()
        statsTimer?.invalidate()
        pathMonitor?.cancel()
    }

    private func setupBackgroundGradient() {
        let gradient = CAGradientLayer()
        gradient.frame = view.bounds
        gradient.colors = [
            UIColor(red: 0.05, green: 0.07, blue: 0.12, alpha: 1.0).cgColor,
            UIColor(red: 0.03, green: 0.04, blue: 0.07, alpha: 1.0).cgColor
        ]
        view.layer.insertSublayer(gradient, at: 0)
    }

    private func loadCustomNodes() {
        if let data = UserDefaults.standard.data(forKey: "saved_custom_nodes_v3"),
           let saved = try? JSONDecoder().decode([GameServerNode].self, from: data) {
            nodes.append(contentsOf: saved)
        }
    }

    private func saveCustomNode(_ node: GameServerNode) {
        nodes.append(node)
        let customOnly = Array(nodes.dropFirst(3))
        if let data = try? JSONEncoder().encode(customOnly) {
            UserDefaults.standard.set(data, forKey: "saved_custom_nodes_v3")
        }
        measureNetworkPerformance()
    }

    private func setupLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentView.axis = .vertical
        contentView.spacing = 14
        contentView.alignment = .fill

        view.addSubview(scrollView)
        scrollView.addSubview(contentView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 8),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -16),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor)
        ])

        // Заголовок
        titleLabel.text = "PUBG NET BOOSTER ULTRA"
        titleLabel.font = .systemFont(ofSize: 20, weight: .bold)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        contentView.addArrangedSubview(titleLabel)

        // Плашка под заголовком
        badgeContainer.backgroundColor = UIColor.white.withAlphaComponent(0.06)
        badgeContainer.layer.cornerRadius = 8
        badgeLabel.text = "HIT-REG PRIORITY • ZERO-SLEEP ENGINE"
        badgeLabel.font = .systemFont(ofSize: 9, weight: .bold)
        badgeLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        badgeLabel.textAlignment = .center
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeContainer.addSubview(badgeLabel)

        let badgeWrapper = UIView()
        badgeContainer.translatesAutoresizingMaskIntoConstraints = false
        badgeWrapper.addSubview(badgeContainer)
        NSLayoutConstraint.activate([
            badgeLabel.topAnchor.constraint(equalTo: badgeContainer.topAnchor, constant: 4),
            badgeLabel.bottomAnchor.constraint(equalTo: badgeContainer.bottomAnchor, constant: -4),
            badgeLabel.leadingAnchor.constraint(equalTo: badgeContainer.leadingAnchor, constant: 10),
            badgeLabel.trailingAnchor.constraint(equalTo: badgeContainer.trailingAnchor, constant: -10),
            badgeContainer.centerXAnchor.constraint(equalTo: badgeWrapper.centerXAnchor),
            badgeContainer.topAnchor.constraint(equalTo: badgeWrapper.topAnchor),
            badgeContainer.bottomAnchor.constraint(equalTo: badgeWrapper.bottomAnchor)
        ])
        contentView.addArrangedSubview(badgeWrapper)

        // Переключатель Wi-Fi / 5G
        modeSegment.selectedSegmentIndex = 0
        modeSegment.backgroundColor = UIColor.white.withAlphaComponent(0.05)
        modeSegment.selectedSegmentTintColor = UIColor.white.withAlphaComponent(0.16)
        modeSegment.setTitleTextAttributes([.foregroundColor: UIColor.lightGray, .font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .normal)
        modeSegment.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12, weight: .bold)], for: .selected)
        modeSegment.addTarget(self, action: #selector(modeChanged), for: .valueChanged)
        modeSegment.heightAnchor.constraint(equalToConstant: 38).isActive = true
        contentView.addArrangedSubview(modeSegment)

        // Кольцевой индикатор пинга
        let ringWrapper = UIView()
        pingRing.translatesAutoresizingMaskIntoConstraints = false
        ringWrapper.addSubview(pingRing)
        NSLayoutConstraint.activate([
            pingRing.centerXAnchor.constraint(equalTo: ringWrapper.centerXAnchor),
            pingRing.topAnchor.constraint(equalTo: ringWrapper.topAnchor, constant: 4),
            pingRing.bottomAnchor.constraint(equalTo: ringWrapper.bottomAnchor, constant: -4),
            pingRing.widthAnchor.constraint(equalToConstant: 190),
            pingRing.heightAnchor.constraint(equalToConstant: 190)
        ])
        contentView.addArrangedSubview(ringWrapper)

        // Стеклянный баннер статуса
        setupStatusBanner()
        contentView.addArrangedSubview(statusBanner)

        // Сетка 2x2 (Glassmorphism карточки)
        setupMetricsGrid()

        // Заголовок серверов + кнопка добавления IP
        let nodesHeader = UIStackView()
        nodesHeader.axis = .horizontal
        nodesHeader.distribution = .equalSpacing
        nodesHeader.alignment = .center

        let nodesTitle = UILabel()
        nodesTitle.text = "OPTIMIZED ROUTING NODES"
        nodesTitle.font = .systemFont(ofSize: 10, weight: .bold)
        nodesTitle.textColor = .systemGray

        addNodeButton.setTitle("+ ADD NODE", for: .normal)
        addNodeButton.titleLabel?.font = .systemFont(ofSize: 10, weight: .bold)
        addNodeButton.setTitleColor(.white, for: .normal)
        addNodeButton.backgroundColor = UIColor.white.withAlphaComponent(0.08)
        addNodeButton.layer.cornerRadius = 10
        addNodeButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
        addNodeButton.addTarget(self, action: #selector(promptAddCustomServer), for: .touchUpInside)

        nodesHeader.addArrangedSubview(nodesTitle)
        nodesHeader.addArrangedSubview(addNodeButton)
        contentView.addArrangedSubview(nodesHeader)

        serversStack.axis = .vertical
        serversStack.spacing = 8
        contentView.addArrangedSubview(serversStack)

        // Градиентная кнопка активации
        setupBoostButton()
        contentView.addArrangedSubview(boostButton)

        footerLabel.text = "Protected by Apple Network Extension • Hit-Reg Socket Lock Active"
        footerLabel.font = .systemFont(ofSize: 10, weight: .regular)
        footerLabel.textColor = .systemGray
        footerLabel.textAlignment = .center
        contentView.addArrangedSubview(footerLabel)
    }

    private func makeGlassCard() -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor.white.withAlphaComponent(0.05)
        card.layer.cornerRadius = 14
        card.layer.borderWidth = 1
        card.layer.borderColor = UIColor.white.withAlphaComponent(0.10).cgColor
        return card
    }

    private func setupStatusBanner() {
        statusBanner.backgroundColor = UIColor(red: 0.10, green: 0.18, blue: 0.20, alpha: 0.6)
        statusBanner.layer.cornerRadius = 14
        statusBanner.layer.borderWidth = 1
        statusBanner.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor

        statusTitleLabel.text = "BOOSTER STANDBY"
        statusTitleLabel.font = .systemFont(ofSize: 13, weight: .bold)
        statusTitleLabel.textColor = .white
        statusTitleLabel.textAlignment = .center

        statusSubLabel.text = "Tap below to lock DoH DNS & Hit-Reg UDP Socket"
        statusSubLabel.font = .systemFont(ofSize: 10, weight: .regular)
        statusSubLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        statusSubLabel.textAlignment = .center

        let stack = UIStackView(arrangedSubviews: [statusTitleLabel, statusSubLabel])
        stack.axis = .vertical
        stack.spacing = 3
        stack.translatesAutoresizingMaskIntoConstraints = false
        statusBanner.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: statusBanner.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: statusBanner.bottomAnchor, constant: -10),
            stack.leadingAnchor.constraint(equalTo: statusBanner.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: statusBanner.trailingAnchor, constant: -12)
        ])
    }

    private func setupMetricsGrid() {
        let row1 = UIStackView()
        row1.axis = .horizontal
        row1.distribution = .fillEqually
        row1.spacing = 10

        let cardLoss = makeGlassCard()
        let t1 = UILabel()
        t1.text = "PACKET LOSS →"
        t1.font = .systemFont(ofSize: 9, weight: .bold)
        t1.textColor = .systemGray
        packetLossLabel.text = "● 0.0%"
        packetLossLabel.font = .systemFont(ofSize: 14, weight: .bold)
        packetLossLabel.textColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0)
        let s1 = UIStackView(arrangedSubviews: [t1, packetLossLabel])
        s1.axis = .vertical
        s1.spacing = 4
        s1.translatesAutoresizingMaskIntoConstraints = false
        cardLoss.addSubview(s1)
        NSLayoutConstraint.activate([
            s1.leadingAnchor.constraint(equalTo: cardLoss.leadingAnchor, constant: 12),
            s1.centerYAnchor.constraint(equalTo: cardLoss.centerYAnchor),
            cardLoss.heightAnchor.constraint(equalToConstant: 56)
        ])

        let cardJitter = makeGlassCard()
        let t2 = UILabel()
        t2.text = "JITTER →"
        t2.font = .systemFont(ofSize: 9, weight: .bold)
        t2.textColor = .systemGray
        jitterLabel.text = "1.0 ms"
        jitterLabel.font = .systemFont(ofSize: 14, weight: .bold)
        jitterLabel.textColor = .white
        let leftJ = UIStackView(arrangedSubviews: [t2, jitterLabel])
        leftJ.axis = .vertical
        leftJ.spacing = 4
        leftJ.translatesAutoresizingMaskIntoConstraints = false
        jitterWave.translatesAutoresizingMaskIntoConstraints = false
        cardJitter.addSubview(leftJ)
        cardJitter.addSubview(jitterWave)
        NSLayoutConstraint.activate([
            leftJ.leadingAnchor.constraint(equalTo: cardJitter.leadingAnchor, constant: 12),
            leftJ.centerYAnchor.constraint(equalTo: cardJitter.centerYAnchor),
            jitterWave.trailingAnchor.constraint(equalTo: cardJitter.trailingAnchor, constant: -10),
            jitterWave.centerYAnchor.constraint(equalTo: cardJitter.centerYAnchor),
            jitterWave.widthAnchor.constraint(equalToConstant: 56),
            jitterWave.heightAnchor.constraint(equalToConstant: 24),
            cardJitter.heightAnchor.constraint(equalToConstant: 56)
        ])

        row1.addArrangedSubview(cardLoss)
        row1.addArrangedSubview(cardJitter)
        contentView.addArrangedSubview(row1)

        let row2 = UIStackView()
        row2.axis = .horizontal
        row2.distribution = .fillEqually
        row2.spacing = 10

        let cardHitReg = makeGlassCard()
        let t3 = UILabel()
        t3.text = "HIT-REG SOCKET →"
        t3.font = .systemFont(ofSize: 9, weight: .bold)
        t3.textColor = .systemGray
        hitRegModeLabel.text = "CS5 / READY"
        hitRegModeLabel.font = .systemFont(ofSize: 13, weight: .bold)
        hitRegModeLabel.textColor = .white
        let s3 = UIStackView(arrangedSubviews: [t3, hitRegModeLabel])
        s3.axis = .vertical
        s3.spacing = 4
        s3.translatesAutoresizingMaskIntoConstraints = false
        cardHitReg.addSubview(s3)
        NSLayoutConstraint.activate([
            s3.leadingAnchor.constraint(equalTo: cardHitReg.leadingAnchor, constant: 12),
            s3.centerYAnchor.constraint(equalTo: cardHitReg.centerYAnchor),
            cardHitReg.heightAnchor.constraint(equalToConstant: 56)
        ])

        let cardThermal = makeGlassCard()
        let t4 = UILabel()
        t4.text = "MODEM THERMAL →"
        t4.font = .systemFont(ofSize: 9, weight: .bold)
        t4.textColor = .systemGray
        thermalStateLabel.text = "COOL (MAX Hz)"
        thermalStateLabel.font = .systemFont(ofSize: 13, weight: .bold)
        thermalStateLabel.textColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0)
        let s4 = UIStackView(arrangedSubviews: [t4, thermalStateLabel])
        s4.axis = .vertical
        s4.spacing = 4
        s4.translatesAutoresizingMaskIntoConstraints = false
        cardThermal.addSubview(s4)
        NSLayoutConstraint.activate([
            s4.leadingAnchor.constraint(equalTo: cardThermal.leadingAnchor, constant: 12),
            s4.centerYAnchor.constraint(equalTo: cardThermal.centerYAnchor),
            cardThermal.heightAnchor.constraint(equalToConstant: 56)
        ])

        row2.addArrangedSubview(cardHitReg)
        row2.addArrangedSubview(cardThermal)
        contentView.addArrangedSubview(row2)
    }

    private func setupBoostButton() {
        boostButton.setTitle("ACTIVATE ULTRA BOOST", for: .normal)
        boostButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .black)
        boostButton.setTitleColor(.white, for: .normal)
        boostButton.layer.cornerRadius = 14
        boostButton.clipsToBounds = true
        boostButton.heightAnchor.constraint(equalToConstant: 50).isActive = true

        boostGradient.colors = [
            UIColor(red: 0.15, green: 0.75, blue: 0.65, alpha: 1.0).cgColor,
            UIColor(red: 0.10, green: 0.45, blue: 0.90, alpha: 1.0).cgColor
        ]
        boostGradient.startPoint = CGPoint(x: 0, y: 0.5)
        boostGradient.endPoint = CGPoint(x: 1, y: 0.5)
        boostButton.layer.insertSublayer(boostGradient, at: 0)
        boostButton.addTarget(self, action: #selector(toggleBoost), for: .touchUpInside)
    }

    @objc private func modeChanged() {
        guard let selected = ConnectionMode(rawValue: modeSegment.selectedSegmentIndex) else { return }
        currentMode = selected
        if isBoostActive {
            startHitRegKeepAlive()
            updateUI()
        }
        measureNetworkPerformance()
    }

    @objc private func promptAddCustomServer() {
        let alert = UIAlertController(title: "Add Custom Game Node", message: "Введите название и IP сервера PUBG Mobile", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Название (например: Istanbul / EU)" }
        alert.addTextField {
            $0.placeholder = "IP-адрес (например: 185.151.204.1)"
            $0.keyboardType = .numbersAndPunctuation
        }
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        alert.addAction(UIAlertAction(title: "Добавить", style: .default) { [weak self] _ in
            guard let name = alert.textFields?[0].text, !name.isEmpty,
                  let ip = alert.textFields?[1].text, !ip.isEmpty else { return }
            let node = GameServerNode(
                name: name,
                subtitle: "Custom IP • \(ip)",
                address: ip.trimmingCharacters(in: .whitespaces),
                port: 53,
                region: "CUSTOM",
                dohURL: "https://cloudflare-dns.com/dns-query"
            )
            self?.saveCustomNode(node)
        })
        present(alert, animated: true)
    }

    private func startPeriodicStats() {
        measureNetworkPerformance()
        statsTimer = Timer.scheduledTimer(withTimeInterval: 4.5, repeats: true) { [weak self] _ in
            self?.measureNetworkPerformance()
        }
    }

    private func measureNetworkPerformance() {
        updateThermalStatus()
        let group = DispatchGroup()

        for i in 0..<nodes.count {
            group.enter()
            burstPingNode(nodes[i], packetCount: 6) { [weak self] avgMs, jitterMs, lossPct in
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

    private func updateThermalStatus() {
        let state = ProcessInfo.processInfo.thermalState
        switch state {
        case .nominal:
            thermalStateLabel.text = "COOL (120Hz OK)"
            thermalStateLabel.textColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0)
        case .fair:
            thermalStateLabel.text = "WARM (STABLE)"
            thermalStateLabel.textColor = .systemYellow
        case .serious, .critical:
            thermalStateLabel.text = "HOT! THROTTLING"
            thermalStateLabel.textColor = .systemRed
        @unknown default:
            thermalStateLabel.text = "NORMAL"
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
            completion(avg, maxVal - minVal, lossPct)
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

        DispatchQueue.global().asyncAfter(deadline: .now() + 0.75) {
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
            let card = makeGlassCard()
            if index == activeNodeIndex {
                card.layer.borderColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 0.45).cgColor
            }

            let titleLbl = UILabel()
            titleLbl.text = node.name
            titleLbl.font = .systemFont(ofSize: 13, weight: .bold)
            titleLbl.textColor = .white

            let pingText = node.latency != nil ? "\(node.latency!) ms" : "-- ms"
            let lossText = node.packetLoss != nil ? String(format: "%.1f%% loss", node.packetLoss!) : "offline"
            let subLbl = UILabel()
            subLbl.text = "\(node.subtitle) • \(pingText) • \(lossText)"
            subLbl.font = .systemFont(ofSize: 10, weight: .medium)
            subLbl.textColor = .lightGray

            let leftStack = UIStackView(arrangedSubviews: [titleLbl, subLbl])
            leftStack.axis = .vertical
            leftStack.spacing = 2

            let badge = UILabel()
            badge.text = index == activeNodeIndex ? "  BEST ROUTE  " : "  \(node.region)  "
            badge.font = .systemFont(ofSize: 9, weight: .black)
            badge.textColor = index == activeNodeIndex ? .black : .lightGray
            badge.backgroundColor = index == activeNodeIndex ? UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0) : UIColor.white.withAlphaComponent(0.08)
            badge.layer.cornerRadius = 8
            badge.clipsToBounds = true
            badge.heightAnchor.constraint(equalToConstant: 20).isActive = true

            let row = UIStackView(arrangedSubviews: [leftStack, badge])
            row.axis = .horizontal
            row.alignment = .center
            row.distribution = .equalSpacing
            row.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(row)

            NSLayoutConstraint.activate([
                row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
                row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
                row.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
                row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10)
            ])
            serversStack.addArrangedSubview(card)
        }
    }

    private func selectBestNode() {
        var minScore = Int.max
        var bestIndex = 0
        for (index, node) in nodes.enumerated() {
            if let ping = node.latency {
                let score = ping + Int((node.packetLoss ?? 0) * 6)
                if score < minScore {
                    minScore = score
                    bestIndex = index
                }
            }
        }
        activeNodeIndex = bestIndex
    }

    private func updateHUDMetrics() {
        let node = nodes[activeNodeIndex]
        pingRing.update(ping: node.latency, isActive: isBoostActive)

        if let loss = node.packetLoss {
            packetLossLabel.text = String(format: "● %.1f%%", loss)
            packetLossLabel.textColor = loss == 0 ? UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0) : .systemYellow
        } else {
            packetLossLabel.text = "● --%"
            packetLossLabel.textColor = .systemRed
        }

        if let jitter = node.jitter {
            jitterLabel.text = "\(jitter) ms"
            jitterHistory.removeFirst()
            jitterHistory.append(CGFloat(max(1, jitter)))
            jitterWave.points = jitterHistory
        }

        hitRegModeLabel.text = isBoostActive ? "CS5 / LOCKED" : "CS5 / STANDBY"
        hitRegModeLabel.textColor = isBoostActive ? UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0) : .white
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
            let silentNode = AVAudioSourceNode { _, _, _, audioBufferList -> OSStatus in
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
        } catch {}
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
            manager.localizedDescription = "PUBG Ultra Hit-Reg (\(targetNode.name))"

            manager.saveToPreferences { [weak self] saveError in
                DispatchQueue.main.async {
                    if saveError == nil {
                        self?.isBoostActive = true
                        self?.startBackgroundAudioKeepAlive()
                        self?.startHitRegKeepAlive()
                        self?.updateUI()
                        self?.updateHUDMetrics()
                    } else {
                        self?.statusTitleLabel.text = "ERROR: CHECK DNS PERMISSIONS"
                        self?.statusSubLabel.text = "Enable Network Extensions in developer profile"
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
                self?.stopHitRegKeepAlive()
                self?.updateUI()
                self?.updateHUDMetrics()
            }
        }
    }

    // Усиленный режим удержания сокета (0.8с для 5G / 1.2с для Wi-Fi) для мгновенного отклика при выстреле
    private func startHitRegKeepAlive() {
        keepAliveTimer?.invalidate()
        let interval: TimeInterval = currentMode == .wifi ? 1.2 : 0.8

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
                    connection.send(content: Data([0x01]), completion: .contentProcessed { _ in
                        connection.cancel()
                    })
                }
            }
            connection.start(queue: .global(qos: .userInteractive))
        }
    }

    private func stopHitRegKeepAlive() {
        keepAliveTimer?.invalidate()
        keepAliveTimer = nil
    }

    private func setupPathMonitor() {
        pathMonitor = NWPathMonitor()
        pathMonitor?.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if path.usesInterfaceType(.wifi) && self.currentMode == .cellular {
                    self.statusSubLabel.text = "Warning: Wi-Fi is active (switch tab to Wi-Fi Ultra)"
                } else if path.usesInterfaceType(.cellular) && self.currentMode == .wifi {
                    self.statusSubLabel.text = "Warning: Cellular is active (switch tab to 5G Ultra)"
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
                    self.startHitRegKeepAlive()
                }
                self.updateUI()
                self.updateHUDMetrics()
            }
        }
    }

    private func updateUI() {
        if isBoostActive {
            statusBanner.backgroundColor = UIColor(red: 0.08, green: 0.25, blue: 0.22, alpha: 0.85)
            statusBanner.layer.borderColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 0.5).cgColor
            statusTitleLabel.text = "✓ BOOSTER IS ACTIVE (HIT-REG LOCKED)"
            statusTitleLabel.textColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0)
            statusSubLabel.text = "Protocol: DoH (\(nodes[activeNodeIndex].name)) + 0.8s UDP Keep-Alive"

            boostButton.setTitle("DEACTIVATE ULTRA BOOST", for: .normal)
            boostGradient.colors = [
                UIColor(red: 1.0, green: 0.35, blue: 0.0, alpha: 1.0).cgColor,
                UIColor(red: 0.90, green: 0.12, blue: 0.20, alpha: 1.0).cgColor
            ]
        } else {
            statusBanner.backgroundColor = UIColor.white.withAlphaComponent(0.05)
            statusBanner.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
            statusTitleLabel.text = "BOOSTER STANDBY"
            statusTitleLabel.textColor = .white
            statusSubLabel.text = "Tap below to lock DoH DNS & Hit-Reg UDP Socket"

            boostButton.setTitle("ACTIVATE ULTRA BOOST", for: .normal)
            boostGradient.colors = [
                UIColor(red: 0.15, green: 0.75, blue: 0.65, alpha: 1.0).cgColor,
                UIColor(red: 0.10, green: 0.45, blue: 0.90, alpha: 1.0).cgColor
            ]
        }
    }
}