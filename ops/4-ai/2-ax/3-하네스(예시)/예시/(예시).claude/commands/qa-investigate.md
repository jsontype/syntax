---
allowed-tools: Task
description: QA 를 시작점으로 하는 버그 조사 플로우를 기동한다(QA 시트 정리 → 사실 정리 → 원인 특정 → 논의·설계 → 수정 → PR)
---

# /qa-investigate - QA 를 시작점으로 하는 버그 조사 플로우

QA 검증에서 드러난 버그 보고의 조사·수정·PR 작성까지를 서브에이전트 연계로 진행한다.

이 커맨드는 **라이프사이클만 규정**하며 각 단계의 실제 작업은 에이전트에 위임한다. 상세 절차·로그 취득·TDD 원칙·확정 사실/추측의 분리 등은 에이전트 쪽 정의를 참조할 것.

## 입력

`/qa-investigate` 의 인수로 다음을 가능한 한 넘긴다(복수 가능):

- QA 시트의 해당 행(반영 대상 브랜치 / 항목 / QA 확인 관점(환경·관점·URL)/ PR)
- 기대값과 실제 동작의 대비
- 재현 절차·발생 시각·대상 기기·대상 기업
- 재현 영상·스크린샷(파일 경로·URL)
- 관련 GitHub Issue / Slack URL(QA 팀 내의 대화)

입력이 부족하면 `qa-bug-parser` 가 질문을 돌려주고 중단한다. 그 경우는 추가 정보를 갖춘 뒤 다시 실행한다.

문구 변경만으로 고쳐지는 보고는 이 플로우의 대상이 아니다. bug 를 만들지 않고 그대로 수정한다.

---

## 라이프사이클

```
[user input] QA 버그 보고(QA 시트 행·기대값/실제 동작·재현 영상 등)
    ↓
[Agent] bug-analyst（caller: /qa-investigate, mode: phase1）
    └ [Agent] qa-bug-parser（caller: bug-analyst via /qa-investigate）
        - `docs/work/_template/bug.md` 를 복사해 `docs/work/bug/YYYY/YYYYMMDD-slug.md` 를 생성
    → 정보가 부족하면 호출 측에 질문을 돌려주고 중단
    ↓
[Agent] bug-analyst（caller: /qa-investigate, mode: phase2）
    └ [Agent] qa-log-collector（caller: bug-analyst via /qa-investigate）
      ※ 대상 프로젝트는 `app2-development` 고정. 조사 파일의 `환경` 이 `development` 가 아니면 중단
    ↓
★ 사용자 리뷰①: 사실 확인
    → 인식 차이 있음: bug-analyst 에게 되돌림
    ↓
[Agent] bug-analyst（caller: /qa-investigate, mode: phase3）
    └ [Agent] code-researcher（caller: bug-analyst via /qa-investigate）
    ↓
★ 사용자 리뷰②: 원인과 수정 필요 여부 확인(bug 의 §원인 / §수정 필요 여부)
    → 로그 부족으로 원인 특정 불가: 추가 검증·추가 로그 의뢰(QA 담당자에게 피드백) → Phase 2(사실 정리)로 돌아감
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

## /query-investigate 와의 차이

| 관점 | /query-investigate(문의 시작점) | /qa-investigate(QA 시작점) |
|------|-----------------------------------|--------------------------|
| 입력 구조 | 비구조(Slack·PagerDuty·문의 본문) | 구조화(QA 시트 행·기대값/실제 동작) |
| Phase 1 파서 | `incident-parser` | `qa-bug-parser` |
| Phase 2 로그 수집 | `log-collector`(환경 가변) | `qa-log-collector`(`app2-development` 고정·운영 가드 있음) |
| 기본 환경 | production | development(QA 환경) |
| 로그 부족 시 | `log-planter` 로 운영에 추가 로그를 심고 재현 대기 | QA 에서 재검증·추가 로그 의뢰(QA 팀) |
| 성공/실패 차이 | 사용자·단말·네트워크 차이 | 단말·기업 설정·쿼리 파라미터 차이(QA 커버리지) |
| 관련 PR | 불명인 경우가 많다(운영에서 발각) | QA 시트에 반드시 연결된다 |

QA 시작점은 **대상 PR 이 명시되어 있다**는 것이 가장 큰 특징이다. 원인 분석은 해당 PR 의 차이 조사부터 들어갈 수 있는 경우가 많다(※ 다만 먼저 확정 사실을 확보한 뒤 코드를 보는 순서는 엄수).

## 실행 규칙

1. 각 단계는 해당 에이전트를 Task tool 로 기동한다
2. bug-analyst 를 기동할 때는 **`caller` / `mode` 를 반드시 명시**한다. prompt 첫머리에 다음 헤더를 넣을 것:

   ```
   caller: /qa-investigate
   mode: phase1  (또는 phase2 / phase3)
   ```

   - `caller` = 이 단계를 호출한 커맨드(`/qa-investigate` / `/query-investigate` / `/error-investigate` 등). bug-analyst 는 이 값을 바탕으로 Phase 1 의 위임 대상 파서(`/qa-investigate` → `qa-bug-parser`)와 Phase 2 의 위임 대상 로그 수집 에이전트(`/qa-investigate` → `qa-log-collector`)를 결정한다. 상황 맥락 파악·리뷰 포인트/되돌림 대상 특정에도 사용한다
   - `mode` = 어느 단계로 기동되었는가
3. bug-analyst 에서 qa-bug-parser / qa-log-collector / code-researcher 를 기동할 때도 prompt 에 **`caller: bug-analyst (via /qa-investigate)`** 처럼 「상위의 누구를 거쳐 호출되었는지」를 명시한다
4. ★표시 사용자 리뷰는 **생략하지 않는다**. 승인을 얻은 뒤 다음 단계로 진행한다
5. 에이전트가 `.claude/agents/` 에 아직 없는 경우는 메인 Claude Code 가 같은 역할을 대행한다(역할 정의는 이 파일이 아니라 각 에이전트의 md 를 참조)
6. 조사 기록은 `docs/work/bug/YYYY/YYYYMMDD-slug.md` 에 모은다. `docs/work/_template/bug.md` 를 복사해 채운다(`/query-investigate` 와 같은 위치·같은 형식). slug 는 증상. 규칙은 `docs/work/README.md`
7. 수정이 필요한 경우는 bug 와 같은 slug 로 `docs/work/discussion/YYYY/` `docs/work/plan/YYYY/` 에 만든다. 수정 설계는 bug 에 적지 않는다
