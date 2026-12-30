---
name: log-collection
description: GCP Cloud Run / HTTP Load Balancer / Cloud Armor / Cloud Run Jobs 의 로그를 통합적으로 취득하는 스킬. 환경 키·카테고리 분기에 대응한 `fetch_logs.sh` 를 제공하고, `.claude/logs/` 에 JSON 으로 원본 데이터를 저장한다. 버그 조사·운영 문제의 사실 확인에 사용. 「로그 취득」「Cloud Run 로그」「HTTP LB 로그」「운영 로그 확인」 등으로 발동.
---

# log-collection

GCP 상의 로그를 **가공하지 않은 원본 데이터**로 `.claude/logs/` 에 저장하는 스킬. 해석·원인 분석은 호출자의 책무.

## 대상 환경

인프라 구성의 상세는 각 infra 저장소의 CLAUDE.md 를 참조:

- `../app2-gcp-infra/CLAUDE.md` — app2 계열(development / staging / entry-interview 운영)
- `../app1-gcp-infra/CLAUDE.md` — app1 계열(service1 운영 / service2 운영)

| 환경 키 | project_id |
|---|---|
| `app2-dev` | app2-development |
| `app2-stg` | app2-staging |
| `app2-entry-prod` | app2-entry-interview-prod |
| `app1-service1-prod` | app1-service1-prod |
| `app1-service2-prod` | app1-service2-prod |

**명명 규칙**: Cloud Run 서비스명 = `{service}-{project_name}-{env_name}` (예: `api-entry-interview-production`)

## 대상 로그 카테고리

| 카테고리 | 대상 | 적용 환경 |
|---|---|---|
| `network` | HTTP Load Balancer + Cloud Armor | 전체 환경 |
| `api` | Cloud Run: api(Backend API) | 전체 환경 |
| `api-videos` | Cloud Run: concat-videos-api | 전체 환경 |
| `web` | Cloud Run: web(지원자 프런트) | 전체 환경 |
| `web` | Cloud Run: web(관리 화면) | app2 계열만 |
| `developers-api` | Cloud Run: developers-api | app2 dev / entry-prod 만 |
| `service:<name>` | 임의의 Cloud Run 서비스명을 직접 지정 | 전체 환경 |
| `job:<name>` | Cloud Run Job(전체 이름을 지정) | 전체 환경 |
| `all-run` | env 에 존재하는 주요 Cloud Run Service 를 일괄 | 전체 환경 |
| `all` | `network` + `all-run` | 전체 환경 |

## 기본 커맨드

```bash
.claude/skills/log-collection/scripts/fetch_logs.sh \
  <CATEGORY> <ENV> <START> <END> [EXTRA_FILTER]
```

### 자주 쓰는 예

```bash
# 운영 api 로그(1시간 범위)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-04-22T10:00:00+09:00" "2026-04-22T11:00:00+09:00"

# 운영 HTTP LB 로그(iPad UA 만 추출)
.claude/skills/log-collection/scripts/fetch_logs.sh network app2-entry-prod \
  "2026-04-14T00:00:00+09:00" "2026-04-22T00:00:00+09:00" \
  'httpRequest.userAgent=~"iPad"'

# 운영 Cloud Run 서비스군을 일괄 취득
.claude/skills/log-collection/scripts/fetch_logs.sh all-run app2-entry-prod \
  "2026-04-22T10:00:00+09:00" "2026-04-22T11:00:00+09:00"

# 자동 리포트 제출 Job 의 로그
.claude/skills/log-collection/scripts/fetch_logs.sh \
  job:auto-submission-entry-interview-production app2-entry-prod \
  "2026-04-22T00:00:00+09:00" "2026-04-23T00:00:00+09:00"

# 임의 서비스를 직접 지정(분류 외의 서비스명)
.claude/skills/log-collection/scripts/fetch_logs.sh \
  service:cloudbuild-slack-notifier app2-entry-prod \
  "2026-04-22T10:00:00+09:00" "2026-04-22T11:00:00+09:00"
```

## 출력

### 저장 위치

`.claude/logs/{YYYYMMDDHHMMSS}_{env_key}_{category}.json`

- 형식: `gcloud logging read --format=json` 그대로(배열 형식)
- 가공하지 않고 저장한다(추출·정형은 호출자의 책무)
- `.gitignore` 제외 처리됨

### 사용상 주의

- **같은 조건의 로그는 다시 취득하지 않는다**: `.claude/logs/` 를 먼저 확인하고, 기존 파일이 있으면 재사용한다
- **대량 취득을 피한다**: 카테고리·시각 범위·EXTRA_FILTER 로 좁힌다. 전체 로그를 무작정 취득하면 시간·토큰·rate limit 을 소비한다
- **limit 은 1000건**: 스크립트 내에서 `--limit=1000` 고정. 이 이상 필요하면 시각 범위를 분할해 취득한다

## 증상 카테고리 → 로그 소스 매핑(힌트)

어느 카테고리를 가져와야 할지 판단이 어려울 때의 참고. **이는 가설이 아니라 데이터 소재의 판정**:

| 증상 | 가장 먼저 볼 카테고리 |
|---|---|
| 페이지가 열리지 않음·접속 불가 | `network`(LB 까지 도달하는가) |
| 면접 중 VH 가 응답하지 않음·지연 | `api` |
| 녹화 불일치·결합 실패 | `api-videos` + `api` |
| 관리 화면 에러 | `web` |
| 자동 리포트 제출 실패 | `job:auto-submission-*` + `api` |
| DB 마이그레이션 실패 | `job:db-migration-*` |
| 로그인 불가·인증 에러 | `network`(Cloud Armor 거부 포함) + `api` |
| WebSocket 끊김(STT·녹음) | `api`(WebSocket 접속 부분)+ `network` |

여러 카테고리가 후보가 되는 경우, 사실이 좁혀질 때까지 단계적으로 취득한다.

## 관련 리소스

- `scripts/fetch_logs.sh` — 본 스킬의 메인 스크립트
- `../app2-gcp-infra/CLAUDE.md` — app2 계열 인프라 정의
- `../app1-gcp-infra/CLAUDE.md` — app1 계열 인프라 정의
- `.claude/logs/` — 로그 캐시(`.gitignore` 제외 처리됨)
