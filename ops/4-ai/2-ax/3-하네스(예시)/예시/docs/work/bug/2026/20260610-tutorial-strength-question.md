# 튜토리얼 단계에서 「강점에 대해」 질문이 제시됨

QA 환경의 튜토리얼(`interview/tutorial/...`) 단계에서, 원래 상정하지 않은 「강점에 대해」라는 질문이 사용자에게 제시되고 있다. 기대로는 튜토리얼에서 강점을 묻지 않아야 하지만 실제로는 강점을 묻는다는 현상.

- **발견일**: 2026-06-10
- **발견자**: QA 담당자(애드혹 검증 중 알아차림)
- **대상 PR**: 없음(QA 시트에 연결된 PR 없음. QA 중에 생긴 의문으로 보고)
- **반영 대상 브랜치**: 불명(애드혹 검증이므로)
- **환경**: development(QA 환경)
- **재현 URL**: https://app.development.app2.app0-dev.example/interview/tutorial/19b67edb-c52b-4d1b-a131-71eb7789da69?company_code=company2&job_code=company2-limit-2
- **대상 기업**: company2(`company_code=company2` / `job_code=company2-limit-2`)
- **디바이스**: macOS 10.15.7 / Chrome 149.0.0.0 / desktop / 화면 3840x1600(언어 ja·timezone Asia/Tokyo·GPU Apple M4) ※ Phase 2의 로그(action-log / mobileRedirect)로 확정. `isMobileOrTablet=false`
- **대상 사용자**: `user_id=6e9dbf75-3353-4a61-a729-493b44dae2b1`(Phase 2의 로그로 확정)
- **발생 시각**: 2026-06-10 14:02:14~14:04:12 JST(튜토리얼 체류) ※ Phase 2의 로그로 확정
- **표시 에러 / 증상**: 튜토리얼 단계에서 「강점에 대해」 질문을 받는 상태(QA 담당자의 관측)

---

## 1. QA 관점 / 기대값 / 실제 동작

### 1.1 QA 시트 행(원문)

QA 시트 행은 존재하지 않는다(애드혹 검증 중 알아차린 것으로 보고되었으므로).

QA 담당자의 보고 원문(그대로 인용):

> 이쪽 QA 환경에서 튜토리얼을 할 때 강점에 대해 질문받는 상태인데, 이건 왜 그런 걸까요?

### 1.2 기대값과 실제 동작의 대비

| | 기대값(QA 관점) | 실제 동작(QA에서 관측) |
|---|---|---|
| 결과 | 튜토리얼 단계에서는 「강점에 대해」 질문받지 않음 | 튜토리얼 단계에서 「강점에 대해」 질문받고 있음 |
| 표시 / 상태 | 튜토리얼(`interview/tutorial/...`)로 상정된 질문·상태임 | 튜토리얼 URL(`interview/tutorial/...`)인데도 「강점에 대해」 질문이 제시됨 |
| 후속 동작 | 미확인(기대되는 후속 흐름의 기술 없음) | 미확인(「강점에 대해」 제시 후의 동작은 보고에 포함되지 않음) |

---

## 2. 재현 절차·재현성

### 2.1 재현 절차

1. QA 환경의 재현 URL에 접속(`https://app.development.app2.app0-dev.example/interview/tutorial/19b67edb-c52b-4d1b-a131-71eb7789da69?company_code=company2&job_code=company2-limit-2`)
2. 튜토리얼로 진행
3. 튜토리얼 단계에서 「강점에 대해」 질문받음(발생 지점)

※ 로그인 절차·대상 사용자·튜토리얼 도달까지의 상세한 조작 순서는 미확인(보고에 포함되어 있지 않음).

### 2.2 재현성·커버리지

| 시도 조건 | 결과 |
|---|---|
| PC / Chrome(macOS, Chrome 149) | ❌(이 현상을 관측. Phase 2 로그에서 해당 세션의 디바이스로 확정) |
| 모바일 / iOS Safari | 미검증 |
| company2(`company_code=company2` / `job_code=company2-limit-2`) | ❌(이 현상을 관측) |
| 다른 기업 코드 / 별도 job_code | 미검증 |
| 쿼리 파라미터 차이 | 미검증 |

### 2.3 첨부 자료

- 동영상: 미취득
- 스크린샷: 미취득
- 브라우저 콘솔 로그: 미취득(다만 Cloud Run `web` 로그에 action-log / mobileRedirect 출력 있음. 아래 §3 참조)

---

## 3. 타임라인

### 3.1 참조한 로그 소스

- **증상 카테고리**: 면접 흐름 중의 질문·scene 배포(어느 질문이 배포되고 있는지)
- **취득 카테고리**: `api`(Backend API) / `web`(지원자 프런트)
- **ENV_KEY**: app2-dev(고정) / project_id: app2-development
- **위임**: qa-log-collector(`caller: bug-analyst (via /qa-investigate)`). 운영 로그는 일절 건드리지 않았다.

### 3.2 사용한 쿼리

```bash
# Backend(GCS에 dialogue-text-log를 저장한 로그 등)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev \
  "2026-06-10T00:00:00+09:00" "2026-06-10T23:59:59+09:00" \
  '"19b67edb-c52b-4d1b-a131-71eb7789da69"'

# Frontend(HTTP 액세스 로그 / action-log / mobileRedirect)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-dev \
  "2026-06-10T00:00:00+09:00" "2026-06-10T23:59:59+09:00" \
  '"19b67edb-c52b-4d1b-a131-71eb7789da69"'
```

### 3.3 원본 로그 파일(가공 없음)

- 신규 취득: ✓
- `.claude/logs/20260610141620_app2-dev_api.json`(12건)
- `.claude/logs/20260610141632_app2-dev_web.json`(35건)

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장. 아래 §3.4는 이 버그 관련 엔트리만 추출·정리한 것. 다른 관점의 재추출은 원본 로그를 재참조할 것(재취득 불필요).

### 3.4 추출 타임라인(이 버그 관련 엔트리만)

**추출 기준**:
- session_id=`19b67edb-c52b-4d1b-a131-71eb7789da69`를 포함하는 엔트리(취득 시의 EXTRA_FILTER)
- 시각 범위: 2026-06-10 05:02:14~05:04:12 UTC(= 14:02~14:04 JST)에 전건이 집중
- 제외 노이즈: 정적 asset(배경 이미지 등)의 304는 타임라인상 보충 취급

**건수**: 원본 로그 47건(api 12 + web 35) → 추출 타임라인 주요 이벤트(아래 표)

시각은 JST(UTC+9)로 환산.

| 시각(JST) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 14:02:14.849 | LB/FE | `GET 200 /interview/tutorial/168334d1-...?company_code=company2&job_code=company2-limit-2` | 튜토리얼 화면 로드 |
| 14:02:14.857 | FE | `[mobileRedirect] device check: isMobileOrTablet=false ua="...Chrome/149...Mac OS X 10_15_7..."` | 데스크톱 판정 |
| 14:02:15.017 | FE | `POST 200 /api/action-logs` | 액션 로그 전송 |
| 14:02:15.017 | FE | `GET 200 /api/redis/session:168334d1...:user` | 세션 user 취득 |
| 14:02:15.043 | FE | `action-log type=page-transition path=/interview/tutorial/168334d1-...` | user_id=fa3b1877.../ company_code=company2 / job_code=company2-limit-2 / deviceType=desktop / previousPath=/interview/tutorial |
| 14:02:15.112 | FE | `GET 200 /api/redis/session:168334d1...:interviewHistory` | 면접 이력 취득 |
| 14:02:15.166 | FE | `GET 200 /api/redis/2c22c0d0...:selectedSpeaker` | 화자 설정 취득 |
| 14:02:15.276 | FE→BE | `POST 200 /api/ai-backend/api/interview_response`(latency 0.21s, referer=tutorial) | 질문 배포 API(1회차) |
| 14:02:15.282 | FE | `POST 200 /api/redis/session:168334d1...:interviewHistory` | 이력 갱신 |
| 14:02:15.407 | FE | `GET 304 /audios/female/greeting-tutorial.wav` | 튜토리얼용 인사 음성 로드 |
| 14:02:15.663 | BE | `Successfully saved ... 168334d1...-dialogue_text_log.json`(GCS) | 대화 텍스트 로그 저장 |
| 14:02:42.781 | FE→BE | `POST 200 /api/ai-backend/api/tokenize_text` | 텍스트 분할 |
| 14:02:43.208 | FE→BE | `POST 200 /api/ai-backend/api/interview_response`(latency 2.15s, referer=tutorial) | 질문 배포 API(2회차) |
| 14:02:45.439 | FE→BE | `POST 200 /api/ai-backend/api/synthesize_speech` | 음성 합성 |
| 14:02:45.50~.72 | BE | GCS dialogue-text-log 저장(3건) | 대화 로그 저장 |
| 14:02:59.705 | FE→BE | `POST 200 /api/ai-backend/api/interview_response`(latency 1.23s, referer=tutorial) | 질문 배포 API(3회차) |
| 14:03:00.989 | FE→BE | `POST 200 /api/ai-backend/api/synthesize_speech` | 음성 합성 |
| 14:03:01.08~.32 | BE | GCS dialogue-text-log 저장(3건) | 대화 로그 저장 |
| 14:04:03.796 | FE→BE | `POST 200 /api/ai-backend/api/interview_response`(latency 1.95s, referer=tutorial) | 질문 배포 API(4회차) |
| 14:04:05.822 | FE→BE | `POST 200 /api/ai-backend/api/synthesize_speech` | 음성 합성 |
| 14:04:05.86~06.07 | BE | GCS dialogue-text-log 저장(3건) | 대화 로그 저장 |
| 14:04:11.934 | LB/FE | `GET 200 /interview/custom/company2?stt=1&company_code=company2&job_code=company2-limit-2` | 튜토리얼 → 본 면접(custom)으로 전환 |
| 14:04:12.163 | FE | `action-log type=page-transition path=/interview/custom/company2`(previousPath=/interview/tutorial/168334d1-...) | 본 면접 화면으로 전환 |

주:
- `interview_response`(질문 배포) API는 **4회 모두 referer가 튜토리얼 URL**이며, 튜토리얼 체류 중(14:02~14:04)에 질문 배포가 이뤄졌다는 사실을 알 수 있다.
- 각 `interview_response`의 latency(0.21 / 2.15 / 1.23 / 1.95초)는 모두 200 OK·정상 범위 안. 지연·에러 계열의 현상이 아니다.
- 모든 API 호출은 `/api/ai-backend/...`를 경유한 프록시. 요청/응답의 body(=실제 질문문)는 HTTP 액세스 로그에 포함되지 않는다.

---

## 4. 확정 사실과 미확정 사항

### 4.1 확정 사실(로그·action-log로 뒷받침됨)

1. 대상 세션 `168334d1-...`는 **2026-06-10 14:02:14~14:04:12 JST**에 가동. 디바이스는 **macOS / Chrome 149 / desktop**(`isMobileOrTablet=false`), user_id=`6e9dbf75-3353-4a61-a729-493b44dae2b1`.
2. 사용자는 `/interview/tutorial/168334d1-...?company_code=company2&job_code=company2-limit-2`의 **튜토리얼 화면**에 접속했고, 약 2분 뒤 `/interview/custom/company2`의 본 면접 화면으로 전환했다(page-transition action-log 2건으로 확정).
3. 튜토리얼 화면 체류 중(14:02~14:04)에 **`interview_response`(질문 배포) API가 4회** 호출되었다. referer는 4회 모두 튜토리얼 URL.
4. `interview_response`는 4회 모두 **200 OK**, latency 0.21~2.15초(정상 범위). 에러·지연 현상이 아니다.
5. 튜토리얼용 인사 음성 `/audios/female/greeting-tutorial.wav`가 로드되었다(튜토리얼 흐름 자체는 기동해 있다).
6. 각 턴의 대화 텍스트는 GCS(`app2-development-datalake/transcriptions|logs/.../168334d1-...-dialogue_text*`)에 저장되어 있다.

### 4.2 미확정 사항(이 페이즈에서는 확정할 수 없음 / 추가 조사 필요)

1. **「강점에 대해」라는 질문문이 실제로 배포되었는지**는, 이번에 취득한 Cloud Run 로그(api / web)에서는 **확인할 수 없다**. 질문문의 실체는 HTTP 액세스 로그에 포함되지 않고 GCS의 dialogue-text-log 객체 안에 있다(이 페이즈에서는 미취득). 현시점에서 「강점에 대해 질문받았다」는 **QA 담당자의 관측**에 의존하고 있다.
2. 튜토리얼에서 배포되는 질문이 `company_code=company2` / `job_code=company2-limit-2`의 **면접 설정(scene 정의)에서 온 것인지, 튜토리얼 고정 질문인지**는 로그만으로는 판별할 수 없다(설정을 읽어 오는 곳·질문 선택 로직은 미확인 = 코드/설정 조사 필요 → Phase 3).
3. 기대되는 올바른 동작(튜토리얼에서 원래 나와야 할 질문·상태)이 무엇인지가 QA 관점으로 명문화되어 있지 않다(§1.2 「후속 동작」도 미확인인 채).
4. 재현성(다른 job_code·다른 기업·모바일에서 재현되는지)은 미검증.
5. 첨부 자료(동영상·스크린샷)는 미취득. 「강점에 대해」라는 문구를 직접 뒷받침하는 1차 자료가 없다.

---

## 5. 코드 조사(Phase 3 / code-researcher)

사용자 리뷰①의 질문 「**`interview_response`(질문 배포 API)의 파라미터는 무엇인가?**」를 시작점으로, §3 타임라인·§4 확정 사실을 근거로 코드 지점을 특정했다. **근본 원인의 최종 단정·수정 구현은 하지 않는다**(후보 제시와 해당 지점 특정까지).

### 5.1 `interview_response`의 전송 파라미터 일체

- **타입 정의**: `InterviewRequestModel`(`src/types/typescript-axios/api.ts:1171`)
- **클라이언트 메서드**: `VirtualHumanInterviewApi.indexApiInterviewResponsePost(interviewRequestModel)`(같은 `api.ts:6284`, 경로 `/api/interview_response/`)
- **요청을 조립하는 지점(호출 본체)**:
  - v1: `src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:106-125`(`requestData`) → 호출 `:130`
  - v2: `src/components/features/v2/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:106-125` → 호출 `:130`

전송되는 파라미터(`InterviewRequestModel`):

| 파라미터 | 출처(프런트) | 질문 내용에 대한 기여 |
|---|---|---|
| `sessionId` / `userId` / `jobId` | session·params | 문맥 식별 |
| `applicantFamilyName` / `applicantText` | 사용자 입력 | 문맥 |
| `turn` / `requestIndex` / `reset` | 상태 관리 | 진행 관리 |
| **`sceneType`** | **호출하는 쪽이 고정값으로 전달**(후술 5.2) | **큼** — scene 종류. `tutorial` / `custom` / `strength` / `student` 등의 enum(`api.ts` `InterviewRequestModelSceneTypeEnum`. `Tutorial:'tutorial'`·`Strength:'strength'`·`PersonalStrengths:'personal_strengths'`를 포함) |
| `interviewerId` / `interviewerName` | 면접관 선택 | 인사·말투 |
| `promptVersion` | 페이지 고정(tutorial은 `"v1"`) | 프롬프트 버전 |
| `language` | env / 쿼리 | 언어 |
| `atsIntegration` / `atsId` / `applicantSummaryId` | session | 문맥 |
| **`interviewType`** | `interview_url` Cookie를 `parseInterviewUrl`로 해석(hook `:100-103`) | 중간 — `focused` 등 |
| **`sections`** | 위와 같음(`selected` scene만 `?sections=` 쿼리) | **큼** — 배포 질문 섹션(예: `['strength']`, `['gakuchika']`) |

→ **질문 내용을 결정하는 파라미터는 주로 `sceneType`과 `sections`(+ `interviewType`)**. `sections`는 `parseInterviewUrl`(`src/configs/service1/index.ts:70-93`)로 `interview_url`을 `/interview/{interviewType}/{section...}`으로 해석해 얻는다.

### 5.2 튜토리얼 vs 본 면접의 파라미터 차이

`sceneType`은 **페이지(라우트) 쪽이 고정값으로 전달**한다:

- 튜토리얼(이번에 히트한 라우트): `src/app/interview/tutorial/[sessionId]/page.tsx:36` → **`sceneType="tutorial"`**(`promptVersion="v1"`)
- 본 면접(custom): `src/app/interview/custom/[company]/[sessionId]/page.tsx:42` → `sceneType="custom"`
- 참고: `src/app/interview/mobile/tutorial/[sessionId]/page.tsx:36`은 **`sceneType="trial"`**(PC tutorial과 값이 다른 점에 유의)

`sections` / `interviewType`의 차이:

- dialogue hook은 `sceneType !== 'selected'`인 경우, **`sceneType` 값과 관계없이** `interview_url` Cookie를 읽어 `sections`를 도출한다(`use-get-dialogue-request.hook.ts:96-104`). 즉 **튜토리얼(`sceneType='tutorial'`)에서도 `interview_url` Cookie에서 온 `sections`가 그대로 전송된다**.
- 튜토리얼에서 클라이언트 쪽이 고정하는 것은 **인사뿐**(`engine1-viewer.tsx:117-122`의 `getGreetingMessage()`가 `sceneType==='tutorial'`일 때 `tutorialGreetingText`를 반환하고, 음성은 `greeting-tutorial.wav` = §3 14:02:15.407과 일치). 인사 **이후의 질문**은 `getDialogueRequest`(`sceneType='tutorial'` + `sections`)를 거쳐 **Backend가 배포**한다.

### 5.3 질문 내용(scene)의 결정 로직과 「강점」의 유입 경로

`interview_scene` / `interview_url`은 다음 우선순위로 해석된다(`src/hooks/use-interview-config.ts:61-112`, 서버판 `src/libs/interview-config.ts`):

```
allowQueryOverride=true:  Cookie(=Query) → Job 설정 → Env → Default
allowQueryOverride=false: Job 설정 → Env → Default(Cookie/Query는 무시·경고)
```

- Query→Cookie 저장은 middleware `saveQueryParams(['interview_scene','interview_url',...])`(`src/middleware.ts:17-23` / `src/middleware/save-query.ts`, maxAge 30일).
- Job 설정(`interviewScene` / `interviewUrl` / `allowQueryOverride`)은 DB에서 취득(`src/app/api/companies/[companyCode]/jobs/[jobCode]/route.ts:60-83, 152-156`).
- **Default**: `INTERVIEW_SCENE_DEFAULT='student'` / `INTERVIEW_URL_DEFAULT='/interview/trial'`(`src/types/interview-scene.ts:28,49`).

「강점에 대해」가 나올 수 있는 경로의 후보(**모두 사실 기반의 후보. 확정하려면 Backend 동작과 해당 job의 DB 값 확인이 필요**):

1. **질문 세트 유래(가장 유력한 후보)**: `INTERVIEW_QUESTIONS`의 `student` / `career` / `public` scene은 항목에 **「당신의 강점」**을 포함한다(`src/types/interview-scene.ts`의 `INTERVIEW_QUESTIONS.ja.student.items = ['학창 시절에 힘쓴 일','당신의 강점','도전한 일이나 좌절 경험']` 등). 즉 「강점」은 **표준 질문 항목 중 하나**이며, `sceneType='tutorial'`의 Backend가 이 질문 세트를 쓴다면 튜토리얼에서도 「강점」 질문은 정상 배포될 수 있다. → 「튜토리얼에서 강점을 묻는 것은 이상」인지, 「튜토리얼은 본 면접과 동등한 질문을 한 차례 체험시키는 사양」인지는 **기대값(QA 관점)이 명문화되어 있지 않아**(§4.2-3) 판정 불가.
2. **`sections` 유래**: `company2-limit-2`의 `interview_url`(또는 이전 접속에서 저장된 `interview_url` Cookie)이 `/interview/focused/strength/` 같은 focused URL인 경우, `parseInterviewUrl`이 `sections=['strength']`를 반환하고 튜토리얼에서도 그것이 전송된다(5.2). `sceneType` enum에 `Strength:'strength'`가 존재하는 것으로 보아 focused 구성은 실재한다.
3. **Cookie 잔류(`allowQueryOverride=true`일 때)**: 과거 접속에서 저장된 `interview_scene`/`interview_url` Cookie(30일 보존)가 Job 설정보다 우선되어, 다른 채용 공고의 「강점」 계열 설정이 남아 유입될 가능성.

### 5.4 영향 범위(같은 코드를 사용하는 지점)

- `getDialogueRequest`(v1: `engine1-viewer.tsx`, v2: `use-create-animation-request.hook.ts`)를 사용하는 **모든 scene의 면접 화면**이 같은 `sections` 도출 로직을 공유. 튜토리얼만의 문제가 아니라, `sceneType !== 'selected'`인 모든 흐름이 `interview_url` Cookie에 의존.
- v1과 v2의 `use-get-dialogue-request.hook.ts`는 동일 로직의 **중복 구현**(2개 파일). 수정 시에는 양쪽 동기화가 필요.

### 5.5 추가로 확인해야 할 사실(원인 확정에 필요 · 이 단계의 범위 밖)

1. **Backend가 `sceneType='tutorial'`일 때 어떤 질문을 내려보내는지**(tutorial 전용 고정 질문인지 / `sections`를 따르는지 / `student`에 해당하는 질문 세트를 쓰는지). 이 리포지토리(프런트)에는 이 로직이 없어 ai-backend 쪽 조사가 필요하다.
2. **`company2-limit-2`의 DB 실제 값**: `interviewScene` / `interviewUrl` / `allowQueryOverride`. 이를 통해 5.3의 후보 1~3 중 어느 것이 작용하는지 원인 구분 가능.
3. **해당 세션에서 전송된 실제 `sceneType` / `sections`**: §3의 HTTP 액세스 로그에는 바디가 없어 확보하지 못했다. GCS `dialogue_text_log`(`app2-development-datalake/.../168334d1-...`)에 질문 문장이 있으므로 「강점」 질문이 내려간 것은 거기서 1차 확인할 수 있다(단 PII 가능성에 유의).
4. **기대값(QA 관점)의 명문화**: 「튜토리얼에서 원래 나와야 할 질문·상태」. 이것이 없으면 「강점 질문 노출」이 버그인지 사양인지 판정할 수 없다(§4.2-3과 중복).

> 위 1~2를 알면 원인을 확정할 수 있을 전망이다. 프런트 코드만으로는 「`sceneType='tutorial'` + `sections`(`interview_url` 유래)가 전송된다」까지가 확정 사실이며, **튜토리얼에서 『강점』이 나오는 최종 원인(사양 or 설정 or Cookie 잔류 or Backend 동작)은 미확정**. 추측으로 단정하지 않는다.

---

## 6. DB 설정 확인 결과(B / 사용자가 AlloyDB에서 실행)

`company2-limit-2`의 실제 설정. 사용자가 SQL을 실행하고 결과를 `.claude/logs/studio_results_20260610_1433.csv`(①) / `studio_results_20260610_1434.csv`(③)에 저장. ②는 0건.

### 6.1 jobs（①）

| 항목 | 값 |
|---|---|
| `code` / `company_code` | `company2-limit-2` / `company2` |
| `interview_scene` | `student` |
| `interview_url` | `/interview/custom/company2?stt=1` |
| `allow_query_override` | **`false`** |
| `enable_tutorial` | **`false`** |
| `interview_setup_url` | `/interview-setup/tutorial/enter-name` |
| `interview_end_url` | `/interview-results/custom/company2` |
| `job_route_pattern_type` | (빈 값) |
| `is_active` / `deleted` | true / false |

### 6.2 job_route_urls（②）

- **0건**(이 Job에는 개별 라우트 URL 설정 없음).

### 6.3 job_interview_sections(③ = 이 채용 공고의 실제 면접 구성)

| sort_order | section_code | section_name | 질문 문장(initial/default) |
|---|---|---|---|
| 1 | gakuchika | 학창 시절 주력 활동에 대해 | 학창 시절에 가장 힘을 쏟은 일에 대해 말씀해 주시겠어요 |
| 2 | **strength** | **강점** | **강점에 대해 말씀해 주시겠습니까** |
| 3 | weakness | 좌절한 경험 | 지금까지 겪은 좌절이나 실패에 대해…어떻게 극복했는지도… |

### 6.4 §5.3 후보의 원인 구분(DB 실제 값으로 확정)

- **후보 1(질문 세트 유래) = 뒷받침 있음**: 이 채용 공고의 실제 면접 구성에서 섹션 2가 `strength` 「강점」이고, 질문 문장 「강점에 대해 말씀해 주시겠습니까」가 QA 보고의 증상과 일치한다. 「강점」은 **이 채용 공고의 본 면접 질문 그 자체**다.
- **후보 2(`sections`의 focused/strength 유래) = 부정**: `interview_url=/interview/custom/company2?stt=1`은 `strength` 경로를 포함하지 않고, `job_route_urls`도 비어 있다.
- **후보 3(Cookie 잔류) = 부정**: `allow_query_override=false`이므로 Query/Cookie는 무시된다(§5.3 로직).

### 6.5 DB 확인에서 새로 떠오른 논점

1. **핵심**: 「강점」은 이 채용 공고의 본 면접 질문이다. 남는 물음은 **「왜 튜토리얼(`sceneType='tutorial'`) 단계에서 본 면접 질문(gakuchika→강점→좌절)이 내려갔는가」** → ai-backend의 tutorial 질문 전달 로직(조사 A)에 달려 있다.
2. **또 다른 이상 후보**: `enable_tutorial=false`인데도 사용자는 `/interview/tutorial/...`에 도달했고 `greeting-tutorial.wav`가 재생됐다(§3). 튜토리얼 비활성 설정과 튜토리얼 화면 도달 사이의 정합성은 확인 필요(프런트의 라우팅 / enable_tutorial 참조 위치).

---

## 7. Backend(ai-backend) 조사 결과(A) — 근본 원인 특정

조사 대상: `/Users/dev1/work/app1-ai-backend`(읽기만).

### 7.1 프런트에서 온 `sections`는 원인이 아니다(후보 2의 최종 부정)

- `interview_response` 핸들러 `app/api/v1/interview_response.py:138-251`. `_resolve_requested_sections()`(같은 파일 95-135)는 **`scene == "selected"`일 때만 `sections`를 채택**하고, **그 외(tutorial 포함)는 `sections`를 완전히 무시하고 `None`을 반환한다**(107-114, 주석에 명시).
- → 프런트가 tutorial에서 `sections=['strength']`를 보내도 **Backend가 폐기한다**. 프런트의 `sections` 전송은 이번 현상의 원인이 아니다.

### 7.2 근본 원인: 설정 리졸버의 DB 판정이 scene을 보지 않는다

- `InterviewConfigResolver`는 YAML 템플릿 `interviews/{scene}/config.{prompt_version}.yaml`을 읽는다(`interview_config_resolver.py:382`). tutorial+v1 → `app/yaml/interviews/tutorial/config.v1.yaml`. **이 튜토리얼 전용 YAML의 options는 `audio_check_speaker` / `audio_check_name` 2개뿐이고 「강점」은 없다**(같은 YAML:17-25). 순수한 YAML 해석만으로는 튜토리얼에 강점이 나오지 않는다.
- **그러나** DB 존재 판정 `_check_database_config_exists()`(`interview_config_resolver.py:70-100`)는 **`job_id`와 `deleted=False`만으로 판정하고 `scene`을 전혀 보지 않는다**.
- 해당 job에 `JobInterviewConfig` 레코드가 있으면 `_normalize_db_sections_into_template()`(같은 파일 299-328)이 **베이스 tutorial YAML의 `fixed_opening`/`fixed_closing`/`options`를 DB의 섹션으로 통째로 덮어쓴다**.
- → **scene이 tutorial이어도 job에 `JobInterviewConfig`가 있으면 튜토리얼의 음성 체크 options가 DB의 본 면접 질문 세트(gakuchika→강점→좌절)로 치환된다**. 이것이 「튜토리얼에서 강점을 묻는」 유일하면서도 가장 유력한 경로다.
- 「강점」의 문구: `app/types/interview_sections.py:273-276`의 `strength` 섹션 = 「강점에 대해 말씀해 주시겠습니까」. §6.3의 DB 질문 문장과 일치.

### 7.3 §6(DB 실제 값)과의 대조 = 원인 확정

- A의 미확인 사항 ① 「QA의 DB에 `company2-limit-2`의 `JobInterviewConfig`가 존재하고 strength를 포함하는가」는 **§6.3의 사용자 실행 쿼리로 확정**(job_interview_sections: gakuchika→**strength**→weakness가 실재).
- → **§7.2의 DB 덮어쓰기 경로가 실제로 성립한다**는 것이 코드(A)와 DB 실제 값(B) 양쪽에서 뒷받침됐다.

### 7.4 튜토리얼의 본래 사양(기대값 D)

- 사양서 `app1-ai-backend/docs/requirements/20250726-tutorial-requirements.md`: 튜토리얼의 목적은 조작 이해·VH 대화에 익숙해지기·마이크/스피커 동작 확인·불안 완화다. **평가 질문(강점 등)을 묻는 것은 상정하지 않는다**. 연습 대화는 일반적인 잡담 질문이다.
- 현행 `interviews/tutorial/config.v1.yaml`도 git 이력상 간소화되어 options는 음성 체크 2문항뿐이다.
- → **사양과 현행 YAML 어느 쪽으로 봐도 튜토리얼에서 「강점에 대해」를 묻는 것은 상정 밖 = 버그**. 사용자 신고(「기대와 다르다」)와 일치.

### 7.5 수정 위치(중요)

- **근본 원인은 Backend 리포지토리 `app1-ai-backend` 쪽**(`interview_config_resolver.py`의 scene에 의존하지 않는 DB 판정)에 있다. 이 리포지토리(`app1-frontend-3` = 프런트)를 수정해서는 고쳐지지 않는다.
- 프런트의 `interview_url` 유래 `sections` 전송(§5.2)은 Backend가 폐기하므로 무해하지만, 설계상 헷갈리는 점은 남는다(별도 정리 후보 · 이번 현상의 원인은 아님).
- `enable_tutorial=false`인데 튜토리얼에 도달하는 점(§6.5-2)은 이번 현상과는 별개 논점이며, 프런트 라우팅의 확인 대상이다.

### 7.6 남은 미확인 사항(C: GCS 대화 로그에서 1차 확인 예정)

- 튜토리얼의 각 턴에서 실제로 내려간 질문 문장의 순서(gakuchika→강점→좌절 순인지, 어디서 「강점」이 나왔는지)와 요청의 `scene`/`jobId` 실제 값. GCS `dialogue_text_log`(세션 `168334d1-...`)에서 확인 중.

---

## 8. GCS 대화 로그 확인 결과(C) — 증상의 1차 확인

확보 출처(QA/development 버킷. 읽기만):
- `gs://app2-development-datalake/transcriptions/user_id=fa3b1877-.../dt=2026-06-10/20260610-168334d1-...-dialogue_text_log.json`
- `gs://.../logs/user_id=fa3b1877-.../...-dialogue_text_all_log.json`(내용 일치)
- 로컬 저장: `.claude/logs/20260610_gcs_dialogue_168334d1_*.json`

### 8.1 내려간 면접관 발화(시간순 · PII 제외)

| 시각(JST) | section / sub_status | 면접관의 발화(요지) |
|---|---|---|
| 14:02:15 | `greeting_tutorial` / start | 「처음 뵙겠습니다. 면접관 스즈키 하나입니다. …제 목소리가 들리시나요?」(음성 확인) |
| 14:02:45 | **`strength` / start** | 「**그럼 면접을 시작하겠습니다. (지원자명) 님의 강점을 말씀해 주세요.**」 |
| 14:03:00 | `strength` | 「예를 들어 동료를 돕거나 문제를 해결하기 위해 어떤 일을…」(강점 심층 질문) |
| 14:04:05 | `strength` / ing | 「감사합니다…어떤 생각을 가지고 그 행동을 선택했는지 조금 더…」 |

- **section 전환**: `greeting_tutorial → greeting_tutorial → strength ×5`.
- **튜토리얼과 본 면접의 경계**: `greeting_tutorial`(음성 확인) 직후, 14:02:45의 `strength`/start 「그럼 면접을 시작하겠습니다」부터 평가 질문이 시작.
- competency 메타: 주체적 행동력 / 지속적 행동력 / 협조성 / 성실성 / 도전 정신. 모델 `gpt-4o-mini-2024-07-18`.
- 이 로그 본문에 `scene`/`sceneType`/`sections`/`company`/`job` 키는 **없다**(별도 소스).

### 8.2 결론: 「강점」 질문이 내려간 것은 확정

- 튜토리얼 화면(§3에서 referer=tutorial을 확인한 세션)의 인사 직후에 **section=`strength` 「강점을 말씀해 주세요」가 실제로 내려간 것**이 1차 자료로 확정. QA 보고의 증상과 일치.

### 8.3 남은 불일치(최종 확인 필요 / 원인 위치는 변하지 않음)

- **전달 순서는 `strength`가 맨 앞**(인사 다음이 강점). 반면 §6.3의 DB 쿼리 결과는 `gakuchika(1) → strength(2) → weakness(3)`(gakuchika가 맨 앞)으로, **순서가 일치하지 않는다**.
- 전달 순서(강점→…)는 ai-backend의 QA용 `app/yaml/interviews/custom/config.qa-timelimit.yaml`(options: `strength(0) → weakness(1)`, gakuchika 없음)과 일치한다.
- → 「튜토리얼에 job의 평가 질문이 흘러 들어온다」는 **근본 원인(§7.2)은 변하지 않지만**, tutorial에 적용된 설정의 실체가 **(a) DB `JobInterviewConfig` 덮어쓰기**(§7.2)인지 **(b) qa-timelimit 계열의 custom 설정**인지, **어느 쪽이 작용해 strength가 맨 앞이 됐는지는 미확정**. 확정하려면 ai-backend 쪽에서 `_normalize_db_sections_into_template`의 정렬 순서 로직과, 해당 세션이 실제로 해석한 설정 출처(`[ConfigResolver] 해석 출처=...` 로그)를 확인해야 한다.

---

## 9. 근본 원인 정리(현시점의 확정 수준)

### 확정(코드+DB+1차 로그로 뒷받침)
- **증상**: 튜토리얼 화면의 인사 직후에 평가 질문 `strength` 「강점을 말씀해 주세요」가 내려갔다(C).
- **「강점」의 출처**: `company2-limit-2`의 면접 설정에 존재하는 평가 섹션(B/§6.3, ai-backend `interview_sections.py` strength=「강점에 대해 말씀해 주시겠습니까」).
- **메커니즘(위치)**: Backend `app1-ai-backend`의 `InterviewConfigResolver`가 **튜토리얼(scene=tutorial)인데도 job의 면접 설정을 적용해, 음성 체크만 있는 튜토리얼 본래 구성을 평가 질문으로 덮어쓴다**(§7.2, `interview_config_resolver.py`의 DB 판정이 scene에 의존하지 않음).
- **프런트의 `sections`는 무관**(Backend가 tutorial에서는 폐기, §7.1).
- **사양 판정**: 튜토리얼에서 평가 질문을 묻는 것은 사양 밖(§7.4) = **버그**.

### 미확정(fix 전에 Backend 쪽에서 확정해야 함)
1. tutorial에 적용된 설정의 실체(DB 덮어쓰기 경로인지 qa-timelimit YAML 경로인지)와, strength가 맨 앞이 되는 정렬 순서 로직(§8.3).
2. `enable_tutorial=false`인데도 튜토리얼 화면에 도달한 경로(§6.5-2, 프런트 라우팅 논점 · 이번 현상과는 별개).

### 수정 위치
- 주원인의 수정은 **`app1-ai-backend`**(`interview_config_resolver.py`: tutorial/trial scene에서는 job의 평가 설정으로 덮어쓰지 않거나, scene을 고려해 DB 설정 적용을 분기한다).
- **이 리포지토리 `app1-frontend-3`를 수정해서는 고쳐지지 않는다**. `/qa-investigate`의 수정→PR 단계(프런트 스코프)는 이 건에 그대로 적용할 수 없다.

---

## 10. seed 데이터 조정(QA 환경의 트리거 제거 / 이번 대응)

### 10.1 스코프 확인(seed의 interviewConfig 유무)

| 환경 / 대상 | interviewConfig != null |
|---|---|
| production 전체 | `company1-29575ca3-...` **1건뿐** |
| production / company2(5건) | **모두 null** |
| development 전체 | **26건**(company2 8 + company1 계열 18) |

- DB의 sections(gakuchika/강점/좌절)는 **frontend seed에서 온 것이 아니다**(seeds에 section 파일 없음 · 「강점」 문자열 없음 · jobs.json의 interviewConfig에 sections 배열 없음). frontend seed가 만드는 것은 `JobInterviewConfig`의 「빈 껍데기」뿐이다. 실체 섹션은 ai-backend seed이거나 QA AlloyDB에 별도로 투입한 것이다.
- Backend의 `_check_database_config_exists()`는 **레코드 존재만으로** override를 발동하므로, 빈 껍데기라도 트리거가 된다(§7.2).

### 10.2 실시한 변경

**`prisma/seeds/development/data/jobs.json`**: `code`가 `company1`로 시작하지 않는 채용 공고(= company2 8건)의 `interviewConfig`를 **null로 변경**. company1 계열 18건은 유지.

- 대상 8건: `company2`, `company2-077dfac0-...`, `company2-0fd7992b-...`, `company2-6499448b-...`, `company2-6d94e924-...`, `company2-d5cc52a5-...`, `company2-limit`, `company2-limit-2`
- 차분: 8 insertions(`"interviewConfig": null`) / 64 deletions(기존 껍데기). **interviewConfig 외에는 변경 없음**(competency_list 등의 부수적인 정형은 섞지 않음).
- 이 파일은 prettier 대상 밖(`src/**/*.json`만 대상). JSON 유효성 확인 완료 · 총 job 수 192 불변.

**목표**: dev seed를 production(company2는 interviewConfig=null)에 맞춘다. 재시드 후 company2 채용 공고에 `JobInterviewConfig` 레코드가 생기지 않는다 → Backend의 DB override가 발동하지 않는다 → 튜토리얼이 본래의 음성 체크 구성으로 돌아간다.

### 10.3 중요한 주의(남은 작업 / 한계)

1. **seed 변경은 재시드해야 비로소 반영**된다. 현재 가동 중인 QA AlloyDB에는 기존 `JobInterviewConfig`(+별도 투입한 sections)가 남아 있으므로, **QA 환경에서 즉시 고치려면 재시드(`prisma migrate reset` / `db seed`) 또는 해당 레코드의 수동 삭제가 필요**하다.
2. **Backend 리졸버의 설계 결함은 아직 수정되지 않았다**. 이는 「company2/QA의 트리거를 제거하는 데이터 대응」이며, `interviewConfig`를 가진 채용 공고(유지한 company1 계열 18건, 운영의 `company1-29575ca3`)에서 tutorial을 활성화하면 **같은 현상이 재발할 수 있다**. 항구 대책은 `app1-ai-backend` 쪽에서 scene을 고려하는 것이 정석이다(§7.5).
3. **`enable_tutorial=false`인데 튜토리얼에 도달**(§6.5-2)하는 건은 이번 대응에서 착수하지 않은 별개 논점이다.
