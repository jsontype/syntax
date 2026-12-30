# 동영상 세미나 리포트 화면에 시청 기록이 표시되지 않음

사용자가 동영상 세미나(movie-seminar)에서 동영상을 시청했을 텐데도 관리 화면의 리포트(seminarId=1989 / 1993)에 시청 기록이 아무것도 표시되지 않는 현상. 시청 로그의 원본 데이터가 DB에 들어가지 않은 것인지, 집계 배치가 동작하지 않는 것인지 원인 구분이 되어 있지 않아, 사용자로부터 「어느 쪽인지 확인해 달라」는 요청이 들어왔다.

- **발견일**: 2026-05-26
- **발견자**: 불명(QA에서 시작·메인 Claude를 거쳐 사용자가 의뢰)
- **대상 PR**: 불명(제시 없음)
- **반영 대상 브랜치**: 불명(제시 없음)
- **환경**: development(QA 환경 / `app2-development`)
- **재현 URL**:
  - https://company.development.app2.app0-dev.example/movie-seminar/report/1989?access_code=73a4dd63-8691-4818-a18e-95400027dc22
  - https://company.development.app2.app0-dev.example/movie-seminar/report/1993?access_code=73a4dd63-8691-4818-a18e-95400027dc22
- **대상 기업**: 불명(`access_code=73a4dd63-8691-4818-a18e-95400027dc22`로 역추적 가능)
- **디바이스**: 불명(관리 화면 쪽 열람 디바이스는 지정되지 않음. 시청자 쪽 디바이스도 불명)
- **표시 에러/증상**: 관리 화면의 `/movie-seminar/report/[seminarId]`에서 시청 기록이 아무것도 표시되지 않음(「시청한 동영상/시청자 목록」 등이 비어 있음)

---

## 1. QA 관점/기대값/실제 동작

### 1.1 QA 시트 행(원문)

> QA 시트 행의 원문은 제시되지 않았다(QA 시트에 연결되지 않았거나 공유되지 않은 의뢰).
>
> 사용자의 원문 의뢰(요약판·메인 Claude 경유):
>
> > QA 환경(app2-development)에서 동영상 세미나(movie-seminar)의 시청 로그에 관한 문제. 사용자가 동영상을 시청했을 텐데 관리 화면에서 확인하면 아무것도 표시되지 않는다(시청 기록이 안 보인다). 배치가 동작하지 않는 것인지, 아니면 단순히 DB에 데이터가 안 들어간 것인지 어느 쪽인지 모르겠으니 봐 주었으면 한다.

### 1.2 기대값과 실제 동작 비교

| | 기대값(QA 관점) | 실제 동작(QA에서 관측) |
|---|---|---|
| 결과 | 시청한 사용자의 기록이 관리 화면 리포트에 반영됨 | 관리 화면 리포트에 아무것도 표시되지 않음 |
| 표시/상태 | seminarId=1989 / 1993의 리포트 화면에 시청자·시청 동영상 정보가 표시됨 | seminarId=1989 / 1993의 리포트 화면이 비어 있음(시청 기록 없음) |
| 후속 동작 | 집계값(시청자 수·진척률 등)을 확인할 수 있음 | 집계값을 확인할 수 없음(데이터 소스가 비어 있어 판단 불가) |

---

## 2. 재현 절차·재현성

### 2.1 재현 절차

1. QA 환경에서 동영상 세미나의 동영상을 시청한다(시청자·시청 일시·대상 seminar_access_uid는 **불명**)
2. 관리 화면(web)의 아래 URL에 접속한다
   - https://company.development.app2.app0-dev.example/movie-seminar/report/1989?access_code=73a4dd63-8691-4818-a18e-95400027dc22
   - https://company.development.app2.app0-dev.example/movie-seminar/report/1993?access_code=73a4dd63-8691-4818-a18e-95400027dc22
3. 시청 기록이 표시되지 않는 것을 확인한다

### 2.2 재현성·커버리지

| 시도 조건 | 결과 |
|---|---|
| PC / Chrome(관리 화면 쪽) | 미검증(사용자 환경은 명시되지 않음) |
| 모바일 / iOS Safari(관리 화면 쪽) | 미검증 |
| seminarId=1989 | ❌(시청 기록이 표시되지 않음) |
| seminarId=1993 | ❌(시청 기록이 표시되지 않음) |
| 다른 seminarId(정상 케이스 비교) | 미검증 |
| 같은 access_code·다른 seminar | 미검증 |

### 2.3 첨부 자료

- 동영상: 없음
- 스크린샷: 없음
- 브라우저 콘솔 로그: 없음
- 백엔드 로그: 미수집(Phase 2에서 수집)
- DB 스냅샷: 미수집(Phase 2에서 수집)

---

## 3. 예상 원인의 원인 구분(가설·Phase 3에서 검증)

> **주의**: 이 섹션은 Phase 1 시점의 **가설 메모**다. 확정 사실이 아니다. Phase 2의 로그·DB 조사로 각 분기를 검증하고, Phase 3의 code-researcher가 근본 원인을 확정한다.

### 3.1 데이터 흐름 개요(전제 정리)

```
[1] 사용자 시청 → app1-frontend
[2] POST /api/companies/{companyCode}/jobs/{jobCode}/seminars/{seminarAccessUid}/movies/{movieId}/movie-logs
    handler: app1-frontend/src/app/api/companies/[companyCode]/jobs/[jobCode]/seminars/[seminarAccessUid]/movies/[movieId]/movie-logs/route.ts
    libs:    app1-frontend/src/libs/movie-log.server.ts (createMovieLog)
[3] DB: movie_logs 테이블(원본 로그, progress JSON)
[4] hourly batch: app1/scripts/batch/hourly/movie-log-summary.ts
    - movie_logs_summary_cursor.last_executed_at을 커서로 차분 집계
    - movie_logs_movie_summary / movie_logs_seminar_summary에 INSERT
[5] 관리 화면 (web /movie-seminar/report/[seminarId])
    libs: app1/services/web/src/libs/movie-logs.server.ts (movieLogsMovieSummary.findFirst)
          app1/services/web/src/libs/movie-log-summary.server.ts (movieLogsSeminarSummary 경유)
    => 관리 화면은 집계 테이블만 본다. 원본 로그 movie_logs는 읽지 않는다
```

### 3.2 주요 테이블(PostgreSQL / web의 schema.prisma)

- `movie_logs`: 원본 로그. `job_applicant_id`, `seminar_info_id`, `movie_info_id`, `progress`(JSON), `created_at`
- `movie_logs_movie_summary`: 동영상 단위 집계
- `movie_logs_seminar_summary`: 세미나 단위 집계
- `movie_logs_summary_cursor`: 배치 커서(id=1 고정, `last_executed_at`)
- `SeminarInfo`: id=1989, 1993 레코드가 존재하는지 확인 필요

### 3.3 원인 구분 포인트(가설 A / B / C)

| 분기 | 가설 | 원인 구분 관점 | Phase 2에서 확인할 것 |
|---|---|---|---|
| **A** | `movie_logs`에 레코드 자체가 없음 | POST가 실패했거나, 애초에 사용자가 시청하지 않음(시청 UI에 도달하기 전에 이탈, 재생 이벤트 발생 실패) | - `movie_logs` 테이블에서 `seminar_info_id IN (1989, 1993)` 레코드 건수<br>- app1-frontend 쪽 API 로그(POST `/movie-logs`의 성공/실패)<br>- 시청자의 userId·access 정보 |
| **B** | `movie_logs`는 있지만 `movie_logs_movie_summary` / `movie_logs_seminar_summary`가 없음 | hourly 배치가 미실행 또는 실패, 혹은 집계 대상에서 누락 | - `movie_logs_movie_summary` / `movie_logs_seminar_summary`에서 `seminar_info_id IN (1989, 1993)` 건수<br>- 배치 로그(`movie-log-summary.ts`)의 마지막 실행과 예외 |
| **C** | 배치 커서 `movie_logs_summary_cursor.last_executed_at`이 오래됨 | 배치가 멈췄거나, 시청 시각이 커서보다 나중이라 아직 집계 대상이 아님 | - `movie_logs_summary_cursor.last_executed_at`의 현재값<br>- 최근 배치 실행 이력(hourly이므로 시청 후 1시간 미만이면 정상적으로 미집계일 수 있음) |

### 3.4 보충

- `movie-log-summary.ts`는 **hourly 배치**이므로, 시청 후 1시간 미만이면 「정상적인 미집계」일 가능성도 있다(시청 시각이 「오늘(2026-05-26)」이라고만 알려져 있어 특정 필요).
- 시청자의 userId / 메일 주소·시청한 세미나의 `seminar_access_uid`·시청 시각은 **불명**. Phase 2의 로그 조사에서 보완하는 것이 전제.

---

## 4. 확정 사실(Phase 2에서 기입)

### 4.1 DB 조회 결과(사용자 실행·QA 환경 app2-development)

조회 일시: 2026-05-26(Phase 2 착수 시점)

#### 4.1.1 `seminar_infos`

| id | name | is_open | created_at | seminar_publish_start_datetime | deleted_at |
|---|---|---|---|---|---|
| 1989 | 담당자B 테스트 세미나 | true | 2026-05-26T02:11:48Z | (미지정) | NULL |
| 1993 | 담당자B 테스트 세미나 ② | true | 2026-05-26T03:47:00Z | **2026-07-30T15:00:00Z(미래 날짜)** | NULL |

특이 사항:
- seminar_info_id=1993은 `seminar_publish_start_datetime`이 **미래 날짜**. 시청자 쪽 UI에서 접근 가능했는지는 별도 확인 필요(프런트 쪽 가드 조건에 따라 다름).

#### 4.1.2 `seminar_access_uid`

| seminar_info_id | seminar_access_uid |
|---|---|
| 1989 | `42c2c0e50ef8…` |
| 1993 | `3a2b52cbbb5a…` |

#### 4.1.3 `movie_infos`

각 `movie_duration` = 14초.

- seminar_info_id=1989:
  - movie_info_id=1: **deleted_at=2026-05-26T02:31:00Z(삭제됨)**
  - movie_info_id=2, 3, 4: created_at=2026-05-26T03:40:04Z 부근, deleted_at=NULL
- seminar_info_id=1993:
  - movie_info_id=1, 2: created_at=2026-05-26T03:47:01Z, deleted_at=NULL

#### 4.1.4 `movie_logs`(원본 로그)

- `WHERE seminar_info_id IN (1989, 1993)`: **0건**

#### 4.1.5 `movie_logs_movie_summary`

- seminar_info_id=1989 / movie_info_id=2, 3만 레코드 존재
- 모두 `watch_count=0`, `unique_users=0`
- created_at=2026-05-26T03:00:34Z

#### 4.1.6 `movie_logs_seminar_summary`

- seminar_info_id=1989만 레코드 존재
- `total_watch_count=0`
- created_at=2026-05-26T03:00:34Z

#### 4.1.7 `movie_logs_summary_cursor`

- `last_executed_at=2026-05-26T06:00:25Z`(Phase 2 착수 시각의 약 2분 10초 전)
- → **배치는 정상 가동 중**

### 4.2 원인 구분 결과(Phase 1 §3.3 가설 A/B/C에 대한 판정)

| 분기 | 가설 | 판정 | 근거 |
|---|---|---|---|
| A | `movie_logs`에 레코드 자체가 없음 | **✅ 해당** | §4.1.4에서 seminar_info_id IN (1989, 1993)은 0건 |
| B | 원본 로그는 있으나 집계가 없음 | ❌ 부정 | §4.1.5 / §4.1.6에서 집계 테이블에는 레코드가 존재하며, 다만 원천 데이터가 0건이므로 watch_count=0으로 정상 집계됨 |
| C | 배치 커서가 오래됨/배치 정지 | ❌ 부정 | §4.1.7에서 `last_executed_at`이 2분 10초 전 = 최근까지 정상 가동 |

**확정**: 원인은 분기 A(`movie_logs`에 INSERT가 이루어지지 않음). Phase 2의 남은 과제는 「왜 POST `/movie-logs`가 DB에 도달하지 않는가」를 로그에서 특정하는 것.

### 4.3 app1-frontend 서버 로그 조사(qa-log-collector 수집분)

#### 4.3.1 참조한 로그 소스

- **증상 카테고리**: API 핸들러 도달성/POST 수신 상황
- **수집 카테고리**: `web`(Cloud Run: `web-app2-development` — app1-frontend Next.js)
- **ENV_KEY**: `app2-dev`(고정) / project_id: `app2-development`

#### 4.3.2 사용한 쿼리

```bash
# (a) /movie-logs를 포함하는 POST/GET을 핀포인트로
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-dev \
  "2026-05-26T11:00:00+09:00" "2026-05-26T16:00:00+09:00" \
  'httpRequest.requestUrl=~"movie-logs"'

# (b) movie-seminar 하위의 모든 접근
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-dev \
  "2026-05-26T11:00:00+09:00" "2026-05-26T16:00:00+09:00" \
  'httpRequest.requestUrl=~"movie-seminar"'

# (c) 기간 내 전체 POST(누락 확인용)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-dev \
  "2026-05-26T11:00:00+09:00" "2026-05-26T16:00:00+09:00" \
  'httpRequest.requestMethod="POST"'

# (d) 시청 로그 핸들러의 try/catch 에러 stdout
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-dev \
  "2026-05-26T11:00:00+09:00" "2026-05-26T16:00:00+09:00" \
  'textPayload=~"視聴ログ" OR jsonPayload.message=~"視聴ログ"'

# (e) 인증 세션 API 접근(시청자 IP 특정)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-dev \
  "2026-05-26T12:30:00+09:00" "2026-05-26T13:00:00+09:00" \
  'httpRequest.requestUrl=~"/api/auth/session"'
```

#### 4.3.3 원본 로그 파일(무가공)

- 신규 수집: 5개
  - `.claude/logs/20260526150958_app2-dev_web.json` — 쿼리(a): movie-logs 포함 = **0건**
  - `.claude/logs/20260526151021_app2-dev_web.json` — 쿼리(b): movie-seminar 포함 = **150건**
  - `.claude/logs/20260526151103_app2-dev_web.json` — 쿼리(c): 전체 POST = 1000건(limit에서 잘림)
  - `.claude/logs/20260526151131_app2-dev_web.json` — 쿼리(d): 「視聴ログ」(시청 로그) 에러 stdout = **0건**
  - `.claude/logs/20260526151148_app2-dev_web.json` — 쿼리(e): 세션 API(12:30-13:00 JST) = 9건

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장되어 있다. 아래 §4.3.4 ~ §4.3.6은 관련 엔트리만 추출한 것. 다른 관점으로 다시 추출할 경우 원본 로그를 다시 참조한다.

#### 4.3.4 집계: POST `/movie-logs`의 도달 상황

| 관점 | 건수 | 소스 |
|---|---|---|
| `requestUrl=~"movie-logs"`인 HTTP 요청 총수(GET/POST 불문)| **0** | (a) |
| 기간 내 전체 POST 1000건 중 URL에 `movie-logs`를 포함하는 것 | **0** | (c) |
| 기간 내 전체 POST 1000건 중 seminar 1989 access_uid(`42c2c0e5…`)를 포함하는 것 | **0** | (c) |
| 기간 내 전체 POST 1000건 중 seminar 1993 access_uid(`3a2b52cb…`)를 포함하는 것 | **0** | (c) |
| 기간 내 stdout에서 「視聴ログ」(시청 로그)를 포함하는 로그 행(`console.error('視聴ログ記録エラー', error)` 등) | **0** | (d) |

기간 내 전체 POST 상위 URL(패턴별):

| 건수 | URL 패턴 |
|---|---|
| 512 | `/api/action-logs` |
| 61 | `/api/upload-video-chunk` |
| 47 | `/api/ai-backend/api/tokenize_text(/)` |
| 30 | `/api/auth/callback/credentials` |
| 30 | `/api/ai-backend/api/interview_response(/)` |
| 9 | `/api/redis/...` 각종 |
| 7 | `/api/ai-backend/api/feedback_report/generate(/)` 외 |

→ 서버 자체는 POST를 정상 처리하고 있다. **movie-logs 핸들러의 요청 경로만 완전히 빠져 있다**.

#### 4.3.5 집계: 대상 seminar에 대한 HTTP 접근(GET)

| seminar | access_uid(단축) | 관련 HTTP 요청 건수 | 시청 페이지 `/movie-seminar/{uid}/{movieId}`에 대한 GET 건수 |
|---|---|---|---|
| 1989 | `42c2c0e5…` | 39건(GET 200 / 307의 인증 왕복 + RSC 프리페치) | **11건**(movieId=2, 3, 4에 대한 RSC 프리페치) |
| 1993 | `3a2b52cb…` | **0건** | **0건** |

→ seminar 1993은 HTTP 요청 수준에서 접근이 전혀 없다(§4.1.1에서 `seminar_publish_start_datetime=2026-07-30T15:00:00Z`(미래)가 설정된 것과 정합할 가능성).

→ seminar 1989는 시청 페이지 URL에 대한 접근은 있지만, 모두 **`_rsc=...` 쿼리 파라미터가 붙어 있다**(Next.js App Router의 RSC 프리페치/Server Component 요청). **완전한 화면 전환/hydration 완료를 보여 주는 요청은 별도 검증 필요**.

#### 4.3.6 추출 타임라인(이번 버그 관련 엔트리)

**추출 기준**:
- 대상 seminar_access_uid(1989: `42c2c0e5…`, 1993: `3a2b52cb…`)를 포함하는 HTTP 요청
- `movie-logs`를 포함하는 HTTP 요청(메서드 불문)
- 기간: 2026-05-26 02:11 ~ 06:00 UTC(11:11 ~ 15:00 JST)
- 제외: 인증 흐름 이외의 무관한 API, 정적 에셋(`_next/static/...`)

**소스 범례**: BE = web-app2-development (Cloud Run) / LB = HTTP Load Balancer(이번에는 미수집) / FE = Frontend Console(이번에는 미수집)

| 시각 (UTC) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 02:11:48 | DB | `seminar_infos.id=1989` 생성 | publish_start 미지정 |
| 02:27:20 | BE | GET 307 `/movie-seminar/{1989uid}` → `/sign-in` 리다이렉트 | 시청자 IP 203.0.113.30, 미인증 |
| 02:27:21~32 | BE | sign-in → 세미나 톱 복귀(GET 200) | 인증 완료 |
| 02:31:00 | DB | `movie_infos.id=1`(seminar 1989) 삭제(deleted_at) | 관련: 삭제된 동영상 있음 |
| 02:35:43 | BE | GET 200 `/movie-seminar/{1989uid}` 톱 | 시청자 IP 203.0.113.30 |
| 03:40:04 | DB | `movie_infos.id=2,3,4`(seminar 1989) 생성 | 동영상이 갖춰진 시점 |
| 03:40:41 | BE | GET 200 `/movie-seminar/{1989uid}/2` `?_rsc=11dni` | RSC 프리페치, 203.0.113.30 |
| 03:40:41 | BE | GET 200 `/movie-seminar/{1989uid}/3` `?_rsc=11dni` | 위와 같음 |
| 03:40:41 | BE | GET 200 `/movie-seminar/{1989uid}/4` `?_rsc=11dni` | 위와 같음 |
| 03:40:45 | BE | GET 200 `/movie-seminar/{1989uid}/2` `?_rsc=...` (×2) | 시청 페이지 재접근 |
| 03:40:56 | BE | GET 200 `/movie-seminar/{1989uid}/3` `?_rsc=...` (×2) | 시청 페이지 재접근 |
| 03:41:03 | BE | GET 200 `/movie-seminar/{1989uid}/4` `?_rsc=...` (×2) | 시청 페이지 재접근 |
| 03:47:00 | DB | `seminar_infos.id=1993` 생성, publish_start=2026-07-30(미래) | |
| 03:47:01 | DB | `movie_infos.id=1,2`(seminar 1993) 생성 | |
| 03:47:41 | BE | GET 200 `/movie-seminar/{1989uid}/4` `?_rsc=11dni` | 시청자의 마지막 접근 |
| 03:47:41 | BE | GET 200 `/movie-seminar/{1989uid}/3` `?_rsc=11dni` | 위와 같음 |
| **02:11~06:00 기간 중** | BE | **POST `/movie-logs` 요청 = 0건** | (a)(c)에서 확인 |
| **02:11~06:00 기간 중** | BE | **`'視聴ログ記録エラー'` stdout = 0건** | (d)에서 확인 |
| 06:00:25 | DB | `movie_logs_summary_cursor.last_executed_at` 갱신 | 배치 정상 가동 |

#### 4.3.7 확정 사실(Phase 2 요약)

1. **POST `/api/companies/.../movie-logs` 요청은 Cloud Run(`web-app2-development`)에 1건도 도달하지 않았다**(기간: 2026-05-26 02:11 ~ 06:00 UTC).
2. 핸들러의 `try/catch`에서 출력되는 `'視聴ログ記録エラー'` stdout도 0건 → 애초에 핸들러에 들어가지 않았다.
3. seminar 1989의 시청 페이지 URL(`/movie-seminar/{uid}/{movieId}`)에 대한 GET은 **RSC 프리페치(`?_rsc=...`) 포함 11건 발생**했다. 시청자는 시청 페이지 URL까지는 도달했다(적어도 클라이언트가 해당 URL을 요청했다).
4. seminar 1993에 대한 HTTP 요청은 **완전히 0건**. 시청자는 1993에는 도달하지 않았다.
5. 서버는 같은 시간대에 `/api/action-logs` 512건, `/api/upload-video-chunk` 61건 등의 POST를 정상 수리했으며, POST 경로 전반의 장애는 아니다.

#### 4.3.8 미확정 사항(Phase 3에서 추적)

1. 시청자가 브라우저에서 실제로 동영상을 재생했는지 불명(재생 이벤트가 발생한 흔적이 없음)
   - `_rsc=...`가 붙은 GET은 링크 프리페치로도 발생할 수 있으므로, 시청 페이지에 실제로 전환했는지/동영상 `<video>` 요소까지 렌더링되었는지 확정할 수 없다
   - Frontend Console / Network 탭 캡처는 수집되지 않았다
2. POST `/movie-logs`를 발생시키는 **클라이언트 쪽 hook/타이밍**이 무엇인지는 코드를 읽지 않으면 특정 불가(Phase 3에서 code-researcher가 담당)
3. 시청자가 재생을 시도했지만 「동영상 컴포넌트가 마운트되지 않음」「재생 버튼이 나타나지 않음」 등의 UI 결함이 있었을 가능성 → QA 담당자에게 확인 필요
4. seminar 1993이 `seminar_publish_start_datetime=2026-07-30`(미래)이라 시청자 쪽에서 접근할 수 없었는지는 재현 테스트나 코드 확인으로 별도 확정 필요(다만 이번 버그의 주 문제는 아닐 가능성이 높음)

## 5. 근본 원인(Phase 3 / code-researcher 결과)

### 5.1 POST `/movie-logs` 실행 흐름(호출 그래프)

시청 페이지 표시~로그 전송까지의 배선:

```
[시청 페이지 layout]
  src/app/(entry)/movie-seminar/[seminar_access_uid]/[movie_id]/layout.tsx
    └─ <RecordingMovieLogProvider>
         src/components/features/movie-seminar/movie-log-context/recording-movie-log-provider.tsx
           const recordMovieLog = useRecordMovieLog();           ← (A) fetch 함수를 생성
              src/components/features/movie-seminar/movie-log-context/hooks/use-record-movie-log.hook.ts
                const companyCode = searchParams.get('company_code');  ← URL 쿼리에 의존
                const jobCode    = searchParams.get('job_code');       ← URL 쿼리에 의존
                if (!companyCode || !jobCode) return;                  ← early return
                fetchWithCsrf(`/api/companies/.../movie-logs`, { POST, keepalive })

           <MovieLogProvider recordMovieLog={recordMovieLog}>
              src/components/features/movie-seminar/movie-log-context/movie-log-context.tsx
                ↓ Context를 거쳐 <VideoWithLogging>에 재생 구간(Progress)을 축적
                ↓ sendLog()가 다음 3가지 트리거로 recordMovieLog를 호출:
                  - 경로 변경 (pathname 변화) → useEffect[pathName] (L139-167)
                  - delayedLogTimer (PC=5s / Touch=1s, 정지 후) → useEffect[progresses, start, ...] (L93-117)
                  - beforeunload → useEffect[handleBeforeUnload] (L169-177)

[시청 페이지 page]
  src/app/(entry)/movie-seminar/[seminar_access_uid]/[movie_id]/page.tsx
    └─ <MovieSeminarWatch movie={...} />
         src/components/contents/movie-seminar-watch/movie-seminar-watch.tsx
           └─ <VideoWithLogging movieId={..} videoSrc={..} />
                src/components/features/movie-seminar/video-with-logging/video-with-logging.tsx
                  <video onPlay onPause onEnded onTimeUpdate />
                    → logVideoEvent() → useMovieLog().addProgress(...) / setStart(...)
                  document.visibilitychange → logVideoEvent('pause' | 'play')

[시청 페이지로 가는 동선]
  src/components/features/movie-seminar/movie-list/movie-list.tsx
    └─ <MovieItem href={getMovieHref(movie.movie_id)} />
         src/components/features/movie-seminar/movie-item/movie-item.tsx
           <Link href={href} />
           href = `/movie-seminar/${encodeURIComponent(seminarAccessUid)}/${movieId}`
                                                                              ↑
                                            ★ company_code / job_code 쿼리는 부여되지 않음
```

포인트:
- `useRecordMovieLog`는 **URL 쿼리 `company_code` / `job_code`를 source of truth**로 삼는다(hook 안 주석 L11-12에도 명시)
- 시청 페이지로의 전환은 `<MovieItem>` → `<Link>`로 이루어지며, href에는 세미나 UID와 movieId만 포함된다(`movie-list.tsx` L9, `movie-seminar-list.tsx` L14, `movie-item.tsx` L15)
- middleware `saveQueryParams`(`src/middleware/save-query.ts` L33-68)는 받은 쿼리를 **Cookie에 저장할 뿐이며 URL 쿼리에 다시 붙이지 않는다**. 클라이언트의 `useSearchParams().get(...)`은 Cookie를 보지 않는다
- 시청 페이지의 page/layout은 `getServerSession(config)`로 세션에서 `company_code` / `job_code`를 해결하지만, 이는 Server Component의 지역 변수이며 `useRecordMovieLog`(Client Component)에는 전달되지 않는다

### 5.2 「POST가 나가지 않는 시나리오」 열거

| # | 시나리오 | 코드상 근거 | 확정 사실과의 정합 |
|---|---------|--------------|--------------|
| **S1** | 시청 페이지 URL에 `company_code` / `job_code` 쿼리가 붙어 있지 않아, `useRecordMovieLog`의 early return으로 fetch 자체가 실행되지 않음 | `use-record-movie-log.hook.ts:22` `if (!companyCode || !jobCode) return;` / `movie-item.tsx:15`의 `<Link href={href} />`가 `getMovieHref()`(`movie-seminar-list.tsx:14`)의 URL을 그대로 사용하며 `company_code` / `job_code`를 부여하지 않음 | ✅ **완전 일치**. Phase 2 §4.3.5에서 seminar 1989 시청 페이지에 대한 GET 11건은 **모두 `?_rsc=...`뿐이고 `company_code` / `job_code` 쿼리가 없음**(목록 페이지 최초 도달 시에만 쿼리 있음). POST 0건·stdout 에러 0건과 정합 |
| S2 | progresses 배열이 빈 채로 sendLog가 호출되어 payload validation에서 건너뜀 | `movie-log-context.tsx:54-66`에서 `progressesToSend.length > 0` 조건을 만족하지 않으면 `recordMovieLog`를 호출하지 않음 | ❌ S1과 모순되지 않음(이것이 작동하기 전에 S1에서 fetch 자체가 일어나지 않음). 다만 독립 시나리오로는 「재생 이벤트가 발생하지 않음/타이머가 끝나기 전에 이탈」이 함께 일어나는 케이스. 확정 사실만으로는 판정 불가(클라이언트 동작의 흔적이 없음) |
| S3 | currentSeminarAccessUid / currentMovieId가 미설정이라 sendLog가 건너뜀 | `movie-log-context.tsx:54-58` `typeof currentSeminarAccessUid === 'string' && typeof currentMovieId === 'string'` 체크 / `useEffect[movie_id, seminar_access_uid]`(L129-137)에서 최초 렌더링 시에만 set | ❌ 보통은 시청 페이지로 라우팅 → useParams가 값을 반환 → 최초 useEffect에서 set되므로, 확정 사실에서 파생되지 않음 |
| S4 | fetchWithCsrf 안에서 예외가 발생해 `.catch(console.error)`로 삼켜짐 | `use-record-movie-log.hook.ts:28-35`의 `.catch((error) => console.error(...))` | ❌ Phase 2 §4.3.4 (d)에서 `'Failed to record movie log'` 문구를 포함한 stdout은 **0건**. 객관적으로 이 경로는 일어나지 않았음(※다만 console.error는 **클라이언트 쪽**에 남는 로그라 Cloud Run stdout에는 실리지 않을 가능성이 높음. 서버 stdout의 `'視聴ログ記録エラー'` 0건이 더 무거운 증거) |
| S5 | keepalive: true의 body 크기 64KB 제한 초과로 전송되지 않음 | `use-record-movie-log.hook.ts:31`의 `keepalive: true` / Fetch spec 제한 | ❌ progresses는 구간당 수십 바이트에 불과해, 14초 동영상으로는 1KB에도 도저히 미치지 못함 |
| S6 | MovieLogProvider 밖에서 hook이 호출되어 throw | `movie-log-context.tsx:194-199`의 `useMovieLog` 내부 throw | ❌ layout에서 반드시 Provider로 감싸져 있음. throw되면 클라이언트 에러로 바로 드러났을 것 |

### 5.3 가장 유력한 가설(확정적 근거 있음)

**S1이 직접 원인**:

시청 페이지 URL에 `company_code` / `job_code` 쿼리가 없어서 `useRecordMovieLog`의 early return이 항상 성립하고, `fetchWithCsrf` 자체가 호출되지 않는다. 그 결과 Cloud Run에는 요청이 1건도 도달하지 않고 `movie_logs` 테이블도 빈 채로 남는다.

**확정적인 근거**:

1. **코드**: `use-record-movie-log.hook.ts:17-22`에서 URL 쿼리만 참조하며, Cookie·session·useSession 어느 쪽으로도 fallback하지 않는다
2. **시청 페이지로 가는 동선**: `movie-item.tsx:15`의 `<Link href={href} />`는 `/movie-seminar/{uid}/{movieId}` 형식의 href만 생성한다(`movie-list.tsx:9-11`, `movie-seminar-list.tsx:14`)
3. **middleware**: `save-query.ts:32-68`은 쿼리를 **Cookie에 저장할 뿐** URL에 다시 붙이지 않는다
4. **관측 로그**: Phase 2 §4.3.5 / 이 섹션 §5.1에서 확인한 대로, 시청 페이지에 대한 GET(11건)은 **모두 `?_rsc=...`뿐**이며 `company_code` / `job_code` 쿼리가 완전히 빠져 있다
5. **테스트**: `use-record-movie-log.hook.test.ts:97-120`에서 「company_code 누락 → fetch는 호출되지 않음」이 **이상 케이스의 정상 사양**으로 되어 있어, 현재 테스트는 early return 동작을 보장하고 있다

**설계상의 부정합 지점(배경 원인)**:

- 같은 페이지의 **Server Component**(`page.tsx` L21, `layout.tsx`, `@navigation/page.tsx` L23)는 `getServerSession(config).user.company_code`로 세션에서 해결한다
- 반면 **Client Component(hook)**는 URL 쿼리에서 가져온다
- middleware의 Cookie 저장(`saveQueryParams`)은 있지만, `useRecordMovieLog`는 이 Cookie를 fallback으로 보지 않는다
- `src/app/api/action-logs/route.ts:111`은 `session?.user?.company_code || cookieStore.get('company_code')?.value || null`이라는 3단 fallback을 구현하고 있으며, 이것이 이 프로젝트의 표준 패턴이다. `useRecordMovieLog`만 이 패턴에서 벗어나 있다

### 5.4 확정 사실과의 대조·남은 미해명 지점

확정 사실과의 대조:

- ✅ §4.3.4 「POST `/movie-logs`의 Cloud Run 도달 0건」 → S1로 완전히 설명됨(fetch 자체가 호출되지 않음)
- ✅ §4.3.4 「`'視聴ログ記録エラー'` stdout 0건」 → S1로 완전히 설명됨(서버 핸들러에 들어가지 않음)
- ✅ §4.3.5 「시청 페이지에 대한 GET은 `?_rsc=...`뿐」 → 시청자는 분명히 시청 페이지로 전환했다(RSC 페이로드의 fetch가 완료됨 = Server Component 렌더링 자체는 성공). 다만 URL에 `company_code` / `job_code`가 없다는 것은 §5.3-(4)에서 확정
- ✅ §4.1.4 「`movie_logs` 테이블 0건」 → S1로 완전히 설명됨

남은 미해명 지점(**S1을 원인으로 판정하는 데 추가 조사가 필수는 아님**. 이번 버그의 근본 원인 특정으로는 완결됨):

1. **사용자가 실제로 동영상을 재생했는가**: 프런트 Console / Network 탭 캡처는 없다. 다만 「사용자는 시청했다고 주장」하는 전제를 채택하면, S1은 재생 여부와 무관하게 fetch 자체를 실행시키지 않으므로 근본 원인 확정에 영향이 없다
2. **seminar 1993에 대한 접근 0건**: §4.1.1에서 publish_start=2026-07-30(미래). 시청자 쪽 UI 가드 확인은 이번 버그의 주제가 아니므로 미추적(별도 Issue로 분리할지 판단 필요)
3. **「`company_code` 쿼리 없이 시청 페이지에 도달하는 동선」이 언제·어떤 변경으로 들어왔는가**: git log 추적은 수정 구현 단계에서 test-implementer / fix-implementer가 회귀 범위를 특정하기 위해 수행해야 함

## 6. 수정 방침(Phase 3 / code-researcher 결과)

### 6.1 수정 방향(2안)

수정의 핵심은 **`useRecordMovieLog`가 `company_code` / `job_code`를 URL 쿼리에 의존하지 않게 하는** 것. 이 프로젝트의 표준 패턴(`src/app/api/action-logs/route.ts:111`)에 맞춘다.

**Option A(권장): hook을 session 기반으로 전환**

- 대상: `src/components/features/movie-seminar/movie-log-context/hooks/use-record-movie-log.hook.ts`
- 변경 내용:
  - `useSearchParams` 대신 `useSession()`(`next-auth/react`)에서 `session?.user?.company_code` / `session?.user?.job_code`를 취득
  - 취득하지 못하면 early return은 유지(미인증 시 보호)
- 영향 범위(호출처):
  - `src/components/features/movie-seminar/movie-log-context/recording-movie-log-provider.tsx:17`(hook 사용처는 이 한 곳뿐)
- 영향 범위(외부 전제):
  - `RecordingMovieLogProvider`를 사용하는 레이아웃 전체(`src/app/(entry)/movie-seminar/[seminar_access_uid]/[movie_id]/layout.tsx`)가 `SessionProvider` 하위에 있어야 한다. `(entry)` 그룹의 루트 레이아웃에서 `SessionProvider`가 제공되는지 확인 필요(이미 session을 쓰는 다른 페이지가 많으므로 거의 확실히 제공되고 있음)
- 회귀 테스트 관점(test-implementer용):
  - `useSession` 반환값 mock 패턴으로 3가지 케이스: 인증 완료(company_code+job_code 모두 있음) / 인증 완료지만 company_code 누락 / 미인증
  - 기존 테스트 `use-record-movie-log.hook.test.ts`의 「이상 케이스: company_code 누락 → fetch 호출되지 않음」「이상 케이스: job_code 누락 → fetch 호출되지 않음」은 사양 변경으로 다시 작성 필수(mock 대상을 `useSearchParams` → `useSession`으로 변경)

**Option B: URL 쿼리 + Cookie fallback을 hook 안에 구현**

- 대상: 위와 같음
- 변경 내용: `useSearchParams` → null이면 `document.cookie`에서 `company_code` / `job_code`를 읽음(middleware가 저장해 둠)
- 영향 범위: hook 내부만. Provider 구조는 변경 불필요
- 리스크: Cookie 읽기는 hydration 불일치를 일으킬 수 있음. useEffect에서 setState하는 형태로 바꿔야 하며 hook의 동기 인터페이스가 깨짐
- 회귀 테스트 관점: Cookie mock 패턴이 추가됨

**판단**:
- **Option A 권장**. 이유는 (1) 서버 쪽(page.tsx, layout.tsx, @navigation/page.tsx)도 session에서 해결하므로 클라이언트 쪽도 같은 소스로 맞추는 것이 정합적 (2) URL 쿼리 전파 실수에 대해 재발을 막을 수 있음 (3) 이 프로젝트의 다른 hook(`useSession` 사용 예 다수)과 정합 (4) Cookie 읽기의 hydration 문제를 피할 수 있음

### 6.2 수정 대상(구체적인 파일:행 번호)

주요 수정:
- `src/components/features/movie-seminar/movie-log-context/hooks/use-record-movie-log.hook.ts:1-39`(전면 재작성. `useSearchParams`를 `useSession`으로 치환하고 의존성 배열·early return 조건을 조정)

테스트 수정:
- `src/components/features/movie-seminar/movie-log-context/hooks/use-record-movie-log.hook.test.ts:22-31`(`vi.mock('next/navigation', ...)`을 `vi.mock('next-auth/react', ...)`로 치환, `mockUseSearchParams`를 `mockUseSession`으로 변경)

영향을 받는 호출처(**코드 변경은 불필요**하지만 동작 확인 필요):
- `src/components/features/movie-seminar/movie-log-context/recording-movie-log-provider.tsx:17`
- 이를 거치는 레이아웃: `src/app/(entry)/movie-seminar/[seminar_access_uid]/[movie_id]/layout.tsx`

### 6.3 최소 차분 원칙

- **이번 PR에서 하지 않는 것**:
  - `MovieItem`의 href에 `company_code` / `job_code`를 붙이는 수정(패치 방식이며 시청 페이지 URL의 쿼리 의존이 남음 = 재발 리스크가 남음)
  - `saveQueryParams` middleware 재검토(영향 범위가 지나치게 큼)
  - 다른 hook의 URL 쿼리 → session 전환(같은 종류의 숨은 버그가 있으면 별도 Issue로 대응)

### 6.4 회귀 리스크

| 관점 | 리스크 | 대책 |
|---|---|---|
| `SessionProvider` 미배치 | 시청 페이지가 `useSession`에서 에러가 남 | `(entry)` 레이아웃의 provider 구성을 확인. 이미 다른 페이지에서 `useSession`이 동작하는 실적이 있으면 문제없음 |
| 미인증 사용자의 시청 페이지 도달 | session이 null이라 다시 fetch가 실행되지 않음 | middleware `authGuard`로 `/movie-seminar/:path*`가 보호되는지 확인(middleware.ts:117에서 matcher 대상. authGuard가 걸리는 전제) |
| Storybook에서의 mock | 기존 Storybook이 `useSearchParams`를 mock하고 있으면 hook 동작이 달라짐 | `recording-movie-log-provider.tsx`를 `useSession` 의존으로 전환하기 전에 관련 stories를 확인 |

### 6.5 확인해야 할 주변 사항

수정 구현에 착수하기 전에 task-manager / fix-implementer가 확인해야 할 항목:

1. `(entry)` 그룹의 루트 레이아웃에서 `SessionProvider`가 제공되는가
2. `session.user`의 타입 정의(`next-auth.d.ts` 등)에 `company_code` / `job_code`가 포함되어 있는가
3. middleware `authGuard`가 `/movie-seminar/:path*`를 보호하는가(matcher는 등록 완료)
4. seminar 1993이 `seminar_publish_start_datetime` 미래 날짜라 접근 불가인 건은 이번 버그와 **독립적**(수정 후에도 재현 불필요. 다만 별도 Issue로 기록할지는 판단 필요)
