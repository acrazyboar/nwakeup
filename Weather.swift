import Foundation

struct Place: Codable, Identifiable, Equatable {
    let id: Int
    let name: String
    let country, admin1, admin2: String?
    let latitude, longitude: Double
    let timezone: String
    var label: String {
        var parts = [name]
        for item in [admin2, admin1, country].compactMap({ $0 }) where !parts.contains(item) {
            parts.append(item)
        }
        return parts.joined(separator: " · ")
    }
    func day(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: timezone)!
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}

struct Forecast: Decodable {
    struct Daily: Decodable {
        let time: [String]
        let weather_code: [Int?]
        let temperature_2m_min, temperature_2m_max: [Double?]
    }
    let daily: Daily

    static func sky(_ code: Int) -> String? {
        switch code {
        case 0,1: return "晴天"
        case 2: return "多云"
        case 3: return "阴天"
        case 45,48: return "雾天"
        case 51,53,55: return "毛毛雨"
        case 56,57,66,67: return "冻雨"
        case 61: return "小雨"
        case 63: return "中雨"
        case 65: return "大雨"
        case 71,77: return "小雪"
        case 73: return "中雪"
        case 75: return "大雪"
        case 80...82: return "阵雨"
        case 85,86: return "阵雪"
        case 95: return "雷雨"
        case 96,99: return "雷雨伴有冰雹"
        default: return nil
        }
    }

    static func degrees(_ value: Double) -> String {
        let n = Int(value.rounded())
        if n == 0 { return "零度" }
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.numberStyle = .spellOut
        return (n < 0 ? "零下" : "") + formatter.string(from: NSNumber(value: abs(n)))! + "度"
    }

    func passage(day: String) -> String? {
        guard let i = daily.time.firstIndex(of: day),
              daily.weather_code.indices.contains(i),
              daily.temperature_2m_min.indices.contains(i),
              daily.temperature_2m_max.indices.contains(i),
              let code = daily.weather_code[i], let sky = Self.sky(code),
              let low = daily.temperature_2m_min[i], let high = daily.temperature_2m_max[i],
              low >= -100, high <= 70, low <= high else { return nil }
        return "今天的天气是\(sky)，最低气温\(Self.degrees(low))，最高气温\(Self.degrees(high))。"
    }
}

enum Weather {
    private static func get<T: Decodable>(_ url: String) async throws -> T {
        guard let target = URL(string: url) else { throw URLError(.badURL) }
        let request = URLRequest(url: target, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self, from: data)
    }

    static func search(_ name: String) async throws -> [Place] {
        struct Results: Decodable { let results: [Place]? }
        let query = name.trimmingCharacters(in:.whitespacesAndNewlines).addingPercentEncoding(withAllowedCharacters:.alphanumerics)!
        let r: Results = try await get("https://geocoding-api.open-meteo.com/v1/search?name=\(query)&count=8&language=zh")
        return (r.results ?? []).filter { TimeZone(identifier:$0.timezone) != nil }
    }

    static func fetch(_ p: Place) async throws -> Forecast {
        try await get("https://api.open-meteo.com/v1/forecast?latitude=\(p.latitude)&longitude=\(p.longitude)&daily=weather_code,temperature_2m_min,temperature_2m_max&timezone=auto&forecast_days=3")
    }
}
