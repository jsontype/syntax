# 프롬프트 버전의 env화와 버전 디렉터리 삭제 설계·구현 계획

작성일: 2026-09-10
최종 갱신: 2026-09-10
상태: 진행 중

## 이 파일의 역할

프롬프트 버전을 환경 변수로 옮기고, `/v0` `/v2/interview` `/v3`를 삭제하기까지의 설계와 구현 TODO.

- 상류: [`research/2026/20260908-interview-route-version-matrix.md`](../../research/2026/20260908-interview-route-version-matrix.md), [`research/2026/20260910-interview-route-version-usage.md`](../../research/2026/20260910-interview-route-version-usage.md), [`discussion/2026/20260908-interview-route-design.md`](../../discussion/2026/20260908-interview-route-design.md)
- 관련: [`docs/design/interview-route-architecture.md`](../../../../docs/design/interview-route-architecture.md), PR #5405 / #5446 / #5447 / #5450 / app1-gcp-infra#511 / app1-gcp-infra#512 / app2-gcp-infra#918 / app1-ai-backend#2149
- 정본 리포지토리: app1-frontend(ai-backend의 yaml 추가와 2개의 infra 리포지토리에 걸친다)

## 전제

따르는 결정(discussion의 결정 로그 2026-09-10):

- 프롬프트 버전은 env(`NEXT_PUBLIC_PROMPT_VER`)에 둔다. 경로에 드러내지 않는다. 쿼리 덮어쓰기는 두지 않는다
- 버전 디렉터리는 배포 단위마다 단계적으로 삭제한다
- `selected` / `ap` 계열의 수용처는 `/interview` 아래에 신설하고, 옛 URL은 `rewrites`로 유지한다
- 컴포넌트 구현 버전은 보류(조정 필요)
- env 값은 **service1 / service2 / entry 모두 `v4`**(env를 참조하는 라우트의 씬은 모두 v4를 갖고 있다)

### 페이즈 분할(2026-09-10 결정)

**먼저 service1(service1 취업 준비)만 대상으로 하고, 그 뒤에 범위를 넓힌다.**

| 페이즈 | 대상 | 내용 |
| --- | --- | --- |
| **Phase 1(이번)** | service1 | env reader 추가 → service1의 env를 `v4`로 → `questions.config.ts`를 버전 없는 라우트로 → `src/app/v3` 삭제 |
| **Phase 2a** | service2 | env를 `v4`로 한다. `selected`도 env 참조로 맞추고, ai-backend에 `interviews/selected/config.v4.yaml`을 추가한다 |
| Phase 2b | service2 | `selected`의 수용처 신설 + `interviews/selected/config.v4.yaml` 추가 → `/v2/interview/selected` 삭제 |
| Phase 3 | entry | env를 `v4`로. company1 사내 12 + company3 1개 모집의 DB 이관 → `src/app/v0` 삭제 |
| Phase 4 | 전체 | 컴포넌트 구현 버전이 결정된 뒤 `/v2/interview/{custom,ap/custom,mobile/*}` |

Phase 1에서는 **`src/app/interview` 아래의 전체 13개 페이지를 일제히 env화하지 않는다.**
`trial` / `focused` / `self-pr`의 6개 페이지만 env 참조로 하고, 나머지는 리터럴 그대로 남긴다.
리터럴이 「그 라우트는 아직 env의 영향을 받지 않는다」는 가드가 되어,
나중에 entry의 env를 올렸을 때 v4를 갖지 않는 씬(`tutorial` 등)이 휘말리지 않는다.

스코프 외:

- **`src/app/v2/feedback-report`**(service1이 사용 중)
- `/v2/interview/**`와 `src/app/v0`(Phase 2 / 3 / 4)
- `<sceneType>`의 동적 세그먼트화, 디바이스 축 통합

## 설계

### 용어

| 용어 | 의미 |
| --- | --- |
| 프롬프트 버전 | LLM 세대. ai-backend의 `app/yaml/interviews/<scene>/config.v<N>.yaml`에 대응(v1 = 4o-mini / v2 = Gemini 2.5 Flash / v3 = Gemini 3 / v4가 존재하는 씬도 있다) |
| 배포 단위 | 1 GCP 프로젝트 = 1 Cloud Run web 서비스 = 1 Cloud Build trigger. 가동 중인 것은 6개 |
| 버전 디렉터리 | `src/app/v0` / `src/app/v2` / `src/app/v3` |
| 수용처 | `/interview` 아래에 없는 `selected` / `ap` 계열 라우트의 이전 대상 |

### env reader

`src/types/prompt-version.ts`를 신규 작성한다. `src/types/stt-version.ts`와 같은 구조
(타입 + `VALID_*` + `*_DEFAULT` + 타입 가드 + `*.test.ts`)로 한다.

```ts
export type PromptVersion = 'v1' | 'v2' | 'v3' | 'v4';
export const VALID_PROMPT_VERSIONS: readonly PromptVersion[] = ['v1', 'v2', 'v3', 'v4'] as const;
export const PROMPT_VERSION_DEFAULT: PromptVersion = 'v1';

export const readPromptVersionFromEnv = (): PromptVersion => /* NEXT_PUBLIC_PROMPT_VER ?? 기본값 */;
```

- 쿼리 읽기(`readPromptVersionFrom*SearchParams`)는 만들지 않는다. `stt-version.ts`와의 차이는 이것뿐
- 택하지 않은 안: `src/configs/` / `src/libs/`에의 배치(버전 축 reader는 `src/types/`가 기존의 두는 위치)
- `v4`를 타입에 포함한다. service1 / service2의 목표값이며, FE에서 v4를 넘기는 것은 이번이 처음이다
- `custom` 라우트는 대상 외. `promptVersion={company}`를 유지한다

### 버전 커버리지라는 제약

ai-backend는 존재하지 않는 `(scene, version)`을 요청받으면 500이 된다([research §8](../../research/2026/20260910-interview-route-version-usage.md)).
그러므로 **env 값을 바꿀 때는 「그 배포 단위가 쓰는 모든 씬 · 모든 섹션에, 그 버전의 yaml이 존재할 것」을 사전 확인한다**.
이 확인은 Step 3 / Step 4의 전제 조건으로 TODO에 포함한다.

| 배포 단위 | 사용하는 씬 | 목표 env | yaml 상황 |
| --- | --- | --- | --- |
| entry dev / stg / prod | **env 참조 라우트의 씬은 `trial` / `focused/{type}` / `self_pr` / `selected`만**(`tutorial` `trial_changing` `trial_part_time` `trial_applicant` `trial_en` `presentation`은 리터럴 `v1` 라우트라 env를 참조하지 않으며, `custom`은 기업 코드) | `v4` | `trial` / `self_pr` / `selected`는 v4 있음. `focused/{type}`는 type에 의존하지만 entry의 실제 액세스는 0건 |
| service1 prod | `trial`, service1의 질문 30개 씬 | `v4` | **31/31 완비. 추가 불필요** |
| service2 prod / stg | `trial`, `self_pr`, `selected` | `v4` | `trial` / `self_pr`는 v4 있음. **`interviews/selected/config.v4.yaml` 추가 1건이 필요**(대상 섹션 29건은 v4 완비) |

v4는 `gemini-3.5-flash-lite-genai-oidc` + `thinking_level: minimal`이며, v3(`gemini-3-flash-preview-genai-oidc`)보다 경량 티어.
**FE에서 v4를 넘기는 것은 이번이 처음**(운영 실적 제로)이므로, QA는 「라우트가 연결되는가」가 아니라 「응답 품질과 속도」를 봐야 한다.

### 데이터

이관 대상 DB 행(운영. `jobs.interview_url` / `job_route_urls.url`은 관리 화면에서 편집할 수 없으므로 SQL로 직접 갱신한다).

| 환경 | 테이블 | 대상 | 현재값 | 이관 후 |
| --- | --- | --- | --- | --- |
| entry prod | `jobs.interview_url` | company1 12행 | `/v2/interview/trial`(일부 `?stt=1`) | `/interview/trial`(`?stt=1`은 유지) |
| entry prod | `jobs.interview_url` | company1 3행 | `/v0/interview/trial` | `/interview/trial` |
| entry prod | `jobs.interview_url` | company3 1행 | `/v0/interview/custom/company3?stt=1` | `/interview/custom/company3?stt=1` |
| entry prod | `job_route_urls.url` | company1 1행 | `/v2/interview/trial?stt=1` | `/interview/trial?stt=1` |
| dev | `jobs.interview_url` | 9행(company3 / company49 / company1 / company2-ap) | `/v0` `/v2` `/v3` | 대응하는 버전 없는 라우트 |

service1 / service2의 DB에도 company1 사내 행이 동기화로 존재하지만, 실제 액세스는 없다(entry prod의 갱신에 따라가게 한다).

### 화면

신설하는 수용처(`/v2/interview`에서 이전. 컴포넌트는 현행 것을 그대로 쓴다).

| 새 라우트 | 이전 원본 | 렌더링 |
| --- | --- | --- |
| `/interview/selected/[sessionId]` | `/v2/interview/selected/[sessionId]` | `InterviewScreenV1STT` / `V1VAD` 전환 |
| `/interview/mobile/selected/[sessionId]` | `/v2/interview/mobile/selected/[sessionId]` | `MobileInterviewScreen` |

`ap` 계열(`/v2/interview/ap/custom/*`, `/v2/interview/mobile/ap/*`)은 컴포넌트 구현 버전이 결정된 뒤 이전한다.
`/v2/interview/mobile/ap/trial`은 production에서의 참조가 없고(dev의 `company2-ap-mobile`만), 이전 없이 삭제할 수 있을 가능성이 있다.

옛 URL은 `next.config.mjs`에 `rewrites`를 신설해 유지한다(`redirects`는 쓰지 않는다).
**`/v2/interview/selected`는 DB가 아니라 외부에서 생성한 링크의 쿼리(`interview_url=/v2/interview/selected`)로 넘어온다**
([이용 실태 조사 §11](../../research/2026/20260910-interview-route-version-usage.md)). 이 값은 Cookie에 들어가
setup 화면에서 `pushWithQuery`로 클라이언트 전환하므로, **rewrite의 철거 조건은 DB 행 이관 완료가 아니라
Service2 쪽 링크 생성의 전환 확인**이다. 클라이언트 전환에 rewrites가 적용되는지는 dev의 E2E에서 검증한다
(E2E의 입구 쿼리를 옛 URL 그대로 남겨 둔 것은 이 때문).

## TODO

### Step 1: env reader 추가와 trial / focused / self-pr의 env화

브랜치 `feature/interview-prompt-version-env`(`origin/main` 기점).

- [x] `src/types/prompt-version.ts`와 `src/types/prompt-version.test.ts`를 추가(`v1`~`v4`, env만, 기본 `v1`)
- [x] 대상 6개 페이지의 리터럴을 `readPromptVersionFromEnv()`로 교체
  （`interview/trial`、`interview/mobile/trial`、`interview/focused/[type]`、`interview/mobile/focused/[type]`、
  `(service1)/try/interview/self-pr`、`(service1)/try/interview/mobile/self-pr`）
- [x] `src/configs/service1/configs/questions.config.ts`의 30건 url을 `/v3/interview/focused/…` → `/interview/focused/…`로
- [x] `src/middleware/mobile-interview-redirect.ts`의 버전 없는 focused 규칙에서 subpath를 허용
      (`/^\/interview\/focused\/([^\/]+)$/` → `(\/.*)?$`. **끝에 슬래시가 붙은 URL이 SP 리다이렉트되지 않고 PC 화면이 나오는** 것을 방지한다.
      형제 규칙(`custom` / `trial-part-time` / v3 focused)은 원래부터 subpath를 허용하고 있었고, 버전 없는 focused만 예외였다)
- [x] `src/middleware/__tests__/mobile-interview-redirect.test.ts`에 focused 3케이스를 추가(그중 2건은 수정 전에 실패하는 것을 확인 완료)
- [x] `Dockerfile`에 `ARG` / `ENV NEXT_PUBLIC_PROMPT_VER`를 추가
- [x] `cloudbuild/web.yaml`의 `substitutions`에 `_NEXT_PUBLIC_PROMPT_VER: ''`와 build-arg 2곳을 추가
- [x] `cloudbuild/batch.yaml`은 대상 외로 했다(`_NEXT_PUBLIC_STT_VER` / `_TTS_VER`도 없고, batch 이미지는 면접 화면을 렌더링하지 않는다)
- 확인 결과: type-check 성공 / test 208 files · 2,536 passed · 16 skipped / lint 성공 / prettier 차분 없음

남은 것(Phase 1의 계속):

- [ ] `src/app/interview/**`의 다른 9개 페이지는 리터럴 그대로. Phase 2 / 3에서 대상 라우트를 넓힐 때 교체한다
- [ ] `src/app/v3` 삭제(env가 `v4`로 동작하는 것을 확인한 뒤)

**배포 순서(중요)**

`questions.config.ts`가 버전 없는 라우트를 가리키게 되었으므로, **service1의 env가 미설정인 채 이 변경이 배포되면,
본편 질문이 v3 → v1로 떨어진다**(`/try/interview/self-pr`도 v3 → v1). 이 틈을 만들지 않는 순서는 다음과 같다.

1. FE 변경(#5446)을 `main`에 머지한다(entry stg는 env 미설정 그대로 = 동작 불변)
2. **infra 변경(app1-gcp-infra#511)을 `main`에 머지하고, `live_production_service1`에 반영한다.**
   app1-gcp-infra의 `terraform apply`는 `live_production_service1`에의 push로 자동 실행된다
   (`.github/workflows/terraform-production-service1.yml`. PR에는 `terraform plan`이 자동 코멘트된다).
   이 시점에서 **app1-frontend 쪽의** `live_production_service1`에는 push하지 않는다
3. app1-frontend의 `live_production_service1`에 반영해 service1을 배포한다. 첫 빌드부터 `v4`가 구워져 들어간다

2를 3보다 먼저 하는 이유는, 순서가 반대면 3의 빌드가 env 미설정으로 돌아 **본편 질문이 v3 → v1로 떨어지기** 때문이다.
반대로 2 뒤 · 3 앞에 app1-frontend의 배포가 돌면, 그 빌드가 strict substitution
에러로 실패한다(배포되지 않을 뿐이고 가동 중인 서비스에는 영향이 없다). **2와 3은 연속해서 실시한다.**

### Step 2: infra에 substitution 추가(6개 배포 단위 · 값은 현상 유지)

- [x] `app1-gcp-infra`의 production-service1에 `NEXT_PUBLIC_PROMPT_VER = "v4"`를 추가(app1-gcp-infra#511)
  - `variables.tf` / `terraform.tfvars` / `main.tf`(`cloudbuild-frontend`의 substitutions와 `run-frontend`의 env)의 3개 파일 · 8행
  - **`cloudbuild-frontend-batch`에는 추가하지 않는다.** `cloudbuild/batch.yaml`이 `_NEXT_PUBLIC_PROMPT_VER`를 참조하지 않고,
    어느 yaml도 `substitution_option: ALLOW_LOOSE`를 설정하지 않았으므로 strict substitution 에러가 된다
    (`_NEXT_PUBLIC_STT_VER`를 service2에 넣었을 때도 web 쪽에만 추가했다)
  - `run-job` / `run-job-seed`는 면접 화면을 렌더링하지 않으므로 대상 외. `run-frontend`의 env는 기능적으로는 불필요하며,
    구워 넣은 값을 `gcloud run services describe`에서 읽을 수 있게 하려고 넣었다
- [x] `app1-gcp-infra`의 service2 stg / prod에 `NEXT_PUBLIC_PROMPT_VER = "v4"`를 추가(app1-gcp-infra#512)
  - `selected`는 당초 env의 영향을 받지 않았지만(page가 `promptVersion="v2"`를 리터럴로 갖고 있었다),
    버전 관리에서 벗어난 채가 되므로 env 참조로 맞췄다(#5447). 이에 따라 ai-backend에
    `interviews/selected/config.v4.yaml`을 추가했다(app1-ai-backend#2149)
  - **apply 계기가 stg와 prod에서 다르다.** stg-service2는 `main`에의 push(= PR 머지 시점),
    production-service2는 `live_production_service2`에의 push
    (`.github/workflows/terraform-{stg,production}-service2.yml`). stg에서 v4를 검증한 뒤 prod로 진행할 수 있다
- [x] `app2-gcp-infra`의 entry 3개 환경에 `NEXT_PUBLIC_PROMPT_VER = "v4"`를 추가(app2-gcp-infra#918)
  - **`/interview/trial` 계열 4,024 req / 40일이 v1 → v4로 바뀐다.** `jobs.interview_url`이 NULL인 168행(56개 사)이
    `NEXT_PUBLIC_INTERVIEW_URL = /interview/trial`로 fallback하므로 실제 고객을 포함한다. QA가 필요
  - 잠재 리스크: `/interview/focused/{type}`에 v4를 갖지 않는 씬이 지정되면 500(entry의 실제 액세스는 0건)
  - development / staging / production-entry-interview의 `variables.tf` / `terraform.tfvars` / `main.tf`(`cloudbuild-frontend`의 substitutions만)
  - **apply 계기가 환경마다 다르다.** development는 `main`에의 push(= PR 머지 시점), staging은 `infra-stg`,
    production은 `live_production_entry_interview`. frontend(web.yaml)의 빌드 원본은 각각
    `release/20260929` / `main` / `live_production_entry_interview`이며, **infra apply보다 먼저 #5446이
    그 환경의 frontend 브랜치에 올라가 있어야 한다**(순서를 잘못하면 다음 frontend 빌드가 strict substitution 에러)
  - 특히 development는 PR 머지로 즉시 apply되므로, **#5446이 `release/20260929`에 반영 완료된 것을 확인한 뒤 머지한다**
- 확인: Cloud Build 성공 + 각 환경의 면접 시작 요청의 `prompt_version`

### Step 3: service1을 버전 없는 라우트 + env `v4`로 옮긴다

- [ ] `src/configs/service1/configs/questions.config.ts`의 30건 url을 `/interview/focused/...`로 고쳐 쓰기
- [ ] service1 prod의 env를 `v4`로 한다
- [ ] dev의 `company1-llm-v3`(`/v3/interview/trial`)을 갱신
- [ ] `src/middleware.ts`의 matcher에서 `/v3`를 삭제, `src/middleware/mobile-interview-redirect.ts`의 v3 변환 규칙을 삭제
- [ ] `next.config.mjs`에 `/v3/interview/**` → `/interview/**`의 `rewrites`를 추가
- [ ] `src/app/v3`를 삭제
- 확인: dev에서 모의 면접(`trial`)과 본편 질문(`focused/*` 전체 30개 씬)을 통과시킨다. **모의 면접은 v1 → v4, 본편 질문은 v3 → v4로 바뀌므로**, 응답 품질과 속도의 QA가 필요
- 부산물: `self_perception`은 v3 yaml이 없어 현재 500이 되지만, v4에는 존재하므로 이관으로 해소된다

### Step 4a: service2를 env `v4`로 옮긴다

- [x] ai-backend에 `app/yaml/interviews/selected/config.v4.yaml`을 추가(app1-ai-backend#2149)
  - `config.v2.yaml`에 `trial` / `self_pr`의 v2 → v4와 같은 변경(model_name을 `gemini-3.5-flash-lite-genai-oidc`로,
    `thinking_level: minimal`, `thinking_budget` 삭제)을 적용한 것. `fixed_opening` / `fixed_closing`은 v1 그대로
  - `SELECTED_AVAILABLE_SECTIONS`의 29개 섹션은 v4 완비이므로 추가는 이 1개 파일뿐
- [x] `src/app/v2/interview/{selected,mobile/selected}/[sessionId]/page.tsx`를 env 참조로(#5447. base는 #5446)
- [x] service2 prod / stg의 env를 `v4`로 한다(app1-gcp-infra#512)
- 반영 순서: **ai-backend#2149 배포 → #5446 / #5447 → infra#512 → frontend의 각 배포 브랜치**.
  ai-backend가 먼저가 아니면 service2의 selected가 500이 된다
- 확인: Service2 입구(외부 쿼리 `interview_url=/v2/interview/selected`)에서 면접을 시작할 수 있을 것.
  **주요 동선(`trial` / `focused/self_pr`, 6,223 req / 41일 연속)과 selected가 v4로 바뀌므로** QA 범위는 넓다.
  stg-service2는 `main`에의 push로 apply되므로 prod 전에 검증할 수 있다
- 알려진 리스크: **entry 계열(env 미설정 = v1)에서 selected에 도달하면 500**(`selected/config.v1.yaml`이 없다).
  실제 액세스는 41일간 0건이고 DB에도 selected를 가리키는 행이 없으므로 허용한다

### Step 4b: `selected`의 수용처를 `/interview` 아래로 옮긴다

- [x] `src/app/v2/interview/{selected,mobile/selected}`를 `src/app/interview/` 아래로 `git mv`(#5447)
  - `promptVersion`은 env 참조로. 렌더링 컴포넌트는 변경 없음(PC = `InterviewScreenV1STT`/`V1VAD`, SP = `MobileInterviewScreen`)
  - **`src/app/interview/mobile/selected/layout.tsx`를 신설했다.** `/interview/mobile/layout.tsx`는 `mobile-root`
    div뿐이고 `MediaStreamProvider`를 갖지 않는다(`/v2/interview/mobile/layout.tsx`는 갖고 있었다). 이전만으로는
    SP에서 녹화와 STT가 동작하지 않게 된다
- [x] `next.config.mjs`에 `rewrites`를 추가(본 리포지토리 최초). `/v2/interview/selected/:path*`와
      `/v2/interview/mobile/selected/:path*`를 버전 없는 라우트로 보낸다
- [x] SP 분기의 버전 없는 규칙을 추가. **v2 규칙은 남긴다**(middleware는 rewrites보다 먼저 실행되므로, 옛 URL 직접 입력은
      v2 규칙 → `/v2/interview/mobile/selected` → rewrites 순서로 처리된다)
- [x] E2E는 입구 쿼리를 옛 URL 그대로 남기고, 도달 URL의 기대값만 버전 없는 것으로 변경(rewrites 경로까지 검증된다)
- 확인(dev에서 실기기 필요): 옛 URL에서 `/interview/selected/[sessionId]`로 착지할 것(**클라이언트 전환에 rewrites가
  적용되는가**가 핵심) / SP에서 녹화와 STT가 동작할 것 / `sections` 쿼리가 유실되지 않을 것
- [ ] **rewrites 철거(#5450에 준비 완료 · draft)**. 머지 조건은 **Service2가 링크 생성을 `/interview/selected`로
  전환한 것의 확인**. 철거 후에는 `/v2/interview/selected`가 404가 된다. 아울러 v2 selected용 SP 분기 규칙과
  E2E의 입구 쿼리도 버전 없는 것으로 맞춘다

### Step 5: entry의 DB 이관과 `/v0` 삭제

- [ ] company1 사내 12 + 3행, company3 1행, `job_route_urls` 1행의 UPDATE 문을 작성한다(`company-settings-ops` 절차를 따른다)
- [ ] company3을 `/interview/custom/company3`으로 옮기기 전에 `applicantSummaryId`의 동작 차이를 실기기로 확인한다
- [ ] dev의 9행도 마찬가지로 갱신
- [ ] `src/middleware.ts`의 matcher에서 `/v0`를 삭제, 변환 규칙을 삭제
- [ ] `src/app/v0`를 삭제
- 확인: company3의 1개 모집에서 면접 시작부터 리포트까지 통과시킬 것. company1 사내 모집의 버전이 v2 → v1로 내려가는 것에 대한 합의(미결 4)

### Step 6: 옛 명명 alias 철거(Step 1~5와 독립적으로 진행할 수 있다)

- [ ] `src/components/contents/interview-screen/index.ts`의 `InterviewScreen` / `InterviewScreenV2` alias를 삭제(참조 0)
- [ ] `src/components/contents/v2/interview-screen/index.ts`의 하위 호환 export를 삭제
- 확인: type-check / test

### Step 7: `/v2/interview`의 나머지(컴포넌트 구현 버전 결정 후)

- [ ] 미결 0의 결정에 따라 `/v2/interview/{custom,ap/custom,mobile/*}`를 이전하거나 삭제한다
- [ ] `src/app/v2/interview` 삭제 후에도 `src/app/v2/feedback-report`를 남긴다
- [ ] `src/configs/interview-forms/configs/company2-ap-interview-v{1,2}.config.ts`의 `completionUrl`과 `src/configs/applicant-summary/configs/company6-case-interview-solution.config.ts`의 `redirectUrl`을 갱신
- [ ] `job_route_urls.url`의 34행(운영) / 17행(dev)을 갱신
- 확인: 실제 고객 7개 사(baito-company12 / company48 / company2-ap / company9 / company42 / company43 / company44)의 동선

### 각 Step 공통

- [ ] E2E의 URL 직접 기재 20개 파일을 대응하는 Step에서 따라가게 한다
- [ ] `src/components/contents/interview-screen/__tests__/speech-to-text-restart-sends-start.test.ts`(`v2/stt`를 import)의 처리를 Step 7에서 결정한다

## 참조

- `src/types/stt-version.ts` / `src/types/tts-version.ts` — reader의 기존 구현
- `src/libs/interview-config.ts:21` — `interview_url`의 해석 순서(Cookie → Job → Env → Default)
- `src/middleware.ts:115-118` — matcher(`:117`의 `/v2/feedback-report`는 남긴다)
- `src/middleware/mobile-interview-redirect.ts:11-17`, `:129-183` — allowlist와 변환 규칙
- `Dockerfile:59-66`, `cloudbuild/web.yaml:20-21`
- app1-ai-backend: `app/utils/yaml_loader/main.py:25-29`、`app/services/interview_config_resolver.py:419-449`
- app1-gcp-infra: `650135c`(service2에 STT/TTS의 substitution을 추가한 실례)
