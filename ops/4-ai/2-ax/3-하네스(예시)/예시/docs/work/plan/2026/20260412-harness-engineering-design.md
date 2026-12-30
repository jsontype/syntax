# 하니스 엔지니어링 설계: Sub-agent & Hooks 도입 계획

> 작성일: 2026-04-12
> 최종 갱신: 2026-04-25
> 상태: 페이즈 1(Sub-agent 도입) 진행 중 — 버그 조사 플로 일체는 구현 완료, 신규 구현 플로·doc-gardener·페이즈 2 이후는 미착수

## 개요

하니스 엔지니어링의 사고방식을 바탕으로 app1-frontend 리포지토리의 Claude Code 환경을 최적화한다.

```
README(사람용·설계 사상·Why)
  ↓ 구체화
CLAUDE.md(AI용·지도·Where)
  ↓ 참조
Skills(지식·What) + Hooks(기계적 강제·Guard)
  ↓ 활용
Agents(판단·행동·How) + Commands(고정 절차·Do)
  ↓ Hooks가 조작·피드백을 자동 캡처
Instinct(자동 학습·Learn) → Skills/Agents로 승격
```

### 참고 자료
- `~/work/output/research/20260412_하니스엔지니어링-조사.md`
- `../everything-claude-code` 리포지토리(ECC: 47 agents, 181 skills, hooks 체계)

---

## 페이즈 0: 바람직한 모습의 설계

### 0-1. CLAUDE.md는 「지도」로 만든다

CLAUDE.md는 짧은 목차 + 포인터로 기능하게 하고, 상세 내용은 개별 파일에 위임한다.

### 0-2. README는 「사상」을 사람용으로 기술한다

README는 사람이 읽는 문서다(AI가 읽는 것이 아니다).
소스 코드에서 변하지 않는 부분 = 설계 사상·아키텍처의 의도를 mermaid 다이어그램 등으로 표현한다.

- CLAUDE.md = AI를 위한 「지도」
- README = 사람을 위한 「설계 사상」
- Skills/Agents = 사상을 더 구체화한 실행 가능한 지식·행동

```
README(사상·Why)
  ↓ 구체화
CLAUDE.md(지도·Where) → Skills(지식·What) → Agents(행동·How)
```

### 0-3. Skills·Agents·Commands·Hooks의 4계층 구조

| 개념 | 역할 | 기동 |
|------|------|------|
| **Skills** | 지식을 제공한다 | 자동(컨텍스트에 주입) |
| **Agents** | 판단이 따르는 작업을 위임한다 | Claude Code가 자율적으로 / 사용자가 요청 |
| **Commands** | 고정 절차를 확실하게 실행한다 | 사용자가 `/xxx`로 명시적으로 |
| **Hooks** | 규칙을 기계적으로 강제한다 | 이벤트 구동(도구 실행 전후·응답 완료 시 등) |

- Skills = 수동적인 지식 모듈
- Agents = 지식을 사용해 판단·행동하는 실행 단위
- Commands = 절차가 고정된 워크플로를 명시적으로 기동하는 수단으로 남긴다
- Hooks = 「문서로 주의 환기」가 아니라 「기계적 강제」로 규칙을 지키게 한다

### 0-4. 자동 학습의 구조(Instinct 패턴)

세션 중의 조작·피드백에서 자동으로 패턴을 학습해 재사용 가능한 지식으로 승격시킨다.
ECC repo의 Instinct 시스템을 참고해 단계적으로 도입한다.

**학습 파이프라인**:

```
세션 중의 도구 조작
  ↓ Hooks가 자동 캡처
관찰 데이터(observations)
  ↓ 패턴 분석
Instinct 생성(원자적인 학습 패턴, 신뢰도 점수 포함)
  ↓ 관련 패턴의 클러스터링
Skill / Command / Agent로 승격
```

**검출하는 4가지 패턴**:
1. 사용자의 수정 → 「X를 우선한다」
2. 오류 해결 흐름 → 「오류 X에는 Y를 시도한다」
3. 반복 워크플로 → 워크플로화
4. 도구 선호 → 「조작 X 전에 Y를 한다」

**신뢰도 점수**: 확인되면 상승, 모순되면 하락, 미사용이면 감쇠.
**스코프**: 프로젝트 스코프가 기본값. 여러 프로젝트에서 확인되면 글로벌로 승격 가능.

현재의 `/levelup`(수동 회고)을 자동 관찰 → 패턴 추출 → 지식 승격 파이프라인으로 단계적으로 발전시킨다.

---

## 현황 평가(2026-04-25 시점)

| 요소 | 현황 | 평가 |
|------|------|------|
| CLAUDE.md | 약 800줄, 상세한 규약·절차를 망라 | 「백과사전」에 가까움. 컨텍스트 압박(페이즈 5에서 리팩터링 예정) |
| Skills | 12개(frontend, prisma, dbt, log-collection 등) | 도메인 특화로 품질이 높음 |
| Commands | 10개(pr, cm, review, query-investigate, error-investigate 등) | Git 운영 + 버그 조사 라이프사이클의 입구를 커버 |
| lessons-learned | 각 스킬에 배치 완료 | `/levelup`으로 축적 중 |
| settings.json | allow/deny 설정 완료 | 기본적인 권한 제어 있음 |
| **Sub-agents** | **8개 구현 완료**(버그 조사 플로 일체) | 페이즈 1의 절반이 완료. 신규 구현 플로 쪽은 미착수 |
| Hooks | **없음** | 페이즈 2의 주 과제. 미착수 |

### 구현 완료 Sub-agent(8개)

| Agent | 역할 | 모델 | 주요 호출원 |
|-------|------|--------|--------------|
| incident-parser | 비정형 인시던트 보고를 구조화(조사 파일 신규 작성) | sonnet | bug-analyst Phase 1 |
| bug-analyst | 버그 조사의 부모(정보 정리 → 사실 정리 → 원인 분석의 3모드) | opus | `/query-investigate`, `/error-investigate` |
| log-collector | log-collection 스킬을 경유해 로그 취득·관련 항목 추출 | sonnet | bug-analyst Phase 2 |
| code-researcher | 확정 사실을 근거로 해당 코드 위치·영향 범위를 특정(app1 3개 리포지토리 횡단) | sonnet | bug-analyst Phase 3 |
| log-planter | 로그가 부족할 때 추가 로그 삽입 **계획**을 수립(구현은 task-manager에 위임) | sonnet | bug-analyst Phase 3 |
| task-manager | test-implementer → fix-implementer → 테스트 통과 확인 → `/review` 절차의 셀프 리뷰까지 내포 | sonnet | bug-analyst가 원인 확정 후 호출 |
| test-implementer | TDD 방식으로 회귀 테스트를 먼저 작성하고, 수정 전에 실패하는 것을 확인 | sonnet | task-manager |
| fix-implementer | 수정 방침을 입력받아 최소 차분으로 구현(frontend / prisma / dbt 규약을 따르는 영역 횡단) | sonnet | task-manager |

### 설계 당시에서 변경한 점

구현 과정에서 발생한 판단 중 당초 설계와 차이가 있는 것:

- **`code-reviewer` agent는 미채택** — `/review` 커맨드 쪽에 리뷰 절차를 집약하고, 셀프 리뷰는 task-manager 안에 내포하는 방침으로 변경. 에이전트를 늘리기보다 기존 커맨드를 task-manager에서 호출하는 편이 단순했기 때문.
- **`test-exec` agent는 미채택** — 테스트 재실행은 task-manager에서 `npm run test -- --run [범위]`를 직접 실행하는 편이 가볍다. 타입 체크 / lint / format:check 등 최종 품질 게이트는 `/pr` 커맨드 쪽의 책임으로 하고 agent를 늘리지 않는다.
- **영역별 implementer(frontend-implementer / prisma-implementer)는 당분간 미채택** — `fix-implementer` 1개가 frontend / prisma / dbt 규약을 횡단적으로 참조하는 설계로 변경. 버그 수정 플로에서는 영역 횡단 쪽이 돌리기 쉬웠던 경험을 반영. 신규 구현 플로를 구현하는 단계에서 재평가한다.
- **운영 버그 조사의 입구를 2개 계통으로 분할** — 문의 시작(`/query-investigate`)과 에러 로그 시작(`/error-investigate`)은 Phase 1의 작업 내용(단일 인시던트 파싱 vs 오류 집약)이 다르므로 커맨드·라이프사이클을 분리. Phase 2 이후는 같은 플로로 합류한다.

---

## 페이즈 1: Sub-agent 설계·도입

### 라이프사이클

> 설계 당시에는 3개의 입구(신규 구현 / QA 버그 / 운영 버그)를 상정했으나, 운영 버그 조사가 **문의 시작 / 에러 로그 시작**에 따라 Phase 1의 작업 내용이 달라서 구현 시 2개 계통으로 분할했다. 결과적으로 4개의 입구를 가진다.

#### 1. 신규 구현(**미착수**)

```
[user input] 요건(대화로 직접 전달. Issue URL, 요건 텍스트, docs 경로 등)
※ 기본은 자율 기동(구현 태스크를 검출하면 planner가 동작). fallback으로 /plan 커맨드도 준비
↓
[Agent] planner(요건을 정리하는 에이전트)
　└ [Agent] code-researcher(해당 코드를 찾아 영향 범위와 수정 포인트를 파악)
↓
★ 사용자 리뷰①(방향성 확인. 여기서 어긋나면 이후가 전부 헛수고가 된다)
↓
[Agent] architect(정리된 요건을 바탕으로 설계를 고민한다)
　※ 영역별 architect(frontend / prisma / test)는 당분간 채택하지 않고 단일 architect로 집약
[Agent] release-strategist(운영에 영향이 없는 형태로 릴리스 브랜치 설계)
↓
[Agent] requirement-validator(최초 요건을 바탕으로 누락 체크. 누락이 있으면 자동으로 planner에게 되돌림)
↓
[output] work/xxx.md
↓
★ 사용자 리뷰②(상세 설계 확인)
↓
[Agent] task-manager
　└ [Agent] test-implementer(테스트 선행)
　└ [Agent] fix-implementer(영역 횡단 구현. frontend / prisma 전용 implementer는 당분간 채택하지 않음)
　└ task-manager 안에서 테스트 재실행·셀프 리뷰(`/review` 절차 답습)
↓
/pr(메인 Claude에서 PR 작성)
↓
★ 사용자 리뷰③(PR 확인)
```

agent는 중첩 구조: 부모 agent가 자기 판단으로 필요한 자식 agent를 기동한다.
메인 Claude Code는 planner·architect·task-manager만 알고 있으면 된다.

#### 2. QA 버그 조사(**미착수**: 향후 `/qa-fix`로 기동)

```
[user input] QA 버그 보고(QA 시트, GitHub Issue, 재현 동영상 등)
※ 기본은 자율 기동. fallback으로 /qa-fix 커맨드를 향후 추가 예정
↓
[Agent] bug-analyst(Phase 1: 정보 정리)
　└ [Agent] incident-parser(QA 시트/Issue 파싱·조사 파일 작성)
(Phase 2: 사실 정리)
　└ [Agent] log-collector(로그 수집·타임라인 구축)
↓
★ 사용자 리뷰①(사실 확인. 인식이 어긋났으면 재조사)
↓
[Agent] bug-analyst(Phase 3: 원인 분석)
　└ [Agent] code-researcher(원인 위치 특정)
↓
★ 사용자 리뷰②(원인 분석·수정 방침 확인. 인식이 어긋났으면 재조사)
↓
[Agent] task-manager
　└ [Agent] test-implementer(회귀 테스트 작성·실패 확인)
　└ [Agent] fix-implementer(수정 구현)
　└ task-manager 안에서 테스트 재실행·통과 확인(test-exec agent는 폐지)
　└ task-manager 안에서 셀프 리뷰(`/review` 절차 답습, blocker/major는 fix-implementer에게 되돌림)
↓
/pr(메인 Claude에서 PR 작성)
↓
★ 사용자 리뷰③(PR 확인)
```

사실 정리(log-collector) → 코드 확인(code-researcher)의 순서가 중요하다. 사실을 먼저 확보한 뒤에 코드를 본다.
테스트는 TDD 방식으로: 실패 확인 → 수정 → 통과 확인.

#### 3. 운영 버그 조사 — 문의 시작 ✅ **구현 완료**(`/query-investigate`)

```
[user input] 문의(Slack, GitHub Issue, 사용자 문의 본문 등)
↓
[Agent] bug-analyst
　(Phase 1: 정보 정리)
　└ [Agent] incident-parser(보고 파싱·조사 파일 작성·초기 가설)
　(Phase 2: 사실 정리)
　└ [Agent] log-collector(운영 로그 수집·타임라인 구축)
↓
★ 사용자 리뷰①: 사실 확인 → 인식 차이 있음: bug-analyst에게 되돌림
↓
　(Phase 3: 원인 분석)
　└ [Agent] code-researcher(app1 3개 리포지토리를 횡단해 원인 위치 특정)
↓
★ 사용자 리뷰②: 원인 분석·수정 방침 확인
　→ 로그 부족으로 원인 특정 불가:
　　 [Agent] log-planter(추가 로그 삽입 **계획** → 구현은 task-manager → 배포 → 재현 대기 → Phase 2로 복귀)
↓
[Agent] task-manager
　└ [Agent] test-implementer(회귀 테스트 작성·실패 확인)
　└ [Agent] fix-implementer(수정 구현)
　└ task-manager 안에서 테스트 재실행·통과 확인
　└ task-manager 안에서 셀프 리뷰(`/review` 절차 답습) → blocker/major는 fix-implementer에게 되돌림
↓
/pr(메인 Claude에서 PR 작성)
↓
★ 사용자 리뷰③: PR 확인
```

#### 4. 운영 버그 조사 — 에러 로그 시작 ✅ **구현 완료**(`/error-investigate`)

```
[user input] Sentry / 에러 로그 대량 발생 / 모니터링 알림
↓
[Agent] bug-analyst
　(Phase 1: 로그 집약)※ 문의 시작과 달리 우선 영향 범위 집약부터 시작한다
　└ 오류 종류별 발생 건수·발생률·영향 사용자 수·영향 기업 세그먼트·스택 트레이스의 공통점
　   ※ 집약 전용 에이전트는 미작성. 당분간 메인 Claude Code가 대행
　(Phase 2: 사실 정리)
　└ [Agent] log-collector(**Phase 1의 집약에서 대표 케이스를 선정**해 상세 로그 수집)
↓
★ 사용자 리뷰①: 영향 범위와 사실 확인
↓
　(Phase 3: 원인 분석)
　└ [Agent] code-researcher(원인 위치 특정)
↓
★ 사용자 리뷰②: 원인 분석·수정 방침 확인
　→ 로그 부족으로 원인 특정 불가: [Agent] log-planter로 재수집 루프
↓
[Agent] task-manager(이하 문의 시작과 동일)
↓
/pr → ★ 사용자 리뷰③
```

**문의 시작과의 차이**:
- Phase 1이 **incident-parser에 의한 단일 인시던트 파싱**이 아니라 **오류 집약에 의한 영향 범위 특정**부터 시작한다
- Phase 1의 집약 결과에서 **대표 케이스를 선정**한 뒤 Phase 2의 상세 로그 수집에 들어간다
- log-collector의 대상 스코프가 「특정 세션」이 아니라 「대표 케이스」

#### 5. doc-gardener(**미착수**)

위 라이프사이클과는 독립적으로 정기 실행을 상정. 구현은 페이즈 1 후반 이후.

### Agent 목록

**부모 agent**(메인 Claude Code가 직접 기동):

| Agent | 역할 | 참조하는 Skill | 모델 | 상태 |
|-------|------|---------------|--------|------|
| planner | 요건 정리·구현 계획 작성 | frontend, prisma, dbt | opus | 미착수 |
| architect | 설계 판단·구성 결정 | frontend, prisma | opus | 미착수 |
| release-strategist | 릴리스 브랜치 설계 | release-strategy | sonnet | 미착수 |
| requirement-validator | 요건 대비 누락 체크 | (전체 스킬 횡단) | sonnet | 미착수 |
| bug-analyst | 버그의 정보 정리·사실 정리·원인 분석(Phase 1/2/3의 3모드) | interview-bug-investigation, log-collection | opus | ✅ 구현 완료 |
| task-manager | 구현 태스크 배분 + 셀프 리뷰(`/review` 절차 답습)까지 완결 | frontend, prisma | sonnet | ✅ 구현 완료 |
| ~~code-reviewer~~ | ~~차분의 셀프 리뷰~~ | ~~frontend, release-strategy~~ | ~~sonnet~~ | ❌ **미채택** — `/review` 커맨드 + task-manager 내 셀프 리뷰로 집약 |
| doc-gardener | 문서 최신성·정합성 체크(정기 실행) | (전체 스킬 횡단) | haiku | 미착수 |

**자식 agent**(부모 agent가 판단해 기동):

| Agent | 부모 | 역할 | 모델 | 상태 |
|-------|-----|------|--------|------|
| incident-parser | bug-analyst | 비정형 인시던트 보고를 구조화해 조사 파일을 신규 작성 | sonnet | ✅ 구현 완료 |
| code-researcher | planner, bug-analyst | 해당 코드 탐색·영향 범위 파악(app1 3개 리포지토리 횡단) | sonnet | ✅ 구현 완료 |
| frontend-architect | architect | 컴포넌트 배치·Props 설계 | sonnet | 당분간 미채택(architect로 집약) |
| prisma-architect | architect | 스키마 설계·마이그레이션 설계 | sonnet | 당분간 미채택(architect로 집약) |
| test-architect | architect | 테스트 전략·테스트 구성 설계 | sonnet | 당분간 미채택(architect로 집약) |
| log-collector | bug-analyst | 로그 수집·타임라인 구축 | sonnet | ✅ 구현 완료 |
| log-planter | bug-analyst | 로그가 부족할 때 추가 로그 삽입 **계획**을 수립 | sonnet | ✅ 구현 완료 |
| frontend-implementer | task-manager | 프런트엔드 구현 | sonnet | 당분간 미채택(fix-implementer가 영역 횡단으로 대체) |
| prisma-implementer | task-manager | DB 변경 구현 | sonnet | 당분간 미채택(fix-implementer가 영역 횡단으로 대체) |
| test-implementer | task-manager | 테스트 작성·실패 확인 | sonnet | ✅ 구현 완료 |
| fix-implementer | task-manager | 수정 구현(frontend / prisma / dbt 규약을 따르는 영역 횡단) | sonnet | ✅ 구현 완료 |
| ~~test-exec~~ | ~~task-manager~~ | ~~테스트 재실행·통과 확인~~ | ~~haiku~~ | ❌ **미채택** — task-manager에서 직접 `npm run test`를 실행 |

---

## 페이즈 2: Hooks 도입

### 목적①: 기존 가드레일의 빈틈을 메운다

**기존 가드레일**:
| 레이어 | 지키고 있는 것 |
|---------|--------------|
| settings.json deny | git rebase, rm -rf, sudo, .env 읽기/쓰기, docker, aws 등 |
| ESLint | 코드 품질, import 정리, React/Next.js 베스트 프랙티스 |
| Prettier | 포맷 |
| TypeScript strict mode | 타입 안전성 |
| git pre-commit hook | main에 대한 직접 커밋 방지 |
| GitHub branch protection | PR 리뷰 필수, main에 대한 force push 금지 |
| CLAUDE.md / 시스템 프롬프트 | --no-verify 금지, git reset --hard 금지 등 |

**Hooks로 메우는 빈틈**:
| 빈틈 | 기존 방식으로 막을 수 없는 이유 |
|------|-------------------|
| `git add .` / `git add -A` | settings.json deny로는 부분 일치로 막을 수 없음 |
| `git push --force`(feature 브랜치) | GitHub 보호는 main만 해당 |
| format 실행 누락 | 사람의 기억에 의존 |
| 조작 관찰(Instinct용) | 기존 구조로는 불가능 |

### 목적②: 자동 학습을 위한 조작 관찰

**이상적인 학습 메커니즘**:
| 레이어 | 하는 일 |
|---------|--------|
| observe Hook | 모든 조작을 자동 캡처. 실행 누락이 없음 |
| 패턴 분석 | 반복 워크플로·사용자 수정·오류 해결을 자동 검출 |
| 신뢰도 점수 | 확인되면 상승·모순되면 하락·미사용이면 감쇠. 가중치를 붙여 지식을 관리 |
| 지식 승격 | 신뢰도가 높아진 패턴의 Skill화를 제안 → 사용자 승인으로 승격 |

**학습 데이터의 저장 위치와 공유 플로**:

| 스코프 | 저장 위치 | 방법 |
|---------|--------|------|
| 개인 | `~/.claude/homunculus/` | 자동. 자신의 Claude Code만 똑똑해진다 |
| 팀 | `.claude/skills/`에 commit | PR로 공유. 팀 리뷰를 거쳐 merge |

```
개인의 observations(자동 캡처)
  ↓ 패턴 검출(자동)
개인의 instincts(자동 축적)
  ↓ 신뢰도가 임계값을 넘으면 제안(자동)
사용자 승인(수동)
  ↓
.claude/skills/에 Skill 파일로 내보내기(자동)
  ↓
/evolve 커맨드로 PR 작성(수동) → 팀 리뷰 → merge
```

- 모으는 것은 개인 로컬에서 자동
- 팀에 반영하는 것은 PR로 수동
- `/evolve`가 「개인 → 팀」의 가교 역할을 보조한다

### Hook 목록

**PreToolUse**(실행 전 체크):

| Hook ID | Matcher | 내용 |
|---------|---------|------|
| block-git-add-all | Bash (`git add -A`/`git add .`) | 전체 파일 추가를 방지 |
| warn-force-push | Bash (`git push --force`) | feature 브랜치에 대한 force push를 경고 |
| warn-destructive-git | Bash (`git reset --hard` 등) | 파괴적인 Git 조작을 경고 |
| block-main-commit | Bash (`git commit` on main) | main에 대한 직접 커밋을 방지 |

**PostToolUse**(실행 후 자동 처리):

| Hook ID | Matcher | 내용 |
|---------|---------|------|
| auto-format | Edit/Write (`src/**`) | 코드 변경 후 자동으로 `npm run format` |

**Stop**(응답 완료 시):

| Hook ID | 내용 |
|---------|------|
| format-lint-check | format/lint/type-check 실행 누락 검출 |

**관찰**(Instinct용):

| Hook ID | Matcher | 내용 |
|---------|---------|------|
| observe | PreToolUse/PostToolUse (`*`) | 모든 조작을 캡처해 관찰 데이터에 기록 |

---

## 페이즈 3: Instinct(자동 학습) 도입

단계적으로 도입. 자세한 내용은 페이즈 0의 0-4를 참조.

---

## 페이즈 4: README(설계 사상)

소스 코드에서 변하지 않는 설계 사상을 mermaid 다이어그램 등으로 사람용으로 기술한다.

---

## 페이즈 5: CLAUDE.md의 「지도화」 리팩터링

모든 Skills·Agents·Hooks·README가 갖춰진 뒤에 CLAUDE.md를 지도로 재구성한다.

---

## 구현 체크리스트

### Agents — 부모 agent

- [ ] planner(요건 정리·구현 계획 작성)
  [참고 자료]
  - `docs/work/` 아래의 기존 구현 기록(80개 이상의 파일, 계획의 서식·입도 참고)
  - `../everything-claude-code/.kiro/agents/planner.json`

- [ ] architect(설계 판단·구성 결정)
  [참고 자료]
  - `.claude/skills/frontend/SKILL.md`(3계층 아키텍처, hooks 배치 규칙)
  - `.claude/skills/prisma/SKILL.md`(스키마 설계 패턴)
  - `../everything-claude-code/.kiro/agents/architect.json`

- [ ] release-strategist(릴리스 브랜치 설계)
  [참고 자료]
  - `.claude/skills/release-strategy/SKILL.md`
  - `git log`(과거의 브랜치 전략·PR 분할 패턴 이력)
  - `../everything-claude-code/.kiro/agents/chief-of-staff.json`

- [ ] requirement-validator(요건 대비 누락 체크)
  [참고 자료]
  - `.claude/skills/qa-review/SKILL.md`(QA 관점 참고)
  - CLAUDE.md 「구현에서 지적받은 중요 포인트」 섹션

- [x] bug-analyst(버그의 정보 정리·사실 정리·원인 분석)
  [구현] `.claude/agents/bug-analyst.md`(Phase 1/2/3의 3모드로 동작. incident-parser / log-collector / code-researcher / log-planter를 구분해 사용한다)
  [참고 자료]
  - `.claude/skills/interview-bug-investigation/SKILL.md`
  - `.claude/skills/interview-bug-investigation/references/investigation-guide.md`
  - `docs/work/bug/` 아래의 기존 버그 조사 기록(19개 이상의 파일)
  - `../everything-claude-code/.kiro/agents/build-error-resolver.json`

- [x] task-manager(구현 태스크 배분 + 셀프 리뷰)
  [구현] `.claude/agents/task-manager.md`(test-implementer → fix-implementer → 테스트 재실행 → `/review` 절차를 답습한 셀프 리뷰 → 지적 대응 루프. approve 상당에 도달하면 호출원에게 「/pr로 진행해도 된다」고 보고)
  [참고 자료]
  - `.claude/commands/review.md`(셀프 리뷰 절차의 본체)
  - `../everything-claude-code/.kiro/agents/loop-operator.json`
  - `../everything-claude-code/.kiro/agents/chief-of-staff.json`

- [~] ~~code-reviewer(차분의 셀프 리뷰)~~ → **미채택**
  task-manager 안에 `/review` 절차를 답습한 셀프 리뷰를 내포하는 방침으로 변경(commit `43a4e49a4`).
  최종 품질 게이트(type-check / lint / format:check)는 `/pr` 커맨드 쪽의 책임.

- [ ] doc-gardener(문서 최신성·정합성 체크)
  [참고 자료]
  - `../everything-claude-code/.kiro/agents/doc-updater.json`

### Agents — 자식 agent

- [x] incident-parser(비정형 인시던트 보고 → 구조화된 조사 파일로 변환)
  [구현] `.claude/agents/incident-parser.md`(Phase 1 정보 정리 담당. `docs/work/bug/YYYYMMDD-문제개요.md`를 신규 작성한다)
  [참고 자료]
  - `docs/work/bug/` 아래의 기존 조사 파일(헤더·문의 원문·전제 정리의 포맷)

- [x] code-researcher(해당 코드 탐색·영향 범위 파악)
  [구현] `.claude/agents/code-researcher.md`(app1-frontend / app1-ai-backend / app1의 3개 리포지토리 횡단 대응)
  [참고 자료]
  - `.claude/project-knowledge.md`(아키텍처 패턴)
  - CLAUDE.md 「Architecture Overview」 섹션
  - 각 리포지토리의 README / CLAUDE.md(1차 정보원)

- [~] ~~frontend-architect(컴포넌트 배치·Props 설계)~~ → **당분간 미채택**(architect로 집약)
- [~] ~~prisma-architect(스키마 설계·마이그레이션 설계)~~ → **당분간 미채택**(architect로 집약)
- [~] ~~test-architect(테스트 전략·테스트 구성 설계)~~ → **당분간 미채택**(architect로 집약)
  영역별 architect는 신규 구현 플로를 구현하는 단계에서 재평가한다.

- [x] log-collector(로그 수집·타임라인 구축)
  [구현] `.claude/agents/log-collector.md`(`log-collection` 스킬의 `fetch_logs.sh`를 사용해 원본 로그를 `.claude/logs/`에 저장)
  [관련 스킬] `.claude/skills/log-collection/SKILL.md`(환경 키·카테고리 분기·증상 매핑의 1차 소스)
  [참고 자료]
  - `.claude/skills/interview-bug-investigation/scripts/fetch_backend_logs.sh`
  - `.claude/skills/interview-bug-investigation/references/investigation-guide.md`
  - `../app2-gcp-infra/CLAUDE.md` / `../app1-gcp-infra/CLAUDE.md`(인프라 정의)

- [x] log-planter(추가 로그를 삽입하는 계획 수립)
  [구현] `.claude/agents/log-planter.md`(code-researcher와 협조해 각 로그 포인트의 코드상 위치를 특정하고 `§로그 추가 계획`을 조사 파일에 추가 기록. 구현 자체는 task-manager에 위임)
  [참고 자료]
  - `docs/work/bug/` 아래의 기존 조사 기록(로그 부족으로 재조사한 케이스 참고)

- [~] ~~frontend-implementer(프런트엔드 구현)~~ → **당분간 미채택**(fix-implementer가 frontend 규약도 참조한다)
- [~] ~~prisma-implementer(DB 변경 구현)~~ → **당분간 미채택**(fix-implementer가 prisma 규약도 참조한다)
  신규 구현 플로를 구현하는 단계에서 영역 분할의 필요성을 재평가한다.

- [x] test-implementer(테스트 작성·실패 확인)
  [구현] `.claude/agents/test-implementer.md`(frontend 스킬의 testing.md에 준거해 MECE 분해 + input/expected를 열거. 수정 전에 실패하는 것을 확인하기까지가 책무)
  [참고 자료]
  - `.claude/testing-strategies.md`
  - `.claude/skills/frontend/testing.md`
  - `../everything-claude-code/.kiro/agents/tdd-guide.json`

- [x] fix-implementer(수정 구현)
  [구현] `.claude/agents/fix-implementer.md`(수정 방침을 입력받아 최소 차분으로 프로덕션 코드를 수정. frontend / prisma / dbt 스킬의 규약을 따르는 영역 횡단. 수정 후에는 `npm run format`을 실행)
  [참고 자료]
  - 수정 대상 영역의 SKILL.md(fix-implementer는 SKILL.md에서 파생 파일을 따라가는 방식)
  - `.claude/skills/frontend/lessons-learned.md`(과거의 수정 패턴)

- [~] ~~test-exec(테스트 재실행·통과 확인)~~ → **미채택**
  task-manager에서 직접 `npm run test -- --run [범위]`를 실행하는 방침으로 변경(commit `be48c0c19`).
  최종 품질 게이트는 `/pr` 쪽의 책임.

### Hooks — 가드

- [ ] block-git-add-all(전체 파일 추가를 방지)
  [참고 자료]
  - `../everything-claude-code/scripts/hooks/pre-bash-commit-quality.js`
  - `../everything-claude-code/hooks/hooks.json`

- [ ] warn-force-push(feature 브랜치에 대한 force push를 경고)
  [참고 자료]
  - `../everything-claude-code/scripts/hooks/pre-bash-git-push-reminder.js`
  - `../everything-claude-code/.kiro/hooks/git-push-review.kiro.hook`

- [ ] warn-destructive-git(git reset --hard 등을 경고)
  [참고 자료]
  - `../everything-claude-code/.kiro/hooks/git-push-review.kiro.hook`

- [ ] block-main-commit(main에 대한 직접 커밋을 방지)
  [참고 자료]
  - `../everything-claude-code/scripts/hooks/pre-bash-commit-quality.js`

### Hooks — 자동 실행

- [ ] auto-format(코드 변경 후 자동 format)
  [참고 자료]
  - `../everything-claude-code/scripts/hooks/post-edit-format.js`
  - `../everything-claude-code/.kiro/hooks/auto-format.kiro.hook`

- [ ] format-lint-check(응답 완료 시 실행 누락 검출)
  [참고 자료]
  - `../everything-claude-code/scripts/hooks/stop-format-typecheck.js`
  - `../everything-claude-code/.kiro/hooks/quality-gate.kiro.hook`

### Hooks — 관찰

- [ ] observe(모든 조작을 캡처해 관찰 데이터에 기록)
  [참고 자료]
  - `../everything-claude-code/skills/continuous-learning-v2/hooks/observe.sh`
  - `../everything-claude-code/scripts/hooks/session-activity-tracker.js`
  - `../everything-claude-code/scripts/hooks/evaluate-session.js`

---

## 설계 원칙(하니스 엔지니어링에서)

1. **「깊이 우선」으로 시작한다** — 전부를 한 번에 만들지 않고, planner 1개를 완벽하게 만든 뒤 다음으로
2. **기존 스킬과의 통합** — sub-agent는 신규가 아니라 기존 스킬의 지식을 실행 가능하게 패키징한 것
3. **기계적 강제 > 문서로 주의 환기** — hooks로 자동 차단/경고하는 편이 확실
4. **컨텍스트 예산 의식** — CLAUDE.md 압축과 온디맨드 읽기로 품질 최대화
5. **단계적 검증** — 각 페이즈에서 효과를 확인한 뒤 다음 페이즈로

---

## 다음 액션 후보(2026-04-25 시점)

우선순위 순으로 정리:

1. **신규 구현 플로의 에이전트 구현**(planner / architect / release-strategist / requirement-validator)
   - 기동 커맨드 `/plan` 추가
   - 버그 조사 플로에서 구현 완료한 `task-manager` / `test-implementer` / `fix-implementer`를 그대로 유용
2. **페이즈 2 Hooks 도입**(block-git-add-all / auto-format부터 선행 구현)
   - 기존 가드레일의 빈틈을 메운다는 관점에서 효과가 큰 순서
3. **doc-gardener 구현**(정기 실행으로 `.claude/` 문서의 최신성을 담보)
4. **페이즈 5: CLAUDE.md의 지도화 리팩터링**
   - 페이즈 1~4가 갖춰진 뒤 착수
