import SwiftUI
import UIKit

// MARK: - 主题
extension Subject {
    var colors: [Color] {
        switch self {
        case .english: return [Color(red: 0.35, green: 0.55, blue: 1.0), Color(red: 0.65, green: 0.35, blue: 1.0)]
        case .art: return [Color(red: 1.0, green: 0.55, blue: 0.25), Color(red: 1.0, green: 0.25, blue: 0.45)]
        case .politics: return [Color(red: 0.15, green: 0.85, blue: 0.55), Color(red: 0.1, green: 0.6, blue: 0.75)]
        }
    }
    var icon: String {
        switch self { case .english: return "text.book.closed.fill"; case .art: return "paintpalette.fill"; case .politics: return "scale.3d" }
    }
}

// MARK: - 氛围背景：深色底 + 流动渐变光晕 + 轻量粒子（Scroll Shaders / 获奖站设计语言的原生翻译）
struct AmbientBackground: View {
    var tint: [Color]
    @State private var phase = false
    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.04, blue: 0.09).ignoresSafeArea()
            Circle().fill(tint[0].opacity(0.55)).frame(width: 420, height: 420)
                .blur(radius: 110).offset(x: phase ? -110 : -160, y: phase ? -260 : -320)
            Circle().fill(tint[1].opacity(0.5)).frame(width: 380, height: 380)
                .blur(radius: 120).offset(x: phase ? 170 : 120, y: phase ? 300 : 360)
            Circle().fill(Color.cyan.opacity(0.25)).frame(width: 260, height: 260)
                .blur(radius: 100).offset(x: phase ? 60 : -40, y: phase ? 40 : -30)
            ParticleField()
        }
        .ignoresSafeArea()
        .onAppear { withAnimation(.easeInOut(duration: 7).repeatForever(autoreverses: true)) { phase = true } }
        .animation(.easeInOut(duration: 0.8), value: tint[0])
    }
}

struct ParticleField: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let w = Double(size.width), h = Double(size.height)
                for i in 0..<36 {
                    let seed = Double(i) * 137.5
                    let x = (sin(seed) * 0.5 + 0.5) * w + sin(t * 0.25 + seed) * 14
                    let yBase = (cos(seed * 1.7) * 0.5 + 0.5) * h
                    let y = yBase - (t * 9 + seed * 10).truncatingRemainder(dividingBy: h + 40) + 20
                    let yy = y < -20 ? y + h + 40 : y
                    let r = 1.0 + (i % 3 == 0 ? 1.6 : 0.6)
                    let alpha = 0.18 + 0.22 * (0.5 + 0.5 * sin(t * 1.4 + seed))
                    ctx.fill(Path(ellipseIn: CGRect(x: CGFloat(x), y: CGFloat(yy), width: CGFloat(r * 2), height: CGFloat(r * 2))),
                             with: .color(.white.opacity(alpha)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 毛玻璃卡片
struct GlassCard<Content: View>: View {
    var tint: Color = .white
    @ViewBuilder var content: Content
    var body: some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(LinearGradient(colors: [.white.opacity(0.35), tint.opacity(0.25), .white.opacity(0.05)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
            .shadow(color: tint.opacity(0.22), radius: 24, y: 10)
    }
}

// MARK: - 进度环
struct ProgressRing: View {
    var progress: Double
    var colors: [Color]
    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.12), lineWidth: 7)
            Circle().trim(from: 0, to: max(0.001, progress))
                .stroke(AngularGradient(colors: colors + [colors[0]], center: .center),
                        style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.7, dampingFraction: 0.8), value: progress)
            Text("\(Int(progress * 100))%").font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(.white)
        }.frame(width: 58, height: 58)
    }
}

// MARK: - 存储
final class Store: ObservableObject {
    @Published var doneRaw: String = UserDefaults.standard.string(forKey: "doneIDs") ?? "" {
        didSet { UserDefaults.standard.set(doneRaw, forKey: "doneIDs") }
    }
    @Published var wrongRaw: String = UserDefaults.standard.string(forKey: "wrongIDs") ?? "" {
        didSet { UserDefaults.standard.set(wrongRaw, forKey: "wrongIDs") }
    }
    @Published var bestStreak: Int = UserDefaults.standard.integer(forKey: "bestStreak") {
        didSet { UserDefaults.standard.set(bestStreak, forKey: "bestStreak") }
    }
    var done: Set<Int> { Set(doneRaw.split(separator: ",").compactMap { Int($0) }) }
    var wrong: Set<Int> { Set(wrongRaw.split(separator: ",").compactMap { Int($0) }) }
    func markDone(_ id: Int, correct: Bool) {
        var d = done; d.insert(id); doneRaw = d.map(String.init).joined(separator: ",")
        var w = wrong
        if correct { w.remove(id) } else { w.insert(id) }
        wrongRaw = w.map(String.init).joined(separator: ",")
    }
    func progress(_ s: Subject) -> Double {
        let qs = allQuestions.filter { $0.subject == s }
        guard !qs.isEmpty else { return 0 }
        return Double(qs.filter { done.contains($0.id) }.count) / Double(qs.count)
    }
}

func haptic(_ correct: Bool) {
    let gen = UINotificationFeedbackGenerator()
    gen.prepare()
    gen.notificationOccurred(correct ? .success : .error)
}

// MARK: - App
@main
struct ExamReviewApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup { HomeView().environmentObject(store).preferredColorScheme(.dark) }
    }
}

struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var appeared = false
    @State private var route: Route? = nil
    enum Route: Identifiable {
        case subject(Subject), wrong, checklist
        var id: String { switch self { case .subject(let s): return s.rawValue; case .wrong: return "wrong"; case .checklist: return "checklist" } }
    }
    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground(tint: Subject.english.colors)
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("期末冲刺").font(.system(size: 44, weight: .black, design: .rounded)).foregroundStyle(.white)
                            Text("英语是重点 · 一道一道来 · 答完立刻看解析")
                                .font(.system(size: 16, weight: .medium)).foregroundStyle(.white.opacity(0.75))
                            Text("12月28日 美术史 · 12月29日 英语 + 思政")
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.55))
                        }
                        .padding(.top, 18)
                        .opacity(appeared ? 1 : 0).offset(y: appeared ? 0 : 24)

                        ForEach(Array(Subject.allCases.enumerated()), id: \.element.id) { idx, s in
                            Button { route = .subject(s) } label: {
                                GlassCard(tint: s.colors[0]) {
                                    HStack(spacing: 16) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                .fill(LinearGradient(colors: s.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                                .frame(width: 62, height: 62)
                                                .shadow(color: s.colors[0].opacity(0.6), radius: 14, y: 6)
                                            Image(systemName: s.icon).font(.system(size: 27, weight: .bold)).foregroundStyle(.white)
                                        }
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(s.title).font(.system(size: 24, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                                            Text(s.subtitle).font(.system(size: 13.5)).foregroundStyle(.white.opacity(0.7))
                                            Text(s == .english ? "\(allQuestions.filter { $0.subject == s }.count) 题 · 每批 20 题" : "\(allQuestions.filter { $0.subject == s }.count) 题")
                                                .font(.system(size: 12.5, weight: .bold)).foregroundStyle(s.colors[0])
                                        }
                                        Spacer()
                                        ProgressRing(progress: store.progress(s), colors: s.colors)
                                    }.padding(20)
                                }
                            }
                            .buttonStyle(SpringButtonStyle())
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared ? 0 : 36)
                            .animation(.spring(response: 0.65, dampingFraction: 0.78).delay(0.12 * Double(idx + 1)), value: appeared)
                        }

                        Button { route = .checklist } label: {
                            GlassCard(tint: .green) {
                                HStack(spacing: 14) {
                                    Image(systemName: "checklist")
                                        .font(.system(size: 34)).foregroundStyle(.green)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("知识清单").font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                                        Text("三科考点一页看完 · 考前速览")
                                            .font(.system(size: 13.5)).foregroundStyle(.white.opacity(0.7))
                                    }
                                    Spacer()
                                }.padding(18)
                            }
                        }
                        .buttonStyle(SpringButtonStyle())
                        .opacity(appeared ? 1 : 0).offset(y: appeared ? 0 : 36)
                        .animation(.spring(response: 0.65, dampingFraction: 0.78).delay(0.45), value: appeared)

                        Button { route = .wrong } label: {
                            GlassCard(tint: .orange) {
                                HStack(spacing: 14) {
                                    Image(systemName: "arrow.counterclockwise.circle.fill")
                                        .font(.system(size: 34)).foregroundStyle(.orange)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("错题重刷").font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                                        Text(store.wrong.isEmpty ? "暂无错题，先去刷一轮" : "\(store.wrong.count) 道错题等着你")
                                            .font(.system(size: 13.5)).foregroundStyle(.white.opacity(0.7))
                                    }
                                    Spacer()
                                    if store.bestStreak > 1 {
                                        Label("\(store.bestStreak) 连对", systemImage: "flame.fill")
                                            .font(.system(size: 13, weight: .bold)).foregroundStyle(.orange)
                                    }
                                }.padding(18)
                            }
                        }
                        .buttonStyle(SpringButtonStyle())
                        .opacity(appeared ? 1 : 0).offset(y: appeared ? 0 : 36)
                        .animation(.spring(response: 0.65, dampingFraction: 0.78).delay(0.5), value: appeared)

                        Text("zaie1ng")
                            .font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.35))
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, 20).padding(.bottom, 30)
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(item: $route) { r in
                switch r {
                case .subject(let s): QuizView(subject: s, questions: batchQuestions(s))
                case .wrong: QuizView(subject: nil, questions: allQuestions.filter { store.wrong.contains($0.id) }.shuffled())
                case .checklist: ChecklistView()
                }
            }
            .onAppear { appeared = true }
        }
    }

    // 英语题量大，每轮只出 20 题，优先没做过的；做完回首页再点继续下一批
    func batchQuestions(_ s: Subject) -> [Question] {
        let qs = allQuestions.filter { $0.subject == s }
        guard s == .english else { return qs.shuffled() }
        let undone = qs.filter { !store.done.contains($0.id) }.shuffled()
        let done = qs.filter { store.done.contains($0.id) }.shuffled()
        return Array((undone + done).prefix(20))
    }
}

struct SpringButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .animation(.spring(response: 0.32, dampingFraction: 0.62), value: configuration.isPressed)
    }
}

// MARK: - 答题
struct QuizView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    var subject: Subject?
    @State var questions: [Question]
    @State private var index = 0
    @State private var picked: Int? = nil
    @State private var revealed = false
    @State private var streak = 0
    @State private var correctCount = 0
    @State private var finished = false
    @State private var shake: CGFloat = 0
    @State private var pop = false

    var tint: [Color] { subject?.colors ?? [Color.orange, Color.pink] }
    var current: Question? { index < questions.count ? questions[index] : nil }

    var body: some View {
        ZStack {
            AmbientBackground(tint: tint)
            if questions.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundStyle(.green)
                    Text("这里暂时没有题").font(.system(size: 22, weight: .bold)).foregroundStyle(.white)
                    Button("返回") { dismiss() }.font(.system(size: 17, weight: .bold))
                }
            } else if finished {
                finishView
            } else if let q = current {
                VStack(spacing: 16) {
                    header(q)
                    ScrollView {
                        VStack(spacing: 16) {
                            GlassCard(tint: tint[0]) {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack {
                                        Text(q.tag).font(.system(size: 12.5, weight: .bold))
                                            .padding(.horizontal, 10).padding(.vertical, 5)
                                            .background(tint[0].opacity(0.25), in: Capsule()).foregroundStyle(.white)
                                        Spacer()
                                        if streak >= 2 {
                                            Label("\(streak) 连对", systemImage: "flame.fill")
                                                .font(.system(size: 14, weight: .black)).foregroundStyle(.orange)
                                                .scaleEffect(pop ? 1.35 : 1)
                                        }
                                    }
                                    Text(q.stem).font(.system(size: 23, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                                }.padding(22).frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .offset(x: shake)

                            if q.isCard {
                                cardOptions(q)
                            } else {
                                ForEach(Array(q.options.enumerated()), id: \.offset) { i, opt in
                                    optionButton(q, i, opt)
                                }
                            }

                            if revealed {
                                GlassCard(tint: isCorrect(q) ? .green : .red) {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Label(q.isCard ? "答案要点" : (isCorrect(q) ? "答对了" : "答错了，记住这个"),
                                              systemImage: q.isCard ? "lightbulb.fill" : (isCorrect(q) ? "checkmark.circle.fill" : "xmark.circle.fill"))
                                            .font(.system(size: 17, weight: .heavy))
                                            .foregroundStyle(q.isCard ? .yellow : (isCorrect(q) ? .green : .red))
                                        Text(q.explain).font(.system(size: 16.5)).foregroundStyle(.white.opacity(0.92))
                                            .fixedSize(horizontal: false, vertical: true)
                                    }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .transition(.move(edge: .bottom).combined(with: .opacity))

                                Button { next() } label: {
                                    Text(index + 1 >= questions.count ? "看结果" : "下一题")
                                        .font(.system(size: 19, weight: .black, design: .rounded)).foregroundStyle(.white)
                                        .frame(maxWidth: .infinity).padding(.vertical, 17)
                                        .background(LinearGradient(colors: tint, startPoint: .leading, endPoint: .trailing),
                                                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                        .shadow(color: tint[0].opacity(0.55), radius: 18, y: 8)
                                }
                                .buttonStyle(SpringButtonStyle())
                                .transition(.scale(scale: 0.9).combined(with: .opacity))
                            }
                        }
                        .padding(.horizontal, 20).padding(.bottom, 28)
                        .id(index)
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                removal: .move(edge: .leading).combined(with: .opacity)))
                    }
                }
            }
        }
        .navigationBarHidden(true)
    }

    func header(_ q: Question) -> some View {
        HStack(spacing: 14) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left").font(.system(size: 17, weight: .black)).foregroundStyle(.white)
                    .frame(width: 40, height: 40).background(.ultraThinMaterial, in: Circle())
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(subject?.title ?? "错题重刷").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.14))
                        Capsule().fill(LinearGradient(colors: tint, startPoint: .leading, endPoint: .trailing))
                            .frame(width: geo.size.width * CGFloat(index) / CGFloat(max(1, questions.count)))
                    }
                }.frame(height: 7)
                .animation(.spring(response: 0.6, dampingFraction: 0.85), value: index)
            }
            Text("\(index + 1)/\(questions.count)")
                .font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.8))
        }
        .padding(.horizontal, 20).padding(.top, 10)
    }

    func isCorrect(_ q: Question) -> Bool { q.isCard || picked == q.answer }

    @ViewBuilder func cardOptions(_ q: Question) -> some View {
        if !revealed {
            Button {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { revealed = true }
                store.markDone(q.id, correct: true); correctCount += 1
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Text("想好了，点开看答案要点")
                    .font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 18)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.25), lineWidth: 1))
            }.buttonStyle(SpringButtonStyle())
        }
    }

    func optionButton(_ q: Question, _ i: Int, _ opt: String) -> some View {
        let state: Int = !revealed ? 0 : (i == q.answer ? 1 : (i == picked ? 2 : 0))
        return Button { pick(q, i) } label: {
            HStack(spacing: 14) {
                Text(["A", "B", "C", "D"][i])
                    .font(.system(size: 15, weight: .black, design: .rounded)).foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(state == 1 ? Color.green : (state == 2 ? Color.red : tint[0].opacity(0.45)), in: Circle())
                Text(opt).font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer()
                if state == 1 { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).font(.system(size: 22)) }
                if state == 2 { Image(systemName: "xmark.circle.fill").foregroundStyle(.red).font(.system(size: 22)) }
            }
            .padding(17)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(state == 1 ? Color.green.opacity(0.8) : (state == 2 ? Color.red.opacity(0.8) : .white.opacity(0.16)),
                        lineWidth: state == 0 ? 1 : 2))
            .scaleEffect(revealed && i == q.answer ? 1.02 : 1)
        }
        .buttonStyle(SpringButtonStyle())
        .disabled(revealed)
        .animation(.spring(response: 0.45, dampingFraction: 0.7), value: revealed)
    }

    func pick(_ q: Question, _ i: Int) {
        guard !revealed else { return }
        picked = i
        let ok = i == q.answer
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { revealed = true }
        haptic(ok)
        store.markDone(q.id, correct: ok)
        if ok {
            correctCount += 1; streak += 1
            if streak > store.bestStreak { store.bestStreak = streak }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.45)) { pop = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { pop = false }
            }
        } else {
            streak = 0
            withAnimation(.spring(response: 0.12, dampingFraction: 0.3).repeatCount(3, autoreverses: true)) { shake = 9 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { shake = 0 }
        }
    }

    func next() {
        withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
            if index + 1 >= questions.count { finished = true }
            else { index += 1; picked = nil; revealed = false }
        }
    }

    var finishView: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle().fill(LinearGradient(colors: tint, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 130, height: 130).shadow(color: tint[0].opacity(0.6), radius: 30, y: 12)
                VStack(spacing: 2) {
                    Text("\(correctCount)").font(.system(size: 46, weight: .black, design: .rounded)).foregroundStyle(.white)
                    Text("/ \(questions.count) 题").font(.system(size: 14, weight: .bold)).foregroundStyle(.white.opacity(0.85))
                }
            }
            Text(correctCount == questions.count ? "全对，稳了" : "这一轮刷完了")
                .font(.system(size: 30, weight: .black, design: .rounded)).foregroundStyle(.white)
            Text(store.wrong.isEmpty ? "错题本是空的，保持住" : "错题已收进错题本，回首页重刷")
                .font(.system(size: 15.5)).foregroundStyle(.white.opacity(0.75))
            Button { dismiss() } label: {
                Text("回首页").font(.system(size: 18, weight: .black)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(LinearGradient(colors: tint, startPoint: .leading, endPoint: .trailing),
                                in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }.buttonStyle(SpringButtonStyle()).padding(.horizontal, 24)
        }.padding(24)
    }
}

// MARK: - 知识清单（三科考点速览，内容与网页版一致）
struct ChecklistView: View {
    @Environment(\.dismiss) var dismiss
    let sections: [(String, Color, [(String, String)])] = [
        ("📘 英语（重点）", Color(red: 0.35, green: 0.55, blue: 1.0), [
            ("Unit1-6主题词", "journey/college/dream · friendship/trust/share · family/parent/care · exercise/health/energy · animal/nature/protect · social network/comment/share"),
            ("介词搭配", "provide sb with sth · be fond of doing · be interested in · be good at · thank sb for · arrive in大城市/at小地点 · be afraid of · look forward to doing"),
            ("动词形式", "want/decide/ask sb to do · finish/enjoy doing · ask sb not to do · Don't forget to do(还没做)/doing(做过)"),
            ("定语从句", "人用 who，物用 which，人或物都可 that"),
            ("被动语态", "be + 过去分词；将来 will be done；情态 should be done"),
            ("时态标志", "yesterday过去式 · tomorrow will · already现在完成 has done · since+时间点/for+时间段"),
            ("易混", "have been to去过已回 / have gone to去了没回 · interesting修饰物/interested修饰人 · than比较级 · so...that · neither...nor就近原则 · there be就近原则 · how much不可数/how many可数"),
            ("翻译句型", "be responsible for · be glad to do · Let's do · 祈使句原形 · 宾语从句陈述语序 where he is"),
        ]),
        ("🎨 中外美术简史", Color(red: 1.0, green: 0.55, blue: 0.25), [
            ("史前", "拉斯科(法国)、阿尔塔米拉(西班牙)洞窟壁画 · 维伦多夫的维纳斯(旧石器) · 斯通亨治(新石器巨石)"),
            ("古代", "汉谟拉比法典(两河流域) · 吉萨金字塔(古埃及) · 帕特农神庙、掷铁饼者米隆(古希腊) · 斗兽场(古罗马)"),
            ("中世纪", "拜占庭圣索菲亚 · 哥特式巴黎圣母院(尖拱/飞扶壁/彩窗)"),
            ("文艺复兴三杰", "达芬奇蒙娜丽莎 · 米开朗基罗大卫 · 拉斐尔雅典学院"),
            ("17-19世纪", "巴洛克动感华丽 · 洛可可华托轻盈 · 新古典大卫马拉之死 · 浪漫德拉克洛瓦自由引导人民 · 现实米勒拾穗者"),
            ("印象vs后印象（最易混）", "印象=光色瞬间户外写生(莫奈日出印象)；后印象=主观感受(梵高星月夜/塞尚/高更)"),
            ("20世纪", "立体毕加索格尔尼卡 · 超现实达利梦境"),
            ("中国", "仰韶彩陶人面鱼纹 · 商青铜司母戊鼎 · 秦兵马俑 · 战国帛画人物御龙图 · 汉马王堆 · 顾恺之洛神赋图 · 阎立本步辇图 · 吴道子画圣 · 敦煌莫高窟 · 范宽溪山行旅图 · 张择端清明上河图(风俗画)"),
            ("元四家/吴门四家", "元四家：黄公望富春山居图、吴镇、倪瓒、王蒙（赵孟頫不在内）· 吴门四家：沈周、文徵明、唐寅、仇英 · 文人画诗书画结合重意境 · 董其昌南北宗论 · 海派任伯年吴昌硕 · 徐悲鸿画马"),
            ("中外对照", "汉=罗马 · 唐=中世纪 · 宋=文艺复兴前夕 · 明清=巴洛克到新古典"),
        ]),
        ("⚖️ 思想道德与法治", Color(red: 0.15, green: 0.85, blue: 0.55), [
            ("核心/原则", "社会主义道德核心=为人民服务，原则=集体主义"),
            ("人生价值", "本质=个人对社会的贡献"),
            ("核心价值观24字", "国家富强民主文明和谐 · 社会自由平等公正法治 · 公民爱国敬业诚信友善"),
            ("为人民服务人生观科学性三点", "①历史唯物主义基础 ②个人与社会有机统一 ③无产阶级本质和历史使命的客观要求"),
            ("社会公德", "文明礼貌、助人为乐、爱护公物、保护环境、遵纪守法"),
            ("职业道德", "爱岗敬业、诚实守信、办事公道、服务群众、奉献社会(最高层次)"),
            ("家庭美德", "尊老爱幼、男女平等、夫妻和睦、勤俭持家、邻里互助"),
            ("爱国", "四爱(河山/同胞/文化/国家)；做忠诚爱国者=维护统一+国家安全意识+民族团结"),
            ("理想信念", "理想是信念的根据前提，信念是理想实现的保障；实现理想根本途径=勇于实践、艰苦奋斗；共同理想=走中国特色社会主义道路、实现民族复兴"),
            ("法治", "宪法最高效力；法律靠国家强制力保障；法律权威=外在强制力+内在说服力"),
        ]),
    ]
    var body: some View {
        ZStack {
            AmbientBackground(tint: Subject.politics.colors)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("知识清单").font(.system(size: 38, weight: .black, design: .rounded)).foregroundStyle(.white)
                        Text("考前速览 · 看完再刷题").font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.75))
                    }.padding(.top, 18)
                    ForEach(Array(sections.enumerated()), id: \.offset) { _, sec in
                        GlassCard(tint: sec.1) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(sec.0).font(.system(size: 21, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                                ForEach(Array(sec.2.enumerated()), id: \.offset) { _, row in
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(row.0).font(.system(size: 14.5, weight: .bold)).foregroundStyle(sec.1)
                                        Text(row.1).font(.system(size: 14.5)).foregroundStyle(.white.opacity(0.88))
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }.padding(20)
                        }
                    }
                    Button { dismiss() } label: {
                        Text("回首页刷题").font(.system(size: 18, weight: .black)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 16)
                            .background(LinearGradient(colors: Subject.politics.colors, startPoint: .leading, endPoint: .trailing),
                                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }.buttonStyle(SpringButtonStyle())
                }
                .padding(.horizontal, 20).padding(.bottom, 30)
            }
        }
        .navigationBarHidden(true)
    }
}
