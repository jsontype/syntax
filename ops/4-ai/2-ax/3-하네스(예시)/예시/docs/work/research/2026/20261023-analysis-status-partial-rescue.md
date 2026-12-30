# 지원자용·기업용 리포트의 저장 구조와 누락이 생기는 방식 조사

작성일: 2026-10-23
최종 갱신: 2026-10-27
상태: 완료

## 이 파일의 역할

일부가 누락된 리포트를 구제 배치로 고치기 위해, 리포트가 어떻게 저장되고 어디에서 누락이 생기는지 정리한다.

- 하류: `discussion/2026/20261023-analysis-status-partial-rescue.md`
- 관련: 후처리 배치 PR #5879, #5974(app1-frontend) / ai-backend #2442, #2444

## 목적과 범위

- 밝힐 것: 지원자용·기업용 리포트의 테이블 구조, 생성과 저장의 흐름, 행이 만들어지지 않거나 일부만 만들어지는 조건, 재분석 호출자, 스킵의 판정과 기록, 구제 배치의 현재 조건
- 대상 외: LLM 출력 내용의 품질, 종합 평가의 생성 내용, 동영상 합성의 내용
- 조사 시점: app1-frontend `origin/release/20261104`(2026-10-23 시점 `630b1bb5a`, 2026-10-26 시점 `acfb16828`), ai-backend `origin/release/20261104`(`898441a70`), web은 app1 `origin/main`

## 결론

- 지원자용 리포트는 `feedback_reports` 아래에 발화 목록(1:1)·섹션 평가(1:N)·강점(섹션에 1:N)이 붙는다. 저장은 1 트랜잭션이지만 분석은 태스크×섹션으로 병렬 실행되고, 실패는 로그만 남기고 나머지로 저장하기 때문에 일부 누락이 생긴다
- 기업용 면담 요약은 섹션이 하나라도 실패하면 전체를 버리므로, 전부 있거나 전부 없거나 둘 중 하나다. 다만 제출 상태 API가 요약이 없는 `interview_reports`를 만들기 때문에, 행의 유무는 요약의 유무와 일치하지 않는다
- `feedback_reports`의 행은 generate 외에 품질 모니터도 만든다. generate가 실패해도 행이 남을 수 있다
- 결과 화면은 섹션 평가가 1건 이상 있으면 완성으로 간주한다. 구제 배치는 섹션 평가가 0건인 것만 집어낸다
- 3턴 미만 스킵은 응답의 `status`에만 남는다. `finish_type`은 탭을 닫은 면접에서는 NULL인 채다

## 사실

### 1. 테이블 구조

```
interview_sessions(면접 1건당 1행)
 ├─ feedback_reports(1:1, session_id unique) 지원자용
 │    ├─ dialogue_evaluations(1:1) 발화 목록＋발화별 평가
 │    ├─ session_evaluations(1:N) 섹션별 평가
 │    │    └─ user_competencies(1:N) 섹션에서 발견한 강점
 │    ├─ overall_evaluations(1:1) 종합 평가
 │    └─ quality_monitors(1:1) 품질 모니터
 └─ interview_reports(1:1, session_id unique) 기업용
      ├─ interview_summaries(1:N) 섹션별 요약＋「総合評価」(종합 평가) 행
      └─ interview_metric_evaluations(1:N) 지표별 평가
```

| 테이블 | 주요 컬럼 | 내용 |
| --- | --- | --- |
| `dialogue_evaluations` | `evaluation_of_dialogue`(JSON) | 전체 발화의 배열. 각 요소에 `message`·`section`·`evaluation_data`(`evaluation_score`·`feedback`. 지원자의 발화에만 값이 들어간다) |
| `session_evaluations` | `state`·`evaluation_content`(JSON) | `state`는 섹션의 일본어 이름(`INTERVIEW_SECTIONS[key].name`). JSON은 `concretenessRatings`·`ratingScales`·`competencyExplanations`·`fitExplanations`(적합도가 있는 모집만) |
| `user_competencies` | `session_evaluation_id`·`competency`·`competency_episode` | FK는 `session_evaluations`·`users` 2개(`ON DELETE RESTRICT`). 다른 곳에서 참조되지 않는다 |
| `interview_summaries` | `state`·`summary_content`(JSON) | 섹션의 일본어 이름 또는 「総合評価」(종합 평가) |

`user_competencies`는 app1-frontend `src/app/api/feedback/[sessionId]/session-evaluation/route.ts`와 web `feedback-report/session-evaluations/route.ts`가 반환하지만, 표시하는 화면은 없다.

### 2. 지원자용 리포트의 생성(ai-backend `app/services/feedback_report/`)

- 원본 데이터는 GCS의 대화 로그(`transcriptions/.../dialogue_text_log.json`, `gcs_utils.py:117`). 운영 버킷 `app2-entry-interview-prod-datalake`의 `transcriptions/`에는 삭제 규칙이 없다(soft delete 7일. gcloud로 확인)
- 섹션: YAML의 `sections`와, 대화 로그에서 지원자가 발화한 섹션 양쪽에 모두 있는 것(`analyzers/base_analyzer.py:300` `_get_valid_sections`)
- 분석은 2단 병렬. 분석 태스크(구체성·답변의 적확성·모범 답변 체인〔역량 평가→개선점→모범 답변〕, YAML에 있으면 적합도·예/아니오 질문·축별 평가)를 병렬로 돌리고(`analyzer.py:240`), 각 태스크 안에서 섹션별로 LLM을 병렬 호출한다(`base_analyzer.py:157`)
- 태스크·섹션의 실패는 로그만 남기고 삼켜 버리며, 나머지로 저장한다(`analyzer.py:306`, `base_analyzer.py:167-178`)
- 분석 결과의 속성 `result_*`는 타입 어노테이션만 있고 초기화되지 않는다(`analyzer.py:82-86`). 태스크가 돌지 않으면 `format_results`가 `AttributeError`가 된다(`analyzer.py:430-467`)
- `concretenessRatings`·`ratingScales`·`competencyExplanations` 중 하나라도 비어 있는 섹션은 행을 만들지 않는다(`analyzed_data_postprocessor/main.py` `postprocess_session_evaluations`). 구체성 점수가 0인 섹션은 `concretenessRatings`가 비게 된다(같은 파일의 `process_competency_ratings`, `analyzed_data_postprocessor/main.py:396-405`). 역량 평가 점수가 전부 0이면 `ratingScales`가 비게 된다(같은 파일의 `process_rating_scales`, `:463-500`). 행을 만들지 않고 건너뛰는 곳은 `:366`. 예/아니오로 답하는 문항이나 무언만 있는 섹션이 여기에 해당한다
- 강점(`user_competencies`)은 `states`(YAML의 전체 섹션)에서의 위치를 `sessionEvaluationId`로 갖고(`analyzer.py:496-501`), 저장은 저장한 행 수로 세는 `index`와 대조한다(`feedback_report/main.py:159-181`). 행을 만들지 않는 섹션이 앞에 있으면 번호가 어긋난다
- `dialogue_evaluations`와 `session_evaluations`는 같은 대화 로그에서 동시에 만들어지며, 서로의 결과를 쓰지 않는다
- 저장은 1 트랜잭션. `feedback_reports`·`dialogue_evaluations`·`session_evaluations`·`user_competencies`를 쓰고 마지막에 한 번 `commit`, 예외면 `rollback`(`feedback_report/main.py:145-190`). DB 세션은 `autoflush=False`(`app/core/database.py:24`)이고, `_insert_dialogue_evaluation`은 flush하지 않는다(`feedback_report/main.py:336-350`)
- 재생성은 `session_evaluations`를 `report_id`×`state`로, `dialogue_evaluations`를 `report_id`로 덮어쓴다. 기존 행 검색은 `deleted`를 보지 않는다(`feedback_report/main.py:409-425`). `user_competencies`는 매번 insert(중복된다)
- `_insert_or_update_feedback_report`는 기존 행의 `analysis_version`을 request의 버전으로 덮어쓴다(`feedback_report/main.py:300-304`)
- 라이트 플랜은 `POST /api/v2/feedback_report/evaluate/dialogue`로 `feedback_reports`＋`dialogue_evaluations`만 만든다(`app/services/v2/feedback_report/dialogue_evaluations/main.py`). 이미 있으면 덮어쓰지 않고 `status="skipped"`(같은 파일 `:55`)
- `overall_evaluations`는 `POST /api/v2/feedback_report/evaluate/overall`로 따로 만든다. 호출자는 web의 재분석 버튼뿐이고, `overall-evaluation: true`인 기업(`company-custom-helper.ts:271`, `company1-ai-intv`)으로 한정된다. 면접 종료 시에는 만들어지지 않는다
- 품질 모니터(`POST /api/quality_monitor/quality`)는 `quality_monitors`를 `feedback_reports`의 id에 연결하기 때문에, 행이 없으면 직접 만들어 commit한다(`app/services/quality_monitor_service/main.py:57-60,132-163`, `api/v1/quality_monitor/main.py:100-117`). `dry_run`에서는 DB에 쓰지 않는다
- 면접 종료 시 화면은 generate·면담 요약·품질 모니터를 동시에 호출한다(`src/components/contents/interview-screen/hooks/use-request-feedback-analytics.hook.ts:95-188`. 모바일 버전도 같다). 품질 모니터는 app2(Entry 서비스)의 라이트 이외에서만 호출한다

### `feedback_reports`의 행이 만들어지지 않는 경우

| 케이스 | 이유 |
| --- | --- |
| 3턴 미만 | generate의 입구에서 `skipped`를 반환한다(#2442) |
| generate가 호출되지 않음 | 종료 hook 전에 탭을 닫는 등 |
| 대화 로그를 읽을 수 없음·결과 조립에서 예외 | 행을 만들기 전에 멈춘다 |
| 저장 중 예외 | `rollback`으로 행도 사라진다 |
| 프로세스 정지·timeout | `commit`까지 도달하지 못한다 |

다만 위의 어느 경우든, 동시에 호출된 품질 모니터가 성공하면 `feedback_reports`의 행은 생긴다(`session_evaluations`·`dialogue_evaluations`는 없다). 분석 태스크가 전부 실패해도 예외가 나지 않으면, `feedback_reports`·`dialogue_evaluations`만 생기고 `session_evaluations`는 0건이 된다.

### 3. 기업용 리포트의 생성(ai-backend `app/services/interview_summary/main.py`)

- 섹션이 하나라도 실패하면 전체를 버리고 저장하지 않는다(`_process_all_sections`가 `None`). 저장은 한 번의 `commit`. 요약은 전부 있거나 전부 없다
- 이미 요약이 있으면 만들지 않고 반환한다(`summarize_interview`). `update_interview_summary`는 `interview_summaries`·`interview_reports`를 물리 삭제하고 다시 만든다
- app1-frontend의 제출 상태 API(`src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts`)는 요약이 없어도 `interview_reports`를 만든다. 행이 있다＝요약이 있다, 는 아니다
- `interview_metric_evaluations`는 `POST /api/v1/interview_metric_evaluations/`로 만든다. app1-frontend·web에는 호출자가 없다

### 4. 리포트의 완성 판정·재분석 호출자·구제 배치

- 결과 화면의 report-status API(`src/app/api/feedback/[sessionId]/report-status/route.ts:41-43`)는 `feedback_reports`·`dialogue_evaluations`·`session_evaluations` 1건 이상이면 완성으로 간주한다. 일부 누락도 완성이 된다

| 호출자 | API | 목적 |
| --- | --- | --- |
| 면접 화면 종료 시(`use-request-feedback-analytics.hook.ts`, PC·모바일) | generate(라이트는 `evaluate/dialogue`) | 최초 생성 |
| 후처리 배치(`src/services/batch/interview-post-process.ts`) | generate(라이트는 `evaluate/dialogue`) | `session_evaluations`가 0건인 면접을 구제한다 |
| web 재분석 버튼(`use-reanalyze-feedback-report.hook.ts`) | update(＋종합 평가가 활성화된 기업은 `evaluate/overall`) | 이유를 불문하고 전부 다시 한다. `analysis_version`을 넘긴다 |
| 운영 스크립트(ai-backend `docs/operations/recover_feedback_report.sh`) | update | CSV의 session_id와 prompt_version으로 수동 복구 |

- 구제 배치의 지원자용 대상은 「삭제되지 않은 `session_evaluations`가 0건」(행이 없는 경우 포함. `interview-post-process.ts:213-227`). 시도 횟수는 `post_process_attempts`를 raw SQL로 +1하고 `updated_at`은 건드리지 않는다. dbt가 `updated_at − created_at`을 면접 시간으로 쓰기 때문이다(`interview-post-process.ts:139-147`)
- 배치가 보내는 `prompt_version`은 화면과 같은 기본값(`resolvePromptVersion`)
- 생성 클라이언트 `src/types/typescript-axios/`는 ai-backend의 openapi에서 `pnpm generate-api`로 전체를 다시 생성하는 방식으로 운영한다(`package.json`의 `generate-api`, `chore(types)` 커밋)
- dbt는 GCS의 `transcriptions/*`를 JSON 전체로 읽으며, `-analysis_result.json`도 포함한다(`dbt/models/int/sources.yml:50`). `userCompetencys` 항목을 개별로 읽는 곳은 없다(`dbt/`를 grep)
- `interview_sessions.updated_at`은 면접 후에도 바뀐다. 동영상 합성이 `video_url`을 ORM으로 저장한다(ai-backend `app/services/concatenate_videos.py:392`. 구제 배치를 거치면 면접 10분 이상 뒤). 관리 화면의 횟수 리셋·면담 로그 삭제(web `interview-count-reset/route.ts:86`, `interview-log/deletion.server.ts:123,167`)도 바꾸지만, 대상 행은 삭제·리셋된다
- dbt에서 `updated_at − created_at`을 면접 시간으로 쓰는 곳은 `dbt/models/provide/submitted_report_for_company2.sql:17`(제출 동영상 분수) 1곳이다. 자동 제출 배치(`src/services/batch/auto-submission.ts`)는 `interview_sessions.updated_at`을 보지 않는다(days-after는 `session_date`, minutes-after는 `interview_reports.generated_at`, period-ended는 날짜 제약 없음)
- `interview_sessions.started_at` / `ended_at`은 migration `20261002000000_add_started_at_and_ended_at_to_interview_sessions`에서 추가했다. `started_at`은 ai-backend가 첫 응답 요청에서 미설정이면 쓴다(`app/services/session_manager.py:77`, `api/v1/interview_response.py:229`). `ended_at`은 화면이 종료 시에 쓴다(`src/app/api/interview-sessions/[sessionId]/route.ts:91-114`). migration 이전의 행은 둘 다 NULL, 탭을 닫아서 끝난 면접은 `ended_at`이 NULL

### 5. 스킵과 종료의 기록

| 대상 | 조건 | 판정 위치 | 현재 기록 |
| --- | --- | --- | --- |
| 리포트 계열 API 4개 | 실제 답변이 3턴 미만 | `app/services/answered_turns.py`. 입구는 `api/v1/feedback_report.py:60`·`api/v1/interview_summary.py:103`·`api/v1/quality_monitor/main.py:85`·`api/v2/feedback_report/dialogue_evaluations/main.py:66` | 없음(응답의 `status`뿐) |
| 동영상 합성 | GCS의 녹화 청크가 0건 | `api/v1/concatenate_videos.py:61` | 없음(`video_url`이 빈 채) |

- 턴 수는 ai-backend가 면접 중에 쓴 대화 로그로 센다(`answered_turns.py` 첫머리). 면접 종료 후에는 늘지 않는다
- 종료 시의 동영상 합성은 마지막 청크 업로드와 동시에 실행될 수 있어, 0건으로 `skipped`가 된 뒤에 청크가 도착하기도 한다(운영 로그, 2026-10-14 조사). 지금은 구제 배치가 `video_url`이 빈 면접을 다시 호출한다(`interview-post-process.ts:389`)
- 운영 30일(2026-09-28~10-28) 실측: 종료 시 합성에서 0건이었던 면접 71건 중 나중에 청크가 도착한 것은 12건. 전부 `finish_type`이 `manual`인 중도 종료이고, 길이는 0~105초(8건은 10초 이하에 청크 1건). 10분 이상의 면접에서 나중에 도착한 예는 없다. 녹화 청크는 10초마다 만들어져 그 자리에서 전송되고(`useUserVideoRecording(10000, …)`), 실패해도 재전송하지 않는다(`use-upload-video-chunk.hook.ts`). 종료 시 합성은 전송 중인 청크를 최대 3초 기다린 뒤 호출한다(`pending-video-uploads.ts`)
- `interview_sessions.finish_type`은 화면이 `completed`·`manual`·`timeout`·`error`를 최초 한 번만 쓴다(`src/app/api/interview-sessions/[sessionId]/route.ts:76-118`. JSDoc은 `:58-59`). 탭을 닫은 면접은 NULL인 채다(beforeunload / pagehide에서 보내는 처리는 없다). `finish_type = completed`는 플로의 완주 판정에 쓰인다(`src/app/api/user-form-sessions/resolve/route.ts:19,50`)

### 6. 배포

- app1-frontend의 Cloud Build는 deploy와 migration을 병렬로 실행한다(`cloudbuild/web.yaml:227,357`). migration은 직전 커밋과의 diff에 `prisma/`가 있을 때만 실행하며, `_FORCE_MIGRATION=true`로 강제할 수 있다(`:329-370`)
- ai-backend의 `InterviewSession` 모델은 면접 중인 `session_manager.py:51,135`에서도 읽힌다. 모델에 컬럼을 추가하면 SELECT에도 그 컬럼이 들어간다

## 미확인 사항

- 구체성이나 역량 평가 점수가 0이라 행을 만들지 않는 섹션을 가진 면접이 운영에 몇 건 있는지. `session_evaluations`의 `state`와 대화 로그의 섹션을 대조하면 셀 수 있다

## 참조

- ai-backend: `app/api/v1/feedback_report.py`, `app/api/v1/quality_monitor/main.py`, `app/api/v1/concatenate_videos.py`, `app/api/v2/feedback_report/`, `app/services/feedback_report/main.py`·`analyzer.py`·`analyzers/base_analyzer.py`·`analyzers/competency_analyzer.py`, `app/utils/analyzed_data_postprocessor/main.py`, `app/services/answered_turns.py`, `app/services/quality_monitor_service/main.py`, `app/services/interview_summary/main.py`, `app/services/session_manager.py`, `app/core/database.py`, `app/utils/gcs_utils.py`, `app/types/interview_sections.py`
- app1-frontend: `src/services/batch/interview-post-process.ts`, `src/app/api/feedback/[sessionId]/report-status/route.ts`, `src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts`, `src/components/contents/interview-screen/hooks/use-request-feedback-analytics.hook.ts`, `prisma/schema.prisma`, `cloudbuild/web.yaml`, `dbt/models/int/sources.yml`
- web(app1): `src/components/features/interview-logs/hooks/use-reanalyze-feedback-report.hook.ts`, `src/utils/company-custom-helper.ts`
- gcloud: `gcloud storage buckets describe gs://app2-entry-interview-prod-datalake`
