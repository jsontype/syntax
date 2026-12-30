# 지원자 기본 정보의 지원 자격 밸리데이션 관리 화면 설정화 설계

작성일: 2026-09-10
최종 갱신: 2026-09-10
상태: 구현 중(PR 리뷰 대기)
시각화 버전(화면 이미지): https://claude.ai/code/artifact/<artifact-id>

## 개요

지원자 기본 정보 입력 화면(채용 플로우 `personalInfo` 스텝)에 다음 두 가지 "지원 자격" 밸리데이션을 넣고자 한다.

1. **생년월일** — 18세 미만은 「18세 이상인 분만 지원하실 수 있습니다.」
2. **학력의 재적 상태** — 중퇴는 「지원하시려면 고등학교 졸업 자격이 필요합니다.」

디자인(Figma)은 확정됐고, 지원자 화면의 표시 구현도 끝났다. 이 문서의 대상은
**「이 조건을 관리 화면(app1 / services/web)에서 어떻게 설정하게 할 것인가」와 그 데이터 관리**다.

- 지원자 측 리포지토리: `app1-frontend`
- 관리 화면 리포지토리: `app1`(`services/web`)
- 양쪽은 **같은 DB·같은 Prisma 스키마**(`prisma/schema.prisma`를 각 리포지토리가 보유 / 모델 정의는 일치)

---

## 현황(조사 결과)

### A. 지원자 측 — 규칙은 구현돼 있으나 전체 모집에 하드코딩

`src/components/contents/recruitment-flow/personal-info/mobile/hooks/use-personal-info-form.hook.ts:537-599`

```ts
// ── 밸리데이션(업무 규칙은 이 2개뿐)──
//  1. 생년월일: 18세 이상(연도만으로 판정)
//  2. 학력: 「高等学校」(고등학교)이면서 「中退」(중퇴) → 고등학교 졸업 자격 필요
const BIRTHDAY_CODE = 'birthday';
const HIGH_SCHOOL_LABEL = '高等学校';
const WITHDRAWN_LABEL = '中退';
const ENROLLED_LABEL = '在学中';
const HIGH_SCHOOL_REQUIRED_MESSAGE = '지원하시려면 고등학교 졸업 자격이 필요합니다.';
```

`collectBusinessRuleErrors`(`:569-599`)는 **기업·모집을 가리지 않고 무조건 실행된다**.
지금은 이 스텝을 쓰는 모집이 `company2-ap-v3` 1건뿐이라 드러나지 않았지만,
두 번째 회사가 채용 플로우를 쓰는 순간 "멋대로 18세·고졸 제한이 걸린다".

요건 정의 쪽에서도 이 기본값을 부정하고 있다:
`docs/requirements/20260425_part-time-job-pages/agenda/02_pass-fail-logic.md`
> **기본값**: 규칙이 설정되지 않은 모집은 「전원 통과(강제 종료하지 않음)」를 기본으로 한다. 기존 플로우에 부작용을 내지 않는다.

### B. 기존 버그 — 18세 판정은 현재 발동하지 않는다

| 사실 | 근거 |
|---|---|
| 마스터의 항목 코드는 `birth_day` | `app1/services/web/prisma/seeds/master/csv/user-additional-info-masters.csv:5`<br>`prisma/seeds/{development,production}/data/recruitment-flow.json`(`"code": "birth_day"`)<br>`src/types/entry-movie/additional-answer.ts:60` |
| 서버는 master의 code를 그대로 반환한다 | `src/libs/entry-movie-additional-answer.server.ts:696`(`code: m.code`) |
| hook은 `'birthday'`로 조회한다 | `use-personal-info-form.hook.ts:542, 577` |
| 결과 | `birthdayFieldId === undefined` → 나이 에러는 절대 나오지 않는다 |
| 알아차리지 못한 이유 | 18세 규칙의 유닛 테스트가 0건(fixture는 `birth_day` 사용: `use-personal-info-form.hook.test.ts:164, 705, 1237`). Storybook만 `'birthday'`(`personal-info-mobile.stories.tsx:72`) |

경위: QA #1828의 수정 `3d52d9fb1`이 `BIRTHDAY_FIELD_ID` → `BIRTHDAY_CODE`로 이름을 바꿀 때
값은 `'birthday'`인 채로 남겼다. 설정화에 앞서 단독으로 고쳐야 한다.

### C. 학력 규칙의 사양상 의문

```ts
notGraduated = statusLabel === '中退' || (schoolTypeLabel === '高等学校' && statusLabel === '在学中');
```

- 「중퇴」는 **학교 종류와 무관하게** NG. 학력1=고등학교/졸업, 학력2=대학/중퇴여도
  「지원하시려면 고등학교 졸업 자격이 필요합니다.」가 나온다. 메시지와 판정이 일치하지 않는다.
- 「고등학교이면서 재학 중」은 NG인 반면 「대학이면서 재학 중」은 OK(고졸로 추정).
- 판정은 `optionContent`의 **일본어 문자열 일치**(`:545-547, 590-594`). 마스터 문구를 바꾸면 깨진다.

→ 설정 항목의 단위를 정하기 전에, 비즈니스 측과 「중퇴로 탈락시키는 것은 고등학교만인가, 모든 학력인가」를 확정해야 한다.

### D. 데이터 모델 — 받아 줄 구조는 이미 있다

| 레이어 | 모델 / 테이블 | 스코프 |
|---|---|---|
| 섹션 정의 | `UserAdditionalInfoGroupMaster` / `user_additional_info_group_masters` | 전사 공통 |
| 항목 정의 | `UserAdditionalInfoMaster` / `user_additional_info_masters` | 전사 공통 |
| 선택지 정의 | `UserAdditionalInfoChoiceMaster` / `user_additional_info_choice_masters` | 전사 공통 |
| **모집별 설정** | `JobApplicantAdditionalInfoConfig` / `job_applicant_additional_info_configs`<br>`jobId` × `masterId` → `isEnabled` / `isRequired` / `remarks` | **모집 단위** |
| 답변 | `UserEntryMovieAdditionalAnswerGroup` + `UserEntryMovieAdditionalAnswer` | 지원자 × 모집 |

- 마스터 3종은 `app1/services/web/prisma/seeds/master/csv/`의 CSV seed가 정본
  (`enrollment_status` = 재학 중/졸업/중퇴, `school_type` = 10지선다는 투입 완료)
- 모집별 설정은 seed(`recruitment-flow.json`의 `personalInfo.items[]`)와 관리 화면 양쪽에서 기록된다
- 지원자 측 읽기는 `getPersonalInfoForm(userId, jobId)`가 DB를 직접 읽는다(**Redis 캐시 없음 = 설정 변경은 즉시 반영**)

### E. 관리 화면 — 설정 화면도 이미 있다

`app1/services/web/src/components/features/agenda/recruitment-flow-contents/personal-info-content/personal-info-content.tsx`

- 채용 플로우 편집의 「지원자 정보 입력(개인 정보)」 스텝의 오른쪽 컬럼
- 항목 카드를 **클릭해 선택**하면 파란 테두리 + `Toggle`(필수/임의)이 나온다
- 👁 아이콘으로 표시/비표시(`isEnabled`)
- 저장: `usePersonalInfo` → PUT `/api/companies/{c}/jobs/{j}/job-entry-movie-configs/{configId}`
  의 `additionalInfoConfigs: [{ masterId, isEnabled, isRequired, remarks }]`
  → `syncAdditionalInfoConfigs`(`src/libs/job-entry-movie-configs.server.ts:880-921`)
- 검증: `validateAdditionalInfoConfig`(같은 파일 `:428-450`) / `assertAdditionalInfoMasterIds`(`:923-`)

즉 **새 설정 화면을 만들 필요는 없다. 기존 항목 카드에 설정을 하나 추가하는 것이 순리**다.

### F. 같은 종류의 "컷오프" 선례가 이미 있다(중요)

근무 조건 채팅(`flowStepType='chat'`)은 DB 기반의 실격 메커니즘을 갖고 있다.

| 층 | 실체 |
|---|---|
| 선택지의 실격 플래그 | `EntryMovieQuestionChoice.disqualifies`(`prisma/schema.prisma:1391`)<br>주석: 「true인 선택지는 "실격 선택지". 선택하면 지원 조건을 충족하지 못해 chat에서는 "안내 종료" 분기로 들어간다」 |
| 문항의 NG 메시지 | `EntryMovieQuestion.disqualifyMessage`(같은 파일 `:1367`) |
| 판정 | `use-work-condition-confirm.hook.ts:101-123`(답변에서 매번 도출. 상태를 이중 관리하지 않음) |
| 표시 | `chat-interview-mobile.tsx:147-150`(`disqualifyMessage ?? WORK_CONDITION_DISQUALIFIED_MESSAGE`) |
| 관리 화면 UI | 선택지 액션 셀렉트 「전형 종료(전형 NG 메시지 표시)」<br>`chat-content/chat-question.ts:15`, `isDisqualifyingOption`(같은 파일 `:26`) |

**설계 판단 이력**: `02_pass-fail-logic.md`는 안 A(JSON DSL) / 안 B(TS 함수) / 안 C(임계값 테이블)를 비교해
안 A를 권장했지만, 실제로 출시된 것은 안 C에 가까운 「선택지 플래그 + 메시지」였다.
`src/configs/chat-forms/`·`src/libs/chat-forms/`는 **존재하지 않는다**(DSL은 만들어지지 않았다).
→ 기본 정보 쪽도 DSL을 새로 만들지 않고 이 기존 어휘에 맞추는 것이 조직 면에서도 구현 면에서도 정합적이다.

### G. 또 하나의 연령 게이트(중복·하드코딩)

- `src/configs/ap-interview.ts:10-17`의 `AGE_CONFIRMATION_COMPANY_CODES = ['company2-ap']`
- Top 화면(`/`)에서 「당신은 18세 이상입니까?」 모달 → 「지원하지 않음」을 누르면 `/age-restricted` 막다른 페이지
- `src/components/contents/top/top.tsx:312`, `age-confirmation-gate.tsx`
- **자기 신고**이며, 기본 정보에 입력한 생년월일과는 무관

같은 종류의 기업 코드 하드코딩은 `src/configs/enter-name/validation-rules.config.ts`(지원자 ID 밸리데이션,
약 8개사분)에도 있으며, `docs/work/discussion/2026/20260712-settings-operation-migration-roadmap-design.md`의
**SP2b 「지원자 ID 밸리데이션의 DB화(프리셋 + 라벨 DB 참조)」**에서 DB화 대상으로 이미 인식돼 있다.

---

## 논점(비즈니스 측과 정해야 하는 것)

| # | 논점 | 선택지 | 영향 |
|---|---|---|---|
| 1 | 「중퇴」로 탈락시키는 것은 고등학교만인가, 모든 학력인가 | **(b) 모든 학력으로 결정(2026-09-10)** | 문구와 판정이 일치하지 않는 채로 운영한다 |
| 2 | 나이의 기준일 | (a) 현재 연도 − 출생 연도(현행, 연도만) / (b) 지원일 시점의 만 나이 / (c) 입사 예정일 시점 | (a)는 생일 전의 18세를 오판정한다 |
| 3 | 차단인가 경고인가 | (a) 다음으로 진행 불가(현행 유지) | 미결이지만 현행 답습으로 진행 중 |
| 4 | 채팅 Step5 「학력 확인」과의 중복 | 통합 / 병존 | `02_pass-fail-logic.md` 미결 사항에 명기됨 |
| 5 | 설정 스코프 | 모집 단위 / 기업 단위 | 기존 `JobApplicantAdditionalInfoConfig`는 모집 단위 |
| 6 | 누가 설정하는가 | 기업 사용자 / company1 운영팀만 | 「지원 자격」은 법무 리스크가 있어 검토 필요 |
| 7 | 학력(반복 항목)의 집계 규칙 | (a) 1건이라도 NG면 NG(현행) / (b) 전 건이 NG면 NG | 「고등학교 졸업 → 대학 중퇴」의 취급이 달라진다. 논점 1과 연동 |

---

## 설계안

### 채택안: 규칙을 JSON 1컬럼 + 문구 컬럼(2026-09-10 결정)

```prisma
model JobApplicantAdditionalInfoConfig {
  // ...기존(jobId / masterId / isEnabled / isRequired / remarks)
  /// 지원 조건 규칙. 규칙 종류가 늘어도 컬럼을 늘리지 않는다. null = 제한 없음
  eligibilityRules  Json?   @map("eligibility_rules")
  /// 조건을 충족하지 못할 때의 문구. null = 기본 문구
  disqualifyMessage String? @map("disqualify_message") @db.Text
}
```

JSON의 형태(`jsonb`):

```json
{ "version": 1, "rules": { "minAge": { "value": 18 } } }
{ "version": 1, "rules": { "denyChoices": { "choiceIds": [3] } } }
```

**키 기반 객체(배열이 아님)로 하는 이유**: 한 항목에 같은 규칙 종류가 2개 붙는 일은 없으므로,
배열로 하면 중복과 순서라는 무의미한 자유도가 늘어난다. 키를 쓰면 중복이 구조적으로 생기지 않고,
부분 갱신·참조가 단순해진다.

**`version`을 두는 이유**: JSON 형태 자체를 나중에 바꾸기 위한 탈출구다.
이것이 없으면 "컬럼을 늘리지 않기" 위해 "운영의 JSON을 SQL로 일괄 변환"하게 되어,
마이그레이션 비용이 놓이는 자리만 바뀐 셈이 된다.

**`disqualifyMessage`를 JSON에 넣지 않는 이유**: 문구는 고객 확인·일괄 치환·감사의 대상이 되므로,
SQL로 직접 검색·갱신할 수 있는 독립 컬럼으로 둔다(`EntryMovieQuestion.disqualifyMessage`와 같은 취급).
한 항목에 여러 규칙이 붙어 규칙마다 다른 문구를 내고 싶어질 때만 JSON 쪽으로 옮긴다.
현재는 「1항목 = 1규칙」이므로 불필요.

**컬럼 이름에 대해**: 같은 행에 `eligibility_rules`와 `disqualify_message`가 나란히 있는 것은 얼핏 안 맞아 보이지만 의도한 것이다.
논점 3(차단인가 경고인가)이 미결이라, 장래에 규칙 쪽이 `severity`를 가질 가능성이 있다.
그때 `disqualify_rules`라면 이름이 거짓이 된다. 문구 쪽은 위반 시에 보여 주는 것이라
차단이든 경고든 의미가 달라지지 않으므로 기존 이름을 유지한다.

### 규칙 레지스트리(코드 측)

JSON은 **파라미터를 담는 그릇**일 뿐이며, 무엇이 유효한 규칙인지는 코드가 정한다.

```ts
// src/types/entry-movie/eligibility.ts(최하위 레이어·양쪽 리포지토리에 같은 사본을 둔다)
export type EligibilityRules = {
  minAge?: { value: number };
  denyChoices?: { choiceIds: number[] };
};
export type EligibilityConfig = { version: 1; rules: EligibilityRules };
```

```ts
// src/libs/entry-movie/evaluate-eligibility.ts(순수 함수·FE/BE 공용)
const EVALUATORS = {
  minAge: {
    appliesTo: [PERSONAL_INFO_INPUT_TYPE.DATE],
    evaluate: (p, value) => ageOf(value) < p.value,   // true = 조건을 충족하지 않음
  },
  denyChoices: {
    appliesTo: [PERSONAL_INFO_INPUT_TYPE.SELECT, PERSONAL_INFO_INPUT_TYPE.RADIO],
    evaluate: (p, value) => p.choiceIds.includes(Number(value)),
  },
} as const;
```

`appliesTo`를 레지스트리에 둠으로써 **관리 화면의 표시 분기와 지원자 측 평가가 같은 한 곳에서 도출된다**.
항목 코드(`birth_day` / `enrollment_status`)에 UI를 묶지 않는다.

**새 규칙 종류를 추가할 때 손대는 것**

1. 레지스트리에 1 엔트리(타입·`appliesTo`·평가 함수)
2. 관리 화면에 그 규칙용 입력 부품 1개

마이그레이션 불필요·스키마 동기화 불필요·저장 API의 body 계약도 바꾸지 않는다.
이것이 JSON으로 하는 실익이다. 부수적으로, 기업 코드로 하드코딩하고 있는 지원자 ID 밸리데이션
(`src/configs/enter-name/validation-rules.config.ts`·약 8개사분, 마이그레이션 로드맵의 SP2b)도
`textPattern` 규칙으로 같은 구조에 모을 수 있다.

### 정해 둘 약속: 쓰기는 엄격하게·읽기는 관대하게

| | 책무 |
|---|---|
| **저장 시**(web) | 모르는 규칙 종류·깨진 파라미터·`appliesTo` 밖의 항목에 대한 부여는 **400으로 거부한다**. 부정 데이터를 DB에 넣지 않을 책임은 여기가 진다 |
| **읽기 시**(app1-frontend) | 모르는 규칙 종류는 **조용히 무시**한다. 두 리포지토리는 따로 배포되므로, 관리 화면이 먼저 새 규칙을 저장해도 지원자 화면이 죽어서는 안 된다 |

### 이 안의 열화점(수용한다)

컬럼이라면 `schema.prisma` 복사(`sh/sync-app1-frontend.sh`)로 타입이 기계적으로 맞춰지지만,
**JSON 내용물의 타입은 공유 패키지가 없어 손으로 맞추게** 된다.
`src/types/recruitment-flow/base.ts`와 같은 이중 관리가 하나 늘어난다.

어긋났을 때의 고장 양상은 위의 비대칭 규칙 덕에 "규칙이 무시되는" 데 그치고 크래시는 나지 않지만,
**알아차리기 어려운 고장**이므로, 규칙 종류 목록을 양쪽 리포지토리에서 대조하는 테스트를 둔다.

### 기각한 안

| 안 | 기각 이유 |
|---|---|
| `min_age` / `disqualify_choice_ids`를 전용 컬럼으로 보유 | 규칙 종류가 늘 때마다 마이그레이션 + 두 리포지토리의 스키마 동기화가 필요하다. 동기화 스크립트는 app1-frontend가 main일 것을 요구하므로 릴리스 순서 제약도 늘어난다 |
| 중간 테이블 `JobApplicantAdditionalInfoChoiceConfig` | 위와 같은 문제에 더해 테이블이 늘어난다. 선택지는 한 항목당 최대 10건 정도라 FK 제약의 이득보다 운영 비용이 크다 |
| 규칙 배열 `[{type, ...}]` DSL | 중복·순서라는 무의미한 자유도가 늘어난다. 키 기반 객체로 충분하다 |

---

## 관리 화면 설계(web)

### 배치 위치

새 설정 화면은 만들지 않는다. **채용 플로우 편집 「지원자 정보 입력」 스텝의 기존 항목 카드**에 추가한다.
`services/web/src/components/features/agenda/recruitment-flow-contents/personal-info-content/personal-info-content.tsx`

이 화면은 「지원자 화면의 미리보기 겸 에디터」 구조라서, 카드를 클릭하면 파란 테두리가 생기고
필수 토글이 나온다. 지원자 화면에서는 에러 문구가 해당 칸 바로 아래에 나오므로,
**설정도 같은 칸의 카드에 두는 것이 화면과 1대1로 대응**한다.

### UI 안

```
┌─ 생년월일 ───────────────────── [필수 ●] ─┐  ← 카드 선택 시
│  [   년 ▾][   월 ▾][   일 ▾]              │
│  ─────────────────────────────────────    │
│  지원 조건                                 │
│  [✓] 연령 하한 설정     [ 18 ] 세 이상     │
│  조건을 충족하지 않을 때의 문구            │
│  [ 18세 이상인 분만 지원하실 수…       ]   │
└───────────────────────────────────────────┘

┌─ 재적 상태 ──────────────────── [필수 ●] ─┐
│  ○ 재학 중             [ ] 전형 종료       │
│  ○ 졸업                [ ] 전형 종료       │
│  ○ 중퇴                [✓] 전형 종료       │
│  ─────────────────────────────────────    │
│  조건을 충족하지 않을 때의 문구            │
│  [ 지원하시려면 고등학교 졸업 자격이…   ]  │
└───────────────────────────────────────────┘
```

- 「전형 종료」라는 라벨은 채팅 문항 에디터
  (`chat-content/chat-question.ts:15`의 `CHAT_OPTION_ACTION_OPTIONS`)와 같은 어휘.
- 문구를 입력하지 않으면 기본 문구(코드 측 상수)로 fallback. 채팅의
  `disqualifyMessage ?? WORK_CONDITION_DISQUALIFIED_MESSAGE`와 같은 동작.
- 연령 하한 입력은 날짜 항목(`inputType = 3 DATE`) 카드에만 표시한다.
- 전형 종료 체크는 선택지를 가진 항목(`inputType` 1 SELECT / 2 RADIO) 카드에만 표시한다.
  → 특정 code(`birth_day` / `enrollment_status`)에 UI를 묶지 않는다. **범용으로 작동하게 한다**.

### 권한

채용 플로우 화면은 이미 `isEditable`을 갖고 있고, 열람 전용 역할에서는 모달로 편집을 막고 있다
(`recruitment-flow/page.tsx:34` → `recruitment-flow.tsx:96`, `canEditManagementPage` / `isViewerOnly`).
새 설정도 이 `isEditable`에 매달면 추가 구현은 필요 없다.

「지원 자격」은 법무 리스크가 있으므로, 기업 사용자에게 개방할지
`useFeatureAccessible()`(`?access_code=`의 CS용 게이트)로 닫을지는 **논점 6**이다.

### 저장 경로(기존 그대로)

```
personal-info-content.tsx
  → use-personal-info.hook.ts(buildPersonalInfoConfigPayload)
  → PUT /api/companies/{c}/jobs/{j}/job-entry-movie-configs/{configId}
      body.additionalInfoConfigs[] = { masterId, isEnabled, isRequired, remarks,
                                       minAge, disqualifyChoiceIds, disqualifyMessage }
  → validatePutJobEntryMovieConfigInput → validateAdditionalInfoConfig(libs/job-entry-movie-configs.server.ts:426)
  → syncAdditionalInfoConfigs(같은 파일 :880)→ prisma.jobApplicantAdditionalInfoConfig.upsert
```

`remarks`는 「자유 메모」라는 별도 용도로 확정돼 있으므로(`personal-info-content.tsx:290`의 주석 참조) 전용하지 않는다.

---

## 지원자 측 수정

```
getPersonalInfoForm(src/libs/entry-movie-additional-answer.server.ts:616)
  select에 minAge / disqualifyChoiceIds / disqualifyMessage 추가
  → PersonalInfoFieldItem(src/types/entry-movie/additional-answer.ts:166)에 3개 항목 추가
  → FormField(같은 view-model)로 전달
  → collectBusinessRuleErrors(use-personal-info-form.hook.ts:569)를 config 기반으로 치환
```

치환함으로써 다음 부채도 동시에 해소한다.

- `BIRTHDAY_CODE` / `HIGH_SCHOOL_LABEL` / `WITHDRAWN_LABEL` / `ENROLLED_LABEL` /
  `HIGH_SCHOOL_REQUIRED_MESSAGE` 상수가 모두 불필요해진다
- **선택지의 일본어 문자열 일치(`optionLabelOf(...) === '中退'`)가 choice id 일치로 바뀐다**
  → 마스터 문구를 바꿔도 깨지지 않게 된다
- code 불일치로 인한 미발동(앞의 B)이 구조적으로 일어나지 않게 된다(code로 조회하지 않고 config를 항목에 직접 붙이므로)

**평가 함수는 서버에서도 호출할 수 있는 순수 함수로 분리한다**(예: `src/libs/entry-movie/evaluate-eligibility.ts`).
이번에는 프런트만 호출하지만(= 채팅의 실격 판정과 같은 취급), 나중에 서버 측
(`savePersonalInfoAnswers`)에서 강제하는 일이 몇 줄로 끝나는 형태로 해 둔다.

### 반복 섹션(학력)의 집계

현행은 「인스턴스 하나라도 실격 선택지를 골랐으면 NG」다. **이 집계 규칙은 설정으로 만들지 않고 코드에 고정**한다
(논점 7이 (a)로 확정되는 것이 전제). 설정 항목을 늘려도 운영 측이 이해할 수 없기 때문이다.

---

## PR 목록(release-strategy의 리스크별 분할)

| # | PR | 내용 | 리스크 | 의존 |
|---|---|---|---|---|
| 1 | app1-frontend [#5431](https://github.com/company1/app1-frontend/pull/5431) | DB 스키마(컬럼 2개 추가 + migration) | 낮음 | — |
| 2 | app1-frontend [#5432](https://github.com/company1/app1-frontend/pull/5432) | 타입 + 평가 레지스트리 + 테스트 37건(신규 파일만) | 낮음 | #5431 |
| 3 | app1-frontend [#5435](https://github.com/company1/app1-frontend/pull/5435) | Seed 투입(base는 #5431의 브랜치) | 낮음 | #5431 |
| 4 | app1-frontend [#5433](https://github.com/company1/app1-frontend/pull/5433) | `collectBusinessRuleErrors`를 설정 기반으로 전환·하드코딩 삭제 | **중(QA 후 머지)** | #5432 |
| 5 | app1 [#2476](https://github.com/company1/app1/pull/2476) | 관리 화면 UI | 중 | #5431 머지 + 운영 마이그레이션 |

머지 순서: 1 → 2 → 3 → 4(QA 후) / 5는 1의 마이그레이션 적용 후.

### 리뷰에서 나온 사항과 판단(2026-09-10 결정 완료)

| # | 사항 | 상황 |
|---|---|---|
| R1 | **seed가 관리 화면의 설정을 덮어쓴다** | Cloud Build는 `prisma/`에 변경이 있는 배포에서 반드시 seed를 실행하고(`cloudbuild/web.yaml:339-382`), seed는 `deleteMany` → `createMany`로 personalInfo 설정을 다시 만든다. 관리 화면에서 바꾼 지원 자격이 다음 migration 배포에서 JSON 값으로 되돌아간다. `isEnabled` / `isRequired`는 원래 이렇게 동작하지만, 이번에는 그것이 "관리 화면에서 설정하게 하려고 만든 항목"에까지 미친다. 마이그레이션 로드맵 SP0(seed 폐지)가 풀려는 구조 그 자체다 |
| R2 | **`DEFAULT_DISQUALIFY_MESSAGE`는 구현 시에 넣은 임시 문구** | `'이 내용으로는 지원하실 수 없습니다.'`는 Figma에도 비즈니스 지시에도 없다. 관리 화면에서 규칙만 설정하고 문구를 비우면 지원자에게 이 문구가 나온다. 양쪽 리포지토리에 같은 값의 사본이 있다 |
| R3 | **서버 측 강제는 들어 있지 않다** | `savePersonalInfoAnswers`는 지원 자격을 평가하지 않는다. API를 직접 호출하면 통과한다. Phase 3으로 미룬 설계 그대로이지만, 평가가 순수 함수라 추가는 몇 줄이면 된다 |
| R4 | **열람 전용 역할에서 필수 토글·표시 전환·저장을 누를 수 있다**(이번 PR 밖·기존 동작) | API 측은 `canAccessApiPath`가 PUT을 HR_STAFF 이상으로 제한하므로 403에서 막힌다. 보안상 구멍이 아니라 UX 문제 |

**판단(2026-09-10)**

| # | 결정 | 보충 |
|---|---|---|
| R1 | **당분간 수용한다** | 변경 없음. company2 모집 1건뿐이며, 관리 화면에서 지원 자격을 건드리지 않는 운영으로 한다. 타사로 확산되기 전에 재판단. 항구 대응은 seed 폐지(SP0)와 함께 푼다 |
| R2 | **임시 문구인 채로 진행한다** | `'이 내용으로는 지원하실 수 없습니다.'`. seed가 반드시 문구를 넣으므로 보통은 표시되지 않는다. 관리 화면에서 문구를 비웠을 때만 나오는 보험 |
| R3 | **Phase 3인 채로 미룬다** | 서버 측 강제는 넣지 않는다. 채팅의 실격 판정(FE만)과 취급을 맞춘다 |
| R4 | **별도 대응** | API 측이 403으로 막으므로 보안 문제는 아니다 |

**minAge 18의 운영 투입**: 승인 완료(2026-09-10). dev·운영 모두 seed에 넣는다. 지금까지 `BIRTHDAY_CODE` 불일치로 발동하지 않던 나이 체크가 처음으로 유효해진다.

**논점 1(중퇴의 범위)**: **현상 유지 = 모든 학력에서 중퇴 NG**로 결정. 고졸 자격이 있는 대학 중퇴자도 탈락하므로, 문구 「지원하시려면 고등학교 졸업 자격이 필요합니다.」와 판정은 일치하지 않는 채로 운영한다. 바꾸고 싶어지면 seed의 첫 번째 clause에 `when`을 추가하기만 하면 되고 코드 변경은 필요 없다.

### 리뷰에서 수정한 점

- **web의 읽기가 모르는 규칙이 있으면 설정을 전부 지우고 있었다**(app1#2476). `readEligibilityRules`가 엄격 검증을 유용하고 있어, 모르는 규칙 종류가 하나라도 있으면 설정 전체를 null로 읽고 그대로 저장하면 사라지는 경로가 있었다. 지원자 측과 같은 per-rule 관대함으로 고치고, 더해서 **지원 자격을 편집하지 않은 항목은 2개 필드를 payload에 포함하지 않도록**(`undefined` = 변경하지 않음) 했다
- seed의 나이 메시지를 Figma에 맞춰 마침표 있는 형태로 통일(현행 코드의 문자열은 마침표가 없지만, code 불일치로 표시된 실적이 없으므로 맞출 대상은 코드가 아니라 Figma)
- #5435의 base를 #5431의 브랜치로 향하게 해 머지 순서를 GitHub 쪽에서 강제(`type-check`는 #5431의 컬럼이 없어도 통과하므로 CI로는 지킬 수 없음)

### 구현에서 확정한 설계 판단

- **JSON은 키 기반 객체 + `version`**(배열 DSL은 채택하지 않음). `{ version: 1, rules: { minAge: {...}, denyChoices: {...} } }`
- **`denyChoices`는 `clauses[]`를 가진다**. 현행 하드코딩이 `중퇴 || (고등학교 && 재학 중)`이라는 복합 조건이며, 후자를 표현하려면 1항목에 2조건이 필요하기 때문이다. `clauses[].when`으로 같은 반복 인스턴스 안의 다른 항목을 참조한다.
  → 이로써 **논점 1(중퇴로 탈락시키는 것은 고등학교만인가, 모든 학력인가)은 스키마 변경이 아니라 데이터만의 변경**으로 전환할 수 있다.
- **`minAge`는 연도만으로 판정**(현행 답습). 월일을 입력하지 않았어도 연도를 고른 시점에 경고하기 위해서다. 논점 2가 정해지면 `RULE_EVALUATORS.minAge.isViolated` 함수 하나만 바꾼다.
- **`PersonalInfoFieldItem`의 2개 필드는 임의**로 했다. 필수로 하면 fixture 40곳의 갱신이 리스크 높은 PR의 diff를 뒤덮기 때문이다.
- **반복 항목의 집계 규칙(논점 7)은 설정으로 만들지 않고 코드에 고정**(인스턴스 하나라도 위반하면 그 인스턴스에 에러).

## TODO 관리

### Phase 0: 선행(독립 PR·Phase 1과 병행 가능)

- [ ] **논점 1·7 확정**(중퇴로 탈락시키는 것은 고등학교만인가 / 반복 항목의 집계 규칙) — 비즈니스 측 입력 대기
- [ ] **논점 2 확정**(나이의 기준일)
- [ ] `BIRTHDAY_CODE`를 `'birth_day'`로 수정 + 18세 규칙 유닛 테스트 추가
  - ⚠️ **이것은 실질적인 동작 변경**이다. company2-ap에서 지금까지 나오지 않던 나이 에러가 나오게 된다.
    릴리스 전에 비즈니스 측의 합의를 받을 것
  - 수정만 선행할지, Phase 1의 설정화와 동시에 낼지는 논점 2의 결론에 달림

### Phase 1: 데이터 모델 + 지원자 측의 설정 기반 전환(app1-frontend)

- [x] `prisma/schema.prisma`에 컬럼 2개 추가(`eligibility_rules Json?` / `disqualify_message String?`) + migration 작성(**migration은 app1-frontend 쪽이 정본**)
- [x] `types/entry-movie/eligibility.ts` 신설(`EligibilityConfig` / `EligibilityRules`)
- [x] `getPersonalInfoForm`의 select와 응답 타입에 2개 항목 추가
- [x] `PersonalInfoFieldItem` / `FormField`에 2개 항목 추가
- [x] `libs/entry-movie/evaluate-eligibility.ts`(레지스트리 + 순수 함수)를 신설하고 `collectBusinessRuleErrors`에서 호출
- [x] 모르는 규칙 종류를 무시하는지에 대한 테스트(전방 호환)
- [x] 하드코딩 상수(`BIRTHDAY_CODE` 외 5개) 삭제
- [x] 테스트: 연령 하한 / 실격 선택지 / 미설정 시 아무 일도 일어나지 않는 것 / 반복 항목의 집계
- [ ] seed(`prisma/seeds/{development,production}/data/recruitment-flow.json`의 `personalInfo.items[]`)에
      company2의 현행 값을 투입 → **동작 변화 없이 마이그레이션**
  - `birth_day`: `eligibilityRules: {version:1, rules:{minAge:{value:18}}}`,
    `disqualifyMessage: '18세 이상인 분만 지원하실 수 있습니다.'`
  - `enrollment_status`: `eligibilityRules: {version:1, rules:{denyChoices:{choiceIds:[중퇴의 id]}}}`,
    `disqualifyMessage: '지원하시려면 고등학교 졸업 자격이 필요합니다.'`
  - seed loader(`recruitment-flow-data.ts`의 upsert)의 update 절에도 새 필드를 추가할 것

### Phase 2: 관리 화면(app1 / services/web)

- [ ] `pnpm run db:setup`(`sh/sync-app1-frontend.sh`)으로 schema 동기화
  - ⚠️ 동기화 스크립트는 app1-frontend가 **main 브랜치일 것**을 강제한다(`sync-app1-frontend.sh:15-21`)
  - ⚠️ 현재 web의 schema는 약간 오래됐으므로(`JobApplicantSummaryConfig` 등이 미반영), 동기화 시 diff가 섞인다
- [ ] `validateAdditionalInfoConfig`(`job-entry-movie-configs.server.ts:426`)에 2개 항목의 검증 추가
  - `eligibilityRules`: `{version, rules}` 형태·**모르는 규칙 종류는 400**·규칙별 파라미터 검증
    - `minAge.value`: 양의 정수(상한도 둔다)
    - `denyChoices.choiceIds`: number 배열. **해당 masterId에 속한 choice id인지 실재 체크**
    - `appliesTo` 밖의 항목에 붙이려 하면 400
  - `disqualifyMessage`: 문자열 or null, 최대 길이
- [ ] 레지스트리(web 측 사본)를 신설하고 검증과 UI 표시 분기 양쪽에서 참조
- [ ] `syncAdditionalInfoConfigs`(같은 파일 :880)의 update / create에 2개 항목 추가
- [ ] `buildAdditionalInfoConfigs`(같은 파일 :1240)가 2개 항목을 반환하도록 함
- [ ] 모집 복제(`duplicate/route.ts`)의 deep clone에 2개 항목 포함
- [ ] `EntryMovieAdditionalInfoItem`(`src/types/entry-movie.ts:66`)에 2개 항목 추가
- [ ] 규칙 종류 목록의 양쪽 리포지토리 대조 테스트
- [ ] `use-personal-info.hook.ts`의 `toPersonalInfoItems` / `buildPersonalInfoConfigPayload` 확장
- [ ] `personal-info-content.tsx`의 선택 카드에 지원 조건 UI 추가

### Phase 3: 뒷정리(임의·별도 판단)

- [ ] `AGE_CONFIRMATION_COMPANY_CODES`(Top의 자기 신고 모달)의 취급
      — 생년월일 규칙이 실제로 작동하게 되면 중복된다. 통합할지 병존시킬지(논점 있음:
      모달에는 「폼을 전부 채우기 전에 멈추게 하는」 UX상의 역할이 있다)
- [ ] 서버 측 강제(`savePersonalInfoAnswers`에서 `evaluate-eligibility` 호출)
- [ ] 채팅 Step5 「학력 확인」과의 중복 정리(`02_pass-fail-logic.md` 미결 사항)

---

## 리포지토리 횡단 주의

- **DB는 공통**이다. Prisma 스키마는 app1-frontend가 정본이며, `sh/sync-app1-frontend/copy-files.sh`가
  web에 복사한다. migration / seed는 app1-frontend 쪽에서 실행한다.
- **타입은 공유되지 않는다**. 지원자 기본 정보의 타입은 web이 `src/types/entry-movie.ts`,
  app1-frontend가 `src/types/entry-movie/additional-answer.ts`에 각각 사본을 갖는다.
  2개 항목과 규칙 레지스트리의 타입은 **양쪽**에 둔다(JSON화로 여기가 유일한 수동 동기화 지점이 된다).
- 릴리스 순서: **Phase 1(지원자 측·하위 호환)→ Phase 2(관리 화면)**.
  Phase 1 시점에는 전 컬럼 null = 종래와 같은 동작 → 단독 릴리스 가능.

## 참조

- 지원자 측 폼: `src/components/contents/recruitment-flow/personal-info/mobile/hooks/use-personal-info-form.hook.ts:537-599`
- 지원자 측 데이터 취득: `src/libs/entry-movie-additional-answer.server.ts:616-754`
- 관리 화면: `app1/services/web/src/components/features/agenda/recruitment-flow-contents/personal-info-content/personal-info-content.tsx`
- 관리 화면 서버: `app1/services/web/src/libs/job-entry-movie-configs.server.ts:426, 880, 1240`
- 기존 실격 메커니즘: `prisma/schema.prisma:1367, 1391`(`disqualifyMessage` / `disqualifies`)
- 합격·불합격 로직 요건: `docs/requirements/20260425_part-time-job-pages/agenda/02_pass-fail-logic.md`
- 설정 운영의 마이그레이션 방침: `docs/work/discussion/2026/20260712-settings-operation-migration-roadmap-design.md`(SP2b)
