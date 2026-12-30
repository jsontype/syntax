# 리포트 제출 기능 구현 작업

## 개요

AI 초기 전형 면접의 결과 리포트를 학생이 기업에 제출하는 기능의 구현 작업 기록.

## 관련 문서

- 요건 정의: `docs/requirements/20250512_report-submission-feature.md`

## 작업 시작일

2025-08-02

## 1. 요건 확인(`docs/requirements/20250512_report-submission-feature.md`)

### 주요 기능 요건

- AI 면접 결과 리포트를 학생이 기업에 제출하는 기능(entry 서비스 한정)
- 기본값으로 자동 제출(제출 누락 방지)
- 학생의 의사로 제출 여부 선택 가능
- 학생의 수동 제출 기능(submitted 상태)
- 제출 기한 관리(모집 ID별 이용 기간 준수)

### 리포트 제출 상태(3종류)

| 영어 값     | 일본어 표기 | 설명                                                     |
| ----------- | ---------- | -------------------------------------------------------- |
| `planned`   | 제출 예정   | 기본 상태, 기한에 도달하면 이 상태를 제출 완료로 취급 |
| `submitted` | 제출 완료   | 학생이 수동으로 제출을 완료한 경우(즉시 기업에 전송)         |
| `declined`  | 제출 안 함 | 학생이 제출을 원하지 않음                                   |

### 제출 규칙의 기본 전제

- 기업에 제출하는 것은 면접 리포트 1건뿐
- entry 서비스 한정 기능 - service1/service4/service2에서는 동작하지 않음
- 학생은 제출 기한까지 몇 번이든 면접을 다시 볼 수 있음
- 동시에 「제출 예정」이 될 수 있는 면접은 1건뿐(최신 면접이 자동으로 제출 대상)
- 수동 제출(submitted 상태)은 즉시 기업에 전송되며 취소 불가
- submitted 상태에서는 다른 상태로 변경 불가

## 2. 현재의 구현 상황

### 데이터베이스

- [x] `InterviewReport` 테이블에 `reportSubmissionState` 필드 추가
  - 타입: `ReportSubmissionState` enum(planned/submitted/declined)
  - 기본값: `planned`
- [x] `ReportSubmissionState` enum 정의(prisma/schema.prisma:124-128)
- [x] `UsagePeriod` 테이블(제출 기한 관리용)

### API

- [x] 리포트 제출 상태 조회·갱신 API
  - `GET /api/interview-report/[sessionId]/submission-state`
  - `POST /api/interview-report/[sessionId]/submission-state` (신규 작성용)
  - `PUT /api/interview-report/[sessionId]/submission-state` (갱신용)
  - 구현 위치: `src/app/api/interview-report/[sessionId]/submission-state/route.ts`
- [x] 신규 면접 실시 시 상태 자동 변경 로직
  - 면접 리포트 작성 시(POST)에 다른 「제출 예정」을 「제출 안 함」으로 자동 변경
  - entry 서비스 한정으로 동작

### 프런트엔드 - ✅ 완료

- [x] 제출 상태 자동 갱신 hook(entry 서비스 한정)
  - `src/components/contents/interview-screen/hooks/use-auto-update-submission-states.hook.ts`
  - entry 서비스 이외에서는 early return으로 처리를 건너뜀
- [x] 면접 완료 시의 분석 처리 hook(entry 서비스 한정 대응)
  - `src/components/contents/interview-screen/hooks/use-request-feedback-analytics.hook.ts`
  - interviewSummaryAPI를 entry 서비스에서만 호출하도록 수정
- [x] 제출 상태를 관리하는 hook(React Hooks 패턴 수정 완료)
  - `src/components/contents/feedback-history/hooks/use-report-submission-state.hook.ts`
  - `src/components/shared/history-row/hooks/use-report-submission-state.hook.ts`
  - 동적 sessionId 문제 해결(hook 파라미터를 고정하고 API 호출 시에 동적 sessionId 사용)
- [x] 이력 화면의 제출 상태 표시·변경 기능(완전 대응)
  - `src/components/shared/history-row/history-row.tsx` - 태그 표시
  - `src/components/contents/feedback-history/feedback-history.tsx` - 상태 변경 모달
  - 초록 태그: planned/submitted, 회색 태그: declined
  - 양방향 상태 변경 기능(planned ⇔ declined)
- [x] 면접 결과 화면의 「제출 예정 동영상」 표시
  - `src/components/contents/result/result.tsx`

### 면접 목록 화면의 기능 확장

- [x] 기한 내 상태 변경 기능(드롭다운 메뉴에서 「제출 대상으로 변경」)
  - 구현 위치: `feedback-history.tsx`의 `handleConfirmChangeTarget`
  - 완료: `declined` → `planned` 변경 구현 완료
- [x] 신규 면접 실시 시 상태 자동 변경 로직
  - [x] 최신 면접을 「제출 예정」으로, 나머지를 「제출 안 함」으로 자동 변경
  - [x] entry 서비스 한정으로 동작하도록 제한
- [x] 수동 제출 대상 변경 기능 확장
  - [x] 「제출 예정」⇔「제출 안 함」 양방향 변경
  - [x] 다른 「제출 예정」을 자동으로 「제출 안 함」으로 변경
  - [x] React Hooks 패턴 위반 수정(동적 sessionId 문제 해결)
- [x] 수동 제출 기능 구현
  - [x] 「제출하기」 버튼 추가(planned/declined → submitted)
  - [x] 제출 확인 모달 구현
  - [x] submitted 상태에서의 상태 변경 금지(삭제만 가능)

## 3. 구현 TODO

### Phase 1: 면접 목록 화면 확장(우선도: 높음) - ✅ 완료

- [x] 신규 면접 실시 시 상태 자동 변경 API 구현
  - [x] 면접 리포트 작성 시에 다른 「제출 예정」을 「제출 안 함」으로 변경
  - [x] entry 서비스 한정 대응
- [x] `src/components/contents/feedback-history/feedback-history.tsx` 수정
  - [x] 양방향 상태 변경 기능(「제출 예정」⇔「제출 안 함」)
  - [x] React Hooks 패턴 위반 수정(useReportSubmissionState의 동적 sessionId 문제)
  - [x] API 변경 대응(POST → PUT)
- [x] `src/components/shared/history-row/history-row.tsx` 수정
  - [x] 「제출 예정」→「제출 안 함」 변경 버튼 추가(드롭다운 메뉴 대응 완료)

### Phase 2: 기업용 기능(우선도: 낮음)

- [ ] 기업 측 리포트 열람 API 설계·구현
- [ ] 지각 제출 표시 기능
- [ ] 리포트 일괄 다운로드 기능

### Phase 3: 테스트 구현(우선도: 낮음)

- [ ] 단위 테스트
  - [ ] 제출 상태 관리 hook 테스트
  - [ ] API 엔드포인트 테스트
- [ ] 통합 테스트
  - [ ] 제출 선택 → 상태 변경 → 자동 제출 플로우

## 4. 기술적 주의점

### 데이터베이스

- 제출 시각 기록용 필드 추가 필요
- 기한 판정을 위한 인덱스 추가 검토

### 프런트엔드

- 제출 상태 갱신은 낙관적 업데이트 검토
- 기한 임박 알림은 실시간 갱신 불필요(화면 표시 시의 판정으로 충분)
- 복수 면접의 상태 변경 시에는 다른 면접에 미치는 영향을 명확히 표시

### 백엔드

- 중요: 신규 면접 작성 시에 다른 「제출 예정」을 자동 변경하는 로직 구현
- 기본적으로 planned/declined 상태만 사용
- 기한 도달 시의 상태 자동 변경은 불필요(planned 상태 그대로 기업 측에서 제출 완료로 취급)

## 5. 향후 작업 순서(권장)

1. Phase 1: 면접 목록 화면 확장(사용자 경험의 핵심 부분)
2. Phase 2 & 3: 기업용 기능과 테스트(품질 향상)

## 6. 관련 파일 목록

### 요건 정의

- `docs/requirements/20250512_report-submission-feature.md`

### 데이터베이스

- `prisma/schema.prisma` - 스키마 정의

### API

- `src/app/api/interview-report/[sessionId]/submission-state/route.ts` - 제출 상태 API

### 프런트엔드

- `src/components/contents/interview-screen/hooks/use-auto-update-submission-states.hook.ts` - 제출 상태 자동 갱신 hook(entry 서비스 한정)
- `src/components/contents/interview-screen/hooks/use-request-feedback-analytics.hook.ts` - 면접 완료 시의 분석 처리 hook
- `src/components/contents/result/result.tsx` - 면접 결과 화면
- `src/components/contents/feedback-history/feedback-history.tsx` - 면접 목록 화면
- `src/components/shared/history-row/history-row.tsx` - 이력 행 컴포넌트
- `src/components/shared/history-row/hooks/use-report-submission-state.hook.ts` - 제출 상태 hook

### 기타

- `docs/api/database/er-diagrams.md` - ER 다이어그램
- `docs/work-guidelines.md` - 작업 가이드라인
- `docs/QA/20250802_report-submission-qa.md` - QA·테스트 케이스
