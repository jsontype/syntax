# 성능 개선

## 목표

저사양 단말(slow 4G / 1Mbps 환경)에서도 화면이 표시되고 기대한 AI 면접 대화가 이루어질 것.

| KPI | 목표값 |
|-----|-------|
| 초기 로딩 속도 | 1s 이내 |
| API 응답 | 2s 이내 |
| 화면 그리기 | 매끄럽게 동작(30fps 유지) |
| 재렌더링 횟수 | 초당 18-108회(현재) → 초당 2-12회(필요 최소한)로 감축 |

재렌더링 횟수는 개선 전후로 계측해 효과를 정량적으로 검증한다. 계측 방법 정비도 이번 작업의 범위에 포함한다.

### 계측 결과(React DevTools Profiler)

**계측 조건:** 15.5초간, 발화하지 않는 상태, InterviewScreenV3VAD

#### Before(현재)

| 지표 | 값 |
|------|-----|
| 커밋 수 | 44회 / 15.5초 |
| 컴포넌트 렌더링 총수 | 1,111회 |
| 초당 렌더링 수 | 70.8회/초 |
| 초당 커밋 수 | 2.8회/초 |

| 컴포넌트 | 렌더링 횟수 | 자체 state 갱신 | 캐스케이드(불필요) |
|-------------|--------------|-------------|-----------------|
| InterviewChat | 124회 | 0회 | 124회(100% 불필요) |
| InterviewScreenV3VAD | 112회 | 44회 | 68회 |
| VideoBox | 74회 | 7회 | 67회 |
| VirtualHumanViewer | 61회 | 6회 | 55회 |
| InterviewVideoBox | 29회 | 9회 | 20회 |
| InterviewHeaderPanel | 24회 | 0회 | 24회(100% 불필요) |
| ExitInterviewConfirmModal | 24회 | 0회 | 24회(100% 불필요) |

→ **1,111회 중 약 85-90%가 불필요한 캐스케이드 재렌더링**
→ 발화하지 않는 상태에서 계측했으므로 발화 중(STT 100-500ms 갱신)에는 더 나빠진다

#### After(이상)

| 컴포넌트 | Before | After(이상) | 감축률 |
|-------------|--------|-------------|-------|
| InterviewChat | 124회 | 0회(state 갱신 없음 → 완전히 건너뜀) | 100% |
| InterviewScreenV3VAD | 112회 | 44회(자체 갱신분만 → Orchestrator 분리로 추가 감축) | 60%+ |
| VideoBox | 74회 | 7회(자체 갱신분만) | 91% |
| VirtualHumanViewer | 61회 | 6회(자체 갱신분만) | 90% |
| InterviewVideoBox | 29회 | 9회(자체 갱신분만) | 69% |
| InterviewHeaderPanel | 24회 | 0회(state 갱신 없음 → 완전히 건너뜀) | 100% |
| ExitInterviewConfirmModal | 24회 | 0회(state 갱신 없음 → 완전히 건너뜀) | 100% |
| **합계** | **1,111회** | **추정 100-150회** | **85-90%** |

1Mbps 환경에서는 1초에 약 125KB밖에 전송할 수 없으므로 SSR화와 에셋 전략 재검토가 필수다.

## 현황 보충

- 면접관 선택 화면에서 `src/hooks/use-interview-preload.hook.ts`로 VRM/VRMA/VAD 모델 등을 프리로드 완료
- `src/components/features/smart-header/smart-header.tsx`에서 헤더의 SSR화를 진행 중
- `src/components/contents/interview-screen/v3/stt/interview-screen.tsx`에서 dynamic import를 사용

## 대상 파일

- `src/app/v2/interview/trial/[sessionId]/page.tsx`
- `src/components/contents/interview-screen/v2/stt/interview-screen.tsx`

## 관련 문서

- [면접 화면 시스템 구성 요소 분석](./20260228-interview-system-architecture.md) - 구성 요소의 전체상, 현재의 연결 맵, 이상적인 연결 맵

## 참고 파일(과거의 성능 관련 조사)

- `docs/work/bug/2026/20260121-memory-leak-investigation.md` - 메모리 누수 조사(Detached WebGL / DOM)
- `docs/work/research/2026/20260121-vrm-viewer-performance-investigation.md` - VRM Viewer 성능 조사
- `docs/work/plan/2026/20260121-camera-utils-performance-optimization.md` - camera_utils.js 성능 최적화
- `docs/work/research/2026/20260121-gc-jsarraybufferdata-investigation.md` - GC / JSArrayBufferData 성능 조사
- `docs/work/research/2026/20260122-detached-dom-cleanup-investigation.md` - Detached DOM 정리 조사
- `docs/work/plan/2025/20250118-mobile-performance-investigation.md` - 모바일판 AI 면접 성능 문제 조사
- `docs/work/plan/2025/20250119-mobile-video-box-performance-investigation.md` - 모바일 동영상 박스의 성능 문제 조사
- `docs/work/plan/2025/20250817-webgl-threejs-mobile-optimization.md` - WebGL·Three.js 모바일 최적화 구현 계획
- `docs/work/plan/2025/20250108-stream-optimization-plan.md` - WebRTC 스트림 최적화 구현 계획
- `docs/work/plan/2025/20250123-vad-separation-design.md` - VAD 로직 분리와 PC/모바일 공존 설계

## 조사 관점

| 조사 내용 | 관련 증상 |
|---------|------------|
| 메모리 누수·상태 누적 | 진행할수록 무거워짐, 화면이 하얘짐 |
| 재렌더링 분석 | 굼뜸, 무거워짐 |
| API 응답~UI 반영 파이프라인 | 굼뜸, 느림 |
| 번들 크기·초기화 흐름 | 로딩이 무거움 |
| 백엔드 API 측 계측 | 느림 |

## 현재 구조

### 페이지와 컴포넌트의 전체상

```
interview-screen/
├── index.ts                    # barrel export(V1/V2/V3 × VAD/STT = 컴포넌트 6개)
├── v1/ (VAD + STT)
├── v2/ (VAD + STT)             # ← 이번 대상
├── v3/ (VAD + STT)
└── hooks/                      # v1/v2/v3 공통 hooks
```

6개 컴포넌트는 거의 같은 743줄짜리 복사본이며, 차이는 vhLogger 등의 추가뿐이다.

### 현재의 렌더링 체인

```
layout.tsx (Server Component)
│  validateSessionAndCookie() → 세션 검증
│  AudioContextProvider → children
│
└── page.tsx ('use client')
    │  useInterviewSession(sessionId) → Redis/Session 조회
    │  useSearchParams() → stt, tts_ver, is_debug
    │  isLoading ? <Loading /> : <InterviewScreen />
    │
    └── InterviewScreenV2STT ('use client', 743줄의 거대 컴포넌트)
        │  hook 11개가 모두 여기서 초기화
        │  useState 10개 이상이 모두 여기 있음
        │
        ├── InterviewHeaderPanel
        ├── VirtualHumanViewer (dynamic import)
        ├── InterviewVideoBoxWithoutVad
        ├── InterviewChat
        ├── StartRecordingModal
        ├── ExitInterviewConfirmModal
        ├── CompletionModal
        ├── ActivityCheckTimer
        └── AutoEndTimer
```

### 현재의 레이아웃

```
+----------------------------------------------------------+
|                   Header (Server)                        |
+----------------------------------------------------------+
|                                                          |
|  +-------------------------+  +----------------------+   |
|  |  Avatar Area (Server)   |  | Transcript Area (S)  |   |
|  |                         |  |                      |   |
|  |  +-------------------+  |  |  +----------------+  |   |
|  |  |  VRM Canvas       |  |  |  | Chat Messages  |  |   |
|  |  |  (Client)         |  |  |  | (Client)       |  |   |
|  |  +-------------------+  |  |  +----------------+  |   |
|  |                         |  |                      |   |
|  |  +-------------------+  |  |                      |   |
|  |  | User Camera       |  |  |                      |   |
|  |  | (Client)          |  |  |                      |   |
|  |  +-------------------+  |  |                      |   |
|  +-------------------------+  +----------------------+   |
|                                                          |
|  Modals (Client, portal)                                 |
|  - StartRecordingModal                                   |
|  - ExitInterviewConfirmModal                             |
|  - CompletionModal                                       |
|                                                          |
|  Timers (Client, invisible)                              |
|  - ActivityCheckTimer                                    |
|  - AutoEndTimer                                          |
|                                                          |
+----------------------------------------------------------+
```

### 페이지 파일의 공통 패턴

모든 버전(v0/v1/v2/v3)의 page.tsx가 같은 구조:

```tsx
'use client';
export default function Page({ params }) {
  const { sessionId } = params;
  const searchParams = useSearchParams();              // 쿼리 파라미터 조회
  const { ...sessionData, isLoading } = useInterviewSession(sessionId);  // Redis 조회
  if (isLoading) return <Loading />;
  const Component = useStt ? STTVariant : VADVariant;  // 조건 분기
  return <Component {...sessionData} />;               // 모든 props를 전달
}
```

layout은 모든 버전 공통의 Server Component:

```tsx
export default async function Layout({ children }) {
  const isValidate = await validateSessionAndCookie();  // 서버 사이드 검증
  if (!isValidate) notFound();
  return <AudioContextProvider>{children}</AudioContextProvider>;
}
```

---

## 코드 조사 결과

### 발견한 치명적 문제

#### 문제 1: 재렌더링 폭풍(🔴 가장 중요)

현재 interview-screen.tsx는 743줄의 거대한 `'use client'` 컴포넌트 하나에 모든 것이 들어 있다.
이 컴포넌트 안의 useState가 갱신될 때마다 **모든 자식 컴포넌트가 재렌더링**된다.

**특히 심각한 hook:**

| Hook | 갱신 빈도 | 영향 |
|------|---------|------|
| `useTimeManager` | **매초** `setElapsedTime` | 매초 컴포넌트 전체가 재렌더링 |
| `useSpeechToText` | **100-500ms마다** `setTranscripting` | 발화 중에는 초당 2-10회 재렌더링 |
| `useScreenRecording` | 10초마다 `setChunks` | 청크를 생성할 때마다 재렌더링 |
| `useUserVideoRecording` | 10초마다 `setChunks` | 위와 동일 |

→ **즉 발화 중에는 초당 2-12회 컴포넌트 트리 전체가 재렌더링된다.**
→ VirtualHumanViewer(Three.js), InterviewVideoBox(카메라), InterviewChat(채팅) 모두가 휘말린다.

#### 문제 2: React.memo를 전혀 쓰지 않음(🔴)

| 컴포넌트 | React.memo | 문제 |
|-------------|-----------|------|
| InterviewHeaderPanel | ❌ | 매초 시간 갱신으로 재렌더링 |
| InterviewChat | ❌ | 애니메이션이 붙은 목록 전체가 다시 그려짐 |
| InterviewVideoBoxWithoutVad | ❌ | 카메라·MediaPipe 처리에 영향 |
| StartRecordingModal | ❌ | 불필요한 재렌더링 |
| ExitInterviewConfirmModal | ❌ | 불필요한 재렌더링 |
| CompletionModal | ❌ | 불필요한 재렌더링 |
| ActivityCheckTimer | ❌ | 불필요한 재렌더링 |
| AutoEndTimer | ❌ | 불필요한 재렌더링 |

VrmViewer 내부는 React.memo가 적용되어 있지만, 부모인 VirtualHumanViewer에 넘기는 props가 매번 새것이라 효과가 적다.

#### 문제 3: 불안정한 props 참조(🟠)

```tsx
// 렌더링마다 새 함수 객체가 생성되는 예
<InterviewHeaderPanel
  onClickExit={function (): void {  // ← 매번 새 함수
    exitTriggerRef.current = 'button';
    setShowExitInterviewConfirmModal(true);
  }}
/>

// getHistory()가 매번 새 객체를 반환
<InterviewChat InterviewHistory={getHistory()} />  // ← 매번 새 객체
```

#### 문제 4: 페이지가 완전히 클라이언트 렌더링(🟠)

```tsx
// page.tsx도 'use client'
'use client';
export default function TrialInterviewPageV2(...) {
  // useInterviewSession(sessionId)으로 Redis에서 데이터 조회
  // → 클라이언트에서 fetch → Loading 표시 → 렌더링
}
```

- HTML은 빈 셸만 전송된다
- 1Mbps 환경에서는 JS 번들 전송만으로 몇 초가 걸린다
- 그동안 화면은 새하얗다

#### 문제 5: 번들의 정적 import 과다(🟡)

VirtualHumanViewer만 dynamic import. 그 외에는 모두 정적 import:
- 모든 모달(처음 표시할 때만 사용)
- 모든 타이머(면접 시작 전까지 불필요)
- InterviewChat(사이드바를 숨긴 기업에는 불필요)
- hook 11개가 모두 마운트 시 초기화

### hooks 재렌더링 영향 맵

```
interview-screen.tsx (초당 2-12회 재렌더링)
│
├─ useTimeManager ──────── setElapsedTime (매초) ──────→ 전체 재렌더링
├─ useSpeechToText ─────── setTranscripting (100-500ms) → 전체 재렌더링
├─ useScreenRecording ──── setChunks (10초마다) ─────────→ 전체 재렌더링
├─ useUserVideoRecording ─ setChunks (10초마다) ─────────→ 전체 재렌더링
├─ useState x 10+ ──────── 각종 상태 갱신 ──────────────→ 전체 재렌더링
│
├─→ InterviewHeaderPanel     (memo 없음 → 매번 다시 그림)
├─→ VirtualHumanViewer       (내부 memo는 있으나 props 23개가 불안정)
├─→ InterviewVideoBoxWithoutVad (memo 없음 → 매번 다시 그림)
├─→ InterviewChat            (memo 없음 → 목록 전체를 다시 그림)
├─→ StartRecordingModal      (memo 없음)
├─→ ExitInterviewConfirmModal (memo 없음)
├─→ CompletionModal          (memo 없음)
├─→ ActivityCheckTimer       (memo 없음)
└─→ AutoEndTimer             (memo 없음)
```

---

## 이상적인 컴포넌트 설계

### 설계 원칙: 갱신 빈도로 컴포넌트를 분리한다

현재 문제는 「매 프레임 갱신되는 것」과 「한 번만 바뀌는 것」이 같은 컴포넌트에 함께 있다는 점이다.
갱신 빈도별로 분리하면 고빈도 갱신이 다른 컴포넌트로 번지지 않는다.

| 갱신 빈도 | 대상 | 분리 위치 |
|---------|------|-------|
| 매 프레임 (60fps) | VRM 애니메이션 루프 | requestAnimationFrame(React 밖) |
| 100-500ms | 음성 인식 중간 결과 | InterviewChat 안에 가둠 |
| 매초 | 경과 시간 표시 | ElapsedTimeDisplay(독립 컴포넌트) |
| 10초마다 | 녹화 청크 | RecordingManager(비표시 컴포넌트) |
| 턴마다 | 대화 상태 전이, 이력 추가 | Jotai atom을 거쳐 필요한 컴포넌트만 |
| 1회 | 세션 정보, 면접관 선택 | Server Component / props |

### 전제: 기존 구조의 제약

- layout은 이미 Server Component (validateSessionAndCookie + AudioContextProvider)
- page.tsx는 `useInterviewSession`(Redis 조회)과 `useSearchParams`를 사용하므로 client가 필요
- interview-screen/은 v1/v2/v3 × VAD/STT = 컴포넌트 6개가 있으며 코드가 거의 동일
- hooks/는 v1/v2/v3 공통(버전 고유인 것은 STT/VAD의 hook뿐)

### 이상적인 렌더링 체인

```
layout.tsx (Server Component) ← 변경 없음
│  validateSessionAndCookie()
│  AudioContextProvider
│
└── page.tsx (Server Component) ← client에서 server로 변경
    │  await getInterviewSession(sessionId) → 서버에서 직접 Redis 조회
    │  searchParams prop → Server Component에서는 기본으로 사용 가능
    │
    └── InterviewScreen (Server Component) ← server로 변경
        │  레이아웃 HTML/CSS만(hook·state를 전혀 갖지 않음)
        │  1Mbps 환경에서도 HTML이 즉시 도착해 화면 틀이 표시됨
        │
        ├── InterviewHeaderPanel (Client, React.memo)
        │   └── props: onClickExit (stable useCallback)
        │   └── 내부에 ElapsedTimeDisplay를 둠(매초 갱신은 여기에 가둠)
        │
        ├── div.avatar-area (Server - HTML/CSS만)
        │   │
        │   ├── VirtualHumanViewer (Client, dynamic import, React.memo)
        │   │   └── atom 경유: conversationState, userSendMessage
        │   │   └── ref 경유: isHumanSpeaking, turn
        │   │   └── props: sessionId, vrmModelUrl 등(불변값만)
        │   │
        │   ├── ElapsedTimeDisplay (Client, 자체 완결)
        │   │   └── 내부 setInterval → 자신만 매초 재렌더링
        │   │
        │   ├── <div>InterviewerName</div> (Server - 정적 HTML)
        │   │
        │   └── InterviewVideoBox (Client, React.memo)
        │       └── atom 경유: isVHSpeaking(mic 제어용)
        │       └── props: username(불변)
        │
        ├── div.transcript-area (Server - HTML/CSS만)
        │   └── InterviewChat (Client, React.memo)
        │       └── atom 경유: interviewHistory
        │       └── 음성 인식 중간 결과는 이 내부에서 구독
        │
        ├── InterviewOrchestrator (Client, 비표시 - return null)
        │   │  대화 로직의 「두뇌」- UI를 전혀 렌더링하지 않음
        │   │  현재 interview-screen.tsx에 있는 모든 로직을 여기에 집약
        │   │
        │   ├── useConversationStateMachine → atom 쓰기
        │   ├── useSpeechToText → atom 쓰기
        │   ├── useSpeechSufficiencyCheck
        │   ├── useInterviewHistory → atom 쓰기
        │   ├── 각종 타이머 관리(ref)
        │   └── 브라우저 뒤로 가기 감지
        │
        ├── RecordingManager (Client, 비표시 - return null)
        │   ├── useScreenRecording → chunks 관리는 내부 ref로 전환
        │   ├── useUserVideoRecording → chunks 관리는 내부 ref로 전환
        │   └── useUploadVideoChunk
        │   → 이 컴포넌트의 재렌더링은 UI에 영향을 주지 않음
        │
        ├── ModalManager (Client, lazy import)
        │   ├── StartRecordingModal (dynamic import)
        │   ├── ExitInterviewConfirmModal (dynamic import)
        │   └── CompletionModal (dynamic import)
        │   └── atom 경유: 각 모달의 표시 상태
        │
        └── TimerManager (Client, 비표시 - return null)
            ├── ActivityCheckTimer
            └── AutoEndTimer
            └── atom 경유: isInterviewStarted
```

**Server Component화에 필요한 변경:**

| 현재 | 변경 후 | 변경 내용 |
|------|-------|---------|
| `useSearchParams()` (client hook) | `searchParams` prop (server) | Next.js App Router의 표준 기능 |
| `useInterviewSession()` (client hook) | `getInterviewSession()` (server function) | Redis 조회를 서버 사이드 함수로 |
| InterviewScreen 안의 11 hooks | InterviewOrchestrator 등으로 이동 | Screen 자체는 HTML/CSS만 |
| InterviewScreen 안의 10+ useState | Jotai atom + 각 자식 컴포넌트 안 | Screen 자체는 state를 갖지 않음 |

**page.tsx Server Component화의 구체적인 대응:**

| 대상 | 현재(Client) | 변경 후(Server) | 비고 |
|------|---------------|----------------|------|
| 쿼리 파라미터 | `useSearchParams()` | `searchParams` prop | App Router 표준. Server Component page 함수의 두 번째 인수 |
| 세션 조회 | `useSession()` (next-auth) | `getServerSession(authConfig)` | feedback-report 등에서 사용 실적 있음 |
| Redis 조회 | `useRedis().getValue()` | `RedisWrapper.get()` | `src/libs/redis-wrapper.ts`가 이미 존재 |
| 체험 세션 | `useTrialSession()` | 서버 사이드의 trial 판정 로직 | 신규 구현 필요(service1 환경 전용) |
| email 해시 | `hashEmail()` (client) | `hashEmail()` (server) | Node.js crypto. 서버에서도 동일 로직으로 동작 |

**InterviewScreen Server Component화의 구체적인 대응:**

| 대상 | 현재 | 변경 후 | 비고 |
|------|------|-------|------|
| hooks 11개 | InterviewScreen 안 | Orchestrator/RecordingManager 등 Client 자식 컴포넌트로 이동 | Screen 자체는 HTML/CSS만 |
| 10+ useState | InterviewScreen 안 | Jotai atom + 각 자식 컴포넌트 안 | Screen 자체는 state를 갖지 않음 |
| Jotai Provider | 필요 없었음 | `<JotaiProvider>` Client Component로 자식을 감쌈 | Server→Client→Server 구조는 Next.js 사양상 context가 투과됨 |
| ref 공유 | props 경유 | Jotai atom화(animation loop 안에서는 `store.get()`으로 동기 읽기) | isHumanSpeakingRef 등 |
| `useSession()`으로 userId | InterviewScreen 안 | page.tsx에서 서버가 조회해 props로 전달 | Server Component화에 따라 자연히 해결 |
| 배경 이미지 | Client 측 inline style | Server Component의 HTML/CSS | 첫 화면 그리기가 빨라짐 |
| 면접관 이름 | Client 측 렌더링 | Server Component의 정적 HTML | 첫 화면 그리기가 빨라짐 |

**리스크와 대책:**

| 리스크 | 영향 | 대책 |
|-------|------|------|
| Trial Mode 대응 | `useTrialSession`은 service1 환경 전용의 복잡한 로직 | 서버 사이드 버전 구현이 필요. 단계적으로 trial 이외부터 착수 |
| Ref→Atom 이전 | VH의 animation loop에서 매 프레임 읽는 값의 동기 읽기 | `store.get(atom)`으로 검증. 성능 문제가 없으면 채택 |
| 20+ 페이지 변경 | 모든 버전의 page.tsx가 영향 | v1/v2/v3 통합을 먼저 해 변경 지점을 모은 뒤 착수 |
| AudioContextProvider | layout(Client)→InterviewScreen(Server)→Client 자식 사이의 context 투과 | Next.js 사양상 동작함. 단 사전에 PoC 검증 실시 |

### 상태 관리 설계

**Jotai Atoms(컴포넌트 간 공유 상태):**

```
// 대화 상태
conversationStateAtom    ← Orchestrator가 씀 → VirtualHumanViewer가 읽음
isVHSpeakingAtom         ← Orchestrator가 씀 → VideoBox, Chat, RecordingManager가 읽음
isUserSpeakingAtom       ← Orchestrator가 씀 → VirtualHumanViewer가 읽음

// 면접 데이터
interviewHistoryAtom     ← Orchestrator가 씀 → InterviewChat이 읽음
currentTurnAtom          ← Orchestrator가 씀 → VirtualHumanViewer가 읽음

// 사용자 메시지 흐름
userSendMessageAtom      ← Orchestrator가 씀 → VirtualHumanViewer가 읽음
cancelRequestIdAtom      ← Orchestrator가 씀 → VirtualHumanViewer가 읽음

// UI 상태
showExitModalAtom        ← Header, BrowserBack이 씀 → ModalManager가 읽음
showCompletionAtom       ← Orchestrator가 씀 → ModalManager가 읽음
isRecordingStartedAtom   ← RecordingManager가 씀 → ModalManager, Orchestrator가 읽음

// 녹화 제어
canvasStreamAtom         ← VideoBox가 씀 → RecordingManager가 읽음
```

**Refs(고빈도 갱신·React 재렌더링 불필요):**

```
isHumanSpeakingRef       고빈도 갱신, VirtualHumanViewer에 ref로 전달
isWaitingTimeRef         고빈도 갱신
isStartRef               면접 시작 플래그
silentTimerRefs          타이머 관리
requestIdRefs            요청 추적
sendMessageRef           메시지 버퍼
```

**로컬 State(컴포넌트 안에 가둠):**

```
ElapsedTimeDisplay:
  elapsedTime            매초 갱신 → 이 컴포넌트만 재렌더링

InterviewChat:
  transcripting          100-500ms 갱신 → 채팅만 재렌더링

RecordingManager:
  chunks, fileIndex      10초마다 → 비표시이므로 재렌더링 비용 제로
```

### React.memo + props 안정화 설계

```
InterviewHeaderPanel: React.memo
  ✅ onClickExit: useCallback(의존성 없음, stable)
  ✅ 시간 표시는 내부의 ElapsedTimeDisplay에 위임
  → 부모가 재렌더링해도 props가 바뀌지 않으면 건너뜀

VirtualHumanViewer: React.memo + dynamic import
  ✅ sessionId, vrmModelUrl, vrmAnimationUrl: 불변값 props
  ✅ sceneType, promptVersion, selectedInterviewerId: 불변값 props
  ✅ conversationState, userSendMessage: atom 경유(props를 거치지 않음)
  ✅ isHumanSpeakingRef, turnRef: ref(참조가 바뀌지 않음)
  → props가 모두 불변이라 마운트 후에는 재렌더링되지 않음

InterviewVideoBox: React.memo
  ✅ username: 불변값
  ✅ onCallback, onCanvasStreamCallback: useCallback(stable)
  ✅ isMicOn: atom 경유로 변경
  → 부모가 재렌더링해도 건너뜀

InterviewChat: React.memo
  ✅ interviewHistory: atom 경유(턴마다 갱신될 때만 재렌더링)
  ✅ transcripting: 내부에서 직접 atom 구독
  → 대화가 진행될 때만 재렌더링
```

### 데이터 흐름도

```
[User Speech]
  → useSpeechToText (Orchestrator 안)
    → transcriptingAtom → InterviewChat(만 재렌더링)
    → sendMessageRef(재렌더링 없음)
      → 발화 판정
      → userSendMessageAtom → VirtualHumanViewer(만 재렌더링)
      → interviewHistoryAtom → InterviewChat(만 재렌더링)

[Timer 1s]
  → ElapsedTimeDisplay 내부 state → ElapsedTimeDisplay(만 재렌더링)

[Recording 10s]
  → RecordingManager 내부 state → fetch upload(UI에 대한 영향 제로)

[Modal 표시]
  → showExitModalAtom → ModalManager(만 재렌더링)
```

### 현재 vs 개선 후의 재렌더링 비교

```
현재: 발화 중 상태 갱신 1회 →
  InterviewHeaderPanel + VirtualHumanViewer + InterviewVideoBox +
  InterviewChat + 모든 Modal + 모든 Timer = 컴포넌트 9개 재렌더링
  × 초당 2-12회 = 초당 18-108회의 불필요한 재렌더링

개선 후: 발화 중 상태 갱신 1회 →
  갱신 대상 atom을 구독하는 컴포넌트 1개만 재렌더링
  × 초당 2-12회 = 초당 2-12회의 필요 최소한 재렌더링
```

### v1/v2/v3 통합에 대해

현재 거의 동일한 컴포넌트 6개(v1/v2/v3 × VAD/STT)가 있다.
위 설계로 이행할 때 공통 부분을 InterviewScreen 하나로 통합하고,
차이(LLM 버전, 음성 인식 방식)는 props/config로 전환하는 구조로 만든다.

```
// 통합 후의 barrel export
export { InterviewScreen } from './interview-screen';

// page.tsx에서의 사용
<InterviewScreen
  promptVersion="v2"
  speechMode="stt"     // or "vad"
  {...sessionData}
/>
```

이로써:
- 6개 파일 × 743줄 = 4,458줄 → 파일 1개 구성으로 통합
- 버그 수정이 한 곳으로 끝남
- 성능 개선도 한 번으로 모든 버전에 적용됨

---

## 개선 방침

### Phase 1: 재렌더링 방지(즉효성 있음·저위험)

**목적:** 「굼뜸」「진행할수록 무거워짐」 해소

- [ ] 모든 자식 컴포넌트에 React.memo 추가
- [ ] useTimeManager의 elapsedTime을 ref 기반으로 바꾸고 시간 표시를 독립 컴포넌트로 분리
- [ ] useSpeechToText의 transcripting을 ref + debounce로 부모에 전파되지 않게 억제
- [ ] InterviewChat에 넘기는 getHistory() 결과를 useMemo로 안정화
- [ ] 콜백 함수를 useCallback으로 안정화(onClickExit 등)
- [ ] VirtualHumanViewer에 넘기는 props 정리(자주 바뀌는 것은 ref화)

### Phase 2: 컴포넌트 분리와 SSR화(중기)

**목적:** 「로딩이 무거움」「화면이 하얘짐」 해소

- [ ] page.tsx를 Server Component로 바꾸고 세션 데이터를 서버에서 조회
- [ ] 레이아웃 셸(Header, Avatar Area 틀, Transcript Area 틀)을 Server Component로
- [ ] 각 Client Component가 독립적으로 Jotai atom을 구독하는 구조로 변경
- [ ] interview-screen.tsx 분할(Avatar 영역, Transcript 영역, Modal 묶음, Timer 묶음)

### Phase 3: 번들 최적화(중기)

**목적:** 1Mbps 환경에서 초기 로딩 1s 이내

- [ ] 모달 묶음을 dynamic import로 변경
- [ ] 타이머 묶음을 dynamic import로 변경
- [ ] InterviewChat을 조건부 dynamic import로 변경
- [ ] 첫 표시에 불필요한 hook의 지연 초기화
- [ ] 번들 크기 분석(`ANALYZE=true npm run build`)으로 현황 파악

### Phase 4: 상태 관리의 근본 개선(장기)

**목적:** 지속적인 30fps 유지

- [ ] 대화 상태를 Jotai atom으로 이전(부모 컴포넌트를 거치지 않음)
- [ ] VRM 그리기 루프와 React 상태의 완전 분리
- [ ] 녹화 청크 관리를 Worker로 이동
- [ ] InterviewChat의 목록 가상화(react-window 등)
