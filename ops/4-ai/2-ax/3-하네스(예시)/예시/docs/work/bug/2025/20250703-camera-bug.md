# 버그 조사 - 면접 시 카메라 영상 표시 불량

## Issue 정보

- **Issue**: https://github.com/company1/app1/issues/6
- **제목**: 면접 시 자신의 모습이 비치지 않음
- **상태**: OPEN
- **담당자**: 엔지니어
- **보고자**: 외부 QA

## 버그 증상

면접 실행 시 카메라를 허용했는데도 면접이 시작되면 자신의 모습이 비치지 않음
(면접 전 카메라 테스트에서는 비치는 것을 확인)

## 재현 절차

1. 카메라 테스트 화면에서 카메라 사용을 허용한다
2. 면접을 실시

## 환경 정보

- **브라우저**: Chrome
- **OS**: Windows
- **대상 URL**:
  - 6월분: https://app.entry-interview.app0.example/?company_code=company1&job_code=company1-a1aa2ea8-d357-47fc-ac63-f47f57a7977d
  - 7월분: https://app.entry-interview.app0.example/?company_code=company1&job_code=company1-803d3dc5-c9ee-4232-af27-fdcdf02d5316
- **동영상 증거**: https://drive.google.com/file/d/FILE_ID/view?usp=drive_link

## 조사 TODO

- [x] 카메라 테스트 기능 구현 확인 (`app/interview-setup/camera-check/`, `app/interview-setup/mic-check/`)
- [ ] 면접 화면의 카메라 표시 로직 확인 (`app/interview/trial/[sessionId]/`)
- [ ] `components/shared/video-box`의 동작 차이 확인
- [ ] Windows 환경에서의 문제 원인 특정

## 조사 방침

- **동작하는 곳**: `app/interview-setup/camera-check/` - 카메라 테스트에서는 비침
- **동작하지 않는 곳**: `app/interview/trial/[sessionId]/` - 면접 화면에서는 비치지 않음
- **공통 사용**: `components/shared/video-box` - 양쪽에서 사용하지만 한쪽만 동작하지 않음
- **환경**: macOS 문제 없음, Windows 문제 있음

## 조사 결과

### 발견 사항

#### 1. 아키텍처 분석

**카메라 테스트 화면 (`camera-check.tsx`)**

- `VideoBox` 컴포넌트를 직접 사용
- `videoDeviceId={selectedCamera}`로 디바이스 ID를 직접 전달
- Redis에 저장된 카메라 디바이스 ID를 취득·설정

**면접 화면 (`interview-screen.tsx`)**

- `InterviewVideoBox` 컴포넌트를 사용
- `InterviewVideoBox` 안에서 `VideoBox`를 래핑
- Redis에 저장된 카메라 디바이스 ID를 취득·설정

#### 2. 디바이스 설정의 인계

두 화면 모두 Redis를 사용해 디바이스 설정을 저장·취득한다:

- `${hashedEmail}:selectedCamera`
- `${hashedEmail}:selectedMic`
- `${hashedEmail}:selectedSpeaker`

#### 3. VideoBox의 구현 상세

**미디어 취득 처리 (`video-box.tsx:60-80`)**

```typescript
const getMediaStream = useCallback(async () => {
  try {
    const constraints: MediaStreamConstraints = {
      video: videoDeviceId ? { deviceId: { exact: videoDeviceId } } : true,
      audio: audioDeviceId ? { deviceId: { exact: audioDeviceId } } : true,
    };
    const stream = await navigator.mediaDevices.getUserMedia(constraints);
    if (videoRef.current) {
      videoRef.current.srcObject = stream;
      // ...
    }
    setStream(stream);
    setIsLoading(false);
  } catch (err) {
    console.error('미디어 디바이스 접근에 실패했습니다:', err);
    setError('미디어 디바이스 접근에 실패했습니다');
    setIsLoading(false);
  }
}, [videoDeviceId, audioDeviceId, speakerDeviceId]);
```

#### 4. 잠재적인 문제점

**A. 디바이스 ID 불일치**

- Windows 환경에서는 디바이스 ID가 동적으로 바뀔 가능성이 있음
- 카메라 테스트 시 취득한 디바이스 ID가 면접 화면에서 무효가 될 수 있음

**B. 권한 승계 문제**

- `getUserMedia`로 취득한 스트림이 화면 전환 시 적절히 클린업되지 않음
- 면접 화면에서 새 `getUserMedia` 요청이 권한 에러가 될 가능성

**C. 배경 흐림 처리의 영향**

- **중요**: 두 화면 모두 `blurBackground={true}`가 기본값(`video-box.tsx:42`)
- 카메라 테스트 화면: `<VideoBox videoDeviceId={selectedCamera} />` - blurBackground 파라미터 없음(기본 true)
- 면접 화면: `<VideoBox>` - blurBackground 파라미터 없음(기본 true)
- **즉 양쪽 모두 배경 흐림 처리가 동작하고 있다**
- MediaPipe의 Selfie Segmentation 처리가 Windows 환경에서 문제를 일으킨다면 양쪽에서 문제가 발생해야 함

**D. 디바이스 상태의 경합**

- 면접 화면에서는 VAD(Voice Activity Detection)가 동작 중
- 카메라 테스트 화면에서는 VAD가 동작하지 않음
- **마이크 체크 화면에서도 VAD가 동작하지 않음**(Web Speech API 사용)
- 같은 디바이스에 대한 다중 접근이 경합할 가능성

**VAD 사용 상황 확인 결과**:

- 카메라 체크: VAD 없음, 카메라 영상 ✅ 표시됨
- 마이크 체크: VAD 없음, 카메라 영상 ✅ 표시됨
- 면접 화면: VAD 있음, 카메라 영상 ❌ 표시되지 않음
- **VAD와의 경합이 주요 원인일 가능성이 높음**

#### 5. Windows 고유의 문제

- Windows의 WebRTC 구현이 macOS와 다르게 동작함
- 디바이스 접근 권한 관리가 다름
- MediaPipe의 WASM 실행 환경 차이

#### 6. macOS vs Windows의 동작 차이

**macOS 환경(정상 동작):**

- MediaStreamSource의 중복 생성에 **관대**
- 동일 스트림에서 여러 AudioSource 생성을 허용
- AudioWorklet의 병렬 실행이 안정적
- WebRTC 구현이 더 유연

**Windows 환경(문제 발생):**

- MediaStreamSource의 중복 생성에 **엄격**
- 동일 스트림에 대한 배타 제어가 강함
- AudioWorklet의 제약이 더 엄격
- 브라우저 엔진의 제한이 강함

**기술적 차이:**

```typescript
// macOS에서는 다음이 문제없이 동작
const source1 = audioContext.createMediaStreamSource(stream); // VideoBox용
const source2 = audioContext.createMediaStreamSource(stream); // VAD용

// Windows에서는 두 번째 createMediaStreamSource에서 경합 발생
const source1 = audioContext.createMediaStreamSource(stream); // OK
const source2 = audioContext.createMediaStreamSource(stream); // NG: 경합 발생
```

## VAD 구현 상세 분석

### VAD 처리의 문제점

#### 1. AudioContext 다중 생성 문제

**AudioContextProvider (`audio-context-provider.tsx`)**

- 전역 AudioContext를 하나 생성
- `createMediaStreamDestination()`으로 녹음용 노드 생성

**VAD 처리 (`use-voice-capture-and-recognition.ts:27-53`)**

```typescript
const getMicrophoneVolume = useCallback((): number => {
  if (!streamRef.current) return 0;
  try {
    const source = audioContext.createMediaStreamSource(streamRef.current); // 문제 위치!
    const analyser = audioContext.createAnalyser();
    source.connect(analyser);
    // ...
  }
}, [audioContext]);
```

#### 2. MediaStreamSource 중복 생성 문제

- **VideoBox**가 `getUserMedia`로 스트림 생성
- **VAD**가 같은 스트림에서 `createMediaStreamSource` 생성
- Windows 환경에서 동일 스트림으로 여러 AudioSource를 생성할 때 경합 발생

#### 3. VAD 초기화 문제

**MicVAD 초기화 (`use-voice-capture-and-recognition.ts:72-87`)**

```typescript
const vad = await MicVAD.new({
  modelURL: '/vad-web/silero_vad.onnx', // ONNX 모델
  workletURL: '/vad-web/vad.worklet.bundle.min.js', // Audio Worklet
  // ...
});
```

- **ONNX Runtime Web**의 WASM 파일 경합
- **Audio Worklet**의 병렬 실행 문제
- **Windows WebRTC**에서의 AudioWorkletNode 제약

#### 4. 스트림 관리 문제

**VideoBox의 `getUserMedia`**:

```typescript
const stream = await navigator.mediaDevices.getUserMedia(constraints);
```

**VAD에서 같은 스트림의 재사용**:

- 같은 MediaStream을 AudioContext에서 처리
- Windows 환경의 스트림 배타 제어 문제

### 수정안

#### 1. VAD 초기화 전 에러 핸들링 추가

```typescript
const initializeVAD = async () => {
  try {
    // Windows 환경에서의 사전 체크
    if (navigator.platform.toLowerCase().includes('win')) {
      console.warn('Windows 환경에서 VAD 초기화를 시도 중...');
    }

    const vad = await MicVAD.new({
      modelURL: '/vad-web/silero_vad.onnx',
      workletURL: '/vad-web/vad.worklet.bundle.min.js',
      // ...
    });

    setVAD(vad);
  } catch (error) {
    console.error('VAD 초기화 에러(Windows 환경 가능성):', error);
    // fallback 처리
  }
};
```

#### 2. AudioSource 중복 생성 회피

```typescript
// AudioSource 재사용 기능 추가
const sourceRef = useRef<MediaStreamAudioSourceNode | null>(null);

const getMicrophoneVolume = useCallback((): number => {
  if (!streamRef.current) return 0;

  try {
    // 기존 소스가 있으면 재사용
    if (!sourceRef.current) {
      sourceRef.current = audioContext.createMediaStreamSource(streamRef.current);
    }

    const analyser = audioContext.createAnalyser();
    sourceRef.current.connect(analyser);
    // ...
  }
}, [audioContext]);
```

#### 3. Windows 환경의 VAD 비활성화 옵션

```typescript
// Windows 환경에서의 조건 분기
const shouldUseVAD = useMemo(() => {
  const isWindows = navigator.platform.toLowerCase().includes('win');
  return !isWindows && isRunningVAD;
}, [isRunningVAD]);
```

#### 4. VAD 대체 처리 구현

```typescript
// VAD 대체: 간이 음량 기반 감지
const simpleVoiceDetection = useCallback(() => {
  if (!stream) return;

  const source = audioContext.createMediaStreamSource(stream);
  const analyser = audioContext.createAnalyser();
  source.connect(analyser);

  const checkVolume = () => {
    const dataArray = new Uint8Array(analyser.frequencyBinCount);
    analyser.getByteFrequencyData(dataArray);

    const average = dataArray.reduce((a, b) => a + b) / dataArray.length;

    if (average > SPEECH_THRESHOLD) {
      handleSpeechStart();
    } else {
      handleSpeechEnd();
    }
  };

  const interval = setInterval(checkVolume, 100);
  return () => clearInterval(interval);
}, [stream, audioContext]);
```
