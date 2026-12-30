# FB 리포트 녹화의 배경 블러 수정 - 구현 완료 보고

## 📋 구현 개요

**문제**: FB 리포트의 녹화에서는 면접 중 화면에 표시되던 카메라 영상과 달리 배경 블러가 사라진다

**근본 원인**: 표시 계통과 녹화 계통에서 서로 다른 스트림을 사용
- 면접 중 표시: VideoBox → Canvas(MediaPipe 배경 블러 적용 완료)
- 녹화 처리: useMediaStream(배경 블러 적용 전의 원본 영상)
- FB 리포트: 녹화된 원본 영상을 그대로 재생

## 🔧 구현 내용

### 1. VideoBox 컴포넌트 수정
**파일**: `src/components/shared/video-box/video-box.tsx`

- `onCanvasStreamCallback` 프로퍼티를 추가
- 배경 블러 처리에서 canvas.captureStream(30)을 사용해 스트림 생성
- 첫 렌더링 후 배경 블러가 적용된 Canvas 스트림을 부모에 알림

```typescript
// 새로 추가한 프로퍼티
onCanvasStreamCallback?: (stream: MediaStream | null) => void;

// canvas.captureStream()으로 배경 블러 적용 스트림 생성
canvasStream = canvasElement.captureStream(30); // 30fps
onCanvasStreamCallback?.(canvasStream);
```

### 2. 녹화 훅 수정
**파일**: `src/components/contents/interview-screen/hooks/use-user-video-recording.hook.ts`

- `canvasStream` 파라미터를 추가
- Canvas 스트림을 우선하고, 폴백으로 원본 스트림을 사용
- 영상 소스 선택 로직을 구현

```typescript
export const useUserVideoRecording = (chunkInterval = 10000, canvasStream?: MediaStream | null)

// 영상 소스 선택: Canvas 스트림 > 원본 스트림
let videoTracks: MediaStreamTrack[] = [];
if (canvasStream && canvasStream.getVideoTracks().length > 0) {
  // 배경 블러가 적용된 Canvas 스트림을 사용
  videoTracks = canvasStream.getVideoTracks();
  console.log('[Recording] Using canvas stream for video (with background blur)');
} else {
  // 폴백: 원본 스트림을 사용
  videoTracks = userStream.getVideoTracks();
  console.log('[Recording] Using original stream for video (fallback)');
}
```

### 3. InterviewVideoBox 컴포넌트 통합
**파일**: `src/components/features/interview-video-box/interview-video-box.tsx`

- `onCanvasStreamCallback` 프로퍼티를 추가
- VideoBox의 Canvas 스트림을 부모(interview-screen)에 프록시

### 4. InterviewScreen에서의 통합
**파일**: `src/components/contents/interview-screen/interview-screen.tsx`

- `canvasStream` 스테이트를 추가
- InterviewVideoBox에서 Canvas 스트림을 받음
- useUserVideoRecording 훅에 Canvas 스트림을 전달

```typescript
const [canvasStream, setCanvasStream] = useState<MediaStream | null>(null);

// 훅에서 Canvas 스트림을 사용
const { ... } = useUserVideoRecording(10000, canvasStream);

// InterviewVideoBox에서 Canvas 스트림을 받음
<InterviewVideoBox
  onCanvasStreamCallback={setCanvasStream}
  // ... 다른 프로퍼티
/>
```

## ✅ 검증 결과

### TypeScript와 코드 품질
- ✅ TypeScript 타입 체크: 오류 없음
- ✅ ESLint: 경고만 있음(기존 것으로, 이번 구현과 무관)

### 테스트 실행 결과
- ✅ 17개 테스트 파일이 모두 통과
- ✅ 140개 테스트가 모두 성공
- ✅ 기존 기능에 영향 없음

## 🎯 기대 효과

1. **영상의 일관성**: 면접 중 표시 영상과 녹화 영상이 동일해진다
2. **배경 프라이버시 보호**: FB 리포트에서도 배경 블러가 유지된다
3. **폴백 기능**: Canvas 스트림 생성에 실패하면 원본 영상으로 폴백
4. **성능**: 30fps 설정으로 부드러운 녹화 품질 확보

## 🔍 기술 상세

### Canvas.captureStream()에 대해
- 배경 블러를 적용한 Canvas를 30fps로 스트림화
- MediaPipe의 SelfieSegmentation으로 배경을 분리·블러 처리
- 음성은 기존 처리(마이크 + AI 면접관 음성 합성)를 계속 사용

### 오류 처리
- Canvas 스트림 생성 실패 시 자동 폴백
- 스트림 중지 시의 적절한 정리 처리
- 디버그용 콘솔 로그 추가

## 📝 구현일
2025-08-01

## 🏁 상태
✅ 구현 완료 - 모든 테스트가 통과했고 품질 확인 완료