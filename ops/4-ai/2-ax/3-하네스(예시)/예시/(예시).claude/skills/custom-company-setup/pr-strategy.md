# PR 분할 전략

## 기본 방침

1. **사업 측 요청이 발생하는 순서**에 맞춰 PR 을 분할
2. **안전한 추가를 먼저 머지**: 기존 코드에 영향을 주지 않는 신규 파일을 선행
3. **기존 변경은 검증 후**: 기존 파일 변경은 검증 환경에서 테스트한 뒤 머지
4. **롤백 용이성**: 문제 발생 시 영향 범위를 최소화

---

## 사업 측 요청의 발생 순서

보통 커스텀 기업 설정은 다음 순서로 요청이 발생한다:

1. **초기 도입**: 기본적인 면접 플로우
2. **브랜딩 요청**: 기업 고유의 인사말
3. **리포트 요청**: 기업용 커스텀 리포트/종료 화면

이 순서에 맞춰 PR 을 분할하면 조기 릴리스와 단계적인 기능 추가가 가능하다.

---

## 권장 PR 분할 패턴

### PR 1: 기초 설정(저위험 → 즉시 머지 가능)

**Backend:**
- `app/yaml/interviews/custom/config.{company}.yaml` - **질문 항목(섹션 구성)을 포함**
- `app/yaml/feedback/{company}/` (7개 파일)
- `app/yaml/interview_summary/custom/{company}/` (2개 파일)
- `app/services/interview_summary/main.py` 의 CUSTOM_COMPANIES 추가

**Frontend:**
- `prisma/seeds/development/data/companies.json` - 기업 추가
- `prisma/seeds/development/data/jobs.json` - 모집 추가
- `prisma/seeds/production/data/companies.json` - 기업 추가
- `prisma/seeds/production/data/jobs.json` - 모집 추가
- `src/utils/company-custom-helper.ts` - 기본 설정 추가

**주의:** seed JSON 편집 후에는 `pnpm sort-seeds` 로 정렬 순서를 통일할 것(pre-commit hook 에서도 자동 실행된다)

**이 시점에서 동작하는 것:**
- 질문 항목(섹션 구성)에 따른 면접 플로우
- 기본 greeting/closing 으로 면접이 동작
- feedback 리포트 생성
- interview summary 생성

---

### PR 2: 인사 커스터마이즈(중위험 → 검증 후 머지)

**나중에 요청이 오면 추가:**

**Backend:**
- `app/yaml/sections/greeting/config.{company}.yaml`
- `app/yaml/sections/closing/config.{company}.yaml`
- `app/yaml/prompts/ja/status/custom/greeting_{company}_start.yaml`
- `app/yaml/prompts/ja/status/custom/closing_{company}_start.yaml`
- `app/types/interview_sections.py` - START_STATUS_LIST / END_STATUS_LIST 추가

**Frontend:**
- 음성 파일 확인·추가 요청

**주의:**
- `interview_sections.py` 변경은 기존 면접에 영향을 줄 가능성
- 검증 환경에서 다른 기업의 면접이 정상 동작하는지 확인

---

### PR 3: 커스텀 종료 화면(저위험 → 즉시 머지 가능)

**필요에 따라:**
- `src/components/contents/custom-result/{company}/`
- `src/components/contents/custom-result/get-company-component.ts`

---

### PR 4: 커스텀 리포트(저위험 → 즉시 머지 가능)

**필요에 따라:**
- `dbt/models/provide/report_for_{company}.sql`
- `bigquery/report_for_company/report_for_{company}.sql`
- `src/components/shared/section-custom-summary-report/{company}/`
- `src/components/shared/section-custom-summary-report/get-company-component.ts`

---

## 의존 관계

```
PR 1 (기초 설정) ─────────────────────┐
                                     │
PR 2 (greeting/closing) ←────────────┤ PR 1 이 먼저
                                     │
PR 3 (종료 화면) ←────────────────────┘
         ↑
         │ 독립 구현 가능
         ↓
PR 4 (리포트) ─────────────────────→ 독립 구현 가능
```

---

## 검증 브랜치 생성

여러 PR 을 통합해 로컬에서 검증하는 경우:

```bash
# 검증 브랜치 생성
git checkout main
git pull origin main
git checkout -b verify/{company}-integration

# 각 PR 브랜치를 머지
git merge origin/feature/{company}-base-config
git merge origin/feature/{company}-greeting-closing
git merge origin/feature/{company}-custom-result

# 로컬에서 검증
pnpm dev
pnpm exec prisma db seed
```

---

## PR 설명문 템플릿

```markdown
## Summary
- {company} 커스텀 기업 설정 추가
- 커스텀 레벨: 기본 / 표준 / 풀

## Changes
### Backend
- [ ] config.{company}.yaml 추가
- [ ] feedback/{company}/ 추가 (7개 파일)
- [ ] interview_summary/custom/{company}/ 추가 (2개 파일)
- [ ] main.py CUSTOM_COMPANIES 등록

### Frontend
- [ ] company-custom-helper.ts 설정 추가
- [ ] Seed 데이터 추가

## Seed 설정값
- interviewUrl: `/interview/custom/{company}`
- interviewEndUrl: `/interview-results/custom/{company}`
- interviewLimit: {횟수}
- atsConfig: daysAfterDefault={일수}

## Test Plan
- [ ] 로컬에서 면접 플로우가 정상 동작
- [ ] feedback 리포트가 생성된다
- [ ] interview summary 가 생성된다

## Dependencies
- 전제 PR: 없음 / #XXX
- 후속 PR: #YYY (greeting/closing 커스터마이즈)
```
