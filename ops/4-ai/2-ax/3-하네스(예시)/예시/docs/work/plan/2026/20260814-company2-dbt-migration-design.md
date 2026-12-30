# company2 BQ 예약 쿼리 → dbt 완전 이관 설계서

작성일: 2026-08-14
최종 갱신: 2026-08-14
상태: 계획 중(설계 승인 완료·구현 계획 미작성)

## 개요

company2용 BigQuery 리포트군(funnel / report / submitted / adhoc)은 BQ 예약 쿼리와 dbt의 이중 관리 상태다. 이를 dbt로 완전 이관하고 예약 쿼리를 폐지한다.

**배경·동기:**
- funnel의 스마트폰 계측 요청(2026-07 스마트폰 면접 개방의 효과 측정)을 계기로 현행 쿼리를 정밀 조사한 결과, 아래가 판명됐다:
  - 현행 funnel의 면접 도달 regexp `\/interview\/custom\/[^/]+\/(uuid)`는 **스마트폰 면접 라우트 `/interview/mobile/custom/...`에 매치되지 않아 스마트폰 실시자를 놓치고 있다**(BQ 실측으로 확인 완료)
  - submitted 리포트는 dbt 이전이 끝났는데도 옛 예약 쿼리가 계속 돌고 있다(이중 운영)
  - adhoc 3개는 옛 submitted의 부품 or 미사용(사용자 확인 완료)
  - company7은 해지되어 funnel 공유 의존이 사라졌다
- 관련: 스마트폰 개방의 실측은 2026-08-05 세션에서 완료(실제 지원자의 첫 이용 2026-07-31, 면접 세션의 약 12%가 스마트폰 경유)

## 결정 사항(사용자 승인 완료)

1. **범위**: company2 관련 예약 쿼리 전부를 dbt로 이관 or 삭제(매시 report는 일 단위화 OK — Excel 송부가 하루 1회이므로)
2. **방식**: 풀 이관·완전 재구축 방식(안 1). MERGE 누적이 아니라 company14 funnel과 같은 「매번 로그 전체 이력에서 재구축」
3. **잠정 수정은 생략**: 2026-08-05에 준비한 예약 쿼리 쪽 수정(regexp + 열 추가)은 적용하지 않고 폐기. 로직은 dbt 모델이 이어받는다
4. **태블릿**: `reached_interview_mobile`은 라우트 기반 판정(태블릿 포함). 리포트에 태블릿 구분 열은 만들지 않는다(실적 0. int 층의 `devices_used`로 애드혹으로 나눌 수 있음)
5. **company7**: 해지되었으므로 funnel 예약 쿼리는 삭제만
6. **missing_ats_id**: 미사용(사용자 확인 완료) → 삭제만

## 검증 완료 사실(2026-08-05~08-10 실측)

- `temporary_ats_sessions`는 운영 AlloyDB에 **2025-08-28부터 전건 잔존**(purge 없음, 4,832행). company2 시작(2025-11)보다 오래되어, 완전 재구축에서 ats_id 해석 누락 없음
- regexp `/interview/(?:mobile/)?(?:ap/)?custom/[^/]+/(uuid)`의 매치 동작을 BQ에서 실증 완료(PC ✅ / mobile ✅ / ap ✅ / check-job-state ❌ / tutorial ❌)
- 조정 후 리포트의 예상 값을 프리뷰 실행으로 확인 완료(예: 7/20주 면접 36명 중 스마트폰 4명=11.1%)
- dbt 운영은 Cloud Scheduler `dbt-run-production`으로 **매일 6:30 JST**에 Cloud Run Job 실행, provide는 `app2_entry_interview_prod_provide` 데이터셋
- 옛 `create submitted_report_for_company2`(6:00 JST)는 adhoc의 relocation / offer_status 테이블을 읽는 구조 → adhoc 2개는 옛 submitted의 부품이므로 연쇄 삭제
- `funnel_report_for_company7`도 `analytics.user_funnel_summary`를 읽고 있다(해지 완료이므로 삭제로 해소)

## 현상 자산 재고 조사

| 예약 쿼리 | 실행(JST) | 대상 | 처리 |
|---|---|---|---|
| `merge user_funnel_summary_daily` | 매일 9:10 | `app2_entry_interview_analytics.user_funnel_summary` | dbt 이관 후 정지→삭제 |
| `create funnel_report_for_company2` | 매일 9:20 | `report_for_company.funnel_analysis_report_for_company2` | dbt 이관 후 정지→삭제 |
| `create report_for_company2` | **매시** | `report_for_company.report_for_company2` | dbt 이관(일 단위화) 후 정지→삭제 |
| `create submitted_report_for_company2` | 매일 6:00 | `report_for_company.submitted_report_for_company2` | dbt 이전 완료 → 즉시 삭제 가능 |
| `adhoc company2_session_evaluation_relocation` | 매일 5:00 | `app2_entry_interview_adhoc.*` | 옛 submitted의 부품 → 즉시 삭제 가능 |
| `adhoc company2_session_evaluation_offer_status` | 매일 5:00 | 위와 같음 | 위와 같음 |
| `adhoc company2_missing_ats_id` | 매일 7:00 | 위와 같음 | 미사용 → 즉시 삭제 가능 |
| `create funnel_report_for_company7` | 매일 9:20 | `report_for_company.funnel_analysis_report_for_company7` | 해지 완료 → 즉시 삭제 가능 |
| `fetch temporary_ats_sessions from production` | 매시 | `app2_entry_interview_prod.temporary_ats_sessions` | **소비자를 조사한 뒤** 삭제 후보(미검증) |

transferConfig ID는 2026-08-05 세션에서 취득 완료(`bq ls --transfer_config --transfer_location=asia-northeast1`로 다시 취득 가능).

## 설계

### 모델 구성과 데이터 플로

```
base(external_query, 매일 6:30 dbt run으로 갱신)
├── base_temporary_ats_sessions   ★신규(id, compound_id, created_at)
├── base_users / base_jobs / base_job_applicants / base_interview_sessions(기존)
└── base_interview_reports(기존)

int
└── agg_company2_funnel_users ★신규
    소스: action_logs source(int/sources.yml 기존 정의) + 위의 base 군
    입도: ats_id × job_code, 매번 로그 전체 이력에서 완전 재구축
    템플릿: agg_company14_funnel_users(차이점: ① ats_id 해석 ② tutorial 도선 ③ 스마트폰 실시 플래그)

provide(커넥티드 시트 제공면)
├── funnel_report_for_company2 ★신규: 주간 집계 + 스마트폰 열
└── report_for_company2        ★신규: wt_report_for_company 필터(report_for_company10과 같은 형태)
```

- ats_id 해석은 현행 4단 COALESCE를 답습: 로그 직접 기록 → interview_sessions → job_applicants → temporary_ats_sessions. 라이브 external_query가 아니라 base 테이블 참조로 변경(`ref()`로 동일 run 안의 실행 순서 보장)
- 옛 `user_funnel_summary`는 삭제하지 않고 아카이브로 방치(비용이 거의 0, 대조용)
- `report_for_company2`의 URL 2열은 가동 중인 쿼리 본문(2026-08-16에 `bq show --transfer_config`로 취득)을 따른다:
  학생용 = `/feedback-report/custom/company2/[sessionId]?company_code=&job_code=`,
  기업용 = `/company-report/custom/company2/[sessionId]?company_code=&job_code=`.
  ※`bigquery/` 아래의 버전 관리 파일은 URL 형식·내부 사용자 제외 여부가 어긋난 오래된 내용(비교 기준으로 삼지 않는다)
- 옛 report는 `app2_entry_interview_reformatted.base_report_for_company` 참조 → dbt 버전은 `wt_report_for_company` 참조로 변경. **열의 완전 대응은 구현 시 검증**(학창 시절 주력 활동/강점/약점의 평가 열 이름)

### agg_company2_funnel_users 열 사양

**이어받음(로직 동일)**: `ats_id` / `job_code` / `first_access_at` / `device_type`(첫 접속 단말) / `reached_login_before`(`/`, `/sign-in`, `/loginless`) / `reached_login_after`(`/interview-setup/tutorial/enter-name`) / `reached_mobile_info` / `reached_setup`(camera-check) / `reached_tutorial` / `session_ids` / `is_submitted`

**수정(스마트폰 누락의 본 수정)**:
- `reached_interview_1st` / `reached_interview_2nd`: regexp를 `/interview/(?:mobile/)?(?:ap/)?custom/[^/]+/([a-f0-9]{8}-...)`로 변경

**추가(스마트폰 효과 측정)**:
- `reached_interview_mobile`: `REGEXP_CONTAINS(path, r'/interview/mobile/(?:ap/)?custom/[^/]+/{uuid}')`(태블릿 포함·라우트 기반)
- `reached_interview_pc`: `REGEXP_CONTAINS(path, r'/interview/(?:ap/)?custom/[^/]+/{uuid}')`(mobile은 포함하지 않음)
- `devices_used`: 이용 단말 종류의 배열(company14와 같은 이름·같은 형태)

**내부 사용자 제외**: `@company1.jp` / `@company2.jp`(base_users 참조)

### funnel_report_for_company2 열 사양

주간(월요일 시작) × job_code. 현행 8단계의 count/rate를 **열 순서 그대로 유지**하고 맨 뒤에 추가(시트의 기존 참조를 깨지 않는다):

| 추가 열 | 의미 |
|---|---|
| `count_interview_mobile` / `rate_interview_mobile` | 스마트폰 화면에서 면접한 인원 / 지원자 대비 |
| `share_mobile_among_interviewed` | 면접 실시자 중 스마트폰 비율 |
| `count_interview_pc` | PC 화면에서 면접한 인원 |
| `count_submitted_mobile` | 스마트폰 면접으로 제출까지 도달한 인원 |
| `count_first_access_mobile` | 첫 접속이 스마트폰인 지원자 수(잠재 수요) |

### 전환·삭제 절차

**Phase 1: dbt 모델 추가(PR → main 머지)**
- 4개 모델 + schema yml을 추가. 머지 후 다음 날 아침 6:30부터 provide에 출력 시작
- 옛 예약 쿼리는 전부 가동 상태 그대로(대상이 다른 데이터셋이라 충돌 없음)

**Phase 2: 대조 검증(병행 가동 2~3일)**
- funnel: 주간 입도로 dbt 버전 vs 옛 버전을 대조. 차분이 「스마트폰 면접자 추가」「device_type 동결 해제」뿐인지 확인
- report: 열 단위로 완전 일치를 확인(소스를 변경하므로)

**Phase 3: 커넥티드 시트 연결 교체**
- funnel / report 시트의 참조 대상을 `report_for_company.*` → `app2_entry_interview_prod_provide.*`로(submitted의 선례를 따름)
- CS에 공지: 참조 대상 변경, 갱신 시각이 6:00·9:20 → 6:30경으로 바뀜(Excel 송부 운영에는 영향 없음)

**Phase 4: 옛 예약 쿼리 정지 → 삭제**
- funnel 2개 + 매시 report: 먼저 disable, 1~2주 문제없으면 삭제
- submitted + adhoc 3개 + company7 funnel: 즉시 삭제 가능
- `fetch temporary_ats_sessions from production`: 소비자 조사 후 판단
- 버전 관리 파일 뒷정리: `bigquery/app2_analytics/`·`bigquery/report_for_company/funnel_analysis_report_for_company2.sql`·`report_for_company2.sql`을 삭제
- **2026-08-05의 미커밋 편집(bigquery/ 아래의 잠정 수정)은 폐기**

### 테스트·검증

- dbt schema 테스트: company14의 yml을 따라 `not_null`(ats_id, job_code, week_start), ats_id × job_code의 복합 unique
- PR 전에 로컬에서 dbt build 실행 확인(dbt 스킬의 규약을 따름)
- 로직 검증(regexp·주간 실수)은 2026-08-05에 BQ 실측 완료. dbt화 후의 수치 일치는 Phase 2에서 확인

## TODO 관리

### Phase 1: dbt 모델 구현
- [ ] 2026-08-05의 bigquery/ 미커밋 편집을 폐기
- [ ] `base_temporary_ats_sessions` 추가(+ schema yml)
- [ ] `agg_company2_funnel_users` 추가(+ schema yml)
- [ ] `funnel_report_for_company2` 추가(+ schema yml)
- [ ] `report_for_company2` 추가(+ schema yml, wt_report_for_company의 열 대응을 검증)
- [ ] 로컬 dbt build로 실행 확인
- [ ] PR 생성(draft) → 리뷰 → 머지

### Phase 2: 병행 가동 검증
- [ ] funnel 주간 대조(차분이 의도한 곳뿐인지)
- [ ] report 열 단위 대조

### Phase 3: 시트 연결 교체
- [ ] funnel 시트 참조 대상 변경
- [ ] report 시트 참조 대상 변경
- [ ] CS 공지

### Phase 4: 옛 자산의 정지·삭제
- [ ] 즉시 삭제 대상(submitted / adhoc×3 / company7 funnel)을 삭제
- [ ] funnel 2개 + 매시 report를 disable
- [ ] `fetch temporary_ats_sessions`의 소비자 조사
- [ ] 1~2주 후 disable 대상을 삭제
- [ ] bigquery/ 아래의 옛 SQL 파일 삭제 PR

## 참조 정보

- company14 funnel(템플릿): `dbt/models/int/agg_company14_funnel_users.sql`, `dbt/models/provide/funnel_report_for_company14.sql`
- 같은 형태의 report 모델: `dbt/models/provide/report_for_company10.sql`
- action_logs source 정의: `dbt/models/int/sources.yml`
- 옛 쿼리의 버전 관리: `bigquery/app2_analytics/`, `bigquery/report_for_company/`
- dbt 실행 기반: Cloud Scheduler `dbt-run-production`(6:30 JST) → Cloud Run Job
- 메모리: `project_company2_mobile_release.md`(스마트폰 개방의 실측값·계측 방법)
