# QA용 E2E 온디맨드 실행 기반 설계서

작성일: 2026-08-25
최종 갱신: 2026-08-25
상태: 계획 중(설계 리뷰 대기·반증 검증 1회 완료)

> **본 문서의 위치**: `20260503-ai-interview-loadtest-qa-gui-plan.md`(Phase C: QA용 GUI화 계획)의 **재기동판**. 이전 계획에서 3개월 반이 지나 전제가 바뀌었으므로(부하 테스트의 부속물 → QA 공수 절감이 주목적 / web e2e 90 케이스·QA 항목서 224개 항목·baito-company12 프리셋의 성립 / "매일 스케줄러보다 QA가 요청하는 시점의 실행을 우선"이라는 팀 방침), C-1~C-4를 §2에서 계승·변경·폐지로 분류한 뒤 다시 설계한다.
> **목표**: QA가 엔트리 URL 또는 기업 프리셋을 입력하기만 하면 e2e가 실행되고, 결과(통과/실패/skip 건수 + 리포트 링크)가 피드백되는 상태.
> **범위 외**: 부하 테스트(기존 C-4 → Phase B와 합류, 보류), 야간 정기 실행(온디맨드가 안정된 뒤 검토), prod / sandbox 환경에서의 실행(대상은 **dev만**. 기존 계획은 sandbox도 허용했지만 본서에서는 의도적으로 제외한다), transcript의 리치 표시(기존 계획 §2의 필수 요건이었지만, D-2 시점에는 Playwright HTML 리포트 + video로 대체하고 transcript 표시는 발전 과제로 **명시적으로 강등**한다).
> **본 문서에 대한 피드백이 없는 동안에는 구현에 착수하지 않는다.**

---

## 1. 개요(왜 필요한가)

- **현황**: e2e의 실행 트리거는 개발자 로컬의 `npm run e2e`뿐이다. 두 저장소 모두 `.github/workflows`에 e2e 워크플로는 없다.
- **QA에게 넘길 수 없는 이유**(실측, §3-1): app1-frontend의 e2e는 "job별 session cookie(state.json) 수동 취득 + voice-gen WAV(Docker) + VPN + Node.js 환경"의 4종 세트가 필수. web의 e2e는 "로컬 postgres + app1-frontend migration + 마스터 CSV seed + dev 서버 수동 기동"이 필수. 둘 다 QA의 현실적인 작업 범위 밖이다.
- **팀 방침(2026-08 미팅 결정)**: AI 면접 e2e는 실행 시간이 길어 CI 파이프라인에는 넣지 않는다. 대신 Cloud Run Jobs 등을 사용해, QA가 URL이나 기업 ID를 입력하면 실행 → 결과가 피드백되는 구조를 만든다. 매일의 스케줄러 실행보다 QA가 요청하는 시점의 유연한 실행을 우선한다.
- **본서의 제안을 한마디로**: **Slack을 프런트엔드로 한 Cloud Run Jobs 실행 기반**. 관리 화면(기존 C-3)은 만들지 않는다(§2의 폐지 판단 참조).

## 2. 선행 계획(Phase C) 재점검 — 계승 / 변경 / 폐지

`20260503-ai-interview-loadtest-qa-gui-plan.md`의 C-1~C-4와, 그 서두의 "🔄 중요한 방침 변경(2026-05-03): GUI는 web(admin)에 배치"를 다음과 같이 분류한다.

**착수 상황의 정확한 파악**(origin/main + open PR로 확인): main에는 아무것도 머지되지 않았지만 **"미착수"는 아니다**. app1 저장소에 2026-05-03에 올린 PR 스택이 **open 상태로 남아 있다**: #1236(`E2eRun` 모델) / #1237(`/api/debug/e2e-runs`) / #1238(`/debug/e2e-runner` 화면). `app1/docs/work/20260802-stale-pr-triage.md`가 이미 3개 모두 close를 권장했다("E2E는 2026-07-25에 Playwright 기반의 다른 방식이 main에 반영 완료"). 본서의 분류는 이 triage 판정을 정식으로 이어받는 것이다. 진짜 미착수인 것은 issue-token API뿐이다.

| 기존 항목 | 판단 | 근거 |
|---|---|---|
| C-1: 테스트용 토큰 발급 API(`POST /api/dev/issue-token`) | **계승**(본서 D-3) | session-token이 job_code에 묶이는 구조(`validateSessionAndCookie`)는 변함이 없으므로, 임의의 기업/모집을 자동 실행하려면 여전히 이것이 유력한 방법이다. 설계(`createSessionToken()` 유용·`X-E2E-Secret`·prod 404 다중 방어·`/api/ats/ats1/loginless/session`을 템플릿으로)는 그대로 유효 |
| C-2: E2E runner의 Cloud Run Job화 | **계승·갱신**(본서 D-1) | 방향은 그대로(run-job module 패턴 답습은 기존 계획 §7이 이미 예정했다). 갱신점은, 기존 계획 시점에 개별로 존재하던 자산(`batch-runner` 스테이지 2025-10~ / `cloudbuild/batch.yaml` 2025-12~)에 더해 **기존 계획 이후에 성립한 "Job + scheduler + monitor-run 3종 세트 추가 레시피"**(`docs/work/plan/2026/20260622-auto-submission-minutes-after-implementation.md:593-710`)에 구체적으로 얹는 것과, GCS artifacts / 0건 가드를 추가하는 것 |
| C-3: `/debug/e2e-runner` 화면 + `/api/dev/e2e-run` API | **변경 — 화면을 만들지 않고 Slack 기동·Slack 알림으로 대체**(본서 D-2). **아울러 open PR #1237 / #1238을 close한다**(stale-pr-triage의 권장대로) | §3-4의 구조적 장애. 또한 "복잡한 매뉴얼 없이 QA가 쓸 수 있는 단순한 인터페이스"라는 방침에는 새 화면보다 QA가 이미 있는 Slack 쪽이 적합하다 |
| C-3-prisma: `E2eRun` 모델 | **폐지. open PR #1236을 close한다** | 실행 이력은 GCS의 `result.json` + Slack 스레드 + Cloud Logging으로 대체 가능. web은 schema를 관리하지 않으므로(`schema-sync` skill: 진실 공급원은 app1-frontend, `prisma migrate` 금지) QA 도구의 사정으로 지원자 서비스의 DB schema를 바꾸고 2개 저장소 2개 PR + 동기화 커밋을 감수할 만한 비용 대비 효과가 없다 |
| C-4: 부하 테스트 모드 | **보류** | Phase B(부하 테스트 본편)와 합류. 본서의 범위 외 |
| 2026-05-03 결정 "GUI는 web admin에 배치" | **철회를 제안**(리뷰 포인트 1) | §3-4 참조. 결정 당시에는 없던 사실(신규 경로의 기본 공개 역할 = role-permission의 capability 체계는 2026-06 도입, web Playwright e2e와 그 안전장치는 2026-07-25 도입, schema-sync 규약의 명문화는 2026-07-21)이 조사에서 판명됐다. ※ workspace(CS용 사내 관리 화면)에 두는 제3안은 §3-4 끝부분 참조 |

**기존 계획에서 본서로 처분을 명시하는 것**(검증에서 판명된 미회수 항목의 인수):
- prod 404의 **자동 회귀 검증**(기존 §6.1 "CI step 추가") → D-3 완주 체크에 항구적 CI화로 편입
- session-token의 **로그 마스킹**(기존 §6.2) → D-3 설계 요건에 명기
- GCS **retention 30일**(기존 §6.2) → §4-7의 lifecycle 방침으로 계승
- 테스트용 사용자의 DB seed(기존 §8-2) → §7 잔여 과제로 계승
- transcript 표시(기존 §2 필수 요건) → 서두의 범위 외대로 명시적 강등

## 3. 검증 완료 사실(2026-08-25 조사, origin/main 기준)

### 3-1. 오늘 e2e를 1건 돌리는 데 필요한 것(실측)

| 축 | app1-frontend(지원자) | web(기업 관리 화면) |
|---|---|---|
| 실행 대상 | **원격 dev**(`E2E_BASE_URL` 기본값 `https://app.development.app2.app0-dev.example`). webServer 설정 없음 | **로컬** `http://localhost:3000`. `pnpm run dev` 수동 기동 필수 |
| 인증 | NextAuth session cookie를 storageState로 주입. **job_code마다 별도의 state 파일**(`validateSessionAndCookie`가 엄격 대조). 자동 취득 경로는 `specs/auth/login-setup.spec.ts`(`E2E_LOGIN_EMAIL/PASSWORD`의 dev 테스트 계정)뿐 | `NEXT_PUBLIC_ENV=local`에서 인증·CSRF·역할 판정을 모두 스킵(`src/proxy.ts` → 각 guard, `src/libs/auth.server.ts`가 모의 세션). **storageState 불필요** |
| 기업 지정 | URL 쿼리 + **해당 job에서 발급된 session** | `LOCAL_COMPANY_CODE` 환경 변수(읽기 자체는 `getServerSession()` 안에서 요청마다 하지만, 가동 중인 프로세스의 env는 밖에서 바꿀 수 없으므로 기업을 바꾸려면 사실상 서버 재기동) |
| DB | 불필요(원격 dev의 DB를 앱을 통해 사용) | 로컬 postgres + **app1-frontend의 migration(진실 공급원)** + web 마스터 CSV seed(`interview_section_masters` 등)가 필수 |
| 데이터 준비 | voice-gen WAV 2개(greeting / vad-trigger, Docker + VoiceVox로 생성, `output/`은 gitignore). **없으면 음성 계열 spec이 silent skip(green 그대로)** | "생성 → 검증 → 삭제"로 자기 완결. 단, 모집 생성 계열 UI는 `?access_code=<UUID>`(feature gate, `E2E_ACCESS_CODE`로 덮어쓰기 가능)가 필요 |
| 실행 시간 | setup만 수십 초(실측, 재계측 필요) / 면접 완주 수분~30분(`test.setTimeout` 540s~1800s) | 1 케이스 2~13초, 글로벌 60s |
| 병렬 | `workers: 1`(동일 cookie 세션 경합) | `workers: 1`(동일 DB 공유) |
| 안전장치 | — | 파괴적 spec은 `isLocalTarget()`으로 localhost 외에는 skip. `*.reader.spec.ts`만 실데이터 읽기(규약상 dev / 운영 모두 대응. **본 기반에 올리는 경우에도 dev로만 한정한다**) |

**"URL·기업 ID만으로 실행"을 가로막는 구조적 장애(app1-frontend 측)**:
1. session이 job_code에 묶인다(위 표) → 서버 측 발급 수단(C-1)이나 테스트 계정으로 매번 로그인하는 것이 필요
2. **spec이 기업별로 하드코딩**: `flows/companies/{company}/`가 companyCode/jobCode/화면 전환/질문 문구를 상수로 보유. env로 job을 받는 것은 company6 / company8뿐. baito-company12의 jobCode는 UUID가 붙어 있어(예: `baito-company12-0dec5fad-…`) 사람이 입력할 수 있는 형태가 아니다 → **프리셋 표(§4-2)로 흡수한다**
3. **skip이 "조용한 green"을 만든다**: 대응하지 않는 job_code를 넘기면 전체 spec skip + exit 0(bogus job_code로 실측 재현 완료). "돌았는데 통과"와 "아무것도 돌지 않았다"를 구분할 수 없다 → **실행 0건 가드(§4-6)가 필수**
4. 디바이스 프로파일이 spec 파일 안에 지정돼 있음(company2 v3 = Pixel 7, PC판은 별도 spec) → 프리셋이 spec을 선택하는 것으로 해결
5. dev로의 직접 접근은 로컬 실측에서 **HTTP 403**(VPN 경유로 해소). 다만 저장소 안의 근거는 반대로, `app1/infra/modules/cloud-armor/main.tf`는 allow-all뿐이고 IAP 블록은 주석 처리돼 있다. **확정 근거는 app2-gcp-infra(로컬에 클론하지 않음)에 있어 확인 필요**(리뷰 포인트 6)

### 3-2. 재사용할 수 있는 인프라 자산

| 자산 | 실체 | 본서에서의 용도 |
|---|---|---|
| 배치용 이미지의 템플릿 | `Dockerfile`의 `batch-runner` 스테이지 + `cloudbuild/batch.yaml`(build/push만) + `:batch-latest` 태그 운용【실재 확인 완료】 | e2e-runner 이미지도 같은 형태의 별도 스테이지/별도 yaml로 만든다 |
| Cloud Run Job 실행의 선례 | `cloudbuild/web.yaml`의 `gcloud run jobs execute ${_CLOUD_RUN_JOB_MIGRATION\|SEED}`【실재 확인 완료】 | 기동 명령의 템플릿 |
| Job/스케줄/감시의 Terraform | app2-gcp-infra의 `modules/run-job` + `run-job-scheduler` + `monitor-run`.【🔍 2차 근거】모듈 본체는 로컬에 클론하지 않아 미확인. 근거는 추가 레시피 전문의 인용 `docs/work/plan/2026/20260622-auto-submission-minutes-after-implementation.md:593-710`(`is_job = true`·`slack_notification_channel_id` 포함). **클론해서 실물을 확인하기 전까지는 확정으로 취급하지 않는다**(§8 TODO) | 새 Job `e2e-runner`의 정의. **실패 시에만 하는 Slack 알림이라면 `monitor-run`으로 코드 0줄**(알림 조건이 "실패 시만"인지는 모듈 본체에서 확인 필요) |
| Webhook 수신부의 module | `app1/infra/modules/cloudrun-webhook`【실재 확인 완료】 | Slack → Job 기동 트리거 서비스의 템플릿 후보 |
| GCS 서명 URL | `src/libs/gcs.server.ts`(`generateGetSignedUrl` 등, ADC 서명). 단 `import 'server-only'`이며 `tsconfig.batch.json`의 include 밖(include에 있는 것은 `src/utils` / `src/services` 등) → **배치에서 쓰려면 `src/utils` 등으로 추출하는 리팩터가 선행**돼야 함(`import-postal-code.ts`가 `new Storage()`를 직접 호출하는 것은 이 때문) | 리포트 링크 발급 |
| 버킷 명명 | `{project_id}-datalake` / `-upload`(실례 `app2-development-datalake`, `.env.development.template`) | 신설하지 않고 `e2e-runs/` prefix로 기존 datalake에 함께 쓴다(`postal-code/` 방식). **lifecycle은 §4-7 참조(기본값에는 `.tmp` 7일 삭제밖에 없음)** |
| Secret 주입 | `projects/app2-${env}/secrets/app2-${env}-{NAME}` 명명 + `run-job`의 `secrets_variables` | `E2E_LOGIN_EMAIL/PASSWORD` / `E2E_TOKEN_SECRET` / `SLACK_WEBHOOK_URL` |
| Job 로그 관측 | `.claude/skills/log-collection/scripts/fetch_logs.sh`가 `cloud_run_job` 필터에 대응 완료 | 장애 조사 |

**존재하지 않는 것(새로 만든다)**: 애플리케이션에서 보내는 Slack 송신 코드(두 저장소에서 0건) / 채팅에서 Job을 기동하는 구조(`run.jobs.run` + `roles/run.invoker`) / 실행 0건 가드.

### 3-3. Cloud Run Jobs의 실행 시 파라미터【외부 사양·플래그 실재는 확인 완료】

`gcloud run jobs execute`의 execution overrides(`--update-env-vars` / `--args` / `--task-timeout` / `--tasks`)는 **로컬 gcloud 547.0.0의 `--help`로 플래그 실재를 확인 완료**했다(저장소 안에 사용 선례는 없다. `cloudbuild/web.yaml`의 execute는 `--region`/`--project`만 사용). 실행별 덮어쓰기가 Job 정의를 고쳐 쓰지 않는다(= 동시 실행이 정의를 두고 다투지 않는다)는 **의미론은 실기 1회로 검증 필요** — D-1 완주 체크에 포함한다. Job 정의 측은 `--max-retries=0`(기존 계획의 폭주 방지를 답습).

### 3-4. 기존 C-3 "web admin에 화면"의 구조적 장애(철회 제안의 근거)

1. **신규 경로의 기본값이 "모든 고객사의 HR_STAFF 이상에게 공개"**: `canAccessPage()`의 마지막 분기가 `viewManagement`. SUPER_ADMIN 전용 페이지의 선례는 0건(`ROLE_LEVELS`에 SUPER_ADMIN:100은 정의돼 있으므로 **분기 추가 자체는 작은 diff로 가능**하지만, 새 보안 패턴을 자체적으로 확립하게 된다). 대안인 access_code 게이트는 하드코딩된 UUID 1개 + `isProduction()` 분기가 주석 처리된 상태라 사내 전용을 보장하지 못한다
2. **멀티테넌트 고객 앱과 테넌트 없는 QA 실행의 부정합**: 루트 `layout.tsx`가 모든 페이지에 고객용 `NavigationHeader` + 기업 이용 상태 검사를 붙인다(제외하려면 접두사 목록에 추가 = 고객용 layout 수정이 필요). QA API를 `/api/companies/*` 밖에 두면 테넌트 방어가 통째로 빠지고, 안에 두면 리소스의 의미가 맞지 않는다
3. **배포된 web에서는 Playwright가 동작하지 않는다**: `@playwright/test`는 devDependencies, `src/e2e/**`는 빌드 대상 외. 결국 러너는 별도의 Cloud Run Job이 되고, 화면은 "트리거 + 열람"밖에 맡지 못한다
4. **파괴적 e2e의 안전장치와 정면충돌**: `workers:1`·`isLocalTarget()`·"E2E 전용 jobCode" 규약은 "Web에서 누구나 기동"과 양립하지 않는다
5. **`E2eRun`의 2개 저장소 비용**(§2의 폐지 판단)
6. **감사 로그 오염**: 새 API route는 `withAuditLog`가 ESLint로 강제되므로(`eslint-rules/require-audit-log.mjs`), QA 실행이 고객 감사 로그 스트림에 섞인다
7. **로컬 한정으로 하면 가치가 낮다**: local은 인증 스킵이라 안전하지만, 그것은 기존 `npm run e2e:ui`와 큰 차이가 없다

**제3안(본서는 채택하지 않지만 검토 대상으로 명기)**: **workspace(CS용 사내 관리 화면, 별도 저장소)에 둔다**. `api-auth-guard.ts`의 주석과 `is-internal-api.ts`의 `TRUSTED_ORIGINS`(dev/stg/prod의 workspace 도메인)로 보아, SUPER_ADMIN 한정·테넌트 횡단의 사내 화면이라는 선례가 이미 생태계에 존재하며 위의 1·2·6을 피할 수 있다(3·5는 남는다). 본서가 Slack 안을 우선하는 이유는, workspace가 별도 저장소로 본 팀의 관할 밖이라는 점, 그리고 "화면" 자체가 MVP에 불필요하다는 점이다. 다만 리뷰 포인트 1에서 함께 판단해 주기 바란다.

## 4. 설계

### 4-1. 전체 아키텍처

```
QA(Slack 워크플로 폼: 프리셋 or 엔트리 URL + 옵션)
  │  ①기동
  ▼
trigger 서비스(Cloud Run service, 소규모·사내 전용. cloudrun-webhook module을 템플릿으로 신설)
  │  - 입력을 검증하고 preset registry(§4-2)를 해석. 미등록 기업이면 등록된 목록을 덧붙여 즉시 에러 회신
  │  - 배타 제어: Jobs API로 running execution을 조회해 실행 중이면 거부(Job 정의 측도 parallelism=1로 이중화.
  │    ※ D-1의 수동 gcloud 기동은 이 배타 제어를 거치지 않으므로 D-1 기간에는 운영 규칙으로 보완)
  │  ② run.jobs.run(execution overrides: E2E_PRESET / RUN_ID / E2E_BASE_URL)
  ▼
Cloud Run Job: e2e-runner(playwright 동봉 이미지, --max-retries=0, 대상은 dev만)
  │  1. preset → E2E_AUTH_JOB_CODE / E2E_LOGIN_COMPANY_CODE / E2E_LOGIN_JOB_CODE / spec 경로 / WAV 필요 여부를 결정
  │  2. 인증: login-setup 경로로 state 파일 생성(D-3에서 issue-token으로 대체)
  │  3. npm run e2e -- <specs>(reporter는 config 측에서 list+html+json을 상시화, §4-6)
  │  4. 실행 0건 가드(passed+failed+flaky=0이면 exit 2 「전 케이스 skip」)
  │  5. test-results + HTML 리포트 → GCS gs://app2-development-datalake/e2e-runs/{RUN_ID}/
  │  ③ summary POST
  ▼
Slack(기동한 스레드에 회신)
     ✅/❌ + 통과/실패/skip 건수 + 실패 케이스명 + 리포트 링크
```

- **입력면을 Slack으로 하는 이유**: QA가 이미 있는 곳이고, 계정·권한·이력(스레드)·알림이 모두 갖춰져 있다. 새 화면·새 인증·새 DB 모델이 필요 없다. 팀 방침의 "단순한 인터페이스"에 가장 빠르게 도달한다
- **결과 열람**: Playwright HTML 리포트 일체를 GCS로. 링크는 서명 URL(만료 72h, 리뷰 포인트 4) 또는 열람 측 IAM. trace.zip·video도 같은 prefix에 둔다(**인증 정보 취급은 §4-4 참조**)

### 4-2. 입력 인터페이스(preset registry)

"URL·기업 ID만"을 성립시키는 핵심. `src/e2e/runner/presets.ts`에 기업/모집 → 실행 내용의 대응표를 둔다. **원칙: 1 프리셋 = 1 jobCode = 1 session**(baito-company12는 모집 3개가 각각 별도의 jobCode를 strict하게 요구하므로 3개 프리셋이 된다).

| preset 키(QA가 선택) | companyCode / jobCode | specs | 디바이스 | WAV | 예상 시간 |
|---|---|---|---|---|---|
| `smoke` | company1 / company1-v1 | setup 완주 계열만 | PC | 불필요 | ~3분 |
| `company1-full` | company1 / company1-v1 | interview-multi 포함 | PC | 필요 | ~40분(interview-multi 단독의 timeout이 30분) |
| `company2-sp` | company2-ap / company2-ap-v3 | v3 + branching/navigation/validation | Pixel 7 | 일부 필요(AI 면접 왕복만. branching/navigation/validation은 불필요) | timeout 합계 약 2시간 — task-timeout은 이쪽으로 산정(실측으로 단축 예정) |
| `baito-company12-1`~`-3` | baito-company12 / (UUID가 붙은 jobCode를 registry가 은닉. 각 모집 = 각 프리셋) | 각 모집 spec | PC | 일부 필요(AI 면접 케이스만. 없으면 해당 케이스가 silent skip) | ~25분 |
| …(qa-test-company / company5 / company8 / company6도 같은 방식으로 등록) | | | | | |

- QA가 엔트리 URL을 붙여 넣은 경우: trigger가 `company_code` / `job_code` 쿼리를 파싱해 registry를 역참조. 미등록이면 "이 기업의 프리셋은 미등록입니다. 등록 완료: …"를 반환한다(**범용 데이터 기반 flow는 존재하지 않으므로 이것이 솔직한 사양**. routeUrls 기반의 범용화는 발전 과제로 §6)
- registry는 spec의 skip 조건(`E2E_AUTH_JOB_CODE` strict/permissive/prefix)의 사상이며 spec 측이 정본. **괴리를 기계적으로 감지하기 위해, presets.ts가 가리키는 spec의 실재와 skip 조건을 대조하는 유닛 테스트를 D-1 산출물에 포함한다**(0건 가드는 "전체 skip"만 잡을 수 있고, "일부만 조용히 skip"은 이 테스트로 막는다)

### 4-3. 실행 Job(2종류, 도입 순)

| Job | 대상 | 방식 | 단계 |
|---|---|---|---|
| `e2e-frontend-runner` | app1-frontend e2e → 원격 dev | 위 그림. 이미지는 기존 Dockerfile에 `e2e-runner` 스테이지를 추가(chromium + `npm ci`(dev deps 포함) + WAV) | D-1 |
| `e2e-admin-runner` | web e2e → 컨테이너 내 self-contained | postgres + `NEXT_PUBLIC_ENV=local`의 앱 + Playwright를 1회 실행에 동거(사이드카 방식 가능 여부는 🔍 외부 확인 필요 — 리뷰 포인트 9. 불가하면 단일 컨테이너에 postgres를 동거). migration + 마스터 seed를 엔트리포인트에서 적용. **인증 불필요·외부 의존 제로**가 장점 | D-4 |

### 4-4. 인증(단계적 이행)과 인증 정보 보호

- **D-1(MVP)**: `specs/auth/login-setup.spec.ts` 경로를 runner 앞단에서 실행. `E2E_LOGIN_EMAIL` / `E2E_LOGIN_PASSWORD`는 Secret Manager. preset에서 `E2E_AUTH_JOB_CODE`에 더해 **`E2E_LOGIN_COMPANY_CODE` / `E2E_LOGIN_JOB_CODE`도 export한다**(login-setup의 기본값은 company2-ap 고정이기 때문). 클린 컨테이너에서는 state 해석이 결정적으로 `state.json`에 수렴하므로, 로컬에서 알려진 "공용 state.json 덮어쓰기" 문제는 발생하지 않는다. **제품 측 코드 변경 0**으로 시작할 수 있는 것이 장점. 제약: 테스트 계정이 들어갈 수 있는 job으로 한정된다 — **D-1에서 성립하는 프리셋 범위는 착수 시 실측해 registry에 "D-1 대응 가능 여부" 열로 기록한다**
- **D-3(유력안)**: 기존 C-1의 `POST /api/dev/issue-token`을 구현(`X-E2E-Secret` / `createSessionToken()` 유용 / middleware + route 양쪽에서 dev 외 404 / 발급 로그는 **token 값을 마스킹하고** userId·jobCode·시각만 기록 — 기존 §6.2 계승). 임의의 companyCode/jobCode에 대응할 수 있고 비밀번호라는 비밀이 사라진다. 참고로 기존 계획 §12는 C-1을 최초 착수 항목으로 정했었다 — 본서는 이를 D-3으로 뒤로 미룬다(리뷰 포인트 3)
- **인증 정보의 GCS 유출 방지(본서의 신설 규칙)**: state 파일은 실행 컨테이너 안에만 존재하며 GCS에는 업로드하지 않는다. **덧붙여 trace에는 Cookie 헤더와 login-setup의 인증 POST가 기록되므로**(`trace: 'retain-on-failure'`), (a) login-setup 단계는 trace를 비활성화해 실행하고, (b) 일반 spec의 trace.zip은 "인증 후 cookie가 포함된다"는 전제로 서명 URL의 만료를 짧게 유지한다(72h, 리뷰 포인트 4). 이 2가지를 D-1 구현 요건으로 한다

### 4-5. WAV 공급

- 안 a(권장): greeting + vad-trigger 2개를 저장소에 커밋하고 이미지에 구워 넣는다. 단 현재 경로 `src/e2e/voice-gen/output/`은 **`.gitignore` 처리돼 있어("생성물은 git으로 관리하지 않는다") 그대로는 불가** — 커밋 대상은 `src/e2e/fixtures/audio/` 등의 **새 경로**로 하고, `helpers/browser-args.ts`의 WAV 경로 상수를 새 경로 참조로 변경한다(gitignore 부정 패턴보다 명시적). 실제 크기는 voice-gen 재생성 후 확정(🔍). trigger WAV는 "문안은 의미가 없다"고 명기돼 있고, STT는 stub 주입이므로 대본이 바뀌어도 재생성 불필요
- 안 b: GCS `e2e-assets/`에 두고 runner가 기동 시 취득(커밋을 피하고 싶은 경우)
- 어느 쪽이든 silent skip의 싹(WAV 없음)을 Job 환경에서 제거할 수 있다
- **라이선스 전제**: voice-gen README는 "R&D(부하 테스트·E2E 자동화) 용도로 사내에 한정해 사용한다"는 전제를 명기한다. 저장소 커밋·이미지 굽기는 이 범위 안이지만, 저장소 공개나 WAV의 외부 공유가 생기는 경우에는 VoiceVox 이용 규약의 표기 요건을 다시 확인할 것

### 4-6. 결과 피드백

- **reporter 구성 변경이 필요(D-1 산출물)**: 현재는 `reporter: CI ? [list, html] : [list]`이므로 그대로는 runner에서 HTML이 나오지 않는다. 또한 `CI=1`로 하면 `retries: 2`가 연동돼 30분급 spec의 재시도로 task-timeout을 넘겨 버린다. CLI `--reporter`는 config를 **치환**하므로 병용도 불가. → `playwright.config.ts`를 list + html + json 상시화(또는 `E2E_RUNNER=1` 전용 플래그 분기)로 변경하고, **runner에서는 `CI`를 설정하지 않는다**
- runner 종단에서 JSON reporter 출력으로부터 `{passed, failed, skipped, flaky, durationMs, failedCases[]}`를 `result.json`에 집계
- **실행 0건 가드**: `passed + failed + flaky === 0`을 실패로 취급. "조용한 green"을 배관 레벨에서 차단
- **exit code 체계**: 0 = 전체 통과 / 1 = 테스트 실패(제품 회귀 의심) / 2 = 기반 측 이상(전체 skip·인증 실패·upload 실패). Slack 문구에서 둘을 구별한다
- Slack 알림문 예:

  > ❌ e2e `company2-sp`(run: 20260825-1432) — 12 통과 / 2 실패 / 3 skip
  > 실패: `V2 근무 정보 폼의 밸리데이션` / `연령 확인 모달…`
  > 📊 리포트: <서명 URL> | 🎬 video / trace 동봉

  (web 케이스 ID가 QA 항목서 No.와 대응하는 자산이 살아나는 것은 **D-4의 admin 프리셋 이후**. frontend spec의 제목에는 No. 체계가 없다)
- Slack 송신은 신규 유틸리티(incoming webhook, 재시도 포함). webhook URL은 Secret Manager에 신설. **monitor-run(Job 실패 시 알림)은 D-2 이후에도 대체하지 않고 백스톱으로 남겨 둔다** — runner가 OOM / task-timeout으로 죽으면 summary POST 자체가 실행되지 않으므로, 이것이 유일한 감지선이 된다

### 4-7. 보안·비용·운영

- 대상은 dev만. prod의 credential·URL은 Job에도 트리거에도 일절 두지 않는다. issue-token(D-3)은 dev 외 404의 다중 방어(기존 계획 답습)
- dev에 실제 면접 세션·리포트가 남는 부작용은 불가피 → **E2E 전용 테스트 계정·E2E 전용 모집** 규약을 registry에 명기. **아울러 모집의 면접 실시 횟수 상한에 주의**: 반복 실행으로 상한에 도달하면 확인 모달/차단으로 실패하기 시작한다(e2e 자체가 `check-job-state`를 인식하고 있다). E2E 전용 모집은 **횟수 무제한 설정을 필수**로 하고, 불가하면 정기 리셋 절차(interview-count-reset 운용)를 연결한다
- **동시 실행 1**(trigger 측에서 배타 + Job `parallelism=1`). 근거는 dev AI 백엔드의 부하와, **동일 프리셋 동시 실행 시**의 동일 계정 session·dev 데이터 충돌. 다른 프리셋 간에는 cookie 충돌이 없으므로(`workers:1`은 1회 실행 내 직렬화의 근거) 향후 프리셋 단위 배타로 완화 가능
- **dev 배포와의 경합**: dev로의 deploy는 revision 전환 + migration Job 실행을 동반한다. 30~40분급 프리셋 실행 중에 겹치면 위양성 실패가 된다 → trigger의 기동 전 체크에 "배포 진행 중 확인"을 넣거나, 당분간은 운영(배포 시간대 회피)으로 흡수하고 Slack 문구에 주의 문구를 낸다
- **보존**: `e2e-runs/` prefix에 **전용 lifecycle(30일 삭제)을 설정**(기존 §6.2의 retention 30일을 계승. datalake의 기본 lifecycle은 `.tmp` 7일 삭제밖에 없으므로, 설정하지 않으면 면접 video/trace가 무기한 쌓인다)
- 비용 기준: Job 실행 자체는 1회에 수 엔~수십 엔. 지배적인 것은 dev AI 백엔드의 LLM 호출(면접 완주 계열). 실행 횟수는 Slack 스레드로 가시화되므로 당분간은 운영으로 감시
- npm install 금지령(2026-08-07~, 공급망 대응)이 계속 중인 경우, 이미지 빌드(`npm ci`)를 동반하는 본 기반의 **활성화는 해제 후**. 설계·리뷰·PR 준비까지는 선행 가능

## 5. 단계 분할과 완주 체크

| 단계 | 내용 | 완주 체크 | 신규 산출물 |
|---|---|---|---|
| **D-1** | e2e-frontend-runner의 Job화 + 수동 기동 | `gcloud run jobs execute e2e-runner --update-env-vars E2E_PRESET=smoke,RUN_ID=test1` → GCS에 report 일체, exit code가 결과를 반영, 전체 skip 시 exit 2. **execution overrides가 Job 정의를 고쳐 쓰지 않는 것도 함께 실기 확인** | `Dockerfile` e2e 스테이지 / `cloudbuild/e2e-runner.yaml`(**이를 구동하는 Cloud Build 트리거와 substitutions는 app2-gcp-infra 소유 — 인프라 PR을 1세트로 만들어 substitution 기본값 폴백 사고(`docs/design/2026-07-09-seed-dump-retirement-design.md`의 선례)를 피한다. 이미지 갱신 조건 = main 머지 시, 도 트리거 정의에 명기**) / `playwright.config.ts` reporter 변경 / `src/e2e/runner/`(entry·presets·presets 정합 유닛 테스트·0건 가드·GCS upload) / app2-gcp-infra의 `run-job` 추가 + monitor-run |
| **D-2** | Slack 기동 + Slack 결과 알림 | QA가 Slack 폼에서 프리셋 선택 → 같은 스레드에 건수 + 링크가 돌아온다. 미등록 기업의 URL에는 에러 문구가 돌아온다. **runner를 강제 kill해 monitor-run 경유의 실패 알림이 오는 것도 확인** | trigger 서비스(배타 제어 포함) / Slack workflow / webhook secret / 알림 유틸리티 |
| **D-3** | issue-token(기존 C-1) 구현·전환 | state.json 수동 배치 0·`E2E_LOGIN_PASSWORD` secret 폐지 상태로 전체 프리셋이 통과한다. **prod 도메인에서 API가 404를 반환하는 것을 CI의 항구 체크로 추가**(기존 §6.1 계승) | `/api/dev/issue-token` route / middleware 가드 / `helpers/auth.ts`의 issue-token 모드 / prod 404 CI step |
| **D-4** | e2e-admin-runner(web, self-contained) | Slack에서 `admin-recruitment-flow` 프리셋 실행 → 90 케이스의 결과(QA 항목서 No. 포함)가 돌아온다 | self-contained 이미지(postgres + app + playwright) / migration·seed 엔트리포인트 |

PR 전략은 Phase A/C와 같은 "1단계 = 1 PR"(infra는 app2-gcp-infra 측 PR과 세트로 머지). **착수 전 뒷정리로 app1의 open PR #1236 / #1237 / #1238을 close한다**(§2).

## 6. 범위 외·발전 과제

- 부하 테스트 모드(기존 C-4) → Phase B와 합류
- 야간 스케줄 실행 → `run-job-scheduler`를 더하기만 하면 되는 구조로 해 두었지만, 온디맨드 안정 후에 판단
- routeUrls 기반의 범용 flow(미등록 기업도 프리셋 추가 없이 실행) → 별도 설계. 현재는 "프리셋 추가 = flow/spec 추가"가 정본
- transcript의 리치 표시(기존 C-3의 화면 요건) → 당분간은 HTML 리포트 + video로 대체. 필요해진 시점에 GCS 상의 정적 페이지로 검토
- 지원자 화면의 수동 확인 46개 항목의 자동화 확대(QA 항목서 갭 맵) → 별도 트랙

## 7. 잔여 과제·리뷰해 주었으면 하는 포인트

1. **기존 결정(GUI를 web admin에 배치)의 철회**에 동의해 줄 수 있는가. §3-4의 7개 항목이 근거다. **아울러 제3안(workspace에 배치)을 검토한 뒤 기각해도 되는가** — workspace는 장애 1·2·6을 피할 수 있지만 별도 저장소의 관할이고, MVP에 화면 자체가 불필요하다는 것이 본서의 입장이다. "결과를 리치한 화면으로 보고 싶다"는 요망이 강하면, 열람 전용 정적 페이지(GCS 직접 배포)를 D-2 뒤에 추가하는 절충안도 있다
2. **`E2eRun` 모델 폐지**(이력 = GCS `result.json` + Slack 스레드 + Cloud Logging)로 충분한가. **open PR #1236/#1237/#1238의 close 실행 승인**(stale-pr-triage 권장 사항의 인수)
3. **MVP 인증을 테스트 계정(login-setup 경로)으로 시작 → D-3에서 issue-token으로 이행**하는 순서로 괜찮은가. **기존 계획 §12는 issue-token(C-1) 선행을 확정 순서로 했으므로**, 이것은 명시적인 순서 변경이다(issue-token을 먼저 만드는 기존 순서도 가능하지만, 제품 측 PR이 선행해 MVP가 늦어진다)
4. 리포트 링크 방식: 서명 URL 만료 72h로 충분한가, 열람 측 IAM(팀 그룹)으로 할 것인가(trace/video에 인증 후 cookie·면접 영상이 포함된다는 전제로 판단해 주기 바란다)
5. 동시 실행 1 제한으로 운영이 돌아가는가(여러 QA가 동시에 실행하는 경우의 빈도)
6. **dev 환경의 접근 제한 확정**: 로컬 실측은 403(VPN으로 해소)이지만 저장소 내 근거는 allow-all. app2-gcp-infra의 `environments/development`를 확인할 수 있는 분에게 사실 확인을 부탁하고 싶다
7. npm install 금지령의 현재 상태(해제됐는가)
8. Slack 워크플로(폼 → webhook)는 당사 Slack 플랜에서 이용 가능한가
9. Cloud Run Jobs의 멀티 컨테이너(사이드카 postgres, D-4) 가능 여부 — 외부 사양이므로 확인 필요
10. 테스트용 사용자(E2E 전용 계정)의 DB seed 방법(기존 §8-2 계승. dev DB 투입 경로와 모집의 횟수 무제한 설정)

## 8. TODO 관리

### Phase 0: 리뷰
- [ ] 본서 리뷰(특히 §2의 분류와 §7)
- [ ] app1 open PR #1236 / #1237 / #1238 close(승인 후)

### Phase D-1: runner Job화
- [ ] app2-gcp-infra 클론·`run-job`/`run-job-scheduler`/`monitor-run`의 실물 확인(§3-2의 🔍 해소)
- [ ] Dockerfile e2e 스테이지 + cloudbuild/e2e-runner.yaml + 인프라 측 트리거 정의
- [ ] `playwright.config.ts` reporter 상시화(CI 플래그 분기 분리)
- [ ] `src/e2e/runner/`(entry / presets / presets 정합 유닛 테스트 / 0건 가드 / GCS upload)
- [ ] WAV를 새 경로로 이설(`fixtures/audio/`) + `browser-args.ts` 참조 변경
- [ ] login-setup 단계의 trace 비활성화
- [ ] monitor-run으로 실패 알림
- [ ] D-1 대응 프리셋 범위 실측(테스트 계정으로 들어갈 수 있는 job 확인)

### Phase D-2: Slack 기동·알림
- [ ] trigger 서비스(배타 제어·배포 경합 체크)
- [ ] Slack workflow + webhook secret + 알림 유틸리티(monitor-run은 유지)
- [ ] gcs.server.ts의 서명 URL 함수를 `src/utils` 등으로 추출(`server-only` / tsconfig.batch include 문제. 서명 URL은 Slack의 리포트 링크에서 처음 필요해지므로 D-2에 배치 — 구현 계획과 정합)

### Phase D-3: issue-token(기존 C-1)
- [ ] `/api/dev/issue-token` + middleware 가드 + `helpers/auth.ts` issue-token 모드
- [ ] token 마스킹·prod 404의 CI 항구 체크

### Phase D-4: e2e-admin-runner
- [ ] self-contained 이미지(postgres + app + playwright) + migration/seed 엔트리포인트

## 9. 참조 정보

- 구현 계획(승인 후의 실행 대본): `docs/work/plan/2026/20260825-e2e-ondemand-runner-plan.md`(D-1을 Task/Step까지 전개 완료. 착수 게이트에 설계 승인·npm 금지령 해제를 명기)
- 선행 문서 체인: `20260429-ai-interview-loadtest-feasibility.md`(Phase 0) → `20260429-ai-interview-loadtest-implementation-plan.md`(Phase A) → `20260503-ai-interview-loadtest-qa-gui-plan.md`(Phase C, 본서가 재기동)
- 기존 PR 스택의 triage: `app1/docs/work/20260802-stale-pr-triage.md`(#1236/#1237/#1238 close 권장)
- e2e 항구 규약: `src/e2e/README.md`(app1-frontend) / `app1/services/web/src/e2e/README.md`
- QA 항목서: `app1/services/web/docs/qa/20260806-agenda-recruitment-flow/테스트항목서.csv`(비고란이 E2E 자동화 대장)
- Cloud Run Job 추가 레시피: `docs/work/plan/2026/20260622-auto-submission-minutes-after-implementation.md:593-710`
- 실행 실태·인프라 자산의 조사 근거: `playwright.config.ts` / `src/e2e/helpers/config.ts` / `src/e2e/helpers/browser-args.ts` / `cloudbuild/*.yaml` / `Dockerfile` / `src/libs/gcs.server.ts` / `app1/infra/modules/{run-job,cloudbuild,cloudrun-webhook,cloud-armor}` / `app1/.claude/skills/schema-sync/SKILL.md` / `app1/services/web/src/{proxy.ts,libs/role-permission.ts,libs/feature-gate.ts,middleware/utils/is-internal-api.ts}` / `docs/design/2026-07-09-seed-dump-retirement-design.md`
