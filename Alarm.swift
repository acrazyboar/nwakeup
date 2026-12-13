import SwiftUI
import AVFoundation

@MainActor final class Alarm: ObservableObject {
    enum Phase { case idle, preparing, armed, ringing, warmingUp, listening, checking }
    @Published var phase = Phase.idle
    @Published var time = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date())!
    @Published var extra = UserDefaults.standard.string(forKey:"extraSentences") ?? "" {
        didSet { UserDefaults.standard.set(extra, forKey:"extraSentences") }
    }
    private var armedExtra = ""
    @Published var query = ""
    @Published var places: [Place] = []
    @Published var place = UserDefaults.standard.data(forKey:"alarmPlace").flatMap { try? JSONDecoder().decode(Place.self, from:$0) }
    @Published var busy = false
    @Published var forecast: Forecast?
    @Published var weatherNote = ""
    var preview: String? {
        guard let place else { return nil }
        return forecast?.passage(day:place.day(Date()))
    }

    func search() async {
        guard phase == .idle, !busy else { return }
        busy = true
        defer { busy = false }
        places = []
        message = "正在搜索地区…"
        do {
            places = try await Weather.search(query)
            message = places.isEmpty ? "没有找到，请试试城市名或拼音。" : "请选择所在地区。"
        } catch { message = "地区搜索失败，请检查网络后重试。" }
    }

    func select(_ p: Place) async {
        guard phase == .idle, !busy else { return }
        if place?.id != p.id { forecast = nil }
        place = p
        UserDefaults.standard.set(try? JSONEncoder().encode(p), forKey:"alarmPlace")
        places = []
        query = ""
        message = ""
        busy = true
        weatherNote = "正在查询天气…"
        defer { busy = false }
        do {
            forecast = try await Weather.fetch(p)
            weatherNote = preview == nil ? "缺少当天预报，请刷新。" : ""
        } catch { weatherNote = preview == nil ? "查询失败，请检查网络后刷新。" : "刷新失败，显示此前的预报。" }
    }

    func loadChallenge() async {
        guard phase == .ringing, reading == nil, let place, !busy else { return }
        busy = true
        defer { busy = false }
        message = "正在更新当地天气…"
        let latest = try? await Weather.fetch(place)
        let day = place.day(Date())
        if latest?.passage(day:day) != nil {
            forecast = latest
            message = ""
        } else {
            message = "更新失败，使用此前获取的当日预报。"
        }
        guard let passage = forecast?.passage(day:day), let r = Reading(weather: passage, extra: armedExtra) else {
            message = "未获取到当地今天的预报。请联网后重试。"
            return
        }
        reading = r
    }

    @Published var message = ""
    @Published var reading: Reading?
    @Published var deadline = Date()
    private var capture: Capture?
    private var voice: Voice?
    private let bell: NSSound?
    init(bell: NSSound? = NSSound(named: "Glass")) {
        self.bell = bell
    }
    private var activity: NSObjectProtocol?
    static let seconds = 15
    private var limit: Task<Void, Never>?
    private var cutoff = ContinuousClock.now
    var secondsLeft: Int {
        let remaining = ContinuousClock.now.duration(to: cutoff).components
        return max(0, Int(remaining.seconds) + (remaining.attoseconds > 0 ? 1 : 0))
    }
    private var timer: Timer?

    func prepare(test: Bool) async {
        guard phase == .idle, !busy, let place, places.isEmpty, Reading.customCount(extra) != nil else { return }
        armedExtra = extra
        phase = .preparing
        message = "正在检查麦克风和本地模型…"
        guard await AVCaptureDevice.requestAccess(for: .audio), AVCaptureDevice.default(for: .audio) != nil else {
            message = "请连接麦克风，并在系统设置的「隐私与安全性」中允许麦克风访问。"
            phase = .idle
            return
        }
        if voice == nil {
            let dir = Bundle.main.resourcePath!
            voice = await Task.detached { Voice(dir) }.value
        }
        guard voice != nil, bell != nil else {
            message = "本地模型或铃声加载失败，请重新构建应用。"
            phase = .idle
            return
        }
        reading = nil
        message = ""
        let calendar = Calendar.current
        let hm = calendar.dateComponents([.hour,.minute], from: time)
        deadline = test ? Date() : calendar.nextDate(after: Date(), matching: hm, matchingPolicy: .nextTime)!
        let day = place.day(deadline)
        if forecast?.passage(day:day) == nil {
            message = "正在查询响铃日期的天气…"
            forecast = try? await Weather.fetch(place)
        }
        guard let text = forecast?.passage(day:day), Reading(text) != nil else {
            phase = .idle
            message = "缺少响铃日期的预报，请联网刷新后再试。"
            return
        }
        message = ""
        phase = .armed
        activity = ProcessInfo.processInfo.beginActivity(options: [.idleSystemSleepDisabled, .userInitiated], reason: "等待朗读闹钟")
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        tick()
    }

    func tick() {
        if phase == .ringing, bell?.isPlaying == false { bell?.play() }
        guard phase == .armed && Date() >= deadline else { return }
        phase = .ringing
        NSApp.activate(ignoringOtherApps: true)
        NSApp.windows.first(where: { $0.canBecomeMain })?.makeKeyAndOrderFront(nil)
        ring()
        Task { await loadChallenge() }
    }

    private func ring() {
        phase = .ringing
        bell?.loops = true
        bell?.play()
    }

    func listen() {
        guard phase == .ringing, reading != nil else { return }
        phase = .warmingUp
        message = "正在准备麦克风，请稍候…"
        bell?.stop()
        let input = Capture()
        do { try input.start() }
        catch {
            message = "无法录音，请检查输入设备后重试。"
            ring()
            return
        }
        capture = input
        limit = Task { [weak self] in
            let deadline = ContinuousClock.now + .seconds(5)
            do {
                try await Task.sleep(for: .seconds(2))
                while !input.bufferedEnough && ContinuousClock.now < deadline {
                    try await Task.sleep(for: .milliseconds(50))
                }
            } catch { return }
            guard let self, self.phase == .warmingUp, self.capture === input else { return }
            guard input.bufferedEnough else {
                _ = input.finish()
                self.capture = nil
                self.limit = nil
                self.message = "麦克风未收到足够音频，请检查输入设备后重试。"
                self.ring()
                return
            }
            self.beginReading()
        }
    }

    private func beginReading() {
        cutoff = .now + .seconds(Self.seconds)
        phase = .listening
        message = "请开始朗读，读完请点击「读完了」。"
        limit = Task { [weak self, cutoff] in
            do { try await Task.sleep(until: cutoff, clock: .continuous) }
            catch { return }
            self?.expire()
        }
    }

    private func expire() {
        guard phase == .listening, let capture else { return }
        _ = capture.finish()
        self.capture = nil
        limit = nil
        message = "录音超时，请重新朗读本段。"
        ring()
    }

    func check() async {
        guard phase == .listening, let capture, let voice else { return }
        limit?.cancel()
        limit = nil
        guard ContinuousClock.now < cutoff else { expire(); return }
        phase = .checking
        let (audio, rate) = capture.finish()
        self.capture = nil
        message = "正在本机识别…"
        let text = await Task.detached { voice.decode(audio, rate: rate) }.value
        if reading?.accept(text, final: true) == true {
            if reading?.complete == true {
                reset("全部读对了，闹钟已关闭。早安！")
                return
            }
            message = "上一段已通过，请继续。"
        } else {
            message = text.isEmpty ? "没听清，请重读本段。" : "听到「\(text)」，请重读本段。"
        }
        ring()
    }

    func cancel() {
        guard phase == .armed else { return }
        reset("已取消定时。")
    }

    private func reset(_ note: String) {
        bell?.stop()
        timer?.invalidate()
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        reading = nil
        message = note
        phase = .idle
    }
}
