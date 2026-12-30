# company6 / 케이스 면접 데모 환경 - 계획 수립

작성일: 2026-04-30
최종 갱신: 2026-04-30
상태: **🚧 Backend 리뷰 중 / Frontend 전체 PR 머지 완료** — 튜닝 페이즈로 이행

## 진행 로그

| 날짜 | 진행 | 관련 PR / 브랜치 |
| ---------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| 2026-04-30 | 계획서 초판 드래프트 작성 | **PR [#3859](https://github.com/company1/app1-frontend/pull/3859)(머지 완료)** |
| 2026-04-30 | **Phase 1 Frontend 최소 구성(Seed + helper)** — `company6` Company / Job을 development / production에 추가. `CUSTOM_COMPANIES_CONFIG`에 최소 구성 엔트리를 추가. lint / format / sort-seeds / vitest(helper) 통과 | **PR [#3860](https://github.com/company1/app1-frontend/pull/3860)(머지 완료)** |
| 2026-04-30 | 계획서에 Phase 1 진척을 반영 | **PR [#3861](https://github.com/company1/app1-frontend/pull/3861)(머지 완료)** |
| 2026-04-30 | **Phase 1 Job의 `interviewUrl`을 선행 커스텀화** — `/interview/trial` → `/interview/custom/company6` | PR [#3860](https://github.com/company1/app1-frontend/pull/3860)에 추가 커밋 |
| 2026-04-30 | **Phase 3 Frontend 케이스 면접 사전 폼** — `interview-forms/configs/company6-case-interview-v1.config.ts`(인트로 → 카페 매출 문제 textarea / autoSave 30초·100~2000자, completionUrl은 applicant-summary 경유) / `applicant-summary`의 동명 config / Job의 `interviewSetupUrl`을 `/interview-forms/company6-case-interview-v1`로 설정. **계획 당초 상정한 `features/case-interview-timer/` 신규 UI는 불필요해졌고, 기존 `interview-forms` 설정 구동 아키텍처로 충족. 시간 제한은 이번 범위 밖** | **PR [#3862](https://github.com/company1/app1-frontend/pull/3862)(머지 완료)** |
| 2026-04-30 | **Phase 1 / Phase 2 Backend YAML(app1-ai-backend)** — `config.company6.yaml`(최종형은 `case_followup_gap` 1섹션·`prompt_version: company6`) / `feedback/company6/`(company5를 템플릿 유용) / `interview_summary/custom/company6/` / `CUSTOM_COMPANIES`에 등록 / **`case_followup_gap` 섹션을 신설하고 `ing_applicant_followup_gap` 템플릿으로 폼 답변에 없는 관점을 AI가 동적으로 보완 질문**. CLI 스모크 테스트 pass | **app1-ai-backend [#1569](https://github.com/company1/app1-ai-backend/pull/1569)(리뷰 중)** |
| 2026-04-30 | **🎉 전체 Phase 한 바퀴 완료** — 튜닝 페이즈로. Backend 배포 후 E2E 확인 가능 | — |

---

## 개요

### 관계자와 구도

- **주식회사 company6(사업명)**
  - 주식회사 company6가 운영하는 **대학생 대상 커리어 / 취업 지원 플랫폼**(OB/OG 방문·선배 학생 인터뷰·전형 대책 콘텐츠 등).
  - 상정 최종 사용자는 **취업 준비생(학부 3~4학년·석사)**.
  - **당사(company1 / app1)에서 본 포지션**: 공동 제안 파트너 후보 / 판매 채널. AI 면접 엔진을 「케이스 면접 대책」 콘텐츠로 내장해 소구하는 이미지.
- **상정 유스케이스**: 학생이 컨설팅 / 외국계 / 종합상사 / 벤처 등의 **케이스 면접 대책**으로 AI를 상대로 연습할 수 있는 트레이닝 환경.

### 본 계획의 목적

**company6의 데모 환경으로 「AI 케이스 면접 체험」을 app1 플랫폼 위에 구축한다.** 기존의 대화형 AI 면접 시스템을 살리면서, 케이스 면접 특유의 「**하나의 문제에 대한 사전 폼 → 심층 질문 대화**」 체험을 추가한다.

데모를 통해 다음을 체험하게 한다.

1. 케이스 면접 특유의 과제 제시와 사고 촉진(히어링·되묻기·심층 질문)
2. 케이스 면접에 최적화된 평가 관점(가설 구축·구조화·정량 분석·전달)

### 구현 방침(중요)

- **`ServiceType`(브랜드) 확장이 아니라 `CUSTOM_COMPANIES_CONFIG` 등록(Company 레벨 추가)으로 진행한다**(company5 등과 같은 표준 패턴).
  - 로고 / 파비콘 / 레이아웃 그룹 / thank-you 브랜드판 추가는 **불필요**. 기존 브랜드 아래에 「company6」를 하나의 커스텀 기업으로 등록한다.
- **Phase는 2단계**:
  1. **Phase 1(기본 기업으로서 최소 구성으로 등록)** — 기존 대화형 면접 플로우를 그대로 사용하고 케이스 문제를 1섹션만 올린다. **이 시점에 E2E가 돌아가는 것**을 마일스톤으로 둔다.
  2. **Phase 2 이후(케이스 면접 고유의 설계)** — 커스텀 프롬프트(취업 활동 용어 제거) / 사전 폼 / 평가 관점 최적화를 순차 진행.
- **사전 폼(Phase 3)은 시간 제한 없이** 구현한다(시간 초과 시 동작은 이번 범위 밖).
- **질문은 1문항 구성(카페 매출 문제)으로 시작.** 향후 여러 질문 구성으로의 확장은 Phase 5(후속)로 하고, 본 계획에서는 확장 지점만 의식한 설계로 한다.
- **Backend(app1-ai-backend)와 Frontend(app1-frontend) 양쪽에 커스텀 기업 설정이 필요.** 본 리포지토리는 frontend이지만 backend 측 태스크도 체크리스트로 관리한다.

### 케이스 면접이란 무엇인가(요건의 보조선)

| 관점 | 일반 AI 면접(기존) | 케이스 면접(본 계획) |
| --------------- | ------------------------------------ | ---------------------------------------------------- |
| 평가 대상 | 지원 동기·인물·경험·커리어관 | **사고 프로세스(가설 구축·구조화·정량 분석·전달)** |
| 질문 수 | 여러 섹션(5~10문항 정도) | **1문항 심층 질문**(본 계획은 1문항 고정. 향후 복수화) |
| 시간 | 전체 15~30분·각 문항은 대화 흐름에 따름 | (이번 범위 밖: 향후 검토) |
| 응시자의 발화 | 경험담을 말한다 | **그 자리에서 생각하고 구조를 세워 말한다** |
| AI 면접관의 역할 | 공감·심층 질문 | 사고 촉진·전제 확인·반론·후속 질문 |
| 평가 축 | competency(기존) | 가설 구축 / 구조화 / 정량 / 전달 |

> Phase 1은 기존 대화 UI와 기존 competency 평가를 그대로 유용하는 **잠정 운용**. Phase 2 이후에 케이스 면접 고유의 평가 관점과 프롬프트로 쇄신한다.

### 채용할 질문(Phase 1 / 2)

- **「동네 카페의 매출을 2배로 만들려면?」**
  - 고전적인 페르미 추정 + 전략 수립 계열의 출제.
  - 매출 = 고객 수 × 객단가 × 방문 빈도 같은 분해 구조를 자연스럽게 끌어낼 수 있다.
  - 업계 지식을 필수로 하지 않아 데모·연습 양쪽 모두에서 범용성이 높다.

### 본 계획의 범위 밖

- 여러 질문 구성(2문항·3문항 연속 출제) — Phase 5(후속)에서 다룸
- 업계별(컨설팅 / IB / 제조) 질문 풀 전환 — 후속
- 응시자가 메모를 쓸 수 있는 입력란 / 화이트보드 기능 — Phase 0의 히어링에 따라(필요 여부 확인)
- AP(어드미션 폴리시) / 기업별 평가 관점 가중치 — 후속
- 녹화·녹음의 장기 보관·변조 내성 — 본격 전개 페이즈
- company6 측 LMS / 마이페이지 등에 내장 — 후속(제공 방법은 링크 연계가 시작점)

---

## 전제 정리(기존 구조와의 접점)

### `CUSTOM_COMPANIES_CONFIG`의 틀(Frontend)

`src/utils/company-custom-helper.ts`에서 다음을 선언적으로 설정할 수 있다(기존 패턴).

| 설정 항목 | 의미 | 케이스 면접 맥락에서의 용도 |
| -------------------- | ------------------------------------------------ | -------------------------------------------- |
| `customInterviewer` | 면접관 커스텀 인사 | 「오늘 케이스 면접, 잘 부탁드립니다」 등 |
| `interviewTypeLabel` | 「면접」→「면담」 등의 라벨 치환 | 「케이스 면접」 표기 검토(후반) |
| `applicantIdLabel` | 지원자 ID 표기 | 학번 또는 없음(확인 필요) |
| `consent` | 동의 모달 문구·이용약관·개인정보 처리방침 | company6 측 URL 수령 후 설정 |
| `resultPageConfig` | 도착 화면 문구 | 「케이스 면접, 수고하셨습니다」 등 |
| `feedbackEnabled` | 피드백 리포트 여부 | 데모에서는 ON |

### Job 레벨에서 가질 수 있는 설정

`Job.interviewScene` / `Job.interviewUrl` / `Job.allowQueryOverride` / `Job.applicantIdLabel` 등으로 **스키마 추가 없이** 잡 단위 조정이 가능.

**매핑안**:

- **Company = company6**(company6)
- **Job = 케이스 면접 주제**(처음에는 1건 = 카페 매출 문제. 향후에는 여러 Job으로 여러 주제를 표현)

> 향후의 여러 질문 구성은 **Job을 주제 단위로 나열하는 방식**과 **1 Job 안에 여러 섹션을 두는 방식**의 양자택일. 본 계획에서는 Phase 5의 판단 포인트로 남긴다.

### Backend(app1-ai-backend)의 접점 — 확정 구성

| 파일 | 역할 |
| ------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| `app/yaml/interviews/custom/config.company6.yaml` | 메인 면접 설정(**최종형은 `case_followup_gap` 1섹션**) |
| `app/yaml/feedback/company6/` | 피드백 설정(7개 파일, company5를 템플릿 유용) |
| `app/yaml/interview_summary/custom/company6/` | 요약 설정(2개 파일, company5를 템플릿 유용) |
| `app/services/interview_summary/main.py` | `CUSTOM_COMPANIES` 리스트에 `company6`를 등록 |
| `app/yaml/sections/case_followup_gap/config.v1.yaml` | **신설 섹션**(aspects_type: star, status_list는 start/ing만, 경쟁 요소는 두지 않음) |
| `app/yaml/prompts/ja/status/case_followup_gap_start.company6.yaml` | start 프롬프트(`import_template: start_applicant_followup_gap` + `question_list`에 주제 본체 1건) |
| `app/yaml/prompts/ja/status/case_followup_gap_ing.company6.yaml` | ing 프롬프트(`import_template: ing_applicant_followup_gap`, 폼 답변에 없는 관점을 AI가 동적으로 보완 질문) |

> 계획 당초에는 `case_question_1` 신규 섹션 + `embedded_question` 3섹션 구성을 상정했으나, **최종형은 `case_followup_gap` 1섹션으로 집약**. 이유는 다음 2가지.
>
> 1. 케이스 면접에서는 주제가 하나이고, Frontend의 폼 답변(지원자 정보에 상당)에 없는 관점을 AI가 동적으로 보완하는 설계가 자연스럽다
> 2. `ing_applicant_followup_gap` 템플릿이 `aspects_title` × `applicant_info`에서 부족한 관점을 골라 질문하므로, `embedded_question` 기구를 쓰지 않고 간결하게 표현할 수 있다

### Backend YAML 확정형

```yaml
# app/yaml/interviews/custom/config.company6.yaml
label: custom
num_sections: 1
category_rate: 0.0001
order_rate: 0
language: ja

sections:
  fixed_opening:
    - name: initial
      prompt_version: v1
    - name: greeting
      prompt_version: v1
  fixed_closing:
    - name: closing
      prompt_version: v1
  options:
    - name: case_followup_gap
      order: [0]
      weight: 1.0
      prompt_version: company6
```

### 맥락·페르소나

- 기존 AI 지원자 페르소나(취업 준비생 / 대학원생)는 그대로 전용할 수 있지만, **케이스 면접의 풀이 스타일**(프레임워크 사고·소리 내어 구조화하기)에 가까운 지원자 페르소나가 있으면 검증 품질이 올라간다. Phase 2에서 추가 검토.

---

## TODO 관리

### Phase 0: 데모 요건 확정 / 히어링

- [ ] **데모 범위·운용 전제 확정**(후술 「⚠️ 미확정 / 확인 사항」을 일괄 히어링)
  - [ ] 데모를 보여줄 상대(company6 사업 책임자 / 마케팅 / 프로덕트)와 소구 포인트
  - [ ] 최종 사용자(취업 준비생)에게 제공하는 방법(마이페이지 내 링크 / 캠페인 LP / 개별 초대)
  - [ ] 데모 환경의 URL / 배치(기존 검증 환경에 함께 올릴지 전용 환경인지)
  - [ ] **메모 입력란(응시자가 적어 둘 수 있는 UI)의 필요 여부**
  - [ ] 평가 관점(기존 competency를 그대로 쓸지, 케이스 면접 전용 관점으로 치환할지)
  - [ ] 이용약관·개인정보 처리방침 URL(company6 측에서 공개 완료인지)
  - [ ] 로고·브랜드 표기(company6 로고의 제시 여부, company1/app1 표기의 취급)
- [ ] **요건 정의서 발행**
  - [ ] `docs/requirements/YYYYMMDD_company6-case-interview-demo.md`를 작성
  - [ ] 케이스 면접 체험의 요건(주제 제시·평가 관점)을 명기
  - [ ] Phase 1 / 2 / 3의 범위를 명시하고, 후속 페이즈(여러 질문·업계별 등)를 별도 수립한다는 취지를 기재

### Phase 1: company6 Company 등록(최소 구성·기존 대화 UI 유용)

> custom-company-setup 스킬의 「신규 작성 플로우」에 따라 구현. **Phase 1의 목표는 「company6 아래의 Job에서 기존 대화 플로우를 사용해 카페 매출 문제를 1문항 끝까지 진행할 수 있는」 상태**. 타이머 UI는 Phase 3에서 추가.

#### Backend(app1-ai-backend) — ✅ Phase 1/2 일괄 PR 작성 완료([#1569](https://github.com/company1/app1-ai-backend/pull/1569) 리뷰 중)

- [x] `app/yaml/interviews/custom/config.company6.yaml` 신규 작성(최종형은 `case_followup_gap` 1섹션 구성, `prompt_version: company6`)
- [x] `app/yaml/feedback/company6/` 아래 7개 파일 신규 작성(company5를 템플릿 유용)
- [x] `app/yaml/interview_summary/custom/company6/` 아래 2개 파일 신규 작성(company5를 템플릿 유용)
- [x] `app/services/interview_summary/main.py`의 `CUSTOM_COMPANIES`에 `company6`를 등록(`company74`와 `company31` 사이에 알파벳순 삽입)
- [x] `model_name`을 `gemini-2.5-flash-oidc`로 통일
- [x] **신규 섹션 `case_followup_gap`을 Backend에 신설**(status_list는 start/ing만, aspects_type: star)

> greeting / closing은 public(기본)을 그대로 이용하므로 `interview_sections.py`의 `START_STATUS_LIST` / `END_STATUS_LIST` 갱신은 필요 없었다.

#### Frontend(app1-frontend = 본 리포지토리) — ✅ Phase 1 PR 작성 완료([#3860](https://github.com/company1/app1-frontend/pull/3860) 리뷰 중)

##### DB / Seed

- [x] `prisma/seeds/{development,production}/data/companies.json`에 company6 Company를 추가(PR #3860)
  - 기업명: company6
- [x] `prisma/seeds/{development,production}/data/jobs.json`에 데모용 Job을 1건 추가(PR #3860)
  - `Job.interviewScene`: `student`(잠정. Phase 2에서 `case_interview` 등의 새 씬을 검토)
  - `Job.interviewUrl`: **Phase 1 PR 안에서 선행 커스텀화 완료**(`/interview/custom/company6`)
  - `Job.interviewEndUrl`: `/interview-results/complete/`(완료 화면만)
  - `Job.allowQueryOverride`: `true`
  - `Job.interviewLimit`: `100`(기본값)
  - `Job.atsConfig`: `{ daysAfterMax: 1, daysAfterDefault: 100 }`(기본값)
  - 기간: 2026-04-30 ~ 2027-03-31
  - `Job.title`: 「company6\_케이스 면접 데모」
- [x] **`npm run sort-seeds` 실행**(companies.json / jobs.json의 정렬 정합)(PR #3860)

##### 설정값 / Custom Config

- [x] `src/utils/company-custom-helper.ts`의 `CUSTOM_COMPANIES_CONFIG`에 `company6`를 **최소 구성**으로 추가(PR #3860 / boolean은 chat-sidebar만 true, custom report는 Phase 4에서 활성화)
- [ ] 검증 규칙 추가 필요 여부를 확인(applicantIdLabel이 없으면 불필요)
- [ ] 이용약관·개인정보 처리방침 URL 수령 후 `consent` 설정을 추가
- [ ] `resultPageConfig` 커스터마이즈 필요 여부는 Phase 4의 리포트 설계와 함께 판단

### Phase 2: 케이스 면접용 커스텀 프롬프트 + 카페 매출 문제 — ✅ Phase 1과 일괄 구현([#1569](https://github.com/company1/app1-ai-backend/pull/1569))

> Backend YAML의 질문 템플릿과 AI 면접관 프롬프트를 케이스 면접 특화로 쇄신. Frontend 측은 계속 기존 대화 UI를 유용. **최종형은 `case_followup_gap` 1섹션 구성으로 집약**(당초 상정한 `case_question_1`은 채용하지 않음).

- [x] **질문 템플릿(Backend YAML)**
  - [x] `app/yaml/sections/case_followup_gap/config.v1.yaml` 신규 작성(aspects_type: star)
  - [x] `app/yaml/prompts/ja/status/case_followup_gap_start.company6.yaml` 신규 작성
    - `import_template: start_applicant_followup_gap`
    - `question_list`에 주제 본체 「동네 카페의 매출을 2배로 만들려면?」을 1건 지정(템플릿 요건상 최소 1건)
  - [x] `app/yaml/prompts/ja/status/case_followup_gap_ing.company6.yaml` 신규 작성
    - `import_template: ing_applicant_followup_gap`(폼 답변에 없는 관점을 AI가 동적으로 보완 질문)
    - `section_title: 케이스 면접(동네 카페의 매출을 2배로 만드는 방법)의 보완 관점 심층 질문`
- [ ] **AI 면접관의 인사·유도 문구(임의 / 튜닝 페이즈에서 판단)**
  - [ ] `app/yaml/sections/greeting/config.company6.yaml`(필요 시)
  - [ ] `app/yaml/sections/closing/config.company6.yaml`(필요 시)
- [ ] **AI 지원자 페르소나 확충(검증용 / 튜닝 페이즈)**
  - [ ] `cli/local/start_dialogue/perosonas/prompt_applicant_case_interview.yaml`(대학 3학년 / 컨설팅 지망 / 페르미 추정 경험 있음 등)
- [x] **Frontend Job의 `interviewUrl`을 `/interview/custom/company6`로 전환**(Phase 1 PR에서 선행 대응)

#### Phase 2 동작 확인 체크리스트(튜닝 시 확인)

- [x] CLI 스모크 테스트(`simulate_interview_config`) — `num_sections: 1`로 `case_followup_gap`을 포함한 YAML이 정상 해석됨
- [ ] CLI 대화 시뮬레이션(`start_dialogue`)에서 케이스 면접 플로우가 완주한다
- [ ] AI 면접관이 폼 답변에 **적혀 있지 않은 관점**을 질문한다(`ing_applicant_followup_gap`의 의도대로)
- [ ] 「저희 회사」「학창 시절」 등의 취업 활동 용어가 면접관 발화에 나오지 않는다
- [ ] 도착 시 요약 / 피드백이 정상 생성된다

### Phase 3: 사전 폼 — ✅ 기존 interview-forms 기구로 구현([#3862](https://github.com/company1/app1-frontend/pull/3862))

> 계획 당초에는 `features/case-interview-timer/`의 신규 UI(시간 제한 있음)를 상정했으나, **이번 범위에서는 시간 제한을 빼고** 기존의 `interview-forms` 설정 구동 아키텍처로 `intro` → `textarea`의 2단계 구성으로 구현. 신규 UI 컴포넌트 구현은 불필요.

- [x] **설계 판단**: 기존 `interview-forms` 기구 채용(시간 제한 없음)
- [x] **구현**:
  - [x] `src/configs/interview-forms/configs/company6-case-interview-v1.config.ts` 신규 작성
    - `questionGroupId: 'company6-case-interview-v1'`
    - `autoStart: false`(시간 제한은 설정하지 않음)
    - `completionUrl: '/generating-applicant-summary/company6-case-interview-v1'`(applicant-summary를 경유해 AI 면접으로)
    - 문항: 인트로(intro) → 카페 매출 문제(textarea, autoSave 30초, 100~2000자)
  - [x] `src/configs/applicant-summary/configs/company6-case-interview-v1.config.ts` 신규 작성
    - 폼 답변을 요약 생성의 데이터 소스로 설정
  - [x] Job의 `interviewSetupUrl`을 `/interview-forms/company6-case-interview-v1`로 설정(development / production 양쪽)
- [ ] **튜닝 항목**(후속)
  - [ ] 글자 수 제한(100~2000)의 최종 확정
  - [ ] 인트로 카피 조정
  - [ ] 필요에 따라 intro를 `custom/company6/case-interview-intro` 등으로 정교화

### Phase 4: 케이스 면접용 리포트(임의·Phase 0 확인에 따라)

> Phase 1은 기본 완료 화면(`/interview-results/complete/`) 유용. 케이스 면접 특유의 평가 관점을 보여주고 싶어진 시점에 구현.

- [ ] 응시자 본인용 리포트(가설 구축 / 구조화 / 정량 / 전달 점수 표시)
- [ ] **기업용 리포트(company-custom-report)** 필요 여부 확인
  - 필요하면 `src/components/contents/company-custom-report/company6/` 신설
  - `get-company-component.ts`에 `case 'company6'` 추가
  - `'company-report': true`를 helper에 설정
- [ ] dbt / BigQuery 리포트의 필요 여부(후반의 본격 운영 페이즈)

### Phase 5: 후속(여러 질문 구성으로의 확장)

> 본 계획의 범위 밖. Phase 3까지에서 「1문항 완주」가 확인된 뒤 별도 계획으로 시작한다.

- [ ] 여러 질문 구성의 표현 방식 선정(Job 단위로 나열 / 1 Job 안에 여러 섹션)
- [ ] 업계별 질문 풀(컨설팅 / IB / 제조 / 종합상사) 추가
- [ ] 질문의 랜덤 출제 또는 응시자가 고르는 출제 방식 검토
- [ ] 질문별로 시간 제한을 달리하는 설계

### Phase 6: 테스트·PR·릴리스

- [ ] **테스트 추가(튜닝 페이즈에서 추가)**
  - [x] `company-custom-helper` 분기의 유닛 테스트 — 기존 vitest(8 tests)로 커버 완료
  - [ ] interview-forms config의 스냅숏 / 타당성 테스트(필요 시)
- [x] **PR 분할 전략**(custom-company-setup 스킬의 `pr-strategy.md` 참조)
  - [x] 계획서 PR — [#3859](https://github.com/company1/app1-frontend/pull/3859)(머지 완료)
  - [x] Frontend Seed + helper PR — [#3860](https://github.com/company1/app1-frontend/pull/3860)(머지 완료)
  - [x] 계획서 진척 반영 PR — [#3861](https://github.com/company1/app1-frontend/pull/3861)(머지 완료)
  - [x] Frontend 케이스 면접 사전 폼 PR — [#3862](https://github.com/company1/app1-frontend/pull/3862)(머지 완료)
  - [x] Backend YAML / 커스텀 프롬프트 PR — [app1-ai-backend #1569](https://github.com/company1/app1-ai-backend/pull/1569)(리뷰 중·Phase 1/2 일괄)
  - [ ] (임의·후속) Frontend 커스텀 리포트 PR
- [ ] **검증**
  - [x] Backend 로컬: `simulate_interview_config`로 YAML 로드 확인 — pass
  - [ ] Backend 로컬: `start_dialogue`로 AI 지원자 대화 완주(튜닝 시 실시)
  - [ ] Frontend 로컬: company6 Company로 전체 플로우(Backend 배포 후)
  - [ ] 검증 환경: company6 사업 측에 접속 경로를 공유

---

## 영향 범위 요약(참고 맵)

| 영역 | 신규 작성(실적) | 기존 수정(실적) | 기존 활용 |
| --------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------- |
| Backend YAML | `config.company6.yaml` / `feedback/company6/` / `interview_summary/custom/company6/` / **`sections/case_followup_gap/`(새 섹션)** / `prompts/ja/status/case_followup_gap_{start,ing}.company6.yaml` | `interview_summary/main.py`의 `CUSTOM_COMPANIES` 등록 | 기존 YAML 스키마 / `start_applicant_followup_gap` / `ing_applicant_followup_gap` 템플릿 |
| Frontend helper | (없음) | `company-custom-helper.ts`에 company6 설정 추가 | `CUSTOM_COMPANIES_CONFIG`의 틀 |
| Frontend Seed | (없음) | `companies.json` / `jobs.json`에 Seed 추가(`interviewUrl: /interview/custom/company6`, `interviewSetupUrl: /interview-forms/company6-case-interview-v1`, `interviewEndUrl: /interview-results/complete/`) | Company / Job 스키마 |
| Frontend 화면 | `src/configs/interview-forms/configs/company6-case-interview-v1.config.ts` / `src/configs/applicant-summary/configs/company6-case-interview-v1.config.ts` | (없음) | **기존 `interview-forms` 설정 구동 아키텍처**(intro / textarea / timer 등의 component를 조합) |
| 음성 | (미대응·임의)`public/audios/custom/company6/` | (없음) | 기존 음성 전송 플로우 |
| 브랜드 식별(ServiceType) | **불필요**(Company 레벨에서 완결) | — | — |
| DB 스키마 | **추가 없이 완결** | (없음) | Companies / Jobs / Reports 계열을 그대로 유용 |

> **DB 스키마 추가는 원칙적으로 하지 않는 방침**: 시간 제한 값이 필요해진 경우에는 `Job`의 추가 컬럼보다 **helper or Job 커스텀 JSON으로 흡수**할 수 없는지를 먼저 검토한다(컬럼 추가는 MySQL/Aurora와 PostgreSQL/AlloyDB 양쪽에 반영해야 한다).

---

## ⚠️ 튜닝 항목 / 확인 사항(구현 후 조정 포인트)

> Phase 1~3의 구현은 **임시 설정값으로 완료**. 다음은 튜닝 페이즈에서 적절히 조정한다.

### Backend 프롬프트·대화 품질

- [ ] `start_applicant_followup_gap`의 `question_list` 1건의 문구 조정(「동네 카페의 매출을 2배로 만들려면 어떻게 하면 좋을까요」)
- [ ] `ing_applicant_followup_gap`을 거쳐 AI가 고르는 보완 관점의 질감 — 실제 대화 시뮬레이션에서 관찰하고, 필요하면 aspects_type을 `star` 이외로 전환하는 것을 검토
- [ ] AI 면접관의 거동 실관찰(공감형으로 흐르고 있지 않은지 / 사고 촉진형을 유지하고 있는지)
- [ ] 「저희 회사」「학창 시절」 등의 취업 활동 용어 잔류 확인·제거
- [ ] greeting / closing의 커스텀 필요 여부(필요하면 `config.company6.yaml`을 신규 작성)

### Frontend 폼

- [ ] 글자 수 제한(100~2000자)의 최종 확정
- [ ] 인트로 카피 조정
- [ ] intro를 표준 컴포넌트에서 `custom/company6/case-interview-intro` 등의 전용 제작 컴포넌트로 격상할지
- [ ] 메모 입력란 추가 필요 여부(「생각하면서 쓰기」 UX)

### 서비스 구조(향후 확장 시)

- [ ] 여러 질문 구성(여러 Job / 1 Job 안의 여러 섹션) 중 어느 쪽으로 맞출지
- [ ] `interviewScene`을 `student`로 계속 운용할지, `case_interview` 같은 새 씬을 추가할지

### 리포트 / 도착 화면

- [ ] 응시자용 리포트에서 케이스 면접 점수를 표시할지(현재는 기본 완료 화면)
- [ ] 기업용 리포트(사업자 측이 학생의 점수를 모아서 열람하는 용도)의 필요 여부

### 브랜딩·문구

- [ ] company6 측이 보이는 방식(OEM처럼 숨김 / 콜라보 표기 / company1 로고 표시)
- [ ] 동의 모달 문구·이용약관·개인정보 처리방침 URL(수령 후 `consent` 설정을 추가)
- [ ] 데모 환경에서 이용할 로고 / 배색

### 개인정보·컴플라이언스

- [ ] 데모 환경에서 다루는 것은 완전한 더미 데이터로 괜찮은지
- [ ] 녹화·녹음은 데모 범위에서 어떻게 다룰지(저장하지 않음 / 검증 환경 내 단기 저장)

### 데모 운영

- [ ] 데모를 보여줄 상대와 소구 포인트
- [ ] 최종 사용자(취업 준비생)에게 제공하는 방법(마이페이지 내 링크 / 캠페인 LP)
- [ ] 데모 환경의 배치(기존 검증 환경에 함께 올림 / 전용 환경)
- [ ] 데모 실시 시기의 목표

---

## 동작 확인 / 테스트 실시 방법

### Backend 로컬(app1-ai-backend)

> Phase 1 / Phase 2 완료 시에 각각 실행한다.

#### Step 1: YAML 로드 스모크 테스트

```bash
cd /Users/dev1/work/app1-ai-backend-2
python -m cli.local.simulate_interview_config.main \
    --scene=custom \
    --prompt-version=company6
```

**기대**:

- `해결 방법: YAML (interviews/custom/config.company6.yaml)`가 출력된다
- 섹션 구성(`case_followup_gap` 1섹션, `prompt_version: company6`)이 표시된다
- `model_name: gemini-2.5-flash-oidc`가 반영되어 있다
- `num_sections: 1`을 확인할 수 있다

#### Step 2: AI 지원자를 통한 실제 대화 시뮬레이션(튜닝 시 실시)

```bash
cd /Users/dev1/work/app1-ai-backend-2
python -m cli.local.start_dialogue.main \
  --use_ai_applicant \
  --persona-file prompt_applicant_case_interview.yaml \
  --llm-provider gemini \
  --scene custom \
  --prompt-version company6 \
  --save-dialogue-log .claude/logs/$(date +%Y%m%d_%H%M%S)_company6_dialogue_log.csv
```

**확인 관점**(데모 품질 체크):

- [ ] `case_followup_gap` 섹션이 정상적으로 진행된다
- [ ] start 프롬프트에서 주제 본체(「동네 카페의 매출을 2배로 만들려면?」)가 출제된다
- [ ] ing 프롬프트에서 `ing_applicant_followup_gap` 템플릿을 통해, 폼 답변에 없는 관점이 AI에 의해 동적으로 질문된다
- [ ] AI 면접관이 **사고 촉진**(전제 확인·분해 유도·추가 질문)을 한다
- [ ] 「저희 회사」「학창 시절」 등의 **취업 활동 용어가 면접관 발화에 나오지 않는다**
- [ ] 편향으로 이어지는 질문이 나오지 않는다
- [ ] 도착 시 요약 / 피드백이 정상 생성된다

### Frontend 로컬(본 리포지토리)

Backend 커스텀이 머지·배포되면:

- [ ] `/sign-in` → company6 모집 선택 → **interview-forms(인트로 → 카페 매출 문제 textarea)**의 전 과정 동작 → `/generating-applicant-summary/company6-case-interview-v1` → `/interview/custom/company6`(AI 면접) → `/interview-results/complete/` 도착
- [ ] 폼 완주 후 `completionUrl: /generating-applicant-summary/company6-case-interview-v1`로 전환된다
- [ ] AI 면접의 `case_followup_gap` 섹션이 폼 답변을 토대로 한 보완 질문을 반환한다
- [ ] 기존 기업(company31 / company5 / COMPANY19 등)에 회귀가 없을 것

---

## 관련 문서 / 참조

- 선례: [`docs/work/plan/2026/20260429-company5-university-interview-planning.md`](docs/work/plan/2026/20260429-company5-university-interview-planning.md)
- `CLAUDE.md`(멀티 브랜드 대응 개요)
- `.claude/skills/custom-company-setup/`(커스텀 기업 설정의 규약·체크리스트·PR 전략·검증 방법)
- `.claude/skills/frontend/`(컴포넌트 설계 규약 / Hook 테스트 필수)
- `.claude/skills/prisma/`(Seed 추가·스키마 변경 시의 규약)
- `.claude/api-integration.md`
- `.claude/deployment-infrastructure.md`
- `docs/work-guidelines.md`(작업 기록 규칙)
- 고객 사이트: company6(운영: 주식회사 company6)

---

## 다음 액션(튜닝 페이즈)

1. **Backend PR [#1569](https://github.com/company1/app1-ai-backend/pull/1569) 리뷰 → 머지 → 배포**
2. 배포 후 로컬 및 검증 환경에서 **`start_dialogue`를 통한 AI 지원자 대화 시뮬레이션**을 실시해 케이스 면접의 대화 품질을 관찰
3. 관찰 결과에 따라 다음을 순차 튜닝:
   - `start` 프롬프트의 주제 문구
   - `ing_applicant_followup_gap`을 거쳐 AI가 고르는 보완 관점의 질감
   - 폼 글자 수 상한 / 각종 카피
4. 필요에 따라 greeting / closing의 커스텀 프롬프트 추가
5. company6 측에 접속 경로를 공유해 데모 실시
