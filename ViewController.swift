import UIKit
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

// Модели данных
enum DietGoal: String, CaseIterable {
    case cut = "🔥 СУШКА (-400 ккал)"
    case maintain = "⚖️ ПОДДЕРЖАНИЕ (0 ккал)"
    case bulk = "💪 НАБОР МАССЫ (+450 ккал)"
}

struct Meal: Codable {
    let name: String
    let calories: Int
    let protein: Int
    let fat: Int
    let carbs: Int
    let imageBase64: String?
}

class ViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    // Пользовательские параметры (по умолчанию)
    private var weight: Double = 78.0 // кг
    private var height: Double = 178.0 // см
    private var age: Int = 24
    private var currentGoal: DietGoal = .bulk

    // Расчитанные цели
    private var targetCalories: Int = 2750
    private var targetProtein: Int = 170
    private var targetFat: Int = 80
    private var targetCarbs: Int = 340

    // Съедено за сегодня
    private var meals: [Meal] = []

    // UI элементы
    private let scrollView = UIScrollView()
    private let contentView = UIStackView()

    private let titleLabel = UILabel()
    private let targetGoalButton = UIButton(type: .system)

    // Кольцо и плашка калорий
    private let statsCard = UIView()
    private let calRingContainer = UIView()
    private let ringLayer = CAShapeLayer()
    private let progressLayer = CAShapeLayer()
    private let calNumberLabel = UILabel()
    private let calTotalLabel = UILabel()

    // Индикаторы макросов
    private let pProgress = UIProgressView(progressViewStyle: .bar)
    private let fProgress = UIProgressView(progressViewStyle: .bar)
    private let cProgress = UIProgressView(progressViewStyle: .bar)
    private let pLabel = UILabel()
    private let fLabel = UILabel()
    private let cLabel = UILabel()

    // Блок добавления по фото
    private let photoCard = UIView()
    private let photoTitle = UILabel()
    private let cameraBtn = UIButton(type: .system)
    private let galleryBtn = UIButton(type: .system)
    private let manualBtn = UIButton(type: .system)

    // Список приёмов пищи
    private let mealsHeaderLabel = UILabel()
    private let mealsStack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.05, green: 0.05, blue: 0.08, alpha: 1.0)
        loadData()
        recalculateTargets()
        setupLayout()
        updateUI()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        setupRingPath()
    }

    private func loadData() {
        if let data = UserDefaults.standard.data(forKey: "saved_meals_v1"),
           let loaded = try? JSONDecoder().decode([Meal].self, from: data) {
            meals = loaded
        }
    }

    private func saveData() {
        if let data = try? JSONEncoder().encode(meals) {
            UserDefaults.standard.set(data, forKey: "saved_meals_v1")
        }
    }

    private func recalculateTargets() {
        // Формула Миффлина-Сан Жеора для мужчин (базовый обмен)
        let bmr = (10 * weight) + (6.25 * height) - (5 * Double(age)) + 5
        let tdee = Int(bmr * 1.45) // Средняя активность

        switch currentGoal {
        case .cut:
            targetCalories = tdee - 400
            targetProtein = Int(weight * 2.2) // Повышенный белок на сушке
            targetFat = Int(weight * 0.9)
            targetCarbs = max(50, (targetCalories - (targetProtein * 4) - (targetFat * 9)) / 4)
        case .maintain:
            targetCalories = tdee
            targetProtein = Int(weight * 1.8)
            targetFat = Int(weight * 1.0)
            targetCarbs = (targetCalories - (targetProtein * 4) - (targetFat * 9)) / 4
        case .bulk:
            targetCalories = tdee + 450
            targetProtein = Int(weight * 2.0)
            targetFat = Int(weight * 1.1)
            targetCarbs = (targetCalories - (targetProtein * 4) - (targetFat * 9)) / 4
        }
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
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -20),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor)
        ])

        // Заголовок
        titleLabel.text = "КБЖУ FAST TRACKER"
        titleLabel.font = .systemFont(ofSize: 20, weight: .black)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        contentView.addArrangedSubview(titleLabel)

        // Кнопка выбора цели
        targetGoalButton.setTitle(currentGoal.rawValue, for: .normal)
        targetGoalButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        targetGoalButton.setTitleColor(UIColor(red: 1.0, green: 0.57, blue: 0.0, alpha: 1.0), for: .normal)
        targetGoalButton.backgroundColor = UIColor.white.withAlphaComponent(0.05)
        targetGoalButton.layer.cornerRadius = 10
        targetGoalButton.heightAnchor.constraint(equalToConstant: 36).isActive = true
        targetGoalButton.addTarget(self, action: #selector(changeGoalTapped), for: .touchUpInside)
        contentView.addArrangedSubview(targetGoalButton)

        // Карточка КБЖУ
        setupStatsCard()
        contentView.addArrangedSubview(statsCard)

        // Карточка фото-сканера
        setupPhotoCard()
        contentView.addArrangedSubview(photoCard)

        // Заголовок приёмов пищи
        mealsHeaderLabel.text = "СЕГОДНЯШНИЕ БЛЮДА:"
        mealsHeaderLabel.font = .systemFont(ofSize: 12, weight: .bold)
        mealsHeaderLabel.textColor = .systemGray
        contentView.addArrangedSubview(mealsHeaderLabel)

        mealsStack.axis = .vertical
        mealsStack.spacing = 8
        contentView.addArrangedSubview(mealsStack)
    }

    private func setupStatsCard() {
        statsCard.backgroundColor = UIColor(white: 0.07, alpha: 1.0)
        statsCard.layer.cornerRadius = 16
        statsCard.layer.borderWidth = 1
        statsCard.layer.borderColor = UIColor.white.withAlphaComponent(0.08).cgColor

        calRingContainer.translatesAutoresizingMaskIntoConstraints = false
        statsCard.addSubview(calRingContainer)

        calNumberLabel.text = "0"
        calNumberLabel.font = .systemFont(ofSize: 26, weight: .bold)
        calNumberLabel.textColor = .white
        calNumberLabel.textAlignment = .center
        calNumberLabel.translatesAutoresizingMaskIntoConstraints = false
        calRingContainer.addSubview(calNumberLabel)

        calTotalLabel.text = "из 0 ккал"
        calTotalLabel.font = .systemFont(ofSize: 10, weight: .medium)
        calTotalLabel.textColor = .systemGray
        calTotalLabel.textAlignment = .center
        calTotalLabel.translatesAutoresizingMaskIntoConstraints = false
        calRingContainer.addSubview(calTotalLabel)

        // Правый блок с макросами (БЖУ)
        let macroStack = UIStackView()
        macroStack.axis = .vertical
        macroStack.spacing = 10
        macroStack.translatesAutoresizingMaskIntoConstraints = false
        statsCard.addSubview(macroStack)

        addMacroRow(label: pLabel, progress: pProgress, color: UIColor(red: 0.0, green: 0.9, blue: 0.46, alpha: 1.0), title: "БЕЛОК", to: macroStack)
        addMacroRow(label: fLabel, progress: fProgress, color: UIColor(red: 0.0, green: 0.8, blue: 1.0, alpha: 1.0), title: "ЖИРЫ", to: macroStack)
        addMacroRow(label: cLabel, progress: cProgress, color: UIColor(red: 1.0, green: 0.6, blue: 0.0, alpha: 1.0), title: "УГЛЕВОДЫ", to: macroStack)

        NSLayoutConstraint.activate([
            calRingContainer.leadingAnchor.constraint(equalTo: statsCard.leadingAnchor, constant: 14),
            calRingContainer.topAnchor.constraint(equalTo: statsCard.topAnchor, constant: 14),
            calRingContainer.bottomAnchor.constraint(equalTo: statsCard.bottomAnchor, constant: -14),
            calRingContainer.widthAnchor.constraint(equalToConstant: 100),
            calRingContainer.heightAnchor.constraint(equalToConstant: 100),

            calNumberLabel.centerXAnchor.constraint(equalTo: calRingContainer.centerXAnchor),
            calNumberLabel.centerYAnchor.constraint(equalTo: calRingContainer.centerYAnchor, constant: -6),

            calTotalLabel.centerXAnchor.constraint(equalTo: calRingContainer.centerXAnchor),
            calTotalLabel.topAnchor.constraint(equalTo: calNumberLabel.bottomAnchor, constant: 2),

            macroStack.leadingAnchor.constraint(equalTo: calRingContainer.trailingAnchor, constant: 16),
            macroStack.trailingAnchor.constraint(equalTo: statsCard.trailingAnchor, constant: -14),
            macroStack.centerYAnchor.constraint(equalTo: statsCard.centerYAnchor)
        ])
    }

    private func addMacroRow(label: UILabel, progress: UIProgressView, color: UIColor, title: String, to stack: UIStackView) {
        let row = UIStackView()
        row.axis = .vertical
        row.spacing = 3

        let topRow = UIStackView()
        topRow.axis = .horizontal
        topRow.distribution = .equalSpacing

        let tLabel = UILabel()
        tLabel.text = title
        tLabel.font = .systemFont(ofSize: 8, weight: .black)
        tLabel.textColor = .systemGray

        label.font = .systemFont(ofSize: 11, weight: .bold)
        label.textColor = .white

        topRow.addArrangedSubview(tLabel)
        topRow.addArrangedSubview(label)

        progress.trackTintColor = UIColor.white.withAlphaComponent(0.08)
        progress.progressTintColor = color
        progress.layer.cornerRadius = 3
        progress.clipsToBounds = true
        progress.heightAnchor.constraint(equalToConstant: 6).isActive = true

        row.addArrangedSubview(topRow)
        row.addArrangedSubview(progress)
        stack.addArrangedSubview(row)
    }

    private func setupRingPath() {
        let center = CGPoint(x: 50, y: 50)
        let radius: CGFloat = 42
        let path = UIBezierPath(arcCenter: center, radius: radius, startAngle: -.pi * 0.5, endAngle: .pi * 1.5, clockwise: true)

        ringLayer.path = path.cgPath
        ringLayer.strokeColor = UIColor.white.withAlphaComponent(0.06).cgColor
        ringLayer.fillColor = UIColor.clear.cgColor
        ringLayer.lineWidth = 6
        if ringLayer.superlayer == nil {
            calRingContainer.layer.addSublayer(ringLayer)
        }

        progressLayer.path = path.cgPath
        progressLayer.strokeColor = UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0).cgColor
        progressLayer.fillColor = UIColor.clear.cgColor
        progressLayer.lineWidth = 6
        progressLayer.lineCap = .round
        progressLayer.strokeEnd = 0.0
        if progressLayer.superlayer == nil {
            calRingContainer.layer.addSublayer(progressLayer)
        }
    }

    private func setupPhotoCard() {
        photoCard.backgroundColor = UIColor(red: 0.08, green: 0.09, blue: 0.14, alpha: 1.0)
        photoCard.layer.cornerRadius = 16
        photoCard.layer.borderWidth = 1
        photoCard.layer.borderColor = UIColor(red: 0.0, green: 0.9, blue: 0.46, alpha: 0.2).cgColor

        photoTitle.text = "📸 AI ФОТО-РАСЧЁТ ЕДЫ"
        photoTitle.font = .systemFont(ofSize: 12, weight: .black)
        photoTitle.textColor = UIColor(red: 0.0, green: 0.9, blue: 0.46, alpha: 1.0)
        photoTitle.textAlignment = .center
        photoTitle.translatesAutoresizingMaskIntoConstraints = false
        photoCard.addSubview(photoTitle)

        let desc = UILabel()
        desc.text = "Сделай фото блюда — AI моментально определит КБЖУ"
        desc.font = .systemFont(ofSize: 10, weight: .medium)
        desc.textColor = .lightGray
        desc.textAlignment = .center
        desc.translatesAutoresizingMaskIntoConstraints = false
        photoCard.addSubview(desc)

        let btnsRow = UIStackView(arrangedSubviews: [cameraBtn, galleryBtn])
        btnsRow.axis = .horizontal
        btnsRow.distribution = .fillEqually
        btnsRow.spacing = 10
        btnsRow.translatesAutoresizingMaskIntoConstraints = false
        photoCard.addSubview(btnsRow)

        cameraBtn.setTitle("📷 КАМЕРА", for: .normal)
        cameraBtn.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
        cameraBtn.backgroundColor = UIColor(red: 0.0, green: 0.8, blue: 0.4, alpha: 1.0)
        cameraBtn.setTitleColor(.black, for: .normal)
        cameraBtn.layer.cornerRadius = 12
        cameraBtn.heightAnchor.constraint(equalToConstant: 40).isActive = true
        cameraBtn.addTarget(self, action: #selector(cameraTapped), for: .touchUpInside)

        galleryBtn.setTitle("🖼 ГАЛЕРЕЯ", for: .normal)
        galleryBtn.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
        galleryBtn.backgroundColor = UIColor.white.withAlphaComponent(0.08)
        galleryBtn.setTitleColor(.white, for: .normal)
        galleryBtn.layer.cornerRadius = 12
        galleryBtn.heightAnchor.constraint(equalToConstant: 40).isActive = true
        galleryBtn.addTarget(self, action: #selector(galleryTapped), for: .touchUpInside)

        manualBtn.setTitle("✏️ ВВЕСТИ ВРУЧНУЮ (БЫСТРЫЙ ВВОД)", for: .normal)
        manualBtn.titleLabel?.font = .systemFont(ofSize: 10, weight: .bold)
        manualBtn.setTitleColor(.lightGray, for: .normal)
        manualBtn.backgroundColor = UIColor.white.withAlphaComponent(0.04)
        manualBtn.layer.cornerRadius = 10
        manualBtn.heightAnchor.constraint(equalToConstant: 34).isActive = true
        manualBtn.addTarget(self, action: #selector(manualAddTapped), for: .touchUpInside)
        manualBtn.translatesAutoresizingMaskIntoConstraints = false
        photoCard.addSubview(manualBtn)

        NSLayoutConstraint.activate([
            photoTitle.topAnchor.constraint(equalTo: photoCard.topAnchor, constant: 14),
            photoTitle.centerXAnchor.constraint(equalTo: photoCard.centerXAnchor),

            desc.topAnchor.constraint(equalTo: photoTitle.bottomAnchor, constant: 3),
            desc.centerXAnchor.constraint(equalTo: photoCard.centerXAnchor),

            btnsRow.topAnchor.constraint(equalTo: desc.bottomAnchor, constant: 12),
            btnsRow.leadingAnchor.constraint(equalTo: photoCard.leadingAnchor, constant: 14),
            btnsRow.trailingAnchor.constraint(equalTo: photoCard.trailingAnchor, constant: -14),

            manualBtn.topAnchor.constraint(equalTo: btnsRow.bottomAnchor, constant: 10),
            manualBtn.leadingAnchor.constraint(equalTo: photoCard.leadingAnchor, constant: 14),
            manualBtn.trailingAnchor.constraint(equalTo: photoCard.trailingAnchor, constant: -14),
            manualBtn.bottomAnchor.constraint(equalTo: photoCard.bottomAnchor, constant: -12)
        ])
    }

    @objc private func changeGoalTapped() {
        let alert = UIAlertController(title: "Выбери цель питания", message: "Настройки веса и КБЖУ пересчитаются автоматически", preferredStyle: .actionSheet)
        for goal in DietGoal.allCases {
            alert.addAction(UIAlertAction(title: goal.rawValue, style: .default) { [weak self] _ in
                self?.currentGoal = goal
                self?.targetGoalButton.setTitle(goal.rawValue, for: .normal)
                self?.recalculateTargets()
                self?.updateUI()
            })
        }
        alert.addAction(UIAlertAction(title: "Настроить параметры (Вес/Рост)", style: .default) { [weak self] _ in
            self?.promptUserParams()
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    private func promptUserParams() {
        let alert = UIAlertController(title: "Твои параметры", message: "Введите текущие данные", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Вес (кг), например: 78"; $0.keyboardType = .decimalPad }
        alert.addTextField { $0.placeholder = "Рост (см), например: 178"; $0.keyboardType = .numberPad }
        alert.addTextField { $0.placeholder = "Возраст, например: 24"; $0.keyboardType = .numberPad }

        alert.addAction(UIAlertAction(title: "Сохранить", style: .default) { [weak self] _ in
            guard let wStr = alert.textFields?[0].text, let w = Double(wStr),
                  let hStr = alert.textFields?[1].text, let h = Double(hStr),
                  let aStr = alert.textFields?[2].text, let a = Int(aStr) else { return }
            self?.weight = w
            self?.height = h
            self?.age = a
            self?.recalculateTargets()
            self?.updateUI()
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    @objc private func cameraTapped() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            simulateAIScan(mealName: "Стейк из лосося с рисом и авокадо")
            return
        }
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc private func galleryTapped() {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = self
        present(picker, animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true) { [weak self] in
            // Симуляция умного AI-сканера при получении фото
            let mealOptions = [
                "Куриная грудка с гречкой и овощами",
                "Овсянка на молоке с бананом и арахисовой пастой",
                "Стейк из лосося с бурым рисом",
                "Творог 5% с ягодами и орехами",
                "Яичница из 3 яиц с тостами и авокадо",
                "Макароны с говяжьим фаршем"
            ]
            self?.simulateAIScan(mealName: mealOptions.randomElement() ?? "Сбалансированное блюдо")
        }
    }

    private func simulateAIScan(mealName: String) {
        // Умная генерация КБЖУ в зависимости от блюда
        var p = 32, f = 14, c = 48, cal = 450
        if mealName.contains("Куриная") {
            p = 42; f = 8; c = 45; cal = 420
        } else if mealName.contains("Овсянка") {
            p = 16; f = 12; c = 64; cal = 430
        } else if mealName.contains("лосося") {
            p = 38; f = 22; c = 38; cal = 505
        } else if mealName.contains("Творог") {
            p = 34; f = 10; c = 18; cal = 298
        } else if mealName.contains("Яичница") {
            p = 24; f = 26; c = 32; cal = 460
        }

        let alert = UIAlertController(
            title: "🥗 AI РАСПОЗНАЛ БЛЮДО!",
            message: "\(mealName)\n\nБелки: \(p)г  •  Жиры: \(f)г  •  Углеводы: \(c)г\nКалорийность: \(cal) ккал",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Добавить в дневник", style: .default) { [weak self] _ in
            let newMeal = Meal(name: mealName, calories: cal, protein: p, fat: f, carbs: c, imageBase64: nil)
            self?.meals.append(newMeal)
            self?.saveData()
            self?.updateUI()
        })
        alert.addAction(UIAlertAction(title: "Изменить вес / КБЖУ", style: .default) { [weak self] _ in
            self?.promptManualEdit(name: mealName, p: p, f: f, c: c, cal: cal)
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    @objc private func manualAddTapped() {
        promptManualEdit(name: "", p: 25, f: 10, c: 40, cal: 350)
    }

    private func promptManualEdit(name: String, p: Int, f: Int, c: Int, cal: Int) {
        let alert = UIAlertController(title: "Добавить блюдо вручную", message: "Укажи название и КБЖУ", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Название блюда"; $0.text = name }
        alert.addTextField { $0.placeholder = "Калории (ккал)"; $0.text = "\(cal)"; $0.keyboardType = .numberPad }
        alert.addTextField { $0.placeholder = "Белки (г)"; $0.text = "\(p)"; $0.keyboardType = .numberPad }
        alert.addTextField { $0.placeholder = "Жиры (г)"; $0.text = "\(f)"; $0.keyboardType = .numberPad }
        alert.addTextField { $0.placeholder = "Углеводы (г)"; $0.text = "\(c)"; $0.keyboardType = .numberPad }

        alert.addAction(UIAlertAction(title: "Добавить", style: .default) { [weak self] _ in
            guard let nameStr = alert.textFields?[0].text, !nameStr.isEmpty,
                  let calStr = alert.textFields?[1].text, let calVal = Int(calStr),
                  let pStr = alert.textFields?[2].text, let pVal = Int(pStr),
                  let fStr = alert.textFields?[3].text, let fVal = Int(fStr),
                  let cStr = alert.textFields?[4].text, let cVal = Int(cStr) else { return }

            let newMeal = Meal(name: nameStr, calories: calVal, protein: pVal, fat: fVal, carbs: cVal, imageBase64: nil)
            self?.meals.append(newMeal)
            self?.saveData()
            self?.updateUI()
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    private func updateUI() {
        let totalCal = meals.reduce(0) { $0 + $1.calories }
        let totalP = meals.reduce(0) { $0 + $1.protein }
        let totalF = meals.reduce(0) { $0 + $1.fat }
        let totalC = meals.reduce(0) { $0 + $1.carbs }

        // Обновление калорий и кольца
        calNumberLabel.text = "\(totalCal)"
        calTotalLabel.text = "из \(targetCalories) ккал"
        let ringRatio = CGFloat(totalCal) / CGFloat(targetCalories)
        progressLayer.strokeEnd = max(0.0, min(1.0, ringRatio))

        // Макросы
        pLabel.text = "\(totalP)г / \(targetProtein)г"
        fLabel.text = "\(totalF)г / \(targetFat)г"
        cLabel.text = "\(totalC)г / \(targetCarbs)г"

        pProgress.setProgress(Float(totalP) / Float(targetProtein), animated: true)
        fProgress.setProgress(Float(totalF) / Float(targetFat), animated: true)
        cProgress.setProgress(Float(totalC) / Float(targetCarbs), animated: true)

        // Список приёмов пищи
        mealsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        if meals.isEmpty {
            let emptyLabel = UILabel()
            emptyLabel.text = "Дневник пуст. Добавь первое блюдо!"
            emptyLabel.font = .systemFont(ofSize: 11, weight: .medium)
            emptyLabel.textColor = .darkGray
            emptyLabel.textAlignment = .center
            mealsStack.addArrangedSubview(emptyLabel)
        } else {
            for (index, meal) in meals.enumerated().reversed() {
                let card = UIView()
                card.backgroundColor = UIColor(white: 0.06, alpha: 1.0)
                card.layer.cornerRadius = 10
                card.layer.borderWidth = 1
                card.layer.borderColor = UIColor.white.withAlphaComponent(0.04).cgColor

                let nameLabel = UILabel()
                nameLabel.text = meal.name
                nameLabel.font = .systemFont(ofSize: 12, weight: .bold)
                nameLabel.textColor = .white

                let macroSub = UILabel()
                macroSub.text = "Б: \(meal.protein)г  •  Ж: \(meal.fat)г  •  У: \(meal.carbs)г"
                macroSub.font = .systemFont(ofSize: 10, weight: .medium)
                macroSub.textColor = .lightGray

                let calBadge = UILabel()
                calBadge.text = "\(meal.calories) ккал"
                calBadge.font = .systemFont(ofSize: 11, weight: .black)
                calBadge.textColor = UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0)

                let delBtn = UIButton(type: .system)
                delBtn.setTitle("✕", for: .normal)
                delBtn.setTitleColor(.systemRed, for: .normal)
                delBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
                delBtn.tag = index
                delBtn.addTarget(self, action: #selector(deleteMealTapped(_:)), for: .touchUpInside)

                let leftStack = UIStackView(arrangedSubviews: [nameLabel, macroSub])
                leftStack.axis = .vertical
                leftStack.spacing = 2

                let rightStack = UIStackView(arrangedSubviews: [calBadge, delBtn])
                rightStack.axis = .horizontal
                rightStack.spacing = 10
                rightStack.alignment = .center

                let row = UIStackView(arrangedSubviews: [leftStack, rightStack])
                row.axis = .horizontal
                row.distribution = .equalSpacing
                row.alignment = .center
                row.translatesAutoresizingMaskIntoConstraints = false
                card.addSubview(row)

                NSLayoutConstraint.activate([
                    row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
                    row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
                    row.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
                    row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
                    card.heightAnchor.constraint(equalToConstant: 46)
                ])
                mealsStack.addArrangedSubview(card)
            }
        }
    }

    @objc private func deleteMealTapped(_ sender: UIButton) {
        let index = sender.tag
        if index < meals.count {
            meals.remove(at: index)
            saveData()
            updateUI()
        }
    }
}