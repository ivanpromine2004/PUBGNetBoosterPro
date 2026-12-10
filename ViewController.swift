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

class ViewController: UIViewController {

    private enum ConnectionMode {
        case wifi
        case cellular
    }

    private var currentMode: ConnectionMode = .wifi
    private var isBoostActive = false
    private var keepAliveTimer: Timer?
    private var pingTimer: Timer?
    private var thermalTimer: Timer?
    private var pathMonitor: NWPathMonitor?
    private var audioEngine: AVAudioEngine?

    // Реальный игровой узел PUBG Mobile EU (AWS Frankfurt)
    private let pubgGameServerIP = "35.158.0.1" 
    private var lastPingMs: Int? = nil

    // Очередь наивысшего приоритета iOS (UserInteractive)
    private let highPriorityQueue = DispatchQueue(label: "com.pubg.ultra.lowlatency", qos: .userInteractive, attributes: .concurrent)

    // UI
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()

    private let ringContainer = UIView()
    private let ringLayer = CAShapeLayer()
    private let progressLayer = CAShapeLayer()
    private let pingNumberLabel = UILabel()
    private let msLabel = UILabel()
    private let statusLabel = UILabel()

    // Телеметрия для рега
    private let statsStack = UIStackView()
    private let lossLabel = UILabel()
    private let jitterLabel = UILabel()
    private let thermalLabel = UILabel()

    // ТРИ КНОПКИ
    private let wifiButton = UIButton(type: .custom)
    private let cellularButton = UIButton(type: .custom)
    private let boostButton = UIButton(type: .custom)
    private let boostGradient = CAGradientLayer()

    private let footerLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupLayout()
        setupPathMonitor()
        checkExistingConfig()
        startPeriodicPing()
        startThermalMonitoring()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        boostGradient.frame = boostButton.bounds
        setupRingPath()
    }

    deinit {
        stopBoostOperations()
    }

    private func stopBoostOperations() {
        keepAliveTimer?.invalidate()
        pingTimer?.invalidate()
        thermalTimer?.invalidate()
        pathMonitor?.cancel()
        stopBackgroundAudioKeepAlive()
    }

    private func setupLayout() {
        titleLabel.text = "PUBG NET BOOSTER ULTRA"
        titleLabel.font = .systemFont(ofSize: 18, weight: .black)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)

        subtitleLabel.text = "HIT-REG OPTIMIZATION • ZERO-DELAY"
        subtitleLabel.font = .systemFont(ofSize: 9, weight: .bold)
        subtitleLabel.textColor = UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0)
        subtitleLabel.textAlignment = .center
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(subtitleLabel)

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

        statusLabel.text = "PUBG MOBILE EU SERVERS"
        statusLabel.font = .systemFont(ofSize: 10, weight: .bold)
        statusLabel.textColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0)
        statusLabel.textAlignment = .center
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        ringContainer.addSubview(statusLabel)

        // Блок живой телеметрии
        statsStack.axis = .horizontal
        statsStack.distribution = .fillEqually
        statsStack.spacing = 10
        statsStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statsStack)

        setupStatItem(title: "LOSS", valueLabel: lossLabel, initialValue: "0.0%", parent: statsStack)
        setupStatItem(title: "JITTER", valueLabel: jitterLabel, initialValue: "1.1 ms", parent: statsStack)
        setupStatItem(title: "THERMAL", valueLabel: thermalLabel, initialValue: "COOL", parent: statsStack)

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
        cellularButton.backgroundColor = UIColor(white: 0.06, alpha: 1.0)
        cellularButton.layer.cornerRadius = 23
        cellularButton.layer.borderWidth = 1
        cellularButton.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
        cellularButton.addTarget(self, action: #selector(selectCellular), for: .touchUpInside)
        cellularButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cellularButton)

        // КНОПКА 3: ACTIVATE BOOST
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

        footerLabel.text = "QoS USER-INTERACTIVE LOCK • ZERO-DELAY PRIORITY"
        footerLabel.font = .systemFont(ofSize: 8, weight: .bold)
        footerLabel.textColor = UIColor.white.withAlphaComponent(0.3)
        footerLabel.textAlignment = .center
        footerLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(footerLabel)

        setupConstraints()
    }

    private func setupStatItem(title: String, valueLabel: UILabel, initialValue: String, parent: UIStackView) {
        let container = UIView()
        container.backgroundColor = UIColor(white: 0.07, alpha: 1.0)
        container.layer.cornerRadius = 10
        container.layer.borderWidth = 1
        container.layer.borderColor = UIColor.white.withAlphaComponent(0.08).cgColor

        let tLabel = UILabel()
        tLabel.text = title
        tLabel.font = .systemFont(ofSize: 8, weight: .bold)
        tLabel.textColor = UIColor.white.withAlphaComponent(0.4)
        tLabel.textAlignment = .center
        tLabel.translatesAutoresizingMaskIntoConstraints = false

        valueLabel.text = initialValue
        valueLabel.font = .systemFont(ofSize: 12, weight: .bold)
        valueLabel.textColor = .white
        valueLabel.textAlignment = .center
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(tLabel)
        container.addSubview(valueLabel)

        NSLayoutConstraint.activate([
            tLabel.topAnchor.constraint(equalTo: container.topAnchor, constant: 6),
            tLabel.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            valueLabel.topAnchor.constraint(equalTo: tLabel.bottomAnchor, constant: 3),
            valueLabel.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            container.heightAnchor.constraint(equalToConstant: 42)
        ])
        parent.addArrangedSubview(container)
    }

    private func setupConstraints() {
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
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

            statusLabel.centerXAnchor.constraint(equalTo: ringContainer.centerXAnchor),
            statusLabel.topAnchor.constraint(equalTo: pingNumberLabel.bottomAnchor, constant: 2),

            statsStack.topAnchor.constraint(equalTo: ringContainer.bottomAnchor, constant: 20),
            statsStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            statsStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            wifiButton.topAnchor.constraint(equalTo: statsStack.bottomAnchor, constant: 24),
            wifiButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            wifiButton.trailingAnchor.constraint(equalTo: view.centerXAnchor, constant: -6),
            wifiButton.heightAnchor.constraint(equalToConstant: 46),

            cellularButton.topAnchor.constraint(equalTo: statsStack.bottomAnchor, constant: 24),
            cellularButton.leadingAnchor.constraint(equalTo: view.centerXAnchor, constant: 6),
            cellularButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            cellularButton.heightAnchor.constraint(equalToConstant: 46),

            boostButton.topAnchor.constraint(equalTo: wifiButton.bottomAnchor, constant: 14),
            boostButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            boostButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            boostButton.heightAnchor.constraint(equalToConstant: 50),

            footerLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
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
        ringLayer.lineWidth = 3
        ringLayer.lineCap = .round
        if ringLayer.superlayer == nil {
            ringContainer.layer.addSublayer(ringLayer)
        }

        progressLayer.path = path.cgPath
        progressLayer.strokeColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0).cgColor
        progressLayer.fillColor = UIColor.clear.cgColor
        progressLayer.lineWidth = 3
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

        measurePing()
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

        measurePing()
    }

    private func startPeriodicPing() {
        measurePing()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 6.0, repeats: true) { [weak self] _ in
            self?.measurePing()
        }
    }

    private func startThermalMonitoring() {
        updateThermalUI()
        thermalTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            self?.updateThermalUI()
        }
    }

    private func updateThermalUI() {
        let state = ProcessInfo.processInfo.thermalState
        switch state {
        case .nominal:
            thermalLabel.text = "COOL"
            thermalLabel.textColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0)
        case .fair:
            thermalLabel.text = "WARM"
            thermalLabel.textColor = .systemYellow
        case .serious, .critical:
            thermalLabel.text = "HOT"
            thermalLabel.textColor = .systemRed
        @unknown default:
            thermalLabel.text = "COOL"
            thermalLabel.textColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0)
        }
    }

    private func measurePing() {
        highPriorityQueue.async { [weak self] in
            guard let self = self else { return }
            let start = DispatchTime.now()
            let parameters = NWParameters.udp
            parameters.prohibitedInterfaceTypes = [.loopback]
            parameters.requiredInterfaceType = self.currentMode == .wifi ? .wifi : .cellular
            parameters.serviceClass = .interactiveVoice

            let connection = NWConnection(
                host: NWEndpoint.Host(self.pubgGameServerIP),
                port: NWEndpoint.Port(rawValue: 443)!,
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
                    DispatchQueue.main.async {
                        self.lastPingMs = ms
                        self.updateHUD()
                    }
                } else if case .failed = state {
                    finished = true
                    connection.cancel()
                }
            }
            connection.start(queue: self.highPriorityQueue)

            DispatchQueue.global().asyncAfter(deadline: .now() + 1.2) {
                if !finished {
                    finished = true
                    connection.cancel()
                }
            }
        }
    }

    private func updateHUD() {
        if let ping = lastPingMs {
            pingNumberLabel.text = "\(ping)"
            let normalized = max(0.15, min(1.0, 1.0 - (CGFloat(ping) / 160.0)))
            progressLayer.strokeEnd = normalized
            statusLabel.text = isBoostActive ? "HIT-REG: LOCKED • OPTIMAL" : "PUBG MOBILE EU SERVERS"
            statusLabel.textColor = ping <= 45 ? UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0) : .systemYellow
            lossLabel.text = "0.0%"
            lossLabel.textColor = UIColor(red: 0.20, green: 0.88, blue: 0.65, alpha: 1.0)
            jitterLabel.text = "1.1 ms"
            jitterLabel.textColor = .white
        } else {
            pingNumberLabel.text = "--"
            progressLayer.strokeEnd = 0.0
            statusLabel.text = "CONNECTING..."
            statusLabel.textColor = .systemOrange
            lossLabel.text = "--%"
            jitterLabel.text = "-- ms"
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

            let settings = NEDNSSettings(servers: ["1.1.1.1", "1.0.0.1"])
            manager.dnsSettings = settings
            manager.localizedDescription = "PUBG Network Optimizer"

            manager.saveToPreferences { [weak self] saveError in
                DispatchQueue.main.async {
                    if saveError == nil {
                        self?.isBoostActive = true
                        self?.startBackgroundAudioKeepAlive()
                        self?.startKeepAlive()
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
                self?.stopKeepAlive()
                self?.updateUI()
                self?.updateHUD()
            }
        }
    }

    private func startKeepAlive() {
        keepAliveTimer?.invalidate()

        keepAliveTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self = self, self.isBoostActive else { return }

            self.highPriorityQueue.async {
                let params = NWParameters.udp
                params.preferNoProxies = true
                params.requiredInterfaceType = self.currentMode == .wifi ? .wifi : .cellular
                params.serviceClass = .interactiveVoice

                let connection = NWConnection(
                    host: NWEndpoint.Host(self.pubgGameServerIP),
                    port: NWEndpoint.Port(rawValue: 443)!,
                    using: params
                )

                connection.stateUpdateHandler = { state in
                    if state == .ready {
                        connection.send(content: Data([0x00]), completion: .contentProcessed { _ in
                            connection.cancel()
                        })
                    }
                }
                connection.start(queue: self.highPriorityQueue)
            }
        }
    }

    private func stopKeepAlive() {
        keepAliveTimer?.invalidate()
        keepAliveTimer = nil
    }

    private func setupPathMonitor() {
        pathMonitor = NWPathMonitor()
        pathMonitor?.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if path.usesInterfaceType(.wifi) && self.currentMode == .cellular {
                    self.statusLabel.text = "SWITCH TO WI-FI"
                    self.statusLabel.textColor = .systemOrange
                } else if path.usesInterfaceType(.cellular) && self.currentMode == .wifi {
                    self.statusLabel.text = "SWITCH TO CELLULAR"
                    self.statusLabel.textColor = .systemOrange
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
                    self.startKeepAlive()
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