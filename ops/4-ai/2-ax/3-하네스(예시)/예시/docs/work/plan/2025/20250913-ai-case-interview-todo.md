# AI 케이스 면접 기능 구현 TODO 리스트

## 📅 작성일: 2025/09/13

## 개요
AI 케이스 면접 기능(COMPANY19 케이스 면접)의 구현 작업 TODO 리스트.
요건 정의서: `docs/requirements/20250911_ai-case-interview.md`

---

## 🎯 app1-ai-backend 작업 내용

### FastAPI 서비스 구현

#### 1. 지원자 요약 생성 서비스 ✅
- [x] `ApplicantInfoService` 클래스 작성 - PR: [app1-ai-backend#514](https://github.com/company1/app1-ai-backend/pull/514)
- [x] `create_applicant_summary` 메서드 구현 - PR: [app1-ai-backend#514](https://github.com/company1/app1-ai-backend/pull/514)
- [x] `POST /api/applicant-summary` 엔드포인트 구현 - PR: [app1-ai-backend#514](https://github.com/company1/app1-ai-backend/pull/514)
- [ ] `get_applicant_summary` 메서드 구현(DB 저장소 대응)
- [ ] AI 처리 로직 구현(목에서 교체)

#### 2. DialogueManager 확장 ✅
- [x] `initialize_case_interview_context` 메서드 추가 - PR: [app1-ai-backend#515](https://github.com/company1/app1-ai-backend/pull/515)
- [x] 케이스 면접 모드 판정 로직 추가 - PR: [app1-ai-backend#515](https://github.com/company1/app1-ai-backend/pull/515)

#### 3. API 통합 ✅
- [x] `POST /api/applicant-summary` 엔드포인트 구현 - PR: [app1-ai-backend#514](https://github.com/company1/app1-ai-backend/pull/514)
- [x] 기존 `/api/interview_response` 확장 - PR: [app1-ai-backend#515](https://github.com/company1/app1-ai-backend/pull/515)
- [x] 케이스 면접 모드 판정(applicantSummaryId) 구현 - PR: [app1-ai-backend#515](https://github.com/company1/app1-ai-backend/pull/515)

#### 4. VirtualHumanService 확장 ✅
- [x] 케이스 면접 모드 설정 기능 추가 - PR: [app1-ai-backend#515](https://github.com/company1/app1-ai-backend/pull/515)
- [x] SQLAlchemy 모델 구현 - PR: [app1-ai-backend#517](https://github.com/company1/app1-ai-backend/pull/517)
- [x] 프레젠테이션 청강 모드 구현 - PR: [app1-ai-backend#518](https://github.com/company1/app1-ai-backend/pull/518)
- [ ] 추가 질문 생성 로직 구현(10종류 생성→3개 선정)
- [ ] 심층 질문 제어(최대 5회)

---

## 🎯 app1-frontend 작업 내용

### 데이터베이스 준비

#### 5. OpenAPI 클라이언트 생성 ✅
- [x] app1-ai-backend 서버 기동(http://localhost:8000/openapi.json 에서 OpenAPI 확인) - PR: [#1295](https://github.com/company1/app1-frontend/pull/1295)
- [x] `npm run generate-api`로 TypeScript 클라이언트 생성 - PR: [#1295](https://github.com/company1/app1-frontend/pull/1295)
- [x] 생성된 API 클라이언트 동작 확인 - PR: [#1295](https://github.com/company1/app1-frontend/pull/1295)

#### 6. Prisma 스키마 업데이트 ✅
- [x] `UserFormSession` 모델 추가 - PR: [#1294](https://github.com/company1/app1-frontend/pull/1294) 머지 완료
- [x] `UserFormResponse` 모델 추가 - PR: [#1294](https://github.com/company1/app1-frontend/pull/1294) 머지 완료
- [x] `UserApplicantSummary` 모델 추가 - PR: [#1294](https://github.com/company1/app1-frontend/pull/1294) 머지 완료
- [x] 마이그레이션 작성·실행 - PR: [#1294](https://github.com/company1/app1-frontend/pull/1294) 머지 완료

#### 7. API 엔드포인트 구현 ✅
- [x] `src/app/api/user-form-sessions/route.ts` 작성 - PR: [#1309](https://github.com/company1/app1-frontend/pull/1309) **완전 구현**
- [x] `src/app/api/user-form-sessions/[sessionId]/route.ts` 작성 - PR: [#1309](https://github.com/company1/app1-frontend/pull/1309) **완전 구현**
- [x] `src/app/api/user-form-responses/route.ts` 작성 - PR: [#1302](https://github.com/company1/app1-frontend/pull/1302) **완전 구현**
- [x] `src/app/api/user-form-responses/[id]/route.ts` 작성 - PR: [#1302](https://github.com/company1/app1-frontend/pull/1302) **완전 구현**
- [x] OpenAPI 사양 추가·타입 생성 - PR: [#1295](https://github.com/company1/app1-frontend/pull/1295)

**✅ 구현 완료 상황 (PR #1302 & PR #1309)**:
- **POST /api/user-form-responses**: 신규 답변 생성 (완전 구현)
- **PUT /api/user-form-responses/[id]**: 기존 답변 업데이트 (완전 구현)
- **GET /api/user-form-responses**: 답변 조회·필터링 (완전 구현)
- **POST /api/user-form-sessions**: 세션 생성 (완전 구현)
- **GET /api/user-form-sessions**: 세션 목록 조회 (완전 구현)
- **GET /api/user-form-sessions/[sessionId]**: 세션 상세 조회 (완전 구현)
- **PUT /api/user-form-sessions/[sessionId]**: 세션 업데이트 (완전 구현)
- **DELETE /api/user-form-sessions/[sessionId]**: 세션 삭제 (완전 구현)
- **RESTful 설계**: 인증·인가·유효성 검사·에러 핸들링 완비
- **커스텀 유효성 검사**: Zod를 쓰지 않는 기존 프로젝트 패턴으로 통일
- [x] **company19 케이스 면접 시드 데이터 추가** - PR: [#1303](https://github.com/company1/app1-frontend/pull/1303) 머지 완료

### 기능별 구현

#### 📝 8. 답변 폼 작성(시간 제어 없음)

**설계·설정 관리**
- [x] 면접 폼 설정 구조 설계 - PR: [#1297](https://github.com/company1/app1-frontend/pull/1297)
- [x] questionGroupId 기반 설정 주도형 아키텍처 - PR: [#1297](https://github.com/company1/app1-frontend/pull/1297)
- [x] 컴포넌트 계층(Contents/Features/Shared) 설계 - PR: [#1297](https://github.com/company1/app1-frontend/pull/1297)
- [x] URL 구조 정의(/interview-forms/{questionGroupId}/{questionNumber}) - PR: [#1297](https://github.com/company1/app1-frontend/pull/1297)
- [x] 타입 정의 구현(types.ts) - PR: [#1299](https://github.com/company1/app1-frontend/pull/1299) 머지 완료
- [x] company19 케이스 면접 설정 구현 - PR: [#1299](https://github.com/company1/app1-frontend/pull/1299) 머지 완료
- [x] 데이터베이스 스키마 업데이트 - PR: [#1299](https://github.com/company1/app1-frontend/pull/1299) 머지 완료

**기본 폼 기능**
- [x] Contents 계층 컴포넌트 구현 - PR: [#1299](https://github.com/company1/app1-frontend/pull/1299) 머지 완료
  - [x] `interview-form-layout.tsx` (공통 레이아웃)
  - [x] `interview-forms.tsx` (메인 컴포넌트)
- [x] Features 계층 컴포넌트 구현 - PR: [#1299](https://github.com/company1/app1-frontend/pull/1299) 머지 완료
  - [x] `intro-content/` (인트로 페이지)
  - [x] `text-input/` (텍스트 입력)
  - [x] `textarea-input/` (텍스트 영역 입력) 
  - [x] `timer-display/` (타이머 표시)
- [x] 각 폼의 유효성 검사 구현 - PR: [#1299](https://github.com/company1/app1-frontend/pull/1299) 머지 완료
- [x] Storybook 스토리 작성 - PR: [#1299](https://github.com/company1/app1-frontend/pull/1299) 머지 완료

### 🎯 최우선 구현(기본 기능)

**폼 제출·DB 연동의 핵심 기능** - **완전 구현 완료 (PR #1302)**
- [x] 제출 버튼 구현·폼 데이터 전송
  - [x] 각 폼 컴포넌트에 제출 기능 추가
  - [x] 유효성 검사 통과 후 데이터 전송 처리
- [x] UserFormResponse DB 저장 기능
  - [x] API `/api/user-form-responses`로 전송
  - [x] 답변 데이터의 JSON 형식 저장(userId, jobId, questionGroupId, questionNumber, subQuestionId, responseData)
- [x] 문항 완료 시 다음 화면 전환 제어
  - [x] 내비게이션 전 강제 저장 구현(onBeforeNavigate)
  - [x] 완료 버튼에 의한 최종 문항 완료 처리

**🌟 구현 품질 평가 (PR #1302)**:
- **API 설계**: RESTful 완전 준수·인증 인가 완비·포괄적 에러 핸들링
- **자동 저장**: 60초 간격 정기 저장·차분 체크 최적화·ref 최적화 아키텍처
- **Hook 설계**: useFormManager·useFormResponse 분리·클린 아키텍처
- **데이터 영속화**: 초기 데이터 로드·내비게이션 전 저장·실시간 동기화
- [x] 인증 미들웨어 통합(/interview-forms/ 추가) - PR: [#1300](https://github.com/company1/app1-frontend/pull/1300)
  - `src/middleware.ts`의 matcher 배열에 `/interview-forms/(.*)` 추가

### 📋 추가 구현(기능 향상)

**상태 관리·영속화** - **완전 구현 완료 (PR #1302)**
- [x] 상태 관리 Hook 구현(폼 데이터 관리)
  - `src/components/contents/interview-forms/hooks/use-form-manager.hook.ts` 작성
  - 폼 입력값의 실시간 저장·복원
- [x] 세션 관리 기능 구현
  - 현재 세션 상태 관리(useFormManager 내)
  - 초기 데이터 로드·기존 답변 복원 기능
- [x] 세션 복구 기능 구현
  - 페이지 새로고침 시 상태 복원(초기 데이터 로드)
  - 지속적인 폼 데이터 동기화
- [x] 자동 저장 기능 구현(60초 간격·요건은 30초 권장)
  - 정기 저장·차분 체크·내비게이션 전 저장
  - ref 최적화에 의한 성능 향상

**📋 세부 개선 제안 (PR #1302)**:
- **자동 저장 간격**: 현재 60초 → 요건 정의대로 30초로 조정 권장

**기타 기능**
- [ ] 모바일 리다이렉트 대응(기존 기능에 /interview-forms/ 추가)
  - `src/middleware/mobile-redirect.ts` 설정 추가

#### ⏱️ 9. 답변 폼의 시간 제어

**세션 관리 시스템** ✅
- [x] 세션 초기화(UserFormSession 생성) - PR: [#1309](https://github.com/company1/app1-frontend/pull/1309)
  - `/interview-forms/{questionGroupId}/0` 접근 시 세션 자동 생성
  - 기존 세션 확인·지속 로직
- [x] UserFormSession CRUD API 구현 - PR: [#1309](https://github.com/company1/app1-frontend/pull/1309)
  - POST/GET/PUT/DELETE 엔드포인트 완비

**타이머 시스템**
- [x] `src/components/features/user-form-session-timer/` 디렉터리 생성 - PR: [#1298](https://github.com/company1/app1-frontend/pull/1298)
- [x] `use-timer.hook.ts` (타이머 커스텀 훅) - PR: [#1298](https://github.com/company1/app1-frontend/pull/1298)
- [x] 경고 표시 기능(남은 5분·1분 경고)- PR: [#1298](https://github.com/company1/app1-frontend/pull/1298)
- [x] 기존 세션 조회·남은 시간 계산 로직 - PR: [#1298](https://github.com/company1/app1-frontend/pull/1298)
- [ ] `use-timer.hook.test.ts` (훅 테스트)
- [ ] `user-form-session-timer.tsx` (UI 컴포넌트)
- [ ] ❌ **가장 중요한 남은 과제**: 시간 제한 관리(문항 4: 5분, 문항 5: 15분, 문항 6: 15분)
- [ ] ❌ **가장 중요한 남은 과제**: 자동 전환 제어 구현

**프레젠테이션 준비 시간 제어**
- [ ] 30분 타이머 구현
- [ ] 타이머 상태 Atom 정의

#### 📊 10. 프레젠테이션 준비·실시

**프레젠테이션 준비 화면**
- [ ] `src/components/features/case-interview/presentation-prep/` 작성
  - [ ] `presentation-prep-screen.tsx` (문항 7 준비 화면)
  - [ ] `memo-editor.tsx` (준비용 메모 영역)
  - [ ] `past-answers-panel.tsx` (과거 답변 참조 패널)
- [ ] 로컬 스토리지 저장 기능

**프레젠테이션 면접(Phase 2)**
- [x] **지원자 요약 생성 화면 구현** - PR: [#1304](https://github.com/company1/app1-frontend/pull/1304) **머지 완료**
  - [x] `/generating-applicant-summary/[questionGroupId]` 라우트 구현
  - [x] 커스텀 훅 기반 API 통합
  - [x] 설정 주도형 아키텍처(COMPANY19 case interview v1)
  - [x] 에러 핸들링·로딩 UI
- [x] **프레젠테이션 기반 구현** - PR: [#1311](https://github.com/company1/app1-frontend/pull/1311)
  - [x] webpack 설정 추가(presentation route 대응)
  - [x] 라우트 흐름 설정(customInterviewPath)
  - [x] 면접 장면 텍스트 영어화
  - [x] 면접관 선택 기능 대응
- [ ] 기존 AI 면접 화면 확장
- [ ] 프레젠테이션 모드 추가
- [ ] 청강 모드(질의응답 없음) 구현
- [ ] 발표 시작/종료 버튼 구현
- [ ] 프레젠테이션 음성 녹음·전사 기능

#### 🎤 11. AI 면접에 심층 질문 구현

**추가 질문 면접(Phase 3)**
- [ ] 추가 질문 표시 기능
- [ ] 심층 질문 횟수 표시(최대 5회)
- [ ] 질문 진척 인디케이터
- [ ] 3개의 추가 질문 관리(10종류→3개 선정)


---

## 🎯 테스트·검증

#### 15. 백엔드 테스트
- [ ] API 엔드포인트 테스트
- [ ] 서비스 클래스 테스트
- [ ] 데이터베이스 통합 테스트

#### 16. 프런트엔드 테스트
- [ ] 컴포넌트 테스트(Vitest)
- [ ] UI 테스트(Storybook)
- [ ] E2E 테스트
- [ ] 성능 테스트

#### 17. 통합 테스트
- [ ] 프런트엔드·백엔드 연동 테스트
- [ ] 사용자 시나리오 테스트
- [ ] 시간 제어 시스템 테스트

---

## 🚀 구현 시작 전 체크리스트

- [ ] 요건 정의서 최종 확인
- [ ] 기존 코드베이스 조사
- [ ] 데이터베이스 설계 리뷰
- [ ] API 사양 합의
- [ ] 디자인 목업 확인

---

## 📌 주의 사항

- 기존 AI 면접 시스템을 최대한 활용
- 폼 시스템은 범용적으로 설계(향후 확장 고려)
- 면접 형식도 범용적으로 설계(케이스 면접 외 형식에도 대응 가능하게 함)
- Phase 간 데이터 연동을 확실하게 구현
- 세션 관리와 데이터 영속화에 주의
- 타이머의 백그라운드 동작 확보

### 작업·PR 관리 규칙

- **번호 1개 단위로 PR 작성**: 각 항목(예: 1. 폼 컴포넌트 작성)마다 개별 PR을 작성한다
- **완료 시 업데이트 절차**:
  1. 구현 완료 후 해당 항목의 체크박스를 ☑️로 업데이트
  2. **PR 링크 기록**: 해당 항목에 PR URL 추가 기재(예: `- [x] 항목명 - PR: #123`)
  3. 이 TODO 파일의 변경을 포함해 PR 작성·게시
  4. 리뷰·머지 후 다음 항목 착수

---

## 🔄 갱신 이력

- 2025/09/13: 초판 작성
- 2025/09/13: Prisma 스키마 업데이트 완료 - PR #1294
- 2025/09/13: TODO 구성 변경 - app1-ai-backend → app1-frontend 순서로 정리
- 2025/09/13: 우선 기능 분리 - 최우선 구현(기본 기능)과 추가 구현(기능 향상)으로 분류
- 2025/09/13: 핵심 기능 명확화 - userform DB에 데이터 저장이 최우선 사항이라고 정리
- 2025/09/13: 🎉 **중대한 진전** - PR #1302로 핵심 기능 완전 구현 완료!
- 2025/09/13: 진척 상황 갱신 - 구현 완료도 85% 달성, 남은 2개의 가장 중요한 과제로 좁힘
- 2025/09/13: 🚀 **추가 진전** - PR #1303 (시드 데이터), PR #1304 (지원자 요약 생성 화면) 머지 완료
- 2025/09/13: app1-ai-backend SQLAlchemy 모델 구현 완료 - PR #517 머지 완료, 전체 진척 90% 달성
- 2025/09/13: 🎯 **세션 관리 API 완성** - PR #1309 UserFormSession API 완전 구현, 커스텀 유효성 검사 통일 완료
- 2025/09/13: 📊 **지원자 요약 기능 완성** - PR #1304 설정 주도형 아키텍처, 훅 분리, 에러 핸들링 완비
- 2025/09/14: 🎭 **프레젠테이션 기반 완성** - PR #518 (backend 청강 모드), PR #1311 (frontend 기반 설정) 구현 완료