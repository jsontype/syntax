# company14 전이 로그(퍼널 분석) dbt 모델 구현

작성일: 2026-07-12
최종 갱신: 2026-07-12
상태: 구현 완료(PR 미작성)

## 개요

company14(주식회사 company14)용 화면 전이 로그(퍼널 분석)를 dbt 모델로 구현한다.

- 기존의 company2용 퍼널(`bigquery/app2_analytics/` + Scheduled Query 수동 설정)은 답습하지 않고 **dbt화**한다(Cloud Scheduler → Cloud Run Job으로 자동 반영되므로 수동 설정 불필요)
- 범용화는 route_url 확정 후 검토(이번에는 company14 전용)
- 신규 요건:
  1. **mobile 이탈 / PC로 다시 들어오기**를 알 수 있을 것(/mobile-info 도달 후 desktop으로 접속했는지)
  2. **전이 페이지를 유니크하게 볼** 것(`/`와 `/sign-in`을 합산하지 않는다. 전 페이지의 경로별 내역)

## 확인을 마친 확정 사실(2026-07-12 운영 조사)

| 항목 | 사실 |
|---|---|
| 로그 싱크 | `app2-entry-interview-action-logs-sink` → BQ `app2_entry_interview_action_logs.run_googleapis_com_stdout_*`. 싱크 쪽에서 `jsonPayload.component="action-log"`로 필터 적용 완료 |
| dev 쪽 싱크 | `app2-dev-action-logs-sink` → `app2-development:app2_dev_action_logs`(데이터세트명이 환경마다 다름) |
| 테이블 유효 기간 | **없음**(2025-11-15~ 전 240일분 보유)→ 매번 전체 재구축(materialized='table')이 성립 |
| company14의 식별자 | `ats_id` / `temporary_ats_session_id`는 **전무**(24,273건 중 0건)→ 퍼널 키는 `user_id`. 익명(로그인 전) 로그는 개인 단위 추적 불가 |
| company14 실제 경로 | `/interview-setup/enter-name → browser-check → config-check → mic/speaker/camera-check → select-interviewer → /interview/custom/company14/:uuid`(tutorial 계열 없음. company2와 다른 동선) |
| company_code | 로그에 `jsonPayload.company_code='company14'`가 직접 들어 있음(job_code LIKE 불필요, dev의 `company14` job도 잡을 수 있음) |
| log type | `page-transition`과 `user-action` 2종. hits 집계는 `page-transition`으로 한정(user-action은 면접 중에 대량 발생: 6월 이후 10,691 vs 651) |
| /mobile-info | 모든 히트에 user_id 있음(로그인 후에 차단됨). **실측: 차단 29명 → PC 복귀 15명 / 이탈 14명** |
| enableSmartphoneSupport | company14의 3개 채용 공고 모두 false(운영 seed)→ mobile은 반드시 /mobile-info에서 차단 |
| 제외 도메인 | `@company1.jp` + `@company14.example`(사용자 확인 완료) |
| 제출 판정 | dbt 기존 `base_interview_reports.report_submission_state='submitted'`로 DB 사실에 근거해 판정(URL 해석이 아니라) |

### 운영 company14 채용 공고(prisma/seeds/production)

- `company14-1131b7c9-...` app0 AI 면접 데모(~2026-03-31)
- `company14-b0eb28c7-...` 2028년 졸업 1day 서머 인턴 1차 면접(가동 중)
- `company14-c3d93047-...` 2028년 졸업 3days 서머 인턴 1차 면접(가동 중)

## 설계

### 모델 구성(모두 `tags=["app2"]`)

```
dbt/models/int/sources.yml                       # action_logs source 선언(target으로 dev/prod 데이터세트 분기)
dbt/models/int/agg_company14_funnel_users.sql        # user_id × job_code 단위의 도달 요약(table 전체 재구축)
dbt/models/int/schema/agg_company14_funnel_users.yml
dbt/models/provide/funnel_report_for_company14.sql   # 주간(월요일 시작) 단계별 count/rate + mobile_to_pc/dropoff
dbt/models/provide/schema/funnel_report_for_company14.yml
dbt/models/provide/funnel_pages_for_company14.sql    # 주간 × 정규화 경로별 유니크 도달(익명 히트 포함)
dbt/models/provide/schema/funnel_pages_for_company14.yml
```

### 의사 결정 기록

- **전체 재구축 vs incremental**: 로그에 유효 기간이 없어 전 이력을 매번 읽을 수 있으므로 table 전체 재구축. company2용의 MERGE 누적은 Scheduled Query의 제약에 따른 복잡함으로, dbt에서는 불필요. 시계열 판정(mobile 차단 후의 desktop 접속)도 윈도 없이 정확하게 작성할 수 있다
- **퍼널 키**: company14는 ATS 연동 로그가 없음 → `user_id`. 로그인 전의 익명 접속은 사용자 단위 퍼널에 싣지 않고 pages 모델에서 hits로 가시화(정직한 설계)
- **제출 판정**: URL에서 session_id를 추출하는 것이 아니라 `base_interview_sessions` × `base_interview_reports`의 DB 사실로 판정(dbt에 base 모델이 이미 있으므로)
- **환경 분기**: sources.yml의 schema를 `target.name`으로 분기(prod: `app2_entry_interview_action_logs` / 그 외: `app2_dev_action_logs`). app1 계열 환경은 selector(tag:app2 제외)로 실행되지 않는다

## TODO 관리

### Phase 1: dbt 모델 구현
- [x] 사전 확인(싱크·유효 기간·식별자·경로·제외 도메인)
- [x] sources.yml(action_logs source 선언)
- [x] int/agg_company14_funnel_users.sql + schema yml
- [x] provide/funnel_report_for_company14.sql + schema yml
- [x] provide/funnel_pages_for_company14.sql + schema yml

### Phase 2: 검증
- [x] `dbt compile`로 렌더링 확인(prod / dev 두 프로파일)
- [x] 컴파일된 SQL을 `bq query --dry_run`으로 검증(int: 844MB/회, pages: 626MB/회)
- [x] `sqlfmt` 정형(3 files formatted)
- [x] dev target에서 `dbt run --select <3모델>` → PASS=3(0행 = dev에 company14 트래픽이 없음을 별도로 확인 완료, 정당)
- [x] dev target에서 `dbt test` → PASS=9
- [x] 운영 데이터로 read-only 로직 검증(prod 컴파일 SQL을 SELECT로 래핑)
  - 57 users(원본 60 − 테스트 사용자 3 제외)/ mobile 차단 29 / **PC로 다시 들어옴 15 / mobile 이탈 14**(사전의 독립 sanity 쿼리와 완전 일치)/ 면접 1회차 22 / 2회차 12 / 제출 22

### Phase 3: PR
- [ ] draft PR 작성(사용자 요청 후)

## 학습 사항·주의점

- `dbt run`을 dev profile로 실행하면 `target/compiled/`가 dev용으로 다시 컴파일된다. 컴파일된 SQL을 수동 검증에 쓸 때는 직전에 어느 profile로 compile했는지 반드시 확인한다(prod 검증에서 0행이 나와 한 번 헤맸다)
- dev에서 base 모델을 `dbt run`하면 `BQ_CONNECTION_ID` 미설정으로 EXTERNAL_QUERY가 실패한다. base 테이블은 정기 실행으로 구축되어 있으므로 신규 모델만 `--select`하면 된다
- dev(app2-development)에도 action-logs 싱크가 있음: `app2_dev_action_logs`(데이터세트명이 prod와 다름 → sources.yml에서 target.name 분기)

## 참조

- 기존 company2용: `bigquery/app2_analytics/user_funnel_summary_daily.sql`, `bigquery/report_for_company/funnel_analysis_report_for_company2.sql`
- action-log API: `src/app/api/action-logs/route.ts`(익명 로그는 user_id null, 익명 식별자 없음)
- mobile 차단: `src/middleware/mobile-redirect.ts`(enableSmartphoneSupport=false → /mobile-info)
