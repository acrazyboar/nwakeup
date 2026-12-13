import AVFoundation

final class Voice {
    private let model: OpaquePointer
    init?(_ dir: String) {
        guard let ptr = loadModel(dir + "/model.int8.onnx", dir + "/tokens.txt") else { return nil }
        model = ptr
    }
    deinit { SherpaOnnxDestroyOfflineRecognizer(model) }

    func decode(_ samples: [Float], rate: Int32) -> String {
        guard rate > 0, samples.count > Int(rate)/4,
              let stream = SherpaOnnxCreateOfflineStream(model) else { return "" }
        defer { SherpaOnnxDestroyOfflineStream(stream) }
        SherpaOnnxAcceptWaveformOffline(stream, rate, samples, Int32(samples.count))
        SherpaOnnxDecodeOfflineStream(model, stream)
        guard let result = SherpaOnnxGetOfflineStreamResult(stream) else { return "" }
        defer { SherpaOnnxDestroyOfflineRecognizerResult(result) }
        return String(cString: result.pointee.text)
    }
}

final class Capture {
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var samples = [Float]()
    private var rate: Int32 = 0
    // Keep the initial samples as pre-roll, including any speech just before the cue.
    var bufferedEnough: Bool {
        lock.lock()
        defer { lock.unlock() }
        return rate > 0 && samples.count >= Int(rate) / 2
    }

    func start() throws {
        let node = engine.inputNode
        let fmt = node.outputFormat(forBus: 0)
        guard fmt.sampleRate > 0, fmt.channelCount > 0 else { throw CocoaError(.fileReadUnknown) }
        rate = Int32(fmt.sampleRate)
        node.installTap(onBus: 0, bufferSize: 1024, format: fmt) { [weak self] buffer, _ in
            guard let self, let ptr = buffer.floatChannelData?[0] else { return }
            self.lock.lock()
            self.samples.append(contentsOf: UnsafeBufferPointer(start: ptr, count: Int(buffer.frameLength)))
            self.lock.unlock()
        }
        do { try engine.start() } catch {
            node.removeTap(onBus: 0)
            throw error
        }
    }
    func finish() -> ([Float], Int32) {
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        lock.lock()
        defer { lock.unlock() }
        return (samples, rate)
    }
}
