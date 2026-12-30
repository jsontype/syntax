# FeedbackReport API 리아키텍처 계획

---

# 개요와 방침

## 배경

현재 FeedbackReport API는 요청 1건으로 모든 처리를 실행하므로 다음과 같은 문제가 있다:
- 타임아웃 위험
- 섹션 단위 병렬화 불가
- 부분 재실행 불가
- QualityMonitor, OverallEvaluation 기능을 추가하고 싶음

이미 동작 중인 기능에는 영향이 최대한 생기지 않는 형태로 준비를 진행하려 한다

## 목적

1. **DB 단위로 API 분리**: 각 테이블에 대응하는 API 설계
2. **병렬 실행 가능**: 독립된 평가를 동시에 실행 가능하게 함
3. **신기능 추가**: QualityMonitor(품질 모니터링), OverallEvaluation(종합 평가)

## 방침

| 방침 | 상세 |
|-----|------|
| **하위 호환성 유지** | 기존 `/api/v1/feedback-report/generate`는 유지 |
| **v2 API 추가** | 신규 엔드포인트는 `/api/v2/feedback-report/` 아래에 배치 |
| **단계적 이행** | v1 API의 내부 구현을 v2 서비스에 위임하는 형태로 이행 |
| **프런트엔드 변경 최소화** | 당분간 v1 API를 계속 사용하고, 필요에 따라 v2로 이행 |

---

# 0. 기존 데모 구현에서 배운 점

`feature/feedback-report-v2-api` 브랜치에 있던 데모 구현을 조사해 다음을 배웠다.
(이 데모 구현은 사용하지 않고, 이번 계획을 바탕으로 새로 구현한다)

- 병렬 호출 시 race condition 회피
- 멱등성 보장

## 유효한 패턴(채택)

```python
# get_or_create 패턴 - 병렬 호출 시 race condition 회피
def _get_or_create_feedback_report(self, db, user_id, session_id):
    existing = db.query(FeedbackReport).filter(
        FeedbackReport.session_id == session_id
    ).first()
    if existing:
        return str(existing.id)

    new_report = FeedbackReport(session_id=session_id, user_id=user_id)
    db.add(new_report)
    db.flush()
    return str(new_report.id)
```

```python
# insert_or_update 패턴 - 멱등성 보장
def _insert_or_update_session_evaluation(self, db, report_id, state, data):
    existing = db.query(SessionEvaluation).filter(
        SessionEvaluation.report_id == report_id,
        SessionEvaluation.state == state
    ).first()

    if existing:
        existing.evaluation_content = data["evaluationContent"]
        db.merge(existing)
        return str(existing.id)
    else:
        new_eval = SessionEvaluation(...)
        db.add(new_eval)
        db.flush()
        return str(new_eval.id)
```

---

# 1. 현황

## 현재 API

```
POST /feedback-report/generate  → 모든 처리를 요청 1건으로 실행
POST /feedback-report/update    → 모든 처리를 요청 1건으로 재실행
GET  /feedback-report/{id}      → 상태 조회
```

## 현재 문제

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                              현재 처리 흐름                                      │
├─────────────────────────────────────────────────────────────────────────────────┤
│                                                                                 │
│  POST /generate                                                                 │
│       │                                                                         │
│       ▼                                                                         │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │ _parallel_execution() 안에서 모두 실행                                   │   │
│  │                                                                          │   │
│  │   병렬:                         직렬(_create_example_answers 안):        │   │
│  │   ┌─────────────────┐           ┌─────────────────────────────────┐     │   │
│  │   │ ResponseRelevance│           │ Competency                      │     │   │
│  │   │ Concreteness     │           │      ↓                          │     │   │
│  │   │ Fit              │           │ Improvements                    │     │   │
│  │   │ BinaryQuestion   │           │      ↓                          │     │   │
│  │   └─────────────────┘           │ ExampleAnswers                  │     │   │
│  │                                  └─────────────────────────────────┘     │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│       │                                                                         │
│       ▼                                                                         │
│  전체 테이블에 일괄 저장                                                         │
│                                                                                 │
│  문제점:                                                                        │
│  ·요청 1건으로 전체 처리 → 타임아웃 위험                                         │
│  ·섹션 단위 병렬화 불가                                                          │
│  ·부분 재실행 불가                                                               │
│  ·QualityMonitor, OverallEvaluation이 없음                                      │
│                                                                                 │
└─────────────────────────────────────────────────────────────────────────────────┘
```

---

# 2. 최종 형태

## API 목록

| # | 메서드 | 경로 | 설명 | DB 저장 위치 | 병렬 |
|---|---------|------|------|----------|------|
| 1 | POST | `/api/v2/feedback-report/evaluate/dialogue` | 대화 평가 | dialogue_evaluations | ✓ |
| 2 | POST | `/api/v2/feedback-report/evaluate/section/{section}` | 섹션 평가 | session_evaluations, user_competencies | ✓ |
| 3 | POST | `/api/v2/feedback-report/monitor/quality` | 품질 모니터링 | quality_monitors | ✓ |
| 4 | POST | `/api/v2/feedback-report/evaluate/overall` | 종합 평가 | overall_evaluations | ✗ |
| 5 | POST | `/api/v1/feedback-report/generate` | 일괄 실행(기존 호환) | 전체 테이블 | ✗ |

---

## DB 구조와 API 대응

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                           DB 테이블 ↔ API 매핑                                   │
├─────────────────────────────────────────────────────────────────────────────────┤
│                                                                                 │
│  ┌─────────────────────┐                                                        │
│  │ feedback_reports    │ ←────── 첫 API 호출 시 get_or_create                  │
│  │ (부모 테이블)       │         session_id를 키로 자동 생성                    │
│  └─────────────────────┘                                                        │
│           │                                                                     │
│           │ 1:1                                                                 │
│           ▼                                                                     │
│  ┌─────────────────────┐         ┌────────────────────────────────────────┐    │
│  │ dialogue_evaluations│ ←────── │ POST /feedback-report/evaluate/dialogue│    │
│  │ (1레코드)           │         │ 대화 평가(단독으로 완결)                │    │
│  └─────────────────────┘         └────────────────────────────────────────┘    │
│  ════════════════════════════════════════════════════════════════════════════  │
│  ┌─────────────────────┐                                                        │
│  │ feedback_reports    │ ←────── 첫 API 호출 시 get_or_create                  │
│  │ (부모 테이블)       │         session_id를 키로 자동 생성                    │
│  └─────────────────────┘                                                        │
│                                                                                 │
│           │ 1:N                                                                 │
│           ▼                                                                     │
│  ┌─────────────────────┐         ┌────────────────────────────────────────┐    │
│  │ session_evaluations │ ←────── │ POST /feedback-report/evaluate/        │    │
│  │ (섹션 수만큼)        │         │      section/{section}                 │    │
│  └─────────────────────┘         │ 섹션 평가(병렬 호출 가능)               │    │
│           │                      └────────────────────────────────────────┘    │
│           │ 1:N                                                                 │
│           ▼                                                                     │
│  ┌─────────────────────┐                                                        │
│  │ user_competencies   │ ←────── (session_evaluations와 동시에 저장)           │
│  │ (역량 수만큼)        │                                                        │
│  └─────────────────────┘                                                        │
│                                                                                 │
│  ════════════════════════════════════════════════════════════════════════════  │
│                                                                                 │
│  ┌─────────────────────┐         ┌────────────────────────────────────────┐    │
│  │ quality_monitors    │ ←────── │ POST /feedback-report/monitor/quality  │    │
│  │ (별도 라인)         │         │ 품질 모니터링(독립 실행 가능)           │    │
│  └─────────────────────┘         └────────────────────────────────────────┘    │
│                                                                                 │
│  ════════════════════════════════════════════════════════════════════════════  │
│                                                                                 │
│  ┌─────────────────────┐         ┌────────────────────────────────────────┐    │
│  │ overall_evaluations │ ←────── │ POST /feedback-report/evaluate/overall │    │
│  │ (전체 완료 후)      │         │ 종합 평가(마지막에 실행)                │    │
│  └─────────────────────┘         └────────────────────────────────────────┘    │
│                                                                                 │
└─────────────────────────────────────────────────────────────────────────────────┘
```

---


## 병렬 실행 시퀀스 다이어그램

```mermaid
sequenceDiagram
    participant C as Client
    participant API as Backend API
    participant DB as Database (evaluations)
    participant FR as Database (feedback_reports)
    participant OE as Database (overall_evaluations)

    Note over C,OE: Step 1: 병렬 평가(Promise.all / asyncio.gather)

    par 대화 평가
        C->>+API: POST /evaluate/dialogue
        API->>FR: get_or_create(session_id)
        FR-->>API: report_id
        API->>DB: INSERT(dialogue_evaluations)
        API-->>-C: dialogueEvaluation
    and 섹션 평가(gakuchika)
        C->>+API: POST /evaluate/section/gakuchika
        API->>FR: get_or_create(session_id)
        FR-->>API: report_id
        API->>DB: INSERT (session_evaluations state=gakuchika)
        API->>DB: INSERT (competencies)
        API-->>-C: sessionEvaluation
    and 섹션 평가(self-pr)
        C->>+API: POST /evaluate/section/self-pr
        API->>FR: get_or_create(session_id)
        FR-->>API: report_id
        API->>DB: INSERT (session_evaluations state=self-pr)
        API->>DB: INSERT (competencies)
        API-->>-C: sessionEvaluation
    and 품질 모니터링
        C->>+API: POST /monitor/quality
        API->>FR: get_or_create(session_id)
        FR-->>API: report_id
        API->>DB: INSERT(quality_monitors)
        API-->>-C: qualityMonitor
    end

    Note over C,OE: Step 2: 모두 완료될 때까지 기다린 뒤 종합 평가

    C->>+API: POST /evaluate/overall
    API->>FR: get(session_id)
    FR-->>API: report_id
    API->>DB: SELECT(dialogue_evaluations)
    DB-->>API: dialogueEvaluation
    API->>DB: SELECT ALL
    DB-->>API: sessionEvaluations[]
    Note over API: LLM 분석 실행
    API->>OE: INSERT
    API-->>-C: overallEvaluation
```

## 병렬 실행 패턴(텍스트 버전)

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                          클라이언트 측 호출 패턴                                  │
├─────────────────────────────────────────────────────────────────────────────────┤
│                                                                                 │
│  Step 1: 병렬 평가(모두 동시에 호출 가능, session_id를 키로)                      │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │                                                                          │   │
│  │  ┌────────────────┐  ┌────────────────┐  ┌────────────────┐             │   │
│  │  │ /feedback-     │  │ /feedback-     │  │ /feedback-     │ ...        │   │
│  │  │ report/evaluate│  │ report/evaluate│  │ report/evaluate│             │   │
│  │  │ /dialogue      │  │ /section/      │  │ /section/      │             │   │
│  │  │                │  │ gakuchika      │  │ self-pr        │             │   │
│  │  └────────────────┘  └────────────────┘  └────────────────┘             │   │
│  │                                                                          │   │
│  │  ┌────────────────┐                                                      │   │
│  │  │ /feedback-     │                                                      │   │
│  │  │ report/monitor │                                                      │   │
│  │  │ /quality       │                                                      │   │
│  │  └────────────────┘                                                      │   │
│  │                                                                          │   │
│  │  ※ feedback_reports는 첫 호출 시 자동 생성 (get_or_create)               │   │
│  │                                                                          │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│              │                                                                  │
│              ▼ 전체 완료 대기 (Promise.all / asyncio.gather)                    │
│                                                                                 │
│  Step 2: 종합 평가(마지막에 실행)                                                │
│  ┌──────────────────────────────┐                                               │
│  │ POST /feedback-report/       │                                               │
│  │      evaluate/overall        │ → 종합 점수, 랭크, 채용 추천도                 │
│  └──────────────────────────────┘                                               │
│                                                                                 │
└─────────────────────────────────────────────────────────────────────────────────┘
```

---

# 3. 각 API 상세

## 디렉터리 구성

```
app1-ai-backend-2/
├── app/
│   ├── api/
│   │   ├── v1/
│   │   │   └── feedback_report.py        # 기존 API(유지)
│   │   │
│   │   └── v2/
│   │       └── feedback_report/
│   │           ├── __init__.py           # 라우터 통합
│   │           ├── dialogue.py           # POST /evaluate/dialogue
│   │           ├── section.py            # POST /evaluate/section/{section}
│   │           ├── quality.py            # POST /monitor/quality
│   │           └── overall.py            # POST /evaluate/overall
│   │
│   ├── services/
│   │   └── feedback_report/
│   │       ├── main.py                   # 기존 서비스(오케스트레이션)
│   │       ├── analyzer.py               # 기존 분석기
│   │       ├── dialogue_service.py       # 신규: DialogueEvaluationService
│   │       ├── section_service.py        # 신규: SectionEvaluationService
│   │       ├── quality_service.py        # 신규: QualityMonitorService
│   │       ├── overall_service.py        # 신규: OverallEvaluationService
│   │       └── analyzers/
│   │           ├── response_relevance_analyzer.py
│   │           ├── concreteness_analyzer.py
│   │           ├── competency_analyzer.py
│   │           ├── improvements_analyzer.py
│   │           ├── example_answers_analyzer.py
│   │           ├── fit_analyzer.py
│   │           ├── binary_question_analyzer.py
│   │           ├── quality_monitor_analyzer.py    # 신규
│   │           └── overall_evaluation_analyzer.py # 신규
│   │
│   └── models/
│       ├── feedback_report.py
│       ├── dialogue_evaluation.py
│       ├── session_evaluation.py
│       ├── user_competency.py
│       ├── overall_evaluation.py         # 신규
│       └── quality_monitor.py            # 신규
│
└── app/main.py                           # 라우터 등록

app1-frontend/
├── prisma/
│   ├── schema.prisma                     # QualityMonitor 추가
│   └── postgresql/
│       └── schema.prisma                 # QualityMonitor 추가
│
└── src/
    ├── hooks/
    │   └── use-feedback-report-api.ts    # 변경 없음(v1 계속 사용)
    │
    └── types/
        └── typescript-axios/
            └── api.ts                     # OpenAPI 재생성 시 갱신
```

---

## 3.1 POST /feedback-report/evaluate/dialogue

```yaml
설명: 대화 평가(ResponseRelevance 분석)

Input:
  session_id: string
  user_id: string
  transcript: object  # 전체 전사 데이터

Output:
  report_id: string
  dialogueEvaluation:
    evaluationOfDialogue: string

DB 조작:
  1. feedback_reports: get_or_create (session_id)
  2. INSERT INTO dialogue_evaluations (report_id, evaluation_of_dialogue)
```

---

## 3.2 POST /feedback-report/evaluate/section/{section}

```yaml
설명: 섹션별 평가(Concreteness, Competency, Improvements, ExampleAnswers, Fit, BinaryQuestion)

경로 파라미터:
  section: string  # gakuchika, self-pr, shigoto, etc.

Input:
  session_id: string
  user_id: string
  section_transcript: object  # 섹션 전사 데이터

Output:
  report_id: string
  sessionEvaluation:
    state: string
    evaluationContent: object
  userCompetencies:
    - competency: string
      competencyEpisode: string

DB 조작:
  1. feedback_reports: get_or_create (session_id)
  2. INSERT INTO session_evaluations (report_id, state, evaluation_content)
  3. INSERT INTO user_competencies (user_id, session_evaluation_id, competency, competency_episode)

내부 처리:
  1. Concreteness 분석(병렬 가능)
  2. Competency 분석(병렬 가능)
  3. Fit 분석(병렬 가능, 해당 섹션만)
  4. BinaryQuestion 분석(병렬 가능, 해당 섹션만)
  ↓ Competency 완료 후
  5. Improvements 분석
  ↓ Improvements 완료 후
  6. ExampleAnswers 분석
```

---

## 3.3 POST /feedback-report/monitor/quality

```yaml
설명: 품질 모니터링(규칙 기반, 고속)

Input:
  session_id: string
  user_id: string
  transcript: object

Output:
  report_id: string
  qualityMonitor:
    quality_score: number
    issues:
      - type: string        # interrupted_response, repetition, incomplete_response
        severity: string    # critical, warning, info
        description: string
        location: object
    has_critical_issues: boolean
    summary: string

DB 조작:
  1. feedback_reports: get_or_create (session_id)
  2. INSERT INTO quality_monitors (report_id, quality_content)

검출 규칙:
  - 「...。」 패턴(응답 끊김)
  - 문장 중복(반복 감지)
  - 문장 불완전성(중간에 끊김)
```

---

## 3.4 POST /feedback-report/evaluate/overall

```yaml
설명: 종합 평가(모든 결과를 통합)

Input:
  session_id: string
  user_id: string

Output:
  report_id: string
  overallEvaluation:
    total_score: number       # 0-100
    rank: string              # S, A, B, C, D, E
    hiring_recommendation:
      level: string           # highly_recommended, recommended, neutral, not_recommended
      comment: string
    summary_comment: string
    strengths: string[]
    areas_for_improvement: string[]
    competency_summary: object
    section_scores: object

DB 조작:
  1. feedback_reports에서 report_id 조회
  2. dialogue_evaluations, session_evaluations, quality_monitors에서 데이터 조회
  3. INSERT INTO overall_evaluations (report_id, evaluation_content)

전제 조건:
  - dialogue_evaluations가 존재
  - 모든 session_evaluations가 존재
  - quality_monitors가 존재(선택)
```

---

## 3.5 POST /feedback-report/generate(기존 호환)

```yaml
설명: 일괄 실행(기존 클라이언트 호환)

Input:
  session_id: string
  user_id: string

Output:
  report_id: string
  status: "completed"

내부 처리:
  1. 병렬 호출(v2 서비스를 내부 호출):
     - /api/v2/feedback-report/evaluate/dialogue
     - /api/v2/feedback-report/evaluate/section/{section} × N
     - /api/v2/feedback-report/monitor/quality
  2. 전체 완료 후:
     - /api/v2/feedback-report/evaluate/overall
```

---


# 4. 수정 대상 파일

## app1-ai-backend-2

| 파일 | 변경 내용 | Step |
|---------|---------|------|
| `app/models/quality_monitor.py` | 신규 작성 | 1 |
| `app/models/__init__.py` | export 추가 | 1 |
| `app/api/v2/feedback_report/__init__.py` | 신규 작성(라우터 통합) | 2-A/B/C |
| `app/api/v2/feedback_report/dialogue.py` | 신규 작성(POST /evaluate/dialogue) | 2-C |
| `app/api/v2/feedback_report/section.py` | 신규 작성(POST /evaluate/section/{section}) | 2-C |
| `app/api/v2/feedback_report/quality.py` | 신규 작성(POST /monitor/quality) | 2-A |
| `app/api/v2/feedback_report/overall.py` | 신규 작성(POST /evaluate/overall) | 2-B |
| `app/api/v1/feedback_report.py` | 내부 구현을 v2 서비스에 위임 | 3 |
| `app/services/feedback_report/dialogue_service.py` | 신규 작성 | 2-C |
| `app/services/feedback_report/section_service.py` | 신규 작성 | 2-C |
| `app/services/feedback_report/quality_service.py` | 신규 작성 | 2-A |
| `app/services/feedback_report/overall_service.py` | 신규 작성 | 2-B |
| `app/services/feedback_report/main.py` | 오케스트레이션 추가 | 3 |
| `app/main.py` | v2 라우터 등록 | 2-A/B/C |

## app1-frontend (Prisma)

| 파일 | 변경 내용 | Step |
|---------|---------|------|
| `prisma/schema.prisma` | QualityMonitor 추가 | 1 |
| `prisma/postgresql/schema.prisma` | QualityMonitor 추가 | 1 |

---

# 5. JSON 스키마

## OverallEvaluation

```json
{
  "total_score": 75,
  "rank": "B",
  "hiring_recommendation": {
    "level": "recommended",
    "comment": "기본적인 커뮤니케이션 능력과 주체성을 갖추고 있으며..."
  },
  "summary_comment": "면접을 통해 지원자의 주체성과 협조성을 확인할 수 있었습니다...",
  "strengths": ["강점1", "강점2", "강점3"],
  "areas_for_improvement": ["개선점1", "개선점2"],
  "competency_summary": {
    "proactive_action": 4,
    "cooperation": 3
  },
  "section_scores": {
    "gakuchika": 80,
    "jikopr": 70
  }
}
```

**랭크 기준**: S(90-100), A(80-89), B(70-79), C(60-69), D(50-59), E(0-49)

## QualityMonitor

```json
{
  "quality_score": 85,
  "issues": [
    {
      "type": "interrupted_response",
      "severity": "warning",
      "description": "답변이 끊긴 부분이 있습니다",
      "location": { "turn_index": 3, "text_snippet": "...。" }
    }
  ],
  "has_critical_issues": false,
  "summary": "경미한 품질 문제가 검출되었지만 평가에 큰 영향은 없습니다"
}
```

---

# 6. 이행 절차

```
┌──────────────────────────────────────────────────────────────────────────────────┐
│                                  이행 단계(병렬)                                   │
├──────────────────────────────────────────────────────────────────────────────────┤
│                                                                                  │
│  Step 1: DB 테이블 추가(공통 기반)                                                 │
│  ┌──────────────────────────────────────────────────────────────────────────┐    │
│  │ ·quality_monitors 테이블 생성                                             │    │
│  │ ·overall_evaluations 테이블 생성(완료)                                     │    │
│  └──────────────────────────────────────────────────────────────────────────┘    │
│                     │                                                            │
│                     ├───────────────────────┬───────────────────────┬───────────┤
│                     │                       │                       │           │
│                     ▼                       ▼                       ▼           │
│  Track A: QualityMonitor        Track B: Overall             Track C: Section 분할 │
│  ┌──────────────────────────┐  ┌──────────────────────────┐  ┌──────────────────────────┐
│  │ Step 2-A: API 구현        │  │ Step 2-B: API 구현        │  │ Step 2-C: API 구현        │
│  │ ·POST /monitor/quality    │  │ ·POST /evaluate/overall   │  │ ·POST /evaluate/section/{sec}  │
│  └──────────────────────────┘  └──────────────────────────┘  └──────────────────────────┘
│                     │                       │                       │
│                     ▼                       ▼                       ▼
│  Step 3-A: 운영 반영＆뒤에서 분석   Step 3-B: 운영 반영＆사후 분석   Step 3-C: 운영 반영(아직 전환 안 함) │
│  ┌──────────────────────────┐  ┌──────────────────────────┐  ┌──────────────────────────┐
│  │ ·DB 저장만으로 OK          │  │ ·결과가 있으면 표시 가능   │  │ ·기존 v1은 유지            │
│  │ ·알림 연동으로 완결        │  │ ·트리거 자동 분석도 가능   │  │ ·v2 호출 가능 상태만 먼저    │
│  └──────────────────────────┘  └──────────────────────────┘  └──────────────────────────┘
│                                                                                  │
│                                                ┌─────────────────────────────────┘
│                                                ▼
│  Step 4-C: 클라이언트를 “다중 호출”로 이행(QA/인프라 필요)                         │
│  ┌──────────────────────────────────────────────────────────────────────────┐    │
│  │ ·전체 일괄 → section별 + dialogue + quality 병렬 호출                        │    │
│  │ ·피처 플래그로 단계적 전환                                                   │    │
│  │ ·타임아웃/동시 실행/재시도/모니터링/레이트 제어                              │    │
│  └──────────────────────────────────────────────────────────────────────────┘    │
│                                                │
│                                                ▼
│  Step 5: 실시간화(선택: UX 개선)                                                     │
│  ┌──────────────────────────────────────────────────────────────────────────┐    │
│  │ ·섹션 종료 시점에 순차(또는 병렬) 실행 등                                     │    │
│  └──────────────────────────────────────────────────────────────────────────┘    │
│                                                                                  │
└──────────────────────────────────────────────────────────────────────────────────┘
```

---

# 7. 단계별 체크리스트

## Step 1: DB 테이블 추가(공통)

- [ ] quality_monitors 테이블 추가(Prisma + migration)
- [ ] quality_monitors의 index / 제약 추가(필요 최소한)
- [ ] dev/stg/prod 적용 절차 확정(롤백 방침 포함)

## Track A: QualityMonitor(선행 릴리스 OK / 표시하지 않음)

### Step 2-A: v2 API 구현

- [ ] app/models/quality_monitor.py 신규 작성
- [ ] app/api/v2/feedback_report/quality.py 추가(POST)
- [ ] app/services/feedback_report/quality_service.py 추가
- [ ] 규칙 검출(끊김/중복/불완전) 로직 구현

### Step 3-A: 운영 반영 & 운용

- [ ] 운영에서 분석을 돌려 DB에 저장(표시 없음)
- [ ] 크리티컬 감지 시 알림(Slack 등) 구현
- [ ] 모니터링(실패율/실행 시간/감지 건수) 추가

## Track B: Overall(선행 릴리스 OK / 있으면 표시)
### Step 2-B: v2 API 구현
- [ ] app/api/v2/feedback_report/overall.py 추가(POST)
- [ ] app/services/feedback_report/overall_service.py 추가
- [ ] 기존 데이터(dialogue/sections/quality)를 집약해 저장

### Step 3-B: 프런트 대응(안전한 단계적 이행)
- [ ] 「overall이 있으면 표시, 없으면 아무것도 하지 않음」 표시 로직
- [ ] 트리거 동선(버튼 or 자동 전환)에서 POST overall을 실행할 수 있게 함
- [ ] 분석 실패 시 UX(재실행/에러 표시/무시) 결정

## Track C: Section 분할(본류 / 단계적 이행 필요)

### Step 2-C: v2 API 구현(먼저 만들어 운영 반영 OK)

- [ ] app/api/v2/feedback_report/section.py 추가(POST)
- [ ] app/services/feedback_report/section_service.py 추가
- [ ] state별 upsert / 멱등성(같은 section을 몇 번 호출해도 깨지지 않음)
- [ ] 의존 순서(competency→improvements→example_answers)를 내부에서 보장

### Step 3-C: 운영 반영(전환은 하지 않음)

- [ ] 운영에 배포(기존 v1 플로는 유지)
- [ ] v2 단독 가동 확인(로그/실패율/처리 시간)

### Step 4-C: 프런트를 다중 호출로 전환(QA/인프라 필요)

- [ ] 프런트 구현: dialogue + section×N + quality를 병렬 호출
- [ ] QA 관점 정리(부분 실패/재시도/이중 실행/타임아웃)
- [ ] 인프라 조정(동시 실행 수·API GW/Cloud Run 설정·레이트 제어)
- [ ] 피처 플래그로 단계적 릴리스

### Step 5: 실시간화(선택)

- [ ] 실행 타이밍 설계(섹션 종료 시 등)
