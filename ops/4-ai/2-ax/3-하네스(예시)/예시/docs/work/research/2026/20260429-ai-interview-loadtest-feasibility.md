# AI 면접 부하 테스트 — 사전 정보 정리(Phase 0: 실현 가능성 확인)

> **이 문서의 목적**: app0-live-interview의 `loadtest-webrtc-lt` / `staging_loadtest`를 참고하여, app1의 AI 면접(Voice-to-Voice)에 대한 부하 테스트를 구성할 때의 **「재활용 가능성」**과 **「app1 고유의 차이·불확실성」**을 정리한다.
> **스코프**: 구현 계획이 아니라, 구현에 들어가기 전의 리뷰 자료.
> **다음 단계**: 이 문서의 리뷰 후 「구현 계획(Phase 1)」을 별도 문서로 작성한다.

---

## 1. 목적과 목표(재확인)

- **목적 1**: AI 면접 부하 테스트를 지속적으로 실시하여 병목(WebSocket / STT / LLM / TTS / DB)을 관측하고 부하 대책을 진행한다.
- **목적 2**: 부하 테스트 도구·인프라를 재사용 가능한 형태로 정비하여 이후의 테스트 운영 공수를 줄인다.
- **이 단계에서 정하고 싶은 것**: 참고 폴더의 구조를 app1의 AI 면접(사람 × AI의 voice-to-voice)에 그대로 재활용할 수 있는지 / app1 고유로 다시 짜야 하는 부분은 어디인지.

---

## 2. 참고 대상(app0-live-interview) 구성 요약

`../app0-live-interview/services/loadtest-webrtc-lt/` 및 `../app0-live-interview/infra/environments/staging_loadtest/`를 끝까지 읽고 정리.

### 2.1 아키텍처 전체 그림

| 레이어 | 채택 기술·구현 |
|---|---|
| 기동 방식 | Cloud Run Jobs(task_count로 수평 분할. JSON 하나에 방 300개를 쓰고, task_count=75이면 각 태스크가 방 4개를 담당하는 것을 상정) |
| 브라우저 자동 조작 | Playwright + Chromium(headless). Page Object Model(`services/web/e2e/pages/`)을 e2e 테스트와 공유 |
| 음성 주입 | Chromium 기동 인자 `--use-file-for-fake-audio-capture=<wav>` + `--use-fake-device-for-media-stream`(마이크 입력을 WAV 파일로 대체) |
| 음성 생성 | `services/interview-voice-gen/`에서 대본 YAML → VoiceVox → WAV 생성. `--split`으로 화자별 WAV 분할(무음 패딩으로 타임라인 정합) |
| 음성 배치 | `gs://load-test-webrtc-stg/live/audio/...`에 GCS 배치. 시나리오 JSON에서 `gs://` URI로 참조. 중복 다운로드는 배제 |
| 시나리오 정의 | `scenario.json`(Zod 스키마로 검증 → JSON Schema 자동 생성). `run_id` / `mode` (sequential / parallel) / `ramp_up` / `session.hold_sec` / `rooms[]` / `success_conditions` / `debug` 구조 |
| 관측 | console / pageerror / crash / WebRTC ICE 상태(`addInitScript`로 `RTCPeerConnection` 래핑) / Playwright trace zip / 스크린샷 → GCS 업로드 |
| 신뢰성 대책 | `getUserMedia` 영구 멈춤(150개 방 테스트에서 0.4% 발생)에 대한 워밍업 + BrowserContext 재생성 최대 3회 |

### 2.2 시나리오의 핵심 흐름(`runLiveFlow`)

참고 대상은 **「평가자 브라우저 N + 지원자 브라우저 M」**을 Playwright로 동시에 띄우고, Sora data channel 기반의 「라이브 면접」 흐름을 테스트 룸 하나 단위로 오케스트레이션한다:

```
phase:entering   → 전 페이지가 입장 폼 입력
phase:start-live → 평가자[0]이 「라이브 시작」, 평가자[1..N-1]은 자동 참가
phase:admit      → 지원자별로 requestJoin → 평가자[0]이 허가 → playing
phase:hold       → hold_sec초간 통화 유지(fake audio로 대화하고 있는 셈)
phase:leave      → 전원이 개별 퇴장 → finished
```

### 2.3 인프라(`staging_loadtest`)

| 리소스 | 용도 |
|---|---|
| `module.job_webrtc_lt`(`job-webrtc-lt` 모듈) | Cloud Run Job(최대 8vCPU/16Gi, timeout 10800s), `task_count` / `parallelism`으로 수평 분산 |
| Direct VPC + Cloud NAT(고정 외부 IP × N) | Cloud Run Job의 출구 IP를 고정하여, 검증 대상 쪽의 접근 제어와 NAT 포트 고갈 대책에 대응 |
| `gs://load-test-webrtc-{env}` 버킷 | 시나리오 JSON / 음성 WAV / 에러 로그의 집약처 |
| Cloud Build 트리거 | `live_staging_loadtest` 브랜치 Push로 빌드 → Artifact Registry → Cloud Run Job 갱신 |
| `module.alloydb_loadtest_workers`(참고로 함께 배치) | DB 단독 부하 생성용 GCE MIG(이번 건과는 독립적이지만, 설계 사상상 함께 있다는 사실은 파악) |

### 2.4 관측값 기반 sizing 메모(참고)

- 방 1개 단독 = 2vCPU/2Gi에서 메모리 31% / CPU 46%
- 방 30개 = 2vCPU/2Gi에서 OOM
- 방 100개(동시 접속 400) = 8vCPU/16Gi에서 태스크 1개당 약 4개 방이 상한 → `task_count=25`

---

## 3. app1 AI 면접의 구성 요약(부하 테스트 대상)

### 3.1 아키텍처 전체 그림(참고 대상과의 비교)

| 관점 | 참고 대상 (app0 live) | app1 AI 면접 |
|---|---|---|
| 접속 모델 | 사람(평가자) ↔ 사람(지원자)의 WebRTC(Sora 경유) | 사람(지원자) ↔ AI(백엔드). RTCPeerConnection은 사용하지 않음 |
| 테스트 룸 하나의 참가자 수 | 평가자 N명 + 지원자 M명(최대 9명 규모) | 지원자 1명뿐 |
| 주요 통신 | WebRTC SFU(미디어) + Sora data channel(제어) | **WebSocket**(음성 업로드 + 인식 결과 다운로드) + **REST**(TTS / 세션 조작) |
| 음성 입력 | `getUserMedia()` → WebRTC로 상대 참가자에게 | `getUserMedia()` → `MediaRecorder('audio/webm;codecs=opus')` → WebSocket으로 백엔드에 |
| 음성 출력 | 상대 참가자의 WebRTC 음성 트랙 | 백엔드 REST `synthesizeSpeech*`의 응답 음성을 `<audio>`로 재생 |
| 전사 | (대상 외) | 백엔드 쪽에서 Cloud Speech / Chirp에 의한 스트리밍 인식 |
| 발화 구간 검출 | (대상 외) | 클라이언트 쪽 `@ricky0123/vad-web`(silero ONNX) 또는 `webkitSpeechRecognition` 경유 |
| 3D 표시 | 없음 | `@pixiv/three-vrm` + Three.js로 VRM 아바타 렌더링(립싱크·끄덕임 등) |

### 3.2 주요 화면 구성(부하 테스트에서 거쳐야 할 경로)

- 입구(Setup 경로, 화면 전환을 거쳐야 함)
  - `/interview-setup/{enter-name | enter-name-with-applicant-id | ...}`(여러 변형 있음)
  - `/interview-setup/browser-check → camera-check → mic-check → speaker-check → select-interviewer`
- 면접 화면 본체(v1/v2/v3과 STT/VAD의 매트릭스로 다수)
  - `src/app/interview/trial/[sessionId]`
  - `src/app/interview/trial-applicant/[sessionId]`
  - `src/app/interview/trial-career/[sessionId]`
  - `src/app/interview/focused/[type]/[sessionId]`
  - `src/app/interview/custom/[company]/[sessionId]`
  - `src/app/v2/interview/...` / `src/app/v3/interview/...`(프롬프트 세대 차이)
  - `src/app/(service1)/try/interview/self-pr/[sessionId]`(트라이얼 경로)
- 내용물은 `src/components/contents/interview-screen/{v1,v2}/{stt,vad,ap,mobile,mobile-ap}`의 조합.

### 3.3 인증·세션의 경계

- `src/middleware.ts`: `csrfGuard` → `saveQueryParams` → `saveAtsQueryParams` → `mobileInterviewRedirect` → `authGuard` → `mobileRedirect` → `interviewSetupRedirect`의 연쇄.
- 일반 경로는 NextAuth + Cognito.
- `/try/...` 경로는 **트라이얼 익명 ID**(`/api/trial/anonymous-id`)로 Cookie 기반으로 동작하므로, **Cognito 인증 없이 면접 화면에 도달할 수 있을 가능성이 높다**(`isPublicPage`에 포함됨).
- 면접 대상 `sessionId`는 사전에 DB(`InterviewSession`)에 존재해야 한다.

### 3.4 STT/VAD의 두 계통

| 계통 | 위치 | 동작 |
|---|---|---|
| STT 계 | `interview-screen/{v1,v2}/stt/use-speech-to-text.hook.ts` | 클라이언트는 `MediaRecorder`로 chunk를 WebSocket(`/ws/speech_recognition/stream`)에 스트림 전송하고, 서버에서 인식 결과를 JSON으로 수신 |
| VAD 계 | `interview-screen/{v1,v2}/vad/use-voice-to-text.hook.ts` 외 | `webkitSpeechRecognition`(Web Speech API)을 쓰는 계통과, `@ricky0123/vad-web`(silero ONNX)으로 클라이언트 쪽 VAD를 하는 계통이 혼재 |
| mic-check | `interview-setup/mic-check/mic-check.tsx` | `webkitSpeechRecognition`을 기동하여 API 지원 여부를 판정함(`recognition.start()`) |

---

## 4. 「Voice-to-Voice 방식의 AI 면접을 참고 폴더의 구조로 부하 테스트할 수 있는가?」의 판정

### 4.1 결론(잠정)

**틀은 대부분 재활용할 수 있다. 다만 「라이브 면접 고유의 흐름(평가자와 지원자의 동시 조작·peer to peer 확립)」은 app1에는 불필요하며, 대신 「지원자 단독 × 꼼꼼한 사전 단계 × 백엔드 WebSocket 기동」을 다시 조립해야 한다.**

### 4.2 재활용할 수 있는 부분(=재작성 불필요 또는 거의 그대로)

- **Cloud Run Jobs + task 분할의 틀**(`scenario.rooms`를 `CLOUD_RUN_TASK_INDEX/COUNT`로 분할).
- **시나리오 JSON / Zod 스키마 / JSON Schema 자동 생성** 구조. `run_id` / `ramp_up` / `session.hold_sec` / `success_conditions` / `debug` 등은 그대로 전용할 수 있다.
- **GCS를 경유한 WAV 배치와 중복 제거 다운로드**(`audio.ts`).
- **Chromium fake audio 주입**(`--use-file-for-fake-audio-capture`). `@e2e-helpers/browser-args`의 구성은 재활용할 수 있다.
- **디버그 로그(screenshot / trace / GCS 업로드) 구조**.
- **인프라(`infra/modules/job-webrtc-lt`)**: Cloud Run Job, Direct VPC, Cloud NAT 고정 IP, 전용 Storage Bucket, Cloud Build 트리거. 리소스 정의는 거의 동일해도 된다(타깃 URL과 Bucket 이름·SA 이름이 바뀌는 정도).
- **음성 생성 도구**(`interview-voice-gen`): 지원자 1명분의 대본만 준비하면, `--split` 모드로 `candidate.wav`를 생성해 쓸 수 있다.

### 4.3 app1용으로 **다시 만들어야** 하는 부분

1. **시나리오 참가자 모델의 단순화**
   - 참고 대상: `company_users` + `candidate_users`(N+M) / `company_url` + `candidate_url`.
   - app1: 지원자 1명뿐. `rooms[]`는 실질적으로 「면접 세션 1건」이 된다. `session_id` 또는 `entry_url`, `audio_file`을 갖는 정도의 구조.
2. **`runLiveFlow`의 교체**
   - 참고 대상의 entering / start-live / admit / leave 단계는 app1에는 존재하지 않는다.
   - 대신 app1용 `runAiInterviewFlow()`를 신설:
     - 로그인 또는 트라이얼 익명 ID를 경유해 setup 페이지로
     - browser-check / camera-check / mic-check / speaker-check / select-interviewer / enter-name의 각 단계를 통과
     - 면접 화면에 도달 → AI 쪽의 첫 발화가 시작됨 → fake audio로 지원자 발화를 발생
     - `hold_sec` 유지 → 종료 모달 또는 자동 종료 → finished
3. **Page Object(pages/) 신설**
   - 참고 대상은 `EnteringCompanyPage` / `EnteringCandidatePage` / `PlayingCompanyPage` 등을 갖는다.
   - app1용은 `InterviewSetupCameraCheckPage` / `MicCheckPage` / `SpeakerCheckPage` / `SelectInterviewerPage` / `EnterNamePage` / `InterviewScreenPage` 등을 신설해야 한다.
4. **테스트 세션 준비**
   - 참고 대상은 room_code / access_token을 미리 발급(외부 운용)하여 URL에 삽입한다.
   - app1은 `InterviewSession`의 `sessionId`를 사전에 DB에 시드해야 한다. `/try/...` 경로라면 익명으로 session을 생성하는 API를 호출해 얻는 등, **전처리(preflight) 설계가 필요**.
5. **관측 방식 교체**
   - 참고 대상의 WebRTC ICE 감시(`RTCPeerConnection` 래핑)는 app1에서는 동작하지 않는다(사용하지 않음).
   - 대신 **WebSocket 감시**(`window.WebSocket`을 래핑해 접속 상태 / 메시지 크기 / 종료 코드를 로그 출력)와 **MediaRecorder 상태 감시**를 `addInitScript`로 주입한다.
6. **관측할 성공 조건**
   - 참고 대상: 「entering → playing → finished 전환 완주」가 성공.
   - app1: 「면접 화면에 도달」「VH의 첫 발화 재생 시작」「N회의 턴 교대」「`/api/v1/synthesize_speech`의 HTTP 200 연속」「WebSocket OPEN→정상 close」 중 어느 것을 Pass 조건으로 할지 설계 필요.

### 4.4 검증이 필요한 불확실성(=구현 전에 스파이크해야 할 항목)

| # | 검증 항목 | 리스크 내용 | 검증 방법(안) |
|---|---|---|---|
| A | Chromium fake audio + `MediaRecorder('audio/webm;codecs=opus')`의 출력을 백엔드의 Speech 스트리밍이 올바르게 인식할 수 있는가 | 사양상으로는 동작해야 하지만, 코덱·샘플레이트(hook에서는 `sample_rate: 48000`을 보냄)와 WAV의 샘플링(VoiceVox는 16kHz mono)에서 불일치가 생기면 인식 정확도가 크게 떨어져 턴 교대가 진행되지 않을 가능성 | 로컬 Playwright에서 `--use-file-for-fake-audio-capture`를 활성화해 `/interview/trial-applicant/...`를 기동. WebSocket의 `recognition_result`가 안정적으로 도착하는지를 먼저 확인하는 소규모 검증 |
| B | 클라이언트 쪽 VAD(`@ricky0123/vad-web` silero ONNX)가 fake audio에서 발화 구간을 검출할 수 있는가 | ONNX 추론은 CPU 부담이 큰 편. fake audio가 반복 재생(파일 끝→처음)되는 순간에 무음 구간이 생기지 않으면, VAD가 내려가지 않아 onSpeechEnd가 발화하지 않을 가능성 | 위와 같은 검증에서 `interview-screen/v2/vad` 계통을 선택해 동작 확인 |
| C | `mic-check` 화면의 `webkitSpeechRecognition`이 헤드리스 Chromium에서 동작하는가 | Web Speech API의 인식 본체는 Google 서버에 의존하며, Chromium 헤드리스에서는 자주 실패한다. `isSpeechApiSupported=false` 분기로 다음으로 넘어갈 수 있다면 문제없지만, 멈추는 경우에는 해당 화면을 건너뛰는 경로(쿼리로 넘기는 등)를 검토 | mic-check 화면을 Playwright로 거쳐 통과하는지 확인 |
| D | VRM 렌더링(Three.js)의 부하 | Cloud Run Job 상의 Chromium은 소프트웨어 렌더링이 되어 브라우저 1개당 CPU 소비가 클 가능성. 참고 대상보다 동시 방 수의 상한이 낮아진다 | 브라우저 1개당 CPU/메모리를 실측. 필요하면 **부하 테스트 때만 VH 렌더링을 억제**하기 위한 쿼리 파라미터/ENV를 app1 쪽에 추가하는 소규모 수정을 검토 |
| E | 테스트 세션 ID의 공급 방법 | 대량의 `sessionId`가 필요. Cognito를 경유한 로그인을 N개분 만드는 것은 현실적이지 않음 | `/try/...` 경유의 익명 흐름으로 매번 anonymous-id를 만들어 session을 생성하는 설계를 채택할지, 시드 SQL로 대량의 session을 사전 투입할지 방침 결정 |
| F | 백엔드 쪽의 테스트용 환경 | dev / staging 중 어느 쪽에 부하를 걸지. 운영에 영향을 주지 않는 경로 확인 | 기존 운용과 상의 필요. 적어도 당분간은 **app2-dev 환경**(`api-app2-development-...`) 수준을 전제로 진행하는 것을 상정 |

---

## 5. 채택 방침 초안(리뷰 대상)

> 이 부분은 리뷰 후에 결정하고 싶은 부분. 현시점의 잠정안을 제시한다.

### 5.1 배치 위치

- **프런트 쪽(부하 테스트 도구 본체)**:
  - 안 A: `services/loadtest-ai-interview/`(가칭)로 app1-frontend 리포지토리 바로 아래에 신설.
  - 안 B: app0-live-interview 쪽의 `services/loadtest-webrtc-lt/` 옆에 `loadtest-ai-interview/`로 병치(공통 기반을 공유하기 쉬움).
  - **당분간의 권장**: 안 A. 테스트 대상이 app1인 이상, E2E 헬퍼·Page Object를 app1 리포지토리에서 공유할 수 있는 편이 향후 유지보수 비용이 적다.
- **인프라 쪽**:
  - `infra/environments/staging_loadtest/`(app1 쪽에 신설) + `infra/modules/job-ai-interview-lt/`(가칭).
  - 참고 대상의 `job-webrtc-lt` 모듈을 app1 리포지토리에 복사해 바꿔 쓰는 방식이 빠르다.
- **음성 파일**:
  - `interview-voice-gen`에 해당하는 것을 app1 쪽에 둘지, app0 쪽을 재활용할지 검토 필요. 지원자 1명분의 WAV 생성만으로 충분하므로, **당분간은 app0 쪽 도구를 재사용하고 GCS는 app1 쪽 Bucket(예: `gs://load-test-ai-interview-{env}`)에 배치**하는 방침으로 충분하다고 본다.

### 5.2 단계적 접근(「우선 작게 움직인다」 전제)

1. **Phase 0(이 문서)**: 본 자료의 리뷰.
2. **Phase 1: 구현 계획 문서 작성**. 시나리오 JSON 정의 / Page Object 목록 / `runAiInterviewFlow`의 단계 설계 / Cloud Run Jobs의 sizing 가정 / 검증 항목 A~F의 확인 계획을 포함한다.
3. **Phase 2: 로컬 Playwright에서 브라우저 1개 단독 동작 검증**(검증 A·B·C·D를 소화).
4. **Phase 3: Cloud Run Job 1 태스크(소수 방)의 스테이징 기동 검증**.
5. **Phase 4: 수평 스케일 검증**(참고 대상의 지견을 바탕으로 sizing).
6. **Phase 5: 상시 운용화**(CI/CD·관측 대시보드·문서 정비).

### 5.3 당분간 하지 않는 방침(=스코프 외)

- AI 면접 이외의 부하 테스트(feedback-report 대량 취득, API 단독 부하 등)는 이 문서의 대상 외.
- 운영 환경에 대한 부하 테스트는 당분간 실시하지 않는다.

---

## 6. 리뷰해 주었으면 하는 포인트(=사용자 판단이 필요한 항목)

1. **아키텍처 이해의 타당성**: 「app1 AI 면접 = 지원자 브라우저 단독 × 백엔드 WebSocket / REST」라는 정리에 어긋남은 없는가.
2. **부하 테스트 도구의 배치 위치**: app1 리포지토리 쪽(`services/loadtest-ai-interview/`)으로 괜찮은가. app0 쪽 리포지토리에 두어야 할 사정이 따로 있는가.
3. **테스트 대상 환경**: app2-dev 등 개발 환경을 전제로 진행해도 되는가. 전용 부하 테스트 환경을 따로 만들어야 하는가.
4. **검증 단계의 순서**: Phase 2(로컬 단독 동작 검증)를 최우선으로 처리하는 방침으로 괜찮은가.
5. **VH 렌더링 억제 옵션**: 부하 테스트 때만 VRM 렌더링을 멈추기 위한 쿼리/ENV를 app1 본체에 소규모 수정으로 넣어도 되는가(받아들일 수 없는 경우, Cloud Run Job의 리소스 견적을 크게 잡아야 한다).
6. **테스트 세션 ID 공급 방침**: 트라이얼 익명 경로(`/try/interview/...`)를 채택해 그때마다 session을 생성할지, 시드 SQL로 대량 투입할지, 어느 방향이 바람직한가.
7. **대상 화면의 스코프**: v1/v2/v3 × STT/VAD × ap/mobile/mobile-ap × 트라이얼/일반의 매트릭스 중 어디를 우선해서 테스트할지. 처음에는 **「v3 trial(지원자 시나리오)의 VAD 경로」** 정도를 하나만 통과시키는 것이 작게 시작하기 쉽다고 생각한다.

---

## 7. 부록: 근거 파일

| 구분 | 파일 | 역할 |
|---|---|---|
| 참고 프런트 | `../app0-live-interview/services/loadtest-webrtc-lt/README.md` | 도구의 전체 사양·운용 절차 |
| 참고 프런트 | `../app0-live-interview/services/loadtest-webrtc-lt/src/{run_scenario,room_runner,audio,types}.ts` | Cloud Run Job 실행·방 단위 제어·GCS 음성 DL·Zod 스키마 |
| 참고 프런트 | `../app0-live-interview/services/web/e2e/helpers/{live-flow,browser-args}.ts` | 단계 구동의 N+M 흐름 구현, Chromium 인자 |
| 참고 음성 생성 | `../app0-live-interview/services/interview-voice-gen/README.md` | 대본 YAML → VoiceVox → WAV 생성·화자 분리 |
| 참고 인프라 | `../app0-live-interview/infra/environments/staging_loadtest/main.tf` | Cloud Run Job + Bucket + Cloud Build + AlloyDB GCE MIG |
| 참고 인프라 | `../app0-live-interview/infra/modules/job-webrtc-lt/main.tf` | Cloud Run Job + Direct VPC + Cloud NAT 고정 IP |
| app1 쪽 | `src/middleware.ts` / `src/middleware/auth-guard.ts` | 인증·트라이얼 경로의 경계 |
| app1 쪽 | `src/components/contents/interview-screen/{v1,v2}/stt/hooks/use-speech-to-text.hook.ts` | WebSocket(`/ws/speech_recognition/stream`) 스트리밍 |
| app1 쪽 | `src/components/contents/interview-screen/v2/vad/hooks/use-voice-to-text.hook.ts` | webkitSpeechRecognition / VAD 계 |
| app1 쪽 | `src/app/providers/media-stream-provider.tsx` | `getUserMedia`의 위치 |
| app1 쪽 | `src/components/contents/interview-setup/mic-check/mic-check.tsx` | `webkitSpeechRecognition`을 사용하는 API 지원 판정 |
| app1 쪽 | `src/components/contents/interview-screen/README.md` | 턴 상태 전이(VAD 하강~TTS 재생) |

---

> **다음 액션(리뷰 후)**: 위의 「6. 리뷰해 주었으면 하는 포인트」에 대한 답변을 반영한 뒤, `20260429-ai-interview-loadtest-implementation-plan.md`로 구현 계획을 작성한다. **이 문서에 대한 피드백이 없는 동안에는 구현에 착수하지 않는다.**
