# 운영 web Cloud Run 에러 집계(2026-06-07)

## 개요

| 항목             | 내용                                                           |
| ---------------- | -------------------------------------------------------------- |
| 대상 프로젝트 | `app2-entry-interview-prod`                                  |
| 대상 서비스     | `web-entry-interview-production`(Cloud Run / 지원자 프런트) |
| 집계 기간         | 2026-06-07 00:00:00 ~ 2026-06-08 00:00:00(JST)              |
| 추출 조건         | `severity >= ERROR`                                            |
| 총건수           | **675건**                                                     |
| 로그 소스       | `gcloud logging read`(`.claude/skills/log-collection`)       |

로그는 3개 계층(① 서버 사이드 앱 stdout/stderr, ② HTTP 5xx 요청 로그, ③ 클라이언트가 보낸 에러 로그)으로 나뉜다. 아래에서 계층별로 집계한다.

---

## ① 서버 사이드 앱 에러(textPayload | 306건)

NextAuth / SSR에서 비롯된 스택 트레이스. 대부분은 로그인 실패이며 시스템 이상이 아니다.

| 건수 | 에러 메시지                                                                                    | 종류                                      |
| ---: | --------------------------------------------------------------------------------------------------- | ----------------------------------------- |
|  301 | `NotAuthorizedException: Incorrect username or password.`                                           | 로그인 실패(Cognito·사용자 입력 기인) |
|    2 | `PasswordResetRequiredException: Password reset required for the user`                              | 비밀번호 재설정 요청                      |
|    2 | `Error: Failed to find Server Action "x". This request might be from an older or newer deployment.` | 배포 세대 불일치(오래된 탭/캐시)  |
|    1 | `ReferenceError: window is not defined`                                                             | SSR 시의 `window` 참조                    |

---

## ② HTTP 5xx 응답(request logs | 97건)

거의 전부가 `ai-backend`로의 프록시를 경유한 500 / 504. web 쪽이 아니라 백엔드의 처리 지연·실패가 주원인.

| 건수 | status | 엔드포인트                                      |
| ---: | -----: | --------------------------------------------------- |
|   40 |    500 | `POST /api/ai-backend/api/synthesize_speech`        |
|   23 |    504 | `POST /api/ai-backend/api/interview_response`       |
|   13 |    500 | `POST /api/ai-backend/api/quality-monitor/quality`  |
|    9 |    504 | `POST /api/ai-backend/api/feedback_report/generate` |
|    4 |    504 | `POST /api/ai-backend/api/interview_summary`        |
|    3 |    500 | `POST /api/ai-backend/api/interview_response`       |
|    2 |    500 | `GET /api/feedback/{id}/report-status`              |
|    1 |    503 | `POST /api/ai-backend/api/synthesize_speech`        |
|    1 |    500 | `POST /api/upload-video-chunk`                      |
|    1 |    500 | `POST /api/ai-backend/api/feedback_report/generate` |

---

## ③ 클라이언트가 보낸 에러 로그(action-log / user-action | 272건)

브라우저에서 보낸 구조화 로그. `action_type: error`(247건)와 `dialogue-request-error`(25건). 카메라/디바이스 관련과 MediaPipe 가상 배경 WASM 크래시가 대부분을 차지한다.

### action_type = error(247건)

| 건수 | 에러 메시지                                                                    | 카테고리                  |
| ---: | ----------------------------------------------------------------------------------- | ------------------------- |
|   48 | `Requested device not found`                                                        | 카메라/마이크(단말 쪽)  |
|   35 | `Could not start video source`                                                      | 카메라 기동 실패            |
|   29 | `Uncaught Error: Minified React error #419`(Suspense 중단)                        | React                     |
|   24 | `Timeout starting video source`                                                     | 카메라 기동 타임아웃    |
|   23 | `Permission denied by system`                                                       | 권한(OS/브라우저)      |
|   19 | `memory access out of bounds`                                                       | MediaPipe WASM 크래시 |
|   19 | `Aborted(native code called abort())`                                               | MediaPipe WASM 크래시 |
|   16 | `Aborted(Module.arguments has been replaced ...)`                                   | MediaPipe WASM 크래시 |
|   11 | `Device in use`                                                                     | 다른 앱이 카메라를 점유    |
|    8 | `Permission denied`                                                                 | 권한                      |
|    6 | `The request is not allowed by the user agent or the platform ...`                  | 권한/컨텍스트        |
|    3 | `Failed to execute 'createImageBitmap' on 'Window': The image source's width is 0.` | 영상 프레임              |
|    2 | `Permission dismissed`                                                              | 권한                      |
|    2 | `Failed to fetch`                                                                   | 통신                      |
|    1 | `Script error.`                                                                     | 불명(크로스 오리진)    |
|    1 | `Loading chunk 1217 failed.`                                                        | 청크 로드 실패      |

### action_type = dialogue-request-error(25건)

모두 `interview_response` 대상의 통신 실패. ②의 504 그룹과 대응한다.

| 건수 |          statusCode | 엔드포인트                            |
| ---: | ------------------: | ----------------------------------------- |
|   20 |                 504 | `/api/ai-backend/api/interview_response/` |
|    3 |                 500 | `/api/ai-backend/api/interview_response/` |
|    2 | 0(타임아웃 등) | `/api/ai-backend/api/interview_response/` |

---

## 시계열 분포(1시간 단위·UTC)

| 시각(UTC)      | 건수 |
| ---------------- | ---: |
| 2026-06-06 15:00 |    4 |
| 2026-06-06 16:00 |    5 |
| 2026-06-06 18:00 |    1 |
| 2026-06-06 20:00 |    1 |
| 2026-06-06 21:00 |    2 |
| 2026-06-06 22:00 |    5 |
| 2026-06-06 23:00 |    2 |
| 2026-06-07 00:00 |   18 |
| 2026-06-07 01:00 |   50 |
| 2026-06-07 02:00 |   29 |
| 2026-06-07 03:00 |   44 |
| 2026-06-07 04:00 |   44 |
| 2026-06-07 05:00 |   68 |
| 2026-06-07 06:00 |   61 |
| 2026-06-07 07:00 |   69 |
| 2026-06-07 08:00 |   74 |
| 2026-06-07 09:00 |   54 |
| 2026-06-07 10:00 |   56 |
| 2026-06-07 11:00 |   64 |
| 2026-06-07 12:00 |   24 |

※ JST 00:00 = UTC 전날 15:00. 낮 시간대(JST 14~21시)에 집중.

---

## 착안점

- **MediaPipe WASM 크래시 총 54건**(`memory access out of bounds` / `Aborted(...)`)은, 최근 머지한 지혈 PR **#4262 「면접 화면의 가상 배경 WASM 크래시를 지혈(MediaPipe CDN 버전 고정 + fallback)」**(commit `4dc82db67`)이 대상으로 삼은 현상 그 자체. 당일분 로그에는 **수정 배포가 반영되기 전 시간대가 포함되었을 가능성**이 있으므로, 배포 반영 시각과 대조하면 효과를 확인할 수 있다.
- **②의 backend 5xx 그룹**(`synthesize_speech` 500·`interview_response` 504)은 web 쪽이 아니라 **ai-backend의 처리 실패/지연**. 심층 조사에는 `api` 카테고리로 같은 시간대의 로그를 가져와야 한다.
- **①의 `NotAuthorizedException` 301건**은 일반적인 로그인 실패(사용자 입력 기인)이며 시스템 이상이 아니다.
- ③의 카메라/디바이스 계열 에러(`Requested device not found` / `Could not start video source` / `Permission denied by system` 등)는 단말·브라우저 권한 기인이 중심이며, 반드시 앱 결함이라고는 할 수 없다. 발생 단말·브라우저의 경향 파악이 다음 논점.

---

## 다음 액션 후보

- [ ] **ai-backend(`api` 카테고리)의 같은 시간대 로그 취득**으로 ②의 5xx 원인을 특정한다.
- [ ] **MediaPipe 크래시가 #4262 배포 후 수습되었는지**를 시계열로 확인한다.
- [ ] 카메라/디바이스 계열 에러의 **단말·브라우저별 경향**을 집계하고, UI 개선의 필요 여부를 판단한다.

---

## 보충 조사 A: 릴리스 후 에러 분석(rev 00313 / 2026-06-07 21:40 JST 반영)

릴리스 직후~직근 1시간(21:00~22:50 JST, 총 69건)을 리비전·인스턴스 ID 단위로 분석한 결과.

### 릴리스 특정

| 구분         | 리비전                                 | 생성 시각(JST)       | 이미지            |
| ------------ | ------------------------------------------ | ------------------- | ------------------- |
| 이번 릴리스 | `web-entry-interview-production-00313-477` | 2026-06-07 21:40:21 | `4b7dc151…`(신규) |
| 직전         | `web-entry-interview-production-00312-qbx` | 2026-06-07 19:51    | `df3e57ff…`         |

### 결론: 릴리스는 성공·새로운 회귀 없음

- 발생률: 릴리스 전 **0.70건/분**(28건/40분) → 릴리스 후 **0.61건/분**(41건/67분). 스파이크 없음, 오히려 소폭 감소.
- **MediaPipe WASM 크래시 지혈**: 같은 시간대에서 릴리스 전(00312) **6건** → 릴리스 후(00313) **0건**. rev 00313 = PR #4262의 운영 반영이며, 의도대로 수습.
- **인스턴스 ID 분포는 정상**: 에러는 약 20개 인스턴스에 1~6건씩 분산. 특정 인스턴스의 크래시 루프 없음.

### 릴리스 후 41건의 내역

| 분류                       | 내용                                                                                        | 평가                                                               |
| -------------------------- | ------------------------------------------------------------------------------------------- | ------------------------------------------------------------------ |
| 평상시 노이즈                 | `NotAuthorizedException` 17 / 카메라 계열 5 / backend 5xx 6 / React #419 4                     | 이상 없음(web 기인이 아닌 것 포함)                                 |
| 배포 세대 불일치(일시적) | `Cannot read properties of undefined (reading 'call')` 2 / `Failed to find Server Action` 1 | 배포 직후 오래된 청크를 붙잡은 클라이언트. 새로고침으로 자연 회복 |
| 기존의 잠재 버그             | `window is not defined` @ `/verify-email/sent` 3                                            | **이번 릴리스 기인이 아님**                                               |

- `window is not defined`는 릴리스 전 04:33 JST(구 rev 00311)에도 같은 스택으로 이미 발생했다. `/verify-email/sent`의 기존 잠재 SSR 버그(별도 대응 후보).

---

## 보충 조사 B: MediaPipe WASM 크래시의 발생 시기·고유 사용자 분석

대상 3종: `memory access out of bounds` / `Aborted(native code called abort())` / `Aborted(Module.arguments...)`(모두 `selfie_segmentation`=배경 흐림 WASM의 크래시). 검출은 `selfie_segmentation` 전문 검색(같은 계열의 `createImageBitmap` 실패도 포함).

### 발생 시작: 2026-05-22(17:26 JST)가 시작점

| 확인 항목                  | 결과                                                                                                                  |
| ------------------------- | --------------------------------------------------------------------------------------------------------------------- |
| 가장 오래된 발생                | **2026-05-22 08:26 UTC(17:26 JST)**, company=`company14`                                                                |
| 직전 2주간(05-08~05-21) | **0건**(보존 기간 안에 깨끗한 무발생 기간) → 진짜 발생 시작                                                             |
| 로그 기록 시작일 가능성      | **배제 완료**. 전역 에러 포착(`action-log-provider.tsx`의 `error`/`unhandledrejection`)은 2025-11-06부터 가동 |
| 기능의 신구                | 배경 흐림(`video-box.tsx`)은 2024-08-08부터 있던 옛 기능. 신규 추가가 아님                                             |

### 30일 분포(총 83건 / 고유 사용자 35명) — 기업별

| 기업          |   건수 | 고유 사용자 |
| ------------- | -----: | ---------------: |
| company20         |     63 |             28명 |
| company39     |      6 |              3명 |
| company1      |      6 |              1명 |
| company14(최초 발생) |      4 |              1명 |
| company11      |      2 |              1명 |
| company32       |      2 |              1명 |
| **합계**      | **83** |         **35명** |

> 기업별 고유 사용자의 합계(28+3+1+1+1+1) = 35 = 전체. 기업에 걸쳐 있는 사용자는 0.

### 30일 분포 — 일별(UTC)

| 날짜(UTC) | 기업                  |   건수 | 고유 사용자 |
| --------- | --------------------- | -----: | ---------------: |
| 05-22     | company14(최초 발생)         |      4 |              1명 |
| 05-23     | company39             |      2 |              1명 |
| 05-24     | company39             |      2 |              1명 |
| 05-25     | company39 / company1  |      4 |              2명 |
| 05-26     | company20                 |      2 |              1명 |
| 05-27     | company1              |      2 |              1명 |
| 06-03     | company11              |      2 |              1명 |
| 06-04     | company1              |      2 |              1명 |
| 06-05     | company20                 |      2 |              1명 |
| 06-06     | company32 / company20       |      4 |              2명 |
| **06-07** | **company20(당일 급증)** | **57** |         **25명** |

### 원인의 성격: 특정 기업의 버그가 아니라 「브라우저 환경에 기인한 잠재 크래시」

- 시작점~산발기(05-22~06-06)에는 company14 / company39 / company1 / company11 / company32 / company20으로 **여러 기업에 하루 1~2명씩** 분산 → 단일 기업의 데이터 부정합이 아니다.
- 브라우저는 **Chromium 148/149(Edge/Chrome)가 대부분**(Edge149=31, Chrome149=20, Chrome148=20 …).
- **오래되고 유지보수되지 않는 `@mediapipe/selfie_segmentation@0.1` WASM이 Chromium 148/149 세대에서 불안정해진**, 광범위한 환경 기인 크래시로 추정.
- **당일 06-07에 company20의 대규모 면접 배치**(Windows + Edge/Chrome149 + Intel Iris Xe GPU 등)에서 25명·57건으로 표면화.
- **21:40 릴리스(PR #4262: CDN 버전 고정 + fallback) 이후는 0건**.

> ※ Cloud Logging 보존 기간은 약 30일. 05-08 이전은 확인 불가(다만 05-08~05-21이 명확히 0건이므로 05-22 시작점의 신뢰도는 높다).

---

## 보충 조사 C: 카메라 계열 3개 에러의 고유 사용자 분석(당일 전건)

| 에러                        |    건수 | 고유 사용자 |
| ----------------------------- | ------: | ---------------: |
| Requested device not found    |      48 |             13명 |
| Could not start video source  |      35 |             11명 |
| Timeout starting video source |      24 |              6명 |
| **3종 합산(중복 제외)**       | **107** |         **27명** |

- 종류별 고유 사용자의 합계(13+11+6=30)가 합산 27명보다 많은 것은 **약 3명이 여러 종류에 걸쳐 발생**했기 때문.
- **107건은 소수의 다발 재시도가 건수를 끌어올린 것**: 절반인 12명은 1회뿐. 반면 상위 2명이 각 14회, 상위 6명(9회 이상)이 약 75건. 카메라를 찾지 못하거나 기동할 수 없는 상황에서 화면 내 재시도를 반복한 결과.
- 기업 내역(고유 사용자): **company20 26명 / company18 1명**. MediaPipe 크래시 급증과 마찬가지로 **당일의 company20 면접 배치에 집중**.
- 전건에 `user_id`가 있으며(로그인리스 응시는 0), `user_id` 기준으로 중복을 제거.

> 위 카메라 계열 에러는 MediaPipe 크래시(배경 흐림 WASM)와 연쇄되어 있을 가능성이 있다(WASM 크래시 → 카메라 스트림 정지 → "Could not start video source" 등).

---

## 보충(재취득 절차)

```bash
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-06-07T00:00:00+09:00" "2026-06-08T00:00:00+09:00" 'severity>="ERROR"'
```

원본 로그(가공하지 않은 JSON)는 `.claude/logs/`에 저장(`.gitignore`로 제외).
