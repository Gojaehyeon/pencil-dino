# PENCIL RUN

Apple Pencil Pro 스퀴즈로 점프하는 iPad 러너 게임. Chrome 공룡 게임의 펜슬 버전이다.

- **스퀴즈 / 탭** — 점프
- **펜촉·손가락 홀드** — 숙이기 (공중에서는 급강하)
- 캐릭터는 실사 스프라이트 2프레임 달리기, 100점마다 컨페티, 400점마다 낮↔밤 전환
- **800점** — 낮-밤 사이클을 완주하면 자동차로 변신하고 세계가 사이버펑크(네온 그리드 + 줄무늬 태양)로 물든다. 장애물도 🚧·🛸로 바뀐다.

## 기술

- SwiftUI `Canvas` + `TimelineView` 60fps 벡터 렌더링 (외부 에셋 없음, 스프라이트 사진 제외)
- `UIPencilInteraction`으로 Pencil Pro 스퀴즈 수신 (더블탭 폴백)
- 효과음은 `AVAudioEngine`으로 코드 합성한 사각파 (오디오 파일 없음)
- xcodegen (`project.yml`) 기반, iPad 전용

## 빌드

```bash
xcodegen
xcodebuild -project PencilDino.xcodeproj -scheme PencilDino \
  -destination 'generic/platform=iOS' build
```
