# VH 응답 정지 문제 조사 보고서

**조사일**: 2025-12-11
**보고자**: Claude Code
**상태**: 조사 완료(수정 미실시)

---

## 문제 개요

Virtual Human(VH)이 사용자 발화 후 응답하지 않게 되는 문제가 발생하고 있다.

### 발생 조건

- 사용자가 발화를 마친 뒤
- 음성 인식 처리 중에 상태 전이가 발생한 경우

### 증상

콘솔 로그에 다음 패턴이 출력된다:

```
⚠ Unexpected state: USER_SPEECH_CHECK with event: VH_START_SPEAKING_BRIEF
⚠ Unexpected state: USER_SPEECH_CHECK with event: VH_FORCE_START_PROCESSING
🐸 ## caseType: CASE1
🐸 ## caseType: CASE3
🚫 상태가 변경되어 처리를 중단: IDLE
```

---

## 근본 원인 분석

### 원인 1: 비동기 처리 중 상태 변경(치명적)

**해당 파일**: `src/components/contents/interview-screen/interview-screen.tsx`
**해당 줄**: 400-426

#### 문제의 코드

```typescript
addTransitionCallback(events.CHECK_USER_SPEECH, async () => {
  logWithTime('✋✋【callback】CHECK_USER_SPEECH: 발화 내용 확인');
  const isTransition = await processUserSpeechAndDetermineAction();  // 비동기 처리: 수 초 걸린다
  logWithTime('✋✋【callback】CHECK_USER_SPEECH: 발화 내용 완료');

  // 비동기 처리 완료 후 상태를 다시 확인
  const currentState = getCurrentState();
  if (currentState !== states.USER_SPEECH_CHECK) {
    // 이미 다른 상태로 전이한 경우에는 처리를 중단
    logWithTime('🚫 상태가 변경되어 처리를 중단:', currentState);
    return;  // ← VH_START_PROCESSING으로의 전이가 일어나지 않는다!
  }

  if (isTransition) {
    const request = createSendMessageRequest(sendMessageRef.current);
    addMessageToHistory(request.message, false, request.id, request.prevRequestId);
    transition(events.VH_START_PROCESSING);  // 여기서 처음으로 상태 전이
  } else {
    transition(events.REJECT_SPEECH_TEXT);
  }
});
```

#### 문제의 메커니즘

1. `processUserSpeechAndDetermineAction()`은 비동기 처리이며, 형태소 분석 API 호출 등이 포함되어 2초 이상 걸릴 수 있다
2. 그 사이에 `VH_FORCE_START_PROCESSING`(5초 타임아웃) 등 다른 이벤트가 발생
3. 상태가 `USER_SPEECH_CHECK`에서 `IDLE`이나 `VH_PRE_PROCESSING`으로 변경된다
4. 비동기 처리가 완료되어도 「상태가 변경되어 처리를 중단」이 된다
5. `VH_START_PROCESSING`으로 전이하지 않아 VH의 응답 생성이 시작되지 않는다

---

### 원인 2: 상태 전이 정의 부족

**해당 파일**: `src/components/contents/interview-screen/hooks/use-enhanced-conversation-state-machine.hook.ts`
**해당 줄**: 76-81

#### 문제의 코드

```typescript
case states.USER_SPEECH_CHECK:
  if (event === events.USER_STARTS_SPEAKING) newState = states.USER_INTERRUPTS;
  else if (event === events.VH_START_PROCESSING) newState = states.VH_PROCESSING;
  else if (event === events.REJECT_SPEECH_TEXT) newState = states.IDLE;
  else if (event === events.VH_STOPS_SPEAKING_BRIEF) 'do nothing';
  else console.warn(`Unexpected state: ${currentState} with event: ${event}`);
```

#### 정의되지 않은 전이

| 이벤트 | 상태 전이 정의 | 실제 발생 |
|---------|----------|---------|
| VH_START_SPEAKING_BRIEF | 미정의 | 발생한다 |
| VH_FORCE_START_PROCESSING | 미정의 | 발생한다 |

이 이벤트들이 `USER_SPEECH_CHECK` 상태에서 발생하면 「Unexpected state」 경고가 출력된다.

---

### 원인 3: 참조 불일치(CASE 판정의 모순)

**해당 파일**: `src/components/contents/interview-screen/hooks/use-speech-sufficiency-check.hook.ts`
**해당 줄**: 39-63, 65-135

#### 문제의 메커니즘

1. `waitForToutiCheck()`에서 최대 750ms 대기
2. 대기 중에 `userMessageRef.current`가 갱신될 가능성
3. 첫 번째 판정: 이전 텍스트로 `CASE3`(불충분) 판정
4. 두 번째 판정: 새 텍스트로 `CASE1`(충분) 판정
5. 둘 다 실행되어 모순된 결과가 로그에 출력된다

#### CASE 판정 로직

```typescript
let caseType = 'CASE3';  // 기본값: 불충분

// CASE1 판정(충분하다고 판단하는 조건)
if (
  END_SYMBOLS.includes(text.slice(-1)) ||  // 구두점으로 끝난다
  POSList[POSList.length - 1].pos === '終助詞' ||
  POSList[POSList.length - 1].pos === '助動詞' ||
  (text.length >= 10 && text.endsWith('はい')) ||
  text.endsWith('ください') ||
  (POSList[POSList.length - 1].pos === '助詞' && POSList[POSList.length - 1].surface === 'か')
) {
  caseType = 'CASE1';
}
```

---

## 타이밍 문제 상세

### 처리 시간 내역

| 처리 | 소요 시간 | 시작 시점 |
|------|--------|-------------|
| onSpeechEnd → CHECK_USER_SPEECH | 1.3초 | 발화 종료 직후 |
| waitForToutiCheck(도치법 판정) | 최대 750ms | CHECK_USER_SPEECH 시작 직후 |
| 형태소 분석 API 호출 | 변동(100ms~수 초) | waitForToutiCheck 후 |
| **총 처리 시간** | **2초~5초 이상** | - |
| VH_FORCE_START_PROCESSING 트리거 | 5초 | 발화 종료부터 |

### 문제 발생 시퀀스

```
t=0ms     : 사용자 발화 종료
t=1.3s    : CHECK_USER_SPEECH 이벤트 발생
t=1.3s    : isSpeechContentSufficient() 호출 시작
t=1.3s~   : waitForToutiCheck 실행 중, 텍스트가 갱신될 가능성
t=2.05s~  : 형태소 분석 API 호출 대기
           ↓(API 지연 + 이벤트 루프 지연)
t=5s      : VH_FORCE_START_PROCESSING 이벤트 발생
           → 상태가 USER_SPEECH_CHECK에서 VH_PRE_PROCESSING으로 변경
           ↓
t=5.x     : isSpeechContentSufficient()의 비동기 처리 완료
           → currentState가 USER_SPEECH_CHECK가 아니다
           → 「상태가 변경되어 처리를 중단」
           → VH_START_PROCESSING으로 전이하지 않는다
           → VH의 응답이 생성되지 않는다
```

---

## 영향 범위

같은 hooks를 사용하는 모든 화면에서 발생할 가능성이 있다:

| 파일 | 화면 |
|---------|------|
| `src/components/contents/interview-screen/interview-screen.tsx` | 메인 인터뷰 화면 |
| `src/components/contents/interview-screen/interview-screen-mobile.tsx` | 모바일 버전 |
| `src/components/contents/v2/interview-screen/interview-screen.tsx` | V2 버전 |
| `src/components/contents/presentation-screen/presentation-screen.tsx` | 프레젠테이션 화면 |
| `src/components/contents/tutorial-screen/tutorial-screen.tsx` | 튜토리얼 화면 |

---

## 권장 수정 방침

### 방침 1: 상태 전이 정의 추가(근본 해결·권장)

`USER_SPEECH_CHECK` 상태에서 다음으로의 전이를 정의:
- `VH_FORCE_START_PROCESSING` → `VH_PRE_PROCESSING`으로
- `VH_START_SPEAKING_BRIEF` → 적절한 상태로(또는 무시)

**왜 근본 해결이 되는가**:

현재 상태의 문제:
```
USER_SPEECH_CHECK → VH_FORCE_START_PROCESSING 발생 → 전이 없음(경고만)
→ 비동기 처리 완료 시 상태 확인 → 상태 변경 없음 or 다른 경로로 IDLE
→ VH 응답 처리가 시작되지 않는다
```

수정 후:
```
USER_SPEECH_CHECK → VH_FORCE_START_PROCESSING 발생 → VH_PRE_PROCESSING
→ VH 응답 처리가 시작된다(CHECK_USER_SPEECH 완료를 기다리지 않는다)
```

`VH_FORCE_START_PROCESSING`은 「사용자가 5초간 침묵한 경우 VH가 강제로 처리를 시작하는」 이벤트다.
이 이벤트의 전이가 올바르게 정의되면 비동기 처리 완료를 기다리지 않고 VH 응답 처리가 시작되어 문제가 해결된다.

**효과**: VH 응답 정지 문제의 근본 해결
**영향 범위**: 상태 머신 파일 1개만

### 방침 2: 참조 고정(CASE 판정 모순 해소)

`waitForToutiCheck()` 호출 전에 텍스트를 스냅샷으로 저장하고, 처리 중에는 고정한 텍스트를 사용한다.

```typescript
const isSpeechContentSufficient = async (): Promise<SufficiencyResult> => {
  // 스냅샷 취득
  const textSnapshot = userMessageRef.current;

  // 이후에는 textSnapshot을 사용
  await waitForToutiCheck(POSList, textSnapshot);
  // ...
};
```

**효과**: CASE1/CASE3 판정의 모순 해소
**한계**: 최신 텍스트가 반영되지 않을 가능성(다만 보통은 문제없음)

### 방침 3: 비동기 처리 취소 메커니즘 추가(옵션)

`AbortController`를 사용해 상태가 변경될 때 진행 중인 비동기 처리를 취소한다.

```typescript
const abortControllerRef = useRef<AbortController | null>(null);

addTransitionCallback(events.CHECK_USER_SPEECH, async () => {
  abortControllerRef.current?.abort();
  abortControllerRef.current = new AbortController();

  try {
    const isTransition = await processUserSpeechAndDetermineAction({
      signal: abortControllerRef.current.signal
    });
    // ...
  } catch (e) {
    if (e.name === 'AbortError') return;
    throw e;
  }
});
```

**효과**: 더 깔끔한 구현, 불필요한 처리의 조기 종료
**주의**: 방침 1로 문제가 해결되면 필수는 아니다

### 방침 4: 배타 제어 추가(옵션)

`isSpeechContentSufficient()`의 동시 실행을 막는 잠금 메커니즘을 추가한다.

**효과**: 중복 실행에 따른 모순 방지
**한계**: 방침 1로 문제가 해결되면 필수는 아니다

---

## 수정 우선순위

| 우선순위 | 방침 | 이유 |
|--------|------|------|
| **높음** | **방침 1(상태 전이 정의 추가)** | **근본 해결** - VH_FORCE_START_PROCESSING에서 응답 처리 시작 |
| 중간 | 방침 2(참조 고정) | CASE 판정의 모순 해소(별개 문제) |
| 낮음 | 방침 3(AbortController) | 더 깔끔한 구현(옵션) |
| 낮음 | 방침 4(배타 제어) | 부분적인 해결(옵션) |

---

## 관련 파일 목록

| 파일 | 역할 |
|---------|------|
| `src/components/contents/interview-screen/interview-screen.tsx` | 메인 화면의 콜백 처리 |
| `src/components/contents/interview-screen/hooks/use-enhanced-conversation-state-machine.hook.ts` | 상태 머신 정의 |
| `src/components/contents/interview-screen/hooks/use-speech-sufficiency-check.hook.ts` | 발화 충분성 체크 |
| `src/components/features/engine1-viewer/hooks/use-speech-to-text.hook.ts` | 음성 인식 처리 |
| `src/components/features/engine1-viewer/hooks/use-voice-to-text.hook.ts` | 음성 인식 처리(레거시) |

---

## 다음 단계

1. ~~수정 방침 결정~~ → **방침 1(상태 전이 정의 추가)을 채택**
2. 상태 머신에 전이 정의 추가
3. 영향 범위 확인(같은 hooks를 사용하는 화면)
4. 테스트 실시
5. 운영 환경에서 모니터링
