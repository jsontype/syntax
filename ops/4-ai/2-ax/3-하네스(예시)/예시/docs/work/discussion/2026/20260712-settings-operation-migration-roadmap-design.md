# 기업 설정 운영 이행 로드맵(seed/dump 폐지 후) 설계

- 날짜: 2026-07-12
- 상태: 팀 리뷰 대기
- 시각화 버전(리뷰용·1차 산출물): https://claude.ai/code/artifact/xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
- 관련: `docs/superpowers/specs/2026-07-09-seed-dump-retirement-design.md`(SP0·retire 브랜치상) / `docs/requirements/20260204-auto-submission-settings-requirements.md` / `docs/requirements/20260621-auto-submission-minutes-after-requirements.md` / app1 측 「모집 생성을 jobs.json으로 완전히 모으는 기본 설정 요건 정의」(서브 프로젝트 A)

## 배경 / 문제

기업 설정의 실태가 seed(JSON)·DB 직접 조작·관리 화면(web)의 3계통으로 분산되어 있어, seed→DB 덮어쓰기 사고와 환경 간 drift가 구조적 리스크가 되었다(최근에는 company18_v2 / company13의 운영 대응에서 실측). dev 환경에서 seed / dump(hourly `dump-master-data.ts` → `sync-master-data-pr.ts`를 통한 DB→JSON 자동 PR화)를 폐지하고, DB를 유일한 정본으로 한다.

seed 폐지는 **"seed만 쓰던 테이블의 쓰기 경로 공백"**을 만든다(예: `job_ats_configs`는 테이블·seed 쓰기 모두 기존에 있으나, 배치 `auto-submission.ts`는 DB를 참조하지 않고 하드코딩 그대로). 이 공백을 메우는 운영과, 관리 화면으로의 영구화가 이 로드맵의 대상이다.

## 서브 프로젝트 분할

| SP   | 내용                                                                        | 기한 감각                   | 상태                              |
| ---- | --------------------------------------------------------------------------- | -------------------------- | --------------------------------- |
| SP0  | seed/dump 폐지(안B: QA 포함 local 이외 제거)                               | 다음 주 중                  | 설계 완료·진행 중(PR1 검증 PASS) |
| SP1  | SQL 직접 변경 운영 skill(비즈니스 측 의뢰 → 대상 특정 → SQL 생성 → 실행 기록) | 다음 주 중(SP0과 동시에 필요) | 미착수·A1/A2 판단 필요            |
| SP2a | 자동 제출 설정의 DB화 + web UI                                       | 7/20 주에 dev 검증 시작     | 테이블 기존·배치 미참조           |
| SP2b | 지원자 ID 유효성 검사의 DB화(프리셋 + 라벨 DB 참조)             | 7/27 주~                    | 미착수·실측 필요                  |

## 설정의 3분류(스코프 경계)

1. **영구: SQL + 구현 대응**(관리 화면화하지 않는다는 판단): 설문 심층 질문(interview-forms 계열 라우트) / ES 심층 질문(embedded questions·applicant_info) / 커스텀 기업 설정(backend YAML 연동) / 섹션 마스터(seed CSV 구동)
2. **잠정: SQL(SP2가 UI화할 때까지)**: 자동 제출(job_ats_configs) / 지원자 ID 유효성 검사 / interviewUrl 전환·기간 연장 등 모집 속성 개별 변경
3. **UI 설정 완료**: 어젠다(job_interview_configs / sections) / 모집 기본 설정(interviewSetupUrl·applicantIdLabel·enableTutorial·interviewLimit 등)

SP1은 SP2 완료 후에도 **1의 영구 그룹을 위한 정규 수단으로 남는다**(잠정 그룹만 축소).

## 판단이 필요한 사항(tweak·상세와 확인 프롬프트는 Artifact 참조)

- **A1** SP1 skill의 형태와 운영 플로 — 추천: Claude Code skill(의뢰 템플릿→대상 특정→SQL 정형→실행 기록). 논점: 실행자 범위 / 운영 승인 플로 / 기록 보관처 / AlloyDB 접속 경로
- **A2** SP1 조작 카탈로그의 경계 — 3분류의 명문화와 초기 수록 범위. 카탈로그 외 의뢰를 받는 방법·기존 skill(interview-count-reset 등)과의 통합
- **A3** SP2a 요건 이원화 정리 — 20260204(days_after UI화) 선행을 추천, 20260621(minutes-after / PROJ-103)은 확장으로 나중에 추가. 남은 작업은 배치의 DB 참조화 → UI → 하드코딩 제거 순
- **A4** SP2b 프리셋 설계 — 기존 `src/configs/enter-name/validation-rules.config.ts`(default + 약 8개사, companyCode:scene 키 우선)를 프리셋 enum + 라벨 DB 참조로 집약. **실측이 설계의 전제**. scene 축과 `applicantIdLabel` 통합의 취급이 논점
- **A5** QA 환경의 설정 변경 수단 — SP0 안 B에 따라 QA도 seed 불가가 된다. QA용 승인 플로 경량화·SP2a dev 검증 데이터 투입·e2e any-job과의 정합

## 실행 순서

1. ~7/19: SP0 완수(PR1~3) + **SP1 정비**(공백 기간을 만들지 않는다)
2. 7/20 주: SP2a(배치의 DB 참조화 + UI) dev 검증 시작. 테스트 데이터 투입은 SP1 경유
3. 7/27 주~: SP2b(실측 → 프리셋 설계 → 구현)
4. 영구: SP1은 설문/ES 심층 질문·커스텀 기업 계열의 정규 수단으로 유지

## 기계적 작업(trust)

- `auto-submission.ts` 하드코딩 맵 제거(SP2a 완료 시)
- seed atsConfig 값과 DB 실제 값의 drift 확인 SQL(SP2a 이행 전)
- jobs.json / dump 배치 관련 코드 삭제(SP0 PR2/3)
- 기존 skill의 SP1 카탈로그 통합, operations 문서·비즈니스 측 의뢰 템플릿 공유
- SP2b 구현 후 `validation-rules.config.ts` 축소

## 다음 액션

1. Artifact를 팀에 공유하고 A1~A5의 답변을 회수(답변 템플릿은 Artifact 말미)
2. SP1의 설계·구현 계획(writing-plans) — A1/A2의 판단이 입력
3. SP2a의 구현 계획 — A3의 판단이 입력. 7/20 주부터 역산
