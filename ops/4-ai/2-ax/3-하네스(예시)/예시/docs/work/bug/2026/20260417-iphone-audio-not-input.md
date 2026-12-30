# iPhone에서 음성이 입력되지 않는 버그 (company2 AP①)

- **날짜**: 2026-04-17 (현상 발생일: 2026-04-15, 2026-04-16)
- **기업**: company2-ap (company2 AP①)
- **환경**: QA 환경 (development / app.development.app2.app0-dev.example)
- **questionGroupId**: company2-ap-interview-v1
- **GitHub Issue**:

### 시도 목록

| # | 날짜 | 단말 | 사용자 ID | 세션 ID | 결과 |
|---|------|------|-----------|-------------|------|
| 1 | 2026-04-15 | iPhone / iOS 26.2.0 / Chrome 147 | 1a34ea43be95f54c | 167e8165-06d6-4603-ae95-d00a0c026dbe | 음성이 들어오지 않아 면접 불가 |
| 2 | 2026-04-15 | iPad | - | - | 음성이 들어와 면접 가능 (도중에 중단) |
| 3 | 2026-04-16 | iPhone (캐시 삭제 후) | - | a42feb08-60c5-4ea6-a91b-c00ac766f7f1 | 음성이 거의 들어오지 않음. 한 번만 음성이 들어온 구간 있음 (도중에 중단) |
| 4 | 2026-04-17 | iPad / iOS 18.2.1 / Chrome 147 | 1a34ea43be95f54c | fbdb936c-f74e-4885-aa8c-759a6091e629 | 정상 (음성 인식 17회 성공) |

## 개요

QA 환경의 company2 AP①을 iPhone에서 실시했더니 음성이 들어오지 않아 면접을 진행할 수 없었다.
iPad에서는 음성이 들어와 면접을 진행할 수 있었다 (도중에 중단).
2026-04-16에 캐시를 삭제한 뒤 iPhone에서 다시 실시했지만, 마찬가지로 음성이 들어오지 않아 면접이 불가했다. 다만 **음성이 한 번만 들어온 구간**이 있었다.
QA 환경의 company2 AP에서 진행 중인 작업이 있는지 확인하는 것도 포함한다.

## 재현 절차

1. iPhone(iOS 26.2.0 / Chrome 147)에서 QA 환경의 company2 AP①에 접속 (캐시 삭제 완료)
2. 면접 플로우(브라우저 체크~마이크/카메라 체크~면접 시작)를 진행
3. 면접 화면에서 VH의 질문에 음성으로 답변을 시도

## 기대 동작

- 사용자의 음성이 입력되고 면접이 진행될 것

## 실제 동작

- iPhone(2026-04-15): 음성이 들어오지 않아 면접을 진행할 수 없음
- iPhone(2026-04-16, 캐시 삭제 후): 음성이 들어오지 않아 면접 불가. 다만 **한 번만 음성이 들어온 구간 있음**
- iPad(2026-04-15): 음성이 들어와 면접 진행 가능 (도중에 중단)

## 증거 자료

- 리포트 (2026-04-15 iPhone):
  https://app.development.app2.app0-dev.example/company-report/167e8165-06d6-4603-ae95-d00a0c026dbe?company_code=company2-ap&job_code=company2-ap&questionGroupId=company2-ap-interview-v1&callbackUrl=%2Fcompany-report%2F61e4a9e6-4a43-489c-8ce4-e1b0d106d71c%3Fcompany_code%3Dcompany2-ap%26job_code%3Dcompany2-ap%26questionGroupId%3Dcompany2-ap-interview-v1
- 리포트 (2026-04-16 iPhone / 캐시 삭제 후):
  https://app.development.app2.app0-dev.example/company-report/a42feb08-60c5-4ea6-a91b-c00ac766f7f1?company_code=company2-ap&job_code=company2-ap&questionGroupId=company2-ap-interview-v1&callbackUrl=%2Fcompany-report%2Fb235a702-fa79-43ad-a399-0bb4c97e876c%3Fcompany_code%3Dcompany2-ap%26job_code%3Dcompany2-ap%26questionGroupId%3Dcompany2-ap-interview-v1
- 콘솔 로그 (2026-04-15):
  `.claude/logs/2628_QA_company2_AP①_영향없음확인_iPhone_콘솔로그 2026-04-15.txt`
- 콘솔 로그 (2026-04-16):
  `.claude/logs/2662_QA_company2_AP①_영향없음확인_iPhone_콘솔로그 2026-04-16.txt`
- 콘솔 로그 (2026-04-17 iPad / 정상):
  `.claude/logs/2666_QA_company2_AP①_영향없음확인_iPad_콘솔로그 2026-04-17.txt`
- 동영상:
- 스크린샷:

## 사용 라우트·컴포넌트

- 진입점: company2 AP① → `/v2/interview/mobile/ap/custom/company2-ap/[sessionId]`
- 화면: `MobileApInterviewScreenV2`(`src/components/contents/interview-screen/v2/mobile-ap/`)
- STT hook: `src/components/contents/interview-screen/v2/mobile-ap/hooks/use-speech-to-text.hook.ts`
- 공유 스트림: `src/app/providers/media-stream-provider.tsx` (`getUserMedia`는 면접 화면에 도달했을 때 한 번만)
- 음성 전송: MediaRecorder(`audio/webm;codecs=opus`, 100ms 간격) → WebSocket(`/ws/speech_recognition/stream`) → Chirp 3 STT
- 대화 상태 머신: `use-enhanced-conversation-state-machine.hook.ts`
  - `VH_STOPS_SPEAKING` 이후 **사용자 발화 감지는 `recognition_result`(STT 서버의 응답)가 시작점** (VAD를 거치지 않음)
  - `VH_FORCE_START_PROCESSING` = STT가 일정 시간(약 7초) 동안 발화를 돌려주지 않을 때의 타임아웃 진행

## 로그 기반 타임라인 (2026-04-16 b235a702 세션)

| 시각 (JST) | 이벤트 | MediaRecorder 상태 | 비고 |
|------------|---------|------------------|------|
| 17:23:04.352 | `initializeSpeechRecognition` 시작 | - | WebSocket 신규 연결 |
| 17:23:04.502 | WebSocket 연결 확립 | - | `start` 전송 |
| 17:23:04 | 서버 `Recognition started` | → 시작 | `recognizerReady=true` |
| 17:23:06 | VH greeting 시작 (`VH_START_SPEAKING`) | recording 유지 | `stopVoiceToText` 호출되지 않음 (미처리) |
| 17:23:24 | VH 발화 종료 | **recording / ready:true** | **첫 턴만 WORKING STATE** |
| 17:23:32 | `VH_FORCE_START_PROCESSING` | - | 8초간 사용자 발화 감지 없음 |
| 17:23:33 | 다음 VH 시작 → `stopVoiceToText` | stop→inactive | `stop`을 WS로 전송, `ready=false` |
| 17:23:38 | VH 발화 종료 → `startVoiceToText` | **inactive / ready:false** | `Recognition stopped`→`started` 수신 후 `MediaRecorder.start(100)` |
| 17:23:45 | `VH_FORCE_START_PROCESSING` | - | 7초간 발화 감지 없음 |
| 17:23:56 | 같은 「start 실패→force」 루프 | **inactive / ready:false** | |
| 17:24:11 | 위와 같음 | **inactive / ready:false** | `MediaRecorder.start(100)` 완료 |
| **17:24:15.270** | **`onSpeechStartCallback triggered, volume: 50`** | recording | **첫 `recognition_result` 수신 (유일한 성공 턴)** |
| 17:24:15~17:24:33 | 중간 인식→최종 인식 성공 (장문) | recording | |
| 17:24:33~17:24:42 | 두 번째 발화도 연속으로 인식 성공 | recording | |
| 17:24:45 | VH 응답 시작 (`VH_START_PROCESSING`) | stop | |
| 17:24:59 | VH 발화 종료 → `startVoiceToText` | **inactive / ready:false** | 이후 `force` 루프로 복귀 |
| 17:25:06~17:57:21 | `VH_FORCE_START_PROCESSING` 연속 발생 | 항상 inactive | 음성 인식 결과가 전혀 돌아오지 않음 |

## 정상 케이스와의 비교 (iPad 04-17 로그를 추가해 밝혀진 결정적 차이)

### 환경·동작 비교표

| 항목 | iPhone(NG) | iPad(OK) |
|---|---|---|
| OS | iOS 26.2.0 | iOS 18.2.1 |
| 브라우저 | Chrome (CriOS) 147.0.7727.47 | Chrome (CriOS) 147.0.7727.47 |
| VideoBox `isMobile` 판정 | true | false |
| MediaStreamProvider의 `MOBILE_*_CONSTRAINTS` 적용 | 적용 (echo/noise/autoGain) | 미적용 |
| **`[VTT-DEBUG] 선택된 mimeType`** | **`audio/webm;codecs=opus`** | **`audio/mp4`** |
| `AudioContext resumed in useMediaStream` 로그 | 없음 | 4회 출력 |
| `MediaRecorder의 상태: inactive recognizerReady: false` → 직후의 발화 인식 | **발생하지 않음 (`VH_FORCE_START_PROCESSING`으로 빠짐)** | **매번 발생 (14회 중 14회)** |
| `onSpeechStartCallback triggered` 횟수 | 04-15: 0회 / 04-16: 2회 | 17회 |

### 공통된 처리 (= 문제가 아닌 부분)

- iPad/iPhone 모두 각 턴에서 `stopVoiceToText` → `startVoiceToText`의 stop/start 사이클을 거친다
- 로그의 `MediaRecorder의 상태: inactive recognizerReady: false`는 양쪽 모두 매 턴 출력되며, `Recognition started` 콜백에서 `MediaRecorder.start(100)`을 호출하는 경로를 거친다
- 즉 **stop/start 사이클 자체는 iPad에서도 똑같이 동작한다**

### 결정적 차이

`MediaRecorder.start(100)` 호출까지는 두 기기가 같지만, 그 이후는 다음과 같다:

- **iPad(`audio/mp4`)**: `ondataavailable`에서 유효한 음성 데이터 발생 → WebSocket으로 전송 → STT 서버가 `recognition_result` 반환 → `onSpeechStartCallback` 발생
- **iPhone(`audio/webm;codecs=opus`)**: 같은 경로인데도 STT 서버에서 `recognition_result`가 돌아오지 않음 (=음성이 인식되지 않음)
- 04-16의 17:24:15에 한 번만 인식에 성공한 이유는 불명 (iOS Chrome의 내부 상태 전환으로 추측)이지만, iPhone에서는 상시 인식되지 않는다

### 보충

- `[VAD] microphone volume: 128`은 mic-check 때의 VAD에서 나온 값 (무음 중앙값). iPhone/iPad 모두 똑같이 128이 출력되므로, 이것만으로는 이상이 아니다
- `ERROR Error setting audio output device: NotAllowedError: A user gesture is required`는 speaker 출력(setSinkId) 쪽 에러로, 입력 계통과는 무관하다

## 원인 분석

### 유력 가설: **iOS 26의 MediaRecorder가 `audio/webm;codecs=opus`를 「지원한다고 알리지만 실제로는 서버와 호환되는 데이터를 생성하지 않는다」**

- `getSupportedMimeType`(`src/components/contents/interview-screen/v2/mobile-ap/hooks/use-speech-to-text.hook.ts:472-493`)은 다음 우선순위로 mimeType을 고른다:
  ```ts
  const mimeTypes = [
    'audio/webm;codecs=opus', // Chrome/Firefox 우선
    'audio/webm',
    'audio/mp4',              // Safari/iOS용
  ];
  ```
- **iOS 18 이하(iPad 포함)**: `MediaRecorder.isTypeSupported('audio/webm;codecs=opus')`가 `false` → `audio/mp4`로 fallback → **동작함**
- **iOS 26(iPhone)**: 같은 API가 `true`를 반환하게 됨 → `audio/webm;codecs=opus`가 채택됨 → 그러나 구현이 불완전해, STT 서버 측(Chirp 3)이 해석할 수 없는 컨테이너/코덱 구조를 내보낼 가능성
- iOS Safari/Chrome은 `isTypeSupported`가 실제 구현과 어긋나는 패턴이 알려져 있다 (과거 MP3/WebM 대응에서도 비슷한 사례 있음)
- 이 가설로 「WebSocket은 연결되고 MediaRecorder도 동작하는데 STT가 아무것도 돌려주지 않는다」는 이번 증상을 설명할 수 있다

### 방증

- 04-15와 04-16의 iPhone 로그에서는 `recognition_result`를 시작점으로 하는 `onSpeechStartCallback`이 **0-2회**밖에 나오지 않는다
- iPad에서는 같은 구조의 대화에서 **17회** 발생하므로, STT 서버 측의 구현 차이로는 설명할 수 없다 (같은 백엔드, 같은 WebSocket)
- 두 단말 모두 브라우저는 CriOS 147로 같고, OS 버전만 다르다

### 기각한 가설

- ~~MediaRecorder stop/start 사이클 후 audio track이 무음이 됨~~ → iPad에서도 같은 사이클을 거쳐 `inactive recognizerReady: false` 상태를 지난 뒤 정상 인식하므로, 사이클 자체는 문제가 아니다
- ~~`Recognition stopped` / `started`의 순서 레이스~~ → iPad에서도 같은 순서 상황이 생길 수 있지만 문제없이 동작하므로, 이번 건의 주요 원인이 아니다

## 관련 정보

- 유사 버그:
  - [20260403-company3-ios-chrome-audio-failure.md](./20260403-company3-ios-chrome-audio-failure.md) — 같은 iOS Chrome 147에서 음성이 전달되지 않아 면접 진행 불가. GCS chunk에 음성이 실리지 않고 `5B`인 케이스도 있음. 이번과 증상이 일치한다.
  - [20250121-ios-safari-mobile-interview-issues.md](./20250121-ios-safari-mobile-interview-issues.md)
  - [20250709-voice-recognition-issue.md](./20250709-voice-recognition-issue.md)
- 관련 코드:
  - `src/components/contents/interview-screen/v2/mobile-ap/hooks/use-speech-to-text.hook.ts`
    - L516-553 MediaRecorder 생성
    - L556-594 `ondataavailable`에서 base64로 바꿔 WS 전송
    - L357-373 `Recognition started/stopped`에 따라 `MediaRecorder.start/resume`
    - L641-708 `startVoiceToText` (재사용 WS로 start 전송 및 MediaRecorder 재개)
    - L711-734 `stopVoiceToText` (MediaRecorder.stop 및 WS로 stop 전송)
  - `src/app/providers/media-stream-provider.tsx` — 공유 MediaStream (`getUserMedia` 1회, 음성 제약은 echo/noise/autoGain)
  - `src/configs/interview-forms/configs/company2-ap-interview-v1.config.ts` — company2 AP① 완료 후 이동 대상 `/v2/interview/mobile/ap/custom/company2-ap`
- 과거 버그의 미대응 권장 사항 (20260403 리포트 「문제점과 개선 제안」):
  - 카메라/마이크 체크 화면에서 `track.enabled / muted / readyState`를 검증
  - 면접 화면에서 MediaRecorder의 상태 이상을 사용자에게 알리고 로그로 기록
  - 면접 화면의 에러 바운더리

## 수정 방향안

### 안 A: iOS에서는 `audio/mp4`를 우선한다 (권장·최소 변경)

`getSupportedMimeType`에서 iOS를 판정하고, iOS이면 `audio/mp4`를 맨 앞에 둔다.

```ts
const isIOS = /iPad|iPhone|iPod/.test(navigator.userAgent) ||
              (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);

const mimeTypes = isIOS
  ? ['audio/mp4', 'audio/webm;codecs=opus', 'audio/webm']
  : ['audio/webm;codecs=opus', 'audio/webm', 'audio/mp4'];
```

- 장점: iPad에서 현재 동작 중인 `audio/mp4` 경로에 iPhone도 합류시키므로 영향 범위가 최소
- 검증 필요: STT 백엔드(Chirp 3 v2)가 `audio/mp4` 컨테이너를 문제없이 처리할 수 있는지 (iPad에서 실적 있음 → OK 예상)

### 안 B: 우선순위 자체를 바꾼다

모든 플랫폼에서 `audio/mp4`를 우선.

- iOS 계열은 확실히 동작
- Android / Chrome / Firefox에서는 `audio/mp4`의 MediaRecorder 지원이 불완전한 경우가 있어 비권장

### 안 C: 문제가 생겼을 때 fallback한다

MediaRecorder 생성 후 일정 시간 데이터가 흐르지 않으면 mimeType을 바꿔 다시 초기화한다.

- 구현이 복잡해지므로 안 A로 충분하면 불필요

### 대상 파일 (같은 종류의 모든 hook을 동시에 수정해야 함)

- `src/components/contents/interview-screen/v2/mobile-ap/hooks/use-speech-to-text.hook.ts` (company2 AP①의 현재 라우트)
- `src/components/contents/interview-screen/v2/mobile/hooks/use-speech-to-text.hook.ts`
- `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts`
- `src/components/contents/interview-screen/v1/stt/hooks/use-speech-to-text.hook.ts`
- `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts`

## 다음 액션

1. **Backend 확인**: STT(Chirp 3 v2)가 `audio/mp4` 컨테이너로 안정 동작하는 실적(iPad 로그의 17회 인식 성공)을 재확인
2. **안 A로 수정 → QA 환경 배포**
3. **iPhone iOS 26 / Chrome 147 실기기에서 재현 확인**: 수정 후 음성이 들어오는 것을 확인
4. **다른 iOS 계열 단말(iPhone iOS 18 등)에서 악화 없음 확인**: `audio/mp4`를 우선해도 다른 OS에서 문제가 없을 것

## 대응 상황

- [x] 로그 분석 (iPhone 04-15, 04-16 / iPad 04-17)
- [x] 원인 특정 (mimeType: iPhone `audio/webm;codecs=opus` / iPad `audio/mp4`)
- [x] 수정 방향 결정 (안 A: iOS에서 `audio/mp4` 우선)
- [ ] 구현
- [ ] QA 환경에서 재현 확인
- [ ] 검증·배포
