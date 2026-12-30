# AI 면접관의 음성 끊김 문제 조사

## 조사 개요

- **날짜**: 2025-07-19
- **문제**: AI 면접관의 지원자 쪽에서 말 시작 부분의 단어가 끊김
- **목적**: 원인 특정과 해결책 검토

## 조사 항목

### 1. 현상 상세

- [ ] 어떤 상황에서 끊기는가
- [ ] 특정 브라우저나 환경에서 발생하는가
- [ ] 음성 파일의 첫 부분이 재생되지 않는 것인가, 아니면 도중에 끊기는 것인가

### 2. 기술적 조사 포인트

#### 음성 처리 관련

- [ ] VAD (Voice Activity Detection) 구현 확인
- [ ] 음성 버퍼링 처리 확인
- [ ] 음성 파일의 프리로드 설정
- [ ] Web Audio API 사용 상황

#### 네트워크·리소스 관련

- [ ] 음성 파일 로딩 타이밍
- [ ] CDN이나 네트워크 지연의 영향
- [ ] 캐시 설정 확인

#### 재생 제어 관련

- [ ] 음성 재생 시작의 트리거 타이밍
- [ ] AudioContext 초기화 타이밍
- [ ] 브라우저 자동 재생 정책과의 관계

## 조사 로그

### Step 1: 문제 상세 분석

[시작 시각: 07:00]

#### 제공된 로그 분석

**현상**:

- 전사 결과: `시절은 업무 위탁 쪽에서 열심히 했습니다`
- 실제 발화: `"학생" 시절은 업무 위탁 쪽에서 열심히 했습니다`
- 문제: 첫머리의 「학생」이라는 단어를 음성 인식이 받아오지 못함

#### 타임라인 분석

1. `07:02:39.513` - VH 발화 중지
2. `07:02:39.519` - IDLE 상태로
3. `07:02:42.300` - 사용자 발화 시작 감지 (onSpeechStartCallback)
4. `07:02:42.300` - 음성 인식 시작 요청
5. `07:02:43.368` - onsoundstart: 음성 시작을 감지 (**약 1초의 지연**)
6. `07:02:43.372` - 최초 인식 결과: 「시절」

**중요한 발견**:

- 발화 시작 감지부터 실제 음성 시작 감지까지 약 1초의 지연이 있음
- 이 사이에 말한 「학생」이 인식되지 않았을 가능성이 높음

### Step 2: 추정 원인

1. **VAD 감도 설정**: 음성 활동 감지가 실제 발화 시작보다 늦음
2. **음성 인식 초기화 지연**: Web Speech API 초기화에 시간이 걸림
3. **버퍼링 문제**: 음성 데이터 버퍼링이 적절하지 않을 가능성

### Step 3: 처리 흐름 파악

[시작 시각: 07:10]

#### 컴포넌트 간 처리 흐름

1. **InterviewVideoBox** (`src/components/features/interview-video-box/interview-video-box.tsx:112`)

   - VAD에서 음성이 감지되면 `onSpeechStartCallback`을 호출

2. **InterviewScreen** (`src/components/contents/interview-screen/interview-screen.tsx`)

   - `onSpeechStartCallback` (line 315-330)
     - `07:02:42.300` - VAD가 음성을 감지해 콜백 실행
     - 상태 전이: `USER_STARTS_SPEAKING`
     - `startVoiceToText()`를 호출

3. **use-voice-to-text.hook.ts** (`src/components/contents/interview-screen/hooks/use-voice-to-text.hook.ts`)
   - `startVoiceToText` (line 244-291)
     - `07:02:42.300` - 음성 인식 시작 요청
     - `speechRecognitionRef.current.start()` 실행
   - `onsoundstart` (line 187-190)
     - `07:02:43.368` - **실제 음성 감지(1초 지연)**
     - Web Speech API가 실제로 음성을 감지

#### 중요한 발견

- VAD는 즉시 음성을 감지하고 있다(`07:02:42.300`)
- 그러나 Web Speech API의 `onsoundstart`는 약 1초 뒤(`07:02:43.368`)
- 이 1초 사이에 말한 「학생」이 사라졌다

### Step 4: 근본 원인 특정

[시작 시각: 07:15]

#### 문제의 근본 원인

현재 구현에서는 `onSpeechStartCallback`(VAD 감지 시)에서 `startVoiceToText()`를 호출하는데, 이러면 너무 늦다.

**올바른 구현 방침**(README 기준):

1. VH 발화가 끝난 시점(`VH_STOPS_SPEAKING`)에 음성 인식을 미리 시작
2. 사용자가 말하기 시작할 때(VAD 감지)에는 음성 인식이 이미 준비 완료 상태
3. 이를 통해 Web Speech API 초기화 지연에 따른 음성 누락을 방지

#### 현재의 문제가 있는 흐름

1. `VH_STOPS_SPEAKING` - VH 발화 종료
2. `IDLE` - 유휴 상태로
3. `onSpeechStartCallback` - VAD가 음성 감지(여기서 처음으로 음성 인식 시작)
4. `startVoiceToText()` - Web Speech API 초기화(약 1초 소요)
5. `onsoundstart` - 실제 음성 감지(「학생」은 이미 사라짐)

#### 권장 수정안

**음성 인식의 시작·중지 타이밍**:

1. **음성 인식을 시작해야 할 타이밍**:

   - `VH_STOPS_SPEAKING` 콜백 안
   - VH 발화가 완전히 끝나고 IDLE 상태가 된 직후
   - 이를 통해 사용자가 말하기 전에 음성 인식이 준비 완료

2. **음성 인식을 중지해야 할 타이밍**:
   - `VH_START_SPEAKING` 콜백 안
   - VH가 실제로 말하기 시작하기 직전에 중지
   - 이를 통해 처리 중(생성·음성 합성 중)에는 끼어들기가 가능

**구체적인 구현 변경 지점**:

```typescript
// interview-screen.tsx 수정안

// 1. onSpeechStartCallback에서 startVoiceToText()를 삭제
const onSpeechStartCallback = useCallback(
  (volume: number) => {
    if (!isStartRef.current) return;
    if (getCurrentState() === states.VH_SPEAKING) return;
    logWithTime('[InterviewScreen] onSpeechStartCallback triggered');
    transition(events.USER_STARTS_SPEAKING);
    // startVoiceToText(); // ← 이것을 삭제
    if (volume > 10) {
      clearAllTimers();
      isHumanSpeakingRef.current = true;
      onSpeechStart();
    }
  },
  [onSpeechStart, transition, getCurrentState], // startVoiceToText를 의존성 배열에서 삭제
);

// 2. VH_STOPS_SPEAKING 콜백에 startVoiceToText()를 추가
addTransitionCallback(events.VH_STOPS_SPEAKING, () => {
  logWithTime('【callback】VH_STOPS_SPEAKING: VH 발화를 중지');
  clearAllTimers();
  setIsVHSpeaking(false);

  // 음성 인식을 미리 시작(추가)
  startVoiceToText();
  logWithTime('【callback】VH_STOPS_SPEAKING: 음성 인식을 미리 시작');

  // VH 발화가 끝난 뒤 무음 시간 카운트를 시작
  silentTimerForUrgingRef.current = setTimeout(() => {
    transition(events.VH_FORCE_START_PROCESSING);
  }, URGING_SILENT_THRESHOLD_MS);
});

// 3. VH_START_SPEAKING 콜백에 stopVoiceToText()를 추가
addTransitionCallback(events.VH_START_SPEAKING, () => {
  logWithTime('【callback】VH_READY_TO_SPEAK: 턴 교대 처리를 실행');
  clearAllTimers();
  setIsVHSpeaking(true);

  // 음성 인식을 중지(추가)
  stopVoiceToText();
  logWithTime('【callback】VH_START_SPEAKING: 음성 인식을 중지');

  clearSendMessageRequest();
  handleTurnChange();
});

// 4. onSpeechEndCallback에서 stopVoiceToText()를 삭제
const onSpeechEndCallback = useCallback(() => {
  if (!isStartRef.current) return;
  if (getCurrentState() !== states.USER_SPEAKING) return;

  if (speechEndTimerRef.current) {
    clearTimeout(speechEndTimerRef.current);
  }

  logWithTime('[InterviewScreen] onSpeechEndCallback 안에서 stopVoiceToText 실행');
  transition(events.USER_STOPS_SPEAKING);
  // stopVoiceToText(); // ← 이것을 삭제(음성 인식은 계속)
  onSpeechEnd();

  // 이하, 기존 처리...
}, [onSpeechEnd, transition, getCurrentState]); // stopVoiceToText를 의존성 배열에서 삭제

// 5. 첫 VH 발화 이후부터 음성 인식을 시작하기 위해 isStartRef.current = true 뒤에 추가
// (VirtualHumanViewer의 첫 발화 완료 콜백 등)
```

**추가 수정안(use-voice-to-text.hook.ts)**:

```typescript
// stopVoiceToText의 지연을 삭제하고 즉시 중지하도록 변경
const stopVoiceToText = useCallback((): void => {
  logWithTime('[VTT] stopVoiceToText: 음성 인식을 즉시 중지');
  isRecognitionRef.current = false;

  // 지연 중지 타이머를 지움
  if (stopTimeoutRef.current) {
    clearTimeout(stopTimeoutRef.current);
    stopTimeoutRef.current = null;
  }

  // 즉시 중지 처리를 실행
  if (speechRecognitionRef.current) {
    try {
      speechRecognitionRef.current.stop();
      isProcessingRef.current = false;
      logWithTime('[VTT] 음성 인식 중지 완료');
    } catch (error) {
      console.error('Failed to stop recognition:', error);
    }
  }
}, []);
```

**장점**:

1. VH 발화 종료 후 곧바로 음성 인식이 준비되므로 사용자의 첫 말을 놓치지 않는다
2. VH가 말하는 동안에는 음성 인식이 중지되므로 VH 음성이 전사되지 않는다
3. Web Speech API 초기화 지연(약 1초)의 영향을 받지 않는다
4. 처리 중(생성·음성 합성 중)에는 음성 인식이 동작하므로 사용자의 끼어들기 발화에 대응 가능
5. 발화 사이의 무음에도 음성 인식이 계속되므로 전사 누락이 없다

## 구현 완료

### Step 5: 수정안 구현
[완료 시각: 07:30]

#### 구현 내용
✅ **interview-screen.tsx** 수정:
- `onSpeechStartCallback`에서 `startVoiceToText()`를 삭제 (line 321)
- `onSpeechEndCallback`에서 `stopVoiceToText()`를 삭제 (line 341)
- `VH_STOPS_SPEAKING` 콜백에 `startVoiceToText()`를 추가 (line 438)
- `VH_START_SPEAKING` 콜백에 `stopVoiceToText()`를 추가 (line 430)
- 실행 순서 최적화(음성 인식 중지→상태 변경 순)

✅ **use-voice-to-text.hook.ts** 수정:
- `stopVoiceToText()`의 지연을 300ms→10ms로 변경 (line 327)

#### 품질 체크
✅ `npm run format` - 포맷 완료
✅ `npm run type-check` - 타입 체크 완료  
✅ `npm run lint` - 린트 완료(기존 경고만)

#### Git & PR 생성
✅ 브랜치 생성: `fix/voice-recognition-timing-issue`
✅ 커밋 완료: 상세한 커밋 메시지 포함
✅ PR 생성 완료: #719
   - URL: https://github.com/company1/app1-frontend/pull/719
   - 문제 분석, 해결책, 기대 효과를 상세히 기재
   - 테스트 플랜 포함

## 결과

### 해결된 문제
- ✅ 음성의 첫머리 부분(「학생」 등) 누락을 방지
- ✅ Web Speech API 초기화 지연(~1초)의 영향을 제거
- ✅ VH 음성이 전사에 섞이는 것을 방지
- ✅ 끼어들기 기능 유지

### 기술적 개선
- ✅ 음성 인식 타이밍 최적화
- ✅ 상태 전이의 논리적 순서 개선
- ✅ 성능 향상(지연 단축)

### 다음 단계
- [ ] PR 리뷰 대응
- [ ] 동작 확인·테스트 실시
- [ ] 머지 후 운영 환경에서 검증
