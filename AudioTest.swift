import AVFoundation
@main struct AudioTest {
    static func main() throws {
        let voice = Voice("model")!
        for path in CommandLine.arguments.dropFirst() {
            let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
            let buf = AVAudioPCMBuffer(pcmFormat:file.processingFormat, frameCapacity:AVAudioFrameCount(file.length))!
            try file.read(into:buf)
            let audio = Array(UnsafeBufferPointer(start:buf.floatChannelData![0],count:Int(buf.frameLength)))
            let text = voice.decode(audio, rate:Int32(file.processingFormat.sampleRate))
            let source = URL(fileURLWithPath:path).deletingPathExtension().lastPathComponent
            var challenge = Reading("今天又是新的一天")!
            let passed = challenge.accept(text, final:true)
            print(source, "->", text, passed)
            precondition(text == source && passed == (source == "今天又是新的一天"))
        }
    }
}
