import SwiftUI
import UIKit

struct GameView: View {
    @State private var game = DinoGame()

    // 달리기 2프레임: [0] 보통 보폭, [1] 무릎 높이 든 포즈(점프에도 사용)
    // 투명 여백은 크롭되어 있으므로 각 프레임의 실제 종횡비로 그린다.
    private struct RunnerFrame {
        let image: Image
        let aspect: CGFloat
    }

    private static let runnerFrames: [RunnerFrame] = ["runner2", "runner1"].compactMap {
        guard let uiImage = UIImage(named: $0) else { return nil }
        return RunnerFrame(
            image: Image(uiImage: uiImage),
            aspect: uiImage.size.width / uiImage.size.height
        )
    }

    // 800점부터 등장하는 자동차 모드 스프라이트
    private static let carFrame: RunnerFrame? = {
        guard let uiImage = UIImage(named: "car") else { return nil }
        return RunnerFrame(
            image: Image(uiImage: uiImage),
            aspect: uiImage.size.width / uiImage.size.height
        )
    }()

    var body: some View {
        ZStack {
            PencilInputView { game.pressed() }

            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    game.fieldWidth = size.width
                    game.update(now: timeline.date)
                    draw(context: context, size: size, now: timeline.date)
                }
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in game.pressBegan() }
                .onEnded { _ in game.pressEnded() }
        )
        .onAppear {
            game.onEvent = { event in
                switch event {
                case .jump: SoundPlayer.shared.play(.jump)
                case .die: SoundPlayer.shared.play(.die)
                case .milestone: SoundPlayer.shared.play(.milestone)
                }
            }
        }
    }

    // MARK: - 렌더링

    private func draw(context: GraphicsContext, size: CGSize, now: Date) {
        var context = context
        let night = game.nightLevel
        let cyber = game.cyberLevel
        let time = now.timeIntervalSinceReferenceDate
        let groundY = size.height * 0.74

        // 팔레트: 낮↔밤 보간 후, 자동차 모드에서는 사이버펑크로 재보간
        func palette(
            _ day: (Double, Double, Double),
            _ nightColor: (Double, Double, Double),
            _ cyberColor: (Double, Double, Double)
        ) -> Color {
            Color(
                red: lerp(lerp(day.0, nightColor.0, night), cyberColor.0, cyber),
                green: lerp(lerp(day.1, nightColor.1, night), cyberColor.1, cyber),
                blue: lerp(lerp(day.2, nightColor.2, night), cyberColor.2, cyber)
            )
        }
        let sunset = Double(sin(.pi * night)) * (1 - Double(cyber))
        let skyTop = palette((0.48, 0.74, 0.95), (0.03, 0.05, 0.14), (0.05, 0.01, 0.12))
        let skyBottom = Color(
            red: min(1, lerp(lerp(0.82, 0.11, night), 0.40, cyber) + 0.30 * sunset),
            green: lerp(lerp(0.91, 0.11, night), 0.04, cyber) + 0.03 * sunset,
            blue: max(0, lerp(lerp(0.97, 0.20, night), 0.36, cyber) - 0.12 * sunset)
        )
        let ink = palette((0.30, 0.31, 0.33), (0.85, 0.86, 0.88), (0.55, 0.95, 1.0))
        let faded = palette((0.45, 0.46, 0.48), (0.60, 0.61, 0.66), (0.78, 0.50, 0.88))
        let mountainFar = palette((0.68, 0.77, 0.89), (0.09, 0.11, 0.20), (0.10, 0.03, 0.18))
        let mountainNear = palette((0.54, 0.65, 0.80), (0.06, 0.08, 0.15), (0.06, 0.02, 0.12))
        let groundTop = palette((0.89, 0.83, 0.68), (0.15, 0.14, 0.18), (0.04, 0.02, 0.09))
        let groundBottom = palette((0.80, 0.72, 0.55), (0.10, 0.09, 0.13), (0.02, 0.01, 0.05))
        let neonPink = Color(red: 1.0, green: 0.20, blue: 0.65)
        let neonCyan = Color(red: 0.15, green: 0.95, blue: 1.0)

        // 하늘
        context.fill(
            Path(CGRect(x: 0, y: 0, width: size.width, height: groundY)),
            with: .linearGradient(
                Gradient(colors: [skyTop, skyBottom]),
                startPoint: .zero,
                endPoint: CGPoint(x: 0, y: groundY)
            )
        )

        // 해 (낮 전용, 글로우 포함)
        let sunOpacity = max(0, 1 - Double(night) * 1.8) * (1 - Double(cyber))
        if sunOpacity > 0 {
            let sunCenter = CGPoint(x: size.width * 0.15, y: size.height * 0.17)
            let sunColor = Color(red: 1.0, green: 0.85, blue: 0.40)
            context.fill(
                Path(ellipseIn: CGRect(
                    x: sunCenter.x - 66, y: sunCenter.y - 66, width: 132, height: 132
                )),
                with: .color(sunColor.opacity(0.25 * sunOpacity))
            )
            context.fill(
                Path(ellipseIn: CGRect(
                    x: sunCenter.x - 38, y: sunCenter.y - 38, width: 76, height: 76
                )),
                with: .color(sunColor.opacity(0.95 * sunOpacity))
            )
        }

        // 사이버펑크 네온 태양 (지평선에 걸친 줄무늬 태양)
        if cyber > 0.02 {
            let sunRadius: CGFloat = 130
            let sunCenter = CGPoint(x: size.width * 0.72, y: groundY - sunRadius * 0.35)
            let sunRect = CGRect(
                x: sunCenter.x - sunRadius, y: sunCenter.y - sunRadius,
                width: sunRadius * 2, height: sunRadius * 2
            )
            var sunContext = context
            sunContext.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: groundY)))
            sunContext.opacity = Double(cyber)
            sunContext.fill(
                Path(ellipseIn: sunRect.insetBy(dx: -36, dy: -36)),
                with: .color(neonPink.opacity(0.22))
            )
            sunContext.fill(
                Path(ellipseIn: sunRect),
                with: .linearGradient(
                    Gradient(colors: [Color(red: 1.0, green: 0.75, blue: 0.25), neonPink]),
                    startPoint: CGPoint(x: sunCenter.x, y: sunRect.minY),
                    endPoint: CGPoint(x: sunCenter.x, y: sunRect.maxY)
                )
            )
            for i in 0..<5 {
                let stripeY = sunCenter.y + CGFloat(i) * 22 - 8
                let stripeHeight = 4 + CGFloat(i) * 2.2
                sunContext.fill(
                    Path(CGRect(
                        x: sunRect.minX - 40, y: stripeY,
                        width: sunRect.width + 80, height: stripeHeight
                    )),
                    with: .color(skyTop)
                )
            }
            sunContext.opacity = 1
        }

        // 밤하늘: 반짝이는 별과 달 (사이버펑크에서도 별은 유지)
        let starLevel = max(Double(night), Double(cyber) * 0.9)
        if starLevel > 0.05 {
            for (index, star) in game.stars.enumerated() {
                let twinkle = 0.55 + 0.45 * sin(time * 2.1 + Double(index) * 1.7)
                let rect = CGRect(
                    x: star.x * size.width,
                    y: star.y * size.height,
                    width: star.size,
                    height: star.size
                )
                context.fill(
                    Path(ellipseIn: rect),
                    with: .color(.white.opacity(0.85 * starLevel * twinkle))
                )
            }
            let moonOpacity = Double(night) * (1 - Double(cyber))
            if moonOpacity > 0.02 {
                context.opacity = moonOpacity
                context.draw(
                    Text("🌙").font(.system(size: 52)),
                    at: CGPoint(x: size.width * 0.82, y: size.height * 0.16)
                )
                context.opacity = 1
            }
        }

        // 원경 산 2겹 (패럴랙스 스크롤, 사이버펑크에서는 네온 능선)
        func drawRidge(parallax: CGFloat, amplitude: CGFloat, color: Color, edge: Color) {
            var fill = Path()
            var topLine = Path()
            fill.move(to: CGPoint(x: 0, y: groundY))
            var x: CGFloat = 0
            var isFirst = true
            while x <= size.width + 24 {
                let wx = x + CGFloat(game.distance) * parallax
                let n = sin(wx * 0.004) * 0.55
                    + sin(wx * 0.011 + 1.7) * 0.30
                    + sin(wx * 0.023 + 0.4) * 0.15
                let point = CGPoint(x: x, y: groundY - (n * 0.5 + 0.5) * amplitude)
                fill.addLine(to: point)
                if isFirst {
                    topLine.move(to: point)
                    isFirst = false
                } else {
                    topLine.addLine(to: point)
                }
                x += 24
            }
            fill.addLine(to: CGPoint(x: size.width, y: groundY))
            fill.closeSubpath()
            context.fill(fill, with: .color(color))
            if cyber > 0.02 {
                context.stroke(
                    topLine,
                    with: .color(edge.opacity(0.8 * Double(cyber))),
                    lineWidth: 2
                )
            }
        }
        drawRidge(
            parallax: 0.08, amplitude: size.height * 0.30,
            color: mountainFar, edge: neonCyan
        )
        drawRidge(
            parallax: 0.16, amplitude: size.height * 0.17,
            color: mountainNear, edge: neonPink
        )

        // 구름
        for cloud in game.clouds {
            context.opacity = 0.7 * (1 - Double(night) * 0.5) * (1 - Double(cyber) * 0.85)
            context.draw(
                Text("☁️").font(.system(size: 44 * cloud.size)),
                at: CGPoint(x: cloud.x, y: size.height * cloud.y)
            )
            context.opacity = 1
        }

        // 지면 채움 + 라인
        context.fill(
            Path(CGRect(x: 0, y: groundY, width: size.width, height: size.height - groundY)),
            with: .linearGradient(
                Gradient(colors: [groundTop, groundBottom]),
                startPoint: CGPoint(x: 0, y: groundY),
                endPoint: CGPoint(x: 0, y: size.height)
            )
        )
        var ground = Path()
        ground.move(to: CGPoint(x: 0, y: groundY))
        ground.addLine(to: CGPoint(x: size.width, y: groundY))
        context.stroke(
            ground,
            with: .color(ink.opacity(0.7 * (1 - Double(cyber)))),
            lineWidth: 2
        )
        if cyber > 0.02 {
            context.stroke(
                ground,
                with: .color(neonPink.opacity(0.9 * Double(cyber))),
                lineWidth: 2.5
            )
        }

        // 사이버펑크 퍼스펙티브 그리드
        if cyber > 0.02 {
            var grid = context
            grid.opacity = Double(cyber)
            let groundHeight = size.height - groundY
            for i in 1..<7 {
                let t = CGFloat(i) / 7
                let y = groundY + groundHeight * t * t
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: size.width, y: y))
                grid.stroke(line, with: .color(neonPink.opacity(0.35)), lineWidth: 1.2)
            }
            let gridCenter = size.width * 0.5
            let gridSpan: CGFloat = size.width + 800
            for k in 0..<14 {
                var bottomX = (CGFloat(k) * 220 - CGFloat(game.distance) * 1.2)
                    .truncatingRemainder(dividingBy: gridSpan)
                if bottomX < 0 { bottomX += gridSpan }
                bottomX -= 400
                let topX = gridCenter + (bottomX - gridCenter) * 0.12
                var line = Path()
                line.move(to: CGPoint(x: topX, y: groundY))
                line.addLine(to: CGPoint(x: bottomX, y: size.height))
                grid.stroke(line, with: .color(neonCyan.opacity(0.30)), lineWidth: 1.2)
            }
        }

        // 스크롤되는 자갈 (사이버펑크에서는 그리드로 대체되어 사라짐)
        let span = size.width + 60
        for i in 0..<28 {
            var px = (CGFloat(i) * 167.7 - CGFloat(game.distance))
                .truncatingRemainder(dividingBy: span)
            if px < 0 { px += span }
            px -= 30
            let py = groundY + 14 + CGFloat((i * 37) % 40)
            context.fill(
                Path(roundedRect: CGRect(x: px, y: py, width: 7, height: 3), cornerRadius: 1.5),
                with: .color(ink.opacity(0.30 * (1 - Double(cyber))))
            )
        }

        // 달리기 먼지
        for particle in game.particles {
            let radius = 2 + particle.life * 2.5
            let rect = CGRect(
                x: particle.x - radius / 2,
                y: groundY - particle.y - radius / 2,
                width: radius,
                height: radius
            )
            context.fill(
                Path(ellipseIn: rect),
                with: .color(faded.opacity(Double(particle.life) * 0.5))
            )
        }

        // 장애물 (그림자 포함)
        for obstacle in game.obstacles {
            switch obstacle.kind {
            case .cactus(let count, let cactusSize):
                let clusterWidth = cactusSize * 0.6 + CGFloat(count - 1) * cactusSize * 0.5
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: obstacle.x - cactusSize * 0.3, y: groundY - 5,
                        width: clusterWidth, height: 12
                    )),
                    with: .color(.black.opacity(0.15))
                )
                for i in 0..<count {
                    context.draw(
                        Text(game.isCarMode ? "🚧" : "🌵").font(.system(size: cactusSize)),
                        at: CGPoint(
                            x: obstacle.x + CGFloat(i) * cactusSize * 0.5,
                            y: groundY - cactusSize * 0.42
                        )
                    )
                }
            case .bird(let altitude):
                let flap = sin(time * 12) * 5
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: obstacle.x - 24, y: groundY - 4, width: 48, height: 9
                    )),
                    with: .color(.black.opacity(0.10))
                )
                context.draw(
                    Text(game.isCarMode ? "🛸" : "🦅").font(.system(size: 72)),
                    at: CGPoint(x: obstacle.x, y: groundY - altitude + flap)
                )
            }
        }

        // 캐릭터 스프라이트: 기본은 러너 2프레임, 800점부터 자동차.
        // 숙이기는 비율을 유지한 채 높이만 줄여 표현 (왜곡 없음)
        let duckScale: CGFloat = game.isDucking
            ? (game.isCarMode ? 0.75 : 0.55) : 1.0
        let runBob: CGFloat = game.phase == .playing && game.dinoY == 0
            ? sin(game.distance / 24) * (game.isCarMode ? 1.5 : 3) : 0
        let frameIndex: Int
        if game.dinoY > 0 {
            frameIndex = 1
        } else if game.phase == .playing {
            frameIndex = Int(game.distance / 60) % 2
        } else {
            frameIndex = 0
        }
        let sprite: RunnerFrame?
        if game.isCarMode {
            sprite = Self.carFrame
        } else if Self.runnerFrames.count == 2 {
            sprite = Self.runnerFrames[frameIndex]
        } else {
            sprite = nil
        }
        let baseHeight = game.isCarMode ? game.carHeight : game.dinoHeight
        let drawHeight = baseHeight * duckScale
        if let sprite {
            let drawWidth = drawHeight * sprite.aspect

            // 캐릭터 그림자: 점프 높이에 따라 작아지고 옅어진다
            let shadowScale = max(0.35, 1 - game.dinoY / 480)
            let shadowWidth = drawWidth * 0.95 * shadowScale
            context.fill(
                Path(ellipseIn: CGRect(
                    x: game.dinoX - shadowWidth / 2,
                    y: groundY - 5,
                    width: shadowWidth,
                    height: 13 * shadowScale
                )),
                with: .color(.black.opacity(0.22 * Double(shadowScale)))
            )

            let dinoRect = CGRect(
                x: game.dinoX - drawWidth / 2,
                y: groundY - game.dinoY - drawHeight + runBob,
                width: drawWidth,
                height: drawHeight
            )
            context.draw(sprite.image, in: dinoRect)
        } else {
            context.draw(
                Text("🦖").font(.system(size: 112)),
                at: CGPoint(x: game.dinoX, y: groundY - game.dinoY - drawHeight / 2)
            )
        }

        // 마일스톤 컨페티
        for piece in game.confetti {
            var pieceContext = context
            pieceContext.translateBy(x: piece.x, y: groundY - piece.y)
            pieceContext.rotate(by: .radians(Double(piece.spin) * Double(piece.life) * 2))
            pieceContext.fill(
                Path(CGRect(x: -4, y: -2.5, width: 8, height: 5)),
                with: .color(
                    Color(hue: piece.hue, saturation: 0.75, brightness: 1.0)
                        .opacity(min(1, Double(piece.life)))
                )
            )
        }

        // 점수 (마일스톤 직후 1초간 깜빡임)
        var showScore = true
        if let milestone = game.lastMilestone {
            let elapsed = now.timeIntervalSince(milestone)
            if elapsed < 1.0 {
                showScore = Int(elapsed * 8) % 2 == 0
            }
        }
        if showScore {
            let scoreText = Text(
                String(format: "HI %05d   %05d", game.hiScore, game.score)
            )
            .font(.system(size: 24, weight: .semibold, design: .monospaced))
            .foregroundStyle(ink)
            context.draw(
                scoreText,
                at: CGPoint(x: size.width - 40, y: 50),
                anchor: .trailing
            )
        }

        // 상태 오버레이 (게임 타이틀 스타일, 안내문 없음)
        switch game.phase {
        case .ready:
            let center = CGPoint(x: size.width / 2, y: size.height * 0.34)
            context.draw(
                Text("PENCIL RUN")
                    .font(.system(size: 78, weight: .black, design: .monospaced))
                    .foregroundStyle(ink),
                at: center
            )
            if sin(time * 3.4) > -0.2 {
                context.draw(
                    Text("S Q U E E Z E  T O  S T A R T")
                        .font(.system(size: 20, weight: .semibold, design: .monospaced))
                        .foregroundStyle(faded),
                    at: CGPoint(x: center.x, y: center.y + 82)
                )
            }
        case .dead:
            let center = CGPoint(x: size.width / 2, y: size.height * 0.30)
            context.draw(
                Text("GAME OVER")
                    .font(.system(size: 66, weight: .black, design: .monospaced))
                    .foregroundStyle(ink),
                at: center
            )
            context.draw(
                Text(String(format: "SCORE %05d   BEST %05d", game.score, game.hiScore))
                    .font(.system(size: 24, weight: .semibold, design: .monospaced))
                    .foregroundStyle(faded),
                at: CGPoint(x: center.x, y: center.y + 66)
            )
            if game.newRecord {
                context.draw(
                    Text("★ NEW RECORD ★")
                        .font(.system(size: 26, weight: .bold, design: .monospaced))
                        .foregroundStyle(neonPink),
                    at: CGPoint(x: center.x, y: center.y + 108)
                )
            }
            if sin(time * 3.4) > -0.2 {
                context.draw(
                    Text("S Q U E E Z E  T O  R E T R Y")
                        .font(.system(size: 20, weight: .semibold, design: .monospaced))
                        .foregroundStyle(faded),
                    at: CGPoint(x: center.x, y: center.y + (game.newRecord ? 154 : 118))
                )
            }
        case .playing:
            break
        }
    }

    private func lerp(_ from: Double, _ to: Double, _ t: CGFloat) -> Double {
        from + (to - from) * Double(t)
    }
}
