---
name: gcp-monthly-error-report
description: >-
  GCP 프로젝트의 월간 에러 집계 리포트(CSV)를 만든다. company1-logging-platform-prod 의
  BigQuery 내보내기에서 대상 월의 ERROR 로그를 전건 가져와 Cloud Monitoring 의
  알림 단위·동일 원인별로 "에러 제목 / 요약 / 고객 영향 / 원인 / 대책"을 정리한다.
  MANDATORY TRIGGERS: 「월간 에러 집계」「에러 로그 월간 리포트」「◯월 ERROR 로그 집계해 줘」
  「알림 단위로 에러 정리해 줘」.
  DO NOT TRIGGER: 특정 인시던트의 단발 조사(prod-error-triage / sentry-error-investigation),
  app0-production-1(구 GKE 계열. 본 skill 은 logging-platform 에 sink 하는 대규모 개편 계열 PJ 전용).
effort: high
---

# GCP 월간 에러 집계 리포트(gcp-monthly-error-report)

대상 GCP 프로젝트의 1개월치 ERROR 로그를 **알림을 발생시키는 알림(Cloud Monitoring 정책) 단위 →
동일 원인별**로 집계해 운영 리뷰용 CSV 를 작성하는 skill.
첫 구현은 app0-live-interview-prod 의 2026-08 분(`/home/dev51_jp/확인용폴더/`).

> 데이터 소스·JSON 경로·알려진 에러 패턴·CSV 사양·필요 IAM 의 확정 정보는 [reference.md](./reference.md).
> 스크립트는 `scripts/`, 행 데이터 템플릿은 `templates/rows.example.json`(2행)과
> `templates/rows.app0-live-interview-prod.202608.json`(2026-08 완성판 23행).

## TRIGGER

- 기동: `/gcp-monthly-error-report` 또는 「◯월 에러 로그를 집계해서 월간 리포트로 만들어 줘」
- 인자 지정: `/gcp-monthly-error-report app0-live-interview-prod 202608 /path/to/outdir`
  (3개가 모두 있으면 Step 1 의 질문은 생략한다. Step 0 의 사전 점검은 생략하지 않는다)
- SKIP: 에러 1건의 심층 조사(`prod-error-triage` / `sentry-error-investigation`),
  비용 집계(`gcp-budget-monitoring`)

## Why

- Cloud Logging 의 `_Default` 는 **보존 30일**. 월 단위로 전건을 보려면 logging-platform 의
  BigQuery 내보내기(`company1-logging-platform-prod`)가 유일한 완전한 소스.
  **집계의 데이터 취득처는 이 BigQuery 로 고정**(사용자 지시 2026-09-16 / 09-17). Cloud Logging 은
  30일 이내의 앞뒤 행 심층 확인에만 쓰고 집계에는 쓰지 않는다
- 같은 원인의 에러가 매일 알림을 발생시켜 건수만 불어나므로, "알림 단위 × 동일 원인"으로 묶지 않으면
  리뷰가 돌아가지 않는다. 사용자가 읽는 단위는 **발생한 알림**이지 원시 로그가 아니다
- 권한 부족으로 도중에 멈추면 조사가 헛수고가 되므로 **처음에 gcloud / BigQuery / 알림 조회의
  3가지를 확인하고, 부족하면 요청 문구를 내고 멈춘다**
- 가독성을 위해 CSV 의 열 순서·정렬 순서는 고정(고객 영향 「유」 → 우선도 상→중→하)

## 워크플로

```text
Step 0  사전 점검(1)(2): gcloud 사용 가능 여부 → logging-platform BQ 쿼리 가능 여부(NG 면 요청 문구를 내고 정지)
  ↓
Step 1  입력: 대상GCP(1~8 번호 선택) / 대상 연월 / 출력 위치
  ↓
Step 2  사전 점검(3): 대상GCP 의 알림 조회 가능 여부(NG 면 요청 문구를 내고 정지)
        → OK 면 집계 모드 판정: 알림 발생으로 집계할 수 있는가? ──Yes→ alert 모드 / ──No→ simple 모드
  ↓
Step 3  데이터 취득(BigQuery 고정): scripts/fetch_bq_errors.sh → app.json / db.json / audit.json
  ↓
Step 4  [alert 모드만] 알림 발생 횟수 추정: scripts/eval_alert_policies.py(+ alert-notifier 수신 시각)
  ↓
Step 5  기계적 그룹화: scripts/group_errors.py → groups.md / groups.json
  ↓
Step 6  원인 분석(Claude): 그룹 → 알림 연결(alert) / 서비스×원인(simple) → 원인·고객 영향·대책
  ↓
Step 7  rows.json 작성 → scripts/write_csv.py 로 검증을 거친 CSV 출력
  ↓
Step 8  사용자 보고(주요 원인·확인 필요 사항·추정에 관한 주의)
```

### Step 0 — 사전 점검 (1)(2)(반드시 가장 먼저 실행. 인자를 지정해 기동해도 생략하지 않는다)

```bash
SKILL=.claude/skills/gcp-monthly-error-report
bash $SKILL/scripts/preflight.sh        # (1) gcloud (2) BigQuery
```

| # | 확인 내용 | NG 시 동작(스크립트가 출력한다. **그대로 표시하고 정지**) |
|---|---|---|
| (1) | gcloud 를 쓸 수 있는가(활성 계정과 액세스 토큰) | `gcloud auth login`(필요하면 `gcloud config set account <account>`)을 표시하고 정지 |
| (2) | `company1-logging-platform-prod` 의 BigQuery 에 쿼리할 수 있는가(`logging_app.raw_logs` 에 dry-run) | 「인프라 담당 부서에 GCP: company1-logging-platform-prod 의 BQ 쿼리 권한(`roles/bigquery.user` + `roles/bigquery.dataViewer`)을 부여해 달라고 요청해 주세요」를 표시하고 정지 |

정지한 경우에는 사용자가 권한을 받은 뒤 **Step 0 부터 다시 한다**. 중간 Step 에서 재개하지 않는다.

### Step 1 — 입력 수집(필수)

인자로 3개가 모두 주어지지 않은 경우, **채팅에 다음 번호 목록을 표시하고 답변 1회로 3개 항목을 받는다**
(AskUserQuestion 은 선택지가 4개까지이므로 대상GCP 의 8지선다는 번호 선택으로 한다).
임의로 "전월", "확인용폴더"로 정하지 않는다.

```text
■ 대상GCP 를 번호로 선택해 주세요
  1. live      (app0-live-interview-prod)
  2. idp       (company1-idp-platform-prod)
  3. workspace (app0-workspace-prod)
  4. message   (company1-message-platform-prod)
  5. service1     (app1-service1-prod)
  6. service2  (app1-service2-prod)
  7. app2    (app2-entry-interview-prod)
  8. 기타    (GCP 프로젝트 ID 를 자유 입력)
■ 대상 연월(YYYYMM): 예 202608   ※전월이면 <TZ=Asia/Tokyo 로 계산한 실제 값> 입니다
■ 출력 디렉터리: 기본값 /home/dev51_jp/확인용폴더(Enter 로 기본값)
```

- 1~7 은 괄호 안의 프로젝트 ID 를 대상으로 한다. 8 은 입력한 ID 를 그대로 쓴다
- 대상 연월이 **당월**인 경우: ETL 은 JST 01:00 의 일 배치이므로 전날분까지만 갖춰진다는 점을 알린다
- 출력 파일명은 고정: `<대상GCP명>_에러월간집계_<YYYYMM>.csv`(UTF-8 BOM 포함).
  기존 파일이 있으면 덮어쓰기 전에 한 번 확인한다

### Step 2 — 사전 점검 (3)과 집계 모드 판정

```bash
bash $SKILL/scripts/preflight.sh --alerts-only <PJ>     # (3) 알림 조회 권한
WORK=<scratchpad>/monthly-error-report/<PJ>_<YYYYMM>
bash $SKILL/scripts/check_alert_mode.sh <PJ> $WORK      # → policies.json / log_metrics.txt / MODE=alert|simple
```

| # | 확인 내용 | NG 시 동작 |
|---|---|---|
| (3) | 대상 GCP 의 알림 정책을 가져올 수 있는가 | 「인프라 담당 부서에 <대상GCP명> 의 알림 조회 권한(`roles/monitoring.viewer`)을 부여해 달라고 요청해 주세요」를 표시하고 정지 |

권한이 OK 면 **집계 모드**를 정한다(`check_alert_mode.sh` 의 마지막 줄):

| MODE | 판정 | 집계 방법 |
|---|---|---|
| `alert` | ERROR 로그 건수 계열의 알림 정책(로그 기반 지표 `*_error_count` 또는 `log_entry_count` 를 조건으로 가짐)이 1개 이상 있다 | 현행 알림 단위 집계(구분 A/B/C, Step 4 의 알림 발생 추정 있음) |
| `simple` | 위 정책이 없다(알림 미정비 PJ) | 단순한 ERROR 로그 집계. 서비스 × 동일 원인으로 행을 만들고, 구분은 `S. ERROR 로그 집계(알림 미정비)`, 알림명은 `―(알림 미정비)`, 발생 횟수는 **발생 일수**. Step 4 는 건너뛴다 |

권한 NG((3) 실패)는 정지이며 simple 모드로의 전환이 아니다. simple 은 "권한은 있지만 알림이 없는" 경우에만 해당한다.

### Step 3 — 데이터 취득(BigQuery 고정)

```bash
bash $SKILL/scripts/fetch_bq_errors.sh <PJ> <YYYYMM> $WORK
```

생성물: `app.json`(Cloud Run svc/job 의 ERROR 이상), `db.json`(AlloyDB/Cloud SQL 의 ERROR/ALERT),
`audit.json`(감사 로그 data_access/activity 의 ERROR), `counts.txt`.
`logging_db.raw_logs` 는 `gcp_pj_id` 가 비어 있어 `logName` 으로 거른다(reference.md 참조).

`counts.txt` 에서 `app` 이 0건이면 대상 PJ 가 logging-platform 에 sink 하지 않을 가능성이 높다
(`gcloud logging sinks list --project=<PJ>` 로 확인). **Cloud Logging 으로 대체 집계하지 않는다**.
그 사실을 사용자에게 알리고 정지한 뒤, sink 추가(`logging-sink-rollout` 의 지견)를 제안한다.

### Step 4 — 알림 발생 횟수 추정(alert 모드만)

```bash
python3 $SKILL/scripts/eval_alert_policies.py <PJ> <YYYYMM> $WORK/policies.json $WORK/policy_eval.json
```

- Cloud Monitoring 에는 **알림 발생 이력을 반환하는 API 가 없다**. 각 정책 조건(filter / aggregation / threshold /
  duration)을 대상 월의 시계열에 다시 적용해 알림 발생 구간을 추정한다. CSV 에는 "추정"이라는 점을 비고에 남긴다
- `alert-notifier-<env>` Cloud Run 이 있는 PJ 에서는 그 stderr 의 `Received monitoring alert` 행의 시각이
  실제 수신 이력이 된다(정책명은 기록되지 않는다). 추정치와 대조해 날짜를 뒷받침하는 데 쓴다
- 로그 건수 알림의 실체는 로그 기반 지표 `cr_<svc>_<region>_svc_error_count`(임계값 >1/5분)와
  AlloyDB 의 `log_entry_count`(>10/5분). **임계값에 미달한 그룹은 "알림 발생 0"으로 구분 A 에 남긴다**
- 스크립트가 `!! ALIGN_COUNT` 경고를 낸 조건은 실제로는 로그 건수를 세지 않고 있다(reference.md §2).
  그 사실을 해당 행의 대책·비고에 적는다

### Step 5 — 기계적 그룹화

```bash
python3 $SKILL/scripts/group_errors.py $WORK      # → groups.md / groups.json
```

`groups.md` 를 읽고 소스 × 서비스 × 정규화 메시지별 건수·일별 분포·샘플을 파악한다.
숫자(UUID / ULID / 수치 / 타임스탬프)는 `<N>` 등으로 치환돼 있으므로, 동일 원인 판정은 여기서부터 시작한다.

### Step 6 — 원인 분석(Claude 의 판단 부분)

alert 모드는 **알림 단위 → 동일 원인**, simple 모드는 **서비스 → 동일 원인**으로 묶어 행별로 확정한다.
판단 근거의 우선순위:

1. [reference.md](./reference.md) 의 **알려진 패턴 표**와 일치하는가(확정된 원인을 재사용)
2. `groups.md` 의 샘플 본문·예외의 마지막 행·HTTP 상태/URL
3. **30일 이내라면** Cloud Logging 에서 앞뒤 행을 읽는다(`gcloud logging read` 를 ±1~2분 창으로.
   예: web-prod 의 `AggregateError` 는 다음 행에 `Failed to proxy https://...sentry.io ... EHOSTUNREACH` 가 있었다)
4. 릴리스와의 상관: `gcloud run revisions list --service=<svc> --region=asia-northeast1 --project=<PJ>` 의
   생성 시각과 발생 시각을 비교한다
5. 다른 PJ 가 원인으로 의심되면(AlloyDB 를 공유하는 app0-workspace-prod 등) 그 PJ 의 같은 시각 로그를 쿼리 1번만 확인한다

탐색은 **그룹 1개당 Cloud Logging 쿼리 2번까지**. 그래도 특정하지 못하면 "확인 필요"로 두고
원인 칸에 가설과 확인 방법을 적은 뒤, 멈추지 말고 다음으로 넘어간다.

고객 영향·우선도·구분의 판정 기준은 아래 「기재 규칙」을 따른다.

### Step 7 — rows.json → CSV

`templates/rows.example.json` 형식으로 `$WORK/rows.json` 을 작성하고, 검증을 거쳐 출력한다.

```bash
python3 $SKILL/scripts/write_csv.py $WORK/rows.json "<출력 위치>/<PJ>_에러월간집계_<YYYYMM>.csv"
```

`write_csv.py` 는 열 순서·정렬 순서·정수 체크·우선도/구분의 값 범위를 검증하고 No 를 다시 매긴다.
검증 에러가 나면 rows.json 을 고쳐 다시 실행한다(CSV 를 손으로 고치지 않는다).

### Step 8 — 보고

채팅에는 다음만 적는다(CSV 내용을 전부 반복하지 않는다):

- 출력 경로와 행 수, 구분별 건수, 집계 모드(alert / simple)
- 고객 영향 「유」 행의 1줄 요약
- 발생 횟수가 추정치라는 점과 "확인 필요"를 붙인 행
- BigQuery 에 없는 기간·ETL 미반영(당월분)이 있으면 그 범위

## 기재 규칙(CSV 의 각 열)

열 순서는 고정(`write_csv.py` 가 강제):
`No / 우선도 / 고객 영향 유무 / 발생 횟수 / 에러 제목 / 요약 / 고객 영향 상세 / 대상 리소스 / 원인 / 대책 / 최초 발생일(JST)/ 구분 / 알림명(Cloud Monitoring 정책)/ 비고/근거`

| 열 | 규칙 |
|---|---|
| 우선도 | `상` / `중` / `하` 3개 값만. 상 = 고객 영향이 지속적이거나 운영 노이즈가 최대(매일 알림 발생). 중 = 고객 영향이 있는 단발 건 또는 상시 노이즈. 하 = 영향 없음·단발·확인 필요 |
| 고객 영향 유무 | 실제로 최종 사용자/고객 기업의 기능·데이터에 영향이 있었으면(요약 미생성, 전사 실패, 재생성 실패 등) `유`, 그 외는 **공란**. 몇 분의 지연·내부 API 의 1회 실패·로그 누락은 공란 |
| 발생 횟수 | **정수만**(정렬할 수 있도록). alert 모드 = 집계 후의 추정 알림 발생 횟수(범위 추정이면 상한값, 주석은 비고에. 임계값 미달은 `0`, 구분 C 는 `0`). simple 모드 = 발생 일수 |
| 에러 제목 | "무엇이" "어떻게 실패했는지"를 1줄. 에러 문자열·에러 코드를 괄호로 덧붙인다 |
| 요약 | 발생 메커니즘을 2~3문장. 시간대·건수의 집중이 있으면 적는다 |
| 고객 영향 상세 | 영향을 받은 기능·대상(tenant / interview_id / history_id 등을 알면 적는다). 「없음(이유)」도 명기 |
| 대상 리소스 | `Cloud Run: <svc>` / `Cloud Run Job: <job>` / `AlloyDB: <instance>(DB: <db>)` / `GCS: <bucket>` |
| 원인 | 확정한 근본 원인. 미확정이면 "~ 의심"과 확인 방법 |
| 대책 | 번호를 붙여 2~4개. 알림의 실효성(WARN 격하·이중 알림 정리·집계 방법의 오류)도 대책에 포함한다 |
| 최초 발생일(JST) | `YYYY/MM/DD`. 발생일 목록은 비고에 |
| 구분 | alert 모드: `A. 로그 건수 알림(발생)` / `A. 로그 건수 알림(발생 상당)` / `A. 로그 건수 알림(임계값 미달·참고)` / `B. 메트릭 알림(추정 발생)` / `C. 알림 대상 외(감사 로그 ERROR·참고)`. simple 모드: `S. ERROR 로그 집계(알림 미정비)`(감사 로그 유래는 C 그대로) |
| 알림명 | 정책의 displayName 을 그대로. 구분 C 는 `―(감사 로그이므로 알림 대상 외)`, 구분 S 는 `―(알림 미정비)` |
| 비고/근거 | `발생 횟수: <주석>` / `로그 건수: <소스별 건수>` / `발생일: <목록>` / 근거가 되는 로그 문구·감사 로그의 methodName 등을 ` / ` 로 구분해 |

정렬 순서: 고객 영향 「유」 → 우선도(상→중→하) → 최초 발생일. No 는 이 순서로 매긴다.

**다른 행을 참조할 때는 No 가 아니라 에러 제목(축약 가능)으로 적는다**(예: 「Gemini 429 행의 대책으로 해소」).
No 는 `write_csv.py` 가 정렬한 뒤 다시 매기므로, 번호 참조는 행을 추가할 때마다 어긋난다.

## 기존 skill 과의 관계

- `prod-error-triage` / `sentry-error-investigation` 은 단일 에러의 심층 조사. 본 skill 의 Step 6 에서 위임해도 된다
- `gcp-budget-monitoring` 과 마찬가지로 "대상 월을 사용자에게 확인한 뒤 움직이는" 방식에 맞추고 있다
- 대상 PJ 가 logging-platform 에 sink 하지 않는 경우의 sink 추가는 `logging-sink-rollout` 의 지견(메모리)을 참조
