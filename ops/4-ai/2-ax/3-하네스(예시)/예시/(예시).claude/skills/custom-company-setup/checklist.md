# 커스텀 기업 설정 체크리스트

## 구현 전 확인

- [ ] **신규 생성인지 기존 확장인지** 판단
- [ ] 기업 코드(케밥 케이스) 결정: `{company}`
- [ ] 기존 확장인 경우, 기존 설정 파일 조사 완료
- [ ] 커스텀 레벨(기본/표준/풀) 결정
- [ ] greeting/closing 커스터마이즈 필요 여부 확인
- [ ] 커스텀 종료 화면 필요 여부 확인
- [ ] 커스텀 리포트 필요 여부 확인

---

## Backend 체크리스트

### 1. 메인 설정(필수)

- [ ] `app/yaml/interviews/custom/config.{company}.yaml`
  - `label: custom` 설정
  - `num_sections` 를 섹션 수에 맞춘다
  - `sections.fixed_opening` 에 greeting 설정
  - `sections.fixed_closing` 에 closing 설정
  - `sections.options` 에 면접 섹션 정의

### 2. Feedback 설정(필수: 7개 파일)

- [ ] `app/yaml/feedback/{company}/config.yaml`
  - `sections:` 에 면접 섹션명을 나열
  - `competency_definition` / `competency_jp_title` 설정
- [ ] `app/yaml/feedback/{company}/competency_list.yaml`
- [ ] `app/yaml/feedback/{company}/feedback_competency.yaml`
- [ ] `app/yaml/feedback/{company}/feedback_concreteness.yaml`
- [ ] `app/yaml/feedback/{company}/feedback_example_answers.yaml`
- [ ] `app/yaml/feedback/{company}/feedback_improvements.yaml`
- [ ] `app/yaml/feedback/{company}/feedback_response_relevance.yaml`

### 3. Interview Summary 설정(필수: 2개 파일)

- [ ] `app/yaml/interview_summary/custom/{company}/config.yaml`
- [ ] `app/yaml/interview_summary/custom/{company}/summary.yaml`

### 4. main.py 등록(필수)

- [ ] `app/services/interview_summary/main.py`
  - `CUSTOM_COMPANIES` 리스트에 `{company}` 추가

### 5. Greeting 커스터마이즈(옵션)

**커스텀 greeting 「있음」인 경우:**

- [ ] `app/yaml/sections/greeting/config.{company}.yaml`
  - status_list 에 `["custom_greeting_{company}", "start"]` 추가
- [ ] `app/yaml/prompts/ja/status/custom/greeting_{company}_start.yaml`
  - 키 이름: `greeting_{company}_start:`
- [ ] `app/types/interview_sections.py`
  - `START_STATUS_LIST` 에 `"custom_greeting_{company}"` 추가
- [ ] **음성 파일 확인**: `public/audios/custom/{company}/` 에 있는지 확인
  - 없으면 음성 파일 제작 요청이 필요

### 6. Closing 커스터마이즈(옵션)

**커스텀 closing 「있음」인 경우:**

- [ ] `app/yaml/sections/closing/config.{company}.yaml`
  - status_list 에 `["custom_closing_{company}", "start"]` 추가
- [ ] `app/yaml/prompts/ja/status/custom/closing_{company}_start.yaml`
  - 키 이름: `closing_{company}_start:`
- [ ] `app/types/interview_sections.py`
  - `END_STATUS_LIST` 에 `"custom_closing_{company}"` 추가

---

## Frontend 체크리스트

### 1. 기업 설정(필수)

- [ ] `src/utils/company-custom-helper.ts`
  - `CUSTOM_COMPANIES_CONFIG` 에 기업 설정 추가
  - 각 플래그를 적절히 설정:

```typescript
{company}: {
  'feedback-report': boolean,      // 피드백 리포트 표시
  'company-report': boolean,       // 기업용 리포트 표시
  'interview-results': boolean,    // 면접 결과 표시
  'interview-audio': boolean,      // 커스텀 음성 사용
  'disable-submission': boolean,   // 제출 기능 비활성화
  'chat-sidebar': boolean,         // 채팅 사이드바 표시
  tutorial: boolean,               // 튜토리얼 기능
  customInterviewer: {...},        // 면접관 커스텀 설정
},
```

### 2. Seed 데이터(필수)★중요★

- [ ] `prisma/seeds/development/data/companies.json` - 기업 추가
- [ ] `prisma/seeds/development/data/jobs.json` - 모집 추가
- [ ] `prisma/seeds/production/data/companies.json` - 기업 추가
- [ ] `prisma/seeds/production/data/jobs.json` - 모집 추가
- [ ] **편집 후 `pnpm sort-seeds` 실행**(또는 commit 시 pre-commit hook 으로 자동 정렬)

| 설정 항목 | 설명 | 기본값 |
|---------|------|-------|
| `interviewUrl` | 면접 URL | `/interview/custom/{company}` |
| `interviewEndUrl` | 랜딩 화면 URL | `/interview-results/custom/{company}` |
| `interviewLimit` | 실시 횟수 제한 | 기본은 있음, 없으면 `100` |
| `atsConfig.daysAfterDefault` | 자동 제출까지의 일수 | 기본은 있음, 없으면 `100` |
| `atsConfig.daysAfterMax` | 자동 제출의 최대 일수 | 요건에 맞게 설정 |

**정렬 순서에 대해:**
- `companies.json`: `code` 의 알파벳 오름차순
- `jobs.json`: `companyCode` → `code` 의 알파벳 오름차순
- dump 배치(`dump-master-data.ts`)의 `orderBy` 와 같은 순서
- 끝에 추가한 뒤 `pnpm sort-seeds` 로 자동 정렬할 수 있다

### 3. 커스텀 종료 화면(옵션)

- [ ] `src/components/contents/custom-result/{company}/`
  - `index.ts`
  - `{company}-result.tsx`
  - `{company}-result.stories.tsx`
- [ ] `src/components/contents/custom-result/get-company-component.ts`
  - `{company}` 를 등록

### 4. 커스텀 리포트(옵션)

**dbt/BigQuery 리포트:**
- [ ] `dbt/models/provide/report_for_{company}.sql`
- [ ] `bigquery/report_for_company/report_for_{company}.sql`

**기업용 리포트 컴포넌트(평가 점수 비표시 등):**
- [ ] `src/components/shared/section-custom-summary-report/{company}/`
  - `index.ts`
  - `section-custom-summary-report-{company}.tsx`
  - `section-custom-summary-report-{company}.stories.tsx`
- [ ] `src/components/shared/section-custom-summary-report/get-company-component.ts`
  - `{company}` 를 등록

---

## 최종 확인

- [ ] 모든 필수 파일이 생성되어 있다
- [ ] `app/services/interview_summary/main.py` 의 `CUSTOM_COMPANIES` 에 등록 완료
- [ ] 커스텀 greeting/closing 인 경우, `interview_sections.py` 에 추가 완료
- [ ] Frontend 의 `company-custom-helper.ts` 에 설정 추가 완료
- [ ] Seed 설정값(interviewUrl, interviewEndUrl, interviewLimit, atsConfig) 확인 완료
- [ ] 음성 파일이 있는지 확인 완료(없으면 제작 요청)
- [ ] 로컬에서 면접 플로우가 정상 동작하는지 확인
- [ ] feedback 리포트가 정상 생성되는지 확인
