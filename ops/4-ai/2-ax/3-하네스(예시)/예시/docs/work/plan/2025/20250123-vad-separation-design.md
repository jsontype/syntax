# VAD 로직 분리와 PC/모바일 공존 설계

## 개요
- **목적**: VideoBox에서 VAD 로직을 분리해, PC판과 모바일판에서 서로 다른 음성 감지 전략을 공존시킨다
- **배경**: PR#1104에서 모바일판의 VAD 비활성화를 구현했으나 PC판과의 공존이 필요
- **작성일**: 2025-01-23

## 현황 분석

### VideoBox 사용 위치
| 화면 | VAD 사용 | 테두리 표시 | 용도 |
|------|---------|----------|------|
| PC판 인터뷰 | ✅ | ✅(초록/회색) | 발화 감지·시각 피드백 |
| 모바일판 인터뷰 | ❌ | ❌ | transcripting 기반 감지 |
| 튜토리얼 화면 | ✅ | ✅ | 발화 감지 |
| 카메라 확인 | ❌ | ❌ | 디바이스 확인만 |
| 마이크 확인 | ❌ | ✅(정적) | 디바이스 확인만 |

### VAD 결과의 사용 현황

#### PC판(interview-screen.tsx)
- **VAD 기반 발화 감지**: `useVoiceCaptureAndRecognition`
- **`onSpeechStartCallback`**: `USER_STARTS_SPEAKING` 이벤트 → 상태 머신 전이
- **`onSpeechEndCallback`**: `USER_STOPS_SPEAKING` 이벤트 → 상태 머신 전이
- **`isMicRecording`**: UI 상태 관리(`setIsMicRecording`)
- **`isHumanSpeaking`**: 테두리 색 제어(초록/회색)

#### 모바일판(interview-screen-mobile.tsx)
- **transcripting 기반 발화 감지**: `useSpeechToText`의 `transcripting`을 감시
- **`onSpeechStartCallback`**: 현재 VAD가 비활성이라 호출되지 않음 → 상태 머신의 정합성 문제
- **`onSpeechEndCallback`**: 현재 VAD가 비활성이라 호출되지 않음 → 상태 머신의 정합성 문제
- **대체 구현**: `transcripting` 갱신 시 `USER_STARTS_SPEAKING`을 직접 트리거(296-320행)

#### 사전 준비 화면
- **VAD 사용 없음**: 카메라·마이크 확인만
- **콜백 불필요**: 상태 머신과의 연동 없음

### 문제점
1. **상태 머신의 부정합**: 모바일판에서 VAD 콜백이 비활성화되어 있다
2. **발화 감지 중복**: transcripting 기반 + VAD 콜백의 이중 구현
3. **VAD 로직이 VideoBox 내부에 강하게 결합**
4. **모바일/PC 전환이 어렵다**(주석 처리로 대응)

## `use-speech-to-text.hook.ts`에서의 콜백 호출 검토

### 안: 음성 인식 훅으로 VAD 콜백 대체

```typescript
// use-speech-to-text.hook.ts에 콜백 추가
export const useSpeechToText = (
  language: string = 'ja',
  onSpeechStart?: (volume: number) => void,  // 신규 추가
  onSpeechEnd?: () => void,                  // 신규 추가
) => {
  // transcripting 변화를 감시해 콜백 호출
  useEffect(() => {
    if (transcripting && !prevTranscriptingRef.current) {
      // 발화 시작(transcripting이 빈 값 → 문자열로 변화)
      onSpeechStart?.(50); // 더미 volume 값
    }
    if (!transcripting && prevTranscriptingRef.current) {
      // 발화 종료(transcripting이 문자열 → 빈 값으로 변화)
      onSpeechEnd?.();
    }
    prevTranscriptingRef.current = transcripting;
  }, [transcripting, onSpeechStart, onSpeechEnd]);
};
```

### 이 방법의 영향

#### 장점
1. **상태 머신의 정합성 유지**: PC판과 같은 이벤트 플로를 사용
2. **기존 코드 재사용**: `onSpeechStartCallback`/`onSpeechEndCallback` 처리를 그대로 이용
3. **VideoBox 단순화**: VAD 로직을 VideoBox에서 제거할 수 있다

#### 단점
1. **발화 감지 정확도 차이**: VAD(실시간 음량) vs 음성 인식(문자화 후)은 타이밍이 다르다
2. **지연 가능성**: 음성 인식 결과를 기다리느라 발화 감지가 늦어짐
3. **기존과의 중복**: 모바일판은 이미 transcripting 기반 처리가 구현되어 있음(296-320행)

#### 현재 모바일판의 구현 상황
- **296-320행**: transcripting 갱신 시 `USER_STARTS_SPEAKING`을 이미 직접 트리거
- **VAD 콜백**: VideoBox에서 호출되지 않지만 대체 로직으로 이미 대응

### 결론
**현재 모바일판은 이미 적절히 동작하고 있을 가능성이 높다**. `use-speech-to-text.hook.ts`에 콜백을 추가하면:
- 중복 구현이 된다
- 정확도 저하 가능성
- 기존 동작에 악영향

## 수정된 구현 계획

### Phase 1: 현상 유지 + 정리(권장)

#### TODO 목록
- [ ] **현재 구현 상황 확인**: 모바일판 동작이 정상인지 검증
- [ ] **VideoBox 정리**: 주석 처리된 VAD 코드의 적절한 처리
- [ ] **프로퍼티 정리**: 불필요한 VAD 관련 프로퍼티의 조건 분기
- [ ] **문서 갱신**: PC판과 모바일판의 발화 감지 방식 차이를 명기

## PC판과 모바일판 비교 정리

### PC판(현재 구현)
```typescript
// interview-screen.tsx
const onSpeechStartCallback = (volume: number) => {
  transition(events.USER_STARTS_SPEAKING); // 상태 머신 제어
};
const onSpeechEndCallback = () => {
  transition(events.USER_STOPS_SPEAKING); // 상태 머신 제어
};

// VideoBox 안에서 VAD 실행
<VideoBox 
  onSpeechStartCallback={onSpeechStartCallback}
  onSpeechEndCallback={onSpeechEndCallback}
  isRunningVAD={true}
/>
```

### 모바일판(PR#1104 이후)
```typescript
// interview-screen-mobile.tsx
// 1. VideoBox 안의 VAD는 비활성화(주석 처리)
<VideoBox 
  // VAD 콜백은 넘기지만 VideoBox 안에서 비활성화되어 호출되지 않는다
  onSpeechStartCallback={onSpeechStartCallback} // 호출되지 않음
  onSpeechEndCallback={onSpeechEndCallback}     // 호출되지 않음
/>

// 2. 대체: transcripting 기반 발화 감지(296-320행)
useEffect(() => {
  if (transcripting) {
    transition(events.USER_STARTS_SPEAKING); // VAD 대체
  }
}, [transcripting]);
```

### 문제 정리

#### 1. `use-speech-to-text.hook.ts`에서 콜백을 호출할 때의 영향

**만약 `use-speech-to-text.hook.ts` 안에서 `onSpeechStartCallback`을 호출하면:**

```typescript
// 모바일판에서의 이중 호출
// 1. use-speech-to-text.hook.ts 안에서 transcripting → onSpeechStartCallback
// 2. interview-screen-mobile.tsx 안에서 transcripting → USER_STARTS_SPEAKING

// 결과: 같은 이벤트가 2회 발화
transition(events.USER_STARTS_SPEAKING); // 1번째
transition(events.USER_STARTS_SPEAKING); // 2번째(중복)
```

**영향:**
- 상태 머신의 중복 전이
- 타이머의 중복 리셋
- 로그 중복 출력
- 예기치 않은 부작용 가능성

### 권장 설계 방침

#### Option A: 현상 유지(권장)
- **모바일판**: transcripting 기반 발화 감지를 계속 사용
- **PC판**: VAD 기반 발화 감지를 계속 사용
- **VideoBox**: `disableVAD` 프로퍼티로 조건 분기

#### Option B: 통일화(리스크 높음)
- 양쪽 모두 transcripting 기반으로 통일
- PC판의 기존 로직을 대폭 변경
- 발화 감지 정확도가 달라질 리스크

## 권장 구현 계획

### Phase 1: 현황 정리와 클린업

#### 구현 방침
1. **모바일판의 현재 동작 유지**
2. **VideoBox의 주석 처리 코드를 적절히 처리**
3. **PC판 동작에 영향을 주지 않는다**
4. **향후 확장성 확보**

### 2. InterviewVideoBox 변경

```typescript
// src/components/features/interview-video-box/interview-video-box.tsx

type Props = {
  // 기존 프로퍼티
  isRunningVAD: boolean;
  // ...
  
  // 신규 추가
  disableVAD?: boolean; // VAD 비활성화 플래그 추가
};

export const InterviewVideoBox: React.FC<Props> = React.memo(({
  disableVAD = false,
  // ...
}) => {
  return (
    <VideoBox
      // 기존 프로퍼티
      isRunningVAD={isRunningVAD}
      // ...
      
      // 신규 추가
      disableVAD={disableVAD}
    />
  );
});
```

### 3. 각 화면에서의 사용

```typescript
// 모바일판 인터뷰 화면
// src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx
<InterviewVideoBox
  isRunningVAD={isStartRef.current}
  disableVAD={true} // 모바일판은 VAD 비활성
  // ...
/>

// PC판 인터뷰 화면
// src/components/contents/interview-screen/interview-screen.tsx
<InterviewVideoBox
  isRunningVAD={isStartRef.current}
  disableVAD={false} // PC판은 VAD 활성(기본값이므로 생략 가능)
  // ...
/>

// 튜토리얼 화면
// src/components/contents/tutorial-screen/tutorial-screen.tsx
<InterviewVideoBox
  isRunningVAD={isStartRef.current}
  // disableVAD는 지정 없음(기본값 false = VAD 활성)
  // ...
/>
```

## 구현 순서

1. **VideoBox 수정**
   - disableVAD 프로퍼티 추가
   - 조건 분기 로직 구현
   - 테두리 표시의 독립화

2. **InterviewVideoBox 수정**
   - 프로퍼티 전달

3. **각 화면 갱신**
   - 모바일판에서 disableVAD=true 설정
   - PC판은 변경 없음(기본 동작 유지)

4. **주석 처리 코드 삭제**
   - PR#1104에서 주석 처리한 부분 정리

## 테스트 항목

### 기능 테스트
- [ ] PC판 인터뷰: VAD 활성, 초록 테두리 표시 확인
- [ ] 모바일판 인터뷰: VAD 비활성, 테두리 없음 확인
- [ ] 튜토리얼 화면: VAD 활성 확인
- [ ] 카메라/마이크 확인: 영향 없음 확인

### 회귀 테스트
- [ ] 음성 인식 기능 동작 확인
- [ ] 영상 표시의 정상 여부
- [ ] 디바이스 전환 동작

## 영향 범위

### 직접 영향을 받는 파일
- `src/components/shared/video-box/video-box.tsx`
- `src/components/features/interview-video-box/interview-video-box.tsx`
- `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx`

### 간접적으로 확인이 필요한 파일
- `src/components/contents/interview-screen/interview-screen.tsx`
- `src/components/contents/tutorial-screen/tutorial-screen.tsx`
- `src/components/contents/interview-setup/camera-check/camera-check.tsx`
- `src/components/contents/interview-setup/mic-check/mic-check.tsx`

## 리스크와 대책

| 리스크 | 영향도 | 대책 |
|--------|--------|------|
| PC판의 VAD 동작이 달라짐 | 높음 | 기본값으로 PC판 동작을 유지 |
| 테두리 표시 로직의 버그 | 중간 | 충분한 조건 분기 테스트 |
| 성능 저하 | 낮음 | 조건 분기에 의한 최소한의 처리 추가 |

## 향후 확장성

이 Phase 1 구현으로 다음과 같은 확장이 쉬워진다:
- 다른 음성 감지 알고리즘 추가
- 디바이스/브라우저별 최적화
- A/B 테스트를 통한 음성 감지 정확도 개선
- Phase 2에서 Strategy Pattern으로 이행

## 참고 자료
- PR#1104: VAD 비활성화의 초기 구현
- `docs/work/bug/2025/20250822-ios17-speech-recognition-mimetype-error.md`: iOS 음성 인식 문제