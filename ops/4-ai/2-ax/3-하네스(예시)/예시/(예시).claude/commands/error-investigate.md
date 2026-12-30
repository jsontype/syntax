---
allowed-tools: Task
description: 에러 로그를 시작점으로 하는 운영 버그 조사 플로우를 기동한다(로그 집약 → 사실 정리 → 원인 특정 → 논의·설계 → 수정 → PR)
---

# /error-investigate - 에러 로그를 시작점으로 하는 운영 버그 조사 플로우

Sentry·에러 로그 대량 발생·모니터링 알림 등 **로그를 시작점**으로 드러난 운영 인시던트의 조사·수정·PR 작성까지를 서브에이전트 연계로 진행한다.

이 커맨드는 **라이프사이클만 규정**하며 각 단계의 실제 작업은 에이전트에 위임한다. 상세 절차·로그 취득·TDD 원칙 등은 에이전트 쪽 정의를 참조할 것.

## 입력

`/error-investigate` 의 인수로 다음 중 하나를 넘긴다(복수 가능):

- Sentry Issue URL / Sentry 검색 조건
- 에러 로그 검색 쿼리(Cloud Logging / CloudWatch 등)
- 모니터링 알림 본문(PagerDuty·Datadog 등)
- 발생 시간대·에러 종류·예상 영향 범위

문구 변경만으로 고쳐지는 보고는 이 플로우의 대상이 아니다. bug 를 만들지 않고 그대로 수정한다.

---

## 라이프사이클

```
[user input] Sentry / 로그 검색 / 알림
    ↓
[Agent] bug-analyst
    (Phase 1: 로그 집약)
    └ 에러 로그 집약·분류(전용 에이전트가 아직 없어 메인 Claude Code 가 대행)
        - 에러 종류별 발생 건수·발생률
        - 영향 사용자 수·영향 기업·영향 세그먼트
        - 발생 시작 시각·피크 시각
        - 스택 트레이스의 공통점
        - `docs/work/_template/bug.md` 를 복사해 `docs/work/bug/YYYY/YYYYMMDD-slug.md` 를 생성
    → 집약에 필요한 정보(시간대 등)가 부족하면 호출 측에 질문을 돌려주고 중단
    (Phase 2: 사실 정리)
    └ [Agent] log-collector(대표 케이스의 상세 로그 수집·타임라인 구축)
        - Phase 1 의 집약에서 대표 케이스를 선정
        - 선정한 케이스의 상세 로그를 취득
    ↓
★ 사용자 리뷰①: 영향 범위와 사실 확인
    → 인식 차이 있음: bug-analyst 에게 되돌림
    ↓
    (Phase 3: 원인 분석)
    └ [Agent] code-researcher(원인 위치 특정)
    ↓
★ 사용자 리뷰②: 원인과 수정 필요 여부 확인(bug 의 §원인 / §수정 필요 여부)
    → 로그 부족으로 원인 특정 불가:
        [Agent] log-planter(추가할 로그를 bug 의 §미확정 사항 에 열거)
        → [Agent] task-manager(로그 심기 PR) → 재현 대기 → Phase 2(사실 정리)로 돌아감
    → 불필요 / 운영으로 해소 / 중복: bug 의 §수정 필요 여부 에 이유를 적고 종료
    → 수정이 필요: 다음으로
    ↓
discussion → plan(리뷰 자리에서 사람과 메인 Claude Code 가 만든다)
    - `_template/discussion.md` 를 복사하고 bug 의 §수정 필요 여부 에 든 논점 후보를 결정
    - `_template/plan.md` 를 복사하고 결정에 근거한 설계와 TODO 를 작성
    ↓
★ 사용자 리뷰③: plan 확인
    ↓
[Agent] task-manager(plan 의 §TODO 를 입력)
    └ [Agent] test-implementer(회귀 테스트 작성·실패 확인)
    └ [Agent] fix-implementer(수정 구현)
    └ task-manager 안에서 테스트 재실행·통과 확인(`pnpm test --run [범위]`)
    └ 셀프 리뷰(`/review` 절차 준용) → blocker / major 가 있으면 fix-implementer 에게 되돌림
    ↓
/pr(메인 Claude 에서 PR 작성)
    ↓
★ 사용자 리뷰④: PR 확인
```

## 실행 규칙

1. 각 단계는 해당 에이전트를 Task tool 로 기동한다
2. ★표시 사용자 리뷰는 **생략하지 않는다**. 승인을 얻은 뒤 다음 단계로 진행한다
3. 에이전트가 `.claude/agents/` 에 아직 없는 경우는 메인 Claude Code 가 같은 역할을 대행한다(역할 정의는 이 파일이 아니라 각 에이전트의 md 를 참조)
4. 조사 기록은 `docs/work/bug/YYYY/YYYYMMDD-slug.md` 에 모은다. `docs/work/_template/bug.md` 를 복사해 채운다. slug 는 증상. 규칙은 `docs/work/README.md`
5. 수정이 필요한 경우는 bug 와 같은 slug 로 `docs/work/discussion/YYYY/` `docs/work/plan/YYYY/` 에 만든다. 수정 설계는 bug 에 적지 않는다
6. Phase 1 의 로그 집약 결과는 **영향 범위를 특정할 수 있는 최소한**에서 멈춘다. 심층 분석은 Phase 2 에서 대표 케이스로 좁혀 수행한다
