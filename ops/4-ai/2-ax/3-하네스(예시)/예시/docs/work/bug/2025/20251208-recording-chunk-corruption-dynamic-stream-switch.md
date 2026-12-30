# 버그 조사 - 동적 스트림 전환으로 인한 녹화 청크 손상

## Issue 정보

- **브랜치**: `docs/fail-to-record-video-with-dynamic-stream-changing`
- **제목**: 동적 스트림 전환 구현 후 녹화 청크 손상
- **상태**: 조사 완료, 수정 대기

## 버그 증상

면접 시작 시 녹화 허용 모달을 기다리지 않고 녹화를 시작한 뒤, 나중에 stream을 동적으로(userStream → canvasStream) 전환하도록 구현한 결과, 10초마다 GCS에 업로드되는 청크가 손상된다.

**구체적인 증상**:
- chunk-000만 저장된다(2번째 이후가 없다)
- chunk-000의 동영상 길이가 0초(첫 청크부터 데이터가 비어 있다)
- `[Recording] Switched to canvas stream` 로그는 출력된다

**참고**: 일반 흐름(모달 대기 있음)에서는 약 120개 청크가 정상 저장되고, 합성한 동영상도 정상 재생된다.

## 관련 문서

- 설계 문서: `docs/work/20251203-dynamic-canvas-stream-switch.md`
- 스트림 최적화 계획: `docs/work/plan/2025/20250108-stream-optimization-plan.md`

## 근본 원인

### W3C 사양에 따른 제한

[W3C MediaCapture Record 사양](https://github.com/w3c/mediacapture-record/issues/4)에 따르면:

> **"If at any point, a track is added to or removed from stream's track set, the UA MUST immediately stop gathering data..."**

**트랙이 추가되거나 삭제되면 MediaRecorder가 즉시 데이터 수집을 중단하는** 것이 사양상의 동작이다.

### 문제의 코드

**파일**: `src/components/contents/interview-screen/hooks/use-user-video-recording.hook.ts` 23-44번째 줄

```typescript
// canvasStream이 갱신되면 동적으로 트랙을 전환
useEffect(() => {
  if (!isRecording || !combinedRef.current || hasAppliedBlurRef.current) {
    return;
  }

  if (canvasStream && canvasStream.getVideoTracks().length > 0) {
    const stream = combinedRef.current;
    const oldVideoTrack = stream.getVideoTracks()[0];
    const newVideoTrack = canvasStream.getVideoTracks()[0];

    if (oldVideoTrack && newVideoTrack) {
      stream.removeTrack(oldVideoTrack);  // ← W3C 사양에 따라 데이터 수집 중단
      stream.addTrack(newVideoTrack);
      hasAppliedBlurRef.current = true;
    }
  }
}, [canvasStream, isRecording]);
```

### 문제의 흐름

1. 녹화 시작 시 `canvasStream`이 아직 준비되지 않아 `userStream`으로 MediaRecorder 생성
2. 녹화 시작
3. 수백 밀리초 뒤 `canvasStream` 준비 완료
4. useEffect 트리거 → `removeTrack(old)` / `addTrack(new)` 실행
5. **W3C 사양에 따라 MediaRecorder가 데이터 수집을 중단**
6. 10초 뒤 stop()으로 생성되는 청크는 0초(빈 데이터)

**순서를 바꿔도(addTrack 먼저 → removeTrack 나중) 해결되지 않는다. W3C 사양상의 제한이다.**

### 일반 흐름에서 문제가 생기지 않는 이유

일반 흐름(모달 대기 있음)에서는:
1. 사용자가 모달을 확인하는 동안(수 초) VideoBox가 초기화된다
2. `canvasStream`이 녹화 시작 전에 준비 완료된다
3. `getCombinedStream()`에서 처음부터 `canvasStream`을 사용한다
4. **트랙 전환이 일어나지 않는다** → MediaRecorder 정상 동작

## 수정 방침

**canvasStream 준비가 완료된 뒤 녹화를 시작하는** 것이 유일한 해결책이다.

### 주요 변경점

1. **동적 트랙 전환 삭제** - `removeTrack`/`addTrack`을 하는 useEffect 폐지
2. **canvasStream 대기** - 녹화 시작 시 `canvasStream` 준비를 대기
3. **불필요한 ref 삭제** - `hasAppliedBlurRef`는 불필요해진다

### 수정 대상 파일

| 파일 | 변경 내용 |
|---------|---------|
| `src/components/contents/interview-screen/hooks/use-user-video-recording.hook.ts` | 동적 전환 useEffect 삭제, canvasStream 필수화 |
| `src/components/contents/interview-screen/interview-screen.tsx` | canvasStream 준비 완료를 기다린 뒤 녹화 시작 |

## 참고 링크

- [W3C: MediaRecorder needs to define effect of adding/removing tracks](https://github.com/w3c/mediacapture-record/issues/4)
- [Stack Overflow: Is it possible to change MediaRecorder's stream?](https://stackoverflow.com/questions/57838283/is-it-possible-to-change-mediarecorders-stream)
- [W3C: Add replaceTrack method to MediaStream](https://github.com/w3c/mediacapture-record/issues/167)
- [replaceable-media-recorder library](https://github.com/heesu0/replaceable-media-recorder)
