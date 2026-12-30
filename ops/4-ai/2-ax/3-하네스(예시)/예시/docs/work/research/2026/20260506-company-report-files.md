# 기업용 리포트 관련 파일 목록

작성일: 2026-05-06
목적: company6(학생·케이스 면접 데모)과 같은 소재로 **기업용(채용 담당자용) 리포트**를 정리한다. 지원자용(`20260506-applicant-feedback-report-files.md`)과 짝을 이루는 위치로, 조사·수정 때 가장 먼저 살펴봐야 할 파일군, 데이터 구조, 제안 자료의 해당 슬라이드를 모은다. 세분화 수준은 디렉터리 단위까지로 하고, 상세는 각 파일을 참조.

---

## Frontend（`app1-frontend-2/`）

### 1. 기업용 리포트 본체(기본 / 커스텀)
- `src/components/contents/company-report/*` ← 기본 도착지
- `src/components/contents/company-custom-report/*` ← 기업별 커스텀
- `src/components/contents/company-custom-report/get-company-component.ts` ← 기업 코드 → 컴포넌트의 동적 해석
- `src/components/contents/company-custom-report/hooks/*` ← `use-get-interview-user.hook.ts` / `use-get-tabs.hook.ts`

### 2. 라우팅(Next.js App Router / `(entry)` 세그먼트)
- `src/app/(entry)/company-report/[sessionId]/page.tsx` ← 기본
- `src/app/(entry)/company-report/custom/[company]/[sessionId]/page.tsx` ← 커스텀
- `src/app/(entry)/company-report/custom/[company]/[sessionId]/[tab]/page.tsx` ← PDF 출력용(recruiter / final / transcript)
- `src/app/(ats)/ats1/company-report/custom/[company]/[sessionId]/[tab]/*` ← Ats1 ATS 연동 경로
- `src/app/api/interview-report/[sessionId]/**` ← 면접 요약 API
- `src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/**` ← 제출 상태 관리 API
- `src/app/api/pdf-export/[company]/*` ← PDF 출력 API

### 3. 섹션 단위 리포트(탭 안의 본체)
- `src/components/features/company-section-report/*` ← 섹션 단위의 평가 블록
- `src/components/features/company-section-report/hooks/*`
  - `use-get-session-evaluation.hook.ts` ← 세션 평가(지원자용과 공통 API)
  - `use-get-interview-summary.hook.ts` ← 면접 요약(**기업용 고유**)

### 4. 공유 레이아웃 / 커스텀 레이아웃
- `src/components/shared/section-summary-report/*` ← 기본 섹션 표시(`SectionSummaryReport`)
- `src/components/shared/section-custom-summary-report/*` ← 기업별 교체
- `src/components/shared/section-custom-summary-report/get-company-component.ts` ← 섹션 단위의 동적 교체

### 5. 공통 UI / 기능
- `src/components/features/transcript/*` ← 전사 탭
- `src/components/features/competency-report/*` ← 평가 축 표시
- `src/components/features/competency-attract-report/*` ← attract 면접용 평가 표시
- `src/components/features/interview-video-player/*` ← 면접 영상 플레이어
- `src/components/shared/segmented-control/*` ← 탭 전환
- `src/components/shared/pdf-download-button/*` ← PDF 다운로드

### 6. Helper / 타입 / 설정
- `src/utils/company-custom-helper.ts`
- `src/types/report.ts` ← `RatingScale` / `SessionEvaluation` / `InterviewSummary` / `SectionSummaryReportProps` 등
- `src/types/interview-history.ts` ← `Message[]`(전사 타입)
- `src/types/interviewers.ts`

### 7. Seed / Schema
- `prisma/seeds/{development,production}/data/{companies,jobs}.json`
- `prisma/postgresql/schema.prisma`(`InterviewReport` / `InterviewSummary` / `SessionEvaluation`)

### 8. 계획서 / 과거 정리
- `docs/work/research/2026/20260506-applicant-feedback-report-files.md` ← 지원자용(짝)
- `docs/work/plan/2026/20260430-company6-case-interview-planning.md`

---

## Backend（`../app1-ai-backend-2/`）

### 9. 기업용 요약 생성
- `app/services/interview_summary/main.py`
- `app/yaml/interview_summary/custom/company6/config.yaml`
- `app/yaml/interview_summary/custom/company6/summary.yaml`
- `app/yaml/interview_summary/v3/*` ← 요약 생성의 베이스 버전

### 10. 평가 생성(지원자용과 공통)
- `app/services/feedback_report/**` ← `session_evaluations` 생성
- `app/utils/analyzed_data_postprocessor/**`
- `app/yaml/feedback/company6/*`

### 11. company6 면접 YAML(평가 대상 섹션 정의 / 공통)
- `app/yaml/interviews/custom/config.company6.yaml`
- `app/yaml/sections/case_followup_gap/*`
- `app/yaml/prompts/ja/status/case_followup_gap_*.company6.yaml`

### 12. API 엔드포인트
- `app/api/v1/interview_summary.py` ← 기업용 요약
- `app/api/v1/feedback_report.py` ← 지원자용 평가(공통)
- `app/main.py`

### 13. 모델
- `app/models/{interview_report,interview_summary,session_evaluation,user_competency,dialogue_evaluation}.py`

### 14. 운용 문서
- `docs/operations/recover_feedback_report.*`

---

## 예상되는 수정 시작점(참고)

| 하고 싶은 일 | 주로 손대는 곳 |
|---|---|
| 기업용 리포트 화면의 레이아웃 변경 | §1, §3, §4 |
| 기업별 커스텀 표시 추가 | §1(`company-custom-report/<code>/`) + §4 + §6 `company-custom-helper.ts` |
| 요약 본문(요약 / 추가 확인 / 좋았던 점)의 생성 로직 수정 | §9 |
| 평가 축·점수 로직 수정 | §10(지원자용과 공통) |
| 평가 대상 섹션명 변경 | §9 `config.yaml`의 `sections` + §11 |
| PDF 출력 레이아웃 수정 | §2 `[tab]/page.tsx` + §1 |
| ATS 연동 경로 수정 | §2 `(ats)/ats1/...` + §13 |
| 데이터 생성 로직 수정 | §9, §10 |
| 리포트 복구(데이터 누락 시) | §14의 스크립트를 참조 |

---

## 화면 레이아웃(기업용 / company6 상정)

```
┌─────────────────────────────────────────────────────────────────┐
│  URL: /company-report/custom/company6/[sessionId]              │
│       /company-report/custom/company6/[sessionId]/[tab](PDF용)  │
├─────────────────────────────────────────────────────────────────┤
│  bg-white(지원자용과 달리 브랜드 색 없음, 업무 화면 톤)         │
│                                                                 │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │ 제목: 「피드백 리포트」                                  │   │
│  │  - 지원자 성명 / 모집명 / 응시 일시(구현은 기업에 따라 차이) │   │
│  └──────────────────────────────────────────────────────────┘   │
│                                                                 │
│  ┌──────────────────────────────────────────┐                   │
│  │ SegmentedControl(2 탭)                    │                   │
│  │ [피드백 리포트] [전사]                    │                   │
│  └──────────────────────────────────────────┘                   │
│                                                                 │
│  ┌──────────────────────────────────────────┐                   │
│  │ PDFDownloadButton(오른쪽 정렬)           │                   │
│  └──────────────────────────────────────────┘                   │
│                                                                 │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │ 탭별 콘텐츠                                               │   │
│  │  ┌────────────────────────────────────────────────────┐  │   │
│  │  │ A) "피드백 리포트" 탭                               │  │   │
│  │  │    CompanyReport                                    │  │   │
│  │  │     └ tabs.map(section =>                           │  │   │
│  │  │          CompanySectionReport                       │  │   │
│  │  │           ├ 구체성(concretenessRatings)             │  │   │
│  │  │           ├ 평가 축 점수(ratingScales = 6축)        │  │   │
│  │  │           ├ 요약 (interview_summary)                │  │   │
│  │  │           ├ 추가 확인 내용 (deep_dive_points)       │  │   │
│  │  │           ├ 좋았던 점 (appeal_points)               │  │   │
│  │  │           └ 선발 기본 정보 (selection_basic_status) │  │   │
│  │  │       ※ 기업 코드에 따라                            │  │   │
│  │  │         section-custom-summary-report로 교체 가능   │  │   │
│  │  └────────────────────────────────────────────────────┘  │   │
│  │  ┌────────────────────────────────────────────────────┐  │   │
│  │  │ B) "전사" 탭                                        │  │   │
│  │  │    InterviewVideoPlayer                             │  │   │
│  │  │    Transcript(지원자용과 공통인 Message[])          │  │   │
│  │  └────────────────────────────────────────────────────┘  │   │
│  └──────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
※ 헤더 없는 심플 레이아웃. PDF 경로에서는 @media print로
   여백·색상 유지 조정이 있음([tab]/page.tsx 참조)
```

---

## 데이터 구조

### A. DB 테이블(PostgreSQL / AlloyDB)

```
interview_reports              1 세션 = 1행(report_submission_state로 제출 상태 관리)
├ id (PK, BigInt)
├ user_id
├ session_id (UNIQUE)          ← interview_sessions.id와 연결
├ generated_at
├ report_submission_state      ← planned / submitted / declined
├ ats_id, ats_integration, ats_sync_status, ats_synced_at
└ deleted, deleted_at

interview_summaries            1 리포트 × N섹션분(state마다 1행)
├ id (PK, BigInt)
├ interview_report_id (FK → interview_reports.id)
├ state                        ← 섹션명(예: "케이스 면접")
├ summary_content (JSON)       ← 상세는 §B
└ deleted

session_evaluations            지원자용과 공유(평가 축 점수 등의 소스)
├ id (PK, BigInt)
├ report_id (FK → feedback_reports.id ※지원자용 리포트와 연결)
├ state                        ← 섹션명
├ evaluation_content (JSON)    ← ratingScales / concretenessRatings 등
└ deleted

user_competencies              지원자용과 공유(강점 관점)
├ session_evaluation_id (FK)
└ ...

※ 기업용 리포트는 「interview_reports + interview_summaries」를 베이스로
  「session_evaluations.evaluation_content」를 함께 읽어 표시한다.
```

### B. `interview_summaries.summary_content`의 JSON 구조

`/api/interview-report/[sessionId]/interview-summary?state=X`의 응답. `InterviewSummary` 타입(`src/types/report.ts`).

```ts
InterviewSummary = {
  // 4개의 주요 블록(company6에서는 Markdown과 유사한 string으로 저장)
  interview_summary?: string         // ## 요약        : "###" 구분 → 소제목 + 항목 나열
  deep_dive_points?: string          // ## 추가 확인   : 위와 동일
  appeal_points?: string             // ## 좋았던 점   : 위와 동일
  selection_basic_status?: string    // ## 선발 기본 정보: 1단 항목 나열

  // 기업에 따라 content 안에 독자 구조를 갖는 경우가 있음(커스텀 표시용)
  content?: Record<string, any>
}
```

`SectionSummaryReport` 안의 `parseSummary()`가 `###`로 구분해 하위 섹션을 추출 → 항목 형식으로 정리한다.

### C. `session_evaluations.evaluation_content`(평가 축 점수 / 지원자용과 공통)

```ts
SessionEvaluation.evaluationContent = {
  ratingScales: [
    {
      title: string                  // 관점 그룹명
      ratingScales: [
        {
          id: string
          title: string              // 축 이름(예: "논리적 사고력" / "구조화 능력")
          leftLabel, rightLabel: string
          value: number              // 0~4의 점수(A=4, B=3, C=2, D=0)
          evidence?: string          // 응시자 발언 인용("점수의 이유"의 근거)
        }
      ]
    }
  ],
  concretenessRatings: [...],        // 구체성 / 특성
  competencyExplanations: [...],     // 지원자용에서 주로 사용(기업용은 미사용이 많음)
  fitExplanations?: [...]
}
```

기업용에서는 특히 `ratingScales[].value`와 `evidence`가 점수 표시·「점수의 이유」 생성의 핵심.

### D. 전사(지원자용과 공통 / `Message[]`)

`dialogue_evaluations.evaluation_of_dialogue`를 `/api/feedback/[sid]/messages`로 취득. 타입은 `src/types/interview-history.d.ts`의 `Message`.

### E. API 응답(Frontend ⇔ Next.js Route Handler)

| 엔드포인트 | 응답 형태 | 주요 이용처 |
|---|---|---|
| `GET /api/interview-report/[sid]/interview-summary?state=X` | `InterviewSummary`(§B) | 기업용 리포트(요약·좋았던 점 등) |
| `GET /api/interview-report/[sid]/interview-summary-states` | `{ states: string[] }` | 탭 이름 목록(섹션 목록) |
| `GET /api/interview-report/[sid]/interview-summary/report-status` | `{ isReady: boolean }` | 리포트 생성 완료 확인 |
| `GET /api/feedback/[sid]/session-evaluation?state=X` | `{ sessionEvaluation: SessionEvaluation }`(§C) | 점수·구체성 표시(지원자용과 공통) |
| `GET /api/feedback/[sid]/messages` | `Message[]`(§D) | 전사 탭(공통) |
| `GET /api/jobs/[jobId]/sessions/[sid]/interview-reports/submission-state` | 제출 상태 | 리포트 제출 플래그 관리 |

### F. 케이스 면접 6개 축(company6 / 지원자용과 공통)

| YAML 키(`competency`) | 표시명(`competency_jp_title`) |
|---|---|
| `logical_thinking` | 논리적 사고력 |
| `analysis_problem_solving` | 분석력·문제 해결력 |
| `imagination` | 상상력 |
| `creativity` | 창의성 |
| `decision_making` | 의사 결정력 |
| `structuring` | 구조화 능력 |

각 축 **A / B / C / D** → 점수 **4 / 3 / 2 / 0**으로 매핑. `ratingScales[].value`와 `evidence`(지원자 발언 인용)를 조합해 「점수의 이유」를 생성한다.

### G. 설정값의 주요 키(기업용 요약 / `interview_summary/custom/company6/config.yaml`)

```yaml
model_name: gemini-2.5-flash-oidc
sections:                           # 요약 생성의 루프 대상
  - case_followup_gap

# 4개 블록 각각의 prompt_path / temperature / 출력 스키마
interview_summary:    { version, prompt_path, temperature }
deep_dive_points:     { ... }
appeal_points:        { ... }
selection_basic_status: { ... }
```

지원자용(`feedback/company6/config.yaml`)과 분리되어 있으며, 이쪽은 「채용 담당자가 선발 판단에 사용하는 정보」를 주목적으로 설계되어 있다.

---

## 제안 자료 발췌(기업 평가 관련)

> 출처: `/Users/dev1/work/output/development/20260501_AI면접_제안자료.md`
> 해당 부분: 슬라이드 6 / 슬라이드 7 / 슬라이드 8

### 슬라이드 6: 2. 평가 설계

히어링한 내용을 바탕으로 평가를 수행합니다. 케이스 면접에서는 아래 항목을 평가할 수 있습니다.

| 평가 축(안) | 해당 질문 | 낮은 평가(D) | 중간 평가(C) | 중간 평가(B) | 높은 평가(A) |
| --- | --- | --- | --- | --- | --- |
| 논리적 사고력 | 정의를 묻기 / 추상화시키기 / 관계성을 묻기 | 말이 모호함, 요소 나열, 관계가 보이지 않음 | 주요 요소는 들 수 있으나 접근 방식이 거칠고 관계 정리가 약함 | 요소·범위·관계를 대체로 정리할 수 있고 조리 있게 설명할 수 있음 | 범위·원리·관계가 정리되어 전체를 하나의 그림으로 말할 수 있음 |
| 분석력·문제 해결력 | 근거를 묻기 / 다음 논리 전개를 묻기 / 전제를 바꾸기 | 감각적인 주장, 분석에 그침, 전제 변경에 약함 | 일단 근거는 있으나 빈약하고, 해결책으로의 연결이나 전제 변경에 대한 대응이 약함 | 근거를 바탕으로 타당한 해결책을 도출할 수 있음. 전제 변경에도 어느 정도 대응 가능 | 근거가 탄탄하고 다음 해결책까지 이어지며 재설계도 가능 |
| 상상력 | 구체화시키기 / 상상하게 하기 | 추상적, 이상론, 미래상이 흐릿함 | 방향성과 이미지는 제시하지만 실행 모습이 거칠고 구체성이 부족함 | 실행 방법과 주요 요소를 구체화할 수 있음 | 실행 방법·주요 요소·수익원·KPI·리스크까지 구체적 |
| 창의성 | 선택지를 묻기 | 안이 하나뿐이고 비교할 수 없음 | 여러 안은 낼 수 있으나 발상의 폭이 좁고 비교가 피상적 | 여러 안을 비교하며 제시하고 각각의 차이와 유효 조건을 설명할 수 있음 | 여러 안을 내고 적합·부적합까지 설명할 수 있음 |
| 의사 결정력 | 의사를 묻기 | 「전부 중요하다」며 회피하고 명확한 의사가 없음 | 일단 선호는 보이지만 판단 축이나 버리는 이유가 모호함 | 판단 축을 두고 추천안을 제시하며 주요 트레이드오프를 설명할 수 있음 | 추천안을 명확히 하고 무엇을 취하고 무엇을 버릴지 말할 수 있음 |

### 슬라이드 7: 3-1. 기업용 평가 리포트 샘플

| 평가 축 | 점수 | 점수의 이유 |
| --- | --- | --- |
| 구조화 능력 | A | 추상화 로직에서는 개별 리스크(반대 운동·착공 지연·설계 제약·가격 영향)를 「사업 추진상의 리스크 구조」라는 공통 원리로 묶어 냈다. 나아가 관계성을 묻는 로직에서는 일조 문제를 「인근 주민·사찰 관계자·행정·매수자」라는 4개 플레이어의 구조로 정리하고, 각 플레이어에게서 파생되는 리스크를 인과로 연결했다. 주요 플레이어 간의 관계를 하나의 그림으로 말할 수 있는 수준에 도달해 있다. |
| 분석력·문제 해결력 | B | 근거를 묻는 로직에서 1회차는 Lv.2였지만, 2회차에서 「수요가 무너지면 나머지는 무의미」「가격 경쟁에 휘말릴 리스크」라고 여러 관점에서 근거를 제시했다(Lv.3). 전제를 바꾸는 로직(일조 문제)에서는 1회차부터 Lv.3이었고, 전제 변경에 맞춰 「설계에서의 일조 배려」「인근 설명」으로 중점 시책을 변경했다. 인과로 말하는 힘은 있으나, 근거의 깊이를 끌어내는 데 한 번의 왕복이 필요했다는 점에서 A에 한 걸음 미치지 못했다. |

**포인트:**

- p8(슬라이드 6)에서 정의한 6개 평가 축에 따라 지원자의 발화 내용을 평가
- p8에서 정의한 A~D 기준에 근거해 객관적으로 점수를 판정
- 지원자의 실제 발언을 근거로 점수의 이유를 언어화해 평가 프로세스를 시각화

※ 일부 발췌

**리포트의 설계 사상(기업용):**

- 채용 담당자가 「선발 판단」에 쓸 수 있도록 평가 축 × 점수 × 근거(지원자 발언 인용 / 심층 질문 로직의 응답 경위)의 3종 세트로 구조화.
- 점수의 「이유」에 **어떤 로직으로 무엇을 물었는지 / 학생의 응답이 Lv. 몇이었는지 / 몇 번의 왕복으로 Lv.4에 도달했는지**를 포함해, 평가 프로세스를 재현 가능하게 한다.
- 슬라이드 4의 심층 질문 규칙(Lv.4에 도달하면 다음 질문 / Lv. 변화가 없으면 중단)을 바탕으로, 「A에 한 걸음 미치지 못함」 같은 상대 판단도 언어화한다.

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

**리포트의 설계 사상(지원자용):**

- 대화를 통해 보인 지원자의 강점을 긍정적인 톤으로 총괄. 다음 면접을 향한 동기 부여로 이어 간다.
- 지원자의 발언과 사고 과정에서 특히 빛난 순간을 3가지로 좁혀 구체적으로 기재. 학생이 자신의 강점을 스스로 인식할 수 있는 구성.
- 지원자 본인의 발언을 그대로 인용하여 「제대로 들어 주었다」는 체험 가치를 제공.

---

## 지원자용과 기업용의 대응 관계(요점 메모)

| 관점 | 지원자용(슬라이드 8) | 기업용(슬라이드 7) |
|---|---|---|
| 주 데이터 | `feedback_reports` + `session_evaluations.evaluation_content` | `interview_reports` + `interview_summaries.summary_content` |
| 요약 생성 원본 | `app/yaml/feedback/company6/*` | `app/yaml/interview_summary/custom/company6/*` |
| 평가 축 점수 | 공통(`session_evaluations`) | 공통(`session_evaluations`) |
| 표시 위치(FE) | `feedback-custom-report/company6` + service1 셸 | `company-report` / `company-custom-report/<code>` |
| 라우팅 | `/feedback-report/custom/company6/[sid]` | `/company-report/custom/company6/[sid]` |
| 주목적 | 동기 부여·자기 인식 | 선발 판단·면접관의 attract 준비 |
| 톤 | 긍정적 / 인용 기반 | 객관 / 근거 기반(평가 축 × 점수 × 이유) |

---

### H. 제안 자료 준거 리포트 실현 가능성 조사(기업용 / 슬라이드 7)

> 출처: 같은 파일 §「제안 자료 발췌(기업 평가 관련)」(슬라이드 7: 3-1. 기업용 평가 리포트 샘플)
> 작성일: 2026-05-06
> 병행 조사: 지원자용 md(`20260506-applicant-feedback-report-files.md`) §G

#### 예상하는 최종 구조

- **6개 축**(지원자용 §G에서 제외한 `structuring`(구조화 능력)은 **남긴다**. 슬라이드 7 샘플 첫머리가 「구조화 능력」이기 때문)
  - 논리적 사고력 / 분석력·문제 해결력 / 상상력 / 창의성 / 의사 결정력 / 구조화 능력
- **3열 테이블**(6행):
  - 평가 축 이름 / A~D 등급(배지) / 점수의 이유(여러 문장의 서술)
- 「점수의 이유」는 다음 3요소를 조합한 여러 문장의 서술:
  - 심층 질문 로직 이름(「근거를 묻기」「전제를 바꾸기」「추상화」「관계성을 묻기」 등, 슬라이드 4의 10개 로직에서 유래)
  - Lv. 진행(「1회차는 Lv.2였지만 2회차에서 …Lv.3」 같은 왕복 서술)
  - 인용 요약(지원자 발언에서 뽑은 근거 발췌)

#### Q1. 현재 데이터 구조로 실현 가능한가?

| 요소 | 실현 가부 | 출처 / 부족한 점 |
|---|---|---|
| 6개 축의 평가 축 이름 | ✅ 가능 | `app/yaml/feedback/company6/config.yaml`의 `competency_jp_title`(지원자용과 공통) |
| 6개 축의 A~D 등급 | ✅ 가능 | `session_evaluations.evaluation_content.ratingScales[].value`(A=4, B=3, C=2, D=0 / `competency_analyzer`에서 유래) |
| 점수의 이유: 응시자 발언 인용 | ⚠️ 축별로 1건 있음 | `ratingScales[].evidence`(`{axis}_evidence`에서 유래 / 단일 인용 / 그대로 유용 가능) |
| 점수의 이유: 심층 질문 로직 이름(10종) | ❌ 불가능 | 슬라이드 4의 10개 로직은 backend 어디에도 연결되어 있지 않다. `app/yaml/sections/case_followup_gap/*`의 질문 데이터에 로직 종류의 메타 정보가 없음 |
| 점수의 이유: Lv. 수치(Lv.1~4) | ❌ 불가능 | `feedback_competency.yaml`의 출력은 A~D뿐. Lv. 진행은 기록되지 않음 |
| 점수의 이유: 왕복 서술(「1회차는 Lv.2 / 2회차에서 Lv.3」) | ❌ 불가능 | 대화 로그에 로직 이름 / Lv. 어노테이션이 없음 |
| 통합된 「점수의 이유」 서술 | ❌ 불가능 | `evidence`는 단일 인용뿐. 로직 이름 + Lv. 이력 + 인용 요약을 조합한 여러 문장의 서술은 존재하지 않음 |

**결론**:
- 평가 축 이름 / A~D / 단일 인용은 기존 출력의 유용으로 대응 가능
- 슬라이드 7 샘플이 요구하는 「심층 질문 로직 이름 + Lv. 진행 + 인용 요약」을 포함한 여러 문장의 서술은 현재 AI 출력이 없으므로 신규 prompt + analyzer가 필수

#### Q2. 무엇을 추가하면 실현할 수 있는가?

##### Backend（`app1-ai-backend-2/`）

**B-1. 슬라이드 4의 심층 질문 로직을 면접 대화 로그에 연결한다**

슬라이드 7의 「점수의 이유」가 심층 질문 로직 이름(「근거를 묻기」「전제를 바꾸기」「추상화」「관계성을 묻기」 등)을 인용하려면, **AI 면접관의 각 발화가 어떤 로직으로 질문하는지**를 알 수 있어야 한다.

| 안 | 내용 | 장점 | 단점 |
|---|---|---|---|
| 안 1: 질문 데이터에 메타 정보를 갖게 함 | `app/yaml/sections/case_followup_gap/*`의 각 질문에 `logic: reason / next_step / abstraction / concretization / structure / relation / option / intent / imagination / precondition`을 추가 | 확정적으로 연결됨 / 프롬프트 불필요 | 기존 질문 정비 공수가 큼 |
| 안 2: 신규 analyzer로 대화 로그에서 자동 분류 | LLM에 대화 로그를 전달해 「AI 면접관의 각 발화가 어떤 로직인지」를 분류시킴 | 기존 질문을 변경하지 않아도 됨 | 분류 정확도 검증이 필요 |

→ 안 1이 안정적이지만, company6 이외로의 확대를 내다보면 안 2가 범용성이 높다. **구현 착수 전에 어느 쪽으로 할지 별도로 결정**한다.

**B-2. 축별 점수의 이유 서술을 생성하는 신규 prompt + analyzer**

6개 축 각각에 「점수의 이유」를 생성한다. 지원자용 §G의 `axis_strength_analyzer`와 같은 패턴으로 LLM 호출 1회로 일괄 출력한다.

| 신규 파일 | 내용 |
|---|---|
| `app/yaml/feedback/company6/feedback_axis_reason.yaml` | 6개 축분의 `{axis}_reason`을 LLM 호출 1회로 출력 |
| `app/services/feedback_report/analyzers/axis_reason_analyzer.py` | 위 prompt를 호출해 결과를 파싱 |

LLM 입력:
- 대화 로그(B-1의 로직 연결이 끝난 것)
- 기존 `competency_analyzer`의 출력(`{axis}_score` / `{axis}_evidence`)
- 슬라이드 4의 Lv.1~4 단계 정의(프롬프트 안에 삽입)

LLM 출력 스키마 안:

```json
{
  "interview_evaluation": {
    "logical_thinking_reason":         "(~400자, 심층 질문 로직 이름 + Lv. 진행 + 인용 요약을 포함한 여러 문장의 서술)",
    "analysis_problem_solving_reason": "...",
    "imagination_reason":              "...",
    "creativity_reason":               "...",
    "decision_making_reason":          "...",
    "structuring_reason":              "..."
  }
}
```

`config.yaml`에 `axis_reason` 블록(version / prompt_path / temperature / analysis_segment: section)을 추가.

**B-3. 기존 `competency_analyzer`를 Lv. 출력에 대응하도록 확장(옵션 / 향후 확장용)**

현재 A~D만 내는 `feedback_competency.yaml`을 `{axis}_levels: [{logic, attempt, level}, ...]`도 내도록 확장. B-2의 analyzer가 이를 참조하면 서술 품질이 안정된다(없어도 동작하므로 필수는 아님).

**B-4. 후처리기 확장**

기존 `RatingScale`을 Optional 필드로 확장(변경 영향을 국소화).

`app/utils/analyzed_data_postprocessor/types/output.py`:

```python
class RatingScale(BaseModel):
    id: str
    title: str
    leftLabel: str
    rightLabel: str
    value: int
    evidence: Optional[str]   # 기존
    reason: Optional[str]     # 신규: 축별 여러 문장의 서술
```

`app/utils/analyzed_data_postprocessor/main.py`의 `postprocess_session_evaluations`에서 company6일 때 `axis_reason_analyzer`의 결과를 `ratingScales[].reason`에 저장하는 분기를 추가. Optional이므로 **다른 브랜드는 영향 없음**.
`app/services/feedback_report/analyzer.py:format_results`에 `axis_reason_analyzer`의 호출 배선을 추가.

**B-5. DB 스키마 추가 없이 완결**

새 키는 `session_evaluations.evaluation_content` JSON 안에 들어갈 뿐이므로 Prisma 마이그레이션은 불필요.

##### Frontend（`app1-frontend-2/`）

**F-1. 타입 정의 추가**(`src/types/report.ts`):

```ts
export interface RatingScale {
  id: string;
  title: string;
  leftLabel: string;
  rightLabel: string;
  value: number;
  evidence?: string;
  reason?: string;            // 신규: 여러 문장의 서술
}
```

**F-2. company6 전용 기업용 리포트 본체 신설**

현재 `getCompanyComponent('company6')`는 default 브랜치로 fallback되어 `CompanyReport`(`section-summary-report` 표시)에 도착한다. 슬라이드 7의 테이블 구조는 기존과는 별개이므로 company6 전용 커스텀을 신설한다.

| 신규 파일 | 내용 |
|---|---|
| `src/components/contents/company-custom-report/company6/company-custom-report-company6.tsx` | 슬라이드 7 구조의 본체 |
| `src/components/contents/company-custom-report/company6/index.ts` | export barrel |

`src/components/contents/company-custom-report/get-company-component.ts`의 switch에 `case 'company6':`를 추가.

**F-3. 신규 UI 컴포넌트**

`src/components/contents/company-custom-report/company6/components/` 아래에:

- `axis-score-table/` … 3열 테이블(평가 축 / 점수 배지 / 점수의 이유). 6행(company6의 6개 축)
- 부모 쪽에서 `competencyScales.map(axis => <tr>...<td>{axis.reason}</td></tr>)`로 6행을 나열

**F-4. 기존 부품의 유용 후보**

| 유용 원본 | 용도 |
|---|---|
| `RatingScaleV2`(`src/components/shared/v2/rating-scale/`) | ABCD 배지 |
| `Transcript` / `InterviewVideoPlayer` | "전사" 탭은 현상 유지 |
| `SegmentedControl`(`src/components/shared/segmented-control/`) | 탭 전환(기존대로) |
| `PDFDownloadButton`(`src/components/shared/pdf-download-button/`) | PDF 출력(기존 라우트 `[tab]/page.tsx`에 올라탐) |

#### Q3. 디자인을 제안 자료에 맞추면 어디에 수정이 필요한가?

```
┌────────────────────────────────────────────────────────┐
│  제목: 「피드백 리포트」(기존 유용)                    │
├────────────────────────────────────────────────────────┤
│  SegmentedControl(2 탭, 현상 유지)                     │
│  [피드백 리포트] [전사]                                │
├────────────────────────────────────────────────────────┤
│  PDFDownloadButton(오른쪽 정렬, 현상 유지)             │
├────────────────────────────────────────────────────────┤
│  "피드백 리포트" 탭:                                   │
│   평가 축 × 점수 × 점수의 이유의 3열 테이블            │
│   ┌──────────────┬───────┬───────────────────────────┐│
│   │ 구조화 능력  │  [A]  │ 추상화 로직에서는 개별…   ││
│   ├──────────────┼───────┼───────────────────────────┤│
│   │ 분석력·문제  │  [B]  │ 근거 묻기 로직에서 1회…   ││
│   │ 해결력       │       │ A에 한 걸음 못 미침.      ││
│   ├──────────────┼───────┼───────────────────────────┤│
│   │ 논리적 사고력│  [B]  │ ...                       ││
│   ├──────────────┼───────┼───────────────────────────┤│
│   │ 상상력       │  [C]  │ ...                       ││
│   ├──────────────┼───────┼───────────────────────────┤│
│   │ 창의성       │  [C]  │ ...                       ││
│   ├──────────────┼───────┼───────────────────────────┤│
│   │ 의사 결정력  │  [B]  │ ...                       ││
│   └──────────────┴───────┴───────────────────────────┘│
├────────────────────────────────────────────────────────┤
│  "전사" 탭(현상 유지)                                  │
└────────────────────────────────────────────────────────┘
```

##### 수정 대상 파일 목록

| 파일 | 변경 종류 | 내용 |
|---|---|---|
| `src/components/contents/company-custom-report/company6/company-custom-report-company6.tsx` | 신규 | 슬라이드 7 구조의 본체 |
| `src/components/contents/company-custom-report/company6/components/axis-score-table/*` | 신규 | 3열 테이블(평가 축 / 점수 배지 / 점수의 이유) |
| `src/components/contents/company-custom-report/company6/index.ts` | 신규 | export barrel |
| `src/components/contents/company-custom-report/get-company-component.ts` | 수정 | `case 'company6':`를 추가 |
| `src/types/report.ts` | 수정 | `RatingScale.reason` Optional 추가 |

#### 구현 단계의 기준

| 단계 | 스코프 | 예상 공수 |
|---|---|---|
| Phase A | Backend: 슬라이드 4 심층 질문 로직의 연결 방식 설계 + 시제작(B-1) | 1~2인일 |
| Phase B | Backend: `axis_reason_analyzer` + prompt 신규 구현(B-2) | 3~4인일(프롬프트 튜닝 포함) |
| Phase C | Backend: 후처리기 확장 + 배선(B-4) | 0.5인일 |
| Phase D | Frontend: company6 전용 페이지 + 평가 축 테이블 신규 구현(F-1~F-3) | 1~2인일 |
| Phase E | E2E 검증 + 문구·점수 타당성 튜닝 | 1~2인일 |

#### 검증 방법

- Backend 로컬: `recover_feedback_report.sh`로 재분석하고, `session_evaluations.evaluation_content.ratingScales[].reason`이 6개 축분 들어가는 것을 SQL로 확인
- Frontend 로컬: `/company-report/custom/company6/[sessionId]`를 표시해 6개 축 × 3열 테이블이 렌더링되고, 「점수의 이유」에 심층 질문 로직 이름과 Lv.가 포함될 것
- 기존 service1 / 다른 기업의 커스텀 리포트(company2 / ats1 / company11 등)에 회귀가 없을 것(`reason`은 Optional이므로 기존 브랜드에서는 무시됨)
- 지원자용 §G의 `axis_strength_analyzer` 구현과 병행해 진행하는 경우, 두 analyzer가 같은 `evidence` / 대화 로그를 참조해도 충돌하지 않는 것을 확인

---
