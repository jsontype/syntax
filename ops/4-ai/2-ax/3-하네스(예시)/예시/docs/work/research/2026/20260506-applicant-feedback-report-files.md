# 지원자용 피드백 리포트 관련 파일 목록

작성일: 2026-05-06
목적: company6(학생·케이스 면접 데모)을 시작점으로 한 **지원자용 피드백 리포트** 관련 조사·수정 때, 가장 먼저 살펴봐야 할 파일군을 정리한다. 세분화 수준은 디렉터리 단위까지로 하고, 상세는 각 파일을 참조.

---

## Frontend（`app1-frontend-2/`）

### 1. company6 커스텀 리포트 본체
- `src/components/contents/feedback-custom-report/company6/*`
- `src/components/contents/feedback-custom-report/get-company-component.ts`
- `src/components/contents/feedback-custom-report/hooks/*`

### 2. 라우팅(Next.js App Router)
- `src/app/feedback-report/**`
- `src/app/api/feedback/[sessionId]/**`

### 3. 기본 fallback(커스텀 미설정 기업의 도착지)
- `src/components/contents/feedback-report/*`

### 4. service1 템플릿(company6이 재사용)
- `src/components/contents/service1/feedback-report/*`
- `src/components/features/service1/feedback-report/*`
- `src/components/features/service1/feedback-report-title/*`
- `src/components/features/service1/transcript/*`
- `src/components/features/service1/competency-report/*`

### 5. 공통 UI / 기능
- `src/components/features/competency-report/*`
- `src/components/shared/segmented-control/*`
- `src/components/shared/message-bubble-with-feedback/*`
- `src/components/shared/v2/message-bubble/*`
- `src/components/shared/feedback-steps/*`
- `src/components/shared/competency-rating/*`
- `src/components/shared/competency-explanation/*`
- `src/components/shared/rating-scale/*`
- `src/components/shared/service1/loading/*`

### 6. Helper / 타입 / 설정
- `src/utils/company-custom-helper.ts`
- `src/utils/__tests__/company-custom-helper-report.test.ts`
- `src/configs/service1/*`
- `src/utils/service1/format.ts`
- `src/types/interview-history.ts`
- `src/types/interviewers.ts`

### 7. Seed / Schema
- `prisma/seeds/{development,production}/data/{companies,jobs}.json`
- `prisma/postgresql/schema.prisma`

### 8. 계획서 / 과거 정리
- `docs/work/plan/2026/20260430-company6-case-interview-planning.md`

---

## Backend（`../app1-ai-backend-2/`）

### 9. company6 피드백 YAML
- `app/yaml/feedback/company6/*`

### 10. company6 면접 YAML(평가 대상 섹션 정의)
- `app/yaml/interviews/custom/config.company6.yaml`
- `app/yaml/sections/case_followup_gap/*`
- `app/yaml/prompts/ja/status/case_followup_gap_*.company6.yaml`

### 11. 리포트 생성 서비스
- `app/services/feedback_report/**`
- `app/services/interview_summary/main.py`

### 12. 후처리기
- `app/utils/analyzed_data_postprocessor/**`

### 13. API 엔드포인트
- `app/api/v1/feedback_report.py`
- `app/main.py`

### 14. 모델
- `app/models/{feedback_report,session_evaluation,user_competency,dialogue_evaluation}.py`

### 15. 운용 문서
- `docs/operations/recover_feedback_report.*`

---

## 예상되는 수정 시작점(참고)

| 하고 싶은 일 | 주로 손대는 곳 |
|---|---|
| 리포트 화면의 레이아웃 변경 | §1, §4, §5 |
| 평가 축(competency)의 정의 변경 | §9(YAML만으로 완결) |
| 평가 대상 섹션명 변경 | §9 `config.yaml`의 `sections` + §10 |
| AI 평가 프롬프트 튜닝 | §9(feedback_*.yaml) |
| 신규 기업의 커스텀 리포트 추가 | §1 같은 패턴 + §6 `company-custom-helper.ts` + §2 라우팅은 기존 것 유용 |
| 데이터 생성 로직 수정 | §11, §12 |
| 리포트 복구(데이터 누락 시) | §15의 스크립트를 참조 |

---

## 화면 레이아웃(company6 지원자용 리포트)

```
┌────────────────────────────────────────────────────────────────┐
│  URL: /feedback-report/custom/company6/[sessionId]            │
├────────────────────────────────────────────────────────────────┤
│  bg-[#F5FBFF](service1과 같은 연한 블루 배경)                     │
│                                                                │
│  ┌───────────────────────────────────────────────────────┐    │
│  │ Service1FeedbackReportTitle                              │    │
│  │  「당신의 면접 진단 결과」(font-kosugi)               │    │
│  │  날짜 / 소요 시간 / 면접 유형 / 섹션 태그             │    │
│  └───────────────────────────────────────────────────────┘    │
│                                                                │
│  ┌────────────────────────────┐                                │
│  │ SegmentedControl(2 탭)     │                                │
│  │ [분석과 어드바이스] [평가 포함 전사]                   │    │
│  └────────────────────────────┘                                │
│                                                                │
│  ┌───────────────────────────────────────────────────────┐    │
│  │ 탭별 콘텐츠                                            │    │
│  │  ┌────────────────────────────────────────────────┐   │    │
│  │  │ A) "분석과 어드바이스" 탭                      │   │    │
│  │  │    Service1FeedbackReport                         │   │    │
│  │  │     └ tabs.map(tab =>                          │   │    │
│  │  │          <섹션 제목>                           │   │    │
│  │  │          Service1CompetencyReport                 │   │    │
│  │  │           ├ 평가 척도(rating-scale)            │   │    │
│  │  │           ├ 역량 평가                          │   │    │
│  │  │           │  (logical_thinking 등 6개 축)      │   │    │
│  │  │           └ 개선 어드바이스 / 답변 예          │   │    │
│  │  │       )                                        │   │    │
│  │  └────────────────────────────────────────────────┘   │    │
│  │  ┌────────────────────────────────────────────────┐   │    │
│  │  │ B) "평가 포함 전사" 탭                         │   │    │
│  │  │    Service1Transcript                             │   │    │
│  │  │     └ section별로 대화를 그룹핑하고            │   │    │
│  │  │        MessageBubbleV2로 말풍선 표시           │   │    │
│  │  │        (AI 면접관 ⇔ 지원자의 왕복)             │   │    │
│  │  └────────────────────────────────────────────────┘   │    │
│  └───────────────────────────────────────────────────────┘    │
└────────────────────────────────────────────────────────────────┘
※ 헤더 / 푸터 / 브레드크럼 / 등록 모달은 현재 없음
   (service1의 셸은 브랜드 표기가 포함되어 있어 채택하지 않음)
```

---

## 데이터 구조

### A. DB 테이블(PostgreSQL / AlloyDB)

```
feedback_reports               1 세션 = 1행
├ id (PK, BigInt)
├ session_id (UNIQUE)          ← interview_sessions.id와 연결
├ user_id
├ generated_at
└ deleted, deleted_at

session_evaluations            1 섹션 = 1행(여러 섹션이면 여러 행)
├ id (PK, BigInt)
├ report_id (FK → feedback_reports.id)
├ state                        ← 섹션명(예: "케이스 면접")
├ evaluation_content (JSON)    ← 상세는 §B
└ deleted

user_competencies              강점 관점 N행(company6은 num_selected_competency=2)
├ id (PK, BigInt)
├ user_id
├ competency                   ← "imagination" / "logical_thinking" 등의 키
├ competency_episode           ← 응시자 발언 인용
├ session_evaluation_id (FK)
└ deleted

dialogue_evaluations           1 리포트 = 1행
├ id (PK, BigInt)
├ report_id (UNIQUE)
├ evaluation_of_dialogue (JSON) ← 상세는 §C
└ deleted
```

### B. `session_evaluations.evaluation_content`의 JSON 구조

`src/types/report.ts`에 타입 정의. 「분석과 어드바이스」 탭의 주 데이터.

```ts
SessionEvaluation.evaluationContent = {
  ratingScales: [
    {
      title: string                    // 관점 그룹명
      ratingScales: [
        {
          id: string
          title: string                // 축 이름(예: "논리적 사고력")
          leftLabel, rightLabel: string
          value: number                // 0~4의 점수(A=4, B=3, C=2, D=0)
          evidence?: string            // 응시자 발언 인용
        }
      ]
    }
  ],

  concretenessRatings: [
    {
      title: string                    // "구체성" 등
      content: string                  // 설명문
      subValues: string[]              // YES/NO 등의 플래그
      isRating: boolean
      textSize?: 'small' | 'medium' | 'large'
    }
  ],

  competencyExplanations: [
    {
      title: string                    // 축 이름
      message: {
        introduction: string           // 해설문
        sample: { question, answer }   // 모범 답변 예
        advice: [
          { title: string, items: string[] }  // 개선 어드바이스 항목별 나열
        ]
      }
    }
  ],

  fitExplanations?: [                  // ※ company6은 미사용(선택)
    {
      title, introduction
      quotation: string[]              // 응시자 발언 인용
      reason: string[]                 // 평가 이유
    }
  ]
}
```

### C. `dialogue_evaluations.evaluation_of_dialogue`의 JSON 구조

「평가 포함 전사」 탭에서 사용한다. `Message[]` 형식(`src/types/interview-history.d.ts`).

```ts
Message = {
  id: number
  requestId?: string
  timestamp?: string
  section?: string                     // 내부 섹션명(예: "case_followup_gap")
  section_text?: string                // 표시명(예: "케이스 면접")
  status?, status_text?: string
  isVirtualHuman: boolean              // true=AI 면접관 / false=지원자
  interviewerId?: string               // 면접관 ID(imagePath 해석에 사용)
  userId?: string
  username: string
  message: string                      // 발화 본문
  evaluation_data?: {                  // AI 면접관 쪽 발화에는 붙지 않음 / 지원자 발화에 붙음
    evaluation_score: string
    feedback: string
  }
  imagePath?: string                   // 프런트에서 getInterviewer()로 나중에 부여됨
}
```

### D. API 응답(Frontend ⇔ Next.js Route Handler)

| 엔드포인트 | 응답 형태 |
|---|---|
| `GET /api/feedback/[sid]/report-status` | `{ isReady: boolean }` |
| `GET /api/feedback/[sid]/session-evaluation-states` | `{ states: string[] }` ← 탭 이름 목록 |
| `GET /api/feedback/[sid]/session-evaluation?state=X` | `{ sessionEvaluation: SessionEvaluation }` ← §B |
| `GET /api/feedback/[sid]/messages` | `Message[]` ← §C |

### E. 케이스 면접 6개 축(company6 전용 / `app/yaml/feedback/company6/config.yaml`)

| YAML 키(`competency`) | 표시명(`competency_jp_title`) |
|---|---|
| `logical_thinking` | 논리적 사고력 |
| `analysis_problem_solving` | 분석력·문제 해결력 |
| `imagination` | 상상력 |
| `creativity` | 창의성 |
| `decision_making` | 의사 결정력 |
| `structuring` | 구조화 능력 |

각 축에 **A / B / C / D**의 등급 판정 → 점수 **4 / 3 / 2 / 0**으로 매핑되어 `ratingScales[].value`에 들어간다.

---

## 제안 자료 발췌(지원자 평가 관련)

> 출처: `/Users/dev1/work/output/development/20260501_AI면접_제안자료.md`
> 해당 부분: 슬라이드 6 / 슬라이드 8

### 슬라이드 6: 2. 평가 설계

히어링한 내용을 바탕으로 평가를 수행합니다. 케이스 면접에서는 아래 항목을 평가할 수 있습니다.

| 평가 축(안) | 해당 질문 | 낮은 평가(D) | 중간 평가(C) | 중간 평가(B) | 높은 평가(A) |
| --- | --- | --- | --- | --- | --- |
| 논리적 사고력 | 정의를 묻기 / 추상화시키기 / 관계성을 묻기 | 말이 모호함, 요소 나열, 관계가 보이지 않음 | 주요 요소는 들 수 있으나 접근 방식이 거칠고 관계 정리가 약함 | 요소·범위·관계를 대체로 정리할 수 있고 조리 있게 설명할 수 있음 | 범위·원리·관계가 정리되어 전체를 하나의 그림으로 말할 수 있음 |
| 분석력·문제 해결력 | 근거를 묻기 / 다음 논리 전개를 묻기 / 전제를 바꾸기 | 감각적인 주장, 분석에 그침, 전제 변경에 약함 | 일단 근거는 있으나 빈약하고, 해결책으로의 연결이나 전제 변경에 대한 대응이 약함 | 근거를 바탕으로 타당한 해결책을 도출할 수 있음. 전제 변경에도 어느 정도 대응 가능 | 근거가 탄탄하고 다음 해결책까지 이어지며 재설계도 가능 |
| 상상력 | 구체화시키기 / 상상하게 하기 | 추상적, 이상론, 미래상이 흐릿함 | 방향성과 이미지는 제시하지만 실행 모습이 거칠고 구체성이 부족함 | 실행 방법과 주요 요소를 구체화할 수 있음 | 실행 방법·주요 요소·수익원·KPI·리스크까지 구체적 |
| 창의성 | 선택지를 묻기 | 안이 하나뿐이고 비교할 수 없음 | 여러 안은 낼 수 있으나 발상의 폭이 좁고 비교가 피상적 | 여러 안을 비교하며 제시하고 각각의 차이와 유효 조건을 설명할 수 있음 | 여러 안을 내고 적합·부적합까지 설명할 수 있음 |
| 의사 결정력 | 의사를 묻기 | 「전부 중요하다」며 회피하고 명확한 의사가 없음 | 일단 선호는 보이지만 판단 축이나 버리는 이유가 모호함 | 판단 축을 두고 추천안을 제시하며 주요 트레이드오프를 설명할 수 있음 | 추천안을 명확히 하고 무엇을 취하고 무엇을 버릴지 말할 수 있음 |

### 슬라이드 8: 2. 학생용 평가 리포트 샘플

#### 면접에서 보인 당신의 강점

미지의 주제에 대해서도 「먼저 무엇을 조사할지」「왜 그 순서인지」를 스스로 정리하고, 조리 있게 생각을 전개할 수 있는 논리적 사고의 기초가 느껴졌습니다. 특히 반론을 받았을 때 고집하지 않고 일단 받아들인 뒤, 자신의 생각을 다시 구성해 의사 결정할 수 있는 자세가 인상적이었습니다. 앞으로 실무 속에서 더욱 성장할 잠재력이 느껴집니다.

#### 특히 인상적이었던 포인트

- 「수요가 불충분하면 다른 정보를 조사해도 의미가 없어진다」라며 우선순위 판단을 인과관계로 언어화한 점에서, 사물을 구조적으로 파악하는 자세가 드러났습니다.
- 일조권 문제라는 새로운 정보가 더해졌을 때, 인근 주민·행정·매수자라는 여러 이해관계자의 관점에서 영향을 정리했습니다.
- 「너무 낙관적인 것 아니냐」는 반론에 대해, 일단 받아들인 뒤 「조건부 GO」라고 구체적인 조건을 제시하며 다시 의사를 밝힌 점에서 유연성과 결단력이 함께 보였습니다.

#### 당신의 발언(발췌)

> 「수요가 불충분하면 아무리 비용을 줄여도 팔리지 않으므로, 다른 정보를 조사해도 의미가 없어져 버리기 때문입니다」

> 「인근 주민과의 관계가 나빠지면 반대 운동으로 착공이 늦어집니다. 행정 쪽에서는 건축기준법의 사선 제한으로 설계에 제약이 생깁니다. 매수자에게는 일조가 가격에 직결됩니다」

> 「확실히 낙관적이었을지도 모릅니다. 다만 도보 5분이라는 입지는 큰 강점이므로, 일조 문제를 설계로 보완할 수 있다면 진행할 가치가 있다고 생각합니다. 조건부 GO입니다」

**리포트의 설계 사상:**

- 대화를 통해 보인 지원자의 강점을 긍정적인 톤으로 총괄. 다음 면접을 향한 동기 부여로 이어 간다.
- 지원자의 발언과 사고 과정에서 특히 빛난 순간을 3가지로 좁혀 구체적으로 기재. 학생이 자신의 강점을 스스로 인식할 수 있는 구성이다.
- 지원자 본인의 발언을 그대로 인용하여 「제대로 들어 주었다」는 체험 가치를 제공.

---

### G. 제안 자료 준거 리포트 실현 가능성 조사

> 출처: 같은 파일 §「제안 자료 발췌(지원자 평가 관련)」(슬라이드 6 / 슬라이드 8)
> 작성일: 2026-05-06

#### 예상하는 최종 구조

- **5개 축**(논리적 사고력 / 분석력·문제 해결력 / 상상력 / 창의성 / 의사 결정력 ※ **구조화 능력은 제외**)
- **각 축마다** 1세트:
  - ABCD 등급
  - 「면접에서 보인 당신의 강점」(해당 축에 대한 긍정적인 서술)
  - 「특히 인상적이었던 포인트」(해당 축에서의 구체적인 관찰)
  - 「당신의 발언(발췌)」(해당 축의 근거가 되는 인용)
- 합계 5개 축 × 4요소 = 20블록

#### Q1. 현재 데이터 구조로 실현 가능한가?

| 요건(축별 5세트) | 실현 가부 | 출처 / 부족한 점 |
|---|---|---|
| 5개 축의 ABCD 등급 | ✅ 거의 가능 | `ratingScales[].value`(0-4). 다만 현재는 6개 축을 출력하므로 `structuring`을 YAML에서 빼야 함 |
| 축별 「면접에서 보인 당신의 강점」 | ❌ 불가능 | `competencyExplanations[].message.introduction`은 **축별 5개 관점의 정형문**이며, 대화를 반영한 개별 서술이 아님 |
| 축별 「특히 인상적이었던 포인트」 | ❌ 불가능 | `competencyExplanations[].message.advice[]`는 **개선 어드바이스**(150자)이며, 「어디가 인상적이었는가」에 대한 긍정적인 관찰이 아님 |
| 축별 「당신의 발언(발췌)」 | ⚠️ 부분적으로 가능 | `ratingScales[].evidence`에 **축별 인용 1개**가 들어 있음(`competency_analyzer`의 `{competency}_evidence`에서 유래). 이를 그대로 유용 가능 |

**결론**:
- ABCD와 인용은 기존 출력의 유용으로 대응 가능
- 강점 / 인상적인 포인트는 현재 AI 출력이 없으므로 신규 prompt + analyzer가 필수

#### Q2. 무엇을 추가하면 실현할 수 있는가?

##### Backend（`app1-ai-backend-2/`）

**B-1. YAML에서 `structuring`(구조화 능력)을 삭제해 5개 축화**

`competency_analyzer`는 `config.competency_definition`의 키를 순회하므로, 삭제하기만 하면 자동으로 5개 축으로 좁혀진다.

| 파일 | 변경 내용 |
|---|---|
| `app/yaml/feedback/company6/config.yaml` | `competency_definition` / `competency_jp_title`에서 `structuring` / `구조화 능력`을 삭제 |
| `app/yaml/feedback/company6/competency_list.yaml` | `구조화 능력` 블록을 삭제 |
| `app/yaml/feedback/company6/feedback_competency.yaml` | 평가 축 정의 / 등급 판정 / 출력 스키마에서 `structuring`을 삭제 |

**B-2. 축별 강점 + 인상적인 포인트를 생성하는 신규 prompt + analyzer**

5개 축 각각에 대해 「강점」「인상적인 포인트」의 두 문장을 AI에게 작성시킨다. 인용은 기존 `evidence`를 재사용하므로 AI 생성은 불필요.

| 신규 파일 | 내용 |
|---|---|
| `app/yaml/feedback/company6/feedback_axis_strength.yaml` | 5개 축분의 `{axis}_strength` / `{axis}_highlight`를 LLM 호출 1회로 출력 |
| `app/services/feedback_report/analyzers/axis_strength_analyzer.py` | 위 prompt를 호출해 결과를 파싱 |

LLM 출력 스키마 안:

```json
{
  "interview_evaluation": {
    "logical_thinking_strength":  "(~200자, 해당 축에서의 강점을 총괄)",
    "logical_thinking_highlight": "(~120자, 해당 축에서 인상적이었던 관찰)",
    "analysis_problem_solving_strength":  "...",
    "analysis_problem_solving_highlight": "...",
    "imagination_strength":  "...",
    "imagination_highlight": "...",
    "creativity_strength":  "...",
    "creativity_highlight": "...",
    "decision_making_strength":  "...",
    "decision_making_highlight": "..."
  }
}
```

입력: 5개 축 점수 + 각 축의 evidence + 대화 로그(기존 `competency_analyzer`의 출력을 그대로 전달). `config.yaml`에 `axis_strength` 블록(version / prompt_path / temperature / analysis_segment: section)을 추가.

**B-3. 후처리기 확장**

기존 `competencyExplanations`를 Optional 필드로 확장한다(변경 영향을 국소화).

`app/utils/analyzed_data_postprocessor/types/output.py`:

```python
class CompetencyExplanation(BaseModel):
    title: str
    grade: Optional[str]              # 신규: A/B/C/D
    strength: Optional[str]           # 신규: 해당 축의 강점
    highlight: Optional[str]          # 신규: 인상적이었던 포인트
    quote: Optional[str]              # 신규: 발언 발췌(evidence를 그대로 사용)
    message: ExplanationMessage       # 기존(기존 브랜드는 계속 이것을 사용)
```

`app/utils/analyzed_data_postprocessor/main.py`의 `postprocess_session_evaluations`에서 company6인 경우 `axis_strength_analyzer`의 결과를 위 4개 키에 저장하는 분기를 추가. Optional이므로 **다른 브랜드는 영향 없음**.
`app/services/feedback_report/analyzer.py:format_results`에 `axis_strength_analyzer`의 호출 배선을 추가.

**B-4. DB 스키마 추가 없이 완결**

새 키는 `session_evaluations.evaluation_content` JSON 안에 들어갈 뿐이므로 Prisma 마이그레이션은 불필요.

##### Frontend（`app1-frontend-2/`）

**F-1. 타입 정의 추가**(`src/types/report.ts`):

```ts
export interface CompetencyExplanation {
  title: string;
  grade?: 'A' | 'B' | 'C' | 'D';
  strength?: string;
  highlight?: string;
  quote?: string;
  message: { ... };           // 기존
}
```

**F-2. company6 전용 리포트 본체 쇄신**

현재의 `feedback-custom-report-company6.tsx`는 `Service1FeedbackReport`를 직접 재사용하고 있지만, 5개 축 × 4요소의 카드 구조는 Service1과 전혀 다르므로, Service1 유용을 그만두고 company6 전용 구조로 전환한다.

**F-3. 신규 UI 컴포넌트**

`src/components/contents/feedback-custom-report/company6/components/` 아래에:

- `axis-card/` … 1개 축분의 카드. 제목 / ABCD 배지 / 강점 / 인상적인 포인트 / 발언의 5블록을 세로로 나열
- 부모 쪽에서 `competencyExplanations.map(axis => <AxisCard {...axis} />)`로 5장을 나열

**F-4. 기존 부품의 유용 후보**

| 유용 원본 | 용도 |
|---|---|
| `RatingScaleV2`(`src/components/shared/v2/rating-scale/`) | ABCD 배지 or 바 |
| `ReportSectionContainer`(`src/components/shared/report-section-container/`) | 카드의 틀 |
| `Service1FeedbackReportTitle` / `SegmentedControl` | 기존대로 화면 상단에서 재사용 |

#### Q3. 디자인을 제안 자료에 맞추면 어디에 수정이 필요한가?

```
┌────────────────────────────────────────────────────┐
│  Service1FeedbackReportTitle(기존 유용)             │
├────────────────────────────────────────────────────┤
│  SegmentedControl(2 탭, 현상 유지)                 │
├────────────────────────────────────────────────────┤
│  "분석과 어드바이스" 탭: 카드 5장을 세로 나열      │
│   ┌──────────────────────────────────────────────┐ │
│   │ 논리적 사고력                         [B]    │ │
│   │  └ 면접에서 보인 당신의 강점                 │ │
│   │  └ 특히 인상적이었던 포인트                  │ │
│   │  └ 당신의 발언(발췌) ＞「…」                 │ │
│   └──────────────────────────────────────────────┘ │
│   ┌──────────────────────────────────────────────┐ │
│   │ 분석력·문제 해결력                    [A]    │ │
│   │  ...위와 동일                                │ │
│   └──────────────────────────────────────────────┘ │
│   (상상력 / 창의성 / 의사 결정력도 동일, 총 5장)   │
├────────────────────────────────────────────────────┤
│  "평가 포함 전사" 탭(현상 유지)                    │
└────────────────────────────────────────────────────┘
```

##### 수정 대상 파일 목록

| 파일 | 변경 종류 | 내용 |
|---|---|---|
| `src/components/contents/feedback-custom-report/company6/feedback-custom-report-company6.tsx` | 수정 | `Service1FeedbackReport` 직접 이용을 그만두고, `AxisCard`를 5장 나열하는 구조로 |
| `src/components/contents/feedback-custom-report/company6/components/axis-card/*` | 신규 | 카드 본체(제목 / ABCD 배지 / 강점 / 인상적 / 발언의 5블록) |
| `src/types/report.ts` | 수정 | `CompetencyExplanation`에 `grade` / `strength` / `highlight` / `quote`를 추가(Optional) |

#### 구현 단계의 기준

| 단계 | 스코프 | 예상 공수 |
|---|---|---|
| Phase A | Backend YAML에서 `structuring` 삭제(5개 축화) | 0.5인일 |
| Phase B | Backend `axis_strength` analyzer + prompt 신규 추가 | 2~3인일(프롬프트 튜닝 포함) |
| Phase C | Backend 후처리기 확장 + 배선 | 0.5인일 |
| Phase D | Frontend 타입 추가 + AxisCard 신규 구현 + 연결 | 1~2인일 |
| Phase E | E2E 검증 + 문구·점수 임계값 튜닝 | 1인일 |

#### 검증 방법

- Backend 로컬: `recover_feedback_report.sh`로 재분석하고, `session_evaluations.evaluation_content.competencyExplanations[]`의 각 요소에 `grade` / `strength` / `highlight` / `quote`가 들어가는 것을 SQL로 확인
- Frontend 로컬: `/feedback-report/custom/company6/[sessionId]`를 표시해 5개 축 × 4요소의 카드가 나열될 것
- 기존 service1(`/v2/feedback-report/[sessionId]`)에 회귀가 없을 것(`CompetencyExplanation`의 새 키는 Optional이므로 기존 브랜드에서는 무시됨)

---

### F. 설정값의 주요 키(`feedback/company6/config.yaml`)

```yaml
model_name: gemini-2.5-flash-oidc
num_selected_competency: 2          # 강점으로 user_competencies에 저장하는 관점 수
sections:                           # postprocess_session_evaluations의 루프 대상
  - case_followup_gap               # ← 실제 면접 섹션과 일치시켜야 함
competency_definition: { ... }      # 각 키의 설명문(AI 프롬프트에서 사용)
competency_jp_title: { ... }        # 일본어 표시명의 매핑
response_relevance: { version, prompt_path, temperature, analysis_segment }
concreteness:        { ... }
competency:          { ... }
improvements:        { ... }
example_answers:     { ... }
```
