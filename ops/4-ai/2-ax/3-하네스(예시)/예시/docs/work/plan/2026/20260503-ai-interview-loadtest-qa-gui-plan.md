# AI 면접 E2E — QA용 GUI화 계획(Phase C)

> **본 문서의 위치**: `20260429-ai-interview-loadtest-implementation-plan.md`(Phase A: 1면접의 E2E 자동화)의 연장으로, **비엔지니어(QA)가 GUI에서 E2E와 부하 테스트를 기동·관측할 수 있는 상태**를 갖추기 위한 계획.
> Phase A(A-1~A-7)는 소스 코드를 작성하는 엔지니어용 기반이고, 본서(Phase C)는 그 기반을 **QA가 브라우저만으로 실행할 수 있게** 하기 위한 층.
> Phase B(Cloud Run Job화·부하 테스트 본 실행)와 일부 범위가 겹치므로, Phase B를 본서 안에서 **C-2**로 흡수하는 형태로 계획한다.
>
> **🔄 중요한 방침 변경(2026-05-03)**: QA용 GUI(화면 / API / Prisma E2eRun)는 app1-frontend가 아니라 **`app1/services/web`(admin)**에 배치하기로 결정. 운영 사용자용 번들에서 debug 계열 코드를 완전히 분리하고, admin의 기존 SSO + Firebase JWT로 인가를 담보한다.
>
> 따라서 본서의 §4 C-3 / §5 디렉터리 구조도 / §6 보안 가드 등은 **app1-frontend 이야기로 쓰여 있으나 실제 배치처는 admin**이다. 상세는 `app1/services/web/src/app/qa/e2e-runner/README.md` 참조.
> app1-frontend에 남는 것은 **C-1(issue-token API)**과 **C-2(Cloud Run Job runner)**뿐.
>
> **📌 후속(2026-08-25)**: 본서의 재시동판으로 `docs/work/plan/2026/20260825-e2e-ondemand-runner-design.md`를 작성. C-1~C-4의 계승·변경·폐지 분류(위 2026-05-03 결정의 철회 제안 포함)는 후속 문서 §2 참조. 이후의 갱신은 후속 문서 측에서 한다.

---

## 1. Context(왜 필요한가·왜 지금인가)

- **목적**: QA가 「소스 코드를 건드리지 않고 브라우저만으로 E2E와 부하 테스트를 돌릴 수 있는」 상태를 만들어, 회귀 감지 사이클을 엔지니어에게서 QA에게 넘긴다
- **현재의 제약**: A-1~A-5에서 확립한 E2E는 `__Secure-next-auth.session-token`의 수동 취득 → state.json 배치 → `npm run e2e`라는, **Node.js + 리포지토리 clone + DevTools 조작** 3종 세트가 필수
- **QA에게 넘길 수 없는 이유**: 위 3가지는 모두 QA의 현실적인 작업 범위 밖
- **타이밍**: Phase A가 「1면접 E2E 완주」에 가까워진 지금, `runner/`(A-7)의 인터페이스를 설계하는 단계에서 QA용 실행 창구를 함께 확정해 두는 편이 두 번 손이 가지 않는다

---

## 2. 설계상의 결정 사항(사용자 답변에 근거)

| 항목 | 결정 |
| --- | --- |
| 기동 UI | 프로덕트 안에 **dev 한정 debug 화면**(`/debug/e2e-runner`) |
| Cookie 인증 | **dev 환경 전용 테스트용 토큰 발급 API**를 본체에 추가(QA는 아무것도 하지 않음) |
| 필수 요건 | company/job code를 임의로 지정 가능, 결과를 동영상/스크린샷/transcript로 볼 수 있음 |

---

## 3. 전체 아키텍처

```
┌───────────────────────────────────────────────────────────────────────────┐
│ QA Browser                                                                 │
│   ┌────────────────────────────────────────────────────────────────────┐  │
│   │ /debug/e2e-runner(dev만 middleware에서 허용)                        │  │
│   │  - 입력 폼: companyCode / jobCode / scenario / holdSec / 병렬도      │  │
│   │  - "Run" 버튼                                                       │  │
│   │  - 라이브 로그 / 과거 실행 목록 / artifact 미리보기                 │  │
│   └────────────┬───────────────────────────────────────────────────────┘  │
└────────────────┼──────────────────────────────────────────────────────────┘
                 │ POST /api/dev/e2e-run(dev 한정)
                 ▼
┌───────────────────────────────────────────────────────────────────────────┐
│ Next.js (Cloud Run service)                                                │
│   /api/dev/e2e-run/*       ← dev/sandbox만 enable, prod는 404           │
│   /api/dev/issue-token     ← Playwright runner에서만 호출(후술)           │
│       └─ createSessionToken()을 유용, dev만 enable                         │
└────────────┬──────────────────────────────────────────────────────────────┘
             │ Cloud Run Jobs API(gcloud run jobs execute)
             ▼
┌───────────────────────────────────────────────────────────────────────────┐
│ Cloud Run Job: e2e-runner                                                  │
│  - playwright/runtime 컨테이너                                              │
│  - 기동 시 POST /api/dev/issue-token → state.json 생성                     │
│  - npm run e2e:scenario로 Phase A의 runner를 실행                           │
│  - 결과(screenshot/video/trace/transcript/result.json)를 GCS에 upload       │
└────────────┬──────────────────────────────────────────────────────────────┘
             │ GCS: gs://e2e-runs-development/{run_id}/...
             ▲
             │ Next.js에서 signed URL을 발급해 QA에게 표시
             │
   /api/dev/e2e-run/[runId] GET
       └─ Cloud Run Job 상태 + GCS artifacts URL을 반환
```

**중요한 포인트**:

- **debug 화면과 일반 인증은 분리**: `/debug/e2e-runner`는 QA가 NextAuth로 개인 로그인해 사용한다(누가 돌렸는지 추적 가능). 한편 `/api/dev/issue-token`은 Cloud Run Job에서만 호출된다(테스트 대상 세션을 생성하기 위한 내부 API)
- **prod에서는 존재 자체를 차단**: middleware와 API 라우트 양쪽에서 `REACT_APP_ENV !== 'prod'` 가드(다중 방어)
- **Phase A의 runner를 그대로 재이용**: Cloud Run Job 안에서 `npm run e2e:scenario -- scenarios/<file>.json`을 실행하기만 한다. 본체 수정은 최소
- **`(debug)`는 Next.js Route Group**: `src/app/api/(debug)/dev/...`의 `(debug)`는 URL에 나타나지 않으며, 파일 정리를 위한 논리 그룹. 실제 URL은 `/api/dev/...`. `_` 접두사(프라이빗 폴더)를 쓰면 라우팅 자체에서 제외되므로, Route Group + 일반 세그먼트 `dev`의 조합으로 dev 전용 API를 표현한다

---

## 4. Phase 분할(C-1 ~ C-4)

| Step | 내용 | 완주 체크 | 의존 |
|---|---|---|---|
| **C-1** | 테스트용 토큰 발급 API + Playwright runner 통합 | dev에서 `POST /api/dev/issue-token`으로 받은 Cookie로 `npm run e2e`가 수동 취득 state.json 없이 통과 | Phase A(A-2에서 확립한 인증 기반) |
| **C-2** | E2E runner의 Cloud Run Job화 | gcloud에서 Job을 기동해 1면접 E2E가 완주, artifacts가 GCS에 출력 | C-1 / Phase A 완료(A-7까지) |
| **C-3** | /debug/e2e-runner 화면 + /api/dev/e2e-run | QA가 화면에서 company/job 지정 → Run → 결과 동영상/transcript를 볼 수 있음 | C-2 |
| **C-4** | 부하 테스트 모드(병렬도 + 지속 시간 입력) | 병렬도 10~100의 동시 면접을 화면에서 기동 가능, Cloud Logging에 집계가 출력 | C-3 / Phase B 착지(infra 측의 SA / IAM / NAT) |

### C-1: 테스트용 토큰 발급 API

**목적**: Playwright runner가 수동 취득 state.json 없이 인증 Cookie를 취득할 수 있게 한다.

**작성·변경 파일**

```
src/app/api/dev/issue-token/route.ts        # 신설, dev 한정
  - body: { userId, companyCode, jobCode, ... }
  - 기존 createSessionToken()을 유용
  - prod/production에서는 404
src/middleware.ts                             # /api/dev/*와 /debug/*의 matcher 설정
  - REACT_APP_ENV !== 'local' && !== 'dev' && !== 'sandbox'이면 404로 단락
src/libs/session-token.ts                     # 기존. E2E용 payload 확장이 있으면 추기
src/e2e/helpers/auth.ts                       # 기존. issue-token 모드를 추가
  - hasAuthState()에 더해 issueAuthToken()을 추가
  - state.json이 있으면 그것을 사용(하위 호환)
  - 없으면 E2E_TOKEN_API_URL을 호출해 취득
src/e2e/helpers/config.ts                     # 환경 변수 E2E_TOKEN_API_URL 추가
.env.development.example                      # E2E_TOKEN_SECRET 등의 샘플
```

**설계 포인트**

- **기존 패턴 답습**: `/api/ats/ats1/loginless/session/route.ts`가 거의 같은 형태의 일을 하고 있다(temporaryAtsSession에서 JWT 발급). 이를 참고해 「테스트용 사용자 ID + 환경 고유 secret」의 조합으로 JWT를 발급하는 형태로 한다
- **secret은 env로 관리**: `E2E_TOKEN_SECRET`을 Cloud Run의 환경 변수 / Secret Manager에서 관리. dev에만 설정하고 prod에서는 미설정 = API도 404
- **다중 방어**: API 라우트 측에도 `if (process.env.REACT_APP_ENV === 'prod') return 404`를 넣는다(middleware가 뚫린 경우의 보험)
- **로그**: 누가 호출했는지 추적할 수 있게 `console.info`로 `userId / jobCode / 발급 시각`을 남긴다(개인정보 주의)

**완주 체크**

```bash
# 1. 로컬에서 dev 서버를 기동
npm run dev

# 2. 테스트용 토큰을 취득
curl -X POST http://localhost:3000/api/dev/issue-token \
  -H "X-E2E-Secret: $E2E_TOKEN_SECRET" \
  -d '{"userId":"e2e-test-001","companyCode":"company1","jobCode":"company1-v1"}'
# → { "sessionToken": "..." }가 반환된다

# 3. state.json 없이 E2E 기동
unset E2E_AUTH_JOB_CODE && rm -f src/e2e/.auth/state.json
E2E_TOKEN_API_URL=http://localhost:3000/api/dev/issue-token \
E2E_TOKEN_SECRET=... \
npm run e2e -- src/e2e/specs/auth/session-injection.spec.ts
# → spec이 pass
```

**주의점**

- 본체 코드에 API 라우트를 더하는 것은 Phase A의 방침("기본 제로")에서 벗어나지만, QA용 GUI를 위한 최소 추가이므로 허용 범위. 단 **dev 한정** 가드는 middleware + route 양쪽에 반드시 넣는다
- 기존 Cognito sign-in / loginless와 병행하므로 NextAuth callback chain은 건드리지 않는다(독립된 API로 만든다)

---

### C-2: E2E runner의 Cloud Run Job화(Phase B와의 합류)

**목적**: QA 화면에서 기동하는 실체로서, E2E를 Cloud Run Job 위에서 실행할 수 있게 한다.

**app1-frontend 측(본 리포지토리)**

```
src/e2e/runner/
  index.ts                              # 기존(A-7). env에서 runId / scenario 수신
  cloud-run-entry.ts                    # Cloud Run Job용 엔트리(GCS upload 등)
  upload-artifacts.ts                   # @google-cloud/storage로 test-results/를 GCS 동기화
src/e2e/Dockerfile                      # playwright/runtime 베이스 컨테이너
  - chromium 사전 설치
  - voice-gen의 출력 WAV를 COPY(or GCS에서 취득)
  - npm ci로 deps
package.json
  - "e2e:job": "tsx src/e2e/runner/cloud-run-entry.ts"
cloudbuild/e2e-runner.yaml              # Cloud Build로 image를 Artifact Registry에 push
```

**app2-gcp-infra 측(별도 리포지토리)**

```
modules/run-job-e2e-runner/             # 신설
environments/development/setup_e2e_runner.tf
  - Cloud Run Job 정의
  - SA + IAM(Cloud Run invoker, GCS object create)
  - GCS 버킷: e2e-runs-development
  - Secret Manager: E2E_TOKEN_SECRET
```

**설계 포인트**

- **app0-live-interview의 loadtest-webrtc-lt를 참고하되 복사는 금지**(Phase A §10의 규칙)
- **시나리오는 GCS 경유**: Cloud Run Job은 `gs://e2e-scenarios-development/{runId}.json`을 읽는다. `/debug/e2e-runner`가 업로드하고 Job이 읽는 형태
- **artifacts도 GCS**: `gs://e2e-runs-development/{runId}/screenshot/...` `video/...` `trace.zip` `result.json`
- **동시 실행은 max-instances로 제한**: C-3 단계에서는 1, C-4에서 100까지 올린다

**완주 체크**

```bash
# Cloud Build로 image push
gcloud builds submit --config=cloudbuild/e2e-runner.yaml

# Cloud Run Job 기동
gcloud run jobs execute e2e-runner \
  --region=asia-northeast1 \
  --update-env-vars=RUN_ID=test-001,SCENARIO_GCS=gs://e2e-scenarios-development/example.json

# GCS에 artifacts가 출력된 것을 확인
gsutil ls gs://e2e-runs-development/test-001/
```

---

### C-3: /debug/e2e-runner 화면 + /api/dev/e2e-run API

**목적**: QA가 브라우저만으로 E2E를 기동·관측할 수 있는 UI를 만든다.

**작성·변경 파일**

```
src/app/(debug)/debug/e2e-runner/             # route group으로 운영 빌드에서 시각적으로도 분리
  page.tsx                                    # 메인 화면(form + 이력)
  layout.tsx                                  # debug 공통 레이아웃
src/app/api/dev/e2e-run/
  route.ts                                    # POST: Job 기동 / GET: 이력 목록
  [runId]/route.ts                            # GET: 개별 실행 상태 + artifact signed URL
src/middleware.ts                             # /debug/*와 /api/dev/*의 dev 가드 추기
src/components/contents/debug-e2e-runner/     # CLAUDE.md의 3층 패턴을 따름
  debug-e2e-runner.tsx                        # 메인 컴포넌트
  e2e-run-form.tsx                            # 입력 폼
  e2e-run-history.tsx                         # 과거 실행 목록
  e2e-run-detail.tsx                          # 개별 결과(동영상/transcript)
prisma/schema.prisma                          # E2eRun 테이블(runId, status, scenarioJson, gcsPrefix, createdBy, createdAt)
prisma/migrations/                            # 위 마이그레이션
```

**화면의 주요 요소**

- **입력 폼**:
  - `companyCode`(select: DB에서 company list를 가져옴 + free input 허용)
  - `jobCode`(select: 선택 중인 company의 jobs에서 + free input 허용)
  - `scenario`(select: 프리셋 or "carry-over from defaults")
  - `holdSec` / `reportTimeoutSec`
  - `parallel`(C-4에서 활성화, C-3에서는 disabled로 1 고정)
- **이력 목록**: 최근 50건, status / 경과 시간 / 기동자
- **개별 실행 상세**:
  - 각 phase의 타임스탬프(Phase A의 `InterviewFlowResult`를 그대로 유용)
  - screenshot(인라인 표시)
  - video(HTML5 video tag, GCS signed URL)
  - trace(zip 다운로드 링크 + Playwright trace viewer 기동 URL)
  - transcript(채팅 패널 추출. `observers.ts`를 확장)
  - result.json(접기 형태로 raw 표시)

**설계 포인트**

- **NextAuth로 개인 로그인 필수**: `authGuard`를 통과하는 위치에 둔다. 누가 돌렸는지는 `createdBy`로 기록
- **접근 권한**: `REACT_APP_ENV`가 prod이면 404 + middleware에서 단락. 나아가 DB에 `is_qa = true`인 user role을 만들어 2단계로 좁히는 안도 있음(C-3 안에서 구현)
- **route group `(debug)/`**: URL에는 나타나지 않고 빌드 시에도 논리적으로 분리. `next.config.mjs`의 rewrites로 prod 빌드에서만 이 route group을 제외하는 설계도 검토(`process.env.REACT_APP_ENV === 'prod'`로 `pageExtensions`를 전환)
- **CLAUDE.md의 3층 패턴**: page = thin, components/contents/debug-e2e-runner = 로직 담당, components/features/* = 세부 부품

**완주 체크**

```bash
# dev로 기동
npm run dev

# QA를 상정해 /debug/e2e-runner에 접속
open http://localhost:3000/debug/e2e-runner

# 폼 입력 → Run → 라이브로 status가 갱신
# 완주 후 video/screenshot/transcript가 화면에 표시된다

# 같은 화면에 prod에서 접속하면 404
REACT_APP_ENV=prod npm run dev
curl -i http://localhost:3000/debug/e2e-runner
# → HTTP/1.1 404
```

---

### C-4: 부하 테스트 모드

**목적**: QA가 화면에서 병렬도 / 지속 시간을 지정해 부하 테스트를 기동할 수 있게 한다.

**변경점**

- C-3의 폼에 `parallel`(1 / 10 / 50 / 100)과 `durationSec`을 추가
- `/api/dev/e2e-run`이 `parallel * 1`개의 Cloud Run Job을 기동(혹은 Job tasks 기능을 사용)
- 결과 집계 화면: 성공률 / 각 phase의 P50/P95 / Cloud Logging으로의 deep link
- Phase B의 infra(NAT / Cloud Armor allowlist / SA quota)가 전제 조건

**주의**:

- 병렬 100까지 올리면 1회 실행에 수천 엔~수만 엔의 Cloud 이용료가 발생할 것으로 상정. **기동 시 확인 모달 필수**
- 기동자·병렬도·지속 시간을 Cloud Logging에 반드시 기록

상세는 C-3 완료 후 별도 설계.

---

## 5. 디렉터리 구조(최종형)

```
app1-frontend/
├── src/
│   ├── app/
│   │   ├── api/
│   │   │   └── (debug)/                        # Route Group(URL에 나오지 않음)
│   │   │       └── dev/
│   │   │           ├── issue-token/route.ts    # C-1 신설(POST /api/dev/issue-token)
│   │   │           └── e2e-run/
│   │   │               ├── route.ts            # C-3 신설(POST/GET /api/dev/e2e-run)
│   │   │               └── [runId]/route.ts    # C-3 신설(GET /api/dev/e2e-run/[runId])
│   │   └── (debug)/                            # C-3 신설, page용 route group
│   │       └── debug/
│   │           └── e2e-runner/
│   │               ├── page.tsx
│   │               ├── layout.tsx
│   │               └── README.md               # QA용 사용 가이드
│   ├── components/contents/
│   │   └── debug-e2e-runner/                   # C-3 신설, 3층 패턴 준수
│   ├── libs/
│   │   └── session-token.ts                    # 기존. C-1에서 payload 확장
│   ├── middleware.ts                           # C-1/C-3에서 /debug/*와 /api/dev/*의 가드 추가
│   └── e2e/
│       ├── runner/
│       │   ├── cloud-run-entry.ts              # C-2 신설
│       │   └── upload-artifacts.ts             # C-2 신설
│       ├── helpers/
│       │   ├── auth.ts                         # C-1에서 issueAuthToken() 추가
│       │   └── config.ts                       # C-1에서 E2E_TOKEN_API_URL 추가
│       └── Dockerfile                          # C-2 신설
├── prisma/
│   ├── schema.prisma                           # C-3에서 E2eRun 모델 추가
│   └── migrations/                             # 위와 같음
├── cloudbuild/
│   └── e2e-runner.yaml                         # C-2 신설
└── ...

app2-gcp-infra/                                # 별도 리포지토리
├── modules/
│   └── run-job-e2e-runner/                     # C-2 신설
└── environments/development/
    └── setup_e2e_runner.tf                     # C-2 신설
```

---

## 6. 보안·운영상의 주의

### 6.1 prod 유출 방지(가장 중요)

- **3단 가드**:
  1. `next.config.mjs`의 `pageExtensions`를 `REACT_APP_ENV === 'prod'`일 때 `(debug)/` 제외(빌드 시에 물리적으로 배제)
  2. `middleware.ts`에서 `/debug/*`와 `/api/dev/*` `/api/dev/*`를 prod에서는 404로 단락
  3. 각 API route의 첫머리에서 `if (process.env.REACT_APP_ENV === 'prod') return new Response(null, { status: 404 })`
- **Cloud Run의 env**: `E2E_TOKEN_SECRET`은 dev 환경의 Secret Manager에만 존재. prod 환경에는 secret 자체를 만들지 않는다
- **CI 체크**: prod 빌드에서 `/debug/e2e-runner`에 접속해 404가 반환되는 것을 반드시 검증하는 CI step을 `cloudbuild/web.yaml`에 추가

### 6.2 Cookie / 개인정보

- 테스트용 사용자는 **반드시 e2e 전용 계정**(실재하는 지원자가 아님). DB seed로 고정 ID(`e2e-test-001` 등)를 투입
- 발급한 session-token은 로그에 남기지 않는다(mask 처리)
- GCS의 artifacts는 dev 전용 버킷, retention 30일, IAM은 팀 한정

### 6.3 비용 제어

- C-3 단계: max-instances=1, 월 ~$10 상정
- C-4 단계: max-instances=100이지만, 기동 시 확인 모달 + Cloud Run Job의 `--max-retries=0`으로 폭주 방지
- Cloud Logging으로 `e2e-runner`의 기동 횟수를 주간 리포트화

---

## 7. 기존 구현 중 재이용할 것

| 기존 자산 | 재이용처 | 비고 |
|---|---|---|
| `src/libs/session-token.ts`의 `createSessionToken()` | C-1: `/api/dev/issue-token` | 알고리즘 HS256 / NEXTAUTH_SECRET 유용 |
| `/api/ats/ats1/loginless/session/route.ts` | C-1의 템플릿 | 거의 같은 형태의 플로우이므로 패턴 답습 |
| `src/e2e/runner/`(A-7) | C-2의 Cloud Run Job entry | 인수를 env 경유로 바꾸기만 하면 됨 |
| `src/e2e/helpers/observers.ts` | C-3의 transcript 추출 | 기존 카운터 + transcript 추출을 추가 |
| Phase A의 `InterviewFlowResult` | C-3의 result.json | 그대로 GCS에 기록 → 화면에 표시 |
| Cloud Run Job의 terraform module(migration/seed용) | C-2의 terraform | 패턴 답습(app2-gcp-infra) |

---

## 8. 남은 과제(착수 전에 확정하고 싶은 것)

1. **prod 유출 방지의 "빌드 시 제외"는 정말 필요한가**
   - middleware + route 가드로 충분한지, `next.config.mjs`의 물리적 배제까지 들어갈지. 후자는 구현이 무거운 편
   - 권장: middleware + route 가드로 시작하고, 운영 사고에 한 번이라도 근접하면 물리적 배제를 추가
2. **테스트용 사용자의 DB seed**
   - 기존 `prisma db seed`에 추가할지, 전용 seed script를 만들지
   - dev / sandbox의 DB에 매번 투입되어야 한다
3. **GCS 버킷의 명명·권한**
   - `e2e-runs-development` / `e2e-scenarios-development` 2개로 충분한지
   - 인증 사용자에게는 signed URL로만 공개하고, 직접 접근은 IAM으로 금지
4. **C-4의 부하 테스트 비용 승인 플로우**
   - 병렬 100으로 1회 실행에 수천~수만 엔. 누구의 승인으로 실행할 수 있게 할지(역할 분리 / 승인 화면)

이것들은 C-1 착수 시에 결정할 필요는 없고, C-3 / C-4 직전에 논의하면 충분하다.

---

## 9. Verification(end-to-end 검증 절차)

C-3 완료 시점에 상정하는 QA 조작 플로우:

1. QA가 `https://app.development.app2.app0-dev.example/debug/e2e-runner`에 접속
2. Cognito로 로그인(개인 계정)
3. 폼에 `companyCode = company1`, `jobCode = company1-v1`, `scenario = default`, `holdSec = 60`을 입력
4. "Run" 버튼
5. 화면에서 라이브 status가 갱신(pending → running → completed)
6. 완주 후 화면 아래에:
   - Phase 1~4의 타임라인
   - 동영상(인라인 플레이어)
   - 채팅 transcript(지원자 발화 + AI 응답)
   - 스크린샷 5~10장
   - trace.zip 다운로드 링크
   - result.json(접기)
7. 같은 URL을 prod 도메인에서 열면 404

C-4 완료 시점에 상정하는 조작: 위에 더해 `parallel = 10`, `durationSec = 300`을 지정해 10병렬 부하 테스트를 기동할 수 있다.

---

## 10. PR 전략

Phase A와 같은 「1스텝 = 1 PR」을 답습:

| PR | 브랜치 |
|---|---|
| C-1 | `feature/e2e-c1-issue-token` |
| C-2 | `feature/e2e-c2-cloud-run-job` |
| C-2-infra | `feature/e2e-c2-tf-runner` (app2-gcp-infra) |
| C-3 | `feature/e2e-c3-debug-page` |
| C-3-prisma | `feature/e2e-c3-prisma-e2e-run` |
| C-4 | `feature/e2e-c4-loadtest-mode` |

각 PR에서 반드시 다룰 것:

- 개요 / 변경 내용 / 동작 확인 절차(Phase A와 동일)
- **dev/prod 가드의 확인 step**(middleware + route에서 404를 반환하는 것을 curl로 보여줌)
- 보안 리뷰 관점(Cookie 유출, prod 영향, 비용)

---

## 11. 관련 문서

- `20260429-ai-interview-loadtest-feasibility.md`(Phase 0: 실현 가능성 확인)
- `20260429-ai-interview-loadtest-implementation-plan.md`(Phase A: 1면접 E2E 자동화)
- 본서(Phase C: QA용 GUI화)
- 후속: `20XXXXXX-ai-interview-loadtest-phase-b.md`(Phase B: 부하 테스트 본 실행, 본서 C-4와 합류 예정)

---

## 12. 진행 방식

1. **본서를 리뷰**(특히 §6 보안, §8 남은 과제)
2. **C-1 착수**: dev 한정 테스트용 토큰 발급 API
3. **Phase A의 A-6 / A-7과 병행 가능**: C-1은 A의 인증 기반에 의존하지만, A-6/A-7과는 코드상의 충돌이 거의 없으므로 병행해서 진행할 수 있다
4. **C-2는 app2-gcp-infra 측 PR과 동기**: infra와 app의 PR을 1세트로 머지
5. **C-3 완료 = QA 인계 가능 라인**: 여기서 한 번 QA가 만져 보게 하고 피드백
6. **C-4는 Phase B 본체(infra 스케일)와 합류**: 별도 문서로 분리할 가능성 있음
