# company6 케이스 면접 FB#1 심층 질문의 질(사고의 폭·깊이) 조사

작성일: 2026-10-03
최종 갱신: 2026-10-03
상태: 완료

## 이 파일의 역할

company6(이하 company6) FB#1 「심층 질문이 사고의 폭·깊이를 묻는 질문이 아니었다」에 대해, 심층 질문이 어느 설정·프롬프트·코드에서 만들어지는지의 사실을 정리한다. 판단·제안은 쓰지 않는다.

- 하류: `discussion/2026/20261003-company6-deep-dive-question-quality.md`
- 관련: `docs/custom/company6/feedback/20260917_customize-progress-sheet.md`(FB 원자료 #1)
- 관련(같은 FB의 다른 항목): `research/2026/20261003-company6-deep-dive-prior-answer.md`(#2), `research/2026/20261003-company6-candidate-led-discussion.md`(#3), `research/2026/20261003-company6-question-duplication.md`(#11), `research/2026/20261003-company6-aizuchi.md`(#10)
- 관련 PR: app1-ai-backend [#2189](https://github.com/company1/app1-ai-backend/pull/2189)(WIP. §7)

## 목적과 범위

- 질문: company6의 케이스 면접에서 심층 질문의 「폭」(선택지·다른 관점·전제 바꾸기)과 「깊이」(근거·인과·성립 조건)를 묻는 구조가 어디까지 있는가. 어디에서 폭·깊이가 제한되는가.
- 대상: 문제 해결 계열(company65)의 `company6-solution_v2`(§1대로 2026-07-07 이후의 답변 루트). 다른 company6 설정(`company6` / `-choose` / `-define` / `-structure`)은 §8에서 차이만 다룬다.
- 대상 외: 앞 단계 답변을 반영하는가(#2), 논점의 주도권(#3), 질문 중복(#11), 맞장구(#10), 침묵·음성·진행(#4~#8). 겹치는 사실은 링크 대상에 맡기고, 여기에서는 「폭·깊이」에 관계되는 부분만 쓴다.
- 조사 시점:
  - app1-ai-backend: `origin/release/20261006`(c9e350d3)을 읽었다. §1~§6의 대상 파일(`app/yaml/questions/custom/company6/`, `app/yaml/prompts/ja/status/action_flow/`, `app/yaml/sections/embedded_question/`, `app/yaml/schema/ja/interviewer_action_selection.company6-solution_v2.yaml`, `app/yaml/interviews/custom/config.company6-solution_v2.yaml`)은 `origin/main`(60f2a7a2)·`origin/release/20261027`(ca0bcfee)과 동일.
  - app1-frontend: `origin/release/20261027`(887de7c7f). §1에서 인용하는 2개 파일은 `origin/release/20261006`(867d51edd)과 동일.
- 운영의 로그·DB는 읽지 못했다(gcloud 재인증이 필요해 비대화형 실행에서는 통과하지 못했다). 실제 대화에서 나타나는 양상은 「미확인 사항」으로 돌렸다.

## 결론

- solution_v2의 심층 질문은 「발표(2분)의 전사 → 요약 → 대질문 5문항의 사전 생성 → 대질문별 action 선택(a1~a5)과 질문 생성」의 4단계로 만들어진다(§1~§4).
- 「폭」을 묻는 형식은 action(a1~a5)에도 반론(a2)의 축 목록에도 없다. a2의 축은 7개 모두 응시자가 내놓은 시책 1개가 성립하는지의 확인(순증·고객의 어긋남·경쟁·비용 등)이다(§4). 요건 정의서에는 「선택지를 묻는다」「전제를 바꾼다」 등의 관점이 있었지만 v2 구성에는 이어지지 않았다(§6).
- 「깊이」에는 3곳에서 상한이 있다. 대질문 1문항당 최대 3턴, 지원자 발화 누적 750자에서 다음 대질문으로 즉시 전환, action 선택 정책이 2번째 턴 이후는 구분(a4 / complete)을 우선한다(§5).
- 대질문의 바탕이 되는 요약은 학창 시절 주력 활동·이력서용 범용 프롬프트(사실·사고·감정의 3분류)로 만들어진다. 케이스 답변의 구조(전제·분해·가설·시책)를 뽑아내라는 지시는 없다(§2). 심층 질문 중의 프롬프트에는 요약도 발표 전사도 전달되지 않는다(§4.4).
- 면접관(action 선택과 질문 생성)의 모델은 2026-08-24에 `gemini-3-flash-preview`에서 `gemini-3.5-flash-lite`로 바뀌었다(§4.3). WIP인 [#2189](https://github.com/company1/app1-ai-backend/pull/2189)는 「flash-lite로는 디스커션형 지시를 지키지 못한다」며 `gemini-3.8-flash`로 바꾸고, 폭을 묻는 기능(선택지·전제 변경·다른 관점)을 포함한 「질문의 기능」 목록을 추가하고 있다. 미리뷰이고 base는 main이며, 실기 확인은 아직이다(§7).

## 사실

### 1. 답변 루트와 면접 설정

- 문제 해결 계열의 폼 `company6-case-interview-solution`은 인트로 → 생각 5분(timer) → 구두 발표 2분(`presentation: { timeLimit: 120, graceTime: 30 }`)의 흐름(app1-frontend `src/configs/interview-forms/configs/company6-case-interview-solution.config.ts`).
- 발표 후의 요약 설정은 `redirectUrl: '/v2/interview/custom/company6-solution_v2'`, `enableEmbeddedQuestions: true`, `forceRegenerate: true`. 입력은 발표 전사(GCS의 `dialogue_text_log.json`)뿐(`src/configs/applicant-summary/configs/company6-case-interview-solution.config.ts:10-19`).
- v2 전환은 2026-06-04(f19020800)와 2026-07-07(e1a64fa2e 「Route company6 solution to v2 interview」). 2026-09-17자 FB 시점에 문제 해결 계열의 답변 루트는 v2.
- `config.company6-solution_v2.yaml`: 고정된 `initial` / `greeting` / `closing`과 `embedded_question` × 5(`section_variant: hard`, `order: [0]~[4]`). `interviewer` / `acknowledgement` / `competency` / `evaluation`의 모델은 모두 `gemini-3.5-flash-lite-genai-oidc`, `interviewer.temperature: 0.7`(app1-ai-backend `app/yaml/interviews/custom/config.company6-solution_v2.yaml:1-97`).
- company6의 회사 설정은 `company-custom-helper.ts:500-508`(`feedback-report: true`, `disable-submission: true`, `chat-sidebar: true`, `tutorial: false`). 심층 질문에 관계되는 항목은 없다.

### 2. 대질문의 바탕이 되는 요약(발표 전사 → 요약)

- 요약 요청의 `version`은 `summaryConfig.version`(app1-frontend `use-generate-applicant-summary.hook.ts:142`). solution 설정에는 `version`이 없어 ai-backend의 기본값 `v1`이 된다(app1-ai-backend `app/api/v1/applicant_summary.py:101-103`, `app/services/applicant_info_service/main.py:27`).
- `v1`의 프롬프트는 `app/yaml/applicant_summary/v1/episode_extraction.yaml`. 추출 카테고리는 `facts` / `thoughts` / `emotions`(`:9-19`). 전사에 쓰는 `dialogue` 템플릿은 「과거의 면접 이력에서…에피소드를 『사실』『사고』『감정』으로 분류」하라고 지시하며, 예시는 조정부의 학창 시절 주력 활동(`:108-188`). 주의 사항은 「사실은 반드시 구체적인 행동과 결과를 포함한다」「감정은…지원자 본인의 감정 표현」(`:181-186`). 이어서 `overview`(지원자의 전체적인 인상을 2~3문장)를 만든다(`:190-220`).
- 케이스 답변의 구조(주제의 전제·현상 인식·분해·가설·시책)를 뽑아내라는 지시는 v1에 없다. company6 전용 요약 프롬프트(`app/yaml/applicant_summary/<version>/`)는 없다(디렉터리는 `company15-v1` / `company8-v1` / `company8-v2` / `company17-v1` / `v1`의 5개).
- 요약 모델은 `ApplicantAnalyzer`의 기본값 `gemini-3-flash-preview-genai-oidc`(`app/services/applicant_info_service/applicant_analyzer.py:38`. v1의 YAML에 `model_name`은 없음).

### 3. 대질문 5문항의 사전 생성

- 생성의 `version`은 `company_code`(app1-frontend `use-generate-applicant-summary.hook.ts:155-159`)이므로 `company6`. ai-backend는 `app/yaml/questions/custom/company6/`의 `config.yaml`과 `generate.yaml`을 읽는다(`app/services/virtual_human_service/embedded_questions_manager/main.py:236-290`).
- 모델: `gemini-2.5-flash-genai-oidc`, `temperature: 0.3`, `max_tokens: 12000`(`app/yaml/questions/custom/company6/config.yaml`).
- `generate.yaml`은 관점 1~5(전제 확인 / 현상 분석 / 요소 분해 / Why·How / 해결책)에 1문항씩, 총 5문항을 만들게 한다(`:24-51`). 각 문항은 「【받아 주기】+【심층 질문】」의 2부 구성(`:53-59`).
- 폭에 해당하는 물음은 예문에 나올 뿐, 관점으로는 없다. 현상 분석의 예 「다른 관점은 없는가」(`:35`), 해결책의 예 「수많은 선택지 중에서 왜 그 해결책을 골랐는가」(`:50`). 관점 4의 역할은 「성립 조건·반대 가설·제약·실패 조건 중 가장 중요한 1점을 확인한다」(`:46`).
- 입력 `{applicant_summary}`는 §2의 요약 JSON을 그대로 넘긴다(`embedded_questions_manager/main.py:280-284`).

### 4. 심층 질문의 1턴(action 선택 → 질문 생성)

#### 4.1 대질문 제시(start)

- `embedded_question_start.company6-solution_v2.yaml`은 대질문 `{embedded_question_text}`를 「대본이 아니라 논점의 출발점」으로 삼아, 직전 답변에 맞춰 바꿔 말하게 한다(`:11-20`). 「코멘트, 맞장구, 칭찬, 받아 주는 문장을 넣지 말고」「120자 이내」「1문장」(`:15`, `:23-24`). §3의 【받아 주기】 부분은 이 지시로 빠지는 것을 전제로 한다.

#### 4.2 action 목록과 각 프롬프트

`app/yaml/sections/embedded_question/config.company6-solution_v2.yaml:10-30`의 5가지. 질문 생성은 모두 「1문장」「80자 전후(a2는 60~90자)」「질문으로 시작」「동시에 여러 질문을 하지 않음」.

| id | 라벨 | 프롬프트(`app/yaml/prompts/ja/status/action_flow/sub_ing/case/`) | 폭·깊이에 관계되는 지시 |
| --- | -------------------- | -------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| a1 | 가설에 올라타 심층 질문 | `follow_hypothesis.action_flow.yaml` | 「지원자의 어휘와 구조를 그대로 쓰고, 한 단계 앞의 판단을 묻는다」(`:12`) |
| a2 | 흔들기·반대 가설 | `counter_hypothesis.action_flow.yaml` | 축은 다음 7개 중 1개만: 순증인가 대체인가 / 대상 고객과의 어긋남 / 시간대·이용 장면과의 어긋남 / 경쟁이나 대체 선택지 / 비용이나 운영 제약 / 고객 경험 악화나 이탈 / 측정 가능성이나 인과의 약함(`:29-36`). 「『근거는 무엇입니까』『왜입니까』뿐인 넓은 질문으로 하지 않는다」(`:45`) |
| a3 | 힌트·발판 제공 | `scaffold_hint.action_flow.yaml` | 막혔을 때의 구제. 양자택일·비교는 금지(`:35-38`) |
| a4 | 받아 주고 논점 전환 | `topic_transition.action_flow.yaml` | 구분하기 전의 판단을 1개만 묻는다(`:32`) |
| a5 | 역질문·확인에 대한 답변 | `answer_confirmation.action_flow.yaml` | 확인에 답하고 대질문으로 되돌린다 |

- 「다른 어떤 선택지가 있는가」「전제가 바뀌면 어떤가」「다른 관점은」을 묻는 action은 없다. a2의 7개 축은 모두 응시자가 내놓은 시책 1개가 성립하는지의 확인이며, 선택지를 넓히게 하는 축은 없다(「경쟁이나 대체 선택지」는 고객 쪽의 대체이지 시책의 대안이 아니다. 좋은 질문 형식의 예도 「그 고객이 이 시책을 고르는 결정적 이유」`:58`).

#### 4.3 action 선택(selector)

- 정책 `app/yaml/prompts/ja/status/action_flow/policies/hard/company6-solution_v2.yaml`(101행). 우선순위는 a5 → a3 → a2 → a4/complete → a1(`:83-90`).
- 깊이를 멈추는 방향의 규칙:
  - 「question_turn_count가 2 이상인 경우에는 원칙적으로 현재 대질문을 구분한다」(`:80`)
  - 「a2를 쓰고 지원자가 성립 조건… 중 하나를 1개라도 말한 경우는…원칙 a4이면서 section_progress=complete」(`:73`)
  - 「a2를 이어 가지 않는다」(`:72`, `:97`), 「같은 방향의 a1을 연속 선택하지 않는다」(`:75`)
  - 「『아직 뭔가 물을 수 있다』가 아니라 『이 대질문의 답을 판단할 수 있는가』로 section_progress를 정한다」(`:78`)
- 깊이를 진행시키는 방향의 규칙: a1 뒤에 성립 조건·무너지는 조건이 미확인이면 a2를 우선하고, a4 / complete로 하지 않는다(`:62`, `:67`, `:88`, `:98-101`).
- schema(`app/yaml/schema/ja/interviewer_action_selection.company6-solution_v2.yaml`)의 필수 항목은 `utterance_class` / `action_select_summary` / `action_id` / `target_issue` / `action_reason` / `section_progress`. 어느 관점(폭·깊이)을 다루는지 쓰게 하는 항목은 없다.
- selector의 모델은 `self._context.get_model()`(`app/services/virtual_human_service/action_flow/runner.py:217-221`)이며, section 지정이 없으므로 면접 설정의 `interviewer` 모델(`interview_context.py:297-306`). 즉 `gemini-3.5-flash-lite`, `temperature: 0.7`. flash-lite는 기본적으로 thinking을 보내지 않는다(`app/services/llm_models/gemini_genai_oidc_model.py:90-101`).
- 모델 이행은 243bc0a8(2026-08-24 「custom 면접 설정 8건의 모델을 gemini-3.5-flash-lite로 갱신(gemini-3-flash-preview에서 이행)」). 커밋 메시지는 「같은 세대의 프리뷰판에서 정식판으로 이행」이라고 하지만, 변경 대상은 Flash가 아니라 Flash-Lite(`gemini-3.5-flash-genai-oidc`도 등록되어 있다: `gemini_genai_oidc_model.py:34-35`). solution_v2의 프롬프트류는 이후 바뀌지 않았다(company6 관련 파일의 최종 변경은 243bc0a8. 그 전은 d448b294 2026-07-28).

#### 4.4 심층 질문 중에 참조할 수 있는 정보

- selector의 입력은 `input`(직전 발화), `chat_history`(대질문 내), `all_chat_history`(면접 전체), `previous_action_id`, `question_turn_count` 등(`runner.py:114-128`).
- selector·sub_ing(a1~a5)·start 템플릿의 `input_variables`에는 요약(`applicant_info`)도 발표 전사도 없다(§4.1~§4.3의 각 파일 첫머리). 발표 내용은 §3에서 만들어진 대질문 문장을 통해서만 전달된다. 앞 단계 답변의 취급은 #2의 research를 참조.

### 5. 깊이의 상한(대질문 1문항당 턴 수·글자 수)

- `embedded_question: [1, 3, "check_enough_fuakbori3", 3, 250, 350, 500, 750]`(`app/yaml/sections/embedded_question/config.company6-solution_v2.yaml:31-35`). 요소는 `[min_turns, max_turns, …, max_length]`이며, 시간 조건(요소 9·10)은 없다.
- ing 턴의 전환 판정(`app/services/dialogue_manager.py:829-866` → `app/services/evaluating_quality_of_dialogue.py:113-150`):
  1. 턴 수가 `max_turns`(3) 이상이면 전환(`:128-133`, `:351-412`)
  2. 대질문 내 지원자 발화의 누적 글자 수가 `max_length`(750) 이상이면 즉시 전환(`:135-140`)
  3. 그 외에는 action flow로. selector가 `section_progress=complete`를 반환하면 다음 턴에 다음 대질문으로(`dialogue_manager.py:1034-1055`, `:793-802`)
- action flow 섹션에서는 STAR 평가에 의한 전환 판정을 거치지 않는다(`dialogue_manager.py:998-1004`).
- 대질문은 5문항이며, 면접 전체 시간의 상한·하한 설정은 없다.
- [#2189](https://github.com/company1/app1-ai-backend/pull/2189)의 설명에서 `question_turn_count`는 「대질문의 첫 번째·두 번째 수가 1, 세 번째 수가 2」. 같은 PR은 누적 글자 수 상한을 750에서 1200으로 올렸고, 이유를 「심층 질문 2회 → 구분 1회의 3턴이 1회 200~300자 답변에서도 중단되지 않도록」이라고 쓰고 있다.

### 6. 요건 정의서와의 차이

app1-ai-backend `docs/custom/company6/20260520-ai-interview-requirements.md`(v1의 애스펙트 주도를 전제로 한 요건):

- STEP3은 21분·5개 서브섹션(`:155-170`). 9개 관점(전제·정의 / 근거 / 구조 / 구체화 / 추상화 / **선택지를 묻는다** / **다음 전개** / 의사 / 상상)을 Lv.1~Lv.4로 판정하고, R1~R6으로 심층 질문을 제어(`:466-504`). 「전제를 바꾼다」는 미사용(`:484`).
- 「선택지를 묻는다」의 Lv.4는 「선택지를 넓게 내고, 평가 축으로 비교해 좁힐 수 있다」, 「근거를 묻는다」의 Lv.4는 「여러 이유가 인과로 이어지고, 다른 것과의 비교까지 한다」(`:533-543`).
- 발화 원칙의 권장은 「왜 그렇게 생각했는가?」「다른 선택지는?」「전제를 바꾸면?」(`:628-634`).
- v2(§3~§5)에는 관점별 Lv 판정, R1~R6, 시간 제어(21분·C1~C4)가 없다. 「왜」뿐인 넓은 질문은 a2에서 금지되어 있다(§4.2).

### 7. WIP 개선 PR(app1-ai-backend #2189)

- [#2189](https://github.com/company1/app1-ai-backend/pull/2189) 「[WIP]company6-solution_v2: 수강생 피드백에 기반해 디스커션 품질을 개선」. 작성 2026-09-22, 최종 갱신 2026-09-29, head `feature/company6-solution-v2-discussion-quality`(e0f1d62f), **base는 `main`**. 리뷰 없음. CI(test / Python Style / label / scan)는 성공. 2026-10-03 시점에 `release/20261006`에도 `release/20261027`에도 들어가 있지 않다.
- 본문에 따르면 바탕으로 삼은 것은 「`company1님_AI 케이스&GD` 자료 슬라이드 2」의 수강생 피드백이며, 이번 FB 시트의 #1~#3·#7~#10과 겹친다.
- 폭·깊이에 관계되는 변경(PR의 차이 `origin/main...e0f1d62f`):
  - `embedded_question`의 section config에 `question_functions`(선택지 / 전제 변경 / 다른 관점 / 근거 / 인과 / 구체화 / 정량 / 실행상 / 다음 전개 / 의사), `max_function_uses: 2`, `function_use_limits`(전제 변경 1, 다른 관점 2)를 추가. 사용 횟수는 selector의 `target_issue` 맨 앞의 〔기능명〕으로 세고, 상한에 도달한 기능은 후보에서 뺀다.
  - schema에 `argument_map`(결론·이유·전제·미검증 허점), `weakest_link`, `interviewer_view`를 추가.
  - `close_action_id: a4` / `min_turns_before_close: 1`로 「심층 질문 2회 → 구분 1회」를 코드로 지키게 한다(`runner.py` / `config_resolver.py`).
  - 누적 글자 수 상한 750 → 1200.
  - 5문항 뒤에 결론을 정리하게 하는 `case_conclusion` 섹션을 추가.
  - 면접관 모델(action 선택과 질문 생성)을 `gemini-3.8-flash-genai-oidc`로 바꾸고 모델을 등록. 대질문 사전 생성·요약의 모델과 프롬프트는 바꾸지 않았다(§2·§3의 파일은 차이에 없음).
- PR에 쓰인 검증: AI 지원자와의 대화를 gpt-5로 채점(「케이스 면접다움」 3~4 → 4~5, AI 축으로의 유도 0건). 「프롬프트만으로는 3.8-flash에서도 지켜지지 않았다(대질문 30문항 중 10문항에서 일찍 구분함)」기 때문에 코드로 보장했다. 심층 질문 1턴은 약 6초, 최대 9초 전후로 「운영 timeout(10초)에 가깝다」. 「실기(음성·실제 학생)에서의 확인은 미실시」.

### 8. 다른 company6 설정(참고)

- `company6`(카페)·`-choose`·`-define`·`-structure`는 `case_followup_gap` 1개 섹션이며, `case_deepening_ing` 템플릿과 10개 관점(전제·정의 / 근거 / 다음 전개 / 추상화 / 구체화 / 구조 / 선택지 / 의사 / 상상 / 전제 변경)의 충족도로 관점을 고른다(`app/yaml/sections/case_followup_gap/config.company6.yaml:2`, `app/yaml/prompts/ja/template/case_deepening_ing.yaml:46-86`). 템플릿은 「선택지/의사: 같은 축으로 비교해, 채택할 안과 우선순위를 낮출 안을 정한다」를 포함한다(`:68`).
- 전환 임계값은 `company6`이 `[15, 25, …, 2600, 900, 1200]`(15~25턴·15~20분), `-choose` / `-define` / `-structure`는 `[1, 3, …, 600, 240, 300]`(1~3턴·4~5분)(각 `config.*.yaml:17-18`).
- 4개 모두 요약 설정은 `enableEmbeddedQuestions: false`(app1-frontend `src/configs/applicant-summary/configs/company6-case-interview-{v1,choose,define,structure}.config.ts:11`).

### 9. 2026-06 시점 분석과의 관계

- app1-ai-backend `docs/work/20260604-company6-solution-analysis.md`는 v1(애스펙트 주도)의 운영 전사 4건을 분석해 「AI의 틀(고객 수·객단가·방문 빈도)로 끌어들이기」「같은 관점의 재질문 루프」 등을 들고 있다(`:194-255`). v2(§3~§5)는 이를 받아 응시자의 가설에 올라타는 지시와 action 전환을 넣은 구성(`generate.yaml:8-15`, 정책 `:44-49`).

## 미확인 사항

| # | 내용 | 확인 방법 |
| --- | ------------------------------------------------------------------------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------- |
| U-1 | company6가 FB의 바탕으로 삼은 응시가 어느 job(solution_v2인지 다른 4개 설정인지)이고, 언제 릴리스였는지 | company6 창구 담당에게 응시 일시·URL을 확인. 운영 DB에서 `company_code='company6'`의 `interview_sessions`를 일시로 조회 |
| U-2 | 실제 대화에서 대질문 1문항당 몇 턴 심층 질문했는지, 어느 action(a1~a5)이 선택되었는지, 750자로 중단된 대질문이 있었는지 | 운영의 Cloud Logging에서 `action_flow_selection`과 `_update_status` 로그를 session_id로 조회(gcloud 재인증 필요) |
| U-3 | 사전 생성된 대질문 5문항과 그 바탕이 된 요약(facts / thoughts / emotions)의 실물 | 운영 DB의 `embedded_questions`·`user_applicant_summaries`(`question_group_id='company6-case-interview-solution'`)를 읽기 전용으로 참조 |
| U-4 | 「사고의 폭·깊이」로 company6가 구체적으로 무엇을 기대하는지(예: 선택지를 넓히게 한다, 전제를 바꿔 생각하게 한다, 인과를 몇 단계 파는가) | 완료 조건이 「상담 후 결정」이므로 company6와의 미팅에서 확인 |
| U-5 | [#2189](https://github.com/company1/app1-ai-backend/pull/2189)의 실기(음성)에서의 소요 시간·응답 대기(10초 timeout과의 거리) | dev / stg에 반영해 실기로 응시. PR 작성자에게 검증 상황을 확인 |
| U-6 | flash-lite 이행(2026-08-24) 전후로 심층 질문의 양상이 바뀌었는지 | 이행 전후의 운영 solution_v2 대화 로그를 비교 |

## 참조

- app1-frontend(`origin/release/20261027` 887de7c7f)
  - `src/configs/interview-forms/configs/company6-case-interview-solution.config.ts`
  - `src/configs/applicant-summary/configs/company6-case-interview-*.config.ts`
  - `src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts:136-166`
  - `src/utils/company-custom-helper.ts:500-508`
  - `docs/custom/company6/feedback/20260917_customize-progress-sheet.md`(`origin/main`)
- app1-ai-backend(`origin/release/20261006` c9e350d3)
  - `app/yaml/interviews/custom/config.company6-solution_v2.yaml`
  - `app/yaml/applicant_summary/v1/episode_extraction.yaml`
  - `app/services/applicant_info_service/applicant_analyzer.py`, `main.py`
  - `app/yaml/questions/custom/company6/config.yaml`, `generate.yaml`
  - `app/services/virtual_human_service/embedded_questions_manager/main.py`
  - `app/yaml/prompts/ja/status/embedded_question_start.company6-solution_v2.yaml`
  - `app/yaml/sections/embedded_question/config.company6-solution_v2.yaml`
  - `app/yaml/prompts/ja/status/action_flow/policies/hard/company6-solution_v2.yaml`
  - `app/yaml/prompts/ja/status/action_flow/sub_ing/case/*.action_flow.yaml`
  - `app/yaml/schema/ja/interviewer_action_selection.company6-solution_v2.yaml`
  - `app/services/virtual_human_service/action_flow/runner.py`
  - `app/services/virtual_human_service/interview_context.py:275-330`
  - `app/services/llm_models/gemini_genai_oidc_model.py`
  - `app/services/dialogue_manager.py:380-420`, `:770-880`, `:966-1055`
  - `app/services/evaluating_quality_of_dialogue.py:113-190`, `:306-420`
  - `docs/custom/company6/20260520-ai-interview-requirements.md`
  - `docs/work/20260604-company6-solution-analysis.md`
  - 커밋 243bc0a8(모델 이행)
- app1-ai-backend [#2189](https://github.com/company1/app1-ai-backend/pull/2189)(`origin/feature/company6-solution-v2-discussion-quality` e0f1d62f)
