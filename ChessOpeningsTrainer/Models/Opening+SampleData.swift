import Foundation

extension Opening {
    static var sampleData: [Opening] {
        guard let url = Bundle.main.url(forResource: "openings", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let openings = try? JSONDecoder().decode([Opening].self, from: data) else {
            return []
        }
        return openings
    }
}
