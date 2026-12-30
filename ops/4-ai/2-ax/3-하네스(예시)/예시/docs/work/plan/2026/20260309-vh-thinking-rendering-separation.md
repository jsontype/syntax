# VirtualHumanViewer 분리 설계: Thinking / Rendering

> 관련: [성능 개선 계획](./20260227-performance-improvement.md) / [시스템 구성 요소 분석](./20260228-interview-system-architecture.md)
> 관련 PR: #3214 (Orchestrator 패턴 도입) / #3215 (시스템 구성 요소 분석 문서)
> 구현 PR: #3279 (VrmViewerV2 + VirtualHumanViewerV2) / #3281 (useCreateAnimationRequest 분리)

## 개요

`VirtualHumanViewer` 의 「생각하기(API + TTS)」와 「그리기(VRM/Sound 애니메이션)」를 분리하는 프로젝트.
**VhOrchestrator**(AI의 뇌)와 **VhRenderingWrapper**(AI의 몸)를 Jotai atom으로 연결하고,
InterviewScreenClient(중개인)가 AI와 사람의 대화를 사회 보는 구조를 실현했다.

Phase 1(hooks 분리 + ref 연결) 및 Phase 2(atom화 + 컴포넌트 분리 + Server Component화)가 완료.
본 프로젝트의 설계 목표는 달성됨.

### 설계 사상: 중개인 모델

AI 면접은 「사람과 AI의 대화」이며, 그 진행을 맡는 **중개인** 이 존재한다.

```
InterviewScreenClient(중개인 / 사회자)
├── 사람 측: VideoBox(음성 취득 → STT)
└── AI 측
    ├── 뇌: VhOrchestrator(API + TTS → 요청 생성)
    └── 몸: VhRenderingWrapper(VRM / Sound 재생)
```

| 역할 | 컴포넌트 | 책임 |
|------|-------------|------|
| **중개인** | InterviewScreenClient | 대화의 턴 관리(상태 머신), 침묵 감지, 끄덕임 트리거, 사람 측 상태 관리(`isHumanSpeaking`, `isWaitingTime`), 대화 기록, 마이크 제어 |
| **AI의 뇌** | VhOrchestrator | 중개인에게 지시를 받아 대화 API를 호출하고, 음성을 합성해, 결과를 VH 내부 atom에 쓴다 |
| **AI의 몸** | VhRenderingWrapper | 「뇌」로부터 받은 애니메이션 요청을 재생하고, 완료를 「뇌」에 보고한다 |

**이 책임 분담이 옳은 이유:**
- 상태 머신은 「대화의 진행 제어」이므로 중개인(사회자)의 일
- 침묵 감지·끄덕임은 「지금 무엇을 시킬 것인가」라는 중개인의 판단
- `isHumanSpeaking` / `isWaitingTime` 은 사람 측 상태이며 중개인이 파악하는 정보
- AI의 뇌는 어디까지나 「생각하기」 전문. 언제 생각을 시작할지는 중개인이 정한다

---

## Current: 현재 구현 상태

### 달성한 것

VirtualHumanViewerV2 를 **Server Component** 화하고, VhOrchestrator(headless)와 VhRenderingWrapper(Three.js)를
VH 내부 atom으로 연결하는 구조를 실현. InterviewScreen 측도 Manager 패턴으로 UI를 분리했다.

| 책임 | 구현 | 설명 |
|------|------|------|
| Entry Point | `VirtualHumanViewerV2`(Server Component) | VhOrchestrator 와 VhRenderingWrapper 를 통합. VhRenderingWrapper 는 `dynamic()` 으로 SSR 제외 |
| Orchestration | `VhOrchestrator`(Client Component, returns null) | interview-screen-atoms 를 읽고 VH 내부 atom에 쓴다. 큐 관리·상태 전이 |
| Request Creation | `useCreateAnimationRequest` hook | API + TTS → DialogueRequest 생성. 순수한 팩토리 |
| Queue Management | `useQueueMonitoring` + `useDialogueRequestQueue` | 큐 관리와 100ms 폴링에 의한 디스패치 |
| Rendering Bridge | `VhRenderingWrapper`(Client Component) | VH 내부 atom을 구독해 VrmViewerV2 의 ref 메서드를 호출하는 브리지 |
| 3D Rendering | `VrmViewerV2` + controller hooks | ref를 통한 명령형 갱신만. 최초 마운트 후 리렌더링 불필요 |

### 현재 아키텍처

```
InterviewScreenV2STT (Server Component)
├── InterviewScreenV2STTClient (Client) ← atom에 동적 상태를 쓰기(returns null)
├── VirtualHumanViewerV2 (Server Component)
│   ├── VhOrchestrator (Client, returns null) ← interview-screen-atoms 를 읽고 → VH 내부 atom에 쓰기
│   └── VhRenderingWrapper (Client, dynamic) ← VH 내부 atom을 읽고 → VrmViewerV2 ref로 렌더링
├── OverlayUIManager (Server Component) ← 배경 이미지 + 경과 시간 + 면접관 이름
├── VideoBoxManager (Client) ← 사용자 영상 + 마이크 상태
├── ChatSidebarManager (Client) ← 채팅 이력
└── ConfirmModalManager (Client) ← 나가기·시작·완료 모달
```

### 현재 데이터 플로

```mermaid
graph LR
    subgraph IS["InterviewScreenV2STTClient<br/>(Client, returns null)"]
        IS_W["atom 쓰기<br/>STT / 상태 전이 / 타이머"]
    end

    subgraph ISA["interview-screen-atoms<br/>(21개의 atom)"]
        ISA_N["userSendMessageRequest<br/>cancelRequestId<br/>isVhNod, turn, transition<br/>isVHSpeaking, isHumanSpeaking 등"]
    end

    subgraph VHO["VhOrchestrator<br/>(Client, returns null)"]
        VHO_N["useAtomValue 로 읽기<br/>요청 생성 + 큐 관리"]
    end

    subgraph VHA["VH 내부 atoms"]
        VHA_N["vhAnimationRequestAtom<br/>isVHSpeakingAtom<br/>isSidebarOpenAtom"]
    end

    subgraph VHR["VhRenderingWrapper<br/>(Client)"]
        VHR_N["atom → ref 브리지"]
    end

    subgraph VRM["VrmViewerV2<br/>(shared/v2)"]
        VRM_N["ref: setRequest<br/>setIsVHSpeaking / resize"]
    end

    subgraph MGR["Managers"]
        MGR_N["VideoBox / ChatSidebar<br/>ConfirmModal / OverlayUI"]
    end

    IS_W --> ISA
    ISA --> VHO
    VHO --> VHA
    VHA --> VHR
    VHR -->|"ref 조작"| VRM
    VRM -->|"onEnded 콜백"| VHO
    ISA --> MGR
```

### 현재 디렉터리 구조

```
src/components/features/v2/engine1-viewer/
├── index.ts                    # VirtualHumanViewerV2, VhOrchestratorConfig, VhRenderingConfig 를 export
├── engine1-viewer.tsx    # Server Component 진입점
├── atoms.ts                    # VH 내부 통신 atom(3개)
├── engine1-viewer.stories.tsx
├── components/
│   ├── vh-orchestrator.tsx     # headless Client Component(returns null)
│   └── vh-rendering-wrapper.tsx # atom → ref 브리지
└── hooks/
    ├── use-create-animation-request.hook.ts  # 요청 생성 팩토리
    ├── use-queue-monitoring.hook.ts           # 큐 감시 + 디스패치
    ├── use-dialogue-request-queue.hook.ts     # 큐 상태 관리(useState)
    └── use-get-dialogue-request.hook.ts       # 대화 API 통신 + 재시도

src/components/shared/v2/vrm-viewer/
├── index.ts                    # VrmViewerV2, VrmViewerV2Ref 를 export
├── vrm-viewer.tsx              # Canvas + forwardRef(React.memo 로 안정화)
├── vrm-viewer.stories.tsx
└── hooks/
    ├── use-vrm-viewer-controller.hook.ts     # 중앙 컨트롤러
    ├── use-vrm-drop.hook.ts                  # VRM 드롭 처리
    ├── animation/
    │   ├── use-vrm-animation.hook.ts         # VRM 애니메이션 관리
    │   └── use-speech-animation.hook.ts      # 음성 재생 + 립싱크
    └── render/
        └── use-scene-renderer.hook.ts        # Three.js 씬·카메라·렌더러

src/components/contents/interview-screen/
├── atoms/
│   └── interview-screen-atoms.ts  # 21개의 atom(Manager 간 통신용)
├── components/
│   ├── header-panel-manager.tsx    # 헤더 + 나가기 버튼
│   ├── confirm-modal-manager.tsx   # 나가기·시작·완료 모달 통합
│   ├── chat-sidebar-manager.tsx    # 채팅 이력 표시
│   ├── video-box-manager.tsx       # 사용자 영상 + 마이크 제어
│   └── overlay-ui-manager.tsx      # 경과 시간 + 면접관 이름 오버레이
└── v2/stt/
    ├── interview-screen.tsx        # Server Component(레이아웃 + 데이터 취득)
    ├── interview-screen-client.tsx  # Client Component(atom 쓰기, returns null)
    └── hooks/
        └── use-speech-to-text.hook.ts  # STT hook
```

### VH 내부 atom 설계

```typescript
// atoms.ts - VhOrchestrator → VhRenderingWrapper 의 단방향 데이터 플로

/** VrmViewerV2 에 보내는 애니메이션 요청 */
export const vhAnimationRequestAtom = atom<DialogueRequest | null>(null);

/** VH가 발화 중인지 여부(interview-screen-atoms 의 isVHSpeakingScreenAtom 에서 동기화) */
export const isVHSpeakingAtom = atom<boolean>(false);

/** 사이드바 개폐 상태(리사이즈 트리거) */
export const isSidebarOpenAtom = atom<boolean>(false);
```

### Config 인터페이스

```typescript
/** VH Orchestrator 의 정적 설정(면접 세션 시작 시에 확정되는 값) */
interface VhOrchestratorConfig {
  sceneType: string;
  promptVersion: string;
  sessionId: string;
  username: string;
  nameOfUniversity: string;
  selectedInterviewerId: string;
  language: string;
  ttsVersion: TtsVersion;
  initialInterviewHistory?: InterviewHistory;
}

/** VH Rendering 설정(서버 사이드에서 산출되는 표시 관련 값) */
interface VhRenderingConfig {
  viewType: string;       // 'animation' | 'sound-only'
  vrmModelUrl?: string;
  vrmAnimationUrl: string;
  isSoundOnly: boolean;   // Redis 에서 취득. sound-only 일 때는 CSS 로 숨김
}
```

### interview-screen-atoms(21개)

| 카테고리 | atom | 용도 |
|---------|------|------|
| **시간 관리** | `getFormatedElapsedTimeScreenAtom` | 경과 시간 포맷 함수 |
| **모달 제어** | `exitConfirmModalScreenAtom` | 나가기 모달 상태 |
| | `isInterviewDoneScreenAtom` | 면접 완료 상태 |
| | `isInterviewStartedScreenAtom` | 면접 시작 상태(타이머 표시용) |
| | `handleInterviewCleanupScreenAtom` | 클린업 콜백 |
| **녹화** | `isRecordingScreenAtom` | 녹화 중 플래그 |
| | `startRecordingsCallbackScreenAtom` | 녹화 시작 콜백 |
| | `isFinishedInitialSettingsScreenAtom` | 초기 설정 완료 플래그 |
| **채팅** | `getInterviewHistoryScreenAtom` | 면접 이력 취득 함수 |
| **영상** | `isVHSpeakingScreenAtom` | VH 발화 상태(마이크 제어) |
| | `canvasStreamScreenAtom` | 사용자 영상 캔버스 스트림 |
| **VH 제어** | `userSendMessageRequestScreenAtom` | 사용자 발화 텍스트 + ID |
| | `cancelRequestIdScreenAtom` | 취소 대상 요청 ID |
| | `isVhNodScreenAtom` | 끄덕임 트리거 |
| | `isStartScreenAtom` | 첫 인사 완료 플래그 |
| | `turnScreenAtom` | 턴 카운트 |
| | `isHumanSpeakingScreenAtom` | 사용자 발화 중 플래그 |
| | `isWatingTimeScreenAtom` | 대기 시간 플래그 |
| | `getCurrentStateScreenAtom` | 상태 머신 getter |
| | `transitionScreenAtom` | 상태 전이 함수 |
| | `addMessageToHistoryScreenAtom` | 이력 추가 함수 |

### 현재의 기술적 특징

**Server Component + Client Component 분리:**
- `VirtualHumanViewerV2` 는 Server Component. props로 `VhOrchestratorConfig` 와 `VhRenderingConfig` 를 받음
- `VhRenderingWrapper` 는 `dynamic()` + `ssr: false` 로 지연 로딩(Three.js 의 SSR 회피)
- `VhOrchestrator` 는 headless Client Component(returns null). 시각적 렌더링은 하지 않음

**VhOrchestrator → VhRenderingWrapper 의 atom 연결:**
- `vhAnimationRequestAtom` 으로 애니메이션 요청을 단방향 전달
- `isVHSpeakingAtom` 으로 발화 상태를 동기화(interview-screen-atoms 에서 미러링)
- `isSidebarOpenAtom` 으로 리사이즈 이벤트를 트리거

**VhRenderingWrapper → VrmViewerV2 의 ref 브리지:**
- atom 값의 변경을 `useEffect` 로 감지해 VrmViewerV2 의 ref 메서드를 호출
- `setRequest()`: 애니메이션 요청 적용
- `setIsVHSpeaking()`: 발화 상태 갱신
- `resize()`: Canvas 리사이즈

**VrmViewerV2 의 리렌더링 방지:**
- `React.memo` + `forwardRef` 로 props 변경에 의한 리렌더링을 억제
- `isVHSpeaking` 을 `useRef` 로 관리해 animate() 의 의존 배열에서 제외
- 부모로부터의 제어는 모두 `VrmViewerV2Ref` 의 명령형 인터페이스 경유

**InterviewScreen 의 Manager 패턴:**
- `InterviewScreenV2STTClient` 가 atom에 동적 상태를 씀(returns null)
- 각 Manager 가 필요한 atom만 구독해 독립적으로 렌더링
- Manager 간은 atom을 거친 느슨한 결합. 직접적인 props 전달 없음

**재생 가드(handleVrmAnimation):**
- `VhOrchestrator` 내의 `handleVrmAnimation` 에서 `isHumanSpeaking`, `isWaitingTime`, `getCurrentState()` 를 체크
- 재생 가능할 때만 `vhAnimationRequestAtom` 에 씀

### 설계 판단의 근거(중개인 모델)

아래는 언뜻 「과제」로 보이지만, 중개인 모델에서는 **올바른 배치** 다.

| 항목 | 현재 구현 | 옳은 이유 |
|------|-----------|-----------|
| 상태 머신의 위치 | InterviewScreenClient 가 소유하고, `transitionScreenAtom` / `getCurrentStateScreenAtom` 을 통해 VhOrchestrator 에 전달 | 턴 관리는 중개인(사회자)의 책임 |
| `addMessageToHistoryScreenAtom` | InterviewScreenClient 가 이력 관리 함수를 제공 | 대화 기록은 중개인이 관리한다 |
| `isVhNodScreenAtom` | InterviewScreenClient 가 끄덕임 트리거를 씀 → VhOrchestrator 가 읽음 | 「지금 끄덕이게 하자」는 중개인의 판단 |
| `isHumanSpeakingScreenAtom` / `isWatingTimeScreenAtom` | InterviewScreenClient 가 관리하고 VhOrchestrator 가 재생 가드에서 참조 | 사람 측 상태는 중개인이 파악하는 정보 |
| 재생 가드(handleVrmAnimation) | VhOrchestrator 가 중개인의 상태를 확인해 재생 가능 여부를 판단 | 뇌가 중개인에게 「지금 말해도 됩니까?」라고 확인하는 구도 |

### 향후 개선 후보(VH 내부)

| 항목 | 상세 | 이점 |
|------|------|---------|
| 큐의 atom화 | `useDialogueRequestQueue` 가 useState 로 관리 → atom으로 이행 | VH 내부의 상태 관리를 통일 |
| `playbackCompleteAtom` | onEnded 콜백 → atom 통지로 변경 | 몸→뇌 의존을 atom으로 통일 |
| VrmViewerV2 의 ref 폐지 | VrmViewerV2 가 atom을 직접 구독 | atom→ref 브리지가 불필요해짐 |

---

## Before: 분리 전 데이터 플로

### PR #3214 시점(Orchestrator 패턴 도입 직후)

InterviewScreen 에서 Rendering 으로의 직접적인 atom 연결이 다수 존재했다.

```mermaid
graph LR
    subgraph IS["InterviewOrchestrator<br/>(interview-screen)"]
        IS_W["쓰기"]
    end

    subgraph TH["VhThinking<br/>(thinking)"]
        TH_W["쓰기"]
    end

    subgraph RD["VirtualHumanRendering<br/>(rendering)"]
        RD_R["읽기"]
    end

    IS_W -->|isVHSpeakingAtom| RD_R
    IS_W -->|isVhNodAtom| RD_R
    IS_W -->|isHumanSpeakingAtom<br/>store.get| RD_R
    IS_W -->|isWaitingTimeAtom<br/>store.get| RD_R
    IS_W -->|userSendMessageRequestAtom| TH
    IS_W -->|cancelRequestIdAtom| TH
    IS_W -->|turnCountAtom| TH
    IS_W -->|isFinishedInitialSettingsAtom| TH
    IS_W -->|orchestratorBridgeAtom| TH
    IS_W -->|orchestratorBridgeAtom| RD_R

    TH_W -->|dialogueQueueAtom| RD_R
    TH_W -->|ignoreRequestIdsAtom| RD_R
    TH_W -->|isInterviewStartedAtom| IS

    RD -->|bridge.transition| IS
    RD -->|bridge.addMessageToHistory| IS
```

**문제점:**
- InterviewScreen → Rendering 에 4개의 직접 연결(`isVHSpeaking`, `isVhNod`, `isHumanSpeaking`, `isWaitingTime`)
- Rendering → InterviewScreen 에 `bridge` 를 통한 역방향 연결(`transition`, `addMessageToHistory`)
- `orchestratorBridgeAtom` 이 Thinking 과 Rendering 양쪽에 흘러감
- 3자 간에 atom이 양방향으로 오가서 데이터 플로를 파악하기 어려움

### 현재 구현에서 해소된 것

| Before 의 문제 | 현재 상태 |
|-------------|-----------|
| 49개의 props | VhOrchestratorConfig(9항목) + VhRenderingConfig(4항목)로 집약 |
| InterviewScreen → Rendering 의 직접 연결 | VH 내부 atom(3개)으로 중간 레이어를 끼워, Rendering 은 interview-screen-atoms 를 직접 참조하지 않음 |
| `orchestratorBridgeAtom` | 폐지. 개별 atom(`transitionScreenAtom` 등)으로 분해 |
| 거대한 Client Component(InterviewScreen) | Server Component 레이아웃 + Client(returns null) + Manager 패턴으로 분리 |

---

## 각 레이어의 책임(확정)

### InterviewScreenClient(중개인 / 사회자)

**알고 있는 것:** 대화의 진행 상태, 사람의 입력 장치, 화면 레이아웃
**몰라도 되는 것:** 대화 API 호출 방법, VRM 애니메이션 제어

| 책임 | 구체적인 처리 |
|------|------------|
| 대화 턴 관리 | 상태 머신(IDLE → USER_SPEAKING → VH_PROCESSING → VH_SPEAKING → ...) |
| 사용자 음성 캡처 | STT (useSpeechToText) 로 텍스트화해 AI의 뇌에 전달 |
| 발화 판정 | 사용자 발화의 충분성 체크 (isSpeechContentSufficient) |
| 타이머 제어 | 침묵 감지(7.5초), 발화 종료 대기(1.3초), 끄덕임 트리거(100ms) |
| 끄덕임 지시 | 침묵을 감지해 `isVhNodScreenAtom` 으로 AI의 뇌에 끄덕임을 지시 |
| 면접 이력 | 메시지 기록 (addMessageToHistory) |
| 녹화 관리 | 화면 녹화·사용자 영상 녹화의 시작/정지/청크 업로드 |
| UI 레이아웃 | 헤더, 채팅 사이드바, 비디오 박스, 모달 배치 |
| 마이크 제어 | VH 발화 상태(`isVHSpeakingScreenAtom`)를 보고 마이크를 뮤트/언뮤트 |
| 면접 라이프사이클 UI | 시작 모달, 종료 확인 모달, 완료 모달의 표시 제어 |

### VhOrchestrator(AI의 뇌)

**알고 있는 것:** 대화 API, 음성 합성, 요청 조립 방법
**몰라도 되는 것:** 대화의 턴 관리, VRM 렌더링 방법, UI 레이아웃

| 책임 | 구체적인 처리 |
|------|------------|
| 대화 생성 | 대화 API 호출 (getDialogueRequest), TTS 음성 합성 (synthesizeAudioBuffer) |
| 큐 관리 | 요청 큐잉, 취소 처리 (ignoreRequestIds) |
| 끄덕임 생성 | 중개인의 트리거를 받아 끄덕임 요청을 생성 |
| 재생 가드 | 중개인의 상태(`isHumanSpeaking`, `getCurrentState`)를 확인해 재생 가능 여부를 판단 |
| 상태 전이 보고 | 중개인에게 `transition()` 으로 재생 시작/완료를 통지 |
| VH 내부 atom 쓰기 | `vhAnimationRequestAtom` 으로 AI의 몸에 요청을 전달 |

### VhRenderingWrapper(AI의 몸)

**알고 있는 것:** VRM/Sound 재생 방법뿐
**몰라도 되는 것:** 왜 그 애니메이션을 재생하는지, 대화의 상태, API

| 책임 | 구체적인 처리 |
|------|------------|
| 애니메이션 실행 | VrmViewerV2 또는 SoundOnlyViewer 에 요청을 전달 |
| atom → ref 브리지 | `vhAnimationRequestAtom` → `vrmViewerRef.setRequest()` |
| 재생 완료 통지 | VrmViewerV2 의 onEnded 콜백을 거쳐 뇌에 완료를 알림 |

---

## 구현상의 검토 사항

### 해결 완료

| 검토 사항 | 해결 방법 |
|---------|---------|
| VH 고유 atom 배치 | `v2/engine1-viewer/atoms.ts` 에 3개의 VH 내부 atom을 배치. interview-screen-atoms 와는 독립 |
| ref 공유의 해결책 | VH 내부 atom(`vhAnimationRequestAtom`)을 중간 레이어로 채용. VhOrchestrator 가 atom에 쓰고 VhRenderingWrapper 가 읽음 |
| Server Component화 | `VirtualHumanViewerV2` 를 Server Component 화. `VhRenderingWrapper` 는 `dynamic()` + `ssr: false` 로 지연 로딩 |
| InterviewScreen 의 비대화 | Manager 패턴으로 UI를 분리. atom을 거쳐 느슨한 결합으로 통신 |
| 상태 머신의 위치 | 중개인 모델에 따라 InterviewScreenClient 가 소유하는 것이 옳다고 판단. 이동 불필요 |
| 재생 가드의 위치 | VhOrchestrator 가 중개인의 상태를 확인해 판단하는 것은 「뇌가 사회자에게 확인하는」 구도이므로 정당 |

### 향후 개선 후보(VH 내부만)

모두 VH 내부(뇌↔몸)의 통신 개선이며, 중개인과의 관계에는 영향이 없다.
우선도는 낮고, 기능을 추가하는 시점에 함께 실시하는 것이 타당.

**`playbackCompleteAtom` 도입:**
현재는 onEnded 콜백을 DialogueRequest 에 담아 VrmViewerV2 → VhOrchestrator 로 완료를 통지.
atom화하면 몸→뇌의 의존 방향이 atom으로 통일된다.

```typescript
// 설계안
export const playbackCompleteAtom = atom<{
  requestId: string;
  isFinished: boolean;
} | null>(null);
```

**`useDialogueRequestQueue` 의 atom화:**
현재는 useState 로 관리. atom으로 이행하면 VH 내부의 상태 관리가 Jotai로 통일된다.

**VrmViewerV2 의 ref 폐지:**
VrmViewerV2 가 atom을 직접 구독하면 VhRenderingWrapper 의 atom→ref 브리지가 불필요해진다.

---

## 구현 로드맵

### Phase 1: hooks 분리 + ref 연결(완료)

- [x] VrmViewerV2 를 shared/v2 에 작성(PR #3279)
- [x] VirtualHumanViewerV2 를 features/v2 에 작성(PR #3279)
- [x] useCreateAnimationRequest 를 독립 hook으로 분리(PR #3281)
- [x] ref를 통한 명령형 갱신 패턴 확립(VrmViewerV2Ref)
- [x] 큐 모니터링 안정화(useRef 로 함수 참조를 고정)

### Phase 2: atom화 + 컴포넌트 분리 + Server Component화(완료)

- [x] `atoms.ts` 작성(vhAnimationRequestAtom, isVHSpeakingAtom, isSidebarOpenAtom)
- [x] VhOrchestrator 분리(headless Client Component, returns null)
- [x] VhRenderingWrapper 분리(atom → ref 브리지)
- [x] VirtualHumanViewerV2 를 Server Component 화
- [x] VhOrchestratorConfig / VhRenderingConfig 로 props 를 타입 안전하게 정리
- [x] VhRenderingWrapper 를 `dynamic()` + `ssr: false` 로 지연 로딩
- [x] v1 VirtualHumanViewer 를 v2 VhOrchestrator/VhRenderingWrapper 로 교체
- [x] InterviewScreen 의 Manager 패턴 분리
  - [x] HeaderPanelManager(헤더 + 나가기 버튼)
  - [x] ConfirmModalManager(모달 통합)
  - [x] ChatSidebarManager(채팅 이력)
  - [x] VideoBoxManager(사용자 영상 + 마이크 제어)
  - [x] OverlayUIManager(배경 이미지 + 경과 시간 + 면접관 이름)
- [x] interview-screen-atoms.ts 로 Manager 간 통신을 atom화
- [x] InterviewScreen 의 Server Component / Client Component 분리

### Phase 3: VH 내부 통신 개선(향후·낮은 우선도)

중개인 모델을 검토한 결과, Phase 3 의 대부분(상태 머신 이동, bridge atom 폐지 등)은 **불필요** 하다고 판단.
남는 것은 VH 내부(뇌↔몸)의 통신 개선뿐. 기능을 추가하는 시점에 함께 실시한다.

- [ ] `playbackCompleteAtom` 도입(onEnded 콜백 → atom 통지)
- [ ] `useDialogueRequestQueue` 를 atom 기반으로 이행
- [ ] VrmViewerV2 가 atom을 직접 구독(ref 인터페이스 폐지)

**Phase 3 에서 제외한 항목(중개인 모델에 따라 불필요하다고 판단):**
- ~~상태 머신을 VhOrchestrator 로 이동~~ → 중개인의 책임
- ~~`transitionScreenAtom` / `getCurrentStateScreenAtom` 폐지~~ → 중개인→뇌로의 지시 경로로서 정당
- ~~`addMessageToHistoryScreenAtom` 폐지~~ → 중개인이 대화 기록을 관리
- ~~`isVhNodScreenAtom` 폐지~~ → 중개인이 끄덕임 타이밍을 판단
- ~~`isHumanSpeakingScreenAtom` / `isWatingTimeScreenAtom` 의 내부화~~ → 사람 측 상태는 중개인이 파악
