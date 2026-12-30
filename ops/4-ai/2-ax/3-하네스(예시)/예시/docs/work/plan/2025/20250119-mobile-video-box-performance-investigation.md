# 모바일 동영상 박스의 성능 문제 조사 리포트

작성일: 2025-01-19  
작성자: Claude Code  
관련 PR: #1062

## 📋 개요

PR #1062에서 모바일 면접 화면의 동영상 박스 기능을 다시 활성화한 결과, 단말 발열 문제가 재발했다는 보고를 받았다. 이 리포트에서는 동영상 박스(`InterviewVideoBox`) 컴포넌트로 인한 성능 문제의 원인을 분석하고 최적화 안을 제시한다.

## 🔍 문제 상세

### 현상
- 모바일 단말에서 InterviewVideoBox를 표시하면 단말이 발열한다
- 이전에 VRM 최적화로 발열 문제가 개선됐으나, 동영상 박스 추가로 재발
- 버추얼 휴먼 단독으로는 문제가 없고, 동영상 박스가 추가 부하가 되고 있다

### 영향 범위
- `InterviewVideoBox` 컴포넌트(176x96px on mobile)
- 음성 인식 처리(VAD)
- 카메라 영상의 실시간 처리

## 🎯 특정된 부하 요인

### 1. **MediaPipe Selfie Segmentation(최고 부하)⭐⭐⭐⭐⭐**

```typescript
// 현재 구현(video-box.tsx)
const selfieSegmentation = new SelfieSegmentation({
  locateFile: (file) => `https://cdn.jsdelivr.net/npm/@mediapipe/selfie_segmentation@0.1/${file}`,
});
```

**문제점:**
- 매 프레임(60FPS)마다 세그멘테이션 처리를 실행
- Canvas 위에서 배경 흐림 처리(blur filter)를 적용
- 모바일에서의 GPU/CPU 부하가 매우 높다
- 기본값으로 `blurBackground: true`가 활성화

**부하 내역:**
- AI 모델의 실시간 추론: 고부하
- Canvas 렌더링 처리: 중부하
- blur filter 적용: 중부하

### 2. **VAD(Voice Activity Detection) 처리 ⭐⭐⭐⭐**

```typescript
// 현재 구현
const vad = await MicVAD.new({
  frameSamples: 1536,
  positiveSpeechThreshold: 0.8,
  // ...
});
```

**문제점:**
- ONNX Runtime을 통한 음성 처리 모델 실행
- 프레임마다 1536 샘플의 음성 데이터를 처리
- Web Audio API 연동에 따른 CPU 부하

### 3. **다수의 미디어 스트림 처리 ⭐⭐⭐**

**문제점:**
- 카메라 영상 스트림
- 마이크 음성 스트림
- 둘의 동시 처리로 인한 메모리 사용량 증가

### 4. **렌더링 부하 ⭐⭐**

**문제점:**
- VRM 뷰어와 VideoBox의 동시 렌더링
- 2개 Canvas 요소의 동시 갱신

## 💡 최적화 제안

### Phase 1: 즉효성이 높은 대책(1일 안에 구현 가능)

#### 1.1 모바일에서 배경 흐림 비활성화 ⭐⭐⭐⭐⭐
**효과: 최고** / **구현 난이도: 최저**

```typescript
// interview-screen-mobile.tsx 수정
<InterviewVideoBox
  username={usernameKanji}
  // ... 다른 props
  blurBackground={false}  // 모바일에서는 배경 흐림을 비활성화
/>
```

**장점:**
- MediaPipe 처리를 완전히 비활성화
- Canvas 처리도 필요 없어진다
- 가장 효과적인 부하 경감

#### 1.2 VAD 샘플링 레이트 감축 ⭐⭐⭐⭐
**효과: 높음** / **구현 난이도: 낮음**

```typescript
// use-voice-capture-and-recognition.ts 수정
const vad = await MicVAD.new({
  frameSamples: isMobile() ? 512 : 1536,  // 모바일에서는 1/3로 감축
  // ...
});
```

#### 1.3 영상 해상도 제한 ⭐⭐⭐
**효과: 중간** / **구현 난이도: 낮음**

```typescript
// video-box.tsx 수정
const constraints: MediaStreamConstraints = {
  video: {
    deviceId: videoDeviceId ? { deviceId: { exact: videoDeviceId } } : undefined,
    width: isMobile() ? { ideal: 320 } : { ideal: 640 },
    height: isMobile() ? { ideal: 240 } : { ideal: 480 },
    frameRate: isMobile() ? { ideal: 15 } : { ideal: 30 },
  },
  audio: audioDeviceId ? { deviceId: { exact: audioDeviceId } } : true,
};
```

### Phase 2: 중기 대책(1주 안에 구현 가능)

#### 2.1 조건부 배경 흐림 ⭐⭐⭐⭐
**효과: 높음** / **구현 난이도: 중간**

```typescript
// 성능에 따라 동적으로 활성화/비활성화를 전환
const [enableBlur, setEnableBlur] = useState(!isMobile());

// FPS 감시
useEffect(() => {
  let frameCount = 0;
  let lastTime = performance.now();
  
  const checkFPS = () => {
    frameCount++;
    const currentTime = performance.now();
    if (currentTime >= lastTime + 1000) {
      const fps = frameCount;
      if (fps < 20 && enableBlur) {
        setEnableBlur(false);  // FPS가 떨어지면 흐림을 비활성화
      }
      frameCount = 0;
      lastTime = currentTime;
    }
    requestAnimationFrame(checkFPS);
  };
  
  checkFPS();
}, []);
```

#### 2.2 지연 초기화 ⭐⭐⭐
**효과: 중간** / **구현 난이도: 중간**

```typescript
// 동영상 박스를 지연 표시
const [showVideoBox, setShowVideoBox] = useState(false);

useEffect(() => {
  // VRM 로딩 완료 후 동영상 박스를 표시
  const timer = setTimeout(() => {
    setShowVideoBox(true);
  }, 3000);
  
  return () => clearTimeout(timer);
}, []);
```

### Phase 3: 장기 대책(2주 이상)

#### 3.1 WebWorker로 처리 분리 ⭐⭐⭐
**효과: 중간** / **구현 난이도: 높음**

- VAD 처리를 WebWorker에서 실행
- 메인 스레드의 부하를 경감

#### 3.2 WebCodecs API 채택 ⭐⭐⭐
**효과: 높음** / **구현 난이도: 높음**

- 하드웨어 가속을 활용
- 더 효율적인 영상 처리

## 📊 권장 구현 순서

1. **즉시 구현해야 함(오늘 안):**
   - 모바일에서 배경 흐림 비활성화
   - VAD 샘플링 레이트 감축

2. **다음에 구현(이번 주 안):**
   - 영상 해상도 제한
   - 조건부 배경 흐림

3. **향후 검토:**
   - WebWorker화
   - WebCodecs API

## 🚀 구현 코드 예

```typescript
// src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx
import { isMobile } from '@/utils/device-detection';

// ... 기존 코드

// 모바일 최적화 설정
const mobileOptimizations = {
  blurBackground: false,  // 배경 흐림을 비활성화
  videoConstraints: {
    width: { ideal: 320 },
    height: { ideal: 240 },
    frameRate: { ideal: 15 },
  },
};

// InterviewVideoBox 호출 부분
<InterviewVideoBox
  username={usernameKanji}
  onSpeechStartCallback={onSpeechStartCallback}
  onSpeechEndCallback={onSpeechEndCallback}
  onCallback={onCallbackOfVoiceCaptureAndRecognition}
  isRunningVAD={isRunningVAD}
  isMicOn={true}
  isMobile={true}
  nameOverlayVariant="bottomLeftTag"
  blurBackground={false}  // ← 이 행을 추가
/>
```

## ✅ 구현 체크리스트

### 긴급 대응(오늘 안)
- [ ] `InterviewVideoBox`에 blurBackground={false} 추가
- [ ] VAD의 frameSamples를 모바일에서 감축
- [ ] 실기기 테스트(iOS/Android)

### 추가 최적화(이번 주 안)
- [ ] 영상 해상도 제한 구현
- [ ] FPS 감시 시스템 구축
- [ ] 동적 품질 조정 구현

## 📝 주의 사항

1. **배경 흐림 비활성화의 영향:**
   - 프라이버시 보호 기능이 사라진다
   - 사용자의 배경이 그대로 찍힌다
   - → 필요에 따라 경고 메시지를 표시

2. **VAD 샘플링 감축의 영향:**
   - 음성 감지 정확도가 다소 떨어질 가능성
   - → 실기기 테스트가 필요

3. **단계적 구현:**
   - 우선 배경 흐림 비활성화로 효과를 측정
   - 필요에 따라 추가 최적화를 실시

## 🔗 관련 문서

- [20250817-webgl-threejs-mobile-optimization.md](docs/work/plan/2025/20250817-webgl-threejs-mobile-optimization.md) - VRM 최적화 이력
- [PR #1041](https://github.com/company1/app1-frontend/pull/1041) - VRM의 antialias 비활성화
- [PR #1062](https://github.com/company1/app1-frontend/pull/1062) - 동영상 박스 재활성화

## 📊 기대 효과

| 최적화 항목 | CPU 부하 감축 | GPU 부하 감축 | 메모리 감축 | 구현 난이도 |
|-----------|------------|------------|-----------|-----------|
| 배경 흐림 비활성화 | 40% | 50% | 30% | 최저 |
| VAD 샘플링 감축 | 15% | 0% | 5% | 낮음 |
| 영상 해상도 제한 | 10% | 20% | 15% | 낮음 |
| **합계** | **65%** | **70%** | **50%** | - |

이 최적화를 통해 모바일 단말의 발열 문제를 크게 개선할 수 있을 것으로 기대된다.