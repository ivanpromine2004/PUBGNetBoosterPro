import Foundation

class LicenseManager {
    static let shared = LicenseManager()
    
    // ID вашего проекта и Web API Key из Firebase
    private let projectID = "memorycleanerauth"
    private let apiKey = "AIzaSyCZ42fQk_icJ_2JoppOir3eAzpr8wj7zto" 
    
    func validateLicense(key: String, hwid: String, completion: @escaping (Bool, String?) -> Void) {
        let cleanKey = key.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        
        // Ссылка с API-ключом для доступа к Firestore
        let urlString = "https://firestore.googleapis.com/v1/projects/\(projectID)/databases/(default)/documents/licenses/\(cleanKey)?key=\(apiKey)"
        
        guard let url = URL(string: urlString) else {
            completion(false, "Некорректный URL")
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                DispatchQueue.main.async { completion(false, "Ошибка сети: \(error.localizedDescription)") }
                return
            }
            
            if let httpResponse = response as? HTTPURLResponse {
                if httpResponse.statusCode == 404 {
                    DispatchQueue.main.async { completion(false, "Ключ не найден в базе данных.") }
                    return
                } else if httpResponse.statusCode == 403 {
                    DispatchQueue.main.async { completion(false, "Ошибка доступа. Проверьте API-ключ.") }
                    return
                }
            }
            
            guard let data = data else {
                DispatchQueue.main.async { completion(false, "Нет данных от сервера") }
                return
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let fields = json["fields"] as? [String: Any],
                   let hwidField = fields["hwid"] as? [String: Any],
                   let savedHWID = hwidField["stringValue"] as? String {
                    
                    if savedHWID == hwid {
                        DispatchQueue.main.async { completion(true, nil) }
                        return
                    } else {
                        DispatchQueue.main.async { completion(false, "Ключ привязан к другому устройству.") }
                        return
                    }
                }
            } catch {
                print("Ошибка парсинга JSON: \(error)")
            }
            
            DispatchQueue.main.async { completion(false, "Неизвестная ошибка. Ключ не подошел.") }
        }.resume()
    }
}
