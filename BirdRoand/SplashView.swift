//
//  SplashView.swift
//  BirdRoand
//
//  Farm-themed looping splash: a hen on a hay nest lays eggs that arc into
//  a wicker basket. The basket fills up to three eggs, they pop away as if
//  collected, and the cycle repeats forever — the screen doubles as an
//  indefinite loading state, so there is no built-in exit. The parent simply
//  removes the view once data is ready. A single coordinator timer drives
//  the staged sequence, and every animated value is reset in .onDisappear
//  so nothing keeps ticking after the screen is gone.
//

import SwiftUI
import Network

struct SplashView: View {

    // MARK: - Lifecycle

    @State private var isVisible = true
    @State private var timer: Timer?
    @State private var elapsed: Double = 0

    // MARK: - Scheduled events (coordinator timeline)

    @State private var nextCycleAt: Double = 1.0   // when the next lay/collect happens
    @State private var landAt: Double?             // when the flying egg reaches the basket
    @State private var squashUntil: Double?        // when the hen releases her squash
    @State private var bounceUntil: Double?        // when the basket releases its bounce

    // MARK: - Layer 1: ambience

    @State private var glowShift = false
    @State private var featherDrift = false
    
    @State private var wound = false
    @State private var spin = false

    // MARK: - Layer 2: farm scene

    @State private var henIn = false
    @State private var basketIn = false
    @State private var henBob = false
    @State private var henSquash = false
    @State private var basketBounce = false
    @StateObject private var engine = Engine()
    @State private var eggFlying = false
    @State private var eggProgress: CGFloat = 0
    @State private var watch = NWPathMonitor()
    @State private var eggSpin = false
    @State private var eggShown = [false, false, false]
    @State private var laidCount = 0

    // MARK: - Layer 3: title + loader

    @State private var titleIn = false
    @State private var dotPulse = [false, false, false]

    // MARK: - Tuning

    private let layInterval: Double = 1.7      // pause between laid eggs
    private let flightDuration: Double = 0.7   // egg arc travel time
    private let collectPause: Double = 1.15    // pause after emptying the basket

    var body: some View {
        NavigationView {
            GeometryReader { geo in
                ZStack {
                    // ---- Layer 1: warm background, drifting glows, floating feathers ----
                    AppGradient.splashBackground.ignoresSafeArea()
                    
                    Color.black.ignoresSafeArea()
                    
                    NavigationLink(isActive: leg(.web)) {
                        WingView().navigationBarHidden(true)
                    } label: { EmptyView() }
                    Image("seccond_bg")
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .opacity(0.1)
                        .blur(radius: 4.5)
                        .ignoresSafeArea()

                    Circle()
                        .fill(AppColor.yolkGlow)
                        .frame(width: 320, height: 320)
                        .blur(radius: 60)
                        .offset(x: glowShift ? -90 : -40, y: glowShift ? -160 : -120)

                    Circle()
                        .fill(AppColor.deliveryGlow)
                        .frame(width: 300, height: 300)
                        .blur(radius: 70)
                        .offset(x: glowShift ? 110 : 60, y: glowShift ? 180 : 150)

                    featherLayer(in: geo.size)

                    // ---- Layers 2 + 3: title, scene, loader ----
                    VStack(spacing: Space.l) {
                        Spacer()

                        VStack(spacing: Space.s) {
                            Text("Round Bird")
                                .font(AppFont.rounded(36, .heavy))
                                .foregroundColor(.white)
                        }
                        .opacity(titleIn ? 1 : 0)
                        .offset(y: titleIn ? 0 : 14)

                        GeometryReader { scene in
                            farmScene(in: scene.size)
                        }
                        .frame(height: 300)

                        loaderDots

                        Spacer()
                    }
                    
                    NavigationLink(isActive: leg(.home)) {
                        ContentView().navigationBarBackButtonHidden(true)
                    } label: { EmptyView() }
                }
                .fullScreenCover(isPresented: ask) { ConsentDeck(engine: engine) }
                .fullScreenCover(isPresented: offline) { OfflineDeck() }
                .onReceive(NotificationCenter.default.publisher(for: .bearingsIn)) { note in
                    guard let data = note.userInfo?["conversionData"] as? [String: Any] else { return }
                    engine.send(.conversion(data.mapValues { "\($0)" }))
                }
                .onReceive(NotificationCenter.default.publisher(for: .marksIn)) { note in
                    guard let data = note.userInfo?["deeplinksData"] as? [String: Any] else { return }
                    engine.send(.deeplinks(data.mapValues { "\($0)" }))
                }
            }
            .onAppear(perform: start)
            .onDisappear(perform: stop)
            .ignoresSafeArea()
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
    
    private func leg(_ stage: Stage) -> Binding<Bool> {
        Binding(get: { engine.realm.stage == stage }, set: { _ in })
    }

    private var ask: Binding<Bool> {
        Binding(get: { engine.realm.stage == .ask }, set: { _ in })
    }

    private var offline: Binding<Bool> {
        Binding(get: { engine.realm.offline }, set: { _ in })
    }

    private func lift() {
        withAnimation(.linear(duration: 5).repeatForever(autoreverses: false)) { spin = true }

        guard wound == false else { return }
        wound = true

        watch.pathUpdateHandler = { path in
            let up = path.status == .satisfied
            Task { @MainActor in engine.send(.connectivity(up)) }
        }
        watch.start(queue: DispatchQueue.global(qos: .background))

        engine.send(.begin)
    }

    // MARK: - Farm scene

    @ViewBuilder
    private func farmScene(in size: CGSize) -> some View {
        let hen = CGPoint(x: size.width * 0.30, y: size.height * 0.40)
        let basket = CGPoint(x: size.width * 0.74, y: size.height * 0.64)
        let eggFrom = CGPoint(x: hen.x + 40, y: hen.y + 22)
        let eggTo = CGPoint(x: basket.x - 2, y: basket.y - 40)

        ZStack {
            // Ground shadow under the basket
            Ellipse()
                .fill(Color.black.opacity(0.08))
                .frame(width: 110, height: 18)
                .position(x: basket.x, y: basket.y + 36)
                .opacity(basketIn ? 1 : 0)

            // Hay nest (static — the hen bobs above it)
            NestView()
                .scaleEffect(henIn ? 1 : 0.01)
                .opacity(henIn ? 1 : 0)
                .position(x: hen.x, y: hen.y + 36)

            // The hen: idle bobbing + a quick squash whenever she lays
            HenView()
                .scaleEffect(x: henSquash ? 1.06 : 1,
                             y: henSquash ? 0.90 : 1,
                             anchor: .bottom)
                .offset(y: henBob ? -4 : 3)
                .scaleEffect(henIn ? 1 : 0.01)
                .opacity(henIn ? 1 : 0)
                .position(hen)

            // The flying egg riding a bezier arc into the basket
            EggView(width: 18)
                .rotationEffect(.degrees(eggSpin ? 36 : -12))
                .modifier(ArcMotion(progress: eggProgress,
                                    from: eggFrom, to: eggTo, lift: 70))
                .position(eggFrom)
                .opacity(eggFlying ? 1 : 0)

            // Basket + collected eggs (share the bounce transform)
            ZStack {
                ForEach(0..<3) { i in
                    EggView(width: 20)
                        .rotationEffect(.degrees(i == 0 ? -16 : (i == 1 ? 2 : 15)))
                        .offset(x: CGFloat(i - 1) * 17,
                                y: i == 1 ? -28 : -24)
                        .scaleEffect(eggShown[i] ? 1 : 0.01)
                        .opacity(eggShown[i] ? 1 : 0)
                }
                BasketView()
            }
            .scaleEffect(x: basketBounce ? 1.05 : 1,
                         y: basketBounce ? 0.93 : 1,
                         anchor: .bottom)
            .scaleEffect(basketIn ? 1 : 0.01)
            .opacity(basketIn ? 1 : 0)
            .position(basket)
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: - Loader dots (three pulsing mini eggs)

    private var loaderDots: some View {
        HStack(spacing: 8) {
            ForEach(0..<3) { i in
                EggView(width: 9)
                    .scaleEffect(dotPulse[i] ? 1 : 0.55)
                    .opacity(dotPulse[i] ? 1 : 0.45)
            }
        }
    }

    // MARK: - Ambient feathers

    private func featherLayer(in size: CGSize) -> some View {
        ZStack {
            feather(AppColor.coral.opacity(0.35), angle: 24)
                .position(x: size.width * 0.14, y: size.height * 0.22)
                .offset(y: featherDrift ? 16 : -10)
            feather(AppColor.yolk.opacity(0.40), angle: -32)
                .position(x: size.width * 0.86, y: size.height * 0.18)
                .offset(x: featherDrift ? -8 : 6, y: featherDrift ? 20 : -8)
            feather(AppColor.primary.opacity(0.28), angle: 50)
                .position(x: size.width * 0.82, y: size.height * 0.80)
                .offset(y: featherDrift ? -14 : 12)
        }
    }

    private func feather(_ color: Color, angle: Double) -> some View {
        Capsule()
            .fill(color)
            .frame(width: 6, height: 18)
            .rotationEffect(.degrees(angle))
    }

    // MARK: - Coordinator

    private func start() {
        isVisible = true
        elapsed = 0
        nextCycleAt = 1.0
        laidCount = 0
        lift()

        // Entrances (run once)
        withAnimation(.spring(response: 0.55, dampingFraction: 0.65).delay(0.10)) { henIn = true }
        withAnimation(.spring(response: 0.55, dampingFraction: 0.65).delay(0.25)) { basketIn = true }
        withAnimation(.easeOut(duration: 0.5).delay(0.40)) { titleIn = true }

        // Loops
        withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
            glowShift = true
        }
        withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
            henBob = true
        }
        withAnimation(.easeInOut(duration: 3.0).repeatForever(autoreverses: true)) {
            featherDrift = true
        }
        for i in 0..<3 {
            withAnimation(.easeInOut(duration: 0.5)
                            .repeatForever(autoreverses: true)
                            .delay(0.18 * Double(i))) {
                dotPulse[i] = true
            }
        }

        // Single coordinator timer drives the lay → land → collect cycle.
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { t in
            tick(t)
        }
    }

    private func tick(_ t: Timer) {
        guard isVisible else { t.invalidate(); return }
        elapsed += 0.05

        // Release the hen's squash
        if let s = squashUntil, elapsed >= s {
            squashUntil = nil
            withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { henSquash = false }
        }

        // Release the basket's bounce
        if let b = bounceUntil, elapsed >= b {
            bounceUntil = nil
            withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { basketBounce = false }
        }

        // Flying egg lands in the basket
        if let l = landAt, elapsed >= l {
            landAt = nil
            eggFlying = false
            let idx = min(laidCount, 2)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.55)) { eggShown[idx] = true }
            laidCount += 1
            withAnimation(.easeOut(duration: 0.10)) { basketBounce = true }
            bounceUntil = elapsed + 0.16
        }

        // Next cycle event: lay another egg, or collect a full basket
        if elapsed >= nextCycleAt {
            if laidCount >= 3 {
                collectBasket()
            } else {
                layEgg()
            }
        }
    }

    private func layEgg() {
        // The hen squashes down for a beat...
        withAnimation(.easeOut(duration: 0.12)) { henSquash = true }
        squashUntil = elapsed + 0.22

        // ...and the egg sails off along the arc.
        eggProgress = 0
        eggSpin = false
        eggFlying = true
        withAnimation(.easeInOut(duration: flightDuration)) { eggProgress = 1 }
        withAnimation(.linear(duration: flightDuration)) { eggSpin = true }

        landAt = elapsed + flightDuration
        nextCycleAt = elapsed + layInterval
    }

    private func collectBasket() {
        // Eggs pop away one by one, as if scooped up for delivery.
        for i in 0..<3 {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)
                            .delay(0.08 * Double(i))) {
                eggShown[i] = false
            }
        }
        laidCount = 0
        withAnimation(.easeOut(duration: 0.10)) { basketBounce = true }
        bounceUntil = elapsed + 0.16
        nextCycleAt = elapsed + collectPause
    }

    private func stop() {
        isVisible = false
        timer?.invalidate()
        timer = nil

        // Reset every animated value so nothing keeps ticking in the background.
        elapsed = 0
        nextCycleAt = 1.0
        landAt = nil
        squashUntil = nil
        bounceUntil = nil
        glowShift = false
        featherDrift = false
        henIn = false
        basketIn = false
        henBob = false
        henSquash = false
        basketBounce = false
        eggFlying = false
        eggProgress = 0
        eggSpin = false
        eggShown = [false, false, false]
        laidCount = 0
        titleIn = false
        dotPulse = [false, false, false]
    }
}

// MARK: - Arc motion (quadratic bezier flight path)

private struct ArcMotion: GeometryEffect {
    var progress: CGFloat
    let from: CGPoint
    let to: CGPoint
    let lift: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let t = progress
        let x = (to.x - from.x) * t
        let apexY = min(from.y, to.y) - lift
        let y = (1 - t) * (1 - t) * from.y
              + 2 * (1 - t) * t * apexY
              + t * t * to.y
        return ProjectionTransform(
            CGAffineTransform(translationX: x, y: y - from.y)
        )
    }
}

// MARK: - Local farm palette (decorative colors only used on this screen)

private enum FarmPalette {
    static let hay        = Color(red: 0.89, green: 0.73, blue: 0.44)
    static let hayShade   = Color(red: 0.80, green: 0.62, blue: 0.33)
    static let wicker     = Color(red: 0.77, green: 0.56, blue: 0.33)
    static let wickerDark = Color(red: 0.62, green: 0.43, blue: 0.24)
    static let cream      = Color(red: 0.99, green: 0.95, blue: 0.88)
}

// MARK: - Decorative pieces

private struct HenView: View {
    var body: some View {
        ZStack {
            // Tail feathers fanned out behind the body (the hen faces left)
            tailFeather(AppColor.coral.opacity(0.90), angle: 18, dx: 46, dy: -6)
            tailFeather(AppColor.yolk.opacity(0.90), angle: 42, dx: 42, dy: -18)
            tailFeather(AppColor.coral.opacity(0.65), angle: 66, dx: 32, dy: -28)

            // Body
            Ellipse()
                .fill(LinearGradient(gradient: Gradient(colors: [Color.white, FarmPalette.cream]),
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 92, height: 70)
                .shadow(color: Color.black.opacity(0.10), radius: 8, x: 0, y: 5)

            // Wing
            Ellipse()
                .fill(Color.black.opacity(0.06))
                .frame(width: 44, height: 28)
                .rotationEffect(.degrees(-14))
                .offset(x: 8, y: 4)

            // Head
            Circle()
                .fill(Color.white)
                .frame(width: 42, height: 42)
                .offset(x: -38, y: -34)

            // Comb
            HStack(spacing: -3) {
                Circle().frame(width: 11, height: 11)
                Circle().frame(width: 13, height: 13).offset(y: -4)
                Circle().frame(width: 11, height: 11)
            }
            .foregroundColor(AppColor.coral)
            .offset(x: -38, y: -57)

            // Beak
            BeakShape()
                .fill(AppColor.yolk)
                .frame(width: 14, height: 10)
                .offset(x: -62, y: -32)

            // Wattle
            Ellipse()
                .fill(AppColor.coral)
                .frame(width: 8, height: 12)
                .offset(x: -52, y: -21)

            // Eye
            Circle()
                .fill(Color.black.opacity(0.8))
                .frame(width: 5, height: 5)
                .offset(x: -46, y: -38)
        }
        .frame(width: 150, height: 110)
    }

    private func tailFeather(_ color: Color, angle: Double,
                             dx: CGFloat, dy: CGFloat) -> some View {
        Capsule()
            .fill(color)
            .frame(width: 14, height: 44)
            .rotationEffect(.degrees(angle))
            .offset(x: dx, y: dy)
    }
}

private struct NestView: View {
    var body: some View {
        ZStack {
            Ellipse()
                .fill(FarmPalette.hay)
                .frame(width: 104, height: 32)
            Ellipse()
                .fill(FarmPalette.hayShade)
                .frame(width: 78, height: 20)
                .offset(y: -3)

            // Stray straws poking out of the nest
            Capsule()
                .fill(FarmPalette.hayShade)
                .frame(width: 22, height: 3)
                .rotationEffect(.degrees(18))
                .offset(x: -50, y: 6)
            Capsule()
                .fill(FarmPalette.hay)
                .frame(width: 20, height: 3)
                .rotationEffect(.degrees(-24))
                .offset(x: 50, y: 2)
        }
        .shadow(color: Color.black.opacity(0.10), radius: 6, x: 0, y: 4)
    }
}

private struct BasketView: View {
    var body: some View {
        ZStack {
            // Woven body
            BasketShape()
                .fill(LinearGradient(gradient: Gradient(colors: [FarmPalette.wicker,
                                                                 FarmPalette.wickerDark]),
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 92, height: 52)
                .offset(y: 6)
                .overlay(
                    VStack(spacing: 10) {
                        Capsule().fill(Color.black.opacity(0.14)).frame(width: 72, height: 3)
                        Capsule().fill(Color.black.opacity(0.14)).frame(width: 58, height: 3)
                    }
                    .offset(y: 10)
                )

            // Rim (drawn last so collected eggs tuck in behind it)
            Capsule()
                .fill(FarmPalette.wickerDark)
                .frame(width: 102, height: 14)
                .offset(y: -20)
        }
        .frame(width: 104, height: 60)
        .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 6)
    }
}

private struct BasketShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let inset = rect.width * 0.14
        let r: CGFloat = 9
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.maxY - r))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - inset - r, y: rect.maxY),
                       control: CGPoint(x: rect.maxX - inset, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + inset + r, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX + inset, y: rect.maxY - r),
                       control: CGPoint(x: rect.minX + inset, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

private struct BeakShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

private struct EggView: View {
    let width: CGFloat
    var body: some View {
        Ellipse()
            .fill(LinearGradient(gradient: Gradient(colors: [Color.white, FarmPalette.cream]),
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: width, height: width * 1.3)
            .shadow(color: Color.black.opacity(0.12), radius: 3, x: 0, y: 2)
    }
}

struct ConsentDeck: View {
    let engine: Engine

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height
            ZStack {
                Color.black.ignoresSafeArea()
                Image("main_bg")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .opacity(0.9)
                    .ignoresSafeArea()
                if wide {
                    VStack(alignment: .leading, spacing: 12) {
                        Spacer()
                        HStack {
                            Spacer()
                            VStack(alignment: .leading, spacing: 12) {
                                Text("ALLOW NOTIFICATIONS ABOUT\nBONUSES AND PROMOS")
                                    .font(.custom("Inter-Regular_Bold", size: 24))
                                    .foregroundColor(.white)
                                Text("STAY TUNED WITH BEST OFFERS FROM\nOUR CASINO")
                                    .font(.custom("Inter-Regular_Bold", size: 16))
                                    .foregroundColor(.white.opacity(0.7))
                            }
                            .padding(.horizontal, 12)
                            Spacer()
                            buttons
                            Spacer()
                        }
                    }
                    .padding(.bottom, 28)
                } else {
                    VStack(spacing: 12) {
                        Spacer()
                        VStack(spacing: 12) {
                            Text("ALLOW NOTIFICATIONS ABOUT\nBONUSES AND PROMOS")
                                .font(.custom("Inter-Regular_Bold", size: 24))
                                .foregroundColor(.white)
                            Text("STAY TUNED WITH BEST OFFERS FROM\nOUR CASINO")
                                .font(.custom("Inter-Regular_Bold", size: 16))
                                .foregroundColor(.white.opacity(0.7))
                        }
                        .padding(.horizontal, 12)
                        .multilineTextAlignment(.center)
                        buttons
                    }
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 28)
                }
            }
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
    }

    private var buttons: some View {
        VStack(spacing: 12) {
            Button { engine.send(.tapAllow) } label: {
//                Image("notifications_button").resizable().frame(width: 300, height: 55)
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.init(red: 253/255, green: 183/255, blue: 23/255))
                        .frame(width: 300, height: 55)
                    
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.init(red: 171/255, green: 88/255, blue: 2/255))
                        .frame(width: 280, height: 40)
                    
                    Text("YЕS, I WАNT BОNUSЕS!")
                        .font(.custom("Inter-Regular_Bold", size: 15))
                        .foregroundColor(.white)
                }
            }
            .frame(width: 300, height: 55)
            Button { engine.send(.tapSkip) } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(.white.opacity(0.17))
                        .frame(width: 280, height: 40)
                    
                    Text("SKIP")
                        .font(.custom("Inter-Regular_Bold", size: 14))
                        .foregroundColor(.white)
                }
            }
            .frame(width: 280, height: 40)
        }
        .padding(.horizontal, 12)
    }
}

struct OfflineDeck: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()
                
                Image("seccond_bg")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .opacity(0.6)
                    .ignoresSafeArea()
                
                Image("error_bg")
                    .resizable()
                    .frame(width: 240, height: 240)
                
                Text("PLEASE, CHECHK YOUR INTERNET CONNECTION AND RESTART")
                    .frame(width: 200, height: 220)
                    .font(.custom("Inter-Regular_Black", size: 24))
                    .foregroundColor(Color.init(red: 171/255, green: 88/255, blue: 2/255))
                    .multilineTextAlignment(.center)
                
            }
        }
        .ignoresSafeArea()
    }
}

#Preview {
    SplashView()
}
