# Google STT 「무응답」 버그 조사 리포트

**조사일**: 2026-02-10
**브랜치**: `docs/fix-stt-silence`
**보고자**: Claude Code

## 1. 개요

AI 면접 시스템에서 사용자 발화 후 VH(Virtual Human)가 응답하지 않는 「무응답」 상태가 발생하는 버그를 조사했다.

### 재현 상황
- 사용자가 「그럼 이야기를 다시 시작해 볼게요」라고 말하고 발화 종료
- 36초 동안 VH 응답 없음
- 사용자가 「안 되네요. 완전히 무응답이 돼 버렸어요.」라고 발언

## 2. 조사 대상 로그

| 파일 | 내용 |
|----------|------|
| `.claude/logs/backend.log` | 백엔드 로그 |
| `.claude/logs/localhost-1770650116994_before.log` | 프론트엔드 로그(문제 발생 전) |
| `.claude/logs/localhost-1770650273469_after.log` | 프론트엔드 로그(문제 발생 후) |

## 3. 확인된 에러

### 3.1 Google STT 스트리밍 제한 에러

```
Recognition error: 400 Exceeded maximum allowed stream duration of 305 seconds.
```

- **발생 조건**: Google Speech-to-Text API의 스트림 최대 시간(305초) 초과
- **영향**: 스트림이 강제 종료되고 음성 인식이 정지

### 3.2 음성 타임아웃 에러

```
Recognition error: 400 Audio Timeout Error: Long duration elapsed without audio. Audio should be sent close to real time.
```

- **발생 조건**: 음성 데이터가 실시간으로 전송되지 않는다
- **영향**: STT 스트림 타임아웃

### 3.3 recognizerReady=false에 의한 음성 전송 건너뜀

```
[VTT-DEBUG] 음성 데이터 전송을 건너뜀: {dataSize: 1947, websocketState: 1, recognizerReady: false}
```

- **발생 조건**: 에러 발생 후 `recognizerReady` 플래그가 복구되지 않는다
- **영향**: WebSocket 연결이 있어도 음성 데이터가 전송되지 않는다

## 4. VH 발화가 시작되지 않는 근본 원인

### 4.1 타임라인 분석

```
00:11:55.382 - generate requestIdRef mlfb8qnqmq2olb2caz  ← requestId 생성(1회만)
00:11:59.845 - createSendMessageRequest → cancelRequestId 설정 → ignore
00:12:15.310 - createSendMessageRequest → cancelRequestId 설정 → ignore
00:12:19.122 - createSendMessageRequest → cancelRequestId 설정 → ignore
00:12:21.341 - createSendMessageRequest → cancelRequestId 설정 → ignore
00:12:32.235 - createSendMessageRequest → 백엔드에서 requestIndex=9로 처리 성공

(3분 30초 공백)

00:16:02.206 - createSendMessageRequest mlfb8qnqmq2olb2caz  ← 같은 requestId
00:16:02.207 - VH_PROCESSING → VH_START_SPEAKING_BRIEF → VH_STOPS_SPEAKING_BRIEF  ← 순식간에 전이

(36초 동안 VH 응답 없음)

00:16:38.117 - cancelRequestId 설정 → 사용자 끼어들기로 취소
00:16:41.843 - 새 요청 전송(사용자 발화 「안 되네요. 완전히 무응답이 돼 버렸어요」 포함)
```

### 4.2 requestId 생성 타이밍 문제

**문제 지점**: `interview-screen.tsx:482`

```typescript
addStateCallback(states.USER_SPEAKING, () => {
  requestIdRef.current = generateUniqueId();  // ← USER_SPEAKING 상태일 때만 생성
});
```

- `requestIdRef`는 `USER_SPEAKING` 상태에 진입할 때만 새 ID가 생성된다
- 사용자가 계속 이어서 말하면 같은 requestId가 4분 넘게 재사용된다
- 00:11:55에 생성된 `mlfb8qnqmq2olb2caz`가 00:16:02까지 계속 재사용됐다

### 4.3 취소 경합

**문제 지점**:
- `interview-screen.tsx:489-490`
- `engine1-viewer.tsx:160-164`
- `use-dialogue-request-queue.hook.ts:13`

```typescript
// interview-screen.tsx:489-490
addStateCallback(states.USER_INTERRUPTS, () => {
  setCancelRequestId(requestIdRef.current);  // ← 취소 설정
});

// engine1-viewer.tsx:160-164
useEffect(() => {
  if (cancelRequestId) {
    setIgnoreRequestId(cancelRequestId);  // ← ignore 목록에 추가
  }
}, [cancelRequestId, setIgnoreRequestId]);

// use-dialogue-request-queue.hook.ts:13
const getAllDialogueRequests = useCallback((): DialogueRequest[] => {
  return requestsQueue.filter((req) => !ignoreRequestIds.includes(req.id));  // ← 필터로 제외
}, [requestsQueue, ignoreRequestIds]);
```

**영향**:
1. `USER_INTERRUPTS` 상태에서 `cancelRequestId`가 설정된다
2. 그 requestId가 ignore 목록에 추가된다
3. 같은 requestId로 새 요청을 보내도 이미 ignore 목록에 들어 있어 필터로 제외된다
4. 결과적으로 백엔드로의 새 요청(requestIndex=10)이 전송되지 않았다

**상세 흐름도**:

```
┌─────────────────────────────────────────────────────────────────────────┐
│ 1. USER_INTERRUPTS 상태로 전이(사용자가 VH 발화 전에 말하기 시작)       │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│ 2. interview-screen.tsx:489-490                                         │
│    setCancelRequestId(requestIdRef.current)                             │
│    → cancelRequestId = "mlfb8qnqmq2olb2caz"                             │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│ 3. engine1-viewer.tsx:159-164                                     │
│    useEffect(() => {                                                    │
│      if (cancelRequestId) {                                             │
│        setIgnoreRequestId(cancelRequestId);  ← ignore 목록에 추가       │
│      }                                                                  │
│    }, [cancelRequestId]);                                               │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│ 4. use-dialogue-request-queue.hook.ts:16-18                             │
│    const addIgnoreRequestId = useCallback((requestId) => {              │
│      setIgnoreRequestIds((prev) => [...prev, requestId]);               │
│    });                                                                  │
│    → ignoreRequestIds = ["mlfb8qnqmq2olb2caz"]                          │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│ 5. 다음 요청 전송 시                                                    │
│    use-dialogue-request-queue.hook.ts:12-14                             │
│    getAllDialogueRequests() {                                           │
│      return requestsQueue.filter(                                       │
│        (req) => !ignoreRequestIds.includes(req.id)  ← 필터로 제외       │
│      );                                                                 │
│    }                                                                    │
│    → 같은 ID "mlfb8qnqmq2olb2caz"의 요청은 제외된다                     │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│ 6. 결과: 백엔드에 요청이 전송되지 않는다                                │
│    → VH의 응답이 생성되지 않는다                                        │
│    → 「무응답」 상태 발생                                               │
└─────────────────────────────────────────────────────────────────────────┘
```

### 4.4 백엔드 로그 증거

백엔드에는 `requestIndex=9` 처리만 기록돼 있고, 00:16:02의 새 요청(requestIndex=10이어야 함)은 백엔드에 도달하지 않았다.

## 5. 관련 기술적 제약

### Google Cloud Speech-to-Text API
- 스트림 최대 시간: **305초**
- 실시간 음성 요건: 네트워크 지연 <500ms 가정

### WebSocket
- Keep-Alive: 20초마다 ping/pong
- 연결 상태: `readyState=1 (OPEN)`이어도 음성 전송을 건너뛰는 경우가 있다

### MediaRecorder API
- `start(100)`: 100ms마다 ondataavailable 발생
- 비동기 이벤트 구동이라 타이밍 보장 없음

## 6. 근본 원인 정리

| # | 원인 | 영향 수준 | 대상 파일 |
|---|------|-----------|-------------|
| 1 | `recognizerReady` 플래그가 한 번 false가 되면 복구되지 않는다 | 높음 | `use-speech-to-text.hook.ts:588-613` |
| 2 | Google STT 305초 제한에 대한 대응이 없다 | 높음 | 백엔드 쪽 |
| 3 | 비동기 처리로 인한 음성 타임아웃 | 중간 | `use-speech-to-text.hook.ts:591-607` |
| 4 | WebSocket 재연결이 불완전 | 중간 | `use-speech-to-text.hook.ts:616-623` |
| **5** | **requestId가 갱신되지 않고 재사용되어 취소 경합 발생** | **높음** | **`interview-screen.tsx:482, 489-490`** |

## 7. 해결책 후보

### 단기 대응(우선순위: 높음)

#### 7.1 requestId를 매번 갱신
```typescript
// interview-screen.tsx
const createSendMessageRequest = useCallback((message: string) => {
  const newRequestId = generateUniqueId();  // ← 매번 새 ID 생성
  requestingIdRef.current = newRequestId;
  // ...
}, []);
```

#### 7.2 에러 후 recognizerReady 플래그 자동 리셋
```typescript
// use-speech-to-text.hook.ts
if (data.type === 'error') {
  if (data.message.includes('StreamLimitExceeded') ||
      data.message.includes('AudioTimeoutError')) {
    recognizerReadyRef.current = false;
    websocketRef.current?.close();
    setTimeout(() => initializeWebSocket(), 500);  // 자동 재연결
  }
}
```

### 중기 대응(우선순위: 중간)

#### 7.3 305초 제한 도달 시 스트림 재시작
- 백엔드: 300초 도달 시 클라이언트에 `StreamLimitApproaching` 통지
- 프론트엔드: 통지를 받으면 스트림 재시작

#### 7.4 취소 경합 방지
- ignore 목록에서 해당 ID를 삭제하는 시점 재검토
- 요청 전송 후 취소 유예 시간 설정

### 장기 대응(우선순위: 낮음)

#### 7.5 AudioWorklet 전환
- MediaRecorder + FileReader → AudioWorklet + 직접 바이너리 전송
- 별도 스레드에서 처리해 타이밍 문제를 해소

## 8. 대상 파일 목록

| 파일 | 역할 | 문제 해당 지점 |
|---------|------|-------------|
| `src/components/contents/interview-screen/v2/interview-screen.tsx` | 면접 화면(v2) | 165-168, 229-250, 400-520번째 줄 |
| `src/components/contents/interview-screen/v2/hooks/use-speech-to-text.hook.ts` | STT 구현(v2) | 588-613, 616-623번째 줄 |
| `src/components/features/engine1-viewer/engine1-viewer.tsx` | VH 뷰어 | 150-164번째 줄 |
| `src/components/features/engine1-viewer/hooks/use-dialogue-request-queue.hook.ts` | 요청 큐 관리 | 12-14, 16-18번째 줄 |

## 9. 다음 단계

1. **단기 대응 구현**: requestId 매번 갱신과 recognizerReady 플래그 자동 리셋
2. **테스트**: 장시간 면접 시나리오에서 동작 확인
3. **모니터링 강화**: Google STT 에러 상세 로그 기록

---

**관련 Issue**: 없음(신규 발견)
**관련 PR**: 없음
