import SwiftUI

@main struct NWakeup: App {
    @StateObject private var alarm = Alarm()
    var body: some Scene {
        Window("nwakeup", id: "alarm") {
            Panel(a: alarm).task { if let p = alarm.place { await alarm.select(p) } }.windowDismissBehavior(alarm.phase == .idle ? .automatic : .disabled).onAppear {
                NSApp.setActivationPolicy(.regular)
                NSApp.activate(ignoringOtherApps: true)
            }
        }.windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .appTermination) {
                Button("退出 nwakeup") {
                    if alarm.phase == .idle { NSApp.terminate(nil) }
                }.disabled(alarm.phase != .idle)
            }
        }
    }
}

struct Panel: View {
    @ObservedObject var a: Alarm
    let accent = Color(red:0.08, green:0.39, blue:0.35)
    var body: some View {
        VStack(alignment:.leading, spacing:13) {
            HStack {
                Label("nwakeup", systemImage:"sunrise.fill").font(.title2.bold())
                Spacer()
                Label("本机识别", systemImage:"lock.fill").foregroundStyle(accent)
            }
            Divider()
            switch a.phase {
            case .idle, .preparing:
                HStack {
                    Text("响铃时间").font(.headline)
                    Spacer()
                    DatePicker("",selection:$a.time, displayedComponents:.hourAndMinute)
                        .labelsHidden().controlSize(.large)
                }
                VStack(alignment:.leading,spacing:12) {
                    HStack {
                        TextField("搜索城市或地区，例如上海", text:$a.query)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { if !a.query.isEmpty { Task { await a.search() } } }
                        Button("搜索") { Task { await a.search() } }
                            .disabled(a.query.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    }
                    if !a.places.isEmpty {
                        ScrollView {
                            VStack(alignment:.leading,spacing:10) {
                                ForEach(a.places) { p in
                                    Button(p.label) { Task { await a.select(p) } }.buttonStyle(.link)
                                }
                            }.frame(maxWidth:.infinity,alignment:.leading)
                        }.frame(height:132)
                        Button("取消搜索") { a.places = []; a.query = ""; a.message = "" }
                    } else if let p = a.place {
                        HStack {
                            Label(p.label,systemImage:"mappin.and.ellipse").font(.headline).lineLimit(1)
                            Spacer()
                            Button("刷新") { Task { await a.select(p) } }
                        }
                        if let text = a.preview {
                            Text("当地预报 · " + p.day(Date())).foregroundStyle(.secondary)
                            Text(text).font(.title3).lineSpacing(5).fixedSize(horizontal:false,vertical:true)
                        }
                        if !a.weatherNote.isEmpty { Text(a.weatherNote) }
                    } else {
                        Text("选择地区后，每次响铃会自动查询当地当天的天气。").foregroundStyle(.secondary)
                    }
                }.disabled(a.busy || a.phase != .idle)
                let count = Reading.customCount(a.extra)
                if a.places.isEmpty {
                    VStack(alignment:.leading,spacing:7) {
                        HStack {
                            Text("气温之后的短句").font(.headline)
                            Spacer()
                            if let count { Text("追加 \(count) 段").foregroundStyle(.secondary) }
                        }
                        TextEditor(text:$a.extra).font(.body).scrollContentBackground(.hidden)
                            .padding(7).frame(height:78)
                            .background(.white,in:RoundedRectangle(cornerRadius:9))
                            .disabled(a.phase != .idle)
                        if count == nil {
                            Text("请输入中文短句，数字请写成汉字，去掉特殊符号。").foregroundStyle(.red)
                        } else {
                            Text("每行一句，按标点分段。自动保存，留空只读天气。").foregroundStyle(.secondary)
                        }
                    }
                }
                HStack {
                    Button("立即试响") { Task { await a.prepare(test:true) } }
                    Spacer()
                    Button("设置闹钟") { Task { await a.prepare(test:false) } }.buttonStyle(.borderedProminent)
                }.disabled(count == nil || a.place == nil || a.busy || !a.places.isEmpty || !a.query.isEmpty || a.phase == .preparing)
            case .armed:
                Text("下次响铃 · 电脑本地时间").font(.headline)
                Text(a.deadline,style:.time).font(.system(size:60, weight:.medium, design:.rounded))
                Text(a.deadline,style:.date)
                Text(a.place?.label ?? "")
                Button("取消定时") { a.cancel() }
            default:
                Text(a.place?.label ?? "").font(.headline)
                if a.reading == nil {
                    if a.busy { ProgressView() }
                    else { Button("重试获取天气") { Task { await a.loadChallenge() } } }
                }
                if let r = a.reading {
                    Text("请朗读第 \(r.index+1) / \(r.parts.count) 段").font(.headline)
                    ProgressView(value:Double(r.index),total:Double(r.parts.count))
                    Text(r.current ?? "").font(.system(size:32, weight:.semibold))
                        .frame(maxWidth:.infinity,minHeight:100)
                    if a.phase == .warmingUp {
                        HStack {
                            ProgressView().controlSize(.small)
                            Text("请先别读，等待麦克风就绪").font(.title3.bold())
                        }
                    } else {
                        Button(a.phase == .listening ? "读完了" : "开始朗读") {
                            if a.phase == .listening { Task { await a.check() } }
                            else { a.listen() }
                        }.buttonStyle(.borderedProminent).disabled(a.phase == .checking)
                    }
                    if a.phase == .listening {
                        Label("现在请朗读", systemImage:"mic.fill").font(.title2.bold()).foregroundStyle(accent)
                        TimelineView(.periodic(from:.now,by:0.25)) { _ in
                            Text("剩余 \(a.secondsLeft) 秒，超时将重新响铃并重读本段。")
                                .monospacedDigit().foregroundStyle(accent)
                        }
                    } else if a.phase == .ringing {
                        Text("点击后请等到「现在请朗读」出现再开口。每段限时 \(Alarm.seconds) 秒，等待录音时持续响铃。").foregroundStyle(.secondary)
                    }
                }
            }
            if !a.message.isEmpty {
                Text(a.message).foregroundStyle(accent).lineLimit(4).fixedSize(horizontal:false,vertical:true)
            }
            Spacer(minLength:0)
            Link("天气数据 · Open-Meteo",destination:URL(string:"https://open-meteo.com/")!).font(.caption)
            Text("请保持应用运行、电脑开盖清醒，并打开系统音量。").font(.callout).foregroundStyle(.secondary)
        }
        .controlSize(.large).tint(accent).padding(24).frame(width:540,height:660)
        .background(LinearGradient(colors:[Color(red:1, green:0.95, blue:0.84),.white],startPoint:.topLeading,endPoint:.bottomTrailing))
        .preferredColorScheme(.light)
    }
}
