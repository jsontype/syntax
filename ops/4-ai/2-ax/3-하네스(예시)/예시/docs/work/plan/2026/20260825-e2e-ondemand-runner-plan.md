# QA용 E2E 온디맨드 실행 기반 구현 계획(D-1)

> **For agentic workers:** 본 계획은 Task / Step 단위로 위에서부터 순서대로 실행한다. Step은 checkbox(`- [ ]`)로 진행 상황을 관리하며, 각 Step의 `Run:` / `Expected:`를 반드시 대조할 것. Expected와 다른 결과가 나오면 중단하고 사용자에게 확인한다.

**Goal:** `gcloud run jobs execute` 한 번으로 e2e가 dev 환경을 대상으로 실행되고, GCS에 리포트 일체가 나오며, exit code가 결과(0=통과 / 1=테스트 실패 / 2=기반 이상·전체 skip)를 반영하는 상태를 만든다(= 설계서 D-1의 완주 체크 달성).

**Architecture:** Slack 기동(D-2)의 앞 단계. Cloud Run Job `e2e-runner`(Playwright 동봉 이미지)가 preset registry를 해석 → login-setup으로 session을 자동 확립 → 대상 spec 실행 → JSON 집계 + 0건 가드 → GCS `e2e-runs/{RUN_ID}/`로 업로드. 실패 감지는 monitor-run(Terraform)을 선행한다.

**Tech Stack:** Playwright 1.59.1 / tsx ^4.22.0(devDeps 실재 확인 완료) / @google-cloud/storage ^7.16.0(deps 실재 확인 완료) / Cloud Build + Artifact Registry / app2-gcp-infra `modules/run-job` + `monitor-run`

**설계서:** `docs/work/plan/2026/20260825-e2e-ondemand-runner-design.md`(**리뷰 중 — 승인 전에는 구현에 착수하지 않는다**)

---

## 전제 지식(구현자용)

- **skip의 구조**: 거의 모든 spec이 `hasAuthState()`(state 파일의 존재만 확인)와 `E2E_AUTH_JOB_CODE` 일치 여부로, 음성 계열은 추가로 WAV 존재 여부로 skip한다. 대응하지 않는 값이면 **전체 skip + exit 0**(bogus job_code로 실측 재현 완료). 0건 가드가 필수인 것은 이 때문이다.
- **state 해석**(`src/e2e/helpers/config.ts:68-78`): per-env → per-job → `state.json` 폴백. **클린 컨테이너에서는 항상 `state.json`에 수렴**하므로 login-setup의 저장 위치와 후속 spec의 읽기 위치가 일치한다.
- **login-setup**(`src/e2e/specs/auth/login-setup.spec.ts`): `E2E_LOGIN_EMAIL` / `E2E_LOGIN_PASSWORD`가 없으면 skip. `E2E_LOGIN_COMPANY_CODE`(기본값 `company2-ap`) / `E2E_LOGIN_JOB_CODE`(기본값 `E2E_AUTH_JOB_CODE` → `company2-ap-v3`)를 **preset에서 반드시 export한다**(기본값이 company2 고정이기 때문).
- **reporter 현황**(`playwright.config.ts:29`): `CI ? [list, html] : [list]`. `CI=1`로 하면 `retries: 2`가 연동돼 30분급 spec이 최대 3회 돌기 때문에, **runner에서는 CI를 설정하지 않고 config 측을 상시화한다**(Task 2).
- **WAV**: `src/e2e/helpers/browser-args.ts`가 `voice-gen/output/script-applicant-{greeting,vad-trigger}/applicant.wav`를 하드코딩 참조한다. `output/`은 gitignore(`src/e2e/voice-gen/.gitignore:2`)이므로 **커밋 대상은 새 경로**로 한다(Task 1).
- **trace에 인증 정보가 남는다**: `trace: 'retain-on-failure'`이므로 login-setup의 인증 POST가 trace에 기록될 수 있다 → login-setup 단계는 `--trace=off`로 실행(Task 3).
- **이미지**: 기존 builder/runner 스테이지는 alpine / amazonlinux 계열이라 Playwright의 브라우저 의존성과 궁합이 나쁘다 → e2e 스테이지는 Playwright 공식 이미지를 사용한다. **태그는 `package.json`의 `@playwright/test` 버전과 반드시 일치시킨다**(불일치하면 브라우저 리비전이 어긋난다).
- **비밀 정보**: Secret Manager 명명은 `app2-${env}-{NAME}`(`cloudbuild/web.yaml:12` 선례).
- **infra**: 실체는 app2-gcp-infra(별도 저장소). 추가 레시피는 `docs/work/plan/2026/20260622-auto-submission-minutes-after-implementation.md:593-710`에 전문이 있다(run-job / run-job-scheduler / monitor-run). scheduler는 이번에 **붙이지 않는다**(온디맨드).
- **GCS**: 버킷은 기존 `app2-development-datalake`에 `e2e-runs/` prefix로 함께 쓴다. D-1은 업로드만 하므로 서명 URL은 불필요(서명 URL은 D-2의 Slack 링크에서 처음 필요 — 설계서 §8에서 D-1에 두었던 `gcs.server.ts` 추출 리팩터를 **D-2로 미룬다**. 차이점으로 명기).

---

## Phase D-1: runner의 Cloud Run Job화

브랜치: `feature/e2e-d1-runner-job`(app1-frontend) + `feature/e2e-d1-run-job`(app2-gcp-infra, 1세트로 머지)

### Task 0: 착수 게이트(모두 YES가 될 때까지 구현에 들어가지 않는다)

- [ ] **Step 0-1: 설계서 승인 확인** — 설계서 §7 가운데 결정 3건(admin 철회 + 기존 PR close / E2eRun 폐지 / 인증 순서)에 답변이 달려 있을 것
- [ ] **Step 0-2: npm install 금지령 해제 확인** — 계속 중이면 Task 4(이미지 빌드) 이후를 보류하고, Task 1~3의 코드 준비까지만 하고 멈춘다
- [ ] **Step 0-3: 기존 PR close**(승인 후)
  Run: `gh pr close 1236 1237 1238 --repo company1/app1 --comment "후속: app1-frontend docs/work/plan/2026/20260825-e2e-ondemand-runner-design.md(stale-pr-triage 권장대로 close)"`
- [ ] **Step 0-4: app2-gcp-infra를 클론해 실물 확인**
  Run: `gh repo clone company1/app2-gcp-infra && ls app2-gcp-infra/modules | grep -E 'run-job|monitor-run'`
  Expected: `run-job` / `run-job-scheduler` / `monitor-run`이 존재(없으면 설계서 §3-2의 🔍가 어긋나므로 중단·보고)
- [ ] **Step 0-5: dev 테스트 계정 확인** — `E2E_LOGIN_EMAIL/PASSWORD`에 사용할 계정이 존재하고, VPN 접속 상태에서 `/sign-in?company_code=company1&job_code=company1-v1`로 로그인할 수 있을 것(수동 1회). **이 계정으로 들어갈 수 있는 job 목록을 기록**(preset의 "D-1 대응 가능 여부" 열의 재료)

### Task 1: WAV의 고정 애셋화

**Files:**
- Create: `src/e2e/fixtures/audio/applicant-greeting.wav` / `src/e2e/fixtures/audio/applicant-vad-trigger.wav`
- Edit: `src/e2e/helpers/browser-args.ts`(WAV 경로 상수를 fixtures 우선 + voice-gen/output 폴백의 2단 해석으로 변경 — 로컬 개발자의 기존 운용을 깨지 않는다)

- [ ] **Step 1-1: WAV 생성**(Docker 기동이 전제)
  Run: `cd src/e2e/voice-gen && ./generate.sh --build && ./generate.sh sample/script-applicant-greeting.yaml && ./generate.sh sample/script-applicant-vad-trigger.yaml`
  Expected: `output/script-applicant-greeting/applicant.wav`와 `output/script-applicant-vad-trigger/applicant.wav`가 생성된다
- [ ] **Step 1-2: fixtures로 복제·커밋 대상화**(실제 크기를 기록하고, 설계서 §4-5의 "총 400KB 남짓"을 실측값으로 갱신)
- [ ] **Step 1-3: `browser-args.ts`의 경로 해석을 2단화**하고, `hasApplicantWav()` / `hasApplicantTriggerWav()`가 fixtures만으로 true가 되는지 확인
  Run: `npx tsx -e "const b=require('./src/e2e/helpers/browser-args'); console.log(b.hasApplicantWav(), b.hasApplicantTriggerWav())"`
  Expected: `true true`(voice-gen/output을 삭제한 상태에서도)

### Task 2: playwright.config.ts의 reporter 상시화

**Files:** Edit: `playwright.config.ts`

- [ ] **Step 2-1:** `reporter`를 CI 분기에서 상시 설정으로:
  `[['list'], ['html', { open: 'never' }], ['json', { outputFile: 'src/e2e/test-results/result.json' }]]`
  `retries`의 `CI` 연동은 현행 유지(runner는 CI를 설정하지 않는다)
- [ ] **Step 2-2: 동작 확인**(VPN 접속 상태에서, 인증이 필요 없는 smoke로)
  Run: `npm run e2e -- src/e2e/specs/smoke.spec.ts`
  Expected: `playwright-report/`와 `src/e2e/test-results/result.json`이 생성되고, json 내 `stats`에 passed/failed/skipped가 들어간다

### Task 3: `src/e2e/runner/` 신설

**Files:**
- Create: `src/e2e/runner/presets.ts`(타입 + registry)
- Create: `src/e2e/runner/run.ts`(엔트리)
- Create: `src/e2e/runner/upload.ts`(`@google-cloud/storage` 직접 사용 — `import-postal-code.ts` 선례의 방식)
- Create: `src/e2e/specs/runner/presets.spec.ts`(registry⇔spec 정합 체크. vitest는 `src/e2e`를 제외하므로 **Playwright test로 구현**: 브라우저가 필요 없는 Node 어서션만)
- Edit: `package.json`（`"e2e:runner": "tsx src/e2e/runner/run.ts"`）

- [ ] **Step 3-1: presets.ts** — 설계서 §4-2의 표를 옮긴다. 각 preset = `{ key, companyCode, jobCode, specs: string[], wavRequired, loginCompanyCode, loginJobCode, taskTimeoutSec, d1Ready }`. jobCode(baito의 UUID 등)는 flows의 기존 상수에서 import(e2e 트리 안이므로 레이어 규약 위반이 아니다)
- [ ] **Step 3-2: presets.spec.ts** — 각 preset의 `specs` 경로가 실재하고, 해당 spec 파일 안의 `E2E_AUTH_JOB_CODE` 대조값(strict/prefix)과 preset의 jobCode가 모순되지 않음을 텍스트 검사로 assert
  Run: `npm run e2e -- src/e2e/specs/runner/presets.spec.ts`
  Expected: pass(registry와 spec에 괴리가 있으면 여기서 실패한다)
- [ ] **Step 3-3: run.ts** — 처리 순서:
  1. env `E2E_PRESET` / `RUN_ID` / `E2E_BASE_URL`(기본값 dev)을 검증. 잘못된 preset이면 등록 목록을 stderr에 출력하고 exit 2
  2. login-setup을 단독 실행(**trace 비활성**):
     `npx playwright test src/e2e/specs/auth/login-setup.spec.ts --trace=off`에 `E2E_LOGIN_EMAIL/PASSWORD`(Secret 유래) + preset의 `loginCompanyCode/loginJobCode`를 넘긴다. 실패 → exit 2
  3. 본 실행: `E2E_AUTH_JOB_CODE=<preset.jobCode> npx playwright test <preset.specs...>`(exit code는 보관만 하고 즉시 종료하지 않는다)
  4. `result.json`을 읽어 `{passed, failed, skipped, flaky, durationMs, failedCases[]}`를 집계 → `summary.json`에 기록
  5. **0건 가드**: `passed + failed + flaky === 0` → exit 2
  6. upload.ts로 `playwright-report/` `src/e2e/test-results/`(trace/video 포함) `summary.json`을 `gs://app2-development-datalake/e2e-runs/{RUN_ID}/`로 업로드. 업로드 실패 → exit 2
  7. exit: 테스트 실패가 있으면 1, 그 외 0
- [ ] **Step 3-4: 로컬 전 구간 확인**(VPN + Docker 불필요. 테스트 계정의 env를 직접 넘긴다)
  Run: `E2E_PRESET=smoke RUN_ID=local-1 E2E_LOGIN_EMAIL=… E2E_LOGIN_PASSWORD=… GCP_PROJECT_ID=app2-development npm run e2e:runner`
  Expected: exit 0, GCS `e2e-runs/local-1/`에 report 일체(로컬 ADC: `gcloud auth application-default login` 전제)
- [ ] **Step 3-5: 0건 가드 확인**
  Run: `E2E_PRESET=smoke E2E_AUTH_JOB_CODE=bogus …`(run.ts에 테스트용 오버라이드를 허용) 또는 일시적으로 불일치 preset으로 실행
  Expected: exit 2, stderr에 「전 케이스 skip」

### Task 4: 이미지와 Cloud Build(npm 금지령 게이트 안쪽)

**Files:**
- Edit: `Dockerfile`(`e2e-runner` 스테이지 추가. `FROM mcr.microsoft.com/playwright:v1.59.1-jammy` — **`@playwright/test` 버전과 일치시킨다**. `npm ci`(devDeps 포함·`NODE_ENV` 미설정) → 소스 COPY. ENTRYPOINT 없음 = Job의 `command`가 진입점)
- Create: `cloudbuild/e2e-runner.yaml`(`cloudbuild/batch.yaml`을 답습: build → `:e2e-latest` / `:e2e-$SHORT_SHA` 태그 → push만. 헤더 주석에 "Job 갱신은 app2-gcp-infra에서 관리"라고 명기)

- [ ] **Step 4-1: 로컬 빌드**
  Run: `docker build --target e2e-runner -t e2e-runner:local .`
  Expected: 빌드 성공, `docker run --rm e2e-runner:local npx playwright --version`이 1.59.1
- [ ] **Step 4-2: 컨테이너 내 스모크**(VPN 제약이 있으므로 도달성은 Task 6에서 확인. 여기서는 기동과 preset 해석까지)
  Run: `docker run --rm -e E2E_PRESET=bogus e2e-runner:local npm run e2e:runner`
  Expected: exit 2 + 등록된 preset 목록이 표시된다

### Task 5: app2-gcp-infra(별도 저장소 PR, app 측 PR과 1세트)

레시피: `docs/work/plan/2026/20260622-auto-submission-minutes-after-implementation.md:593-710`을 답습.

- [ ] **Step 5-1: Secret 등록** — `app2-development-E2E_LOGIN_EMAIL` / `app2-development-E2E_LOGIN_PASSWORD`
- [ ] **Step 5-2: `module "run-job-e2e-runner"`** — image `…/app1-frontend:e2e-latest`, `command = ["npm","run","e2e:runner"]`, env `E2E_BASE_URL`, `secrets_variables`에 위 2건, `max_retries = 0`, `parallelism = 1`, timeout은 가장 긴 preset(company2 계열)을 보고 7200s에서 시작
- [ ] **Step 5-3: `module "monitor-run"`**(`is_job = true` + 기존 Slack notification channel) — 본체의 알림 조건이 "실패 시만"인지 모듈 구현으로 확인(설계서 §3-2의 🔍 해소)
- [ ] **Step 5-4: scheduler는 추가하지 않는다**는 것을 PR 설명에 명기(온디맨드 방침)

### Task 6: 실기 완주 체크(= 설계서 D-1 완주 조건)

- [ ] **Step 6-1: smoke 실행**
  Run: `gcloud run jobs execute e2e-runner-app2-development --region=asia-northeast1 --project=app2-development --update-env-vars E2E_PRESET=smoke,RUN_ID=d1-check-1 --task-timeout=900 --wait`
  Expected: 실행 성공, `gs://app2-development-datalake/e2e-runs/d1-check-1/`에 playwright-report + summary.json
- [ ] **Step 6-2: execution overrides의 의미론 확인**
  Run: `gcloud run jobs describe e2e-runner-app2-development --region=asia-northeast1 --format='value(template.template.containers[0].env)'`
  Expected: Job 정의의 env에 `E2E_PRESET=smoke`가 **남아 있지 않다**(overrides가 실행 단위임. 남아 있으면 설계의 동시 실행 전제를 재검토하고 보고)
- [ ] **Step 6-3: 실패 계열** — bogus preset 실행 → exit 2 + Job 실패, **monitor-run 경유의 Slack 알림이 도착하는지** 확인
- [ ] **Step 6-4: 면접 계열 프리셋 1개**(테스트 계정으로 들어갈 수 있는 preset에서 선택)를 실행해, WAV 동봉·session 자동 발급의 전 경로를 통과시킨다. dev에 생성된 면접 세션의 뒷정리(전용 모집/횟수 리셋)를 확인
- [ ] **Step 6-5: 실측 기록** — 각 preset의 실제 실행 시간을 registry의 `taskTimeoutSec`에 반영하고, 설계서 §4-2의 예상 시간을 실측으로 갱신

### PR 구성

| PR | 저장소 | 내용 |
|---|---|---|
| `feature/e2e-d1-runner-job` | app1-frontend | Task 1~4(WAV fixtures / reporter / runner / Dockerfile / cloudbuild yaml) |
| `feature/e2e-d1-run-job` | app2-gcp-infra | Task 5(run-job + secrets + monitor-run). app 측과 1세트로 머지 |

---

## Phase D-2~D-4(개요만 — 착수 시 본 계획에 Task를 추기)

- **D-2: Slack 기동·알림** — trigger 서비스(cloudrun-webhook module 템플릿, 배타 제어 + 배포 진행 중 체크) / Slack workflow / `app2-development-SLACK_WEBHOOK_URL` / 알림 유틸리티(재시도 포함). **이 시점에 `gcs.server.ts`의 서명 URL 함수를 `src/utils`로 추출**(`server-only` / tsconfig include 문제, 설계서 §3-2). monitor-run은 대체하지 않고 유지
- **D-3: issue-token(기존 C-1)** — `/api/dev/issue-token` + middleware 가드 + `helpers/auth.ts` issue-token 모드 + token 마스킹 + prod 404의 CI 항구 체크. 완료되면 `E2E_LOGIN_PASSWORD` secret 폐지
- **D-4: e2e-admin-runner** — web self-contained 이미지(postgres 동거 가능 여부는 확인 필요) + migration/seed 엔트리포인트

## 검증 정리

| # | 확인 사항 | 수단 | 기대 |
|---|---|---|---|
| 1 | registry⇔spec 정합 | presets.spec.ts | 괴리 0 |
| 2 | 0건 가드 | bogus 실행 | exit 2 |
| 3 | 인증 자동 확립 | smoke 실기 | state 수동 배치 없이 통과 |
| 4 | overrides 의미론 | jobs describe | 정의에 env가 남지 않는다 |
| 5 | 실패 감지 | 강제 실패 | monitor-run → Slack 알림 |
| 6 | 산출물 | GCS | report + summary.json + trace/video(login trace 없음) |
