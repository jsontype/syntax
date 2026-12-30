# 채용 플로우의 스텝 정의를 routeUrls에 통합한다(FlowStep 개념 내장)

- 작성일: 2026-06-17
- 대상 브랜치: feature/company2-ap-mobile-ui
- 관련: `src/libs/company2-ap-entry.ts`의 `company2_AP_ENTRY_STEPS` / PR #4282(`/transaction/` 중복 과제)

## 배경·목적

연결 화면(`TransactionStepper` / `FlowStepList`)이 표시하는 채용 플로우 5개 스텝은 현재
`company2_AP_ENTRY_STEPS`(코드 내 하드코딩)이다. 이를 DB 기반으로 만들고 싶다.

- 기존 전환 제어인 `routeUrls`(`job_route_urls`)와 **별도 계통으로 DB화하면 표시 순서와 전환 순서가 이중 관리**가 된다
  (코드에서도 "표시 순서 ≠ 전환 순서"를 이미 경고하고 있다).
- 그래서 **routeUrls에 FlowStep(스텝 = 그룹) 개념을 넣어 단일 소스화**한다. 별도 테이블은 만들지 않는다.

## 방침

- `job_route_urls`(MySQL/PostgreSQL 양쪽 schema)에 표시 메타용 컬럼을 추가.
- 각 라우트 행에 "어느 스텝에 속하는지"를 `flowStep`(번호)으로 갖게 한다.
- 1개 스텝이 여러 라우트에 걸치는 경우(AI 면접 = `enter-name` + `interview`)는 같은 `flowStep`으로 표현.
- `/transaction/`(연결 화면)은 **다음에 안내할 스텝의 `flowStep`을 가진다**(전환 전용이지만 번호는 붙는다).

### 추가 컬럼

```prisma
  flowStep        Int?    @map("flow_step")                       // 소속 스텝 번호(1..5). 그룹 키. null=어느 스텝에도 속하지 않음(종료 화면 등)
  flowStepType    String? @map("flow_step_type") @db.VarChar(50)  // 스텝 종류(FLOW_STEP_TYPE). 대표 행만. web 연동용 임의 메타
  stepTitle       String? @map("step_title") @db.VarChar(191)     // 대표 행만. 그룹 안에서 이 값을 가진 행이 표시 원본
  stepDescription String? @map("step_description") @db.Text       // PC 스테퍼용(= RecruitmentFlowStep.description)
  durationLabel   String? @map("duration_label") @db.VarChar(50)
  stepDetail      String? @map("step_detail") @db.Text            // 모바일 채팅용(= RecruitmentFlowStep.detail)
```

### 그룹핑 / 문구 보유 규칙

- **`flowStep`(번호)이 그룹 키**. 같은 `flowStep`을 가진 행이 1개 스텝을 구성한다. 표시 번호 = `flowStep` 값.
- **`/transaction/`(연결 화면)은 "다음에 안내할 스텝"의 번호를 가진다**. 예: order1의 `/transaction/`은 step1의 도입이므로 `flowStep:1`, order3은 step2의 도입이므로 `flowStep:2`.
- 1개 스텝이 여러 라우트에 걸치는 경우(AI 면접 = `enter-name` + `interview`)도 같은 `flowStep`을 공유.
- **표시 문구(title 등)는 그룹 안에서 `stepTitle`을 가진 대표 행(= 기능 URL 쪽) 하나만 가진다**. `/transaction/` 쪽은 번호만 갖는다. 중복시키지 않는다. `isFlowStep` 플래그는 두지 않는다(번호로 대체).
- **목록** = `flowStep`으로 그룹핑 → 대표 행의 문구 → 오름차순 → `RecruitmentFlowStep[]`.
- **현재 스텝** = 지금 있는 행의 `flowStep`. **`/transaction/`도 번호를 가지므로 URL이 중복되어도 현재 스텝이 유일하게 정해진다(#4282의 현재 위치 문제가 해소)**.
- `stepDescription`에는 소요 시간을 넣지 않는다(`durationLabel`로 분리 완료. 예: × 「동영상 시청(약 5분)」 → ○ 「동영상 시청」).

## company2-ap의 after(companyCode: company2-ap)

```jsonc
"routeUrls": [
  { "order": 1,  "url": "/transaction/", "flowStep": 1 },                              // step1의 도입(연결)
  { "order": 2,  "url": "/movie-seminar/{seminar_access_uid}/1", "flowStep": 1,
    "flowStepType": "movieSeminar",
    "stepTitle": "업무 내용 확인",
    "stepDescription": "업무 내용을 소개하는 동영상 시청",
    "durationLabel": "약 5분",
    "stepDetail": "동영상을 시청해 주십시오." },
  { "order": 3,  "url": "/transaction/", "flowStep": 2 },                              // step2의 도입
  { "order": 4,  "url": "/chat-interview/", "flowStep": 2,
    "flowStepType": "chat",
    "stepTitle": "근무 조건 확인",
    "stepDescription": "근무 조건 확인",
    "durationLabel": "약 5분",
    "stepDetail": "시프트와 휴일 등 근무 조건을 여쭙습니다. ※희망 조건과 맞지 않는 경우에는 이 단계에서 전형을 종료할 수 있습니다. 미리 양해해 주십시오." },
  { "order": 5,  "url": "/transaction/", "flowStep": 3 },                              // step3의 도입
  { "order": 6,  "url": "/entry-movie/", "flowStep": 3,
    "flowStepType": "form",                                                            // ※ /entry-movie ↔ 근무 정보 입력의 type은 확인 필요
    "stepTitle": "근무 정보 입력",
    "stepDescription": "통근 수단과 근무 시간대 입력",
    "durationLabel": "약 5분",
    "stepDetail": "통근 수단과 근무 시간대를 여쭙습니다." },
  { "order": 7,  "url": "/transaction/", "flowStep": 4 },                              // step4의 도입
  { "order": 8,  "url": "/personal-info/", "flowStep": 4,
    "flowStepType": "personalInfo",
    "stepTitle": "기본 정보 입력",
    "stepDescription": "성명·연락처 등 입력",
    "durationLabel": "약 5분",
    "stepDetail": "성명·연락처 등을 입력해 주십시오." },
  { "order": 9,  "url": "/transaction/", "flowStep": 5 },                              // step5의 도입
  { "order": 10, "url": "/interview-setup/enter-name", "flowStep": 5,
    "flowStepType": "aiInterview",
    "stepTitle": "AI 면접",
    "stepDescription": "AI와의 1차 면접",
    "durationLabel": "약 30분",
    "stepDetail": "화면 너머의 AI와 대화하는 형식으로 1차 면접을 진행합니다." },
  { "order": 11, "url": "/v2/interview/ap/custom/company2-ap_v2", "flowStep": 5 }, // ⑤와 같은 그룹(문구는 order10)
  { "order": 12, "url": "/interview-results/thank-you" }                              // 종료 화면(flowStep 없음)
]
```

### 도출되는 목록(연결 화면 표시)

`flowStep`으로 그룹핑 → 대표 행 → 5개 스텝. `company2_AP_ENTRY_STEPS`와 일치한다.

| flowStep | flowStepType | title          | duration | 대표 order            |
| -------- | ------------ | -------------- | -------- | -------------------- |
| 1        | movieSeminar | 업무 내용 확인 | 약 5분    | 2                    |
| 2        | chat         | 근무 조건 확인 | 약 5분    | 4                    |
| 3        | form         | 근무 정보 입력 | 약 5분    | 6                    |
| 4        | personalInfo | 기본 정보 입력 | 약 5분    | 8                    |
| 5        | aiInterview  | AI 면접         | 약 30분   | 10(11은 같은 그룹) |

## 읽기(frontend)

```ts
// route-urls-extension에서 온 routeUrls로부터 도출. fallback = company2_AP_ENTRY_STEPS
function getJobEntryFlowSteps(routeUrls: RouteUrlEntry[]): RecruitmentFlowStep[] {
  // flowStep마다 "stepTitle을 가진 대표 행"을 채택(먼저 나온 것 우선).
  const byStep = new Map<number, RouteUrlEntry>();
  for (const r of routeUrls) {
    if (r.flowStep == null || !r.stepTitle) continue;
    if (!byStep.has(r.flowStep)) byStep.set(r.flowStep, r);
  }
  const steps = [...byStep.entries()]
    .sort(([a], [b]) => a - b)
    .map(([flowStep, r]) => ({
      order: flowStep, // 표시 번호 = flowStep
      title: r.stepTitle!,
      description: r.stepDescription ?? '',
      durationLabel: r.durationLabel ?? undefined,
      detail: r.stepDetail ?? undefined,
    }));
  return steps.length > 0 ? steps : company2_AP_ENTRY_STEPS;
}
```

## 영향 범위(prisma skill 듀얼 DB 체크리스트)

- [ ] `prisma/schema.prisma`(MySQL)의 `JobRouteUrl`에 컬럼 6개
- [ ] `prisma/postgresql/schema.prisma`도 동일
- [ ] 양쪽 `migrations/` 생성(`.claude/skills/prisma/migrate.sh add_flow_step_to_route_urls` ※DB 연결이 필요하므로 직접 로컬에서 실행해야 함)
- [ ] `prisma/types.ts`의 routeUrl 타입 / `seeds/*/seed-from-json.ts`의 routeUrls upsert에 새 필드 반영
- [ ] `seeds/development/data/jobs.json` / `seeds/production/data/jobs.json`의 company2-ap를 위 after로 갱신
- [ ] `src/types/route-control.ts`의 `RouteUrlEntry`에 선택 필드 추가
- [ ] `src/libs/route-urls-extension.ts`의 `select` 확장
- [ ] `getJobEntryFlowSteps()` 신규(fallback = `company2_AP_ENTRY_STEPS`)
- [ ] 화면(`Transaction` / `TransactionMobile` / `MovieSeminarWatchMobile`)을 fallback 상수 → API에서 온 steps로 전환(별도 단계 가능)
- [ ] `npx prisma generate`

## 미결·확인 사항

1. **`/entry-movie/`의 `flowStepType`**: 표시는 「근무 정보 입력」이지만 URL은 entry-movie. `form`인지 `entryMovie`인지 확인 필요.
2. **web 연동**: 원래는 web이 오너. `flowStepType`을 web의 `FLOW_STEP_TYPE`과 맞춘다. 공유 DB이므로 최종적으로 마이그레이션 소유를 합의.
3. **그룹 키는 `flowStep`(번호)으로 확정**. `isFlowStep` 플래그는 두지 않는다(번호로 대체). 문구는 그룹 안의 `stepTitle`을 가진 대표 행이 보유.
4. **현재 위치 해결(#4282)**: `/transaction/`에도 `flowStep`을 부여하므로 현재 스텝은 지금 있는 행의 `flowStep`으로 유일하게 정해진다(별도 계통의 판정이 불필요해짐).
