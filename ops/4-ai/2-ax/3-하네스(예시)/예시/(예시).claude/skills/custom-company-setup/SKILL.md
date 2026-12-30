---
name: custom-company-setup
description: 커스텀 기업 설정의 구현 가이드라인. 신규 커스텀 기업 추가, 커스텀 면접 설정, 커스텀 greeting/closing, 커스텀 리포트 구현 시 자동으로 사용. 「커스텀 기업」「custom company」「기업 추가」「신규 기업 설정」「모집 추가」 등으로 발동. Backend YAML 설정, Frontend 설정, interview_sections.py, main.py 등록 등 횡단적인 구현에서 누락을 방지.
allowed-tools: Read, Grep, Glob, Edit, Bash(uuidgen), Bash(git:*, gh:*), Bash(pnpm format)
---

# Custom Company Setup Skill

이 Skill 은 app1-ai-backend 와 app1-frontend 의 커스텀 기업 설정에 관한 구현 가이드라인을 제공합니다.

## Quick Start

1. **신규인지 기존 확장인지 판단**(가장 중요)
2. 기존 확장이면 기존 구현을 조사
3. checklist.md 로 필요한 파일을 확인
4. patterns.md 로 설정 패턴을 확인(헷갈리면 기존 설정을 참고)
5. pr-strategy.md 로 PR 분할 전략을 결정
6. 단계적으로 구현·커밋
7. verification.md 에 따라 로컬/검증 환경에서 테스트

## 첫 번째 판단: 신규 생성 vs 기존 확장

```
작업 접수
    ↓
기존 기업의 설정이 있는가?
    │
    ├─ Yes → 기존 확장 플로우
    │        └── 기존 구현 조사부터 시작(곧바로 생성하지 않는다)
    │
    └─ No → 신규 생성 플로우
             └── checklist.md 에 따라 처음부터 구현
```

### 기존 확장 플로우의 조사 대상

```bash
# Backend
app/yaml/interviews/custom/config.{company}.yaml  # 메인 설정
app/yaml/feedback/{company}/                       # 피드백 설정
app/yaml/sections/greeting/config.{company}.yaml   # 커스텀 인사
app/yaml/sections/closing/config.{company}.yaml    # 커스텀 클로징

# Frontend
src/utils/company-custom-helper.ts                 # 기업 설정
prisma/seeds/{env}/data/companies.json, jobs.json  # Seed 설정
src/components/contents/custom-result/{company}/   # 커스텀 종료 화면
src/components/shared/section-custom-summary-report/{company}/  # 커스텀 리포트
```

## 커스텀 레벨 분류

| 레벨 | 내용 | Backend | Frontend |
|-------|------|---------|----------|
| **기본** | 면접 섹션 구성만 | config + feedback + summary | Seed + helper |
| **표준** | 기본 + greeting/closing | + sections + prompts + interview_sections.py | + 음성 파일 확인 |
| **풀** | 표준 + 종료 화면/리포트 | 위와 같음 | + custom-result + section-custom-summary-report |

## 구현 플로우

```
요건 정의 → 유형 판단(신규/기존)
    ↓
기존이면 조사 → checklist.md 확인
    ↓
PR 분할 계획 → pr-strategy.md 참조
    ↓
Backend 구현 → patterns.md 참조
    ↓
Frontend 구현 → Seed 설정값 확인
    ↓
interview_sections.py 갱신(커스텀 상태인 경우)
    ↓
main.py CUSTOM_COMPANIES 등록
    ↓
검증 → verification.md 참조
```

## 상세 가이드라인

- [checklist.md](checklist.md) - 전체 구현 체크리스트
- [patterns.md](patterns.md) - greeting/closing 설정 패턴
- [pr-strategy.md](pr-strategy.md) - PR 분할과 릴리스 전략
- [verification.md](verification.md) - 검증 방법
- [lessons-learned.md](lessons-learned.md) - 과거의 실패와 재발 방지책(구현 시 반드시 확인)
- [requirements-template.md](requirements-template.md) - 사업 측을 위한 요건 템플릿

## 주요 파일 경로

### Backend (app1-ai-backend)

| 파일 | 역할 |
|---------|------|
| `app/yaml/interviews/custom/config.{company}.yaml` | 메인 면접 설정 |
| `app/yaml/feedback/{company}/` | 피드백 설정(7개 파일) |
| `app/yaml/interview_summary/custom/{company}/` | 요약 설정(2개 파일) |
| `app/services/interview_summary/main.py` | CUSTOM_COMPANIES 등록 |
| `app/types/interview_sections.py` | START_STATUS_LIST/END_STATUS_LIST |
| `app/yaml/sections/greeting/config.{company}.yaml` | 커스텀 인사 설정 |
| `app/yaml/sections/closing/config.{company}.yaml` | 커스텀 클로징 설정 |

### Frontend (app1-frontend)

| 파일 | 역할 |
|---------|------|
| `src/utils/company-custom-helper.ts` | 기업별 설정 |
| `prisma/seeds/{env}/data/companies.json` | 기업 마스터 Seed |
| `prisma/seeds/{env}/data/jobs.json` | 모집 마스터 Seed |
| `public/audios/custom/{company}/` | 음성 파일 |
| `src/components/contents/custom-result/{company}/` | 커스텀 종료 화면 |
| `src/components/shared/section-custom-summary-report/{company}/` | 커스텀 리포트 |
| `src/components/shared/section-custom-summary-report/get-company-component.ts` | 리포트 컴포넌트 등록 |
