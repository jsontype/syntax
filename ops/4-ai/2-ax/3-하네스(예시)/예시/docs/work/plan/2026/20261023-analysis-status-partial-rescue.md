# 리포트의 분석 상태와 일부 누락 구제 설계·구현 계획

작성일: 2026-10-23
최종 갱신: 2026-10-27
상태: 진행 중

## 이 파일의 역할

- 상류: `research/2026/20261023-analysis-status-partial-rescue.md`, `discussion/2026/20261023-analysis-status-partial-rescue.md`
- 관련: 후처리 배치 PR #5879
- 정본 리포지토리: app1-frontend(ai-backend에도 걸침)

## 전제

후처리 배치는 지원자용 리포트의 `session_evaluations`가 0건인 면접만 구제할 수 있고, 섹션이나 발언 목록이 일부 빠진 리포트는 완성 상태로 남는다. 생성 상황을 DB에 남기고, 일부 누락은 부족한 부분만 분석해서 채운다. 전부 2026-11-11 릴리스(두 리포지토리 모두 `release/20261111`. 2026-10-27에 11/04에서 변경).

따르는 결정: D-1~D-17.

스코프 밖: 종합 평가(`overall_evaluations`), 재분석 버튼·운영 스크립트의 동작, 결과 화면의 report-status API, 열을 추가하기 전 리포트의 다시 채우기, 품질 모니터의 저장 위치, 합성 성공 시 `video_skip_reason`을 NULL로 되돌리는 것(D-18, 미결).

## 설계

### 용어

| 용어 | 의미 |
| --- | --- |
| 만들어져야 할 섹션 | YAML의 `sections`와, 대화 로그에서 지원자가 발언한 섹션 양쪽에 들어가는 것(research §2) |
| 부족한 부분 | 만들어져야 할 섹션 중 삭제되지 않은 `session_evaluations`가 없는 것, 그리고 삭제되지 않은 `dialogue_evaluations`가 없는 것 |
| 일부 분석 | 부족한 부분만 분석해서 채우는 generate. 구제 배치만 사용한다 |

### 데이터

migration: `add_analysis_status_and_report_skip_reason`(app1-frontend의 Prisma). 3개 열 모두 NULL 허용·기본값 없음이며, 기존 행은 NULL 그대로(D-8). 동영상의 `video_skip_reason`은 별도 migration `add_video_skip_reason_to_interview_sessions`(D-17, 2026-10-28에 추가).

| 테이블 | 열 | 타입 | 값 | 쓰는 주체·시점 |
| --- | --- | --- | --- | --- |
| `interview_sessions` | `report_skip_reason` | `VarChar(50)` | `insufficient_answered_turns` / NULL | ai-backend의 리포트 계열 4개 API가 진입부에서 3왕복 미만으로 판정했을 때 |
| `interview_sessions` | `video_skip_reason` | `VarChar(50)` | `insufficient_chunks` / NULL | ai-backend의 동영상 합성 API가 GCS의 청크 목록 0건으로 `skipped`를 반환하기 전(D-17) |
| `feedback_reports` | `analysis_status` | `VarChar(20)` | `completed` / `partial` / NULL | ai-backend가 지원자용 리포트(라이트는 발언 목록)를 저장하는 트랜잭션 안, `commit` 직전 |
| `interview_reports` | `analysis_status` | `VarChar(20)` | `completed` / NULL | ai-backend가 면담 요약을 저장하는 트랜잭션 안, `commit` 직전 |

- 타입은 `finish_type`에 맞춘 `VarChar`. 채택하지 않은 안: Prisma의 enum(ai-backend의 SQLAlchemy에도 enum 정의가 필요)
- `analysis_status`는 저장과 같은 트랜잭션에서 쓴다. 채택하지 않은 안: `commit` 후 별도 트랜잭션에서 쓴다(그 사이에 프로세스가 멈추면 행이 있는데 NULL인 채로 남음)
- `report_skip_reason`·`video_skip_reason` 쓰기에서 `interview_sessions.updated_at`은 평소대로 갱신한다(D-16). dbt 전환은 별도 PR
- ai-backend의 SQLAlchemy 모델(`app/models/interview_session.py`·`feedback_report.py`·`interview_report.py`)에 같은 열을 추가한다
- `prisma/README.md`의 ER 다이어그램은 대상 테이블이 나오는 모든 곳에 열을 추가한다

### ai-backend

#### 1. 스킵 기록

`has_enough_answered_turns`가 false인 4곳(research §5)에서 `skipped`를 반환하기 전에 `interview_sessions.report_skip_reason`을 `insufficient_answered_turns`로 설정하고 `commit`한다. 쓰기는 `app/services/answered_turns.py`에 함수 1개를 추가하고, 4곳은 그것을 호출하기만 한다. 품질 모니터는 3왕복 판정이 `dry_run` 분기보다 앞에 있으므로 `request.dry_run`일 때는 쓰지 않는다(`dry_run`은 DB에 쓰지 않는다는 약속).

동영상(D-17): 합성 API `app/api/v1/concatenate_videos.py`가 청크 목록 0건으로 `skipped`를 반환하기 전에 `interview_sessions.video_skip_reason`을 `insufficient_chunks`로 설정하고 `commit`한다. 쓰기는 `app/services/concatenate_videos.py`에 같은 형태의 함수 1개를 추가한다. 합성에 성공했을 때는 건드리지 않는다. SQLAlchemy 모델에도 열을 추가한다.

#### 2. 부족한 부분 판정

`app/services/feedback_report/`에 판정 메서드를 1개 두고, generate·update·일부 분석이 같은 것을 사용한다.

- 입력: 같은 DB 세션, `feedback_reports.id`, 만들어져야 할 섹션(키 배열)
- 출력: 부족한 섹션의 키 배열과, 발언 목록이 부족한지 여부
- 만들어져야 할 섹션의 계산은 `base_analyzer.py:300` `_get_valid_sections`와 같은 규칙. 규칙을 함수 하나로 분리해 분석과 판정 양쪽에서 호출한다
- 대조는 `session_evaluations.state`(일본어명)와 `INTERVIEW_SECTIONS.get(key)["name"]`을 `deleted = false`인 행만으로, 이름의 집합으로 비교한다(같은 일본어명의 키가 여러 개 있는 버전이 있기 때문)
- 판정 전에 `db.flush()`한다(`autoflush=False`이므로 flush하지 않으면 같은 트랜잭션에서 넣은 행이 보이지 않음. research §2)
- `analysis_status`는 부족한 부분이 없으면 `completed`, 있으면 `partial`

#### 3. 지원자용 리포트 저장(generate·update)

- `generate_and_save_report`와 `update_report`에서, 행을 쓰고 `flush`한 뒤 `commit` 전에 2의 판정으로 `feedback_reports.analysis_status`를 쓴다. 예외로 `rollback`한 경우에는 아무것도 쓰지 않는다(D-1)
- `_insert_or_update_session_evaluation`의 기존 행 검색에 `deleted = false`를 추가한다. 논리 삭제된 행은 갱신하지 않고 새 행을 넣는다(판정이 `deleted = false`로 보기 때문에 논리 삭제된 행을 갱신해도 계속 부족한 상태가 됨)
- 강점(`user_competencies`)의 연결(D-14): `postprocess_competency`가 반환하는 각 요소에 섹션 키(`section`)를 추가하고, `main.py`의 저장은 그 키로 `_insert_or_update_session_evaluation`이 반환한 id를 찾는다. `sessionEvaluationId`는 GCS의 `analysis_result.json` 형태를 바꾸지 않기 위해 남긴다(dbt는 JSON 전체를 읽음. `dbt/models/int/sources.yml:50`)

#### 4. 라이트 플랜(`evaluate/dialogue`)

발언 목록을 저장하는 트랜잭션에서 `feedback_reports.analysis_status`를 `completed`로 설정한다(D-10). 이미 발언 목록이 있어 `skipped`를 반환하는 경로에서는 쓰지 않는다.

#### 5. 면담 요약

`summarize_interview`에서 요약을 쓴 뒤 `commit` 전에 `interview_reports.analysis_status`를 `completed`로 설정한다. 요약이 이미 있어 만들지 않고 반환하는 경로에서는 쓰지 않는다.

#### 6. 일부 분석

- `POST /api/feedback_report/generate/`의 request에 `partial: bool = False`를 추가한다. update에는 추가하지 않는다(D-11)
- `partial`이 true일 때
  - `feedback_reports`가 없으면 부족한 부분이 전부이므로 일반 generate와 같은 동작이 된다
  - 있으면 2의 판정으로 부족한 부분을 구한다. 없으면 `analysis_status`를 `completed`로 설정해 `commit`하고, 분석하지 않고 반환한다
  - 버전은 기존 `feedback_reports.analysis_version`을 사용한다(NULL이면 request의 `prompt_version`). `analysis_version`은 덮어쓰지 않는다. 채택하지 않은 안: request의 버전을 사용(리포트 하나 안에서 버전이 섞임)
  - 부족한 섹션만 분석한다. 발언 목록이 부족할 때만 답변의 적확성 분석을 돌려 `dialogue_evaluations`를 만든다
  - 추가한 섹션의 `user_competencies`는 그 섹션 행에 연결된 기존 행을 물리 삭제한 뒤 넣는다(D-5. 부족한 섹션에는 보통 기존 행이 없음)
  - GCS / S3의 `analysis_result.json`은 user_id 하위를 날짜를 넘어 검색해 기존 파일을 읽고(여러 개면 최신), `sessionEvaluations`는 `state` 기준으로, `dialogueEvaluation`은 만들었을 때만, `userCompetencys`는 추가한 섹션분만 교체해 같은 키에 다시 쓴다. 찾지 못하면 오늘 키에 저장한다. 찾았지만 읽을 수 없거나 추가할 수 없는 형태일 때, 그리고 목록 조회 자체가 실패했을 때는 저장을 건너뛴다(별도 파일을 만들면 dbt에서 같은 면접이 2건으로 보이고, 덮어쓰면 전부 갖춰진 결과가 깨지기 때문). 각 분석의 중간 결과 파일(`result_*.json`)은 평소대로 저장한다(내용은 대상 섹션분. 같은 날에 실행되면 전체 분석의 것을 덮어씀)
  - 저장 후 3과 같이 다시 판정해 `analysis_status`를 쓴다
- 분석 쪽은 `analyzer.analyze`에 「대상 섹션」과 「발언 목록을 만들지 여부」를 전달할 수 있게 하고, 각 분석 태스크의 대상 섹션을 「만들어져야 할 × 대상」으로 좁힌다. 모범 답변의 연쇄(역량 평가→개선점→모범 답변)도 같은 대상으로 돌린다. 돌리지 않는 태스크의 `result_*`는 빈 값(`{"interview_evaluation": []}`)으로 초기화해 `format_results`가 빈 값을 다룰 수 있게 한다(지금은 값이 없으면 태스크를 건너뛸 수 없음. research §2). 발언 목록을 만들지 않을 때는 `dialogueEvaluation`을 만들지 않고 저장도 건너뛴다
- 응답의 `status`는 지금과 같은 `completed`
- 채택하지 않은 안: 일부 분석용 별도 엔드포인트(진입부의 3왕복 판정·GCS 읽기가 중복됨)

### app1-frontend 구제 배치(`src/services/batch/interview-post-process.ts`)

`baseWhere`는 그대로. 각 처리에 조건을 추가한다.

| 처리 | 대상(`baseWhere`에 추가) | 호출하는 API |
| --- | --- | --- |
| 지원자용(라이트 이외) | 공통 제외에 더해, `feedback_reports`가 없거나, `analysis_status`가 NULL이고 삭제되지 않은 `session_evaluations`가 0건(D-12) | generate(전부) |
| 지원자용(라이트 이외) | 공통 제외에 더해, `feedback_reports.analysis_status`가 `partial`이고, 삭제되지 않은 `interview_reports`가 `submitted`가 아님(D-7) | generate(`partial: true`) |
| 지원자용(라이트) | 공통 제외에 더해, `feedback_reports`가 없거나, `analysis_status`가 NULL이고 삭제되지 않은 `dialogue_evaluations`가 없음 | `evaluate/dialogue` |
| 면담 요약 | 공통 제외에 더해, 삭제되지 않은 요약을 가진 삭제되지 않은 `interview_reports`가 없음(지금 조건) | 지금 그대로 |
| 동영상 | `video_skip_reason`이 NULL(D-17). `video_url`이 비어 있다는 조건은 지금 그대로 | 지금 그대로. 응답 내용은 보지 않음 |

- 공통 제외: `report_skip_reason`이 NULL이 아닌 면접(D-6). Prisma에서는 `reportSkipReason: null`
- 제출 완료 제외는 일부 누락 대상에만 붙인다(D-7). Prisma에서는 `interviewReports: { none: { deleted: false, reportSubmissionState: 'submitted' } }`. 전체 분석·전사·면담 요약은 제출 상태를 보지 않는다(지금까지와 동일)
- 「`feedback_reports`가 없음」은 `feedbackReport: { is: null }`. 논리 삭제된 `feedback_reports`는 「없음」에 포함하지 않는다(지금 조건과 동일)
- 지원자용은 행이 있고 NULL이면서 섹션이 1건 이상이거나 `completed`인 것을 대상으로 하지 않는다(D-8). 지금의 「`session_evaluations`가 0건」 조건은 위의 2개 행으로 대체한다
- 면담 요약은 `analysis_status`를 보지 않고 지금의 「요약이 없음」을 유지한다. 열을 추가하기 전에 만들어진 요약 있는 행은 NULL이므로 `analysis_status`로 보면 대상에 들어가 버린다(D-8)
- 종합 평가는 호출하지 않는다(D-9)
- `partial`을 보내기 위해 ai-backend의 openapi에서 `src/types/typescript-axios`를 다시 생성한다(`pnpm generate-api`와 같은 generator. 과거의 `chore(types)` 커밋과 같은 방식). 입력은 일부 분석 브랜치에서 `app.openapi()`를 dump한 JSON 파일이면 된다

### PR 분할 방법과 릴리스 순서

1 PR = 1개의 변경 이유로 나누고, 의존하는 것은 앞 단계 브랜치에서 딴다(순서대로 머지해도 충돌하지 않음).

| 순서 | PR | 리포지토리 | base | 내용 |
| --- | --- | --- | --- | --- |
| 1 | #6047 | app1-frontend | `main` | 작업 문서(본 plan 포함 3개) |
| 2 | #6038 | app1-frontend | `release/20261111` | Prisma의 migration·schema·README(§데이터) |
| 3 | ai-backend #2499 | ai-backend | `release/20261111` | 3왕복 미만이라 리포트류를 만들지 않은 이유의 기록(§1) |
| 4 | ai-backend #2500 | ai-backend | 3의 브랜치 | `analysis_status` 판정과 쓰기(§2~5. 강점 연결은 포함하지 않음) |
| 5 | ai-backend #2501 | ai-backend | 4의 브랜치 | 강점 연결의 기존 버그 수정(D-14) |
| 6 | ai-backend #2502 | ai-backend | 5의 브랜치 | GCS / S3 키 조립 정리(동작은 바꾸지 않음) |
| 7 | ai-backend #2503 | ai-backend | 6의 브랜치 | generate의 `partial`(§6) |
| 8 | #6048 | app1-frontend | 2의 브랜치 | 구제 배치에서 스킵된 것을 리포트 계열 대상에서 제외 |
| 9 | #6049 | app1-frontend | 8의 브랜치 | 구제 배치가 `partial` 면접에 부족한 부분만 만들게 함(제출 완료는 제외. 생성 클라이언트 재생성 포함) |
| 10 | #6050 | app1-frontend | `release/20261111` | dbt의 면접 시간을 `started_at` / `ended_at`에서 산출(D-16). 반영 시 `base_interview_sessions+`의 full refresh 필수 |
| 11 | #6053 | app1-frontend | `release/20261111` | `video_skip_reason`의 migration·schema·README(D-17). 2와는 별도 migration이며, 순서에 관계없이 적용 가능 |
| 12 | ai-backend #2506 | ai-backend | `release/20261111` | 합성 API가 `skipped`를 반환하기 전에 `video_skip_reason`을 씀(D-17) |
| 13 | #6054 | app1-frontend | 11의 브랜치 | 구제 배치가 `video_skip_reason`이 있는 면접을 동영상 대상에서 제외(쓰기는 하지 않음) |

릴리스 당일의 순서(D-13):
1. app1-frontend를 배포한다. migration은 직전 커밋과의 차분에 `prisma/`가 있으면 자동으로 실행된다(`cloudbuild/web.yaml:329`. 실행되지 않으면 `_FORCE_MIGRATION=true`)
2. 전체 환경(dev·staging·운영의 각 테넌트)에서 migration 잡의 완료를 확인한다
3. ai-backend를 배포한다. 먼저 나가면, 열을 추가한 모델로 `interview_sessions`를 읽는 면접 중 API도 실패한다(12의 합성 API도 동일. 11의 migration이 먼저)
4. 구제 배치의 #6049는 ai-backend #2503보다 뒤에 배포한다. 먼저 나가면 ai-backend가 `partial`을 버려 전체 분석이 된다

## TODO

### Step 1: FE-1 열 추가(app1-frontend #6038)

- [x] `prisma/schema.prisma`에 3개 열, migration 작성(prisma skill에 따름)
- [x] `prisma/README.md`의 ER 다이어그램·열 설명 갱신(대상 테이블이 나오는 모든 곳. 열 설명 표에는 대상 테이블이 없으므로 ER 다이어그램 5곳)
- [x] 확인: `prisma validate`·`prisma generate`·type-check·format 통과(2026-10-26). 로컬 DB 적용은 미실시(migration은 NULL 허용 ADD COLUMN 3개뿐)

### Step 2: BE-1 상태 기록(ai-backend #2499·#2500·#2501)

- [x] SQLAlchemy 모델에 3개 열
- [x] `report_skip_reason`을 쓰는 함수와 4곳의 호출(`dry_run`은 제외). `updated_at`은 평소대로 갱신(D-16)
- [x] 만들어져야 할 섹션의 규칙을 분리하고, `_get_valid_sections`와 판정 양쪽에서 사용
- [x] 부족한 부분의 판정 메서드(flush → `deleted = false`인 행을 이름 집합으로 대조)
- [x] generate·update·`evaluate/dialogue`·면담 요약에서 `analysis_status`를 씀. `_insert_or_update_session_evaluation`에 `deleted = false`
- [x] 강점 연결을 섹션 키로 변경
- [x] 확인: pytest 7358건 통과(2026-10-26). 관점은 모두 테스트 있음

### Step 3: BE-2 일부 분석(ai-backend #2502·#2503)

- [x] request에 `partial`
- [x] `analyzer.analyze`에 대상 섹션과 발언 목록 유무. 돌리지 않는 태스크의 빈 값 초기화
- [x] 부족한 부분만 저장, `user_competencies`는 지운 뒤 넣기, `analysis_version`은 기존 것 사용, GCS / S3의 `analysis_result.json`은 기존 것에 추가해 같은 키에 다시 쓰기, 다시 판정해 상태 쓰기
- [x] 확인: pytest 7420건 통과(2026-10-26). 관점은 모두 테스트 있음

### Step 4: FE-2 구제 배치(app1-frontend #6048·#6049)

- [x] 생성 클라이언트를 다시 생성해 `partial`을 반영(`applicantSpokenAt`도 동시에 들어감)
- [x] `processFeedbackReports`의 조건을 교체하고, `partial` 면접에 `partial: true`를 전송
- [x] 지원자용·면담 요약에 `report_skip_reason` 제외를 추가(동영상은 제외). 일부 누락 대상에만 `submitted` 제외를 추가
- [x] 확인: vitest(면접 상태별 대상·전송하는 request), type-check·lint 통과(2026-10-26)

### Step 5: 마무리

- [x] 각 PR을 `/review` 절차로 리뷰(재분할 전 4개는 2026-10-26, 재분할 후 app1-frontend 4개는 2026-10-27)
- [x] 재분할 후 ai-backend 5개를 `/review` 절차로 리뷰하고 지적을 반영(2026-10-27)
- [ ] QA 관점: 3왕복 미만 면접에서 열이 들어가고 배치가 가져가지 않음 / 섹션을 누락시킨 리포트가 `partial`이 되고, 배치 후 부족한 섹션만 늘어남 / generate만 실패한 면접(품질 모니터 행 있음)이 전부 분석됨 / 제출 완료는 가져가지 않음 / 라이트는 `completed`
- [ ] 릴리스 당일의 순서(위의 「PR 분할 방법과 릴리스 순서」)

### Step 6: 동영상 스킵(app1-frontend #6053·#6054, ai-backend #2506)

- [x] `interview_sessions.video_skip_reason`의 migration·schema·ER 다이어그램 2곳(#6053, 2026-10-28)
- [x] ai-backend: SQLAlchemy 모델에 열, 합성 API가 `skipped`를 반환하기 전에 쓰는 함수와 호출, 테스트(#2506, 2026-10-28)
- [x] 구제 배치: `processVideos` 대상에 `videoSkipReason: null`을 추가하기만 함(#6054를 축소. 2026-10-28 설계 변경 전에는 배치가 쓰고 있었음)
- [x] 확인: 각 PR을 `/review` 절차로 리뷰(2026-10-28)
- [ ] QA 관점: 녹화 청크가 없는 면접(카메라 없이 종료 버튼)에서 열이 들어가고, 배치가 동영상 합성을 요청하지 않음 / 청크가 있는 면접에서는 열이 NULL인 채로 동영상이 만들어짐

## 참조

- ai-backend: `app/api/v1/feedback_report.py`, `app/services/feedback_report/main.py`·`analyzer.py`·`analyzers/base_analyzer.py`, `app/utils/analyzed_data_postprocessor/main.py`, `app/services/answered_turns.py`, `app/api/v1/concatenate_videos.py`, `app/services/concatenate_videos.py`, `app/api/v2/feedback_report/dialogue_evaluations/main.py`, `app/services/v2/feedback_report/dialogue_evaluations/main.py`, `app/services/interview_summary/main.py`, `app/api/v1/interview_summary.py`, `app/api/v1/quality_monitor/main.py`, `app/services/quality_monitor_service/main.py`, `app/core/database.py`
- app1-frontend: `src/services/batch/interview-post-process.ts`, `prisma/schema.prisma`, `cloudbuild/web.yaml`, `dbt/models/int/sources.yml`
