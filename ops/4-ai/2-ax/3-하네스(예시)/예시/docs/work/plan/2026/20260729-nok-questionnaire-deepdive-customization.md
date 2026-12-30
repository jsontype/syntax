# COMPANY17(company17) 설문 심층 질문 모집 커스터마이즈 구현 계획

작성일: 2026-07-29
최종 갱신: 2026-07-30
상태: 구현 중(프론트 설정 파일 2개 생성 완료)

## 개요

- **배경**: COMPANY17 주식회사(`company_code = company17`)용으로 「설문 심층 질문」 형식의 모집을 신규 추가한다. 기업은 DB 등록 완료·모집은 미생성.
- **참고**: `company1-questionnaire-v2`(운영에서 가동 중인 설문 심층 질문 모집)
  - 동작 URL: `https://app.development.app2.app0-dev.example/?company_code=company1&job_code=company1-questionnaire-v2`
- **범위 확정(사용자 확인 완료)**:
  - 구현 범위: **프론트(이 저장소) + 백엔드(app1-ai-backend) 양쪽**
  - 사전 설문: **기본 정보 페이지(성명·대학·학부)를 포함**
  - 등록: **development에서 검증 → 운영**
- **요건(기업 커스터마이즈 요청)**:
  - 사전 설문(글자 수 제한 없음)
    - ① 학창 시절에 가장 힘을 쏟은 일
    - ② 당사를 지원하는 이유와 취업 활동에서 중요하게 여기는 것
  - 면접의 심층 질문: 강점 / 좌절한 경험 / 가치관 / 취업 활동의 축 / 지원 동기

## 참고 아키텍처(company1-questionnaire-v2의 전체 그림)

「설문 심층 질문」 = **① 설문 → ② 요약 생성 → ③ 면접에서 요약+질문을 심층 질문**하는 3단 파이프라인.

```
모집(Job)  interviewUrl: /interview-forms/company1-questionnaire-v2
  │
  ▼ ① 사전 설문 UI
  │   src/configs/interview-forms/configs/company1-questionnaire-v2.config.ts
  │   (성명/대학/학부 + 학창 시절 주력 활동)  completionUrl ↓
  ▼ ② 요약 생성
  │   src/app/(entry)/generating-applicant-summary/[questionGroupId]/page.tsx
  │   src/configs/applicant-summary/configs/company1-resume-interview-v2.config.ts
  │   dataSources.formResponses로 설문 답변을 요약  redirectUrl ↓
  ▼ ③ AI 면접(심층 질문)  /interview/custom/company1_v2
      src/app/interview/custom/[company]/… ([company]를 그대로 통과시키는 범용 동적 라우트)
      ★심층 질문의 실체는 app1-ai-backend의 YAML★
```

### 확인된 사실(file:line)

- `src/configs/interview-forms/configs/company1-questionnaire-v2.config.ts:7` … `completionUrl: '/generating-applicant-summary/company1-resume-interview-v2'`
- `src/configs/applicant-summary/configs/company1-resume-interview-v2.config.ts:10` … `redirectUrl: '/interview/custom/company1_v2'`、`:14-17` … `dataSources.formResponses.questionGroupId='company1-questionnaire-v2'`, `questionNumbers=[1]`
- 설정 로드 메커니즘: `src/configs/interview-forms/index.ts`(`require(./configs/${questionGroupId}.config)`) / `src/configs/applicant-summary/index.ts`(동일) → **파일 추가만으로 등록 완료·index 편집 불필요**
- `src/app/interview/custom/[company]/page.tsx` / `check-job-state/page.tsx` … `company` 파라미터를 그대로 통과. **프론트 쪽에 기업 등록 게이트 없음**(질문 해석은 backend 의존)
- `company17`은 seed(companies.json / company-job-data.ts)에 **존재하지 않음** = DB 일원화 완료라는 전제와 정합

## 명명 방침

`company_code`에 맞춰 식별자 난립을 피한다(참고 구현은 summaryId가 `resume`라는 이름인데 실체는 학창 시절 주력 활동이라는 어긋남이 있어 답습하지 않는다).

| 대상 | 값 |
|---|---|
| interview-forms questionGroupId | `company17-questionnaire-v1` |
| applicant-summary summaryConfigId | `company17-interview-v1` |
| 면접 라우트 [company] 키 / backend 기업 키 | `company17` |
| 모집 job_code | `company17-questionnaire-v1`(조정 가능) |

## TODO 관리

### Phase 1: 프론트 ① 사전 설문(interview-forms)
- [ ] `src/configs/interview-forms/configs/company17-questionnaire-v1.config.ts` 신규 생성
  - [ ] page0 기본 정보: 성명 / 대학명 / 학부(`text`, required, 참고 구현의 maxLength 답습)
  - [ ] page1 ① 학창 시절에 가장 힘을 쏟은 일(`textarea`, required, **maxLength 없음=글자 수 제한 없음**)
  - [ ] page2 ② 당사 지원 이유 + 취업 활동에서 중요하게 여기는 것(`textarea`, required, **maxLength 없음**)
  - [ ] `completionUrl: '/generating-applicant-summary/company17-interview-v1'`
  - [ ] `title: '설문'` / `description: '사전 설문입니다'` / `autoStart: false` / autoSave 답습

### Phase 2: 프론트 ② 요약 생성(applicant-summary)
- [ ] `src/configs/applicant-summary/configs/company17-interview-v1.config.ts` 신규 생성
  - [ ] `summaryConfigId: 'company17-interview-v1'`
  - [ ] `dataSources.formResponses.questionGroupId = 'company17-questionnaire-v1'`, `questionNumbers = [1, 2]`(①② 모두 요약 대상으로)
  - [ ] `redirectUrl: '/interview/custom/company17'`
  - [ ] `displayName` / `description`(예: 「답변을 분석 중...」)

### Phase 3: 백엔드 면접 질문·평가(app1-ai-backend·별도 PR)
- [ ] `app/yaml/interviews/custom/config.company17.yaml`
  - [ ] sections에서 강점 / 좌절한 경험 / 가치관 / 취업 활동의 축 / 지원 동기를 정의
  - [ ] fixed_opening / fixed_closing(커스텀 인사 요건이 없으면 default 준용)
  - [ ] **설문 요약(applicantSummary)을 심층 질문에 활용하는 프롬프트 연계**(① 학창 시절 주력 활동·② 지원 이유를 각 질문으로 연결)
- [ ] `app/yaml/feedback/company17/`(파일 7개: config / competency_list / feedback_competency / feedback_concreteness / feedback_example_answers / feedback_improvements / feedback_response_relevance)
- [ ] `app/yaml/interview_summary/custom/company17/`（config.yaml / summary.yaml）
- [ ] `app/services/interview_summary/main.py`의 `CUSTOM_COMPANIES`에 `company17` 추가
- [ ] greeting/closing 커스텀: 요건에 없으므로 원칙적으로 불필요(필요해지면 checklist의 5/6과 `interview_sections.py`)

### Phase 4: 모집 등록(SQL·company-settings-ops) ※ 확정 파라미터(가배치·추후 변경 가능)
- [ ] development(QA)에서 company `company17`에 Job 1건 INSERT
  - `code = 'company17-questionnaire-v1'`
  - `interviewUrl = '/interview-forms/company17-questionnaire-v1'`
  - `interviewScene = 'student'`
  - 모집 기간: `startDate = 2026-07-30`, `endDate = 2026-12-31 23:59:59`
  - 실시 횟수: 무제한(`interviewLimit = null`. 운영상 100 등도 가능)
  - 자동 제출하지 않음(`atsConfig = null`)
  - 스마트폰 대응하지 않음(`enableSmartphoneSupport = false`)
  - 튜토리얼 없음(`enableTutorial = false`)
  - `interviewEndUrl = null`(도착 화면은 기본값)
  - SELECT(현황 확인) → BEGIN → INSERT → 확인 SELECT → COMMIT
- [ ] dev에서 면접 흐름 소통 확인 후, **운영**에 같은 절차로 INSERT(Tier 판정·기록은 company-settings-ops 준용)
- [ ] ※ seed 폐지(DB 일원화) 완료이므로 **seed 편집이 아니라 SQL**. 로드맵의 「설문 심층 질문 추가 = interview-forms 라우트 + backend YAML의 구현 PR + 필요한 SQL」에 해당

### Phase 5: 검증
- [ ] dev에서 `?company_code=company17&job_code=…`로 설문 → 요약 → 면접까지 소통
- [ ] 면접에서 강점/좌절/가치관/취업 활동의 축/지원 동기가 출제되고, 설문 답변을 바탕으로 심층 질문이 이뤄질 것
- [ ] feedback 리포트 생성 확인
- [ ] `npm run format` / type-check / lint / test(품질 게이트)

## 구현 상세 메모

### company-custom-helper.ts는 필요한가
- `/interview/custom/[company]`는 company를 그대로 통과시키는 범용 라우트로 **등록 게이트 없음**.
- `CUSTOM_COMPANIES_CONFIG`는 리포트 표시·커스텀 인사·면접관 커스텀·제출 제어 등의 제어용. **이번 요건(설문 + 표준 심층 면접)에서는 원칙적으로 불필요**.
- 커스텀 종료 화면·기업용 리포트·커스텀 음성/인사가 나중에 요건화된 경우에만 추가.

### ① 사전 설문 config 초안(리뷰용·확정 전)
```ts
// src/configs/interview-forms/configs/company17-questionnaire-v1.config.ts
export const company17QuestionnaireV1Config: QuestionGroupConfig = {
  questionGroupId: 'company17-questionnaire-v1',
  title: '설문',
  description: '사전 설문입니다',
  completionUrl: '/generating-applicant-summary/company17-interview-v1',
  autoStart: false,
  questions: [
    // page0: 기본 정보(성명/대학/학부) … 참고 v2 답습
    // page1: ① 학창 시절에 가장 힘을 쏟은 일(textarea, required, maxLength 없음)
    // page2: ② 당사 지원 이유 + 취업 활동에서 중요하게 여기는 것(textarea, required, maxLength 없음)
  ],
};
export default company17QuestionnaireV1Config;
```
- 「글자 수 제한 없음」 = `validation.maxLength`를 붙이지 않는다(`required`만). minLength도 원칙적으로 붙이지 않는다.

### ② 요약 config 초안(리뷰용·확정 전)
```ts
// src/configs/applicant-summary/configs/company17-interview-v1.config.ts
export const company17InterviewV1Config: ApplicantSummaryConfig = {
  summaryConfigId: 'company17-interview-v1',
  displayName: '답변을 분석 중...',
  description: '설문 답변을 분석해 AI 면접을 준비하고 있습니다.',
  redirectUrl: '/interview/custom/company17',
  dataSources: {
    formResponses: {
      questionGroupId: 'company17-questionnaire-v1',
      questionNumbers: [1, 2], // ①②(page1/page2)를 요약 대상으로
    },
  },
};
export default company17InterviewV1Config;
```

## 위험·미확정 사항
- **프론트⇔백엔드의 요약 연계**: `generating-applicant-summary`가 생성하는 applicantSummary를 backend 면접이 올바로 받아 심층 질문에 쓸 수 있는지(기존 company1_v2와 같은 경로에 싣는 전제. backend 구현 시 검증 필요).
- **interviewScene**: `student`(신입) 상정. COMPANY17의 대상층이 경력/기술직 등이면 `career` 등으로. → **확인 필요**.
- **모집 파라미터**: 모집 기간·실시 횟수 제한·자동 제출(atsConfig)·스마트폰 대응·튜토리얼 유무가 요청서에 없다. → **확인 필요**(미확정이면 참고 구현과 같은 최소 구성으로 dev 등록).
- **job_code 명명**: `company17-questionnaire-v1`을 임시로. 사업 측이 원하는 코드가 있으면 교체.

## 참조
- 스킬: `.claude/skills/custom-company-setup/checklist.md`(backend/frontend 체크리스트), `.claude/skills/company-settings-ops/`(모집 SQL 운영), `.claude/skills/frontend`
- 로드맵: `docs/work/discussion/2026/20260712-settings-operation-migration-roadmap-design.md`(「설문 심층 질문 = interview-forms 계열 라우트」 정의)
