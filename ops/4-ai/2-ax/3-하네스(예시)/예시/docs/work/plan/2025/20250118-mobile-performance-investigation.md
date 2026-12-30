# 모바일판 AI 면접 성능 문제 조사 보고서

**작성일**: 2025년 1월 18일  
**조사자**: Claude  
**우선순위**: 🔴 Critical

## 📝 문제 개요

모바일판 AI 면접 시스템(`/interview/mobile/`)에서 다음과 같은 심각한 성능 문제가 발생:

- **휴대 단말 발열**: 지속적인 고부하 처리로 인한 열 폭주
- **면접 시작 불가**: 리소스 부족으로 대화를 시작할 수 없음
- **애플리케이션 크래시**: 메모리 부족으로 강제 종료
- **PC 검증 환경에서는 정상 동작**: 데스크톱 환경에서는 문제 없음

## 🔍 조사 결과

### 1. 시스템 구성

```
src/app/interview/mobile/
├── layout.tsx              # MediaStreamProvider로 감싼다
├── trial/
│   ├── page.tsx           # UUID를 생성해 리다이렉트
│   └── [sessionId]/
│       └── page.tsx       # 실제 면접 화면
└── tutorial/
    └── [sessionId]/
        └── page.tsx       # 튜토리얼 화면
```

### 2. 동시에 실행되는 무거운 처리

#### 2.1 WebGL(Three.js) - VRM 아바타 렌더링
- **위치**: `VirtualHumanViewer` 컴포넌트
- **부하**: 3D 모델의 실시간 렌더링
- **영향**: GPU 사용률이 상시 높은 상태

#### 2.2 WebRTC - 미디어 스트림 처리
- **MediaStreamProvider**: 카메라·마이크 자동 취득
- **화면 녹화**: `useScreenRecording`으로 화면 캡처
- **사용자 비디오**: `useUserVideoRecording`으로 카메라 녹화
- **문제**: 2개의 녹화가 동시에 실행

#### 2.3 음성 처리(VAD/ONNX)
- **위치**: `useVoiceCaptureAndRecognition`
- **처리**: Voice Activity Detection(ONNX Runtime Web)
- **부하**: 실시간 음성 분석으로 CPU 사용률 상승

#### 2.4 음성 인식(Web Speech API)
- **위치**: `useVoiceToText`
- **처리**: 실시간 음성 텍스트 변환
- **영향**: 지속적인 API 호출

### 3. 메모리 누수 의심

#### 3.1 녹화 chunk 축적
```typescript
// useScreenRecording.hook.ts
mediaRecorder.ondataavailable = (event) => {
  if (event.data.size > 0) {
    setChunks((prevChunks) => [...prevChunks, event.data]);  // 배열에 계속 추가
  }
};
```
- **문제**: 30초 단위의 chunk가 배열에 축적
- **영향**: 메모리 사용량이 시간에 따라 증가

#### 3.2 다수의 useEffect와 이벤트 리스너
```typescript
// MobileInterviewScreen: 8개 이상의 useEffect
useEffect(() => { /* 처리 1 */ }, [deps1]);
useEffect(() => { /* 처리 2 */ }, [deps2]);
// ... 계속
```
- **문제**: cleanup 부족 가능성
- **영향**: 이벤트 리스너 중복 등록

#### 3.3 타이머 관리
```typescript
// 4개의 병행 타이머
const silentTimeTimerRef = useRef<NodeJS.Timeout | null>(null);
const silentTimerForUrgingRef = useRef<NodeJS.Timeout | null>(null);
const speechEndTimerRef = useRef<NodeJS.Timeout | null>(null);
const speechForceEndTimerRef = useRef<NodeJS.Timeout | null>(null);
```

### 4. 모바일 특유의 제약

| 항목 | PC | 모바일 | 영향 |
|------|-----|----------|------|
| RAM | 8-32GB | 2-8GB | 메모리 부족으로 크래시 |
| GPU | 전용 GPU | 통합 GPU | 3D 렌더링 성능 부족 |
| CPU | 고성능 멀티코어 | 저전력 설계 | 처리 지연 |
| 열 설계 | 냉각 팬 있음 | 패시브 냉각 | 열 폭주 |

## 🎯 개선 제안

### 📋 기존 모바일 판정 함수 활용

프로젝트에는 기존 `isMobile()` 함수가 `src/utils/device-detection.ts`에 정의되어 있다:

```typescript
// src/utils/device-detection.ts
export const isMobile = (): boolean => {
  if (typeof window === 'undefined' || typeof navigator === 'undefined') {
    return false;
  }
  const userAgent = navigator.userAgent?.toLowerCase() || '';
  return /iphone|android(.+)?mobile/.test(userAgent);
};
```

**⚠️ 주의**: 자체 구현이 아니라 **반드시 이 기존 함수를 사용**한다.

**이미 구현된 최적화**:
- ✅ 화면 녹화의 모바일 비활성화(17행에서 `isMobile()` 사용 중)
- ✅ VRM 안티앨리어싱 비활성화(`antialias: !isMobile()`)

### 우선순위 1: 즉시 구현 가능한 대책

#### 1.1 모바일에서 화면 녹화 비활성화 ✅ **구현 완료**
```typescript
// 이미 구현 완료: use-screen-recording.hook.ts
import { isMobile } from '@/utils/device-detection';
const isRecordingDisabled = process.env.NEXT_PUBLIC_DISABLE_RECORDING === 'true' || isMobile();
```

#### 1.2 녹화 chunk의 즉시 업로드·해제
```typescript
useEffect(() => {
  if (chunks.length > 0 && !isRecordingDisabled) {
    const blob = new Blob(chunks, { type: 'video/webm' });
    upload(blob, userId, sessionId, fileIndex, 'chunk-screen-movie');
    cleanup(); // 즉시 메모리 해제
  }
}, [chunks]); // 의존 배열 최소화
```

#### 1.3 VRM 렌더링 품질 조정
```typescript
import { isMobile } from '@/utils/device-detection';

const vrmConfig = {
  quality: isMobile() ? 'low' : 'high',
  frameRate: isMobile() ? 30 : 60,
  resolution: isMobile() ? 0.5 : 1.0,
};
```

### 우선순위 2: 성능 최적화

#### 2.1 프레임 레이트 제한
```typescript
// VirtualHumanViewer에 추가
import { isMobile } from '@/utils/device-detection';

const targetFPS = isMobile() ? 30 : 60;
const frameInterval = 1000 / targetFPS;
let lastFrameTime = 0;

const animate = (currentTime) => {
  if (currentTime - lastFrameTime < frameInterval) {
    requestAnimationFrame(animate);
    return;
  }
  // 렌더링 처리
};
```

#### 2.2 음성 처리 최적화
```typescript
// 샘플링 레이트 감축
import { isMobile } from '@/utils/device-detection';

const audioConstraints = {
  sampleRate: isMobile() ? 16000 : 48000,
  channelCount: 1, // 모노럴화
};
```

#### 2.3 useEffect 통합
```typescript
// 여러 useEffect를 하나로 통합
useEffect(() => {
  // 초기화 처리를 모은다
  const cleanup1 = setupFunction1();
  const cleanup2 = setupFunction2();
  
  return () => {
    cleanup1();
    cleanup2();
  };
}, [필요 최소한의 의존 배열]);
```

### 우선순위 3: 아키텍처 개선

#### 3.1 기능의 단계적 초기화
```typescript
// Progressive Enhancement 패턴
import { isMobile } from '@/utils/device-detection';

const [features, setFeatures] = useState({
  recording: false,
  vrm: false,
  vad: false,
});

useEffect(() => {
  // 필수 기능을 먼저 초기화
  initAudio().then(() => {
    setFeatures(prev => ({ ...prev, vad: true }));
    // 여유가 있으면 추가 기능을 활성화
    if (!isMobile()) {
      initRecording().then(() => {
        setFeatures(prev => ({ ...prev, recording: true }));
      });
    }
  });
}, []);
```

#### 3.2 Web Worker 활용
```typescript
// 음성 처리를 Web Worker로 이동
const vadWorker = new Worker('/workers/vad.worker.js');
vadWorker.postMessage({ audio: audioData });
```

#### 3.3 메모리 관리 강화
```typescript
// WeakMap으로 메모리 누수 방지
const streamCache = new WeakMap();
// 정기적인 가비지 컬렉션 촉진
setInterval(() => {
  if (window.gc) window.gc();
}, 60000);
```

## 📊 성능 측정 항목

### 구현 후 측정해야 할 지표

1. **메모리 사용량**
   - 초기: < 200MB
   - 5분 후: < 400MB
   - 10분 후: < 600MB

2. **CPU 사용률**
   - 평균: < 50%
   - 피크: < 80%

3. **프레임 레이트**
   - 최저: 24fps
   - 목표: 30fps

4. **온도**
   - 통상 사용 시: < 40°C
   - 연속 사용 30분: < 45°C

## 🚀 구현 로드맵

### Phase 1(즉시): 긴급 대응
- [ ] 화면 녹화 비활성화
- [ ] 메모리 즉시 해제
- [ ] 프레임 레이트 제한

### Phase 2(1주): 최적화
- [ ] 음성 처리 경량화
- [ ] useEffect 통합
- [ ] 품질 설정의 동적 조정

### Phase 3(2주): 근본 개선
- [ ] Web Worker 구현
- [ ] Progressive Enhancement
- [ ] 성능 모니터링 도구 도입

## 📝 향후 과제

1. **성능 모니터링**
   - Performance API를 통한 정기 측정
   - 에러 리포트 자동 전송
   - 사용자 경험 메트릭 수집

2. **디바이스별 최적화**
   - iOS/Android별 조정
   - 단말 스펙 자동 판정
   - 동적 품질 조정

3. **fallback 전략**
   - 음성 전용 모드
   - 정지 이미지 아바타
   - 텍스트 채팅 대체

## 🔗 관련 파일

### 핵심 파일
- `src/utils/device-detection.ts` - **모바일 판정 함수 `isMobile()`의 정의 위치**
- `src/middleware/mobile-redirect.ts` - 서버 사이드 모바일 판정
- `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx`
- `src/app/providers/media-stream-provider.tsx`

### 성능 관련
- `src/components/contents/interview-screen-mobile/hooks/use-screen-recording.hook.ts` - ✅ `isMobile()` 사용 중
- `src/components/contents/interview-screen/hooks/use-screen-recording.hook.ts` - ✅ `isMobile()` 사용 중
- `src/components/shared/vrm-viewer/hooks/render/use-scene-renderer.hook.ts` - ✅ `isMobile()` 사용 중
- `src/components/contents/interview-screen-mobile/hooks/use-voice-to-text.hook.ts`
- `src/components/features/engine1-viewer/engine1-viewer.tsx`

## ✅ 결론

모바일 단말의 성능 문제는 **과도한 동시 처리**와 **메모리 관리 부족**이 주원인이다.
즉시 구현 가능한 대책(화면 녹화 비활성화, 메모리 즉시 해제)으로 대폭적인 개선을 기대할 수 있다.
중장기적으로는 아키텍처 재검토와 모바일 전용 최적화가 필요하다.

---
*최종 갱신: 2025년 1월 18일*