# 30초 지연 문제 분석 리포트(Web Speech API)

**날짜**: 2025-12-12(최종 갱신: 2025-12-24)
**조사자**: Claude
**상태**: 근원 원인은 미규명·**방침 A(상태 전이)를 권장**

## 결론

**`continuous: true`로 설정한 Web Speech API가 `recognition.stop()` 호출 없이 방치되면, 약 14초간 추가 음성을 기다린 뒤 타임아웃으로 `onsoundend`가 발생한다. 이후 음성 인식이 초기화되고, 주변 소리가 감지되기까지 12초, VH 처리에 4초가 걸려 총 약 30초의 지연이 발생했다.**

---

## 전체 상태 전이 흐름(17:01:53 ~ 17:02:40)

### 상세 타임라인(17:01:53 ~ 17:02:10)

| 시각 | 상태 전이 | 이벤트/트리거 | 비고 |
|------|----------|-------------------|------|
| 17:01:53.761 | - | onSpeechEndCallback | 첫 발화 종료 감지 |
| 17:01:53.767 | USER_SPEAKING → USER_STOPS_SPEAKING | 자동 | |
| 17:01:53.767 | → IDLE | 자동 | 유휴 시간 시작 |
| 17:01:53.769 | - | sendMessageRef 설정 | |
| 17:01:53.770 | IDLE → CHECK_USER_SPEECH | 자동 | |
| 17:01:53.772 | - | [callback] 발화 내용 확인 | isSpeechContentSufficient 시작 |
| 17:01:53.830 | - | caseType: CASE1 | 5초 대기 시작 |
| 17:02:00.900 | USER_INTERRUPTS → USER_STARTS_SPEAKING | 사용자 끼어들기 | **사용자가 다시 발화 시작** |
| 17:02:02.934 | → USER_SPEAKING | 자동 | 사용자 발화 중 |
| 17:02:02~05 | (음성 인식 결과 계속) | - | 사용자 발화 중(로그 확인 완료) |
| ~17:02:05~07 | → USER_SPEECH_CHECK(추정) | onSpeechEndCallback? | **상태 전이 로그 없음, 콜백 로그 없음** |
| 17:02:10.462 | USER_SPEECH_CHECK | VH_FORCE_START_PROCESSING | **'do nothing'으로 무시된다** |

### 문제 발생 지점 상세

```
17:02:10.462  ## Change state: USER_SPEECH_CHECK --> VH_FORCE_START_PROCESSING
              ↑
              상태: USER_SPEECH_CHECK
              이벤트: VH_FORCE_START_PROCESSING
              결과: 'do nothing' → 상태 전이 없음 → 콜백 미발생 → stopVoiceToText() 미호출
```

---

## 30초 지연 타임라인(실측값)

**영상 시각**: 22:35 ~ 23:04(로그 시각: 17:02:10 ~ 17:02:40)

```mermaid
gantt
    title 30초 지연 내역(17:02:10 이후)
    dateFormat YYYY-MM-DD HH:mm:ss
    axisFormat %H:%M:%S

    section Delay Phases
    Web Speech API Timeout (14s)       :crit, a1, 2025-01-01 17:02:10, 14s
    Re-init and Wait for Audio (12s)   :active, a2, 2025-01-01 17:02:24, 12s
    VH Processing (4s)                 :a3, 2025-01-01 17:02:36, 4s

    section Events
    VH_FORCE_START_PROCESSING (do nothing) :milestone, m1, 2025-01-01 17:02:10, 0d
    onsoundend (reinit)                :milestone, m2, 2025-01-01 17:02:24, 0d
    Sound detected (주변 소리)              :milestone, m3, 2025-01-01 17:02:36, 0d
    VH_START_SPEAKING                  :milestone, m4, 2025-01-01 17:02:40, 0d
```

```mermaid
sequenceDiagram
    participant User as 사용자
    participant WSA as Web Speech API
    participant SM as 상태 머신
    participant VH as Virtual Human

    Note over User,VH: 17:01:53 - 첫 발화 종료
    User->>SM: onSpeechEndCallback
    SM->>SM: USER_SPEAKING → USER_STOPS_SPEAKING → IDLE
    SM->>SM: CHECK_USER_SPEECH (isSpeechContentSufficient 시작)

    Note over User,VH: 17:02:00 - 사용자 끼어들기 발화
    User->>SM: USER_INTERRUPTS → USER_STARTS_SPEAKING
    SM->>SM: → USER_SPEAKING

    Note over User,VH: 17:02:02~05 - 사용자 발화 계속
    Note over SM: 음성 인식 결과만 있음(상태 전이 로그 없음)

    Note over User,VH: ~17:02:05~07 - 발화 종료(추정)
    Note over SM: 상태 전이 로그 없음<br/>CHECK_USER_SPEECH 콜백 로그 없음

    rect rgb(255, 150, 150)
        Note over SM: 17:02:10 VH_FORCE_START_PROCESSING 발생<br/>그러나 'do nothing'으로 무시된다<br/>stopVoiceToText()가 호출되지 않는다!
    end

    rect rgb(255, 200, 200)
        Note over WSA: 14초간 타임아웃 대기<br/>(recognition.stop() 미호출)
    end

    WSA->>WSA: 17:02:24 onsoundend 발생

    rect rgb(255, 230, 200)
        Note over WSA: 재초기화 + 새 음성 입력 대기<br/>(12초간)
    end

    Note over User,VH: 17:02:36 - 주변 소리 발생
    WSA->>SM: 새 음성 감지 → tokenize_text API 호출
    SM->>SM: CHECK_USER_SPEECH callback 완료
    SM->>SM: VH_START_PROCESSING

    rect rgb(200, 255, 200)
        Note over VH: 4초간 VH 처리
    end

    SM->>VH: 17:02:40 VH_START_SPEAKING
    VH->>WSA: stopVoiceToText()

    Note over User,VH: 17:02:40 - VH 응답 시작(30초 지연)
```

### 각 구간 상세

| 구간 | 시각 | 경과 시간 | 처리 내용 |
|------|------|----------|----------|
| 시작 | 17:02:10 | 0초 | 마지막 음성 인식 결과(사용자 발화 종료) |
| 대기 | 17:02:10 ~ 17:02:24 | **14초** | Web Speech API 타임아웃 대기(continuous: true) |
| 재초기화+대기 | 17:02:24 ~ 17:02:36 | **12초** | onsoundend 후 재초기화, 새 음성 입력 대기 |
| 음성 감지 | 17:02:36 | +26초 | **주변 소리 발생** → 새 음성으로 감지 |
| 처리 시작 | 17:02:36.612 | +26초 | CHECK_USER_SPEECH: 발화 내용 완료 |
| 상태 전이 | 17:02:36.625 | +26초 | VH_START_PROCESSING: VH의 발화 처리 시작 |
| VH 응답 | 17:02:40.161 | +30초 | VH_READY_TO_SPEAK |
| 종료 | 17:02:40.169 | +30초 | VH_START_SPEAKING: 음성 인식 정지 |

> **주의**: 17:02:36의 주변 소리가 없었다면 지연이 더 길어졌을 가능성이 있다.
> Web Speech API는 재초기화 후에도 `continuous: true`로 계속 동작하며 새 음성 입력을 기다리고 있었다.

### 상세 로그(17:02:36 ~ 17:02:40)

```
17:02:36.612  CHECK_USER_SPEECH: 발화 내용 완료
17:02:36.613  createSendMessageRequest
17:02:36.625  VH_START_PROCESSING: VH의 발화 처리 시작
             VH_PROCESSING --> VH_START_SPEAKING_BRIEF
             VH_SPEAKING_BRIEF --> VH_STOPS_SPEAKING_BRIEF
             VH_PROCESSING --> VH_START_SPEAKING
17:02:40.161  VH_READY_TO_SPEAK: 턴 교대 처리 실행
17:02:40.164  stopVoiceToText: 10ms 지연 정지를 예약
17:02:40.169  VH_START_SPEAKING: 음성 인식 정지
17:02:40.172  사용자 메시지 클리어
17:02:40.216  10ms 후 실제 정지 처리 실행
```

---

## 근본 원인

### 미규명 사항(근원 원인)

**왜 `CHECK_USER_SPEECH` 콜백이 발생·완료되지 않았는가?**

- 17:02:05~07경 사용자 발화가 끝났다
- 정상이라면 `onSpeechEndCallback` → `CHECK_USER_SPEECH` 이벤트 → 콜백 발생 → `VH_START_PROCESSING` 순서로 흐른다
- 그러나 `CHECK_USER_SPEECH` 콜백(`isSpeechContentSufficient` 호출) 로그가 보이지 않는다
- 콜백이 정상 완료됐다면 `VH_FORCE_START_PROCESSING` 전에 `VH_START_PROCESSING`이 발생했어야 한다

**생각할 수 있는 가능성:**
- 첫 콜백(17:01:53.772 시작)이 아직 실행 중이라 이중 발생이 억제됐다?
- 콜백 등록(`transitionCallbacksRef`) 상태에 문제가 있었다?
- 로그가 누락됐다?

### 확정 사실

1. **17:02:10.462**: `VH_FORCE_START_PROCESSING` 이벤트가 `USER_SPEECH_CHECK` 상태에서 발생(로그 있음)
2. **상태 머신의 동작**: `USER_SPEECH_CHECK` 상태에서 `VH_FORCE_START_PROCESSING`은 `'do nothing'`이 되어 상태가 전이하지 않는다
3. **결과**: `stopVoiceToText()`가 호출되지 않아 Web Speech API가 14초간 타임아웃 대기

### 직접적인 트리거

`VH_FORCE_START_PROCESSING`이 `'do nothing'`으로 무시되어 회복 기회를 놓쳤다:
1. 상태 전이가 발생하지 않는다
2. 후속 `VH_START_SPEAKING`에 도달하지 않는다
3. `stopVoiceToText()`가 호출되지 않는다
4. Web Speech API가 14초간 타임아웃 대기

---

## 수정 방침

### 방침 A: 상태 전이 활성화(PR #2307) - 권장

**변경 지점**: `use-enhanced-conversation-state-machine.hook.ts`
```diff
case states.USER_SPEECH_CHECK:
- else if (event === events.VH_FORCE_START_PROCESSING) 'do nothing';
+ else if (event === events.VH_FORCE_START_PROCESSING) newState = states.VH_PRE_PROCESSING;
```

**효과**: 상태 전이 발생 → 콜백 발생 → 후속 VH_START_SPEAKING에서 stopVoiceToText()가 호출된다.

**PR**: https://github.com/company1/app1-frontend/pull/2307

---

### 방침 B: 타이머 안에서 직접 정지(PR #2308) - 선택 사항

**변경 지점**: `interview-screen.tsx`
```diff
speechForceEndTimerRef.current = setTimeout(() => {
+ stopVoiceToText();
  transition(events.VH_FORCE_START_PROCESSING);
}, ENCOURAGING_SILENT_THRESHOLD_MS);
```

**효과**: 타이머가 발생하는 시점에 즉시 음성 인식을 정지.

**PR**: https://github.com/company1/app1-frontend/pull/2308

---

## 방침 A와 B 비교

| 관점 | 방침 A(상태 전이) | 방침 B(타이머 정지) |
|------|------------------|---------------------|
| **변경 지점** | 상태 머신(1줄) | interview-screen.tsx(1줄) |
| **직접 트리거 수정** | ✅ 'do nothing' 해소 | ❌ 땜질식 대응 |
| **흐름 보장** | ✅ 콜백 발생 보장 | ⚠️ CHECK_USER_SPEECH에 의존 |
| **중복 처리 리스크** | ✅ 상태 확인으로 자동 중단 | ✅ 문제없음 |
| **근원 원인 수정** | ❌ 콜백 미발생은 미해결 | ❌ 콜백 미발생은 미해결 |

**권장**: 방침 A(PR #2307)

---

## 관련 파일

| 파일 | 역할 |
|---------|------|
| `src/components/contents/interview-screen/hooks/use-voice-to-text.hook.ts` | 음성 인식·continuous 설정·stopVoiceToText |
| `src/components/contents/interview-screen/hooks/use-speech-sufficiency-check.hook.ts` | CASE 판정·5초 대기 로직 |
| `src/components/contents/interview-screen/hooks/use-enhanced-conversation-state-machine.hook.ts` | 상태 머신 정의 |
| `src/components/contents/interview-screen/interview-screen.tsx` | stopVoiceToText 호출(VH_START_SPEAKING) |
