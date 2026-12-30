# API RESTful 설계 개선 대응 목록

## 현재 API 설계 분석 결과

### ✅ RESTful 설계를 준수하는 API

#### 리소스 계열 API(기본적인 CRUD 조작)

- `GET /api/users/[userId]` - 사용자 정보 조회
- `GET /api/interview-sessions/[sessionId]` - 면접 세션 정보 조회
- `GET /api/redis/[key]` - Redis 키 조회
- `POST /api/redis/[key]` - Redis 키 설정
- `DELETE /api/redis/[key]` - Redis 키 삭제

#### 피드백 리포트 계열 API

- `GET /api/feedback-reports/users/[userId]` - 사용자의 피드백 리포트 목록
- `GET /api/feedback-reports/users/[userId]/jobs/[jobId]` - 특정 구인의 피드백 리포트

## 🔧 개선이 필요한 API 목록

### 🔴 높은 우선도(설계 사상에 크게 어긋남)

#### 1. 동사를 포함한 URL 설계

**현재:** `POST /api/upload-video-chunk`

**문제점:**

- URL에 동사(`upload`)가 포함되어 있음
- 리소스 지향이 아니라 액션 지향 설계

**개선안:**

- ~~`POST /api/videos/chunks`~~
- ~~`POST /api/media/video-chunks`~~

**대응 방침:**

- [x] **대응하지 않음** - 현재 구현 유지
- 이유: 동영상 업로드 기능의 특수성을 고려해 현재 엔드포인트 유지

**구현 작업:**

- ~~새 엔드포인트 작성~~
- ~~프런트엔드 측 호출 수정~~
- ~~기존 엔드포인트의 단계적 폐지~~

#### 2. 비표준적인 HTTP 메서드 사용

**현재:** `PATCH /api/user/[userId]/jobs/[jobId]` - 면접 횟수 초기화

**문제점:**

- `PATCH`가 리소스의 부분 갱신이 아니라 특정 액션(초기화)에 사용되고 있음
- 초기화는 상태 변경의 특수한 경우로, 표준적인 CRUD 조작이 아님

**개선안:**

- [ ] `POST /api/user/[userId]/jobs/[jobId]/reset-count`
- [ ] `DELETE /api/user/[userId]/jobs/[jobId]/count`

**구현 작업:**

- [ ] 초기화 전용 엔드포인트 신규 작성
- [ ] 기존 PATCH 처리 이전
- [ ] 관리 화면의 호출 수정

### 🟡 중간 우선도(개선하면 설계가 명확해짐)

#### 3. 쿼리 파라미터에 따른 동작 변경

**현재:** `GET /api/feedback/[sessionId]/session-evaluation?state=XXX`

**문제점:**

- 쿼리 파라미터에 따라 조회되는 리소스가 달라짐
- 단일 엔드포인트가 여러 책임을 지고 있음

**개선안:**

- [ ] `GET /api/feedback/[sessionId]/session-evaluations/[state]`
- [ ] `GET /api/session-evaluations/[sessionId]/states/[state]`

**구현 작업:**

- [ ] 상태별 엔드포인트 신규 작성
- [ ] 쿼리 파라미터 처리 이전
- [ ] 프런트엔드 호출 수정

#### 4. 서브 리소스의 깊은 중첩

**현재 구조:**

```
GET /api/feedback/[sessionId]/session-evaluation-states
GET /api/feedback/[sessionId]/session-evaluation
GET /api/feedback/[sessionId]/messages
GET /api/feedback/[sessionId]/report-status
```

**문제점:**

- 중첩이 너무 깊어 URL 구조가 복잡
- 동일 리소스(feedback)에 대한 여러 서브 엔드포인트

**개선안:**

- [ ] `GET /api/sessions/[sessionId]/evaluations/states`
- [ ] `GET /api/sessions/[sessionId]/evaluations`
- [ ] `GET /api/sessions/[sessionId]/messages`
- [ ] `GET /api/sessions/[sessionId]/reports/status`

**구현 작업:**

- [ ] 새 계층 구조로 엔드포인트 작성
- [ ] 라우팅 설계 재검토
- [ ] 응답 형식 통일

#### 5. 단일 책임 원칙 위반

**현재:**

```
GET /api/user/[userId]/jobs/[jobId]  # 면접 횟수 체크
POST /api/user/[userId]/jobs/[jobId] # 면접 횟수 증가
```

**문제점:**

- 사용자와 구인의 관계를 나타내는 엔드포인트에서 면접 횟수라는 특정 기능을 다루고 있음
- 더 구체적인 리소스명이 적절

**개선안:**

- [ ] `GET /api/users/[userId]/jobs/[jobId]/interview-counts`
- [ ] `POST /api/users/[userId]/jobs/[jobId]/interview-counts`
- [ ] `PATCH /api/users/[userId]/jobs/[jobId]/interview-counts`

**구현 작업:**

- [ ] interview-counts 전용 엔드포인트 작성
- [ ] 기존 처리 로직 이전
- [ ] 데이터베이스 스키마 확인

### 🟢 낮은 우선도(현재 설계로도 문제없음)

#### 6. 헬스 체크 계열 API

**현재:** `GET /api/healthcheck`

**평가:**

- 시스템 계열 API로는 적절
- RESTful보다 실용성을 중시해야 하는 영역
- 개선 필요성은 낮음

## 📋 구현 계획

### Phase 1: 높은 우선도 개선(단기 개선)

**목표:** 다음 리팩터링 시에 실시

- [ ] upload-video-chunk → video-chunks 리소스화
- [ ] 면접 횟수 초기화 → 전용 엔드포인트 작성
- [ ] 기존 API의 하위 호환성 유지

**기간:** 1-2주

### Phase 2: 중간 우선도 개선(중기 개선)

**목표:** API v2 설계 시에 실시

- [ ] feedback API군의 구조 재검토
- [ ] interview-count API 명확화
- [ ] 중첩 구조 최적화

**기간:** 1-2개월

### Phase 3: 전체 최적화(장기 개선)

**목표:** 아키텍처 재검토 시에 실시

- [ ] API 전체의 명명 규칙 통일
- [ ] OpenAPI 사양서에 의한 설계 가이드라인 수립
- [ ] 레거시 API의 단계적 폐지

**기간:** 3-6개월

## 🎯 다음 액션

1. **Phase 1의 상세 설계**

   - upload-video-chunk API의 새 설계
   - 면접 횟수 초기화 전용 엔드포인트의 사양

2. **영향 범위 조사**

   - 기존 클라이언트의 호출 위치 특정
   - 데이터베이스 스키마에 대한 영향 확인

3. **하위 호환성 전략**
   - 단계적 이행 일정
   - 폐지 예고와 마이그레이션 가이드
