# showPeriod 제거 PR 체인 재작성 작업 기록

작성일: 2026-07-03
최종 갱신: 2026-07-03
상태: 구현 중

## 개요

- 구 PR 체인 #3653→#3654→#3655→#3656(showPeriod 완전 제거, 2026-04-11 작성)이 main보다 5,001 커밋 뒤처지고 모든 PR이 충돌 상태이므로, release/20260714를 시작점으로 다시 만든다
- 전제 버그 수정 PR #3652(period=null을 제한 없음으로 취급)는 머지 완료
- 리뷰 결과·전체 계획: `~/.claude/plans/pr1-https-github-com-company1-app1-fron-hidden-volcano.md`
- 사용자 결정: showPeriod 폐지 속행. "기간 데이터 있음·비표시"인 운영 건(연중 채용)은 usagePeriod를 null화해 해소

## TODO 관리

### Phase 0: 데이터 운용 정규화(코드 변경 전)
- [ ] 운영 AlloyDB에서 확인용 SQL 실행(아래) ※오퍼레이터 실행
- [ ] Aurora(legacy) 쪽도 똑같이 확인
- [ ] 대상 건의 기한 운용 확인(특히 company9 ~2026-09-30 / company68-hd ~2026-07-30은 "기한이 되면 마감"이라는 기대가 없는지)
- [ ] usage_periods의 삭제 방식 결정(**논리 삭제는 불가**: API의 usagePeriod 릴레이션 select에 deleted 필터가 없음 → 물리 DELETE가 필요)
- [ ] 자동 제출 배치(#4060, usage_periods가 시작점)에의 영향 확인
- [ ] seed `prisma/seeds/production/company-job-data.ts`의 해당 job에서 startDate/endDate 삭제

### Phase 1: 새 PR-A 프런트/API(구 #3653 상당)
- [x] release/20260714에서 브랜치 생성(`feature/remove-show-period-frontend`)
- [x] brand-logo-area.tsx: showPeriod 판정+warn을 period 유무 판정으로(새 props 유지)
- [x] use-company-job.ts: Job interface에서 showPeriod 삭제(movie-seminar는 유지)
- [x] API route ×2: select/response에서 showPeriod 삭제
- [x] 테스트 mock ×5파일에서 showPeriod 삭제(#3652의 테스트 7건은 main에 반영 완료라 신규 추가 불필요)
- [x] format → type-check → lint → test(1368 passed. video-box의 1건 실패는 무관한 flaky, 단독 재실행으로 통과)
- [ ] 커밋·푸시·PR 생성(사용자 지시 대기)

#### PR-A 구현 메모
- 구 #3653의 diff에는 #3652에서 온 변경(isPeriodValid 기본값 true, period null 조기 return, 테스트 172행)이 포함되어 있었으나, 이들은 main에 반영 완료이므로 PR-A는 순수한 showPeriod 제거만(9파일, +4/-34)
- brand-logo-area.stories.tsx는 `.disable`로 비활성화되어 있고 period 참조 없음 → 대상 외
- 브랜치 전환에 따라 `npm install` + `npx prisma generate`가 필요했다(타입 오류는 모두 schema/의존성이 최신이 아닌 문제로 이번 변경과 무관)

### Phase 2: 새 PR-B seed/타입/배치(구 #3654 상당)
- [ ] prisma/types.ts, seeds(dev+prod의 seed-from-json.ts **둘 다**), company-job-data.ts, jobs.json, dump-master-data.ts

### Phase 3: 새 PR-C dbt/BQ/템플릿(구 #3656 상당·DROP보다 먼저)
- [ ] dbt base_jobs + schema.yml, BQ report ×2, interview_sessions_enriched ×2, ISSUE_TEMPLATE ×2

### Phase 4: 새 PR-D 컬럼 DROP(마지막)
- [ ] 사전 조건: PR-A~C 운영 릴리스 완료+Phase 0 완료
- [ ] prisma migrate diff로 실제 DB drift 검증(dual DB)
- [ ] 현재 일시 타임스탬프로 migration 신규 작성

## Phase 0 검증 SQL(오퍼레이터 실행용)

### 1. 확인: show_period=false이고 usage_periods가 있는 job 목록

AlloyDB(PostgreSQL)/ Aurora(MySQL) 공통:

```sql
SELECT
  j.company_code,
  j.code          AS job_code,
  j.title,
  j.is_active,
  j.show_period,
  up.start_date,
  up.end_date,
  up.deleted      AS period_deleted,
  CASE
    WHEN NOW() < up.start_date THEN 'before'
    WHEN NOW() > up.end_date   THEN 'after'
    ELSE 'within'
  END             AS period_status
FROM jobs j
JOIN usage_periods up ON up.job_id = j.id
WHERE j.show_period = false
  AND j.deleted = false
ORDER BY j.company_code, j.code;
```

기대값(seed에서 온 가설): company3×2~3, company18, company9, company68-hd, company69×4 안팎.

### 2. 요약: showPeriod × period 유무의 분포

```sql
SELECT
  j.show_period,
  (up.id IS NOT NULL) AS has_period,
  COUNT(*)            AS cnt
FROM jobs j
LEFT JOIN usage_periods up ON up.job_id = j.id AND up.deleted = false
WHERE j.deleted = false
GROUP BY j.show_period, (up.id IS NOT NULL)
ORDER BY 1, 2;
```

### 3. jobs.usage_period_id 경로의 사용 상황(FK 방향 변경 20260324의 실태 확인)

```sql
SELECT COUNT(*) AS jobs_with_usage_period_id
FROM jobs
WHERE usage_period_id IS NOT NULL AND deleted = false;
```

## Phase 0 확인 결과(2026-07-03 운영 AlloyDB 실행)

**가설(seed에서 온 약 9건)을 크게 웃도는 31건. show_period=false인 job은 전부(31/31) usage_periods를 보유.**

- 분포: show_period=false & period 있음 = **31건** / show_period=true & period 없음 = 5건 / show_period=true & period 있음 = 188건
- show_period=false & period 없음은 **0건** → "기한 제어는 하지만 화면에 내지 않는다"가 예외가 아니라 표준 운용
- period_status 내역: within(현재 유효)= 24건, after(종료됨)= 7건(company31, company55, company10×3, company1-demo-disabled)
- jobs.usage_period_id는 전 건 NULL → FK 방향 변경(20260324)은 데이터 미사용, usage_periods.job_id 경로만 사용

### 연중 채용이라 할 수 없는 실제 기한 건(period를 null화하면 접근 기한 제어를 잃는다)

- company14 「2028년 졸업 예정자 서머 인턴십 1차 면접」×2(~2026-09-30)
- company13 「인턴십용 AI 면접」(2026-06-30~08-31)·「AI 면접」(~07-31)
- company9 「27년 졸업 신입 채용」(~2026-09-30)
- company68-hd 「사내 SE」(~2026-07-30)
- company54 「신입 채용 1차 면접」(~2027-05-06)
- company18 「1차 면접」「경리용」(~2027-03-09)
- company55·company31·company10×3(이미 after = 기한이 되면 마감하는 기능을 실제로 사용한 실적)

### 함의

"period null화로 동작 변화를 해소"는 company3 등의 진짜 연중 건에만 적용할 수 있다.
기한이 있고 비표시인 24건(within)은 showPeriod를 폐지하면 기간이 고객 화면에 표시된다.
→ showPeriod는 period 유무와 중복되는 것이 아니라 독립된 의미(표시 제어)를 가진 현역 기능.

### 방침 결정(2026-07-03 사용자 확인 완료)

**폐지 속행(고객 조율 전제)**. 현재 유효한 24건의 "기간이 표시로 바뀌는" 영향은 CS/영업을 통해 각 사에 확인·수용을 받는다. 기한이 있는 건은 null화할 수 없으므로 표시 수용만 가능. **고객 조율 완료가 운영 릴리스의 전제 조건(게이트)**.

## 고객 조율 목록(기간이 표시로 바뀌는 건)

### A. 실제 고객 건·고객 확인 필요(9개사 15건, 모두 period_status=within)

| 회사 | job | 표시되게 되는 기간 | 비고 |
|---|---|---|---|
| company69 | AI 면접 연습 / 금융업계 연습 / IT업계 연습 / 제조·메이커 업계 질문(4건) | ~2027-03-31 | 연습용·사실상 연중 |
| company14 | 2028년 졸업 예정자 서머 인턴십 1차 면접 1day / 3days(2건) | ~2026-09-30 | 기한부 모집 |
| company2 | 1차(AI) 면접 | ~2030-09-29 | 사실상 연중 |
| company18 | 1차 면접 / 경리용(2건) | ~2027-03-09 | entry 계열 런타임 |
| company9 | 27년 졸업 신입 채용 | ~2026-09-30 | 기한부 모집 |
| company3 | company3 AI 언제든 면접 / 같은 것(2026년 5월~)(2건) | ~2027-03-31 | "언제든"이라는 소구와 기간 표시가 모순될 수 있음. null화(usage_periods 물리 DELETE)도 선택지지만 자동 제출 배치 fallback에의 영향 확인 필요 |
| company13 | 인턴십용 AI 면접 / AI 면접(2건) | ~2026-08-31 / ~2026-07-31 | 여름 한정 |
| company68-hd | 사내 SE | ~2026-07-30 | 기한 임박 |
| company54 | 신입 채용 1차 면접 | ~2027-05-06 | |

### B. 데모·검증·사내 계열(조율 불필요 또는 사내 확인만, 9건)

company6 케이스 면접 데모×5, company5 대학 입시 AI 면접 데모, company1admin AI 면접 데모, company29【검증용】, company3 AI 면접 테스트 v2

### C. 기간 종료(after, 7건·참고)

company31, company55, company10×3, company1-demo-disabled — 이미 period-expired로 리다이렉트되므로 접근 불가. 영향은 period-expired 화면의 기간 표시뿐.

### 표시가 바뀌는 화면

/top·/sign-in·/period-before·/period-expired(BrandLogoArea 사용 화면)에 「기간: YYYY년 M월 D일 H:mm ~ YYYY년 M월 D일 H:mm」이 표시되게 된다.

## null화(usage_periods 물리 DELETE)의 운용 정리

**고객 조율 결과 "기간 표시 NG"가 된 건은 usage_periods를 물리 DELETE하면 비표시 상태를 유지할 수 있다.**

### null화의 부작용(2026-07-03 코드 확인 완료)

| 영향 지점 | 내용 |
|---|---|
| `jobs/[jobCode]/route.ts` | period-before / period-expired 리다이렉트 소멸 → **기한 후에도 접근 가능해진다** |
| `src/app/(ats)/ats6/route.ts` | ATS6(ATS) 경유의 기간 검사도 그냥 통과가 된다 |
| `src/services/batch/auto-submission.ts` | `usagePeriod.endDate`가 시작점인 period-ended 모드(기간 종료 시 전 사용자 일괄 제출)가 발화하지 않는다. days-after / minutes-after의 통상 자동 제출은 계속 |

→ **기한부 모집에서 표시 NG인 경우**: null화 + 기한일에 수동으로 `is_active=false`로 하는 운용이 필요.
→ **연중·데모 건**: 부작용이 실질적으로 없으므로 null화 권장.

### 물리 DELETE가 필요한 이유

API의 `usagePeriod` 릴레이션 select에 deleted 필터가 없어 논리 삭제(deleted=true)로는 표시에서 사라지지 않는다. auto-submission의 getJobMeta는 논리 삭제를 필터링하므로, 동작을 맞춘다는 의미에서도 물리 DELETE가 옳다.

### DELETE SQL 템플릿(조율 결과 확정 후 job_code를 바꿔 AlloyDB / Aurora 양쪽에서 실행)

```sql
-- 0. 대상 확인
SELECT job_code, start_date, end_date FROM usage_periods
WHERE job_code IN ('<job_code_1>', '<job_code_2>');

-- 1. 백업(복원용)
CREATE TABLE usage_periods_backup_20260703 AS
SELECT * FROM usage_periods
WHERE job_code IN ('<job_code_1>', '<job_code_2>');

-- 2. 물리 삭제
DELETE FROM usage_periods
WHERE job_code IN ('<job_code_1>', '<job_code_2>');

-- 3. 삭제 확인(LEFT JOIN에서 period가 NULL이 되어 있을 것)
SELECT j.company_code, j.code, j.title, up.id AS remaining_period
FROM jobs j LEFT JOIN usage_periods up ON up.job_id = j.id
WHERE j.code IN ('<job_code_1>', '<job_code_2>');
```

※ null화한 건은 seed(`prisma/seeds/production/company-job-data.ts`)에서도 startDate/endDate를 삭제한다(PR-B에 포함할지 별도 PR로 할지. seed 재실행에 의한 부활 방지).

## 구현 상세

(구현하면서 추가 기록)

## 교훈·메모

- API `jobs/[jobCode]/route.ts`의 usagePeriod 릴레이션 select에 deleted 필터 없음 → usage_periods의 논리 삭제로는 비표시화할 수 없다(물리 DELETE 또는 jobId 교체가 필요)
- dbt base_jobs는 external_query로 AlloyDB를 직접 참조 → 컬럼 DROP은 dbt cleanup보다 뒤
- live_production에 select 없는 findUnique(nextauth / ats loginless)→ DROP은 코드 릴리스 완료 후
