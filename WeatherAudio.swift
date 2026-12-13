import AVFoundation
@main struct WeatherAudio {
    static func main() throws {
        let voice = Voice("model")!
        let f = Forecast(daily:.init(time:["today"],weather_code:[81],temperature_2m_min:[9.8],temperature_2m_max:[13.1]))
        var r = Reading(weather:f.passage(day:"today")!,extra:"今天又是新的一天\n我要起床迎接清晨")!
        precondition(r.parts.count == 5)
        for (word,expected) in [("今天的天气是晴天",false),("今天的天气是阵雨",true),("最低气温零下五度",false),("最低气温十度",true),("最高气温十三度",true),("我要起床迎接清晨",false),("今天又是新的一天",true),("我要起床迎接清晨",true)] {
            let folder = word.hasPrefix("我要") || word.hasPrefix("今天又") ? "samples" : "weatherSamples"
            let file = try AVAudioFile(forReading: URL(fileURLWithPath:"\(folder)/\(word).aiff"))
            let buf = AVAudioPCMBuffer(pcmFormat:file.processingFormat, frameCapacity:AVAudioFrameCount(file.length))!
            try file.read(into:buf)
            let audio = Array(UnsafeBufferPointer(start:buf.floatChannelData![0],count:Int(buf.frameLength)))
            let text = voice.decode(audio,rate:Int32(file.processingFormat.sampleRate))
            let result = r.accept(text, final:true)
            print(text,result)
            precondition(result == expected && text == word)
        }
        precondition(r.complete)
    }
}
