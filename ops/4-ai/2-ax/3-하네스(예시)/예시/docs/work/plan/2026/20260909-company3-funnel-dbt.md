# company3용 퍼널 리포트 dbt화 작업 기록

작성일: 2026-09-09
최종 갱신: 2026-09-09
상태: 구현 중(PR 작성까지)

## 개요

company2 퍼널의 dbt 이관(PR #5207)을 참고해, company3용 주간 퍼널 리포트를 dbt 모델로 신설한다.
company3에는 옛 BQ 스케줄 쿼리의 퍼널이 존재하지 않고(`create report_for_company3`만 가동), 신규 추가이므로 호환성 제약은 없다.
다른 주요 이용 기업으로의 횡전개는 이 PR 뒤에 따로 모아서 한다.

## 산출물

| 모델 | 층 | 내용 |
|---|---|---|
| `agg_company3_funnel_users` | int | user_id × job_code 단위의 도달 플래그. ats_id는 속성 |
| `funnel_report_for_company3` | provide | 주간 × job_code의 도달 수 · 도달률(커넥티드 시트용) |
| `funnel_pages_for_company3` | provide | 정규화 경로별 주간 히트(퍼널 정의 밖의 이탈을 잡는 세이프티 네트) |

## 설계 판단(운영 로그 실측에 기반)

- **키는 user_id**(company2의 ats_id 방식이 아니다). company3은 ATS3 로그인리스 동선(2026-06-24~, `/loginless` → `enter-name-loginless`)과 옛 로그인 동선(`/sign-in` → `enter-name-with-birthday`)이 병존하며, 로그인리스 지원자에게도 user_id가 반드시 붙는다(ats_id 보유 1927명 = user_id 보유). ats_id 키로는 옛 동선의 지원자(camera-check 도달 1849명 중 142명)를 누락한다.
- **셋업 중간 화면(mic-check / speaker-check)을 개별 계측**. company14 퍼널이 camera-check → select-interviewer를 직결했기 때문에, 실제로는 camera → mic 사이의 이탈(31%)이 보이지 않았던 반성(2026-09-08 조사).
- **면접 도달은 모든 라우트**: `/interview/(mobile/)?custom/company3(_v2)?/:id`, `/v0/…`, `/v2/…`. 향후의 `/ap/`에도 전방 호환. UUID를 요구해 check-job-state를 제외.
- **job_code 정규화**: 운영 로그에 URL 붙여넣기 실수에서 비롯된 말미 쓰레기 문자(전각 공백 + 안내문)가 실제로 있으므로 `company3-<uuid>`를 추출.
- **제외 도메인**: `@company1.jp` / `@company3.example`. `@ats3.loginless.com`은 ATS3 로그인리스의 플레이스홀더이며 실제 지원자이므로 제외하지 않는다.
- `/not-found`(횟수 상한) · `/period-expired`(기간 외) 도달을 응시 불가 지표로 부가.
- `reached_interview_1st/2nd`는 `coalesce(array_length, 0)`으로 null을 내지 않는다(company2판은 미도달 행이 null).
- dbt_utils 미도입이므로 복합 키의 unique 테스트는 넣지 않았다(기존 company14 / company2도 마찬가지).

## 검증

- `dbt parse` OK, prod / dev 두 프로파일에서 compile OK(dev에서는 ats_id를 null 고정으로 분기)
- 3개 모델 모두 BigQuery dry run validated(agg 약 1.8GB / pages 약 1.2GB 스캔)
- report를 서브쿼리 결합으로 라이브 실행해, 최근 주의 수치가 monotonic하게 감소하는 것을 확인(결과는 PR 본문)
- dev AlloyDB가 정지 중이므로 `dbt run` / `dbt test`는 머지 후의 운영 실행(다음 날 아침 6:30)이 최초

## TODO

- [x] 모델 3개 + schema yml
- [x] parse / compile / dry run / sqlfmt
- [ ] PR 작성(draft)
- [ ] 머지 후: 운영 dbt run 성공 확인 → 커넥티드 시트 작성 → company3 담당자에게 공유
- [ ] 타사 횡전개(company_code를 var화해 공통 모델로 할지 검토)
