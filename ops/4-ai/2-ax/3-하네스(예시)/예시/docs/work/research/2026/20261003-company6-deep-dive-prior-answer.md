# company6 케이스 면접 FB#2 「앞 단계의 답변을 반영한 심층 질문」 조사

작성일: 2026-10-03
최종 갱신: 2026-10-03
상태: 진행 중

## 이 파일의 역할

company6(이하 company6)의 FB#2 「앞 설정(앞 단계)의 답변을 반영한 심층 질문이 아니라 AI의 논리 구조로 진행되어 버렸다」에 대해, 심층 질문이 어떤 입력에서·어떤 순서로·어떤 조건으로 만들어지는지의 사실을 정리한다. 판단·제안은 쓰지 않는다.

- 하류: `discussion/2026/20261003-company6-deep-dive-prior-answer.md`
- 관련: `docs/custom/company6/feedback/20260917_customize-progress-sheet.md`(FB 원자료), app1-ai-backend PR [#2189](https://github.com/company1/app1-ai-backend/pull/2189)(진행 중인 수정)
- 관련(같은 FB의 다른 항목): `research/2026/20261003-company6-deep-dive-question-quality.md`(#1), `research/2026/20261003-company6-candidate-led-discussion.md`(#3), `research/2026/20261003-company6-case-interview-order.md`(#8), `research/2026/20261003-company6-aizuchi.md`(#10), `research/2026/20261003-company6-question-duplication.md`(#11)

## 목적과 범위

질문: company6의 케이스 면접에서 면접관의 심층 질문이 「응시자의 앞 단계 답변」이 아니라 「AI 쪽의 논리 구조」로 진행되는 것은 어느 코드·프롬프트·설정 때문인가.

- 대상: 지원자 쪽 케이스 면접 플로우(사전 과제 → 구두 발표 → AI 면접) 중 심층 질문 생성과 대질문 전환
- 대상 외: 질문 자체의 질(#1), 논점의 주도권(#3), 진행 순서(#8), 맞장구(#10), 질문 중복(#11). 겹치는 부분은 링크로 참조한다
- 조사 시점의 브랜치와 커밋
  - app1-ai-backend: `origin/release/20261006` = `c9e350d3`(`origin/release/20261027` = `ca0bcfee`와 대상 경로의 차이 없음). PR [#2189](https://github.com/company1/app1-ai-backend/pull/2189)의 브랜치 `feature/company6-solution-v2-discussion-quality` = `e0f1d62f`
  - app1-frontend: `origin/release/20261027` = `887de7c7`
  - app1(web): `origin/release/20261006`. company6 관련은 기업용 리포트(`company-report/custom/company6/`)뿐이며 면접 진행에는 관여하지 않는다
- app1-ai-backend의 company6 관련 경로(`app/yaml/**company6*`, `questions/custom/company6/`, `action_flow`)는 `origin/main`과 `origin/release/20261006`에 차이가 없다. 운영의 동작은 여기에 쓰는 내용과 같다고 볼 수 있다(배포 상황 자체는 미확인)

## 결론

- company6의 모집은 5종이며, 「문제 해결 계열(company65)」만 v2 경로(`company6-solution_v2`: 사전 생성한 대질문 5문항 + action flow), 나머지 4종은 v1 경로(`case_followup_gap`: 관점 충족 주도)로 동작한다.
- v2 경로에서는 구두 발표의 전사를 **범용 에피소드 추출 프롬프트(사실·사고·감정)**로 요약하고, 그 요약에서 **「전제 확인 → 현상 분석 → 요소 분해 → Why/How → 해결책」의 고정 5개 관점·고정 순서**로 대질문 5문항을 면접 시작 전에 만든다. 2번째 문항부터는 면접 중의 답변을 보기 전에 만들어진다.
- 면접 중의 심층 질문(action 선택과 sub_ing 생성) 프롬프트에는 구두 발표 내용(요약·전사)이 들어가지 않는다. 앞 단계의 발표가 전달되는 경로는 사전 생성한 대질문 문장뿐이다.
- 대질문은 「action 선택이 `complete`를 반환」「심층 질문 3턴」「그 대질문 내의 응시자 발화가 누계 750자」 중 어느 하나로 중단되고 다음 관점의 대질문으로 넘어간다. 전환 발화에서는 받아 주기가 금지되고 맞장구도 재생되지 않는다.
- 이 구조의 수정(대질문을 응시자의 현재 주장에 맞춰 다시 만든다·견해를 붙여 약한 고리를 묻는다·글자 수 상한 1200 등)은 PR [#2189](https://github.com/company1/app1-ai-backend/pull/2189)에서 진행 중이지만, WIP·미리뷰·실기 미확인이며 base는 `main`. 대질문의 사전 생성(고정 5개 관점)·요약 프롬프트·v1 경로의 4개 모집은 변경 대상에 들어 있지 않다.

## 사실

### 1. company6의 모집과 경로

모집별 면접 경로는 프런트의 지원자 서머리 설정의 `redirectUrl`로 정해진다.

| 소재(유형) | 폼 / 서머리 설정 ID | AI 면접 경로 | backend의 면접 설정 | 대질문 사전 생성 |
| ---------------------------------- | ------------------------------------ | -------------------------------------------- | ----------------------------------- | ---------------- |
| company65의 매출(문제 해결) | `company6-case-interview-solution`  | `/v2/interview/custom/company6-solution_v2` | `config.company6-solution_v2.yaml` | 있음 |
| 카페 매출 2배(데모 초판) | `company6-case-interview-v1` | `/interview/custom/company6` | `config.company6.yaml` | 없음 |
| 사무실 좌석 제도(선택) | `company6-case-interview-choose` | `/interview/custom/company6-choose` | `config.company6-choose.yaml` | 없음 |
| 좋은 기업이란(추상 정의) | `company6-case-interview-define` | `/interview/custom/company6-define` | `config.company6-define.yaml` | 없음 |
| 과자 제조사 영업이익(망라 구조) | `company6-case-interview-structure` | `/interview/custom/company6-structure` | `config.company6-structure.yaml` | 없음 |

- 근거(frontend): `src/configs/applicant-summary/configs/company6-case-interview-solution.config.ts:10-11`(`redirectUrl`과 `enableEmbeddedQuestions: true`). 나머지 4종은 같은 디렉터리의 각 config 10-11행에서 `enableEmbeddedQuestions: false`
- solution의 v2 경로 전환: frontend 커밋 `e1a64fa2e`(2026-07-07, PR [#4779](https://github.com/company1/app1-frontend/pull/4779))
- `config.company6-solution.yaml`(v1의 case\_\* 5개 섹션판)은 backend에 남아 있지만, 프런트의 이동 대상은 v2
- 문제 해결 계열의 응시 플로우: 인트로 → 생각 시간 5분(timer) → 구두 발표 2분(`/interview/presentation/`) → 발표 전사에서 서머리 생성 → AI 면접(`src/configs/interview-forms/configs/company6-case-interview-solution.config.ts:7-34`)

### 2. v2 경로: 앞 단계(구두 발표)에서 대질문 5문항이 만들어지기까지

1. 구두 발표의 전사(GCS의 `dialogue_text_log.json`)를 데이터 소스로 서머리를 만든다(`company6-case-interview-solution.config.ts:14-20`). 서머리 설정에 `version`이 없으므로 backend의 기본값 `v1`이 쓰인다(frontend `use-generate-applicant-summary.hook.ts:136-145`, backend `app/api/v1/applicant_summary.py:101-103`)
2. backend는 전사를 `dialogue_text`로 다루고(`app/services/applicant_info_service/main.py:276-286`), `app/yaml/applicant_summary/v1/episode_extraction.yaml:108-`의 `dialogue` 템플릿으로 요약한다. 이 템플릿은 「과거의 면접 이력에서, 면접의 배경 정보로 쓸 수 있는 에피소드를 『사실』『사고』『감정』의 3개 카테고리로 분류해 추출」하는 범용 템플릿이며, 예시는 조정부 경험담이다. 케이스 면접 전용 요약 프롬프트는 없다(`app/yaml/applicant_summary/` 하위는 `v1`과 타사용 4개 버전뿐)
3. 프런트가 서머리 ID를 넘겨 대질문 생성 API를 호출한다. `version`에는 기업 코드 `company6`이 들어간다(`use-generate-applicant-summary.hook.ts:153-159`)
4. backend는 서머리의 JSON 전체를 `app/yaml/questions/custom/company6/generate.yaml`에 넘겨 5문항을 생성하고 DB(embedded questions)에 저장한다(`app/services/virtual_human_service/embedded_questions_manager/main.py:174-288`). 모델은 `gemini-2.5-flash-genai-oidc`, temperature 0.3(`app/yaml/questions/custom/company6/config.yaml`)
5. `generate.yaml`의 지시
   - 「반드시 관점 1~5의 순서로, 각 관점마다 1문항씩, 합계 5문항을 생성」(19행). 관점은 전제 확인 / 현상 분석 / 요소 분해 / Why·How / 해결책으로 고정(28-51행)
   - 「Q2~Q5는 앞 질문에서 얻어질 잠정 결론을 이어받아」(14행), 「지원자의 라이브 답변이 초기 요약과 어긋난 경우에는 라이브 답변을 우선해 논의를 진행하는 것을 전제로 설계」(15행). 생성 시점에는 면접이 시작되지 않았고, 응시자의 답변은 입력에 없다(입력 변수는 `applicant_summary`뿐. `main.py:266-273`)
   - 주제가 「company65의 매출을 높이려면?」으로 고정되어 있다(4행). 생성 API의 `version`이 기업 코드이므로, company6의 다른 모집에서 대질문 생성을 활성화해도 같은 프롬프트가 쓰인다

### 3. v2 경로: 면접 중의 프롬프트에 들어가는 정보

면접 설정은 `config.company6-solution_v2.yaml`. `embedded_question`을 `uid`만 달리해 5개 나열하고, `order` 0~4의 고정 순서로 실시한다(같은 파일 17-56행).

| 처리 | 프롬프트 | 들어가는 정보 | 구두 발표 내용 |
| ----------------------------------- | --------------------------------------------------------------------------------- | ------------------------------------------------------------------ | -------------------- |
| 대질문 제시(start) | `app/yaml/prompts/ja/status/embedded_question_start.company6-solution_v2.yaml` | 사전 생성한 대질문 문장(`embedded_question_text`), 대화 이력 전체 | 대질문 문장을 통해서만 |
| 심층 질문 응답 방식 선택(action 선택) | `app/yaml/prompts/ja/status/action_flow/policies/hard/company6-solution_v2.yaml` | 대화 이력, 직전 답변, 직전 action, 심층 질문 횟수 | 들어가지 않음 |
| 심층 질문 생성(sub_ing a1~a5) | `app/yaml/prompts/ja/status/action_flow/sub_ing/case/*.action_flow.yaml` | action 선택이 낸 `target_issue`, 대화 이력, 직전 답변 | 들어가지 않음 |

- start의 대화 이력: start에서는 `section=None`으로 호출되어 전체 이력이 전달된다(`app/services/virtual_human_service/response_strategy/main.py:124-131`, `interview_context.py:361-368`). 응시자의 직전 답변은 응답 생성 전에 이력에 추가된다(`app/services/dialogue_manager.py:466-476`). 구두 발표는 별도 세션(presentation)이므로 이 이력에 포함되지 않는다
- action 선택의 입력은 `runner.py:116-127`의 `selector_input`이 전부다. 서머리·`applicant_info`는 포함되지 않는다. 정책은 「초기 summary」를 언급하지만(38·46행 등), summary 자체는 입력에 없다
- 대질문 문장은 `prompt_context_builder.py:117-134`에서 `question_index`에 대응하는 1문항만 전달된다
- start 프롬프트는 「직전 답변과 어긋나는 경우에는 직전 답변의 가설·어휘에 맞춰 바꿔 말한다」(16-19행)고 지시하는 한편, 「코멘트, 맞장구, 칭찬, 받아 주는 문장을 넣지 않고, 지금 다루는 대질문을 1개만 던진다」(15행). 받아 주기 금지는 backend 커밋 `88fb1b50`(2026-07-09)에서 start와 sub_ing 5종에 들어갔다

### 4. v2 경로: 대질문을 중단하는 조건

대질문별 심층 질문은 다음 중 하나로 끝나고, 다음 관점의 대질문(start)으로 넘어간다.

| 조건 | 근거 |
| -------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| action 선택이 `section_progress: complete`를 반환 | `dialogue_manager.py:1034-`(`_should_advance_after_completed_action_flow_response`), `dialogue_manager.py:792-802` |
| 심층 질문 턴 수가 `max_turns` = 3에 도달 | `app/yaml/sections/embedded_question/config.company6-solution_v2.yaml:35`, `app/services/evaluating_quality_of_dialogue.py`(`_is_turns_and_time_sufficient`) |
| 그 대질문 내의 응시자 발화 누계가 `max_length` = 750자에 도달 | 같은 config 35행의 8번째 요소, `evaluating_quality_of_dialogue.py`(`_is_text_length_sufficient`: `text_length >= max_length`면 True), `dialogue_manager.py:829-857` |

- 글자 수 누계는 대질문의 start에서 0으로 돌아간다(`dialogue_manager.py:877-880`)
- 8개 요소의 임계값 배열에서는 시간 조건을 보지 않으므로, 턴 수가 1~2인 동안에는 글자 수만으로 중단이 결정된다(`_is_turns_and_time_sufficient`의 `len(thresholds) == 8` 분기)
- `complete`를 반환한 턴에서는 a4(논점 전환) 질문을 내고, 그 질문의 답변은 심층 질문하지 않고 다음 대질문의 start로 진행한다(`tests/app/services/dialogue_manager/test_embedded_question_action_transition.py:1-12`의 요건 기술)
- 대질문 전환 턴에서는 맞장구 API를 호출하지 않는다(`dialogue_manager.py:387-420`의 `should_acknowledge_next_user_response`: `complete` 후와 턴·시간 조건 충족 시에는 False). 맞장구 프롬프트는 「다음 질문으로 넘어가는 연결 문장으로 만들지 않는다」(`app/yaml/prompts/ja/status/interview_acknowledgement.yaml:21`)

### 5. v2 경로: action 선택 정책의 진행 방식

`policies/hard/company6-solution_v2.yaml`은 1개 대질문 안에서 다음 순서를 우선하도록 지시한다.

- 첫 심층 질문은 a1(가설에 올라타 심층 질문)(71·90행)
- a1 뒤에 이유·시책·효과 중 하나가 나왔고 성립 조건이 미확인이면 a2(반대 가설)를 우선하고, a4·complete를 고르지 않는다(62·66-67·88·98-101행)
- a2 뒤에는 a2를 이어 가지 않고 원칙적으로 a4이면서 complete(72-73·77·89·97행)
- `question_turn_count`가 2 이상이면 원칙적으로 complete(80행)

선택할 수 있는 action과 sub_ing 프롬프트의 대응은 `app/yaml/sections/embedded_question/config.company6-solution_v2.yaml:10-30`.

### 6. v2 경로: 대화 이력의 구분

- 5개 대질문은 모두 섹션 이름 `embedded_question`으로 상태를 가진다. 상태 튜플의 맨 앞은 `uid`가 아니라 `section["name"]`(`app/services/section_transition_manager.py:280-290`)이고, `DialogueManager.section`은 그 첫 요소(`dialogue_manager.py:221-223`)
- 대화 이력은 섹션 이름별로 저장된다(`app/services/custom_memory/memory_history.py:59-69`). 그래서 action 선택과 sub_ing에 「현재 대질문 안의 대화」로 전달되는 `chat_history`(`runner.py:118`)에는 그때까지의 모든 대질문의 대화가 포함된다

### 7. v1 경로(선택·추상 정의·망라 구조·카페)의 심층 질문

- 4개 모집 모두 `case_followup_gap` 1개 섹션(예: `app/yaml/interviews/custom/config.company6-choose.yaml:15-29`). 대질문 사전 생성은 비활성(§1)
- ing은 `app/yaml/prompts/ja/template/case_deepening_ing.yaml`을 쓴다(각 `case_followup_gap_ing.company6-*.yaml`의 `import_template`). 케이스 면접 10개 관점(전제·정의 / 근거 / 다음 전개 / 추상화 / 구체화 / 구조 / 선택지 / 의사 / 상상 / 전제 변경. `app/yaml/sections/case_followup_gap/config.company6-choose.yaml:2`)의 충족도를 매 턴 Good/Fair/Poor로 평가하고, 「아직 심층 질문 가치가 높은 관점을 1개 고른다」(`case_deepening_ing.yaml:58-61`)
- 같은 템플릿은 「주 시책에서 벗어난 안이나 새 대상으로 빗나가면, 내용을 파고들지 말고 원래 시책과의 비교, 보류하는 조건, 우선순위를 낮추는 것 중 하나로 되돌린다」(72행)고 지시한다
- v1 경로에서는 구두 발표의 서머리가 `{applicant_info}`(기지 정보)로 ing 프롬프트에 들어간다(`case_deepening_ing.yaml:52-53`)
- 중단 조건은 `[1, 3, ..., 600, 240, 300]`(10개 요소. 턴 수·경과 시간·누계 600자. `config.company6-choose.yaml:18`)

### 8. 경위

- 2026-06에 같은 종류의 FB(「AI가 가진 가설로 이야기가 수정되어 자신의 가설에 대한 심층 질문이 없었다」「질문 하나하나가 이어지지 않고 그저 시책 모으기였다」)가 있었고, app1-ai-backend `docs/work/20260604-company6-solution-analysis.md`에서 운영 전사 4건을 분석했다. v1의 관점 충족 주도에 대해 「평가 축(애스펙트 충족)이 대화 주도를 겸하고 있다」를 구조적 원인으로 정리하고, 「받아 주기 → 대화 액션 선택」형 사이클을 안으로 제시했다
- 이 분석을 받아 v2(대질문 사전 생성: backend `e9a2605e` / `0f024dba` 2026-06-04, action flow와 맞장구: `2915cb5f` 2026-06-26 이후)가 만들어졌고, 2026-07-07에 프런트의 이동 대상이 v2로 전환되었다(§1)
- 2026-09-17의 FB 시트(`docs/custom/company6/feedback/20260917_customize-progress-sheet.md`)의 FB#2는 이 v2 전환 이후에 나온 것이다

### 9. 진행 중인 수정 PR [#2189](https://github.com/company1/app1-ai-backend/pull/2189)

- 제목 「[WIP]company6-solution_v2: 수강생 피드백에 기반해 디스커션 품질을 개선」. 작성 2026-09-22, 최종 커밋 `e0f1d62f`(2026-09-25), base `main`, Draft 아님, 리뷰 미승인, CI(test / Python Style / label / scan) 성공, 머지 가능(2026-10-03 시점의 `gh pr view`)
- PR 본문의 문제 인식: 「AI가 자신의 논리 축(예: 가동률→회전율)으로 수강생을 다시 끌어당기고, 앞 답변을 반영하지 않은 채 질문 유형을 순서대로 소화했다」
- FB#2에 관계되는 변경(PR 브랜치의 내용)
  - action 선택이 매 턴 응시자 주장의 구조(`argument_map`)를 갱신하고, 가장 약한 고리(`weakest_link`)를 면접관의 견해(`interviewer_view`)를 붙여 묻는다(schema·정책 변경)
  - start 프롬프트를 전면 개고. 대질문에서 이어받는 것은 관점뿐으로 하고, 대상과 어휘는 응시자의 현재 주장에 맞춰 다시 만든다. 전환 발화에서 「앞 답을 주워 잇는」 형식을 허용하고, 응시자가 입에 올리지 않은 지표·분해 축을 삭제하도록 지시(`embedded_question_start.company6-solution_v2.yaml`). 입력에 `all_chat_history`와 직전 답변 `{input}`을 명시
  - 「심층 질문 2회 → 구분 1회」를 코드로 보장(`close_action_id: a4` / `min_turns_before_close: 1`. `action_flow/runner.py`·`config_resolver.py`)
  - 글자 수 상한을 750 → 1200(`sections/embedded_question/config.company6-solution_v2.yaml`의 evaluation)
  - 5문항 뒤에 응시자 본인이 결론을 정리하는 `case_conclusion` 섹션을 추가
  - 면접관(action 선택과 질문 생성)의 모델을 `gemini-3.8-flash`로 변경
- 변경 대상에 들어 있지 않은 것: `questions/custom/company6/generate.yaml`(고정 5개 관점·고정 순서의 사전 생성), `applicant_summary/v1/episode_extraction.yaml`(요약), v1 경로의 4개 모집 설정, §6의 이력 구분
- PR 본문이 든 미확인·리스크: 실기(음성·실제 학생)에서의 확인은 미실시. 심층 질문 1턴은 약 6초, 최대 9초 전후로 운영 timeout(10초)에 가깝다. 검증은 AI 지원자와의 대화 6건을 gpt-5로 채점한 것

## 미확인 사항

- **company6가 2026-09-17 FB 당시 어느 모집(5종 중 어느 것)에 응시했는가.** 확인 방법: 운영 DB의 `interview_sessions`(company_code=`company6`, 2026-09 이전)의 job과 `prompt_version`, 또는 GCS의 대화 로그(`dialogue_text_log.json`)를 읽기 전용으로 조회한다. 영업·CS 담당에게 상대측의 확인 범위를 묻는다
- **FB의 「前設」(앞 설정)이 무엇을 가리키는가**(구두 발표 / 직전 답변 / 앞 대질문의 답변 / 전제 확인 파트). 원문의 오기일 가능성이 있다. 확인 방법: 상대측 창구(영업·CS 담당)를 통해 상대측에 확인한다
- 운영의 company6 응시에서 생성된 서머리(`user_applicant_summaries.summary_data`)와 대질문(embedded questions)이 구두 발표의 가설·분해 축을 어느 정도 유지하고 있는가. 확인 방법: 운영 DB를 읽기 전용으로 조회해 같은 세션의 발표 전사와 대조한다
- 운영의 각 대질문이 어느 조건(`complete` / 3턴 / 750자)으로 중단되었는가. 확인 방법: 대화 로그의 `conditions`(`action_flow_selection.section_progress`, `num_turns_each_part`)를 읽는다
- 운영의 company6 모집의 이동 대상이 정적 설정(§1)대로인가. 잡 단위의 DB 설정(route plan / `job_route_urls`)으로 덮어쓰였을 가능성이 있다. 확인 방법: 운영 DB의 해당 job의 `job_route_urls`를 읽기 전용으로 조회한다
- PR [#2189](https://github.com/company1/app1-ai-backend/pull/2189)의 변경으로, 실제 음성 입력(STT 오인식·긴 발화)에서도 FB#2의 증상이 나타나지 않게 되는가. 확인 방법: dev 환경에서 실기 응시 후 대화 로그를 읽는다

## 참조

- app1-frontend(`origin/release/20261027`)
  - `src/configs/applicant-summary/configs/company6-case-interview-*.config.ts`
  - `src/configs/interview-forms/configs/company6-case-interview-solution.config.ts`
  - `src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts`
  - `docs/work/plan/2026/20260430-company6-case-interview-planning.md`
  - `docs/requirements/20260523_presentation-time-limit.md`
- app1-ai-backend(`origin/release/20261006`)
  - `app/yaml/interviews/custom/config.company6*.yaml`
  - `app/yaml/questions/custom/company6/generate.yaml`·`config.yaml`
  - `app/yaml/applicant_summary/v1/episode_extraction.yaml`
  - `app/yaml/sections/embedded_question/config.company6-solution_v2.yaml`
  - `app/yaml/prompts/ja/status/embedded_question_start.company6-solution_v2.yaml`
  - `app/yaml/prompts/ja/status/action_flow/policies/hard/company6-solution_v2.yaml`
  - `app/yaml/prompts/ja/status/action_flow/sub_ing/case/*.action_flow.yaml`
  - `app/yaml/schema/ja/interviewer_action_selection.company6-solution_v2.yaml`
  - `app/yaml/prompts/ja/status/interview_acknowledgement.yaml`
  - `app/yaml/prompts/ja/template/case_deepening_ing.yaml`, `app/yaml/sections/case_followup_gap/config.company6-*.yaml`
  - `app/services/virtual_human_service/embedded_questions_manager/main.py`
  - `app/services/virtual_human_service/action_flow/runner.py`
  - `app/services/virtual_human_service/response_strategy/main.py`·`with_eval.py`·`runtime/response_runtime.py`·`builder/prompt_context_builder.py`
  - `app/services/dialogue_manager.py`, `app/services/evaluating_quality_of_dialogue.py`, `app/services/section_transition_manager.py`, `app/services/custom_memory/memory_history.py`
  - `docs/work/20260604-company6-solution-analysis.md`
- PR: app1-ai-backend [#2189](https://github.com/company1/app1-ai-backend/pull/2189), app1-frontend [#4779](https://github.com/company1/app1-frontend/pull/4779)·[#4211](https://github.com/company1/app1-frontend/pull/4211)
