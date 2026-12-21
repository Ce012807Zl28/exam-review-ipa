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
        case subject(Subject), wrong
        var id: String { switch self { case .subject(let s): return s.rawValue; case .wrong: return "wrong" } }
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
                                            Text("\(allQuestions.filter { $0.subject == s }.count) 题")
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

                        Text("离线题库 · 按教科书知识点 · 错题自动收集")
                            .font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.45))
                            .frame(maxWidth: .infinity).padding(.top, 4)
                    }
                    .padding(.horizontal, 20).padding(.bottom, 30)
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(item: $route) { r in
                switch r {
                case .subject(let s): QuizView(subject: s, questions: allQuestions.filter { $0.subject == s }.shuffled())
                case .wrong: QuizView(subject: nil, questions: allQuestions.filter { store.wrong.contains($0.id) }.shuffled())
                }
            }
            .onAppear { appeared = true }
        }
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
