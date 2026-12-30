---
allowed-tools: Read, Grep, Glob, Edit, Write
description: 대화 중의 피드백을 되돌아보고 재발 방지책을 각 스킬에 기록한다
---

# Levelup - 회고와 재발 방지책 기록

대화 중 사용자에게 받은 지적·수정·주의를 분석해 해당 스킬의 `lessons-learned.md` 에 재발 방지책으로 기록한다.

## 실행 절차

### 1. 회고 스킬 읽기

먼저 `.claude/skills/levelup/SKILL.md` 를 읽고 기록 가이드라인을 확인한다.

### 2. 대화 회고

현재 대화를 처음부터 거슬러 올라가 다음을 특정한다:

- 사용자의 **직접적인 지적**(「그건 아니다」「이렇게 해」)
- **수정 요구**(코드나 방침의 수정)
- **주의·경고**(「조심해」「~하지 마」)
- **암묵적 기각**(제안을 기각하고 다른 방법을 지시)
- **설계 판단의 배경**(왜 그 방법을 고르는가)

### 3. 교훈 분류

피드백을 도메인별로 분류한다:

| 도메인 | 기록 위치 |
|---------|--------|
| 프런트엔드 | `.claude/skills/frontend/lessons-learned.md` |
| DB·Prisma | `.claude/skills/prisma/lessons-learned.md` |
| dbt | `.claude/skills/dbt/lessons-learned.md` |
| 릴리스 전략 | `.claude/skills/release-strategy/lessons-learned.md` |
| 버그 조사 | `.claude/skills/interview-bug-investigation/lessons-learned.md` |
| QA | `.claude/skills/qa-review/lessons-learned.md` |
| 보안 | `.claude/skills/security-checklist/lessons-learned.md` |
| 횡단 | CLAUDE.md 의 「구현에서 주의받은 중요 포인트」 |

### 4. 기존 교훈 확인

기록 위치의 `lessons-learned.md` 를 읽고 중복이 없는지 확인한다.

### 5. 교훈 기록

다음 형식으로 `lessons-learned.md` 에 추가한다:

```markdown
### [간결한 제목]
- **날짜**: YYYY-MM-DD
- **상황**: 무엇을 하려 했는가
- **지적 내용**: 사용자에게 무엇을 지적받았는가
- **올바른 방법**: 어떻게 했어야 했는가
- **재발 방지책**: 앞으로 조심해야 할 규칙
```

### 6. 보고

기록한 내용을 사용자에게 보고한다:

```
## Levelup 완료

### 기록한 교훈
1. [도메인] 제목 — 기록 위치
2. ...

### 배운 것(요약)
- ...
```

## 주의 사항

- 중복되는 교훈은 추가하지 않는다
- 프로젝트 고유가 아닌 일반 지식은 기록하지 않는다
- 「더 주의한다」 같은 애매한 교훈은 피하고 구체적인 규칙으로 만든다
- lessons-learned.md 가 없으면 신규 생성한다
