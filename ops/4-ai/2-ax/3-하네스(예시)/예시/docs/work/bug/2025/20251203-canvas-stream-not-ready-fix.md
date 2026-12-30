# Canvas Stream Not Ready 오류 수정

## 개요

녹화를 시작할 때 「Canvas stream not ready」 오류가 발생해 면접을 진행할 수 없게 되는 문제의 수정.

## 관련

- spike PR: https://github.com/company1/app1-frontend/pull/2130
- fix PR: https://github.com/company1/app1-frontend/pull/2135
- fix 브랜치: `fix/canvas-stream-not-ready-retry`

## 문제 상세

### 오류 로그

```
녹화 시작 오류: Error: Canvas stream not ready
    at eval (use-user-video-recording.hook.ts:31:13)
    at eval (use-user-video-recording.hook.ts:45:36)
    at calllback (interview-screen.tsx:661:13)
    at handleAccept (start-recording-modal.tsx:16:5)
```

### 발생 지점

`src/components/contents/interview-screen/hooks/use-user-video-recording.hook.ts`

### 근본 원인

1. **SelfieSegmentation(배경 블러) 초기화에 시간이 걸림**

   - WASM/모델 다운로드: 2-10초(네트워크에 의존)
   - JIT 컴파일 + GPU 초기화: 1-3초
   - 합계: 최소 3초, 최대 10초 이상

2. **녹화 시작 타이밍이 너무 이름**

   - StartRecordingModal에서 「허가」를 클릭하면 즉시 `startRecording()`이 호출됨
   - `canvasStream`이 아직 `null`이면 오류 발생

3. **Stale Closure 문제**
   - `useCallback`에 캡처된 `canvasStream`은 함수 실행 중에 외부에서 state가 갱신되어도 이전 값을 계속 참조
   - 단순 재시도로는 해결 불가

### 처리 흐름

```
면접 화면 표시
  ↓
VideoBox 마운트
  ↓
SelfieSegmentation 초기화 시작 (3-10초 소요)
  ↓                              ↓
[초기화 중...]              StartRecordingModal 표시
  ↓                              ↓
[아직 초기화 중...]          사용자가 「허가」 클릭
  ↓                              ↓
[canvasStream = null]      startUserVideoRecording() 호출
                                 ↓
                           ERROR: Canvas stream not ready
```

## 해결책

### 방침

1. `canvasStreamRef`를 추가해 최신 값을 항상 참조할 수 있게 한다(Stale Closure 문제 해결)
2. `useEffect`로 props→ref 동기화를 추가
3. `getCombinedStream` 안에서 ref.current를 참조하도록 수정
4. 지수 백오프를 통한 재시도(최대 5초)
5. 타임아웃 시에는 배경 블러 없이 녹화 시작(폴백)

### 수정 내용

**파일**: `src/components/contents/interview-screen/hooks/use-user-video-recording.hook.ts`

```typescript
// canvasStream을 ref로 보관(Stale Closure 문제를 피하기 위해)
const canvasStreamRef = useRef<MediaStream | null | undefined>(canvasStream);

// props 변경을 ref에 동기화
useEffect(() => {
  canvasStreamRef.current = canvasStream;
}, [canvasStream]);

const getCombinedStream = useCallback(async (): Promise<MediaStream> => {
  const audioTracks = userStream.getAudioTracks();

  if (audioTracks.length > 0) {
    const micStream = new MediaStream(audioTracks);
    const micSource = audioContext.createMediaStreamSource(micStream);
    micSource.connect(recordDest);
  }

  // Canvas stream이 준비될 때까지 재시도하며 대기(배경 블러 초기화에 시간이 걸리므로)
  // 지수 백오프: 0.1s, 0.2s, 0.4s, 0.8s, 1.6s, 3.2s... 최대 5초
  const MAX_WAIT_TIME_MS = 5000;
  const INITIAL_INTERVAL_MS = 100;
  let elapsedTime = 0;
  let retryInterval = INITIAL_INTERVAL_MS;
  let retryCount = 0;

  while (elapsedTime < MAX_WAIT_TIME_MS) {
    const currentStream = canvasStreamRef.current;
    if (currentStream && currentStream.getVideoTracks().length > 0) {
      break;
    }
    retryCount++;
    console.log(
      `[Recording] Waiting for canvas stream... (retry ${retryCount}, next wait: ${retryInterval}ms, elapsed: ${elapsedTime}ms)`,
    );
    await new Promise((resolve) => setTimeout(resolve, retryInterval));
    elapsedTime += retryInterval;
    retryInterval = Math.min(retryInterval * 2, MAX_WAIT_TIME_MS - elapsedTime); // 지수 증가
  }

  const finalStream = canvasStreamRef.current;
  let videoTracks: MediaStreamTrack[];

  if (finalStream && finalStream.getVideoTracks().length > 0) {
    // Canvas stream 준비 완료 → 배경 블러 있음
    videoTracks = finalStream.getVideoTracks();
    console.log('[Recording] Using canvas stream for video (with background blur)');
  } else {
    // Canvas stream 타임아웃 → 배경 블러 없이 폴백
    videoTracks = userStream.getVideoTracks();
    console.warn('[Recording] Canvas stream timeout - falling back to original video (no blur)');
  }

  return new MediaStream([...videoTracks, ...recordDest.stream.getAudioTracks()]);
}, [userStream, audioContext, recordDest]); // canvasStream을 의존성에서 제외
```

### 파라미터

| 파라미터           | 값          | 설명                                  |
| ------------------ | ----------- | ------------------------------------- |
| MAX_WAIT_TIME_MS   | 5000ms      | 최대 대기 시간(5초)                   |
| INITIAL_INTERVAL_MS | 100ms      | 첫 재시도 간격                        |
| 재시도 간격        | 지수 백오프 | 0.1s → 0.2s → 0.4s → 0.8s → 1.6s → ... |
| 폴백               | 있음        | 타임아웃 시에는 배경 블러 없이 녹화   |

## 구현 절차

- [x] main에서 fix 브랜치 생성
- [x] canvasStreamRef 추가
- [x] useEffect로 props → ref 동기화 추가
- [x] getCombinedStream 안에서 ref.current를 참조하도록 수정
- [x] 테스트 실행·동작 확인(5초 지연으로 재시도 동작 확인 완료)
- [x] PR 생성
- [x] 지수 백오프로 변경(0.1s, 0.2s, 0.4s...)
- [x] 최대 대기 시간을 5초로 단축
- [x] 타임아웃 시 폴백(배경 블러 없이 녹화) 추가

## 테스트 계획

1. **기존 테스트**: `npm run test -- use-user-video-recording.hook.test.ts` → 6건 통과
2. **로컬 동작 확인**:
   - video-box.tsx에 지연을 추가해 테스트
   - **5초 이내의 지연**: 지수 백오프로 재시도한 뒤 배경 블러가 있는 상태로 녹화 시작
     ```
     [Recording] Waiting for canvas stream... (retry 1, next wait: 100ms, elapsed: 0ms)
     [Recording] Waiting for canvas stream... (retry 2, next wait: 200ms, elapsed: 100ms)
     [Recording] Waiting for canvas stream... (retry 3, next wait: 400ms, elapsed: 300ms)
     ...
     [Recording] Using canvas stream for video (with background blur)
     ```
   - **5초를 넘는 지연**: 타임아웃 후 배경 블러 없이 녹화 시작(폴백)
     ```
     [Recording] Waiting for canvas stream... (retry 1, next wait: 100ms, elapsed: 0ms)
     ...
     [Recording] Canvas stream timeout - falling back to original video (no blur)
     ```
   - GCS에 업로드된 동영상에서 블러 유무를 확인

## 수정 대상 파일

| 파일                                                                              | 변경 내용                                          |
| --------------------------------------------------------------------------------- | -------------------------------------------------- |
| `src/components/contents/interview-screen/hooks/use-user-video-recording.hook.ts` | canvasStreamRef 추가 + 지수 백오프 + 폴백 |

## 대안(검토 완료)

1. **StartRecordingModal 쪽에서 대기**: UI가 멈춘 것처럼 보임 → 미채택
2. **canvasStream 준비 완료까지 모달 숨김**: UX 악화 → 미채택
3. **폴백(배경 블러 없음)**: 5초 타임아웃 후의 폴백으로 채택
4. **단순 재시도(ref 없음)**: Stale Closure 문제로 동작하지 않음 → 미채택
5. **고정 간격 재시도(500ms × 60회)**: 30초는 너무 긺 → 지수 백오프(최대 5초)로 변경
