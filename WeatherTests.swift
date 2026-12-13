import Foundation
@main struct Tests {
    static func main() async throws {
        let f = Forecast(daily: .init(time:["2026-12-13","2026-12-14"],weather_code:[81,3],temperature_2m_min:[9.8,-5.2],temperature_2m_max:[13.1,0]))
        assert(f.passage(day:"2026-12-13") == "今天的天气是阵雨，最低气温十度，最高气温十三度。")
        assert(f.passage(day:"2026-12-14") == "今天的天气是阴天，最低气温零下五度，最高气温零度。")
        assert(f.passage(day:"2026-12-15") == nil)
        let places = try await Weather.search("上海")
        let p = places.first!
        print(p.label,places.count)
        let forecast = try await Weather.fetch(p)
        let text = forecast.passage(day:p.day(Date()))!
        print(text)
        assert(Reading(text)?.parts.count == 3)
    }
}
