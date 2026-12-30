# 프레젠테이션 화면의 카운트다운 타이머가 시작되지 않는 건

- 브랜치: debug/presentation-timer-logs
- 관련 PR: [#4091](https://github.com/company1/app1-frontend/pull/4091)(merged), [#4092](https://github.com/company1/app1-frontend/pull/4092)(merged)
- 보고: PR #4091에서 카운트다운 타이머가 동작하지 않게 되었다

## 현상

`company6` 계열 케이스 면접(v1 / structure / define / choose / solution)의 구두 발표 화면에서 카운트다운 타이머(오른쪽 위의 `残り mm:ss`(남은 시간))가 표시되지 않는다.

PR #4091 이전에는 「첫 VH 발화 종료 시」부터 계측을 시작했지만, PR #4091에서 「post_section이 `case_followup_gap`이 된 뒤의 VH 발화 종료 시」로 변경되었고, PR #4092에서 v1 / structure / define / choose도 같은 트리거 조건으로 바뀌었다.

## 타이머 시작 경로(사양)

타이머는 다음 3가지 조건이 모두 갖춰졌을 때 시작된다.

1. `searchParams.get('questionGroupId')`가 `company6-case-interview-*`를 가리키고, `getQuestionGroupConfig(...)`에서 `presentation.timeLimit=120` / `presentation.startTriggerSection='case_followup_gap'`이 해석된다
2. `getDialogueRequest`(v1, `useSendDialogueRequest`)의 backend 응답에서 `server_response.post_section === 'case_followup_gap'`이 돌아오고, `VirtualHumanViewer`의 `execVirtualHumanResponse` 안에서 `onPostSectionChange('case_followup_gap')` → 본 hook의 `handlePostSectionChange`가 호출된다
3. 그 후의 `VH_STOPS_SPEAKING` 전이 콜백에서 `tryStart()`가 호출되고, `currentPostSectionRef.current === 'case_followup_gap'` 판정을 통과한다

사양상 주의점:

- 첫 VH(인사)는 `VirtualHumanViewer#execInitialSettings`의 else 경로에서 static한 `GREETING_REQUEST`를 재생한다. `getDialogueRequest`도 호출하지만 「맨 앞의 자기소개 텍스트("本日はよろしくお願いします…"(오늘 잘 부탁드립니다…))」를 turn=0으로 보낼 뿐이며, 반환값의 `post_section`은 사용되지 않는다(→ 여기서는 `onPostSectionChange`가 실행되지 않는다)
- 2번째 이후는 `execVirtualHumanResponse`에서 `getDialogueRequest`의 반환값을 사용하며, `request.post_section`이 truthy일 때만 `onPostSectionChange?.(request.post_section)`가 실행된다
- backend 측 섹션 순서는 `app/yaml/interviews/custom/config.company6*.yaml`에서 `initial → greeting → case_followup_gap → closing`

## 심어 둔 로그

본 PR에서는 `usePresentationTimeLimit` 안에만 로그를 추가한다(상류의 VirtualHumanViewer / useSendDialogueRequest / presentation-screen 쪽은 건드리지 않는다).

DevTools 콘솔에서 `🕒`로 필터링한다.

| 로그 | 출력 위치 | 알 수 있는 것 |
| --- | --- | --- |
| `🕒 [presentation] post_section change: "<prev>" -> "<next>"` | `usePresentationTimeLimit#handlePostSectionChange` | VirtualHumanViewer를 거쳐 `onPostSectionChange`가 호출되어 `currentPostSectionRef`가 갱신되었는지(→ 조건 2 통과 확인) |
| `🕒 [presentation] tryStart called: timeLimitSec=..., startTriggerSection=..., currentPostSection="...", alreadyStarted=..., canStart=...` | `usePresentationTimeLimit#tryStart` | `VH_STOPS_SPEAKING`에서 판정된 결과. `canStart=false`의 이유(timeLimit이 0 / section 불일치 등)가 보인다 |
| `🕒 [presentation] timer start: limit=...s` | `usePresentationTimeLimit#tryStart` 시작 성공 시 | 타이머가 실제로 돌기 시작했다 |

## 예상되는 실패 패턴(로그로 원인 구분)

1. **config가 해석되지 않음** … `tryStart called`에서 `timeLimitSec=0` 또는 `startTriggerSection=(none)` → URL에 `questionGroupId`가 실려 있지 않거나 / 다른 questionGroupId를 거쳐 들어왔다
2. **backend → hook까지 post_section이 도달하지 않음** … `tryStart called`는 나오는데 `post_section change`가 한 번도 나오지 않고 `currentPostSection=""` 그대로 → backend 응답에 post_section이 없거나 / VirtualHumanViewer의 `onPostSectionChange?.(request.post_section)`가 실행되지 않거나 / truthy 판정에서 걸러진다
3. **도달하지만 기대값이 아님** … `post_section change: "" -> "greeting"`에서 멈추거나 `"" -> "closing"` 등 → backend 측 dialogue_manager의 전이 조건(`case_followup_gap`의 `min_turns/min_time` 등)을 충족하지 못했을 가능성
4. **VH_STOPS_SPEAKING 자체가 실행되지 않음** … `post_section change`까지 나오는데 `tryStart called`가 나오지 않음 → 상태 전이가 `INTERVIEW_FINISHED` 등 다른 경로로 흘렀다
5. **tryStart는 호출되지만 canStart=false** … `currentPostSection`이 다른 값(예: `case_followup_gap` 뒤에 이미 `closing`으로 전이했거나, `greeting` 그대로)

패턴 2는 본 PR의 로그만으로는 「backend가 반환하지 않는지 / VHV가 전파하지 않는지」까지는 구분할 수 없다. 그 경우는 별도로 상류 쪽에도 로그를 추가한다.

## 로그를 심은 위치

- `src/components/contents/presentation-screen/hooks/use-presentation-time-limit.hook.ts`
  - `handlePostSectionChange`에 prev/next를 출력하는 로그
  - `tryStart`에 입력값과 판정 결과 로그(성공 시에만 있던 기존 로그에 더해, no-op이 된 이유도 보이도록)

모두 `logWithTime`으로 출력된다. 원인 구분 후에는 본 PR을 revert하는 것을 전제로 한다.

## 재현 확인 절차

1. dev 환경에서 `https://app.development.app2.app0-dev.example/?company_code=company6&job_code=company6-solution`을 연다
2. 로그인 → 면접 설정 → 프레젠테이션 화면까지 진행한다
3. DevTools 콘솔을 열고 `🕒`로 필터링한다
4. AI 인사 종료 → 자기소개 → AI 2번째 발화 종료까지의 일련의 로그를 저장한다
5. 위 「예상되는 실패 패턴」 표와 대조하여 어느 단계에서 막히는지 특정한다
