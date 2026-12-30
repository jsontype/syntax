# AGENTS.md

## 📋 프로젝트 개요

AI 면접(3D 아바타 × 음성 처리)의 **Next.js 14(App Router) 풀스택 애플리케이션**.
최신 기술 스택·설정·명령어는 [README.md](README.md) 를 참고.

## 🗂️ 프로젝트 구조

각 디렉터리에는 README.md 가 있는 경우가 많다. **작업 전에, 대상 디렉터리에 README.md 가 있다면 반드시 읽는다**
(예: `prisma/` `dbt/` `bigquery/` `docs/` `src/app/` `src/e2e/` `public/audios/` `scripts/batch/`).

### 리포지토리 바로 아래

| 디렉터리 | 역할 |
|---|---|
| `src/` | 앱 본체(Next.js). 자세한 내용은 아래 |
| `prisma/` | Prisma 스키마·마이그레이션(`migrations/`=PostgreSQL/AlloyDB)·시드(`seeds/`) |
| `public/` | 정적 에셋(`vrm/`·`vrma/` 3D 모델 / `audios/` 음성 / `onnxruntime-web/`·`vad-web/` VAD / `images/`) |
| `dbt/` | dbt / BigQuery 모델(`models/` `macros/` `snapshots/` 등) |
| `bigquery/` | BigQuery 쿼리·리포트 정의 |
| `cloudbuild/` | Cloud Build 설정(`web.yaml` / `batch.yaml` / `dbt.yaml`) |
| `scripts/` | 보조 스크립트(seed 정렬·Prettier 등) |
| `docs/` | 문서(`requirements/` `api/` `qa/` `design/` `operations/` 등) |

### `src/` 바로 아래

| 디렉터리 | 역할 |
|---|---|
| `app/` | Next.js App Router. **URL 경로 제어만**(표시 로직은 `contents` 에 위임).`app/api/` 가 REST API Routes(예: `companies/[companyCode]/jobs/[jobCode]`) |
| `components/` | UI 를 3계층으로 구성(아래 ‘components 의 3계층’) |
| `hooks/` | 앱 전체에서 사용하는 공통 hooks(인증·미디어 쿼리 등). client 측에서 사용 |
| `libs/` | 로직·유틸리티. `*.server.ts`(`companies.server.ts` 등)는 **server component / API Route 전용** |
| `services/` | VRM·음성 처리 등 도메인 서비스 |
| `models/` | 도메인 모델 정의 |
| `middleware/` | middleware 체인(saveQueryParams → authGuard → mobileRedirect 등) |
| `types/` | 타입·상수(최하위 레이어. 다른 것에 의존하지 않음) |
| `utils/` | 범용 유틸리티 |
| `configs/` | 앱 설정 |
| `e2e/` | E2E 테스트 |

### components 의 3계층

| 계층 | 역할 | hooks | 예 |
|---|---|---|---|
| `contents/` | 한 페이지 전체 표시 | 있음 | interview-screen, feedback-report |
| `features/` | API 등의 로직을 포함하는 업무 컴포넌트 | 있음 | engine1-viewer, completion-modal |
| `shared/` | 순수 UI | **없음** | brand-logo, button |

## 🔗 관련 리포지토리

`app1` 과 `app2` 는 **공통 소스 코드(app1 쪽에 집약)를 이용하는 2계통**으로, `NEXT_PUBLIC_SERVICE_TYPE` 으로 전환한다. 인프라만 `*-gcp-infra` 로 계통별로 나뉜다.

- **app1**: 지원자용 서비스군(`service1` / `service2` / `service3`)
- **app2**: AI 면접 서비스군(`entry` / `service4`)

| 리포지토리 | 역할 |
|---|---|
| `app1` | 모노레포. `services/web`(기업용 TypeScript Next.js BFF) / `services/external-api`(Python FastAPI) |
| `app1-ai-backend` | AI 면접 백엔드(Python / FastAPI) |
| `app1-gcp-infra` | GCP 인프라(Terraform/IaC) |
| `app2-gcp-infra` | app2 계열 GCP 인프라(Terraform/IaC) |

## 📝 작업 문서

작업마다 `docs/work/` 에 작업 문서를 만든다. 세션이 끊겨도 이 파일만 읽고 이어 가거나, 다음에 같은 기능을 손볼 때 참조하기 위한 문서다.

- **들어가는 내용**: 완료 조건(최상단) / 작업 종류 / 상태 / 작업 배경 / 조사 내용 / 결정한 것
- **완료 조건은 코딩을 시작하기 전에 먼저 적는다.** 검증 가능한 형태로 쓴다.
  - 예: 사용자가 ~하면 ~한다.
  - 예: 회귀(디그레이드) 테스트 코드를 돌려서 종료 코드 0 이 나오면 성공이다.
- **작업을 시작할 때와 완료를 선언하기 전에, 작업 문서의 완료 조건을 다시 읽고 하나씩 대조한다.** 충족하지 못한 조건이 있으면 완료라고 보고하지 않는다.
- 조사 내용·결정·상태가 바뀌면 그때마다 작업 문서를 갱신한다.

## 🗺️ 문서 맵

「하고 싶은 일」에서 참조할 곳을 찾는 색인.

| 알고 싶은 것 | 참조할 곳 |
|---|---|
| Docker / 배포 / 환경 변수 / Bundle 설정 | `Dockerfile`(env 는 ARG 묶음) / `cloudbuild/`(Cloud Build → Cloud Run·Secret Manager) / `next.config.mjs`(Bundle·webpack) |
| 브랜치 전략·릴리스 플로우(어느 브랜치에 PR을 낼까) | [`docs/branch_strategy.md`](docs/branch_strategy.md)(정본) |
| Cursor IDE용 규칙 | [`.cursor/README.md`](.cursor/README.md) |
