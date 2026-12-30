# client-freeze 패턴 오탐(turn_elapsed_ms가 턴 경계에서 리셋되지 않는 것으로 의심)

| 항목 | 내용 |
|---|---|
| caller | prod-error-watch(감시 루프/`/error-investigate` 계열. 매핑표 밖이므로 bug-analyst가 직접 구조화) |
| mode | phase1(정보 정리) |
| 기표일 | 2026-07-15 |
| 환경 | production(app2-entry-interview-prod) |
| 검지 패턴 | `client-freeze-stall` / `client-freeze-ws-close`(`.claude/skills/prod-error-watch/known-errors.yaml`) |
| 로그 소스 | Cloud Logging `vh-dialogue-event` 액션 로그 |
| blocking(본래 의도) | true(진행 불능 패턴으로 정의) / **실태는 오탐이며 진행 불능 0건** |
| status | Phase 1 완료. Phase 2(로그 수집)는 불필요하다고 판단 → Phase 3(code-researcher)로 |

---

## 개요(결론 잠정)

`client-freeze-stall`(1턴이 60초 이상 지속)이 app2-entry-interview-prod에서 매 사이클 대량 계상(많은 사이클에는 2000건 초과)되고 있으나, 해당 세션을 개별 추적하면 **거의 전건에서 대화는 정상 진행되어 `/interview-results/` 등으로 정상 완료**되었다. 즉 「진행 불능」이 아니라 검지 조건에 잘못 매치된 것이다.

잘못 매치되는 기전으로, 검지가 참조하는 `turn_elapsed_ms`(1턴의 경과 시간)가 해당 세션에서는 `interview_elapsed_ms`(세션 시작부터의 누적 경과 시간)와 거의 계속 일치해, **턴마다 리셋되지 않는 것처럼 보인다**. 로그 출력원 코드(`src/hooks/use-vh-dialogue-logger.hook.ts`)에는 `markTurnStart`에 의한 리셋 기구가 구현되어 있으므로, 「기구가 있는데 듣지 않는 것처럼 보이는」 모순의 해명이 이번 조사의 초점이다.

---

## §1 발생 상황·영향 범위

### 1-1. 발생 상황

| 관점 | 내용 |
|---|---|
| 검지 조건(stall) | `jsonPayload.metadata.turn_elapsed_ms >= 60000`(1턴 60초 이상) |
| 검지 조건(ws-close) | `jsonPayload.metadata.event_type = "vtt_ws_close"`(STT WebSocket 절단) |
| 검지 빈도 | 매 사이클(3시간 간격), 최근 2주간 지속 |
| 건수 규모 | 많은 사이클에는 2000건 초과/사이클. 실질 세션 수는 수십 건 정도(1세션이 대량의 중복 로그 행을 만듦) |
| 관측 환경 | app2-entry-interview-prod |
| 지속 확인 사이클 | prod-error-watch 사이클 #99~#112에서 반복 확인 완료 |

### 1-2. 영향 범위

- **지원자(최종 사용자)에 대한 실제 피해**: 없음. 추적한 해당 세션은 정상 완료를 확인했다(진행 불능 0건).
- **감시 운용에 대한 실제 피해**: 있음. 오탐이 blocking:true로 대량 계상되면서,
  - Slack 알림 노이즈가 늘어나 진짜 진행 불능 인시던트가 묻힐 리스크(경보 피로).
  - 매 사이클 서브에이전트의 개별 추적 비용이 발생.
- **기존 메모**: `known-errors.yaml`의 `client-freeze-stall` note(916-923행 부근)에 「2026-07-12 사이클 #99에서 판명, turn_elapsed_ms가 턴마다 리셋되지 않고 세션 시작부터의 누적값이 되어 있어, 1분을 넘는 정상 면접이 모조리 매치되어 건수가 이상 팽창한다」고 이미 기록되어 있음(이 사이클에서 2180건·실질 67세션이 해당했으나 모두 정상 전이이며 진행 불능 0건).

---

## §2 전제 정리

### 2-1. 관계자·레이어

| 역할 | 주체 |
|---|---|
| 검지 로직 | prod-error-watch 스킬(`known-errors.yaml`의 match) + 집계 스크립트(`aggregate_errors.*`) |
| 로그 출력원(프런트) | `src/hooks/use-vh-dialogue-logger.hook.ts`(`vh-dialogue-event`를 출력) |
| 로그 출력 트리거(호출 쪽) | `src/components/contents/interview-screen/{v1,v2}/{stt,vad,ap}/interview-screen*.tsx`(5개 배리언트)의 `USER_SPEAKING` 스테이트 콜백 안에서 `markTurnStart: true`를 송출 |
| 로그 축적 | Cloud Logging(`/api/action-logs` 경유로 전송) |

### 2-2. 관련 코드(Phase 1에서의 사실 파악. 심층 분석은 Phase 3)

**`src/hooks/use-vh-dialogue-logger.hook.ts`**

- L54-55: `interviewStartTimeRef`와 `turnStartTimeRef`는 **둘 다 마운트 시 `Date.now()`로 초기화**된다(동일 origin).
- L110-112: `logEvent()` 안에서 `metadata.markTurnStart === true`일 때만 `turnStartTimeRef.current = Date.now()`로 리셋. **이것이 유일한 리셋 경로**(그 밖에 `turnStartTimeRef`에 쓰는 곳은 없다).
- L128-129: 각 로그를 출력할 때
  - `interview_elapsed_ms: now - interviewStartTimeRef.current`
  - `turn_elapsed_ms: now - turnStartTimeRef.current`
  를 산출.
- 출처: 리셋 기구는 2026-03-26 커밋 49d394c97부터 존재하는 오래된 코드다. 최근 변경은 없다.

**도출되는 사실(코드에서 직접)**: `markTurnStart`가 한 번도 발화하지 않으면 `turnStartTimeRef`는 초기값(= `interviewStartTimeRef`와 동일) 그대로이며, `turn_elapsed_ms`와 `interview_elapsed_ms`는 **구조적으로 수치가 거의 일치**한다. 이는 관측 사실(아래 2-3-③)과 정합한다.

### 2-3. 확정 사실(로그·코드로 뒷받침 있음. 사이클 #99~#112에서 지속 확인, 재수집 불필요)

1. 해당 세션의 원시 로그를 개별 추적한 결과, 거의 전건에서 대화가 정상 진행되어 `/interview-results/` 등으로 정상 완료 전이했다(= 실제 프리즈가 아니다).
2. 건수는 매 사이클 대량(최대 2000건 초과/사이클)이지만 실질 세션 수는 수십 건 정도. 1세션이 대량의 중복 로그 행을 만든다.
3. 해당 세션에서는 `turn_elapsed_ms` 값이 `interview_elapsed_ms`(세션 시작부터의 누적 경과 시간)와 거의 계속 일치하는 케이스가 다수 관측되었다(턴마다 리셋되지 않는 동작).
4. 로그 출력원 코드에는 리셋 기구(`markTurnStart` → `turnStartTimeRef` 갱신)가 구현되어 있다(위 2-2).
5. `markTurnStart: true`는 5개 배리언트 모두의 `USER_SPEAKING` 스테이트 콜백 안에서 호출된다는 것을 코드상으로 확인했다.

### 2-4. 모순점(이번 조사의 초점. **미확정 — 가설이며 확정 사실이 아님**)

> 코드상으로는 리셋 기구가 구현되어 있는데, 운영의 실제 로그에서는 리셋이 듣지 않는 것처럼 보인다.

아래는 **Phase 3(code-researcher)에서 검증해야 할 후보**이며, 현시점에서는 어느 것도 확인되지 않았다. 우열을 매기지 않고 나란히 둔다(확증 편향 회피).

- **A. USER_SPEAKING 전이 빈도**: 대화 플로 설계상 `USER_SPEAKING` 스테이트로의 전이가 예상보다 적어(예: 면접 1회에서 최초 1번만 통과) `markTurnStart`가 실질적으로 1번만 발화할 가능성.
- **B. 비동기 타이밍 어긋남**: `markTurnStart` 발화 타이밍과 로그 전송 타이밍이 어긋나, 리셋이 반영되기 전의 값이 기록될 가능성.
- **C. 관측·집계 쪽 오류**: `turn_elapsed_ms` ≒ `interview_elapsed_ms`로 보이는 것이 다른 요인(우연)이거나 집계/표시 스크립트 쪽 버그일 가능성.
- **D. 배리언트 차이**: 운영 트래픽의 대부분을 차지하는 배리언트(company 쪽 설정에서 어느 것이 사용되는지)에서 어떤 이유로 `markTurnStart`가 실제로는 호출되지 않거나, 다른 경로로 `turnStartTimeRef`가 덮어써질 가능성.

(보충: 본래의 설계 의도로 본 수정 방향은 「프런트 쪽에서 turn_elapsed_ms를 올바르게 리셋시키는 것」과 「검지 로직 쪽에서 턴 경계를 별도로 도출하는 것」의 양자택일이 상정되지만, 이는 원인 확정 후에 검토한다. Phase 1에서는 방침을 판단하지 않는다.)

### 2-5. 미확정 사항(Phase 3에서 풀 질문)

1. 운영 app2-entry-interview-prod의 트래픽에서 실제로 사용되는 interview-screen 배리언트는 어느 것인가(company 설정·routing에서 특정).
2. 그 배리언트의 대화 스테이트 머신에서 `USER_SPEAKING` → `markTurnStart`가 1턴당 몇 번 발화하는 설계인가(= 매 턴 발화하는가, 면접 첫머리에 1번뿐인가).
3. `markTurnStart`를 보내는 `logEvent` 호출과, `turn_elapsed_ms`를 포함하는 다른 이벤트의 `logEvent` 호출 사이에 `turnStartTimeRef` 갱신이 반영되지 않는 비동기 경로가 있는가.
4. 집계 스크립트(`aggregate_errors.*`)가 `turn_elapsed_ms`를 어떻게 읽고 중복 행을 어떻게 세는가(C의 원인 구분).

---

## Phase 2 필요 여부 판단

**Phase 2(log-collector)는 불필요**하다고 판단한다. 이유:

- 오탐의 실태·건수 규모·`turn_elapsed_ms ≒ interview_elapsed_ms` 동작은 prod-error-watch 사이클 #99~#112에서 이미 지속 관측·확정했다(의뢰원이 「재수집 불필요」를 명시).
- 남은 질문은 「왜 리셋 기구가 듣지 않는 것처럼 보이는가」이며, 이는 로그 재수집이 아니라 **코드·routing·집계 로직의 판독(Phase 3 = code-researcher)**으로 풀 수 있는 성격이다.

→ 다음 액션: **Phase 3(code-researcher)**에 이 파일을 넘겨 §2-4의 후보 A~D와 §2-5의 질문을 검증하게 한다.

---

---

## §3 원인 분석(Phase 3 / code-researcher)

### 3-0 전제: 운영에서 사용되는 배리언트의 특정

- `src/app/interview/trial/[sessionId]/page.tsx`(버전 없음, CLAUDE.md에 기재된 신입 루트)는 `InterviewScreenV1STT` / `InterviewScreenV1VAD`(`v1/stt`·`v1/vad`)를 `sttVersion` 쿼리로 선택한다. app2-entry-interview-prod의 entry 계열은 이 버전 없는 계열 루트의 대상이며, v1 계열 배리언트가 유력하다.
- 다만 이번 조사에서 확인한 한, **문제의 코드 결함은 v1/v2 × stt/vad/ap의 5개 배리언트 모두에서 완전히 동일**하다(후술 3-2). 따라서 「어느 배리언트가 운영 트래픽의 주류인가」는 근본 원인 특정에 영향을 주지 않는다(§2-4 가설 D 「배리언트 차이」는 기각 근거가 된다). DB상의 company/job 설정에서 어느 루트가 실제로 호출되는지까지는 이번에 검증하지 않았다(DB 실데이터 확인이 필요하면 별도).

### 3-1 가설 A(USER_SPEAKING 전이 빈도) 검증 → 설계상 불성립

`src/components/contents/interview-screen/hooks/use-enhanced-conversation-state-machine.hook.ts`의 스테이트 머신 정의를 확인했다.

- `USER_SPEAKING`으로는 `IDLE`에서 `USER_STARTS_SPEAKING` 이벤트로, 또 `USER_INTERRUPTS`에서 같은 이벤트로 전이한다(L60-68, L96-106).
- 각 배리언트에서 `onSpeechStartCallback`(VAD/STT가 발화 시작을 검지할 때마다 호출)이 매번 `transition(events.USER_STARTS_SPEAKING)`을 호출한다(예: `v2/ap/interview-screen-client.tsx:335`, `v1/stt/interview-screen.tsx:381`).

→ **설계상으로는 「사용자가 발화를 시작할 때마다(= 매 턴)」 `USER_SPEAKING`으로 전이한다**. 가설 A(전이 빈도가 예상보다 적음)는 설계상 뒷받침되지 않는다. 실제 관측되는 「실질적으로 1번밖에 듣지 않는 듯한 동작」은 후술 3-2의 다른 요인(콜백 발화 자체의 결함) 때문이며, 전이 자체의 빈도 부족이 아니다.

### 3-2 가설 B(비동기 타이밍 어긋남) 검증 → 확정. 이것이 근본 원인

#### 3-2-1 `logEvent()` 내부에는 비동기 갭이 없다

`src/hooks/use-vh-dialogue-logger.hook.ts`의 `logEvent()`(L95-139)는 `markTurnStart`에 의한 리셋(L110-112)과 `turn_elapsed_ms` 산출(L129)이 **같은 함수 호출 안에서 동기적으로 순서대로 실행된다**. 여기에는 비동기 어긋남이 존재하지 않는다(`markTurnStart: true`를 동반한 호출 안에서는 항상 `turn_elapsed_ms`가 0에 가까운 값이 된다).

#### 3-2-2 `markTurnStart: true`를 송출할 수 있는 유일한 경로에 구조적 결함이 있다

`markTurnStart: true`는 5개 배리언트 모두에서 `addStateCallback(states.USER_SPEAKING, callback)`의 `callback` 안에서만 송출된다(`v2/ap/interview-screen-client.tsx:539-548`, `v1/stt/interview-screen.tsx:596-606` 등, 나머지 3개 배리언트도 동일 패턴임을 확인 완료·grep 결과 5곳 모두 같은 형태).

이 `addStateCallback`으로 등록한 콜백이 실행되는 유일한 트리거는 `use-enhanced-conversation-state-machine.hook.ts` L163-169의 다음 `useEffect`다.

```ts
useEffect(() => {
  const currentState = currentStateRef.current;
  if (stateCallbacksRef.current[currentState]) {
    stateCallbacksRef.current[currentState]();
  }
  // eslint-disable-next-line react-hooks/exhaustive-deps
}, [currentStateRef.current]);
```

이는 **React의 잘 알려진 안티패턴**(ref의 `.current`를 의존성 배열에 넣기)이다. React에는 가변 ref의 변경을 감지해 리렌더를 예약하는 구조가 없으므로,

1. `transition()`(같은 파일 L56-136)이 `currentStateRef.current`를 바꿔 써도, 그것만으로는 **컴포넌트 리렌더가 전혀 트리거되지 않는다**.
2. 이 `useEffect`가 실제로 실행되는 것은 **어떤 다른 이유로 오너 컴포넌트(`interview-screen-client.tsx` 등)가 리렌더됐을 때**로 한정된다. 그때의 의존성 배열 값은 「그 렌더 시점에 ref가 가리키는 최신 상태」이며, 직전 커밋 시의 값과 다르면 발화한다.
3. 따라서 **`transition()`이 2번 이상 연속으로 호출되고 그 사이에 리렌더가 한 번도 끼지 않으면, 중간 상태(이번 경우에는 `USER_SPEAKING`)에 대응하는 콜백은 한 번도 호출되지 않고 건너뛰어진다**.

#### 3-2-3 실제 코드가 「건너뛰기 쉬운」 타이밍 구조로 되어 있다

`USER_SPEAKING`으로의 전이(`onSpeechStartCallback` 안의 `transition(events.USER_STARTS_SPEAKING)`, 예: `v2/ap/interview-screen-client.tsx:324-341`)는 **ref를 바꿔 쓰기만** 하며, 같은 함수 안에서 setState/atom setter의 동기 호출이 동반되지 않는다. 반면 `USER_SPEAKING`에서의 이탈(`onSpeechEndCallback`, `v2/ap/interview-screen-client.tsx:343-393`)은 `transition(USER_STOPS_SPEAKING)` 직후 겨우 1ms의 `setTimeout`으로 `transition(CHECK_USER_SPEECH)`까지 연속해서 호출된다(L365, L375-376).

`USER_SPEAKING`인 동안 리렌더를 일으킬 수 있는 유일한 "우발적" 계기는 STT 중간 인식 결과를 state로 보유하는 `useSpeechToText` 훅의 `setTranscripting(...)`(`v2/ap/hooks/use-speech-to-text.hook.ts:427`, WS의 중간 결과를 수신할 때마다 발화)이지만, 이는 **STT 응답 속도에 전적으로 의존하는 비결정적 경합**이며, 다음 중 하나가 일어나면 `USER_SPEAKING` 진입부터 이탈까지 한 번도 리렌더가 끼지 않는다.

- STT 중간 결과가 사용자의 발화 종료보다 늦게 도착한다(`project_stt_v2_late_final_deadlock` 메모에도 기록된 STT 지연 특성)
- 아주 짧은 발화(맞장구 등)라 `USER_SPEAKING` 구간 자체가 짧다

게다가 `interview-screen-client.tsx`는 컴포넌트 자신이 이 상태 변경에 연결된 Jotai atom(`isHumanSpeakingScreenAtom` 등)을 `useSetAtom`(쓰기 전용)으로만 사용한다(`v2/ap`, `v2/vad`, `v2/stt`에서 확인 완료). 즉 `setIsHumanSpeakingAtom(true)`를 호출해도 **자기 자신의 리렌더로는 이어지지 않는다**(다른 컴포넌트의 리렌더만 일으킨다). 따라서 이 effect에 「보험」으로 작동하는 리렌더 원천은 사실상 STT 계열의 state 갱신뿐이며, 그것이 경합에서 지면 그 턴의 `markTurnStart`는 영구히 누락되고, 이후 `turnStartTimeRef`가 갱신되지 않은 채 `turn_elapsed_ms`가 `interview_elapsed_ms`에 점근해 간다. 한 번 리셋에 실패한 턴 이후의 후속 턴에서도 같은 구조적 조건이 반복되므로, 세션 전체에 걸쳐 `turn_elapsed_ms ≒ interview_elapsed_ms`라는 관측 결과와 정합한다.

#### 3-2-4 기능 면(대화 진행)에 영향이 없는 이유(확정 사실과의 정합)

대화 진행 제어 자체(`canUserSpeak()`, `getCurrentState()`에 의한 가드, `transition()`의 스테이트 전이 로직)는 `currentStateRef.current`를 **직접** 참조하므로, 이 `useEffect`의 결함과 무관하게 항상 최신값으로 올바르게 동작한다. 또한 `USER_STARTS_SPEAKING` 이벤트에는 `addTransitionCallback`(`transition()` 안에서 동기적으로 반드시 실행됨, `v2/ap/interview-screen-client.tsx:431-435` 등)이라는 **별도의 확실한 경로**가 있어 UI용 atom 갱신(`isHumanSpeakingAtom` 등)은 여기에서도 이루어지므로, 대화·UI의 동작 자체는 정상으로 유지된다. 로그·감시에 쓰이는 `markTurnStart` 송출만 확실한 경로가 없는 `addStateCallback` 계열에만 존재하므로, **「대화는 정상 진행되지만 turn_elapsed_ms만 깨진다」는 Phase 1의 확정 사실과 완전히 정합한다**.

### 3-3 가설 D(배리언트 차이) 검증 → 기각

`use-enhanced-conversation-state-machine.hook.ts`는 5개 배리언트 모두 같은 파일을 import하고 있다(grep으로 5곳 모두 확인). `addStateCallback(states.USER_SPEAKING, ...)` 안에서 `markTurnStart: true`를 송출하는 구조, `onSpeechStartCallback`/`onSpeechEndCallback`의 동기/비동기 타이밍 구조도 v1/stt·v2/ap·v2/vad를 육안 확인한 한 동일하다. v1/vad·v2/stt도 같은 hook을 import하며, grep상 `addStateCallback(states.USER_SPEAKING`이 존재함을 확인했다.

→ **배리언트 차이는 오탐의 발생·미발생을 가르는 요인이 아니다**. 5개 배리언트 중 어느 것이 운영 트래픽의 주류든 동일한 결함을 가지므로 영향은 운영 환경 전체에 미친다.

### 3-4 가설 C(관측·집계 쪽 오류) 검증 → 기각

`.claude/skills/prod-error-watch/scripts/aggregate_errors.py` L154-167을 확인했다.

```python
if jp.get("action_type") == "vh-dialogue-event":
    dmeta = jp.get("metadata") or {}
    ...
    turn = dmeta.get("turn_elapsed_ms")
    if isinstance(turn, (int, float)) and turn >= 60000:
        state = dmeta.get("current_state") or "?"
        return ("client", f"[client-freeze] stall {state} {int(turn)}ms", f_uid, f_sid, ts)
```

- `turn_elapsed_ms`는 로그 행의 `jsonPayload.metadata.turn_elapsed_ms`를 **가공 없이 그대로** 임계값 판정에 사용한다. 계산·변환·집계상의 오독은 존재하지 않는다.
- 카운트는 **매치한 행마다 +1**(`rec["count"] += 1`)이며 세션 단위의 중복 제거는 하지 않는다(`sessions` 리스트만 최대 20건으로 캡, 이는 표시용 샘플의 제한이며 집계 대상에서 제외하는 것이 아니다). 이는 Phase 1에서 이미 확정 사실로 기록한 「1세션이 대량의 중복 로그 행을 만든다」는 실태를 **그대로 올바르게 반영**할 뿐이며 스크립트 자체의 결함이 아니다.

→ **관측·집계 스크립트에 오류는 없다**. 건수가 보이는 양상(2000건 초과/사이클 등)은 프런트 쪽 버그(3-2)로 「본래라면 턴마다 작게 리셋되어야 할 `turn_elapsed_ms`가 깨진 채 계속 전송되는」 것을 올바르게 반영한 것이며, 집계 쪽이 원인을 만든 것은 아니다.

### 3-5 결론(원인 판정)

| 가설 | 판정 | 근거 |
|---|---|---|
| A. USER_SPEAKING 전이 빈도 | 기각(설계는 매 턴 발화를 상정) | 3-1 |
| B. 비동기 타이밍 어긋남 | **확정(근본 원인)** | 3-2 |
| C. 관측·집계 쪽 오류 | 기각 | 3-4 |
| D. 배리언트 차이 | 기각(전 배리언트 공통의 결함) | 3-3 |

**근본 원인**: `src/components/contents/interview-screen/hooks/use-enhanced-conversation-state-machine.hook.ts` L163-169의 `useEffect(fn, [currentStateRef.current])`가 React의 ref-in-deps 안티패턴이어서, ref 변경만으로는 리렌더가 트리거되지 않기 때문에, `addStateCallback` 경유의 콜백(`markTurnStart: true`를 송출하는 유일한 경로)이 신뢰할 수 있는 타이밍에 발화하지 않는다. `USER_SPEAKING` 진입부터 이탈까지의 구간에 「우연히」 다른 요인(주로 STT 중간 인식 결과의 state 갱신)에 의한 리렌더가 끼지 않으면 그 턴의 `markTurnStart`는 누락되고, 이후 `turn_elapsed_ms`는 `interview_elapsed_ms`에 점근한 채 돌아오지 않는다. 대화 진행 로직 자체는 ref를 직접 참조하므로 무관하게 정상 동작하며, 따라서 「대화는 정상 완료되지만 감시 로그만 깨진다」는 확정 사실과 완전히 정합한다.

---

## 수정 방침(제안. 구현은 이 단계에서 하지 않음)

1. **검지 로직 쪽(prod-error-watch / `known-errors.yaml`)의 응급 수정(즉효성·저리스크)**
   - `client-freeze-stall` 판정을 `turn_elapsed_ms>=60000` 단독에서 떼어 내거나, `blocking: false`로 임시 변경해 경보 피로를 막는다.
   - 대체 시그널 검토: `event_type`의 추이(직전에 `VTT_STOP`/`VH_SPEAKING_START` 등 정상 이벤트가 나왔는가)나, 같은 `session_id`에서 후속 정상 완료 이벤트(`INTERVIEW_DONE` 등)가 이어지는지를 보는 등, `turn_elapsed_ms`에 의존하지 않는 정지 판정으로 바꾼다.
2. **프런트 쪽(`use-enhanced-conversation-state-machine.hook.ts`)의 근본 수정(중~높은 우선도·영향 범위가 넓으므로 개별 조사 필요)**
   - `useEffect(fn, [currentStateRef.current])`라는 ref-in-deps 패턴을 해소한다. 구체적으로는 상태 전이 시 `stateCallbacksRef.current[state]`를 **`transition()` 안에서 동기적으로 직접 호출**(`transitionCallbacksRef`와 같은 확실한 호출 방식으로 통일)함으로써, ref 변경과 부수 효과 실행을 같은 틱에 보장하는 설계로 바꾼다.
   - 이 수정은 5개 배리언트 공통의 기반 코드에 영향을 주므로, 대화 진행 로직(`canUserSpeak`/`getCurrentState` 의존 지점)에 회귀가 없는지 개별 확인해야 한다(이 단계의 범위 밖).
3. **권장하는 진행 방식**: 1(감시 쪽)을 먼저 해서 노이즈를 즉시 억제하고, 2(프런트 쪽 근본 수정)는 독립된 구현 태스크로 기표해 영향 범위 조사·테스트를 거쳐 대응한다. 2를 실시하면 `turn_elapsed_ms`의 관측 정밀도 자체가 회복되므로, 장래 oncall 조사(실제 프리즈 검지)의 신뢰성 향상에도 기여한다.

---

## §Phase 3 완료. 다음 액션

Phase 3(code-researcher에 의한 원인 분석) 완료. 근본 원인을 B(비동기 타이밍 어긋남/`useEffect`의 ref-in-deps 안티패턴)로 확정하고 A/C/D는 기각했다. 수정 방침(검지 로직 쪽 응급 수정 + 프런트 쪽 근본 수정의 2단 대응)을 제안했다.

**★사용자 리뷰 ② 대기**(원인 판정·수정 방침의 승인과, 수정 구현 단계로의 이행 판단을 구함).

---

## §4 구현 방침(★Review② 승인 완료·2026-07-16)

**채택: 안 4 = stateCallbacksRef의 발화를 transition() 안의 동기 호출로 변경**(사용자 승인).

### 승인까지의 보충 조사에서 확정한 사실

1. **등록 대상의 선택(스테이트별)은 설계로서 올바르다**: `USER_STARTS_SPEAKING` 이벤트는 발화원의 상태에 따라 `USER_SPEAKING`(턴 시작·IDLE/USER_INTERRUPTS에서의 2개 경로)과 `USER_INTERRUPTS`(끼어들기·USER_SPEECH_CHECK/VH_PRE_PROCESSING/VH_PROCESSING/VH_SPEAKING_BRIEF에서의 4개 경로) 어느 쪽에도 도착한다. 이벤트별 등록에서는 끼어들기에서도 markTurnStart가 오발화하므로 부적합하다. 깨진 것은 등록 대상이 아니라 배달 기구(useEffect + ref-in-deps)다.
2. **hook은 사본이 4개 존재**(중복 드리프트·main 머지 후의 작업 트리에서 열거):
   - `src/components/contents/interview-screen/hooks/` — 7개 배리언트 공용(v1/vad, v1/stt, v2/ap, v2/mobile-ap, v2/mobile, v2/vad, v2/stt)·**깨진 useEffect 버전**·기존 테스트 있음
   - `src/components/contents/presentation-screen/hooks/` — **깨진 useEffect 버전**
   - `src/components/contents/tutorial-screen/hooks/` — **깨진 useEffect 버전**
   - `src/components/contents/interview-screen-mobile/hooks/` — **이미 안 4 패턴으로 운영 가동 중**(transition() 안에서 transitionCallback → stateCallback 순으로 동기 호출·useEffect 없음)
3. mobile 버전이 운영 실적이 있는 레퍼런스 구현이다. 깨진 사본 3개를 mobile 버전과 같은 배달 기구로 맞춘다.
4. 부수 효과: `USER_INTERRUPTS` 스테이트 콜백 안의 `transition(USER_STARTS_SPEAKING)` 자동 바운스(각 배리언트에 존재)도 같은 깨진 기구에 의존하고 있었으므로, 이 수정으로 끼어들기 처리의 신뢰성도 개선된다.

### 구현 내용

- 사본 3개의 `useEffect(fn, [currentStateRef.current])` 블록을 삭제하고, `transition()`의 `if (newState)` 블록 안에서 `transitionCallbacksRef` 호출 **뒤**에 `stateCallbacksRef.current[newState]`를 동기 호출(mobile 버전과 같은 순서).
- 미사용이 되는 `useEffect` import를 제거.
- 사본 4개 사이의 이벤트 정의 차이(mobile 버전의 ACKNOWLEDGEMENT 계열 등)는 건드리지 않는다. 사본 통합은 별도 태스크(스코프 밖).
- 감시 쪽(known-errors.yaml의 임계값/판정 변경)은 프런트 수정 릴리스 후에 실측을 보고 판단(이번 수정에는 포함하지 않음).

## 갱신 이력

- 2026-07-15: Phase 1(정보 정리) 완료. bug-analyst가 구조화.
- 2026-07-16: Phase 3(code-researcher) 완료. 근본 원인을 B로 확정(`use-enhanced-conversation-state-machine.hook.ts`의 ref-in-deps `useEffect` 결함). A/C/D는 기각. 수정 방침을 제안하고 §Phase 3 완료·사용자 리뷰 ② 대기로 함.
- 2026-07-16: ★Review② 승인(안 4). hook 사본 4개의 실태와 mobile 버전의 선행 구현을 확인하고 §4에 구현 방침을 확정. task-manager(test-implementer → fix-implementer)로 이행.
