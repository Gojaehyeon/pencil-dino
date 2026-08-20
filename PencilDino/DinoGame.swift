import Foundation
import CoreGraphics

/// Chrome 공룡 러너의 게임 상태와 물리. 렌더링과 분리된 순수 로직.
final class DinoGame {
    enum Phase {
        case ready
        case playing
        case dead
    }

    enum Event {
        case jump
        case die
        case milestone
    }

    enum ObstacleKind {
        case cactus(count: Int, size: CGFloat)
        case bird(altitude: CGFloat)
    }

    struct Obstacle {
        var x: CGFloat
        var kind: ObstacleKind
    }

    struct Cloud {
        var x: CGFloat
        var y: CGFloat
        var size: CGFloat
    }

    struct ConfettiPiece {
        var x: CGFloat
        var y: CGFloat   // 지면 기준 높이
        var vx: CGFloat
        var vy: CGFloat
        var spin: CGFloat
        var life: CGFloat
        var hue: Double
    }

    struct Particle {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var life: CGFloat
    }

    struct Star {
        var x: CGFloat   // 0...1 (화면 폭 비율)
        var y: CGFloat   // 0...1 (화면 높이 비율)
        var size: CGFloat
    }

    // 물리 상수 (pt, pt/s, pt/s^2)
    let gravity: CGFloat = -3600
    let fastFallFactor: CGFloat = 2.4
    let jumpVelocity: CGFloat = 1600
    let dinoX: CGFloat = 170
    let dinoWidth: CGFloat = 76
    let dinoHeight: CGFloat = 224
    let duckHeight: CGFloat = 110
    let carWidth: CGFloat = 290
    let carHeight: CGFloat = 115
    let startSpeed: CGFloat = 400
    let maxSpeed: CGFloat = 820
    let speedRamp: CGFloat = 9
    let holdToDuckDelay: TimeInterval = 0.18

    private(set) var phase: Phase = .ready
    private(set) var dinoY: CGFloat = 0
    private(set) var velocity: CGFloat = 0
    private(set) var isDucking = false
    private(set) var obstacles: [Obstacle] = []
    private(set) var clouds: [Cloud] = []
    private(set) var particles: [Particle] = []
    private(set) var confetti: [ConfettiPiece] = []
    private(set) var stars: [Star] = []
    private(set) var speed: CGFloat = 400
    private(set) var distance: Double = 0
    private(set) var hiScore: Int = UserDefaults.standard.integer(forKey: "hiScore")
    private(set) var newRecord = false
    private(set) var nightLevel: CGFloat = 0
    private(set) var cyberLevel: CGFloat = 0
    private(set) var lastMilestone: Date?

    var fieldWidth: CGFloat = 1200
    var onEvent: ((Event) -> Void)?
    var score: Int { Int(distance / 12) }
    /// 낮-밤 한 사이클(800점)을 완주하면 자동차 모드로 전환. 물리는 동일.
    var isCarMode: Bool { score >= 800 }

    private var lastUpdate: Date?
    private var spawnCooldown: CGFloat = 1.2
    private var cloudCooldown: CGFloat = 0
    private var dustCooldown: CGFloat = 0
    private var deathTime: Date?
    private var pressStart: Date?
    private var wasAirborne = false

    init() {
        stars = (0..<46).map { _ in
            Star(
                x: .random(in: 0...1),
                y: .random(in: 0.05...0.5),
                size: .random(in: 1.0...2.6)
            )
        }
    }

    // MARK: - 입력

    /// 스퀴즈·더블탭: 시작 / 점프 / 재시작.
    func pressed() {
        switch phase {
        case .ready:
            start()
        case .playing:
            jump()
        case .dead:
            // 사망 직후 오입력으로 즉시 재시작되는 것을 방지
            if let deathTime, Date().timeIntervalSince(deathTime) > 0.5 {
                start()
            }
        }
    }

    /// 화면 터치 시작 (펜촉·손가락 공용). 길게 누르면 숙이기가 된다.
    func pressBegan() {
        if pressStart == nil {
            pressStart = Date()
        }
    }

    /// 화면 터치 종료. 짧은 탭이었다면 점프로 처리.
    func pressEnded() {
        let wasQuickTap = pressStart.map {
            Date().timeIntervalSince($0) < holdToDuckDelay
        } ?? false
        pressStart = nil
        isDucking = false
        if wasQuickTap {
            pressed()
        }
    }

    // MARK: - 상태 전이

    private func start() {
        phase = .playing
        dinoY = 0
        velocity = 0
        isDucking = false
        obstacles = []
        particles = []
        confetti = []
        speed = startSpeed
        distance = 0
        newRecord = false
        nightLevel = 0
        cyberLevel = 0
        spawnCooldown = 1.4
        lastUpdate = nil
        lastMilestone = nil
    }

    private func jump() {
        guard dinoY <= 0.5 else { return }
        velocity = jumpVelocity
        onEvent?(.jump)
    }

    private func die() {
        phase = .dead
        deathTime = Date()
        if score > hiScore {
            hiScore = score
            newRecord = true
            UserDefaults.standard.set(hiScore, forKey: "hiScore")
        }
        onEvent?(.die)
    }

    // MARK: - 프레임 업데이트

    func update(now: Date) {
        defer { lastUpdate = now }
        guard let lastUpdate else { return }
        let dt = CGFloat(min(now.timeIntervalSince(lastUpdate), 1.0 / 30.0))
        guard dt > 0 else { return }

        updateClouds(dt: dt)
        updateParticles(dt: dt)
        guard phase == .playing else { return }

        // 홀드 → 숙이기 판정
        if let pressStart {
            isDucking = now.timeIntervalSince(pressStart) >= holdToDuckDelay
        }

        let previousScore = score
        distance += Double(speed * dt)
        speed = min(speed + speedRamp * dt, maxSpeed)

        if score / 100 != previousScore / 100 {
            lastMilestone = now
            spawnConfetti()
            onEvent?(.milestone)
        }

        // 400점 주기로 낮밤 전환
        let nightTarget: CGFloat = (score / 400) % 2 == 1 ? 1 : 0
        let step = dt * 0.7
        nightLevel += max(-step, min(step, nightTarget - nightLevel))

        // 자동차 모드 진입 시 사이버펑크 테마로 서서히 전환
        let cyberTarget: CGFloat = isCarMode ? 1 : 0
        let cyberStep = dt * 0.9
        cyberLevel += max(-cyberStep, min(cyberStep, cyberTarget - cyberLevel))

        // 중력 (숙인 채 공중이면 급강하)
        let g = isDucking && dinoY > 0 ? gravity * fastFallFactor : gravity
        velocity += g * dt
        dinoY = max(dinoY + velocity * dt, 0)
        if dinoY == 0 { velocity = max(velocity, 0) }

        // 착지 먼지
        if wasAirborne && dinoY == 0 {
            spawnDust(count: 8, kick: 90)
        }
        wasAirborne = dinoY > 0

        // 달리기 먼지
        dustCooldown -= dt
        if dinoY == 0 && dustCooldown <= 0 {
            spawnDust(count: 1, kick: 40)
            dustCooldown = 0.09
        }

        // 장애물 이동
        for index in obstacles.indices {
            let extra: CGFloat
            if case .bird = obstacles[index].kind { extra = 60 } else { extra = 0 }
            obstacles[index].x -= (speed + extra) * dt
        }
        obstacles.removeAll { $0.x < -150 }

        spawnCooldown -= dt
        if spawnCooldown <= 0 {
            spawnObstacle()
            // 속도가 붙을수록 간격(시간)을 좁혀 난이도 유지, 점프 가능 거리는 보장
            let base = CGFloat.random(in: 0.85...1.6)
            spawnCooldown = base * (startSpeed / speed) + 0.45
        }

        if obstacles.contains(where: { collides(with: $0) }) {
            die()
        }
    }

    private func spawnObstacle() {
        let kind: ObstacleKind
        if score > 150 && CGFloat.random(in: 0...1) < 0.28 {
            // 고도: 30 = 점프로 넘기, 150 = 숙여서 피하기, 240 = 그냥 지나가기
            let altitude: CGFloat = [30, 150, 150, 240].randomElement()!
            kind = .bird(altitude: altitude)
        } else {
            let count = score > 300
                ? Int.random(in: 1...3)
                : (score > 80 ? Int.random(in: 1...2) : 1)
            kind = .cactus(count: count, size: .random(in: 70...120))
        }
        obstacles.append(Obstacle(x: fieldWidth + 150, kind: kind))
    }

    private func collides(with obstacle: Obstacle) -> Bool {
        // 판정 박스를 20% 줄여 억울한 죽음 방지
        let standingHeight = isCarMode ? carHeight : dinoHeight
        let standingWidth = isCarMode ? carWidth : dinoWidth
        let height = isDucking
            ? (isCarMode ? carHeight * 0.75 : duckHeight)
            : standingHeight
        let width = isDucking && !isCarMode ? dinoWidth * 0.6 : standingWidth
        let dinoBox = CGRect(
            x: dinoX - width * 0.4,
            y: dinoY,
            width: width * 0.8,
            height: height * 0.8
        )
        switch obstacle.kind {
        case .cactus(let count, let size):
            let clusterWidth = size * 0.56 + CGFloat(count - 1) * size * 0.5
            let box = CGRect(
                x: obstacle.x - size * 0.28,
                y: 0,
                width: clusterWidth,
                height: size * 0.8
            )
            return dinoBox.intersects(box)
        case .bird(let altitude):
            let box = CGRect(x: obstacle.x - 30, y: altitude - 18, width: 60, height: 36)
            return dinoBox.intersects(box)
        }
    }

    private func spawnDust(count: Int, kick: CGFloat) {
        for _ in 0..<count {
            particles.append(
                Particle(
                    x: dinoX + .random(in: -66...20),
                    y: .random(in: 0...6),
                    vx: .random(in: -kick...(-kick * 0.3)),
                    vy: .random(in: 10...kick * 0.8),
                    life: 1
                )
            )
        }
    }

    private func updateParticles(dt: CGFloat) {
        for index in particles.indices {
            particles[index].x += particles[index].vx * dt
            particles[index].y += particles[index].vy * dt
            particles[index].vy -= 160 * dt
            particles[index].life -= dt * 2.4
        }
        particles.removeAll { $0.life <= 0 }

        for index in confetti.indices {
            confetti[index].x += confetti[index].vx * dt
            confetti[index].y += confetti[index].vy * dt
            confetti[index].vy -= 900 * dt
            confetti[index].life -= dt
        }
        confetti.removeAll { $0.life <= 0 || $0.y < -30 }
    }

    private func spawnConfetti() {
        for _ in 0..<26 {
            confetti.append(
                ConfettiPiece(
                    x: dinoX + .random(in: -50...50),
                    y: dinoHeight + .random(in: 20...140),
                    vx: .random(in: -170...170),
                    vy: .random(in: 200...560),
                    spin: .random(in: -8...8),
                    life: 1.3,
                    hue: .random(in: 0...1)
                )
            )
        }
    }

    private func updateClouds(dt: CGFloat) {
        for index in clouds.indices {
            clouds[index].x -= 40 * dt
        }
        clouds.removeAll { $0.x < -120 }
        cloudCooldown -= dt
        if cloudCooldown <= 0 {
            clouds.append(
                Cloud(
                    x: fieldWidth + 120,
                    y: .random(in: 0.10...0.42),
                    size: .random(in: 0.7...1.5)
                )
            )
            cloudCooldown = .random(in: 2.5...5.5)
        }
    }
}
