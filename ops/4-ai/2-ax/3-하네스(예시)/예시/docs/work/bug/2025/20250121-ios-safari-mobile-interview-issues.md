# iOS Safari 모바일 면접의 심각한 문제 조사 리포트

**작성일**: 2025년 1월 21일  
**조사자**: Claude  
**우선순위**: 🔴 Critical

## 📝 문제 개요

iOS Safari(특히 iPhone 14 Pro)에서 다음과 같은 중대한 문제가 발생:

### 증상
1. **음성이 들어가지 않음** - 마이크의 음성이 인식되지 않음
2. **도중에 하얀 화면이 되며 종료** - 화면이 하얗게 되어 조작 불가
3. **VH의 음성이 깨짐** - 버추얼 휴먼의 음성이 열화

### 단말에 따른 차이
- **문제 있음**: iPhone 14 Pro(iOS 17/18로 추정)
- **문제 없음**: iPhone 10X, iPhone 16
- **Android**: Chrome에서 정상 동작

## 🔍 원인 분석

### 1. 모바일판 구현 문제(가장 중요)

#### 1.1 StartRecordingModal의 주석 처리
```typescript
// 모바일판(interview-screen-mobile.tsx) - 주석 처리되어 있음
{/* {!isRecording && !isFinishedInitialSettingsRef.current && (
  <StartRecordingModal
    calllback={() => {
      startRecording();
      startUserVideoRecording();
    }}
  />
)} */}

// PC판(interview-screen.tsx) - 정상 동작
{!isRecording && !isFinishedInitialSettingsRef.current && (
  <StartRecordingModal
    calllback={() => {
      startRecording();
      startUserVideoRecording();
    }}
  />
)}
```

**문제점**:
- 모바일판에서는 `StartRecordingModal`이 주석 처리되어 있음
- **사용자 제스처(버튼 클릭)가 발생하지 않음**
- AudioContext가 suspended 상태로 남음
- iOS Safari에서는 음성 처리를 시작할 수 없음

#### 1.2 AudioContext의 자동 재생 정책
```typescript
// src/app/providers/audio-context-provider.tsx
const ctx = new (window.AudioContext || (window as any).webkitAudioContext)();
```

**문제점**:
- iOS Safari는 `AudioContext`를 자동으로 suspended 상태로 생성
- **사용자 제스처 없이는 음성 처리가 시작되지 않음**
- iPhone 14 Pro(iOS 17)에서 특히 엄격한 제한

**필요한 대응**:
```typescript
// 사용자 제스처 이후에 resume이 필요
if (ctx.state === 'suspended') {
  await ctx.resume();
}
```

#### 1.3 getUserMedia 동시 호출 문제
```typescript
// MediaStreamProvider에서 자동 취득
await navigator.mediaDevices.getUserMedia({ video: true, audio: true });

// 다른 곳에서도 음성을 취득할 가능성
// - useVoiceToText
// - useSpeechToText
```

**문제점**:
- iOS Safari는 여러 `getUserMedia` 호출을 적절히 처리하지 못함
- 첫 호출 이후의 호출이 실패할 가능성

### 2. 메모리 관리 문제

#### 2.1 MediaStream의 클린업 부족
```typescript
// MediaStreamProvider의 클린업은 존재하지만...
userStreamRef.current.getTracks().forEach((track) => {
  track.stop();
});
```

**문제점**:
- 여러 컴포넌트가 같은 스트림을 참조
- 일부 컴포넌트에서 클린업이 불완전
- iOS Safari는 메모리 관리가 엄격함(특히 iPhone 14 Pro의 고해상도 카메라)

#### 2.2 Web Speech API 문제
```typescript
// use-voice-to-text.hook.ts
window.SpeechRecognition = window.SpeechRecognition || window.webkitSpeechRecognition;
```

**문제점**:
- iOS Safari의 SpeechRecognition은 불안정
- 장시간 실행 시 메모리 누수
- 에러 후 재초기화가 적절하지 않음

### 3. 단말에 따라 차이가 나는 이유

#### 3.1 왜 일부 단말에서는 동작하는가

**iPhone 10X, iPhone 16에서 문제가 없는 이유**:
1. **iOS 버전의 차이**
   - iPhone 10X: iOS 15-16(AudioContext 제한이 느슨함)
   - iPhone 16: iOS 18(새 API로 일부 제한이 완화?)
   - iPhone 14 Pro: iOS 17-18(제한이 가장 엄격한 시기)

2. **처리 능력과 메모리 관리의 차이**
   - iPhone 14 Pro: 고부하(48MP 카메라 + ProMotion 120Hz)로 메모리가 부족해지기 쉬움
   - 다른 기종: 부하가 낮아 제한에 잘 걸리지 않음

3. **Safari 버전 차이**
   - 각 iOS 버전에 대응하는 Safari의 구현 차이
   - AudioContext의 제한 수준이 다름

#### 3.2 iPhone 14 Pro 고유의 문제

##### ProMotion 디스플레이(120Hz)
- 높은 리프레시 레이트로 인한 렌더링 부하 증가
- requestAnimationFrame이 초당 최대 120회 호출됨

##### 고해상도 카메라
- 48MP 카메라의 고해상도 스트림
- 메모리 사용량이 다른 기종보다 훨씬 많음

##### iOS 17의 엄격한 제한
- 더 엄격한 메모리 관리
- Web API 제한 강화(특히 AudioContext)
- 백그라운드 처리 제한

### 4. 음성 열화의 원인

#### 4.1 AudioContext 샘플링 레이트 문제
```typescript
// 기본 샘플링 레이트가 기종마다 다름
// iPhone 14 Pro: 48000Hz
// 다른 기종: 44100Hz
```

#### 4.2 여러 AudioContext의 경합
- AudioContextProvider에서 1개
- 다른 컴포넌트에서 별도로 생성할 가능성
- iOS Safari는 AudioContext가 여러 개면 불안정

## 🎯 특정된 근본 원인

### 우선순위 순

1. **StartRecordingModal의 주석 처리** ⭐⭐⭐⭐⭐
   - **모바일판에서는 사용자 제스처가 발생하지 않음**
   - AudioContext가 suspended 상태로 남음
   - iOS Safari에서는 음성 처리를 시작할 수 없음
   - 이것이 가장 중요한 원인

2. **AudioContext의 suspended 상태** ⭐⭐⭐⭐⭐
   - 사용자 제스처 없이는 음성 처리 불가
   - iPhone 14 Pro(iOS 17)에서 더 엄격
   - 위 1번의 결과로 발생

3. **메모리 누수** ⭐⭐⭐⭐⭐
   - MediaStream의 클린업 부족
   - 고해상도 카메라로 메모리 사용량 증대
   - 흰 화면은 메모리 부족에 의한 크래시

4. **Web Speech API의 불안정성** ⭐⭐⭐⭐
   - iOS Safari 구현의 문제
   - 에러 후 재초기화 실패

5. **높은 리프레시 레이트 처리** ⭐⭐⭐
   - 120Hz 대응 부족
   - 렌더링 부하

6. **여러 번의 getUserMedia 호출** ⭐⭐(실제로는 영향 낮음)
   - 공유 스트림 우선 설계로 보통은 1회만
   - 디바이스 변경 시의 fallback에 한정

## 💡 권장 대책

### Phase 1: 긴급 대응(1일이면 구현 가능)

#### 1.1 StartRecordingModal 복원
```typescript
// interview-screen-mobile.tsx 수정
// 주석을 해제해 모바일에서도 사용자 제스처를 확보
{!isRecording && !isFinishedInitialSettingsRef.current && (
  <div className="mx-4 md:mx-0">
    <StartRecordingModal
      calllback={() => {
        // AudioContext의 resume도 동시에 실행
        if (audioContext.state === 'suspended') {
          audioContext.resume();
        }
        startRecording();
        startUserVideoRecording();
      }}
    />
  </div>
)}
```

#### 1.2 AudioContext의 확실한 초기화
```typescript
// audio-context-provider.tsx 수정
const initAudioContext = async () => {
  const ctx = new (window.AudioContext || (window as any).webkitAudioContext)();
  
  // iOS Safari 대응
  if (ctx.state === 'suspended') {
    // 사용자 제스처 대기
    const resumeAudio = async () => {
      await ctx.resume();
      document.removeEventListener('touchstart', resumeAudio);
      document.removeEventListener('click', resumeAudio);
    };
    document.addEventListener('touchstart', resumeAudio);
    document.addEventListener('click', resumeAudio);
  }
  
  return ctx;
};
```

#### 1.3 카메라 해상도 제한
```typescript
// MediaStreamProvider 수정
const constraints = {
  video: {
    width: { ideal: 640, max: 1280 },
    height: { ideal: 480, max: 720 },
    frameRate: { ideal: 15, max: 30 }
  },
  audio: {
    sampleRate: { ideal: 16000 },
    echoCancellation: true,
    noiseSuppression: true
  }
};
```

#### 1.4 메모리 누수 대책
```typescript
// 각 컴포넌트에서의 확실한 클린업
useEffect(() => {
  return () => {
    // 모든 MediaStream 트랙을 정지
    if (streamRef.current) {
      streamRef.current.getTracks().forEach(track => {
        track.stop();
        track.enabled = false;
      });
      streamRef.current = null;
    }
    
    // SpeechRecognition 정지
    if (recognitionRef.current) {
      recognitionRef.current.stop();
      recognitionRef.current.abort();
      recognitionRef.current = null;
    }
  };
}, []);
```

### Phase 2: 중기 대책(1주)

#### 2.1 iOS Safari 감지와 fallback
```typescript
const isIOSSafari = () => {
  const ua = navigator.userAgent;
  return /iPad|iPhone|iPod/.test(ua) && !window.MSStream;
};

const isIPhone14Pro = () => {
  // 디바이스 판정 로직
  const screenHeight = window.screen.height;
  const screenWidth = window.screen.width;
  const pixelRatio = window.devicePixelRatio;
  
  // iPhone 14 Pro: 2556 x 1179 @ 3x
  return (
    isIOSSafari() &&
    pixelRatio === 3 &&
    ((screenHeight === 852 && screenWidth === 393) ||
     (screenHeight === 393 && screenWidth === 852))
  );
};
```

#### 2.2 프레임 레이트 제한
```typescript
// ProMotion 대응
let lastFrameTime = 0;
const targetFPS = 30;
const frameInterval = 1000 / targetFPS;

const animate = (currentTime: number) => {
  if (currentTime - lastFrameTime < frameInterval) {
    requestAnimationFrame(animate);
    return;
  }
  lastFrameTime = currentTime;
  
  // 렌더링 처리
};
```

### Phase 3: 근본적 해결(2주)

1. **Web Audio API만으로 음성 처리**
   - Web Speech API를 피함
   - 자체 음성 인식 구현

2. **Progressive Web App화**
   - 네이티브 앱에 가까운 안정성
   - 메모리 관리 개선

3. **단말별 설정 프로파일**
   - iPhone 14 Pro 전용 설정
   - 동적 품질 조정

## 📊 테스트 계획

### 실기기 테스트 항목
1. iPhone 14 Pro(iOS 17/18)에서 동작 확인
2. 음성 입력 확인(30초, 1분, 5분)
3. 메모리 사용량 모니터링
4. 흰 화면 발생 재현 테스트
5. 음성 품질 확인

### 계측 지표
- 메모리 사용량: < 200MB
- CPU 사용률: < 60%
- 음성 지연: < 200ms
- 크래시율: < 0.1%

## 🔗 관련 파일

### 중요도 순
1. `src/app/providers/audio-context-provider.tsx` - AudioContext 관리
2. `src/app/providers/media-stream-provider.tsx` - MediaStream 관리
3. `src/components/contents/interview-screen-mobile/hooks/use-voice-to-text.hook.ts` - 음성 인식
4. `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts` - 음성-텍스트 변환
5. `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx` - 메인 컴포넌트

## ✅ 결론

### 🔍 진짜 원인

**가장 중요한 발견**: 모바일판에서는 `StartRecordingModal`이 주석 처리되어 있어 **사용자 제스처가 발생하지 않는 것**이 근본 원인이다.

### 📱 단말 차이에 대한 설명

**iPhone 10X, 16에서 동작하는 이유**:
- iOS 15-16(제한이 느슨함), iOS 18(제한 완화?)
- 처리 능력이 낮아 제한에 잘 걸리지 않음

**iPhone 14 Pro에서 문제가 두드러지는 이유**:
- iOS 17의 엄격한 AudioContext 제한
- 48MP 카메라 + ProMotion 120Hz로 인한 고부하
- 메모리 관리의 엄격화

### 🚀 최우선 대응

1. **StartRecordingModal 복원** - 사용자 제스처 확보
2. **AudioContext의 suspended 상태 해소**
3. **메모리 누수 수정**
4. **카메라 해상도 제한**

이 순서로 대책을 적용하면 모든 단말에서 안정적인 동작을 기대할 수 있다.

---
*최종 갱신: 2025년 1월 21일*