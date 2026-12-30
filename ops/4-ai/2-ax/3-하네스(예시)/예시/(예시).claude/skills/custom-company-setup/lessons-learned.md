# Lessons Learned(재발 방지책) - Custom Company Setup

구현 시 반드시 확인할 것. 과거의 지적·실패에서 배운 프로젝트 고유의 규칙 모음.

---

## COMPANY39 구현에서의 문제와 해결책

### 1. 음성 파일 확인 누락

- **날짜**: 2026-03-03
- **상황**: 커스텀 인사를 구현했지만 음성 파일 확인을 잊었다
- **원인**: 음성 파일 존재 확인이 체크리스트에 없었다
- **해결책**: `public/audios/custom/{company}/` 에 음성 파일이 있는지 확인
- **재발 방지책**: 커스텀 인사를 쓰는 경우, 음성 파일 확인을 체크리스트에 포함한다. 없으면 제작 요청이 필요

### 2. interview_sections.py 추가 누락

- **날짜**: 2026-03-03
- **상황**: 커스텀 상태를 사용했지만 `START_STATUS_LIST` / `END_STATUS_LIST` 에 추가되어 있지 않았다
- **원인**: 커스텀 상태명(`custom_greeting_{company}`, `custom_closing_{company}`) 등록 누락
- **해결책**: `interview_sections.py` 의 해당 리스트에 추가
- **재발 방지책**: 커스텀 상태를 쓰는 경우에는 반드시 `interview_sections.py` 갱신을 체크리스트에 포함한다

### 3. 소수파 패턴으로 구현

- **날짜**: 2026-03-03
- **상황**: closing 설정을 소수파 패턴(`name: custom/closing_{company}`)으로 구현
- **원인**: 기존 설정을 확인하지 않고 구현했다
- **해결책**: 다수파 패턴(`name: closing`, `prompt_version: {company}`)으로 변경
- **재발 방지책**: **판단이 헷갈리면 기존의 다른 모집 설정을 확인**해 기존 설계를 참고한다

### 4. 기업용 리포트 등록 누락

- **날짜**: 2026-03-03
- **상황**: 기업용 리포트에 평가 점수가 표시되어 버렸다
- **원인**: `get-company-component.ts` 에 기업이 등록되어 있지 않았다
- **해결책**: 커스텀 컴포넌트를 만들고 `get-company-component.ts` 에 등록
- **재발 방지책**: 기업용 리포트 커스텀은 `get-company-component.ts` 등록이 필요

### 5. 기존 확장 시 조사 없이 구현

- **날짜**: 2026-03-03
- **상황**: 기존 기업의 설정을 확장할 때, 기존 설정을 조사하지 않고 구현을 시작
- **원인**: 신규 생성과 기존 확장의 구분이 없었다
- **해결책**: 기존 설정 파일을 읽은 뒤 구현
- **재발 방지책**: **기존 확장인 경우 기존 구현 조사부터 시작**(곧바로 생성하지 않는다)

### 6. Seed 설정값의 기본값 설정 누락

- **날짜**: 2026-03-03
- **상황**: 실시 횟수 제한과 자동 제출 설정이 빠져 있었다
- **원인**: Seed 설정값 체크가 불충분했다
- **해결책**: 기본값 설정(100회/100일 후)
- **재발 방지책**: **Seed 설정값의 기본값**: 실시 횟수 제한과 자동 제출은 기본은 있음, 없으면 100회/100일 후 설정

### 7. 랜딩 화면의 불필요한 컴포넌트화

- **날짜**: 2026-03-04
- **상황**: 랜딩 화면의 문구 변경만을 위해 전용 컴포넌트를 생성(PR #3241)
- **원인**: 기존 랜딩 화면 패턴으로 대응 가능한지 검토하지 않았다
- **해결책**: 문구 변경뿐이라면 `/interview-results/submission/` 등의 변수 제어로 대응 가능
- **재발 방지책**: **랜딩 화면 커스텀 전에 확인**:
  1. 기존 패턴(complete/submission/report/history)으로 대응 가능한가?
  2. 문구 변경뿐이라면 `company-custom-helper.ts` 설정 추가로 대응 가능한가?
  3. UI 레이아웃 변경이나 독자 로직이 있는 경우에만 커스텀 컴포넌트 생성

### 8. applicantIdLabel 과 interviewSetupUrl 의 짝 설정 누락

- **날짜**: 2026-03-10
- **상황**: company13 의 Seed 설정에서 `applicantIdLabel: 'mypage id'` 를 설정했지만 `interviewSetupUrl` 을 설정하지 않았다
- **지적된 이유**: `applicantIdLabel` 이 있으면 지원자 ID 를 입력하는 셋업 화면으로 유도해야 한다. 기존의 다른 회사 설정(company31, company30, company135 등)을 확인했다면 이 패턴은 분명했다
- **올바른 방법**: `applicantIdLabel` 을 설정하는 경우, 반드시 `interviewSetupUrl: '/interview-setup/enter-name-with-applicant-id'` 도 세트로 설정한다
- **재발 방지책**:
  1. **관련된 설정값은 짝으로 확인**: applicantIdLabel ↔ interviewSetupUrl
  2. **기존의 유사 설정 참조**: 같은 패턴의 다른 회사 설정을 grep 으로 검색해 필요한 설정 항목을 확인
  3. Seed 설정 시에는 `applicantIdLabel` 이 있는 다른 회사의 설정을 템플릿으로 참고한다

### 9. interviewLimit 과 atsConfig 의 짝 설정 누락

- **날짜**: 2026-03-10
- **상황**: company13 의 Seed 설정에서 `interviewLimit: 3` 을 설정했지만 `atsConfig` 를 설정하지 않았다
- **지적된 이유**: 횟수 제한이 있으면 자동 제출 설정도 필요하다. 면접 완료 후 일정 기간이 지나면 리포트를 자동 제출하는 구조가 필요
- **올바른 방법**: `interviewLimit` 을 설정하는 경우, `atsConfig: { daysAfterMax: 1, daysAfterDefault: 7 }` 도 세트로 설정한다
- **재발 방지책**:
  1. **관련된 설정값은 짝으로 확인**: interviewLimit ↔ atsConfig
  2. 기본값은 `{ daysAfterMax: 1, daysAfterDefault: 7 }` 을 사용

### 10. 운영 Seed 의 job code 형식 오류

- **날짜**: 2026-06-11
- **상황**: company4-demo3/demo4 추가 시, 운영 jobs.json 의 job code 를 일반 기업 코드(`company4-demo3`)로 만들었다
- **지적된 이유**: 운영 seed 의 job code 는 `{companyCode}-{UUID}` 형식(예: `company4-demo2-00000000-0000-0000-0000-100000000018`). development 는 일반 코드로 괜찮지만 production 은 UUID 를 붙인 것이 맞다
- **올바른 방법**: production 의 job code 는 `uuidgen` 으로 생성한 소문자 UUID 를 붙인다. development 는 일반 기업 코드 그대로
- **재발 방지책**: Seed 추가 시에는 **환경별 code 형식 차이**를 기존 항목에서 확인한다(dev: 일반 / prod: UUID 포함)

---

## 일반적인 주의점

### 파일 배치 규칙

- 기업 고유 설정은 반드시 기업 코드명의 디렉터리/파일에 배치
- 공통 로직을 변경하는 경우, 기존 기업에 미치는 영향을 확인

### 명명 규칙

- 기업 코드: 케밥 케이스(`company39`, `company28`)
- v2 버전: 밑줄 구분(`company2_v2`)
- 커스텀 상태: `custom_greeting_{company}`, `custom_closing_{company}`

### 테스트 우선순위

1. CLI 대화 테스트(Backend 동작 확인)
2. 로컬 개발 환경에서의 면접 플로우 테스트
3. 검증 환경에서의 통합 테스트(다른 기업에 대한 영향 확인)

---

## 체크리스트 활용 요령

1. **구현 전**: checklist.md 를 열고 커스텀 레벨에 따른 필수 파일을 파악
2. **구현 중**: 각 파일을 만들 때 체크한다
3. **구현 후**: 모든 항목이 체크된 것을 확인한 뒤 PR 생성
4. **리뷰 시**: 체크리스트를 PR 설명문에 붙여 리뷰어가 확인하기 쉽게 한다
