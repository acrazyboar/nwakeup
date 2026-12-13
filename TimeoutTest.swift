import AppKit

// No microphone or model needed for the timeout path.
final class Capture {
    static var finished = 0
    static var ready = false
    var bufferedEnough: Bool { Self.ready }
    func start() throws {}
    func finish() -> ([Float],Int32) { Self.finished += 1; return ([],16000) }
}
final class Voice {
    init?(_ path: String) {}
    func decode(_ audio:[Float],rate:Int32) -> String { fatalError("Unexpected decode") }
}

@main struct TimeoutTest {
    @MainActor static func main() async throws {
        let a = Alarm(bell:nil)
        a.phase = .ringing
        a.reading = Reading("今天的天气是晴天。我要起床。")
        precondition(a.reading!.accept("今天的天气是晴天",final:true))
        a.listen()
        precondition(a.phase == .warmingUp)
        try await Task.sleep(for:.seconds(5.4))
        precondition(a.phase == .ringing && Capture.finished == 1)
        Capture.ready = true
        a.listen()
        try await Task.sleep(for:.seconds(1))
        precondition(a.phase == .warmingUp)
        try await Task.sleep(for:.seconds(1.2))
        precondition(a.phase == .listening && a.secondsLeft == 15)
        try await Task.sleep(for:.seconds(15.5))
        precondition(a.phase == .ringing && a.reading?.index == 1 && Capture.finished == 2)
        a.tick()
        precondition(a.phase == .ringing && a.reading?.current == "我要起床")
        print("Timeout passed")
    }
}
