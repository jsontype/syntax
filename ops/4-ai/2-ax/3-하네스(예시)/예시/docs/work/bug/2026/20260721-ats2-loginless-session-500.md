# ats2 연계 loginless 세션 생성 API의 500 에러 다발 의심

운영 알림에서 `POST /api/ats/ats2/loginless/session`이 500을 반환한 것을 감지했고, 사내 구성원에게서 「ats2 연계 관련 에러가 최근 많이 나오는데, 사내 테스트인지 원인을 조사해 달라」는 보고가 있었다. 개별 사용자의 결함이 아니라, 에러의 규모·분포·원인(사내 테스트인지 실제 이용 기인인지)을 확인하기 위한 조사.

- **발견일**: 2026-07-21
- **대상 기업**: 불명(company_code는 로그 조사에서 특정 예정)
- **환경**: production (`https://app.entry-interview.app0.example`)
- **재현 URL**: `POST http://app.entry-interview.app0.example/api/ats/ats2/loginless/session`
- **URL 공유일**: 해당 없음
- **발생 일시**: 2026-07-21T12:41:39+09:00(Slack 알림 발보 시각. 최근 다발 의심이므로 실제 발생 범위는 로그 조사에서 특정 예정)
- **대상 사용자**: 불명(개별 사용자·세션은 미특정. 이번에는 규모 파악이 목적)
- **디바이스**: 불명(서버 사이드 API 에러라 해당 없음. User-Agent 등은 후속 로그 조사에서 확인 예정)
- **표시 에러/증상**: `POST /api/ats/ats2/loginless/session`이 500을 반환한다(Slack 알림에는 에러 메시지 본문 없음)

---

## 1. 문의 내용(원문)

**Slack 알림(#운영 알림 채널 C0000000002)**

> [production] Cloud Run Service ERROR
> Service: web-entry-interview-production（region: asia-northeast1）
> Time: 2026-07-21 12:41:39 JST
> Request: POST http://app.entry-interview.app0.example/api/ats/ats2/loginless/session -> 500（no message）

**사용자 보고(사내 구성원의 1차 정보)**

> 최근 ats2 연계 관련 에러가 많이 나오고 있다. 이거 사내 테스트인가? 원인을 조사해 달라

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장                                                         | 시도 단말·회선                                         | 결과                                                                                 |
| ------------------------------------------------------------ | ------------------------------------------------------ | ------------------------------------------------------------------------------------ |
| Slack 알림(자동 발보, #운영 알림 채널) | Cloud Run `web-entry-interview-production`(운영 모니터링) | ❌ 2026-07-21 12:41:39 JST에 `POST /api/ats/ats2/loginless/session`이 500         |
| 보고자(사내 구성원)                                       | 불명(ats2 연계 로그를 눈으로 확인한 것으로 추측)           | ❌ 최근 ats2 연계 관련 에러가 다발하고 있다고 보고. 사내 테스트인지 실제 이용 기인인지 미판별 |

### 2.2 성공/실패의 차이(해당하는 경우)

현시점에서 성공 사례(다른 기업·다른 엔드포인트 등) 보고는 없으며, 차이 정보 없음(생략).

### 2.3 로그 조사로 밝혀야 할 사항(이번 조사의 범위)

아래는 현시점에서 「불명」이지만, 정보 부족으로 반려할 대상이 아니라 후속 log-collector의 로그 집계로 밝혀야 할 조사 대상 그 자체다.

- 발생 시각의 상세 분포(12:41:39 전후뿐인지, 최근 어느 범위까지 다발하고 있는지)
- 발생 건수·빈도(사내 테스트에 의한 연속 액세스인지, 실제 이용 트래픽인지)
- 대상 기업(company_code)·대상 job 특정
- 에러 응답 상세(500의 내역·스택 트레이스·호출원 ATS 측 식별 정보)
- 요청 출처(User-Agent·IP·Referer 등 사내 테스트 판별의 단서)

---

## 3. 타임라인·집계 로그(집계 조사)

### 3.1 참조한 로그 소스

- **증상 카테고리**: 서버 에러(500 다발) + 규모·분포 집계
- **취득 카테고리**: `web`(Cloud Run: `web-entry-interview-production`), `network`(HTTP Load Balancer)
- **대상 경로**: `/api/ats/ats2/loginless/session`(`/api/ats/ats2/*` 전체로 필터링했지만 해당하는 것은 이 경로뿐)

**network(HTTP LB)에 대해**: `resource.type="http_load_balancer"` 쿼리는 필터가 있든 없든 모두 **0건**이었다(아래 3.2의 쿼리 참조). 본 환경의 요청은 Cloud Run의 자동 요청 로그(`run.googleapis.com/requests`, `httpRequest` 필드에 status/IP/UA/referer 등을 포함)에서 취득했으며, 이후의 집계·추출은 모두 이 `web` 카테고리 로그에 근거한다.

### 3.2 사용한 쿼리

```bash
# 1. 2026-07-18~07-21 범위, ats2 엔드포인트의 LB 로그(0건)
.claude/skills/log-collection/scripts/fetch_logs.sh network app2-entry-prod \
  "2026-07-18T00:00:00+09:00" "2026-07-21T23:59:59+09:00" \
  'httpRequest.requestUrl=~"/api/ats/ats2"'

# 2. 2026-07-18~07-21 범위, ats2 엔드포인트의 web (Cloud Run) 요청 로그
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-18T00:00:00+09:00" "2026-07-21T23:59:59+09:00" \
  'httpRequest.requestUrl=~"/api/ats/ats2"'

# 3. LB 로그의 필드 구조 확인용(필터 없음, 좁은 시간 창)
.claude/skills/log-collection/scripts/fetch_logs.sh network app2-entry-prod \
  "2026-07-21T12:35:00+09:00" "2026-07-21T12:50:00+09:00"

# 4. 베이스라인 확인: 2026-07-07~07-18 범위(소급 확대)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-07T00:00:00+09:00" "2026-07-18T00:00:00+09:00" \
  'httpRequest.requestUrl=~"/api/ats/ats2"'

# 5. Slack 알림 시각 전후의 전체 web 로그(app + request, 필터 없음)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-21T12:41:00+09:00" "2026-07-21T12:42:30+09:00"

# 6. 버스트 전체(12:29~12:48 JST)의 stderr 에러 태그 집계
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-21T12:29:00+09:00" "2026-07-21T12:48:00+09:00" \
  'textPayload=~"ats2 loginless session"'

.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-21T12:29:00+09:00" "2026-07-21T12:48:00+09:00" \
  'textPayload=~"Unique constraint failed"'

# 7. 클라이언트 측 action-log의 error 추출(jsonPayload 필터)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-21T12:29:00+09:00" "2026-07-21T12:48:00+09:00" \
  'jsonPayload.action_type="error" AND jsonPayload.company_code="company13"'

# 8. 401 발생 시각 전후의 상세 확인(필터 없음)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-21T12:31:45+09:00" "2026-07-21T12:32:00+09:00"
```

### 3.3 원본 로그 파일(무가공)

- 신규 취득: 전부(이번 조사 시작 시점에 이 조건과 일치하는 캐시 없음)

| 파일                                                     | 건수  | 내용                                                                                         |
| ------------------------------------------------------------ | ----- | -------------------------------------------------------------------------------------------- |
| `.claude/logs/20260721124751_app2-entry-prod_network.json` | 0건   | LB 로그, 2026-07-18~07-21, ats2 경로 필터                                               |
| `.claude/logs/20260721124756_app2-entry-prod_web.json`     | 103건 | web 요청 로그, 2026-07-18~07-21, ats2 경로 필터(**주요 데이터셋**)            |
| `.claude/logs/20260721124807_app2-entry-prod_network.json` | 0건   | LB 로그, 좁은 창·필터 없음 확인용                                                            |
| `.claude/logs/20260721124850_app2-entry-prod_web.json`     | 16건  | web 요청 로그, 2026-07-07~07-18(베이스라인)                                        |
| `.claude/logs/20260721124927_app2-entry-prod_web.json`     | 368건 | web 전체 로그(app+request), 2026-07-21 12:41:00~12:42:30 JST                                 |
| `.claude/logs/20260721125028_app2-entry-prod_web.json`     | 69건  | stderr `"ats2 loginless session"` 태그, 12:29~12:48 JST                                    |
| `.claude/logs/20260721125042_app2-entry-prod_web.json`     | 69건  | stderr `"Unique constraint failed"`, 12:29~12:48 JST                                        |
| `.claude/logs/20260721125117_app2-entry-prod_web.json`     | 0건   | textPayload 기반의 action_type=error 검색(해당 로그는 jsonPayload 형식이라 검색되지 않음) |
| `.claude/logs/20260721125124_app2-entry-prod_web.json`     | 1건   | jsonPayload.action_type="error" AND company_code=company13, 12:29~12:48 JST              |
| `.claude/logs/20260721125259_app2-entry-prod_web.json`     | 105건 | web 전체 로그, 401 발생 시각 전후(12:31:45~12:32:00 JST)                                       |

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장돼 있다. 아래 §3.4~3.6은 관련 엔트리만 추출·정리한 것. 다른 관점에서 다시 추출할 경우에는 원본 로그를 다시 참조할 것(재취득은 불필요).

### 3.4 발생 규모 집계(일별·시간대별, 사실만)

**대상**: `/api/ats/ats2/loginless/session`(`/api/ats/ats2/*` 전체로 필터링했지만 관측된 것은 이 경로뿐)

#### 일별 집계(2026-07-07 ~ 2026-07-21, JST)

| 날짜              | 총 요청 수 | 200    | 500    | 405   | 401   |
| ----------------- | -------------- | ------ | ------ | ----- | ----- |
| 2026-07-07        | 0              | -      | -      | -     | -     |
| 2026-07-08        | 2              | 2      | 0      | 0     | 0     |
| 2026-07-09~07-14 | 0              | -      | -      | -     | -     |
| 2026-07-15        | 3              | 3      | 0      | 0     | 0     |
| 2026-07-16        | 6              | 6      | 0      | 0     | 0     |
| 2026-07-17        | 5              | 5      | 0      | 0     | 0     |
| 2026-07-18~07-20 | 0              | -      | -      | -     | -     |
| **2026-07-21**    | **103**        | **31** | **69** | **2** | **1** |

- 2026-07-07~07-17(베이스라인·11일간): 총 16건, **모두 200**. company_code는 company13(07-08, 07-17), company4(07-15), company4-demo2(07-16).
- 2026-07-18~07-20의 3일간: 0건(ats2 엔드포인트 액세스 없음).
- 2026-07-21: 103건 중 101건이 company_code=company13. 500이 69건 발생.

#### 2026-07-21의 시간대별 집계(JST, 분 단위, 요청이 관측된 분만)

| 시각(JST)    | 200 | 500    | 405 | 401 |
| ------------ | --- | ------ | --- | --- |
| 12:01        | 7   | -      | -   | -   |
| 12:02        | 2   | -      | -   | -   |
| 12:03~12:07 | 각 1 | -      | -   | -   |
| 12:15        | 2   | -      | -   | -   |
| 12:18        | 1   | -      | -   | -   |
| 12:22        | 2   | -      | -   | -   |
| 12:24~12:25 | 각 1 | -      | -   | -   |
| 12:27        | 1   | -      | -   | -   |
| 12:29        | -   | 1      | -   | -   |
| 12:30        | -   | 6      | 2   | -   |
| 12:31        | 3   | -      | -   | 1   |
| 12:32        | 1   | -      | -   | -   |
| 12:33        | 1   | 4      | -   | -   |
| 12:34        | 1   | 3      | -   | -   |
| 12:36        | 1   | -      | -   | -   |
| 12:38        | 1   | -      | -   | -   |
| 12:39        | -   | 2      | -   | -   |
| 12:40        | -   | 9      | -   | -   |
| 12:41        | 1   | 2      | -   | -   |
| 12:42        | -   | 2      | -   | -   |
| **12:43**    | -   | **34** | -   | -   |
| 12:44        | -   | 2      | -   | -   |
| 12:45        | -   | 1      | -   | -   |
| 12:46        | -   | 2      | -   | -   |
| 12:47        | -   | 1      | -   | -   |

사실:

- 12:01~12:27 JST(약 27분간): 200만 21건, 1분당 1~7건의 산발적인 분포.
- 12:29 JST부터 500이 나타나기 시작해 이후 12:47 JST까지 간헐적으로 발생(버스트 구간은 12:29:57~12:47:02 JST, 약 17분간).
- 12:43 JST의 1분 동안에만 34건(전체 500 건수 69건의 약 절반)이 집중. 그중 12:43:07.258~12:43:11.859 사이(약 4.6초간)에 23건이 발생했고, 요청 간격은 최단 0.097초(예: 03:43:08.682→03:43:08.856).
- Slack 알림 시각 2026-07-21 12:41:39 JST는 이 12:29~12:47 버스트 구간의 중반에 위치한다.

### 3.5 사내/외부 원인 구분에 쓸 수 있는 사실 목록(해석 없음, 사실만)

**송신원 IP(remoteIp)**

- 관측된 모든 요청(베이스라인 16건·버스트 103건 모두)이 동일한 IPv6 /64 프리픽스에서 전송됐다(NAT/프록시 경유로 추정). 끝 16bit 부분(개체 식별자)은 버스트 103건 중 21종류 이상의 서로 다른 값이 관측됐다(=단일 디바이스의 단일 송신원이 아님).

**User-Agent**

- 버스트 103건의 내역(많은 순):
  - 50건: `Chrome/150.0.0.0 ... Edg/150.0.0.0`(Windows, Edge)
  - 21건: `Chrome/150.0.0.0`(Windows, Chrome 단독)
  - 9건: `iPhone; iOS 18_7 ... Version/26.5.2 ... Safari/604.1`
  - 9건: `Chrome/149.0.0.0`(Windows)
  - 2건: Android Chrome/150
  - 2건: iPhone iOS 18_7, Safari Version/26.5
  - 2건: iPhone iOS 26_5_2, GSA(Google App)
  - 2건: `Slackbot-LinkExpanding 1.0 (+https://api.slack.com/robots)`(405만)
  - 나머지: iPhone CriOS 각종·SamsungBrowser 등, 1건씩
- 베이스라인 16건(07-07~07-17)도 마찬가지로 Windows Chrome/Edge가 중심.

**Referer**

- Slackbot의 405(2건)를 제외한 모든 요청에서 referer는 `https://app.entry-interview.app0.example/loginless?company_code=<company_code>&job_code=<job_code>&ats_integration=ats2` 형식.
- 버스트 103건 중 101건의 referer company_code는 `company13`(job_code: `<job_code>`)으로 고정.

**company_code 분포**

- 버스트 103건: `company13` 101건, referer/company_code 없음 2건(Slackbot의 405).
- 베이스라인 16건: `company13` 7건(07-08×2, 07-17×5), `company4` 3건(07-15), `company4-demo2` 6건(07-16).

**시간적 패턴**

- 버스트 안에서 가장 밀집된 구간(12:43:07.258~12:43:11.859, 약 4.6초간 23건)은 송신원 IP가 5개체에 집중돼 있고, 레이턴시는 각 요청 모두 0.03~0.12초.
- 버스트 구간 전체(12:29~12:47 JST)는 서로 다른 여러 UA·서로 다른 여러 IP 끝 값이 섞여 있어, 단일 UA/IP만에 의한 연속 액세스가 아니다.

### 3.6 대표 케이스의 에러 로그(스택 트레이스 포함)

#### 케이스 1: Slack 알림 시각과 일치하는 500(`/api/ats/ats2/loginless/session`)

- **요청 로그**
  - timestamp: `2026-07-21T12:41:39.567+09:00`（UTC `03:41:39.567250Z`）
  - `POST /api/ats/ats2/loginless/session` → 500、latency `0.0417s`
  - userAgent: Windows Chrome/150
  - referer: `https://app.entry-interview.app0.example/loginless?company_code=company13&job_code=<job_code>&ats_integration=ats2`

---

## 4. 확정 사실과 미확정 사항

### 4.1 확정 사실(로그·스택 트레이스로 뒷받침 완료)

1. **발생 규모**: `/api/ats/ats2/loginless/session` 액세스는 2026-07-07~07-17(베이스라인 11일간)에는 총 16건·모두 200. 07-18~07-20의 3일간은 0건. **2026-07-21에만 103건** 발생했고, 그중 **69건이 500**(기타: 200=31, 405=2 [Slackbot], 401=1).
2. **버스트의 시간 범위**: 500 에러는 12:29:57~12:47:02 JST(약 17분간)에 간헐적으로 발생. **12:43 JST의 1분 동안 34건**(전체 500건의 약 절반)이 집중됐고, 그중 23건은 12:43:07.258~12:43:11.859의 약 4.6초간에 발생(최단 요청 간격 0.097초). Slack 알림 시각(12:41:39 JST)은 이 버스트의 중반에 위치한다.
3. **500 에러의 직접 원인(앱 측 스택 트레이스)**: 69건 모두 동일한 시그니처. `PrismaClientKnownRequestError`(code `P2002`), `Invalid prisma.jobApplicant.create() invocation: Unique constraint failed on the fields: (user_id, job_id)`. 발생 위치는 `/app/.next/server/app/api/ats/ats2/loginless/session/route.js`. `textPayload=~"ats2 loginless session"`과 `textPayload=~"Unique constraint failed"`의 검색 건수(각 69건)가 500 건수와 완전히 일치하므로, 69건 전부가 이 에러로 설명된다.
4. **대상 기업**: 버스트 103건 중 101건이 `company_code=company13`(job_code: `<job_code>`로 고정). 나머지 2건은 Slackbot의 URL 미리보기 전개(405, company_code/referer 없음).
5. **송신원 IP**: 버스트 103건·베이스라인 16건 모두, 관측된 전 요청이 동일한 IPv6 /64 프리픽스(동일한 IPv6 /64 프리픽스(마스킹 완료))에서 전송됐다. 끝 16bit 부분(개체 식별자)은 버스트 안에서만 21종류 이상의 서로 다른 값이 관측됐다(단일 디바이스의 단일 송신원이 아님).
6. **User-Agent**: 버스트 103건은 Windows Chrome/Edge(71건), iPhone Safari 각종(13건), Android Chrome(2건), iPhone GSA(2건) 등 여러 브라우저·여러 OS가 섞여 있음. curl/Postman 등의 기계적인 UA는 관측되지 않았다.
7. **401(1건)**: 12:31:51 JST에 1건 발생. remoteIp·UA·referer는 버스트 안의 다른 요청과 같은 계통(동일 IPv6 프리픽스, iPhone Safari). 대응하는 앱 측 stderr 에러 로그·스택 트레이스는 찾지 못했다(해당 시간 창 확인 완료).
8. **같은 시간대의 다른 시그니처 에러**: `/verify-email/sent`의 SSR에서 `ReferenceError: window is not defined`(1건, 12:41:52.943 JST), 대응하는 클라이언트 측 action-log에서 `company_code=company13`의 React error #419(1건, 12:41:53.482 JST, iPhone iOS 18.7 Safari)가 관측됐다. 이것들은 ats2 loginless session의 500 에러 69건과는 다른 요청·다른 로그 시그니처이며, 건수 카운트도 독립적이다.

### 4.2 미확정 사항(Phase 3 이후에서 다룸)

1. **12:43대에 34건이 집중된 이유**(동일 사용자·동일 브라우저의 다중 전송/재시도인지, ATS(ats2) 측 구조에 의한 재전송인지, 아니면 다른 요인인지)는 로그의 사실만으로는 판정할 수 없다. 요청 헤더·바디 상세(이번에 취득한 것은 요청 메타데이터와 앱 에러 로그뿐)가 추가로 필요할 수 있다.
2. **동일 IPv6 /64 프리픽스의 귀속처**(company1 사내/VPN 유래인지, company13 측의 NAT/프록시를 거친 외부 액세스 유래인지)는 이번 로그(remoteIp·UA·referer)만으로는 판정할 수 없다. IP의 whois·자사 VPN/사내 네트워크의 주소 대역과의 대조가 필요.
3. **07-18~07-20의 3일간만 액세스가 0건이었던 이유**(원래 빈도가 낮아 발생 타이밍의 골이었는지, ATS 측이나 운영상의 요인이 있었는지)는 미확인.
4. **`(user_id, job_id)` 유니크 제약 위반이 발생하는 애플리케이션 로직상의 경로**(`route.js`의 어느 분기에서 재시도·중복 체크 누락이 일어나는지)는 코드 조사(Phase 3, code-researcher)의 담당이며 이번에는 다루지 않았다.
5. **401 에러(1건)의 원인**은 대응하는 앱 측 에러 로그를 찾지 못해 미해명.
6. **케이스 2/3(`/verify-email/sent`의 SSR 에러·클라이언트 React error #419)과 ats2 loginless session의 500 에러의 관련성**(동일 사용자 플로의 후속 페이지에서 발생한 부차적 사건인지, 무관한 다른 버그인지)은 이번 사실 정리만으로는 판정할 수 없다.

- **애플리케이션 측 stderr 로그(같은 시각, UTC `03:41:39.608*`, 여러 줄의 LogEntry를 시각순으로 연결해 재구성)**

```
[ats2 loginless session] error PrismaClientKnownRequestError:
Invalid `prisma.jobApplicant.create()` invocation:
Unique constraint failed on the fields: (`user_id`,`job_id`)
    at Vn.handleRequestError (/app/node_modules/@prisma/client/runtime/library.js:121:7339)
    at Vn.handleAndLogRequestError (/app/node_modules/@prisma/client/runtime/library.js:121:6663)
    at Vn.request (/app/node_modules/@prisma/client/runtime/library.js:121:6370)
    at async l (/app/node_modules/@prisma/client/runtime/library.js:130:9617)
    at async h (/app/.next/server/app/api/ats/ats2/loginless/session/route.js:1:3507)
    at async b (/app/.next/server/app/api/ats/ats2/loginless/session/route.js:1:4711)
    at async /app/.next/server/chunks/9225.js:3:136717
    at async /app/node_modules/next/dist/compiled/next-server/app-route.runtime.prod.js:6:38411
    at async e_.execute (/app/node_modules/next/dist/compiled/next-server/app-route.runtime.prod.js:6:27880)
    at async e_.handle (/app/node_modules/next/dist/compiled/next-server/app-route.runtime.prod.js:6:39943) {
  code: 'P2002',
  clientVersion: '6.2.1',
  meta: { modelName: 'JobApplicant', target: [ 'user_id', 'job_id' ] }
}
```

- **동일 시그니처의 건수**: 버스트 구간(12:29~12:48 JST)에서 `textPayload=~"ats2 loginless session"`에 검색된 엔트리는 **69건**, `textPayload=~"Unique constraint failed"`에 검색된 엔트리도 **69건**. 모두 500 상태의 건수(69건)와 완전히 일치하며, 추출할 수 있었던 500 에러는 모두 위와 동일한 에러 메시지·스택 트레이스(`PrismaClientKnownRequestError` code `P2002`, `JobApplicant` 테이블의 `(user_id, job_id)` 유니크 제약 위반)였다.

#### 케이스 2: 같은 시간대·다른 페이지에서 관측된 다른 시그니처의 오류(500 오류 69건과는 별도 카운트)

- timestamp: `2026-07-21T12:41:52.943+09:00`(UTC `03:41:52.943728Z`), severity: ERROR, logName: `stderr`(trace ID 기록 없음)
- 내용:

```
ReferenceError: window is not defined
    at /app/.next/server/chunks/7098.js:1:20792
    at /app/.next/server/chunks/7098.js:1:21069
    at d (/app/.next/server/app/verify-email/sent/page.js:1:5999)
    ...
```

- path: `/verify-email/sent`의 SSR 중에 발생. `/api/ats/ats2/loginless/session`의 500 엔트리(케이스 1)와는 다른 요청·다른 로그 시그니처.

#### 케이스 3: 같은 시간대의 클라이언트 측 action-log 오류(company_code=company13)

- timestamp: `2026-07-21T12:41:53.482+09:00`
- company_code: `company13`, job_code: `<job_code>`, ats_integration: `ats2`
- path: `/verify-email/sent`
- browser_info: Safari 26.5.2 / iOS 18.7 (iPhone), gpuRenderer: Apple GPU
- error: `Error: Minified React error #419; ...`(클라이언트 JS 오류)
- 이 엔트리는 버스트 구간 중 company_code=company13이면서 action_type=error로 유일하게 걸린 클라이언트 측 로그(1건). 케이스 2의 SSR 오류와 발생 시각이 가깝다.

#### 참고: 401(1건, 버스트 안에서 유일)

- timestamp: `2026-07-21T12:31:51.542+09:00`(UTC `03:31:51.542443Z`), severity: WARNING
- `POST /api/ats/ats2/loginless/session` → 401
- userAgent: iPhone iOS 18.7 Safari 26.5.2, referer: `.../loginless?company_code=company13&job_code=<job_code>&ats_integration=ats2`
- 이 401 요청 전후로 대응하는 stderr 오류 로그·스택 트레이스는 찾지 못했다(해당 시간 구간 12:31:45~12:32:00 JST를 확인함).

## Phase 3 중간 소견(코드 조사 2026-07-21, 메인 Claude 대행)

### 500의 직접 경로(확정)

- `src/app/api/ats/ats2/loginless/session/route.ts:105-134`의 `findOrCreateJobApplicant`는
  사전 확인과 P2002 복구의 findFirst 모두 `where: { userId, jobId, applicantId, deleted: false }`로 검색.
- 한편 운영 DB에서 위반한 제약은 `job_applicants_user_id_job_id_key` =
  `(user_id, job_id) WHERE deleted = FALSE`의 부분 유니크 인덱스(migration 20251018084300에서 생성).
- 따라서 "같은 user×job의 유효한 행이 **다른 applicantId(또는 NULL)**로 존재하는" 경우,
  사전 확인과 복구가 모두 그냥 통과하고, create가 P2002 → rethrow → 500이 **결정적으로** 발생한다.
  재시도해도 같은 결과가 되므로, 지원자의 재시도가 버스트를 설명할 수 있다.

### schema와 실제 DB의 괴리(확정·[[project_prisma_schema_db_drift]]와 정합)

- schema.prisma:651은 `@@unique([userId, jobId, applicantId, deleted])`(4개 컬럼)를 선언. 코드는 이를 전제로 한다.
- migration 20260105065419는 `(user_id, job_id, deleted)`의 3개 컬럼 인덱스를 추가했지만,
  기존 `(user_id, job_id) WHERE deleted=false`를 **DROP하지 않았다**. 운영 오류의 제약 이름은 기존 인덱스와 일치.

### 횡단 전개(ATS3 외)

- ats3 / ats4 / ats6의 loginless session route는 ats2와 같은 패턴의 `findOrCreateJobApplicant`를 가진다
  (ats3: route.ts:61-90). 같은 잠재 버그를 공유하고 있어, 데이터 조건(applicantId가 불일치하는 유효한 행)이
  성립하면 ATS3에서도 마찬가지로 500이 된다.
- P2002 내성화는 2026-06-02의 commit 6cc759d25에서 도입 완료(인시던트보다 먼저 배포되었을 것).

## Phase 3 추가 조사(실제 DB 확인, 2026-07-21)

### 진행 불가 오류임을 확인

`src/components/contents/loginless-entry/loginless-entry.tsx:105-131`을 확인해 보니,
API가 500을 반환하면 프런트는 「오류가 발생했습니다」 toast를 띄우고 다시 전송할 수 있는 상태로 되돌릴 뿐이고,
근본 원인(아래)은 해소되지 않으므로, **해당 지원자는 몇 번을 재시도해도 영구히 500이 되어
면접을 시작할 수 없다**(사내 테스트가 아니라, 대상 고객사의 실제 지원자에게 발생한 진행 불가 인시던트).

### 확정한 충돌 발생 메커니즘

대상 job(company13의 해당 모집)의 `job_applicants`를 실제 DB에서 확인한 결과,
아래 경로로 `applicantId` 불일치가 실제로 발생하고 있음을 확인했다.

1. 지원자가 ats2 loginless 링크로 입장 → `findOrCreateJobApplicant`
   (`src/app/api/ats/ats2/loginless/session/route.ts:105`)가
   ats2 측 `client_entry_id`(compound 형식의 긴 문자열)를 `applicantId`로 하여 행을 생성
   (생성 시각과 갱신 시각이 일치하는 행으로 관측)
2. 이어지는 화면(`enter-name-with-applicant-id-form` / `use-applicant-id.hook.ts`)에서
   지원자가 "지원자 번호"를 입력하면,
   `POST /api/jobs/[jobId]/users/[userId]/applicant`
   (`src/app/api/jobs/[jobId]/users/[userId]/applicant/route.ts:161-171`)가
   기존 `job_applicants` 행의 `applicantId`를 **입력값으로 통째로 덮어쓴다(update)**
   (이 경로를 거친 행은 갱신 시각이 생성 시각보다 수십 초~수십 분 뒤로 어긋나 있음을 실제 DB에서 여러 건 확인)
3. 덮어쓴 뒤 `applicantId`는 ats2의 `client_entry_id`와 일치하지 않게 된다
4. 이 상태에서 지원자가 브라우저 뒤로 가기·새로고침 등으로
   `POST /api/ats/ats2/loginless/session`에 **다시** 접근하면,
   사전 확인과 P2002 복구 모두 `applicantId`를 조건에 포함해 검색하므로,
   기존 행을 찾지 못하고 `create` → 실제 DB의 `(user_id, job_id)` 부분 유니크 제약에 충돌 → 500

### 횡단 전개(ATS3 외, 확정)

- ats3 / ats4 / ats6의 loginless session route도 ats2와 같은 패턴의 `findOrCreateJobApplicant`를 가진다
  (ats3: route.ts:61-90). 같은 "지원자 번호 입력 후 재접근 시 500"이라는 잠재 버그를 공유하고 있다.
- P2002 내성화는 2026-06-02의 commit 6cc759d25에서 도입 완료(인시던트보다 먼저 배포되었을 것)이지만,
  이번 메커니즘에서는 복구의 `findFirst` 자체가 `applicantId` 조건 때문에 헛돌기 때문에,
  이 내성화만으로는 막을 수 없다.

### 미확정(다음 액션)

- 위 메커니즘이 이번 버스트의 69건 전부를 설명하는지(일부는 순수한 다중 전송일 가능성도 남는다)는 미확인
- 수정 방침: `findOrCreateJobApplicant`의 사전 확인·복구를
  `nextauth` 측 구현(`src/app/api/auth/[...nextauth]/route.ts:434-440`, `applicantId`를 조건에 포함하지 않음)에
  맞추는 것이 정석이라고 본다. 아울러 ats3 / ats4 / ats6에 대한 횡단 전개 필요 여부를 확인한다
