# 버그 ① stt_ver=v2: 면접 시작 시 첫 수가 무음이 된다

상위 문서: [`20260612-stt-v2-speech-failure.md`](./20260612-stt-v2-speech-failure.md)(환경·재현 URL·관련 PR 등 공통 사실은 그쪽에 기록)

- **증상**: 면접 시작 시 첫 VH 발화(greeting)가 무음이 된다
- **환경**: production / company8(상세는 상위 문서 참조)
- **불명(확인 필요)**: 무음 지속 시간 / 자동 회복 여부 / 매번 재현되는지 / 음성만 무음인지(자막·말풍선 등의 표시는 나오는지)

---

## 1. 조사 범위

- `stt_ver=v2`(및 `stt=1`) 지정 시의 화면 라우팅(어느 interview screen 구현으로 들어가는가)
- 면접 시작 시퀀스~첫 VH 발화(greeting)의 획득·재생 경로(고정 음성 / TTS / WebSocket 중 어느 것인가)
- 재생 쪽(`SoundOnlyViewer` / VRM viewer)의 라이프사이클과 무음이 될 수 있는 분기
- v1 경로와의 차분(v1에서는 첫 무음이 보고되지 않았다는 전제로 비교)

## 2. 이미 알려진 관련 사실

- PR #4182(미머지)에 `SoundOnlyViewer`의 「`isVHSpeaking`이 false가 되면 재생 중인 음성을 정지한다」 변경이 들어 있다. 첫 재생 부근에 이미 문제의식이 있었을 가능성을 시사
- 버그 ②(is_final 복수 발화 → USER_INTERRUPTS)가 면접 서두에서 발생하면 greeting 재생이 즉시 취소되어 「무음처럼 보일」 가능성도 있다(버그 ②와의 관련 여부는 이번 조사에서 원인 구분한다)

## 3. 코드 경로 특정(사전 조사)

### 3.1 쿼리 파라미터 해석과 라우팅

**`stt_ver=v2` + `stt=1`의 해석**

- `/Users/dev1/work/app1-frontend-3/src/types/stt-version.ts:53`의 `resolveSttVersion()`이 `sttVer='v2'`를 받아 `'v2'`를 반환(`stt=1`은 `stt_ver`가 우선하므로 무시)
- `stt_ver`와 `stt`는 미들웨어의 `saveQueryParams`에 등록되어 있지 않아 Cookie에 저장되지 않는다. 각 page 컴포넌트가 `searchParams`에서 직접 `readSttVersionFromClientSearchParams()` / `readSttVersionFromServerSearchParams()`를 호출

**company8의 라우팅 경로**

1. 재현 URL은 `/company-report/275a4458-...`이지만 이는 리포트 열람 페이지(`CompanyReport` 컴포넌트)이지 면접 실시 화면이 아니다. 실제 면접에는 `prisma/seeds/production/company-job-data.ts:1659`에 설정된 `interviewUrl: '/interview/custom/company8'`이 쓰인다
2. `interviewSetupRedirect` 미들웨어(`src/middleware/interview-setup-redirect.ts:19`)가 진입점에서 job의 `interviewSetupUrl`을 확인하고, 설정이 있으면 리다이렉트한다
3. 면접 본체의 라우트는 `/interview/custom/[company]/[sessionId]` → `src/app/interview/custom/[company]/[sessionId]/page.tsx`
4. 해당 page(`:18`)에서 `readSttVersionFromClientSearchParams(searchParams)`를 호출해 `sttVersion='v2'`를 얻는다
5. `sttVersion !== null` 판정(`:38`)이 true가 되어 `InterviewScreenV1STT` 컴포넌트를 선택한다(`InterviewScreenV1VAD`는 선택되지 않음)

**사용되는 interview screen 구현**

- `src/components/contents/interview-screen/v1/stt/interview-screen.tsx`의 `InterviewScreenV2`(export 이름에 주의: export 이름은 `InterviewScreenV2`지만 `v1/stt/` 아래에 둔 구현)
- 이 화면이 `stt_ver=v1`에서도 `stt_ver=v2`에서도 공통으로 쓰인다(v2 전용 화면 구현은 없음)
- `sttVersion` prop으로 `'v2'`가 전달되고, 뒤에서 설명하는 `useSpeechToText`로 이어진다

---

### 3.2 면접 시작 → 첫 VH 발화(greeting)의 시퀀스

#### 트리거 조건

1. `StartRecordingModal`에서 녹화 시작(`startRecording()` + `startUserVideoRecording()`)이 호출된다
2. `isRecording`과 `isUserVideoRecording`이 모두 `true`가 되면 `useEffect`(`interview-screen.tsx:313-317`)가 발화해 `isFinishedInitialSettingsRef.current = true`로 설정된다
3. `VirtualHumanViewer` 내부의 `useEffect`(`engine1-viewer.tsx:260-350`)가 `isFinishedInitialSettingsRef.current`를 의존 배열에 갖고 있어, `true`가 되면 `execInitialSettings()`를 비동기 실행한다

#### greeting의 획득처

- `initialInterviewHistory`가 `undefined`이거나 `messages.length <= 1`인 경우(최초 면접)에는 고정 GREETING_REQUEST를 사용
- `GREETING_REQUEST.audio`의 type은 `ttsVersion`으로 분기(`engine1-viewer.tsx:129-134`):
  - `ttsVersion === 'v2-streaming'` → `{ type: 'streaming' }`
  - `ttsVersion === 'v2'` → `{ type: 'generated' }`(실시간 TTS 합성)
  - 그 외(기본값 `'v1'`) → `{ type: 'prerecorded', urls: GREETING_AUDIO_URLS }`(`public/audios/`의 고정 음성)
- company8의 URL에는 `tts_ver` 파라미터가 없고 `ttsVersion`의 기본값은 `'v1'`(`interview-screen.tsx:114`의 기본 인수 · `page.tsx:21`). 따라서 **greeting은 `public/audios/`의 prerecorded 고정 음성을 사용한다**
- `execInitialSettings()`의 `initialInterviewHistory`가 비어 있는 최초 경로(`engine1-viewer.tsx:300-331`)에서는 greeting 전에 `getDialogueRequest()`(`:301-311`, `await` 없는 부수 효과 호출)로 세션 시작 요청을 보낸 뒤 `addRequestToQueue(request)`(`:331`)로 큐에 쌓는다

#### greeting의 재생 경로

1. `addRequestToQueue` → `useDialogueRequestQueue` → `useQueueMonitoring`의 50ms 폴링 루프
2. `monitorQueue`가 `handleVrmAnimation(nextRequest)`를 호출
3. `handleVrmAnimation`(`engine1-viewer.tsx:156`)은 다음 guard를 확인:
   - `isHumanSpeakingRef?.current`가 true면 `return false`
   - `isWatingTimeRef?.current && !isNodOnly`면 `return false`
   - `getCurrentState() === 'VH_SPEAKING'`이면 `return false`
4. guard를 통과하면 `transition('VH_START_SPEAKING')`을 호출하고 `setAnimationRequest(request)`로 state를 갱신
5. `animationRequest` state가 변하면 `VrmViewer`(`vrm-viewer.tsx:44-54`) 또는 `SoundOnlyViewer`(`sound-only-viewer.tsx:84-185`)의 `useEffect`가 발화
6. `SoundOnlyViewer`는 `prerecorded` 타입이면 `fetchAudioBuffers(audioRequest)`(`:138`)로 `public/audios/`에서 음성 버퍼를 가져와 `playAudioBuffers()`(`:151`)로 Web Audio API를 통해 재생
7. 재생 종료 시 `onEnded` 콜백(`engine1-viewer.tsx:314-317`)에서 `isStartRef.current = true`와 `transition('VH_STOPS_SPEAKING')`을 실행

---

### 3.3 무음이 될 수 있는 분기

다음은 「원인」을 단정하는 것이 아니라, 이 경로상에서 무음이 될 수 있는 코드상의 분기를 열거한 것이다.

#### 분기 A: `execInitialSettings`의 guard 조건이 성립하지 않는다

`engine1-viewer.tsx:261-263`:
```
if (!isFinishedInitialSettingsRef.current) return;
if (isStartRef.current) return;
if (isInitialRequestSentRef.current) return;
```
- `isFinishedInitialSettingsRef.current`가 `true`가 되기 전에 VirtualHumanViewer가 다시 마운트된 경우, 또는 useEffect의 의존 배열(`:336`)에 `isFinishedInitialSettingsRef.current`가 들어 있어 값이 바뀐 뒤에도 이미 `isInitialRequestSentRef.current = true`가 설정되어 있으면 `execInitialSettings`가 다시 실행되지 않는다

#### 분기 B: `handleVrmAnimation`의 `getCurrentState() === 'VH_SPEAKING'` guard

`engine1-viewer.tsx:166`:
- 큐 폴링 시점에 state가 이미 `VH_SPEAKING`이면 greeting 요청은 매번 `return false`로 튕겨 큐에 남은 채 재생되지 않는다
- 초기 상태는 `IDLE`이어야 하지만, 어떤 이유로 면접 시작 전에 `VH_SPEAKING`이 되어 있으면 영구 블록이 된다

#### 분기 C: `SoundOnlyViewer`의 `request`가 `undefined`에서 `request`로 바뀌는 타이밍

`sound-only-viewer.tsx:84-87`:
```
useEffect(() => {
  if (!request) return;
  ...
  const playAudio = async () => { ...
```
- `SoundOnlyViewer`에는 `isInitialized` 가드가 없다. `request`가 바뀌면 즉시 `playAudio()`가 호출된다(`audioContext`가 `null`이면 내부에서 조기 return할 뿐이라 외부에서 감지할 수 없음)
- 반면 `VrmViewer`는 `useEffect`의 조건 `if (isInitialized)` 안에서만 `setRequest`를 호출한다(`vrm-viewer.tsx:48-54`). `isInitialized = false` 상태에서 `request`가 도착하면 무시된다
- company8은 `isSoundOnly=false`이고 `vrmModelUrl`이 있으면 `VrmViewer`가, `isSoundOnly=true`면 `SoundOnlyViewer`가 쓰인다(`engine1-viewer.tsx:391-396`). company8의 일반 사용자가 어느 쪽을 쓰는지는 Redis의 `isSoundOnly` 플래그에 달려 있다(`interview-screen.tsx:225-233`)

#### 분기 D: 버그 ②와의 교차점(v2의 is_final이 greeting 재생 중에 발화)

`useSpeechToText`의 초기화 시퀀스(`use-speech-to-text.hook.ts:747-751`):
```typescript
useEffect(() => {
  (async () => {
    await initializeSpeechRecognition();
    stopVoiceToText();
  })();
```
- 마운트 시 `initializeSpeechRecognition` → WebSocket 연결 → `"Recognition started"` 수신 후 MediaRecorder가 `start(100)`된다(`:360-366`). 그 직후 `stopVoiceToText()`가 호출되지만, `:714-737`의 처리는 `isProcessingRef.current = false`·MediaRecorder 정지·`stop` 메시지 전송이며 WebSocket은 끊지 않는다
- `stopVoiceToText()`가 호출되기 전의 아주 짧은 시간(WebSocket open → Recognition started 수신 → MediaRecorder start(100) 사이)에 백엔드가 어떤 노이즈를 `is_final=true`로 반환하면 `onSpeechEnd?.()`가 호출된다
- `onSpeechEnd?.()`는 `onSpeechEndCallback`(`interview-screen.tsx:389`)에 대응하지만, 면접 시작 전(`isStartRef.current = false`)이므로 `:390`의 guard `if (!isStartRef.current) return;`에서 튕긴다. → **이 시나리오는 첫 무음과 직접 관련이 없다**

#### 분기 E: v2의 is_final이 greeting 재생 전(VH_PROCESSING 상태)에 발화

- `useSpeechToText`는 `startVoiceToText()`가 호출된 뒤에 음성 인식을 시작한다. greeting 재생 전에는 `startVoiceToText()`가 호출되지 않는다(`VH_STOPS_SPEAKING` 콜백에서 처음 호출됨: `interview-screen.tsx:569`)
- 다만 앞서 말한 초기화 시퀀스에서 WebSocket이 연결·유지된 상태로 `recognizerReadyRef.current = false`가 된다. `stopVoiceToText()`가 보내는 `stop` 메시지(`:729`)로 백엔드가 인식을 정지하므로, 백엔드가 무음 데이터를 받는 일은 보통 없다

#### 분기 F: `synthesizeAudioBuffer`가 null을 반환한 경우(ttsVersion='v2'인 경우만)

`engine1-viewer.tsx:325-328`:
```
const synthesizedBuffer = await synthesizeAudioBuffer(request);
if (synthesizedBuffer === null) {
  throw new Error('Failed to synthesize greeting audio');
}
```
- company8은 `ttsVersion='v1'`이므로 prerecorded 경로를 쓴다. 따라서 분기 F는 company8에서는 발생하지 않는다

#### 분기 G: `fetchAudioBuffers`에서 네트워크 에러 or 빈 배열

`sound-only-viewer.tsx:136-154`:
```typescript
audioBuffers = await fetchAudioBuffers(audioRequest);
...
if (audioBuffers.length > 0) {
  playAudioBuffers(audioBuffers, onEnded);
} else {
  onEnded?.();
}
```
주의: `use-audio-buffer-fetcher.hook.ts:52-54`의 `fetchAudioBuffers`는 빈 배열을 반환하지 않고 `throw err`한다(에러 시에는 catch 블록 경유). `urls`가 비어 있는 경우에만 빈 배열을 반환한다(`:24-26`). `GREETING_AUDIO_URLS`가 비어 있지 않는 한 빈 배열 경로는 보통 발생하지 않는다

- 네트워크 에러 시: `fetchAudioBuffers`가 throw → `sound-only-viewer.tsx:155-159`의 catch 블록이 받아 `onEnded?.()`를 호출한다. 이로써 `isStartRef.current = true`와 `transition('VH_STOPS_SPEAKING')`이 호출된다 = 면접은 시작되지만 **greeting 음성은 재생되지 않는다**(자막·말풍선은 나올 수 있음)
- `playAudioBuffers` 맨 앞의 guard(`:28-30`): `audioContext`가 null이면 `onEnded?.()`를 즉시 호출 → 마찬가지로 무음으로 면접 시작

#### 분기 H: `execInitialSettings`에 try/catch가 없어 예외가 묻힌다

`engine1-viewer.tsx:266-333`(`execInitialSettings` 함수):
- 이 함수에는 try/catch가 없다(`execVirtualHumanResponse`(`:198-243`)에는 try/catch가 있지만 `execInitialSettings`에는 없음)
- `:301`의 `getDialogueRequest(...)` 호출(세션 시작 API)은 `await` 없이 호출되며 반환값도 쓰지 않는다. 이 백그라운드 호출이 예외를 던져도 처리는 계속된다(처리되지 않은 Promise rejection이 됨)
- 만약 `:312-331`의 greeting 요청 구성 전후에 예외가 발생하면 `addRequestToQueue`가 호출되지 않아 greeting은 재생되지 않는데, `isInitialRequestSentRef.current = true`는 이미 `:267`에서 설정되어 있어 재시도도 이루어지지 않는다

#### 분기 I: `SoundOnlyViewer`의 `isVHSpeaking`은 현재 구현에서 미사용

`sound-only-viewer.tsx:14`에 `isVHSpeaking: boolean`이라는 Props 정의는 있지만, 컴포넌트 본체(`:18-194`)의 인수에서 `isVHSpeaking`을 구조 분해하지 않는다(`React.memo(({ request }) => {`뿐). PR #4182에서 예정했던 「`isVHSpeaking`이 false가 되면 재생 중인 음성을 정지한다」 변경은 main에 머지되지 않았다. 따라서 현재는 `isVHSpeaking`의 변화로 음성이 멈추는 일은 없다

---

### 3.4 v1 경로와의 차분

| 비교 항목 | v1 (`stt_ver=v1` 또는 미지정) | v2 (`stt_ver=v2`) |
|---|---|---|
| 사용하는 interview screen | `InterviewScreenV1STT`(동일) | `InterviewScreenV1STT`(동일) |
| greeting의 음성 타입 | prerecorded(`ttsVersion='v1'`) | prerecorded(같음: `ttsVersion`은 `stt_ver`와 독립) |
| WebSocket 경로 | `/ws/speech_recognition/stream` | `/v2/ws/speech_recognition/stream` |
| 백엔드 구현 | `StreamingSpeechRecognizer`(v1 API) | `StreamingSpeechRecognizerV2`(Chirp 3) |
| is_final의 특성 | 1 발화 = 1회 | 1 발화 = 여러 번(누적 추가형) |
| 면접 시작 전의 WebSocket 동작 | 위와 같음 | 위와 같음(차분 없음) |

greeting 자체의 획득·재생 경로는 `stt_ver` 값에 의존하지 않고 `tts_ver`에 의존한다. v1/v2의 greeting 경로에는 차분이 없다. 따라서 첫 무음이 `stt_ver=v2`를 지정했을 때만 발생한다면 **버그 ②(is_final 복수 발화)가 greeting 재생 전후에 간섭하고 있을 가능성**이 높다.

---

### 3.5 백엔드 쪽에서 greeting에 관여하는 부분

TTS(음성 합성)는 greeting용으로 호출될 수 있지만(`ttsVersion='v2'`인 경우), company8의 통상 용도는 `ttsVersion='v1'`이므로 Azure Speech Service 경유(`app/services/speech_synthesis.py`)가 쓰인다.

STT v2의 백엔드는 `app/services/v2/speech_recognition_streaming.py`의 `StreamingSpeechRecognizerV2`가 담당하며 Google Cloud Speech-to-Text v2(Chirp 3)를 사용한다. greeting과 직접 관여하지는 않지만, 면접 서두의 초기화 중에 백엔드가 예상 밖의 `is_final`을 반환하는지가 문제의 열쇠다.

---

### 3.6 버그 ②와의 교차점

| 접점 | 코드 위치 | 설명 |
|---|---|---|
| state machine: `VH_SPEAKING` 중의 `USER_STARTS_SPEAKING` | `use-enhanced-conversation-state-machine.hook.ts:108` | `VH_SPEAKING` 상태에서는 이 이벤트의 전이가 정의되어 있지 않아 `console.warn`뿐이다. greeting 재생 중의 is_final → `onSpeechStartCallback`은 `:373`의 guard `if (getCurrentState() === states.VH_SPEAKING) return;`에서 튕겨 상태 머신에는 도달하지 않는다 |
| 음성 재생 제어: `handleVrmAnimation`의 `VH_SPEAKING` guard | `engine1-viewer.tsx:166` | greeting 재생 시작 직후 state가 `VH_SPEAKING`이 되므로 다음 응답 큐도 튕긴다(이는 정상 동작). 다만 버그 ②가 먼저 일어나 `USER_INTERRUPTS`로 전이하면 큐의 greeting을 재생하지 못할 가능성 |
| STT 초기화 시의 `onSpeechEnd` 오발화 | `use-speech-to-text.hook.ts:298-299` | `is_final` 수신 시 `onSpeechEnd?.()`를 즉시 호출한다. 면접 시작 전(`isStartRef.current = false`)에는 `onSpeechEndCallback`의 `:391` guard에서 튕기지만, 면접 시작 직후이면서 greeting 재생 중(`VH_SPEAKING`에 들어가기 직전) 타이밍에 수신하면 `onSpeechEndCallback`의 `:392` guard(`getCurrentState() !== states.USER_SPEAKING`이면 return)가 작동해 튕긴다 |

---

## 4. 기존 로그 목록 점검

### 4.1 프런트엔드

#### `use-speech-to-text.hook.ts`（`v1/stt/hooks/`）

| file:line | 로그 문구 | 알 수 있는 것 |
|---|---|---|
| `:130` | `[VTT-DEBUG] WebSocket 초기화 시작` | WebSocket 초기화 트리거 확인 |
| `:137` | `[VTT-DEBUG] WebSocket은 이미 연결되어 있어 초기화를 건너뜀` | 중복 초기화를 검출 |
| `:164` | `[VTT-DEBUG] 현재 호스트: <host>` | 접속 대상 호스트 확인 |
| `:186` | `[VTT-DEBUG] WebSocket URL: <url> sttVersion: <ver>` | v2 WebSocket 경로가 쓰이는지 확인(`/v2/ws/speech_recognition/stream`) |
| `:190-195` | `[VTT-DEBUG] WebSocket 생성 직후 상태: { readyState, url }` | WS 생성 직후의 상태 확인 |
| `:209` | `[VTT-DEBUG] WebSocket 연결 성공!` / `[VTT] WebSocket 연결이 수립되었습니다` | WS 연결 수립의 타임스탬프 |
| `:242` | `[VTT-DEBUG] 전송할 시작 메시지: { type, language_code, sample_rate }` | start 메시지 확인(format 필드가 없는 것을 확인) |
| `:271-272` | `[VTT-DEBUG] 최종 결과 처리 중...` / `현재 userMessage: ...` | is_final 수신의 타임스탬프와 내용 |
| `:296` | `[VTT] 최종 인식 결과: <text>` | is_final의 최종 텍스트 |
| `:359` | `[VTT-DEBUG] 상태 메시지: Recognition started` | MediaRecorder 시작 직전의 타임스탬프 |
| `:426-432` | `[VTT-DEBUG] WebSocket 연결 끊김: { code, reason, wasClean }` | WS 끊김의 상세 |
| `:645-648` | `[VTT-DEBUG] startVoiceToText 호출` / `isProcessingRef.current: <bool>` | STT 시작의 타임스탬프 |
| `:715-720` | `[VTT] 음성 인식을 정지합니다` | STT 정지의 타임스탬프 |
| `:739-741` | `[VTT] 사용자 메시지를 클리어` | 턴 구분 확인 |

#### `interview-screen.tsx`（`v1/stt/`）

| file:line | 로그 문구 | 알 수 있는 것 |
|---|---|---|
| `:374` | `[InterviewScreen] onSpeechStartCallback triggered, volume (>10): <vol>` | VAD/STT 발화 시작 감지의 타임스탬프 |
| `:397` | `[InterviewScreen] onSpeechEndCallback triggered` | 발화 종료 감지의 타임스탬프 |
| `:473` | `【callback】USER_STARTS_SPEAKING: 사용자 발화 시작` | state machine 전이 로그 |
| `:478` | `✋✋✋【callback】USER_STOPS_SPEAKING: 사용자 발화 종료` | state machine 전이 로그 |
| `:549` | `【callback】VH_READY_TO_SPEAK: 턴 교대 처리를 실행` | greeting/답변 재생 시작 확인(VH_START_SPEAKING callback)|
| `:556` | `【callback】VH_START_SPEAKING: 음성 인식을 정지` | greeting 재생 시작 시 stopVoiceToText()를 호출했는지 확인 |
| `:563` | `【callback】VH_STOPS_SPEAKING: VH의 발화를 정지` | greeting/답변 재생 종료 확인 |
| `:571` | `【callback】VH_STOPS_SPEAKING: 음성 인식을 미리 시작` | greeting 종료 후 startVoiceToText()를 호출했는지 확인 |
| `:594` | `🐸【state】USER_INTERRUPTS: VH의 발화 시작 전 사용자의 발화` | greeting 중 끼어들기 발생 확인 |
| `:608` | `✋✋✋【state】VH_SPEAKING: VH의 발화 시작` | VH_SPEAKING state callback(isVHSpeaking = true로 설정) |
| state machine `:59` | `🐸 ## Change state: <from> --> <event>` | 모든 state machine 전이의 추적 |

#### `engine1-viewer.tsx`

| file:line | 로그 문구 | 알 수 있는 것 |
|---|---|---|
| `:163` | `TURN-END: 직후 대기 중이므로 응답 생성 재생을 보류` | `isWatingTimeRef.current=true` 가드가 발동했는지 확인(greeting이 큐에 들어간 직후 대기 중이 된 경우 등) |
| `:192` | `🐸 🐕🐕🐕 ignore requestId <id>` | `cancelRequestId`에 의한 큐 무시 확인(`USER_INTERRUPTS`로 취소된 요청의 ID)|

**주의**: `execInitialSettings`의 실행 시작·`addRequestToQueue` 호출 전후의 로그는 현재 없다(§5에서 추가 후보로 든다)

#### `use-queue-monitoring.hook.ts`

| file:line | 로그 문구 | 알 수 있는 것 |
|---|---|---|
| `:77` | `Start monitoring queue` | 큐 모니터링 시작(VirtualHumanViewer 마운트 시) |
| `:104` | `Stop monitoring queue` | 큐 모니터링 정지(VirtualHumanViewer 언마운트 시) |

#### `sound-only-viewer.tsx`

현재 `SoundOnlyViewer`에는 greeting 재생 경로의 로그가 없다(`console.error`뿐: `:158` 「Error playing audio:」)

### 4.2 백엔드(app1-ai-backend)

#### `app/api/v2/speech_recognition_streaming.py`

| file:line | 로그 문구 | 알 수 있는 것 |
|---|---|---|
| `:121-124` | `[STT-DEBUG] Client format: '<format>', encoding=<enc>, sample_rate=<rate>, heartbeat=<bool>` | 프런트가 format을 보내지 않은 경우의 기본 동작 확인 |
| `:137` | `Started streaming recognition: <lang>, <rate>Hz, <encoding>` | STT v2 인식 세션 시작 확인 |
| `:165` | `Paused streaming recognition` | 인식 일시 정지 확인 |
| `:190` | `Resumed streaming recognition` | 인식 재개 확인 |
| `:204` | `Stopped streaming recognition` | 인식 정지 확인 |
| `:211` | `WebSocket disconnected` | WS 끊김 로그 |
| `:213` | `WebSocket error: <err>` | WS 에러 로그 |

#### `app/services/v2/speech_recognition_streaming.py`

| file:line | 로그 문구 | 알 수 있는 것 |
|---|---|---|
| `:68-72` | `[STT-DEBUG] v2 streaming start: <resource> (model=chirp_3, prompt_version=<ver>)` | v2 인식 서비스 시작 확인 |
| `:176` | `v2 streaming recognition error`(exception 로그) | Chirp 3의 인식 에러 확인 |

#### `app/services/speech_synthesis.py`（TTS v1）

| file:line | 로그 문구 | 알 수 있는 것 |
|---|---|---|
| `:113` | `logging.info(...)` (합성 시작) | TTS 합성이 호출됐는지 확인 |
| `:141` | `logging.info("Speech synthesis result reason: %s", result.reason)` | TTS 성공/실패 확인 |
| `:157` | `logging.error(...)` | TTS 실패 확인 |

---

## 5. 추가 로그 후보(로그 설계의 밑재료)

### 5.1 프런트엔드: `execInitialSettings`의 진행 추적

**삽입 위치**: `engine1-viewer.tsx:266`(`execInitialSettings` 함수의 맨 앞)과 `:299`·`:331`(`addRequestToQueue` 호출 전)

```typescript
// execInitialSettings 맨 앞
logWithTime('[VHV] execInitialSettings 시작', {
  isFinishedInitialSettings: isFinishedInitialSettingsRef.current,
  isStart: isStartRef.current,
  isInitialRequestSent: isInitialRequestSentRef.current,
});

// addRequestToQueue 호출 직전
logWithTime('[VHV] greeting addRequestToQueue', {
  audioType: request.audio.type,
  requestId: request.id ?? '(no id)',
  ttsVersion,
});
```

**v1/v2 공통인가**: 공통(greeting 경로는 stt_ver에 의존하지 않음)

**알 수 있는 것**: `execInitialSettings`가 실행됐는지, `addRequestToQueue`까지 도달했는지. 도달하지 못한 경우는 분기 A·H 중 하나에서 멈췄음을 뜻한다

---

### 5.2 프런트엔드: `handleVrmAnimation`의 guard 발동 로그

**삽입 위치**: `engine1-viewer.tsx:156-167`(`handleVrmAnimation`의 각 guard 직후)

```typescript
const handleVrmAnimation = useCallback((request: DialogueRequest): boolean => {
  if (isHumanSpeakingRef?.current) {
    logWithTime('[VHV] handleVrmAnimation guard: isHumanSpeaking=true', { requestId: request.id });
    return false;
  }
  const isNodOnly = request.audio?.type === 'silence' && !!request.animation?.nodCount;
  if (isWatingTimeRef?.current && !isNodOnly) {
    logWithTime('[VHV] handleVrmAnimation guard: isWating=true', { requestId: request.id });
    return false;
  }
  if (getCurrentState() === 'VH_SPEAKING') {
    logWithTime('[VHV] handleVrmAnimation guard: VH_SPEAKING', { requestId: request.id });
    return false;
  }
  logWithTime('[VHV] handleVrmAnimation 통과 → setAnimationRequest', { requestId: request.id, audioType: request.audio?.type });
  ...
```

**v1/v2 공통인가**: 공통

**알 수 있는 것**: 큐에 쌓인 greeting이 `handleVrmAnimation`에 도달하는지, 어느 guard에서 튕기는지(분기 B 특정). 실제로 `setAnimationRequest`가 호출됐는지 확인할 수 있다

---

### 5.3 프런트엔드: `SoundOnlyViewer`의 재생 라이프사이클 전체 추적

**삽입 위치**: `sound-only-viewer.tsx`의 `playAudio` 함수 안의 주요 체크포인트

```typescript
// playAudio 입구
logWithTime('[SOV] playAudio 시작', { audioType: audioRequest.type });

// fetchAudioBuffers 완료 후
logWithTime('[SOV] fetchAudioBuffers 완료', { bufferCount: audioBuffers.length });

// playAudioBuffers 호출 직전
logWithTime('[SOV] playAudioBuffers 호출', { bufferCount: audioBuffers.length });

// onEnded 호출 시(audioBuffers가 비어 있는 경우)
logWithTime('[SOV] audioBuffers가 비어 있으므로 onEnded를 즉시 호출');
```

또한 `playAudioBuffers` 안의 `source.onended`(`:56`):
```typescript
source.onended = () => {
  logWithTime('[SOV] 재생 종료(onended)', { bufferIndex: currentBufferIndex });
  currentBufferIndex++;
  playNextBuffer();
};
```

cleanup(`useEffect`의 return):
```typescript
return () => {
  logWithTime('[SOV] useEffect cleanup: controller.abort + stopBufferPlayback');
  controller.abort();
  stopBufferPlayback();
  ...
};
```

**v1/v2 공통인가**: 공통(`SoundOnlyViewer`는 stt_ver에 의존하지 않음)

**알 수 있는 것**: greeting 음성이 실제로 재생 시작됐는지, 재생 종료까지 도달했는지, `controller.abort()`로 도중에 취소됐는지(새 `request` prop이 들어와 교체 취소된 것을 감지할 수 있음). 분기 G·H 특정에 직결된다

---

### 5.4 프런트엔드: `VrmViewer`의 `isInitialized` 가드 확인

`VrmViewer`를 사용하는 경우(`isSoundOnly=false`이고 `vrmModelUrl` 있음)에는 `isInitialized` 가드가 작동한다.

**삽입 위치**: `vrm-viewer.tsx:48-54`(request가 도착한 useEffect 안)

```typescript
useEffect(() => {
  if (isInitialized) {
    if (request) {
      logWithTime('[VRM] setRequest 호출', { requestId: request.id, audioType: request.audio?.type });
      setRequest(request);
    }
  } else {
    if (request) {
      logWithTime('[VRM] isInitialized=false이므로 setRequest 건너뜀', { requestId: request.id });
    }
  }
}, [isInitialized, request, cancelSpeak, setRequest]);
```

**v1/v2 공통인가**: 공통

**알 수 있는 것**: `VrmViewer` 사용 시 `isInitialized`가 `false`인 채로 request가 도착하지 않았는지(분기 C의 VrmViewer 쪽)

---

### 5.5 프런트엔드: `useSpeechToText`의 초기화 타임라인

**삽입 위치**: `use-speech-to-text.hook.ts:747`(`useEffect` 안의 `async` IIFE)

```typescript
useEffect(() => {
  (async () => {
    logWithTime('[VTT] initializeSpeechRecognition 시작');
    await initializeSpeechRecognition();
    logWithTime('[VTT] initializeSpeechRecognition 완료 → stopVoiceToText 호출');
    stopVoiceToText();
    logWithTime('[VTT] stopVoiceToText 완료(초기화 후 정지)');
  })();
```

**v1/v2 공통인가**: **v1/v2 둘 다**(비교를 위해)

**알 수 있는 것**: WebSocket 초기화→정지 완료의 타임스탬프. greeting 재생 시작(`[VHV] playAudio 시작`)과 시각을 비교해 STT 초기화와 greeting이 병행 동작한 기간을 특정할 수 있다

---

### 5.6 프런트엔드: `onSpeechEndCallback`의 early return 경로 식별

**삽입 위치**: `interview-screen.tsx:389-391`(`onSpeechEndCallback`의 각 guard)

```typescript
const onSpeechEndCallback = useCallback(() => {
  if (!isStartRef.current) {
    logWithTime('[IS] onSpeechEndCallback: isStart=false이므로 return', { state: getCurrentState() });
    return;
  }
  if (getCurrentState() !== states.USER_SPEAKING) {
    logWithTime('[IS] onSpeechEndCallback: USER_SPEAKING이 아니므로 return', { state: getCurrentState() });
    return;
  }
  logWithTime('[IS] onSpeechEndCallback: 처리 실행', { state: getCurrentState() });
  ...
```

**v1/v2 공통인가**: **v1/v2 둘 다**

**알 수 있는 것**: `onSpeechEnd`가 호출됐을 때 어느 guard에서 튕겼는지 확인할 수 있다. greeting 중에 `onSpeechEnd`가 들어와도 `USER_SPEAKING`이 아니면 튕기는 경로를 가시화한다

---

### 5.7 프런트엔드: `is_final` 수신 타이밍의 상세 로그

**삽입 위치**: `use-speech-to-text.hook.ts:269`(`if (data.is_final)` 직전)

```typescript
logWithTime('[VTT] is_final 수신', {
  isSpeaking: isSpeakingRef.current,
  isProcessing: isProcessingRef.current,
  transcriptLen: (resultText || '').length,
  sttVersion,
});
```

**v1/v2 공통인가**: **v1/v2 둘 다**

**알 수 있는 것**: greeting 재생 기간 중(`[SOV] playAudio 시작` ~ `[SOV] 재생 종료` 사이)에 `is_final`이 들어오지 않았는지 시각으로 대조할 수 있다

---

### 백엔드

| 삽입 위치 | 코드 스니펫 예 | v1/v2 공통인가 | 알 수 있는 것 |
|---|---|---|---|
| `app/services/v2/speech_recognition_streaming.py:160-173`(`_worker`의 `for result in response.results:` 안) | `logger.info("[STT-RESULT] is_final=%s transcript_len=%d ts=%s", result.is_final, len(transcript), datetime.utcnow().isoformat())` | v2만 | 면접 시작 직후 is_final의 발화 타이밍과 횟수. 프런트의 `[VTT] is_final 수신`과 대조하면 백엔드 송출~프런트 수신의 지연도 측정할 수 있다 |
| `app/api/v2/speech_recognition_streaming.py:115`(`"start"` 수신 직후) | `logger.info("[STT-START] format=%s encoding=%s", client_format, encoding)` | v2만 | 프런트에서 `format` 필드가 도착하지 않는 것의 확인(기본값 `audio/webm;codecs=opus`가 적용되는지)|
