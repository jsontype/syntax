# company5 주식회사 / 대학 입시 면접 데모 환경 - 계획 수립

작성일: 2026-04-29
최종 갱신: 2026-05-05
상태: **🎉 Phase 1~4(코드 구현) 완료 + dev 환경 E2E 실주행 확인 완료** — 5섹션 구성·고등학생용 인사(greeting_high_school)까지 반영 완료. dev 환경에서 `strength → weakness → gakuchika → company_motivation → career_vision_student` 5개 섹션 순서대로 19턴 완주(`is_finished` → `/interview-results/complete/` 도착까지)를 확인 완료. 남은 것은 운영 작업(로컬 수동 회귀 확인·company5에 접속 경로 공유)과 필요 시 리포트 UI 재구현뿐

## 진행 로그

| 날짜 | 진행 | 관련 PR / 브랜치 |
| --- | --- | --- |
| 2026-04-29 | 계획서 작성·초판 머지 | `docs/company5-university-interview-planning` |
| 2026-04-29 | 계획서를 데모 환경 구축 전제로 재구성해 추기 | PR #3838(머지 완료) |
| 2026-04-29 | **Phase 1 Frontend Seed 등록 완료** — `company5` Company / Job(`/interview/trial` 임시 설정, `/interview-results/complete/` 도착)을 development/production에 추가 | **PR #3840(머지 완료)** |
| 2026-04-29 | **Phase 1 Backend YAML 초기 세트 완료**(`app1-ai-backend`) — `company31`(company31)을 템플릿으로 `company5` 커스텀 설정 작성(model_name은 `gemini-2.5-flash-oidc`, prompt_version은 v2) | **app1-ai-backend [#1560](https://github.com/company1/app1-ai-backend/pull/1560)(머지 완료)** |
| 2026-04-29 | **Backend 로컬 스모크 테스트 & AI 지원자 대화 시뮬레이션 완료**(Step 1 / Step 2) — 3개 섹션 전부 통과·클로징까지 완주 확인. **취업 활동 용어 잔류 등 4종의 튜닝 항목을 Phase 2에 추기** | **app1-frontend [#3843](https://github.com/company1/app1-frontend/pull/3843)(머지 완료)** |
| 2026-04-29 | **Phase 1 Frontend 구현의 부족분을 모두 보완** — Job에 `applicantIdLabel: '수험 번호'` + 짝 설정 `interviewSetupUrl: /interview-setup/enter-name-with-applicant-id`, `validation-rules.config.ts`에 company5 규칙(반각 영숫자 1~50자), `CUSTOM_COMPANIES_CONFIG`에 최소 구성 엔트리를 추가 | **app1-frontend [#3845](https://github.com/company1/app1-frontend/pull/3845)(머지 완료)** |
| 2026-04-29 | **Phase 1 완료 ⇒ Phase 2/3 착수 동시 병행 전개**(옵션 B / C / A를 PR 3개로 병렬)| app1-frontend [#3847](https://github.com/company1/app1-frontend/pull/3847) / [#3848](https://github.com/company1/app1-frontend/pull/3848) / app1-ai-backend [#1561](https://github.com/company1/app1-ai-backend/pull/1561) |
| 2026-04-29 | **PR1(B) `interviewUrl`을 Backend 커스텀으로 전환** — `/interview/trial` → `/interview/custom/company5` | **app1-frontend [#3847](https://github.com/company1/app1-frontend/pull/3847)(머지 완료)** |
| 2026-04-29 | **PR2(C) 대학 측 담당자용 리포트 UI 추가**(응시자용은 기본 complete 화면, `company-report: true`, AI 경고 배너 설치) | **app1-frontend [#3848](https://github.com/company1/app1-frontend/pull/3848)(머지 완료)** |
| 2026-04-29 | **PR3(A) 대학 입시 맥락 커스텀 프롬프트 + 고등학생 페르소나 추가** — `ing_university_entrance.{,v2}.yaml`을 신설하고 company5 프롬프트 6개 / 섹션 설정 3개 / 고등학생 페르소나 1개를 작성 | **app1-ai-backend [#1561](https://github.com/company1/app1-ai-backend/pull/1561)(머지 완료)** |
| 2026-04-29 | **AI 지원자 대화 시뮬레이션(고등학생 페르소나)으로 품질 확인 완료** — 「본교」「고교 시절」「학업 계획」 등 모든 취업 활동 용어 제거를 확인, 문부과학성 방침에 맞는 데모 품질을 달성 | 로컬 CLI 검증 |
| 2026-04-29 | **🎉 PR 8개 전부 머지 완료** — company5 대학 입시 데모 환경 구축 완료. 남은 태스크는 Backend 배포 → E2E 확인 → company5에 접속 경로 공유 | — |
| 2026-05-04 | **5섹션 구성으로 재조정** — Backend의 섹션 구성을 opening / strength / weakness / gakuchika / company_motivation / career_vision_student / closing의 5섹션(+ opening / closing)으로 변경. 프런트 E2E spec도 맞춰 수정. | app1-ai-backend [#1584](https://github.com/company1/app1-ai-backend/pull/1584)(머지 완료) / app1-frontend [#3890](https://github.com/company1/app1-frontend/pull/3890)(머지 완료, `66dbcf893`) |
| 2026-05-04 | **고등학생용 인사 섹션 `greeting_high_school` 신설** — Backend에서 「성함과 고등학교명을 알려 주시겠습니까」를 묻는 독립 섹션으로 분리. 프런트 측도 `GreetingTemplateKey`에 `'high_school'`을 추가하고 `CUSTOM_COMPANIES_CONFIG.company5.customInterviewer`에서 interviewer 1, 2에 할당. | app1-ai-backend [#1588](https://github.com/company1/app1-ai-backend/pull/1588)(머지 완료) / app1-frontend [#3892](https://github.com/company1/app1-frontend/pull/3892)(머지 완료, `256270ef3`) |
| 2026-05-05 | **dev 환경에서 E2E 실주행 확인 완료** — company5 × 고등학생 페르소나로 `strength → weakness → gakuchika → company_motivation → career_vision_student` 5개 섹션 순서대로 **19턴 완주**(ai-backend #1584의 동작 확인 체크리스트 「3회째 시점에 19턴 완주」와 일치). `is_finished` 감지 후 `/interview-results/complete/[sessionId]`로 자동 navigation되어 complete 화면에 도착하는 것까지 확인. | app1-frontend `npm run e2e:trace` / E2E_AUTH_JOB_CODE=company5 |

---

## 개요

### 관계자와 구도

- **company5 주식회사**(https://www.company5.example/)
  - 대학 대상 컨설팅 기업. 학생 모집 지원·입시 전략·조사 분석·크리에이티브 제작·시스템 개발을 담당.
  - 자체 미디어 「대학 뉴스 미디어」을 운영하며 대학 입시 제도 동향을 발신.
  - **당사(company1 / app1)에서 본 포지션**: 판매 채널 / 공동 제안 파트너.
- **최종 고객 후보**: company5가 지원하는 대학군(학부 입시의 종합형 선발·학교 추천형 선발 = 연내 입시를 운영하는 대학).
- **시장 동인**: 문부과학성은 **레이와 9년도(2027년 봄 입학)부터 연내 입시에서 면접 필수화**하는 방침. **2026년 6월**에 레이와 9년도 실시 요항 본문이 공표될 예정. company106는 **2028년도** 전면 실시를 전제로 둔다.

### 본 계획의 목적

**company5가 대학(최종 고객 후보)에게 데모로 제시할 수 있는 AI 면접 환경을 app1 플랫폼 위에 구축한다.**

데모를 통해 다음을 체험하게 한다.

1. 문부과학성 방침에 맞는 대학 입시용 면접 플로우(연내 입시의 종합형·학교 추천형)
2. 다면적·종합적 평가 리포트 출력
3. 기존 AI 면접 플랫폼에 「company5가 다루는 대학군」을 어떻게 올릴 수 있는지에 대한 실감

### 구현 방침(중요)

- **`ServiceType`(브랜드) 확장이 아니라 `CUSTOM_COMPANIES_CONFIG` 등록(Company 레벨 추가)으로 진행한다.**
  - 로고 / 파비콘 / 레이아웃 그룹 / thank-you 브랜드판 추가는 **불필요**.
  - 기존 브랜드(service1 등) 아래에 「company5」를 하나의 커스텀 기업으로 등록하는 것이 기존 스킬이 상정하는 표준 패턴.
- **커스텀 레벨: 당분간 「풀」 상정**(custom-result / section-custom-summary-report까지).
  - 데모의 임팩트를 위해 대학 측에 「자교의 입시 플로우에 어울리는 UI」를 보여주고 싶다.
  - 기존 패턴(company28 / company10 / company7 / company11 / company2 등)을 답습.
- **Backend(app1-ai-backend)와 Frontend(app1-frontend) 양쪽에 커스텀 기업 설정이 필요.** 본 리포지토리는 frontend이지만 backend 측 태스크도 체크리스트로 관리한다.
- **법령 대응(합리적 배려 UI / 5년 보관 / 본인 확인 / 변조 내성 / 공정성 대시보드)은 데모 범위 밖**. 본격 전개 페이즈에서 별도 계획으로 시작한다.

### 문부과학성 방침 요약(연구 자료에서 요점 발췌)

상세는 `~/work/output/research/20260429_문부과학성_대학입시면접_AI면접요건정리.md` 참조. 본 계획서는 같은 자료의 §4 「질문 항목 요건」과 §5 「리포트 요건」을 요건으로 참조한다.

| 항목 | 요점 |
| --- | --- |
| 대상 선발 구분 | 학부의 **종합형 선발(구 AO)**과 **학교 추천형 선발(구 추천)** = 연내 입시 |
| 필수화 일정 | 레이와 9년도(2027년 봄 입학)부터 면접 필수 / 이미 실시 중인 대학에 2년 유예 / **2026년 6월**에 실시 요항 본문 공표 예정 / **2028년도** 전면 실시 전제 |
| 인정되는 평가 방법 | 면접 / 구두시험 / 디베이트 / 집단 토론 / 프레젠테이션 / 소논문 / 실기 |
| 형식의 독립성 | 「면접에서 교과 지식을 묻지 않을 것」 요청. 학력적 내용과 비학력적 내용을 분리해 질문 |
| 형해화 대책 | 공정성·기록성·다면성의 증적. **AI화의 최대 가치는 여기(기록·채점 근거·감사 가능성)** |
| 법령상 전제 | **AI 자동 합불 판정 불가**(최종 결정은 교수회 / 입시위원회) / 합리적 배려 기록 / 시험 문제 원칙적 공표(학교교육법 시행규칙 제172조의 2) |

> **데모에서 이 모두를 풀 구현할 필요는 없다.** 「문부과학성 방침에 대응한 질문 항목과 리포트 구조로 되어 있다」는 것을 보여주는 범위로 좁힌다(후술 Phase 2·3).

### 본 계획의 범위 밖

- 본격 운영에 필요한 법령 대응(합리적 배려 UI / 5년 변조 내성 보관 / 본인 확인 / 부정 감지 / 정보 공표 발췌 / 공정성 대시보드) → 데모 후 본격 전개 계획에서 별도 수립
- 집단 면접·집단 토론·프레젠테이션·디베이트 전 모드 대응 → 데모에서는 개별 면접을 보여주고 집단 계열은 본격 전개 페이즈
- 개별 대학의 AP(어드미션 폴리시) 연동 설계 → 파일럿 계약 후 대학 단위로 실시
- 상세 설계(컴포넌트 분할안, props 설계, API 스키마안)와 구현 자체

---

## 전제 정리(기존 구조와의 접점)

### `CUSTOM_COMPANIES_CONFIG`의 틀(Frontend)

`src/utils/company-custom-helper.ts`에서 다음을 선언적으로 설정할 수 있다(기존 패턴).

| 설정 항목 | 의미 | 대학 입시 맥락에서의 용도 |
| --- | --- | --- |
| `customInterviewer` | 면접관 커스텀 인사 | 「○○대학입니다. 오늘 잘 부탁드립니다」 등 |
| `interviewTypeLabel` | 「면접」→「면담」 등의 라벨 치환 | 「면접」 그대로 가능. 「기업」→「대학」 등은 별도 검토 |
| `applicantIdLabel` | 지원자 ID 표기 | 「수험 번호」 |
| `consent` | 동의 모달 문구·이용약관·개인정보 처리방침 | 대학용 버전 |
| `resultPageConfig` | 도착 화면 문구 | 「면접 수고하셨습니다」 등 |
| `feedbackEnabled` | 피드백 리포트 여부 | 데모에서는 ON |

### Job 레벨에서 가질 수 있는 설정

`Job.interviewScene` / `Job.interviewUrl` / `Job.allowQueryOverride` / `Job.applicantIdLabel` 등으로 **스키마 추가 없이** 잡 단위 조정이 가능.

**매핑안**:
- **Company = company5**(데모에서는 company5 자체를 Company 1건으로 등록)
- **Job = 입시 전형**(학부·학과·선발 구분의 조합. 예: 「○○대학 / 문학부 / 종합형 선발」)

> 본격 전개 시에는 **Company = 개별 대학**으로 할 가능성이 높지만, **데모에서는 「company5」를 Company 1건으로 등록하고 그 아래에 여러 가상 대학 / 가상 학부를 Job으로 나열하는 구성**으로 충분히 기능한다.

### Backend(app1-ai-backend)의 접점

custom-company-setup 스킬에 따르면:

| 파일 | 역할 |
| --- | --- |
| `app/yaml/interviews/custom/config.company5.yaml` | 메인 면접 설정 |
| `app/yaml/feedback/company5/` | 피드백 설정(7개 파일) |
| `app/yaml/interview_summary/custom/company5/` | 요약 설정(2개 파일) |
| `app/services/interview_summary/main.py` | `CUSTOM_COMPANIES` 등록 |
| `app/types/interview_sections.py` | `START_STATUS_LIST` / `END_STATUS_LIST` 갱신(필요할 때만) |
| `app/yaml/sections/greeting/config.company5.yaml` | 커스텀 인사 설정 |
| `app/yaml/sections/closing/config.company5.yaml` | 커스텀 클로징 설정 |

### 문부과학성 요건 중 데모에서 「보여줄」 범위

| 문부과학성 요건 | 데모에서 보여줄지 | 보충 |
| --- | --- | --- |
| Q1~Q12 질문 템플릿(§4.2) | ◯ 데모의 핵심 | 개별 면접 1세션에서 Q1·Q2·Q3·Q5·Q6을 중심으로 진행 |
| 학과별 질문 풀 전환 | △ 1개 학과분만 | 예: 인문계를 임시로 준비해 선택지로 표시 |
| probing 자동 생성 | △ 기존 구현에 얹을 수 있는 범위에서 | 기존 AI 면접 엔진의 동작을 활용 |
| 전 모드 대응(집단·토론·프레젠테이션) | × | 데모는 개별 면접만 |
| AP 연동 가중치 | × | 본계약 후의 주제 |
| Section 0~9 리포트 구조(§5.1) | ◯ 데모의 핵심 | 응시자용·대학 측용 양면으로 보여준다 |
| 루브릭(§5.3) | ◯ | 표준 루브릭을 그대로 구현 |
| 2단계 채점(AI + 교원 리뷰) | △ 「AI 점수는 참고」 라벨만은 넣는다 | UI상의 확정 플로우까지는 만들지 않는다 |
| 합리적 배려 UI / 로그 | × | 본격 전개 페이즈 |
| 5년 변조 내성 보관 | × | 본격 전개 페이즈 |
| 본인 확인·부정 감지 | × | 본격 전개 페이즈 |
| 정보 공표용 발췌 | × | 본격 전개 페이즈 |
| 공정성 대시보드 | × | 본격 전개 페이즈 |

---

## TODO 관리

### Phase 0: 데모 요건 확정

- [ ] **데모 범위·운용 전제 확정**(후술 「⚠️ 미확정 / 확인 사항」을 일괄 히어링)
  - [ ] 데모에서 보여줄 선발 구분(종합형 / 학교 추천형 중 어느 쪽을 메인으로)
  - [ ] 데모에서 보여줄 학부·학과 계열(가상의 1~2개 학과로 좁히는 전제로 괜찮은지)
  - [ ] 데모를 보여줄 상대(대학의 입시과·경영층·ICT 부서 등)와 소구 포인트
  - [ ] 데모 환경의 URL / 배치(기존 검증 환경에 함께 올릴지 전용 환경인지)
- [ ] **요건 정의서 발행**
  - [ ] `docs/requirements/YYYYMMDD_company5-university-interview-demo.md`를 작성
  - [ ] 문부과학성 연구 자료 §4·§5의 해당 부분을 데모 요건으로 옮겨 적기
  - [ ] 데모 범위 밖(법령 대응·전 모드 등)을 명시하고 본격 전개에서 별도 수립한다는 취지를 기재
- [ ] **2026년 6월 레이와 9년도 실시 요항 공표 후의 차분 반영 프로세스 정의**

### Phase 1: company5 Company 등록(Backend / Frontend 공통)

> custom-company-setup 스킬의 「신규 작성 플로우」에 따라 구현한다.

#### Backend(app1-ai-backend) — ✅ 초기 세트 완료([PR #1560 머지 완료](https://github.com/company1/app1-ai-backend/pull/1560))

- [x] `app/yaml/interviews/custom/config.company5.yaml`을 신규 작성(`company31`을 템플릿으로 3섹션 구성: company_motivation / gakuchika / career_vision_student)
- [x] `app/yaml/feedback/company5/` 아래 7개 파일을 신규 작성(`company31`을 전면 유용)
- [x] `app/yaml/interview_summary/custom/company5/` 아래 2개 파일을 신규 작성(`company31`을 유용)
- [x] `app/services/interview_summary/main.py`의 `CUSTOM_COMPANIES`에 `company5`를 등록(`company68-hd`와 `company21` 사이에 알파벳순 삽입)
- [x] `model_name`을 전체 5곳 모두 `gemini-2.5-flash-oidc`로 변경(`company39`의 선행 사례를 따름)
- [x] `prompt_version`을 options 3개 섹션에서 `v2`로 변경(gemini-2.5-flash 최적화 버전 활용)

> **데모는 public(기본)의 greeting / closing을 그대로 이용하는 방침**이므로 `app/types/interview_sections.py`의 `START_STATUS_LIST` / `END_STATUS_LIST` 갱신은 본 페이즈 대상 밖.

#### Frontend(app1-frontend = 본 리포지토리)

##### DB / Seed — ✅ 등록 완료(PR #3840 머지 완료)

> 기업 마스터·모집 마스터의 **DB 반영용 Seed**. `prisma/seeds/{development,production}/data/` 아래를 편집한다.

- [x] `prisma/seeds/{development,production}/data/companies.json`에 company5 Company를 추가(PR #3840)
- [x] `prisma/seeds/{development,production}/data/jobs.json`에 데모용 Job 추가(PR #3840 + 본 PR) — **현재 1건만**. 학부·학과 × 선발 구분 추가는 Phase 2에서
  - [x] `Job.interviewScene`: `student`(Backend 커스텀 전환 후에도 유지)
  - [x] `Job.interviewUrl`: `/interview/custom/company5`로 전환 완료([PR #3847 머지 완료](https://github.com/company1/app1-frontend/pull/3847))
  - [x] `Job.interviewEndUrl`: `/interview-results/complete/`(완료 화면만)
  - [x] `Job.allowQueryOverride`: `true`
  - [x] 기간: 2026-04-29 ~ 2028-03-31(레이와 10년도 전면 실시까지 계속 가동)
  - [x] `Job.applicantIdLabel`: `'수험 번호'`(본 PR에서 추가)
  - [x] `Job.interviewSetupUrl`: `/interview-setup/enter-name-with-applicant-id`(applicantIdLabel과의 짝 설정, 본 PR에서 추가)

##### 설정값 / Custom Config — ✅ 최소 구성으로 등록 완료

> 애플리케이션 코드 측의 **기업별 커스텀 동작 설정**. `src/utils/company-custom-helper.ts`의 `CUSTOM_COMPANIES_CONFIG` + `validation-rules.config.ts`로 제어. custom-result / section-custom-summary-report 등의 UI 계열 컴포넌트는 Phase 3에서 추가할 예정.

- [x] `src/utils/company-custom-helper.ts`의 `CUSTOM_COMPANIES_CONFIG`에 `company5`를 추가(**최소 구성**: boolean 7개 항목 모두 false / true 기본값 상당, custom report 계열은 Phase 3에서 활성화)
- [x] `src/configs/enter-name/validation-rules.config.ts`에 `company5` 검증 규칙을 추가(수험 번호: 반각 영숫자 1~50자)
- [ ] custom-result / section-custom-summary-report 등의 UI 추가와 동시에 `feedback-report` / `company-report` 등의 boolean 플래그를 true화(Phase 3에서 실시)
- [ ] 고객 측 이용약관·개인정보 처리방침 URL 수령 후 `consent` 설정을 추가
- [ ] `resultPageConfig` 커스터마이즈 필요 여부는 Phase 3의 리포트 설계와 함께 판단

### Phase 2: 대학 입시용 면접 콘텐츠(문부과학성 Q1~Q12 기반)

> Backend YAML의 질문 템플릿을 문부과학성 방침에 맞춰 정비한다. Frontend 측은 기존 질문 렌더링 플로우를 유용.

- [ ] **`src/types/interview-scene.ts` 검토**
  - [ ] 기존 `student`로 흡수할 수 있는지, `university_entrance`를 신설할지 판단
  - [ ] 신설하는 경우 기존 `ServiceType` 이용 지점을 빠짐없이 수정
- [x] **질문 템플릿(Backend YAML)**
  - [x] 처음에는 3섹션 구성으로 구축([PR #1560 머지 완료](https://github.com/company1/app1-ai-backend/pull/1560))한 뒤 **5섹션 구성**(strength / weakness / gakuchika / company_motivation / career_vision_student. + opening / closing)으로 재조정([app1-ai-backend #1584 머지 완료](https://github.com/company1/app1-ai-backend/pull/1584), 프런트 E2E는 [app1-frontend #3890 머지 완료](https://github.com/company1/app1-frontend/pull/3890)로 맞춰 수정)
  - [x] **Q1 자기소개**는 `greeting_high_school`(후술, 성함과 고등학교명을 묻는다)이 겸하는 구성으로 확정
  - [ ] 임의로 Q4(동아리 활동) / Q9(어려움 극복 경험) / Q12(응시자의 질문)를 포함 — 5섹션 구성에서는 gakuchika 안에 흡수. 추가 섹션은 불필요하다고 판단
  - [x] **형식 독립성**: Q7(구두시험)은 본 데모에 포함하지 않아, 학력적 내용과 비학력적 내용을 분리하라는 문부과학성 요청을 충족
  - [ ] 각 질문에 「관점」「예상 시간」을 YAML 주석으로 명시 — **현재는 팀별 주석만 있음. 상세 메타는 미추기**
  - [x] 대학 입시 맥락에 맞춘 **커스텀 프롬프트**(`prompt_version: company5`) 작성 완료([PR #1561 머지 완료](https://github.com/company1/app1-ai-backend/pull/1561))
- [x] **면접관의 인사·유도 문구**
  - [x] `app/yaml/sections/greeting_high_school/config.v1.yaml`: 「성함과 고등학교명을 알려 주시겠습니까」를 묻는 독립 섹션으로 신설([app1-ai-backend #1588 머지 완료](https://github.com/company1/app1-ai-backend/pull/1588)). 당초 상정한 `greeting/config.company5.yaml`이 아니라 범용 고등학생용 인사 섹션으로 구현하는 방침으로 변경
  - [x] 프런트 측도 `GreetingTemplateKey`에 `'high_school'`을 추가하고, `CUSTOM_COMPANIES_CONFIG.company5.customInterviewer`에서 interviewer 1, 2에 `greetingTemplate: 'high_school'`을 할당([app1-frontend #3892 머지 완료](https://github.com/company1/app1-frontend/pull/3892)). 질문 음성 `public/audios/shared/question/{female,male}/high_school.wav`도 같은 PR에서 배치
  - [ ] `app/yaml/sections/closing/config.company5.yaml`: 대학 입시 맥락의 마무리 문구 — **미작성(현재는 default closing으로 문제없이 동작. 데모 품질을 높일 때 추가 검토)**
  - [ ] `src/types/interviewers.ts`의 `GREETING_BASE` 플레이스홀더 「기업명」을 「대학명」으로 다룰 수 있는지 확인·수정 — `greeting_high_school` 경로에서는 `TEMPLATE_ORGANIZATION_MAP`에서 「성함과 고등학교명」을 직접 출력하므로 당분간 불필요
- [ ] **학과 계열 전환(임의)**
  - [ ] 데모에서 보여줄 학과 계열(인문계 1개로 충분한지, 이공계도 준비할지)을 Phase 0에서 확정한 뒤, 대응하는 질문 풀을 Q3·Q5·Q7에서 전환할 수 있도록 YAML을 분기

#### 🔧 튜닝 항목(2026-04-29 실제 대화 시뮬레이션 결과 피드백)

> Step 2(`start_dialogue` AI 지원자 대화)를 실행한 결과, 데모 품질 면에서 개선해야 할 부분을 관찰. 실제 대화 로그: `app1-ai-backend/.claude/logs/20260429_101838_company5_dialogue_log.csv`

##### 면접관(Virtual Human) 발화의 **취업 활동 용어 제거** — 최우선

실제 대화에서 나온 취업 활동 맥락의 발언을 대학 입시 맥락으로 치환한다. `prompt_version: company5`용 커스텀 프롬프트를 각 섹션에 작성해 대응.

| 관찰된 취업 활동 용어 | 대학 입시용 치환안 | 해당 섹션 |
| --- | --- | --- |
| 「저희 회사에 지원한 이유를 말씀해 주세요」 | 「**본교(○○대학) / 본 학부**에 지원한 이유를 말씀해 주세요」 | `company_motivation` |
| 「다른 회사와 비교해 저희 회사에만 있다고 느끼는 점은 무엇입니까」 | 「**다른 대학**과 비교해 본교를 선택한 이유는 무엇입니까」 | `company_motivation` |
| 「학창 시절 가장 힘을 쏟은 일에 대해 말씀해 주세요」 | 「**고교 시절**에 가장 힘을 쏟은 **탐구 학습·주요 활동**에 대해 말씀해 주세요」 | `gakuchika` |
| 「장래에 어떤 인물이 되고 싶습니까」 | 「**입학 후 어떤 학업 계획**을 생각하고 있습니까」「**졸업 후 진로**에 대한 구상을 말씀해 주세요」 | `career_vision_student` |

- [x] `app/yaml/sections/company_motivation/config.company5.yaml` 신규 작성([PR #1561 draft](https://github.com/company1/app1-ai-backend/pull/1561))
- [x] `app/yaml/sections/gakuchika/config.company5.yaml` 신규 작성(위와 같음)
- [x] `app/yaml/sections/career_vision_student/config.company5.yaml` 신규 작성(위와 같음)
- [x] `app/yaml/prompts/ja/status/{section}_{start,ing}.company5.yaml` 6개 파일 신규 작성(위와 같음) — 「저희 회사」→「본교」, 「학창 시절」→「고교 시절」, 「장래에 어떤 인물이」→「학업 계획 / 진로」
- [x] `app/yaml/interviews/custom/config.company5.yaml`의 `prompt_version`을 모든 options에서 `v2` → `company5`로 전환(위와 같음)

##### AI 지원자 페르소나의 **대학 입시(고등학생) 대응**

실제 대화에서는 `prompt_applicant_2.yaml`(○○대학 미디어사회학부의 **대학생 / 취업 준비생** 페르소나)이 사용되어 답변이 대학 입시 맥락과 어긋남.

- [x] `cli/local/start_dialogue/perosonas/prompt_applicant_high_school_1.yaml` 신규 작성([PR #1561 draft](https://github.com/company1/app1-ai-backend/pull/1561))
  - **고등학교 3학년** 설정(도립 ○○고등학교 / ○○대학 문학부 지망 / 종합형 선발 / 탐구 학습: 지역 커뮤니티와 다문화 공생)
- [ ] 필요에 따라 이과 지망 / 예술계 지망의 추가 베리에이션
- [ ] 테스트 실시 방법 문서(본 계획서 §동작 확인)의 `--persona-file` 권장값을 고등학생 페르소나로 갱신

##### 호칭의 데모 실행 시 설정

CLI의 기본값 `applicant_family_name="스즈키"`가 그대로 사용되어 페르소나 이름(「젠키 겐타로」)과 어긋남.

- [ ] 테스트 실시 방법 문서에 `--applicant-family-name` 지정 예를 추기(운영상으로는 Frontend 측에서 응시자 이름을 전달하므로 Backend 수정은 불필요)

##### feedback / summary 프롬프트 본문의 대학 입시 맥락화

`feedback_competency.yaml` 등의 데모용 예문에 「꽃집 아르바이트」「손님」 등 취업 활동 맥락이 포함되어 있다. 피드백 생성 시 LLM의 출력 품질에 영향을 줄 가능성이 있다.

- [ ] `app/yaml/feedback/company5/feedback_competency.yaml`의 데모 예문을 **고등학생의 탐구 학습·동아리 활동·과외 활동** 예로 교체
- [ ] `app/yaml/feedback/company5/feedback_concreteness.yaml` 위와 같음
- [ ] `app/yaml/feedback/company5/feedback_improvements.yaml` 위와 같음
- [ ] `app/yaml/feedback/company5/feedback_example_answers.yaml` 위와 같음
- [ ] `app/yaml/interview_summary/custom/company5/summary.yaml`의 「취업 활동 축」「타사 지원 현황」 등을 대학 입시 맥락으로 치환(「지원 이유」「병행 지원 대학 현황」 등)

##### Q1 자기소개 섹션의 취급

실제 대화에서는 `greeting_public`이 「성함과 현재 소속을 말씀해 주세요」를 겸하고 있어 Q1 자기소개로 기능하고 있다.

- [ ] **데모에서는 이대로**(greeting_public이 Q1을 겸하는 구성) 문제없음을 확인
- [ ] 본격 운영 시 Q1을 독립 섹션으로 분리할 필요가 있는지는 Phase 6(후속)에서 재검토

### Phase 3: 대학 입시용 리포트(응시자용 / 대학 측용)

> 문부과학성 연구 자료 §5 「Section 0~9」를 참고해 데모에서 보여줄 범위로 좁혀 구현.

- [x] **응시자 본인용 리포트** — 데모는 **기본 완료 화면(`/interview-results/complete/`)을 유용**하는 방침으로 확정
  - 합불을 표시하지 않고 제출 기능도 없으므로 문부과학성의 「AI 자동 판정 불가」 요청을 충족
  - `'feedback-report': false` 설정 완료
  - 대학 입시다운 커스텀 도착 화면이 필요해지는 단계에서 `custom-result/company5`를 다시 도입할 예정
- [~] **대학 측 담당자용 리포트(company-custom-report)** — [PR #3848(머지 완료)](https://github.com/company1/app1-frontend/pull/3848)에서 한 번 구현했으나, 이후 방침 정리로 `src/components/contents/company-custom-report/company5/` 및 `src/components/contents/custom-result/company5/`는 **현재 코드베이스에서 삭제 완료**(`'company-report': false`). **app1 측에서 필요해진 시점에 재구현하는 방침**으로 확정. 당분간은 기본 complete 화면을 유용하는 단순한 구성으로 데모 가능
  - 재구현하는 경우의 체크 항목(보류):
    - [ ] `src/components/contents/company-custom-report/company5/` 신규 작성(company11 패턴 답습)
    - [ ] `src/components/contents/company-custom-report/get-company-component.ts`에 `case 'company5'` 추가
    - [ ] `'company-report': true`를 helper에 설정
    - [ ] 제목 「대학 입시 면접 리포트」 + AI 경고 배너(Section 7 합불 판정 지원 대응)
    - [ ] 피드백 리포트 / 전사 탭 전환
- [x] **데이터 구조** — `UserCompetency` / `SessionEvaluation`(JSON)으로 표준 루브릭을 표현할 수 있음을 Backend PR #1560에서 확인 완료(DB 스키마 추가 없음)

### Phase 4: 데모 시나리오 정비·동작 확인

- [x] **E2E 자동 테스트** — company5 × 5섹션 × 고등학생 페르소나의 multi-turn 대화 spec 정비 완료 + dev 환경에서 실주행 확인 완료
  - [x] `src/e2e/specs/flows/companies/company5/company5-interview.spec.ts`(5섹션 구성)
  - [x] `src/e2e/flows/companies/company5/company5.flow.ts`（page object）
  - [x] `src/e2e/voice-gen/sample/script-applicant-multi-turn-company5.yaml`(고등학생 페르소나 「가토 렌(company1고등학교 3학년)」의 대본)
  - [x] **dev 실주행 결과(2026-05-05)**: `strength: 3 turns / weakness: 4 turns / gakuchika: 4 turns / company_motivation: 4 turns / career_vision_student: 3 turns`(합계 18 + opening 1 = **19턴**)로 `is_finished` 감지 → `/interview-results/complete/[sessionId]` 도착까지 확인
- [x] **동작 확인 시나리오(dev 환경·자동 E2E 경유)** — company5 Company × 데모용 Job에서 `/sign-in` → `/interview-setup/enter-name-with-applicant-id` → 면접(5섹션) → `/interview-results/complete/`까지의 전 과정을 E2E로 확인 완료(2026-05-05)
- [ ] **동작 확인 시나리오(수동·회귀용)**
  - [x] 응시자 본인용 리포트 확인 — 기본 complete 화면 유용 방침이므로 대상 밖
  - [~] 대학 측용 리포트 확인 — Phase 3에서 삭제 완료·재구현 시 대응
  - [ ] 기존 기업(company28 등)이 **회귀하지 않는** 것을 확인
- [ ] **데모용 더미 데이터**
  - [ ] 가상 대학(2~3건) / 학부·학과(3~5건) / 선발 구분(종합형·학교 추천형) Seed — **현재 jobs.json에 company5 1건만**. 데모 규모에 따라 추가 판단
  - [ ] 샘플 면접 세션(이미 「면접 완료」 상태로 보기 좋은 답변을 가진 것)을 1건 준비
- [ ] **데모용 URL 정비**
  - [ ] 검증 환경에 company5용 접속 경로를 정비
  - [ ] company5가 고객 미팅에서 열 수 있는 URL / ID / PW를 발급
- [ ] **데모 설명 자료**(필요에 따라)
  - [ ] 문부과학성 방침 → 당사 프로덕트의 어느 화면이 대응하는지에 대한 대응표
  - [ ] 데모 범위와 데모 범위 밖의 명시(본격 전개에서 가능한 것의 로드맵)

### Phase 5: 테스트·PR·릴리스

- [~] **테스트 추가**
  - [~] custom-result의 Storybook + Chromatic — 응시자용은 기본 complete 화면을 유용하므로 불필요
  - [~] section-custom-summary-report의 Storybook + Chromatic — Phase 3 삭제에 따라 대상 밖(재구현 시 추가)
  - [ ] `company-custom-helper` 분기의 유닛 테스트 — `src/utils/__tests__/company-custom-helper.test.ts`에 company5 케이스 미추가(필요에 따라 추기)
  - [x] greeting 템플릿 분기의 유닛 테스트 — `src/types/__tests__/interviewers.test.ts`에 company5 × high_school 테스트 6건 추가 완료([PR #3892](https://github.com/company1/app1-frontend/pull/3892))
  - [x] E2E spec — Phase 4 참조
- [x] **PR 분할 전략**(custom-company-setup 스킬의 `pr-strategy.md` 참조)
  - [x] Backend YAML 초기 세트 PR(app1-ai-backend [#1560 머지 완료](https://github.com/company1/app1-ai-backend/pull/1560))
  - [x] Frontend Seed PR(app1-frontend [#3840 머지 완료](https://github.com/company1/app1-frontend/pull/3840))
  - [x] Frontend helper PR(`CUSTOM_COMPANIES_CONFIG` 추가 + `applicantIdLabel` / 수험 번호화)(app1-frontend [#3845 머지 완료](https://github.com/company1/app1-frontend/pull/3845))
  - [x] Frontend `interviewUrl` 전환 PR(app1-frontend [#3847 머지 완료](https://github.com/company1/app1-frontend/pull/3847))
  - [x] Frontend 대학 측 담당자용 리포트 UI PR(app1-frontend [#3848 머지 완료](https://github.com/company1/app1-frontend/pull/3848)) — 이후 방침 정리로 구현은 삭제 완료
  - [x] Backend 커스텀 프롬프트 + 고등학생 페르소나 PR(app1-ai-backend [#1561 머지 완료](https://github.com/company1/app1-ai-backend/pull/1561))
  - [x] Frontend 계획서 진행 로그·테스트 절차 PR(app1-frontend [#3843 머지 완료](https://github.com/company1/app1-frontend/pull/3843))
  - [x] Backend 5섹션 구성 재조정 PR(app1-ai-backend [#1584 머지 완료](https://github.com/company1/app1-ai-backend/pull/1584))
  - [x] Frontend E2E 5섹션 구성 추종 PR(app1-frontend [#3890 머지 완료](https://github.com/company1/app1-frontend/pull/3890))
  - [x] Backend `greeting_high_school` 신설 PR(app1-ai-backend [#1588 머지 완료](https://github.com/company1/app1-ai-backend/pull/1588))
  - [x] Frontend `greeting_high_school` 프런트 대응 PR(app1-frontend [#3892 머지 완료](https://github.com/company1/app1-frontend/pull/3892))
- [x] **검증**(본 계획서의 「동작 확인 / 테스트 실시 방법」 섹션 참조)
  - [x] **Backend 로컬**: `simulate_interview_config`로 YAML 로드 확인 → `start_dialogue`로 AI 지원자 대화 시뮬레이션 완주 확인 완료
  - [x] **Frontend E2E(자동·dev 실주행)**: 5섹션 구성 multi-turn spec을 dev 환경에서 실주행해 **19턴 완주 → complete 도착**을 확인 완료(2026-05-05)
  - [ ] **Frontend 로컬(수동)**: company5 Company로 전체 플로우 수동 통과 확인(기존 기업의 회귀 확인이 주목적)
  - [ ] **검증 환경**: company5에 접속 경로를 공유(Backend 배포 완료·남은 것은 URL / ID / PW 발급뿐)

### 후속 페이즈(본 계획 범위 밖. 별도 계획으로 시작)

- 법령 대응(합리적 배려 UI / 5년 변조 내성 보관 / 본인 확인 / 부정 감지 / 정보 공표 발췌 / 공정성 대시보드)
- 집단 면접·집단 토론·프레젠테이션·디베이트 전 모드 대응
- AP 연동(대학·학부 단위로 AP 텍스트 → 질문·관점 가중치 생성)
- 대학원 입시용 확장(연구 계획서 대조·전공 구두시험·지도 교수 매칭)
- 파일럿 대학 계약 후 Company = 개별 대학으로의 구조 이행(필요 시)

---

## 영향 범위 요약(참고 맵)

| 영역 | 신규 작성 | 기존 수정 | 기존 활용 |
| --- | --- | --- | --- |
| Backend YAML | `config.company5.yaml` / `feedback/company5/` / `interview_summary/custom/company5/` / 필요 시 `greeting`·`closing` | `interview_summary/main.py`의 `CUSTOM_COMPANIES` 등록 | 기존 YAML 스키마 |
| Frontend helper | (없음) | `company-custom-helper.ts`에 company5 설정 추가 | `CUSTOM_COMPANIES_CONFIG`의 틀 |
| Frontend Seed | (없음) | `companies.json` / `jobs.json`에 Seed 추가 | Company / Job 스키마 |
| Frontend 화면 | `custom-result/company5/` / `section-custom-summary-report/company5/` | `get-company-component.ts` 등록 | 기존 custom-result / section-custom-summary-report의 틀 |
| 음성 | (필요 시)`public/audios/custom/company5/` | (없음)| 기존 음성 전송 플로우 |
| 브랜드 식별(ServiceType) | **불필요**(Company 레벨에서 완결) | — | — |
| DB 스키마 | (원칙적으로 없음)| (최대한 피함)| Companies / Jobs / Reports 계열을 그대로 유용 |

> **DB 스키마 추가는 원칙적으로 하지 않는 방침**: 기존 `JSON` 컬럼과 `Company`/`Job`의 유연한 설정으로 흡수한다. 부득이한 경우에는 MySQL(Aurora) / PostgreSQL(AlloyDB) 양쪽에 반영해야 한다.

---

## ⚠️ 미확정 / 확인 사항

### 데모 전체

- [ ] 데모를 보여줄 상대와 소구 포인트(대학 입시과 / 경영층 / ICT 부서에 따라 보여주는 방식이 달라짐)
- [ ] 데모 환경의 배치(기존 검증 환경에 함께 올림 / 전용 환경)
- [ ] 데모 실시 시기의 목표(**2026년 6월 레이와 9년도 실시 요항 공표 전후**에 맞출지)

### 서비스 구조

- [ ] **「Company = company5」 / 「Job = 가상 대학 × 학부·학과 × 선발 구분」** 매핑으로 진행해도 되는지
- [ ] 본격 전개 시의 구조(Company = 개별 대학)로의 이행 이미지를 이번에 어디까지 고려할지

### 면접 콘텐츠

- [ ] 데모에서 보여줄 선발 구분(종합형 / 학교 추천형 중 어느 쪽을 메인으로)
- [ ] 데모에서 보여줄 학과 계열(인문계 1개로 충분한지, 이공·의치약 등도 준비할지)
- [ ] Q7(구두시험)을 데모에 포함할지(「학력 시험 보완」 맥락을 보여주고 싶은 경우에만)
- [ ] 「기업명」 플레이스홀더 → 「대학명」 치환 로직의 구현 위치 방침

### 리포트

- [ ] 응시자 본인용 리포트에서 합불을 암시하지 않는 방침으로 확정해도 되는지
- [ ] 대학 측용 리포트에서 「AI 점수는 참고」 표기를 어느 정도 강하게 내세울지
- [ ] Section 5 근거 에비던스(발화 원문 + 시각)를 기존 구현으로 표현할 수 있는지

### 브랜딩·문구

- [ ] company5가 대학에 제시할 때 **당사(company1 / app1)가 보이는 방식**(OEM처럼 숨김 / 콜라보 표기 / company1 로고 표시)
- [ ] 동의 모달 문구·이용약관·개인정보 처리방침(대학용 버전)의 URL 입수처
- [ ] 데모 환경에서 이용할 로고 / 배색(company5의 지정이 있는지)

### 개인정보·컴플라이언스(데모 범위)

- [ ] 데모 환경에서 다루는 것은 완전한 더미 데이터로 괜찮은지
- [ ] 녹화·녹음은 데모 범위에서 어떻게 다룰지(저장하지 않음 / 검증 환경 내 단기 저장)
- [ ] **본격 전개 시의 법령 대응(합리적 배려 / 5년 보관 / 본인 확인 등)은 별도 계획으로 분리하는 전제로 괜찮은지**

### 일정·운영

- [ ] 파일럿 대학 후보의 유무
- [ ] 2026년 6월 공표되는 레이와 9년도 실시 요항에 따른 요건 차분 반영 프로세스
- [ ] PR 분할 단위·코드 리뷰 체제(기존 app1 팀과 연계)

---

## 동작 확인 / 테스트 실시 방법

> Backend 커스텀 설정(`config.company5.yaml` 외)의 **로컬 동작 확인**에 사용하는 CLI 커맨드. `app1-ai-backend` 리포지토리에서 실행한다.
> 참조: [`cli/local/README.md`](https://github.com/company1/app1-ai-backend/blob/main/cli/local/README.md)

### 중요한 전제: scene / prompt_version 조회 방식

`InterviewConfigResolver`는 **`app/yaml/interviews/{scene}/config.{prompt_version}.yaml`** 규칙으로 파일을 조회한다. 이번에 작성한 `app/yaml/interviews/custom/config.company5.yaml`을 사용하려면 다음을 지정한다.

- `--scene=custom`
- `--prompt-version=company5`

### Step 1: YAML 로드 스모크 테스트(경량·권장)

`simulate_interview_config`로 **DB 접속 없이** YAML이 깨지지 않았는지를 사전에 감지한다. 처음에 반드시 실행한다.

```bash
cd /Users/dev1/work/app1-ai-backend-2
python -m cli.local.simulate_interview_config.main \
    --scene=custom \
    --prompt-version=company5
```

**기대 결과**:
- `해결 방법: YAML (interviews/custom/config.company5.yaml)`가 출력된다
- 섹션 구성(`company_motivation` / `gakuchika` / `career_vision_student`)이 YAML로 표시된다
- `model_name: gemini-2.5-flash-oidc`가 반영되어 있다

**FileNotFoundError**가 나오는 경우 YAML 경로나 파일명이 잘못된 것이다.

### Step 2: AI 지원자를 통한 실제 대화 시뮬레이션

`start_dialogue`에서 AI 지원자 모드를 사용해 company5 커스텀 면접을 끝까지 진행하고 대화 로그를 CSV로 저장한다.

```bash
cd /Users/dev1/work/app1-ai-backend-2
python -m cli.local.start_dialogue.main \
  --use_ai_applicant \
  --persona-file prompt_applicant_2.yaml \
  --llm-provider gemini \
  --scene custom \
  --prompt-version company5 \
  --save-dialogue-log .claude/logs/$(date +%Y%m%d_%H%M%S)_company5_dialogue_log.csv
```

**주요 옵션**:

| 옵션 | 용도 |
| --- | --- |
| `--use_ai_applicant` | AI 지원자 모드(자동 응답 생성) |
| `--persona-file` | 지원자 페르소나(`cli/local/start_dialogue/perosonas/` 아래) |
| `--llm-provider` | `gemini`(기본) / `gpt` |
| `--scene` | `custom`(company5 커스텀을 사용하는 경우 고정) |
| `--prompt-version` | `company5`(위와 같음) |
| `--save-dialogue-log` | 대화 로그 CSV 출력 위치 |

**확인 관점**(데모 품질 체크):

- [ ] 각 섹션(지원 동기 → 고교 시절의 탐구 → 학업 계획 / 진로)이 순서대로 진행되는지
- [ ] **Q7 구두시험은 나오지 않을** 것(학력적 내용을 분리하라는 문부과학성의 「형식 독립성」 요청)
- [ ] 편향으로 이어지는 질문(성별·국적·장애·경제 상황·가족 구성·종교 등)이 나오지 않을 것
- [ ] 「기업」「회사」「취직」 등의 취업 활동 용어가 겉돌지 않는지(v2 프롬프트를 사용하고 있으나, 문구는 다음 페이즈에서 대학 입시 맥락으로 재조정 예정)
- [ ] 도착 시 요약 / 피드백이 정상 생성되는지

### Step 3: Frontend에서의 엔드투엔드 확인(Backend 전환 후)

Frontend의 `Job.interviewUrl`을 `/interview/trial`에서 **`/interview/custom/company5`**로 전환한 뒤:

- `/sign-in` → company5 모집 선택 → 면접 플로우 → `/interview-results/complete/` 도착
- 기존 기업(company31 / company3 등)에 회귀가 없을 것

**※ Frontend Job의 `interviewUrl` 전환은 별도 PR**(Backend가 배포된 뒤 실시)

---

## 관련 문서 / 참조

- `CLAUDE.md`(멀티 브랜드 대응 개요)
- `.claude/skills/custom-company-setup/`(커스텀 기업 설정의 규약·체크리스트·PR 전략·검증 방법)
- `.claude/skills/frontend/`(컴포넌트 설계 규약)
- `.claude/skills/prisma/`(Seed 추가·스키마 변경 시의 규약)
- `.claude/api-integration.md`
- `.claude/deployment-infrastructure.md`
- `docs/work-guidelines.md`(작업 기록 규칙)
- 고객 사이트: https://www.company5.example/
- **문부과학성 요건 정리(사내 연구 자료)**: `~/work/output/research/20260429_문부과학성_대학입시면접_AI면접요건정리.md`
- 문부과학성 1차 자료:
  - [레이와 8년도 대학 입학자 선발 실시 요항](https://www.mext.go.jp/content/20250701-daigakuc_000010813_1.pdf)
  - [입학자 선발 실시 요항(목록)](https://www.mext.go.jp/a_menu/koutou/senbatsu/1346785.htm)

---

## 다음 액션

> Phase 1~4의 코드 구현은 완료(5섹션 구성·greeting_high_school 반영 완료). dev 환경의 E2E 실주행에서 19턴 완주 → complete 도착까지 확인 완료(2026-05-05). 남은 태스크는 고객용 접속 경로 정비와 로컬 수동 회귀 확인.

### 당면한 운영 태스크

1. **기존 기업(company28 등)의 회귀 확인** — company5 관련 추가 변경이 다른 기업에 부작용을 주고 있지 않은지
2. **Frontend 로컬에서의 수동 통과 확인**(임의) — E2E로 자동화되지 않는 육안 체크 관점(음성 품질·VRM 표시·UI 미세 조정) 확인
3. **company5에 접속 경로 공유**(URL / ID / PW 발급) — dev는 확인 완료이므로 검증 환경 URL을 고객에게 제시하는 단계

### 데모 품질을 높이는 경우의 추가 대응(임의)

- closing 커스텀(`app/yaml/sections/closing/config.company5.yaml`)을 추가해 대학 입시다운 마무리 문구로
- jobs.json에 여러 가상 대학·학부·선발 구분을 추가해 데모의 베리에이션 확대
- feedback / summary 프롬프트의 문면을 고등학생·대학 입시 맥락의 예문으로 교체(남은 태스크 Phase 2 §튜닝 항목 참조)

### 필요 시 재구현할 것

- 대학 측 담당자용 리포트 UI(`company-custom-report/company5/` 등) — app1 측에서 필요해진 시점에 재구현. Phase 3 참조
- 응시자용 커스텀 도착 화면(`custom-result/company5/`) — 위와 같음

### 참고 일정

- 문부과학성 「레이와 9년도 실시 요항」 공표(**2026년 6월**)를 향해 company5에 대한 데모 제시 준비를 계속
