# PC Edge에서 음성 인식 에러 다발 (AI 면접 진행 불가)

PC의 Edge 브라우저에서만 AI 면접 중에 음성 인식 에러가 대량 발생해 면접이 정상적으로 진행되지 않는 현상이 보고됐다. Chrome과 iPhone에서는 같은 환경·같은 콘텐츠로 정상 동작이 확인돼, Edge 고유의 문제일 가능성이 높다.

- **발견일**: 2026-04-28
- **대상 기업**: company9 (및 service1 취업, AI 면접 공통 기반) / 운용 단계 불명 (운영 환경에서 확인)
- **환경**: production (`app.entry-interview.app0.example`)
- **재현 URL**: 불명 (미제공)
- **URL 공유일**: 해당 없음
- **발생 일시**: 불명 (타임스탬프 미제공)
- **대상 사용자**: QA 담당자 (고객 지원 경유 가능성 있음), company9 관계자
- **디바이스**: PC / Microsoft Edge (버전 불명)
- **표시 에러/증상**: 음성 인식 에러가 대량 발생해 면접이 진행되지 않음. 「전혀 안 들어가는 것은 아니지만 자주 에러에 가로막히는」 상태.

---

## 1. 문의 내용 (원문)

> 그 후 이쪽에서도 PC로 확인을 계속했는데, Chrome에서는 문제없이 음성이 들어가 면접을 실시할 수 있었지만, 다시 Edge에서 실시했더니 음성 인식 에러가 대량으로 나와 또 진행되지 않는 상황이 됐습니다. 그래서 현재 PC에서는 Edge에서만 발생하는 것 같습니다.
> service1 취업에서도 시험해 봤는데, 역시 Edge면 음성 인식 에러가 대량 발생하고, 전혀 안 들어가는 것은 아니지만 자주 에러에 가로막히는 상황입니다
>
> AI 면접도 Edge에서 음성 인식 에러가 대량으로 발생해 음성이 제대로 들어가지 않았습니다...

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| QA 담당자 | PC / Chrome | ✅ 정상 (음성 인식·면접 진행 모두 문제없음) |
| QA 담당자 | PC / Edge | ❌ 음성 인식 에러 대량 발생, 면접 진행 불가 |
| QA 담당자 (service1 취업) | PC / Edge | ❌ 음성 인식 에러 대량 발생, 간헐적 에러로 진행 곤란 |
| QA 담당자 (AI 면접) | PC / Edge | ❌ 음성 인식 에러 대량 발생, 음성이 제대로 들어가지 않음 |
| 불명 (보고에 포함된 것으로 추정) | iPhone | ✅ 정상 (문의 개요에 기재) |

### 2.2 성공/실패의 차이

| | 성공 케이스 | 실패 케이스 |
|---|---|---|
| 브라우저 | Chrome(PC) | Edge(PC) |
| 디바이스 | iPhone | PC |
| 대상 브랜드 | 불명 (Chrome에서 확인한 브랜드는 원문에 명시 없음) | app0 entry-interview / service1 취업 / AI 면접 |
| 네트워크 | 불명 (같은 QA 환경으로 추정) | 불명 (같은 QA 환경으로 추정) |

### 2.3 첨부 자료

| 종류 | 경로 |
|---|---|
| Edge 브라우저 콘솔 로그 (company9, 약 52KB) | `.claude/logs/2913_운영_company9_Edge동작확인 Edge_콘솔app.entry-interview.app0.example-1777343921985.log` |

---

## 3. 사실 정리 (Phase 2)

### 3.1 로그 환경 메타 정보 (확정 사실)

| 항목 | 값 | 출처 (행 번호) |
|---|---|---|
| 대상 호스트 | `app.entry-interview.app0.example` | L1, L2, L1120 |
| URL 쿼리 | `company_code=company9`, `job_code=company9-5ec8f73a-5e9e-49b2-abff-2d68a94a2227` | L2 |
| User-Agent (실측) | `Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/... (KHTML, like Gecko) Chrome/147.0.0.0 Safari/537.36 Edg/147.0.0.0` | L728, L732, L760, L764, L1092, L1096 |
| 브라우저 | Microsoft Edge **147.0.0.0** (Chromium 147 기반) | UA로 판정 |
| OS | Windows 10/11 (`Windows NT 10.0; Win64; x64`) | UA로 판정 |
| 언어 설정 | `language: 'ja'` | L728 외 VTT 에러 상세 객체 |
| 파일 끝 타임스탬프 (파일명 내) | `1777343921985`(ms) | 파일명 |
| 녹화 기간 (콘솔 내 타임스탬프) | `2026-04-28T02:36:18.356Z` ~ `2026-04-28T02:36:53.359Z` (약 35초) | L728, L1100 |

**주**: 「VTT」라는 접두어는 이 프로젝트의 로그 태그다. `error: 'network'`의 구조(`error` 필드 + `message` 필드)는 Web Speech API의 `SpeechRecognitionErrorEvent`와 같은 형태이므로, SpeechRecognition 계열 래퍼에서 나온 것으로 읽을 수 있다 (Phase 3에서 확인 필요).

### 3.2 증상 타임라인 (콘솔 로그에서 추출)

로그 안에서 확실한 시각 정보는 VTT 진단 객체의 `timestamp` 필드뿐이다. 그 외에는 MediaPipe에서 나온 단조 증가 타임스탬프(`1777343XXX.XXXX`초, Unix epoch)와 발생 순서로 보완한다.

| 행 번호 | 시각 (추정) | 이벤트 | 종류 |
|---|---|---|---|
| L1 | 시작 직후 | `/favicon-app0.svg` 404 | 정적 에셋 누락 (영향 경미) |
| L2 | 시작 직후 | company9 면접 URL 로드 (`company_code=company9&job_code=company9-...`) | 화면 전환 |
| L3 | 시작 직후 | `/monitoring?o=000000&p=0000000000000000&r=us`가 429 | Sentry tunnel proxy의 rate limit |
| L4-L9 | `1777343731.123` (≈02:35:31 UTC) | WebGL 컨텍스트 생성 (handle 3). MediaPipe selfie_segmentation 기동 | 3D/카메라 계열 초기화 ✅ |
| L11 | `1777343737.737` (≈02:35:37 UTC) | WebGL 컨텍스트 폐기 | 화면 전환 또는 컴포넌트 언마운트 |
| L208 | `1777343739.387` (≈02:35:39 UTC) | WebGL 컨텍스트 재생성 (handle 3) | 다른 화면에서 MediaPipe 재기동 |
| L354 | `1777343741.423` (≈02:35:41 UTC) | WebGL 컨텍스트 재폐기 | |
| L578 | `1777343753.651` (≈02:35:53 UTC) | WebGL 컨텍스트 3번째 생성 | 면접 화면에 도달한 것으로 추정 (MediaPipe 동작 중) |
| **L724** | **`02:36:18.356Z`** | **`[VTT] 중대 에러: network` (1번째)** | **음성 인식 네트워크 에러** |
| L728 | 02:36:18.356Z | `[VTT] 에러 상세: {error: 'network', message: 'No message provided', userAgent: '...Edg/147.0.0.0', language: 'ja'}` | 위 에러의 상세 |
| L732 | 02:36:18.356Z | `[VTT] 네트워크 에러 진단 정보` | 자체 진단 로직 기동 |
| L736 | **약 11초 후** `02:36:29.281Z` | `[VTT] 마이크 권한 확인 결과: {permission: 'granted'}` | 마이크 권한은 부여됨 ✅ |
| L742 | 02:36:29.281Z 직후 | `[VTT] 사용 가능한 음성 입력 디바이스: {count: 4, devices: Array(4)}` | 입력 디바이스 4개 존재 ✅ |
| L748 | 위와 같음 | `[VTT] 네트워크 에러 원인 추정: {likelyCauses: Array(0), recommendations: Array(5)}` | **likelyCauses 0건** (자체 로직은 원인을 특정하지 못함) |
| **L756** | **`02:36:43.943Z`** | **`[VTT] 중대 에러: network` (2번째)** | 1번째로부터 **약 25.6초 후** 재발 |
| L760-L780 | 02:36:43.943Z ~ 02:36:46.889Z | 같은 진단 시퀀스 (permission=granted, devices count=4, likelyCauses 0) | |
| L788 | 1번째와 2번째 사이로 추정 | `Animation manager is not initialized` | VRM/Three.js의 애니메이션 매니저 미초기화 경고 |
| L881 | 위와 비슷한 시점에 재발 | `Animation manager is not initialized` | 위와 같음 (2번째) |
| **L1088** | **`02:36:51.696Z`** | **`[VTT] 중대 에러: network` (3번째)** | 2번째로부터 **약 7.8초 후** 재발 |
| L1092-L1112 | 02:36:51.696Z ~ 02:36:53.359Z | 같은 진단 시퀀스 | |
| L1120, L1136, L1144 | 로그 끝부분 | `POST /monitoring?o=000000&...` 500 (Internal Server Error) (3회) | Sentry tunnel proxy가 에러화 (VTT 에러를 Sentry로 보내려다 실패했을 가능성) |

### 3.3 확정 사실

#### 3.3.1 브라우저·환경
1. **로그를 채취한 브라우저는 Edge 147.0.0.0 (Chromium 147 / Windows)** (UA 실측값)
2. 마이크 권한은 `granted` (시스템/브라우저의 권한 부여는 완료)
3. 오디오 입력 디바이스는 **4개** 인식됨 (OS 수준에서는 음성 입력 경로에 문제없음)

#### 3.3.2 음성 인식 에러의 내용
4. 로그에서 발생하는 에러는 「`[VTT]` 접두어가 붙은 앱 로그」이며, **`error: 'network'`**라는 고정값을 가진다. `message`는 `'No message provided'` (메시지가 비어 있음)
5. 이 에러는 녹화 35초 동안 **최소 3회** (02:36:18.356 / 02:36:43.943 / 02:36:51.696 UTC) 발생
6. 발생 간격은 **불규칙**:
   - 1번째 → 2번째: 약 25.6초
   - 2번째 → 3번째: 약 7.8초
7. 에러가 발생할 때마다 앱 내 자체 진단 시퀀스(마이크 권한 확인 → 디바이스 열거 → 원인 추정)가 실행되며, 매번 **`likelyCauses: Array(0)`** (후보 0건)이 반환된다. 즉 **앱 측의 자체 진단 로직은 원인을 특정하지 못하고 있다**

#### 3.3.3 서버 통신 상황
8. 로그에 **자사 API(`/api/...`)에 대한 실패(4xx/5xx)는 기록돼 있지 않다**. 즉 면접 앱의 백엔드(Next.js API Routes / 외부 서비스)와의 통신 실패는 관측되지 않았다
9. 실패한 HTTP 통신은 모두 Sentry의 tunnel proxy(`/monitoring?o=000000&p=0000000000000000&r=us`)를 향한 것:
   - L3: 429 (녹화 시작 직후)
   - L1120, L1136, L1144: 500 (녹화 끝부분, 3회)
   - 이것들은 VTT 에러가 다발한 결과 **앱 측에서 에러 전송이 몰려 rate limit/서버 측 에러가 됐을 가능성이 높다** (증거가 아니라 정황상 추정)

#### 3.3.4 주변 이벤트
10. WebGL(MediaPipe selfie_segmentation) 컨텍스트는 **음성 인식 에러가 나는 동안에도 정상 동작·재생성을 반복**한다 (L578 이후 계속 동작). 3D/카메라 계열 초기화는 성공했다
11. `Animation manager is not initialized` 에러가 VTT 에러 기간 중 최소 2회 나온다 (L788, L881). VRM/Three.js의 애니메이션 매니저에 관한 경고이지만, **음성 인식과의 직접적인 인과 관계는 로그상 확인할 수 없다**
12. favicon의 404(L1)는 이번 건과 무관

### 3.4 브라우저별 동작 대비 (Phase 1에서 얻은 정보의 재게재+보강)

| 관점 | Edge(PC, 이 로그 채취) | Chrome(PC) | iPhone |
|---|---|---|---|
| 음성 인식 네트워크 에러 | **다발 (35초에 3회 이상)** | 보고 없음 (정상) | 보고 없음 (정상) |
| 마이크 권한 | granted (이 로그에서 실측) | 불명 (증상 없음) | 불명 (증상 없음) |
| 면접 진행 | 불가 (간헐적으로 에러에 가로막힘) | 정상 | 정상 |

### 3.5 불명점·미확정 사항

로그에서 읽어 낼 수 없거나 추가 조사가 필요한 항목:

1. **VTT 에러가 구체적으로 어느 API/코드에서 발생하는가**: minify된 `9841-f049782a82d4233a.js:19`에서 로그가 출력되므로, 소스맵 없이는 코드의 어디에서 나오는지 특정할 수 없다 (Phase 3에서 `code-researcher`가 소스를 확인해야 함)
2. **「VTT」가 어느 컴포넌트/서비스의 약칭인가**: 로그상으로는 미해결 (`Voice-To-Text` 등의 가능성. 이 프로젝트의 코드를 참조해 확인해야 함)
3. **`error: 'network'`의 발생원**: 로그 구조(`error` + `message` 필드)는 Web Speech API의 `SpeechRecognitionErrorEvent`와 같은 형태지만, 이 프로젝트가 Web Speech API를 직접 쓰는지, 자체 WebSocket / 외부 ASR 서비스(Azure / Google / 자사)를 쓰는지는 Phase 3에서 특정 필요
4. **에러 발생 시의 네트워크 상황**: 로컬 네트워크의 순간 단절/프록시/기업 방화벽의 영향 여부는 이 로그만으로는 판단 불가. 같은 PC·같은 회선에서 Chrome은 정상이라는 보고로 볼 때 **회선 품질이 아니라 Edge × 이 구현의 조합에 고유한 문제**일 가능성이 시사되지만 확증은 없다
5. **Edge의 버전 의존성**: 채취 버전은 147.0.0.0. 다른 Edge 버전(예: 구버전)에서도 발생하는지는 불명
6. **Chrome 측 비교 로그**: Chrome에서 정상 동작했을 때의 같은 타이밍 콘솔 로그가 없다. 「Chrome에서는 VTT 에러 로그 자체가 나오지 않는다」인지, 「나오지만 수가 적다」인지 비교할 수 없다 (Phase 3로 넘어간 뒤 필요하면 추가 채취 요청)
7. **Sentry tunnel proxy의 500 에러**: 자사의 `/monitoring` 엔드포인트를 Sentry tunnel로 쓴다는 전제지만, 500이 된 원인(백엔드 측 rate limit? 페이로드 과대?)은 이 로그에서 특정 불가. 다만 **이번 건의 주 증상과는 독립된 2차 현상일 가능성이 높으므로** Phase 3에서는 우선순위를 낮춰도 된다
8. **service1 취업 / AI 면접 쪽에서도 같은 VTT 로그가 나왔는가**: Phase 1에서 「Edge에서는 똑같이 발생」이라는 사용자 보고가 있지만, 로그 채취는 company9분뿐. 같은 구현(`9841-f049782a82d4233a.js`)이 공통 기반으로 쓰이고 있을 가능성은 있으나 로그로는 직접 확인 불가

### 3.6 서버 측 로그의 필요 여부 판단

**판단: 현시점에서는 불필요.**

이유:
- 로그에 **자사 API(`/api/...`)에 대한 실패가 관측되지 않았다** (L3과 L1120 계열의 500은 모두 Sentry tunnel proxy이며 면접 기능의 경로가 아님)
- VTT 에러는 `error: 'network'`라는 구조를 띠며 Web Speech API의 `SpeechRecognitionErrorEvent`와 같은 형태다. Web Speech API의 경우 브라우저는 **벤더의 클라우드 ASR**(Edge → Microsoft, Chrome → Google)과 통신하므로 자사 서버가 개입하지 않는다
- 「같은 PC·같은 네트워크에서 Chrome은 정상 / Edge만 실패」라는 사실은 **서버 구현이 아니라 클라이언트 측의 브라우저 고유 동작**을 강하게 시사한다 (같은 서버에 같은 요청이 온다면 브라우저에 따라 결과가 달라지지 않아야 한다)
- 먼저 Phase 3(`code-researcher`)에서 「VTT가 가리키는 음성 인식 구현」을 특정하는 것이 우선이다. 구현이 밝혀지고, 만약 자체 WebSocket / 자사 ASR을 쓰는 것으로 드러나면 그 시점에 필요시 서버 측 로그를 재평가한다

### 3.7 참고 정보 (사실이 아니며, Phase 3에서 검증할 가설의 입구)

> 아래는 「사실」이 아니라, Phase 3에서 검증할 때 참고하기 위한 일반적인 기술 지식의 정리다. 확증 편향을 피하기 위해 Phase 3에서는 사실부터 다시 출발할 것.

- **Web Speech API(`SpeechRecognition` / `webkitSpeechRecognition`)의 `error: 'network'`**: W3C 사양에 정의된 에러 코드 중 하나. 「클라이언트와 서버(브라우저 벤더의 ASR 서비스) 간의 통신 실패」를 나타낸다
- **Edge에서의 Web Speech API 동작**: Chromium 기반이지만 Edge에서는 Microsoft 측 ASR 서비스(Cognitive Services / Bing Speech 계열)에 접속하는 경우가 있다. Chrome은 Google의 ASR 서비스를 쓴다. 따라서 **같은 코드라도 접속하는 서버가 다르다**
- **Edge의 알려진 경향**: Edge의 Web Speech API는 안정성에 과제가 있으며, 특히 장시간 연속 인식(continuous=true)이나 `interimResults` 사용 시 `network` 에러로 끊기는 사례가 커뮤니티에서 보고돼 있다 (예: `chrome.exe`와 다른 ASR 엔드포인트, 기업 환경에서의 Bing API 차단 등)

이것들은 **가설의 출발점으로서만 유용**하며, Phase 3에서는 이 프로젝트의 코드를 실제로 읽어 「VTT」가 무엇을 가리키는지 확정해야 한다.

---

## 4. 코드 조사 결과 (Phase 3)

### 4.1 「VTT」 접두어의 발생원

**VTT = Voice-To-Text**. `[VTT]` 접두어는 Web Speech API(`SpeechRecognition` / `webkitSpeechRecognition`)를 직접 감싼 자체 React Hook `useVoiceToText`의 로그 태그다.

로그의 `[VTT] 중대 에러: network` / `[VTT] 에러 상세` / `[VTT] 네트워크 에러 진단 정보` / `[VTT] 마이크 권한 확인 결과` / `[VTT] 사용 가능한 음성 입력 디바이스` / `[VTT] 네트워크 에러 원인 추정`은 모두 아래 파일의 `recognition.onerror` 핸들러 안에서 출력된다.

| VTT Hook 파일 | 주요 사용처 | 로그 구조의 특징 |
|---|---|---|
| `src/components/contents/interview-screen/v1/vad/hooks/use-voice-to-text.hook.ts` | `InterviewScreenV1VAD` (company9 등 custom 면접) | `logAction('vtt-error', ...)` 있음, 알림 「네트워크 연결을 확인...」 |
| `src/components/contents/interview-screen/v2/vad/hooks/use-voice-to-text.hook.ts` | `interview-screen-client.tsx` (v2 면접 화면) | v1/vad와 **완전히 동일** (`diff` 확인 완료) |
| `src/components/contents/presentation-screen/hooks/use-voice-to-text.hook.ts` | `PresentationScreen` | `logAction` 없음, 알림 「네트워크 연결을 확인...」 |
| `src/components/contents/tutorial-screen/hooks/use-voice-to-text.hook.ts` | `TutorialScreen` | 알림 「**Google Chrome을 이용해 주세요**」 (문구가 다름) |
| `src/components/contents/interview-screen-mobile/hooks/use-voice-to-text.hook.ts` | 주석 처리됨 (`interview-screen-mobile.tsx:27`에 `// import`로 남아 있음) | 현재 미사용 |

이번 로그에 포함된 `logAction('vtt-error', ...)`는 `v1/vad` 또는 `v2/vad`에만 존재한다. 로그에 `logAction` 호출이 반영돼 있는지는 minify된 코드로는 확인할 수 없지만, 로그 구조(`recommendations: Array(5)` = 5건)는 `v1/vad` / `v2/vad`의 코드와 일치한다 (`tutorial-screen` / `interview-screen-mobile` 판은 recommendations가 4건).

### 4.2 음성 인식 구현 상세

#### 음성 인식 엔진

**Web Speech API를 직접 사용** (자체 WebSocket / 외부 ASR 서비스는 쓰지 않음).

- `src/components/contents/interview-screen/v1/vad/hooks/use-voice-to-text.hook.ts:221`
  ```
  window.SpeechRecognition = window.SpeechRecognition || window.webkitSpeechRecognition;
  const recognition = new window.SpeechRecognition();
  ```
- Edge / Chrome 모두 이 코드 경로에서 같은 API를 사용한다. 브라우저 측 구현(=접속하는 ASR 서비스)의 차이는 코드상에서 흡수되지 않는다.

#### 인식 설정

- `src/components/contents/interview-screen/v1/vad/hooks/use-voice-to-text.hook.ts:226-228`
  - `recognition.lang = 'ja-JP'` (일본어 고정)
  - `recognition.interimResults = true` (중간 결과를 받음)
  - `recognition.continuous = true` (연속 인식 모드)

#### 브라우저 판정·분기 로직

Edge 감지는 `initializeSpeechRecognition` 안의 **로그 기록에만** 쓰이며, 처리 분기에는 사용되지 않는다.

- `src/components/contents/interview-screen/v1/vad/hooks/use-voice-to-text.hook.ts:204-210`
  - `browserInfo: { chrome: /Chrome/.test(...), edge: /Edg/.test(...), ... }`를 로그로 출력할 뿐
  - Edge / Chrome / Safari에서 서로 다른 처리 경로는 존재하지 않음

### 4.3 에러 핸들러와 복구 흐름

**해당 위치**: `src/components/contents/interview-screen/v1/vad/hooks/use-voice-to-text.hook.ts:238-367` (v1/vad, v2/vad도 동일)

#### `onerror` 핸들러의 처리 흐름 (`event.error === 'network'`인 경우)

1. **:263-266** — `aborted` / `no-speech` 이외의 에러로 `console.error('[VTT] 중대 에러:', event.error)`를 출력하고 `logAction('vtt-error', errorInfo)`를 호출
2. **:269-351** — `event.error === 'network'` 판정 블록
   - **:291** — `console.error('[VTT] 네트워크 에러 진단 정보:', networkDiagnostics)`를 출력
   - **:292** — `logAction('vtt-network-error', networkDiagnostics)`를 호출
   - **:295-309** — `navigator.permissions.query({ name: 'microphone' })`를 비동기로 호출하고, 결과를 `console.error('[VTT] 마이크 권한 확인 결과:', ...)`로 출력 (로그의 L736, L768에 대응)
   - **:312-328** — `navigator.mediaDevices.enumerateDevices()`를 비동기로 호출하고 `console.error('[VTT] 사용 가능한 음성 입력 디바이스:', ...)`를 출력 (L742, L779에 대응)
   - **:331-350** — `setTimeout(..., 100)`으로 `console.error('[VTT] 네트워크 에러 원인 추정:', { likelyCauses: [...].filter(Boolean), recommendations: [...] })`를 출력 (L748, L784에 대응)
   - **likelyCauses가 Array(0)이 되는 이유**: 확인 조건이 `!window.isSecureContext`·`!navigator.onLine`·`effectiveType === 'slow-2g'`·`Chrome UA이면서 버전 < 70`·`SpeechRecognition 미지원`의 5종인데, Edge 147 + HTTPS + 온라인 환경에서는 모두 `false`이므로 `.filter(Boolean)` 후 0건이 된다 (로그 L748과 일치)
3. **:354-355** — `alert('음성 인식에서 에러가 발생했습니다.\n네트워크 연결을 확인한 뒤 OK 버튼을 눌러 주세요.')`를 표시 (`aborted` / `no-speech` 이외 전부에 대해 발동)
4. **:358** — `isProcessingRef.current = false`
5. **:359-366** — `isRecognitionRef.current === true`(인식을 계속할 의도가 있음)인 경우 다음을 실행:
   - `recognition.stop()`으로 현재 인스턴스를 정지
   - `speechRecognitionRef.current = null`로 인스턴스를 폐기
   - **500ms 후에 `initializeSpeechRecognition()` → `speechRecognitionRef.current?.start()`로 재시작**

**포인트**: `network` 에러가 발생할 때마다 `alert()`를 표시한 뒤 500ms 후에 재초기화·재기동을 시도한다. 면접 중에는 사용자가 `isRecognitionRef.current = true`인 상태이므로, 에러가 재발할 때마다 같은 사이클이 반복된다.

### 4.4 `onsoundend` 핸들러와 재시작

- `src/components/contents/interview-screen/v1/vad/hooks/use-voice-to-text.hook.ts:230-235`
  - `isProcessingRef.current = false`로 두고 `isRecognitionRef.current === true`이면 `initializeSpeechRecognition()`을 다시 호출 (면접이 계속되는 동안에는 항상 재시작하는 설계)

### 4.5 `Animation manager is not initialized`의 발생원

**해당 위치**: `src/components/shared/vrm-viewer/hooks/animation/use-speech-animation.hook.ts:21-24` (및 `src/components/shared/v2/vrm-viewer/hooks/animation/use-speech-animation.hook.ts:21-24`)

```typescript
const processSpeechRequest = useCallback(async (request: DialogueRequest) => {
  if (!animationManagerRef.current) {
    console.error('Animation manager is not initialized');
    return;
  }
```

- `animationManagerRef.current`가 `null`일 때 스피치 요청이 오면 출력된다
- 이 `animationManagerRef`는 `src/components/shared/vrm-viewer/hooks/animation/use-vrm-animation.hook.ts:14`에서 선언되며, `useEffect` 안에서 `new VrmAnimationManager(scene)`이 실행되어 초기화된다 (:20-33)
- 클린업 시(언마운트 시)에 `animationManagerRef.current = null`로 리셋된다 (:28-29)

VTT 에러 기간 중에 2회(L788, L881) 나온 점에 대해서는 로그상의 인과 관계를 확인하지 못했다 (§3.3.4와 같음).

### 4.6 company9 면접이 사용하는 라우트·컴포넌트의 연쇄

1. **URL 라우트**: `app.entry-interview.app0.example` + `company_code=company9` → `src/app/interview/custom/[company]/page.tsx`
2. **page.tsx의 판정** (`src/app/interview/custom/[company]/page.tsx:37`): 쿼리 파라미터 `?stt=1`이 없으면 `InterviewScreenV1VAD`를 사용 (기본값)
3. **컴포넌트**: `src/components/contents/interview-screen/v1/vad/interview-screen.tsx`의 `InterviewScreen` (export 이름 `InterviewScreenV1VAD`는 `vad/index.ts`에서)
4. **VTT hook**: `src/components/contents/interview-screen/v1/vad/hooks/use-voice-to-text.hook.ts`의 `useVoiceToText(language)`를 `:318`에서 호출

### 4.7 영향 범위

#### 같은 `useVoiceToText` hook을 사용하는 라우트·컴포넌트

| 호출 원본 | 파일:행 번호 | 대응하는 URL 패턴 |
|---|---|---|
| `InterviewScreenV1VAD` | `v1/vad/interview-screen.tsx:318` | `/interview/custom/[company]/[sessionId]` (company9 등) `/interview/trial/[sessionId]` 계열 |
| `InterviewScreenV2VAD` | `v2/vad/interview-screen-client.tsx:274` | `/v2/interview/*` (trial, trial-career, focused 등) |
| `PresentationScreen` | `presentation-screen/presentation-screen.tsx:268` | `/interview/presentation/[sessionId]` |
| `TutorialScreen` | `tutorial-screen/tutorial-screen.tsx:271` | `/interview/tutorial/[sessionId]` |

다만 `presentation-screen` / `tutorial-screen`의 VTT hook은 `v1/vad` / `v2/vad`와는 **별도 파일에 독립적으로 구현**돼 있어, 버그를 수정할 때는 4개 파일 모두에 같은 변경이 필요하다.

#### STT 변형 (이번 증상과는 무관)

`v1/stt`와 `v2/ap`(Advanced Processing)의 `use-speech-to-text.hook.ts`는 **WebSocket 기반**의 자체 ASR 구현이며 Web Speech API를 사용하지 않는다. 이번의 `error: 'network'`와는 무관.

#### `interview-screen-mobile`의 VTT

`src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:27`에서 VTT hook의 import가 주석 처리돼 있어 현시점에는 사용되지 않는다.

#### `Animation manager`의 영향 범위

- `src/components/shared/vrm-viewer/hooks/animation/use-speech-animation.hook.ts:21` — v1 VRM viewer 계열
- `src/components/shared/v2/vrm-viewer/hooks/animation/use-speech-animation.hook.ts:21` — v2 VRM viewer 계열
- 둘 다 `use-vrm-animation.hook.ts` → `use-vrm-viewer-controller.hook.ts` → `VirtualHumanViewer` 컴포넌트라는 경로로 면접 화면에 조립된다

### 4.8 불명점·추가 조사가 필요한 사항

1. **로그 L724 앞에서 `alert()`가 표시됐는지 여부**: 콘솔 로그에는 알림의 표시·닫기가 기록되지 않는다. `network` 에러는 `aborted` / `no-speech` 이외이므로 `:354-355`의 `alert()`가 실행되는 코드 경로에 있다. 면접이 「자주 에러에 가로막힌다」는 보고와 일치하지만, alert가 실제로 표시됐는지는 로그로 확인할 수 없다
2. **`?stt=1`의 유무**: 로그의 URL(`company_code=company9&job_code=...`)에 `stt=1`이 없으므로 `InterviewScreenV1VAD`를 쓴다고 판단하고 있지만, `check-job-state`를 거쳐 리다이렉트할 때 쿼리가 누락될 가능성은 배제하지 못했다 (→ §5.3에서 「누락되지 않는다」는 것을 확인 완료)
3. **service1 취업·AI 면접의 해당 라우트**: service1 취업은 `src/app/(service1)/try/interview/self-pr/[sessionId]/page.tsx` 등, AI 면접은 `v2/interview/*`를 쓰지만, 각각 어느 VTT hook 변형을 쓰는지는 이번 조사에서 확인하지 않았다 (필요하면 추가 조사)
4. **`logAction('vtt-error', ...)`의 전송처**: `useActionLogger` hook의 구현처(아마도 자체 로그 수집 API)는 확인하지 않았다. 에러 로그가 실제로 전송됐는지는 서버 측 액션 로그를 확인해야 한다

---

## 5. company9 URL의 경로 특정 (Phase 3 추가 조사)

### 5.1 루트 경로 `/`부터의 처리 흐름

`https://app.entry-interview.app0.example/?company_code=company9&job_code=...`로 접속했을 때의 처리는 다음 순서로 이루어진다.

#### 미들웨어 처리 (`src/middleware.ts`)

미들웨어는 `compose`로 다음 순서로 실행된다 (`src/middleware.ts:14-29`):

1. `csrfGuard` — CSRF 토큰 검증 (`/` 최초 접속은 건너뜀)
2. `createTrialAnonymousId` — 트라이얼용 익명 ID 설정 (`/` 경로에 해당하지 않으면 건너뜀)
3. `saveQueryParams(['interview_scene', 'interview_url', 'company_code', 'job_code', ...])` — **`company_code=company9`와 `job_code=company9-4b9e882c-...`를 Cookie에 저장** (`src/middleware/save-query.ts:56-63`, maxAge=30일)
4. `saveAtsQueryParams` — ATS 파라미터 없음 → 건너뜀
5. `mobileInterviewRedirect` — `/` 경로는 `EXCLUDED_PATHS`에 포함돼 있지 않지만, `shouldSkipMobileInterviewRedirect`의 「대상 경로 이외는 건너뜀」 조건(`src/middleware/mobile-interview-redirect.ts:28`)에 따라 **건너뜀** (`/`는 `EXCLUDED_PATHS` 목록에 없으므로 `isExcludedPath=false` → `return true`로 건너뜀)
6. `authGuard` — `isHomePage=true`(`pathname === '/'`)이므로 **`NextResponse.next()`를 반환** (`src/middleware/auth-guard.ts:63-65`). 로그인하지 않아도 `/`는 공개 페이지로 통과
7. `mobileRedirect` — `EXCLUDED_PATHS`에 `/`가 포함돼 있으므로 **건너뜀** (`src/middleware/mobile-redirect.ts:13, 19`)
8. `interviewSetupRedirect` — `pathname !== NEXT_PUBLIC_ENTRY_URL`이므로 건너뜀

**결론**: 미들웨어는 리다이렉트를 발생시키지 않고, `company_code` / `job_code`를 Cookie에 저장한 뒤 `/`의 페이지 렌더링으로 진행한다.

#### 페이지 처리 (`src/app/page.tsx`)

- `NEXT_PUBLIC_SERVICE_TYPE`이 `service1`이면 `<Service1Register />`를 반환
- 그 외에는 `<Top />`를 반환 (`src/app/page.tsx:16-23`)
- `app.entry-interview.app0.example`은 app0 브랜드이므로 `SERVICE_TYPE = 'entry'` (후술 §5.2 참조)

**`Top` 컴포넌트 (`src/components/contents/top/top.tsx`)의 처리**:
- `companyCode = searchParams.get('company_code') = 'company9'`（`:36`）
- `jobCode = searchParams.get('job_code') = 'company9-4b9e882c-...'`（`:37`）
- `callbackUrl = searchParams.get('callbackUrl') ?? NEXT_PUBLIC_ENTRY_URL + '?' + searchParams.toString()` (`:38-39`). `callbackUrl` 쿼리가 없으므로 `NEXT_PUBLIC_ENTRY_URL?company_code=company9&job_code=...`가 된다
- `useCompanyJob({ companyCode, jobCode })`의 `checkAndRedirect(callbackUrl)`를 호출 (`:42-53`)
  - `SERVICE_TYPE_ENTRY` 판정 → 기간 확인(`checkPeriodAndReturnURL`) 실시
  - 유효 기간 내(2026-01-01~2026-09-30)이므로 `isValid=true`를 반환
- **`isValid=true`인 경우 `Top` 컴포넌트는 메일 주소 등록/로그인 화면을 표시한다** (`:101` 이후의 JSX)
- 사용자가 메일 등록 또는 Google 로그인을 완료하면 `callbackUrl`(`NEXT_PUBLIC_ENTRY_URL?company_code=company9&job_code=...`)로 리다이렉트된다

### 5.2 `NEXT_PUBLIC_SERVICE_TYPE`과 `NEXT_PUBLIC_ENTRY_URL`의 확정

환경 변수 파일은 접근 거부로 직접 읽을 수 없다. 다만 다음 코드로부터 동작을 확정할 수 있다:

- `app.entry-interview.app0.example`이라는 도메인명과 `top.tsx`에 `SERVICE_TYPE_ENTRY` 분기가 있는 점으로 보아, 이 환경에는 `NEXT_PUBLIC_SERVICE_TYPE = 'entry'`가 설정돼 있는 것으로 추정된다
- `authGuard`의 기본값(`src/middleware/auth-guard.ts:60`)으로 보아 `NEXT_PUBLIC_ENTRY_URL`의 후보는 `/interview-setup/enter-name`
- 다만 company9 job의 seed 데이터(`prisma/seeds/production/data/jobs.json`)에 `"interviewSetupUrl": "/interview-setup/enter-name-school-name"`이 설정돼 있고, `interviewSetupRedirect` 미들웨어(`src/middleware/interview-setup-redirect.ts:30-40`)가 이를 참조해 **`/interview-setup/enter-name` 접속 시 `/interview-setup/enter-name-school-name`으로 리다이렉트**한다

**미확정**: `NEXT_PUBLIC_SERVICE_TYPE`과 `NEXT_PUBLIC_ENTRY_URL`의 실제 값은 운영 환경 변수에 접근할 수 없어 확인 불가 (§5.X.1에 기록)

### 5.3 `company_code` / `job_code` 쿼리가 면접 화면까지 전달되는가

§4.8.2의 불명점(`check-job-state`를 거치며 쿼리가 누락되는가)에 대해 확인했다.

- `saveQueryParams` 미들웨어(`src/middleware/save-query.ts:56-63`)가 `company_code` / `job_code`를 Cookie(maxAge=30일)에 저장한다
- 이후의 화면 전환에서는 Cookie에서 값을 참조한다 (`useInterviewConfig`의 `Cookies.get('company_code')` / `Cookies.get('job_code')`에 의한 참조: `src/hooks/use-interview-config.ts:20-21`)
- `check-job-state.tsx`는 `session?.user?.company_code` / `session?.user?.job_code`를 참조하는데(`:23-26`), 이는 로그인 후의 세션에 Cognito 토큰을 통해 심어지는 값으로, 쿼리 파라미터와는 독립적이다
- `useNavigationWithQuery`를 사용한 `pushWithQuery(path)`는 기존 쿼리 파라미터를 그대로 이어받는 구현이다

**결론**: `?stt=1`이 없는 한 쿼리 파라미터에 `stt`가 추가되는 시점은 없으며, 면접 화면에서는 `useStt = false`가 된다.

### 5.4 company9 job의 DB 설정 (운영 seed 데이터에서 확인)

**파일**: `prisma/seeds/production/data/jobs.json`

company9 job의 설정값 (확인 완료):

| 필드 | 값 |
|---|---|
| `code` | `company9-5ec8f73a-5e9e-49b2-abff-2d68a94a2227` |
| `isActive` | `true` |
| `interviewScene` | `student` |
| `interviewUrl` | `/interview/custom/company9` |
| `interviewSetupUrl` | `/interview-setup/enter-name-school-name` |
| `allowQueryOverride` | `false` |
| `interviewLimit` | `2` |
| `interviewEndUrl` | `/interview-results/custom/default-limited` |
| `enableSmartphoneSupport` | `false` |
| `startDate` / `endDate` | `2026-01-01` ~ `2026-09-30` |

- `allowQueryOverride: false`이므로 Cookie를 통한 쿼리 오버라이드는 **무시된다** (`src/hooks/use-interview-config.ts:86-111`). Cookie에 `interview_scene` / `interview_url`이 있어도 DB 설정(`student` / `/interview/custom/company9`)이 적용된다
- `interviewLimit: 2`이므로 면접은 최대 2회까지. `check-job-state`에서 제한 확인이 발생한다
- `enableSmartphoneSupport: false`이므로 PC(Edge)에서는 모바일 리다이렉트가 발생하지 않는다

### 5.5 전체 전환 경로 (확정)

```
1. https://app.entry-interview.app0.example/?company_code=company9&job_code=company9-4b9e882c-...
   ↓ 미들웨어: saveQueryParams가 company_code / job_code를 Cookie에 저장
   ↓ authGuard: /는 공개 페이지이므로 통과
   
2. src/app/page.tsx → <Top />를 표시
   └ 메일 주소 등록 또는 Google 로그인

3. 로그인 완료 → callbackUrl = NEXT_PUBLIC_ENTRY_URL + ?company_code=company9&job_code=...
   ↓ 미들웨어: interviewSetupRedirect가 /interview-setup/enter-name에 접속했을 때
                   API로 interviewSetupUrl을 조회 → /interview-setup/enter-name-school-name으로 리다이렉트
   
4. /interview-setup/enter-name-school-name
   └ src/components/contents/interview-setup/enter-name-school-name/enter-name-school-name.tsx
   └ 성명·학교명 입력 → /interview-setup/config-check로 이동

5. /interview-setup/config-check
   └ src/app/interview-setup/config-check/page.tsx
   └ useInterviewConfig로 DB 설정 확인 (interviewScene=student, interviewUrl=/interview/custom/company9)
   └ /interview-setup/browser-check로 이동

6. /interview-setup/browser-check → /interview-setup/mic-check → /interview-setup/camera-check
   → /interview-setup/speaker-check → /interview-setup/select-interviewer

7. /interview-setup/select-interviewer
   └ src/components/contents/interview-setup/select-interviewer/select-interviewer.tsx
   └ 면접관 선택 → pushWithQuery(interviewURL) = pushWithQuery('/interview/custom/company9')

8. /interview/custom/company9
   └ src/app/interview/custom/[company]/page.tsx (SERVER COMPONENT)
   └ serviceType === 'entry'이므로 → /interview/custom/company9/check-job-state로 리다이렉트

9. /interview/custom/company9/check-job-state
   └ src/app/interview/custom/[company]/check-job-state/page.tsx
   └ CheckJobState 컴포넌트
   └ interviewLimit=2이므로 InterviewLimitConfirmationModal을 표시
   └ 사용자가 확인 → startInterview() → /interview/custom/company9/{sessionId}로 이동

10. /interview/custom/company9/{sessionId}  ← 면접 화면
    └ src/app/interview/custom/[company]/[sessionId]/page.tsx (CLIENT COMPONENT)
    └ useStt = searchParams.get('stt') === '1' = false (stt=1 없음)
    └ InterviewComponent = InterviewScreenV1VAD  ← 확정
    └ VTT hook: src/components/contents/interview-screen/v1/vad/hooks/use-voice-to-text.hook.ts
```

### 5.6 §4.6의 추정에 대한 최종 판정

§4.6의 추정 「company9는 `InterviewScreenV1VAD`를 사용한다」는 **맞다**.

다만 §4.6에서는 「`src/app/interview/custom/[company]/page.tsx` 경유」라고 적었다. 실제로는 그 전에:
- `src/app/interview/custom/[company]/page.tsx`가 `serviceType === 'entry'`이므로 check-job-state로 리다이렉트
- `CheckJobState`가 `interviewLimit` 확인 후 `/interview/custom/company9/{sessionId}`로 이동
- 거기에서 `InterviewScreenV1VAD`가 사용됨

라는 경로가 확정됐다.

사용되는 VTT hook은 **`src/components/contents/interview-screen/v1/vad/hooks/use-voice-to-text.hook.ts`**임이 확정.

### 5.7 불명점 (추가 확인이 필요한 사항)

#### 5.7.1 운영 환경 변수의 실제 값

- `NEXT_PUBLIC_SERVICE_TYPE` = `'entry'`로 추정하지만, `.env` 파일 접근이 거부돼 직접 확인 불가
- `NEXT_PUBLIC_ENTRY_URL`의 기본값 `/interview-setup/enter-name`에서 `interviewSetupRedirect`를 거쳐 `/interview-setup/enter-name-school-name`으로 리다이렉트하는 경로를 특정했지만, `NEXT_PUBLIC_ENTRY_URL`이 다른 값으로 설정돼 있으면 플로우의 시작점이 달라질 가능성이 있다

---

## 6. 운영 vtt-error 로그 집계 (2026-03-29 ~ 04-28, 최근 30일)

사용자 제공 데이터. `logAction('vtt-error', ...)`에서 나온 서버 측 액션 로그를 집계한 것. **N=4,050건**.

### 6.1 브라우저별 건수

| 브라우저 | 건수 | 비율 |
|---|---|---|
| Edge | **3,830** | **94.6%** |
| Chrome | 220 | 5.4% |

- OS는 전건 Windows 10/11, 디바이스는 전건 desktop
- **「Edge 고유의 문제」라는 § 3의 사실이 운영의 대규모 데이터로 뒷받침됐다**
- Chrome 5.4%는 환경 의존·회선 순간 단절 등 통상적인 변동으로 해석 가능

### 6.2 에러 종류

| error | 건수 |
|---|---|
| `network` | **4,038** (99.7%) |
| `audio-capture` | 12 (0.3%) |

→ vtt-error는 거의 전량이 `network` 때문. `audio-capture`는 마이크 획득 실패 계열로 이번 건과 성질이 다르다.

### 6.3 Edge 버전별

| 버전 | events | users | sessions | events/user |
|---|---|---|---|---|
| **147** | **2,852** | **133** | 672 | **21.4** |
| 146 | 758 | 78 | 137 | 9.7 |
| 144 | 200 | 1 | 6 | 200.0 (이상값) |
| 148 | 16 | 1 | 9 | 16.0 |
| 145 | 2 | 2 | 2 | 1.0 |
| 114 | 2 | 1 | 2 | 2.0 |

- **Edge 147에서는 사용자 1명당 21.4회** 발생 → 「재발의 밀도」가 146(9.7회)의 **약 2배**
- 144는 사용자 1명에게서 200회 발생한 극단적 이상값

### 6.4 일별 추이

- **~ 4/15**: 주로 Edge 146 (~130건/일)
- **4/16~**: Edge 147이 급증, **4/19–20이 피크 (682 → 1,113건/일)**
- 4/16 이후는 146이 거의 0으로

### 6.5 해석

- 「146에서 잘 안 일어난다」가 아니라, **Edge 자동 업데이트로 사용자 모수가 146 → 147로 옮겨 갔기** 때문에 로그상 146이 줄어든 것처럼 보일 뿐
- 다만 사용자 1명당 재발 횟수로는 147이 약 2배 짙음 → **Edge 147에서 동작이 바뀌었을 가능성은 별도 확인 필요** (Microsoft 측 ASR 엔드포인트 변경, SpeechRecognition 내부 구현 변경 등의 가능성)

### 6.6 편중 (참고)

- 건수 상위는 **company9의 특정 job_code(`company9-4b9e882c-...`)에 집중**
- company9가 Edge 사용자 비율이 높은 속성층을 안고 있거나, 대규모로 모집을 하고 있음이 시사됨

### 6.7 확정된 추가 사실 (§ 3 보강)

1. **Edge 고유 문제는 운영의 대규모 데이터로 확정** (94.6%)
2. **`network` 에러가 압도적으로 지배적** (99.7%) → 수정 방침은 network 에러 대책으로 좁힐 수 있음
3. **Edge 147에서 재발 빈도가 눈에 띄게 높음** (ev/user = 21.4) → 4/16 이후의 피크와 부합
4. **특정 기업·특정 job에의 집중**이 아니라 Edge 사용자 비율로 설명 가능


