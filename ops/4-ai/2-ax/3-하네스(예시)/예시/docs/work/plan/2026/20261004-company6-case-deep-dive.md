# company6 케이스 면접 심층 질문 개선(FB#1~#3) 설계·구현 계획

작성일: 2026-10-04
최종 갱신: 2026-10-04
상태: 진행 중

## 이 파일의 역할

company6 케이스 면접 FB#1~#3(심층 질문의 질·이전 단계 답변의 반영·응시자 주도)을 한꺼번에 고치기 위한 평가 체계·수정·10-06 출하 판단의 절차와 구현 TODO를 둔다. 결정 경위는 각 discussion, 사실은 각 research를 참조한다.

- 상류:
  - `research/2026/20261003-company6-deep-dive-question-quality.md`, `discussion/2026/20261003-company6-deep-dive-question-quality.md`(FB#1)
  - `research/2026/20261003-company6-deep-dive-prior-answer.md`, `discussion/2026/20261003-company6-deep-dive-prior-answer.md`(FB#2)
  - `research/2026/20261003-company6-candidate-led-discussion.md`, `discussion/2026/20261003-company6-candidate-led-discussion.md`(FB#3)
- 관련: `docs/custom/company6/feedback/20260917_customize-progress-sheet.md`(#1~#3), app1-ai-backend [#2189](https://github.com/company1/app1-ai-backend/pull/2189)
- 정본 리포지토리: app1-frontend(변경의 대부분은 app1-ai-backend)

## 전제

FB#1~#3은 같은 심층 질문 구조(`company6-solution_v2`의 action flow)에서 나온다. 먼저 객관 지표와 샘플 대화로 「측정할 수 있는 상태」를 만들고, 그 지표로 수정 효과를 확인하면서 10-06에 1단계를 내보낸다. 최종 판정은 company6의 실기 이용으로 한다.

따르는 결정:

- FB#1 D-1·FB#2 D-1(완료 조건 확인 방법만)·FB#3 D-1: company6용 quality monitor 지표 → 페르소나를 넣은 샘플 대화로 평가 → 최종 판정은 company6의 실기 이용
- FB#1 D-5: 처리별로 모델을 전환할 수 있게 하고, 첫 시도는 `gemini-3.7-flash`. 응답 시간과 응답 내용을 보며 조정한다
- FB#1 D-6: 양보다 심층 질문 방식을 고친다. 양은 조정하면서 정한다

이 plan에서 절차를 정리하고 결과를 보고 정하는 것(discussion에서는 미결):

- FB#1 D-3·D-4, FB#2 D-3, FB#3 D-2: 10-06에 내보낼 범위와 #2189의 취급. 방향은 「10-06에 무언가는 내보낸다. QA는 10-05~10-06」. §설계 5의 판단 절차로 정하고, 결정은 각 discussion에 기록한다

스코프 외:

- 5가지 관점의 고정 순서를 남길지(FB#3 D-3), 면접관의 소견을 덧붙일지(FB#3 D-4), 요약과 대질문 사전 생성의 케이스 면접화(FB#1 D-7·FB#2 D-4·FB#3 D-5). 이 plan의 지표로 효과를 측정한 뒤 다음 단계에서 정한다
- 「이전 단계」가 구두 발표를 가리키는 경우의 대응(FB#2 D-1의 미결 부분). 지표는 면접 세션 안에서의 반영부터 시작한다
- v1 경로의 4개 모집(FB#1 D-2·FB#2 D-2는 미결이지만, 운영의 company6 응시 119개 세션은 모두 `company6-case-interview-solution`)
- FB#4~#11(침묵·음성 인식·맞장구 등). 단 #2189에 포함된 맞장구·인사 변경은 §설계 4에서 취급을 정한다

## 설계

### 용어

| 용어         | 의미                                                                                           |
| ------------ | ---------------------------------------------------------------------------------------------- |
| 지표         | company6용 quality monitor가 대화 로그로부터 내는 채점. §설계 1                                     |
| 페르소나     | AI 지원자에게 부여하는 응시자상(발표 내용·말투). §설계 2                                       |
| 샘플 대화    | 페르소나를 가진 AI 지원자와 면접관을 자동으로 대화시킨 대화 로그                               |
| 베이스라인   | 수정 전 설정(release/20261006 시점)으로 같은 페르소나를 돌린 결과와, 운영의 company6 응시 로그 채점 |
| 단계 A / B / C | 수정 후보를 영향 범위로 나눈 것. §설계 4                                                     |

### 플로우

```mermaid
flowchart LR
  P[페르소나<br/>company6 응시자의 발표·말투] --> R[자동 대화<br/>AI 지원자 × 면접관]
  C[면접 설정<br/>모델·프롬프트] --> R
  R --> L[대화 로그]
  L --> Q[quality monitor<br/>custom_prompt_version=company6]
  L --> T[응답 시간 집계]
  Q --> S[비교표<br/>베이스라인 vs 수정안]
  T --> S
  S -->|출하 조건 충족| G[10-06에 출하]
  S -->|미충족| A[설정을 조정해 재실행]
  G --> B[company6의 실기 이용으로 최종 판정]
```

### 1. company6용 quality monitor(지표)

기존 quality monitor는 기업별 평가 축을 `app/yaml/quality_monitor/custom/<name>/v1/`에 두고, API의 `custom_prompt_version`으로 전환한다(선례 `custom/company49/v1/config.yaml`). 이를 따라 `custom/company6/v1/`을 만든다.

| 축                    | 분자 / 분모                                                                                                                        | 대응 FB | 점수(코드로 결정)                                         |
| --------------------- | ---------------------------------------------------------------------------------------------------------------------------------- | ------- | --------------------------------------------------------- |
| `breadth`             | 폭을 묻는 질문(다른 선택지·전제 바꾸기·다른 관점) / 면접관의 질문 전체(대질문 제시 + 심층 질문. 인사·마무리·reset 처리된 발화는 제외) | #1      | 5=30% 이상 / 4=20% 이상 / 3=10% 이상 / 2=0% 초과 / 1=0%   |
| `depth`               | 같은 논점을 2단 이상(근거 → 인과 → 성립 조건 등) 파고든 대질문 / 제시된 대질문(다시 낸 것은 1문으로 센다)                         | #1      | 5=90% 이상 / 4=75% 이상 / 3=50% 이상 / 2=25% 이상 / 1=25% 미만 |
| `prior_answer_link`   | 응시자의 직전·그때까지의 답변 속 어구나 주장을 받아 시작하는 질문 / 대상 질문(대질문 1의 제시는 제외)                             | #2      | depth와 같은 구간                                         |
| `framework_injection` | 응시자가 말하지 않은 분해 축·지표·시책을 면접관이 끌어들인 발화의 건수(목표 0)                                                    | #3      | 5=0건 / 4=1건 / 3=2건 / 2=3건 / 1=4건 이상                |

- 건수·비율·점수는 코드로 결정하고, LLM에는 해당 발화의 추출과 feedback만 시킨다. 구간의 숫자는 config에 두어 나중에 조정할 수 있게 한다. 채택하지 않은 안: LLM에 점수를 매기게 하는 것(코드로 낸 비율과 점수가 어긋났다. 운영 로그에서 75%·78%가 3점이 되었다)
- 폭·깊이는 비율로 한다. 채택하지 않은 안: 건수. 대질문이 도중에 끝나거나 다시 나오는 응시에서 점수가 흔들린다
- `breadth`와 `framework_injection`은 해당 발화가 「대질문 제시」(면접관의 `sub_status: start`)와 「심층 질문」 중 어느 쪽에서 일어났는지의 내역(`count_by_phase`, 각 details의 `phase`)을 반환한다. `prior_answer_link`는 답변을 받지 않은 질문의 details에 `phase`를 붙인다. 구분은 대화 로그를 바탕으로 코드로 결정한다. 사전 생성 대질문과 심층 질문 중 어느 쪽을 고쳐야 하는지 판단하기 위해서다
- custom의 config는 v1의 config에 덮어쓰기 병합되므로, 공통 축(`non_same_question` / `relevance` / `single_question` 등)은 v1 정의 그대로 함께 평가된다. custom에는 4개 축만 쓴다
- 각 축은 1개 프롬프트로 해당 발화를 반환하는 단일 프롬프트형(`analyzer_type: single_prompt_metric`). 채택하지 않은 안: `multi_prompt_rule`(company49의 sufficiency 형태)
- 평가는 API를 `custom_prompt_version: company6`, `dry_run: true`로 호출하거나, 수중의 대화 로그 JSON을 `cli/local/quality_monitor/main.py`로 채점한다. 운영 화면은 `custom_prompt_version`을 붙이지 않고 호출하므로 운영 동작은 바뀌지 않는다. 채택하지 않은 안: 운영 화면에서 company6만 `company6`를 넘기는 것. 운영 리포트에 대한 영향 확인이 필요하고, 10-06 범위에서는 불필요
- 채점 모델은 기존 config와 같은 `gemini-2.5-flash-genai-oidc`. 면접관 모델과 분리해, 모델 변경 비교에 채점 쪽의 흔들림을 섞지 않는다
- 알려진 한계: 채점에는 AI 면접의 대화 로그만 넘기고 있어, 구두 발표 내용을 「응시자가 말한 것」에 포함하지 않는다. 그래서 응시자가 발표에서 낸 시책을 면접관이 언급하면 `framework_injection`으로 세게 된다(운영 로그 채점에서 1건). 구두 발표 로그도 넘길지는 결정자의 판단 대기(FB#2 D-1의 「이전 단계」 범위와도 관계있다)

### 2. 페르소나와 샘플 대화

- 페르소나의 원천은 결정자가 「제대로 답하고 있다」고 고른 운영의 company6 응시 4건(2026-09-10~09-15, 각각 다른 응시자)의 구두 발표와 AI 면접. 성명·대학명·소속은 넣지 않고, 발표의 시책·논점 구조·말투·배경(추정)을 추상화했다
  - P1: 손님을 「포장 / 매장 내」「작업 / 담소」로 자기 말로 나누고, 매장 내 작업 손님용 시책을 낸다. 면접관의 틀에 올라타기 쉽다
  - P2: 상품의 폭으로 객단가를 올린다. 답변이 짧고, 추상적인 질문에서 멈추며, 구체적으로 다시 물으면 답한다
  - P3: 「객단가 × 객수」 프레임으로 들어가 시간대를 병목으로 본다. 답변이 길다
  - P4: 객수를 독자적으로 2단째까지 분해한다. 결론을 먼저 말하고 길게 이야기하며, 면접 도중에 자기 답을 갱신한다
- 저장 위치: `app/yaml/applicants/company6_case_p{1..4}_v1/config.v2.yaml`(`VirtualApplicantService`가 `persona="company6_case_p1_v1", prompt_version="v2"`로 읽음). 사용 구분은 `docs/custom/company6/case-personas.md`
- 자동 대화: 기존 코드를 CLI에서 호출해 연결하는 스크립트를 준비한다. 프롬프트나 판단을 다시 작성하지 않는다
  - 흐름: 페르소나의 구두 발표 → 운영과 같은 요약 → 운영과 같은 대질문 5문 생성 → `DialogueManager`로 AI 면접을 끝까지 → 대화 로그 저장
  - 대질문 5문은 운영에서는 DB(`user_embedded_questions`)에서 읽는다. 스크립트에서는 메모리상에서 읽어 들이게 하고, DB에 쓰지 않는다
  - 텍스트만으로 돌리므로 음성 인식·읽어 주기·맞장구·침묵 타이머는 거치지 않는다. FB#1~#3(심층 질문의 내용) 평가 전용
  - 스크립트는 우선 수중(`.claude/logs/` 아래)에 둔다. 사용법이 굳어지면 `cli/local/`에 추가하는 것을 검토한다
- 설정 1개당 페르소나 4개 × 각 3회를 기본으로 한다(temperature 0.7의 흔들림을 보기 위해)

### 3. 모델 전환

- 현재 action 선택과 질문 생성은 같은 `interviewer.model_name`을 사용한다(`runner.py:218`의 `self._context.get_model()`). 맞장구는 `acknowledgement.model_name`, 평가는 `evaluation.model_name`으로 따로 지정할 수 있다
- `config.company6-solution_v2.yaml`에 action 선택만의 모델 지정(예: `interviewer.selector_model_name`. 미지정이면 `interviewer.model_name`)을 추가해, 선택과 생성을 따로 바꿀 수 있게 한다. 타사 설정은 미지정이므로 동작은 바뀌지 않는다. 채택하지 않은 안: 공통인 채로 바꾸는 것. 응답 시간이 빠듯할 때 한쪽만 되돌리는 조정을 할 수 없다
- 첫 시도는 선택·생성 모두 `gemini-3.7-flash-genai-oidc`(`llm_model_factory.py`에 등록 완료). 맞장구는 FB#10의 범위이므로 `gemini-3.5-flash-lite` 그대로
- `gemini-3.5-flash`를 쓸 수 없다는 것(FB#1 D-5 결정자의 인식)은 dev에서 1회 호출해 확인하고, 결과를 이 plan에 쓴다
- 응답 시간: 면접관의 응답 1턴마다의 생성 시간을 dev 로그로 집계해 최대값과 95 백분위수를 낸다. 운영의 timeout은 10초

### 4. 심층 질문 방식의 수정(후보를 영향 범위로 나눔)

#2189는 참고하고, 변경을 다음 3단계로 나눠 반영 여부를 판단한다.

| 단계 | 내용                                                                                                                                                                                                                                            | 영향 범위                                          |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | -------------------------------------------------- |
| A   | company6 전용 YAML만의 변경. 폴리시(`policies/hard/company6-solution_v2.yaml`)·selector의 schema·sub_ing 프롬프트에, 폭을 묻는 질문 기능과 「직전 답변을 받아 묻는다」는 지시를 넣는다. 대질문 안의 누적 글자 수 상한 750 → 1200. 모델(§설계 3)     | company6의 solution_v2만                                |
| B   | 공통 코드 변경. 심층 질문 리듬의 코드 담보·`argument_map` 등(`runner.py`·`config_resolver.py`·`interview_context.py`)과, 마무리의 `case_conclusion` 섹션                                                                                          | 공통 코드. company6 설정에서만 유효해지는지 확인한다    |
| C   | 전사의 면접에 적용되는 변경. `normalize_message_content`(`llm_utils.py`), 맞장구의 `style_variety`, `greeting_start` 교체                                                                                                                         | 전사. FB#8·#10의 논점에도 걸린다                   |

- 반영은 A부터 순서대로, §설계 1의 지표로 효과를 확인한 뒤 넓힌다
- C는 10-06에는 넣지 않는다. 맞장구는 FB#10, 인사는 FB#8의 결정에 따른다

### 5. 10-06 출하 판단 절차

| 날짜            | 할 일                                                                                 |
| --------------- | ------------------------------------------------------------------------------------- |
| 10-04(일)       | 지표(§1)·페르소나와 자동 대화(§2)를 준비. 베이스라인 측정                             |
| 10-05(월) 오전  | 단계 A + 모델(§3)로 샘플 대화를 돌려 비교. 필요하면 단계 B를 더해 재측정              |
| 10-05(월) 오후  | 출하 조건으로 판단하고, 내보낼 범위를 각 discussion에 기록. release/20261006용 PR 리뷰 |
| 10-05~10-06     | dev / stg에서 QA(사내 실기 응시 2건 이상)                                             |
| 10-06(화)       | 운영 반영. company6에 「1단계」로 전달하고, 실기 이용을 요청                               |

출하 조건(모두 충족하면 내보낸다):

1. 면접관의 응답에서 10초를 넘은 턴이 0건
2. `framework_injection`이 베이스라인 이하
3. `breadth`·`depth`·`prior_answer_link` 중 2개 이상이 베이스라인보다 개선되고, 나머지가 악화되지 않음
4. 공통 축(`non_same_question` / `relevance` / `single_question`)이 악화되지 않음
5. company6 이외 기업의 설정·동작에 차이가 없음(YAML diff와 타사 설정에서의 smoke 테스트)

충족하지 못할 때의 롤백: 단계 B를 뺀다 → 모델을 되돌린다 순으로 빼고 재측정한다. 어느 것도 충족하지 못하면, 10-06은 글자 수 상한 변경만 하고 company6에 일정을 다시 전한다(결정자에게 확인한 뒤).

## TODO

### Step 1: company6용 quality monitor(app1-ai-backend)

- [x] `app/yaml/quality_monitor/custom/company6/v1/`의 config와 4개 축의 프롬프트, 수중 채점용 CLI(app1-ai-backend [#2268](https://github.com/company1/app1-ai-backend/pull/2268), release/20261006에 머지 완료)
- [x] 끌어들임·폭을 「대질문 제시」와 「심층 질문」으로 나눠 센다(같은 #2268)
- [ ] 폭·깊이를 비율로 하고, 4개 축의 점수를 코드로 결정한다(§설계 1. release/20261006용 별도 PR)
- [ ] 구두 발표 로그를 채점에 넘길지 정한다(§설계 1의 알려진 한계)
- [x] 운영의 company6 응시 4건을 채점하고, 해당 발화를 육안으로 확인했다(Step 3의 결과). 끌어들임 오판정이 1건(구두 발표 내용을 끌어들임으로 판정)
- 확인 방법: 타사의 quality monitor 출력이 바뀌지 않는 것(custom 미지정이면 score / feedback만)을 테스트로 확인 완료

### Step 2: 페르소나와 자동 대화(app1-ai-backend)

- [x] 페르소나 P1~P4(app1-ai-backend [#2271](https://github.com/company1/app1-ai-backend/pull/2271), release/20261006에 머지 완료). 개인정보가 없는 것을 확인 완료
- [ ] 자동 대화 스크립트를 준비한다(§설계 2)
- [ ] 1건 돌려, 대화 로그를 quality monitor에 그대로 넘길 수 있는지 확인한다

### Step 3: 베이스라인 측정

- [x] 운영의 company6 응시 4건(페르소나의 원천과 같은 응시)을 채점했다(집계는 아래 표. 채점 시의 코드는 #2268의 건수판)
- [ ] 현행 설정(release/20261006)으로 P1~P4를 돌려 지표와 응답 시간을 집계한다(test1)
- [ ] 운영의 4건과 나란히 놓고, 샘플 대화가 실제 응시에 가까운지 확인한다
- 원본 대화 로그와 채점 결과는 `.claude/logs/`에 두고, 이 plan에는 집계만 쓴다

운영의 company6 응시 4건의 채점(건수판 #2268. 폭·깊이는 대화 로그에서 비율로 환산):

| 축                                              | 4건의 범위           |
| ----------------------------------------------- | -------------------- |
| 폭(폭을 묻는 질문 / 면접관의 질문)              | 0%~18%(2건은 0%)     |
| 깊이(2단 이상 파고든 대질문 / 제시된 대질문)    | 0%~40%               |
| 이전 단계의 반영(답변을 받은 질문의 비율)       | 67%~90%              |
| 끌어들임                                        | 0~4건                |
| 한 번에 1문(공통 축)                            | 4건 모두 1~2점       |

| 내역(4건 합계)         | 대질문 제시                        | 심층 질문 |
| ---------------------- | ---------------------------------- | ------ |
| 끌어들임               | 1건(구두 발표 내용에 따른 오판정)  | 5건   |
| 이전 단계를 받지 않은 질문 | 7건                            | 3건   |
| 폭을 묻는 질문         | 0건                                | 3건   |

- 끌어들임은 심층 질문에서 일어나고 있어, 심층 질문을 만드는 처리(action 선택·질문 생성)가 대상이 된다
- 이전 단계를 받지 않은 질문은 대질문 제시에 치우쳐 있으며, 면접 전에 고정 순서로 만드는 대질문 5문(스코프 외의 「요약과 사전 생성」)이 원인으로 보인다
- 폭을 묻는 질문은 대질문 제시에 1건도 없다

### Step 4: 모델 전환(app1-ai-backend)

- [ ] action 선택의 모델을 따로 지정할 수 있는 설정을 추가한다(§설계 3). 미지정 시 현재와 같은 것을 테스트로 확인한다
- [ ] `config.company6-solution_v2.yaml`을 `gemini-3.7-flash-genai-oidc`로 변경한다
- [ ] `gemini-3.5-flash`를 쓸 수 있는지 dev에서 확인해 기록한다
- 확인 방법: 타사 설정의 smoke 테스트(`tests/app/services/dialogue_manager/`)가 통과한다. P1~P4로 응답 시간을 집계

### Step 5: 심층 질문 방식의 수정 단계 A(app1-ai-backend)

- [ ] #2189에서 company6 전용 YAML 변경을 release/20261006용으로 반영한다(§설계 4의 단계 A)
- [ ] P1~P4 × 3회로 재측정하고 베이스라인과 비교한다
- [ ] 지표가 부족하면 단계 B의 반영을 검토하고, 마찬가지로 측정한다

### Step 6: 10-06 출하 판단

- [ ] §설계 5의 출하 조건으로 판단하고, 내보낼 범위를 FB#1 D-3·D-4, FB#2 D-3, FB#3 D-2에 「결정」으로 기록한다
- [ ] #2189의 취급(반영한 범위·나머지를 어떻게 할지)을 #2189에 코멘트한다

### Step 7: QA와 릴리스

- [ ] dev / stg에서 사내 실기 응시 2건 이상. 구두 발표부터 AI 면접 끝까지 진행한다
- [ ] release/20261006에 넣어 운영 반영. 반영 후 운영에서 1건 응시해 확인한다

### Step 8: company6의 실기 이용과 완료 판정

- [ ] company6에 1단계의 내용과 확인해 주었으면 하는 관점을 전한다(진척 확인 시트의 M열)
- [ ] company6의 응시 로그를 지표로 채점하고, company6의 판정과 합쳐 다음 단계(스코프 외 논점)를 정한다

## 참조

- app1-ai-backend(release/20261006)
  - `app/yaml/quality_monitor/custom/company49/v1/config.yaml`(기업별 평가 축의 선례)
  - `app/api/v1/quality_monitor/README.md`(`custom_prompt_version`·`dry_run`)
  - `app/yaml/interviews/custom/config.company6-solution_v2.yaml:60-96`(competency / interviewer / acknowledgement / evaluation의 모델 지정)
  - `app/services/virtual_human_service/action_flow/runner.py:218`(action 선택이 `interviewer`의 모델을 사용)
  - `app/services/llm_model_factory.py`(등록된 모델)
  - `app/services/virtual_applicant_service/main.py`, `cli/local/test_applicant_persona/main.py`(AI 지원자)
  - `cli/local/start_dialogue/main.py`(AI 지원자로 `DialogueManager`를 돌리는 기존 CLI)
  - `app/services/virtual_human_service/embedded_questions_manager/main.py`(대질문 5문을 DB에서 읽음)
- app1-frontend(release/20261027)
  - `src/components/contents/interview-screen/hooks/use-request-feedback-analytics.hook.ts:172-176`(운영의 quality monitor 호출. `custom_prompt_version` 없음)
- app1-ai-backend [#2189](https://github.com/company1/app1-ai-backend/pull/2189)(29개 파일. base main·WIP), [#2268](https://github.com/company1/app1-ai-backend/pull/2268)(quality monitor), [#2271](https://github.com/company1/app1-ai-backend/pull/2271)(페르소나)
