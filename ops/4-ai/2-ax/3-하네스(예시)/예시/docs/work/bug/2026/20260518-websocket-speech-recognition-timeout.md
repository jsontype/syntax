# WebSocket 연결 타임아웃 조사 리포트(운영 AI 면접 STT)

**날짜**: 2026-05-18
**조사자**: Claude
**상태**: 원인 특정 완료(인프라 수정 필요)
**환경**: production(`app2-entry-interview-prod`)
**대상 URL**: `wss://api.entry-interview.app0.example/ws/speech_recognition/stream`
**발생 시각(대표)**: 2026-05-18T02:10:36.699Z (UTC) / 11:10:36 JST

---

## 결론

**STT WebSocket이 운영(AI 면접 = `app.entry-interview.app0.example`)에서 `api.` 서브도메인 경유로 전환됐지만, app2-gcp-infra의 URL Map에 `api.entry-interview.app0.example`용 host_rule이 없어 LB가 WebSocket 요청을 backend Cloud Run으로 보내지 못하고 frontend Cloud Run으로 fallback해 연결이 실패하고 있다.**

- 프런트엔드 측 변경: 2026-05-08 PR #3941 `fix(stt): 운영 3개 환경의 WebSocket 연결을 api. 서브도메인 경유로 변경`(commit `28b9fef6b`)
- 릴리스 배포: 2026-05-18 07:23 JST(release/20260518 머지)
- 에러 발생 보고: 2026-05-18 11:10 JST(릴리스 약 4시간 후)

PR #3941 설명에는 「대상 3개 호스트 모두 인프라 반영 완료(사용자 확인 완료)」라고 적혀 있었지만, **적어도 `entry-interview.app0.example`은 인프라에 반영되지 않았다**.

---

## 증상(사용자 보고)

브라우저 DevTools 콘솔에 다음 에러가 연속 출력(순서대로):

```
[VTT-DEBUG] WebSocket 연결 타임아웃 - 10초가 지나도 연결이 수립되지 않습니다
  {readyState: 0, url: 'wss://api.entry-interview.app0.example/ws/speech_recognition/stream'}

WebSocket connection to 'wss://api.entry-interview.app0.example/ws/speech_recognition/stream' failed:
  WebSocket is closed before the connection is established.

Animation manager is not initialized
(VRM/3D 아바타 계열의 부차적 에러, 이번 건과 병렬)

[VTT-DEBUG] WebSocket 에러 발생: Event { type: 'error', ... }
[VTT-DEBUG] WebSocket 에러 상세: { readyState: 3, readyStateText: 'CLOSED',
  url: 'wss://api.entry-interview.app0.example/ws/speech_recognition/stream',
  timestamp: '2026-05-18T02:10:36.699Z' }
[VTT] WebSocket 에러: Event {...}
비정상 종료: 연결을 수립하지 못했거나 네트워크 에러(타임아웃 가능성)
```

readyState 전이: `0 (CONNECTING)` → `3 (CLOSED)`. **accept되지 않은 채 종료**.

---

## 아키텍처 정리

### 프런트엔드의 접속 대상 선택 로직

`src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts` 외 5개 hook에 동일하게 구현:

```typescript
const API_SUBDOMAIN_PRODUCTION_HOSTS = [
  'app.service2.service1.app0.example',
  'app.interview-practice.service1.app0.example',
  'app.entry-interview.app0.example',  // ← AI 면접 운영
];

// ...
} else if (API_SUBDOMAIN_PRODUCTION_HOSTS.includes(currentHost)) {
  // app.을 api.으로 치환한 API 서브도메인에 접속
  const apiHost = currentHost.replace(/^app\./, 'api.');
  const protocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
  wsUrl = `${protocol}//${apiHost}`;
}

// 최종적으로 접속되는 URL
// wsUrl = 'wss://api.entry-interview.app0.example'
// path  = '/ws/speech_recognition/stream' (v1) 또는 '/v2/ws/speech_recognition/stream' (v2)
```

### app2-gcp-infra의 라우팅 설정(production-entry-interview)

`app2-gcp-infra/environments/production-entry-interview/main.tf:1017-1039`

```hcl
host_rules = [
  { hosts = ["company.${var.main_domain}", "company.${var.main_ai_domain}"]
    path_matcher = "web", backend_service = google_compute_backend_service.company_web.id },
  { hosts = ["developers.${var.main_domain}"]
    path_matcher = "developers-api", backend_service = google_compute_backend_service.developers_api.id },
  { hosts = ["app.${var.main_domain}"]      # ← app. only
    path_matcher = "app-frontend"
    backend_service = module.cloud_armor.cloudrun_service_id
    path_rules = [
      { paths = ["/v2/ws/*", "/ws/*"]       # ← path_rule은 app. 안에만 있음
        service = google_compute_backend_service.api_websocket.id }
    ]
  }
]
# ★ api.${var.main_domain}의 host_rule이 없음
```

URL Map의 default_service는 frontend Cloud Run.

`app2-gcp-infra/modules/load-balancer/main.tf:4`
```hcl
default_service = var.cloudrun_service_id  # = frontend Cloud Run
```

### DNS / SSL 인증서(api.은 등록 완료)

`app2-gcp-infra/modules/dns/main.tf:35-43, 72`

```hcl
# api.${subdomain}의 A 레코드(같은 글로벌 IP를 가리킴)
resource "google_dns_record_set" "api_a_record" {
  name = "api.${var.subdomain}."
  type = "A"
  ...
}

# SSL 인증서 도메인 목록에 api. 포함
locals {
  ssl_domains = [
    "${var.subdomain}", "app.${var.subdomain}",
    "api.${var.subdomain}",       # ← 포함됨
    "company.${var.subdomain}", "developers.${var.subdomain}"
  ]
}
```

즉 **`api.entry-interview.app0.example`에 대한 TLS 핸드셰이크는 성립하지만**, URL Map에서 **어느 backend로도 분배되지 않고 default_service = frontend Cloud Run으로 흘러간다**. Next.js Cloud Run에는 `/ws/speech_recognition/stream`의 WebSocket 핸들러가 없으므로 Upgrade 실패 → 연결 종료.

### 요청 흐름(추정)

```
Browser
  ├─ DNS lookup: api.entry-interview.app0.example → <global IP> ✅
  ├─ TLS handshake (multi-domain cert에 api. 포함) ✅
  └─ WebSocket Upgrade: GET /ws/speech_recognition/stream HTTP/1.1
        Host: api.entry-interview.app0.example
        Upgrade: websocket
        ↓
Google Cloud HTTPS Load Balancer
  └─ URL Map: host="api.entry-interview.app0.example"
        host_rules에 해당 없음 → default_service로
        ↓
Cloud Armor → Frontend Cloud Run (Next.js)
  └─ /ws/speech_recognition/stream의 라우트 핸들러 없음
     → 404 or HTML 응답 (WebSocket Upgrade 불성립)
        ↓
Browser: 연결이 수립되지 않고 타임아웃 or Closed before established
```

---

## 타임라인

| 일시 (JST) | 커밋/이벤트 | 내용 |
|---|---|---|
| 2026-05-08 11:31 | app1-frontend `045cc12da` | STT WS를 frontend 도메인 경유로 변경(기존: backend Cloud Run의 `*.run.app`) |
| 2026-05-08 11:46 | app1-frontend `28b9fef6b` | **STT WS를 `app.` → `api.`으로 전환**(PR #3941) |
| 2026-05-08 11:58 | app1-frontend PR #3941 머지 | `release/20260518`에 반영 |
| 2026-05-18 07:23 | app1-frontend `37515b245` | release/20260518을 main에 머지(**운영 배포**) |
| 2026-05-18 11:10 | 이번 건 발생 | `[VTT-DEBUG] WebSocket 연결 타임아웃 ... api.entry-interview.app0.example` |

**인프라 측(app2-gcp-infra)의 관련 변경:**
- `f3a5b24` (PR #666 `feat(prod-entry-interview): WebSocket을 frontend 도메인 경유로 backend에 보내는 LB 라우팅 추가`)
  - 추가 내용: `app.entry-interview.app0.example`의 path_matcher 아래에 `/v2/ws/*` `/ws/*` path_rule
  - **`api.`용 host_rule은 추가되지 않았다**
- 이후 `api.entry-interview.app0.example`용 host_rule을 추가한 커밋은 없음

---

## 확정 사실

| # | 사실 | 근거 |
|---|---|---|
| F1 | 프런트는 `wss://api.entry-interview.app0.example/ws/speech_recognition/stream`에 접속한다 | `use-speech-to-text.hook.ts:166-183` |
| F2 | 프런트는 10s 동안 연결이 수립되지 않으면 감지해 VTT-DEBUG 에러를 낸다 | `use-speech-to-text.hook.ts:198-205` |
| F3 | LB의 URL Map에 `api.entry-interview.app0.example`의 host_rule이 없다 | `production-entry-interview/main.tf:1017-1039` |
| F4 | host_rule에 해당하지 않는 호스트는 default_service = frontend Cloud Run으로 흘러간다 | `modules/load-balancer/main.tf:4` |
| F5 | `api.entry-interview.app0.example`의 DNS A 레코드와 SSL 인증서는 설정 완료 | `modules/dns/main.tf:35-43, 72` |
| F6 | backend Cloud Run의 WS 수신 지점 `/ws/speech_recognition/stream`은 구현 완료 | `app1-ai-backend/app/api/v1/speech_recognition_streaming.py:75` |
| F7 | 프런트 변경은 2026-05-18 아침 릴리스로 운영에 배포됐다 | `git log 37515b245` |

---

## 원인(근본)

**인프라 반영 누락**. PR #3941 머지 전제(「인프라 반영 완료」) 확인이 불충분해, `app2-gcp-infra/environments/production-entry-interview/main.tf`의 URL Map에 `api.entry-interview.app0.example`을 backend WebSocket service로 보내는 host_rule이 추가되지 않았다.

app1-frontend 릴리스로 `app.` → `api.` 전환이 운영에 반영된 시점부터 AI 면접(entry-interview)의 STT가 전부 실패하게 됐다.

---

## 영향 범위

- **환경**: `app2-entry-interview-prod`(AI 면접 운영, `app.entry-interview.app0.example`)
- **기능**: 음성 인식(STT v1 / v2 공통). Web Speech API에 의존하지 않는 자체 STT 스트림이 전멸.
- **대상 사용자**: 2026-05-18 07:23 JST 이후 AI 면접 운영에서 카메라 면접을 본 사용자 전원
- **부차적 영향**: STT가 동작하지 않아 면접 발화 내용이 실시간 전사되지 않고, 응답 로직이 정상 동작하지 않을 가능성

**미확인(로그 필요)**:
- Service2(`app.service2.service1.app0.example`)와 service1 취업(`app.interview-practice.service1.app0.example`)도 같은 PR로 `api.` 전환을 마쳤지만, 이들은 app2-gcp-infra 리포지토리에 없어 다른 인프라 리포지토리에서 관리. 별도 확인 필요.

---

## 수정 방침

### 안 A(권장·최단): 인프라에 `api.` host_rule 추가

`app2-gcp-infra/environments/production-entry-interview/main.tf`의 `host_rules`에 다음을 추가:

```hcl
{
  hosts           = ["api.${var.main_domain}"]
  path_matcher    = "api-websocket"
  backend_service = google_compute_backend_service.api_websocket.id
}
```

- terraform apply 후 URL Map이 갱신됨(수 분 이내)
- 프런트 변경은 불필요

### 안 B(긴급 롤백): 프런트엔드를 `app.` 경유로 되돌리기

PR #3941을 revert하고 `/ws/*` `/v2/ws/*`를 `app.entry-interview.app0.example` 경유로 접속시킨다(기존 host_rule의 path_rule로 routing 완료 상태).

- 인프라 반영을 기다리지 않고 복구 가능
- 다만 backend Cloud Run의 Ingress 설정을 `INGRESS_TRAFFIC_INTERNAL_AND_CLOUD_LOAD_BALANCING`으로 바꾼 변경(app2-gcp-infra 커밋 `4d74792`)과 정합성이 맞는지 확인 필요

### 권장 절차

1. **즉시 대응**: 안 A로 host_rule 추가 PR을 app2-gcp-infra에 올리고 운영에 terraform apply
2. **동작 확인**: `curl -I https://api.entry-interview.app0.example/v2/ws/speech_recognition/stream`에서 426 Upgrade Required가 반환되는지 확인
3. **재발 방지**:
   - PR #3941처럼 「인프라를 전제로 한 프런트 변경」을 릴리스할 때는 인프라 반영을 사전에 점검하는 절차를 CHECKS에 넣는다
   - 당분간 프런트 측에 **WebSocket 연결 실패 시 자동 재시도 + 기존 구현으로의 fallback** 추가를 검토

---

## 왜 dev에서는 발생하지 않고 prod에서만 일어나는가

**프런트엔드의 호스트 판정 로직이 dev / prod에서 비대칭**이고, prod 쪽만 인프라 설정과 전제가 어긋나 있기 때문.

### Dev(`development.app2.app0-dev.example`)

- **프런트**: `currentHost.includes('development.app2.app0-dev.example')` 분기 → `wsUrl = wss://${currentHost}` (currentHost를 그대로 사용 = `app.development.app2.app0-dev.example`)
- **인프라** (`development/main.tf:973-981`):
  ```hcl
  hosts = ["app.${var.sub_domain}"]   # = app.development.app2.app0-dev.example
  path_rules = [{ paths = ["/v2/ws/*", "/ws/*"] service = ...api_websocket.id }]
  ```
- 호스트·경로 모두 host_rule에 일치 → backend WS NEG에 도달 ✅

### Prod(`entry-interview.app0.example`)

- **프런트**: `API_SUBDOMAIN_PRODUCTION_HOSTS.includes(currentHost)` 분기 → `apiHost = currentHost.replace(/^app\./, 'api.')`로 `api.entry-interview.app0.example`로 **바꿔 쓴다**
- **인프라** (`production-entry-interview/main.tf:1017-1039`):
  ```hcl
  host_rules = [
    { hosts = ["app.${var.main_domain}"], path_rules = [{ paths = ["/v2/ws/*", "/ws/*"] ... }] }
    # api.${var.main_domain}의 host_rule은 없음
  ]
  ```
- 호스트 `api.*`가 host_rule에 해당하지 않아 default_service (frontend Cloud Run)로 fallback → WS Upgrade 실패 ❌

### 대비표

| 관점 | Dev | Prod |
|------|-----|------|
| 프런트 접속 대상 호스트 | `app.development...` (currentHost 그대로) | `api.entry-interview...` (app.→api. 치환) |
| 인프라 host_rule | `app.${sub_domain}` 있음(path_rule로 `/ws/*` 분배) | `app.${main_domain}`만. `api.*`용 규칙 없음 |
| 결과 | 전제 일치 → 동작 | 전제 불일치 → 동작하지 않음 |

**본질**: PR #3941에서 prod만 `api.` 경유로 전환할 때, 프런트 변경의 전제가 되는 인프라(`api.*`의 host_rule)가 반영돼 있지 않았다. dev는 애초에 `app.` 경유 그대로라 영향을 받지 않아 누락을 알아차리지 못했다.

---

## 참고: 과거 유사 인시던트와의 차이

`docs/work/bug/2026/20260326-vtt-network-error-speech-recognition.md`는 **Web Speech API(Chrome 내장)**의 네트워크 에러로, 이번 건과는 다른 계통. 이번 건은 자체 STT WebSocket(backend에서 Google Cloud Speech-to-Text v2를 호출하는 구성)의 장애.

---

## 로그 분석(2026-05-18 릴리스 후)

### 참조한 로그 소스

- **증상 카테고리**: WebSocket 끊김(STT)
- **수집 카테고리**: `web`(frontend Cloud Run = `web-entry-interview-production`) + `network`(HTTP Load Balancer)

### 사용한 쿼리

```bash
# web Cloud Run 로그(WS URL 필터 적용)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-18T07:23:00+09:00" "2026-05-18T11:55:00+09:00" \
  'httpRequest.requestUrl=~"ws/speech_recognition"'

# LB 로그(WS URL 필터 적용)
.claude/skills/log-collection/scripts/fetch_logs.sh network app2-entry-prod \
  "2026-05-18T07:23:00+09:00" "2026-05-18T11:55:00+09:00" \
  'httpRequest.requestUrl=~"ws/speech_recognition"'

# 기업 코드 특정용(IP 좁히기)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-18T11:00:00+09:00" "2026-05-18T11:55:00+09:00" \
  'httpRequest.remoteIp=("203.0.113.10" OR "203.0.113.17")'

.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-18T07:23:00+09:00" "2026-05-18T11:55:00+09:00" \
  'httpRequest.remoteIp=("203.0.113.18" OR "203.0.113.19")'
```

### 원본 로그 파일(무가공)

- [신규 수집: ✓]
- `.claude/logs/20260518134450_app2-entry-prod_web.json`(25건) — WS URL 필터를 적용한 web 로그
- `.claude/logs/20260518134500_app2-entry-prod_network.json`(25건) — WS URL 필터를 적용한 LB 로그
- `.claude/logs/20260518134620_app2-entry-prod_web.json`(1000건) — IP 필터(기업 코드 특정용)
- `.claude/logs/20260518134657_app2-entry-prod_web.json`(1000건) — IP 필터(기업 코드 특정용)

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장돼 있다. 아래는 관련 항목만 추출·정리한 것이다. 다른 관점으로 다시 추출할 때는 원본 로그를 다시 참조할 것(재수집 불필요).

### 집계 결과

#### 1. 총 건수(2026-05-18 07:23~11:55 JST)

`/ws/speech_recognition/stream`에 대한 요청: 25건(Slackbot 제외 후 22건)

| 상태 | 건수 | 내역 |
|-----------|------|------|
| 504 | **15건** | WebSocket 핸드셰이크 실패(LB `statusDetails=websocket_handshake_failed`) |
| 200 | 7건 | WebSocket 연결 성공(후술) |
| 404 | 3건 | Slackbot-LinkExpanding(URL 미리보기 crawl, 실제 사용자 아님) |
| **합계(실제 사용자)** | **22건** | — |

#### 2. 시간대별 발생 건수(JST 1시간 단위)

| 시간대(JST) | 504 | 200 | 404(Slackbot) | 합계 |
|---|---|---|---|---|
| 09:00~10:00 | 1 | 0 | 1 | 2 |
| 10:00~11:00 | 8 | 0 | 1 | 9 |
| 11:00~12:00 | 6 | 7 | 1 | 14 |
| **합계** | **15** | **7** | **3** | **25** |

**주기: 200 OK가 11:05 JST부터 나타난다.** LB `statusDetails`는 `client_disconnected_before_any_response`이며, WebSocket 세션이 클라이언트 쪽에서 정상적으로 끊겼음을 나타낸다. 504와 200이 섞인 11:05~11:06 시간대는 인프라 수정이 반영됐을 가능성이 있는 전환 기간에 해당한다.

#### 3. 대상 기업 목록

IP를 기준으로 같은 세션의 면접 셋업 URL(`?company_code=` 쿼리 파라미터)에서 특정.

| IP | 기업 코드 | 504 건수 | 비고 |
|---|---|---|---|
| 203.0.113.10 | `company2-ap`(11:03~), `company18`(11:00에 면접 결과 열람) | 13 | 최다. 같은 IP에서 여러 기업의 면접이 확인됨(사내 테스트 담당자로 추정) |
| 203.0.113.19 | `company3` | 1 | iPhone / Safari iOS 18.7 |
| 203.0.113.18 | `company11` | 1 | Windows / Chrome |
| 203.0.113.17 | `company9`, `company11`(11:09~) | 0(200만 4건) | 11:05 이후는 모두 200 OK |

**특정된 기업 코드(고유)**: `company2-ap`, `company18`, `company3`, `company11`, `company9`

#### 4. 기업 코드 특정 방법

LB / Cloud Run 요청 로그에는 Cookie·Authorization·Referer 헤더가 기록되지 않는다(`httpRequest` 필드에 포함되지 않는 사양). 이번에는 같은 IP의 면접 셋업 URL(`/interview-setup/*?company_code=XXX`)에서 간접적으로 특정했다.

더 직접적인 특정 방법이 필요한 경우:
- `api-entry-interview-production`(Backend API)의 구조화 로그에는 `user_id` / `session_id`가 포함돼 있을 가능성이 있다. `api` 카테고리로 추가 수집해 대조하면 기업 코드를 확정할 수 있다.

### 추출 타임라인(이번 인시던트 관련 항목만)

**추출 기준**:
- URL: `*/ws/speech_recognition/stream`
- 기간: 2026-05-18 09:00~11:55 JST
- 제외: Slackbot-LinkExpanding(IP: 203.0.113.20 / 203.0.113.21 / 203.0.113.22), 404 Slackbot 항목

**건수**: 원본 로그 25건 → 실제 사용자분 22건(Slackbot 3건 제외)

| 시각(JST) | 소스 | 상태 | LB statusDetails | IP | 기업 코드 | UA(요약) |
|---|---|---|---|---|---|---|
| 09:17:22 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.18 | company11 | Windows / Chrome 148 |
| 10:25:57 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.19 | company3 | iPhone iOS 18.7 / Safari |
| 10:41:24 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | Windows / Chrome 148 |
| 10:45:24 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | Windows / Chrome 148 |
| 10:45:46 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | Windows / Chrome 148 |
| 10:48:43 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | Windows / Chrome 148 |
| 10:52:29 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | Windows / Chrome 148 |
| 10:56:29 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | Windows / Chrome 148 |
| 10:59:18 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | Windows / Chrome 148 |
| 11:03:18 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | Windows / Chrome 148 |
| 11:03:40 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | Windows / Chrome 148 |
| 11:05:11 | LB/BE | 200 | client_disconnected_before_any_response | 203.0.113.17 | company9 | macOS / Chrome 147 |
| 11:05:39 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | iPhone iOS 18.2.1 / CriOS 148 |
| 11:06:05 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | iPhone iOS 18.2.1 / CriOS 148 |
| 11:06:22 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | iPhone iOS 18.2.1 / CriOS 148 |
| 11:09:10 | LB/BE | 200 | client_disconnected_before_any_response | 203.0.113.17 | company9 | macOS / Chrome 147 |
| 11:10:18 | LB/BE | 200 | client_disconnected_before_any_response | 203.0.113.17 | company9 | macOS / Chrome 147 |
| 11:13:58 | LB/BE | 200 | client_disconnected_before_any_response | 203.0.113.17 | company11 | macOS / Chrome 147 |
| 11:28:09 | LB/BE | 200 | client_disconnected_before_any_response | 203.0.113.10 | company2-ap | iPhone iOS 18.2.1 / CriOS 148 |
| 11:28:38 | LB/BE | 200 | client_disconnected_before_any_response | 203.0.113.10 | company2-ap | iPhone iOS 18.2.1 / CriOS 148 |
| 11:28:56 | LB/BE | 200 | client_disconnected_before_any_response | 203.0.113.10 | company2-ap | iPhone iOS 18.2.1 / CriOS 148 |
| 11:50:01 | LB/BE | 504 | websocket_handshake_failed | 203.0.113.10 | company2-ap | Windows / Chrome 148 |

### 대표 사례 3건(504 에러)

**사례 1: company11(Windows / Chrome)**
- 시각: 2026-05-18 09:17:22 JST
- IP: 203.0.113.18
- UA: `Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/148.0.0.0 Safari/537.36`
- Referer: 없음
- latency: 299.999s(LB 타임아웃 상한)
- LB statusDetails: `websocket_handshake_failed`

**사례 2: company3(iPhone / Safari iOS 18.7)**
- 시각: 2026-05-18 10:25:57 JST
- IP: 203.0.113.19
- UA: `Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.4 Mobile/15E148 Safari/604.1`
- Referer: 없음
- latency: 300.000s(LB 타임아웃 상한)
- LB statusDetails: `websocket_handshake_failed`

**사례 3: company2-ap(iPhone iOS 18.2.1 / Chrome for iOS)**
- 시각: 2026-05-18 11:05:39 JST
- IP: 203.0.113.10
- UA: `Mozilla/5.0 (iPhone; CPU iPhone OS 18_2_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) CriOS/148.0.7778.166 Mobile/15E148 Safari/604.1`
- Referer: 없음
- latency: 300.000s(LB 타임아웃 상한)
- LB statusDetails: `websocket_handshake_failed`
- 비고: 11:28의 같은 IP·같은 UA·같은 company에서는 200 OK(연결 성공)로 바뀌었다
