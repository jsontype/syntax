# company16 퍼널 리포트 dbt화 설계·구현 계획

작성일: 2026-10-06
최종 갱신: 2026-10-06
상태: 진행 중

## 이 파일의 역할

- 상류: `discussion/2026/20261006-company16-funnel-dbt.md`
- 본 PR: #5814
- 관련: PR #5419(company3판), `dbt/models/provide/funnel_report_for_company3.sql`

## 전제

company16용 주간 퍼널 리포트를 dbt 모델로 추가한다. 동선 스텝은 D-1에 따라 job_route_urls에서 도출하고, 출력은 D-2에 따라 가로형과 세로형 2개를 낸다. 상대측에 넘기는 2개의 컬럼명은 D-3에 따라 일본어로 한다.
스코프 외: 타사로의 확대 적용(company_code의 var화는 확대 적용 시 판단), 문항별 소요 시간.

## 설계

### 용어

- Route Plan: 모집별 동선 정의. `job_route_urls`에 step_order 순의 URL을 갖는다. 지원자용 URL의 `{step_access_uid}`는 행마다의 불투명 식별자
- 현행 동선: `job_route_urls.deleted = false`인 행. 관리 화면에서 편집하면 옛 행은 논리 삭제된다

### 데이터

| 모델                            | 계층    | 역할                                                                                                       |
| ------------------------------- | ------- | ---------------------------------------------------------------------------------------------------------- |
| `base_job_route_urls`           | base    | job_route_urls의 1:1 추출(external_query). `step_access_uid`는 uuid 타입이므로 text로 캐스트               |
| `x_company16_page_transitions`    | int     | company16의 page-transition을 쿼리 문자열 제거·job_code 정규화·테스트 사용자 제외한 상태로 1회만 읽는다    |
| `agg_company16_funnel_users`      | int     | user_id × job_code. 첫 접속·단말·mic/speaker·면접 시작(session_id 포함 URL)·제출·응시 불가 화면            |
| `agg_company16_route_step_reach`  | int     | user_id × job_code × step_order. 현행 동선 각 스텝의 도달(미도달 행도 가짐)                                |
| `funnel_steps_for_company16`      | provide | 주 × 모집 × 스텝(세로형). 지원자 대비 비율과 직전 스텝 대비 비율                                           |
| `funnel_report_for_company16`     | provide | 주 × 모집(가로형). 동선 스텝은 flow_step_type으로 묶는다                                                   |
| `funnel_pages_for_company16`      | provide | 정규화 경로별 주간 히트(동선 밖 이탈을 잡는 안전망)                                                       |

동선 URL → 정규식은 매크로 `route_url_to_regex`에 둔다(확대 적용 시 재사용).
끝 슬래시 제거, `{step_access_uid}`는 실제 값, 다른 플레이스홀더는 1개 세그먼트 임의, `/interview/` 아래는 `/interview/mobile/`도 동일하게 간주, 하위 경로 도달을 포함한다.

- 채택하지 않은 안: 동선 URL 대조를 provide 계층에서 수행. int에 두는 편이 가로형·세로형 양쪽에서 재사용할 수 있다
- 채택하지 않은 안: AI 면접 시작 판정도 동선 URL(`/interview/trial-part-time`)로 수행. 중계 페이지(check-job-state)를 거치기만 해도 도달이 되므로, base_jobs.interview_url로 조립한 session_id 포함 URL로 판정한다
- 채택하지 않은 안: 가로형의 동선 컬럼을 경로 직접 기재로 만들기(D-1에서 기각)

- `base_job_route_urls`에 `base_jobs`로의 relationships 테스트는 붙이지 않는다. 2개의 external_query는 실행 시각이 어긋나, 그사이에 생성된 모집의 동선 행이 불일치가 된다. 운영의 `dbt build`는 테스트 실패 시 하류를 건너뛰므로 company16의 6개 모델이 그날 모두 멈춘다(2026-10-06 시점 운영 데이터에서 1,056행 중 34행이 당일 생성 모집 3건으로 불일치). 정합성은 DB 쪽 외래 키로 담보된다
  - 채택하지 않은 안: `severity: warn`으로 남기기. 경고가 일상적으로 나올 뿐, 감지하고 싶은 사건이 없다

### 판정의 전제(운영 로그·DB에서 확인한 사실)

- company16의 `job_route_urls`: 2개 모집 × 7스텝이 현행. movieSeminar → form → aiInterview(enter-name) → camera-check → interview → form → ending
- `/entry-form/{step_access_uid}`의 실제 경로는 행의 `step_access_uid`와 일치한다(면접 전 폼 4명 / 면접 후 0명을 구별할 수 있었다)
- action-log에 `ats_id`는 없다(ATS 연동 없음). 퍼널 키는 user_id
- `/controller/entry` `/controller/next`는 이동 허브이며, 반드시 직후에 실제 화면 이동이 기록된다. 계측하지 않는다
- 이용자의 메일 도메인: gmail.com / icloud 등 일반 도메인과, company16.example·company1.jp(제외). `vendor.example.net`은 1명이며 신원 불명이므로 제외하지 않는다

## TODO

### Step 1: 모델 추가(본 PR)

- [x] base 1개·매크로 1개·int 3개·provide 3개와 schema yml
- [x] `dbt parse` / 운영 프로파일로 compile / 7개 모두 BigQuery dry run validated(agg 계열 약 2.0GB, pages 약 1.5GB)
- [x] 세로형·가로형을 운영 로그로 라이브 실행해, 스텝 순으로 단조 감소하는 것을 확인(결과는 PR 본문)
- [x] `sqlfmt --check` / `quality-gate.sh` 통과
- [x] PR 생성(base: main. dbt는 릴리스 편에 타지 않고 main 머지 후의 일일 run에서 반영) → #5814(draft)
- [x] 머지 후: 운영 dbt run 성공 확인(2026-10-06, 122개 모델 성공) → 로컬에서 `dbt test` 39건 PASS(운영 잡은 `dbt run`이라 테스트를 실행하지 않음)

### Step 2: 상대측용으로 컬럼명 일본어화(D-3)

- [x] `funnel_report_for_company16` / `funnel_steps_for_company16`의 컬럼명을 일본어로 한다. yml은 `quote: true`와 명시적 테스트명(company3 문항 리포트와 같은 작성법)
- [x] 모집은 job_code가 아니라 모집명(base_jobs.job_title)으로 내보낸다
- [x] 상대측에 의미 없는 컬럼 삭제: 시작하며(현행 동선에 없어 항상 0), 로그인 화면, 모집 기간 외, 갱신 일시, 동선 URL, flow_step
- [x] 세로형의 스텝은 모집 내 일련번호로 다시 매기고, 제목이 빈 화면에 「카메라 확인」「AI 면접(본 면접)」을 보충한다. 스텝 종류도 일본어로 한다
- [x] 주의 종료일은 다음 주 월요일이 아니라 일요일로 한다(상대측이 읽는 날짜로 자연스러운 형태)
- [x] 비율은 소수 셋째 자리에서 반올림한다(시트에서 퍼센트 표시로 했을 때 소수 첫째 자리까지 나옴)
- [x] 운영 데이터로 라이브 실행해, 영어판의 머지 완료 테이블과 숫자가 일치하는 것을 확인
- [ ] PR 생성(base: main) → 머지 → 운영 run 후에 커넥티드 시트를 만들어 company16 담당에게 공유. 넘기는 것은 이 2개뿐(pages와 int는 사내용)
- 채택하지 않은 안: 컬럼명 대응표를 시트에 별도로 첨부. 컬럼명 자체를 읽을 수 있는 편이 운용이 가볍다

### Step 3: 확대 적용(별도 PR)

- [ ] Route Plan을 가진 타사(company8 / company2-ap / company48 등)에 `route_url_to_regex`를 사용해 확대. company_code를 var화해 공통 모델로 할지 판단
- [ ] Route Plan이 없는 기업(company3 / company14)과 provide 계층의 컬럼 구성을 맞추는 방법을 결정

## 참조

- `dbt/models/provide/funnel_report_for_company3.sql`(고정 경로 방식의 선행 구현)
- `dbt/models/base/base_jobs.sql`(external_query 작성법)
- `src/utils/route-urls.ts:17`(`{key}` 플레이스홀더의 해석 규칙)
- `prisma/schema.prisma:232`(JobRouteUrl 모델)
