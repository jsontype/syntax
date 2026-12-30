# company6 케이스 면접 FB#3 논점의 주도권을 응시자 쪽에 두는 대화 설계 조사

작성일: 2026-10-03
최종 갱신: 2026-10-03
상태: 완료

## 이 파일의 역할

company6(이하 company6)의 FB#3 「수강생의 논점이 아니라 AI의 논리 축으로 유도된다(그래서 대화가 아니라 아웃풋이 중시되고 있다)」에 대해, 어느 코드·프롬프트·설정에서 생기는지의 사실을 정리한다. 판단·제안은 쓰지 않는다.

- 하류: `discussion/2026/20261003-company6-candidate-led-discussion.md`
- 관련: `docs/custom/company6/feedback/20260917_customize-progress-sheet.md`(FB 원자료)
- 관련(같은 FB의 다른 항목): `research/2026/20261003-company6-deep-dive-question-quality.md`(#1), `research/2026/20261003-company6-deep-dive-prior-answer.md`(#2), `research/2026/20261003-company6-question-duplication.md`(#11), `research/2026/20261003-company6-case-interview-order.md`(#8), `research/2026/20261003-company6-aizuchi.md`(#10)
- 관련 PR: app1-ai-backend [#2189](https://github.com/company1/app1-ai-backend/pull/2189)(Open·WIP. 같은 FB를 받아 진행한 solution_v2 개선)

## 목적과 범위

- 질문: company6의 케이스 면접(STEP3 AI 면접 심층 질문)에서 AI가 응시자의 논점이 아니라 AI 쪽의 논리 축으로 논의를 끌고 가는 것은 어떤 구조 때문인가.
- 대상: 문제 해결 계열(company65)의 `company6-solution_v2`. 질문 생성·대질문 진행·심층 질문 1턴마다의 action 선택·발표 내용 요약까지.
- 대상 외: 심층 질문 자체의 질(#1), 앞 단계 답변 참조(#2), 질문 중복(#11), 맞장구(#10), 침묵 판정(#4). 겹치는 사실은 이 문서에 최소한만 쓰고, 자세한 내용은 각 slug의 문서에 맡긴다.
- 조사 시점:
  - app1-ai-backend `origin/release/20261006` = `c9e350d3`(2026-10-01). `origin/release/20261027` = `ca0bcfee`와 `origin/main` = `60f2a7a2` 모두 이 문서에서 다루는 company6 관련 파일에 차이 없음
  - app1-ai-backend PR #2189 브랜치 `feature/company6-solution-v2-discussion-quality` = `e0f1d62f`(2026-09-25)
  - app1-frontend `origin/release/20261027` = `887de7c7f`
- 운영 DB·운영 로그는 참조하지 않았다(→ 미확인 사항).

## 결론

- 문제 해결 계열의 응시자 동선은 `/v2/interview/custom/company6-solution_v2`를 향하고, STEP3은 「발표 요약에서 사전 생성한 5문항(대질문)을 전제 확인 → 현상 분석 → 요소 분해 → Why/How → 해결책의 고정 순서로 1문항씩 던지는」 구성이다. 관점의 종류와 순서는 AI 쪽이 쥐고 있으며, 응시자가 다음에 다룰 논점을 고르는 구조는 없다.
- 대질문 1개당 심층 질문은 최대 3턴이며, action 선택의 `complete`, 3턴 도달, 또는 섹션 내 응시자 발화의 누적이 750자 이상 중 어느 하나가 되면 다음 대질문으로 강제로 넘어간다. 응시자가 자신의 논점을 계속 이야기해도 누적 글자 수나 횟수로 AI의 다음 관점으로 전환된다.
- 면접관의 발화는 모든 경로에서 「반드시 질문으로 끝낸다」「받아 주는 문장을 넣지 않는다」로 지시되어 있고, 응시자에게 논점 선택을 맡기는 발화나 응시자의 문제 제기에 응하는 action(a5의 역질문 답변 제외)은 없다.
- 발표(STEP2)의 전사는 인물 면접용 범용 프롬프트(v1 `episode_extraction`. 사실·사고·감정 에피소드 추출, 조정부 예문)로 요약된 뒤 질문 생성에 전달된다. STEP3의 면접관 프롬프트는 발표 원문도 요약도 참조하지 않고, 사전 생성된 대질문 문장과 STEP3 안의 대화만 본다.
- 같은 증상은 2026-06의 FB(v1 = 애스펙트 주도)에서도 지적되었고, v2(임베디드 질문 + action 선택)는 그 대책으로 만들어졌다. 이번 FB를 받은 개선이 PR #2189로 Open(WIP·base main) 상태이며, 5개 관점 고정 순서의 구성은 유지한 채 프롬프트·schema·코드로 AI 축의 개입을 억제하는 내용이다.

## 사실

### 1. 대상 면접 설정과 동선

- 문제 해결 계열의 사전 과제 완료 후, 지원자 서머리 생성을 거쳐 `/v2/interview/custom/company6-solution_v2`로 이동한다.
  - app1-frontend `src/configs/applicant-summary/configs/company6-case-interview-solution.config.ts:10`(`redirectUrl`), `:11`(`enableEmbeddedQuestions: true`)
  - 동선을 전환한 커밋: app1-frontend `e1a64fa2e Route company6 solution to v2 interview`
- company6에는 이 밖에 5개의 면접 설정이 있지만, 문제 해결 계열의 현행 동선은 solution_v2이다.
  - app1-ai-backend `app/yaml/interviews/custom/config.company6{,-choose,-define,-structure,-solution,-solution_v2}.yaml`
  - `company6` / `-choose` / `-define` / `-structure`는 `case_followup_gap` 1개 섹션, `-solution`(v1)은 `case_premise` ~ `case_action`의 5개 애스펙트 섹션
- solution_v2는 `embedded_question`을 5개(`uid: embedded_question_1`~`_5`, `order: [0]`~`[4]`) 나열하고, 모든 섹션이 `section_variant: hard`.
  - `app/yaml/interviews/custom/config.company6-solution_v2.yaml:3`(`num_sections: 5`), `:28-58`
  - 같은 파일 `:12-16`의 주석: 「퍼스트 아웃풋의 서머리에서 사전 생성한 5문항(임베디드 질문)을 5개 관점(전제 확인 / 현상 분석 / 요소 분해 / Why/How / 해결책) 순서로 던지는 구성」
- 면접관·action 선택의 모델은 `gemini-3.5-flash-lite-genai-oidc`, temperature 0.7.
  - 같은 파일 `:74-81`
- 5개 관점 구성은 company6용 요건 정의에서 「케이스 면접 해법 5단계(전제 확인 → 현상 분석 → 문제 분해 → Why?/How? → 시책 입안)를 AI 면접에서 재현한다」고 정한 데서 비롯된다.
  - app1-ai-backend `docs/custom/company6/20260520-ai-interview-requirements.md` §1.1, §2.2.4(「5개의 서브섹션을 순서대로 실시」)

### 2. 대질문의 사전 생성(관점과 순서는 AI 쪽이 고정)

- 사전 과제를 완료할 때 프런트가 지원자 서머리 생성 API를 호출하고, 이어서 임베디드 질문 생성 API를 `version: company_code`(= `company6`)로 호출한다.
  - app1-frontend `src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts:142`(서머리의 `version: summaryConfig.version`), `:158`(질문 생성의 `version: company_code`)
- 질문 생성 프롬프트는 `app/yaml/questions/custom/company6/generate.yaml`, 모델은 `gemini-2.5-flash-genai-oidc`, temperature 0.3.
  - `app/yaml/questions/custom/company6/config.yaml`
  - `app/services/virtual_human_service/embedded_questions_manager/main.py:236-294`
- 생성 프롬프트는 「반드시 관점 1~5의 순서로, 각 관점마다 1문항씩, 합계 5문항」을 지시해 관점 이름과 순서를 고정하고 있다.
  - `generate.yaml:19`, `:24-51`(5개 관점의 정의), `:75`(`QuestionAspectN`에 관점 이름을 넣음)
- 같은 프롬프트 안에 응시자의 틀에 올라타라는 지시가 이미 있다.
  - `generate.yaml:11`「지원자가 스스로 내놓은 가설·구조(프레임)에 「올라타서」 심층 질문할 것. AI 쪽의 틀(예: 고객 수 / 객단가 / 방문 빈도 같은 매출 인수)로 억지로 변환시키지 말 것.」
  - `generate.yaml:15`「여기에서 만드는 5문항은…대본이 아닙니다. 지원자의 라이브 답변이 초기 요약과 어긋난 경우에는 라이브 답변을 우선」
  - `generate.yaml:68`「AI 쪽의 정답·프레임으로 유도하지 마십시오.」
- 각 관점의 「역할」은 앞 관점의 잠정 결론을 이어받는 형태로 쓰여 있어, 5문항이 하나의 줄기로 사전에 설계된다(`generate.yaml:31`, `:36`, `:41`, `:46`, `:51`). 5문항은 STEP3 시작 전에 확정되어 DB의 `user_embedded_questions`에 저장된다(`embedded_questions_manager/main.py:174-234`).

### 3. 발표(STEP2) 내용이 질문 생성에 전달되는 형태

- 문제 해결 계열의 서머리 설정은 `version`을 지정하지 않아 백엔드의 기본값 `v1`이 쓰인다.
  - app1-frontend `company6-case-interview-solution.config.ts:6-21`(`version` 키 없음)
  - app1-ai-backend `app/services/applicant_info_service/applicant_analyzer.py:39`(`DEFAULT_VERSION: str = "v1"`), `app/api/v1/applicant_summary.py:101-103`
- v1의 `dialogue` 템플릿은 「과거의 면접 이력에서…에피소드를 「사실」「사고」「감정」의 3개 카테고리로 분류해 추출」하는 인물 면접용 지시이며, 예문은 조정부 에피소드이다.
  - `app/yaml/applicant_summary/v1/episode_extraction.yaml:108-135`
  - 「사실」의 정의는 「지원자의 구체적 행동으로 창출한 성과를 나타내는 정보」(`:115`)
- 추출 결과에 `overview`(「지원자의 전체적인 인상을 2-3문장」)를 붙인 것이 `summary_data`가 되며, 발표 원문은 `summary_data`에 포함되지 않는다.
  - `episode_extraction.yaml:190-215`
  - `applicant_analyzer.py:149-183`(반환값은 `{"applicant_summary": {"overview": ..., facts, thoughts, emotions}}`)
  - `app/services/applicant_info_service/main.py:265-290`
- 질문 생성은 이 `summary_data`의 JSON을 `{applicant_summary}`로 받는다(`embedded_questions_manager/main.py:276-282`). 응시자의 분해 축·논점 순서가 요약 과정에서 어디까지 남는지는 로그·DB로 확인하지 않았다(→ 미확인 사항).

### 4. STEP3의 면접관이 참조하는 정보

- 대질문 시작 프롬프트 `embedded_question_start.company6-solution_v2`의 입력 변수는 `chat_history` / `input` / `applicant_family_name` / `embedded_question_text`이며, `applicant_info`를 선언하지 않는다.
  - `app/yaml/prompts/ja/status/embedded_question_start.company6-solution_v2.yaml:2-7`
- action 선택(`action_flow/policies/hard/company6-solution_v2`)과 5개의 sub_ing 프롬프트도 `applicant_info`를 선언하지 않는다.
  - `app/yaml/prompts/ja/status/action_flow/policies/hard/company6-solution_v2.yaml:2-8`
  - `app/yaml/prompts/ja/status/action_flow/sub_ing/case/*.action_flow.yaml`의 각 `input_variables`
- 런타임은 `applicant_info`를 항상 입력 딕셔너리에 넣지만, 템플릿이 선언하지 않은 변수는 쓰이지 않는다.
  - `app/services/virtual_human_service/response_strategy/runtime/response_runtime.py:216-230`
- action 선택에 전달되는 대화는 「현재 대질문 안의 대화」와 「전체 대화」(`get_messages_str()`)이며, 발표는 별도 세션(`/interview/presentation/`)이라 전체 대화에 포함되지 않는다.
  - `app/services/virtual_human_service/action_flow/runner.py:116-130`
  - app1-frontend `src/configs/interview-forms/configs/company6-case-interview-solution.config.ts:7-8`(`completionUrl: '/interview/presentation/'`, `presentation` 설정)
- 시작 프롬프트와 정책에는 「초기 summary」에 맞추지 말라는 취지의 지시가 있지만, 면접관 LLM 자체는 초기 summary를 보지 않는다(`embedded_question_start…yaml:16-18`, `policies/hard/company6-solution_v2.yaml:46-47`).

### 5. 대질문의 진행과 중단 조건

- 대질문별 평가 설정은 `[min_turns=1, max_turns=3, "check_enough_fuakbori3", 3, 250, 350, 500, 750]`.
  - `app/yaml/sections/embedded_question/config.company6-solution_v2.yaml:31-35`
- 다음 대질문으로 넘어가는 조건은 다음의 3가지이며, 모두 응시자의 논점이 다 나왔는지와는 독립적으로 작동한다.
  1. 턴 수가 `max_turns`(3) 이상: `app/services/evaluating_quality_of_dialogue.py:351-415`
  2. 섹션 내에서 누적된 응시자 발화의 글자 수가 750 이상: `evaluating_quality_of_dialogue.py:417-427`, 누적값은 `app/services/dialogue_manager.py:832-839`(`self.length_competency_response_text + len(previous_result)`)
  3. action 선택이 `section_progress=complete`를 반환한 다음 턴(`min_turns` 미만 제외): `dialogue_manager.py:1034-1056`
- 5번째 대질문이 끝나면 고정 클로징으로 들어간다(`config.company6-solution_v2.yaml:24-26`). 응시자가 결론을 정리하는 장면은 없다.

### 6. 심층 질문 1턴의 응답 방식(action 선택)

- sub_ing 선택지는 a1 가설에 올라타 심층 질문 / a2 흔들기·반대 가설 / a3 힌트·발판 제공 / a4 받아 주고 논점 전환 / a5 역질문·확인에 대한 답변의 5가지.
  - `sections/embedded_question/config.company6-solution_v2.yaml:10-30`
- 정책은 「평가 관점을 순서대로 채우는 것이 아니라, 지원자와 함께 현재 대질문의 답을 다듬기 위해 고른다」고 하면서도, a1 뒤에는 성립 조건·반증(a2)을 우선하고, a2 뒤나 `question_turn_count` 2 이상에서는 a4(구분) 또는 `complete`를 우선하도록 세세하게 규정하고 있다.
  - `policies/hard/company6-solution_v2.yaml:45`、`:62-81`、`:83-90`
- a2의 반증 축은 「순증인가 대체인가」「대상 고객과의 어긋남」「경쟁이나 대체 선택지」「비용이나 운영 제약」 등 7종의 고정 목록에서 고른다. 좋은 질문 형식의 예는 「구매 수량의 순증」「피크 시간대」 등 매출 인수·점포 운영의 어휘로 쓰여 있다.
  - `app/yaml/prompts/ja/status/action_flow/sub_ing/case/counter_hypothesis.action_flow.yaml:29-37`、`:55-58`
- 모든 경로에서 면접관 발화는 1문장짜리 질문이며, 받아 주는 문장을 넣지 않는다.
  - 시작: `embedded_question_start…yaml:15`, `:23-27`
  - a1: `follow_hypothesis.action_flow.yaml:27-33`
  - a4: `topic_transition.action_flow.yaml:27-29`、`:39`
- 응시자에게 「다음에 어디를 논의하고 싶은지」를 묻거나, 응시자가 스스로 제기한 논점에 맞춰 대질문 순서를 재구성하는 action·설정은 없다(sub_ing 5종과 §5의 고정 순서 진행이 전부).

### 7. 지금까지의 경위(같은 증상의 재지적)

- 2026-06의 v1(`company6-solution`, 애스펙트 주도)에 대한 FB에도 「가설로 유도되는 질문이 많았다」「AI의 가설로 이야기가 수정되어 자신의 가설에 대한 심층 질문이 없었다」가 있으며, 원인 분석은 「애스펙트 정의에 분석 프레임(매출 인수 등)이 박혀 있어 지원자의 구조보다 우선된다」고 보았다.
  - app1-ai-backend `docs/work/20260604-company6-solution-analysis.md:177-179`, `:224-229`, `:243-250`
  - 같은 분석의 실례: 문제 분해 첫머리에서 AI가 「고객 수, 객단가, 방문 빈도 중 어디에 성장 여지가 가장 큽니까」라고 분해 프레임을 제시(`:227`)
- 이를 받아 v2(임베디드 질문 + action 선택)가 만들어졌다. 주요 PR: app1-ai-backend [#1904](https://github.com/company1/app1-ai-backend/pull/1904)(release/20260708), [#1912](https://github.com/company1/app1-ai-backend/pull/1912) / [#1916](https://github.com/company1/app1-ai-backend/pull/1916)(release/20260714). action 선택 정책의 마지막 변경은 `d448b294`(2026-07-28).
- 이번 FB(2026-09-17 시트)는 v2 동선 전환 후의 응시에 대한 것으로 보이지만, 어느 면접 설정에서의 응시인지는 확인하지 않았다(→ 미확인 사항).

### 8. PR #2189(Open·WIP)의 내용

- base는 `main`, 브랜치의 분기점 `1fd27c62`는 `release/20261006`에 포함된다. 2026-10-03 시점에 release/20261006에도 main에도 들어가 있지 않다.
- 본문에 따르면 FB 자료(`company1님_AI 케이스&GD` 슬라이드 2)의 구체 예는 「AI가 자신의 논리 축(예: 가동률→회전율)으로 수강생을 다시 끌어당기고, 앞 답변을 반영하지 않은 채 질문 유형을 순서대로 소화했다」.
- 변경 중 FB#3에 관계되는 것(PR 브랜치 `e0f1d62f`에서 확인):
  - action 선택 schema에 `argument_map`(응시자 주장의 구조: 결론 / 이유 / 전제 / 미검증 허점), `weakest_link`, `interviewer_view`를 추가(`app/yaml/schema/ja/interviewer_action_selection.company6-solution_v2.yaml`). `target_issue`는 「지원자가 한 번도 입에 올리지 않은 개념, 지표, 제약, 경쟁사 이름을 쓰지 않는다」
  - 대질문 시작 프롬프트를 「대질문에서 이어받는 것은 관점뿐」「지원자가 대화에서 쓰지 않은 지표나 분해 축(예: 좌석, 가동률, 회전율, 고객 수, 객단가, 방문 빈도)은 삭제한다」로 고쳐 쓰고, `all_chat_history`를 입력에 추가(`embedded_question_start.company6-solution_v2.yaml`)
  - 「심층 질문 2회 → 구분 1회」를 코드로 보장(`close_action_id: a4` / `min_turns_before_close: 1`, `action_flow/runner.py`·`config_resolver.py`). 질문의 기능(근거·인과·정량 등 10종) 사용 횟수에 상한(`question_functions` / `max_function_uses: 2`)
  - 누적 글자 수 중단 기준을 750 → 1200으로 변경(`sections/embedded_question/config.company6-solution_v2.yaml`의 `evaluation`)
  - 5문항 뒤에 응시자 본인이 결론을 정리하게 하는 1문항 섹션 `case_conclusion`을 추가
  - 면접관(action 선택과 질문 생성)의 모델을 `gemini-3.8-flash`로 변경
- 바뀌지 않는 것: 5개 관점의 고정 순서(`embedded_question_1`~`_5`), 사전 생성 프롬프트 `generate.yaml`, 발표 요약(v1 `episode_extraction`), 면접관이 발표 원문·요약을 보지 않는 점.
- PR 본문의 검증: AI 지원자와의 대화를 gpt-5로 채점해 「AI 축으로의 유도」가 변경 전 있음 → 변경 후 0건. 실기(음성·실제 학생)에서의 확인은 미실시. 3.8-flash의 심층 질문 1턴은 약 6초, 최대 9초 전후로 운영 timeout(10초)에 가깝다고 기재.

## 미확인 사항

| 항목 | 확인 방법 | 확인처 |
| ---------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------ |
| FB의 응시가 어느 면접 설정(solution_v2 / v1 / 다른 유형)에서 이뤄졌는가 | 운영 DB에서 `companies.code='company6'`인 `jobs`의 `code` / `interview_url` / `interview_setup_url`과 FB 기간(~2026-09-17)의 `interview_sessions`를 읽는다. 또는 ai-backend 로그의 `prompt_version` | 개발 책임자(운영 DB 읽기 권한자) |
| company6의 채용 공고에 `job_interview_configs` 행이 있어 DB 아젠다가 YAML을 덮어쓰고 있지 않은가 | ai-backend 로그의 `[ConfigResolver] 解決元=`(해석 출처) 행(`app/services/interview_config_resolver.py:121-136`), 또는 운영 DB의 `job_interview_configs` | 위와 같음 |
| FB의 응시에서 AI 축으로의 유도가 실제로 어느 발화에서 일어났는가(가동률·회전율 등) | GCS의 대화 로그 `transcriptions/user_id=…/dt=…/…-dialogue_text_log.json`과 action 선택 로그(`action_flow_selection`)를 대조한다. `interview-bug-investigation` skill의 절차 | 개발 담당 |
| 발표 요약(v1 `episode_extraction`)에 응시자의 분해 축·논점 순서가 남아 있는가 | 같은 응시의 `user_applicant_summaries.summary_data`와 발표 전사를 나란히 놓고 읽는다 | 개발 담당 |
| 사전 생성된 5문항이 응시자 발표의 축을 따르고 있었는가 | 같은 응시의 `user_embedded_questions`를 읽는다 | 개발 담당 |
| 원본 FB 자료(`company1님_AI 케이스&GD` 슬라이드 2)의 전문 | 자료의 소재는 PR #2189 본문에 이름이 있을 뿐이고 리포지토리에는 없다 | company6 담당 영업·CS |
| PR #2189의 실기에서의 동작(소요 시간·대기 시간·유도 유무) | dev 환경에 PR 브랜치를 배포하고 음성으로 응시한다 | 개발 담당·QA 담당 |

## 참조

- app1-frontend `origin/main`: `docs/custom/company6/feedback/20260917_customize-progress-sheet.md`
- app1-frontend `origin/release/20261027`(`887de7c7f`)
  - `src/configs/applicant-summary/configs/company6-case-interview-solution.config.ts`
  - `src/configs/interview-forms/configs/company6-case-interview-solution.config.ts`
  - `src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts`
  - `docs/work/plan/2026/20260430-company6-case-interview-planning.md`
- app1-ai-backend `origin/release/20261006`（`c9e350d3`）
  - `app/yaml/interviews/custom/config.company6*.yaml`
  - `app/yaml/questions/custom/company6/{config,generate}.yaml`
  - `app/yaml/sections/embedded_question/config.company6-solution_v2.yaml`
  - `app/yaml/prompts/ja/status/embedded_question_start.company6-solution_v2.yaml`
  - `app/yaml/prompts/ja/status/action_flow/policies/hard/company6-solution_v2.yaml`
  - `app/yaml/prompts/ja/status/action_flow/sub_ing/case/*.action_flow.yaml`
  - `app/yaml/schema/ja/interviewer_action_selection.company6-solution_v2.yaml`
  - `app/yaml/applicant_summary/v1/episode_extraction.yaml`
  - `app/services/applicant_info_service/{main,applicant_analyzer}.py`, `app/api/v1/applicant_summary.py`
  - `app/services/virtual_human_service/embedded_questions_manager/main.py`
  - `app/services/virtual_human_service/action_flow/runner.py`
  - `app/services/virtual_human_service/response_strategy/runtime/response_runtime.py`
  - `app/services/dialogue_manager.py`, `app/services/evaluating_quality_of_dialogue.py`, `app/services/interview_config_resolver.py`
  - `docs/custom/company6/20260520-ai-interview-requirements.md`
  - `docs/work/20260604-company6-solution-analysis.md`
- app1-ai-backend PR [#2189](https://github.com/company1/app1-ai-backend/pull/2189)(브랜치 `feature/company6-solution-v2-discussion-quality` / `e0f1d62f`)
