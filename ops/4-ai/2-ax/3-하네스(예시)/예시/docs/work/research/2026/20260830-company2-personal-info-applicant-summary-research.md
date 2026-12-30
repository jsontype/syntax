# company2AP: personal-info를 시작점으로 한 지원자 요약 조사 기록

작성일: 2026-08-30
최종 갱신: 2026-08-30
상태: 조사 완료(설계·구현은 미착수)

## 개요

company2 QA 과제 중 "계속 대응"으로 남아 있는 2건을, AI 면접 전에 지원자 정보의 요약을 만드는 구조
(`generating-applicant-summary` → `applicant-summary` API)로 풀 수 있는지 조사했다.

- **23행**: AI 면접까지 지원자가 답변한 사항을 면접에서 다시 물어봐 번거롭게 느껴진다
- **32행**: 기본 정보에 입력한 경력 정보(몇 월 입사·몇 월 퇴사)를 바탕으로 질문해 주면 좋겠다

company8(`company8`)은 `/interview-forms/...`(`user_form_responses` 테이블)의 답변을 요약하고 있지만,
company2AP는 `interview-forms`를 쓰지 않고 **`/personal-info`(`user_entry_movie_additional_answers` 테이블)**에
기본 정보·학력·경력을 입력하게 한다. 이 문서는 "그 personal-info 데이터를 요약에 실을 수 있는가"를 확인한 기록.
company8 쪽 상세는 다른 에이전트의 조사 기록을 참조(이 문서에서는 다루지 않음).

### 결론(먼저 제시)

1. **32행에 필요한 데이터는 이미 DB에 있다.** 경력은 `work_history` 반복 그룹에
   `company_name` / `job_title` / `employment_period`(`YYYY/MM-YYYY/MM`) / `employment_status` / `employment_type`이
   1개사당 1개 인스턴스로 들어 있다. 다만 company2AP v3에서는 **모두 선택 항목**(`isRequired: false`).
2. **요약 쪽에 이 데이터를 넘기는 입구가 없다.** `dataSources`는 `formResponses`(= `user_form_responses`)와
   `transcription` 2종류뿐이며, personal-info를 읽는 경로는 FE 타입·OpenAPI·ai-backend의
   어느 레이어에도 존재하지 않는다. ai-backend에는 해당 테이블의 SQLAlchemy 모델조차 없다.
3. **흐름에 삽입하는 것 자체는 기존 구조로 가능하다.** `/generating-applicant-summary/<id>`는 company8이
   이미 `routeUrls`의 1개 스텝으로 쓰고 있는 선례가 있다. 다만 company2AP의 면접 화면
   (`/v2/interview/(mobile/)ap/custom/...`)은 `applicantSummaryId`를 읽지 않으므로,
   요약을 만들어도 면접에 전달되지 않는다.

---

## A. personal-info의 데이터 모델

### A-1. 테이블 관계

```
                 ┌──────────────────────────────────┐
   마스터(전사 공통)│ UserAdditionalInfoGroupMaster    │ code: basic_info / education / work_history
                 │  - isRepeatable, maxCount,       │
                 │    minCount, position            │
                 └───────────────┬──────────────────┘
                                 │ 1:N
                 ┌───────────────▼──────────────────┐
                 │ UserAdditionalInfoMaster         │ code: email / name / employment_period ...
                 │  - inputType(Int), position      │
                 └───────────────┬──────────────────┘
                                 │ 1:N(선택형만)
                 ┌───────────────▼──────────────────┐
                 │ UserAdditionalInfoChoiceMaster   │ optionContent("퇴사" 등), position
                 └──────────────────────────────────┘
                                 ▲
   모집별 활성화     ┌────────────┴─────────────────────┐
                 │ JobApplicantAdditionalInfoConfig │ jobId × master, isEnabled / isRequired / remarks
                 └──────────────────────────────────┘

   지원자의 답변     ┌──────────────────────────────────────────────┐
                 │ UserEntryMovieAdditionalAnswerGroup          │ (userId, jobId, groupMasterId, instanceIndex)
                 │  ※ 비반복 그룹도 instanceIndex=0으로 1행 생성       │  @@unique로 유일
                 └───────────────┬──────────────────────────────┘
                                 │ 1:N
                 ┌───────────────▼──────────────────────────────┐
                 │ UserEntryMovieAdditionalAnswer               │ textValue / selectedChoiceIds(Json)
                 │  (answerGroupId, masterId)가 @@unique        │ deleted로 논리 삭제
                 └──────────────────────────────────────────────┘
```

정의: `prisma/schema.prisma:1145-1238`(마스터·모집 설정), `prisma/schema.prisma:1396-1451`(답변).

보충(확인 완료한 함정):

- `UserEntryMovieAdditionalAnswer`는 `userAdditionalInfoCustomId`(기업 고유 항목)도 갖는 XOR 구조이지만,
  personal-info의 읽기/쓰기는 **`userAdditionalInfoMasterId` 쪽만** 다룬다
  (`src/libs/entry-movie-additional-answer.server.ts:660`의 `where`에 `userAdditionalInfoMasterId: { not: null }`).
- 읽기 쪽 `getPersonalInfoForm`은 "`answerGroup`이 없는 행 = 비반복 master 직접 답변"도 허용하는 분기를 갖지만
  (`src/libs/entry-movie-additional-answer.server.ts:713-721`), **personal-info의 저장 경로는 반드시 group 행을 만든다**
  (`savePersonalInfoAnswers`, 동 `:494-525`). group이 없는 행은 구 "추가 정보 폼"
  (`listUserEntryMovieAdditionalAnswers`)에서 온 것. personal-info의 데이터만 읽는다면
  `answerGroup IS NOT NULL AND answerGroup.deleted = false`로 충분하다.
- `selectedChoiceIds`에 들어가는 것은 **DB의 autoincrement choice id**. CSV seed는 `(masterId, position)`을
  유일 키로 upsert하므로(`app1/services/web/prisma/seeds/master/seed-from-csv.ts:188-198`),
  **id는 환경마다 달라진다**. 값을 사람이 읽을 수 있게 하려면 반드시 `user_additional_info_choice_masters`를 JOIN해야 한다.

### A-2. company2AP v3에서 활성화되어 있는 22개 항목

`prisma/seeds/{development,production}/data/recruitment-flow.json`의 `personalInfo.items`(dev / prod 동일·22건).
`inputType`은 `app1/services/web/prisma/seeds/master/csv/user-additional-info-masters.csv` 기준.

| # | group | code | 표시명 | inputType | 저장 형식 | 필수 |
|---|---|---|---|---|---|---|
| 1 | basic_info | `email` | 메일 주소 | 5 EMAIL | textValue(문자열) | ✅ |
| 2 | basic_info | `name` | 성명 | 0 TEXT | textValue `"성 이름"`(반각 공백 결합) | ✅ |
| 3 | basic_info | `name_kana` | 성명(후리가나) | 0 TEXT | textValue `"세이 메이"` | ✅ |
| 4 | basic_info | `birth_day` | 생년월일 | 3 DATE | textValue `YYYY/MM/DD` | ✅ |
| 5 | basic_info | `gender` | 성별 | 2 RADIO | selectedChoiceIds `[id]` | – |
| 6 | basic_info | `phone_number` | 전화번호 | 6 TEL | textValue | – |
| 7 | basic_info | `postal_code` | 우편번호 | 9 POSTAL_CODE | textValue(**7자리 숫자·하이픈 없음**) | – |
| 8 | basic_info | `prefecture` | 도도부현 | 1 SINGLE_SELECT | selectedChoiceIds `[id]`(47지 선택) | – |
| 9 | basic_info | `city` | 시구정촌 | 0 TEXT | textValue | – |
| 10 | basic_info | `street` | 번지 | 0 TEXT | textValue | – |
| 11 | basic_info | `building` | 건물·호실 번호 | 0 TEXT | textValue | – |
| 12 | education | `school_type` | 학교 종류 | 1 SINGLE_SELECT | selectedChoiceIds `[id]`(10지 선택) | ✅ |
| 13 | education | `school_name` | 학교명 | 0 TEXT | textValue | ✅ |
| 14 | education | `faculty` | 학부·학과 | 0 TEXT | textValue | ✅ |
| 15 | education | `enrollment_period` | 재학 기간 | 4 YEAR_MONTH_RANGE | textValue `YYYY/MM-YYYY/MM` | ✅ |
| 16 | education | `enrollment_status` | 재학 상태 | 2 RADIO | selectedChoiceIds `[id]`(재학 중/졸업/중퇴) | ✅ |
| 17 | work_history | `work_history_existence` | 경력 유무 | 2 RADIO | selectedChoiceIds `[id]`(경력 없음/경력 있음) | – |
| 18 | work_history | `employment_type` | 고용 형태 | 1 SINGLE_SELECT | selectedChoiceIds `[id]`(정규직/계약직/파견직/자영업/파트타임·아르바이트) | – |
| 19 | work_history | `company_name` | 기업명 | 0 TEXT | textValue | – |
| 20 | work_history | `job_title` | 직종명 | 0 TEXT(※후술) | textValue(Select화 이후는 selectedChoiceIds) | – |
| 21 | work_history | `employment_period` | 재직 기간 | 4 YEAR_MONTH_RANGE | textValue `YYYY/MM-YYYY/MM` | – |
| 22 | work_history | `employment_status` | 재직 상태 | 2 RADIO | selectedChoiceIds `[id]`(재직 중/퇴사) | – |

그룹 정의(`user-additional-info-group-masters.csv`):

| code | 표시명 | isRepeatable | minCount | maxCount |
|---|---|---|---|---|
| `basic_info` | 기본 정보 | false | – | – |
| `education` | 학력 | **true** | 1 | 5 |
| `work_history` | 경력 | **true** | – | 5 |

> ⚠️ **`job_title`은 변경 중**. app1 본체(main, 2026-08-30 시점)의 master CSV는 `inputType=0`(텍스트)이지만,
> app1-frontend 쪽에는 "직종명의 Select화에 맞춰 지원자 화면의 텍스트 입력용 표시를 제거한다"(`4ab1ac66b`, 2026-08-29,
> 대응 PR: company1/app1#2392)가 이미 들어가 있고, Storybook 픽스처는 14건의 직종 선택지
> (사무·관리직 / 영업 / 판매 / 접객·이미용·조리·서비스 / 간병·복지 / …)로 갱신되어 있다
> (`src/components/contents/recruitment-flow/personal-info/mobile/personal-info-mobile.stories.tsx:279-306`).
> **설계 시에는 `job_title`이 "선택식(선택지 id)"이 된다는 전제로 다루는 것이 안전**. 같은 픽스처는 `employment_type`도
> 3지 선택(정규직 / 계약직 / 아르바이트·파트타임)으로 그리고 있어 CSV의 5지 선택과 어긋난다 — 이쪽은 미확인(아래 "미확인 사항").

### A-3. 값이 들어가는 방식(`textValue`와 `selectedChoiceIds`의 구분 사용)

읽기(`toRawValue`, `src/libs/entry-movie-additional-answer.server.ts:676-684`)는 **inputType만으로 분기**한다:

```
inputType === 1 (SINGLE_SELECT) || inputType === 2 (RADIO)
    → selectedChoiceIds를 number[]로 만들어 반환(비배열·빈 값은 null)
그 외(0 TEXT / 3 DATE / 4 YEAR_MONTH_RANGE / 5 EMAIL / 6 TEL / 7 TEXTAREA / 9 POSTAL_CODE)
    → textValue를 그대로 반환(null이면 null)
```

복합 값(생년월일·재학 기간·우편번호·성명)은 **FE가 결합/분해한다**(DB는 1개 컬럼 1개 문자열).
결합 규칙은 `use-personal-info-form.hook.ts:395-453`, 분해는 동 `:179-245`:

| kind | 결합(저장) | 예 | 분해(표시) |
|---|---|---|---|
| `name-pair` | `성` + 반각 공백 + `이름` | `"야마다 하나코"` | 첫 번째 반각 공백에서 분할 |
| `date` | `YYYY/MM/DD`(월일 0 채움) | `"1996/04/09"` | `/` 3분할 |
| `year-month-range` | `YYYY/MM` + `-` + `YYYY/MM` | `"2016/04-2019/09"` | 첫 번째 `-`에서 분할 |
| `postal-code` | 숫자 7자리만 | `"0000000"` | 앞 3 / 뒤 4 |
| `select` / `radio` | `[Number(choiceId)]` | `[64]` | 선두 id를 문자열화 |
| `text/email/tel/textarea` | trim된 문자열 | `"○○시 ○○구"` | 그대로 |

구분 문자는 `RANGE_SEPARATOR = '-'`(`src/types/entry-movie/answer.ts:102`). 구 형식(`~` 구분·하이픈 날짜)의
호환은 **없다**(`src/libs/entry-movie/validate-additional-info.ts:124-127`의 주석).

**빈 값은 저장되지 않는다.** `serializeAnswer`가 빈 문자열을 `null`로 떨어뜨리며, 전 항목이 `null`인 인스턴스는
애초에 전송되지 않는다(`isEmptyInstance`, `use-personal-info-form.hook.ts:456-458`).
연월 범위의 한쪽만 입력한 경우는 `null`로 뭉개지기 전에 **형식 에러**로 걸러지므로(동 `:688-693`),
`employment_period`는 "유효한 `YYYY/MM-YYYY/MM`"이거나 "행 자체가 없음" 둘 중 하나만 될 수 있다.

### A-4. 반복 그룹(학력·경력)과 `instanceIndex`

- 1개 인스턴스 = `UserEntryMovieAdditionalAnswerGroup` 1행 = 학력 1건 / 경력 1개사.
  `instanceIndex`는 0부터 시작하는 연번. `@@unique([userId, jobId, groupMasterId, instanceIndex])`.
- **경력만 UI와 데이터 구조가 어긋난다.** 서버는 "경력 유무 게이트 + 상세 5개 항목"을 1개의 반복 그룹으로 반환하지만,
  FE는 "유무 라디오(항상 1개) + '경력 있음'을 선택했을 때만 나오는 반복 상세"로 재구성한다
  (`use-personal-info-form.hook.ts:247-265, 296-344`). 저장 시에는:
  - **경력 있음**: `instanceIndex=0`에 "유무 + 상세 1번째 회사", `instanceIndex>=1`에 "상세만"(`:487-505`)
  - **경력 없음/미답변**: `instanceIndex=0`에 **유무만** 전송한다. 상세 master를 보내지 않음으로써 서버가 기존 상세를 논리 삭제한다(`:506-511`)
  → 즉 `work_history_existence`는 `instanceIndex=0` 인스턴스에만 존재한다.
- 저장은 **group 단위의 전체 치환**. 전송되지 않은 `instanceIndex`의 group 행과, 인스턴스 안에서 보내지 않은 master의
  답변 행은 `deleted=true`가 된다(`entry-movie-additional-answer.server.ts:557-593`). 물리 삭제는 하지 않는다.

### A-5. 저장 경로(지원자가 "다음으로"를 눌렀을 때)

```
PersonalInfoMobile
  └ use-personal-info-form.hook.ts  handleProceed()            :958-984
       ├ submitErrors > 0 → 이동하지 않고 첫 번째 에러 key를 반환
       ├ buildGroups(sections, answers, repeatCounts)          :459-534   ← AnswerValue → 원시 값
       └ PUT /api/companies/{companyCode}/jobs/{jobCode}
              /job-entry-movie-config/user-entry-movie-sessions/{userId}
              /user-entry-movie-additional-answers              （fetchWithCsrf）
            → route.ts:96  savePersonalInfoAnswers(userId, job.id, body)
                 ├ buildSavePlans(검증. NG는 400)
                 └ $transaction: group 행 upsert → answer 행 upsert → 미전송분을 논리 삭제
       └ 성공 후 goToNext()(Route Plan의 /controller/next로. **쿼리는 아무것도 넘기지 않음**)
```

API Route: `src/app/api/companies/[companyCode]/jobs/[jobCode]/job-entry-movie-config/user-entry-movie-sessions/[userId]/user-entry-movie-additional-answers/route.ts:96`。
PUT 본문은 `{ groups: [{ groupMasterId, instances: [{ instanceIndex, responses: [{ masterId, value }] }] }] }`
(타입: `src/types/entry-movie/additional-answer.ts:104-119`).

### A-6. 구체 예(company2AP v3·경력 2개사인 지원자)

DB에 들어가는 행의 이미지(choice id는 환경에 의존하므로 주석으로 실체를 표시):

```jsonc
// user_entry_movie_additional_answer_groups
[
  { "id": 1001, "group": "basic_info",   "instanceIndex": 0 },
  { "id": 1002, "group": "education",    "instanceIndex": 0 },
  { "id": 1003, "group": "work_history", "instanceIndex": 0 },
  { "id": 1004, "group": "work_history", "instanceIndex": 1 }
]

// user_entry_movie_additional_answers(answerGroupId별·master code는 JOIN 후의 표기)
{
  "1001 basic_info#0": {
    "email":        { "textValue": "hanako.yamada@example.com" },
    "name":         { "textValue": "야마다 하나코" },
    "name_kana":    { "textValue": "야마다 하나코" },
    "birth_day":    { "textValue": "1996/04/09" },
    "gender":       { "selectedChoiceIds": [2] },      // 여성
    "phone_number": { "textValue": "01000000000" },
    "postal_code":  { "textValue": "0000000" },
    "prefecture":   { "selectedChoiceIds": [28] },     // ○○현
    "city":         { "textValue": "○○시 ○○구" },
    "street":       { "textValue": "1-2-3" },
    "building":     { "textValue": "○○ 하이츠 201" }
  },
  "1002 education#0": {
    "school_type":       { "selectedChoiceIds": [11] },   // 고등학교
    "school_name":       { "textValue": "○○현립 ○○고등학교" },
    "faculty":           { "textValue": "보통과" },
    "enrollment_period": { "textValue": "2012/04-2015/03" },
    "enrollment_status": { "selectedChoiceIds": [5] }     // 졸업
  },
  "1003 work_history#0": {
    "work_history_existence": { "selectedChoiceIds": [10] },  // 경력 있음(instance0에만 들어감)
    "employment_type":        { "selectedChoiceIds": [25] },  // 파트타임·아르바이트
    "company_name":           { "textValue": "주식회사 ○○스토어 ○○점" },
    "job_title":              { "textValue": "계산·상품 진열" },
    "employment_period":      { "textValue": "2016/04-2019/09" },
    "employment_status":      { "selectedChoiceIds": [7] }    // 퇴사
  },
  "1004 work_history#1": {
    "employment_type":   { "selectedChoiceIds": [22] },       // 계약직
    "company_name":      { "textValue": "△△물류 주식회사" },
    "job_title":         { "textValue": "창고 내 경작업" },
    "employment_period": { "textValue": "2020/02-2023/08" },
    "employment_status": { "selectedChoiceIds": [7] }         // 퇴사
  }
}
```

"경력 없음"을 선택한 경우 `work_history`의 group 행은 `instanceIndex=0` 1행뿐이며, 그 아래는
`work_history_existence` 1건만 있다(기존 상세 행은 `deleted=true`).

### A-7. 32행에 직결되는 항목의 실제 데이터

| code | 실제 데이터의 형태 | LLM에 넘길 때의 주의 |
|---|---|---|
| `employment_period` | `"2016/04-2019/09"`(문자열 1개. 시작 < 종료는 검증 완료) | **선택 항목이므로 미입력이 있을 수 있다**. 연월 단위이고 "일"은 없음 |
| `company_name` | `"주식회사 ○○스토어 ○○점"`(자유 기술) | 표기 흔들림 있음. 같은 회사를 여러 인스턴스에 나눠 쓰는 지원자도 있을 수 있음 |
| `job_title` | 현행은 자유 기술 `"계산·상품 진열"` / Select화 이후는 choice id | 변경 중(A-2의 주석) |
| `employment_type` | choice id(`정규직` / `계약직` / `파견직` / `자영업` / `파트타임·아르바이트`) | 라벨 해석에 JOIN 필수 |
| `employment_status` | choice id(`재직 중` / `퇴사`) | "재직 중"인데 `employment_period`의 종료 연월이 들어 있는 경우가 구조상 있을 수 있음(종료 연월은 현재 연도+5까지 선택 가능). **재직 판정은 `employment_status`를 기준으로 한다** |
| `work_history_existence` | choice id(`경력 없음` / `경력 있음`). `instanceIndex=0`만 | "경력 없음"이면 상세는 1건도 없음 |

---

## B. applicant-summary 쪽의 입구

### B-1. `dataSources`가 받는 종류(= formResponses와 transcription 2가지뿐)

FE 타입 `src/configs/applicant-summary/types.ts:8-26`:

```ts
export interface DataSourceConfig {
  formResponses?: { questionGroupId: string; questionNumbers: number[] };
  transcription?: { source: 'gcs' | 'db' | 'local'; path?: string; tableName?: string; fieldName?: string };
}
```

`ApplicantSummaryConfig`(동 `:40-94`)는 그 밖에 `summaryConfigId` / `displayName` / `description` /
`redirectUrl` / `version` / `enableEmbeddedQuestions` / `forceRegenerate` / `enableExamHistory`를 갖는다.
기존 config는 18개(`src/configs/applicant-summary/configs/`), **모두 `formResponses`를 사용한다**.
`personal-info`를 가리키는 종류는 존재하지 않는다.

### B-2. 요약 생성 API의 입출력

```
FE  use-generate-applicant-summary.hook.ts:135
      POST /api/applicant-summary/applicant-summary   (typescript-axios 생성 클라이언트)
      body: { userId, jobId, questionGroupId, dataSources:{ userFormResponses?, transcription? },
              version?, forceRegenerate?, userFormSessionId? }
      res : { applicantSummaryId, status: 'generated' | 'cached' }

BE  app/api/v1/applicant_summary.py:22-155
      DataSources = { userFormResponses: {questionGroupId, questionNumbers[]} | None,
                      transcription:    {source, path} | None }          ← 이 2개 필드가 전부
      → ApplicantInfoService(version).resolve_summary(...)
           └ _generate_summary_data()            main.py:232-255
                ├ FormResponseDataSource.get_data()  → resume_text
                ├ TranscriptionDataSource.get_data() → dialogue_text
                ├ 둘 다 비어 있으면 ValueError("No content available for summary generation")
                └ ApplicantAnalyzer.generate_applicant_summary(resume=…, dialogue=…)
                     프롬프트: app/yaml/applicant_summary/{version}/episode_extraction.yaml
           └ user_applicant_summaries.summary_data (JSON)에 저장
```

`FormResponseDataSource`는 **`user_form_responses` 테이블 전용**
(`app/services/applicant_info_service/data_sources/form_response_data_source/main.py:75-90`).
`(user_id, job_id, question_group_id, question_number IN (...), deleted=false)`로 조회해
`"- {label}: {value}"` 행으로 정형해 반환한다(동 `:131-165`). `file-upload`일 때만 GCS의 PDF/Excel을 펼친다.

요약이 면접에 도달하는 경로(**이 부분은 범용이며 추가 구현 불필요**):

```
FE: /generating-applicant-summary → 성공 후 query { stt, applicantSummaryId }를 붙여 다음 스테이지로
                                    (use-generate-applicant-summary.hook.ts:165-176)
FE: 면접 화면 page → InterviewScreen → VirtualHumanViewer → useSendDialogueRequest
                                    body.applicantSummaryId（v2: use-get-dialogue-request.hook.ts:128）
BE: app/api/v1/interview_response.py:144 → DialogueManager(user_applicant_summary_id=…)
BE: dialogue_manager.py:980-1002 _initialize_applicant_context()
       → summary_data(JSON)를 문자열화해 self.applicant_info에 담는다
BE: response_runtime.py:222-228 / virtual_human_service/main.py:1311-1316
       → 모든 프롬프트 호출의 input_data에 "applicant_info"가 **항상** 들어간다
```

**중요**: `applicant_info`는 매번 input_data에 실려 있으므로, 프롬프트 YAML의 `input_variables`에
`applicant_info`를 추가하고 `{applicant_info}`를 템플릿에 쓰기만 하면 참조할 수 있다(ai-backend의 코드 변경은 불필요).
`summary_data`가 `{"applicant_summary": {<section>: [...]}}` 형식이면 현재 섹션명의 키로만
자동 슬라이스된다(`interview_context.py:162-189`).

### B-3. personal-info를 넘기는 데 부족한 것

| 레이어 | 현황 | 부족한 것 |
|---|---|---|
| FE 설정 타입 | `DataSourceConfig`는 `formResponses` / `transcription`만 | 예: `personalInfo?: { groupCodes?: string[] }` 같은 종류 |
| FE hook | `dataSources.userFormResponses` / `transcription`만 조립함(hook `:102-122`) | 새 종류를 `DataSources`에 싣는 분기 |
| OpenAPI 타입 | `src/types/typescript-axios`의 `DataSources`는 2개 필드 | 생성원(ai-backend의 Pydantic)을 고친 뒤 재생성 |
| BE 요청 | `DataSources`(`applicant_summary.py:38-46`)는 2개 필드 | 새 필드 추가 |
| BE 데이터 소스 | `FormResponseDataSource` / `TranscriptionDataSource` 2개 구현뿐 | personal-info 읽기 + 정형을 하는 새 data source |
| BE 모델 | `app/models/`에 **`user_entry_movie_additional_answers` / `user_additional_info_*`의 모델이 없음**(`user_form_response.py`는 있음) | SQLAlchemy 모델 4개(group / answer / master / choice_master), 또는 원시 SQL |
| BE 정형 | `_format_form_responses`는 `label`/`value`의 평평한 리스트 전제 | **반복 인스턴스(경력 N개사)를 뭉개지 않는 정형**이 필요. "1번째 회사: 기업명 / 재직 기간 / …"처럼 instance 단위로 묶지 않으면 LLM이 기간과 회사를 뒤섞는다 |
| BE 프롬프트 | `app/yaml/applicant_summary/{version}/episode_extraction.yaml` | company2AP용 version 디렉터리(**없으면 `FileNotFoundError`**. `applicant_analyzer.py:41,137`) |
| 면접 프롬프트 | `company2-ap_v2`의 각 status YAML에 `applicant_info`가 **없음** | `input_variables`에 추가 + 템플릿 본문 수정 |

보충: ai-backend는 frontend와 같은 AlloyDB를 보고 있다(`user_form_responses`를 직접 조회한 실적이 있으며,
`app/core/database.get_db` 경유). 따라서 personal-info 테이블도 같은 DB 세션에서 읽을 수 있다.

대안으로 "새 data source를 만들지 않고 personal-info의 내용을 FE 쪽에서 텍스트화해 `transcription`(`source: 'db'`)에
싣는" 것도 이론상 가능하지만, `TranscriptionDataSource.get_data(user_id, data_sources)`는 GCS 경로를 전제로 한 구현이라
(`transcription_data_source.py`) 그대로는 쓸 수 없다(미확인: `source: 'db'` 분기의 유무).

---

## C. company2AP v3 흐름에의 편입 가능 여부

### C-1. 현재의 `routeUrls`(dev / prod 동일·9행)

`prisma/seeds/{development,production}/data/jobs.json`의 `company2-ap-v3`:

| order | url | flowStep | flowStepType | 스텝 표시 |
|---|---|---|---|---|
| 1 | `/introduction` | 1 | – | 시작하며 |
| 2 | `/movie-seminar/{seminar_access_uid}/1` | 2 | `movieSeminar` | 업무 내용 확인 |
| 3 | `/chat-interview/` | 3 | `chat` | 근무 조건 확인 |
| 4 | `/entry-movie/` | 4 | `form` | 근무 정보 입력 |
| 5 | `/personal-info/` | 5 | `personalInfo` | 기본 정보 입력 |
| 6 | `/interview-setup/enter-name-only/mobile` | 6 | `aiInterview` | AI 면접 |
| 7 | `/interview-setup/camera-check/mobile` | 6 | – | (AI 면접의 내부 스텝) |
| 8 | `/v2/interview/ap/custom/company2-ap_v2` | 6 | – | (위와 같음) |
| 9 | `/interview-results/thank-you/mobile` | 7 | – | 마치며 |

### C-2. `generating-applicant-summary`를 order 5.5에 끼워 넣을 수 있는가 → **구조상 가능**

확인할 수 있었던 사실:

- **선례가 있다**. `company8`의 `routeUrls`에는 `/generating-applicant-summary/company8-resume-interview-v1`이
  order 6으로 들어 있다(`prisma/seeds/development/data/jobs.json:866`, production은 `:1050`).
  `flowStepType`은 붙어 있지 않다(= 스텝 제목에 내지 않는 중간 화면으로 취급된다).
- **middleware 대응 완료**. `'/generating-applicant-summary/(.*)'`는 matcher에 들어 있고(`src/middleware.ts:105`),
  비공개 경로 취급 = 로그인 필요. company2AP는 로그인 완료가 전제이므로 문제없음.
- **Route Plan 대응 완료**. `use-generate-applicant-summary.hook.ts:172`가 `tryRoutePlanNext({ query: { stt, applicantSummaryId } })`
  를 호출하므로, Plan이 있으면 `/controller/next` 경유로 다음 스테이지로 진행하고, `applicantSummaryId`는 쿼리로서 후속 단계에 전파된다
  (`useNavigationWithQuery`가 기존 쿼리를 인계함).
- **URL 동기화의 제약**: `decideUrlSyncAction`은 `routeUrls[].url`의 **경로명만**을 현재 pathname과 비교한다
  (`src/libs/route-plan-url-sync.ts:39-41`). 따라서 `routeUrls`에 등록하는 URL에 **쿼리를 쓰면 안 된다**
  (`?questionGroupId=…`를 쓰면 뒤로 가기 조작 시 plan의 행으로 인식되지 않음). company8도 쿼리 없이 등록하고 있다.

필요해지는 추가 작업(= 단순 삽입만으로는 동작하지 않는 점):

1. **`questionGroupId`의 공급**. `GeneratingApplicantSummary`는 `searchParams.get('questionGroupId') || ''`를 사용한다
   (`generating-applicant-summary.tsx:21`). interview-forms는 스테이지 출구에서
   `tryRoutePlanNext({ query: { questionGroupId } })`를 넘기고 있지만(`interview-forms.tsx:311`),
   **personal-info의 `handleProceed`는 `goToNext()`를 인수 없이 호출한다**(`use-personal-info-form.hook.ts:982`).
   이대로면 `questionGroupId`가 빈 문자열로 API에 날아간다.
   → personal-info 쪽에서 쿼리를 넘길지, 페이지 쪽에서 `summaryConfigId`(경로 파라미터)로 fallback시킬지 판단이 필요하다.
2. **면접 화면이 `applicantSummaryId`를 읽지 않는다**(후술 C-3).
3. `src/configs/applicant-summary/configs/`에 company2AP용 config를 추가하고, `index.ts`의
   `getApplicantSummaryConfig`에서 조회할 수 있게 한다(config를 조회할 수 없으면 화면이 "문제가 발생했습니다"에서 멈춤,
   `generating-applicant-summary.tsx:43-52`).

### C-3. 면접 화면으로의 `applicantSummaryId` 전파가 **끊겨 있다**(company2AP 고유의 누락)

`/v2/interview/ap/custom/...`은 PC판도 모바일판도 `searchParams.applicantSummaryId`를 읽지 않으며, 화면에도 넘기지 않는다:

- PC: `src/app/v2/interview/ap/custom/[company]/[sessionId]/page.tsx:12-49`(읽는 것은 `is_debug` / tts / stt뿐)
- 모바일(실제로 사용되는 쪽. `mobileInterviewRedirect`가 `/v2/interview/ap/custom/*` → `/v2/interview/mobile/ap/custom/*`로
  리다이렉트함, `src/middleware/mobile-interview-redirect.ts:146-152`):
  `src/app/v2/interview/mobile/ap/custom/[company]/[sessionId]/page.tsx:12-49` — 마찬가지로 읽지 않음
- `src/components/contents/interview-screen/v2/mobile-ap/` 아래에는 `applicantSummaryId` 기술이 1건도 없음
- PC의 `ApInterviewScreenV2Client`는 prop 자체는 갖고 있지만(`interview-screen-client.tsx:80`),
  `interview-screen.tsx:108-119`의 `VirtualHumanViewerV2`에는 넘기지 않음

비교: `/interview/custom/[company]/[sessionId]/page.tsx:20,58`과 `/v2/interview/custom/[company]/[sessionId]/page.tsx:18,49`
(company8이 사용하는 경로)는 읽어서 넘기고 있다.

→ **company2에서 요약을 사용하려면 mobile-ap 계열의 page → screen → `VirtualHumanViewerV2` → `useSendDialogueRequest`
배선을 신설해야 한다**(파일 4개 정도). 여기가 가장 놓치기 쉽다.

### C-4. 면접 프롬프트 쪽에 필요한 것(`company2-ap_v2`, 9문항 구성)

`app/yaml/interviews/custom/config.company2-ap_v2.yaml`의 9개 섹션:
❶ `company_motivation` ❷ `work_start_date` ❸ `commute` ❹ `commute_fare_info` ❺ `employment_dual_work`
❻ `work_history` ❼ `final_confirmation` ❽ `hiring_process_info` ❾ `hiring_result_info`.

각 섹션의 프롬프트는 `app/yaml/prompts/ja/status/<section>_<start|ing>.company2-ap_v2.yaml`.
현재 **어느 것도 `input_variables`에 `applicant_info`를 갖고 있지 않다**(예: `work_history_start.company2-ap_v2.yaml:2-6`은
`chat_history` / `input` / `applicant_family_name`뿐).

필요한 변경은 2가지뿐(ai-backend의 코드는 건드리지 않아도 됨, B-2 참조):

1. 대상 섹션 YAML의 `input_variables`에 `applicant_info`를 추가하고, 템플릿 본문에 `{applicant_info}`를 넣는다
2. "applicant_info에 적혀 있는 내용은 다시 묻지 말고 확인에 그친다"는 취지의 지시를 쓴다
   (company8의 `execution_start.company8.yaml`이 "ES 근거 규칙(최우선)"으로 이 패턴을 구현하고 있음)

`summary_data`를 `{"applicant_summary": {"work_history": [...], "commute": [...]}}`처럼 섹션명 키로 만들면,
`get_applicant_info_for_section()`이 자동으로 섹션 단위로 좁혀 준다(`interview_context.py:162-189`).
반대로 섹션명과 일치하지 않는 키로 만들면 전문이 그대로 모든 섹션에 전달된다.

---

## D. 23행·32행의 해결 전망

### D-1. 32행(경력의 날짜를 바탕으로 질문해 주면 좋겠다)

**풀릴 가능성은 높다. 장애물은 데이터가 아니라 배선.**

- 필요한 값(`company_name` / `employment_period` / `employment_status` / `employment_type` / `job_title`)은
  personal-info의 `work_history` 그룹에 1개사당 1개 인스턴스로 갖춰져 있다(A-6).
- 현재의 `work_history_ing.company2-ap_v2.yaml`은 "대화 이력에서 근무처를 적어 내고, 재적 기간이 짧은 순으로 나열해,
  미확인 항목을 하나씩 묻는다"는, **지원자의 구두 신고만을 정보원으로 한 절차**로 되어 있다
  (`app/yaml/prompts/ja/status/work_history_ing.company2-ap_v2.yaml:16-33`). 이것이 "스스로 떠올려 말하기 어렵다"의 직접 원인.
- 요약을 거쳐 `applicant_info`에 경력 목록이 들어가면, `work_history_start`의 질문문을
  "〇〇스토어에 2016년 4월부터 2019년 9월까지 근무하셨다고 되어 있는데…" 같은 **제시형**으로 바꿀 수 있고,
  `work_history_ing`의 "근무처를 적어 낸다" 절차를 "applicant_info의 목록을 사용한다"로 치환할 수 있다.
- 남는 제약:
  - `employment_period`는 **선택 항목**이므로 미입력이 있을 수 있다. 미입력 시에는 기존대로 묻는 분기가 필요.
  - 입도는 **연월**까지(일은 없음). "몇 월 입사·몇 월 퇴사"라는 요망에는 부합한다.
  - **퇴직 이유는 personal-info에 없다**(면접에서만 얻을 수 있음). 32행에서 줄일 수 있는 것은 "기간·회사명·직종"의 재신고이며,
    퇴직 이유 질문은 남는다.

### D-2. 23행(이미 답변한 내용의 재질문) — 중복의 대응 관계

AI 면접 9개 섹션과 그 앞 스텝(③ chat-interview / ④ entry-movie 폼 / ⑤ personal-info)의 대조:

| # | 면접 섹션 | 첫 질문문(`*_start` YAML 기준) | 사전에 취득 완료인가 | 출처 |
|---|---|---|---|---|
| ❶ | `company_motivation` | "지원 동기를 여쭙겠습니다. 당사를 선택하신 계기를…" | ❌ 미취득 | – |
| ❷ | `work_start_date` | "채용될 경우 언제부터 근무가 가능하신가요?" | ❌ 미취득(form에 있는 것은 "(기간 한정인 경우) 언제까지 근무 가능한가"뿐) | – |
| ❸ | `commute` | "점포까지 어떻게 통근하실 예정인지와 편도 소요 시간을 알려…" | ✅ **완전 중복** | entry-movie "통근에 대해" Q3 통근 수단(단일 선택: 도보/자전거/보통 자동차/경자동차/이륜차/원동기 장치 자전거) + Q1 편도 소요 시간(텍스트) |
| ❹ | `commute_fare_info` | 교통비 안내(일방향 설명 섹션) | ⚠️ 내용 중복 | entry-movie "자동차, 오토바이, 원동기 통근이신 분" "대중교통이신 분" "자전거 통근이신 분"의 각 확인 사항(2km 기준·상한 ○○엔·임의 보험 등)을 이미 읽게 하고 "확인했습니다"를 받고 있음 |
| ❺ | `employment_dual_work` | "현재 당사 이외에서 일을 하고 계신가요?" | ⚠️ **부분적으로 도출 가능** | personal-info에 `employment_status = 재직 중`인 경력이 있는지(단, "경력 없음" 선택 시에는 판정 불가) |
| ❻ | `work_history` | "근무처별 재적 기간, 담당했던 일, 퇴직 이유를…" | ✅ **재적 기간·기업명·직종은 중복** / 퇴직 이유만 미취득 | personal-info `work_history` 그룹(32행과 동일) |
| ❼ | `final_confirmation` | 역질문 | ⚠️ 부분 중복 | entry-movie "질문 등" Q1 "응모에 관해 질문 등이 있으시면 기입해 주세요." |
| ❽ | `hiring_process_info` | 필요 서류 안내 | ❌ | – |
| ❾ | `hiring_result_info` | 합격 여부 연락·일정 확인 안내 | ❌ | – |

(entry-movie 폼의 전체 11개 섹션: 고용에 대해 / 통근에 대해 / 자동차, 오토바이, 원동기 통근이신 분 / 대중교통이신 분 /
자전거 통근이신 분 / 근무 시간대에 대해 / 보험에 대해 / 휴일 희망에 대해 / 타 점포 지원에 대해 / 희망 수입액에 대해 / 질문 등.
`prisma/seeds/development/data/recruitment-flow.json`의 `form.sections`)

**판단**: 23행의 주범은 ❸ `commute`와 ❻ `work_history`, 그다음이 ❹ `commute_fare_info`의 재안내.
❸과 ❹의 출처는 **entry-movie(`user_entry_movie_answers` 테이블)이지 personal-info가 아니라는** 점에 주의.
즉 23행을 전부 없애려면 personal-info뿐 아니라 **entry-movie의 답변도 요약에 실어야 한다**.
둘은 테이블이 별개(`user_entry_movie_answers` = `entry_movie_question_id` 단위 / `user_entry_movie_additional_answers` =
master 단위)이므로 data source로는 2개가 필요해진다.

참고: 3개 답변 저장소의 차이

| 테이블 | 무엇의 답변인가 | 키 | ai-backend의 모델 |
|---|---|---|---|
| `user_form_responses` | interview-forms(company8 등) | `questionGroupId` + `questionNumber` + `subQuestionId` | ✅ `app/models/user_form_response.py` |
| `user_entry_movie_answers` | chat-interview / entry-movie 폼 | `entryMovieQuestionId` | ❌ 없음 |
| `user_entry_movie_additional_answers` | personal-info(기본 정보·학력·경력) | answerGroup + `userAdditionalInfoMasterId` | ❌ 없음 |

### D-3. 예상되는 장애물(우선순위순)

1. **면접 화면으로의 `applicantSummaryId` 배선이 없다**(C-3). 이것을 고치지 않으면 요약을 만들어도 의미가 없다.
2. **personal-info를 읽는 data source가 없다**(B-3). ai-backend에 모델 추가 또는 원시 SQL + 선택지 JOIN.
3. **23행을 완전히 없애려면 entry-movie 답변도 필요하다**(D-2). personal-info만으로는 ❸❹가 남는다.
4. **`questionGroupId`의 전달**(C-2-1). personal-info의 `goToNext()`는 인수 없음.
5. **면접 시간이 늘어날 우려**. `generating-applicant-summary`는 "최대 2~3분 정도 걸리는 경우가 있습니다"라고 표시한다
   (`generating-applicant-summary.tsx:88-89`). company2AP의 흐름 전체(약 29분 상정)에 2~3분의 대기를 더하게 된다.
   한편 요약 도입으로 ❸❻의 질문이 단축되므로, 차감 결과는 시산이 필요.
6. **`job_title`의 Select화가 진행 중**(A-2). 정형 로직이 textValue 전제이면 Select화로 깨진다.
   처음부터 "inputType으로 분기해 choice를 JOIN하는" 범용 정형으로 해 두는 것이 안전.

---

## 미확인 사항

사실로 확인하지 못한 점. 억측으로 메우지 않았으므로 설계 시에 개별로 확인할 것.

- **`employment_type`의 선택지가 2계통 보인다**. master CSV는 5지 선택(정규직 / 계약직 / 파견직 / 자영업 / 파트타임·아르바이트)이지만,
  Storybook 픽스처는 3지 선택(정규직 / 계약직 / 아르바이트·파트타임)으로 그리고 있다
  (`personal-info-mobile.stories.tsx:255-267`). 어느 쪽이 최신인지는 미확인.
- **`job_title`의 Select화가 어디까지 진행되었는가**. app1#2392의 master 쪽 변경이 dev/prod에 seed 완료인지는 미확인.
- **`TranscriptionDataSource`의 `source: 'db'` 분기의 구현 유무**. `transcription_data_source.py`를 통독하지 않았다.
- **`resolve_summary()`의 구현 상세**(`user_form_session_id`를 넘기지 않을 때의 캐시 키, `content_hash`의 취급).
  `create_applicant_summary` 쪽(`user/job/question_group` 단위)은 읽었지만 `resolve_summary` 본체는 읽지 않음.
- **`enableExamHistory: true`로 한 경우의 `/api/user-form-sessions/resolve`**가 personal-info를 시작점으로 한 흐름에서
  성립하는가(`questionGroupId`에 연결되는 form session이 없는 상태에서의 동작). 미확인.
- **`user_applicant_summaries`의 유니크 제약**(`user_id, job_id, question_group_id`)과,
  company2AP처럼 "1개 모집 1개 요약"으로 운용했을 때의 재응시 시 동작. 미확인.
- **company2AP v3의 면접이 실제로 어느 화면에서 동작하는가**의 실기기 확인(`mobileInterviewRedirect`는 UA 판정이므로,
  PC에서 접근하면 `/v2/interview/ap/custom/...`(PC판)로 빠진다. 양쪽 배선이 모두 필요한지는 확인 필요).
- **요약 생성 2~3분의 대기를 company2가 허용하는가**(업무 판단. 미확인).

---

## 참조

### app1-frontend

- `prisma/schema.prisma:1145-1238`(마스터·모집 설정), `:1392-1451`(답변 테이블)
- `src/libs/entry-movie-additional-answer.server.ts:465-596`(저장), `:600-754`(취득·`toRawValue`)
- `src/types/entry-movie/additional-answer.ts:104-213`(저장/취득의 타입), `:131-154`(`PERSONAL_INFO_INPUT_TYPE`)
- `src/components/contents/recruitment-flow/personal-info/mobile/hooks/use-personal-info-form.hook.ts:179-245`(분해), `:395-534`(결합·PUT payload), `:934-984`(저장과 `goToNext`)
- `src/libs/entry-movie/validate-additional-info.ts:124-159`(`join*` / `split*`), `src/types/entry-movie/answer.ts:102`(`RANGE_SEPARATOR`)
- `src/configs/applicant-summary/types.ts`, `src/configs/applicant-summary/configs/company8-resume-interview-v1.config.ts`
- `src/components/contents/generating-applicant-summary/generating-applicant-summary.tsx`, `hooks/use-generate-applicant-summary.hook.ts`
- `src/middleware.ts:96-119`(matcher), `src/middleware/mobile-interview-redirect.ts:146-152`
- `src/app/providers/route-plan-provider.tsx:158-186`, `src/components/contents/controller/next/hooks/use-next-controller.hook.ts`, `src/libs/route-plan-url-sync.ts:39-60`
- `src/app/v2/interview/mobile/ap/custom/[company]/[sessionId]/page.tsx`, `src/app/v2/interview/ap/custom/[company]/[sessionId]/page.tsx`
- `prisma/seeds/{development,production}/data/recruitment-flow.json`(`company2-ap` / `company2-ap-v3`), `.../jobs.json`(`routeUrls`)

### app1(web)

- `services/web/prisma/seeds/master/csv/user-additional-info-masters.csv`
- `services/web/prisma/seeds/master/csv/user-additional-info-group-masters.csv`
- `services/web/prisma/seeds/master/csv/user-additional-info-choice-masters.csv`
- `services/web/prisma/seeds/master/seed-from-csv.ts:170-205`

### app1-ai-backend

- `app/api/v1/applicant_summary.py:22-155`
- `app/services/applicant_info_service/main.py:29-255`
- `app/services/applicant_info_service/data_sources/form_response_data_source/main.py:31-165`
- `app/services/applicant_info_service/applicant_analyzer.py:41,137`(프롬프트 YAML 경로)
- `app/services/dialogue_manager.py:980-1002`, `app/services/virtual_human_service/interview_context.py:162-189`, `app/services/virtual_human_service/response_strategy/runtime/response_runtime.py:222-228`
- `app/yaml/interviews/custom/config.company2-ap_v2.yaml`
- `app/yaml/prompts/ja/status/{work_history,commute,work_start_date,employment_dual_work,company_motivation}_{start,ing}.company2-ap_v2.yaml`
- `app/yaml/prompts/ja/status/execution_start.company8.yaml`(`applicant_info` 참조의 구현 예)
