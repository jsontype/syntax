# AI 개발 효율 향상을 위한 리포지토리 감사 리포트

- **작성일**: 2026-06-06
- **대상**: `app1-frontend`(Next.js 14 AI 면접 시스템 / Claude Code 개발)
- **목적**: `CLAUDE.md`·`.claude/`의 정보 정합성 / 폴더 구성 / 낭비라는 3가지 관점에서 재점검하고, AI 개발 효율을 높이기 위한 슬림화 방침을 정한다
- **조사 방법**: 4개의 서브 에이전트로 병렬 조사(①CLAUDE.md 내용 감사 ②.claude 지식 파일/skills/agents/commands 감사 ③work/bug 재점검 ④.cursor 중복·물리 구성) + 부모 에이전트의 1차 검증

---

## 0. 이그제큐티브 서머리

### 결론(3가지 질문에 대한 답변)

| 질문 | 답변 |
|---|---|
| **1. CLAUDE.md/.claude에 정보가 적절히 퍼져 반영되어 있는가** | ❌ **NO.** 핵심 규칙(스킬 필독 표)이 오래되어 전체 12개 스킬 중 4개만 안내하며, API 구현용 `nextjs-api`가 빠져 있다. 게다가 실태와 모순되는 기술(DB primary·미들웨어·보호 라우트)과 깨진 참조(architect/er-diagrams/bug-20260508)가 여러 개 있다 |
| **2. 폴더 구성에 부적절한 부분이 있는가** | ❌ **있다.** `.cursor/`(2025년 6월 이후 사망)와 `.claude/`의 이중 구조, `docs/work` `.claude/bug`의 162개 파일 평면 배치, `.claude` 바로 아래의 지식 파일 7개와 `skills/`의 이중 관리 |
| **3. 낭비(미참조·미사용)가 있는가** | ❌ **다수.** git 관리하의 참조 없는 이미지 43장(약 19MB), 완전히 고립된 파일(`github-cli-commands-reference.md`), 다른 프로젝트에서 복사해 온 잔해(`common-patterns.md`·`.cursor`의 일부), 고립된 설정(`next.config.storybook.mjs`) |

### 효율에 직결되는 가장 중요한 발견 TOP5

1. **🔴 상주 컨텍스트가 매번 43KB(1,078행)**
   `CLAUDE.md`(35KB/827행) + 상위 `company1/CLAUDE.md`(7.9KB/251행)가 매 세션 자동 로드된다. 약 45%를 중복·장황·위임 완료 내용이 차지한다. → **18~21KB로 반감 가능**.

2. **🔴 핵심 규칙 「구현 전 스킬 필독 표」가 기능 부전**
   CLAUDE.md의 표에는 `frontend/prisma/dbt/release-strategy` 4개뿐. 실제로는 12개 스킬이 있다. **API 구현의 필수 스킬 `nextjs-api`가 누락**되어 「코드를 작성하기 전에 해당 스킬을 읽는다」는 가장 중요한 규칙이 헛돌고 있다.

3. **🔴 깨진 참조 3건(AI가 오작동·혼란을 겪는 실질적 피해)**
   - `architect` 에이전트가 존재하지 않는데 `task-manager.md`/`fix-implementer.md`가 신규 구현 흐름의 입구로 참조(총 6곳)
   - `docs/api/database/er-diagrams.md`가 데드 링크(CLAUDE.md:101)
   - `bug/20260508-company2-stt-tts-regression.md`가 없는데도 **현역 테스트 3개 파일이 근거 문서로 참조**

4. **🔴 잘못된 정보가 AI를 오도**
   - `common-patterns.md`는 다른 PJ(app0)의 복사본이라 모든 명령이 `cd services/web`(본 리포에 존재하지 않음) → **하나도 동작하지 않는다**
   - DB primary 기술이 CLAUDE.md(PostgreSQL)와 `.claude` 하위 5개 파일(MySQL)에서 **반대**
   - 미들웨어 기술이 4단(실태는 8단)이며 보호 라우트도 오래됨

5. **🟡 참조 없는 파일이 리포지토리와 grep을 오염**
   `.claude/image/`의 47장 중 **43장(약 19MB)이 참조 없음** 상태로 git 관리하에 있다. `.cursor/` 약 276KB는 2025년 6월 이후 미사용. `work/bug` 162개 파일이 평면 배치되어 grep 노이즈의 원인.

### 바로 실행할 수 있는 저위험 개선(상세는 §6)

- [ ] 스킬 필독 표를 전체 12개 스킬로 갱신(`nextjs-api` 추가) ← **최우선·추가 기재만**
- [ ] 깨진 참조 3건 수정(architect / er-diagrams / bug-20260508)
- [x] `.claude/image/`의 PNG **47장 전부 삭제** ✅**대응 완료(2026-06-06)** — 당초 참조 없는 43장 + 참조 중인 4장(참조원이 완결된 work 조사라 해당 기술째 삭제). 작업 트리 21MB→0. ※`.git` 이력의 blob은 남으므로 클론 용량은 그대로(이점은 토큰 절감이 아니라 정리 정돈·향후 비대화 방지)
- [ ] 완전히 고립된 `github-cli-commands-reference.md` 삭제
- [ ] 다른 PJ의 복사본 `common-patterns.md`를 수정 or 삭제
- [ ] `next.config.storybook.mjs`(스스로 「읽히지 않는다」고 밝힘) 삭제
- [ ] `.gitignore`에 `/.pytest_cache/` `/.ruff_cache/` `/dist/` 추가

---

## 1.【질문1】CLAUDE.md / .claude의 정보 정합성

### 1-1. 상주 컨텍스트의 비대화 ★최대의 효율 과제

`CLAUDE.md`(827행)와 상위 `../CLAUDE.md`(251행)는 **매 세션 자동 로드**된다 = 모든 작업의 토큰 고정비.

**CLAUDE.md(35KB)의 섹션 분류:**

| 섹션 | 대략적 행 수 | 분류 | 위임처·코멘트 |
|---|---|---|---|
| Git and Deployment(gh CLI 전체 명령 목록) | 약 115(그중 80이 명령 나열) | **장황·최대** | 기존 `github-cli-commands-reference.md`와 중복 |
| New Feature Development Process | 약 159 | 장황/중복 | FORMATTER/GIT SAFETY는 핵심, 기능별 구현 패턴은 상주 불필요 |
| Development Best Practices(.cursor 열거·work/bug 구분 사용) | 약 109 | 장황/중복 | `work-guidelines.md`와 중복 |
| Development Rules and Guidelines | 약 73 | 중복 | `skills/frontend/conventions.md`·`testing-strategies.md`와 중복 |
| Important Development Notes(webpack 상세 등) | 약 80 | 장황 | `next.config.mjs`·`deployment-infrastructure.md`로 충분 |
| Development Environment and Commands | 약 37 | 중복 | `common-patterns.md`와 중복 |
| Project Knowledge and Guidelines(각 .claude의 내용 재게재) | 약 41 | 장황 | 링크 목록으로 충분 |
| **구현 시작 전 스킬 확인 / 중복 체크 / 프리로드** | — | **필수(남김)** | 핵심 규칙 |

- FORMATTER 규칙이 3곳, GIT SAFETY가 2곳에 중복 기재.
- **시산: P1+P2 삭감으로 827행 → 약 480~500행(35KB → 18~21KB, 약 45% 감소).**

**상위 `company1/CLAUDE.md`(7.9KB)의 평가:**
- 모노레포 전체(component-library/FastAPI/Terraform/GCP 등)를 위한 총론이라 **app1 단독 작업에서는 거의 전량이 노이즈**.
- 게다가 적극적으로 잘못 유도한다: 상위 문서는 「Next.js **15+** / Tailwind **v4** / ESLint **9** / React **19**」라고 적고 있으나 app1의 실태는 **Next.js 14.2.35 / Tailwind 3.4 / ESLint 8 / React 18**.
- → app1 기동 시 상위 문서를 로드하지 않는 운영, 또는 주의 문구가 필요.

### 1-2. 실태와의 불일치(오래된 정보)

| # | CLAUDE.md 등의 기술 | 실태 | 영향 |
|---|---|---|---|
| 1 | 스킬 표는 `frontend/prisma/dbt/release-strategy` 4개(CLAUDE.md:615-620) | 실제 12개 스킬. **`nextjs-api` 누락** | 🔴 핵심 규칙이 기능 부전. API 구현 품질 저하 |
| 2 | 「Primary: PostgreSQL / Legacy: MySQL」(CLAUDE.md) ⇔ `.claude` 하위 5개 파일은 「MySQL primary」 | 루트 `schema.prisma`=**mysql**, `postgresql/schema.prisma`=**postgresql** 병존. MEMORY는 「PostgreSQL이 메인」 | 🔴 기술이 반대. seed/migrate 대상을 잘못 잡음 |
| 3 | 미들웨어 4단(saveQueryParams→saveAtsQueryParams→authGuard→mobileRedirect) | 실태는 8단(csrfGuard/createTrialAnonymousId/mobileInterviewRedirect/interviewSetupRedirect 포함, middleware.ts:14-29) | 🟡 「순서가 중요」라고 내세우면서 오래됨 |
| 4 | 보호 라우트 `/home, /interview-setup/*, /feedback-report/*` | matcher는 `/interview/*` `/company-report/*` `/v2/*` `/v3/*` `/try/*` `/mypage/*` 등 십수 건 | 🟡 오래됨 |
| 5 | `npm run format` =「Prettier」 | 실체는 `node scripts/run-prettier-on-tracked.mjs --write`(tracked 한정 래퍼) | 🟢 경미 |
| 6 | `buildspec*.yml` `cloudbuild/` `bigquery/`에 대한 언급 | **전무**(AWS/GCP 듀얼 클라우드 구성·126개의 BQ SQL이 미문서화) | 🟡 중요 자산이 보이지 않음 |

※ 정합하는 기술(정확): `reactStrictMode:false`, `output:'standalone'`, `ANALYZE=true`, binaryTargets, type-check의 tsconfig 지정 등은 실태와 일치.

### 1-3. 깨진 참조(데드 링크/댕글링) ★실질적 피해

| 참조 | 상태 | 참조원(검증 완료) |
|---|---|---|
| `architect` 에이전트 | **없음** | `task-manager.md`:16,35,234 / `fix-implementer.md`:27,137(신규 구현 흐름의 입구) |
| `docs/api/database/er-diagrams.md` | **없음**(디렉터리째 없음) | `CLAUDE.md`:101 |
| `bug/20260508-company2-stt-tts-regression.md` | **없음** | 현역 테스트 3개(`use-speech-to-text.hook.test.ts` 외)가 「사상 ② 死志望 재발」의 근거로 참조. 실제로 있는 파일은 `bug/20260420-transcription-inappropriate-word-shibou.md` |

- `error-investigate` 커맨드는 Phase1 파서가 미구현이며 「메인 Claude가 대행」이라고 명기된 **반완성** 상태.

---

## 2.【질문2】폴더 구성의 부적절한 부분

### 2-1. `.cursor/`와 `.claude/`의 이중 구조 ★

**Cursor는 2025년 6월 이후 사실상 죽어 있다(객관 지표):**
- `.cursor/`의 실제 콘텐츠 최종 갱신 **2025-06-24**, `rules/*.mdc`의 mtime은 **2025-05-30**에 고정.
- git 커밋 수: **`.cursor/` 26건(최종 실질 변경 2025/6) vs `.claude/` 747건(최종 오늘 2026-06-06)**.
- 개발은 Claude Code로 완전히 이행 완료(`.github/workflows/claude.yml` 있음).

**`.cursor/rules/*.mdc`(30개) 중 약 20개가 `.claude`와 완전 중복:**

| .cursor/rules | .claude 측 후속 |
|---|---|
| `nextjs.mdc` / `create-frontend-component.mdc` / `implement-code.mdc` | `skills/frontend/` |
| `implement-api-endpoints.mdc` | `skills/nextjs-api/` |
| `create-database-migration.mdc` / `create-er-mermaid.mdc` | `skills/prisma/` + `commands/prisma-migrate.md` |
| `commit.mdc` / `pullrequest.mdc` | `commands/cm.md` / `commands/pr.md` |
| `review-code.mdc` | `commands/review.md` + `skills/qa-review/` |
| `debug-support.mdc` | `skills/interview-bug-investigation/` + investigate 계열 커맨드(.claude 측이 훨씬 고기능) |

- **다른 PJ 잔해 3개**: `implement-api-message.mdc`/`implement-api-testcode.mdc`/`create-database-models.mdc`는 본 리포에 없는 `/services/api/app`·SQLAlchemy·pytest를 전제(유해한 오도).
- **구제해야 할 .cursor 고유 자산(.claude에 동등물 없음)**: `doc-api-design.mdc`/`doc-web-design.mdc`/`doc-infra-design.mdc`/`doc-basic-requirements.mdc`/`doc-detailed-requirements.mdc`(문서 설계·요건 정의 템플릿).
- `.cursor/debug/sessions/`에는 2025년 6월의 해결 완료 세션 2개뿐. `docs/work/bug/` + `.claude/logs/`와 역할 중복.

→ **of-* 5~7개를 구출한 뒤 `.cursor/`는 폐지 가능(약 276KB + 이중 유지보수 부채 해소).**

### 2-2. `work/` `bug/`의 162개 파일 평면 배치

- 실제 수: **`work/` 122개 파일(1.9MB/37,157행), `bug/` 40개 파일(980KB/13,942행)**.
- 기간 2025-01~2026-06. 2025년의 오래된 기록(work 28·bug 5)이 「현재 사양」으로 오인될 위험이 가장 크다.
- 자동 로드는 되지 않지만 **grep 노이즈**와 **거대 파일의 토큰 소비**가 문제(예: `bug/20260521-interview-session-crash-timeout.md` 144KB).
- → 연도별 `archive/`로의 구조화를 권장(§7에 화이트리스트).

### 2-3. `.claude` 바로 아래의 지식 파일 7개 vs `skills/`의 이중 관리

| 파일 | 판정 | 이유 |
|---|---|---|
| `github-cli-commands-reference.md` | **삭제(완전 고립)** | 리포지토리 전체에서 참조 0. CLAUDE.md+common-patterns와 중복 |
| `common-patterns.md` | **수정 or 삭제** | 다른 PJ의 복사본. `cd services/web` 등 19곳이 동작하지 않음 |
| `project-knowledge.md` | **frontend skill로 통합** | 「app0 유래」라고 자인. `skills/frontend/SKILL.md`와 거의 동일 |
| `testing-strategies.md` | **frontend skill로 통합** | `skills/frontend/testing.md`(더 상세)와 중복. Prisma mock에 `jest-mock-extended` 기재(실태는 Vitest) |
| `api-integration.md` | 수정 필요 | DB primary 기술에 오류. `nextjs-api` skill과 일부 중복 |
| `deployment-infrastructure.md` | 남김(DB 기술 수정) | webpack 설명이 CLAUDE.md와 일부 중복 |
| `work-guidelines.md` | 남김(중복 절 정리) | DB 이중 스키마 절차가 `skills/prisma`와 중복 |

### 2-4. command와 skill의 중복·이중 정의

- **`/levelup` 커맨드 ⇔ `levelup` skill = 모순되는 이중 정의**. 커맨드는 자체 절차를 갖고 있고, skill에서 필수인 「사용자 확인 단계」가 없으며, 포맷도 어긋남(`지적 내용` vs `왜 지적받았는가`).
- **`/cm` ⇔ `/pr`**: 커밋 부분(format·선택적 add·특수문자 이스케이프·금지 사항)이 거의 전문 중복.
- **`/prisma-migrate` ⇔ `skills/prisma/migrate.sh`**: 후자(자동 감지)가 상위 호환.
- `cleanup-branches.md`만 frontmatter가 없어 서식이 통일되지 않음.
- CLAUDE.md 본문에서 언급하는 커맨드는 `/levelup`뿐(나머지 10개 커맨드는 미게재).

### 2-5. 기타 구성 문제

- 스크립트가 3곳에 분산(`.claude/scripts/` / `skills/*/scripts/` / `skills/prisma/` 바로 아래).
- `settings.json`의 permissions가 `Bash(bash .claude/scripts/*.sh)`뿐이라 `skills/` 하위 스크립트(`migrate.sh`/`fetch_logs.sh`)는 매번 허가 다이얼로그가 뜬다.
- agents/commands는 대체로 건전(버그 조사의 책무 분리 설계는 치밀). 다만 §1-3의 architect 누락과 error-investigate 반완성은 제외.
- 비어 있는 `lessons-learned.md`가 5건(prisma/qa-review/release-strategy/interview-bug-investigation/interview-count-reset). 형해화 조짐이지만 /levelup의 추가 기재 대상이므로 현상 유지해도 됨.

---

## 3.【질문3】낭비·미참조 항목

### 3-1. git 관리하에 커밋되어 있는 낭비

| 대상 | 규모 | 판정 |
|---|---|---|
| `.claude/image/`의 PNG | **47장(그중 43장이 참조 없음)** | ✅**47장 전부 삭제(2026-06-06)**. 참조 중인 4장(performance_70/71/72/75)의 참조원 `work/20260122-detached-dom-cleanup-investigation.md`는 완결된 조사이므로 해당 기술째 삭제해 링크 깨짐을 회피 |
| `github-cli-commands-reference.md` | 3.9KB | 완전 고립. 삭제 |
| `next.config.storybook.mjs` | — | 파일 스스로 「현재 Storybook은 @storybook/react-vite라서 읽히지 않는다」고 명기. 고립 |
| `lighthouserc.json` | — | script/CI 어느 쪽에서도 참조되지 않음. CLAUDE.md에 기재된 「Lighthouse CI 통합」은 가동되지 않음 |

→ 앞으로의 계측 이미지는 gitignore 처리된 `.claude/logs/` 하위에 두는 운영으로.

### 3-2. 다른 프로젝트에서 복사해 온 잔해(잘못된 정보의 원천)

- `common-patterns.md`: `services/web`/`app0-web`/`app0-workspace-dev`를 19곳에서 참조. **본 리포에 `services/`는 존재하지 않아 모든 명령이 동작하지 않는다**.
- `.cursor/rules/implement-api-*.mdc`·`create-database-models.mdc`: FastAPI/SQLAlchemy 전제의 잔해.
- `project-knowledge.md`: app0-live-interview 유래.

### 3-3. 로컬 물리 용량(리포지토리에는 들어가지 않지만 참고)

실제 디렉터리 합계 **3.8G**:

| 대상 | 크기 | gitignore |
|---|---|---|
| `node_modules` | 1.8G | ✅ |
| `.next` | 1.0G | ✅ |
| `dbt/.venv` | 551M | ✅ |
| `.git` | 207M | — |
| `public`(VRM/ONNX/음성, 기능상 필요) | 150M | — |
| `.claude`(그중 `image/`가 21M) | 24M | 일부 |
| `.serena` | 23M | ✅ |
| **`.pytest_cache`** | 20KB | **미기재** |
| **`.ruff_cache`** | 8KB | **미기재** |

- **`.pytest_cache`(mtime 2025-01)/`.ruff_cache`(mtime 2026-05)가 루트에 있는 이유**: 루트에 Python 설정은 없다(유일하게 `dbt/pyproject.toml`). `cd dbt/` 하지 않고 루트에서 `pytest`/`ruff`를 잘못 실행한 부산물. git에서 추적하지 않지만 .gitignore에 미기재이므로 잘못된 커밋을 예방하기 위해 추가를 권장.

---

## 4. 보충: 건전한 부분(과도하게 손대지 않음)

- **버그 조사의 에이전트 체계**(agents 10 + investigate 계열 커맨드 3)는 책무 분리·확증 편향 회피·캐시 전략까지 공들여 만들어져 매우 치밀하다. architect 누락과 error-investigate 반완성만 보수하면 된다.
- `.gitignore`는 적절히 작동하고 있어 `.DS_Store`/`tsbuildinfo`/`.next`/각종 캐시/`dbt/.venv`는 **git 추적 0**(리포지토리는 오염되지 않음).
- `README.md`(사람용 how-to)와 `CLAUDE.md`(AI용 규약)의 역할 분담은 건전.
- `tsconfig.batch.json`/`playwright.config.ts`는 고립이 아니라 용도가 있음(batch 빌드/로컬 E2E).
- 설정은 2개 파일 운영이 지켜지고 있으며 `settings.local.json`은 없음(MEMORY와 정합).

---

## 5. 효과 시산(슬림화의 임팩트)

| 시책 | Before | After | 효과 |
|---|---|---|---|
| CLAUDE.md 슬림화 | 827행/35KB | 약 480행/18~21KB | 상주 토큰 약 45% 감소 |
| 상위 CLAUDE.md를 app1에서 로드하지 않음 | +251행/7.9KB | 0 | 상주 토큰 추가 절감 |
| **상주 컨텍스트 합계** | **1,078행/43KB** | **약 480행/18~21KB** | **절반 이하** |
| image 삭제 ✅실시 완료(2026-06-06) | 47장/21MB | 0장/0 | **작업 트리 약 21MB 감소**(.git 이력의 blob은 남으므로 클론 용량은 그대로. 완전한 삭감에는 history rewrite가 필요하지만 위험에 비해 이득이 없어 비권장) |
| .cursor 폐지(of-* 구제 후) | 약 276KB/39개 파일 | 0(of-*는 skill화) | 이중 유지보수 해소 |
| work/bug 아카이브 | 162개 파일 평면 | 최근 것만 최상위 + 연도별 archive | grep 노이즈 대폭 감소 |

---

## 6. 개선 로드맵

### 1단계: 정보의 정확성 회복(최우선·저위험·주로 추가 기재/수정)
- [ ] **스킬 필독 표를 전체 12개 스킬로 갱신**(특히 `nextjs-api` 추가) — CLAUDE.md:615-620
- [ ] **깨진 참조 3건 수정**
  - [ ] `architect` 참조: `architect.md`를 신규 작성 or task-manager/fix-implementer의 참조를 실태에 맞게 수정
  - [ ] `docs/api/database/er-diagrams.md` → `prisma/schema.prisma` 참조로 교체(CLAUDE.md:101)
  - [ ] 테스트 3개의 `bug/20260508-...` 참조를 실제 있는 `20260420-...shibou.md`로 수정 or 해당 bug 파일을 복원
- [ ] **DB primary 기술 통일**(CLAUDE.md와 `.claude` 하위 5개 파일에서 모순. MEMORY=PostgreSQL 메인에 맞춤)
- [ ] 미들웨어(8단)·보호 라우트를 실태에 맞게 갱신
- [ ] `/levelup` 커맨드를 「skill을 읽고 실행」만 남기고 절차는 skill로 일원화

### 2단계: 낭비 제거(저위험·즉시 효과)
- [x] `.claude/image/`의 PNG 47장 전부 삭제 ✅(2026-06-06. 당초 보존 예정이던 4장도 참조원인 detached-dom 조사가 완결되어 기술째 삭제)
- [ ] `github-cli-commands-reference.md` 삭제
- [ ] `next.config.storybook.mjs` 삭제
- [ ] `common-patterns.md`를 본 리포용으로 전면 수정 or 삭제
- [ ] `.gitignore`에 `/.pytest_cache/` `/.ruff_cache/` `/dist/` 추가 + 로컬 캐시 청소
- [ ] `lighthouserc.json` 처리 결정(CI에 편입할지, 의존성째 삭제할지)

### 3단계: CLAUDE.md 슬림화(중위험·리뷰 필요)
- [ ] gh CLI 전체 명령 목록(약 80행)을 `github-cli-commands-reference.md`…가 아니라 전용 링크 1행으로(※reference 자체는 삭제하므로 명령은 commands에 집약)
- [ ] 각 .claude 파일의 내용 재게재를 링크 목록으로 압축
- [ ] 기능별 구현 패턴(Interview Config/Limit)·webpack 상세를 위임
- [ ] FORMATTER/GIT SAFETY 중복을 1곳에 집약
- [ ] app1 작업 시 상위 CLAUDE.md를 로드하지 않는 운영 or 주의 문구

### 4단계: 구성 재편(중위험·단계적 실시)
- [ ] `testing-strategies.md`·`project-knowledge.md`를 frontend skill에 통합·삭제
- [ ] `.cursor/of-*-design.mdc`·`of-*-requirements.mdc`를 `.claude/skills/` or `docs/`로 이식
- [ ] `.cursor/`의 중복 20개 + 다른 PJ 잔해 3개 삭제 →(of-* 구제 후) `.cursor/` 폐지
- [ ] `.cursor/debug/sessions`를 아카이브
- [ ] `work/` `bug/`를 연도별 `archive/`로 구조화(§7의 화이트리스트 엄수)
- [ ] `error-investigate`의 Phase1을 구현 or 현황을 명기
- [ ] `settings.json` permissions에 `Bash(bash .claude/skills/**/*.sh)` 추가
- [ ] CLAUDE.md에 buildspec/cloudbuild/bigquery/듀얼 클라우드 구성을 추가 기재

---

## 7. 부록: 아카이브 작업의 화이트리스트(이동 금지)

`work/`·`bug/`를 연도별 archive로 옮길 때 아래는 참조가 있으므로 **이동하면 링크가 깨짐**:

**문서/skill에서 참조:**
- `work/20250629-database-schema-qa.md`（CLAUDE.md）
- `work/20260129-security-check.md`（security-checklist skill）
- `bug/20251212-30sec-latency-edge-webspeechapi.md`（interview-bug-investigation skill）

**src/·docs/(코드/요건)에서 참조:**
- `work/20260429-ai-interview-loadtest-implementation-plan.md` / `-feasibility.md`
- `work/20260519-ats2-retake-investigation.md` / `20260530-reexam-different-client-entry-id.md`
- `work/20260430-company6-case-interview-planning.md`
- `bug/20260313-live-modal-bug.md`

**상호 참조의 색인 허브(집약 시 상대 경로 교체 필수):**
- `work/20260530-progress-management.md`(참조 8) / `20260121-memory-leak-investigation.md`(참조 9) / `20260121-vrm-viewer-performance-investigation.md`(참조 7)

**1차 아카이브 후보(안전):** 2025년의 work 28건·bug 5건(위 화이트리스트 제외).

**테마별 집약 후보:** company2(8) / ats2-company4(10) / mobile(10) / STT·VTT(15) / multi-section(4) / performance(7) / ats1(6) / tutorial(5).

---

## 8. 다음 액션

본 리포트는 단계 구분까지 완료. **1단계(정보의 정확성 회복)부터 착수하는 것이 비용 대비 효과가 가장 크다**(추가 기재·수정 중심이라 저위험이며 AI의 오작동을 직접 방지). 각 단계의 구현 착수는 별도 태스크로, 사용자 승인 후 진행한다.
