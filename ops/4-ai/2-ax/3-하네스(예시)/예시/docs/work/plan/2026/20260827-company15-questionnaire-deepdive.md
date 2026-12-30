# company15(company15) 설문 심층 질문 AI 면접 구현 작업 기록

작성일: 2026-08-27
최종 갱신: 2026-08-27
상태: 구현 완료(frontend #5288 / backend #2074 모두 draft)·QA 소통 확인 대기

## 개요

- company15 주식회사(`company_code = company15`)용으로 "설문 심층 질문" 형식의 모집을 추가한다.
- 운영 가동 중인 `company1-questionnaire-v2` / COMPANY17(`company17`·PR #5073)과 같은 3단 파이프라인에 올린다:
  1. 사전 설문(폼 입력)
  2. 답변 요약화(applicant-summary)
  3. 요약을 바탕으로 AI 면접에서 심층 질문
- 비즈니스 측이 의뢰한 폼 설문(2문항)과 면접 심층 질문(3개 섹션):

| 폼 설문(2문항)                                      | → 요약화 → | 면접에서의 심층 질문(3개 섹션)                                                    |
| -------------------------------------------------------- | ------------ | -------------------------------------------------------------------------------- |
| ① 당사에서 해 보고 싶은 일, 해내고 싶은 것, 실현하고 싶은 것 | →            | **7 하고 싶은 일**(`job_expectation`) + **12 지원 동기**(`company_motivation`) |
| ② 이상적인 사회인상 / 이상적인 동료             | →            | **35【금융업계】신뢰 관계 구축**(`relationship`·신규/범용 금융)                  |

- 관련 Issue: 없음
- 템플릿 PR: #5073(COMPANY17 company17·frontend 설정만)

## 확정 파라미터

| 항목                                         | 값                                           |
| -------------------------------------------- | -------------------------------------------- |
| company_code                                 | `company15`                                   |
| job_code(questionGroupId와 일치시키는 운용) | `company15-questionnaire-v1`                  |
| interviewUrl(QA 등록용)                     | `/interview-forms/company15-questionnaire-v1` |
| interviewSetupUrl                            | 설정 없음(기본 정보는 폼 P1에서 청취)       |
| 요약 config / version                      | `company15-interview-v1` / `company15-v1`      |
| 면접 redirect                                | `/interview/custom/company15`                 |

**현황**: 코드상(frontend / backend)에 company15의 기존 구현은 없으므로 처음부터 작성한다. DB 등록(company/job)은 QA 환경에서 SQL로 병행 대응(seed 폐지·DB 일원화에 따라 seed가 아니라 SQL).

## TODO 관리

### Phase 1: frontend(app1-frontend·본 저장소) → 완료·draft PR #5288

- [x] `src/configs/interview-forms/configs/company15-questionnaire-v1.config.ts`(사전 설문 UI)
  - P1 기본 정보(성명/대학명/학부)
  - P2 당사에서 해 보고 싶은 일·해내고 싶은 것·실현하고 싶은 것(textarea·제한 없음)
  - P3 이상적인 사회인상 / 이상적인 동료(textarea·제한 없음)
- [x] `src/configs/applicant-summary/configs/company15-interview-v1.config.ts`(요약 생성 설정)
- [x] 품질 게이트(format / type-check / lint / test) 통과 ※pnpm이 동작하지 않아 수동 실행
- [x] PR 생성(draft #5288)

### Phase 2: backend(app1-ai-backend / 별도 저장소) → 완료·draft PR #2074

- [x] `app/yaml/interviews/custom/config.company15.yaml`(면접 3개 섹션 + opening/closing)
- [x] `app/yaml/applicant_summary/company15-v1/episode_extraction.yaml`(**공유 요약** 추출 + overview)
- [x] `app/yaml/sections/job_expectation_applicant/config.v1.yaml`(신규)
- [x] `app/yaml/sections/relationship_applicant/config.v1.yaml`(신규)
- [x] `app/yaml/prompts/ja/status/{job_expectation_applicant,relationship_applicant}_{start,ing}.yaml`(신규 4)
- [x] `app/yaml/prompts/ja/aspect/{job_expectation_applicant,relationship_applicant}.yaml`(신규 2·범용 금융)
- [x] `app/yaml/feedback/company15/`(7개 파일 | company17 클론, sections를 3개로 조정)
- [x] `app/yaml/interview_summary/custom/company15/`(config.yaml / summary.yaml | 클론)
- [x] `app/types/interview_sections.py`의 `STATUS_LIST` / `INTERVIEW_SECTIONS`에 2개 섹션 등록
- [x] `app/services/interview_summary/main.py`의 `CUSTOM_COMPANIES`에 `company15` 추가
- [x] 검증: isort/black/ruff 통과, `pytest tests/app/utils/yaml_loader/yaml_validation/` → 3659 passed / 210 skipped

### Phase 3: 운영(별도 대응·병행)

- [ ] QA DB에 company/job을 SQL로 등록(`companies.code=company15` / `jobs.code=company15-questionnaire-v1` / `interview_url=/interview-forms/company15-questionnaire-v1`)
- [ ] QA에서 소통 확인 → 운영 반영

## 구현 상세

### 변경 파일 목록(Phase 1)

- `src/configs/interview-forms/configs/company15-questionnaire-v1.config.ts` - 사전 설문(신규)
- `src/configs/applicant-summary/configs/company15-interview-v1.config.ts` - 요약 생성 설정(신규)

> config는 파일 추가만으로 등록되는 구조(`interview-forms/index.ts`의 `require` 로더 / applicant-summary도 동일). index 등의 편집은 불필요.

### 설계상의 판단

- **기본 정보 란**: 참조할 기존 구현(company15 독자 구현)이 없으므로, company17(#5073)을 답습해 성명/대학명/학부의 3개 항목으로 했다. 경력 채용 등의 요건이 나오면 조정.
- **enableEmbeddedQuestions: false**: 면접은 backend의 고정 토픽만. backend에 `questions/custom/company15`가 없으므로 embedded 생성은 500이 된다(company17 #5083의 교훈).
- **신뢰 관계 섹션**: company8의 `relationship`을 틀로 참조하지만, company8 고유의 DX 맥락이 남아 있으므로 **범용 금융 프롬프트를 신규 작성**(Phase 2).
- **공유 요약 방식(company17과의 차이)**: company17은 폼 답변을 섹션 이름별 카테고리로 분할해 각 섹션이 자기 재료만 잘라 받는다. company15는 의뢰대로 **2개 문항으로 하나의 공유 요약을 만들고, 3개 섹션 모두가 같은 요약을 참조**한다. `_get_applicant_info_for_section`(main.py)은 "섹션 이름이 요약의 키에 없으면 전체를 반환"하므로, 추출 카테고리(`aspiration` / `ideal_professional` / `overview`)를 **섹션 이름과 일치시키지 않는 것**으로 전 섹션 공유를 실현.
- **sections/{section}/config.v1.yaml이 필수(Phase 2의 발견)**: applicant 섹션은 `aspects_type` / `status_list` / `evaluation`을 정의하는 section config가 없으면 `aspects_manager`가 FileNotFoundError가 된다. 신규 2개 섹션분(`job_expectation_applicant` / `relationship_applicant`)을 작성. `company_motivation_applicant`는 기존.

## 테스트·확인 사항

### 개발 환경에서의 확인

- [ ] `?company_code=company15&job_code=company15-questionnaire-v1`로 설문 표시
- [ ] 답변 → 요약 생성 → `/interview/custom/company15`에서 면접 시작
- [ ] 면접에서 하고 싶은 일 / 지원 동기 / 신뢰 관계가 출제되고, 설문 답변을 바탕으로 심층 질문된다(backend 완료 후)

### 테스트 명령

```
# 품질 게이트(pr 스킬의 sh/quality-gate.sh 상당)
```

## 참조

- 템플릿 frontend PR: #5073(company17)
- backend 템플릿: `app/yaml/interviews/custom/config.company17.yaml` 외 company17 일체
- 금융/신뢰 관계 참조: `app/yaml/sections/relationship/config.company8.yaml`
