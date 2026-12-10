import UIKit
import Darwin

class ViewController: UIViewController {

    // Элементы интерфейса
    private let titleLabel = UILabel()
    private let statsContainer = UIView()
    private let diskLabel = UILabel()
    private let ramLabel = UILabel()
    private let freedLabel = UILabel()
    private let progressView = UIProgressView(progressViewStyle: .default)
    private let statusLabel = UILabel()
    private let deepCleanButton = UIButton(type: .system)
    private let ramCleanButton = UIButton(type: .system)
    private let footerLabel = UILabel()

    private var isCleaning = false

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        updateSystemStats()
    }

    // MARK: - Настройка интерфейса
    private func setupUI() {
        view.backgroundColor = .black

        titleLabel.text = "SYSTEM CLEANER"
        titleLabel.font = .monospacedSystemFont(ofSize: 24, weight: .black)
        titleLabel.textColor = .systemGreen
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)

        statsContainer.backgroundColor = UIColor.white.withAlphaComponent(0.1)
        statsContainer.layer.cornerRadius = 12
        statsContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statsContainer)

        let statsStack = UIStackView(arrangedSubviews: [diskLabel, ramLabel, freedLabel])
        statsStack.axis = .vertical
        statsStack.spacing = 10
        statsStack.translatesAutoresizingMaskIntoConstraints = false
        statsContainer.addSubview(statsStack)

        [diskLabel, ramLabel].forEach {
            $0.font = .monospacedSystemFont(ofSize: 15, weight: .regular)
            $0.textColor = .white
        }

        freedLabel.font = .monospacedSystemFont(ofSize: 15, weight: .bold)
        freedLabel.textColor = .systemGreen
        freedLabel.isHidden = true

        progressView.progressTintColor = .systemGreen
        progressView.trackTintColor = UIColor.white.withAlphaComponent(0.2)
        progressView.progress = 0.0
        progressView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(progressView)

        statusLabel.text = "Система готова к очистке"
        statusLabel.font = .systemFont(ofSize: 13)
        statusLabel.textColor = .lightGray
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)

        deepCleanButton.setTitle("🔥 ТОТАЛЬНАЯ ОЧИСТКА", for: .normal)
        deepCleanButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .bold)
        deepCleanButton.setTitleColor(.black, for: .normal)
        deepCleanButton.backgroundColor = .systemGreen
        deepCleanButton.layer.cornerRadius = 12
        deepCleanButton.addTarget(self, action: #selector(startDeepClean), for: .touchUpInside)
        deepCleanButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(deepCleanButton)

        ramCleanButton.setTitle("🧠 ОЧИСТИТЬ ОЗУ (RAM)", for: .normal)
        ramCleanButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        ramCleanButton.setTitleColor(.systemGreen, for: .normal)
        ramCleanButton.layer.cornerRadius = 12
        ramCleanButton.layer.borderWidth = 1
        ramCleanButton.layer.borderColor = UIColor.systemGreen.cgColor
        ramCleanButton.addTarget(self, action: #selector(cleanRAMOnly), for: .touchUpInside)
        ramCleanButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(ramCleanButton)

        footerLabel.text = "Очистка кэша работает через системный триггер CacheDelete."
        footerLabel.font = .systemFont(ofSize: 11)
        footerLabel.textColor = .gray
        footerLabel.textAlignment = .center
        footerLabel.numberOfLines = 0
        footerLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(footerLabel)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            statsContainer.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 25),
            statsContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            statsContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            statsStack.topAnchor.constraint(equalTo: statsContainer.topAnchor, constant: 16),
            statsStack.bottomAnchor.constraint(equalTo: statsContainer.bottomAnchor, constant: -16),
            statsStack.leadingAnchor.constraint(equalTo: statsContainer.leadingAnchor, constant: 16),
            statsStack.trailingAnchor.constraint(equalTo: statsContainer.trailingAnchor, constant: -16),

            progressView.topAnchor.constraint(equalTo: statsContainer.bottomAnchor, constant: 30),
            progressView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 30),
            progressView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -30),

            statusLabel.topAnchor.constraint(equalTo: progressView.bottomAnchor, constant: 10),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            deepCleanButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 30),
            deepCleanButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            deepCleanButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            deepCleanButton.heightAnchor.constraint(equalToConstant: 54),

            ramCleanButton.topAnchor.constraint(equalTo: deepCleanButton.bottomAnchor, constant: 15),
            ramCleanButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            ramCleanButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            ramCleanButton.heightAnchor.constraint(equalToConstant: 50),

            footerLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -15),
            footerLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            footerLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20)
        ])
    }

    private func updateSystemStats() {
        diskLabel.text = "Свободно на диске: \(getFreeDiskSpaceString())"
        ramLabel.text = "Свободно ОЗУ: \(getFreeRAMString())"
    }

    private func setButtonsEnabled(_ enabled: Bool) {
        isCleaning = !enabled
        deepCleanButton.isEnabled = enabled
        ramCleanButton.isEnabled = enabled
        deepCleanButton.backgroundColor = enabled ? .systemGreen : .darkGray
    }

    // MARK: - Логика глубокой очистки
    @objc private func startDeepClean() {
        guard !isCleaning else { return }
        setButtonsEnabled(false)
        freedLabel.isHidden = true

        let initialBytes = getFreeDiskSpaceBytes()
        statusLabel.text = "1/3: Очистка временных файлов..."
        progressView.setProgress(0.2, animated: true)

        DispatchQueue.global(qos: .userInitiated).async {
            self.clearAppTempDirectory()

            DispatchQueue.main.async {
                self.statusLabel.text = "2/3: Запуск системного триггера CacheDelete..."
                self.progressView.setProgress(0.5, animated: true)
            }

            self.triggerSystemCacheDelete(freeBytes: initialBytes)

            DispatchQueue.main.async {
                self.statusLabel.text = "3/3: Оптимизация оперативной памяти..."
                self.progressView.setProgress(0.8, animated: true)
            }

            self.allocateAndReleaseRAM()

            let finalBytes = self.getFreeDiskSpaceBytes()
            let diff = max(0, finalBytes - initialBytes)

            DispatchQueue.main.async {
                self.progressView.setProgress(1.0, animated: true)
                self.setButtonsEnabled(true)
                self.statusLabel.text = "Очистка завершена!"
                self.updateSystemStats()

                let freedStr = ByteCountFormatter.string(fromByteCount: diff, countStyle: .file)
                self.freedLabel.text = "Освобождено: \(freedStr)"
                self.freedLabel.isHidden = false
            }
        }
    }

    // MARK: - Очистка ОЗУ
    @objc private func cleanRAMOnly() {
        guard !isCleaning else { return }
        setButtonsEnabled(false)
        statusLabel.text = "Выгрузка фоновых процессов из ОЗУ..."
        progressView.setProgress(0.4, animated: true)

        DispatchQueue.global(qos: .userInitiated).async {
            self.allocateAndReleaseRAM()

            DispatchQueue.main.async {
                self.progressView.setProgress(1.0, animated: true)
                self.setButtonsEnabled(true)
                self.statusLabel.text = "Оперативная память оптимизирована"
                self.updateSystemStats()
            }
        }
    }

    private func allocateAndReleaseRAM() {
        var memoryChunks: [UnsafeMutableRawPointer] = []
        let chunkSize = 50 * 1024 * 1024 // 50 МБ

        for _ in 0..<15 {
            if let ptr = malloc(chunkSize) {
                memset(ptr, 0, chunkSize)
                memoryChunks.append(ptr)
                usleep(50000)
            } else {
                break
            }
        }

        for ptr in memoryChunks {
            free(ptr)
        }
        memoryChunks.removeAll()
    }

    private func triggerSystemCacheDelete(freeBytes: Int64) {
        let tempDir = FileManager.default.temporaryDirectory
        let dummyFile = tempDir.appendingPathComponent("system_cache_purge.dat")

        let targetFill = max(0, freeBytes - (500 * 1024 * 1024))
        let chunk = Data(count: 10 * 1024 * 1024)

        FileManager.default.createFile(atPath: dummyFile.path, contents: nil)
        if let fileHandle = try? FileHandle(forWritingTo: dummyFile) {
            var written: Int64 = 0
            while written < targetFill {
                autoreleasepool {
                    fileHandle.write(chunk)
                    written += Int64(chunk.count)
                }
            }
            try? fileHandle.close()
        }

        try? FileManager.default.removeItem(at: dummyFile)
    }

    private func clearAppTempDirectory() {
        let tempDir = FileManager.default.temporaryDirectory
        if let files = try? FileManager.default.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil) {
            for file in files {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    // MARK: - Системная информация
    private func getFreeDiskSpaceBytes() -> Int64 {
        let url = URL(fileURLWithPath: NSHomeDirectory() as String)
        if let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let capacity = values.volumeAvailableCapacityForImportantUsage {
            return capacity
        }
        return 0
    }

    private func getFreeDiskSpaceString() -> String {
        return ByteCountFormatter.string(fromByteCount: getFreeDiskSpaceBytes(), countStyle: .file)
    }

    private func getFreeRAMString() -> String {
        var pageSize: vm_size_t = 0
        let hostPort: mach_port_t = mach_host_self()
        var hostSize: mach_msg_type_number_t = mach_msg_type_number_t(MemoryLayout<vm_statistics_data_t>.size / MemoryLayout<integer_t>.size)
        host_page_size(hostPort, &pageSize)

        var vmStat = vm_statistics_data_t()
        let status = withUnsafeMutablePointer(to: &vmStat) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(hostSize)) {
                host_statistics(hostPort, HOST_VM_INFO, $0, &hostSize)
            }
        }

        if status == KERN_SUCCESS {
            let freeMem = Int64(vmStat.free_count) * Int64(pageSize)
            return ByteCountFormatter.string(fromByteCount: freeMem, countStyle: .memory)
        }
        return "Неизвестно"
    }
}

// MARK: - Точка входа приложения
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