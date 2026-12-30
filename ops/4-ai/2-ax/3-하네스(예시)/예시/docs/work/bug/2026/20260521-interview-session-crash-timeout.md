# 응시 중에 시스템이 다운됨(2번째 세션 timeout 종료)

사용자가 운영 환경에서 AI 면접에 응시하던 중 시스템이 다운됐다고 문의. 해당 사용자는 같은 날 같은 job_id로 2개 세션을 응시했고, 1번째는 약 1분 22초 만에 `manual` 종료, 2번째는 약 3분 44초 만에 `timeout` 종료됐다.

- **발견일**: 2026-05-21
- **대상 기업**: app0 entry interview(Slack 알림의 서비스명 `web-entry-interview-production`과 API 도메인 `api.entry-interview.app0.example`로 특정)
- **환경**: production
- **재현 URL**: app0 entry interview 도메인 하위(구체적인 경로는 job_id `963d039d-401d-420c-a357-765dcb02c3fe`의 interviewUrl에서 확인 필요)
- **URL 공유일**: 미확정
- **발생 일시**: 2026-05-18T01:37:22Z ~ 2026-05-18T01:41:07Z(UTC) / 2026-05-18T10:37:22+09:00 ~ 2026-05-18T10:41:07+09:00(JST)
- **대상 사용자**:
  - user_id: `37085c94-4f22-491d-aea8-a1ddcc47571f`
  - session_id(1번째 / manual 종료): `58ae3f0f-a0c5-476d-a2be-efb4cea66aa4`
  - session_id(2번째 / timeout 종료·문의 대상으로 추측): `6dfc809d-70fa-4e12-acc8-49337b5138dd`
  - job_id: `963d039d-401d-420c-a357-765dcb02c3fe`
- **디바이스**: 미확정(OS / 브라우저 / 화면 크기 모두 미제공)
- **표시 에러/증상**: 사용자 증언 「응시 중에 시스템이 다운돼 버렸다」. DB상으로는 2번째 세션이 `finish_type: timeout`으로 종료. 에러 메시지·에러 모달·화면 표시의 상세는 미확정.

---

## 1. 문의 내용(원문)

> 응시 중에 시스템이 다운돼 버렸다

### 관련 DB 발췌(interview_sessions 해당 행)

같은 사용자(`37085c94-4f22-491d-aea8-a1ddcc47571f`)의 같은 날 2개 세션분:

```csv
"id","user_id","request_index","session_date","is_finished","finish_type","video_url","transcript_url","created_at","deleted","deleted_at","updated_at","job_id","ats_id","ats_integration","interview_type","sections"
"58ae3f0f-a0c5-476d-a2be-efb4cea66aa4","37085c94-4f22-491d-aea8-a1ddcc47571f","3","2026-05-18T01:27:21.6738Z","true","manual","videos/user_id=37085c94-4f22-491d-aea8-a1ddcc47571f/dt=2026-05-18/20260518-58ae3f0f-a0c5-476d-a2be-efb4cea66aa4-video.mp4","","2026-05-18T01:25:59.552329Z","false","","2026-05-18T01:27:21.673818Z","963d039d-401d-420c-a357-765dcb02c3fe","","","","[]"
"6dfc809d-70fa-4e12-acc8-49337b5138dd","37085c94-4f22-491d-aea8-a1ddcc47571f","10","2026-05-18T01:41:07.378911Z","true","timeout","videos/user_id=37085c94-4f22-491d-aea8-a1ddcc47571f/dt=2026-05-18/20260518-6dfc809d-70fa-4e12-acc8-49337b5138dd-video.mp4","","2026-05-18T01:37:22.460976Z","false","","2026-05-18T01:41:07.378917Z","963d039d-401d-420c-a357-765dcb02c3fe","","","","[]"
```

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| 응시자(user_id: `37085c94-4f22-491d-aea8-a1ddcc47571f`) / 1번째 세션 `58ae3f0f-a0c5-476d-a2be-efb4cea66aa4` | 미확정 | `is_finished: true` / `finish_type: manual` / 경과 시간 약 1분 22초(`created_at` 01:25:59.552 → `updated_at` 01:27:21.673 UTC) / `request_index: 3` / 영상 있음·transcript 없음 |
| 응시자(위와 동일) / 2번째 세션 `6dfc809d-70fa-4e12-acc8-49337b5138dd`(**문의 대상으로 추측**) | 미확정 | `is_finished: true` / `finish_type: timeout` / 경과 시간 약 3분 44초(`created_at` 01:37:22.460 → `updated_at` 01:41:07.378 UTC) / `request_index: 10` / 영상 있음·transcript 없음 |

### 2.2 성공/실패의 차이(같은 사용자·같은 job_id 안의 인접 세션 비교)

| | 1번째 세션(`cbece13f...`) | 2번째 세션(`10ff066c...`) |
|---|---|---|
| session_id | `58ae3f0f-a0c5-476d-a2be-efb4cea66aa4` | `6dfc809d-70fa-4e12-acc8-49337b5138dd` |
| 시작 시각(UTC) | 2026-05-18T01:25:59.552Z | 2026-05-18T01:37:22.460Z |
| 종료 시각(UTC) | 2026-05-18T01:27:21.673Z | 2026-05-18T01:41:07.378Z |
| 경과 시간 | 약 1분 22초 | 약 3분 44초 |
| 2개 세션 사이 간격 | — | 1번째 종료로부터 약 10분 1초 후에 2번째 시작 |
| `finish_type` | `manual` | `timeout` |
| `is_finished` | `true` | `true` |
| `request_index` | `3` | `10` |
| `video_url` | 있음 | 있음 |
| `transcript_url` | (비어 있음) | (비어 있음) |
| `ats_id` / `ats_integration` / `interview_type` | 모두 비어 있음 | 모두 비어 있음 |
| `sections` | `[]` | `[]` |
| user_id | `37085c94-4f22-491d-aea8-a1ddcc47571f` | 좌동 |
| job_id | `963d039d-401d-420c-a357-765dcb02c3fe` | 좌동 |

### 2.3 영상/전사의 실태(사용자 추가 증언·2026-05-21)

2번째 세션(`10ff066c...` / timeout 종료)에 대해 사용자에게서 다음 사실을 추가로 확인:

- **영상에는 지원자의 음성이 남아 있다**(마이크 입력 자체는 녹음됐고 무음이 아니다)
- **전사 결과는 `...。`으로 인식돼 버렸다**(STT가 사용자 발화를 전사하지 못했다)

#### 이 사실이 의미하는 것(사실 수준의 정합)

- 마이크 입력 디바이스는 동작했고 브라우저는 음성을 캡처하고 있었다 → 영상 트랙에 음성이 실림
- 그럼에도 STT 텍스트가 `...。`이 됐다 → 음성 데이터가 전사 백엔드에 도달하지 않았거나, 도달해도 텍스트화에 실패
- §2.4의 Slack 알림(`/ws/speech_recognition/stream`의 504 / `websocket_handshake_failed`) 및 §3.4의 타임라인(문의 사용자 IP `203.0.113.10`에서 01:36:24에 시작한 WS 연결이 300초 동안 핸드셰이크를 수립하지 못하고 01:41:24에 끊김)과 모순되지 않는다
- 즉 「녹음은 정상이었지만 음성 인식 WebSocket이 수립되지 않아, 사용자 발화가 문자화되지 않은 채 세션이 진행됐고, AI 응답이 성립하지 않아 최종적으로 `finish_type: timeout`으로 종료됐다」는 사실 관계가 된다

### 2.4 LB 레이어의 상세 분석(원본 로그에서 추가 추출·2026-05-22)

「LB가 차단한 것인가?」를 구분하기 위해, 원본 LB 로그(`.claude/logs/20260521184849_app2-entry-prod_network.json`)에서 `/ws/speech_recognition/stream`에 대한 5건 전부와 같은 시간대의 다른 요청을 정밀 조사한 결과.

#### LB의 동작(사실)

| 관점 | 사실 |
|---|---|
| Cloud Armor 판정 | **`configuredAction: ALLOW` / `outcome: ACCEPT`**(정책 `app2-entry-interview-prod-security-policy`). **차단이 아니다** |
| backend_service | `app2-entry-interview-prod-backend`(WS / 일반 HTTP 모두 동일) |
| forwarding rule | `app2-entry-interview-prod-forwarding-rule` |
| url_map | `app2-entry-interview-prod-url-map` |
| target_proxy | `app2-entry-interview-prod-https-proxy` |
| 프로젝트 번호 | `100000000011` |

#### `api.entry-interview.app0.example`에 대한 해당 시간대 요청(전체 5건)

| 시각 (UTC) | URL | Status | latency | statusDetails | UA | 해석 |
|---|---|---|---|---|---|---|
| 01:25:57 | `/ws/speech_recognition/stream` | 504 | 300.011s | `websocket_handshake_failed` | iPhone Safari | WS Upgrade를 backend로 전달 불가 |
| 01:31:00 | `/ws/speech_recognition/stream` | **404** | **0.191s** | **`response_sent_by_backend`** | Slackbot | 일반 HTTP GET에는 **backend가 응답** |
| 01:41:24 | `/ws/speech_recognition/stream` | 504 | 299.987s | `websocket_handshake_failed` | Windows Chrome | 위와 동일(문의 사용자로 상정) |
| 01:45:24 | `/ws/speech_recognition/stream` | 504 | 300.014s | `websocket_handshake_failed` | Windows Chrome | 위와 동일 |
| 01:45:46 | `/ws/speech_recognition/stream` | 504 | 299.987s | `websocket_handshake_failed` | Windows Chrome | 위와 동일 |

#### Cloud Run(backend) 쪽 도달 상황

- `api-entry-interview-production` Cloud Run의 원본 로그(총 1256건)에서 `/ws/speech_recognition`을 포함하는 항목을 검색 → **0건**
- 반면 같은 시간대에 `/api/interview_response/`·`/api/feedback_report/generate/`·`/api/synthesize_speech/` 등의 일반 HTTP는 같은 Cloud Run에 도달해 200 응답
- 즉 **backend는 일반 HTTP에는 응답할 수 있는 상태**이지만, **WS Upgrade를 포함한 요청만 backend에 도달하지 않았다**

#### 원인 구분의 결론(사실)

- **「LB가 차단했다」는 것은 아니다**. Cloud Armor는 ALLOW이고, Slackbot의 일반 HTTP에는 backend가 0.19초 만에 응답했다
- **LB가 backend로 WS Upgrade 핸드셰이크를 전달하지 못한 채 300초를 기다리다, 기본 WS 타임아웃으로 504를 반환했다**는 동작
- backend(Cloud Run)의 요청 로그에는 WS 도달 이력이 없으므로, 막힌 곳은 **LB와 Cloud Run(Serverless NEG) 사이의 WebSocket Upgrade 경로**로 추정된다
- 같은 backend service에 대한 일반 HTTP는 정상 가동 중이었으므로 Cloud Run 인스턴스 전체가 다운된 것은 아니다

#### 추가 조사가 필요한 사항(이 리포지토리 밖)

- `app2-gcp-infra`:
  - url-map의 `/ws/*` 라우팅 설정(backend service 지정, protocol 설정)
  - backend service의 `connectionDraining` / `sessionAffinity` / WS 타임아웃(기본 30초 vs 관측값 300초) 설정
  - Serverless NEG 구성(리비전, 트래픽 분할, `--use-http2` 등)
  - 해당 시간대의 롤아웃·리비전 전환·트래픽 분할 이벤트
- `app1-ai-backend`:
  - `/ws/speech_recognition/stream`의 서버 구현(FastAPI WebSocket 핸들러)
  - 해당 시간대의 배포·리비전의 WS 수신 지점 동작 확인
  - 인스턴스 기동 시 WS 핸들러 초기화 처리(콜드 스타트 때 WS만 응답하지 못하는 상태가 생길 수 있는지)

### 2.5 Slack 알림(운영 Cloud Run ERROR 통지)

사용자가 2026-05-21에 공유한 Slack의 운영 알림에서, 해당 인시던트 시각대에 **`web-entry-interview-production`에서 WebSocket 504가 연속 발생**한 것이 확인됐다.

| 알림 시각 (JST) | 알림 시각 (UTC) | 서비스 | 요청 | 상태 |
|---|---|---|---|---|
| 2026-05-18 10:41:24 | 2026-05-18T01:41:24Z | `web-entry-interview-production` (asia-northeast1) | `GET https://api.entry-interview.app0.example/ws/speech_recognition/stream` | `504 (no message)` |
| 2026-05-18 10:45:24 | 2026-05-18T01:45:24Z | 위와 동일 | 위와 동일 | `504 (no message)` |
| 2026-05-18 10:45:46 | 2026-05-18T01:45:46Z | 위와 동일 | 위와 동일 | `504 (no message)` |

#### 시계열상 확인할 수 있는 사실

- 2번째 세션의 종료 타임스탬프 `2026-05-18T01:41:07Z`의 **17초 후**에 첫 504 알림이 기록됐다
- 504를 반환한 엔드포인트는 음성 인식용 WebSocket 스트리밍(`/ws/speech_recognition/stream`)
- 504 알림 3건은 모두 같은 서비스·같은 엔드포인트·같은 에러
- 1번째와 2번째의 간격은 4분, 2번째와 3번째의 간격은 22초
- 3번째(01:45:46Z) 시점에는 해당 사용자의 2번째 세션이 이미 종료된 상태(01:41:07Z) → 다른 사용자일 가능성도 포함

### 2.6 보고 시점에 명확해지지 않은 사항(후속 단계에서 확보 필요)

- 「시스템이 다운됐다」고 호소한 것이 구체적으로 어느 세션인지(추측으로는 2번째 `10ff066c...`이지만 사용자 증언으로는 미확인)
- 다운된 시점에 화면에 무엇이 표시돼 있었는지(에러 모달, 흰 화면, 멈춤, 강제 새로고침 등)
- 사용 디바이스(OS / 브라우저 / 버전 / 화면 크기)
- 네트워크 환경(자택 Wi-Fi / 모바일 회선 / 기업 네트워크 등)
- 1번째 세션(`manual` 종료)의 사용자 의도(자발적 종료인지, 어떤 결함에 따른 중단인지)
- `request_index: 10`까지 올라간 경위(면접 전후에 어떤 API가 얼마나 호출됐는지)
- 문의 접수일·접수 경로(Slack / 폼 / 전화 등)·보고자
- job_id `963d039d-401d-420c-a357-765dcb02c3fe`의 대상 interview scene·interview URL·allowQueryOverride 설정
- 504를 반환한 시점의 upstream(음성 인식 백엔드) 상태:
  - Cloud Run의 콜드 스타트 / 인스턴스 고갈 / OOM / CPU 스로틀링 여부
  - LB의 타임아웃(기본값·실제 경과)
  - WebSocket 세션이 끊긴 원인(클라이언트 끊김 / 서버 재시작 / Cloud Run 요청 타임아웃 등)
- 같은 시각대의 다른 사용자 응시 상황(504가 해당 사용자에 한정된 것인지, 여러 사용자에 걸친 것인지)
- 프런트엔드 쪽의 `finish_type: timeout` 판정 로직(어떤 조건에서 이 상태가 설정되는지)

---

## 3. 타임라인

### 3.1 참조한 로그 소스

- **증상 카테고리**: WebSocket 끊김(STT·녹음) / 서버 에러(504)
- **수집 카테고리**: `web`(Cloud Run: web-entry-interview-production) / `api`(Cloud Run: api-entry-interview-production) / `network`(HTTP Load Balancer + Cloud Armor)

### 3.2 사용한 쿼리

```bash
# web Cloud Run 로그(전반)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod "2026-05-18T01:25:00Z" "2026-05-18T01:46:30Z"

# web Cloud Run 로그(후반 보완)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod "2026-05-18T01:43:00Z" "2026-05-18T01:46:30Z"

# api Cloud Run 로그(전반)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod "2026-05-18T01:25:00Z" "2026-05-18T01:46:30Z"

# api Cloud Run 로그(후반 보완)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod "2026-05-18T01:41:45Z" "2026-05-18T01:46:30Z"

# HTTP LB / Cloud Armor 로그
.claude/skills/log-collection/scripts/fetch_logs.sh network app2-entry-prod "2026-05-18T01:25:00Z" "2026-05-18T01:46:30Z"
```

### 3.3 원본 로그 파일(무가공)

- 캐시 재사용: 없음(신규 수집)
- `.claude/logs/20260521184757_app2-entry-prod_web.json`(1000건, 01:25:00~01:43:01)
- `.claude/logs/20260521184913_app2-entry-prod_web.json`(99건, 01:43:00~01:46:30)
- `.claude/logs/20260521184824_app2-entry-prod_api.json`(1000건, 01:25:59~01:41:46)
- `.claude/logs/20260521184918_app2-entry-prod_api.json`(256건, 01:41:45~01:46:30)
- `.claude/logs/20260521184849_app2-entry-prod_network.json`(977건, 01:25:00~01:46:09)

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장돼 있다. 아래 §3.4는 관련 항목만 추출·정리한 것이다. 다른 관점으로 다시 추출할 때는 원본 로그를 다시 참조할 것(재수집 불필요).

### 3.4 추출 타임라인(이번 인시던트 관련 항목만)

**추출 기준**:
- session_id `6dfc809d-70fa-4e12-acc8-49337b5138dd`(2번째·timeout) 또는 `58ae3f0f-a0c5-476d-a2be-efb4cea66aa4`(1번째·manual)를 포함하는 항목
- user_id `37085c94-4f22-491d-aea8-a1ddcc47571f`를 포함하는 항목
- `/ws/speech_recognition/stream`에 대한 모든 요청(504 포함)
- 제외: 헬스 체크·정적 에셋(_next/static)·무관한 사용자의 항목

**건수**: 원본 로그 총 2332건 → 추출 약 200건

#### 1번째 세션(manual 종료 / `cbece13f...`)

| 시각 (UTC) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 01:20:57(추산) | LB | `/ws/speech_recognition/stream` 연결 시도 시작(IP: 203.0.113.19 / iPhone) | 504 응답(01:25:57)에서 300초 역산 |
| 01:25:00 | WEB | `interview-setup/mic-check` GET 200 | 셋업 화면 |
| 01:25:10 | WEB | `interview-setup/camera-check` GET 200 | 카메라 확인 화면으로 전환 |
| 01:25:57 | LB | `GET /ws/speech_recognition/stream` → **504 `websocket_handshake_failed`**(latency: **300.011s** / IP: 203.0.113.19 / iPhone iOS 18.7 Safari) | 300초 타임아웃 후 LB가 504를 반환. `serverIp: null`(백엔드 연결 불성립) |
| 01:25:57 | WEB | `/interview/mobile/custom/company3/cbece13f...` GET 200 | 면접 화면 접속(cbece13f 세션) |
| 01:25:59 | WEB | `POST /api/ai-backend/api/interview_response` 200(0.31s) | request_index 1: session 시작(greeting) |
| 01:25:59 | BE | `interview_response/` POST 200(0.268s) / GCS 저장 `dialogue_text_log.json` | DB created_at: 01:25:59.552 |
| 01:26:25 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(1.30s/1.30s) | request_index 2 |
| 01:26:26 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.55s) | 음성 합성 |
| 01:26:43 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(1.26s/1.22s) | request_index 3(최종) |
| 01:26:44 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.42s) | |
| 01:27:00 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(3.26s/3.24s) | request_index는 DB상 3에서 종료 → 이 호출이 종료 트리거 |
| 01:27:04 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.25s) | |
| 01:27:15 | WEB | `PATCH /api/interview-sessions/cbece13f...` 200(0.07s) | 세션 종료(manual). DB updated_at: 01:27:21 |
| 01:27:15 | WEB | `GET /interview-results/custom/company3/cbece13f...` 200 | 결과 화면 전환 |
| 01:27:15 | WEB | `POST /api/ai-backend/api/feedback_report/generate` 200(22.94s) | 피드백 리포트 생성 시작 |
| 01:27:15 | WEB | `POST /api/ai-backend/api/interview_summary` 200(3.12s) | |
| 01:27:15 | WEB | `POST /api/ai-backend/api/quality-monitor/quality` 200(9.78s) | |
| 01:27:15 | WEB | `POST /api/ai-backend-video/api/concatenate_videos` 200(6.36s) | 영상 결합 |
| 01:27:15 | BE | `[PERFORMANCE] Starting feedback report generation for session_id: cbece13f...` | |
| 01:27:15 | BE | `[PERFORMANCE] Starting LLM processing sections: ['reason_for_applying', 'reason_for_interest']` | LLM 처리 대상 섹션(2건) |
| 01:27:18 | BE | `Total LLM processing completed in 2.92s` | |
| 01:27:18 | BE | `Interview report already exists for session_id: cbece13f..., report_id: 12656` | |
| 01:27:38 | BE | `[PERFORMANCE] Analyzer.analyze completed in 22.64 seconds` | |
| 01:27:38 | BE | `[PERFORMANCE] API Response time of feedback_report/generate: 22.86 seconds` | |
| 01:27:39 | WEB | `GET /api/feedback-reports/.../jobs/...` 200 → 1번째 세션 결과 표시 완료 | |

#### 두 세션 사이(idle 기간)

| 시각 (UTC) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 01:27:39~01:36:34 | — | 로그 없음(사용자 액션 부재) | 약 8분 55초의 공백 |
| 01:31:00 | LB | `GET /ws/speech_recognition/stream` → 404(latency: 0.19s / IP: 203.0.113.21 / Slackbot-LinkExpanding) | Slack의 URL 미리보기 봇. `statusDetails: response_sent_by_backend`(정상 처리). 503이 아니라 404 = 백엔드는 기동 중이었음 |
| 01:36:34 | WEB | `GET /api/auth/session` 200 | 사용자가 다시 조작을 시작 |
| 01:36:37 | WEB | `GET /interview-setup/camera-check` 200 | 셋업 화면(2번째 면접 준비) |

#### 2번째 세션(timeout 종료 / `10ff066c...`)

| 시각 (UTC) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 01:36:24(추산) | LB | `/ws/speech_recognition/stream` 연결 시도 시작(IP: 203.0.113.10 / Windows Chrome/148) | 504 응답(01:41:24)에서 300초 역산 |
| 01:37:19 | WEB | `GET /interview/mobile/custom/company3/10ff066c...` 200(0.055s) | 면접 화면 접속(10ff066c 세션). company: company3 |
| 01:37:19 | WEB | `GET /api/redis/session:10ff066c...:user` 200 | 세션 확인 |
| 01:37:19 | WEB | `GET /api/redis/session:10ff066c...:interviewHistory` 200 | 면접 이력 확인 |
| 01:37:22 | WEB | `POST /api/ai-backend/api/interview_response/` 308→200(0.302s) | request_index 1: session 시작(greeting). DB created_at: 01:37:22.460 |
| 01:37:22 | BE | GCS `dialogue_text_log.json` 저장 | |
| 01:37:22 | WEB | audio GET(greeting/female/afternoon.wav, intro/female.wav, question/female/name-only.wav) 304 | 음성 파일은 캐시 히트 |
| 01:37:32 | WEB | `POST /api/upload-video-chunk` 200 | 영상 청크 업로드(이후 약 10초 간격으로 계속) |
| 01:37:48 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(0.97s/0.94s) | request_index 2 |
| 01:37:49 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.90s) | |
| 01:37:49 | BE | GCS `dialogue_text_log.json` 저장 | |
| 01:38:06 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(1.22s/1.20s) | request_index 3 |
| 01:38:07 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.50s) | |
| 01:38:23 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(1.30s/1.27s) | request_index 4 |
| 01:38:24 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.41s) | |
| 01:38:41 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(1.15s/1.12s) | request_index 5 |
| 01:38:42 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.48s) | |
| 01:39:00 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(1.52s/1.49s) | request_index 6 |
| 01:39:01 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.57s) | |
| 01:39:23 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(1.27s/1.24s) | request_index 7 |
| 01:39:24 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.54s) | |
| 01:39:40 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(1.96s/1.92s) | request_index 8 |
| 01:39:42 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.16s) | |
| 01:39:57 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(1.39s/1.36s) | request_index 9 |
| 01:39:59 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.46s) | |
| 01:40:15 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(2.16s/2.13s) | request_index 10(DB 최종값) |
| 01:40:17 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.44s) | |
| 01:40:41 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(1.70s/1.67s) | request_index 11?(DB 기록은 10에서 종료) |
| 01:40:43 | WEB | `POST /api/ai-backend/api/synthesize_speech` 200(0.55s) | |
| 01:40:49 | WEB | `PATCH /api/interview-sessions/10ff066c...` 200(0.047s) | 세션 종료 처리(**timeout**). DB updated_at: 01:41:07 |
| 01:40:49 | WEB | `GET /interview-results/custom/company3/10ff066c...` 200 | 결과 화면 전환 |
| 01:40:49 | WEB | `GET /interview-setup/camera-check` 200 | **timeout 후에 camera-check 화면 접속이 발생**(01:40:57) |
| 01:40:50 | WEB | `POST /api/ai-backend/api/feedback_report/generate` 200(**56.58s**) | 피드백 리포트 생성. 1번째보다 약 2.5배 김 |
| 01:40:50 | WEB | `POST /api/ai-backend/api/interview_summary` 200(3.66s) | |
| 01:40:50 | WEB | `POST /api/ai-backend/api/quality-monitor/quality` 200(10.53s) | |
| 01:40:50 | WEB | `POST /api/ai-backend-video/api/concatenate_videos` 200(**17.78s**) | 1번째(6.36s)보다 약 2.8배 김 |
| 01:40:50 | BE | `[PERFORMANCE] Starting LLM processing sections: ['reason_for_applying', 'reason_for_interest', 'job_hunting_criteria', 'self_perception', 'applicable_experience', 'social_insurance_status', 'parttime_daily_hours']` | LLM 처리 대상 섹션 **7건**(1번째는 2건) |
| 01:40:54 | BE | `Total LLM processing completed in 3.43s` | |
| 01:40:54 | BE | `Interview report already exists for session_id: 10ff066c..., report_id: 12657` | |
| 01:40:54 | BE | `[PERFORMANCE] Interview summary completed report_id: 12657, Total: 3.53 sec` | |
| 01:41:00 | BE | `[PERFORMANCE] API Response time of quality analysis: 10.40 seconds` | |
| 01:41:07 | — | DB `updated_at: 01:41:07.378`(session timeout 확정) | DB의 session 종료 기록 시각 |
| 01:41:24 | LB | `GET /ws/speech_recognition/stream` → **504 `websocket_handshake_failed`**(latency: **299.987s** / IP: 203.0.113.10 / Windows Chrome) | 연결 시도는 01:36:24부터. Slack 알림 1번째와 일치 |
| 01:41:34 | BE | GCS `result_improvements.json` 저장 | |
| 01:41:46 | WEB | `GET /api/feedback-reports/...` 200 / `GET /api/interview-sessions` 200 → 2번째 세션 결과 표시 완료 | |
| 01:41:46 | BE | `[PERFORMANCE] Analyzer.analyze completed in 56.19 seconds` | |
| 01:41:46 | BE | `[PERFORMANCE] API Response time of feedback_report/generate: 56.45 seconds` | |
| 01:41:54 | BE | `POST /api/interview_response/` 200(1.02s) | **DB timeout 기록 후에도 interview_response가 계속 호출되고 있음** |
| 01:42:13 | BE | `POST /api/interview_response/` 200(1.42s) | 위와 동일 |
| 01:42:30 | BE | `POST /api/interview_response/` 200(1.54s) | 위와 동일 |
| 01:43:51 | WEB | `GET /api/auth/session` 200 | 세션 확인만(이후 활동 없음) |
| 01:45:24 | LB | `GET /ws/speech_recognition/stream` → **504 `websocket_handshake_failed`**(latency: **300.014s** / IP: 203.0.113.10 / Windows Chrome) | Slack 알림 2번째. 연결 시도는 01:40:24부터 |
| 01:45:47 | LB | `GET /ws/speech_recognition/stream` → **504 `websocket_handshake_failed`**(latency: **299.987s** / IP: 203.0.113.10 / Windows Chrome) | Slack 알림 3번째. 연결 시도는 01:40:47부터 |

### 3.5 /ws/speech_recognition/stream 504 전체 건 요약

network 로그에 기록된 `/ws/speech_recognition/stream` 5건:

| 시각 (UTC) | IP | UA | HTTP 상태 | latency | statusDetails | 연결 시도 시작(추산) |
|---|---|---|---|---|---|---|
| 01:25:57 | 203.0.113.19 | iPhone iOS 18.7 Safari | 504 | 300.011s | websocket_handshake_failed | 00:20:57(조사 범위 밖) |
| 01:31:00 | 203.0.113.21 | Slackbot-LinkExpanding 1.0 | 404 | 0.192s | response_sent_by_backend | — |
| 01:41:24 | 203.0.113.10 | Windows Chrome/148 | 504 | 299.987s | websocket_handshake_failed | 01:36:24 |
| 01:45:24 | 203.0.113.10 | Windows Chrome/148 | 504 | 300.014s | websocket_handshake_failed | 01:40:24 |
| 01:45:47 | 203.0.113.10 | Windows Chrome/148 | 504 | 299.987s | websocket_handshake_failed | 01:40:47 |

**LB 전체의 4xx/5xx(조사 범위 내)**: 504가 4건(모두 `/ws/speech_recognition/stream`), 404가 5건, 401이 1건. 504는 `/ws/speech_recognition/stream` 외에는 기록 없음.

**`serverIp: null`**: 504 전체 건에서 `serverIp`가 null. LB에서 백엔드로의 TCP/TLS 연결이 수립되지 않았음(또는 WebSocket 핸드셰이크가 완료되지 않았음)을 나타낸다.

### 3.6 2개 세션 비교 요약

| 비교 항목 | 1번째(`cbece13f...` / manual) | 2번째(`10ff066c...` / timeout) |
|---|---|---|
| 면접 화면 접속 | 01:25:56(IP: 203.0.113.19 / iPhone iOS 18.7 Safari) | 01:37:19(IP: 203.0.113.10 / Windows Chrome/148) |
| `/ws/speech_recognition/stream` 연결 시도 시작(추산) | 01:20:57(조사 범위 밖) | 01:36:24 |
| 504 응답 시각 | 01:25:57 | 01:41:24 |
| interview_response 횟수(web 로그로 확인) | 4회(request_index 1~3 + 종료 트리거) | 11회(request_index 1~10 + 세션 종료 후에도 계속) |
| interview_response 지연 시간(최대) | 3.26s(4번째) | 2.16s(10번째) |
| feedback_report/generate 지연 시간 | 22.94s | **56.58s** |
| LLM 처리 대상 섹션 수 | 2건(reason_for_applying, reason_for_interest) | **7건**(위 2건 + 5건 추가) |
| concatenate_videos 지연 시간 | 6.36s | **17.78s** |
| PATCH 세션 종료(web) | 01:27:15(manual) | 01:40:49(timeout) |
| 세션 종료 후 interview_response 지속 | 없음 | **있음**(01:41:54, 01:42:13, 01:42:30의 3회) |
| interview-setup/camera-check(세션 종료 후) | 없음 | **있음**(01:40:57) |

### 3.7 Gantt 차트(2번째 세션·주요 이벤트)

```mermaid
gantt
    title 2번째 세션(10ff066c...) 주요 이벤트(UTC 01:36~01:46)
    dateFormat HH:mm:ss
    axisFormat %H:%M

    section LB (WebSocket)
    WS 연결 시도(추산 01:36:24~01:41:24) : ws1, 01:36:24, 300s

    section WEB (Cloud Run)
    면접 화면 접속 : done, face, 01:37:19, 3s
    interview_response x11회 : ir, 01:37:22, 03:27
    PATCH 세션 종료(timeout) : done, patch, 01:40:49, 18s
    feedback_report/generate(56.6s) : fr, 01:40:50, 57s
    concatenate_videos(17.8s) : cv, 01:40:50, 18s

    section BE (api Cloud Run)
    GCS 저장 x10회 : gcs, 01:37:22, 03:20
    LLM 처리(7개 섹션) : llm, 01:40:50, 3s
    analyzer.analyze(56.2s) : company39, 01:40:50, 57s
    interview_response 지속 : ircont, 01:41:54, 01:00

    section LB (504 알림)
    504 #1 (01:41:24) : s1, 01:41:24, 1s
    WS 연결 시도 2(01:40:24~01:45:24) : ws2, 01:40:24, 300s
    504 #2 (01:45:24) : s2, 01:45:24, 1s
    WS 연결 시도 3(01:40:47~01:45:47) : ws3, 01:40:47, 300s
    504 #3 (01:45:47) : s3, 01:45:47, 1s
```

---

## 4. 코드 조사 결과

### 4.1 해당 코드 위치

#### A. 음성 인식 WebSocket 클라이언트

**A-1. `initializeWebSocket` — WS 인스턴스 생성·URL 조립·에러 핸들링**

- 파일: `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts:128-466`
- 파일: `src/components/contents/interview-screen/v1/stt/hooks/use-speech-to-text.hook.ts:128-466`(내용 동일)
- 파일: `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:128-466`(내용 동일)

**접속 대상 URL 조립(3개 파일 공통, line 157-182)**:
- `window.location.hostname`으로 환경을 판정
- `app.entry-interview.app0.example`(`FRONTEND_DOMAIN_PRODUCTION_HOSTS`에 포함)인 경우 → `wss://app.entry-interview.app0.example`을 베이스로 사용
- 해당 인시던트의 접속 대상 URL은 `wss://app.entry-interview.app0.example/ws/speech_recognition/stream`(v1 = `stt=1`인 경우)
- `getSttWebSocketPath('v1')`가 반환하는 값은 `/ws/speech_recognition/stream`(`src/types/stt-version.ts:27`)

**연결 타임아웃 감지(line 197-204)**:
- `setTimeout(..., 10000)` — 10초가 지나도 `CONNECTING` 상태이면 `console.error`를 출력할 뿐
- **fallback 처리 없음**: 에러 로그만 출력하고 면접을 중지하지 않음

**WS 에러 시 동작(line 399-410)**:
- `ws.onerror`: `console.error`를 출력할 뿐. 면접 중지·사용자 알림·fallback 없음

**WS 종료 시 재연결 로직(line 412-463)**:
- `ws.onclose`에서 `isProcessingRef.current && event.code !== 1000`인 경우 1초 후 `initializeWebSocket()`을 재귀 호출
- LB가 300초 후에 끊은 경우의 close code는 `1006`(Abnormal Closure) → 재연결 조건 충족
- 타임라인상 LB 504 #2(01:45:24)와 #3(01:45:47)은 이 자동 재연결 루프로 생성됐을 가능성이 있다(세션 종료 후에도 `isProcessingRef.current`가 리셋되지 않은 동안은 재연결이 반복됨)

**음성 데이터 전송(line 558-596)**:
- `recorder.ondataavailable`에서 `websocketRef.current?.readyState === WebSocket.OPEN && recognizerReadyRef.current`가 모두 true인 경우에만 음성 데이터를 WS로 전송
- WS 핸드셰이크 미수립(`CONNECTING` or `CLOSED`)인 경우는 전송을 건너뜀 → 마이크 입력은 녹음 트랙에는 실리지만 STT 백엔드에는 도달하지 않음

**음성 인식 초기화 타이밍(line 746-767)**:
- `useEffect`에서 컴포넌트 마운트 시 즉시 `initializeSpeechRecognition()` → `initializeWebSocket()`이 호출됨
- 이것이 「면접 화면 접속(01:37:19)보다 55초 앞선 01:36:24에 WS 연결 시도가 시작됐다」는 사실(§3.5)을 직접 설명하지는 않는다
- 주: LB 로그의 연결 시작 시각은 504 응답 시각(01:41:24)에서 300초를 역산한 추산값. 실제로는 면접 화면 접속보다 앞선 다른 내비게이션(camera-check 등)에서 WS 연결이 시도됐을 가능성이 있다

**A-2. `stopVoiceToText` — WS 연결은 유지한 채 정지(line 713-736)**:
- `stopVoiceToText`는 `isProcessingRef.current = false`로 하고 MediaRecorder를 정지하지만, **WS 연결 자체는 유지**(`{ type: 'stop' }`을 WS로 보낼 뿐 `close()`하지 않음)
- `cleanupSpeechRecognition`은 WS를 `close()`하지만, 이는 컴포넌트 언마운트 시에만 호출됨

#### B. `finish_type: timeout` 판정 로직

**B-1. `ActivityCheckTimer` — 3분간 조작이 없으면 타임아웃 모달 표시(`src/components/features/activity-check-timer.tsx`)**

- `activityTimeout = 3 * 60 * 1000 - 150 = 179850ms`(약 3분)
- `activityCloseTime = 60 * 1000 - 150 = 59850ms`(약 1분)
- 타임아웃 발화 → 모달 표시 → 1분 이내에 응답 없음 → `handleInterviewClose` 콜백 호출
- `handleInterviewClose`에는 `handleTimeoutClose`가 전달됨(`src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:741-742`)

**B-2. `handleTimeoutClose` — `finish_type: timeout`의 세션 종료**

- 파일: `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:589-592`
- 처리: `handleInterviewCleanup('timeout')` → `updateFinishType('timeout')` + `requestFeedbackAnalytics()` + 녹화 정지, 그 후 `handleRedirect()`로 결과 화면 전환

**B-3. `useUpdateFinishType` — 세션 PATCH API 호출**

- 파일: `src/hooks/use-update-finish-type.hook.ts:1-27`
- `PATCH /api/interview-sessions/${sessionId}`를 `fetchWithCsrf`로 호출
- `hasExecutedRef`에 의한 이중 실행 방지 있음

**B-4. 타임아웃의 시작점이 되는 이벤트**:
- 「무발화」가 원인: STT WS가 연결되지 않아 `onSpeechStart`가 한 번도 발화하지 않았고, VH 응답 후 `silentTimerForUrgingRef`(7350ms)가 발화 → `VH_FORCE_START_PROCESSING` → `sendMessage = '...。'`로 `interview_response`를 계속 호출하는 루프가 형성됐다
- 그사이에도 `ActivityCheckTimer`가 동작해, 3분 + 1분(총 4분 전후)에 `timeout` 판정에 이르렀다

#### C. 세션 종료 후의 상태 관리

**C-1. PATCH 후에도 `interview_response`가 계속 호출되는 이유**

타임라인: PATCH(01:40:49) → `interview_response` 지속(01:41:54 / 01:42:13 / 01:42:30)

- `handleTimeoutClose`는 `handleInterviewCleanup`과 `handleRedirect`를 호출하지만, **상태 머신 전이·타이머 취소·`isProcessingRef` 리셋은 전혀 하지 않는다**
- `handleInterviewCleanup`은 녹화 정지와 PATCH만 수행(`src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:547-554`)
- 페이지 전환(`pushWithQuery`)은 비동기라서, React 컴포넌트가 언마운트되기까지 몇 초 동안 `silentTimerForUrgingRef`와 `speechForceEndTimerRef`가 계속 `VH_FORCE_START_PROCESSING`을 발화한다
- `VH_FORCE_START_PROCESSING` 콜백(line 447-456)은 `interview_response` 요청을 계속 생성한다. 타임라인상 3회의 지속 호출(약 19초 간격)은 이것과 정합한다
- `useSendDialogueRequest`에는 `MAX_RETRIES = 3`(line 23), `RETRY_DELAY = 1000ms`가 설정돼 있어, 타임라인의 약 19초 간격은 재시도를 사이에 둔 연속 실행과 일치한다

**C-2. PATCH와 동시에 `camera-check` GET이 발생한 이유**

타임라인: PATCH(01:40:49) → `GET /interview-results/custom/company3/10ff066c...`(01:40:49) → `GET /interview-setup/camera-check`(01:40:49/01:40:57)

- `handleRedirect()`가 `interviewEndUrl`(company3 = `/interview-results/custom/company3`)을 참조해 결과 화면으로 전환
- `CustomResultCompany3V2` 컴포넌트(`src/components/contents/custom-result/company3_v2/result.tsx:81-86`)가 마운트되면 `handleRetryInterview`를 트리거할 수 있게 됨
- `pushWithQuery('/interview-setup/camera-check', queryParams)`는 사용자가 「재응시」 버튼을 클릭했을 때의 처리(line 85)
- 다만 타임라인상으로는 PATCH와 거의 같은 시각에 `camera-check` GET이 발생해, 사용자 조작 없이 발화했을 가능성이 있다. `useEffect`에 의한 자동 리다이렉트가 있을 가능성이 있으나, 해당 컴포넌트의 상세 확인 필요

**C-3. `isStartRef`에 의한 `ActivityCheckTimer` 마운트 조건(line 736)**:
- `{isStartRef.current && (...)}` — `isStartRef.current`는 ref이므로 값이 바뀌어도 JSX 재평가가 트리거되지 않는다(React는 이 변화를 알아차리지 못함)
- 결과적으로 면접 시작 후에는 `isStartRef.current = true`인 채로 남아, `ActivityCheckTimer`와 `AutoEndTimer`는 **면접 종료 판정 후에도 언마운트되지 않고 계속 동작한다**

#### D. 인프라/LB 관점(참고)

**D-1. WS 접속 대상의 LB 설정**

- 프런트엔드의 WS URL: `wss://app.entry-interview.app0.example/ws/speech_recognition/stream`
- LB(GCP Cloud Load Balancer)의 path_matcher에서 `/ws/*`를 STT 백엔드로 전달
- LB의 기본 WS 타임아웃: 300초(확정 사실 §2.4 / §3.5의 latency 299.987s ~ 300.014s와 일치)
- `serverIp: null`(§3.5): LB에서 백엔드로의 연결이 TCP 레벨에서 수립되지 않았음을 나타냄 → 프런트 책임이 아니라 백엔드(STT 서비스)의 기동 불능/과부하가 원인
- 인프라 리포지토리: `app2-gcp-infra`(LB의 path_matcher·WS 타임아웃 설정은 이 리포지토리에 있을 것)

**D-2. `interview_response` API의 연결 경로(WS와는 독립)**

- `interview_response`는 `/api/ai-backend/api/interview_response/` → Next.js API Route(`src/app/api/(ai-backend)/ai-backend/[...path]/route.ts`)를 거쳐 `API_DOMAIN`(Cloud Run 내부 통신)으로 전달
- WS(STT)와 `interview_response`는 다른 계통이므로, WS가 504여도 `interview_response`는 200 OK를 계속 반환했다(§3.4)

### 4.2 영향 범위

**호출하는 곳**:

- `useSpeechToText` hook은 다음 5곳에서 사용되고 있다:
  - `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:379` — 이번 대상(company3 mobile custom)
  - `src/components/contents/interview-screen/v1/stt/interview-screen.tsx`(미확인)
  - `src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx:391`
  - `src/components/contents/interview-screen/v2/ap/interview-screen-client.tsx`(미확인)
  - `src/components/contents/interview-screen/v2/mobile-ap/interview-screen-mobile-ap-client.tsx`(미확인)
- `useUpdateFinishType`은 모든 면접 화면(VAD/STT/AP/mobile 각 변형)에서 공통 사용
- `ActivityCheckTimer` / `AutoEndTimer`는 `ConfirmModalManager`(v2 계열)와 `interview-screen-mobile.tsx`(mobile 계열) 양쪽에 존재

**호출되는 곳**:

- `initializeWebSocket` → `new WebSocket(...)` → LB → STT 백엔드(Cloud Run `api-entry-interview-production`)
- `handleTimeoutClose` → `handleInterviewCleanup('timeout')` → `useUpdateFinishType.updateFinishType` → `PATCH /api/interview-sessions/${sessionId}`
- `handleTimeoutClose` → `handleRedirect` → `pushWithQuery(interviewEndUrl/sessionId)` → `CustomResultCompany3V2`
- `VH_FORCE_START_PROCESSING` callback → `createSendMessageRequest` → `setUserSendMessageRequest` → `VhOrchestrator.useEffect` → `createResponse` → `useSendDialogueRequest.getDialogueRequest` → `POST /api/ai-backend/api/interview_response/`

**파급되는 기능**:

- WS 연결 실패를 감지해도 프런트가 면접을 중지하지 않으므로, 같은 STT 백엔드 장애 시에는 모든 STT 모드(v1/v2)의 응시자가 「음성 인식 없이 면접 진행 → timeout 종료」 현상을 겪을 수 있음
- `isProcessingRef.current`가 세션 종료 시 리셋되지 않아, WS 재연결 루프(`onclose` 경유)가 페이지 전환 후 언마운트까지 계속됨 → 세션 종료 후 불필요한 WS 연결 시도(타임라인 01:45:24 / 01:45:47)의 원인
- `ActivityCheckTimer`가 ref 값(`isStartRef.current`)으로 제어되고 있어, React 리렌더링에 의한 언마운트가 보장되지 않음

### 4.3 사실에서 도출되는 가설(단정은 아님)

1. **WS 연결 실패가 면접 진행을 차단하지 않았다**: `initializeWebSocket`은 연결 실패(`onerror` / `onclose`)를 콘솔 로그에 출력할 뿐이며, 사용자 알림·면접 중지·fallback 처리가 없다. WS가 수립되지 않아도 면접은 「음성 인식 없이」 계속됐다.

2. **`'...。'` transcript의 생성 경로**: STT WS가 수립되지 않아 `onSpeechStart` / `onSpeechEnd`가 발화하지 않았고, `silentTimerForUrgingRef`(7350ms) 발화 → `VH_FORCE_START_PROCESSING` → `sendMessageRef.current = '' → '...。'`로 `interview_response`가 호출됐다(`src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:449`). 이것은 전사 결과 `...。`의 생성 경로와 정합한다.

3. **PATCH 후에도 `interview_response`가 3회 지속된 이유**: `handleTimeoutClose`가 타이머 취소도 상태 머신 정지도 하지 않고 리다이렉트하므로, 페이지 전환 중(언마운트까지 몇 초 동안)에도 `VH_FORCE_START_PROCESSING` 타이머가 발화해 `interview_response`를 계속 호출했다.

4. **WS 연결 시도가 3회 발생한 이유**: 세션 종료 후에도 `isProcessingRef.current`가 리셋되지 않아, `onclose`(code 1006) 때마다 1초 후 재연결 루프가 계속 동작했고, 타임라인 01:40:24 / 01:40:47에 시작한 연결 시도가 01:45:24 / 01:45:47에 504로 나타났다.

5. **`camera-check` GET의 발생**: `handleRedirect`로 `/interview-results/custom/company3/10ff066c...`에 전환한 후, 어떤 트리거(자동 리다이렉트 또는 오조작)로 `camera-check`에 전환됐다. `CustomResultCompany3V2`의 `handleRetryInterview`(line 81-86)가 자동 실행되는 조건이 있는지는 추가 확인 필요.

### 4.4 인프라 리포지토리 조사 힌트(직접 조사 불가)

- `app2-gcp-infra`의 LB 백엔드 서비스 설정(WebSocket 타임아웃·헬스 체크·연결 수 상한)
- Cloud Run `api-entry-interview-production`의 2026-05-18 01:36:24 전후의 콜드 스타트·스케일 업 상황·에러 로그

> **주기(2026-05-22 추기)**: §4.1 D-1의 「serverIp: null → 백엔드(STT 서비스)의 기동 불능/과부하가 원인」이라는 가설은, 후속 Agent 2 / Agent 3 조사 결과 **사실 오인**으로 판명됐다. 실제 근본 원인은 §5를 참조.

---

## 5. 근본 원인 특정(Phase 3 통합 결론·2026-05-22)

Phase 3에서 3개의 조사 에이전트(app1-ai-backend WS endpoint / app2-gcp-infra LB+NEG / 운영 배포·리비전)를 병렬 실행하고, 각 결과를 통합한 결론.

### 5.1 직접적인 근본 원인

**`app2-gcp-infra`의 url_map에 `api.entry-interview.app0.example`과 `app.entry-interview.app0.example`의 host_rule이 정의돼 있지 않다**.

해당 파일: `/Users/dev2/work/app2-gcp-infra/environments/production-entry-interview/main.tf:978-1003`

```hcl
module "loadbalancer" {
  ...
  host_rules = [
    { hosts = ["company.${var.main_domain}", "company.${var.main_ai_domain}"], path_matcher = "web",     backend_service = google_compute_backend_service.company_web.id },
    { hosts = ["developers.${var.main_domain}"],                                path_matcher = "developers-api", backend_service = google_compute_backend_service.developers_api.id },
  ]
}
```

→ 등록돼 있는 것은 `company.*`와 `developers.*`뿐. **`api.*` / `app.*`는 누락**.

그 결과:

1. DNS는 `api.entry-interview.app0.example` → 같은 LB IP로 올바르게 해석(`modules/dns/main.tf:24-43`)
2. SSL 인증서에는 `api.*`를 포함한 5개 도메인이 올라가 있음(`modules/dns/main.tf:67-84`)
3. 그러나 LB의 url_map에 `api.*`를 처리하는 규칙이 없어, 요청은 **default_service = `app2-entry-interview-prod-backend`**(= **web Cloud Run / Next.js**)로 흘러감(`modules/load-balancer/main.tf:1-22` 및 `modules/cloud-armor/main.tf:21-54`)
4. Next.js는 `/ws/speech_recognition/stream`의 WebSocket Upgrade 핸들러를 구현하지 않음
5. Upgrade가 완료되지 않은 채 LB가 글로벌 기본 WS 타임아웃 300초에서 끊음 → `statusDetails: websocket_handshake_failed` / 504

### 5.2 기존의 모든 관측 사실이 하나의 흐름으로 설명된다

| 관측(§2~§3) | 근본 원인(§5.1)에 따른 설명 |
|---|---|
| LB의 504 / `websocket_handshake_failed` / latency 약 300초 | url_map에 host_rule이 없어 Next.js Cloud Run으로 흘러갔으나, Next.js가 Upgrade를 반환하지 않아 LB의 글로벌 기본 타임아웃에서 끊김 |
| Slackbot의 같은 경로 GET이 0.19초 만에 404 / `response_sent_by_backend` | 일반 HTTP는 Next.js가 받아 404를 반환(backend는 응답 가능 = 증상 유형이 Upgrade에 한정된다는 증거) |
| `api-entry-interview-production` Cloud Run의 access log에 WS 도달 0건 | 물리적으로 api Cloud Run까지 도달하지 않음(default backend는 web 쪽) |
| 영상에 음성 있음 / transcript는 `'...。'` | STT WS가 한 번도 수립되지 않았고, 프런트의 `'...。'` fallback(`interview-screen-mobile.tsx:447-456`)이 `interview_response`에 반복 전송됨 |
| 같은 시간대의 `/api/interview_response/` 등은 200 OK | `app.entry-interview.app0.example/api/ai-backend/...`는 Next.js API route 안에서 Cloud Run의 `*.run.app` URL을 직접 프록시하는 다른 계통의 경로로, LB의 host_rule 누락과는 무관 |
| `api-entry-interview-production`을 가리키는 Serverless NEG가 Terraform상에 없음 | LB에서 api Cloud Run으로 가는 정규 경로 자체가 Terraform화돼 있지 않음 |

### 5.3 부정된 원인 가설

#### A. 리비전 전환·콜드 스타트 기인(부정)

Agent 3의 조사 결과:

- 인시던트 시각에 트래픽을 받던 api 리비전: `api-entry-interview-production-00153-vwz`(인시던트 약 **2h39m 전**인 2026-05-17 22:45:09Z에 배포)
- 인시던트 시간대(01:25~01:46 UTC)에 **리비전 생성·트래픽 변경·설정 변경 0건**
- 트래픽 분할 없음(단일 리비전 100%)
- `minScale=4`로 상시 4개 인스턴스 기동 → 콜드 스타트 기점은 구조적으로 발생하기 어려움
- 인시던트 시각의 severity≥ERROR/WARNING 로그 **0건**
- `Application startup complete.`도 해당 시각에는 기록 없음(이미 프리웜 완료)

#### B. app1-ai-backend WS endpoint의 블로킹 처리 기인(부정)

Agent 1의 조사 결과:

- WS 핸들러: `app/api/v1/speech_recognition_streaming.py:88-104`
- `await websocket.accept()`가 함수의 첫 실질 statement
- accept 전에 Depends / 인증 / DB / 외부 호출 / rate limiter / WS 미들웨어 / startup_event 모두 **0건**
- `SpeechClient` 등 무거운 클라이언트는 accept 후 `{"type":"start"}` 수신 시 지연 초기화
- 전역 상태가 이어지는 경로는 코드상 전혀 없음(recognizer는 연결마다 신규 생성)
- 장애 시점의 운영 STT 코드는 2026-04-27 릴리스 시점과 동일(0513 / 0518 릴리스에서 STT 관련 변경 0건)

#### C. PR #1660(`fix: rotate STT v1 streaming sessions`)이 해결한다(부정)

- PR의 diff는 `app/services/speech_recognition_streaming.py`뿐이고 accept 경로와는 무관
- 장애는 accept 이전에 발생(§2.4의 Cloud Run access log 0건)
- 시계열도 불일치(장애 2026-05-18, PR 머지 2026-05-21)
- PR이 해결하는 현상은 「**WS 연결 성공 후**에 Google STT의 5분 상한으로 스트림이 끊기는」 별개의 문제

### 5.4 설계 불일치의 구조

프런트 `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts:170`의 주석:

> `// Service2 / service1 취업 / AI 면접 운영 환경 - frontend 도메인 경유(외부 LB의 path_matcher로 /v2/ws/*와 /ws/*를 backend에 보냄)`

프런트는 「LB의 path_matcher로 `/ws/*`를 api backend에 보낸다」는 전제로 작성돼 있다.

- **Service2 / service1 취업**(`app1-gcp-infra`): 이 path_matcher가 구현돼 있을 것으로 상정(확인 필요)
- **app0 entry interview**(`app2-gcp-infra`): 구현이 **이식되지 않음/구현 누락**

`app2-gcp-infra`의 git log에서 url_map / cloud-armor / NEG 관련 변경은 **2026-04-27 이후 0건**. Agent 1에서도 STT 코드는 4-27 이후 변화 없음. **아마 초기 구축 때부터 app0 entry interview의 `api.*/ws/*` 경로는 구조적으로 동작하지 않았을** 가능성이 높다.

### 5.5 영향 범위 추정(확인 필요 사항)

과거에도 `interview_sessions.finish_type = 'timeout'`인 세션이 발생했을 가능성이 높다. 횡단적인 문제인지 확인하려면:

- app0 entry interview의 운영 DB에서 `interview_sessions`를 집계:
  - `finish_type = 'timeout'`의 누적 건수 / 비율(시계열)
  - `transcript_url`이 비어 있거나 `'...。'`뿐인 세션의 비율
- 같은 시간대의 Slack 알림(동일한 504)의 과거 로그
- LB 로그의 `/ws/speech_recognition/stream` 504 과거 발생 상황(접근 로그 보관 기간 내)

→ 「**아마 첫날부터 이 서비스에서는 STT가 한 번도 동작하지 않았다**」는 가능성이 있어, 서비스 전체의 치명적인 품질 문제로 다룰 필요가 있다.

### 5.6 수정 방침

#### 근본 대처(`app2-gcp-infra`)

1. **`modules/load-balancer/main.tf`의 모듈 확장**: path_matcher 블록에 `path_rule` 배열을 추가할 수 있게 한다(현재는 `default_service`뿐이라 path 단위 분배를 표현할 수 없음)
2. **`environments/production-entry-interview/main.tf:978-1003`의 `module "loadbalancer"` 호출 수정**: `api.entry-interview.app0.example` host_rule 추가
3. **`/ws/*`와 `/v2/ws/*`를 신규 backend service에 보내는 path_rule 추가**
4. **신규 backend service 생성**: `app2-entry-interview-prod-api-backend`(가칭). Serverless NEG로 `api-entry-interview-production` Cloud Run을 등록
5. **신규 backend service의 WS용 설정**:
   - `timeout_sec = 3600`(기본값 30초는 WS 세션 유지에 너무 짧음. api Cloud Run의 `timeout = "3600s"`와 정합)
   - `protocol = "HTTP"`(HTTP/1.1 Upgrade를 위해 현행 유지)
   - `port_name = "http"`
   - Cloud Armor는 기존 정책을 연결
6. **api Cloud Run의 ingress 변경(필수)**: `INGRESS_TRAFFIC_INTERNAL_ONLY` → **`INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER`**(이것을 하지 않으면 LB에서 접근할 수 없음)

#### 2차 대책(`app1-frontend-5`, 병행)

WS 장애 재발 시 「아무 말 없이 timeout으로 흘러가는」 UX를 막기 위한 프런트 측 대책:

| 대책 | 해당 위치 | 효과 |
|---|---|---|
| WS 수립 실패(10초 타임아웃)를 감지해 면접 중지 + 사용자 알림 | `use-speech-to-text.hook.ts:128-204` | 장애 재발 시 즉시 fail-fast |
| `'...。'` fallback 전송 중지(WS 미수립 시) | `interview-screen-mobile.tsx:447-456` | transcript 노이즈 제거 |
| `handleTimeoutClose`에서 타이머 정지·상태 머신 정지 | `interview-screen-mobile.tsx:589-592` | PATCH 후의 불필요한 `interview_response` 호출 제거 |
| `onclose`의 재연결 루프 조건 강화(최대 재시도 횟수 도입) | `use-speech-to-text.hook.ts:412-463` | 불필요한 재연결 루프 억제 |

#### 보조 확인

- app0 entry interview의 운영 DB에서 과거의 `finish_type` 분포와 transcript 상황을 확인 → 횡단적 문제임을 뒷받침
- 수정 후 동작 확인: 수정한 LB를 경유해 WS 연결이 수립되는 것, Cloud Run access log에 `/ws/...`가 기록되는 것, STT 결과가 `'...。'`이 아닌 실제 발화가 되는 것

### 5.7 수집한 추가 원본 로그·참조 파일

- `.claude/logs/manual_api_service_describe.json` — api Cloud Run 구성
- `.claude/logs/manual_web_service_describe.json` — web Cloud Run 구성
- `.claude/logs/manual_audit_run.json` — Cloud Run 감사 로그(2026-05-17T12:00:00Z~2026-05-18T05:00:00Z, 50건)
- `.claude/logs/manual_run_errors.json` — Cloud Run ERROR/startup/failed 로그(인시던트 시각, 빈 배열)
- Terraform 참조(읽기 전용):
  - `/Users/dev2/work/app2-gcp-infra/modules/load-balancer/main.tf`
  - `/Users/dev2/work/app2-gcp-infra/modules/cloud-armor/main.tf`
  - `/Users/dev2/work/app2-gcp-infra/modules/dns/main.tf`
  - `/Users/dev2/work/app2-gcp-infra/modules/run-backend/main.tf`
  - `/Users/dev2/work/app2-gcp-infra/environments/production-entry-interview/main.tf`
- app1-ai-backend 참조(읽기 전용):
  - `/Users/dev2/work/app1-ai-backend/app/main.py:324-336`
  - `/Users/dev2/work/app1-ai-backend/app/api/v1/speech_recognition_streaming.py:88-251`
  - `/Users/dev2/work/app1-ai-backend/app/services/speech_recognition_streaming.py`
  - `/Users/dev2/work/app1-ai-backend/docker/gcp/Dockerfile:41`

---

## 7. QA 환경 재현 결과(2026-05-22)

### 7.1 참조한 로그 소스

- **증상 카테고리**: 서버 에러(리포트 500) / WebSocket 끊김(STT) / 면접관 응답 지연
- **수집 카테고리**: `api`(Cloud Run: api-app2-development) / `web`(Cloud Run: web-app2-development) / `network`(HTTP LB + Cloud Armor)
- **환경**: `app2-dev`(GCP project: `app2-development`)

### 7.2 사용한 쿼리

```bash
# 시간대: 2026-05-22 07:10:00Z ~ 08:00:00Z(JST 16:10 ~ 17:00)
# ※ QA 환경은 로그 양이 매우 많아(1분 미만에 1000건) 여러 시간 구간으로 나눠 수집

.claude/skills/log-collection/scripts/fetch_logs.sh api     app2-dev "2026-05-22T07:10:00Z" "2026-05-22T08:00:00Z"
.claude/skills/log-collection/scripts/fetch_logs.sh web     app2-dev "2026-05-22T07:10:00Z" "2026-05-22T08:00:00Z"
.claude/skills/log-collection/scripts/fetch_logs.sh network app2-dev "2026-05-22T07:10:00Z" "2026-05-22T08:00:00Z"
# 각 카테고리 모두 1000건 상한에 도달해 시간 범위를 세분화해 추가 수집
# api: 07:15:05 ~ 07:36:43(12개 파일)
# web: 07:10:58 ~ 07:42:27(11개 파일)
# network: 07:10:58 ~ 07:56:38(4개 파일)
```

### 7.3 원본 로그 파일(무가공)

- 캐시 재사용: 없음(신규 수집)
- api(12개 파일):
  - `.claude/logs/20260522191104_app2-dev_api.json`(1000건, 07:15:05 ~ 07:16:19)
  - `.claude/logs/20260522191145_app2-dev_api.json`(1000건, 07:16:01 ~ 07:16:32)
  - `.claude/logs/20260522191225_app2-dev_api.json`(1000건, 07:16:32 ~ 07:17:27)
  - `.claude/logs/20260522191256_app2-dev_api.json`(1000건, 07:17:27 ~ 07:18:15)
  - `.claude/logs/20260522191331_app2-dev_api.json`(1000건, 07:18:15 ~ 07:19:15)
  - `.claude/logs/20260522191519_app2-dev_api.json`(1000건, 07:19:15 ~ 07:20:15)
  - `.claude/logs/20260522191552_app2-dev_api.json`(1000건, 07:20:15 ~ 07:21:04)
  - `.claude/logs/20260522191650_app2-dev_api.json`(1000건, 07:21:04 ~ 07:22:16)
  - `.claude/logs/20260522191717_app2-dev_api.json`(1000건, 07:22:16 ~ 07:23:04)
  - `.claude/logs/20260522191737_app2-dev_api.json`(1000건, 07:23:04 ~ 07:25:02)
  - `.claude/logs/20260522191805_app2-dev_api.json`(1000건, 07:25:02 ~ 07:35:08)
  - `.claude/logs/20260522191919_app2-dev_api.json`(1000건, 07:35:07 ~ 07:36:43)
- web(11개 파일):
  - `.claude/logs/20260522191116_app2-dev_web.json`(1000건, 07:10:58 ~ 07:15:54)
  - `.claude/logs/20260522191152_app2-dev_web.json`(1000건, 07:15:33 ~ 07:17:43)
  - `.claude/logs/20260522191231_app2-dev_web.json`(1000건, 07:17:40 ~ 07:19:42)
  - `.claude/logs/20260522191303_app2-dev_web.json`(1000건, 07:19:42 ~ 07:21:14)
  - `.claude/logs/20260522191337_app2-dev_web.json`(1000건, 07:21:12 ~ 07:23:31)
  - `.claude/logs/20260522191526_app2-dev_web.json`(1000건, 07:23:30 ~ 07:32:11)
  - `.claude/logs/20260522191656_app2-dev_web.json`(1000건, 07:32:11 ~ 07:37:26)
  - `.claude/logs/20260522191722_app2-dev_web.json`(1000건, 07:37:26 ~ 07:39:11)
  - `.claude/logs/20260522191744_app2-dev_web.json`(1000건, 07:39:10 ~ 07:40:40)
  - `.claude/logs/20260522191810_app2-dev_web.json`(1000건, 07:40:40 ~ 07:42:27)
  - 그 밖에 1개 파일(07:17 부근 보완)
- network(4개 파일):
  - `.claude/logs/20260522191123_app2-dev_network.json`(1000건, 07:10:58 ~ 07:19:16)
  - `.claude/logs/20260522191203_app2-dev_network.json`(1000건, 07:19:02 ~ 07:29:46)
  - `.claude/logs/20260522191238_app2-dev_network.json`(1000건, 07:29:46 ~ 07:39:58)
  - `.claude/logs/20260522191309_app2-dev_network.json`(1000건, 07:39:55 ~ 07:56:38)

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장돼 있다. 아래 §7.4는 관련 항목만 추출·정리한 것이다.

### 7.4 특정된 세션 목록

| 회차 | 추정 사용자 | session_id | user_id | 면접 화면 접속 (UTC) | 종료 상황 |
|---|---|---|---|---|---|
| 1회차 | 보고자 | `cf95d1e6-5604-407a-a9a9-e83f19d92ebd` | `75a89fb2-4687-4021-ad92-ce28d777b356` | 07:15:04 | DB: `completed` / `request_index=19` |
| 1회차 | 담당자A | `940a1f95-6f41-4510-accd-97a07d4f12d6` | `46922fbe-d325-4db7-aa35-c35a68b6c3fd` | 07:15:10 | DB: `completed`(추정) |
| 2회차 | 보고자 | `2eaa1772-9ec8-4324-a0da-ac3bf877e33b` | `75a89fb2-4687-4021-ad92-ce28d777b356` | 07:35:05 | — |
| 2회차 | 담당자A | `d64449ad-b58c-4874-a8f8-a60060019baa` | `7cc6cbf5-20f8-4754-a4a9-268c06a85e7b` | 07:35:05 | — |

※ QA 환경 도메인: `app.development.app2.app0-dev.example`
※ 면접 URL: `/interview/custom/company3_v2/{session_id}?stt=1&...`

### 7.5 추출 타임라인(이번 인시던트 관련 항목만)

**추출 기준**:
- 위 4개 세션에 관련된 항목
- `/ws/speech_recognition/stream`에 대한 전체 건
- `interview_response` / `feedback_report/generate`의 주요 호출
- 제외: 헬스 체크·정적 에셋(`_next/static`)·무관한 사용자

**건수**: 원본 로그 약 12,000건(전체 파일 합계) → 추출 약 200건

#### 1회차(두 사용자 동시 / 07:15 JST)

| 시각 (UTC) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 06:55:04(추산) | LB | WS 연결 시도 시작(보고자, Windows Chrome)| 07:15:05의 101에서 601초 역산 |
| 07:07:14(추산) | LB | WS 연결 시도 시작(담당자A, Windows Chrome)| 07:15:11의 101에서 472초 역산 |
| 07:15:04 | LB/WEB | `GET /interview/custom/company3_v2/c58dae8b...?stt=1` [200] | 보고자 1회차 면접 화면 접속(`stt=1` 파라미터 있음) |
| 07:15:05.505 | LB | `GET /ws/speech_recognition/stream` → **101** lat=**601.5s** `sd=internal_error` | 보고자 WS upgrade 성공. 그 후 601초 뒤에 internal_error로 끊김 |
| 07:15:06 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] lat=0.30s | 보고자 request_index=0 (greeting_part_time / start) |
| 07:15:07 | BE | GCS `dialogue_text_log.json` 저장(user_id=61ae83ba..., session=c58dae8b...) | |
| 07:15:10 | LB/WEB | `GET /interview/custom/company3_v2/6f4339ca...?stt=1` [200] | 담당자A 1회차 면접 화면 접속 |
| 07:15:11.311 | LB | `GET /ws/speech_recognition/stream` → **101** lat=**472.6s** `sd=internal_error` | 담당자A WS upgrade 성공. 472초 뒤에 internal_error로 끊김 |
| 07:15:50 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] lat=1.14s | 보고자 request_index=1 (reason_for_interest / start). greeting으로부터 44초 후 |
| 07:15:50 | BE | GCS 저장(담당자A 1회차 request_index=0 완료)| |
| 07:16:42 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=2 (applicable_experience / start) |
| 07:17:01 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=3 (applicable_experience / ing) |
| 07:17:44 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=4 (reason_for_changing / start) |
| 07:18:19 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=5 (reason_for_changing / ing) |
| 07:18:49 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=6 (job_selection_priority / start) |
| 07:19:19 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=7 (job_selection_priority / ing) |
| 07:19:43 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=8 (social_insurance_status / start) |
| 07:20:14 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=9 (parttime_daily_hours / start) |
| 07:20:39 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=10 |
| 07:21:02 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=11 (parttime_weekly_days / start) |
| 07:21:15 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=12 (parttime_weekly_days / ing) |
| 07:21:44 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=13 (early_overtime_holiday_work / start) |
| 07:22:23 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=14 (holiday_work / start) |
| 07:22:49 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=15 (health_condition / start) |
| 07:22:59 | BE | 담당자A 1회차: `feedback_report/generate` 시작(report_id=13046)| 담당자A의 면접 종료 |
| 07:23:17 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=16 (family_considerations / start) |
| 07:23:34 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=17 (alternative_job_consideration / start) |
| 07:23:38 | BE | 담당자A 1회차: `Analyzer.analyze completed in 38.97s`, `API Response time of feedback_report/generate: 39.28s` | **담당자A 1회차: 리포트 생성 성공** |
| 07:24:09 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] | 보고자 request_index=18 (final_confirmation / start) |
| 07:24:31 | BE | `request_index=19, post_section=closing, post_sub_status=start, is_finished=True` | 보고자 1회차 면접 종료 |
| 07:25:01 | WEB | `PATCH /api/interview-sessions/c58dae8b...` [200] | 보고자 1회차 세션 종료 |
| 07:25:02 | WEB | `POST /api/ai-backend/api/feedback_report/generate` [**500**] lat=**47.88s** | 보고자 1회차: **리포트 생성 500 에러** |
| 07:25:02 | WEB | `POST /api/ai-backend/api/interview_summary` [200] lat=4.99s | |
| 07:25:02 | WEB | `POST /api/ai-backend-video/api/concatenate_videos` [200] lat=43.44s | |
| 07:25:02 | BE | `Starting LLM processing sections: ['reason_for_interest', 'applicable_experience', 'reason_for_changing', 'job_selection_priority', 'social_insurance_status', 'parttime_daily_hours', 'parttime_weekly_days', 'early_overtime_holiday_work', ...]` | LLM 처리 대상 섹션 수: 다수 |
| 07:25:07 | BE | `Total LLM processing completed in 4.74s`, `Interview report already exists for session_id: c58dae8b..., report_id: 13047` | |
| 07:25:49 | BE | **`(psycopg2.errors.NotNullViolation) null value in column "competency_episode" of relation "user_competencies" violates not-null constraint`** | 보고자 1회차 리포트 500 에러의 직접 원인 |
| 07:25:49 | BE | `Error inserting session evaluation` / `Error inserting/updating dialogue evaluation` / `Error occurred during report generation and save` / `Unexpected error: 06c11bbf-...` | 동일 에러가 여러 경로로 기록됨 |

#### 두 세션 사이(idle 기간)

| 시각 (UTC) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 07:25:49 ~ 07:30:19 | — | 로그 없음(약 4.5분의 공백) | |
| 07:30:19 | WEB | `GET /?company_code=company3&job_code=company3-202605` [200] | 담당자A가 신규 사용자로 가입 시작(07:31에 셋업 완료) |
| 07:31:01 ~ 07:32:55 | WEB | 담당자A: `interview-setup` 각 단계(enter-name → browser-check → camera-check → mic-check → speaker-check → select-interviewer) | 2회차 면접 셋업 |
| 07:32:09 ~ 07:32:55 | WEB | 보고자도 셋업 단계로(다른 브라우저 세션, 거의 같은 시기) | 2회차 셋업 |

#### 2회차(두 사용자 동시 / 07:35 JST)

| 시각 (UTC) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 07:25:26(추산) | LB | WS 연결 시도 시작(보고자 2회차)| 07:35:06의 101에서 580초 역산 |
| 07:26:21(추산) | LB | WS 연결 시도 시작(담당자A 2회차)| 07:35:06의 101에서 525초 역산 |
| 07:35:02 | WEB | `GET /interview/custom/company3_v2?stt=1&...` [200] (세션 ID 없음)| 보고자 2회차 면접 URL 접속(세션 생성 전) |
| 07:35:05.718 | LB/WEB | `GET /interview/custom/company3_v2/ee557ec5...?stt=1` [200] | 보고자 2회차 면접 화면 접속(session_id 확정)|
| 07:35:05.862 | LB/WEB | `GET /interview/custom/company3_v2/3276a82f...?stt=1` [200] | 담당자A 2회차 면접 화면 접속(session_id 확정) |
| 07:35:06.239 | LB | `GET /ws/speech_recognition/stream` → **101** lat=**580.6s** `sd=internal_error` | 보고자 2회차 WS upgrade 성공. 580초 뒤에 internal_error로 끊김(면접 종료 후) |
| 07:35:06.295 | LB | `GET /ws/speech_recognition/stream` → **101** lat=**525.9s** `sd=internal_error` | 담당자A 2회차 WS upgrade 성공. 525초 뒤에 internal_error로 끊김(면접 종료 후) |
| 07:35:07 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] lat=**0.31s** | 보고자 2회차 request_index=0 (greeting_part_time / start). 면접 시작 |
| 07:35:07 | BE | `interview_response params: user_id=61ae83ba..., request_index=0, post_section=greeting_part_time, post_sub_status=start` | |
| 07:35:07 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] lat=**0.44s** | 담당자A 2회차 request_index=0 (greeting_part_time / start) |
| 07:35:38 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] lat=**40.72s** | 담당자A 2회차 request_index=1. **greeting부터 다음 AI 응답까지 40초**(보고의 「40초 기다렸다」에 대응) |
| 07:35:46 | WEB/BE | `POST /api/ai-backend/api/interview_response` [200] lat=**25.21s** | 보고자 2회차 request_index=1(07:35:21에 전송, 07:35:46에 완료). **greeting부터 다음 AI 응답까지 약 25초**(보고의 「20초 기다렸다」에 대응) |
| 07:36:11 | BE | `interview_response params: user_id=61ae83ba..., request_index=1, post_section=reason_for_interest` | 보고자 2회차 request_index=1 API 처리 완료. request_index=0 시작(07:35:07)부터 BE 처리 완료까지 **64초** |
| 07:36:19 | BE | 담당자A 2회차 request_index=1 API 처리 완료 | request_index=0부터 **71초** |

### 7.6 WS 항목 전체 건 요약(QA 환경 / app2-dev)

network 로그에 기록된 `/ws/speech_recognition/stream` 전체 4건(2명 × 2회):

| 시각 (UTC) | UA | HTTP 상태 | latency | statusDetails | serverIp |
|---|---|---|---|---|---|
| 07:15:05.505 | Windows Chrome | **101** | **601.5s** | **internal_error** | (비어 있음)|
| 07:15:11.311 | Windows Chrome | **101** | **472.6s** | **internal_error** | (비어 있음)|
| 07:35:06.239 | Windows Chrome | **101** | **580.6s** | **internal_error** | (비어 있음)|
| 07:35:06.295 | Windows Chrome | **101** | **525.9s** | **internal_error** | (비어 있음)|

**운영(app2-entry-prod)과의 비교**:
| 항목 | 운영 | QA |
|---|---|---|
| HTTP 상태 | **504** | **101** |
| statusDetails | `websocket_handshake_failed` | `internal_error` |
| latency | 약 300초(LB의 기본 WS 타임아웃) | 472~601초(연결 수립 후 세션 지속)|
| serverIp | 비어 있음(LB에서 backend에 도달하지 못함) | 비어 있음(이유는 위와 다를 가능성) |
| backendProj | `projects/100000000011`（prod）| `projects/100000000012`（dev）|

### 7.7 리포트 생성 에러의 사실

**보고자(user_id=`61ae83ba-...`)의 1회차 세션(`c58dae8b-...`)**:
- `feedback_report/generate` → HTTP **500** lat=47.88s(web 로그)
- 에러의 직접 원인(api 로그): `psycopg2.errors.NotNullViolation: null value in column "competency_episode" of relation "user_competencies" violates not-null constraint`
- 실패한 레코드: `(19422, 61ae83ba-..., cooperativeness, null, 14438, 2026-05-22 07:25:49...)`
- 에러는 `Error inserting session evaluation` / `Error inserting/updating dialogue evaluation` / `Error occurred during report generation and save`의 3개 경로로 기록

**담당자A(user_id=`156aec7c-...`)의 1회차 세션(`6f4339ca-...`)**:
- `feedback_report/generate` → 성공(report_id=13046, `Analyzer.analyze completed in 38.97s`)
- 에러 없음

**차이에 관한 사실**: 두 사람은 같은 job_id의 같은 company(company3)에서 면접. 담당자A는 성공, 보고자는 실패. `user_competencies`의 `competency_episode` 컬럼에 null이 들어간 것이 직접 원인. 보고자의 과거 `user_competencies` 레코드(`id=19422`) 상태가 영향을 주고 있을 가능성이 있으나, 코드 조사·DB 조사는 후속 태스크의 책임.

### 7.8 「면접관의 답변이 멈춘다」 현상의 사실

- **보고(JST)**: 담당자A가 40초, 보고자가 20초 기다림
- **로그상 대응(UTC)**:
  - 담당자A `3276a82f`: `interview_response` request_index=1의 lat=**40.72s**(`07:35:38` 완료)
  - 보고자 `ee557ec5`: `interview_response` request_index=1의 lat=**25.21s**(`07:35:46` 완료)
- **비교**: 1회차의 통상 지연 시간(보고자 0.86~1.77s, 담당자A도 동일)과 비교해, 2회차의 request_index=1은 20~40배 지연
- **「아무것도 하지 않아도 저절로 면접이 진행됐다」와의 정합**: `interview_response`는 최종적으로 200 OK를 반환했고, 지연됐지만 성공했다(타임아웃이나 에러로 중단된 것이 아님)
- WS는 2회차도 101(upgrade 성공)로 동작하고 있어, STT가 전혀 도달하지 않은 것은 아닐 가능성이 있다(다만 `internal_error`로 장시간 후에 끊김)

### 7.9 운영 장애와의 관련성 판정(사실 기반)

| 현상 | 운영(app2-entry-prod) | QA(app2-dev) | 동일 현상인가 |
|---|---|---|---|
| `/ws/speech_recognition/stream`의 결과 | **504** `websocket_handshake_failed` | **101** `internal_error` | **다름** |
| WS 연결 수립 가부 | 수립 **불가**(LB에서 backend 미도달) | 수립 **가능**(101 = upgrade 성공) | **다름** |
| WS의 지연 시간 | 약 300초(LB 타임아웃) | 472~601초(연결 수립 후 지속) | 다름 |
| 면접 종료 `finish_type` | `timeout` | `completed`(DB 확인 완료) | **다름** |
| 전사 결과 | `'...。'`(STT 도달 없음) | 불명(확보 불가) | 미확인 |
| 리포트 에러 | 미기록(운영 조사 대상 외) | `feedback_report/generate` **500** | 별개 현상 |
| 응답 지연(면접관) | 미확인(운영 조사 대상 외) | request_index=1에서 25~40초 | 별개 현상 |

**결론(사실)**:
- 운영의 근본 원인(§5.1)은 「url_map에 `api.*`의 host_rule이 없어 WS가 backend에 도달하지 않는」 구조적 문제
- QA의 WS는 **101로 수립됐으므로**, 같은 url_map 누락 문제는 아니다
- QA의 면접관 응답 지연(25~40초)과 운영의 `timeout` 종료는 **별개 현상**으로 추정된다
- QA의 리포트 500 에러는 DB 스키마 제약 위반(`competency_episode` NOT NULL)으로, 운영 조사 대상과는 **독립된 별개 문제**

**다만 미확인 사항**:
- QA의 WS가 `internal_error`로 장시간 후에 끊기는 원인(STT 백엔드의 처리 능력·세션 상한·GCP 프로젝트 측 리소스 제한 등)
- 2회차 `interview_response`가 request_index=1에서 25~40초 걸린 원인(동시 접속 수, 콜드 스타트, QA 환경의 리소스 제약 등)
- 담당자A의 2회차·보고자의 2회차 세션의 최종 `finish_type`과 `request_index`(07:36:43 이후의 api 로그 미수집)
- QA의 WS `serverIp: 비어 있음`의 의미(운영과 마찬가지로 backend 미도달인지, upgrade 후의 끊김인지)

---

### 7.10 추가 수집 로그(태스크 A: 07:36 이후의 api 로그)

**신규 수집 파일(10개 파일)**:

| 파일 | 항목 수 | 시각 범위 |
|---|---|---|
| `.claude/logs/20260522200613_app2-dev_api.json` | 1000 | 07:36:00~07:36:51 |
| `.claude/logs/20260522200632_app2-dev_api.json` | 1000 | 07:36:51~07:37:46 |
| `.claude/logs/20260522200653_app2-dev_api.json` | 1000 | 07:37:46~07:38:30 |
| `.claude/logs/20260522200709_app2-dev_api.json` | 1000 | 07:38:30~07:39:40 |
| `.claude/logs/20260522200722_app2-dev_api.json` | 1000 | 07:39:40~07:40:28 |
| `.claude/logs/20260522200736_app2-dev_api.json` | 1000 | 07:40:28~07:41:52 |
| `.claude/logs/20260522200750_app2-dev_api.json` | 1000 | 07:41:52~07:43:02 |
| `.claude/logs/20260522200807_app2-dev_api.json` | 1000 | 07:43:02~07:43:51 |
| `.claude/logs/20260522200825_app2-dev_api.json` | 1000 | 07:43:51~07:44:45 |
| `.claude/logs/20260522200838_app2-dev_api.json` | 731 | 07:44:45~08:09:59 |
| `.claude/logs/20260522201008_app2-dev_web.json` | 1000 | 07:42:27~07:45:57 |

**사용 쿼리**:

```bash
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev "2026-05-22T07:36:00Z" "2026-05-22T08:10:00Z"
# 1000건 상한에 도달해 07:36:51 → 07:37:46 → 07:38:30 → 07:39:40 → 07:40:28 → 07:41:52 → 07:43:02 → 07:43:51 → 07:44:45로 분할
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-dev "2026-05-22T07:42:27Z" "2026-05-22T08:10:00Z"
```

---

### 7.11 2회차 세션 전체 타임라인(태스크 B)

**추출 기준**: `ee557ec5`(보고자 2회차) / `3276a82f`(담당자A 2회차) / `61ae83ba`(보고자 user_id) / `0b92b965`(담당자A user_id)

#### 보고자 2회차(`ee557ec5`)의 전체 API 호출과 지연 시간 추이

| 시각 (UTC) | 소스 | 이벤트 | 지연 시간 |
|---|---|---|---|
| 07:35:05.718 | WEB | `GET /interview/custom/company3_v2/ee557ec5...` 200 | 0.019s |
| 07:35:07.278 | WEB | `POST /api/ai-backend/api/interview_response/` 308(리다이렉트) | 0.002s |
| 07:35:07.348 | WEB/BE | `POST /api/ai-backend/api/interview_response` 200(request_index=0) | **0.301s** |
| 07:35:46.229 | WEB | `POST /api/ai-backend/api/interview_response/` 308(리다이렉트) | 0.039s |
| 07:35:46.302 | WEB | `POST /api/ai-backend/api/interview_response` 200(request_index=1) | **25.200s** |
| 07:36:11.489 | BE | `Response time of interview_response 1: 1.22 seconds`(BE 내부 처리 시간) | 1.22s |
| 07:37:03.196 | BE | `request_index=2 applicable_experience/start` | — |
| 07:37:20.638 | BE | `request_index=3 applicable_experience/ing` | — |
| 07:37:58.039 | BE | `request_index=4 reason_for_changing/start` | — |
| 07:38:15.668 | BE | `request_index=5 reason_for_changing/ing` | — |
| 07:38:18.012 | BE | `request_index=6 reason_for_changing/ing` | — |
| 07:38:38.772 | BE | `request_index=7 job_selection_priority/start` | — |
| 07:39:13.420 | BE | `request_index=8 social_insurance_status/start` | — |
| 07:39:43.460 | BE | `request_index=9 parttime_daily_hours/start` | — |
| 07:40:00.961 | BE | `request_index=10 parttime_weekly_days/start` | — |
| 07:40:07.684 | BE | `request_index=11 parttime_weekly_days/start` | — |
| 07:40:28.929 | BE | `request_index=12 parttime_weekly_days/ing` | — |
| 07:40:41.625 | BE | `request_index=13 parttime_weekly_days/ing` | — |
| 07:41:08.092 | BE | `request_index=14 early_overtime_holiday_work/start` | — |
| 07:41:32.263 | BE | `request_index=15 holiday_work/start` | — |
| 07:42:08.739 | BE | `request_index=16 health_condition/start` | — |
| 07:42:35.233 | BE | `request_index=17 health_condition/ing` | — |
| 07:42:50.069 | BE | `request_index=18 family_considerations/start` | — |
| 07:43:10.946 | BE | `request_index=19 alternative_job_consideration/start` | — |
| 07:43:50.927 | BE | `request_index=20 final_confirmation/start` | — |
| 07:44:12.278 | BE | `request_index=21 closing/start, is_finished=True` | — |
| 07:44:41.724 | WEB | `GET /api/interview-sessions/ee557ec5...` 200 | 0.062s |
| 07:44:41.902 | WEB | `POST /api/ai-backend/api/feedback_report/generate/` 308 → `POST /api/ai-backend/api/feedback_report/generate` **500** | **37.828s** |
| 07:44:41.965 | WEB | `POST /api/ai-backend/api/interview_summary` 200 | 4.663s |
| 07:44:41.966 | WEB | `POST /api/ai-backend-video/api/concatenate_videos/concatenate_videos` 200 | 39.894s |
| 07:44:41.964 | WEB | `POST /api/ai-backend/api/quality-monitor/quality` 200 | 10.022s |
| 07:44:42.050 | BE | `[PERFORMANCE] Starting feedback report generation for session_id: ee557ec5` | — |
| 07:44:42.131 | BE | `[PERFORMANCE] Transcription extraction completed in 0.08 seconds` | 0.08s |
| 07:44:42.131 | BE | `[PERFORMANCE] Starting LLM processing: 13 sections` | — |
| 07:44:46.568 | BE | `[PERFORMANCE] Total LLM processing completed in 4.44 seconds` | 4.44s |
| 07:44:46.579 | BE | `Interview report already exists for session_id: ee557ec5, report_id: 13049` | — |
| 07:44:46.619 | BE | `[PERFORMANCE] Interview summary completed: DB 0.05 sec, Total 4.57 sec` | 4.57s |
| 07:45:19.633 | BE | `[PERFORMANCE] Analyzer.analyze completed in 37.46 seconds` | 37.46s |
| 07:45:19.728 | BE | `[PERFORMANCE] Analysis result saved in 0.09 seconds` | 0.09s |
| 07:45:19.781 | BE | **ERROR: `psycopg2.errors.NotNullViolation` `user_competencies.competency_episode` null(cooperativeness, session_evaluation_id=14456)** | — |
| 07:45:19.781 | BE | `Error inserting session evaluation` / `Error inserting/updating dialogue evaluation` / `Error occurred during report generation and save` | — |
| 07:45:19.788 | BE | `Unexpected error: 52ae02da-...` 500 반환 | — |
| 07:45:56.384 | WEB | `GET /interview-results/custom/company3_v2/ee557ec5...` 200(결과 화면 표시)| — |

**보고자 2회차 세션 통계**:
- 면접 시작: 07:35:07(request_index=0)
- 면접 종료: 07:44:12(request_index=21, is_finished=True, closing)
- 세션 소요 시간: **9분 5초**
- request_index 총수: **22회**(index 0~21)
- feedback_report/generate: **500 에러**(lat=37.828s)

#### 담당자A 2회차(`3276a82f`)의 전체 API 호출과 레이턴시 추이

| 시각 (UTC) | 소스 | 이벤트 | 레이턴시 |
|---|---|---|---|
| 07:35:05.862 | WEB | `GET /interview/custom/company3_v2/3276a82f...` 200 | 0.015s |
| 07:35:07.787 | WEB | `POST /api/ai-backend/api/interview_response/` 308 → 200（request_index=0） | **0.425s** |
| 07:35:38.770 | WEB | `POST /api/ai-backend/api/interview_response/` 308 → 200（request_index=1） | **40.707s** |
| 07:36:19.516 | BE | `Response time of interview_response 1: 1.24 seconds`(BE 내부 처리 시간) | 1.24s |
| 07:36:59.855 | BE | `request_index=2 applicable_experience/start` | — |
| 07:37:16.035 | BE | `request_index=3 applicable_experience/ing` | — |
| 07:37:32.432 | BE | `request_index=4 applicable_experience/ing` | — |
| 07:37:47.531 | BE | `request_index=5 reason_for_changing/start` | — |
| 07:38:13.818 | BE | `request_index=6 reason_for_changing/ing` | — |
| 07:38:31.469 | BE | `request_index=7 job_selection_priority/start` | — |
| 07:38:56.197 | BE | `request_index=8 social_insurance_status/start` | — |
| 07:39:23.342 | BE | `request_index=9 parttime_daily_hours/start` | — |
| 07:39:47.928 | BE | `request_index=10 parttime_weekly_days/start` | — |
| 07:40:01.514 | BE | `request_index=11 parttime_weekly_days/ing` | — |
| 07:40:11.162 | BE | `request_index=12 parttime_weekly_days/ing` | — |
| 07:40:25.539 | BE | `request_index=13 early_overtime_holiday_work/start` | — |
| 07:40:52.282 | BE | `request_index=14 early_overtime_holiday_work/ing` | — |
| 07:41:13.206 | BE | `request_index=15 holiday_work/start` | — |
| 07:41:31.275 | BE | `request_index=16 holiday_work/ing` | — |
| 07:41:46.758 | BE | `request_index=17 health_condition/start` | — |
| 07:42:04.927 | BE | `request_index=18 health_condition/ing` | — |
| 07:42:17.509 | BE | `request_index=19 family_considerations/start` | — |
| 07:42:30.203 | BE | `request_index=20 alternative_job_consideration/start` | — |
| 07:42:57.194 | BE | `request_index=21 final_confirmation/start` | — |
| 07:43:19.449 | BE | `request_index=22 closing/start, is_finished=True` | — |
| 07:43:47.068 | WEB | `GET /api/interview-sessions/3276a82f...` 200 | 0.051s |
| 07:43:47.186 | WEB | `POST /api/ai-backend/api/feedback_report/generate/` 308 → `POST /api/ai-backend/api/feedback_report/generate` **200** | **36.855s** |
| 07:43:47.225 | WEB | `POST /api/ai-backend/api/interview_summary` 200 | 5.066s |
| 07:43:47.226 | WEB | `POST /api/ai-backend/api/quality-monitor/quality` 200 | 10.861s |
| 07:43:47.225 | WEB | `POST /api/ai-backend-video/api/concatenate_videos/concatenate_videos` 200 | 35.540s |
| 07:43:47.509 | BE | `[PERFORMANCE] Starting feedback report generation for session_id: 3276a82f` | — |
| 07:43:47.580 | BE | `[PERFORMANCE] Session data fetch completed in 0.07 seconds` | 0.07s |
| 07:43:47.692 | BE | `[PERFORMANCE] Transcription extraction completed in 0.17 seconds` | 0.17s |
| 07:43:47.692 | BE | `[PERFORMANCE] Starting LLM processing: 13 sections` | — |
| 07:43:52.231 | BE | `[PERFORMANCE] Total LLM processing completed in 4.54 seconds` | 4.54s |
| 07:43:52.243 | BE | `Interview report already exists for session_id: 3276a82f, report_id: 13048` | — |
| 07:43:52.284 | BE | `[PERFORMANCE] Interview summary completed: DB 0.05 sec, Total 4.76 sec` | 4.76s |
| 07:43:58.078 | BE | `[PERFORMANCE] API Response time of quality analysis: 10.55 seconds` | 10.55s |
| 07:44:23.824 | BE | `[PERFORMANCE] Analyzer.analyze completed in 36.24 seconds` | 36.24s |
| 07:44:23.912 | BE | `[PERFORMANCE] Analysis result saved in 0.09 seconds` | 0.09s |
| 07:44:24.072 | BE | `[PERFORMANCE] API Response time of feedback_report/generate: 36.59 seconds` | 36.59s |
| 07:45:55.750 | WEB | `GET /company-report/3276a82f...` 200(결과 화면 표시)| — |

**담당자A 2회차 세션 통계**:
- 면접 시작: 07:35:07(request_index=0)
- 면접 종료: 07:43:19(request_index=22, is_finished=True, closing)
- 세션 소요 시간: **8분 12초**
- request_index 총수: **23회**(index 0~22)
- feedback_report/generate: **200 성공**(lat=36.855s)

#### 1회차 vs 2회차 레이턴시 비교(request_index=0과 request_index=1)

| | 보고자 1회차 `c58dae8b` | 보고자 2회차 `ee557ec5` | 비율(2회차/1회차) |
|---|---|---|---|
| request_index=0 | 0.30s | 0.30s | 1.0x |
| request_index=1 | 0.86s（web lat）| **25.20s（web lat）** | **29x** |
| BE 처리 시간 request_index=1 | ~0.86s | 1.22s | 1.4x |
| feedback_report/generate | 47.88s (500) | 37.83s (500) | 0.79x |

| | 담당자A 1회차 `6f4339ca` | 담당자A 2회차 `3276a82f` | 비율(2회차/1회차) |
|---|---|---|---|
| request_index=1 | 1.14s（web lat）| **40.71s（web lat）** | **36x** |
| BE 처리 시간 request_index=1 | ~1.14s | 1.24s | 1.1x |
| feedback_report/generate | 39.28s (200) | 36.86s (200) | 0.94x |

**주**: BE 처리 시간(`Response time of interview_response 1`)은 2회차에서도 1.2~1.4초로, 1회차(~1초)와 큰 차이가 없다. web lat과의 차이(보고자: 25.20s - 1.22s = 약 24초, 담당자A: 40.71s - 1.24s = 약 39초)가 Cloud Run 인스턴스 재기동 대기 시간에 해당한다.

#### 담당자A 2회차와 보고자 2회차의 리포트 생성 결과의 구조적 차이

| 비교 항목 | 보고자 2회차(`ee557ec5`) | 담당자A 2회차(`3276a82f`) |
|---|---|---|
| `feedback_report/generate` HTTP 상태 | **500** | **200** |
| `Analyzer.analyze` 시간 | 37.46s | 36.24s |
| LLM 처리 섹션 수 | 13개 섹션 | 13개 섹션 |
| `user_competencies` INSERT | **실패**(`cooperativeness`의 `competency_episode` = null, session_evaluation_id=14456) | 성공 |
| 에러 코드 | `psycopg2.errors.NotNullViolation` | 없음 |
| 실패한 NULL 컬럼 | `competency_episode` for `cooperativeness` | — |
| INSERT 파라미터 상세 | `competency_episode__0='야근 시간...'`(sincerity), `competency_episode__1=None`(cooperativeness) | — |
| 결과 화면 전환 | `07:45:56` `interview-results/custom/company3_v2/ee557ec5`(프론트가 500을 받아 전환하지 않음 or 다른 라우트) | `07:45:55` `company-report/3276a82f`(전환 성공) |
| report_id | 13049(기존)| 13048(기존)|

**차이의 사실**: 보고자의 `ee557ec5` 세션에서 `cooperativeness` 컴피턴시의 `competency_episode`가 null로 판정되어 INSERT에 실패했다. `sincerity`의 `competency_episode`는 존재한다(null 아님). 동일 세션 안에서 2개의 컴피턴시를 일괄 INSERT하는 SQL에서, 1번째 건(sincerity)은 값이 있고 2번째 건(cooperativeness)은 null이다.

---

### 7.12 WS 101 `internal_error` 상세(태스크 C)

#### QA 환경의 WS 인프라(새 사실)

network 로그의 `resource.labels`에서, QA 환경의 WS 항목은 운영과 다른 백엔드 서비스를 경유하는 것이 확인됐다:

| 항목 | 값 |
|---|---|
| `backend_service_name` | **`app2-development-api-websocket-backend`** |
| `forwarding_rule_name` | `app2-development-forwarding-rule` |
| `url_map_name` | `app2-development-url-map` |
| `target_proxy_name` | `app2-development-https-proxy` |
| `project_id` | `app2-development` |

→ QA에는 `app2-development-api-websocket-backend`라는 **전용 WS 백엔드 서비스**가 존재한다. 운영(`app2-entry-prod`)에서는 §5.1대로 WS 전용 백엔드 서비스가 Terraform화되어 있지 않아, 요청이 `web` Cloud Run(Next.js)으로 흘러갔다.

#### WS 4건 전체 요약(갱신판)

| 시각 (UTC) | 세션(추정) | HTTP Status | latency | statusDetails | IP | UA |
|---|---|---|---|---|---|---|
| 07:15:05.505 | 보고자 1회차 `c58dae8b` | **101** | **601.527s** | `internal_error` | 203.0.113.10 | Windows Chrome/148 |
| 07:15:11.311 | 담당자A 1회차 `6f4339ca` | **101** | **472.598s** | `internal_error` | 203.0.113.23 | Windows Chrome/148 |
| 07:35:06.239 | 보고자 2회차 `ee557ec5` | **101** | **580.556s** | `internal_error` | 203.0.113.10 | Windows Chrome/148 |
| 07:35:06.295 | 담당자A 2회차 `3276a82f` | **101** | **525.853s** | `internal_error` | 203.0.113.23 | Windows Chrome/148 |

**WS 절단 타임스탬프 계산(101 기록 시각 = 연결 시작에서 latency초 후)**:

| 세션 | 연결 시작(LB 기록 시각)| 절단 시각(연결 시작 + latency)| 면접 종료(closing BE 기록)| 절단 vs 면접 종료 |
|---|---|---|---|---|
| 보고자 1회차 | 07:15:05 | 07:25:07(601s 후) | 07:24:31(request_index=19)| **절단은 면접 종료 36초 후** |
| 담당자A 1회차 | 07:15:11 | 07:23:04(472s 후) | 07:22:59(report 시작)| **절단은 report 시작 5초 후(면접 종료 직후)** |
| 보고자 2회차 | 07:35:06 | 07:44:46(580s 후)| 07:44:12(request_index=21)| **절단은 면접 종료 34초 후** |
| 담당자A 2회차 | 07:35:06 | 07:43:51(525s 후)| 07:43:19(request_index=22)| **절단은 면접 종료 32초 후** |

#### WS 절단과 `interview_response` 지연의 시계열 상관

2회차 세션(`ee557ec5` / `3276a82f`)의 request_index=1 지연(25~40초)은 WS 연결 절단과는 무관하다. WS는 07:35:06에 101로 수립됐고, 인스턴스 재기동 완료(07:36:10) 후에 정상 레이턴시(1.2s)로 처리됐다. 절단(07:43:51~07:44:46)은 2회차 면접 종료(07:43:19~07:44:12)로부터 30~35초 후이며, 면접 중의 절단은 어느 세션에서도 관측되지 않았다.

---

### 7.13 응답 지연 25~40초의 원인(태스크 D)

#### Cloud Run 인스턴스 재기동의 사실

api 로그에서 다음 셧다운·재기동 시퀀스가 확인됐다:

| 시각 (UTC) | 로그 항목 | 내용 |
|---|---|---|
| 07:35:08 | BE | request_index=0 처리 완료(두 사용자분). 직후에 인스턴스로 오는 신규 요청 없음 |
| 07:35:40.000 | BE | `Got error when getting machine owner: failed to get proto for GMI path: open /etc/googlemachineidentity/live/machine_identity.pb: no such file or directory` |
| 07:35:40.411 | BE | `INFO: Uvicorn running on http://0.0.0.0:8080`(인스턴스 기동 신호)|
| 07:35:44.291 | BE | `INFO: Application shutdown complete.`(×4 병렬 로그)|
| 07:35:44.504 | BE | `goroutine signal.exit exited with error: caught signal: terminated.` |
| 07:35:44.505 | BE | `ktdclient connection closed unexpectedly`(GCP 내부 프로세스)|
| 07:35:44.921 | BE | `Fatal error: caught signal: terminated`(프로세스 종료)|
| 07:35:47.457 | BE | `INFO: Uvicorn running on http://0.0.0.0:8080`(새 인스턴스 기동)|
| 07:35:47.594 | BE | `Got error when getting machine owner`(기동 로그)|
| 07:36:05.358 | BE | `from google.cloud.aiplatform.utils import gcs_utils`(의존 라이브러리 초기화)|
| 07:36:10.177 | BE | `INFO: Waiting for application startup.`(×4 병렬 로그)|
| 07:36:10.178 | BE | `INFO: Application startup complete.`(×4 병렬 로그)|
| 07:36:10.254 | BE | request_index=1(보고자)의 요청 처리 시작 |
| 07:36:11.489 | BE | `Response time of interview_response 1: 1.22 seconds`(처리 완료)|
| 07:36:18.209 | BE | `INFO: Waiting for application startup.`(추가 인스턴스 기동)|
| 07:36:18.210 | BE | `INFO: Application startup complete.`(추가 인스턴스 기동 완료)|
| 07:36:18.268 | BE | request_index=1(담당자A)의 요청 처리 시작 |
| 07:36:19.516 | BE | `Response time of interview_response 1: 1.24 seconds`(처리 완료)|

#### 지연 시간의 내역(사실)

| 사용자 | web lat(종단 간)| BE 내부 처리 시간 | 차이(대기 시간 추산) |
|---|---|---|---|
| 보고자(`ee557ec5`)| 25.20s | 1.22s | **약 24초** |
| 담당자A(`3276a82f`)| 40.71s | 1.24s | **약 39초** |

**대기 시간의 구조**:
- 보고자: request_index=1 송신 07:35:46 → 인스턴스 재기동 완료 07:36:10 → 처리 시작까지 **약 24초 대기**. BE 처리 자체는 1.22s
- 담당자A: request_index=1 송신 07:35:38 → 인스턴스 재기동 완료 07:36:18(2번째 인스턴스) → 처리 시작까지 **약 39초 대기**. BE 처리 자체는 1.24s

#### LLM·DB·GCS의 각 처리 시간

request_index=1의 BE 처리(1.22~1.24s) 내역(PERFORMANCE 로그):

| 하위 처리 | 시간 |
|---|---|
| LLM model init | 0.00s(지연 없음)|
| LLM call（chain=0.03, invoke=0.97s）| 1.00s |
| LLM response（input_tokens=300〜326, output_tokens=43）| — |
| LLM provider | `gemini-2.5-flash-oidc`(Vertex AI Gemini, 도쿄 리전)|
| GCS 저장(dialogue_text_log.json 등)| ~0.1s(LLM 완료 후)|

DB 쿼리(request_index=1): `[PERFORMANCE]` 로그에 DB 단독의 타임스탬프 기록 없음. `user_competencies` 관련 DB 쿼리는 리포트 생성 시에만 실행(feedback_report/generate의 `Analyzer.analyze` 안).

#### 콜드 스타트 사실 확인

- `07:35:44`에 셧다운(`Application shutdown complete.` × 4건)
- `07:35:47`에 Uvicorn 재기동 시작
- `07:36:05`~`07:36:10`에 의존 라이브러리 초기화
- `07:36:10`에 `Application startup complete.`(여러 인스턴스 동시)
- 셧다운부터 기동 완료까지: **약 26초**

#### 1회차(지연 없음) vs 2회차(지연 있음)의 차이

| | 1회차(07:15 시작)| 2회차(07:35 시작)|
|---|---|---|
| request_index=0 송신 시각 | 07:15:06~07:15:07 | 07:35:07~07:35:07 |
| 인스턴스 재기동 | 없음(로그에 없음)| **있음(07:35:44~07:36:10)** |
| request_index=1 송신 시각 | 07:15:50(보고자)| 07:35:38(담당자A) / 07:35:46(보고자) |
| request_index=1 레이턴시(web)| 1.14s / 0.86s | 40.71s / 25.20s |

request_index=0 완료(07:35:08)부터 request_index=1 송신(07:35:38~07:35:46)까지의 사이에 Cloud Run 인스턴스가 셧다운(07:35:44)됐다. 1회차는 request_index=0 완료 후에도 인스턴스가 유지되어 재기동이 발생하지 않았다.

#### 동시 2세션에 의한 리소스 경합의 사실

- 2회차의 두 세션(`ee557ec5` / `3276a82f`)은 07:35:07에 거의 동시(< 0.1초 차)에 request_index=0을 완료
- 07:35:08~07:35:38의 약 30초간, 두 세션에서 오는 요청이 없었고 인스턴스가 셧다운
- 재기동 후, report_index=1이 2개의 인스턴스에서 병행 처리됨(보고자는 07:36:10 기동 인스턴스, 담당자A는 07:36:18 기동 인스턴스)
- LLM 레이트 리밋·429 응답: 로그에 기록 없음(`[PERFORMANCE] LLM response`는 정상 완료)
- CPU/메모리 고부하·동시 실행 제한: 로그에 기록 없음

---

### 7.14 §7.9 미확인 사항 해소

| 미확인 사항 | 해소 상황 | 판명된 사실 |
|---|---|---|
| QA의 WS가 `internal_error`로 장시간 후에 절단되는 원인 | **부분 확인** | 절단 시각 = 연결 시작으로부터 472~601초 후. 4세션 모두 면접 종료(closing의 is_finished=True)로부터 32~36초 후에 절단. 절단 원인(STT 백엔드 측 처리)은 api 로그에 `/ws/speech_recognition` 기록 없음(별도 서비스 `app2-development-api-websocket-backend`가 담당)|
| 2회차 request_index=1의 25~40초 지연 원인 | **확인** | Cloud Run 인스턴스가 07:35:44에 셧다운, 07:36:10~07:36:18에 재기동 완료. 요청은 인스턴스 재기동을 기다리며 큐에 적체. BE 처리 자체는 1.22~1.24초(LLM 포함)|
| 2회차 세션의 finish_type과 request_index | **확인** | 보고자 2회차: request_index=21 / is_finished=True / `closing/start`. 담당자A 2회차: request_index=22 / is_finished=True / `closing/start`. 양쪽 모두 `completed`로 종료 |
| QA의 WS `serverIp: 비어 있음`의 의미 | **확인** | QA의 101은 `backend_service_name: app2-development-api-websocket-backend`를 경유해 연결 수립 성공(`serverIp`가 비어 있어도 101 = upgrade 성공). 운영(504)의 `serverIp: null`과는 다른 의미를 가짐 |

---

## 9. 운영 Cloud Run 재기동의 영향도(QA와 비교)

### 9.1 참조한 로그 소스

- **증상 카테고리**: Cloud Run 인스턴스 재기동에 의한 응답 지연(면접관이 멈춤)
- **수집 카테고리**: `api`(Cloud Run: api-entry-interview-production) + lifecycle 필터

### 9.2 사용한 쿼리

```bash
# A. 최근 7일간의 shutdown/startup 이벤트
gcloud logging read \
  'resource.type="cloud_run_revision" AND resource.labels.service_name="api-entry-interview-production" AND (textPayload=~"Application shutdown complete" OR textPayload=~"Application startup complete" OR textPayload=~"SIGTERM" OR textPayload=~"Uvicorn running")' \
  --project=app2-entry-interview-prod \
  --freshness=7d \
  --format=json \
  --limit=2000 \
  > .claude/logs/manual_prod_run_lifecycle_7d.json

# B. 최근 7일간의 interview_response 레이턴시
gcloud logging read \
  'resource.type="cloud_run_revision" AND resource.labels.service_name="api-entry-interview-production" AND httpRequest.requestUrl=~"interview_response"' \
  --project=app2-entry-interview-prod \
  --freshness=7d \
  --format=json \
  --limit=5000 \
  > .claude/logs/manual_prod_interview_response_7d.json

# C. QA api 서비스 describe
gcloud run services describe api-app2-development \
  --region=asia-northeast1 --project=app2-development \
  --format=json > .claude/logs/manual_qa_api_service_describe.json

# D. shutdown 시간대의 운영 api 로그(대조용, 파일 3개)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod "2026-05-22T00:40:00Z" "2026-05-22T02:50:00Z"
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod "2026-05-22T01:00:00Z" "2026-05-22T01:45:00Z"
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod "2026-05-22T01:30:00Z" "2026-05-22T01:40:00Z"

# E. 5/25 lifecycle 공백 확인
gcloud logging read \
  '...AND timestamp>="2026-05-25T00:00:00Z" AND timestamp<="2026-05-25T10:00:00Z"' \
  --project=app2-entry-interview-prod \
  --format=json --limit=200 \
  > .claude/logs/manual_prod_lifecycle_0525.json  # 결과: [](0건)

# F. 5/25 01:20~01:30 UTC의 BE 처리 로그(slow request 내부 확인)
gcloud logging read \
  '...AND timestamp>="2026-05-25T01:20:00Z" AND timestamp<="2026-05-25T01:30:00Z" AND textPayload=~"Response time|PERFORMANCE|interview_response params|LLM"' \
  --project=app2-entry-interview-prod \
  --format=json --limit=100 \
  > .claude/logs/manual_prod_be_0525_0120.json
```

### 9.3 원본 로그 파일(무가공)

- 캐시 재사용: `manual_api_service_describe.json`(운영 services describe, 기존)
- 신규 수집:
  - `.claude/logs/manual_prod_run_lifecycle_7d.json`(150건, 2026-05-19T17:18 ~ 2026-05-24T23:32 UTC)
  - `.claude/logs/manual_prod_interview_response_7d.json`(5000건, 2026-05-25T01:24 ~ 2026-05-25T09:47 UTC ※5000건 상한)
  - `.claude/logs/manual_qa_api_service_describe.json`(QA api 서비스 describe)
  - `.claude/logs/20260525185220_app2-entry-prod_api.json`(1000건, 2026-05-22T00:47 ~ 2026-05-22T01:01 UTC)
  - `.claude/logs/20260525185306_app2-entry-prod_api.json`(1000건, 2026-05-22T01:00 ~ 2026-05-22T01:02 UTC)
  - `.claude/logs/20260525185441_app2-entry-prod_api.json`(1000건, 2026-05-22T01:30:00 ~ 2026-05-22T01:30:17 UTC ※17초 만에 상한)
  - `.claude/logs/manual_prod_lifecycle_0525.json`(0건 ※빈 배열)
  - `.claude/logs/manual_prod_be_0525_0120.json`(100건, 2026-05-25T01:29 UTC)

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장되어 있다. 아래 §9.4는 관련 항목만 추출·정리한 것이다.

### 9.4 추출 타임라인

**추출 기준**:
- `api-entry-interview-production` Cloud Run의 shutdown / startup / SIGTERM / Uvicorn 이벤트(최근 7일)
- `interview_response` 엔드포인트의 httpRequest 로그(최근 7일, 5000건)
- shutdown 시각 전후 5분의 api 로그(대조용)
- 제외: 정기 헬스 체크, STT DEBUG 로그(양이 많아 통계 파악에 그친다)

**건수**: lifecycle 150건, interview_response 5000건(최근 7일에서 수집 가능한 전체 건수) → 추출은 아래 표

---

#### A. 운영 shutdown/startup 이벤트 목록(최근 7일: 2026-05-19 ~ 2026-05-24 UTC)

| 시각 (UTC) | 이벤트 | 인스턴스 ID (앞 16자리) | revision | 비고 |
|---|---|---|---|---|
| 2026-05-19T17:18:28 | UVICORN_START | `0007b734d955cd75` | 00153-vwz | |
| 2026-05-19T17:18:37 | SIGTERM | `0007b734d9cf9a4a` | 00153-vwz | |
| 2026-05-19T17:18:37 | SHUTDOWN | `0007b734d9cf9a4a` | 00153-vwz | 스케일 인(1인스턴스) |
| 2026-05-19T17:18:55 | STARTUP | `0007b734d955cd75` | 00153-vwz | cold start **27.7s** |
| 2026-05-19T17:20:28 | UVICORN_START | `0007b734d96950f5` | 00153-vwz | |
| 2026-05-19T17:20:36 | SIGTERM | `0007b734d94456b8` | 00153-vwz | |
| 2026-05-19T17:20:36 | SHUTDOWN | `0007b734d94456b8` | 00153-vwz | 스케일 인(1인스턴스) |
| 2026-05-19T17:20:59 | STARTUP | `0007b734d96950f5` | 00153-vwz | cold start **30.6s** |
| 2026-05-22T00:47:33 | UVICORN_START | `0007b734d925a8f6` | 00153-vwz | |
| 2026-05-22T00:48:55 | STARTUP | `0007b734d925a8f6` | 00153-vwz | cold start **81.7s** ★지연 |
| 2026-05-22T00:50:07 | SIGTERM | `0007b734d96950f5` | 00153-vwz | |
| 2026-05-22T00:50:07 | SHUTDOWN | `0007b734d96950f5` | 00153-vwz | 스케일 인(1인스턴스) |
| 2026-05-22T01:00:36 | SIGTERM | `0007b734d925a8f6` | 00153-vwz | |
| 2026-05-22T01:00:36 | SHUTDOWN | `0007b734d925a8f6` | 00153-vwz | 스케일 인(1인스턴스) |
| 2026-05-22T01:00:44 | STARTUP | `0007b734d925a8f6` | 00153-vwz | ※동일 인스턴스가 즉시 재기동 |
| 2026-05-22T01:00:45 | UVICORN_START | `0007b734d9c86723` | 00153-vwz | |
| 2026-05-22T01:03:21 | STARTUP | `0007b734d9c86723` | 00153-vwz | cold start **156.4s** ★지연 |
| 2026-05-22T01:30:11 | UVICORN_START | `0007b734d9fc830d` | 00153-vwz | |
| 2026-05-22T01:32:40 | SIGTERM | `0007b734d9c86723` | 00153-vwz | |
| 2026-05-22T01:32:40 | SHUTDOWN | `0007b734d9c86723` | 00153-vwz | 스케일 인(1인스턴스) |
| 2026-05-22T01:33:41 | STARTUP | `0007b734d9fc830d` | 00153-vwz | cold start **210.2s** ★★최대 지연 |
| 2026-05-22T01:57:36 | UVICORN_START | `0007b734d9161681` | 00153-vwz | |
| 2026-05-22T01:58:06 | STARTUP | `0007b734d9161681` | 00153-vwz | cold start **29.9s** |
| 2026-05-22T02:11:54 | SIGTERM | `0007b734d955cd75` | 00153-vwz | |
| 2026-05-22T02:11:54 | SHUTDOWN | `0007b734d955cd75` | 00153-vwz | 스케일 인(1인스턴스) |
| 2026-05-22T02:15:15 | UVICORN_START | `0007b734d9bee7ab` | 00153-vwz | |
| 2026-05-22T02:15:46 | STARTUP | `0007b734d9bee7ab` | 00153-vwz | cold start **30.5s** |
| 2026-05-22T02:17:19 | SIGTERM | `0007b734d9a8c5b2` | 00153-vwz | |
| 2026-05-22T02:17:20 | SHUTDOWN | `0007b734d9a8c5b2` | 00153-vwz | 스케일 인(1인스턴스) |
| 2026-05-22T02:28:47 | UVICORN_START | `0007b734d94e3851` | 00153-vwz | |
| 2026-05-22T02:29:20 | STARTUP | `0007b734d94e3851` | 00153-vwz | cold start **32.6s** |
| 2026-05-22T02:43:11 | SIGTERM | `0007b734d96184f4` | 00153-vwz | |
| 2026-05-22T02:43:11 | SHUTDOWN | `0007b734d96184f4` | 00153-vwz | 스케일 인(1인스턴스) |
| 2026-05-24T21:18:20 | UVICORN_START | `0007b734d912b933` | 00153-vwz | |
| 2026-05-24T21:18:52 | STARTUP | `0007b734d912b933` | 00153-vwz | cold start **31.3s** |
| 2026-05-24T21:20:24 | SIGTERM | `0007b734d9bee7ab` | 00153-vwz | |
| 2026-05-24T21:20:24 | SHUTDOWN | `0007b734d9bee7ab` | 00153-vwz | 스케일 인(1인스턴스) |
| 2026-05-24T23:08:39 ~ 23:08:44 | UVICORN_START × 5 | 5인스턴스 | **00154-bnj** | 배포 revision 전환 |
| 2026-05-24T23:12:12 | STARTUP | `0007b734d940cf7b` | 00154-bnj | cold start **209.3s** ★지연 |
| 2026-05-24T23:13:19 | STARTUP | `0007b734d958f2b3` | 00154-bnj | cold start **275.1s** ★지연 |
| 2026-05-24T23:13:41 ~ 23:13:46 | SIGTERM + SHUTDOWN × 3 | 3인스턴스 | 00153-vwz | 배포 이전 revision 정지 |
| 2026-05-24T23:13:51 | STARTUP | `0007b734d9ead322` | 00154-bnj | cold start **310.1s** ★지연 |
| 2026-05-24T23:14:39 | STARTUP | `0007b734d94cafb6` | 00154-bnj | cold start **359.2s** ★지연 |
| 2026-05-24T23:15:32 | STARTUP | `0007b734d9036826` | 00154-bnj | cold start **409.8s** ★★최대 |
| 2026-05-24T23:17:53 | SIGTERM + SHUTDOWN | `0007b734d9ead322` | 00154-bnj | 스케일 인 |
| 2026-05-24T23:17:54 | UVICORN_START | `0007b734d96b4a7b` | 00154-bnj | |
| 2026-05-24T23:18:05 | STARTUP | `0007b734d96b4a7b` | 00154-bnj | cold start **11.7s** |
| 2026-05-24T23:25:09 | SIGTERM + SHUTDOWN | `0007b734d912b933` | 00153-vwz | 이전 revision의 마지막 인스턴스 |
| 2026-05-24T23:32:02 | SIGTERM + SHUTDOWN | `0007b734d9036826` | 00154-bnj | 스케일 인 |

**주: 2026-05-25T00:00 ~ 2026-05-25T10:00 UTC의 lifecycle 로그는 0건**(shutdown 이벤트 없음 확인 완료)

---

#### A.1 shutdown 그룹 요약

| 그룹 | 시각 (UTC) | 동시 인스턴스 수 | JST 환산 | 분류 |
|---|---|---|---|---|
| G1 | 2026-05-19T17:18 | 1 | 5/20 02:18 | 스케일 인(심야) |
| G2 | 2026-05-19T17:20 | 1 | 5/20 02:20 | 스케일 인(심야) |
| G3 | 2026-05-22T00:50 | 1 | 5/22 09:50 | 스케일 인(아침), 면접 사용자 있음 |
| G4 | 2026-05-22T01:00 | 1 | 5/22 10:00 | 스케일 인(아침), 면접 사용자 있음 |
| G5 | 2026-05-22T01:32 | 1 | 5/22 10:32 | 스케일 인(아침), STT 밀도 1000건/17s(다수 사용자 면접 중) |
| G6 | 2026-05-22T02:11 | 1 | 5/22 11:11 | 스케일 인 |
| G7 | 2026-05-22T02:17 | 1 | 5/22 11:17 | 스케일 인 |
| G8 | 2026-05-22T02:43 | 1 | 5/22 11:43 | 스케일 인 |
| G9 | 2026-05-24T21:20 | 1 | 5/25 06:20 | 스케일 인(이른 아침) |
| G10 | 2026-05-24T23:13 | 3 | 5/25 08:13 | 배포(revision 00153→00154 전환), 3인스턴스 동시 |
| G11 | 2026-05-24T23:17 | 1 | 5/25 08:17 | 배포 후 정리 |
| G12 | 2026-05-24T23:25 | 1 | 5/25 08:25 | 이전 revision 최종 인스턴스 정지 |
| G13 | 2026-05-24T23:32 | 1 | 5/25 08:32 | 스케일 인 |

**7일간 shutdown 총수: 15인스턴스(그중 배포 기인 5, 스케일 인 기인 10)**

---

#### A.2 콜드 스타트 시간 분포

| 종류 | 건수 | 최소 | 최대 | 비고 |
|---|---|---|---|---|
| 정상(< 60s) | 7건 | 11.7s | 32.6s | 정상적인 `startup-cpu-boost` 유효 시 |
| 지연(60s ~ 300s) | 6건 | 81.7s / 156.4s / 209.3s / 210.2s / 275.1s | — | |
| 극단적 지연(300s+) | 2건 | 310.1s / 409.8s | 409.8s | 5/24 배포 시에만 |

※ 5/22 UTC 00:47 ~ 01:30에 집중적으로 발생한 81.7s / 156.4s / 210.2s 지연(G3~G5 전후)은 정상 cold start 28~32s의 3~8배다. 원인은 별도이며 미조사.

---

#### B. interview_response 레이턴시 분포(운영 5000건: 2026-05-25T01:24 ~ 2026-05-25T09:47 UTC)

**주**: 5000건 상한 때문에 수집할 수 있었던 것은 2026-05-25(JST 10:24~18:47)뿐이다. 2026-05-19~05-24의 레이턴시 데이터는 미수집.

| 지표 | 값 |
|---|---|
| p50 | 1.10s |
| p90 | 3.27s |
| p95 | 3.64s |
| p99 | 63.27s |
| max | 196.59s(HTTP:400) |
| 5초 이상 | 105건(전체의 2.1%) |
| 10초 이상 | 64건(전체의 1.3%) |
| 25초 이상 | 61건(전체의 1.2%) |

**시간대별 집계(5초 이상)**:

| 시간대 (UTC) | JST 환산 | 건수 |
|---|---|---|
| 2026-05-25T01:xx | 10:xx JST | 29건 |
| 2026-05-25T02:xx | 11:xx JST | 42건 |
| 2026-05-25T05:xx | 14:xx JST | 16건 |
| 2026-05-25T06:xx | 15:xx JST | 6건 |
| 2026-05-25T07:xx | 16:xx JST | 6건 |
| 2026-05-25T08:xx | 17:xx JST | 4건 |
| 2026-05-25T09:xx | 18:xx JST | 2건 |

**운영의 slow request와 shutdown의 시각 대조 결과**:
- lifecycle 로그(2026-05-25T00:00~10:00 UTC): `[]`(shutdown 이벤트 0건)
- 5/25 01:xx~02:xx UTC(JST 10:xx~11:xx)의 slow request 71건은 **shutdown 이벤트와 대응하지 않는다**
- 5/25 01:29:50~01:29:59의 BE 처리 로그 확인: 여러 사용자가 동시에 면접 중(`Response time of interview_response N: 0.87s〜3.45s`, LLM 정상 완료)
- → 5/25 slow request의 원인은 shutdown이 아니다(다른 원인)

---

#### C. QA vs 운영 구성 비교

| 설정 항목 | 운영(app2-entry-prod: `api-entry-interview-production`) | QA(app2-dev: `api-app2-development`) |
|---|---|---|
| revision | `00153-vwz`(2026-05-17T22:45 UTC 배포) → `00154-bnj`(2026-05-24T23:08 UTC 배포) | 불명 |
| minScale | **4** | **1** |
| maxScale | 100 | 100 |
| containerConcurrency | **30** | **2** |
| cpu-throttling | false | false |
| startup-cpu-boost | true | true |
| sessionAffinity | false | false |
| timeoutSeconds | 3600 | 3600 |
| CPU | 2000m | 1000m |
| Memory | 4Gi | 2Gi |

**차이로서 중요한 2가지**:

1. **minScale**: 운영 4에 비해 QA 1. 운영은 항상 최소 4개의 인스턴스를 유지한다. 1개의 인스턴스가 shutdown해도 남은 3개의 인스턴스가 계속 가동하므로, Cloud Run의 LB는 가동 중인 인스턴스에만 route한다.

2. **containerConcurrency**: 운영 30에 비해 QA 2. QA에는 1개의 인스턴스에 동시 2요청까지라는 제약이 있어, 인스턴스 수가 적은 상황에서는 컨텐션(요청 경합)이 발생하기 쉽다.

---

#### D. 운영 shutdown 시간대의 interview_response 레이턴시(대조 결과)

**5/22 UTC 00:47~01:02의 interview_response**(G3/G4 shutdown 전후):

| 시각 (UTC) | JST | lat | HTTP | 비고 |
|---|---|---|---|---|
| 2026-05-22T00:58:57 | 09:58:57 | 0.50s | 200 | 정상(shutdown G3는 00:50 완료 후) |
| 2026-05-22T00:59:28 | 10:00:28 | 0.93s | 200 | 정상 |
| 2026-05-22T01:00:10 | 10:01:10 | 0.77s | 200 | 정상 |
| 2026-05-22T01:01:06 | 10:02:06 | 1.09s | 200 | 정상(shutdown G4는 01:00 완료 후) |
| 2026-05-22T01:01:33 | 10:02:33 | 1.00s | 200 | 정상 |

**5/22 UTC 01:30:00~01:30:17의 interview_response**(G5 shutdown 01:32 직전):

| 시각 (UTC) | JST | lat | HTTP | 비고 |
|---|---|---|---|---|
| 2026-05-22T01:30:10 | 10:30:10 | 1.76s | 200 | 정상(01:32:40 shutdown의 2.5분 전) |
| 2026-05-22T01:30:16 | 10:30:16 | 1.56s | 200 | 정상 |

**비고**: 01:30:17 이후는 STT 로그 밀도가 1000건/17초에 달해 로그 수집 상한에 도달. 01:32:40의 G5 shutdown 직후(01:32:41~01:33:41의 startup 완료까지)의 interview_response 레이턴시는 수집하지 못했다.

---

### 9.5 Gantt: 운영 shutdown 시각과 interview_response의 대응

```mermaid
gantt
    title 운영 Cloud Run lifecycle(2026-05-22 UTC 00:47~01:34)
    dateFormat HH:mm:ss
    axisFormat %H:%M

    section 인스턴스 d925a8f6
    UVICORN_START    :milestone, 00:47:33, 0
    Cold start 81.7s :active, 00:47:33, 00:48:55
    STARTUP complete :milestone, 00:48:55, 0
    가동 중           :00:48:55, 01:00:36
    SHUTDOWN (G4)    :crit, 01:00:36, 01:00:37

    section 인스턴스 d96950f5
    가동 중           :00:00:00, 00:50:07
    SHUTDOWN (G3)    :crit, 00:50:07, 00:50:08

    section 인스턴스 d9c86723
    UVICORN_START    :milestone, 01:00:45, 0
    Cold start 156.4s:active, 01:00:45, 01:03:21
    STARTUP complete :milestone, 01:03:21, 0
    가동 중           :01:03:21, 01:32:40
    SHUTDOWN (G5)    :crit, 01:32:40, 01:32:41

    section 인스턴스 d9fc830d
    UVICORN_START    :milestone, 01:30:11, 0
    Cold start 210.2s:active, 01:30:11, 01:33:41
    STARTUP complete :milestone, 01:33:41, 0

    section interview_response
    정상 (0.5~1.1s)  :done, 00:58:57, 01:01:33
    정상 (1.6~1.8s)  :done, 01:30:10, 01:30:17
    미수집 구간        :crit, 01:30:17, 01:33:41
```

---

### 9.6 D. 결론(사실 기반)

#### D.1 운영에서도 QA와 같은 「shutdown에 의한 응답 지연」이 발생하고 있는가

**운영의 shutdown 이벤트 자체는 발생하고 있다**. 최근 7일간(2026-05-19~2026-05-24 UTC)에 15개의 인스턴스가 shutdown했고, 그중 G3~G8(5/22 JST 09:50~11:43)은 운영 면접 사용자가 활동하는 시간대에 발생했다.

**다만 shutdown에 기인한 응답 지연이 실제로 발생한 로그는 수집하지 못했다**:
- G3/G4 전후(01:00 전후 UTC)의 interview_response는 0.5~1.1s(정상)
- G5 직전(01:30:10~01:30:16 UTC)의 interview_response는 1.6~1.8s(정상)
- G5 직후(01:30:17~01:33:41 UTC)의 로그는 STT 로그 밀도가 높아 상한에 도달해 미수집

**5/25 10:xx~18:xx JST(운영 피크 시간대)의 interview_response**:
- 5s 이상: 105건(전체의 2.1%), 그중 25s 이상: 61건
- 다만 lifecycle 로그와 대조한 결과, 이 시간대에 **shutdown 이벤트는 0건**
- → 5/25의 slow request는 shutdown 기인이 아니다(다른 원인)

#### D.2 발생하고 있다면 빈도는 어느 정도인가

shutdown 기인 지연이 운영에서 발생했음을 보여주는 직접적인 로그 증적은 이번 조사에서 수집하지 못했다. G5(5/22 01:32 UTC = JST 10:32)는 「다수의 사용자가 면접 중일 때 1개의 인스턴스가 shutdown했다」는 사실은 있으나, 그 직후의 지연은 기록하지 못했다(로그 밀도 상한 문제).

#### D.3 구성상 운영이 QA보다 리스크를 억제하고 있는가

**운영이 QA보다 리스크를 억제하는 구성이라는 사실**:

| 구성 차이 | QA | 운영 | 영향 |
|---|---|---|---|
| minScale | **1** | **4** | QA는 1개의 인스턴스가 shutdown하면 모든 요청이 적체된다. 운영은 남은 3개의 인스턴스가 route를 이어받는다 |
| containerConcurrency | **2** | **30** | QA는 인스턴스가 1개 줄면 용량이 50% 저하. 운영은 1/4 저하 |
| CPU | 1000m | 2000m | 운영의 콜드 스타트가 빠르다(리소스 양이 많음) |

**운영이 QA보다 리스크가 높은 점**:
- 운영의 콜드 스타트 시간이 불안정하다(28~409s의 편차). 특히 5/22 UTC 00:47~01:30은 81.7s / 156.4s / 210.2s로, QA에서 관측한 26s를 크게 넘는다
- 1개의 인스턴스가 210s 이상 cold start에 걸려 있는 동안, 다른 3개 인스턴스의 containerConcurrency=30을 모두 소진할 만큼 부하가 높은 상황에서는 신규 요청이 queue에 들어갈 가능성이 있다

#### D.4 「운영 사용자 영향」의 유무를 보여주는 구체적인 로그 사실

**확인된 사실**:
- 2026-05-22T00:58:57~01:01:33 UTC(JST 09:58~10:01): G3/G4 shutdown 전후, interview_response가 0.5~1.1s(정상). 이 시간대에 면접 사용자가 있었던 것도 STT 로그로 확인(`"네."` 등의 음성 인식 결과 있음)
- 2026-05-22T01:30:10~01:30:16 UTC(JST 10:30): G5 shutdown의 2.5분 전, interview_response가 1.6~1.8s(정상). STT 로그가 1000건/17s의 밀도(다수 사용자 면접 중)
- G5 shutdown(01:32:40 UTC) ~ startup 완료(01:33:41 UTC)의 **61초간** interview_response 레이턴시는 **수집하지 못했다**(STT 로그 밀도가 높아 상한에 도달했기 때문)

**확인하지 못한 사실**:
- G5 shutdown(01:32:40~01:33:41 UTC) 직후의 interview_response 레이턴시
- G6~G8 shutdown(02:11~02:43 UTC) 시간대의 interview_response 레이턴시
- 운영의 콜드 스타트가 210s 걸린 경우, 그 사이에 다른 인스턴스가 포화됐는지 여부

---

## 10. 운영 interview_response slow request의 원인 분석(5/25)

### 10.1 참조한 로그 소스

- **증상 카테고리**: 서버 내부 지연(면접 중 VH가 응답하지 않음·지연)
- **수집 카테고리**: `api`(Cloud Run `api-entry-interview-production`)
- **대상**: 기존 httpRequest 로그(`manual_prod_interview_response_7d.json`, 5/25 01:24~09:47 UTC, 5000건) + 신규 BE 내부 로그 파일 2개

### 10.2 사용한 쿼리

```bash
# BE 내부 로그 수집(1회차): PERFORMANCE / LLM / error / Response time / interview_response params
/Users/dev2/work/app1-frontend-5/.claude/skills/log-collection/scripts/fetch_logs.sh \
  api app2-entry-prod \
  "2026-05-25T01:24:00+00:00" "2026-05-25T01:25:32+00:00" \
  'textPayload=~"Response time|PERFORMANCE|interview_response params|LLM|error|Error|timeout|Timeout"'
# → .claude/logs/20260526100147_app2-entry-prod_api.json

# BE 내부 로그 수집(2회차): slow session 특정(user_id=6b1d7d5f) 및 LLM call 추출
/Users/dev2/work/app1-frontend-5/.claude/skills/log-collection/scripts/fetch_logs.sh \
  api app2-entry-prod \
  "2026-05-25T01:25:30+00:00" "2026-05-25T01:27:00+00:00" \
  'textPayload=~"6b1d7d5f|LLM call|LLM response.*invoke|Response time of interview_response"'
# → .claude/logs/20260526100258_app2-entry-prod_api.json
```

### 10.3 원본 로그 파일(무가공)

- [캐시 재사용: ✓] `.claude/logs/manual_prod_interview_response_7d.json`(5000건) — httpRequest 로그, 5/25 01:24~09:47 UTC
- [신규 수집: ✓] `.claude/logs/20260526100147_app2-entry-prod_api.json`(1000건) — BE 내부 로그, 5/25 01:24~01:25:32 UTC
- [신규 수집: ✓] `.claude/logs/20260526100258_app2-entry-prod_api.json`(144건) — BE 내부 로그, 5/25 01:25:30~01:27:00 UTC

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장되어 있다. 아래 §10.4는 관련 항목만 추출·정리한 것이다. 다른 관점으로 재추출할 때는 원본 로그를 다시 참조할 것(재수집은 불필요).

### 10.4 추출 타임라인(본 인시던트 관련 항목만)

**추출 기준**:
- httpRequest 로그: latency ≥ 5.0s 항목(전체 5000건 중 105건)
- BE 내부 로그: `[PERFORMANCE] LLM call` + `Response time of interview_response` + `Skip stale session save`
- 시각 범위: 5/25 01:24~09:47 UTC(JST 10:24~18:47)
- 제외: 헬스 체크, STT "Audio Timeout Error"(Google Speech code 11), latency < 5s의 정상 요청

**건수**: httpRequest 원본 로그 5000건 → slow5+ 105건 / slow25+ 61건 / BE 내부 로그 1144건 → PERFORMANCE/Response time 등 관련 약 30건 추출

#### slow25+ 전체(httpRequest 로그)

| 시각 (UTC) | 소스 | 이벤트 | 인스턴스 | 비고 |
|---|---|---|---|---|
| 01:24:46.848 | BE | `interview_response lat=68.959s HTTP200 sz=450` | 0007b734d94cafb6 | LLM invoke=68.88s 확인 완료(§10.4.1) |
| 01:25:21.488 | BE | `interview_response lat=185.252s HTTP400 sz=303` | 0007b734d94cafb6 | HTTP400·sz=303 고정 패턴(§10.4.2) |
| 01:25:29.428 | BE | `interview_response lat=185.388s HTTP400 sz=303` | 0007b734d96b4a7b | 위와 같음 |
| 01:25:40.687 | BE | `[PERFORMANCE] LLM call: chain=0.01 sec, invoke=116.67 sec, prompt_key=self_pr_ing` | 0007b734d958f2b3 | BE 내부 로그 직접 확인 |
| 01:25:40.703 | BE | `Response time of interview_response 5: 116.74 seconds` | 0007b734d958f2b3 | 위의 LLM 지연에 대응 |
| 01:25:40.716 | BE | `Skip stale session save: session_id=25bd29e6 user_id=6b1d7d5f request_index=5 < existing=7` | 0007b734d958f2b3 | idx=5가 idx=7보다 늦게 완료 |
| 01:25:55.801 | BE | `[PERFORMANCE] LLM call: chain=0.01 sec, invoke=68.88 sec, prompt_key=self_pr_ing` | 0007b734d94cafb6 | BE 내부 로그 직접 확인 |
| 01:25:55.803 | BE | `Response time of interview_response 6: 68.95 seconds` | 0007b734d94cafb6 | 01:24:46.848의 httpRequest와 일치 |
| 01:27:25.013 | BE | `interview_response lat=126.113s HTTP200 sz=644` | 0007b734d958f2b3 | — |
| 01:30:12.098 | BE | `interview_response lat=45.000s HTTP200 sz=492` | 0007b734d94cafb6 | — |
| 01:31:10.339 | BE | `interview_response lat=159.374s HTTP200 sz=402` | 0007b734d96b4a7b | — |
| 01:32:27.910 | BE | `interview_response lat=107.476s HTTP200 sz=449` | 0007b734d940cf7b | — |
| 01:32:51.741 | BE | `interview_response lat=191.104s HTTP400 sz=303` | 0007b734d958f2b3 | HTTP400 패턴 |
| 01:33:25.083 | BE | `interview_response lat=49.682s HTTP200 sz=537` | 0007b734d96b4a7b | — |
| 01:35:41.590 | BE | `interview_response lat=196.547s HTTP200 sz=545` | 0007b734d958f2b3 | 최댓값 부근 |
| 01:37:52.103 | BE | `interview_response lat=196.588s HTTP400 sz=303` | 0007b734d940cf7b | HTTP400 최댓값 |
| 01:38:18.886 | BE | `interview_response lat=178.968s HTTP200 sz=574` | 0007b734d958f2b3 | — |
| 01:38:25.799 | BE | `interview_response lat=94.752s HTTP200 sz=433` | 0007b734d96b4a7b | — |
| 01:39:38.558 | BE | `interview_response lat=54.100s HTTP200 sz=545` | 0007b734d94cafb6 | — |
| 01:49:10.878 | BE | `interview_response lat=192.561s HTTP400 sz=303` | 0007b734d94cafb6 | HTTP400 패턴 |
| 01:51:13.249 | BE | `interview_response lat=49.113s HTTP200 sz=445` | 0007b734d96b4a7b | — |
| 01:51:32.031 | BE | `interview_response lat=181.768s HTTP400 sz=303` | 0007b734d94cafb6 | HTTP400 패턴 |
| 01:51:35.807 | BE | `interview_response lat=147.403s HTTP200 sz=515` | 0007b734d96b4a7b | — |
| 01:51:47.463 | BE | `interview_response lat=107.531s HTTP200 sz=483` | 0007b734d958f2b3 | — |
| 01:52:46.862 | BE | `interview_response lat=39.877s HTTP200 sz=493` | 0007b734d940cf7b | — |
| 01:54:47.420 | BE | `interview_response lat=179.994s HTTP400 sz=303` | 0007b734d94cafb6 | HTTP400 패턴 |
| 01:57:35.987 | BE | `interview_response lat=33.714s HTTP200 sz=463` | 0007b734d958f2b3 | — |
| 01:58:04.452 | BE | `interview_response lat=102.986s HTTP200 sz=497` | 0007b734d940cf7b | — |
| 01:58:42.514 | BE | `interview_response lat=179.807s HTTP400 sz=303` | 0007b734d96b4a7b | HTTP400 패턴 |
| 01:59:05.700 | BE | `interview_response lat=120.623s HTTP200 sz=501` | 0007b734d940cf7b | — |
| 01:59:47.795 | BE | `interview_response lat=68.881s HTTP200 sz=567` | 0007b734d940cf7b | — |
| 02:00:16.861 | BE | `interview_response lat=38.629s HTTP200 sz=517` | 0007b734d96b4a7b | — |
| 02:01:04.174 | BE | `interview_response lat=68.381s HTTP200 sz=475` | 0007b734d940cf7b | — |
| 02:03:30.604 | BE | `interview_response lat=185.236s HTTP400 sz=303` | 0007b734d96b4a7b | HTTP400 패턴 |
| 02:08:01.879 | BE | `interview_response lat=187.350s HTTP400 sz=303` | 0007b734d94cafb6 | HTTP400 패턴 |
| 02:08:34.183 | BE | `interview_response lat=63.272s HTTP200 sz=471` | 0007b734d940cf7b | — |
| 02:09:09.464 | BE | `interview_response lat=178.612s HTTP400 sz=303` | 0007b734d940cf7b | HTTP400 패턴 |
| 02:09:21.862 | BE | `interview_response lat=125.622s HTTP200 sz=498` | 0007b734d958f2b3 | — |
| 02:09:34.051 | BE | `interview_response lat=83.604s HTTP200 sz=525` | 0007b734d958f2b3 | — |
| 02:09:40.075 | BE | `interview_response lat=42.256s HTTP200 sz=561` | 0007b734d94cafb6 | — |
| 02:12:21.700 | BE | `interview_response lat=112.271s HTTP200 sz=648` | 0007b734d940cf7b | — |
| 02:13:14.286 | BE | `interview_response lat=87.848s HTTP200 sz=434` | 0007b734d958f2b3 | — |
| 02:14:38.761 | BE | `interview_response lat=183.976s HTTP400 sz=303` | 0007b734d958f2b3 | HTTP400 패턴 |
| 02:15:54.487 | BE | `interview_response lat=165.275s HTTP200 sz=501` | 0007b734d96b4a7b | — |
| 02:16:03.879 | BE | `interview_response lat=86.995s HTTP200 sz=482` | 0007b734d958f2b3 | — |
| 02:16:06.105 | BE | `interview_response lat=183.182s HTTP400 sz=303` | 0007b734d940cf7b | HTTP400 패턴 |
| 02:18:11.202 | BE | `interview_response lat=104.674s HTTP200 sz=482` | 0007b734d94cafb6 | — |
| 02:20:30.743 | BE | `interview_response lat=182.347s HTTP400 sz=303` | 0007b734d940cf7b | HTTP400 패턴 |
| 02:22:47.498 | BE | `interview_response lat=150.540s HTTP200 sz=500` | 0007b734d958f2b3 | — |
| 02:24:11.511 | BE | `interview_response lat=194.575s HTTP400 sz=303` | 0007b734d940cf7b | HTTP400 패턴 |
| 02:25:48.147 | BE | `interview_response lat=186.121s HTTP400 sz=303` | 0007b734d940cf7b | HTTP400 패턴 |
| 02:31:58.963 | BE | `interview_response lat=41.238s HTTP200 sz=477` | 0007b734d96b4a7b | — |
| 02:32:09.963 | BE | `interview_response lat=182.942s HTTP400 sz=303` | 0007b734d940cf7b | HTTP400 패턴 |
| 02:34:44.356 | BE | `interview_response lat=183.178s HTTP400 sz=303` | 0007b734d94cafb6 | HTTP400 패턴 |
| 02:34:57.711 | BE | `interview_response lat=164.841s HTTP200 sz=470` | 0007b734d958f2b3 | — |
| 02:36:26.654 | BE | `interview_response lat=48.008s HTTP200 sz=448` | 0007b734d96b4a7b | — |
| 02:46:57.150 | BE | `interview_response lat=123.523s HTTP200 sz=558` | 0007b734d940cf7b | — |
| 02:51:35.030 | BE | `interview_response lat=125.488s HTTP200 sz=612` | 0007b734d940cf7b | — |
| 02:54:14.750 | BE | `interview_response lat=191.398s HTTP400 sz=303` | 0007b734d94cafb6 | HTTP400 패턴 |
| 02:57:33.214 | BE | `interview_response lat=127.805s HTTP200 sz=585` | 0007b734d958f2b3 | — |
| 05:41:39.765 | BE | `interview_response lat=33.644s HTTP200 sz=475` | 0007b734d958f2b3 | — |
| 05:54:24.195 | BE | `interview_response lat=176.394s HTTP400 sz=303` | 0007b734d94cafb6 | HTTP400 패턴 |
| 06:12:21.869 | BE | `interview_response lat=108.114s HTTP200 sz=555` | 0007b734d958f2b3 | — |
| 06:19:24.991 | BE | `interview_response lat=171.298s HTTP400 sz=303` | 0007b734d958f2b3 | HTTP400 패턴 |
| 09:26:51.712 | BE | `interview_response lat=173.920s HTTP400 sz=303` | 0007b734d94cafb6 | HTTP400 패턴 |
| 09:33:44.551 | BE | `interview_response lat=111.886s HTTP200 sz=543` | 0007b734d958f2b3 | — |

#### 10.4.1 BE 내부 로그 직접 확인(LLM invoke 스파이크)

2026-05-25T01:24~01:27 UTC의 BE 내부 로그에서 추출한 관련 항목(정상·지연 대비):

| 시각 (UTC) | 소스 | 이벤트 |
|---|---|---|
| 01:24:46.854 | BE | `interview_response params: user_id=6b1d7d5f, request_index=6, post_section=self_pr, post_sub_status=self_pr_ing` |
| 01:24:46.869 | BE | `[PERFORMANCE] LLM call 시작(추정): prompt_key=self_pr_ing` ← 01:25:55.801의 invoke=68.88s 기점 |
| 01:25:31.425 | BE | `[PERFORMANCE] LLM call: chain=0.00 sec, invoke=0.67 sec, prompt_key=request_silence`(정상) |
| 01:25:31.428 | BE | `Response time of interview_response 26: 0.71 seconds`(정상) |
| 01:25:40.687 | BE | `[PERFORMANCE] LLM call: chain=0.01 sec, invoke=116.67 sec, prompt_key=self_pr_ing` **← 스파이크 확인** |
| 01:25:40.703 | BE | `Response time of interview_response 5: 116.74 seconds` |
| 01:25:40.716 | BE | `Skip stale session save: session_id=25bd29e6 user_id=6b1d7d5f request_index=5 < existing=7` |
| 01:25:46.415 | BE | `[PERFORMANCE] LLM call: chain=0.01 sec, invoke=1.05 sec, prompt_key=self_pr_ing`(정상) |
| 01:25:55.801 | BE | `[PERFORMANCE] LLM call: chain=0.01 sec, invoke=68.88 sec, prompt_key=self_pr_ing` **← 스파이크 확인** |
| 01:25:55.803 | BE | `Response time of interview_response 6: 68.95 seconds` |

**대조 확인**:
- `01:24:46.848Z lat=68.959s (HTTP200)`의 httpRequest는 01:24:46.847 수신 + BE 응답 68.95s = 완료 01:25:55.807Z → BE 내부 로그 `01:25:55.803Z`와 일치(오차 4ms)

#### 10.4.2 HTTP400 / responseSize=303 패턴

| 항목 | 값 |
|---|---|
| 건수 | 22건(slow25+ 61건 중) |
| latency 범위 | 171.3s~196.6s(중앙값 184.0s) |
| responseSize | 전 건 303 bytes(고정) |
| 인스턴스 분포 | 4개 인스턴스 전체에 분산 |
| HTTP200 slow와의 차이 | 200은 25s~197s의 넓은 분포, 400은 171s 이상에 집중 |

HTTP400 + sz=303의 22건은 모두 latency ≥ 171s. BE의 LLM 호출이 일정 시간 후에 에러를 반환해 400을 응답한 것으로 보인다(추정이 아니라 로그상의 사실만 기재).

### 10.5 통계 요약

#### slow5+ 시간대 분포(httpRequest 로그, 5/25)

| 시간대 (UTC) | JST 환산 | slow5+ 건수 | slow25+ 건수 |
|---|---|---|---|
| 01:xx UTC | 10:xx JST | 29건 | 26건 |
| 02:xx UTC | 11:xx JST | 42건 | 29건 |
| 05:xx UTC | 14:xx JST | 16건 | 2건 |
| 06:xx UTC | 15:xx JST | 6건 | 2건 |
| 07:xx UTC | 16:xx JST | 6건 | 0건 |
| 08:xx UTC | 17:xx JST | 4건 | 0건 |
| 09:xx UTC | 18:xx JST | 2건 | 2건 |
| **합계** | | **105건** | **61건** |

slow25+ 중 55건(90%)이 JST 10:xx~11:xx(01:xx~02:xx UTC)에 집중.

#### 인스턴스별 slow25+ 분포

| 인스턴스 ID | 총 요청 수 | slow25+ 건수 | 비율 |
|---|---|---|---|
| 0007b734d940cf7b | 1,239 | 17 | 1.4% |
| 0007b734d94cafb6 | 1,240 | 14 | 1.1% |
| 0007b734d958f2b3 | 1,259 | 18 | 1.4% |
| 0007b734d96b4a7b | 1,262 | 12 | 1.0% |
| **합계** | **5,000** | **61** | **1.2%** |

4개 인스턴스 간 차이 없음(1.0~1.4%).

#### LLM invoke 시간 대비

| 종류 | 값 |
|---|---|
| 정상 시 invoke | 0.53~1.70s(동일한 01:25 UTC 구간 내 관측) |
| 스파이크 사례 1 | invoke=68.88s, prompt_key=self_pr_ing(01:25:55 UTC) |
| 스파이크 사례 2 | invoke=116.67s, prompt_key=self_pr_ing(01:25:40 UTC) |
| httpRequest latency와 BE invoke의 대응 | 68.959s(LB 계측) vs 68.95s(BE PERFORMANCE 로그) → 차이 9ms |

#### 8개 가설의 검증 결과

| 가설 | 검증 결과 | 근거 |
|---|---|---|
| 1. LLM 호출 지연(Vertex AI Gemini) | **확인** | BE 내부 로그에서 invoke=68.88s / 116.67s를 직접 관측 |
| 2. DB 지연 | 증거 없음 | PERFORMANCE 로그에 DB 레이턴시 기록 없음 |
| 3. CPU 컨텐션·동시 접속 초과 | **부정** | 4개 인스턴스 합계 containerConcurrency=120에 비해, 관측 피크 시에도 동시 실행에 여유 있음 |
| 4. 엔드포인트·기업 코드 편중 | 판정 불가 | httpRequest 로그에 session_id/company_code 없음; prompt_key=self_pr_ing 2건만 확인 |
| 5. 콜드 스타트 인접 | **부정** | lifecycle 로그에서 5/25 shutdown 이벤트 0건 확인 완료(§9.3) |
| 6. LLM 프로바이더 장애(Vertex AI) | **확인** | 특정 LLM 호출만 스파이크; 정상 호출은 같은 시각에 병행 |
| 7. request_index 편중 | 판정 불가 | httpRequest 로그에 request_index 없음; BE 로그에서는 idx=5(116s)·idx=6(68s)만 확인 |
| 8. 인스턴스 ID 편중 | **부정** | 4개 인스턴스의 slow25+ 분포 1.0~1.4%(균등) |

### 10.6 Gantt 도표(01:24~01:26 UTC 발췌)

```mermaid
gantt
  title interview_response slow vs. normal(2026-05-25 01:24~01:26 UTC)
  dateFormat HH:mm:ss
  axisFormat %H:%M:%S

  section inst-d94cafb6
  req idx=6 (LLM invoke 68.88s → 68.95s total)  : active, 01:24:47, 69s
  req idx=? HTTP400 (185s)                        : crit,   01:22:36, 185s

  section inst-d958f2b3
  req idx=5 (LLM invoke 116.67s → 116.74s total) : active, 01:23:44, 117s
  req idx=26 (normal 0.71s)                       : done,   01:25:31, 1s
  req idx=? (normal 1.05s)                        : done,   01:25:45, 1s
```

**읽는 법**: `active`(파랑) = slow 요청, `done`(초록) = 정상 요청, `crit`(빨강) = HTTP400 에러. slow 요청이 수 분에 걸쳐 있는 동안, 동일 인스턴스에서 정상 요청이 병행되고 있다(CPU 포화가 아니라 LLM 응답 대기라는 사실을 보여 준다).

---

## 11. 최종 결론과 정리(2026-05-26 시점)

이번 조사에서는 4개의 사건이 뒤얽혀 있었다. 각각의 진짜 원인·상태·대처를 아래에 정리한다.

### 11.1 4개 사건의 정리

| # | 사건 | 관측 시기 | 진짜 원인 | 상태 | 관련 PR / 커밋 |
|---|---|---|---|---|---|
| ① | **5/18 운영 STT WS 504**(사용자 문의가 시작점) | 2026-05-18 10:37-10:46 JST | **프론트 코드의 일시적 버그**: PR #3941(`app.` → `api.` 치환)이 `release/20260518`에 섞여 들어가 운영에 배포 → app2-gcp-infra 측이 `api.*` host_rule에 미대응이라 LB가 default = web Cloud Run으로 흘려 504 | **5/18 당일에 revert 배포로 해소 완료**(약 4시간) | app1-frontend PR #4013 / #4015 (revert), bug doc `20260518-websocket-speech-recognition-timeout.md` |
| ② | QA 응답 지연 20-40초 | 2026-05-22 16:35 JST | Cloud Run 인스턴스 강제 재기동 중의 큐 적체(QA는 `minScale=1`이라 유일한 인스턴스가 내려가면 모든 요청이 적체) | 운영에서는 `minScale=4`라 구조적으로 발생하기 어려움 | — |
| ③ | QA 피드백 리포트 500 에러 | 2026-05-22 16:25 JST 이후 | `app/utils/analyzed_data_postprocessor/main.py:660`의 `entry.get(key, '')` 버그. LLM이 `null`을 반환한 경우 Python의 `dict.get` 사양 때문에 None이 DB에 전달되어 NOT NULL 제약 위반 | **app1-ai-backend PR #1675 머지 완료 (release/20260525)** | 커밋 `c04827e4` |
| ④ | **운영 `interview_response` slow 2.1%** | 2026-05-25 확인, 상시 관측 | **Vertex AI Gemini (gemini-2.5-flash-oidc)의 응답 지연** + 백엔드 측 타임아웃/재시도 미설정 | **대처 미완료, 사용자 영향 지속 중** | — |

### 11.2 사용자 인식의 정정 사항

조사 초기에 아래의 오인이 있었다. 최종 결론으로 정정한다:

| 당초의 인식 / 가설 | 최종 사실 |
|---|---|
| app2-gcp-infra에 `app.*` host_rule이 없음(Agent 2의 오류)| **PR #666 (2026-05-11)에서 구현 완료**. Agent 2는 로컬이 17 PR 뒤처진 상태를 보고 있었다 |
| 「9할 OK / 1할 NG」의 1할은 오래된 브라우저 캐시(PR #3941 당시의 `app.` → `api.` 치환 JS 번들)가 남은 사용자 | **캐시 기인은 극히 적음**. Service Worker 없음, Next.js 해시 포함 정적 청크, HTML은 `force-no-store`. 운영 LB 로그 집계(5/18)에서도 `api.*` 대상은 5건뿐. **현재의 「1할」의 정체는 LLM 지연(사건④)일 가능성이 높다** |
| yaml v3 (`gemini-3-flash-preview-genai-oidc`)와 운영 실행 로그(`gemini-2.5-flash-oidc`)의 불일치 | **불일치가 아니라 v3 yaml은 운영에서 미사용**. app2-entry-prod의 운영 잡은 `interviewUrl: /v2/interview/trial?stt=1` 계열(12건)을 사용하고, `src/app/v2/interview/trial/[sessionId]/page.tsx:36`에서 `promptVersion="v2"`를 하드코딩해 전송 → backend는 `interviews/{scene}/config.v2.yaml`을 로드 → v2 yaml은 모든 섹션에서 `model_name: gemini-2.5-flash-oidc` 지정 → 로그의 `model=gemini-2.5-flash-oidc`는 그대로임. 운영 잡에서 `/v3/interview/...`를 쓰는 건수는 0. DB 덮어쓰기 경로(`JobInterviewConfig.llm_model_version_id` → `LlmModelVersionMaster.prompt_version`을 `interview_config_resolver._extract_model_name`으로 적용)는 실재하지만, 이번 사건에서는 v2 yaml의 지정값이 그대로 사용되어 덮어쓰기 유무는 결과에 영향이 없다 |
| QA에서 관측한 「면접관이 멈춤」은 LLM 지연(사건②와 ④를 혼동)| **QA는 구성 의존(Cloud Run 재기동), 운영 slow는 LLM 지연**. 표면상 비슷하지만 **원인 경로는 완전히 별개** |
| PR #1660 (app1-ai-backend, STT v1 streaming rotation)은 WS 504를 해소한다 | **해소하지 않는다**. 이 PR은 연결 후의 Google STT 5분 상한에 대한 대책. WS Upgrade 자체가 수립되지 않는 사건(①)과는 무관 |

### 11.3 현재 대처해야 할 과제: 사건④의 방어책

사건①~③은 해소 완료 or 구조적으로 발생하기 어렵다. **사건④(운영 slow 2.1%)만이 상시적으로 사용자 영향을 내고 있다**.

#### 운영 영향의 규모(5/25 당일 샘플 5000건)

| 레이턴시 | 건수 | 비율 |
|---|---|---|
| p50 | 1.10s | — |
| p90 | 3.27s | — |
| p99 | **63.27s** | 1% |
| max | **196.59s** | — |
| **5s 이상** | **105건** | **2.1%** |
| **25s 이상** | **61건** | **1.22%** |
| **HTTP400 + sz=303 패턴 (latency 171-197s)** | **22건** | 0.44% |

시간대 집중: 전체 61건 중 55건(90%)이 JST 10:00~11:59(면접 피크 시간대).

#### 방어 계층의 현황 — 프론트·백엔드 모두 무방비

| 관점 | 프론트 | 백엔드 |
|---|---|---|
| HTTP 타임아웃 | 미설정(axios / native fetch / Next.js Route Handler 모두 무제한)| 미설정(LLM SDK / `asyncio.wait_for` 없음)|
| 재시도 | 3회 / 1초 고정(타임아웃 발화 경로가 없어 실질적으로 작동하지 않음)| 0회(`tenacity` / `langchain.retry` 사용 0건)|
| 지연 시 UI 알림 | 없음(116초간 VH 완전 정지)| — |
| 에러 시 폴백 | 없음 | 없음(`raise RuntimeError("Failed to invoke LLM chain")`뿐)|
| Abort 메커니즘 | 없음 | 없음 |
| Cloud Run timeoutSeconds | — | **3600초(1시간)** |

사내에는 대비되는 패턴이 이미 존재한다: `app/services/summary_service.py:273-356`(app0_live용)에서 `LLM_TIMEOUT_SECONDS=300` + `LLM_MAX_RETRIES=2`를 `asyncio.wait_for`로 구현 완료. **면접 본류 쪽만 무방비**.

#### 개선책의 우선순위

| # | 내용 | 해당 부분 | 비용 | 효과 |
|---|---|---|---|---|
| 1 | **`gemini_genai_oidc_model.py` / `gemini_oidc_model.py`의 `llm_kwargs`에 `timeout=` `max_retries=`를 추가** | `app/services/llm_models/gemini_genai_oidc_model.py:142-191` / `gemini_oidc_model.py:156-188` | ★(5줄 추가) | ★★★★★(116s가 ~30s에서 끊긴다) |
| 2 | `response_runtime.py:243` / `virtual_human_service/main.py:1054`의 `llm_chain.invoke`를 `summary_service.py`의 `asyncio.wait_for` 패턴으로 이식 | 해당 2곳 | ★★ | ★★★★(보험, 고정 문구 폴백 가능) |
| 3 | `with_structured_output`의 `parsed=None`을 감지해 고정 문구로 교체(HTTP400 sz=303 회피) | `interview_context.py:200-213` / `aspects_manager/main.py:451,513,518,535` | ★★ | ★★★ |
| 4 | middleware의 `except ValueError → 400`에서 LLM 유래 `ValueError`를 500 계열로 분리 | `app/main.py:175-200` | ★ | ★★ |
| 5 | 프론트 axios에 `AbortController` + 30초 정도의 경고 타이머 | `src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:26-194` 외 | ★★ | ★★★ |
| 6 | `VH_PROCESSING` 중의 「생각 중」 UI 표시 | `interview-screen-mobile.tsx` 외 | ★★ | ★★★ |

**최우선은 #1**(5줄 추가로 대부분의 slow를 막을 수 있다).

### 11.4 추가 확인이 필요한 사항

- **HTTP400 sz=303 패턴 22건의 진짜 원인 확정**: 가설은 「LLM 빈 응답 → `aspects_manager`의 `ValueError` → middleware의 400 변환」이지만, 원본 스택 트레이스로 뒷받침하는 작업은 미완료
- **「9할 OK / 1할 NG」의 근거 데이터 확보**: 사용자 인식의 출처(Slack 알림 건수 추이 / CS 티켓 / QA 데이터)가 미확정

> 「yaml v3와 운영 실행 계열의 불일치」는 2026-05-27에 확인 완료(§11.2의 해당 행 참조). app2-entry-prod는 `/v2/interview/trial?stt=1` 라우트를 경유해 `promptVersion="v2"`를 전송하고, backend는 `config.v2.yaml`을 읽어 들이며, v2 yaml이 지정하는 `model_name: gemini-2.5-flash-oidc`가 그대로 로그에 출력되는 것이 실태다. 운영 잡에서 v3 라우트(`/v3/interview/...`)를 쓰는 건수는 0이므로, v3 yaml의 `gemini-3-flash-preview-genai-oidc` / `max_tokens=2000`은 운영 가동 경로에 올라 있지 않다. 또한 또 다른 문제인 DB 경유 모델명 강제 덮어쓰기에 기인한 `gemini-2.5-flash-oidc`와 `gemini-2.5-flash-genai-oidc`의 호출 방식 불일치(구 ChatVertexAI 경로에서 `max_tokens=65535`가 기본값이 되는 현상)는 담당자F가 PR #1696(`fix/interview-response-llm-timeout-retry` 브랜치 대상 추가 수정)에서 대응 완료.

### 11.5 관련 리소스 목록

#### 기존 bug doc

- `/Users/dev2/work/app1-frontend-5/docs/work/bug/2026/20260518-websocket-speech-recognition-timeout.md`(425줄, 5/18 당일의 사건① 기록)
- 본 파일(사건①~④의 통합 기록, §1~§11)

#### 원본 로그(재수집 불필요)

`.claude/logs/` 아래에 저장 완료:
- 운영 LB / api / web 로그: `20260521184757_app2-entry-prod_*.json` 총 5개 파일
- 운영 Cloud Run lifecycle / interview_response 7일분: `manual_prod_*.json`
- QA api / web / network 로그: `20260521190*_app2-dev_*.json` 총 27개 파일
- 운영 5/25 BE 내부 PERFORMANCE 로그: `20260526100*_app2-entry-prod_api.json` 총 2개 파일

#### 관련 PR

- app1-frontend PR #3941 (api. 전환, 원인) / #4013 / #4015 (revert)
- app2-gcp-infra PR #666 (`app.*` host_rule + WS routing 추가, 2026-05-11 머지)
- app1-gcp-infra PR #401 (service1 취업/Service2의 host_rules 수정, 2026-05-21 머지, 참고 정보)
- app1-ai-backend PR #1660 (STT v1 streaming rotation, 본 건과는 무관, 참고)
- **app1-ai-backend PR #1675**(사건③의 수정, `postprocess_competency`의 None 핸들링, 머지 완료)

#### 코드 조사 완료 파일(읽기만 수행, 수정은 미실시)

- `app1-ai-backend/app/services/llm_models/gemini_genai_oidc_model.py:142-191`
- `app1-ai-backend/app/services/llm_models/gemini_oidc_model.py:156-188`
- `app1-ai-backend/app/api/v1/interview_response.py`
- `app1-ai-backend/app/services/virtual_human_service/main.py:442,455,1051-1094`
- `app1-ai-backend/app/services/dialogue_manager/response_runtime.py:241-281`
- `app1-ai-backend/app/services/summary_service.py:273-356`(기존 방어 패턴 참고)
- `app1-ai-backend/app/main.py:175-200`(middleware)
- `app1-frontend-5/src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:26-193`
- `app1-frontend-5/src/app/api/(ai-backend)/ai-backend/[...path]/route.ts:40-79`
- `app2-gcp-infra/environments/production-entry-interview/main.tf:991-1039`
