import UIKit
import Vision
import PhotosUI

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

// MARK: - Модели данных
enum DietGoal: String, CaseIterable {
    case bulk = "НАБОР (+450)"
    case cut = "СУШКА (-400)"
    case maintain = "ПОДДЕРЖАНИЕ"
}

struct Meal: Codable {
    let name: String
    let details: String
    let calories: Int
    let protein: Int
    let fat: Int
    let carbs: Int
}

struct RecognizedFood {
    let dishName: String
    let category: String // "dairy", "fried", "grain", "general"
    let baseCal100g: Double
    let baseP100g: Double
    let baseF100g: Double
    let baseC100g: Double
    let defaultGrams: Double
    let extraParamTitle: String
    let extraParamDefault: Double
}

class ViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    // Опционально: можешь вписать сюда свой бесплатный ключ Google AI Studio (AIza...), 
    // тогда у всех пользователей заработает ещё и облачный Gemini. Если оставить пустым — работает встроенный Apple Vision AI.
    private let sharedGeminiKey = ""

    // Параметры пользователя
    private var weight: Double = 66.0
    private var height: Double = 176.0
    private var age: Int = 18
    private var currentGoal: DietGoal = .bulk

    private var targetCalories: Int = 2750
    private var targetProtein: Int = 140
    private var targetFat: Int = 75
    private var targetCarbs: Int = 360

    private var meals: [Meal] = []

    // UI (Minimalist Pure Black)
    private let titleLabel = UILabel()
    private let settingsBtn = UIButton(type: .system)
    private let goalSegment = UISegmentedControl(items: DietGoal.allCases.map { $0.rawValue })

    private let ringContainer = UIView()
    private let trackLayer = CAShapeLayer()
    private let progressLayer = CAShapeLayer()
    private let calValueLabel = UILabel()
    private let kcalSubLabel = UILabel()
    private let remainingLabel = UILabel()

    private let macrosSummaryLabel = UILabel()

    private let cameraBtn = UIButton(type: .system)
    private let galleryBtn = UIButton(type: .system)
    private let manualBtn = UIButton(type: .system)

    private let logHeaderLabel = UILabel()
    private let tableView = UITableView()
    private let loaderView = UIActivityIndicatorView(style: .large)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        loadSavedState()
        recalculateTargets()
        setupUI()
        updateUI()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        drawRing()
    }

    // MARK: - Сохранение и расчёт норм
    private func loadSavedState() {
        if let data = UserDefaults.standard.data(forKey: "kbju_meals_v3"),
           let saved = try? JSONDecoder().decode([Meal].self, from: data) {
            meals = saved
        }
        let w = UserDefaults.standard.double(forKey: "user_weight")
        if w > 0 { weight = w }
        let h = UserDefaults.standard.double(forKey: "user_height")
        if h > 0 { height = h }
        let a = UserDefaults.standard.integer(forKey: "user_age")
        if a > 0 { age = a }
    }

    private func saveMeals() {
        if let data = try? JSONEncoder().encode(meals) {
            UserDefaults.standard.set(data, forKey: "kbju_meals_v3")
        }
    }

    private func recalculateTargets() {
        let bmr = (10 * weight) + (6.25 * height) - (5 * Double(age)) + 5
        let tdee = Int(bmr * 1.55)

        switch currentGoal {
        case .bulk:
            targetCalories = tdee + 450
            targetProtein = Int(weight * 2.0)
            targetFat = Int(weight * 1.0)
            targetCarbs = max(60, (targetCalories - (targetProtein * 4) - (targetFat * 9)) / 4)
        case .cut:
            targetCalories = tdee - 400
            targetProtein = Int(weight * 2.2)
            targetFat = Int(weight * 0.85)
            targetCarbs = max(50, (targetCalories - (targetProtein * 4) - (targetFat * 9)) / 4)
        case .maintain:
            targetCalories = tdee
            targetProtein = Int(weight * 1.8)
            targetFat = Int(weight * 0.95)
            targetCarbs = max(50, (targetCalories - (targetProtein * 4) - (targetFat * 9)) / 4)
        }
    }

    // MARK: - Интерфейс
    private func setupUI() {
        titleLabel.text = "KBJU"
        titleLabel.font = .systemFont(ofSize: 17, weight: .bold)
        titleLabel.textColor = .white
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)

        settingsBtn.setTitle("⚙️", for: .normal)
        settingsBtn.titleLabel?.font = .systemFont(ofSize: 18)
        settingsBtn.addTarget(self, action: #selector(openSettingsMenu), for: .touchUpInside)
        settingsBtn.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(settingsBtn)

        goalSegment.selectedSegmentIndex = 0
        goalSegment.backgroundColor = UIColor(white: 0.08, alpha: 1.0)
        goalSegment.selectedSegmentTintColor = UIColor(white: 0.18, alpha: 1.0)
        goalSegment.setTitleTextAttributes([.foregroundColor: UIColor.gray, .font: UIFont.systemFont(ofSize: 10, weight: .bold)], for: .normal)
        goalSegment.setTitleTextAttributes([.foregroundColor: UIColor(red: 1.0, green: 0.55, blue: 0.0, alpha: 1.0), .font: UIFont.systemFont(ofSize: 10, weight: .bold)], for: .selected)
        goalSegment.addTarget(self, action: #selector(goalChanged), for: .valueChanged)
        goalSegment.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(goalSegment)

        ringContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(ringContainer)

        calValueLabel.text = "0"
        calValueLabel.font = .systemFont(ofSize: 44, weight: .light)
        calValueLabel.textColor = .white
        calValueLabel.textAlignment = .center
        calValueLabel.translatesAutoresizingMaskIntoConstraints = false
        ringContainer.addSubview(calValueLabel)

        kcalSubLabel.text = "ккал"
        kcalSubLabel.font = .systemFont(ofSize: 13, weight: .regular)
        kcalSubLabel.textColor = .gray
        kcalSubLabel.translatesAutoresizingMaskIntoConstraints = false
        ringContainer.addSubview(kcalSubLabel)

        remainingLabel.text = "осталось 2750 • цель 2750"
        remainingLabel.font = .systemFont(ofSize: 10, weight: .medium)
        remainingLabel.textColor = UIColor.white.withAlphaComponent(0.5)
        remainingLabel.translatesAutoresizingMaskIntoConstraints = false
        ringContainer.addSubview(remainingLabel)

        macrosSummaryLabel.text = "Б: 0г / 140г  •  У: 0г / 360г  •  Ж: 0г / 75г"
        macrosSummaryLabel.font = .systemFont(ofSize: 11, weight: .medium)
        macrosSummaryLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        macrosSummaryLabel.textAlignment = .center
        macrosSummaryLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(macrosSummaryLabel)

        let btnStack = UIStackView(arrangedSubviews: [cameraBtn, galleryBtn, manualBtn])
        btnStack.axis = .horizontal
        btnStack.distribution = .fillEqually
        btnStack.spacing = 10
        btnStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(btnStack)

        styleMinimalButton(cameraBtn, title: "📷 КАМЕРА", action: #selector(openCamera))
        styleMinimalButton(galleryBtn, title: "🖼 ГАЛЕРЕЯ", action: #selector(openGallery))
        styleMinimalButton(manualBtn, title: "✏️ ВРУЧНУЮ", action: #selector(openManualEntry))

        logHeaderLabel.text = "ДНЕВНИК ЗА СЕГОДНЯ"
        logHeaderLabel.font = .systemFont(ofSize: 10, weight: .bold)
        logHeaderLabel.textColor = .darkGray
        logHeaderLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(logHeaderLabel)

        tableView.backgroundColor = .black
        tableView.separatorColor = UIColor.white.withAlphaComponent(0.08)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        loaderView.color = .white
        loaderView.hidesWhenStopped = true
        loaderView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(loaderView)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            titleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            settingsBtn.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            settingsBtn.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            goalSegment.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 16),
            goalSegment.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            goalSegment.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            goalSegment.heightAnchor.constraint(equalToConstant: 34),

            ringContainer.topAnchor.constraint(equalTo: goalSegment.bottomAnchor, constant: 24),
            ringContainer.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            ringContainer.widthAnchor.constraint(equalToConstant: 210),
            ringContainer.heightAnchor.constraint(equalToConstant: 210),

            calValueLabel.centerXAnchor.constraint(equalTo: ringContainer.centerXAnchor),
            calValueLabel.centerYAnchor.constraint(equalTo: ringContainer.centerYAnchor, constant: -12),

            kcalSubLabel.topAnchor.constraint(equalTo: calValueLabel.bottomAnchor, constant: 2),
            kcalSubLabel.centerXAnchor.constraint(equalTo: ringContainer.centerXAnchor),

            remainingLabel.topAnchor.constraint(equalTo: kcalSubLabel.bottomAnchor, constant: 6),
            remainingLabel.centerXAnchor.constraint(equalTo: ringContainer.centerXAnchor),

            macrosSummaryLabel.topAnchor.constraint(equalTo: ringContainer.bottomAnchor, constant: 18),
            macrosSummaryLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            macrosSummaryLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            btnStack.topAnchor.constraint(equalTo: macrosSummaryLabel.bottomAnchor, constant: 22),
            btnStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            btnStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            btnStack.heightAnchor.constraint(equalToConstant: 44),

            logHeaderLabel.topAnchor.constraint(equalTo: btnStack.bottomAnchor, constant: 24),
            logHeaderLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),

            tableView.topAnchor.constraint(equalTo: logHeaderLabel.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            loaderView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loaderView.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    private func styleMinimalButton(_ btn: UIButton, title: String, action: Selector) {
        btn.setTitle(title, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
        btn.setTitleColor(.white, for: .normal)
        btn.backgroundColor = UIColor(white: 0.08, alpha: 1.0)
        btn.layer.cornerRadius = 12
        btn.layer.borderWidth = 1
        btn.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
        btn.addTarget(self, action: action, for: .touchUpInside)
    }

    private func drawRing() {
        let center = CGPoint(x: 105, y: 105)
        let path = UIBezierPath(arcCenter: center, radius: 95, startAngle: -.pi * 0.75, endAngle: .pi * 0.75, clockwise: true)

        trackLayer.path = path.cgPath
        trackLayer.strokeColor = UIColor.white.withAlphaComponent(0.12).cgColor
        trackLayer.fillColor = UIColor.clear.cgColor
        trackLayer.lineWidth = 3
        trackLayer.lineCap = .round
        if trackLayer.superlayer == nil { ringContainer.layer.addSublayer(trackLayer) }

        progressLayer.path = path.cgPath
        progressLayer.strokeColor = UIColor.white.cgColor
        progressLayer.fillColor = UIColor.clear.cgColor
        progressLayer.lineWidth = 3
        progressLayer.lineCap = .round
        if progressLayer.superlayer == nil { ringContainer.layer.addSublayer(progressLayer) }
    }

    @objc private func goalChanged() {
        currentGoal = DietGoal.allCases[goalSegment.selectedSegmentIndex]
        recalculateTargets()
        updateUI()
    }

    // MARK: - Настройки параметров тела
    @objc private func openSettingsMenu() {
        let alert = UIAlertController(title: "Параметры и дневник", message: "Встроенный Vision AI активен для всех пользователей бесплатно", preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "⚖️ Мои параметры (Вес / Рост / Возраст)", style: .default) { [weak self] _ in
            self?.promptBodyParams()
        })
        alert.addAction(UIAlertAction(title: "🗑 Очистить дневник за сегодня", style: .destructive) { [weak self] _ in
            self?.meals.removeAll()
            self?.saveMeals()
            self?.updateUI()
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    private func promptBodyParams() {
        let alert = UIAlertController(title: "Параметры тела", message: "Текущие: \(Int(weight)) кг, \(Int(height)) см, \(age) лет", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Вес (кг)"; $0.text = "\(Int(self.weight))"; $0.keyboardType = .decimalPad }
        alert.addTextField { $0.placeholder = "Рост (см)"; $0.text = "\(Int(self.height))"; $0.keyboardType = .numberPad }
        alert.addTextField { $0.placeholder = "Возраст"; $0.text = "\(self.age)"; $0.keyboardType = .numberPad }
        alert.addAction(UIAlertAction(title: "Пересчитать", style: .default) { [weak self] _ in
            guard let self = self else { return }
            if let w = Double(alert.textFields?[0].text ?? ""), w > 30 { self.weight = w; UserDefaults.standard.set(w, forKey: "user_weight") }
            if let h = Double(alert.textFields?[1].text ?? ""), h > 100 { self.height = h; UserDefaults.standard.set(h, forKey: "user_height") }
            if let a = Int(alert.textFields?[2].text ?? ""), a > 10 { self.age = a; UserDefaults.standard.set(a, forKey: "user_age") }
            self.recalculateTargets()
            self.updateUI()
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    // MARK: - Камера / Галерея
    @objc private func openCamera() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            openGallery()
            return
        }
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc private func openGallery() {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = self
        present(picker, animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)
        guard let image = info[.originalImage] as? UIImage else { return }
        if !sharedGeminiKey.isEmpty {
            analyzeWithGeminiCloud(image)
        } else {
            analyzeWithBuiltInAppleVision(image)
        }
    }

    // MARK: - 1. Встроенный бесплатный Apple Vision AI (работает локально на iPhone без ключей и интернета)
    private func analyzeWithBuiltInAppleVision(_ image: UIImage) {
        guard let cgImage = image.cgImage else { return }
        loaderView.startAnimating()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var detectedLabels: [String] = []
            var detectedText: String = ""

            // Классификация изображения встроенной нейросетью iOS
            let classifyRequest = VNClassifyImageRequest()
            // Распознавание текста на упаковке (если сфоткана пачка творога/батончика)
            let textRequest = VNRecognizeTextRequest()
            textRequest.recognitionLanguages = ["ru-RU", "en-US"]

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([classifyRequest, textRequest])

            if let observations = classifyRequest.results {
                detectedLabels = observations.prefix(6).map { $0.identifier.lowercased() }
            }
            if let textObs = textRequest.results {
                detectedText = textObs.compactMap { $0.topCandidates(1).first?.string.lowercased() }.joined(separator: " ")
            }

            let combined = (detectedLabels.joined(separator: " ") + " " + detectedText)
            let matchedFood = self?.mapVisionToSmartFood(tags: combined)

            DispatchQueue.main.async {
                self?.loaderView.stopAnimating()
                if let food = matchedFood {
                    self?.presentSmartClarificationModal(food: food)
                }
            }
        }
    }

    private func mapVisionToSmartFood(tags: String) -> RecognizedFood {
        // 1. Творог / молочка
        if tags.contains("творог") || tags.contains("cottage") || tags.contains("yogurt") || tags.contains("dairy") || tags.contains("cheese") || tags.contains("milk") || tags.contains("cream") {
            let name = tags.contains("сыр") || tags.contains("cheese") ? "Сыр / Творожный продукт" : "Творог"
            return RecognizedFood(
                dishName: name, category: "dairy",
                baseCal100g: 121, baseP100g: 17.2, baseF100g: 5.0, baseC100g: 1.8,
                defaultGrams: 200, extraParamTitle: "Процент жирности (%)", extraParamDefault: 5
            )
        }
        // 2. Колбаски / сосиски / жареное мясо
        if tags.contains("sausage") || tags.contains("hot_dog") || tags.contains("колбас") || tags.contains("сосис") || tags.contains("bacon") || tags.contains("meat") || tags.contains("steak") || tags.contains("pork") || tags.contains("beef") {
            let name = (tags.contains("sausage") || tags.contains("колбас") || tags.contains("сосис")) ? "Жареные колбаски / сосиски" : "Жареное мясо"
            return RecognizedFood(
                dishName: name, category: "fried",
                baseCal100g: 265, baseP100g: 14.5, baseF100g: 22.0, baseC100g: 1.5,
                defaultGrams: 180, extraParamTitle: "Сколько масла добавляли (г)", extraParamDefault: 10
            )
        }
        // 3. Яичница / омлет
        if tags.contains("egg") || tags.contains("omelet") || tags.contains("яйц") || tags.contains("яичн") {
            return RecognizedFood(
                dishName: "Яичница / Омлет", category: "fried",
                baseCal100g: 157, baseP100g: 12.7, baseF100g: 11.5, baseC100g: 0.7,
                defaultGrams: 180, extraParamTitle: "Масло при жарке (г)", extraParamDefault: 10
            )
        }
        // 4. Курица / птица
        if tags.contains("chicken") || tags.contains("poultry") || tags.contains("куриц") || tags.contains("филе") || tags.contains("индейк") {
            return RecognizedFood(
                dishName: "Куриное филе / грудка", category: "fried",
                baseCal100g: 165, baseP100g: 23.0, baseF100g: 3.5, baseC100g: 0.0,
                defaultGrams: 200, extraParamTitle: "Масло при готовке (г)", extraParamDefault: 5
            )
        }
        // 5. Каши / макароны / рис / гарнир
        if tags.contains("pasta") || tags.contains("rice") || tags.contains("grain") || tags.contains("oatmeal") || tags.contains("porridge") || tags.contains("макарон") || tags.contains("греч") || tags.contains("овсян") || tags.contains("рис") {
            return RecognizedFood(
                dishName: "Каша / Гарнир (готовый)", category: "grain",
                baseCal100g: 130, baseP100g: 4.0, baseF100g: 1.5, baseC100g: 25.0,
                defaultGrams: 250, extraParamTitle: "Сливочное масло / соус (г)", extraParamDefault: 5
            )
        }
        // 6. Универсальное блюдо, если объект не попал в узкую категорию
        return RecognizedFood(
            dishName: "Блюдо с фото", category: "general",
            baseCal100g: 185, baseP100g: 14.0, baseF100g: 8.5, baseC100g: 15.0,
            defaultGrams: 250, extraParamTitle: "Масло или соус при готовке (г)", extraParamDefault: 5
        )
    }

    // MARK: - 2. Облачный Gemini (если вписан общий ключ в коде)
    private func analyzeWithGeminiCloud(_ image: UIImage) {
        loaderView.startAnimating()
        let resized = resizeImage(image: image, targetSize: CGSize(width: 512, height: 512))
        guard let base64 = resized.jpegData(compressionQuality: 0.75)?.base64EncodedString(),
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(sharedGeminiKey)") else {
            analyzeWithBuiltInAppleVision(image)
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")

        let prompt = """
        Определи блюдо на фото. Верни строго JSON:
        {"dish_name":"название","category":"dairy или fried или general","base_cal_100g":150,"base_p_100g":15,"base_f_100g":5,"base_c_100g":10,"estimated_grams":200,"extra_param_title":"Процент жирности (%) или Масло при жарке (г)","extra_param_default":5}
        """

        let payload: [String: Any] = [
            "contents": [["parts": [["text": prompt], ["inline_data": ["mime_type": "image/jpeg", "data": base64]]]]],
            "generationConfig": ["temperature": 0.1, "response_mime_type": "application/json"]
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)

        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            DispatchQueue.main.async {
                self?.loaderView.stopAnimating()
                guard let data = data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let candidates = json["candidates"] as? [[String: Any]],
                      let content = candidates.first?["content"] as? [String: Any],
                      let parts = content["parts"] as? [[String: Any]],
                      let text = parts.first?["text"] as? String,
                      let textData = text.data(using: .utf8),
                      let dict = try? JSONSerialization.jsonObject(with: textData) as? [String: Any] else {
                    self?.analyzeWithBuiltInAppleVision(image)
                    return
                }

                let food = RecognizedFood(
                    dishName: dict["dish_name"] as? String ?? "Блюдо",
                    category: dict["category"] as? String ?? "general",
                    baseCal100g: dict["base_cal_100g"] as? Double ?? 160,
                    baseP100g: dict["base_p_100g"] as? Double ?? 14,
                    baseF100g: dict["base_f_100g"] as? Double ?? 7,
                    baseC100g: dict["base_c_100g"] as? Double ?? 12,
                    defaultGrams: dict["estimated_grams"] as? Double ?? 200,
                    extraParamTitle: dict["extra_param_title"] as? String ?? "Масло / соус (г)",
                    extraParamDefault: dict["extra_param_default"] as? Double ?? 5
                )
                self?.presentSmartClarificationModal(food: food)
            }
        }.resume()
    }

    // MARK: - Умное окно уточнения параметров (Граммы + Жирность / Масло)
    private func presentSmartClarificationModal(food: RecognizedFood) {
        let alert = UIAlertController(
            title: "Распознано: \(food.dishName)",
            message: "Уточни параметры для точного расчёта:",
            preferredStyle: .alert
        )

        alert.addTextField { tf in
            tf.placeholder = "Название блюда"
            tf.text = food.dishName
        }

        alert.addTextField { tf in
            tf.placeholder = "Сколько грамм (порция)"
            tf.text = "\(Int(food.defaultGrams))"
            tf.keyboardType = .decimalPad
        }

        alert.addTextField { tf in
            tf.placeholder = food.extraParamTitle
            tf.text = "\(Int(food.extraParamDefault))"
            tf.keyboardType = .decimalPad
        }

        alert.addAction(UIAlertAction(title: "Рассчитать и добавить", style: .default) { [weak self] _ in
            guard let self = self else { return }
            let finalName = alert.textFields?[0].text?.isEmpty == false ? alert.textFields![0].text! : food.dishName
            let grams = Double(alert.textFields?[1].text ?? "") ?? food.defaultGrams
            let extraVal = Double(alert.textFields?[2].text ?? "") ?? food.extraParamDefault
            let ratio = grams / 100.0

            var finalP = food.baseP100g * ratio
            var finalF = food.baseF100g * ratio
            var finalC = food.baseC100g * ratio
            var finalCal = food.baseCal100g * ratio
            var detailNote = "\(Int(grams))г"

            if food.category == "dairy" {
                // Точный расчёт жиров по проценту жирности творога/молочки
                finalF = grams * (extraVal / 100.0)
                finalCal = (finalP * 4.0) + (finalF * 9.0) + (finalC * 4.0)
                detailNote = "\(Int(grams))г • \(Int(extraVal))% жирн."
            } else if food.category == "fried" || food.category == "grain" || food.category == "general" {
                // Прибавляем масло при жарке/готовке (1г масла = 1г жира = 9 ккал)
                if extraVal > 0 {
                    finalF += extraVal
                    finalCal += (extraVal * 9.0)
                    detailNote = "\(Int(grams))г • масло \(Int(extraVal))г"
                }
            }

            let meal = Meal(
                name: finalName,
                details: detailNote,
                calories: Int(round(finalCal)),
                protein: Int(round(finalP)),
                fat: Int(round(finalF)),
                carbs: Int(round(finalC))
            )
            self.meals.append(meal)
            self.saveMeals()
            self.updateUI()
        })

        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    @objc private func openManualEntry() {
        let alert = UIAlertController(title: "Быстрый ввод", message: "Введи название и КБЖУ", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Блюдо (например: Овсянка на молоке)" }
        alert.addTextField { $0.placeholder = "Ккал"; $0.keyboardType = .numberPad }
        alert.addTextField { $0.placeholder = "Белки (г)"; $0.keyboardType = .numberPad }
        alert.addTextField { $0.placeholder = "Жиры (г)"; $0.keyboardType = .numberPad }
        alert.addTextField { $0.placeholder = "Углеводы (г)"; $0.keyboardType = .numberPad }

        alert.addAction(UIAlertAction(title: "Добавить", style: .default) { [weak self] _ in
            guard let name = alert.textFields?[0].text, !name.isEmpty,
                  let cal = Int(alert.textFields?[1].text ?? "") else { return }
            let p = Int(alert.textFields?[2].text ?? "") ?? 0
            let f = Int(alert.textFields?[3].text ?? "") ?? 0
            let c = Int(alert.textFields?[4].text ?? "") ?? 0

            self?.meals.append(Meal(name: name, details: "ручной ввод", calories: cal, protein: p, fat: f, carbs: c))
            self?.saveMeals()
            self?.updateUI()
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    private func resizeImage(image: UIImage, targetSize: CGSize) -> UIImage {
        let size = image.size
        let widthRatio  = targetSize.width  / size.width
        let heightRatio = targetSize.height / size.height
        let newSize = widthRatio > heightRatio
            ? CGSize(width: size.width * heightRatio, height: size.height * heightRatio)
            : CGSize(width: size.width * widthRatio,  height: size.height * widthRatio)
        UIGraphicsBeginImageContextWithOptions(newSize, false, 1.0)
        image.draw(in: CGRect(origin: .zero, size: newSize))
        let newImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return newImage ?? image
    }

    // MARK: - Обновление экрана
    private func updateUI() {
        let totalCal = meals.reduce(0) { $0 + $1.calories }
        let totalP = meals.reduce(0) { $0 + $1.protein }
        let totalF = meals.reduce(0) { $0 + $1.fat }
        let totalC = meals.reduce(0) { $0 + $1.carbs }

        calValueLabel.text = "\(totalCal)"
        let left = max(0, targetCalories - totalCal)
        remainingLabel.text = "осталось \(left) • цель \(targetCalories)"

        let ratio = CGFloat(totalCal) / CGFloat(max(1, targetCalories))
        progressLayer.strokeEnd = min(1.0, max(0.0, ratio))
        progressLayer.strokeColor = totalCal > targetCalories ? UIColor.systemOrange.cgColor : UIColor.white.cgColor

        macrosSummaryLabel.text = "Б: \(totalP)г / \(targetProtein)г  •  У: \(totalC)г / \(targetCarbs)г  •  Ж: \(totalF)г / \(targetFat)г"
        tableView.reloadData()
    }
}

// MARK: - Список блюд
extension ViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return meals.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: "cell")
        cell.backgroundColor = .black
        cell.selectionStyle = .none

        let meal = meals[meals.count - 1 - indexPath.row]
        cell.textLabel?.text = "\(meal.name) (\(meal.details))"
        cell.textLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        cell.textLabel?.textColor = .white

        cell.detailTextLabel?.text = "Б: \(meal.protein)г   Ж: \(meal.fat)г   У: \(meal.carbs)г"
        cell.detailTextLabel?.font = .systemFont(ofSize: 11, weight: .regular)
        cell.detailTextLabel?.textColor = .gray

        let rightCal = UILabel()
        rightCal.text = "\(meal.calories) ккал"
        rightCal.font = .systemFont(ofSize: 12, weight: .bold)
        rightCal.textColor = .white
        rightCal.sizeToFit()
        cell.accessoryView = rightCal

        return cell
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        if editingStyle == .delete {
            let realIndex = meals.count - 1 - indexPath.row
            meals.remove(at: realIndex)
            saveMeals()
            updateUI()
        }
    }
}