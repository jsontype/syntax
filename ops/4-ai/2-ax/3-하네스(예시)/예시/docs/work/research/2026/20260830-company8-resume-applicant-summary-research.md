# company8(company8) 이력서 심층 질문 AI 면접 — 지원자 요약 구조 조사 기록

작성일: 2026-08-30
최종 갱신: 2026-08-30
상태: 완료(조사만·코드 변경 없음)

## 개요

- **목적**: company8이 사용 중인 "지원자가 사전에 제출한 정보를 분석해 요약으로 만들고, 이를 바탕으로 AI 면접을 진행하는" 구조의 전체상을 확정하고, company2 QA 과제 **23행(지원 시 이미 답한 내용을 AI 면접에서 다시 질문함)** / **32행(경력의 입사·퇴직 월을 바탕으로 질문해 주기를 원함)**에 전용할 수 있는지 판단할 토대로 삼는다.
- **조사 범위**: `app1-frontend`(이 리포지토리) / `app1-ai-backend` / `app1`(`services/web`). 모두 읽기 전용.
- **표기법**: 확정 사실에는 `file:line`을 덧붙인다. 근거를 확인하지 못한 것은 「미확인」이라고 명기한다(§9).
- **관련 기록**: `docs/work/plan/2026/20260827-company15-questionnaire-deepdive.md`(같은 3단 파이프라인을 company15용으로 신규 구축한 실시 기록. 본 조사의 결론과 정합)
- **병행 조사**: company2 `personal-info` 쪽은 다른 에이전트가 `docs/work/research/2026/20260830-company2-personal-info-applicant-summary-research.md`에서 조사 중. 이 문서는 그와 짝이 되는 "company8 쪽" 기록.

---

## 1. 데이터 플로 전체(지원자의 입력 → AI 면접에서의 참조)

```
[지원자]
  │  ?company_code=company8&job_code=company8-...
  ▼
/interview-forms/company8-resume-interview-v1/0        ← 문항 UI(frontend config 구동)
  │   ① 응시(user_form_session)를 해석           POST /api/user-form-sessions/resolve
  │   ② Excel(ES)을 GCS에 업로드                  POST /api/upload-resume-file      → gs://... + sha256
  │   ③ 답변 1건 저장(fileUrl 등의 JSON을 value에) POST /api/user-form-responses     → user_form_responses
  ▼  완료 버튼 → completionUrl(Route Plan이 있으면 /controller/next 경유)
/generating-applicant-summary/company8-resume-interview-v1?questionGroupId=company8-resume-interview-v1
  │   ④ 응시를 다시 해석(같은 userFormSessionId)  POST /api/user-form-sessions/resolve
  │   ⑤ 요약 생성                                POST {ai-backend}/api/applicant_summary/applicant-summary/
  │        ├ user_form_responses에서 답변 취득(question_number IN [0])
  │        ├ field_type='file-upload' → value.fileUrl(gs://)을 GCS에서 DL → openpyxl로 전체 셀 텍스트화
  │        ├ Gemini로 6개 기량 구분에 에피소드 추출(YAML: applicant_summary/company8-v1/episode_extraction.yaml)
  │        └ user_applicant_summaries.summary_data(JSON)에 저장 → applicantSummaryId를 반환
  │   ⑥ enableEmbeddedQuestions=false이므로 건너뜀
  ▼  2초 후 전환(query: stt=1, applicantSummaryId=<id>)
/interview/custom/company8 → /interview/custom/company8/{sessionId}?applicantSummaryId=...
  │   ⑦ 면접 요청에 applicantSummaryId를 동봉        POST {ai-backend}/api/interview_response/
  │        ├ summary_data를 JSON 문자열화해 DialogueManager.applicant_info에 싣는다
  │        ├ 섹션명(policy_planning 등)으로 요약을 슬라이스
  │        └ status 프롬프트 `*.company8.yaml`의 {applicant_info}에 전개
  ▼
[AI 면접관이 ES의 에피소드만 심층 질문한다]
```

### 1.1 단계별 구현 위치

| # | 단계 | frontend / backend | 구현 위치 |
|---|---|---|---|
| ① | 응시 해석 | FE | `src/components/contents/interview-forms/hooks/use-form-manager.hook.ts:75-114`(`config.enableExamHistory===true`일 때만) / API `src/app/api/user-form-sessions/resolve/route.ts:22-101` |
| ② | 파일 업로드 | FE | `src/components/features/interview-forms/file-upload/hooks/use-file-upload.hook.ts:78-167` → `src/app/api/upload-resume-file/route.ts:131-199` |
| ③ | 답변 저장 | FE | `src/components/contents/interview-forms/hooks/use-form-manager.hook.ts:146-205`(POST/PUT을 `useFormResponse` 경유) |
| ④⑤⑥ | 요약 생성 | FE | `src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts:87-191` |
| ⑤ | 분석 본체 | BE | `app/api/v1/applicant_summary.py:104-144` → `app/services/applicant_info_service/main.py:294-350` → `app/services/applicant_info_service/applicant_analyzer.py` |
| ⑦ | 면접 주입 | BE | `app/api/v1/interview_response.py:57-59,144` → `app/services/dialogue_manager.py:980-1002` → `app/services/virtual_human_service/main.py:1242-1278,1315` |

---

## 2. 각 단계의 상세

### 2.1 지원자는 무엇을 어디서 입력하는가

- URL: `/interview-forms/company8-resume-interview-v1/` → `src/app/(entry)/interview-forms/[questionGroupId]/page.tsx:11`이 `/0`으로 리다이렉트. 실체는 `[questionNumber]/page.tsx:19-22`.
- 문항 정의는 **frontend의 TS config뿐**(DB가 아님). `src/configs/interview-forms/configs/company8-resume-interview-v1.config.ts`.
  - 문항은 1페이지 1문항뿐: `subQuestionId: 'resume-upload'` / `component: 'file-upload'` / `.xlsx` `.xls`만·10MB 상한(`:10-29`).
  - `completionUrl: '/generating-applicant-summary/company8-resume-interview-v1'`（`:7`）
  - `enableExamHistory: true`(`:9`)
- config 로드는 `require()`의 동적 해석(`src/configs/interview-forms/index.ts:6-14`). **파일을 두기만 하면 등록된다**(index 편집 불필요). applicant-summary 쪽도 같다(`src/configs/applicant-summary/index.ts:6-14`).
- 완료 시의 전환: `src/components/contents/interview-forms/interview-forms.tsx:298-316`
  - `tryRoutePlanNext({ query: { questionGroupId } })`가 성공하면 Route Plan(`/controller/next`), 실패하면 `pushWithQuery(completionUrl, { questionGroupId })`.
  - **어느 경로든 `?questionGroupId=`가 붙는다**. 이것이 뒤 단계의 필수 입력이 된다(§2.4).

### 2.2 저장 위치(Prisma 스키마)

| 테이블 | Prisma model | 용도 | 정의 |
|---|---|---|---|
| `user_form_sessions` | `UserFormSession` | "응시" 1회분. `enableExamHistory`일 때만 사용 | `prisma/schema.prisma:543-568` |
| `user_form_responses` | `UserFormResponse` | 폼 답변 1건(`responseData`는 Json, `fieldType`에 component명) | `prisma/schema.prisma:570-598` |
| `user_applicant_summaries` | `UserApplicantSummary` | 생성 요약(`summaryData` Json / `analyzedContentHash` / `userFormSessionId`) | `prisma/schema.prisma:628-651` |
| `user_embedded_questions` | `UserEmbeddedQuestion` | embedded questions 경로의 생성 질문문(company8은 미사용) | `prisma/schema.prisma:653-673` |

**파일 업로드 답변의 내용**(`user_form_responses.response_data`):
`{"value": "<JSON 문자열>"}`이며, 그 JSON은 `{fileUrl, fileName, uploadedAt, fileSize, mimeType, sha256}`.
- 타입: `src/components/features/interview-forms/file-upload/hooks/use-file-upload.hook.ts:9-17`
- 생성: `src/app/api/upload-resume-file/route.ts:186-193`(`sha256`은 `:170-171`에서 업로드 직전에 산출)
- 실제 파일의 저장 위치: `resume/jobId={jobId}/questionGroupId={questionGroupId}/user_id={userId}/{uuid}_{filename}`(`:124-129`). `CLOUD_PROVIDER`로 GCS(`gs://`) / S3(`s3://`)를 전환(`:174-183`). **ai-backend가 읽을 수 있는 것은 `gs://`뿐**(`app/services/.../base_entry_sheet_source.py:50-52`).

### 2.3 응시(user_form_session)의 해석

`POST /api/user-form-sessions/resolve`(`src/app/api/user-form-sessions/resolve/route.ts`)

| 상황 | 동작 | 행 |
|---|---|---|
| 최신 응시 있음 & 그 응시의 면접이 완주 전 | 같은 `userFormSessionId`를 반환(계속) | `:45-62` |
| 최신 응시 없음 / 면접이 완주됨(`interview_sessions.finish_type='completed'`) | 새 응시를 생성하고 **직전 응시의 답변을 전건 복사**(프리필용) | `:66-92` |

- 완주 판정은 `interview_sessions → user_applicant_summary → user_form_session` 참조를 따라간다(`:47-54`).
- 이 API는 **폼 화면과 요약 생성 화면 양쪽에서 호출된다**(`use-form-manager.hook.ts:17-34`와 `use-generate-applicant-summary.hook.ts:54-71`에 같은 구현이 중복되어 있음). 같은 `(jobId, questionGroupId)`로 호출하는 한 같은 응시에 도달한다.

### 2.4 generating-applicant-summary 화면

- 라우트: `src/app/(entry)/generating-applicant-summary/[questionGroupId]/page.tsx:13`
  → **경로 세그먼트는 `questionGroupId`라는 이름이지만 실제로 넘기는 것은 `summaryConfigId`**(`<GeneratingApplicantSummary summaryConfigId={questionGroupId} />`).
- 본체: `src/components/contents/generating-applicant-summary/generating-applicant-summary.tsx`
  - `summaryConfigId` → `getApplicantSummaryConfig()`로 config 해석(`:22`)
  - **API에 넘기는 `questionGroupId`는 경로가 아니라 쿼리 `?questionGroupId=`에서 가져온다**(`:21`). 없으면 빈 문자열.
  - `session.user.{id, company_code, job_id}`가 갖춰질 때까지 발동하지 않는다(`:28-41`).
- 생성 로직: `use-generate-applicant-summary.hook.ts:87-191`

| 처리 | 내용 | 행 |
|---|---|---|
| dataSources 조립 | `formResponses` / `transcription`을 config에서 그대로 옮겨 담음 | `:102-122` |
| transcription의 경로 치환 | `${userId}` `${dt}` `${dateStr}` `${sessionId}`를 전개 | `:26-44`, `:114-117` |
| 응시 해석 | `enableExamHistory`일 때만. 실패 = 에러 표시 후 중단 | `:124-133` |
| 요약 생성 API | `createApplicantSummaryApiApplicantSummaryApplicantSummaryPost` | `:135-143` |
| embedded questions | `enableEmbeddedQuestions !== false`일 때만. `version`에 **`company_code`를 넘긴다** | `:148-161` |
| 전환 | 2초 후(`REDIRECT_DELAY_MS=2000`). Route Plan 우선, 없으면 `redirectUrl ?? /interview/custom/${company_code}` | `:46-47,163-176` |
| 이어받는 쿼리 | `stt: '1'`과 `applicantSummaryId` | `:166-170` |

**"경로 = summaryConfigId / 쿼리 = questionGroupId" 분리가 효과를 내는 예**: company15는 `completionUrl: '/generating-applicant-summary/company15-interview-v1'`(`src/configs/interview-forms/configs/company15-questionnaire-v1.config.ts:12`)이고, 쿼리에는 `company15-questionnaire-v1`이 실린다. company8은 둘이 같은 이름이라 알아차리기 어렵지만, **다른 이름으로 할 수 있다**.

### 2.5 ai-backend에서의 분석

실제 URL은 **`POST /api/applicant_summary/applicant-summary/`**(prefix는 언더스코어·route는 하이픈. `app/main.py:216-220` + `app/api/v1/applicant_summary.py:94-103`). 요청은 모두 camelCase(`:22-78`). **인증 없음**(`:104-107`, `app/main.py`의 미들웨어는 CORS뿐).

| 단계 | 내용 | 구현 |
|---|---|---|
| 답변 취득 | `user_form_responses`를 `user_id/job_id/question_group_id/question_number IN (…)/deleted=false`(+응시 ID)로 취득해 `- {label}: {value}` 형태의 행 텍스트로 가공 | `app/services/applicant_info_service/data_sources/form_response_data_source/main.py:58-90,131-165` |
| 파일 전개 | `field_type=='file-upload'`인 행만 `value`를 JSON 파싱해 `fileUrl`을 꺼냄 → 확장자로 분기 | 같은 파일 `:148-187` |
| Excel → 텍스트 | GCS에서 임시 파일로 DL → `openpyxl(data_only=True)`로 **표시 시트의 비어 있지 않은 셀을 `A1: 값` 형식으로 전부 덤프** | `app/utils/excel_loader.py:20-84` / DL은 `base_entry_sheet_source.py:45-89` |
| PDF → 텍스트 | `PyPDF2`로 전 페이지 연결 | `app/utils/pdf_loader.py:12-29` |
| LLM | **모델은 Python 상수로 고정** `gemini-3-flash-preview-genai-oidc`. 구조화 출력은 쓰지 않고 프롬프트로 JSON을 지시 → `json.loads` | `app/services/applicant_info_service/applicant_analyzer.py:38,101-105,352-366` |
| YAML | `app/yaml/applicant_summary/{version}/episode_extraction.yaml`. `version`은 FE가 넘기는 문자열이 그대로 디렉터리명 | 같은 파일 `:40-42,135-140` |
| 저장 | `user_applicant_summaries.summary_data` | `app/services/applicant_info_service/main.py:216-223,257-292` |

**Excel 포맷 고유의 파싱은 전혀 하지 않는다**(좌표 덤프뿐). ES(입사 지원서)의 레이아웃 해석은 company8-v1 프롬프트 쪽의 책임(`app/yaml/applicant_summary/company8-v1/episode_extraction.yaml:35-46`).

**company8-v1의 6개 기량 구분**(`app/yaml/applicant_summary/company8-v1/episode_extraction.yaml:9-15`, 정의문 `:28-33`)

| category key | 기량 구분 |
|---|---|
| `policy_planning` | 기술력을 활용한 방침 입안 |
| `problem_solving` | 기술적 과제의 해결책 수립 |
| `execution` | 방침·해결책의 실천 |
| `relationship` | 관계 구축 |
| `talent_dev` | 디지털 인재 육성 |
| `knowledge_sharing` | 기술 정보 발신·영향력 발휘 |

`summary_data`의 형태(`generate_overview: false`이므로 overview 없음):
```
{"applicant_summary": {"policy_planning": [{"theme": "...", "episode": "...", "source": "entry_sheet"}], ...},
 "generated_at": "…Z"}
```

**캐시 / 재분석**(`app/services/applicant_info_service/main.py:352-487`)

| 경로 | 판정 |
|---|---|
| `userFormSessionId` 없음(legacy) | 기존 행이 있으면 **내용을 보지 않고 재사용**. `forceRegenerate=true`일 때만 재생성(`:370-382`) |
| `userFormSessionId` 있음(company8) | ①완주한 면접이 참조하는 요약은 `forceRegenerate`여도 **동결**(`:389-406`) → ②`forceRegenerate` → ③같은 응시에서 내용 해시가 일치하면 재사용(id 불변) → ④직전 응시와 해시가 일치하면 **LLM을 호출하지 않고 복제**(`:419-434`) → ⑤신규 생성 |

내용 해시는 `(question_number, sub_question_id, token)`의 SHA-256. `file-upload`의 token은 **value 안의 `sha256`**을 쓰므로 파일 교체를 감지할 수 있다(`form_response_data_source/main.py:92-129`).

### 2.6 면접 프롬프트에의 주입(`enableEmbeddedQuestions: false`의 실체)

FE config의 주석 「company8은 면접 프롬프트 쪽에서 ES 정보를 직접 참조한다」의 내용은 다음 3가지의 결합이다.

1. **면접 요청이 summary id를 운반한다**
   FE: `use-get-dialogue-request.hook.ts:126`의 `applicantSummaryId`.
   BE: `app/api/v1/interview_response.py:57-59`에서 받아, `:144`에서 DialogueManager로, `:183-185`에서 `interview_sessions.user_applicant_summary_id`에 저장.
2. **summary_data가 통째로 `applicant_info`가 된다**
   `app/services/dialogue_manager.py:980-1002`가 `summary_data`를 JSON 문자열화해 `self.applicant_info`에 싣는다.
3. **섹션명으로 슬라이스해 `{applicant_info}`에 전개**
   `app/services/virtual_human_service/main.py:1242-1278`(`_get_applicant_info_for_section`)과 `:1315`.
   - 섹션명이 `applicant_summary`의 키에 **있음** → 해당 카테고리만 넘긴다
   - **없음** → 요약 전체를 그대로 넘긴다
   - company8은 섹션명(`app/yaml/interviews/custom/config.company8.yaml:38-61`)과 categories가 완전히 일치하므로 **섹션별 슬라이스**가 된다.
   - 프롬프트 쪽은 `app/yaml/prompts/ja/status/{6구분}_{start,ing}.company8.yaml`(12개)이 `input_variables`에 `applicant_info`를 선언하고, "질문 대상은 applicant_info의 에피소드 중에서만 고른다"고 명기(예: `policy_planning_start.company8.yaml:11,19,39-40,48`).

> **설계상의 급소**: "요약을 전 섹션에서 공유할지 / 섹션별로 나눠 줄지"를 전환하는 스위치는 **플래그가 아니라 categories와 섹션명의 명명 일치**다. company15는 이를 역이용해 "일부러 일치시키지 않는" 방식으로 전 섹션 공유를 실현하고 있다(`app/yaml/applicant_summary/company15-v1/episode_extraction.yaml:7-15`).

### 2.7 `enableEmbeddedQuestions: true`인 경우와의 차이

| | embedded questions 경로 | company8(ES 직접 참조) 경로 |
|---|---|---|
| 사전 API | 요약 생성 + `POST /api/v1/embedded-questions/generate/` | 요약 생성만 |
| 중간 테이블 | `user_embedded_questions`(질문문 텍스트) | 없음 |
| `version`의 의미 | `app/yaml/questions/custom/<version>/`의 디렉터리명(FE는 **company_code**를 넘김) | — |
| 면접에서의 참조 | 섹션명이 `embedded_question`일 때만 DB에서 질문문을 가져와 `{embedded_question_text}`에 넣음(`virtual_human_service/main.py:1511-1528`) | 전 섹션에서 `{applicant_info}`에 자동 주입 |
| 섹션 구성 | `name: embedded_question`을 uid만 다르게 N개 나열(`config.company19.yaml:24-39`) | 기량 구분별 실제 섹션 |
| 질문이 없을 때 | `ValueError`를 raise(면접 중에 실패) | 빈 문자열로 fallback하고 일반 질문 |
| 존재하는 기업 dir | `company6` / `company40` / `company19` / `company64` / `resume-demo-v1` / `company7` / `company1`뿐 | — |

**`company8`의 `app/yaml/questions/custom/` 디렉터리는 존재하지 않으므로**, 만약 `enableEmbeddedQuestions`를 true로 하면 `FileNotFoundError` → 500이 된다. `false`는 이 실태와 정합한다(같은 종류의 사고가 company17 #5083에서 일어난 것이 `docs/work/plan/2026/20260827-company15-questionnaire-deepdive.md`에 기록되어 있음).

---

## 3. 플로에 끼워 넣는 방법(interviewUrl / routeUrls / middleware)

### 3.1 2가지 동선 방식

| 방식 | 구조 | 전환의 주체 |
|---|---|---|
| **legacy(interviewUrl 시작점)** | `jobs.interview_url = /interview-forms/{qgid}/`에 착지 → 각 화면의 `completionUrl`이 다음을 가리키는 체인 | 화면별 config |
| **Route Plan(routeUrls)** | `job_route_urls`의 순서 목록을 sessionStorage에 두고, 각 화면의 출구에서 `/controller/next`로 보냄 | `RoutePlanProvider` |

`tryRoutePlanNext()`가 "Route Plan이 있으면 그것, 없으면 legacy"를 흡수한다(`src/hooks/use-try-route-plan.hook.ts:14-27`). **generating-applicant-summary도 폼 화면도 양쪽에 대응 완료**(`interview-forms.tsx:311` / `use-generate-applicant-summary.hook.ts:172`).

### 3.2 company8은 **양쪽**을 가지고 있음(유일한 실례)

seed상 `/generating-applicant-summary/`를 routeUrls에 가진 모집은 company8뿐(`prisma/seeds/{production,development}/data/jobs.json`).

```
interviewUrl: /interview-forms/company8-resume-interview-v1/
routeUrls:
  1 /interview-setup/enter-name
  2 /interview-setup/browser-check
  3 /interview-setup/camera-check
  4 /interview-setup/select-interviewer
  5 /interview-forms/company8-resume-interview-v1/
  6 /generating-applicant-summary/company8-resume-interview-v1
  7 /interview/custom/company8
```

반면 타사(company40 / company7 / company64 / company1 / company6 / company19 / company17 / company2-ap v1,v2)는 `routeUrls: 0`으로 legacy 체인뿐.

**→ company2AP v3 같은 routeUrls 방식에서도 같은 일을 할 수 있다는 것을 company8 자신이 실증하고 있다.** routeUrls는 DB(`job_route_urls`)의 자유 문자열이며, `web` 쪽에 `generating-applicant-summary`를 아는 코드는 없다(grep 0건). 즉 **스텝 추가는 데이터 변경만으로 된다**.

참고: company2AP v3의 현행 routeUrls(`prisma/seeds/*/data/jobs.json`, 9건·`interviewUrl`은 null)
```
1 /introduction  2 /movie-seminar/{seminar_access_uid}/1  3 /chat-interview/
4 /entry-movie/  5 /personal-info/  6 /interview-setup/enter-name-only/mobile
7 /interview-setup/camera-check/mobile  8 /v2/interview/ap/custom/company2-ap_v2
9 /interview-results/thank-you/mobile
```

### 3.3 쿼리 인계

`useNavigationWithQuery`는 **현재 URL의 쿼리를 전부 다음으로 가져간다**(`src/hooks/use-navigation-with-query.ts:20-43`). `/controller/next`도 `replaceWithQuery`로 이동하므로(`use-next-controller.hook.ts:100-110`), `applicantSummaryId` / `stt` / `questionGroupId`는 Route Plan을 거쳐도 면접 화면까지 도달한다. `goToNext`의 `params.query`는 여기에 추가된다(`route-plan-provider.tsx:158-170`).

면접 라우트의 sessionId 채번도 마찬가지로 쿼리를 유지한다:
`/interview/custom/{company}` → `redirectWithQuery`로 `check-job-state`(entry 계열) 또는 `{sessionId}`로(`src/app/interview/custom/[company]/page.tsx:16-21`) → `CheckJobState`도 `pushWithQuery`로 `{path}/{sessionId}`로 진행한다(`src/components/contents/interview-setup/check-job-state/check-job-state.tsx:40-43`).

### 3.4 middleware

- matcher에 `'/interview-forms/(.*)'`와 `'/generating-applicant-summary/(.*)'`가 들어 있다(`src/middleware.ts:104-105`). 인증 필수(`:62-72`의 public path에 포함되지 않음).
- **mobileInterviewRedirect의 대상 외**(`src/middleware/mobile-interview-redirect.ts:6-19`에 없음) = **이 2개 화면에는 모바일판 라우트가 없다**.
- mobileRedirect는 `job.enableSmartphoneSupport === true`이면 그냥 통과시킨다(`src/middleware/mobile-redirect.ts:68-77`). company8은 `enableSmartphoneSupport: false`이므로 PC 한정 운용.

---

## 4. 설정 항목 레퍼런스(config 횡단 표)

### 4.1 `ApplicantSummaryConfig`의 전체 항목(`src/configs/applicant-summary/types.ts`)

| 항목 | 타입 | 기본값 | 효과 | 행 |
|---|---|---|---|---|
| `summaryConfigId` | string | — | **URL 경로 세그먼트**. `/generating-applicant-summary/{이 값}` | `:44` |
| `displayName` | string | — | 생성 중 화면의 설명문(h1은 고정 문구) | `:49` |
| `description` | string | — | **미사용**(화면 어디에서도 참조하지 않음) | `:54` |
| `dataSources.formResponses` | `{questionGroupId, questionNumbers[]}` | 생략 가능 | `user_form_responses`를 `question_group_id`와 `question_number IN (…)`로 조회 | `:12-15` |
| `dataSources.transcription` | `{source, path?, tableName?, fieldName?}` | 생략 가능 | 구현된 것은 `source:'gcs'` + `path`뿐. `tableName`/`fieldName`(`db`)은 타입만 있고 **미구현** | `:20-25` |
| `redirectUrl` | string | `/interview/custom/${company_code}` | Route Plan이 없을 때의 이동 대상 | `:65` |
| `version` | string | backend 쪽 `'v1'` | `app/yaml/applicant_summary/{version}/`을 선택 | `:72` |
| `enableEmbeddedQuestions` | bool | `true` | false이면 embedded questions 생성을 건너뜀 | `:78` |
| `forceRegenerate` | bool | `false` | 기존 요약을 무시하고 재생성(동결된 것에는 효과 없음) | `:85` |
| `enableExamHistory` | bool | `false` | 응시를 해석해 `userFormSessionId`를 부여 | `:93` |

> `SummaryFieldConfig`(`:31-35`)는 타입 정의만 존재하고 **어느 config에서도 참조되지 않는다**(데드 코드).

### 4.2 전체 18개 config 비교(`src/configs/applicant-summary/configs/`)

| config | dataSource | version | embeddedQ | examHistory | forceRegen | redirect |
|---|---|---|---|---|---|---|
| `company8-resume-interview-v1` | form `company8-resume-interview-v1` [0] | `company8-v1` | false | **true** | – | (기본값) |
| `company15-interview-v1` | form `company15-questionnaire-v1` [1,2] | `company15-v1` | false | **true** | – | `/interview/custom/company15` |
| `company17-interview-v1` | form `company17-questionnaire-v1` [1,2] | `company17-v1` | false | **true** | – | `/interview/custom/company17` |
| `company40-resume-interview-v1` | form 동일 이름 [0] | (기본값 v1) | false | – | – | `/interview/custom/company40` |
| `company7-resume-interview-v1` | form 동일 이름 [0] | (기본값 v1) | (기본값 true) | – | – | `/interview/custom/company7_v2` |
| `company64-engineer` / `-sales` | form 동일 이름 [0] | (기본값 v1) | (기본값 true) | – | – | `/interview/custom/company64_*` |
| `resume-demo-v1` | form 동일 이름 [0] | (기본값 v1) | (기본값 true) | – | – | `/interview/trial-applicant` |
| `company1-resume-interview-v1` | form `company1-questionnaire-v1` [1] | (기본값 v1) | (기본값 true) | – | – | (기본값) |
| `company1-resume-interview-v2` | form `company1-questionnaire-v2` [1] | (기본값 v1) | (기본값 true) | – | – | `/interview/custom/company1_v2` |
| `company1-research-interview-v1` | form `company1-research-v1` [0,1] | (기본값 v1) | (기본값 true) | – | – | `/interview/custom/company1-research` |
| `company19-case-interview-v1` | form 동일 이름 [1,2,3] **+ transcription** | (기본값 v1) | (기본값 true) | – | – | (기본값) |
| `template-sample-interview-v1` | form 동일 이름 [1,2,3] **+ transcription** | (기본값 v1) | (기본값 true) | – | – | (기본값) |
| `company6-case-interview-{v1,choose,define,structure}` | **transcription만** | (기본값 v1) | false | – | **true** | `/interview/custom/company6*` |
| `company6-case-interview-solution` | **transcription만** | (기본값 v1) | **true** | – | **true** | `/v2/interview/custom/company6-solution_v2` |

읽어낼 수 있는 것:
- **입력은 3계통**: 폼 답변 / 면접 전사(GCS) / 둘 다. company8은 폼 답변만.
- **기업별 `version`을 가진 곳은 3개사뿐**(company8 / company15 / company17). 나머지는 범용 `v1`(facts/thoughts/emotions)로 충분하다 = **요약 쪽은 범용 스키마로도 성립한다**.
- `enableExamHistory`를 사용하는 것은 **새로운 3개사뿐**. 오래된 구현은 "1인 1요약"이라 답변 교체를 감지하지 않는다.
- `questionNumbers`는 **페이지 번호**(`config.questions`의 배열 인덱스)이지 문항 인덱스가 아니다. 페이지 0이 intro이면 `[1,2]`가 된다.

### 4.3 backend YAML의 공통/차분(`app/yaml/applicant_summary/`)

각 version 디렉터리의 파일은 **`episode_extraction.yaml` 1개뿐**. 계약 키는 `ApplicantAnalyzer.__init__`(`app/services/applicant_info_service/applicant_analyzer.py:116-121`)이 읽는 것이 전부다.

| | `v1` | `company8-v1` | `company17-v1` | `company15-v1` |
|---|---|---|---|---|
| categories 수 | 3 | **6** | 4 | 2 |
| sources | resume + dialogue | resume만 | resume만 | resume만 |
| source label | resume / dialogue | **`entry_sheet`** | resume | resume |
| `generate_overview` | true | **false** | false | true |
| 섹션명과 일치 | 안 함(전체 주입) | **일치(슬라이스)** | **일치(슬라이스)** | **일부러 불일치(전체 공유)** |

고정되어 있어 YAML로 바꿀 수 없는 것: LLM 모델 / max_tokens / timeout / 재시도 / 에피소드 요소의 형태(`{theme, episode}` + 자동 부여 `source`) / 출력 래퍼.

---

## 5. 새 기업에서 이것을 쓸 때 무엇을 만드는가

### 5.1 최소 구성(폼 답변을 범용 스키마로 요약하기만 하는 경우)

| # | 위치 | 추가물 |
|---|---|---|
| 1 | frontend | `src/configs/interview-forms/configs/<qgid>.config.ts`(문항 UI + `completionUrl`) |
| 2 | frontend | `src/configs/applicant-summary/configs/<summaryConfigId>.config.ts` |
| 3 | DB | `jobs.interview_url = /interview-forms/<qgid>/`(또는 `job_route_urls`에 스텝을 삽입) |

`version`을 생략하면 backend 추가는 **제로**(범용 `v1`의 facts/thoughts/emotions로 추출). 다만 이 경우 면접 프롬프트는 요약 전체를 받는다(섹션별 슬라이스는 동작하지 않음).

### 5.2 company8형(기량 구분별로 슬라이스해 심층 질문)을 풀로 재현하는 경우

`docs/work/plan/2026/20260827-company15-questionnaire-deepdive.md`에 실제로 끝까지 해낸 기록이 있으며, ai-backend 쪽 전수 조사와 일치한다.

**frontend(파일 2개 + DB)**: §5.1과 동일. config는 `require` 로더이므로 index 편집 불필요.

**ai-backend(YAML 다수 + Python 5곳)**

| # | 추가물 | company8의 실제 예 |
|---|---|---|
| 1 | 요약 스키마 | `app/yaml/applicant_summary/company8-v1/episode_extraction.yaml` |
| 2 | 면접 시나리오 config | `app/yaml/interviews/custom/config.company8.yaml` |
| 3 | 섹션 정의 | `app/yaml/sections/{6개 구분+greeting,closing,secret_attendance,unclear_guide}/config.company8.yaml`(10개) |
| 4 | status 프롬프트 | `app/yaml/prompts/ja/status/{6개 구분}_{start,ing}.company8.yaml`(12개. `applicant_info`를 선언할 것) |
| 5 | 클로징 | `app/yaml/prompts/ja/status/custom/closing_company8.yaml` |
| 6 | 평가 관점 | `app/yaml/prompts/ja/aspect/custom/company8/*.yaml`(**dir 이름은 언더스코어**) |
| 7 | 응답 스키마 | `app/yaml/schema/ja/interviewer_response.company8.yaml` |
| 8 | 면접 요약 | `app/yaml/interview_summary/custom/company8/{config,summary}.yaml` |
| 9 | 피드백 | `app/yaml/feedback/company8/`(파일 7개) |
| 10 | TTS 사전(선택) | `app/yaml/tts_dictionary/custom/company8.yaml` |
| 11 | Python | `app/types/interview_sections.py`의 `STATUS_LIST`(`:152-161`) / `END_STATUS_LIST`(`:190-201`) / `INTERVIEW_SECTIONS`(`:749-772`) / 표시명 목록(`:975-981`) |
| 12 | Python | `app/services/interview_summary/main.py:163`의 대응 기업 목록 |

`app/main.py` 변경은 불필요(라우터는 전 기업 공통).

**embedded questions도 쓴다면**: `app/yaml/questions/custom/<company>/{config,generate}.yaml` + 면접 config의 `embedded_question_group_id` + `name: embedded_question` 섹션을 질문 수만큼.

### 5.3 비용 감각

- **요약 생성만**이라면 frontend 파일 2개. 실무상 거의 제로 비용.
- **기량 구분별 심층 질문**까지 만들면 ai-backend에서 **YAML 30개 안팎 + Python 5곳**. company15는 3개 섹션이어도 이 규모였다.

---

## 6. 범용화의 장애물(솔직한 평가)

### 6.1 frontend 쪽

| # | 장애물 | 근거 | 영향 |
|---|---|---|---|
| F1 | **입력원이 `user_form_responses`로 고정** | `DataSourceConfig`는 `formResponses` / `transcription` 2택(`types.ts:8-26`). backend도 같은 2택(`main.py`의 data_sources) | company2 `personal-info`는 `user_entry_movie_additional_answers`에 저장된다(`use-personal-info-form.hook.ts:937-943`, Prisma `schema.prisma:1419-1440`). **현재의 dataSources로는 읽을 수 없다**. 이것이 전용의 가장 큰 벽 |
| F2 | 기업별 config 파일이 필수 | `getApplicantSummaryConfig`가 `require('./configs/${id}.config')`(`index.ts:8`) | 기업 추가 = 배포. DB/관리 화면에서는 설정할 수 없음 |
| F3 | 경로는 `summaryConfigId`, API에 넘기는 `questionGroupId`는 쿼리에서 옴 | `page.tsx:13`과 `generating-applicant-summary.tsx:21` | 직접 링크·새로고침으로 쿼리가 빠지면 `questionGroupId=''`로 실행되어 응시 해석도 답변 취득도 빗나간다(**에러가 나지 않고 빈 요약이 될 수 있다**. 미검증 = §9) |
| F4 | 응시 해석 로직이 2곳에 중복 | `use-form-manager.hook.ts:17-34`와 `use-generate-applicant-summary.hook.ts:54-71` | 한쪽만 고치는 사고 |
| F5 | `enableEmbeddedQuestions`의 기본값이 `true` | `use-generate-applicant-summary.hook.ts:148` | backend에 `questions/custom/<company_code>`가 없는 신규 기업은 **명시적으로 false를 쓰지 않으면 500**. 기본값이 위험한 쪽 |
| F6 | embedded questions의 `version`에 `company_code`를 넘기고 있음 | 동 `:153` | 인수명과 의미가 괴리. `company_code`가 YAML 디렉터리명과 일치한다는 암묵적 계약 |
| F7 | **모바일판 라우트가 없음** | `mobile-interview-redirect.ts:6-19`에 두 화면 모두 없음 | 스마트폰 운용 모집에서는 PC용 레이아웃이 그대로 나온다 |
| F8 | **AP 면접 라우트가 `applicantSummaryId`를 읽지 않음** | `src/app/v2/interview/ap/custom/[company]/[sessionId]/page.tsx`에 해당 행 없음(대비: `src/app/v2/interview/custom/[company]/[sessionId]/page.tsx:18,49`) | company2의 면접 화면은 현재 요약을 받을 수 없다 |
| F9 | **모바일 면접 페이지는 전멸** | `src/app/**/interview/mobile/**/page.tsx` 전체 37개 파일에서 `applicantSummaryId` 출현 0건 | 스마트폰 면접에서 요약 참조는 현재 불가능 |
| F10 | `description` / `SummaryFieldConfig`가 미사용 | `types.ts:31-35,54` | 타입이 실태를 나타내지 않음 |

### 6.2 ai-backend 쪽

| # | 장애물 | 근거 |
|---|---|---|
| B1 | **슬라이스/전체 공유 전환이 "명명의 일치"라는 암묵적 계약** | `virtual_human_service/main.py:1242-1278`. 선언적 플래그는 없고, company15는 주석으로 담보(`company15-v1/episode_extraction.yaml:7-15`) |
| B2 | LLM 출력 키가 categories와 다르면 **아무 말 없이 빈 배열** | `applicant_analyzer.py:240-245`. 경고도 밸리데이션도 없음 |
| B3 | `version` 검증이 없음 | 알 수 없는 version은 `FileNotFoundError` → 500(`app/utils/yaml_loader/main.py:25-29`) |
| B4 | LLM 모델이 Python 상수로 고정 | `applicant_analyzer.py:38`. 다른 기능은 YAML로 지정할 수 있는데 여기만 비대칭 |
| B5 | 구조화 출력을 쓰지 않음 | `:352-366`. JSON이 깨지면 500 |
| B6 | `_get_applicant_info_for_section`이 2곳에 중복 구현 | `virtual_human_service/main.py:1242-1278`과 `interview_context.py:162-190` |
| B7 | 요약 생성 API에 **인증이 없음** | `app/api/v1/applicant_summary.py:104-107`, `app/main.py`는 CORS만. `user_id`/`job_id`는 요청에서 옴 |
| B8 | 파일 종류는 확장자 기반의 2종뿐 | `.xlsx/.xls`와 `.pdf`. docx·이미지는 경고 후 빈 문자열(`form_response_data_source/main.py:167-187`) |
| B9 | `app/types/interview_sections.py`가 전 기업 공유 전역 상수 | 섹션명 충돌 위험(company2가 `previous_job`을 피해 `work_history`를 쓴 경위가 `:175-176`) |

### 6.3 "dataSources 추상화는 어디까지 유효한가"(후속 설계에 대한 시사점)

- **유효한 부분**: `version`에 의한 스키마 교체는 완전히 데이터 구동이며, backend에 기업 맵·enum·if 분기는 **전혀 없다**(`company8-v1`이라는 문자열은 Python 코드상 docstring 외에는 나타나지 않음). **새 스키마 추가는 YAML 파일 1개**. 이 부분은 충분히 범용적이다.
- **유효하지 않은 부분**: `DataSourceConfig`의 **종류 자체가 2개로 고정**(`formResponses` / `transcription`). `transcription`에는 `source: 'db'`와 `tableName`/`fieldName`이 타입만 준비되어 있지만 **backend 구현은 `gcs`뿐**(`transcription_data_source.py:45-50`). 즉 "다른 테이블에서 읽는다"는 확장점은 **타입상으로만 준비되어 있고 구현이 없다**.
- 따라서 company2(`user_entry_movie_additional_answers`)를 재료로 삼으려면 다음 중 하나가 필요하다:
  1. backend에 제3의 data source(예: `additionalAnswers`)를 구현한다 = FE 타입 + BE data_source 클래스 + OpenAPI 재생성
  2. 기존 `formResponses`에 맞춘다(personal-info 답변을 `user_form_responses`에도 쓰기/바꿔 읽는 어댑터)
  3. FE에서 답변 텍스트를 조립해 기존 입구에 흘려 넣는 범용 data source(예: `inlineText`)를 신설한다
  어느 쪽이든 **"dataSources를 1개 늘리는" 설계 판단**이 된다. §7 참조.

---

## 7. company2 QA 23행 / 32행으로의 전용 관점

> personal-info 쪽 상세는 병행 조사 중이므로, 여기서는 **company8 쪽에서 볼 때 확실히 말할 수 있는 것**만 쓴다.

### 7.1 구조의 대응 관계

| | company8 | company2AP v3(현행) |
|---|---|---|
| 사전 입력 화면 | `/interview-forms/{qgid}`(frontend TS config) | `/personal-info/`(web의 추가 정보 마스터 구동) |
| 저장 위치 | `user_form_responses`(`response_data` Json) | `user_entry_movie_additional_answers` + `..._groups`(`text_value` / `selected_choice_ids`, group×instance_index로 반복) |
| 동선 | interviewUrl + routeUrls(둘 다) | routeUrls만(9스텝) |
| 요약 생성 스텝 | routeUrls 6번째에 존재 | **없음** |
| 면접 라우트 | `/interview/custom/company8`(`applicantSummaryId`를 읽음) | `/v2/interview/ap/custom/company2-ap_v2`(**읽지 않음**) |
| 디바이스 | PC(`enableSmartphoneSupport: false`) | 모바일(`/interview-setup/...  /mobile`을 사용) |

### 7.2 전용에 필요한 작업(frontend 쪽에서 본 확정 목록)

1. **routeUrls에 `/generating-applicant-summary/<summaryConfigId>`를 삽입**(데이터 변경만). company8이 routeUrls 방식으로 동작하는 실제 예가 있으므로 이 한 가지는 문제없이 가능.
2. **데이터 소스 추가**(§6.3). `personal-info`의 답변은 `user_form_responses`에 없으므로, 현행 `dataSources.formResponses`로는 **1건도 가져올 수 없다**.
3. **`/v2/interview/ap/custom/[company]/[sessionId]/page.tsx`에 `applicantSummaryId`를 통과시킨다**(기존 v2 비AP판과 같은 형태의 2행 추가에 해당).
4. **모바일 면접 라우트에 `applicantSummaryId`를 통과시킨다**. 현재 mobile 계열 페이지는 모두 미대응(F9). company2가 모바일 면접이므로 여기가 **실질적으로 가장 큰 구현량**이 될 가능성이 있다.
5. **`/generating-applicant-summary/`의 모바일 대응**(F7). 로딩 카드 1장짜리 화면이라 큰 구성은 아니지만, 모바일판 라우트가 없는 것은 사실이다.
6. **ai-backend 쪽**: `company2-ap`용 `applicant_summary/<version>/episode_extraction.yaml`과 기존 AP 면접 섹션의 프롬프트에 `{applicant_info}`를 추가하는 작업. 섹션명과 categories를 일치시키는지에 따라 동작이 달라진다(B1).

### 7.3 23행 / 32행에 대한 효과(평가)

- **23행(응모 시 이미 답변한 내용을 다시 질문하고 있다)**: company8 방식은 바로 이 문제에 대한 답이 된다. 프롬프트에 "질문 대상은 applicant_info의 에피소드 중에서만 고른다", "해당 섹션의 에피소드가 없는 경우에만 범용 질문 후보를 쓴다"고 쓰는 형태(`policy_planning_start.company8.yaml:19,48`)로, **기존 답변을 전제로 한 심층 질문 쪽으로 유도할 수 있다**. 다만 효과가 있는 것은 "요약에 실린 정보"뿐이므로, personal-info의 어느 항목을 요약으로 만들지의 설계가 본체가 된다.
- **32행(경력의 입사·퇴사 월을 바탕으로 질문해 주면 좋겠다)**: company8의 에피소드 추출은 `{theme, episode}`라는 **자유 텍스트 2개 필드로 고정**되어 있어(§4.3) 날짜 같은 구조화 필드를 가질 수 없다. 추출 제약에 "수치·고유명사는 원문 그대로"라고 되어 있으므로(`company8-v1/episode_extraction.yaml:77-84`) episode 본문에 월을 남기는 것은 가능하지만, **"입사/퇴사 월"을 구조로서 면접 로직이 다루는 형태는 되지 않는다**. 32행을 제대로 충족하려면 요약을 거치지 않고 personal-info의 값을 직접 프롬프트에 넣는 별도 경로가 더 자연스러울 가능성이 높다. 이 부분은 후속 설계의 판단 포인트로 명시해 둔다.

---

## 8. 학습 사항(설계 초안 작성에 도움이 되는 포인트)

1. **요약 스키마 추가는 YAML 파일 1개. 기업 맵도 enum도 없다.** 범용화의 병목은 "요약을 만드는 쪽"이 아니라 "면접에서 소비하는 쪽"에 있다.
2. **슬라이스 전환은 명명의 일치라는 암묵적 계약**(B1). 설계 초안에서는 이 부분을 명시 플래그로 만들거나, 적어도 문서화할 가치가 있다.
3. **`summaryConfigId`와 `questionGroupId`는 분리할 수 있다**(company15가 실제 예). 하나의 폼에서 여러 요약 설정을 만들거나, 반대로 여러 폼에서 하나의 요약을 만드는 재조합의 여지가 있다.
4. **`enableExamHistory` + `analyzedContentHash` + 완주 시 동결**이라는 3점 세트로 "교체 후 재응시"가 이미 해결되어 있다(§2.5). company2처럼 여러 번 다시 들어오는 흐름에서는 이 구조를 그대로 쓸 수 있다.
5. **`dataSources`의 확장점은 타입만 있고 구현이 없다**(`transcription.source: 'db'`). 이 부분을 구현하는 것이 가장 짧은 범용화 경로로 보인다.

---

## 9. 미확인으로 남긴 점

| # | 미확인 사항 | 이유 |
|---|---|---|
| U1 | `?questionGroupId=`가 빠진 채 `/generating-applicant-summary/...`에 직접 접근했을 때의 실제 동작 | 코드상으로는 빈 문자열로 API를 호출해 응시 해석도 답변 취득도 빗나갈 것이지만, 실제로 500이 되는지 빈 요약으로 통과하는지는 미실행. `app/services/applicant_info_service/main.py:250-251`의 `ValueError`에 빠질 가능성이 높음(추측) |
| U2 | `/generating-applicant-summary/`를 모바일 실기기에서 열었을 때의 모습 | 라우트는 존재하고 middleware도 통과시키지만 실기기 확인은 하지 않음 |
| U3 | 큰 Excel을 올렸을 때의 상한 초과 동작 | `openpyxl`의 전체 셀 덤프에 입력 측 트림이 없어 `max_tokens=8192` / timeout 60s를 초과할 가능성. 실측 없음 |
| U4 | company2 `personal-info`의 문항 마스터 구조·답변 취득 API의 상세 | 병행 조사 담당(본 태스크의 범위 밖) |
| U5 | `jobs`의 DB 실데이터(seed와 운영 DB의 차분) | seed 파일만 확인. company15 / company17은 seed에 없고 SQL 등록으로 운용(`docs/work/plan/2026/20260827-company15-questionnaire-deepdive.md` Phase 3) |
| U6 | web 쪽에서 요약을 열람하는 동선의 상세 | `services/web/src/app/api/companies/[companyCode]/jobs/[jobCode]/interview-sessions/[sessionId]/user-applicant-summary/`가 존재한다는 것만 확인 |

---

## 10. 주요 참조 파일

**frontend（`/Users/dev1/work/app1-frontend-worktrees/applicant-summary-design/`）**

- `src/configs/applicant-summary/{types.ts,index.ts,configs/*.config.ts}`
- `src/configs/interview-forms/{types.ts,index.ts,configs/*.config.ts}`
- `src/app/(entry)/interview-forms/[questionGroupId]/[questionNumber]/page.tsx`
- `src/app/(entry)/generating-applicant-summary/[questionGroupId]/page.tsx`
- `src/components/contents/interview-forms/{interview-forms.tsx,hooks/use-form-manager.hook.ts}`
- `src/components/contents/generating-applicant-summary/{generating-applicant-summary.tsx,hooks/use-generate-applicant-summary.hook.ts}`
- `src/components/features/interview-forms/file-upload/hooks/use-file-upload.hook.ts`
- `src/app/api/{upload-resume-file,user-form-sessions/resolve}/route.ts`
- `src/middleware.ts` / `src/middleware/{mobile-redirect,mobile-interview-redirect}.ts`
- `src/hooks/{use-navigation-with-query.ts,use-try-route-plan.hook.ts}` / `src/app/providers/route-plan-provider.tsx` / `src/components/contents/controller/next/hooks/use-next-controller.hook.ts`
- `prisma/schema.prisma:543-673`, `prisma/seeds/{production,development}/data/jobs.json`

**ai-backend（`/Users/dev1/work/app1-ai-backend/`）**

- `app/api/v1/{applicant_summary.py,embedded_questions.py,interview_response.py}` / `app/main.py:216-230`
- `app/services/applicant_info_service/{main.py,applicant_analyzer.py,data_sources/**}`
- `app/utils/{excel_loader.py,pdf_loader.py,gcs_utils.py}`
- `app/yaml/applicant_summary/{v1,company8-v1,company17-v1,company15-v1}/episode_extraction.yaml`
- `app/yaml/interviews/custom/config.company8.yaml` / `app/yaml/prompts/ja/status/*.company8.yaml`
- `app/services/virtual_human_service/{main.py:1242-1278,1315,1511-1528,interview_context.py:162-190}`
- `app/types/interview_sections.py` / `app/services/interview_summary/main.py:163`
- `docs/custom/company8/20260331-entry_sheet_integration.md`(본 기능의 설계서)
- `tests/app/services/test_applicant_info_service.py`(캐시/동결/복제의 기대 동작)

**사내 기록**

- `docs/work/plan/2026/20260827-company15-questionnaire-deepdive.md`(동일한 형태를 신규 구축한 실시 기록)
