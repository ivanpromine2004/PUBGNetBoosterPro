import Foundation

class LicenseManager {
    static let shared = LicenseManager()
    
    // ID вашего проекта Firebase (из ссылки)
    private let projectID = "memorycleanerauth"
    
    func validateLicense(key: String, hwid: String, completion: @escaping (Bool) -> Void) {
        let cleanKey = key.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let urlString = "https://firestore.googleapis.com/v1/projects/\(projectID)/databases/(default)/documents/licenses/\(cleanKey)"
        
        guard let url = URL(string: urlString) else {
            completion(false)
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            guard let data = data, error == nil else {
                DispatchQueue.main.async { completion(false) }
                return
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let fields = json["fields"] as? [String: Any],
                   let hwidField = fields["hwid"] as? [String: Any],
                   let savedHWID = hwidField["stringValue"] as? String {
                    
                    if savedHWID == hwid {
                        DispatchQueue.main.async { completion(true) }
                        return
                    }
                }
            } catch {
                print("Ошибка парсинга JSON Firestore")
            }
            
            DispatchQueue.main.async { completion(false) }
        }.resume()
    }
}
