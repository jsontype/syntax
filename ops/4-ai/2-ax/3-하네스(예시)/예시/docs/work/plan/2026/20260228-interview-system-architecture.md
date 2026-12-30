# 면접 화면 시스템 구성 요소 분석

> 관련: [성능 개선 계획](./20260227-performance-improvement.md)
> 시작점: PR #3213 (Server Component Step 1) 이 merge된 `release/20260304`

## 구성 요소 전체상

면접 화면은 다음 5개 레이어로 구성된다.

| # | 레이어 | 담당 | 개요 |
|---|---------|------|------|
| 1 | 전체 플로 총괄 | interview-screen-client.tsx (780줄) | 시작→카메라 허용→면접→종료 분석까지의 전체 플로 |
| 2 | 상태 머신 | use-enhanced-conversation-state-machine.hook.ts | 대화의 상태 전이 제어 |
| 3 | 레코딩 | use-screen-recording / use-user-video-recording | 화면·음성 녹화 |
| 4 | 사용자 음성 취득→전사→턴 전환 | use-speech-to-text / use-speech-sufficiency-check | 음성 인식·발화 완료 판정 |
| 5 | VH (Virtual Human) | engine1-viewer + 내부 hooks | 생각하는 부분 (API+TTS) + 그리는 부분 (VRM/Sound) |

---

## 각 구성 요소 상세

### 1. 전체 플로 총괄 (interview-screen-client.tsx)

현재의 「God Component」. 780줄에 11개의 hook, 10개 이상의 useState가 집중되어 있다.

**소유하는 것:**

| 카테고리 | 구체적인 값 |
|---------|----------|
| 세션 설정 | sessionId, username, sceneType, promptVersion, selectedInterviewerId |
| UI 상태 (useState) | showModal, showExitInterviewConfirmModal, ViewType, isSoundOnly, isMicRecording, inputUserMessage |
| 제어용 Ref | turnRef, requestIdRef, requestingIdRef, sendMessageRef, exitTriggerRef |
| 타이머 Ref | silentTimeTimerRef, silentTimerForUrgingRef, speechEndTimerRef, speechForceEndTimerRef |
| 미디어 상태 | canvasStream (배경 흐림용) |

**다른 구성 요소에 대한 조작:**

| 조작 대상 | 조작 내용 |
|-------|---------|
| State Machine | `transition()`, `getCurrentState()`, `canUserSpeak()` |
| STT | `startVoiceToText()`, `stopVoiceToText()`, `clearUserMessage()` |
| Recording | `startRecording()`, `stopRecording()` |
| VH | `userSendMessageRequest` (props), `cancelRequestId` (props), `isVHSpeaking` (useState), `isVhNod` (useState) |
| TimeManager | `onSpeechStart()`, `onSpeechEnd()`, `onChatSent()`, `onTurnStart()`, `onTurnEnd()` |
| InterviewHistory | `addMessageToHistory()` |
| FeedbackAnalytics | `requestFeedbackAnalytics()` (면접 종료 시) |
| UpdateFinishType | `updateFinishType()` (종료 유형 기록) |

---

### 2. 상태 머신 (use-enhanced-conversation-state-machine.hook.ts, 173줄)

**완전히 독립된 순수 상태 로직. 외부 의존 없음.**

```
상태 전이도:

IDLE ─────────────────→ USER_SPEAKING
  ↑                        │
  │                        ▼
  │                   USER_SPEECH_CHECK
  │                        │
  │              ┌─────────┴─────────┐
  │              ▼                   ▼
  │     VH_PRE_PROCESSING    REJECT_SPEECH_TEXT → IDLE
  │              │
  │              ▼
  │        VH_PROCESSING
  │              │
  │              ▼
  │        VH_SPEAKING ──→ INTERVIEW_DONE
  │              │
  │              ▼
  └────── (VH_STOPS_SPEAKING)

  다른 경로:
  VH_SPEAKING_BRIEF (맞장구 등 짧은 발화)
  USER_INTERRUPTS (사용자의 끼어들기)
```

**인터페이스:**

| 메서드 | 반환값 | 설명 |
|---------|-------|------|
| `getCurrentState()` | string | 현재 상태(ref 읽기, React 리렌더링 없음) |
| `canUserSpeak()` | boolean | 사용자가 발화 가능한지 |
| `transition(event)` | void | 상태 전이를 실행 |
| `addStateCallback(state, cb)` | void | 특정 상태에 진입했을 때의 콜백 등록 |
| `addTransitionCallback(from, to, cb)` | void | 특정 전이 시의 콜백 등록 |

**특기:** 완전히 ref-based라서 상태 변화가 React 리렌더링을 전혀 일으키지 않는 설계. 이것 자체는 좋은 설계.

---

### 3. 레코딩 (2개의 hook, 상호 독립)

#### 3a. Screen Recording (use-screen-recording.hook.ts)

| 항목 | 내용 |
|------|------|
| 입력 | `getDisplayMedia()` → 화면 캡처, MediaStreamProvider → 마이크 음성 |
| 처리 | 화면 영상 + 화면 음성 + 마이크 음성을 AudioContext로 믹스 |
| 출력 | chunks (Blob[]), 10초마다 청크 분할 |
| 제어 | `startRecording()`, `stopRecording()` |

#### 3b. User Video Recording (use-user-video-recording.hook.ts)

| 항목 | 내용 |
|------|------|
| 입력 | canvasStream (배경 흐림) or userStream (폴백), recordDest (AI 면접관 음성 믹스) |
| 처리 | 영상 + 사용자 음성 + AI 음성을 믹스 |
| 출력 | chunks (Blob[]), 10초마다 청크 분할 |
| 제어 | `startRecording()`, `stopRecording()` |

**중요한 특성:** start/stop 제어 신호만 받으면 자율적으로 동작한다. 상태 머신이나 VH의 존재를 모른다.

---

### 4. 사용자 음성 취득 → 전사 → 턴 전환

#### 4a. Speech-to-Text (use-speech-to-text.hook.ts, 815줄)

| 항목 | 내용 |
|------|------|
| 소유 | WebSocket 연결 (STT 백엔드), MediaRecorder (음성→WebSocket), 메시지 병합 로직 |
| 입력 | MediaStreamProvider → userStream |
| 출력 (state) | `userVoiceMessage` (확정 텍스트), `transcripting` (중간 결과), `isProcessing` |
| 출력 (callback) | `onSpeechStart(volume)` → Flow Controller, `onSpeechEnd()` → Flow Controller |
| 제어 | `startVoiceToText()`, `stopVoiceToText()`, `clearUserMessage()` |

**동작 플로:**
1. 마이크 음성 → MediaRecorder → 100ms마다 base64 변환 → WebSocket 전송
2. STT 백엔드 → 중간 결과 (stability 포함) → `setTranscripting()`
3. STT 백엔드 → 최종 결과 (is_final) → 메시지 병합 → `setUserVoiceMessage()`
4. 최종 결과 수신 시 → `onSpeechEnd()` 콜백 발화

#### 4b. Speech Sufficiency Check (use-speech-sufficiency-check.hook.ts)

| 항목 | 내용 |
|------|------|
| 소유 | 품사 분석 API 호출, 발화 완료 판정 로직 |
| 입력 | `userMessageRef.current` (Flow Controller의 ref) |
| 출력 | `{ isSufficient: boolean, sendMessage: string }` |

**판정 로직:**
- CASE1: 끝이 구두점·종조사·조동사·「はい」(네)「ください」(해 주세요) → 300ms 대기 후 완료
- CASE2: 80자 이상 + 중간에 문장이 종료 + 끝 10자 이내에 조사 → 5초 대기 후 완료
- CASE3: 위에 해당하지 않음 → 미완료
- 도치법 체크: 끝이 조사인 경우 최대 750ms 대기 후 재판정

#### 턴 전환 플로 (현재 구현):

```
① STT.onSpeechEnd()
    ↓
② Flow Controller 가 speechEndTimerRef 를 설정
    ↓ (타이머 발화)
③ useSpeechSufficiencyCheck.isSpeechContentSufficient(userMessageRef)
    ↓
④ 충분한 경우: Flow Controller 가 다음을 실행
    - transition('VH_START_PROCESSING')
    - addMessageToHistory(sendMessage, false)
    - setUserSendMessageRequest({ id: uuid(), message: sendMessage })
    - clearUserMessage()
    - turnRef.current++
    ↓
⑤ VirtualHumanViewer 의 useEffect 가 userSendMessageRequest 의 변경을 감지
    ↓
⑥ getDialogueRequest() → API 호출 → DialogueRequest 작성
    ↓
⑦ synthesizeAudioBuffer() → 음성 합성
    ↓
⑧ addRequestToQueue() → 큐에 추가
    ↓
⑨ useQueueMonitoring 의 100ms 폴링이 큐에서 꺼냄
    ↓
⑩ handleVrmAnimation() → setAnimationRequest() → VrmViewer/SoundOnlyViewer 에 전달
```

---

### 5. VH (Virtual Human)

VirtualHumanViewer (342줄) 안에 「생각하는 부분」과 「그리는 부분」이 함께 들어 있다.

#### 5a. VH Thinking (생각하는 부분)

**useSendDialogueRequest (use-get-dialogue-request.hook.ts):**

| 항목 | 내용 |
|------|------|
| 소유 | Interview API 호출, requestIndexRef (일련번호), ASR 보정 사전 |
| 입력 | session (userId, companyCode, jobId), userSendMessageRequest, sceneType, promptVersion, turn, language |
| 출력 | `DialogueRequest` (텍스트 + audio type + metadata) |
| 재시도 | 최대 3회, 1초 간격 |

**useVoiceSynthesis (use-voice-synthesis.hook.ts):**

| 항목 | 내용 |
|------|------|
| 소유 | TTS API 호출 (v1/v2), AudioContext → AudioBuffer 변환 |
| 입력 | DialogueRequest.assistantSentence, selectedInterviewerId → voiceName |
| 출력 | `AudioBuffer` |

**Thinking 플로:**
```
userSendMessageRequest (props)
  → getDialogueRequest() → DialogueRequest { text, audio: { type: 'generated' } }
  → synthesizeAudioBuffer() → AudioBuffer
  → request.audio = { type: 'setted', audioBuffers: [buffer] }
  → addRequestToQueue(request)
```

#### 5b. VH Rendering (그리는 부분)

**useQueueMonitoring (use-queue-monitoring.hook.ts):**

| 항목 | 내용 |
|------|------|
| 소유 | DialogueRequest 큐, 100ms 폴링 루프 |
| 입력 | handleVrmAnimation callback |
| 출력 | addRequestToQueue(), setIgnoreRequestId() |

**handleVrmAnimation (VirtualHumanViewer 내에서 정의):**

```typescript
const handleVrmAnimation = useCallback((request: DialogueRequest): boolean => {
  if (isHumanSpeakingRef?.current) return false;    // ← Flow Controller의 Ref 읽기
  if (isWatingTimeRef?.current) return false;        // ← Flow Controller의 Ref 읽기
  if (getCurrentState() === 'VH_SPEAKING') return false; // ← State Machine 읽기

  if (request.assistantSentence) {
    transition('VH_START_SPEAKING');       // ← State Machine 쓰기
    addMessageToHistory(request.assistantSentence, true); // ← InterviewHistory 쓰기
  } else {
    transition('VH_START_SPEAKING_BRIEF'); // ← State Machine 쓰기
  }

  setAnimationRequest(request);  // → VrmViewer/SoundOnlyViewer 에 전달
  return true;
}, [...]);
```

**VrmViewer (vrm-viewer.tsx):**
- `DialogueRequest` → useVrmViewerController → Three.js/VRM 렌더링
- 립싱크, 눈 깜빡임, 끄덕임, 호흡 애니메이션
- requestAnimationFrame 루프 안에서 ref 읽기(React 바깥)

**SoundOnlyViewer (sound-only-viewer.tsx):**
- `DialogueRequest` → AudioBuffer 재생 (Web Audio API)
- 스피커 출력 + recordDest (녹화용) 에 연결

**재생 완료 시의 콜백 (VirtualHumanViewer 내에서 설정):**
```typescript
request.onEnded = () => {
  if (request.is_finished) {
    transition('INTERVIEW_FINISHED');   // → State Machine
  } else {
    transition('VH_STOPS_SPEAKING');    // → State Machine
  }
};
```

**첫 인사 완료 시의 특수한 쓰기:**
```typescript
request.onEnded = () => {
  isStartRef.current = true;           // ← Flow Controller의 Ref를 직접 변경
  transition('VH_STOPS_SPEAKING');
};
```

---

### 보조 요소

#### InterviewHistory (use-interview-history.hook.ts)

| 항목 | 내용 |
|------|------|
| 소유 | historyRef (메시지 배열), Redis 영속화 |
| 입력 | `addMessageToHistory(text, isVH, requestId?, prevRequestId?)` |
| 출력 | `getHistory()`, `getTurnCount()` |
| 쓰는 주체 | Flow Controller (사용자 발화), VH (VH 발화) |
| 읽는 주체 | InterviewChat (표시용) |

#### TimeManager (use-time-manager.ts)

| 항목 | 내용 |
|------|------|
| 소유 | 각종 타임스탬프 (면접 시작, 발화 시작, 턴 시작 등), elapsedTime (useState, 매초 갱신) |
| 입력 | `onInterviewStart()`, `onSpeechStart()`, `onSpeechEnd()`, `onChatSent()`, `onTurnStart()`, `onTurnEnd()` |
| 출력 | `getElapsedTime(type)`, `getFormatedElapsedTime(type)` |
| 문제점 | **매초의 `setElapsedTime` 이 Flow Controller 전체의 리렌더링을 일으킨다** |

#### FeedbackAnalytics (use-request-feedback-analytics.hook.ts)

| 항목 | 내용 |
|------|------|
| 타이밍 | 면접 종료 시 1회만 실행 |
| 처리 | ① 리포트 제출 상태 변경 (동기), ② 학생용 리포트 생성 (비동기), ③ 기업용 리포트 생성 (비동기), ④ 동영상 합성 (비동기) |
| 중복 실행 방지 | hasExecutedRef |

#### UpdateFinishType (use-update-finish-type.hook.ts)

| 항목 | 내용 |
|------|------|
| 타이밍 | 면접 종료 시 1회만 실행 |
| 처리 | `PATCH /api/interview-sessions/{sessionId}` 로 finishType 을 갱신 |
| 중복 실행 방지 | hasExecutedRef |

---

## 구성 요소 간 연결 맵(현황)

```
┌──────────────────────────────────────────────────────────────────────┐
│  Flow Controller (interview-screen-client.tsx, 780줄)                │
│                                                                      │
│  ┌──────────┐ ┌──────────────┐ ┌───────────────┐ ┌──────────────┐  │
│  │ UI State │ │ Turn Logic   │ │ Refs (10+)    │ │ Session      │  │
│  │ modals   │ │ sufficiency  │ │ turnRef       │ │ Config       │  │
│  │ ViewType │ │ check        │ │ isStartRef    │ │ sessionId    │  │
│  │ isMicRec │ │ timer mgmt   │ │ isHumanSpkRef │ │ username     │  │
│  └──────────┘ └──────┬───────┘ │ isWatingRef   │ │ sceneType    │  │
│                      │         │ sendMsgRef    │ │ promptVer    │  │
│                      │         └──┬────┬───────┘ └──────┬───────┘  │
└──────────────────────┼────────────┼────┼────────────────┼──────────┘
                       │            │    │                │
          transition() │    reads ──┘    │ reads          │ props
          getCurrentSt │                 │                │
                       │                 │                │
          ┌────────────▼──┐              │          ┌─────▼──────────────────┐
          │ State Machine │              │          │ VirtualHumanViewer     │
          │               │              │          │                        │
          │ IDLE          │              │          │ ┌────────────────────┐ │
          │ USER_SPEAKING │              │          │ │ Thinking           │ │
          │ VH_PROCESSING │              │          │ │ getDialogueReq()   │ │
          │ VH_SPEAKING   │              │          │ │ synthesizeAudio()  │ │
          │ INTERVIEW_DONE│              │          │ └────────┬───────────┘ │
          │               │              │          │          │ Queue       │
          │ ◄─────────────┼──────────────┼──────────│ ┌────────▼───────────┐ │
          │  transition() │              │          │ │ Rendering          │ │
          │  from VH      │              └──────────│►│ handleVrmAnimation │ │
          │               │                         │ │ isHumanSpkRef?     │ │
          │               │◄────────────────────────│ │ isWatingRef?       │ │
          │               │  VH_START_SPEAKING      │ │ getCurrentState()?  │ │
          │               │  VH_STOPS_SPEAKING      │ │ addMessageToHist() │ │
          │               │  INTERVIEW_FINISHED     │ │ isStartRef=true    │ │
          └───────────────┘                         │ └────────────────────┘ │
                                                    │                        │
                                                    │ VrmViewer /            │
                                                    │ SoundOnlyViewer        │
                                                    └────────────────────────┘

  ┌─────────────────┐  ┌─────────────────┐  ┌────────────────────┐
  │ STT             │  │ Recording       │  │ Interview History  │
  │                 │  │                 │  │                    │
  │ WebSocket→STT   │  │ Screen Rec.     │  │ historyRef         │
  │ onSpeechStart──►│  │ User Video Rec. │  │ Redis 영속화        │
  │ onSpeechEnd───►│  │ Upload Chunks   │  │                    │
  │ userVoiceMsg    │  │                 │  │ ◄── addMessage     │
  │ transcripting   │  │ 자율 동작        │  │  (from FlowCtrl    │
  └─────────────────┘  │ start/stop만    │  │   & VH)            │
                       └─────────────────┘  └────────────────────┘

  ┌─────────────────┐  ┌─────────────────┐
  │ TimeManager     │  │ Feedback/Finish │
  │                 │  │                 │
  │ 매초 setState   │  │ 면접 종료 시 1회 │
  │ → 전체 리렌더    │  │ API 호출         │
  └─────────────────┘  └─────────────────┘
```

### 현황의 문제점 정리

| # | 문제 | 영향 |
|---|------|------|
| 1 | **Flow Controller가 모든 것을 소유** | useState 1개의 갱신으로 9개 컴포넌트가 리렌더링 |
| 2 | **VH 안에 Thinking과 Rendering이 동거** | props가 방대 (refs 5개 + callbacks 3개 + session info), 관심사 분리가 안 됨 |
| 3 | **Ref를 통한 양방향 결합** | Flow Controller→VH: isHumanSpeakingRef 등, VH→Flow Controller: isStartRef.current=true |
| 4 | **턴 전환 로직의 분산** | STT callback → Flow Controller → sufficiency check → VH useEffect → API → Queue → Render (10단계) |
| 5 | **TimeManager가 매초 setState** | elapsedTime 갱신이 Flow Controller 전체를 끌어들임 |
| 6 | **addMessageToHistory가 2곳에서 호출됨** | Flow Controller (사용자 발화) 와 VH (VH 발화) 양쪽에서 쓰기 |

---

## 구성 요소 간 연결 맵(이상)

### 설계 원칙

1. **각 요소는 자기 책임만 소유** - God Component를 폐지
2. **요소 간 연결은 atom 경유** - props drilling/ref 공유를 배제
3. **단방향 데이터 플로** - 양방향 ref 결합을 폐지
4. **갱신 빈도로 분리** - 고빈도 갱신이 저빈도 요소에 파급되지 않음

### 이상적인 구성 요소

```
┌─────────────────────────────────────────────────────────────────────┐
│  InterviewScreen (Server Component)                                  │
│  HTML 레이아웃만. hook/state 전혀 없음.                               │
│  세션 정보는 props로 받아 자식에게 배포.                              │
│                                                                      │
│  ┌──────────────────────────────────────────────────────────────┐    │
│  │ JotaiProvider (Client Component boundary)                    │    │
│  │                                                              │    │
│  │  ┌────────────────────────────────────────────────────────┐  │    │
│  │  │                    Atom Store                           │  │    │
│  │  │                                                        │  │    │
│  │  │  conversationState ─── interviewHistory ─── turnCount  │  │    │
│  │  │  isVHSpeaking ──────── userSendMessage                 │  │    │
│  │  │  isUserSpeaking ────── cancelRequestId                 │  │    │
│  │  │  transcripting ──────── showExitModal                  │  │    │
│  │  │  isInterviewStarted ── showCompletionModal             │  │    │
│  │  │  canvasStream ──────── interviewPhase                  │  │    │
│  │  │  dialogueRequestQueue                                  │  │    │
│  │  └────────────────────────────────────────────────────────┘  │    │
│  │                                                              │    │
│  └──────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────┘
```

### 이상적인 연결 맵

```
                         ┌─────────────────┐
                         │  Atom Store     │
                         │  (단일 진실 원천) │
                         └────────┬────────┘
                                  │
              ┌───────────────────┼───────────────────┐
              │                   │                   │
     ┌────────▼────────┐ ┌───────▼────────┐ ┌────────▼────────┐
     │ Orchestrator    │ │ VH Thinking    │ │ VH Rendering    │
     │ (headless)      │ │ (headless)     │ │                 │
     │                 │ │                │ │ VrmViewer /     │
     │ StateMachine    │ │ getDialogue()  │ │ SoundOnlyViewer │
     │ STT 관리        │ │ synthesize()   │ │                 │
     │ SufficiencyChk  │ │                │ │ QueueMonitoring │
     │ InterviewHist   │ │                │ │                 │
     │ Turn 관리       │ │                │ │                 │
     └────────┬────────┘ └───────┬────────┘ └────────┬────────┘
              │                  │                    │
              │ writes           │ writes             │ reads
              ▼                  ▼                    ▼
┌─────────────────────────────────────────────────────────────────┐
│                        Atom Store                                │
│                                                                  │
│  [Orchestrator writes]          [VH Thinking writes]             │
│  conversationState ────────►    dialogueRequestQueue ──────►     │
│  isUserSpeaking ──────────►                                      │
│  interviewHistory ────────►    [VH Rendering reads]              │
│  userSendMessage ─────────►    ◄── dialogueRequestQueue         │
│  turnCount ───────────────►    ◄── conversationState             │
│  cancelRequestId ─────────►    ◄── isUserSpeaking                │
│  isInterviewStarted ─────►                                      │
│  showCompletionModal ─────►    [VH Rendering writes]             │
│  transcripting ───────────►    isVHSpeaking ──────────────►      │
│                                interviewHistory (VH 발화) ──►    │
│                                conversationState (전이) ──►      │
│                                isInterviewStarted (인사 후)──►   │
└─────────────────────────────────────────────────────────────────┘
              │                  │                    │
              │ reads            │ reads              │
              ▼                  ▼                    ▼
     ┌────────────────┐ ┌───────────────┐ ┌──────────────────┐
     │ Recording      │ │ InterviewChat │ │ HeaderPanel      │
     │ (headless)     │ │               │ │                  │
     │                │ │ reads:        │ │ reads:           │
     │ reads:         │ │ interviewHist │ │ (nothing from    │
     │ interviewPhase │ │ transcripting │ │  store, or       │
     │ canvasStream   │ │               │ │  elapsedTime     │
     │                │ │ 자체 state:    │ │  internally)     │
     │ 자체 state:    │ │ scroll 위치    │ │                  │
     │ chunks (ref)   │ │               │ │ 자체 state:      │
     │ fileIndex      │ │               │ │ elapsedTime      │
     └────────────────┘ └───────────────┘ └──────────────────┘

     ┌────────────────┐ ┌───────────────┐
     │ ModalManager   │ │ TimerManager  │
     │                │ │ (headless)    │
     │ reads:         │ │               │
     │ showExitModal  │ │ reads:        │
     │ showCompletion │ │ isInterview   │
     │                │ │ Started       │
     │ writes:        │ │               │
     │ (modal 결과를  │ │ writes:       │
     │  atom에 통지)  │ │ showCompletion│
     └────────────────┘ └───────────────┘
```

### 각 요소의 책임과 연결 상세

#### Orchestrator (headless, return null)

**책임:** 면접의 대화 플로를 제어하는 「두뇌」

| 소유 | 내용 |
|------|------|
| State Machine | conversationState 의 전이 제어 |
| STT 제어 | startVoiceToText / stopVoiceToText 호출 판단 |
| 발화 판정 | useSpeechSufficiencyCheck 의 실행 타이밍 |
| 턴 관리 | turnCount 증가 |
| 이력 관리 | 사용자 발화를 interviewHistory 에 추가 |
| 종료 처리 | feedbackAnalytics, updateFinishType |

| atom | 방향 | 용도 |
|------|------|------|
| `conversationState` | write | State Machine 의 상태 변경을 반영 |
| `isUserSpeaking` | write | STT의 onSpeechStart/End 를 반영 |
| `interviewHistory` | write | 사용자 발화를 추가 |
| `userSendMessage` | write | 확정 텍스트를 VH Thinking에 전달 |
| `turnCount` | write | 턴 번호 |
| `cancelRequestId` | write | 취소 대상 requestId |
| `transcripting` | write | STT의 중간 결과 |
| `isInterviewStarted` | read | 면접이 시작되었는지(Recording 시작 판단) |
| `showCompletionModal` | write | 면접 종료 시 |

#### VH Thinking (headless, return null)

**책임:** 사용자 발화에 대한 VH의 답변을 생성한다

| atom | 방향 | 용도 |
|------|------|------|
| `userSendMessage` | read | 트리거: 사용자 발화를 수신 |
| `conversationState` | read | VH_PROCESSING일 때만 실행 |
| `dialogueRequestQueue` | write | 생성한 DialogueRequest를 큐에 추가 |

**플로:**
```
userSendMessage atom 변경을 감지
  → getDialogueRequest() (API)
  → synthesizeAudioBuffer() (TTS)
  → dialogueRequestQueue atom 에 추가
```

#### VH Rendering (VrmViewer or SoundOnlyViewer)

**책임:** DialogueRequest를 받아 애니메이션/음성을 재생한다

| atom | 방향 | 용도 |
|------|------|------|
| `dialogueRequestQueue` | read | 다음 재생 요청을 꺼냄 |
| `conversationState` | read | VH_SPEAKING 중에는 새로 재생하지 않음 |
| `isUserSpeaking` | read | 사용자 발화 중에는 재생하지 않음 |
| `isVHSpeaking` | write | 재생 시작/종료를 통지 |
| `conversationState` | write | VH_START_SPEAKING / VH_STOPS_SPEAKING / INTERVIEW_FINISHED |
| `interviewHistory` | write | VH 발화 텍스트를 추가 |
| `isInterviewStarted` | write | 첫 인사 완료 시 true로 |

**중요: `isHumanSpeakingRef` → `isUserSpeaking` atom화**

현재 ref로 전달하는 `isHumanSpeakingRef`를 `isUserSpeaking` atom으로 변경.
VH Rendering의 100ms 폴링 루프 안에서는 `store.get(isUserSpeakingAtom)` 으로 동기 읽기 가능.
(Jotai의 store는 동기적으로 get할 수 있으므로 requestAnimationFrame 루프에서도 안전하게 접근 가능)

#### Recording (headless, return null)

**책임:** 화면·사용자 영상의 녹화와 업로드

| atom | 방향 | 용도 |
|------|------|------|
| `interviewPhase` | read | 'recording' → start, 'done' → stop |
| `canvasStream` | read | 배경 흐림 영상 스트림 |

**chunks / fileIndex 는 내부 ref로 관리** → useState를 폐지해 리렌더링을 0으로.

#### InterviewChat

**책임:** 채팅 이력과 중간 텍스트 표시

| atom | 방향 | 용도 |
|------|------|------|
| `interviewHistory` | read | 메시지 목록 표시 |
| `transcripting` | read | STT 중간 결과 실시간 표시 |

**React.memo화** + atom 경유만 → 부모의 리렌더링에 끌려들어가지 않음.

#### HeaderPanel

**책임:** 헤더 UI, 나가기 버튼, 경과 시간 표시

| atom | 방향 | 용도 |
|------|------|------|
| `showExitModal` | write | 나가기 버튼 클릭 시 |

**경과 시간은 내부의 `ElapsedTimeDisplay` 자식 컴포넌트에서 자체 완결.**
매초의 setState는 `ElapsedTimeDisplay` 안에만 가둔다.

#### ModalManager

**책임:** 모달의 표시/숨김 제어

| atom | 방향 | 용도 |
|------|------|------|
| `showExitModal` | read | 나가기 확인 모달 표시 |
| `showCompletionModal` | read | 완료 모달 표시 |

**dynamic import** → 모달이 필요해질 때까지 번들에 포함하지 않음.

#### TimerManager (headless, return null)

**책임:** 활동 체크·자동 종료 타이머

| atom | 방향 | 용도 |
|------|------|------|
| `isInterviewStarted` | read | 타이머 시작 조건 |
| `showCompletionModal` | write | 자동 종료 시 |

---

### 현황 vs 이상 비교

| 관점 | 현황 | 이상 |
|------|------|------|
| **요소 간 결합** | Flow Controller를 거친 props/ref 전달 | Atom Store를 거친 느슨한 결합 |
| **Flow Controller의 역할** | 전체 로직 소유 (780줄) | HTML 레이아웃만 (Server Component) |
| **VH의 구조** | Thinking+Rendering 동거 (342줄 + hooks) | Thinking (headless) 과 Rendering (UI) 으로 분리 |
| **Ref 공유** | 5개의 MutableRefObject를 props 경유로 전달 | atom화 (`store.get()` 으로 동기 읽기) |
| **양방향 결합** | VH→Flow Controller: isStartRef.current=true | atom을 거친 단방향 플로 |
| **리렌더링 영향 범위** | setState 1회 → 9개 컴포넌트 | atom 갱신 1회 → 구독 중인 1~2개 컴포넌트 |
| **턴 전환 플로** | 10단계 useEffect 체인 | Orchestrator 안에서 완결 → atom 쓰기 → 각 요소가 반응 |
| **Recording** | useState(chunks) → 전체 리렌더링 | 내부 ref → 리렌더링 0 |
| **TimeManager** | 매초 setState → 전체 리렌더링 | ElapsedTimeDisplay 안에 가둠 |

### 데이터 플로(이상적인 1턴)

```
① 사용자가 발화 시작
    Orchestrator: STT.onSpeechStart → isUserSpeaking atom = true
                                    → conversationState = USER_SPEAKING

② 사용자가 발화 중
    STT → transcripting atom 갱신 → InterviewChat 만 리렌더링

③ 사용자가 발화 종료
    Orchestrator: STT.onSpeechEnd → SufficiencyCheck 실행

④ 발화가 충분하다고 판정
    Orchestrator:
      → interviewHistory atom += 사용자 발화
      → conversationState = VH_PROCESSING
      → userSendMessage atom = { id, message }
      → turnCount atom++
      → isUserSpeaking atom = false

⑤ VH Thinking 이 반응
    VH Thinking: userSendMessage atom 변경을 감지
      → getDialogueRequest() (API)
      → synthesizeAudioBuffer() (TTS)
      → dialogueRequestQueue atom += DialogueRequest

⑥ VH Rendering 이 반응
    VH Rendering: dialogueRequestQueue atom 변경을 감지
      → isUserSpeaking atom 확인 (false → OK)
      → conversationState 확인 (VH_SPEAKING 아님 → OK)
      → conversationState = VH_SPEAKING
      → interviewHistory atom += VH 발화
      → VrmViewer/SoundOnlyViewer 에 요청 전달 → 재생 시작

⑦ VH 재생 완료
    VH Rendering: request.onEnded
      → isVHSpeaking atom = false
      → conversationState = IDLE (or INTERVIEW_DONE)
```

**각 단계에서 리렌더링되는 컴포넌트:**

| 단계 | atom 변경 | 리렌더링 대상 |
|---------|---------|------------------|
| ① | isUserSpeaking | VH Rendering (재생 억제 체크) |
| ② | transcripting | InterviewChat 만 |
| ④ | interviewHistory | InterviewChat 만 |
| ④ | userSendMessage | VH Thinking 만 |
| ⑤ | dialogueRequestQueue | VH Rendering 만 |
| ⑥ | conversationState | (필요한 컴포넌트만) |
| ⑥ | interviewHistory | InterviewChat 만 |
| ⑦ | isVHSpeaking | VideoBox (mic 제어) |

→ **각 단계에서 1~2개 컴포넌트만 리렌더링. 현재의 9개 컴포넌트 일제 리렌더링을 완전히 해소.**

---

## 이상적인 파일 구성

### 전체 트리

현재의 v1/v2/v3 버전 체계를 유지하면서, v2/stt 를 이상적인 아키텍처의 완성형으로 정리한다.

```
src/components/contents/interview-screen/
├── index.ts                              # barrel export
├── README.md
│
├── atoms/
│   └── interview-atoms.ts                # 모든 atom 정의(기존)
│
├── components/                           # Atom 브리지 & headless 컴포넌트
│   ├── interview-orchestrator.tsx         # [headless] 대화 플로 총괄(기존)
│   ├── vh-thinking.tsx                    # [headless] 대화 생성 (API + TTS)  ★신규
│   ├── vh-rendering-wrapper.tsx           # VH 렌더링의 Atom 브리지(기존 engine1-viewer-wrapper.tsx 를 리네임)
│   ├── recording-manager.tsx              # [headless] 녹화 관리  ★신규
│   ├── interview-chat-wrapper.tsx         # 채팅 표시의 Atom 브리지(기존)
│   ├── interview-header-wrapper.tsx       # 헤더의 Atom 브리지(기존)
│   ├── interview-video-wrapper.tsx        # 비디오의 Atom 브리지(기존)
│   ├── elapsed-time-display.tsx           # [자체 완결] 경과 시간 표시(기존)
│   ├── modal-manager.tsx                  # 모달 관리(기존)
│   └── timer-manager.tsx                  # [headless] 타이머 관리(기존)
│
├── hooks/                                # 공통 hooks(v1/v2/v3에서 공유)
│   ├── use-enhanced-conversation-state-machine.hook.ts   # 상태 머신
│   ├── use-speech-sufficiency-check.hook.ts              # 발화 충분성 판정
│   ├── use-speech-sufficiency-check.test.ts
│   ├── use-interview-history.hook.ts                     # 면접 이력 관리
│   ├── use-screen-recording.hook.ts                      # 화면 녹화
│   ├── use-screen-recording.hook.test.ts
│   ├── use-user-video-recording.hook.ts                  # 사용자 영상 녹화
│   ├── use-user-video-recording.hook.test.ts
│   ├── use-upload-video-chunk.hook.ts                    # 동영상 청크 업로드
│   ├── use-time-manager.ts                               # 경과 시간 관리
│   ├── use-request-feedback-analytics.hook.ts            # 피드백 분석 요청
│   ├── use-auto-update-submission-states.hook.ts         # 리포트 제출 상태 자동 갱신
│   ├── use-auto-update-submission-states.hook.test.ts
│   ├── use-custom-question-items.hook.ts                 # 커스텀 질문 항목
│   └── use-custom-question-items.hook.test.ts
│
├── v1/                                   # Version 1(레거시, 변경 없음)
│   ├── index.ts
│   ├── stt/
│   │   ├── index.ts
│   │   ├── interview-screen.tsx          # Client Component(기존 방식)
│   │   ├── interview-screen.stories.tsx
│   │   └── hooks/
│   │       ├── use-speech-to-text.hook.ts
│   │       └── use-speech-to-text.hook.test.ts
│   └── vad/
│       ├── index.ts
│       ├── interview-screen.tsx          # Client Component(기존 방식)
│       ├── interview-screen.stories.tsx
│       └── hooks/
│           ├── use-voice-to-text.hook.ts
│           └── use-voice-to-text.test.ts
│
├── v2/                                   # Version 2(이상적인 아키텍처 적용 완료)
│   ├── index.ts
│   ├── README.md
│   ├── stt/                              # ★ 이상적인 아키텍처의 완성형
│   │   ├── index.ts
│   │   ├── interview-screen.tsx          # Server Component(레이아웃만)
│   │   ├── interview-screen.stories.tsx
│   │   └── hooks/
│   │       ├── use-speech-to-text.hook.ts
│   │       └── use-speech-to-text.hook.test.ts
│   └── vad/
│       ├── index.ts
│       ├── interview-screen.tsx          # Server Component(레이아웃만)
│       ├── interview-screen.stories.tsx
│       └── hooks/
│           ├── use-voice-to-text.hook.ts
│           └── use-voice-to-text.test.ts
│
└── v3/                                   # Version 3(v2와 같은 구조를 적용할 예정)
    ├── index.ts
    ├── stt/
    │   ├── index.ts
    │   ├── interview-screen.tsx
    │   ├── interview-screen.stories.tsx
    │   └── hooks/
    │       ├── use-speech-to-text.hook.ts
    │       └── use-speech-to-text.hook.test.ts
    └── vad/
        ├── index.ts
        ├── interview-screen.tsx
        ├── interview-screen.stories.tsx
        └── hooks/
            ├── use-voice-to-text.hook.ts
            └── use-voice-to-text.test.ts
```

### 관련 파일(interview-screen 외부)

interview-screen 이 의존하는 외부 파일은 변경 없음.

```
src/components/features/
├── engine1-viewer/                 # VH 렌더링(Thinking 분리 후에는 Rendering 전담)
│   ├── index.ts
│   ├── engine1-viewer.tsx
│   ├── engine1-viewer.stories.tsx
│   └── hooks/
│       ├── use-dialogue-request-queue.hook.ts    # → atom 읽기로 이행 예정
│       ├── use-get-dialogue-request.hook.ts      # → vh-thinking.tsx 로 이동 예정
│       └── use-queue-monitoring.hook.ts          # → atom 읽기로 이행 예정
├── interview-chat/                       # 채팅 UI(변경 없음)
├── interview-header-panel/               # 헤더 UI(변경 없음)
├── interview-video-box/                  # 비디오 UI(변경 없음)
├── interview-video-box-without-vad/      # 비디오 UI VAD 없음(변경 없음)
├── completion-modal/                     # 완료 모달(변경 없음)
├── exit-interview-confirm-modal/         # 나가기 확인 모달(변경 없음)
└── v2/interview-header/                  # v2 헤더(변경 없음)

src/components/shared/
├── vrm-viewer/                           # 3D 아바타 렌더링(변경 없음)
└── sound-only-viewer/                    # 음성 전용 렌더링(변경 없음)

src/hooks/
├── api/v1/use-engine1-interview.hook.ts   # VH API 훅
├── api/v2/use-engine1-interview.hook.ts   # VH API 훅 v2
├── use-interview-config.ts               # 면접 설정
├── use-interview-end-url.ts              # 종료 URL
├── use-interview-options-api.ts          # 옵션 API
├── use-interview-preload.hook.ts         # 에셋 프리로드
├── use-interview-session.ts              # 세션 관리
├── use-interview-summary-api.ts          # 요약 API
├── use-interview-video-api.ts            # 동영상 API
└── use-update-finish-type.hook.ts        # 종료 유형 갱신

src/libs/
├── get-interview-session.ts              # Server-side 세션 취득
└── interview-config.ts                   # 면접 설정 로직

src/services/vrm-viewer/                  # VRM 렌더링 엔진(변경 없음)
```

### 현황 → 이상 파일 변경 맵

| 조작 | 파일 | 이유 |
|------|---------|------|
| **신규** | `components/vh-thinking.tsx` | VirtualHumanViewer에서 Thinking 로직을 분리 |
| **신규** | `components/recording-manager.tsx` | 녹화 start/stop을 atom 구동으로 |
| **리네임** | `engine1-viewer-wrapper.tsx` → `vh-rendering-wrapper.tsx` | 역할을 명확화 |
| **이동** | `features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts` → `components/vh-thinking.tsx` 안으로 통합 | Thinking 책임을 집약 |
| **변경** | `components/interview-orchestrator.tsx` | Recording 관리 로직을 `recording-manager.tsx` 에 위임 |
| **변경** | `features/engine1-viewer/engine1-viewer.tsx` | Thinking 로직 삭제, Rendering 전담으로 |
| **삭제** | `v2/vad/interview-screen-client.tsx` | Server Component + Atom 브리지로 이미 교체됨 |
| 유지 | `atoms/interview-atoms.ts` | 그대로 |
| 유지 | `components/elapsed-time-display.tsx` | 그대로 |
| 유지 | `components/interview-chat-wrapper.tsx` | 그대로 |
| 유지 | `components/interview-header-wrapper.tsx` | 그대로 |
| 유지 | `components/interview-video-wrapper.tsx` | 그대로 |
| 유지 | `components/modal-manager.tsx` | 그대로 |
| 유지 | `components/timer-manager.tsx` | 그대로 |

### 컴포넌트 렌더링 트리(이상)

v2/stt 의 `interview-screen.tsx` 가 최종적으로 렌더링하는 구조:

```tsx
// interview-screen.tsx (Server Component)
<JotaiProvider>
  {/* headless components - UI를 렌더링하지 않음 */}
  <InterviewOrchestrator sessionId={...} config={...} />
  <VhThinking sessionId={...} />
  <RecordingManager sessionId={...} />
  <TimerManager />

  {/* layout */}
  <div className="grid ...">
    <InterviewHeaderWrapper username={...} />
    <VhRenderingWrapper interviewerId={...} isSoundOnly={...} />
    <InterviewVideoWrapper />
    <InterviewChatWrapper />
  </div>

  {/* modals (dynamic import) */}
  <ModalManager sessionId={...} />
</JotaiProvider>
```

### 각 컴포넌트의 atom 의존 관계 요약

```
                    ┌─────────────────────────────┐
                    │        Atom Store            │
                    └──────────────┬──────────────┘
                                   │
         ┌──────────┬──────────┬───┴───┬──────────┬──────────┐
         │          │          │       │          │          │
    Orchestrator VhThinking VhRender  Chat     Header    Modal
    ─────────── ────────── ──────── ────────  ──────── ────────
    W: convState R: userMsg R: queue R: hist  W: exit  R: exit
    W: userSpk   R: convSt  R: convSt R: trans  Modal    R: comp
    W: hist      W: queue   R: userSpk                    Modal
    W: userMsg              W: vhSpk
    W: turnCnt              W: convSt
    W: cancel               W: hist
    W: trans                W: started
    W: compModal
    R: started
    ────────────────────────────────────────────────────────────
    W = write (atom 갱신)   R = read (atom 구독)
```
