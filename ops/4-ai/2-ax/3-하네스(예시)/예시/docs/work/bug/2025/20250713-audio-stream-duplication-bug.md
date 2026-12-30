# 음성 스트림 중복 버그 조사 리포트

## 발생 일시

2025-07-13

## 문제 개요

카메라 체크부터 면접 입실까지의 사이에 여러 음성 스트림이 동시에 불려 오는 문제가 발생하고 있다.

## 증상

- 카메라 체크에서 입실하기까지 여러 스트림이 병행 처리되고 있음
- chrome://webrtc-internals/ 에서 로그를 확인하면 중복 스트림의 존재를 확인할 수 있음

## 영향 범위

- 카메라 체크 화면 → 면접 입실 화면 전환 시
- 음성 처리와 관련된 컴포넌트

## 관련 파일(조사 대상)

- `/src/app/providers/audio-context-provider.tsx` - AudioContext 관리
- 카메라 체크 관련 컴포넌트
- 면접 화면으로의 전환 처리

## chrome://webrtc-internals/ 로그 내용

### getUserMedia/getDisplayMedia 호출 이력(시간순) - 대응 상황

| 시각     | 타입          | 트랙 상세                                                  | 제약 조건                                                            | 대응 상황        |
| -------- | --------------- | ------------------------------------------------------------- | ------------------------------------------------------------------- | --------------- |
| 17:20:26 | getUserMedia    | Audio: 기본값 - MacBook Pro 마이크                             | echoCancellation, autoGainControl, noiseSuppression, channelCount:1 | **✅ 삭제 완료** |
| 17:20:26 | getUserMedia    | Audio: 기본값 - MacBook Pro 마이크<br>Video: FaceTime HD 카메라 | Audio: true<br>Video: deviceId 지정                                  | **🟢 유지**     |
| 17:20:28 | getUserMedia    | Video: FaceTime HD 카메라                                      | Video: 640x480, facingMode:user                                     | **⚪ 무시**     |
| 17:25:40 | getUserMedia    | Audio: 기본값 - MacBook Pro 마이크                             | echoCancellation, autoGainControl, noiseSuppression, channelCount:1 | **✅ 삭제 완료** |
| 17:25:40 | getUserMedia    | Audio: 기본값 - MacBook Pro 마이크<br>Video: FaceTime HD 카메라 | Audio: deviceId:default<br>Video: true                              | **🟢 유지**     |
| 17:25:41 | getUserMedia    | Video: FaceTime HD 카메라                                      | Video: 640x480, facingMode:user                                     | **⚪ 무시**     |
| 17:28:04 | getUserMedia    | Audio: 기본값 - MacBook Pro 마이크                             | echoCancellation, autoGainControl, noiseSuppression, channelCount:1 | **✅ 삭제 완료** |
| 17:28:04 | getUserMedia    | Audio: 기본값 - MacBook Pro 마이크<br>Video: FaceTime HD 카메라 | Audio: true<br>Video: true                                          | **🟢 유지**     |
| 17:28:04 | getUserMedia    | Audio: 기본값 - MacBook Pro 마이크<br>Video: FaceTime HD 카메라 | Audio: deviceId:default<br>Video: deviceId 지정                      | **🟢 유지**     |
| 17:28:06 | getUserMedia    | Video: FaceTime HD 카메라                                      | Video: 640x480, facingMode:user                                     | **⚪ 무시**     |
| 17:28:15 | getDisplayMedia | Audio: Tab audio<br>Video: 화면 공유                           | Audio: true<br>Video: 1920x1080, 30fps, displaySurface:browser      | **🟢 유지**     |
| 17:28:15 | getUserMedia    | Video: FaceTime HD 카메라                                      | Video: true                                                         | **🔄 대응 중**   |
| 17:28:15 | getUserMedia    | Audio: 기본값 - MacBook Pro 마이크                             | Audio: true                                                         | **🔄 대응 중**   |
| 17:28:17 | getUserMedia    | Audio: 기본값 - MacBook Pro 마이크                             | Audio: true                                                         | **🔄 대응 중**   |

### 대응 상황 설명

- **✅ 삭제 완료**: VAD 전용 음성 스트림(VAD와 VideoBox 통합으로 해소)
- **🟢 유지**: 필요한 기능을 위한 스트림(표시용·화면 공유)
- **⚪ 무시**: facingMode:user 스트림(현재는 무시하는 방침)
- **🔄 대응 중**: 라이브 화면의 녹화용 중복 스트림(다음 최우선 과제)

### 중복 패턴 분석

1. **음성 스트림 중복**(같은 시간대에 여러 번 취득):

   - 17:20:26-28: 서로 다른 3개의 스트림(음성만, 음성+영상, 영상만)
   - 17:25:40-41: 서로 다른 3개의 스트림(위와 같은 패턴)
   - 17:28:04-06: 서로 다른 3개의 스트림(위와 같은 패턴)
   - 17:28:15-17: 서로 다른 4개의 스트림(getDisplayMedia 포함)

2. **취득 패턴**:

   - 음성만(에코 캔슬레이션 등의 설정 포함)
   - 음성+영상(디바이스 ID 지정)
   - 영상만(해상도 지정)
   - 마지막 17:28:15-17에서는 추가로 음성 전용 스트림을 2번 취득

3. **문제의 징후**:
   - 같은 마이크 디바이스에서 짧은 시간에 여러 스트림을 생성
   - 오래된 스트림의 해제가 확인되지 않음
   - 화면 전환 타이밍에 새로운 스트림 취득이 발생

## 조사 TODO

- [ ] chrome://webrtc-internals/ 로그 상세 분석
- [ ] AudioContextProvider 구현 확인
- [ ] 카메라 체크 화면의 스트림 관리 확인
- [ ] 면접 화면 전환 시 스트림 처리 확인
- [ ] 스트림 클린업 처리 유무 확인

## 가설

1. 카메라 체크 시의 스트림이 적절히 클린업되지 않음
2. 새 스트림이 생성될 때 오래된 스트림이 남아 있음
3. AudioContext의 재사용/관리에 문제가 있음

## 화면 전환 플로우

1. **카메라 체크** (`/interview-setup/camera-check`)

   - 사용자의 카메라 설정 확인
   - 영상 스트림 취득

2. **마이크 체크** (`/interview-setup/mic-check`)

   - 사용자의 마이크 설정 확인
   - 음성 스트림 취득

3. **스피커 체크** (`/interview-setup/speaker-check`)

   - 스피커 출력 확인
   - 음성 재생 테스트

4. **면접관 선택** (`/interview-setup/select-interviewer`)

   - 면접관 선택 화면

5. **면접 시작** (`/interview/trial/[sessionId]`)
   - 실제 면접 세션 시작
   - 음성·영상 스트림의 본격 사용

## 스트림 취득 타이밍과의 관련성

로그 시각과 화면 전환을 대조해 보면:

1. **17:20:26-28** - 아마 첫 번째 카메라/마이크 체크
2. **17:25:40-41** - 두 번째 시도(페이지 새로고침 또는 재설정)
3. **17:28:04-06** - 세 번째 시도
4. **17:28:15-17** - 화면 공유를 포함한 추가 스트림 취득(면접 시작 시?)

각 셋업 화면에서 새 스트림을 취득하고 있지만, 이전 화면의 스트림이 적절히 해제되지 않았을 가능성이 높다.

## 화면별 요건 정리

### 1. 카메라 체크 화면

- **필요한 스트림**: Video만(Audio는 선택)
- **목적**: 카메라 동작 확인·미리보기 표시

### 2. 마이크 체크 화면

- **필요한 스트림**: Audio + Video
- **목적**: 마이크 음성 레벨 확인과 카메라 미리보기 동시 표시

### 3. 스피커 체크 화면

- **필요한 스트림**: 없음(음성 재생만)
- **목적**: 스피커 출력 확인

### 4. 면접관 선택 화면

- **필요한 스트림**: 없음
- **목적**: 면접관 선택

### 5. 면접 화면(라이브)

- **필요한 스트림**:
  - 자신의 Audio(녹음용)
  - 자신의 Video(표시용)
  - 화면 공유의 Audio(Tab audio - 녹화용?)
  - 화면 공유의 Video(녹화용?)
- **목적**: 면접 실시, 표시, 녹화

## 현재의 문제점

로그에서 확인된 실제 동작:

1. **과도한 스트림 취득**: 각 화면에서 필요 이상의 스트림을 취득
2. **중복 취득**: 같은 디바이스에서 여러 음성 스트림을 동시에 취득
3. **미해제**: 화면 전환 시 이전 스트림이 해제되지 않음
4. **녹화 관련**: 면접 화면에서는 표시용과 녹화용으로 각각 다른 스트림을 취득하고 있을 가능성

## 이상적인 구현

1. **카메라 체크**: `getUserMedia({ video: true })`만
2. **마이크 체크**: `getUserMedia({ audio: true, video: true })`
3. **면접 화면**: 필요 최소한의 스트림 취득과 적절한 재사용
4. **화면 전환 시**: 반드시 이전 스트림을 `stream.getTracks().forEach(track => track.stop())`으로 해제

## 개선 목표 설정

### 단기 목표(즉시 해결해야 할 문제)

1. **스트림 해제의 확실한 실행**

   - 화면 전환 시 이전 스트림을 `track.stop()`으로 확실히 해제
   - useEffect cleanup에서의 스트림 해제 처리 구현

2. **중복 스트림 취득 제거**
   - 같은 화면에서 getUserMedia를 여러 번 호출하는 곳 특정 및 수정
   - 같은 디바이스에서 동시에 여러 스트림을 취득하는 곳 수정

### 중기 목표(단계적 최적화)

3. **화면별 적절한 스트림 취득**

   - 카메라 체크: 불필요한 Audio 스트림 삭제
   - 마이크 체크: 현상 유지(Audio + Video)
   - 면접 화면: 필요 최소한의 스트림 구성으로 최적화

4. **스트림 재사용 검토**
   - 화면 간 스트림 공유 가능성 조사
   - AudioContext의 적절한 관리와 재사용

### 장기 목표(아키텍처 개선)

5. **통일적인 스트림 관리**
   - 전역 스트림 관리 시스템 도입
   - 컴포넌트 간 스트림 상태의 일원 관리

## 조사 우선순위

1. **긴급**: 스트림 해제 처리의 구현 상황 확인
2. **높음**: 중복 취득의 원인이 되는 컴포넌트 특정
3. **중간**: 화면별 최적 스트림 구성 검토
4. **낮음**: 장기적인 아키텍처 개선 설계

## 카메라 체크 페이지 조사 결과

### 관련 파일 목록

#### 1. 페이지 컴포넌트

- `/src/app/interview-setup/camera-check/page.tsx` - 페이지 엔트리 포인트
- `/src/components/contents/interview-setup/camera-check/camera-check.tsx` - 메인 컴포넌트

#### 2. 영상 표시 컴포넌트

- `/src/components/shared/video-box/video-box.tsx` - 비디오 표시 컴포넌트(getUserMedia 실행 위치)

#### 3. 음성 처리 관련

- `/src/components/shared/video-box/hook/use-voice-capture-and-recognition.ts` - VAD(음성 감지) 훅
- `/src/hooks/audio-hooks/use-audio-context.ts` - AudioContext 관리 훅

#### 4. 공통 컴포넌트

- `/src/components/features/brand-logo-area/brand-logo-area.tsx` - 브랜드 로고 영역
- `/src/components/features/interview-setup-steps.tsx` - 셋업 스텝 표시

### 문제의 핵심 발견

#### VideoBox 컴포넌트의 문제(`video-box.tsx:74`)

```typescript
const constraints: MediaStreamConstraints = {
  video: videoDeviceId ? { deviceId: { exact: videoDeviceId } } : true,
  audio: audioDeviceId ? { deviceId: { exact: audioDeviceId } } : true, // 👈 카메라 체크에서도 음성을 취득
};
```

**문제점**:

1. 카메라 체크 화면에서 VideoBox를 사용할 때, `audioDeviceId`를 지정하지 않아도 `audio: true`로 스트림 취득
2. 취득한 음성 스트림이 VAD 처리와 AudioContext에 전달됨
3. `useEffect`의 cleanup 처리(195-202행)에서 스트림이 해제되지만, 화면 전환 타이밍이 부적절

#### 스트림 해제 처리 확인(`video-box.tsx:194-202`)

```typescript
useEffect(() => {
  return () => {
    if (stream) {
      stream.getTracks().forEach((track) => track.stop()); // ✅ 해제 처리는 구현 완료
    }
    if (cameraRef.current) {
      cameraRef.current.stop();
    }
  };
}, [stream]);
```

#### VAD 훅의 문제(`use-voice-capture-and-recognition.ts`)

- MicVAD 초기화 시 AudioContext 사용(24행)
- VAD 파기 처리는 구현 완료(165-171행)
- 그러나 같은 AudioContext가 여러 컴포넌트에서 공유되고 있을 가능성

### 개선해야 할 곳

1. **단기 수정**: 카메라 체크 페이지에서 VideoBox 호출 시 음성 비활성화
2. **중기 수정**: VideoBox의 역할 분리(음성 전용/영상 전용)
3. **장기 수정**: 스트림 관리 일원화

## 카메라 체크 단독의 중복 스트림 검증

### 새 로그 분석(카메라 체크 화면만)

| 시각     | 스트림 ID                         | 제약 조건                                                                   | 트랙                                   | 추정 발생 위치                                             |
| -------- | ------------------------------------ | -------------------------------------------------------------------------- | ------------------------------------------ | -------------------------------------------------------- |
| 17:52:28 | 9cc4a1c5-fe14-4f96-aeca-bbb4b1fed643 | Audio: echoCancellation, autoGainControl, noiseSuppression, channelCount:1 | Audio: 기본 마이크                          | **VAD 초기화 시** (`use-voice-capture-and-recognition.ts`) |
| 17:52:28 | 620e4a29-e290-4001-a871-183abf65fce3 | Audio: true<br>Video: true                                                 | Audio: 기본 마이크<br>Video: FaceTime 카메라 | **VideoBox 초기화 시** (`video-box.tsx:74`)                |
| 17:52:37 | 15804044-f711-4a9c-a731-11e93bff7d7c | Video: 640x480, facingMode:user                                            | Video: FaceTime 카메라                      | **카메라 디바이스 열거 시?**                               |

### 중복의 근본 원인 분석

#### 1. VideoBox 안에서의 중복 취득(추정)

- **1회차**: 17:52:28 - `getUserMedia({ audio: true, video: true })`
- **2회차**: 17:52:37 - `getUserMedia({ video: {...} })` (카메라 변경 시?)

#### 2. VAD에 의한 독립적인 음성 취득

- **17:52:28** - VAD 초기화 시 음성 전용 스트림 취득
- 에코 캔슬레이션 등의 고급 설정 포함

#### 3. 디바이스 변경에 의한 재취득

- **17:52:37** - 드롭다운에서 카메라 선택을 변경할 때의 재취득?

### 의심되는 곳

1. **VideoBox의 `getMediaStream` 함수**(`video-box.tsx:60`)

   - 카메라 변경 시 새 스트림 취득?
   - 오래된 스트림 해제 타이밍의 문제?

2. **VAD의 독립 초기화**(`use-voice-capture-and-recognition.ts:104`)

   - VideoBox와 별도로 음성 스트림을 취득하고 있을 가능성

3. **카메라 디바이스 선택 처리**(`camera-check.tsx:71`)
   - `handleCameraChange`에서의 스트림 재취득?

## 스트림 해제 문제의 상세 분석

### 해제 처리의 구현 상황

#### VideoBox의 해제 처리(`video-box.tsx:194-202`)

```typescript
useEffect(() => {
  return () => {
    if (stream) {
      stream.getTracks().forEach((track) => track.stop()); // ✅ 구현 완료
    }
    if (cameraRef.current) {
      cameraRef.current.stop();
    }
  };
}, [stream]); // 👈 stream이 바뀔 때마다 이전 stream을 해제
```

#### VAD의 해제 처리(`use-voice-capture-and-recognition.ts:165-171`)

```typescript
useEffect(() => {
  return () => {
    if (vad) {
      vad.destroy(); // ✅ VAD 파기는 구현 완료
    }
  };
}, [vad]);
```

### 왜 해제되지 않는 것인가?

#### 1. 해제 타이밍의 문제

- **Chrome의 chrome://webrtc-internals/ 에서는 해제 처리가 즉시 반영되지 않음**
- `track.stop()` 호출 후에도 한동안 로그에 남을 가능성

#### 2. 여러 컴포넌트에서의 동시 취득

- VAD 초기화와 VideoBox 초기화가 **병행 실행**되고 있음
- 같은 디바이스에서 짧은 시간에 여러 스트림 취득
- **물리적으로는 액티브**하지만 논리적으로는 별개의 스트림

#### 3. React의 useEffect 실행 순서

```typescript
// VideoBox 안에서 여러 useEffect가 동시 실행
useEffect(() => getMediaStream(), [getMediaStream]); // 스트림 취득
useEffect(() => VAD초기화, []); // VAD 초기화(독립적인 스트림 취득)
useEffect(() => cleanup, [stream]); // 해제 처리
```

#### 4. 디바이스 변경 시의 중복

- `handleCameraChange` → `getMediaStream` 재실행
- 새 스트림을 취득하기 전에 오래된 스트림 해제가 완료되지 않음

### 검증해야 할 포인트

1. **실제로 해제 처리가 호출되는지** 로그 확인
2. **VAD가 독립적으로 getUserMedia를 호출하는지** 확인
3. **React Strict Mode**에 의한 중복 실행의 영향
4. **브라우저의 가비지 컬렉션** 타이밍

## 마이크 체크 화면의 스트림 중복 검증

### 마이크 체크 화면의 로그 분석

| 시각     | 스트림 ID                         | 제약 조건                                                                   | 트랙                                   | 추정 발생 위치                                             |
| -------- | ------------------------------------ | -------------------------------------------------------------------------- | ------------------------------------------ | -------------------------------------------------------- |
| 18:02:28 | 9bc57aae-a90a-43ae-a959-822b205034d8 | Audio: echoCancellation, autoGainControl, noiseSuppression, channelCount:1 | Audio: 기본 마이크                          | **VAD 초기화 시** (`use-voice-capture-and-recognition.ts`) |
| 18:02:28 | 186b0454-c080-4427-a068-82f493e5b050 | Audio: true<br>Video: true                                                 | Audio: 기본 마이크<br>Video: FaceTime 카메라 | **VideoBox 초기화 시** (`video-box.tsx:74`)                |
| 18:02:34 | fbe9e440-27ba-4d97-ac0d-b370b3bf533e | Video: 640x480, facingMode:user                                            | Video: FaceTime 카메라                      | **카메라 디바이스 열거 시?**                               |

### 카메라 체크 vs 마이크 체크 비교

| 항목               | 카메라 체크 | 마이크 체크 | 차이         |
| ------------------ | -------------- | -------------- | ------------ |
| 스트림 수       | **3개**        | **3개**        | 같은 패턴 |
| VAD 음성 스트림  | ✅ 발생        | ✅ 발생        | 같음         |
| VideoBox 음성+영상  | ✅ 발생        | ✅ 발생        | 같음         |
| 추가 영상 스트림 | ✅ 발생        | ✅ 발생        | 같음         |

### 중요한 발견

#### 1. **마이크 체크에서도 같은 중복 패턴**

- 카메라 체크와 완전히 동일한 스트림 3개 생성
- 화면의 목적과 상관없이 같은 중복이 발생

#### 2. **VideoBox의 범용적인 문제**

- 마이크 체크에서는 음성이 필요하지만, 그래도 중복된다
- VAD와 별개로 VideoBox가 독립적으로 음성 스트림 획득

#### 3. **근본 원인 확정**

- **VAD의 독립된 음성 스트림 획득**이 모든 화면에서 발생
- **VideoBox의 표준 audio+video 획득**이 병행 실행
- **추가 영상 스트림**(디바이스 변경 또는 초기화 관련)

### 마이크 체크 화면의 요건 vs 실제

| 요건                | 실제                    | 문제       |
| ------------------- | ----------------------- | ---------- |
| Audio + Video가 1개 | Audio×2 + Video×2       | 중복 획득  |
| 마이크 레벨 표시용  | VAD용과 VideoBox용으로 분리 | 처리 중복 |

### 대책의 긴급도

1. **최우선**: VAD와 VideoBox의 음성 스트림 통합
2. **높음**: 불필요한 영상 스트림 삭제
3. **중간**: 화면별 최적화(카메라 체크에서 음성 비활성화)

## 수정 구현과 결과

### 구현한 수정

#### VAD 스트림 공유 구현

```typescript
// use-voice-capture-and-recognition.ts:105-106
const vad = await MicVAD.new({
  stream: stream, // VideoBox에서 전달받은 stream을 사용
  // ... 기타 옵션
});
```

### 수정 결과(테스트 완료)

| 항목               | 수정 전 | 수정 후              | 개선        |
| ------------------ | ------- | -------------------- | ----------- |
| 스트림 수          | **3개** | **2개**              | ✅ 33% 감소 |
| VAD 전용 음성      | ✅ 발생 | ❌ 삭제              | ✅ 중복 해소 |
| VideoBox 음성+영상 | ✅ 발생 | ✅ 발생(VAD와 공유)  | ✅ 공유화   |
| 추가 영상 스트림   | ✅ 발생 | ✅ 발생              | 📋 다음 과제 |

### 검증 로그(18:20대)

```
18:20:06 - Audio+Video 스트림 (VideoBox+VAD 공유)
18:20:11 - Video만 있는 스트림 (조사 필요)
```

### 남은 과제

1. **추가 영상 스트림**의 원인 조사

   - 카메라 디바이스 변경 시의 처리?
   - VideoBox 내부의 중복 획득?

2. **카메라 체크 화면에서 음성 비활성화**
   - 불필요한 음성 처리를 완전히 제거

## 라이브 화면 도달까지의 종합 스트림 상황

### 전체 흐름 검증 로그(18:33대)

| 시각     | 스트림 ID                            | 제약 조건                              | 트랙                                       | 추정 화면/타이밍           |
| -------- | ------------------------------------ | -------------------------------------- | ------------------------------------------ | -------------------------- |
| 18:33:42 | 97263891-ea4c-4009-a219-9aeb6572cd74 | Audio: true<br>Video: deviceId 지정    | Audio: 기본 마이크<br>Video: FaceTime 카메라 | **카메라 체크 화면**     |
| 18:33:43 | a9ea0a5d-1ccd-4a77-a8d2-e91baf485b6b | Video: 640x480, facingMode:user        | Video: FaceTime 카메라                     | **카메라 체크 추가 획득** |
| 18:33:57 | 2f7bb482-229c-4524-a742-783e6ef1307a | Audio: deviceId:default<br>Video: true | Audio: 기본 마이크<br>Video: FaceTime 카메라 | **마이크 체크 화면**     |
| 18:33:57 | 385f16b0-e85a-4244-a7d8-84780e1728e7 | Video: 640x480, facingMode:user        | Video: FaceTime 카메라                     | **마이크 체크 추가 획득** |

### 화면별 스트림 분석

#### 카메라 체크(18:33:42-43)

- ✅ **개선 완료**: VAD 전용 음성 스트림 삭제
- ✅ **메인 스트림**: Audio+Video(VideoBox+VAD 공유)
- ❌ **문제**: 추가 Video 스트림(facingMode:user)

#### 마이크 체크(18:33:57)

- ✅ **개선 완료**: VAD 전용 음성 스트림 삭제
- ✅ **메인 스트림**: Audio+Video(VideoBox+VAD 공유)
- ❌ **문제**: 추가 Video 스트림(facingMode:user)

### 현재의 문제 패턴

1. **화면마다 스트림 2개 생성**

   - 메인 스트림(Audio+Video)
   - 추가 Video 스트림(같은 카메라에서 중복 획득)

2. **Video 제약의 차이**
   - 메인 스트림: `deviceId 지정` 또는 `true`
   - 추가 스트림: `640x480, facingMode:user`

### 추정 원인

1. **VideoBox 내부의 중복 획득**

   - 초기화 시의 스트림
   - 카메라 디바이스 변경/설정 시의 추가 스트림

2. **디바이스 열거 처리**
   - `enumerateDevices()` 이후의 검증용 스트림?
   - 카메라 성능 확인용 추가 획득?

### 우선순위

1. **높음**: 추가 Video 스트림 삭제(화면마다 스트림 1개로)
2. **중간**: 카메라 체크에서 음성 처리 비활성화
3. **낮음**: 최종 성능 측정

## 다음 단계

## 라이브 화면(면접 시작)의 스트림 상황

### 라이브 화면 관련 파일 목록

#### 1. 엔트리 포인트

- `/src/app/interview/trial/[sessionId]/page.tsx` - 라이브 화면의 루트 페이지

#### 2. 메인 컴포넌트

- `/src/components/contents/interview-screen/interview-screen.tsx` - 메인 면접 화면
- `/src/components/contents/interview-screen/index.ts` - 익스포트

#### 3. 녹화 관련 훅(getUserMedia 호출부)

- `/src/components/contents/interview-screen/hooks/use-screen-recording.hook.ts` - **화면 녹화**(getDisplayMedia)
- `/src/components/contents/interview-screen/hooks/use-user-video-recording.hook.ts` - **사용자 녹화**(getUserMedia×2)

#### 4. 영상 표시 컴포넌트

- `/src/components/features/interview-video-box/interview-video-box.tsx` - **표시용 VideoBox**
- `/src/components/shared/video-box/video-box.tsx` - **기반 VideoBox**(이미 조사 완료)

#### 5. 그 밖의 면접 관련 훅

- `/src/components/contents/interview-screen/hooks/use-upload-video-chunk.hook.ts` - 동영상 업로드
- `/src/components/contents/interview-screen/hooks/use-voice-to-text.hook.ts` - 음성 인식
- `/src/components/contents/interview-screen/hooks/use-enhanced-conversation-state-machine.hook.ts` - 대화 상태 관리

#### 6. 음성 처리 관련(이미 조사 완료)

- `/src/components/shared/video-box/hook/use-voice-capture-and-recognition.ts` - VAD 처리
- `/src/hooks/audio-hooks/use-audio-context.ts` - AudioContext 관리

### 주요 문제 지점

1. `use-user-video-recording.hook.ts:21-22` - Video + Audio 독립 획득
2. `use-screen-recording.hook.ts` - 화면 녹화 + Audio 획득
3. `interview-video-box.tsx` - 표시용 VideoBox(VideoBox 경유)

### 라이브 화면 로그 분석(18:41대)

| 시각     | 타입            | 제약 조건                                      | 트랙                                       | 추정 발생 지점                                                            |
| -------- | --------------- | ---------------------------------------------- | ------------------------------------------ | ------------------------------------------------------------------------- |
| 18:41:33 | getUserMedia    | Audio: true<br>Video: true                     | Audio: 기본 마이크<br>Video: FaceTime 카메라 | **InterviewVideoBox** (`interview-video-box.tsx` → `video-box.tsx`)       |
| 18:41:33 | getUserMedia    | Audio: deviceId:default<br>Video: deviceId 지정 | Error                                     | **디바이스 지정 오류** (`interview-video-box.tsx`)                        |
| 18:41:40 | getUserMedia    | Video: 640x480, facingMode:user                | Video: FaceTime 카메라                     | **facingMode 설정** (`video-box.tsx` 내부의 별도 처리)                    |
| 18:41:48 | getDisplayMedia | Audio: true<br>Video: 1920x1080, 30fps         | Audio: Tab audio<br>Video: 화면 공유       | **useScreenRecording** (`use-screen-recording.hook.ts`)                   |
| 18:41:48 | getUserMedia    | Video: true                                    | Video: FaceTime 카메라                     | **useUserVideoRecording** (`use-user-video-recording.hook.ts:21`)         |
| 18:41:48 | getUserMedia    | Audio: true                                    | Audio: 기본 마이크                         | **useUserVideoRecording** (`use-user-video-recording.hook.ts:22`)         |
| 18:41:50 | getUserMedia    | Audio: true                                    | Audio: 기본 마이크                         | **추가 음성 처리** (`use-screen-recording.hook.ts` 또는 `AudioContext` 관련) |

### 라이브 화면의 문제 분석

#### 1. **대량의 스트림 생성(7개)**

- 표시용, 녹화용, 오류 처리에서 여러 스트림이 생성
- 같은 디바이스에서 음성·영상 스트림을 여러 개 획득

#### 2. **녹화 기능의 중복**

- 화면 공유 녹화(getDisplayMedia)
- 사용자 영상 녹화(여러 번의 getUserMedia)
- 음성 녹음(여러 음성 스트림)

#### 3. **오류 처리에 따른 재시도**

- deviceId 지정에서 오류 발생
- 오류 후 폴백 처리에서 추가 스트림 생성

### 라이브 화면의 이상적인 구성

| 용도     | 현재                               | 이상                         |
| -------- | ---------------------------------- | ---------------------------- |
| 표시용   | Audio+Video×1                      | Audio+Video×1                |
| 녹화용   | Audio×2 + Video×1 + DisplayMedia×1 | 표시용 스트림을 녹화에서 공유 |
| 화면 공유 | DisplayMedia×1                    | DisplayMedia×1(필요할 때만)  |
| **합계** | **7개 스트림**                     | **2-3개 스트림**             |

### 가장 심각한 문제

1. **녹화용 독립 스트림 생성**

   - 표시용과 별개로 녹화 전용 스트림을 생성
   - 같은 디바이스에서 중복 획득

2. **음성의 과다 획득**
   - 표시용과 녹화용에서 음성을 따로 획득
   - VAD 처리용 음성까지 포함하면 더 복잡

## MediaStreamProvider 통합을 통한 최적화 결과(최신)

### 구현한 개선책

#### 1. useMediaStream 훅 일원화

```typescript
// use-media-stream.ts
interface UseMediaStreamOptions {
  optional?: boolean;
}

export const useMediaStream = (options: UseMediaStreamOptions = {}): MediaStream | null => {
  const { optional = false } = options;
  // optional이 true면 오류가 아니라 null을 반환한다
};
```

#### 2. VideoBox의 공유 스트림 대응

```typescript
// video-box.tsx
const sharedStream = useMediaStream({ optional: true });

// 공유 스트림을 쓸 수 있으면 그것을 사용하고, 없으면 자체 생성
if (sharedStream) {
  console.log('[VideoBox] 공유 스트림을 사용');
  stream = sharedStream;
} else {
  console.log('[VideoBox] 자체 스트림을 생성');
  stream = await navigator.mediaDevices.getUserMedia(constraints);
}
```

### 최적화 결과 검증(20:46대 로그)

| 시각     | 타입            | 제약 조건                              | 트랙                                       | 최적화 효과                                  |
| -------- | --------------- | -------------------------------------- | ------------------------------------------ | -------------------------------------------- |
| 20:46:16 | getUserMedia    | Audio: true<br>Video: true             | Audio: 기본 마이크<br>Video: FaceTime 카메라 | ✅ **MediaStreamProvider용 메인 스트림**   |
| 20:46:25 | getUserMedia    | Video: 640x480, facingMode:user        | Video: FaceTime 카메라                     | 📋 남아 있는 영상 스트림(조사 필요)          |
| 20:46:36 | getDisplayMedia | Audio: true<br>Video: 1920x1080, 30fps | Audio: Tab audio<br>Video: 화면 공유       | ✅ **필요한 화면 공유 스트림**               |

### 개선 효과

| 항목               | 수정 전     | 수정 후 | 개선율          |
| ------------------ | ----------- | ------- | --------------- |
| **총 스트림 수**   | **7개**     | **3개** | **✅ 57% 감소** |
| VAD 전용 음성      | ✅ 발생     | ❌ 삭제 | ✅ 중복 해소    |
| VideoBox 중복      | ✅ 다수 발생 | ❌ 통합 | ✅ 공유화 성공 |
| 필요한 스트림      | 혼재        | 명확화  | ✅ 목적별로 정리 |

### 남아 있는 과제

#### 1. facingMode:user 스트림(20:46:25)

- VideoBox 통합 후에도 발생하는 단독 영상 스트림
- 640x480 고정 해상도로 획득
- 카메라 성능 체크 또는 폴백 처리일 가능성

#### 2. 향후 대응 방침

1. **단기**: facingMode:user 스트림의 발생 원인 조사
2. **중기**: browser-check 컴포넌트 최적화
3. **장기**: 전반적인 최종 성능 측정

### 성과 정리

✅ **대폭 개선 달성**: 스트림 7개 → 3개(57% 감소)
✅ **MediaStreamProvider 통합**: 공유 스트림 기능 구현
✅ **코드 간소화**: 중복되는 독립 훅 삭제

## 다음 단계

1. ✅ **완료**: VAD 음성 스트림 중복 해소(셋업 화면)
2. ✅ **완료**: 라이브 화면의 스트림 상황 파악
3. ✅ **완료**: MediaStreamProvider 통합을 통한 대폭 최적화(스트림 7→3개)
4. 📋 **다음 과제**: 남아 있는 facingMode:user 스트림의 조사와 삭제
5. 📋 **중간**: browser-check 컴포넌트 최적화 검토
6. 📋 **낮음**: 전체 최적화와 성능 측정
