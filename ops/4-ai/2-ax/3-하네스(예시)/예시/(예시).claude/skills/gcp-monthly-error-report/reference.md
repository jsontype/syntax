# gcp-monthly-error-report 레퍼런스

확정 정보만 둔다. 추측은 SKILL.md 쪽 절차에서 다룬다. 최초 확정: 2026-09-16(app0-live-interview-prod / 2026-08 분), 사전 점검·모드 판정 추가: 2026-09-17.

## 0. 필요한 권한(preflight.sh 가 확인한다)

| 대상 | 용도 | IAM 역할 | NG 시 사용자에게 내는 요청 문구 |
|---|---|---|---|
| 로컬 gcloud | 전부 | (로그인)| `gcloud auth login` 을 실행한 뒤 다시 실행 |
| `company1-logging-platform-prod` | BigQuery raw_logs 쿼리 | `roles/bigquery.user`(프로젝트)+ `roles/bigquery.dataViewer`(logging_app / logging_db / logging_audit) | 「인프라 담당 부서에 GCP: company1-logging-platform-prod 의 BQ 쿼리 권한(roles/bigquery.user + roles/bigquery.dataViewer)을 부여해 달라고 요청해 주세요」 |
| 대상 GCP 프로젝트 | 알림 정책 목록·메트릭 시계열 | `roles/monitoring.viewer` | 「인프라 담당 부서에 <대상GCP명> 의 알림 조회 권한(roles/monitoring.viewer)을 부여해 달라고 요청해 주세요」 |
| 대상 GCP 프로젝트(선택) | 30일 이내의 앞뒤 행 심층 확인·리비전 목록 | `roles/logging.viewer` / `roles/run.viewer` | 없어도 집계는 가능. 심층 확인만 생략 |

developer Google 그룹에는 logging-platform 쪽에서 `roles/bigquery.user` + `roles/bigquery.dataViewer` 가 부여되어 있다
(company1-logging-platform 리포지토리 `iam_group_developer_add`). 개인 단위로 NG 가 나면 그룹 미소속을 의심한다.

## 0.1 집계 모드

| MODE | 조건(`scripts/check_alert_mode.sh`) | 구분 | 발생 횟수 |
|---|---|---|---|
| alert | 로그 기반 지표 `*_error_count` 나 `log_entry_count` 를 조건으로 갖는 정책이 1개 이상 | A / B / C | 추정 알림 발생 횟수 |
| simple | 위 정책이 없음(알림 미정비) | S(감사 로그 유래는 C) | 발생 일수 |

데이터 취득처는 두 모드 모두 `company1-logging-platform-prod` 의 BigQuery 로 고정. BigQuery 에 대상 PJ 의 행이 없으면
Cloud Logging 으로 대체하지 않고, sink 미설정으로 보고 정지·보고한다.

## 1. 데이터 소스

| 목적 | 위치 | 비고 |
|---|---|---|
| Cloud Run svc/job 의 앱 로그 | `company1-logging-platform-prod.logging_app.raw_logs` | `gcp_pj_id` 로 거른다. PARTITION `event_timestamp` / CLUSTER `gcp_pj_id, service_name, severity`. severity>=INFO 가 들어온다 |
| AlloyDB / Cloud SQL 로그 | `company1-logging-platform-prod.logging_db.raw_logs` | **`gcp_pj_id` 가 비어 있음**(2026-09-16 시점의 ETL 사양). `JSON_VALUE(json_raw,'$.logName') LIKE 'projects/<PJ>/logs/%'` 로 거른다. service_name = instance_id |
| GCP 감사 로그(data_access / activity) | `company1-logging-platform-prod.logging_audit.raw_logs` | `gcp_pj_id` 로 거를 수 있다. GCS 403/404, Vertex AI 429/504, 콘솔 권한 부족이 여기에 나온다 |
| sink 가 자동 생성하는 테이블 | 같은 dataset 안의 `run_googleapis_com_stderr` 등 | raw_logs ETL 의 원본. 스키마가 날마다 바뀌어 UNION 에서 불일치가 생기므로 **raw_logs 를 쓴다** |
| 앞뒤 행 심층 확인(집계에는 쓰지 않음) | `gcloud logging read --project=<PJ>` | `_Default` 보존 30일. 대체 집계에도 쓰지 않는다(BigQuery 고정) |
| 알림 정의 | `gcloud alpha monitoring policies list --project=<PJ> --format=json` | 45개 정책 안팎 |
| 로그 기반 지표 | `gcloud logging metrics list --project=<PJ>` | `cr_<svc>_asia-northeast1_svc_error_count` / `cr_<job>_asia-northeast1_job_error_count`(severity>=ERROR) |
| 실제 수신 이력 | Cloud Run `alert-notifier-prod` 의 stderr `INFO:app.main:Received monitoring alert` | Pub/Sub 채널 경유. 정책명은 없다. live-interview-prod 는 2026-08-18 가동 시작 |

logging-platform 에 sink 하는 PJ(2026-08 raw_logs 실적): app2-entry-interview-prod / app1-service2-prod /
app0-live-interview-prod / app0-workspace-prod / company1-idp-platform-prod / app1-service1-prod / company1-message-platform-prod。
ETL 은 JST 01:00 일 배치(preset 3). 당일분은 다음 날 이후.

### 1.1 json_raw 의 주요 경로(BigQuery JSON 형)

```sql
JSON_VALUE(json_raw,'$.textPayload')
TO_JSON_STRING(JSON_QUERY(json_raw,'$.jsonPayload'))          -- 없을 때는 문자열 "null"
JSON_VALUE(json_raw,'$.httpRequest.status') / '$.httpRequest.requestUrl' / '$.httpRequest.latency'
JSON_VALUE(json_raw,'$.resource.labels.revision_name') / '$.resource.labels.job_name' / '$.resource.labels.instance_id'
JSON_VALUE(json_raw,'$.logName')                               -- .../logs/run.googleapis.com%2Fstderr 등
JSON_VALUE(json_raw,'$.protopayload_auditlog.methodName')
JSON_VALUE(json_raw,'$.protopayload_auditlog.authenticationInfo.principalEmail')
JSON_VALUE(json_raw,'$.protopayload_auditlog.status.code') / '$.protopayload_auditlog.status.message'
JSON_VALUE(json_raw,'$.protopayload_auditlog.resourceName')
JSON_VALUE(json_raw,'$.protopayload_auditlog.requestMetadata.callerSuppliedUserAgent')
```

jsonPayload 는 sink 의 자동 스키마(전체 필드의 합집합)라 `null` 투성이다. 앱의 본문은
`message` / `msg` / `error` / `exception`(Python traceback)에 들어간다.

## 2. 알림 구성(live-interview-prod 의 예. 다른 PJ 도 같은 Terraform 모듈이라 같은 형태)

| 종류 | 정책명 형식 | 조건 |
|---|---|---|
| 로그 건수 | `[prod] Cloud Run/svc/<svc>@asia-northeast1 \| WARN \| ERROR logs count high` | 로그 기반 지표 > 1 / 300s |
| 로그 건수(DB) | `[prod] AlloyDB/<cluster>/<instance>@asia-northeast1 \| WARN \| ERROR logs count high` | `logging.googleapis.com/log_entry_count` severity ERROR/CRITICAL/ALERT/EMERGENCY > 10 / 300s |
| 5xx | `... \| 5xx rate high` | 5xx / 전체 요청 > 1% / 300s |
| 리소스 | `... \| CPU p95 high` / `Memory p95 high` / `p95 latency high` | 75% / 70% / 800ms |
| 잡 | `[prod] Cloud Run/job/<job>@... \| Job failed executions` | failed > 0 |
| 연결 확인 | `<name>-uptime-check-... - Alert` | check_passed |

알림 채널: Slack `#live-interview-alert`, Pub/Sub `alert-notifier-prod`, PagerDuty `oncall-vendor`.

알림 발생 횟수의 추정(`scripts/eval_alert_policies.py`): 조건의 aggregation 으로 `timeSeries.list` 를 가져와,
threshold 초과가 duration 분 동안 이어진 구간을 인시던트 1건으로 센다. 연속된 창은 하나로 묶으므로
"5분 창의 초과 횟수"보다 적어진다. DISTRIBUTION 지표(latency / utilization)는 percentile aligner 를
그대로 넘길 수 있다. ratio 조건(5xx)은 denominatorFilter 를 따로 가져와 나눈다.

**주의(2026-09-16 판명)**: AlloyDB 의 `ERROR logs count high` 는 `perSeriesAligner=ALIGN_COUNT` 로
`log_entry_count` 를 집계하고 있다. ALIGN_COUNT 는 5분 창 안의 **데이터 포인트 수**(1분에 1점 × severity 계열 수)를 세기
때문에 로그가 수백 건 나와도 값은 10 안팎에 그쳐, 사실상 거의 알림이 발생하지 않을 가능성이 높다. `eval_alert_policies.py`
결과에서 이 조건이 0건이어도 "알림이 발생하지 않았다"고 단정하지 말고, ALIGN_SUM 으로 다시 집계한 값을 비고에 적는다.
반대로 Cloud Run 쪽의 `cr_*_error_count` 는 ALIGN_SUM(또는 ALIGN_DELTA)이므로 건수 그대로 셀 수 있다.

## 3. 알려진 패턴 표(2026-08 app0-live-interview-prod 에서 확정)

같은 시그니처가 나오면 원인·대책을 재사용하고 건수와 날짜만 갱신한다.

| 시그니처(정규화 후의 메시지 / 감사 methodName) | 소스 | 에러 제목 | 원인(확정) | 고객 영향 | 대책의 골자 |
|---|---|---|---|---|---|
| `Gemini GenAI OIDC 모델에서의 응답 생성에 실패: ... 429 RESOURCE_EXHAUSTED` + requests 500 `/v1/app0-live-summary/generate` | app1-ai-backend-prod | Gemini 2.5 Flash 쿼터 고갈로 인한 면접 요약 생성 실패 | Vertex AI gemini-2.5-flash(asia-northeast1)의 공유 용량 고갈. asyncio.gather 로 여러 블록 병렬 요청 → 429 연쇄 → transient 재시도 상한 | **유**(요약 미생성. api-prod 에 `Summary generation max retries exceeded`) | Provisioned Throughput / global 엔드포인트 / 백오프 연장 / api-prod 쪽을 잡 큐로 전환 |
| 위와 같음 `504 DEADLINE_EXCEEDED`(requests latency ≒103s) | app1-ai-backend-prod | Gemini 호출 타임아웃 | 긴 입력(~70KB)에서 100초 타임아웃 초과 | **유** | 타임아웃/재시도 재검토, 입력 분할 |
| `AggregateError:` + 다음 행 `Failed to proxy https://o000000.ingest.us.sentry.io ... EHOSTUNREACH 203.0.113.11:443` + requests 500 `POST /monitoring` | web-prod | Sentry 터널(/monitoring)의 외부 접속 실패 | VPC 경유 외부 통신에서 Sentry ingest 에 일시적으로 도달 불가. IPv6 는 항상 ENETUNREACH | 없음(계측 이벤트 누락만) | 중계 실패를 WARN + 204 로 / Cloud NAT 로그 확인 / 터널 폐지 |
| `Transcript regeneration background task failed` / `Summary generation max retries exceeded` / `app1 summary API connection failed for evaluation support` | api-prod | app1 요약 API 연동 실패(상류 429/504 의 파급) | app1-ai-backend 의 500 을 받은 2차 에러 | **유**(No.1 과 동일) | 상류 대책으로 해소. stdout/stderr 이중 출력 정리 |
| `Client error '404 Not Found' for url '.../sora-trans-agent-prod.../api/v1/recovery/<N>'` | api-prod | 전사 재생성 시 recovery API 가 404 | sora-trans-agent 쪽에 복구 대상 데이터가 없음 | **유**(해당 history 재생성 불가) | 404 를 UI 에 명시, 보존 기간 정합 |
| `ConnectionResetError: [Errno 104]` + `connection was closed in the middle of operation` | api-prod | DB 접속 리셋으로 인한 API 500 | AlloyDB Auth Proxy 경유의 stale connection | 없음(내부 API 1회) | pool_pre_ping / pool_recycle |
| varlog `terminated: Application failed to start: The container may have exited abnormally.` | api-prod | 컨테이너 기동 실패 | 콜드 스타트 시의 비정상 종료(원인 로그 없음) | 거의 없음 | 기동 로그 추가, startup probe / min-instances |
| jsonPayload `message="hisui command failed"` stdout_tail `vpx_codec_decode() failed: error_code=5/7/2` | recording-composition-prod(job) | hisui 녹화 합성 실패 → ffmpeg 정규화 후 재실행 | Sora 녹화 WebM 의 파손 프레임·가변 fps. 직후 `hisui first attempt failed, trying ffmpeg fallback` → 성공 | 없음(몇 분 지연. Job failed executions 0) | 1차 실패를 WARNING 으로 격하, fallback 후 실패만 ERROR |
| `Failed to connect to database: ... 127.0.0.1 port 5432 Connection refused` | recording-composition-prod(job) | 잡 기동 시 DB 접속 거부 | Auth Proxy 사이드카 기동 전의 접속 레이스 | 거의 없음 | 사이드카 의존 순서, 기동 시 재시도 |
| WARNING `Container terminated on signal 11` + 감사 `/Jobs.RunJob ... 0/1 tasks were a success` | sora-trans-agent-prod(job) | 전사 잡의 SIGSEGV | 네이티브 라이브러리의 segfault | **유**(해당 면접의 전사) | 코어 덤프 확보, 의존성 고정, 자동 재실행 |
| postgres `duplicate key value violates unique constraint "uk_job_app1_links_company_id_app1_job_code"`(db=app0_workspace_prod) | AlloyDB prod | app1 구인 동기화에서의 유니크 제약 위반 버스트 | app0-workspace-prod api-prod 의 `sync_app1_jobs` 수동 실행(릴리스 직후)이 기존 키를 다시 INSERT | 없음 | ON CONFLICT DO NOTHING, 릴리스 절차에 명기 |
| postgres `duplicate key value violates unique constraint "ix_live_participants_connection_id_unique"`(db=app0_production) | AlloyDB prod | live_participants 에 중복 INSERT | Sora Webhook 의 중복 전달을 유니크 제약으로 튕겨 내는 구현 | 없음 | ON CONFLICT DO NOTHING 으로 DB 로그 억제 |
| postgres ALERT `FATAL: the database system is starting up`(db=alloydbadmin)+ `terminating walreceiver process` + `could not connect to the primary server`, 월요일 00:00 JST 대 | AlloyDB prod | AlloyDB 정기 유지보수에 의한 프라이머리 재시작 | maintenanceWindows SUNDAY 15:00 UTC 의 계획 재시작(사용자 조작의 감사 로그 없음) | 없음(심야 2분) | 유지보수 유래를 DB 로그 건수 알림에서 제외, 유지보수 통지의 Slack 연동 |
| postgres `column ... does not exist` / `syntax error at or near` 이면서 `user=app_readonly` | AlloyDB prod / readpool | BigQuery Federated Query 에서 발생한 SQL 에러 | dbt / 애드혹 쿼리의 실수 | 없음 | dbt 쪽 수정, 지표 필터에서 user=app_readonly 제외 |
| 감사 `storage.buckets.get` by `sora-cloud-use@...`(UA MinIO) | GCS datalake | Sora Cloud 녹화 업로드 SA 의 권한 부족 | MinIO 의 BucketExists 에 필요한 `storage.buckets.get` 미부여 | 없음 | legacyBucketReader 부여 |
| 감사 `storage.objects.get` `No such object: .../app`(gcsfuse)/ `composed_<ID>.mp4` / `tmp/<ID>.wav` | GCS | 존재 확인의 404(정상 흐름) | stat 의 NotFound 가 data_access 에 ERROR 로 남는 사양 | 없음 | 대응 불필요. 집계 필터에서 제외 |
| 감사 `storage.objects.list` Anonymous(UA Palo Alto Networks) | GCS datalake | 외부 스캐너의 익명 액세스 거부 | 공개 버킷 탐색 | 없음 | 대응 불필요 |
| 감사 cloudquotas / storagetransfer / errorreporting / databasecenter `Permission ... denied`(principal 없음) | 각 API | 콘솔 조작 시의 권한 부족 | 뷰어 역할로 화면 표시 | 없음 | 필요하면 역할 추가 |
| 감사 `Docker-HeadBlob generic::not_found` / `GenerateIdToken ... getOpenIdToken denied`(cloudbuild-sa) | Artifact Registry / IAM | 릴리스 시의 빌드 관련 에러 | HeadBlob 은 레이어 확인의 정상 동작, ID 토큰은 권한 부족 | 없음 | 사용한다면 openIdTokenCreator 부여 |

## 4. 심층 확인 커맨드(30일 이내)

```bash
# 앞뒤 행(±1분): 예 web-prod 의 AggregateError 직후 행을 읽는다
gcloud logging read 'resource.type="cloud_run_revision" AND resource.labels.service_name="web-prod"
  AND timestamp>="2026-08-25T01:30:00Z" AND timestamp<"2026-08-25T01:31:30Z" AND NOT logName:"requests"' \
  --project=<PJ> --format=json --limit=300

# 릴리스 시각과의 상관
gcloud run revisions list --service=<svc> --region=asia-northeast1 --project=<PJ> \
  --format="table(metadata.name,metadata.creationTimestamp)"

# 잡 실행의 성공 여부
gcloud run jobs executions list --job=<job> --region=asia-northeast1 --project=<PJ> \
  --format="csv(metadata.name,metadata.creationTimestamp,status.succeededCount,status.failedCount)"

# 다른 PJ 의 같은 시각 로그(AlloyDB 를 공유하는 workspace 등)
gcloud logging read 'timestamp>="..." AND timestamp<"..." AND severity>=WARNING' --project=app0-workspace-prod --format=json --limit=100
```

## 5. 과거 출력

| 대상 | 출력 | 행 수 |
|---|---|---|
| app0-live-interview-prod / 2026-08 | `/home/dev51_jp/확인용폴더/app0-live-interview-prod_에러월간집계_202608.csv` | 23(A:14 / B:4 / C:5, 고객 영향 「유」 5) |
