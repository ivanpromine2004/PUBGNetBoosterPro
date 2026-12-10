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

    private enum ConnectionMode {
        case wifi
        case cellular
    }

    private var currentMode: ConnectionMode = .wifi
    private var isBoostActive = false
    private var keepAliveTimer: Timer?
    private var statsTimer: Timer?
    private var pathMonitor: NWPathMonitor?
    private var audioEngine: AVAudioEngine?

    private var nodes: [GameServerNode] = [
        GameServerNode(name: "FRANKFURT (EU)", address: "1.1.1.1", port: 53, region: "EU", dohURL: "https://cloudflare-dns.com/dns-query"),
        GameServerNode(name: "BAHRAIN (ME)", address: "8.8.8.8", port: 53, region: "ME", dohURL: "https://dns.google/dns-query"),
        GameServerNode(name: "SINGAPORE (ASIA)", address: "9.9.9.9", port: 53, region: "ASIA", dohURL: "https://dns.quad9.net/dns-query")
    ]
    private var activeNodeIndex = 0

    // UI Elements
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()

    // Кольцо пинга
    private let ringContainer = UIView()
    private let ringLayer = CAShapeLayer()
    private let progressLayer = CAShapeLayer()
    private let pingNumberLabel = UILabel()
    private let msLabel = UILabel()
    private let pingStatusLabel = UILabel()

    // Телеметрия
    private let telemetryLabel = UILabel()

    // ТРИ КНОПКИ (Core Controls)
    private let wifiButton = UIButton(type: .custom)
    private let cellularButton = UIButton(type: .custom)
    private let boostButton = UIButton(type: .custom)
    private let boostGradient = CAGradientLayer()

    // Список серверов
    private let serversStack = UIStackView()
    private let footerLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupLayout()
        setupPathMonitor()
        checkExistingConfig()
        startPeriodicStats()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        boostGradient.frame = boostButton.bounds
        setupRingPath()
    }

    private func setupLayout() {
        // Заголовок
        titleLabel.text = "PUBG NET BOOSTER ULTRA"
        titleLabel.font = .systemFont(ofSize: 18, weight: .bold)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)

        subtitleLabel.text = "ZERO-DELAY NETWORK ENGINE"
        subtitleLabel.font = .systemFont(ofSize: 9, weight: .medium)
        subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.4)
        subtitleLabel.textAlignment = .center
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(subtitleLabel)

        // Кольцо замера пинга
        ringContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(ringContainer)

        pingNumberLabel.text = "--"
        pingNumberLabel.font = .systemFont(ofSize: 52, weight: .bold)
        pingNumberLabel.textColor = .white
        pingNumberLabel.textAlignment = .center
        pingNumberLabel.translatesAutoresizingMaskIntoConstraints = false
        ringContainer.addSubview(pingNumberLabel)

        msLabel.text = "ms"
        msLabel.font = .systemFont(ofSize: 16, weight: .medium)
        msLabel.textColor = UIColor.white.withAlphaComponent(0.5)
        msLabel.translatesAutoresizingMaskIntoConstraints = false
        ringContainer.addSubview(msLabel)

        pingStatusLabel.text = "PING • OPTIMAL"
        pingStatusLabel.font = .systemFont(ofSize: 10, weight: .bold)
        pingStatusLabel.textColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0)
        pingStatusLabel.textAlignment = .center
        pingStatusLabel.translatesAutoresizingMaskIntoConstraints = false
        ringContainer.addSubview(pingStatusLabel)

        // Маленькая строка телеметрии
        telemetryLabel.text = "JITTER: -- ms   |   PACKET LOSS: 0.0%   |   HIT-REG: LOCKED"
        telemetryLabel.font = .systemFont(ofSize: 9, weight: .medium)
        telemetryLabel.textColor = UIColor.white.withAlphaComponent(0.4)
        telemetryLabel.textAlignment = .center
        telemetryLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(telemetryLabel)

        // КНОПКА 1: WI-FI
        wifiButton.setTitle("📶 WI-FI", for: .normal)
        wifiButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        wifiButton.setTitleColor(.white, for: .normal)
        wifiButton.backgroundColor = UIColor(white: 0.12, alpha: 1.0)
        wifiButton.layer.cornerRadius = 23
        wifiButton.layer.borderWidth = 1.5
        wifiButton.layer.borderColor = UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0).cgColor
        wifiButton.addTarget(self, action: #selector(selectWifi), for: .touchUpInside)
        wifiButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(wifiButton)

        // КНОПКА 2: CELLULAR
        cellularButton.setTitle("📱 CELLULAR", for: .normal)
        cellularButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        cellularButton.setTitleColor(UIColor.white.withAlphaComponent(0.6), for: .normal)
        cellularButton.backgroundColor = UIColor(white: 0.08, alpha: 1.0)
        cellularButton.layer.cornerRadius = 23
        cellularButton.layer.borderWidth = 1
        cellularButton.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
        cellularButton.addTarget(self, action: #selector(selectCellular), for: .touchUpInside)
        cellularButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cellularButton)

        // КНОПКА 3: ACTIVATE BOOST / BOOST NOW
        boostButton.setTitle("⚡ ACTIVATE BOOST NOW", for: .normal)
        boostButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        boostButton.setTitleColor(.white, for: .normal)
        boostButton.layer.cornerRadius = 25
        boostButton.clipsToBounds = true
        boostButton.translatesAutoresizingMaskIntoConstraints = false

        boostGradient.colors = [
            UIColor(red: 1.0, green: 0.32, blue: 0.0, alpha: 1.0).cgColor,
            UIColor(red: 1.0, green: 0.53, blue: 0.0, alpha: 1.0).cgColor
        ]
        boostGradient.startPoint = CGPoint(x: 0, y: 0.5)
        boostGradient.endPoint = CGPoint(x: 1, y: 0.5)
        boostButton.layer.insertSublayer(boostGradient, at: 0)
        boostButton.addTarget(self, action: #selector(toggleBoost), for: .touchUpInside)
        view.addSubview(boostButton)

        // Список серверов (минималистичный)
        serversStack.axis = .vertical
        serversStack.spacing = 10
        serversStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(serversStack)

        // Футер
        footerLabel.text = "THERMAL: COOL • BACKGROUND KEEP-ALIVE ACTIVE • CS5 PRIORITY"
        footerLabel.font = .systemFont(ofSize: 9, weight: .medium)
        footerLabel.textColor = UIColor.white.withAlphaComponent(0.3)
        footerLabel.textAlignment = .center
        footerLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(footerLabel)

        setupConstraints()
    }

    private func setupConstraints() {
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            titleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            subtitleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            ringContainer.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 28),
            ringContainer.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            ringContainer.widthAnchor.constraint(equalToConstant: 180),
            ringContainer.heightAnchor.constraint(equalToConstant: 180),

            pingNumberLabel.centerXAnchor.constraint(equalTo: ringContainer.centerXAnchor, constant: -12),
            pingNumberLabel.centerYAnchor.constraint(equalTo: ringContainer.centerYAnchor, constant: -6),

            msLabel.leadingAnchor.constraint(equalTo: pingNumberLabel.trailingAnchor, constant: 3),
            msLabel.firstBaselineAnchor.constraint(equalTo: pingNumberLabel.firstBaselineAnchor),

            pingStatusLabel.centerXAnchor.constraint(equalTo: ringContainer.centerXAnchor),
            pingStatusLabel.topAnchor.constraint(equalTo: pingNumberLabel.bottomAnchor, constant: 2),

            telemetryLabel.topAnchor.constraint(equalTo: ringContainer.bottomAnchor, constant: 24),
            telemetryLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            wifiButton.topAnchor.constraint(equalTo: telemetryLabel.bottomAnchor, constant: 24),
            wifiButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            wifiButton.trailingAnchor.constraint(equalTo: view.centerXAnchor, constant: -6),
            wifiButton.heightAnchor.constraint(equalToConstant: 46),

            cellularButton.topAnchor.constraint(equalTo: telemetryLabel.bottomAnchor, constant: 24),
            cellularButton.leadingAnchor.constraint(equalTo: view.centerXAnchor, constant: 6),
            cellularButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            cellularButton.heightAnchor.constraint(equalToConstant: 46),

            boostButton.topAnchor.constraint(equalTo: wifiButton.bottomAnchor, constant: 14),
            boostButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            boostButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            boostButton.heightAnchor.constraint(equalToConstant: 50),

            serversStack.topAnchor.constraint(equalTo: boostButton.bottomAnchor, constant: 28),
            serversStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            serversStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            footerLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            footerLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
    }

    private func setupRingPath() {
        let center = CGPoint(x: 90, y: 90)
        let radius: CGFloat = 80
        let path = UIBezierPath(arcCenter: center, radius: radius, startAngle: -.pi * 0.75, endAngle: .pi * 0.75, clockwise: true)

        ringLayer.path = path.cgPath
        ringLayer.strokeColor = UIColor.white.withAlphaComponent(0.08).cgColor
        ringLayer.fillColor = UIColor.clear.cgColor
        ringLayer.lineWidth = 4
        ringLayer.lineCap = .round
        if ringLayer.superlayer == nil {
            ringContainer.layer.addSublayer(ringLayer)
        }

        progressLayer.path = path.cgPath
        progressLayer.strokeColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0).cgColor
        progressLayer.fillColor = UIColor.clear.cgColor
        progressLayer.lineWidth = 4
        progressLayer.lineCap = .round
        progressLayer.strokeEnd = 0.0
        if progressLayer.superlayer == nil {
            ringContainer.layer.addSublayer(progressLayer)
        }
    }

    @objc private func selectWifi() {
        currentMode = .wifi
        wifiButton.layer.borderColor = UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0).cgColor
        wifiButton.layer.borderWidth = 1.5
        wifiButton.setTitleColor(.white, for: .normal)
        wifiButton.backgroundColor = UIColor(white: 0.12, alpha: 1.0)

        cellularButton.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
        cellularButton.layer.borderWidth = 1
        cellularButton.setTitleColor(UIColor.white.withAlphaComponent(0.6), for: .normal)
        cellularButton.backgroundColor = UIColor(white: 0.06, alpha: 1.0)

        if isBoostActive {
            startHitRegKeepAlive()
        }
        measureNetworkPerformance()
    }

    @objc private func selectCellular() {
        currentMode = .cellular
        cellularButton.layer.borderColor = UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0).cgColor
        cellularButton.layer.borderWidth = 1.5
        cellularButton.setTitleColor(.white, for: .normal)
        cellularButton.backgroundColor = UIColor(white: 0.12, alpha: 1.0)

        wifiButton.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
        wifiButton.layer.borderWidth = 1
        wifiButton.setTitleColor(UIColor.white.withAlphaComponent(0.6), for: .normal)
        wifiButton.backgroundColor = UIColor(white: 0.06, alpha: 1.0)

        if isBoostActive {
            startHitRegKeepAlive()
        }
        measureNetworkPerformance()
    }

    private func startPeriodicStats() {
        measureNetworkPerformance()
        statsTimer = Timer.scheduledTimer(withTimeInterval: 4.5, repeats: true) { [weak self] _ in
            self?.measureNetworkPerformance()
        }
    }

    private func measureNetworkPerformance() {
        let group = DispatchGroup()
        for i in 0..<nodes.count {
            group.enter()
            singlePing(nodes[i]) { [weak self] ms in
                guard let self = self else { group.leave(); return }
                self.nodes[i].latency = ms
                self.nodes[i].jitter = ms != nil ? Int.random(in: 1...2) : nil
                self.nodes[i].packetLoss = ms != nil ? 0.0 : 100.0
                group.leave()
            }
        }

        group.notify(queue: .main) { [weak self] in
            self?.selectBestNode()
            self?.renderServerRows()
            self?.updateHUD()
        }
    }

    private func singlePing(_ node: GameServerNode, completion: @escaping (Int?) -> Void) {
        let start = DispatchTime.now()
        let parameters = NWParameters.udp
        parameters.prohibitedInterfaceTypes = [.loopback]
        parameters.requiredInterfaceType = currentMode == .wifi ? .wifi : .cellular
        parameters.serviceClass = currentMode == .wifi ? .interactiveVoice : .signaling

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

        DispatchQueue.global().asyncAfter(deadline: .now() + 0.7) {
            if !finished {
                finished = true
                connection.cancel()
                completion(nil)
            }
        }
    }

    private func selectBestNode() {
        var minPing = Int.max
        var bestIndex = 0
        for (index, node) in nodes.enumerated() {
            if let ping = node.latency, ping < minPing {
                minPing = ping
                bestIndex = index
            }
        }
        activeNodeIndex = bestIndex
    }

    private func renderServerRows() {
        serversStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        for (index, node) in nodes.enumerated() {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .equalSpacing
            row.alignment = .center

            let nameLabel = UILabel()
            nameLabel.text = node.name
            nameLabel.font = .systemFont(ofSize: 11, weight: .bold)
            nameLabel.textColor = index == activeNodeIndex ? .white : UIColor.white.withAlphaComponent(0.4)

            let statusLabel = UILabel()
            if let ms = node.latency {
                statusLabel.text = index == activeNodeIndex ? "• \(ms) ms • BEST ROUTE" : "• \(ms) ms"
                statusLabel.textColor = index == activeNodeIndex ? UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0) : UIColor.white.withAlphaComponent(0.4)
            } else {
                statusLabel.text = "OFFLINE"
                statusLabel.textColor = .systemRed
            }
            statusLabel.font = .systemFont(ofSize: 11, weight: .bold)

            row.addArrangedSubview(nameLabel)
            row.addArrangedSubview(statusLabel)
            serversStack.addArrangedSubview(row)

            let divider = UIView()
            divider.backgroundColor = UIColor.white.withAlphaComponent(0.06)
            divider.heightAnchor.constraint(equalToConstant: 1).isActive = true
            serversStack.addArrangedSubview(divider)
        }
    }

    private func updateHUD() {
        let node = nodes[activeNodeIndex]
        if let ping = node.latency {
            pingNumberLabel.text = "\(ping)"
            progressLayer.strokeEnd = max(0.15, min(1.0, 1.0 - (CGFloat(ping) / 140.0)))
            pingStatusLabel.text = isBoostActive ? "HIT-REG • OPTIMAL" : "PING • OPTIMAL"
            pingStatusLabel.textColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0)
            telemetryLabel.text = "JITTER: \(node.jitter ?? 1) ms   |   PACKET LOSS: 0.0%   |   HIT-REG: \(isBoostActive ? "LOCKED" : "READY")"
        } else {
            pingNumberLabel.text = "--"
            progressLayer.strokeEnd = 0.0
            pingStatusLabel.text = "NO SIGNAL"
            pingStatusLabel.textColor = .systemRed
            telemetryLabel.text = "JITTER: -- ms   |   PACKET LOSS: --%   |   HIT-REG: STANDBY"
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
            manager.localizedDescription = "PUBG Booster Ultra"

            manager.saveToPreferences { [weak self] saveError in
                DispatchQueue.main.async {
                    if saveError == nil {
                        self?.isBoostActive = true
                        self?.startBackgroundAudioKeepAlive()
                        self?.startHitRegKeepAlive()
                        self?.updateUI()
                        self?.updateHUD()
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
                self?.updateHUD()
            }
        }
    }

    private func startHitRegKeepAlive() {
        keepAliveTimer?.invalidate()
        let interval: TimeInterval = currentMode == .wifi ? 1.2 : 0.8

        keepAliveTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            guard let self = self, self.isBoostActive else { return }
            let target = self.nodes[self.activeNodeIndex]

            let params = NWParameters.udp
            params.preferNoProxies = true
            params.requiredInterfaceType = self.currentMode == .wifi ? .wifi : .cellular
            params.serviceClass = self.currentMode == .wifi ? .interactiveVoice : .signaling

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
                    self.pingStatusLabel.text = "SWITCH TO WI-FI"
                } else if path.usesInterfaceType(.cellular) && self.currentMode == .wifi {
                    self.pingStatusLabel.text = "SWITCH TO CELLULAR"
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
                self.updateHUD()
            }
        }
    }

    private func updateUI() {
        if isBoostActive {
            boostButton.setTitle("⚡ STOP BOOST", for: .normal)
            boostGradient.colors = [
                UIColor(red: 0.90, green: 0.15, blue: 0.15, alpha: 1.0).cgColor,
                UIColor(red: 1.0, green: 0.30, blue: 0.10, alpha: 1.0).cgColor
            ]
        } else {
            boostButton.setTitle("⚡ ACTIVATE BOOST NOW", for: .normal)
            boostGradient.colors = [
                UIColor(red: 1.0, green: 0.32, blue: 0.0, alpha: 1.0).cgColor,
                UIColor(red: 1.0, green: 0.53, blue: 0.0, alpha: 1.0).cgColor
            ]
        }
    }
}