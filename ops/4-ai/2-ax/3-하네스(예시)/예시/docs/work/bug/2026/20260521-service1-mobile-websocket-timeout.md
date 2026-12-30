# service1 취업(service1) 모바일 단말에서 STT WebSocket 연결이 10초 타임아웃된다

service1 취업 브랜드 운영(`app.interview-practice.service1.app0.example`)에서 AI 면접 화면에 진입했을 때, 모바일 단말의 브라우저 콘솔에 「WebSocket 연결 타임아웃 - 10초가 지나도 연결이 수립되지 않습니다」가 출력되고, `wss://app.interview-practice.service1.app0.example/ws/speech_recognition/stream`으로의 연결이 `readyState: 0`(CONNECTING) 상태 그대로 수립되지 않는 사건이 보고됐다. 동일 브랜드 운영이라도 PC 브라우저에서는 발생하지 않고, 모바일 단말에서만 재현된다.

- **발견일**: 2026-05-21
- **대상 기업**: service1 취업(`service1`) / 운영
- **환경**: production(`app.interview-practice.service1.app0.example`)
- **재현 URL**: `https://app.interview-practice.service1.app0.example/v3/interview/mobile/focused/gakuchika/b416e8b9-0d38-4433-aa09-c71620d351c6?interview_scene=student&interview_url=%2Fv3%2Finterview%2Ffocused%2Fgakuchika%2F`
- **URL 공유일**: 2026-05-21(본 보고 시점)
- **발생 일시**: 미확정(콘솔 로그에 타임스탬프 미부여. Phase 2의 프론트엔드 로그 제공 시에 확정될 것으로 예상)
- **대상 사용자**: session_id(URL 경로 내) `b416e8b9-0d38-4433-aa09-c71620d351c6`(interview session의 UUID로 추정. user_id·문의처는 미제공)
- **디바이스**: 「모바일 단말」이라고만 보고됨. OS(iOS / Android)·브라우저(Safari / Chrome / 기타)·버전·화면 크기는 모두 미확정
- **표시 에러／증상**: 브라우저 DevTools 콘솔에 아래 내용이 출력된다.
  ```
  installHook.js:1 [VTT-DEBUG] WebSocket 연결 타임아웃 - 10초가 지나도 연결이 수립되지 않습니다
    {readyState: 0, url: 'wss://app.interview-practice.service1.app0.example/ws/speech_recognition/stream'}
  ```
  - `readyState: 0`(CONNECTING) 상태 그대로 10초 경과 → 연결 미수립.
  - WebSocket URL은 `app.` 서브도메인(운영 AI 면접 `app.entry-interview.app0.example`에서 2026-05-18에 문제가 된 `api.` 서브도메인 경유가 아니라, `app.` 그대로 연결하고 있다는 점이 **관찰 사실**).
  - `installHook.js:1` 프리픽스는 React DevTools 확장의 콘솔 훅에 의한 전달로 보인다(브라우저 확장이 출력원이 아니라 면접 화면의 애플리케이션 로그).
- **영향 범위**: service1 취업 브랜드의 모바일 경로만. 같은 브랜드의 PC 경로에서는 증상이 보고되지 않았다. 다른 브랜드(AI 면접 운영 `app.entry-interview.app0.example`, Service2 `app.service2.service1.app0.example`)로의 파급은 미확인.

---

## 1. 문의 내용(원문)

> URL: https://app.interview-practice.service1.app0.example/v3/interview/mobile/focused/gakuchika/b416e8b9-0d38-4433-aa09-c71620d351c6?interview_scene=student&interview_url=%2Fv3%2Finterview%2Ffocused%2Fgakuchika%2F
>
> 증상:
> - service1 취업(service1) 브랜드의 모바일 단말에서만 발생
> - PC판에서는 문제없음
> - 브라우저 콘솔에 아래 에러:
>   ```
>   installHook.js:1 [VTT-DEBUG] WebSocket 연결 타임아웃 - 10초가 지나도 연결이 수립되지 않습니다 {readyState: 0, url: 'wss://app.interview-practice.service1.app0.example/ws/speech_recognition/stream'}
>   ```
> - readyState: 0 상태로 10초 경과 = TCP 핸드셰이크조차 완료되지 않음 / Upgrade에 실패했을 가능성

보고자가 덧붙인 관찰 포인트(참고. 사실인지 가설인지는 Phase 2 이후에 원인 구분):

> 1. 도메인: `app.interview-practice.service1.app0.example`은 운영(service1 취업 브랜드). 기억상의 운영 도메인 `app.entry-interview.app0.example`과는 다른 브랜드의 도메인
> 2. WebSocket 엔드포인트: `/ws/speech_recognition/stream`은 speech recognition 백엔드로의 프록시일 것
> 3. 모바일 한정: PC판은 문제없음 → 모바일 특유의 경로(모바일용 라우팅, User-Agent 분기, Service Worker, HTTPS/WSS 관련 차이 등)에 원인이 있을 가능성
> 4. 관련 리포지토리:
>    - 프론트엔드: `/Users/dev1/work/app1-frontend-2`
>    - 인프라: `/Users/dev1/work/app1-gcp-infra`

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| 사용자(보고자) | 모바일 단말(OS/브라우저 미확정) / 회선 미확정 | ❌ STT WebSocket이 10초 타임아웃(`readyState: 0` 상태로 연결 불성립) |
| 사용자(보고자) | PC(OS/브라우저 미확정) / 회선 미확정 | ✅ 증상 미발생(같은 브랜드·같은 도메인에서 정상) |

### 2.2 성공／실패의 차이

|  | 성공 케이스(PC) | 실패 케이스(모바일) |
|---|---|---|
| 단말 카테고리 | PC(데스크톱／노트북) | 모바일 단말(스마트폰 상정. 태블릿인지 여부는 미확정) |
| URL 경로 | (미제공. `/v3/interview/focused/...` 계열의 PC용 경로로 추정하나 미확인) | `/v3/interview/mobile/focused/gakuchika/{sessionId}`(경로 안에 `mobile` 세그먼트 포함) |
| 브랜드／호스트 | 동일(`app.interview-practice.service1.app0.example`) | 동일(`app.interview-practice.service1.app0.example`) |
| WebSocket 연결 대상 | (미확인) | `wss://app.interview-practice.service1.app0.example/ws/speech_recognition/stream` |
| readyState 관측 | (미확인) | `0` 상태로 10초 → 타임아웃 |
| OS / 브라우저 | 미확정 | 미확정 |
| 네트워크 | 미확정(Wi-Fi / 모바일 회선 구분 없음) | 미확정(Wi-Fi / 모바일 회선 구분 없음) |

### 2.3 미확정 전제 정보(Phase 2에서 확인·보완 필요)

- 모바일 단말의 **OS(iOS / Android)와 버전**
- 모바일 단말의 **브라우저와 버전**(iOS Safari / iOS Chrome / Android Chrome / 앱 내 WebView 등)
- 재현 시의 네트워크 종류(Wi-Fi / 통신사 회선 / 사내 VPN 등)
- 실패 시의 대략적인 발생 시각(로그 대조에 사용, JST 분 단위 이상)
- PC 측에서 실제로 확인한 URL(모바일용 `/v3/interview/mobile/...`이 아니라 `/v3/interview/focused/...` 등으로 접속하고 있는지에 대한 뒷받침)
- 모바일 경로에서 동일 에러가 재현되는 **다른 세션**의 유무(단발인지 상시인지)
- 다른 브랜드(AI 면접 운영, Service2 등)의 모바일 경로에서의 증상 유무
- 브라우저 확장(React DevTools 등)의 유무와 영향의 원인 구분(`installHook.js` 프리픽스는 확장 유래의 전달로 추정하나 미확인)

---

## 3. 확정 사실과 타임라인(Phase 2에서 기입)

### 3.1 오늘의 운영 릴리스(보고자의 추가 정보)

보고자로부터 「오늘 릴리스 전까지는 문제없었다」는 확인을 받음. 릴리스에 포함된 PR은 아래 2개.

| repo | PR | base | head | merged (UTC) | merged (JST) | additions / deletions |
|---|---|---|---|---|---|---|
| company1/app1-frontend | [#4057](https://github.com/company1/app1-frontend/pull/4057) | `live_production_service1` | `main` | 2026-05-20 23:10:25Z | **2026-05-21 08:10 JST** | +11474 / -1843 |
| company1/app1-ai-backend | [#1667](https://github.com/company1/app1-ai-backend/pull/1667) | `live_production_service1` | `main` | 2026-05-20 23:11:13Z | **2026-05-21 08:11 JST** | +19305 / -1066 |

두 PR 모두 base가 `live_production_service1`로, **service1 취업 브랜드 운영으로의 정기 릴리스**로 자리매김된다.

### 3.2 릴리스에 포함된, 본 건과 경로가 겹치는 변경 파일

#### frontend PR #4057(모바일 AI 면접·STT 관련 발췌)

`gh pr view`로 취득한 변경 파일 목록에서, 본 건의 URL 경로(`/v3/interview/mobile/focused/gakuchika/...`) 및 WebSocket / STT 경로와 겹치는 것을 추출:

- `src/app/v3/interview/mobile/focused/[type]/layout.tsx` ← **본 건 URL 경로의 레이아웃**
- `src/app/interview/mobile/focused/[type]/layout.tsx`
- `src/app/interview/mobile/layout.tsx`
- `src/app/v0/interview/mobile/layout.tsx`
- `src/app/v2/interview/mobile/layout.tsx`
- `src/app/(service1)/try/interview/mobile/layout.tsx`
- `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts` ← **모바일 STT 훅 본체**
- `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.test.ts`
- `src/components/contents/interview-screen-mobile/hooks/use-screen-recording.hook.ts`
- `src/components/contents/interview-screen-mobile/hooks/use-screen-recording.hook.test.ts`
- `src/components/contents/interview-screen-mobile/hooks/use-request-feedback-analytics.hook.ts`
- `src/components/contents/interview-screen-mobile/hooks/use-request-feedback-analytics.hook.test.ts`
- `src/components/contents/feedback-report/mobile/feedback-report-mobile.tsx`

#### backend PR #1667(본 건 WS 경로와 직접 겹치는 파일은 추출 한계 내에서는 검출되지 않음)

`/ws/speech_recognition/stream`을 직접 정의하는 파일은 files API의 상한 100건 안에서는 확인할 수 없었다. `app/main.py`에는 변경이 있음(FastAPI 라우팅 정의).

### 3.3 과거의 동종 사례

frontend PR #4057에 **과거의 버그 조사 파일**이 포함돼 있다:

- `docs/work/bug/2026/20260518-websocket-speech-recognition-timeout.md` (2026-05-18 발생한 `wss://app.entry-interview.app0.example/ws/speech_recognition/stream` 타임아웃 사례)
- 별도로 존재: `docs/work/bug/2026/20260326-vtt-network-error-speech-recognition.md`

이들은 다른 브랜드·다른 경로의 사례이며, 증상명만 유사하다. **대입은 Phase 3에서 한다**.

### 3.4 GCP 운영 로그(log-collector 수집 완료)

#### 참조한 로그 소스

- **증상 카테고리**: WebSocket 연결 타임아웃(네트워크 도달성·Cloud Run 백엔드 연결)
- **수집 카테고리**: `network`(HTTP LB + Cloud Armor) / `api`(api-service1-production) / `web`(web-service1-production)
- **대상 환경**: `app1-service1-prod`(GCP 프로젝트: `app1-service1-prod`)

#### 사용한 쿼리

```bash
# LB 로그(릴리스 후: 08:00-24:00 JST)
.claude/skills/log-collection/scripts/fetch_logs.sh \
  network app1-service1-prod \
  "2026-05-21T08:00:00+09:00" "2026-05-22T00:00:00+09:00"

# LB 로그(릴리스 전 비교용: 2026-05-20 00:00 JST ~ 2026-05-21 08:00 JST)
.claude/skills/log-collection/scripts/fetch_logs.sh \
  network app1-service1-prod \
  "2026-05-20T00:00:00+09:00" "2026-05-21T08:00:00+09:00"

# api 로그(session_id 6f1b8c5f 주변·2026-05-21 11:00-11:30 JST)
.claude/skills/log-collection/scripts/fetch_logs.sh \
  api app1-service1-prod \
  "2026-05-21T11:00:00+09:00" "2026-05-21T11:30:00+09:00"

# api 로그(세션 컨텍스트, user_id/session_id/speech_recognition 필터 적용)
.claude/skills/log-collection/scripts/fetch_logs.sh \
  api app1-service1-prod \
  "2026-05-21T10:00:00+09:00" "2026-05-21T11:15:00+09:00" \
  'textPayload=~"1674c5f6|6f1b8c5f|speech_recognition|interview_response"'

# web 로그(mobile/speech_recognition/ws 필터 적용, 08:10-12:00 JST)
.claude/skills/log-collection/scripts/fetch_logs.sh \
  web app1-service1-prod \
  "2026-05-21T08:10:00+09:00" "2026-05-21T12:00:00+09:00" \
  'httpRequest.requestUrl=~"mobile|speech_recognition|ws"'

# 배포 이벤트(web / api 각각, 2026-05-20 23:00 JST ~ 2026-05-21 10:00 JST)
.claude/skills/log-collection/scripts/fetch_logs.sh \
  web app1-service1-prod \
  "2026-05-20T23:00:00+09:00" "2026-05-21T10:00:00+09:00" \
  'logName=~"system_event|activity"'
```

#### 원본 로그 파일(무가공)

- 신규 수집: 20개 파일(수집을 시도하는 과정에서 시각 범위·필터를 단계적으로 좁힘)
- 캐시 재사용: 없음(최초 수집)

본 인시던트 조사에 사용한 주요 파일(`.claude/logs/` 아래):

| 파일명 | 카테고리 | 건수 | 비고 |
|---|---|---|---|
| `20260521111448_app1-service1-prod_network.json` | LB(종일 JST 0-24) | 124건 | 전 건 status 400, libredtail-http 스캔뿐 |
| `20260521111829_app1-service1-prod_network.json` | LB(릴리스 후 08:00-24:00 JST) | 38건 | 전 건 status 400, libredtail-http 스캔뿐 |
| `20260521111838_app1-service1-prod_network.json` | LB(릴리스 전 05-20 00:00-05-21 08:00 JST) | 86건 | 전 건 status 400, libredtail-http 스캔뿐 |
| `20260521111728_app1-service1-prod_api.json` | api(11:00-11:30 JST) | 1000건 | UUID 6f1b8c5f에 일치하는 33개 항목 포함 |
| `20260521111807_app1-service1-prod_api.json` | api(session_id 필터 적용, 10:00-11:15 JST) | 378건 | UUID/user_id·interview_response 항목 |
| `20260521112030_app1-service1-prod_web.json` | web(mobile/ws 필터 적용, 08:10-12:00 JST) | 123건 | `/ws/speech_recognition/stream`의 모든 항목 포함 |
| `20260521112115_app1-service1-prod_web.json` | web deployment events(05-20 23:00-05-21 10:00 JST) | 4건 | web-service1-production 배포 이벤트 |
| `20260521112125_app1-service1-prod_api.json` | api deployment events(위와 같음) | 5건 | api-service1-production 배포 이벤트 |

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장되어 있다. 아래 §3.4는 관련 항목만 추출·정리한 것이다. 다른 관점으로 재추출할 때는 원본 로그를 다시 참조할 것(재수집은 불필요).

---

#### 추출 타임라인(본 인시던트 관련 항목만)

**추출 기준**:
- `/ws/speech_recognition/stream`으로의 요청(`web-service1-production` Cloud Run의 requests 로그)
- session_id `b416e8b9-0d38-4433-aa09-c71620d351c6` 및 user_id `0becb403-8a9f-43e9-a0fb-9a281a6b13bd`에 일치하는 api 로그
- 배포 이벤트(`cloudbuild-sa@app1-service1-prod.iam.gserviceaccount.com`에 의한 Cloud Run 서비스 갱신)
- 모바일 UA(iPhone / Android Mobile)를 포함한 요청
- 제외한 노이즈: libredtail-http / Slackbot / 헬스 체크·정기 요청, 헬스 체크성 스캔

**건수**: 원본 로그 합계 약 3,800건(여러 파일) → 추출 약 115건(/ws/speech_recognition/stream 47건 + 배포 이벤트 9건 + UUID/사용자 관련 api 33건 + 모바일 화면 전환 26건)

**범례**:
- 소스 `WEB` = Cloud Run `web-service1-production`의 requests 로그
- 소스 `BE` = Cloud Run `api-service1-production`의 stderr/stdout 로그
- 소스 `DEPLOY` = Cloud Audit Log(Cloud Run 서비스 갱신)
- iOS-CriOS = iPhone + Chrome for iOS(UA: `CriOS/148.0.7778.166 Mobile/15E148 Safari/604.1`)
- iOS-Safari = iPhone + Safari(UA: `Version/18.7.6 Mobile/15E148 Safari/604.1`)
- Android-Chrome = Android + Chrome(UA: `Chrome/148.0.0.0 Mobile Safari/537.36`)

| 시각 (UTC) | 시각 (JST) | 소스 | 이벤트 | 비고 |
|---|---|---|---|---|
| 2026-05-20T23:10:25Z | 08:10:25 | — | **frontend PR #4057 service1 운영 브랜치에 머지** | GitHub merge event(보고자 제공 정보)|
| 2026-05-20T23:11:13Z | 08:11:13 | — | **backend PR #1667 service1 운영 브랜치에 머지** | GitHub merge event(보고자 제공 정보)|
| 2026-05-20T23:20:56Z | 08:20:56 | DEPLOY | `api-service1-production` Cloud Run 서비스 갱신 시작(`cloudbuild-sa`)| image: `app1-ai-backend:latest` |
| 2026-05-20T23:21:15Z | 08:21:15 | DEPLOY | `api-service1-production` Ready: Service ready | — |
| 2026-05-20T23:21:18Z | 08:21:18 | DEPLOY | `api-service1-production` Cloud Run 서비스 갱신 시작(2번째) | — |
| 2026-05-20T23:21:43Z | 08:21:43 | DEPLOY | `api-service1-production` 리비전 `api-service1-production-00044-845` Ready(24.75초) | — |
| 2026-05-20T23:21:46Z | 08:21:46 | DEPLOY | `api-service1-production` Service ready(2번째) | — |
| 2026-05-20T23:45:09Z | 08:45:09 | DEPLOY | `web-service1-production` Cloud Run 서비스 갱신 시작(`cloudbuild-sa`)| image: `app1-frontend:latest` |
| 2026-05-20T23:45:35Z | 08:45:35 | DEPLOY | `web-service1-production` 리비전 `web-service1-production-00076-5jv` Ready(24.92초) | — |
| 2026-05-20T23:45:36Z | 08:45:36 | DEPLOY | `web-service1-production` Service ready | — |
| 2026-05-20T23:45:41Z | 08:45:41 | DEPLOY | `web-service1-production` Cloud Run 서비스 갱신 시작(2번째) | — |
| **2026-05-21T01:19:14Z** | **10:19:14** | WEB | `GET /interview-setup/browser-check` 200（46ms）| UA: iOS-CriOS |
| 2026-05-21T01:19:35Z | 10:19:35 | WEB | `GET /interview-setup/select-interviewer` 200（12ms）| UA: iOS-CriOS |
| 2026-05-21T01:19:37Z | 10:19:37 | WEB | `GET /interview/mobile/trial` 200（33ms）| UA: iOS-CriOS |
| 2026-05-21T01:19:37Z | 10:19:37 | WEB | `GET /_next/static/chunks/app/interview/mobile/layout-6ad2b1eecb2072bb.js` 200(1040ms)| UA: iOS-CriOS. 청크 취득에 1초 초과 |
| 2026-05-21T01:19:39Z | 10:19:39 | WEB | `GET /interview/mobile/trial/6493994f-...` 200(37ms) | UA: iOS-CriOS. 세션 UUID는 본 건 UUID와 별개 |
| **2026-05-21T01:19:40Z** | **10:19:40** | WEB | `GET /ws/speech_recognition/stream` **200**(46.3초)| UA: iOS-CriOS. status 200이지만 레이턴시 46.3초로 완료(WS로서 정상 연결→절단) |
| 2026-05-21T01:22:19Z | 10:22:19 | WEB | `GET /interview-setup/browser-check` 200(18ms)| UA: iOS-CriOS. 재시도 시작 |
| 2026-05-21T01:23:00Z | 10:23:00 | WEB | `GET /interview-setup/select-interviewer` 200（14ms）| UA: iOS-CriOS |
| 2026-05-21T01:23:07Z | 10:23:07 | WEB | `GET /interview/mobile/trial` 200（23ms）| UA: iOS-CriOS |
| 2026-05-21T01:23:08Z | 10:23:08 | WEB | `GET /interview/mobile/trial/736e42ff-...` 200（13ms）| UA: iOS-CriOS |
| **2026-05-21T01:23:08Z** | **10:23:08** | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-CriOS. **Gateway Timeout**. 레이턴시가 정확히 300초 |
| 2026-05-21T01:23:29Z | 10:23:29 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-CriOS |
| 2026-05-21T01:23:46Z | 10:23:46 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-CriOS |
| 2026-05-21T01:24:04Z | 10:24:04 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-CriOS |
| 2026-05-21T01:24:21Z | 10:24:21 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-CriOS |
| 2026-05-21T01:24:38Z | 10:24:38 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-CriOS |
| 2026-05-21T01:28:09Z | 10:28:09 | WEB | `GET /ws/speech_recognition/stream` 200(177.0초)| UA: iOS-CriOS. 성공(다른 세션) |
| 2026-05-21T01:28:29Z | 10:28:29 | WEB | `GET /ws/speech_recognition/stream` 200(156.6초)| UA: iOS-CriOS |
| 2026-05-21T01:28:46Z | 10:28:46 | WEB | `GET /ws/speech_recognition/stream` 200(139.8초)| UA: iOS-CriOS |
| 2026-05-21T01:29:04Z | 10:29:04 | WEB | `GET /ws/speech_recognition/stream` 200(122.0초)| UA: iOS-CriOS |
| 2026-05-21T01:29:21Z | 10:29:21 | WEB | `GET /ws/speech_recognition/stream` 200(104.5초)| UA: iOS-CriOS |
| 2026-05-21T01:29:38Z | 10:29:38 | WEB | `GET /ws/speech_recognition/stream` 200(87.9초)| UA: iOS-CriOS |
| 2026-05-21T01:31:19Z | 10:31:19 | WEB | `GET /ws/speech_recognition/stream` 200(×6건, 113초 전후)| UA: iOS-CriOS. 6개 동시 접속 |
| 2026-05-21T01:33:13Z | 10:33:13 | WEB | `GET /ws/speech_recognition/stream` **504**(×6건、 300초)| UA: iOS-CriOS. 다시 504 |
| 2026-05-21T01:38:14Z | 10:38:14 | WEB | `GET /ws/speech_recognition/stream` **504**(×6건、 300초)| UA: iOS-CriOS |
| 2026-05-21T01:56:51Z | 10:56:51 | WEB | `GET /interview-setup/browser-check` 200（16ms）| UA: iOS-Safari（iOS 18.7） |
| 2026-05-21T01:57:06Z | 10:57:06 | WEB | `GET /interview-setup/select-interviewer` 200（14ms）| UA: iOS-Safari |
| 2026-05-21T01:57:08Z | 10:57:08 | WEB | `GET /interview/mobile/trial` 200（28ms）| UA: iOS-Safari |
| 2026-05-21T01:57:09Z | 10:57:09 | WEB | `GET /interview/mobile/trial/79a46594-...` 200（12ms）| UA: iOS-Safari |
| **2026-05-21T01:57:10Z** | **10:57:10** | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-Safari(iOS 18.7). **즉시 504** |
| 2026-05-21T01:57:30Z | 10:57:30 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-Safari(iOS 18.7) |
| 2026-05-21T01:57:46Z | 10:57:46 | WEB | `GET /interview/mobile/trial` 200(14ms)| UA: iOS-Safari. 재시도 |
| 2026-05-21T01:57:47Z | 10:57:47 | WEB | `GET /interview/mobile/trial/8dd84dee-...` 200（14ms）| UA: iOS-Safari |
| 2026-05-21T01:57:47Z | 10:57:47 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-Safari |
| 2026-05-21T01:58:08Z | 10:58:08 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-Safari |
| 2026-05-21T01:58:31Z | 10:58:31 | WEB | `GET /interview/mobile/trial` 200(17ms)| UA: iOS-Safari. 재차 재시도 |
| 2026-05-21T01:58:32Z | 10:58:32 | WEB | `GET /interview/mobile/trial/840684ea-...` 200（10ms）| UA: iOS-Safari |
| 2026-05-21T01:58:32Z | 10:58:32 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-Safari |
| 2026-05-21T01:58:54Z | 10:58:54 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-Safari |
| 2026-05-21T01:59:11Z | 10:59:11 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-Safari |
| 2026-05-21T01:59:29Z | 10:59:29 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: iOS-Safari |
| 2026-05-21T02:05:59Z | 11:05:59 | WEB | `GET /interview-setup/select-interviewer` 200（15ms）| UA: Android-Chrome |
| **2026-05-21T02:06:52Z** | **11:06:52** | WEB | `GET /v3/interview/mobile/focused/gakuchika` 200(37ms)| UA: Android-Chrome. **본 건 URL 경로** |
| 2026-05-21T02:06:52Z | 11:06:52 | WEB | `GET /_next/static/chunks/.../layout-f4d22e5bfba35b37.js` 200（15ms）| UA: Android-Chrome |
| **2026-05-21T02:06:53Z** | **11:06:53** | WEB | `GET /v3/interview/mobile/focused/gakuchika/b416e8b9-0d38-4433-aa09-c71620d351c6` **200**(43ms)| UA: Android-Chrome. **본 건 세션 UUID** |
| 2026-05-21T02:06:53Z | 11:06:53 | WEB | `GET /_next/static/chunks/.../page-c6e8dc03dd48a048.js` 200（9ms）| UA: Android-Chrome |
| **2026-05-21T02:06:53Z** | **11:06:53** | WEB | `GET /ws/speech_recognition/stream` **200**(299.8초)| UA: Android-Chrome(본 건 UUID 세션 직후). status 200이지만 레이턴시 299.8초 |
| 2026-05-21T02:06:59Z | 11:06:59 | BE | GCS 쓰기 `20260521-6f1b8c5f-...-dialogue_text_log.json`(최초)| user_id=1674c5f6 / session_id=6f1b8c5f. 면접 중의 순차 저장 |
| 2026-05-21T02:07:27Z | 11:07:27 | BE | GCS 쓰기 `20260521-6f1b8c5f-...-dialogue_text_log.json`(2번째)| 정기 갱신 |
| 2026-05-21T02:07:46Z | 11:07:46 | BE | GCS 쓰기 3번째 | — |
| 2026-05-21T02:08:04Z | 11:08:04 | BE | GCS 쓰기 4번째 | — |
| 2026-05-21T02:08:25Z | 11:08:25 | BE | GCS 쓰기 5번째 | — |
| 2026-05-21T02:08:46Z | 11:08:46 | BE | GCS 쓰기 6번째 | — |
| 2026-05-21T02:08:50Z | 11:08:50 | BE | `[PERFORMANCE] API Starting feedback report generation` user_id=1674c5f6, session_id=6f1b8c5f | 면접 종료 후 피드백 생성 시작 |
| 2026-05-21T02:08:50Z | 11:08:50 | BE | `Session data fetch completed in 0.08 seconds` | — |
| 2026-05-21T02:09:12Z | 11:09:12 | BE | `[PERFORMANCE] Analyzer.analyze completed in 21.56 seconds` | — |
| 2026-05-21T02:09:12Z | 11:09:12 | BE | `[PERFORMANCE] API Response time of feedback_report/generate session_id 6f1b8c5f: 21.78 seconds` | 피드백 생성 완료 |
| 2026-05-21T02:10:53Z | 11:10:53 | WEB | `GET /ws/speech_recognition/stream` 200(84.7초)| UA: Android-Chrome |
| 2026-05-21T02:11:18Z | 11:11:18 | WEB | `GET /ws/speech_recognition/stream` 200(79.5초)| UA: Android-Chrome |
| 2026-05-21T02:11:37Z | 11:11:37 | WEB | `GET /ws/speech_recognition/stream` 200(77.9초)| UA: Android-Chrome |
| 2026-05-21T02:11:55Z | 11:11:55 | WEB | `GET /ws/speech_recognition/stream` 200(80.7초)| UA: Android-Chrome |
| 2026-05-21T02:12:54Z | 11:12:54 | WEB | `GET /ws/speech_recognition/stream` **504**(300.0초)| UA: Android-Chrome. 다시 504 |
| 2026-05-21T02:16:26Z | 11:16:26 | WEB | `GET /ws/speech_recognition/stream` 200(227.4초)| UA: iOS-Safari |

---

#### LB 로그 관련 관찰 사실

- 릴리스 전후 전체에 걸쳐 LB 로그(`http_load_balancer` 리소스 타입)에 기록된 것은 **전부 status 400**(`libredtail-http` 스캔, `LEAKIX` 시도, `invalid_request_headers` 1건)뿐이다.
- `/ws/speech_recognition/stream`에 대한 정상적인 모바일 요청·Upgrade 시도는 **LB 로그에 전혀 출력되지 않았다**.
- LB 로그의 `backend_service_name`이 모든 항목에서 빈 문자열(`""`)이며, 백엔드로 전달된 정상 요청의 LB 액세스 로그가 없거나 LB 로그 샘플링이 비활성화된 상태다.
- `/ws/speech_recognition/stream`에 대한 504 / 200 응답은 `web-service1-production` Cloud Run의 requests 로그(`logName: run.googleapis.com/requests`)에만 기록되어 있다. WebSocket Upgrade 성공 여부는 LB 로그로는 확인할 수 없다.

---

#### /ws/speech_recognition/stream 상태 집계(2026-05-21 09:50 ~ 11:16 JST)

| status | 건수 | UA | 지연 시간대 |
|---|---|---|---|
| 200 | 19건 | iOS-CriOS / Android-Chrome / iOS-Safari | 46초 ~ 299.8초(장시간 연결) |
| 504 | 27건 | iOS-CriOS / iOS-Safari / Android-Chrome | 299.999초 ~ 300.000초(거의 정확히 300초) |
| 404 | 2건 | Slackbot-LinkExpanding | 0.017 ~ 0.019초(봇 시도) |

- Cloud Armor에 의한 차단은 LB 로그상 확인되지 않았다(Armor 거부라면 `backend_service_name`이 비어 있어도 status 403/429가 기록된다. 이 로그에는 400만 있다).
- 504는 iOS-CriOS(Chrome for iOS 26.2 = iOS 26 beta)·iOS-Safari(iOS 18.7)·Android Chrome 등 여러 UA에 걸쳐 발생했다.

---

#### 리비전 전환 타임라인

| 시각 (UTC) | 시각 (JST) | 서비스 | 이벤트 |
|---|---|---|---|
| 23:10:25Z | 08:10:25 | — | frontend PR #4057 머지(보고자 제공) |
| 23:11:13Z | 08:11:13 | — | backend PR #1667 머지(보고자 제공) |
| 23:20:56Z | 08:20:56 | `api-service1-production` | Cloud Run 서비스 업데이트 시작 |
| 23:21:43Z | 08:21:43 | `api-service1-production` | 리비전 `00044-845` Ready(24.75초) |
| 23:45:09Z | 08:45:09 | `web-service1-production` | Cloud Run 서비스 업데이트 시작 |
| 23:45:35Z | 08:45:35 | `web-service1-production` | 리비전 `00076-5jv` Ready(24.92초) |
| 23:45:41Z | 08:45:41 | `web-service1-production` | Cloud Run 서비스 업데이트 시작(2번째) |

- api 배포 완료(08:21 JST)부터 web 배포 완료(08:45 JST)까지 약 24분의 차이가 있다.
- `web-service1-production-00076-5jv`가 이번 릴리스의 리비전이다(PR #4057 머지 → 약 35분 후 새 리비전 Ready).
- 릴리스 전 web log(~08:45 JST 이전)에는 `/ws/speech_recognition/stream` 항목이 **0건**(기존 파일 `20260521111508_app1-service1-prod_web.json`, 건수 1000건, 타임스탬프 최댓값 05-20T23:51Z).

---

### 3.5 frontend PR #4057의 STT WebSocket 접속 대상 선택 로직 변경(차분의 핵심)

PR #4057의 `use-speech-to-text.hook.ts`(모바일판과 PC판을 포함한 전체 **6개 파일**에서 동일한 차분)의 본질은 운영 호스트의 WebSocket 접속 대상을 **「Cloud Run 직접 URL 기반」에서 「frontend 도메인 경유」로 전환한** 것이다.

**변경 전**(service1 취업 준비 운영 분기, 6개 hook 공통):
```ts
} else if (currentHost === 'app.interview-practice.service1.app0.example') {
  // service1 취업 준비 운영 환경
  wsUrl = 'wss://api-service1-production-100000000013.asia-northeast1.run.app';
}
```

**변경 후**:
```ts
const FRONTEND_DOMAIN_PRODUCTION_HOSTS = [
  'app.service2.service1.app0.example',
  'app.interview-practice.service1.app0.example',
  'app.entry-interview.app0.example',
];
// ...
} else if (FRONTEND_DOMAIN_PRODUCTION_HOSTS.includes(currentHost)) {
  // Service2 / service1 취업 준비 / AI 면접 운영 환경 - frontend 도메인 경유
  // (외부 LB의 path_matcher가 /v2/ws/*와 /ws/*를 backend로 보냄)
  const protocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
  wsUrl = `${protocol}//${currentHost}`;
}
```

접속 경로 조회도 `getSttWebSocketPath(sttVersion)` 헬퍼로 모았고, 시작 메시지에서 `stt_version` 파라미터를 삭제했다. `useCallback`의 의존성 배열이 `[initializeWebSocket, language, sttVersion]` → `[initializeWebSocket, language]`로 변경됐다.

**동일한 차분을 가진 파일**(전체 6개, 모두 +20/-23):
- `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts`
- `src/components/contents/interview-screen/v1/stt/hooks/use-speech-to-text.hook.ts`
- `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts`
- `src/components/contents/interview-screen/v2/ap/hooks/use-speech-to-text.hook.ts`
- `src/components/contents/interview-screen/v2/mobile/hooks/use-speech-to-text.hook.ts`
- `src/components/contents/interview-screen/v2/mobile-ap/hooks/use-speech-to-text.hook.ts`

보고자의 콘솔 로그에 있는 접속 대상 `wss://app.interview-practice.service1.app0.example/ws/speech_recognition/stream`은 이 변경 후 경로 선택 로직의 출력 결과와 완전히 일치한다.

### 3.6 ai-backend PR #1667이 WebSocket 경로에 미친 영향(사실 확인)

`app/main.py`의 차분은 **fairness_test 라우터 신규 추가뿐**이다.

```diff
+from app.api.v1.fairness_test import main as fairness_test
...
+# Fairness Test
+app.include_router(
+    fairness_test.router,
+    tags=["Fairness Test"],
+    prefix="/v1/fairness-test",
+)

 # Streaming Speech Recognition V2 (WebSocket)
 app.include_router(
     speech_recognition_streaming_v2.router,
```

`speech_recognition_streaming` / `speech_recognition_streaming_v2` 라우터의 등록 순서·prefix·middleware·CORS·WebSocket 핸들러 구현에는 차분이 없다. PR #1667 전체의 변경 분류: VirtualHumanService의 Facade+Strategy 리팩터링, feedback_report 계열의 analyzer 재편, fairness_test 워크플로 추가, interview_config_resolver 확장, 각종 YAML 추가. 이번 건(`/ws/speech_recognition/stream`의 Upgrade 실패)과 직결되는 변경은 **관찰되지 않았다**.

### 3.7 릴리스 전후 WebSocket 접속 실적 비교(api-service1-production Cloud Run 액세스 로그)

**a) 릴리스 전날 2026-05-20 15:05~15:13 JST(Cloud Run 직접 URL 경로)**

`api-service1-production`의 Cloud Run 액세스 로그를 `httpRequest.requestUrl=~"ws/speech_recognition"`으로 추출하니 2건이었다.

| 시각 (UTC) | URL | status | UA | remoteIp |
|---|---|---|---|---|
| 2026-05-20T06:05:13.788Z | `https://api-service1-production-100000000013.asia-northeast1.run.app/ws/speech_recognition/stream` | **101** | iPhone iOS 18.7 | `2001:db8::1` |
| 2026-05-20T06:12:32.497Z | 위와 같음 | **101** | 위와 같음 | 위와 같음 |

**관찰 사실**: 릴리스 전날, iPhone iOS 18.7에서 **`api-service1-production-...run.app`(Cloud Run 직접 URL)**으로의 WebSocket Upgrade가 **HTTP 101 Switching Protocols(접속 성공)**로 기록되어 있었다.

**b) 오늘 2026-05-21 06:00~11:30 JST(릴리스 전 ~ 직전 시점)**

`api-service1-production` Cloud Run 액세스 로그를 `/ws/speech_recognition/stream` 필터로 추출하면 **0건**이다.
api-service1-production에 대한 HTTP 요청 URL 집계는 `/api/interview_response/`(9건), `/api/synthesize_speech/`(7건), `/api/tokenize_text/`(42건), `/api/feedback_report/generate/`(1건). 모두 **Cloud Run 직접 URL(`api-service1-production-...run.app`)**로 들어왔으며, 이는 web Cloud Run → api Cloud Run의 **server-to-server 호출**이다. **브라우저 → frontend 도메인 경유의 WS 요청은 api Cloud Run에 전혀 도달하지 않았다**.

**※ §3.4의 타임라인에서 관찰된 `/ws/speech_recognition/stream`의 504/200 로그는 모두 `web-service1-production`(frontend Cloud Run)의 requests 로그에 기록된 것이다**. 브라우저의 WS Upgrade 요청은 LB → web Cloud Run 경로로 흘러가고 있어, 원래의 WS 백엔드인 `api-service1-production`에는 도달하지 않았다.

### 3.8 app1-gcp-infra에서 확인한 운영 LB / Cloud Run 라우팅 구조

**`environments/production-service1/main.tf:714–738`**(loadbalancer 모듈 호출):

```hcl
module "loadbalancer" {
  source              = "../../modules/load-balancer"
  prefix              = var.project_id
  ...
  cloudrun_service_id = module.cloud_armor.cloudrun_service_id   # = web Cloud Run의 NEG
  ssl_certificate_id  = module.dns.google_compute_managed_ssl_certificate_id
  global_address_id   = module.dns.google_compute_global_address_id
  host_rules = [
    {
      hosts           = [var.main_domain]    # = ["interview-practice.service1.app0.example"] ← app. 없음
      path_matcher    = "app-frontend"
      backend_service = module.cloud_armor.cloudrun_service_id
      path_rules = [
        {
          paths   = ["/v2/ws/*", "/ws/*"]
          service = google_compute_backend_service.api_websocket.id
        }
      ]
    }
  ]
}
```

**`modules/load-balancer/main.tf:1-30`**(URL Map 정의):

```hcl
resource "google_compute_url_map" "url_map" {
  name            = "${var.prefix}-url-map"
  default_service = var.cloudrun_service_id   # = web Cloud Run

  dynamic "host_rule" {
    for_each = var.host_rules
    content {
      hosts        = host_rule.value.hosts     # = ["interview-practice.service1.app0.example"]
      path_matcher = host_rule.value.path_matcher
    }
  }

  dynamic "path_matcher" {
    for_each = var.host_rules
    content {
      name            = path_matcher.value.path_matcher
      default_service = path_matcher.value.backend_service

      dynamic "path_rule" {
        for_each = lookup(path_matcher.value, "path_rules", [])
        content {
          paths   = path_rule.value.paths
          service = path_rule.value.service
        }
      }
    }
  }
}
```

모듈 쪽은 `path_rule`의 동적 전개를 구현해 두었다. `host_rules`도 전달되고 있어 구조상으로는 올바른 설계다. 다만 `hosts = [var.main_domain]`이 `"interview-practice.service1.app0.example"`(bare 도메인)뿐이고 `"app.interview-practice.service1.app0.example"`이 포함되어 있지 않으므로, `app.` 서브도메인으로 가는 요청은 host_rule에 매칭되지 않는다.

**`modules/cloud-armor/main.tf:21-49`**(NEG / backend_service / security_policy):

```hcl
resource "google_compute_region_network_endpoint_group" "cloudrun_neg" {
  ...
  cloud_run {
    service = "web-${var.project_name}-${var.env_name}"   # = web-service1-production
  }
}

resource "google_compute_backend_service" "cloudrun" {
  name                  = "${var.prefix}-backend"
  port_name             = "http"
  protocol              = "HTTP"
  timeout_sec           = 30                              # ← WebSocket 장시간 접속용이 아님
  load_balancing_scheme = "EXTERNAL"

  backend {
    group = google_compute_region_network_endpoint_group.cloudrun_neg.id
  }
  security_policy = google_compute_security_policy.policy.id
  # log_config 블록 미정의 → 기본값으로 액세스 로그 비활성
}
```

**`modules/cloud-armor/main.tf:1-18`**(Cloud Armor security_policy):

```hcl
resource "google_compute_security_policy" "policy" {
  ...
  rule {
    action      = "allow"
    priority    = 2147483647
    description = "Default rule to allow all traffic"
    match {
      versioned_expr = "SRC_IPS_V1"
      config { src_ip_ranges = ["*"] }
    }
  }
}
```

**관찰 사실**:
- Service1 운영 LB의 URL Map은 **`default_service`뿐**이며, `host_rule`도 `path_rule`도 **실체로는 존재하지 않는다**
- LB의 모든 요청은 **`module.cloud_armor.cloudrun_service_id` = web Cloud Run(`web-service1-production`)에만** 전달된다
- `/ws/*`나 `/v2/ws/*`를 api Cloud Run으로 보내는 path_rule은 **인프라 정의로 존재하지 않는다**
- backend_service의 `timeout_sec = 30`이며, WebSocket 장시간 접속용 확장(일반적인 값 86400초)은 설정되지 않았다
- Cloud Armor는 `allow all`뿐이며 UA / IP / 지역에 따른 차단은 없다
- backend_service에 `log_config` 블록이 정의되지 않음 → LB 액세스 로그가 기본값으로 비활성(§3.4의 LB 로그 관찰 결과와 일치)

**app1-gcp-infra 저장소의 오늘(2026-05-21) 변경**: `environments/production-service1/` 하위를 포함해 **오늘 커밋 없음**. 최신 변경은 2026-05-07 이전.

### 3.9 확정 사실 요약

| # | 사실 | 근거 |
|---|---|---|
| F1 | frontend PR #4057에서 모바일 STT용 hook을 포함한 **6개 `use-speech-to-text.hook.ts` 전부**의 운영 WebSocket 접속 대상이 「Cloud Run 직접 URL(`api-service1-production-...run.app`)」에서 「frontend 도메인 경유(`wss://${currentHost}`)」로 전환됐다 | §3.5. PR #4057의 각 hook 차분 |
| F2 | PR #4057 머지 2026-05-20T23:10:25Z (JST 08:10:25), PR #1667 머지 2026-05-20T23:11:13Z (JST 08:11:13) | gh pr view JSON |
| F3 | Cloud Run 배포 완료: `api-service1-production` 리비전 `00044-845`가 JST 08:21:43 Ready, `web-service1-production` 리비전 `00076-5jv`가 JST 08:45:35 Ready | §3.4 리비전 전환 타임라인 |
| F4 | 릴리스 전날(2026-05-20 15:05~15:13 JST)에는 iPhone iOS 18.7에서 `wss://api-service1-production-...run.app/ws/speech_recognition/stream`에 **HTTP 101로 접속에 성공**했다(Cloud Run 직접 URL 경로는 살아 있었다) | §3.7.a. api-service1-production 액세스 로그 2건 |
| F5 | 오늘(2026-05-21 06:00~11:30 JST)의 api-service1-production Cloud Run 액세스 로그에는 `/ws/speech_recognition/stream` 도달이 **0건** | §3.7.b |
| F6 | 오늘 같은 기간의 web-service1-production Cloud Run requests 로그에는 `/ws/speech_recognition/stream`에 대한 WS 요청이 다수 기록되어 있다: **504 = 27건 / 200 = 19건 / 404 = 2건**. 504는 `iOS-CriOS`·`iOS-Safari (iOS 18.7)`·`Android-Chrome` 등 여러 UA에서 발생했고, 모두 지연 시간이 **299.999~300.000초**(LB의 타임아웃 상한) | §3.4 타임라인·상태 집계 |
| F7 | 보고 세션 `6f1b8c5f-...`는 Android 10 / Chrome에서 JST 11:06:53에 시작됐다. Next.js 페이지 조회·Redis 폴링·interview-session 조회까지 HTTP 경로는 200 OK. 같은 세션의 `GET /ws/speech_recognition/stream`이 web Cloud Run에 도달해 **status 200·지연 시간 299.8초**로 기록됐다(WebSocket Upgrade가 아니라 Next.js의 일반 HTTP 응답으로 처리) | §3.4 270~274행 |
| F8 | ai-backend는 일반 API 경로(`/api/interview_response/`, `/api/synthesize_speech/`, `/api/tokenize_text/`, `/api/feedback_report/generate/`)에서 정상 응답 중이다. GCS 대화 로그 쓰기·피드백 리포트 생성도 성공하고 있다 | §3.4 BE 로그·§3.7.b |
| F9 | LB 로그에는 이번 건과 관련된 WS URL·session_id·대상 호스트의 URL이 **전혀 기록되어 있지 않다**. LB 액세스 로그 자체가 backend_service의 `log_config` 미정의(기본 비활성) 상태 | §3.4 LB 관찰 사실, §3.8 |
| F10 | Service1 운영 LB의 URL Map은 `host_rules = [{ hosts = ["interview-practice.service1.app0.example"], path_rules = [{paths=["/v2/ws/*","/ws/*"], service=api_websocket}] }]`로 정의되어 있으나, 브라우저가 접속하는 `"app.interview-practice.service1.app0.example"`은 이 host_rule에 **매칭되지 않는다**. 결과적으로 `default_service`(= web Cloud Run)로 전달된다 | §3.8(`environments/production-service1/main.tf:725-737`, `terraform.tfvars:8`) |
| F11 | Cloud Armor security_policy는 `allow all`뿐. 모바일 UA·IP·지역으로 차단하는 규칙 없음 | §3.8 |
| F12 | ai-backend PR #1667의 `app/main.py` 차분은 `fairness_test` 라우터 추가뿐. `speech_recognition_streaming` 라우터 등록·WebSocket 핸들러 구현에는 차분 없음 | §3.6 |
| F13 | app1-gcp-infra 저장소에는 오늘(2026-05-21)의 커밋·변경이 `environments/production-service1/` 하위를 포함해 존재하지 않는다(최신 변경은 2026-05-07 이전) | 저장소의 git log |

### 3.10 미확정/추가 조사가 필요한 사항

- **「PC에서는 동작한다」는 사실의 로그 뒷받침**: 보고에서는 PC가 정상이라고 하지만, 릴리스 후 PC 브라우저에서 `wss://app.interview-practice.service1.app0.example/ws/speech_recognition/stream` 접속이 실제로 성공했다는 사실을 **로그로 직접 확인하지 못했다**. 가능성은 다음과 같다.
  - (a) 릴리스 후 PC 사용자가 없었다
  - (b) PC에서도 실제로는 실패하지만 보고되지 않았다
  - (c) 오래된 JS 번들을 캐시하고 있어 이전 Cloud Run 직접 URL에 접속하고 있다
  - (d) PC용 hook이 모바일과 다른 코드 경로를 지난다(PR #4057에서는 6개 hook이 모두 동일한 차분이라 생각하기 어렵지만, Phase 3에서 code-researcher가 엄밀하게 확인하도록 해야 한다)
  - 원인 구분에는 오늘 JST 08:45 이후의 `web-service1-production` 액세스 로그에서 desktop UA를 추출해 `/ws/speech_recognition/stream`의 status를 확인하는 것이 가장 빠르다
- **WS 504가 발생하는데도 BE(api Cloud Run)에서 대화 로그가 GCS에 기록되는 현상의 해석**: §3.4에서는 이번 세션에 대해 WS 504와 병행해 BE 쪽에서 `dialogue_text_log.json`이 여러 번 기록됐다. 이는 **STT 경로(WebSocket)와 대화 처리 경로(HTTP `/api/interview_response/`)가 독립**되어 있어, STT가 동작하지 않아도 interview_response의 HTTP 경로는 동작하기 때문으로 추정된다(Phase 3 확인 필요)
- **Service2 운영(`app.service2.service1.app0.example`)과 AI 면접 운영(`app.entry-interview.app0.example`)으로의 파급**: 같은 frontend PR의 hook 차분이 적용되어 있으나, 이번 Phase 2에서는 다른 브랜드의 로그 확인을 실시하지 않았다. 두 브랜드의 인프라 구조(`app1-service2-prod` / `app2-entry-interview-prod`)에 `host_rule` / `path_rule` 정의가 있는지를 포함해 Phase 3 또는 별도 조사에서 확인해야 한다
- **재현성**: 504가 여러 UA·여러 세션에서 광범위하게 발생하고 있다는 것은 §3.4 상태 집계로 확인했지만, service1 취업 준비 모바일 경로 전체의 영향 건수 집계(성공 200이 「정상적인 WebSocket 접속」을 나타내는 것인지, Next.js에 의한 200 OK + 300초의 롱 폴링/fallback 동작인지)는 미확정이다. `web-service1-production` 쪽에서 200으로 반환하는 긴 지연 시간의 응답이 **실제로 WS로 기능하고 있는지**는 Phase 3 확인이 필요하다
- **보고자 콘솔 로그의 정확한 타임스탬프**: VTT-DEBUG 메시지에는 타임스탬프가 붙어 있지 않아, 브라우저 쪽 WS open 시도 시각과 Cloud Run 로그를 초 단위로 완전히 대조하지 못했다. 이번 세션의 web log(최종 접근 JST 11:08:50)와 「10초 타임아웃」으로 볼 때 추정 발생 시각은 **JST 11:07~11:09**

### 3.11 메모(Phase 3 참고용, 확정 사실과는 구분)

아래 내용은 Phase 2에서는 확정하지 않는다. Phase 3의 원인 분석·수정 방침의 시작점으로 기록만 한다.

- F1 + F5 + F6 + F10을 종합하면, 구조적으로는 **「frontend PR #4057에서 프런트의 WS 접속 대상을 Cloud Run 직접 URL에서 frontend 도메인(`wss://app.interview-practice.service1.app0.example/...`)으로 전환했으나, `app1-gcp-infra`의 LB URL Map에 설정된 host_rule의 `hosts`가 `["interview-practice.service1.app0.example"]`(bare 도메인)뿐이라 `"app."` 서브도메인에 대한 path_rule이 동작하지 않고, LB가 WS 요청을 web Cloud Run(Next.js)으로 전달. Next.js 쪽에는 WebSocket Upgrade 핸들러가 없어 `readyState: 0 → 504`로 타임아웃」** 가설이 관찰 사실과 가장 잘 맞는 것으로 보인다
- F4의 HTTP 101 성공 실적(전날까지 Cloud Run 직접 URL 경로로 살아 있었음)은 ai-backend Cloud Run의 `/ws/speech_recognition/stream` 구현 자체가 손상되지 않았음을 시사한다
- F6의 504가 여러 UA에서 발생한 것으로 보아, **「모바일 한정」이라기보다 「frontend 도메인 경유의 WS 접속 전반이 실패」하고 있을 가능성이 높다**. 보고자가 PC에서는 성공한다고 인식하는 이유를 Phase 3에서 설명해야 한다(오래된 캐시, 자체 fallback 동작, 다른 경로의 hook, PC에서도 실제로는 실패했으나 보고 누락 중 하나)
- 과거 사례 `docs/work/bug/2026/20260518-websocket-speech-recognition-timeout.md`(`app2-entry-interview-prod`에서 `app.` → `api.` 전환 시 `api.*`용 host_rule 미추가)와 **거울상 같은 패턴**으로 보인다. 이번에는 「Cloud Run 직접 URL → `app.` 전환 + app1-gcp-infra의 LB host_rule이 bare 도메인(`interview-practice.service1.app0.example`)뿐이라 `app.` 서브도메인으로의 라우팅이 정비되지 않음」

## 4. 코드 조사 결과(Phase 3)

### 4.1 PC와 모바일의 분기 지점(코드)

**해당 파일**: `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts:159–181`  
**함수**: `initializeWebSocket()` 안의 WS URL 결정 로직

PR #4057에서 모바일판 hook에 적용된 차분(`git diff origin/live_production_service1~1..origin/live_production_service1`로 확인):

```diff
-} else if (currentHost === 'app.interview-practice.service1.app0.example') {
-  // service1 취업 준비 운영 환경
-  wsUrl = 'wss://api-service1-production-100000000013.asia-northeast1.run.app';
...(다른 브랜드 분도 동일)
+} else if (FRONTEND_DOMAIN_PRODUCTION_HOSTS.includes(currentHost)) {
+  // Service2 / service1 취업 준비 / AI 면접 운영 환경 - frontend 도메인 경유
+  const protocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
+  wsUrl = `${protocol}//${currentHost}`;  // → wss://app.interview-practice.service1.app0.example
```

PC판 hook(`src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts`)을 확인한 결과, **PR #4057 이전부터 동일한 `FRONTEND_DOMAIN_PRODUCTION_HOSTS` 로직**을 사용하고 있었다. PR #4057에서 모바일판이 PC판과 같은 코드로 맞춰진 형태다.

| | PC판(PR #4057 전후 모두 변화 없음) | 모바일판(PR #4057 전) | 모바일판(PR #4057 후) |
|---|---|---|---|
| WS 접속 대상 | `wss://app.interview-practice.service1.app0.example` | `wss://api-service1-production-100000000013.asia-northeast1.run.app` | `wss://app.interview-practice.service1.app0.example` |
| LB 경유 | 있음(단, path_rule이 없어 web Cloud Run으로 감) | 없음(Cloud Run 직접) | 있음(위와 같음) |

### 4.2 인프라 쪽 확인(host_rule의 호스트 불일치)

**해당 파일**: `/Users/dev1/work/app1-gcp-infra/environments/production-service1/main.tf:714–738`

`loadbalancer` 모듈 호출을 자세히 살펴보니 `host_rules`는 전달되고 있고 `path_rules`도 정의되어 있다. 다만 `hosts`에 지정된 도메인이 문제다.

```hcl
module "loadbalancer" {
  source              = "../../modules/load-balancer"
  ...
  cloudrun_service_id = module.cloud_armor.cloudrun_service_id
  ...
  host_rules = [
    {
      hosts           = [var.main_domain]              # = ["interview-practice.service1.app0.example"]
      path_matcher    = "app-frontend"
      backend_service = module.cloud_armor.cloudrun_service_id
      path_rules = [
        {
          paths   = ["/v2/ws/*", "/ws/*"]
          service = google_compute_backend_service.api_websocket.id
        }
      ]
    }
  ]
}
```

`terraform.tfvars`에 `main_domain = "interview-practice.service1.app0.example"`로 정의되어 있으므로, URL Map의 `host_rule`은 bare 도메인만 대상으로 한다.

- `hosts = ["interview-practice.service1.app0.example"]` ← `app.` 접두사 없음
- `hosts = ["app.interview-practice.service1.app0.example"]` ← **이 host_rule이 존재하지 않는다**

`modules/load-balancer/main.tf`의 `google_compute_url_map`은 다음과 같다.
- `default_service` = web Cloud Run (`web-service1-production`)
- `host_rule` + `path_matcher` + `path_rule`은 `var.host_rules`에서 동적으로 전개(`dynamic` 블록)

`path_rule`의 `dynamic "path_rule"` 블록도 구현되어 있으며, `/ws/*`를 api Cloud Run으로 보내는 설정은 `hosts`가 일치하면 정상적으로 동작하도록 설계되어 있다.

**문제**: 브라우저는 `wss://app.interview-practice.service1.app0.example/ws/...`에 접속하지만, URL Map의 host_rule은 `interview-practice.service1.app0.example`(bare 도메인)만 가지고 있다. `app.interview-practice.service1.app0.example`은 host_rule에 **매칭되지 않아** `default_service`(= web Cloud Run)로 전달된다.

`dns` 모듈에서는 `app.${var.subdomain}`의 A 레코드와 SSL 인증서가 설정되어 있으므로(`modules/dns/main.tf:24-32, 49`) TLS 핸드셰이크는 성공하지만, URL Map에서 백엔드로 올바르게 라우팅되지 않는다.

`google_compute_backend_service.api_websocket`(main.tf:697–712)은 정의되어 있어 이론상 api Cloud Run으로의 전달 대상으로 준비되어 있으나, `app.` 도메인의 host_rule이 없어 브라우저 요청에는 사용되지 않는다.

#### app2 production-entry-interview와의 비교(동작 중인 레퍼런스)

**`app2-gcp-infra/environments/production-entry-interview/main.tf:1004-1039`**의 `module "loadbalancer"` 호출은 app1 service1과 구조가 같고 `hosts` 지정만 다르다.

| 항목 | app1 production-service1(장애 중) | app2 production-entry-interview(동작 중) |
|---|---|---|
| `hosts` | `[var.main_domain]` = `["interview-practice.service1.app0.example"]` | `["app.${var.main_domain}"]` = `["app.entry-interview.app0.example"]` |
| `path_rules` | `["/v2/ws/*", "/ws/*"] → api_websocket` | `["/v2/ws/*", "/ws/*"] → api_websocket` |
| `api_websocket.protocol` | `HTTPS`(`timeout_sec` 미지정 = 기본값 30초) | `HTTPS`(`timeout_sec` 미지정 = 기본값 30초) |
| `api_websocket.log_config` | `enable=true, sample_rate=1.0` | `enable=true, sample_rate=1.0` |
| `modules/load-balancer/main.tf` | `dynamic "path_rule"` 구현 완료 | `dynamic "path_rule"` 구현 완료(같은 파일) |

app2 운영은 `hosts = ["app.entry-interview.app0.example"]`로 브라우저가 접속하는 `app.` 서브도메인과 host_rule이 일치하므로, `/ws/*`가 `api_websocket` backend_service(= api Cloud Run)로 올바르게 전달된다.

app1 service1 운영을 고치는 데 필요한 변경은 1줄이다: `hosts = [var.main_domain]` → `hosts = ["app.${var.main_domain}"]`.

참고로 두 환경 모두 `api_websocket` backend_service에 `timeout_sec`이 **명시되어 있지 않다**(기본값 30초). WS 세션이 30초를 넘으면 LB 쪽에서 타임아웃될 가능성이 있지만, app2 운영에서는 같은 설정으로 동작한 실적이 있으므로 이번 건(접속이 아예 성립하지 않는 504 / 300초)의 직접 원인은 아니다. 장시간 세션 대응으로 `timeout_sec = 3600`으로 올리는 것은 별도로 권장한다.

#### frontend hook 버그 최종 확인

PR #4057에서 변경된 6개 파일 전부의 WS URL 조립 로직:

```typescript
const protocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
wsUrl = `${protocol}//${currentHost}`;
// → wss://app.interview-practice.service1.app0.example
```

접속 경로(`/ws/speech_recognition/stream`)는 별도로 `getSttWebSocketPath(sttVersion)`에서 조립되며 `new WebSocket(wsUrl + path)` 형태로 결합된다(`src/types/stt-version.ts:82` 부근). URL 조립 자체에는 버그가 없다. 인프라 쪽에서 `hosts`에 `app.`을 포함한 host_rule이 설정되면 이 hook 코드는 정상 동작한다.

### 4.3 접속 실패 메커니즘

1. PR #4057 머지 후, 모바일 브라우저가 `wss://app.interview-practice.service1.app0.example/ws/speech_recognition/stream`에 WS Upgrade 요청을 보낸다
2. GCP 외부 LB가 수신. URL Map의 host_rule은 `hosts = ["interview-practice.service1.app0.example"]`뿐이라 `"app."` 서브도메인에 매칭되지 않음 → `default_service`(= web Cloud Run)로 전달
3. web Cloud Run(Next.js)에는 `/ws/speech_recognition/stream`의 WebSocket 핸들러가 없다(`next.config.mjs`에 rewrites/proxy 설정 없음, `src/app/`에 `/ws/` 라우트 핸들러 없음). 접속을 보류하다가 결국 300초에 Cloud Run timeout → 504 반환
4. 브라우저의 `WebSocket` 객체는 CONNECTING 상태 그대로다. 프런트엔드의 10초 타임아웃 타이머(`use-speech-to-text.hook.ts:197–204`)가 먼저 발동해 「readyState: 0인 채 10초 타임아웃」 로그를 출력

PC가 동작하는 이유: PC판 hook은 PR #4057 이전부터 같은 `wss://app.interview-practice.service1.app0.example`을 사용하고 있어, 마찬가지로 web Cloud Run에 도달해 504가 된다. 그러나 「PC에서는 문제없음」이라는 보고는 PC에서의 실제 WS 접속 성공을 로그로 확인하지 못했다(§3.10의 미확정 사항). 과거 사례 `docs/work/bug/2026/20260518-websocket-speech-recognition-timeout.md`에서도 같은 구조의 문제(`app2-entry-interview-prod`에서 path_rule 미추가)가 발생했다.

### 4.4 영향 범위

- **호출하는 쪽**: `src/components/contents/interview-screen-mobile/` 하위의 면접 화면 컴포넌트(`useSpeechToText`를 호출하는 컴포넌트)
- **호출 대상**: `getSttWebSocketPath`(`src/types/stt-version.ts:82`), `useMediaStream`(`src/hooks/use-media-stream.ts`)
- **파급되는 기능**:
  - `/v3/interview/mobile/focused/[type]/[sessionId]` 전체 라우트(이번 건의 URL 경로)
  - `/v2/interview/mobile/focused/[type]/[sessionId]` 다른 모바일 경로
  - PC판 hook도 마찬가지로 `wss://app.interview-practice.service1.app0.example`에 접속하므로, PC에서도 WS가 실패하고 있을 가능성이 있다
  - Service2(`app.service2.service1.app0.example`), AI 면접(`app.entry-interview.app0.example`)도 `FRONTEND_DOMAIN_PRODUCTION_HOSTS`에 포함되어 있어 같은 영향을 받을 가능성이 있다(각 인프라의 `host_rules` 설정에 따라 다름)

## 5. 근본 원인

**`app1-gcp-infra/environments/production-service1/main.tf:725-737`의 `module "loadbalancer"` 호출에서 `host_rules[0].hosts = [var.main_domain]` = `["interview-practice.service1.app0.example"]`(bare 도메인)로 되어 있어, 브라우저가 접속하는 `"app.interview-practice.service1.app0.example"`이 이 host_rule에 일치하지 않는다.**

그 결과 `/ws/*`의 path_rule이 동작하지 않고, LB는 `default_service`(= web Cloud Run `web-service1-production`)로 요청을 전달한다. Next.js에는 `/ws/speech_recognition/stream`의 WebSocket 핸들러가 없어 접속이 성립하지 않고, 300초 후에 504를 반환한다.

PR #4057(2026-05-21 08:10 JST)로 모바일판 `use-speech-to-text.hook.ts`의 WS 접속 대상이 「Cloud Run 직접 URL(`wss://api-service1-production-...run.app`)」에서 「frontend 도메인 경유(`wss://app.interview-practice.service1.app0.example`)」로 전환된 순간 증상이 드러났다. 그 이전부터 PC판 hook은 같은 `app.` 도메인을 사용하고 있었지만(PC에서도 path_rule이 동작하지 않는 같은 상태), 「PC에서는 문제없음」이라는 보고의 근거(PC의 WS 접속 성공 로그)는 직접 확인되지 않았다.

**동작 중인 레퍼런스와의 차분(1줄)**:

| | app1 production-service1(장애 중) | app2 production-entry-interview(동작 중) |
|---|---|---|
| `hosts`(main.tf:726) | `[var.main_domain]` = `["interview-practice.service1.app0.example"]` | `["app.${var.main_domain}"]` = `["app.entry-interview.app0.example"]` |

app2에서는 `hosts`에 `"app."` 접두사가 있어 path_rule이 유효하게 동작하고, `/ws/*`가 api Cloud Run으로 전달된다. app1 service1의 수정은 `main.tf:726` 1줄뿐이다.

`api_websocket_neg`·`google_compute_backend_service.api_websocket`·`modules/load-balancer`의 `dynamic "path_rule"` 구현은 모두 app1 service1 운영에도 존재한다. 새 리소스를 추가로 만들 필요는 없다.

## 6. 수정 방침

### 방침 A(가장 빠름·임시 대응): 모바일판을 Cloud Run 직접 URL로 되돌리기

**대상 파일**: `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts`

`initializeWebSocket()`의 WS URL 결정 로직에서 `app.interview-practice.service1.app0.example` 분기를 PR #4057 이전의 `wss://api-service1-production-100000000013.asia-northeast1.run.app`으로 되돌린다.

- 장점: 프런트만 변경해 모바일을 가장 빨리 복구
- 단점: Cloud Run 직접 URL 하드코딩이 남는다. PC판 hook은 변경 대상이 아니므로 PC에서도 WS가 실패하고 있다면 해소되지 않는다

### 방침 B(근본 대처): app1-gcp-infra의 host_rules를 `app.` 도메인으로 수정하기

**대상 파일**: `/Users/dev1/work/app1-gcp-infra/environments/production-service1/main.tf:726`

변경 내용(1줄):

```hcl
# 변경 전
hosts = [var.main_domain]

# 변경 후(app2 production-entry-interview의 main.tf:1029와 같은 패턴)
hosts = ["app.${var.main_domain}"]
```

**추가 권장**: `google_compute_backend_service.api_websocket`(main.tf:697–712)에 `timeout_sec = 3600`을 추가한다. 현재는 미지정(기본값 30초)이라 장시간 WS 세션이 있으면 LB 쪽에서 타임아웃될 가능성이 있다. app2 production-entry-interview도 같은 상태이므로 두 환경을 함께 대처하는 것이 바람직하다.

**모듈 쪽 변경은 불필요**: `modules/load-balancer/main.tf`의 `dynamic "path_rule"` 구현·`modules/dns/main.tf`의 `app.${var.subdomain}` A 레코드·SSL 인증서는 모두 기존 것이 동작하고 있다.

- 장점: 인프라가 올바른 구조가 되어 PC·모바일 모두 LB 경유 WS가 동작한다
- 단점: Terraform apply와 LB의 URL Map 반영(몇 분 정도)이 필요
- 주의: `load-balancer` 모듈 본체는 변경하지 않으므로 다른 환경으로의 파급은 없다. 다만 `hosts` 변경으로 `"interview-practice.service1.app0.example"` bare 도메인의 라우팅이 `default_service`(web Cloud Run)가 된다는 점을 확인할 것(보통은 문제없지만, bare 도메인으로 직접 접근하는 경우가 있다면 host_rule을 별도로 추가한다)

### 방침 C(권장): 방침 A로 즉시 임시 대응 → 방침 B로 근본 대처

모바일 복구는 방침 A(프런트 변경만)로 가장 빠르게 대응하고, 인프라 수정(방침 B) 완료 후 프런트를 다시 LB 경유로 통일한다.

---

## 7. 수정 구현 결과(Phase 4)

사용자 판단: **방침 B 채택(frontend는 건드리지 않고 `app1-gcp-infra`만 수정) + Service2 수평 전개를 같은 PR에 포함**.

최종 PR: [company1/app1-gcp-infra#401](https://github.com/company1/app1-gcp-infra/pull/401)

### 7.1 실제 수정 차분

#### 7.1.1 `environments/production-service1/main.tf`

`host_rules`의 bare→app 접두사 수정뿐(727행).

```diff
   host_rules = [
     {
-      hosts           = [var.main_domain]
+      hosts           = ["app.${var.main_domain}"]
       path_matcher    = "app-frontend"
       backend_service = module.cloud_armor.cloudrun_service_id
       path_rules = [
```

추가로 `environments/production-service1/.terraform.lock.hcl`에 `hashicorp/archive` 2.8.0이 `terraform init` 실행 시 자동 추가됐다(모듈 쪽 의존성 반영, 기능 차분 없음).

#### 7.1.2 `environments/production-service2/main.tf`(Service2 수평 전개)

Service2 운영에도 같은 bare 도메인 문제가 있었으므로 같은 PR에 포함해 수정(host_rules 553행).

```diff
   host_rules = [
     {
-      hosts           = [var.main_domain]
+      hosts           = ["app.${var.main_domain}"]
       path_matcher    = "app-frontend"
```

#### 7.1.3 한 번 넣었다가 revert한 변경: `api_websocket`의 `timeout_sec = 3600`

`google_compute_backend_service.api_websocket`에 `timeout_sec = 3600`을 추가해 장시간 WS 세션에 대응하는 안을 처음 커밋에 포함했으나, `terraform apply` 때 아래 오류로 실패해 **두 환경 모두에서 삭제**했다.

```
Error 400: Invalid value for field 'resource.timeoutSec': '3600'.
Timeout sec is not supported for a backend service with Serverless
network endpoint groups., invalid
```

**사실**: Cloud Run을 backend로 하는 Serverless NEG에서는 LB의 `timeout_sec` 필드를 설정할 수 없다. WS / HTTP의 타임아웃은 Cloud Run 쪽(`google_cloud_run_v2_service.template.timeout`)에서 제어한다. app2 production-entry-interview 쪽에도 `timeout_sec`이 없었던 이유가 이것이다.

→ 결과적으로 **PR 내용은 `host_rules`의 `app.` 접두사 수정뿐**이다.

### 7.2 품질 게이트

- 수정 대상 파일: `environments/production-service1/main.tf`, `environments/production-service2/main.tf`, `environments/production-service1/.terraform.lock.hcl`
- 수정은 `terraform fmt` 준수(기존 스타일과 같은 들여쓰기·키 정렬)
- `terraform apply`로 `host_rules` 변경이 성공하는 것은 운영 쪽에서 실행해 확인 완료

### 7.3 수평 전개 대응 현황

| 환경 | 저장소 | 상태 |
|---|---|---|
| service1 운영 | `app1-gcp-infra/environments/production-service1/` | **이 PR에서 수정 완료** |
| Service2 운영 | `app1-gcp-infra/environments/production-service2/` | **이 PR에서 수정 완료** |
| AI 면접 운영(app2-entry-interview-prod) | `app2-gcp-infra/environments/production-entry-interview/` | 이미 `hosts = ["app.${var.main_domain}"]` 적용됨(영향 없음) |

### 7.4 향후 메모(다음번 이후의 사고 방지)

- Cloud Run backend(Serverless NEG)를 가진 `google_compute_backend_service`에는 `timeout_sec`을 설정할 수 없다. WS 타임아웃을 늘리려면 Cloud Run service 쪽의 `timeout`을 설정한다.
