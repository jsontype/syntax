# service1 취업 준비 마이페이지 면담 이력 조회 API 구현

작성일: 2025-11-13
최종 갱신: 2025-11-13
상태: 설계 중
관련 Issue: TBD
브랜치: `feature/service1-mypage-history-fetch-data`

---

## 개요

service1 취업 준비 마이페이지의 「실시 이력」 섹션에서 사용자의 면담 이력을 조회하기 위한 API 엔드포인트를 구현한다.
현재는 목 데이터를 사용하고 있지만, 데이터베이스에서 실제 면담 이력을 조회할 수 있도록 한다.

**배경**:

- 마이페이지 TOP 화면(`/mypage`)과 이력 목록 화면(`/mypage/history`)에서 면담 이력을 표시해야 함
- 현재는 `useGetData` 훅에서 목 데이터를 반환하고 있음
- 실제 데이터베이스(`InterviewSession`)에서 이력을 조회하는 API가 필요

**관련 파일**:

- `src/components/features/service1/history/history.tsx` - 이력 표시 컴포넌트
- `src/components/features/service1/history/hooks/use-get-data.ts` - 현재의 목 데이터 훅
- `src/components/shared/service1/history-row/history-row.tsx` - 이력 행 컴포넌트
- `src/components/contents/service1/top/top.tsx` - 마이페이지 TOP 화면
- `src/components/contents/service1/history/history.tsx` - 이력 목록 화면

---

## TODO 관리

### Phase 1: 요구사항 정의와 설계

- [x] 작업 기록 템플릿 작성
- [x] 데이터 구조 상세 설계(dateTime, time 매핑 확정)
- [x] 데이터 구조 상세 설계(interviewType, questionType, content 매핑)
- [x] API 엔드포인트 설계
- [x] 인증·인가 설계

### Phase 2: 데이터베이스 스키마 갱신

- [ ] Prisma 스키마 갱신
  - [ ] `prisma/schema.prisma`에 `interviewType` (String?), `sections` (Json) 필드 추가(MySQL용)
  - [ ] `prisma/postgresql/schema.prisma`에 `interviewType` (String?), `sections` (String[]) 필드 추가(PostgreSQL용)
  - [ ] 마이그레이션 파일 생성과 실행
- [ ] 화면 전환 시 데이터 유지 구현
  - [ ] 마이페이지 채팅 화면 → 면담 화면 전환 시 URL 파라미터로 데이터 전달
    - [ ] 섹션 전체를 선택한 경우, 그 섹션 안의 모든 items의 key를 배열로 전달
  - [ ] 마이페이지 전체 질문 목록 → 면담 화면 전환 시 URL 파라미터로 데이터 전달
    - [ ] 특정 질문을 선택한 경우, 그 key만 배열로 전달
- [ ] interviewSession 생성 시 데이터 저장 구현
  - [ ] URL 파라미터에서 `interviewType`, `sections`(배열) 조회
    - [ ] `sections`는 쉼표로 구분한 문자열로 전달(예: `?sections=gakuchika,weakness,teamwork_experience`)
    - [ ] 서버 쪽에서 `searchParams.get('sections')?.split(',')`로 배열로 변환
  - [ ] 세션 생성 시 DB에 저장(MySQL은 JSON 형식, PostgreSQL은 배열 형식)

### Phase 3: API 엔드포인트 구현

- [x] API 라우트 파일 작성
  - [x] `src/app/api/users/[userId]/interview-sessions/route.ts` 작성
- [x] 인증·인가 처리 구현
  - [x] NextAuth 세션 확인
  - [x] 사용자 ID 검증
  - [x] 서비스 종류 체크(service1 전용)
- [x] 데이터 조회 처리 구현
  - [x] Prisma 쿼리 구현
  - [x] InterviewSession에서 필요한 데이터 조회(`created_at`, `updated_at`, `interviewType`, `sections` 포함)
  - [x] 관련 데이터(FeedbackReport 등) 조회
- [x] 응답 형식 구현
  - [x] 프론트엔드에 필요한 형식으로 변환
  - [x] 일시 포맷(`created_at`을 'YYYY-MM-DD HH:mm' 형식으로 변환)
  - [x] 면접 시간 계산(`updated_at - created_at`의 차이를 분 단위로 계산, 1분 미만은 「1분 미만」으로 표시)
  - [x] `interviewType` 변환('simulated' → '모의 면접', 'focused' → '핀포인트 연습', 'custom' → '기업 커스텀')
  - [x] `questionType` 역조회(`sections`의 key로 config를 참조해 판정)
  - [x] `content` 생성(`sections`의 key로 config를 참조해 섹션(title)을 가져와 표시용 문자열 생성)
  - [x] 페이지네이션 정보 계산(`page`, `limit`, `total`, `totalPages`)

### Phase 4: 프론트엔드 통합

- [ ] `useGetData` 훅 갱신
  - [ ] API 호출 구현
  - [ ] 로딩 상태 관리
  - [ ] 에러 핸들링
- [ ] 타입 정의 갱신
  - [ ] API 응답 타입 정의
  - [ ] 훅의 반환값 타입 갱신
- [ ] 동작 확인
  - [ ] 마이페이지 TOP 화면 표시 확인
  - [ ] 이력 목록 화면 표시 확인
  - [ ] 에러 케이스 확인

### Phase 5: 테스트·문서

- [ ] 단위 테스트 작성
- [ ] 통합 테스트 작성
- [ ] API 사양서 갱신

---

## 구현 상세

### 현재 데이터 구조

**프론트엔드에서 기대하는 형식** (`Service1HistoryItem`):

```typescript
interface Service1HistoryItem {
  dateTime: string; // 실시 일시 (예: '2025-02-05 09:10')
  time: string; // 면접 시간 (예: '12분')
  interviewType: string; // 면접 형식 (예: '모의 면접')
  questionType: string; // 질문 형식 (예: '일반 질문')
  content: string; // 내용 (예: '경험')
  reportUrl: string; // 리포트 URL (예: 'https://example.com')
}
```

### 데이터베이스 스키마

**InterviewSession 테이블**(기존):

- `id`: 세션 ID
- `userId`: 사용자 ID
- `created_at`: 생성 일시(실시 일시로 사용)
- `updated_at`: 갱신 일시(면접 시간 계산에 사용)
- `sessionDate`: 세션 일시
- `isFinished`: 종료 플래그
- `videoUrl`: 동영상 URL
- `transcriptUrl`: 전사 URL
- `feedbackReport`: 피드백 리포트(릴레이션)
- `interviewReports`: 면접 리포트(릴레이션)

**추가가 필요한 필드**:

- `interviewType` (String?): 면접 형식('simulated', 'focused', 'custom')
  - 'simulated': 모의 면접
  - 'focused': 핀포인트 연습
  - 'custom': 기업 쪽 커스텀
- `sections` (String[]): 질문 key의 배열(예: ['gakuchika', 'strength', 'weakness'])
  - 마이페이지 채팅 화면 → 면담 화면: 섹션 전체를 선택한 경우, 그 섹션 안의 모든 items의 key를 배열로 저장
  - 마이페이지 전체 질문 목록 → 면담 화면: 특정 질문을 선택한 경우, 그 key만 배열로 저장
  - MySQL: `Json` 타입으로 저장
  - PostgreSQL: `String[]` 타입으로 저장

**주의**: 
- `questionType`(일반 질문, 업계별 질문)은 DB에 저장하지 않음
  - `sections`의 key로 config(`src/configs/service1/configs/questions.config.ts`)를 역조회해 판정
  - 앞으로 config가 변경될 수 있으므로 DB에 고정값으로 저장하지 않음
- `title`(예: '경험')은 category이므로 DB에 저장하지 않음
  - `sections`의 key로 config를 역조회해 어느 섹션(title)에 속하는지 판정
- 역조회 방법:
  - `sections`의 key가 `QUESTIONS.common`의 어느 한 섹션의 `items`에 포함됨 → '일반 질문'
  - `sections`의 key가 `QUESTIONS.industry`의 어느 한 섹션의 `items`에 포함됨 → '업계별 질문'
  - `sections`의 key로 어느 섹션(title)에 속하는지 판정해 표시용 `content`를 생성

### API 엔드포인트 설계

**엔드포인트**: `GET /api/users/[userId]/interview-sessions`

**RESTful 설계**:
- 리소스 이름은 복수형(`interview-sessions`)
- 동사를 포함하지 않음(`history` → `interview-sessions`)
- 부모 리소스(`users`) 아래에 자식 리소스(`interview-sessions`)를 배치
- 기존 API 패턴(`/api/users/[userId]/jobs/[jobId]/interview-sessions`)을 준수
- 서비스 종류 체크는 구현 안에서 수행(URL 경로에는 포함하지 않음)

**인증**:

- NextAuth 세션 필수
- 사용자 ID 일치 확인
- 서비스 종류가 `service1`인지 확인

**쿼리 파라미터** (옵션):

- `page`: 페이지 번호(기본값: 1)
- `limit`: 조회 건수(기본값: 10)

**응답 형식**:

```typescript
{
  data: Service1HistoryItem[];
  pagination: {
    page: number;
    limit: number;
    total: number;
    totalPages: number;
  };
}
```

**참고**: 프로젝트의 API 설계 가이드라인(`src/app/api/README.md`)을 준수

### API 호출 예

#### 페이지네이션 없음(기본값 사용)

**요청**:

```
GET /api/users/user123/interview-sessions
```

**응답**:

```json
{
  "data": [
    {
      "dateTime": "2025-02-05 09:10",
      "time": "12분",
      "interviewType": "모의 면접",
      "questionType": "일반 질문",
      "content": "경험",
      "reportUrl": "https://example.com/reports/session123"
    }
  ],
  "pagination": {
    "page": 1,
    "limit": 10,
    "total": 1,
    "totalPages": 1
  }
}
```

#### 페이지네이션 있음(페이지 번호와 조회 건수 지정)

**요청**:

```
GET /api/users/user123/interview-sessions?page=2&limit=20
```

**응답**:

```json
{
  "data": [
    {
      "dateTime": "2025-02-04 14:30",
      "time": "15분",
      "interviewType": "모의 면접",
      "questionType": "업계별 질문",
      "content": "IT",
      "reportUrl": "https://example.com/reports/session456"
    },
    {
      "dateTime": "2025-02-03 10:20",
      "time": "8분",
      "interviewType": "핀포인트 연습",
      "questionType": "일반 질문",
      "content": "경험: 학창 시절 주력 활동",
      "reportUrl": "https://example.com/reports/session789"
    }
  ],
  "pagination": {
    "page": 2,
    "limit": 20,
    "total": 35,
    "totalPages": 2
  }
}
```

#### 프론트엔드에서의 호출 예(TypeScript)

```typescript
// 페이지네이션 없음
const response = await fetch('/api/users/user123/interview-sessions');
const result = await response.json();
// result.data: Service1HistoryItem[]
// result.pagination: { page: 1, limit: 10, total: 1, totalPages: 1 }

// 페이지네이션 있음
const page = 2;
const limit = 20;
const response = await fetch(`/api/users/user123/interview-sessions?page=${page}&limit=${limit}`);
const result = await response.json();
// result.data: Service1HistoryItem[]
// result.pagination: { page: 2, limit: 20, total: 35, totalPages: 2 }
```

### 데이터 매핑

데이터베이스에서 조회한 데이터를 프론트엔드 형식으로 변환해야 한다:

| DB 항목                     | 프론트엔드 항목    | 변환 로직                                                            |
| --------------------------- | ------------------ | -------------------------------------------------------------------- |
| `created_at`                | `dateTime`         | ISO 형식에서 'YYYY-MM-DD HH:mm' 형식으로 변환                        |
| `created_at` + `updated_at` | `time`             | `updated_at - created_at`의 차이를 계산해 분 단위로 표시(예: '12분') |
| `interviewType`             | `interviewType`    | DB에서 직접 가져와 변환('simulated' → '모의 면접', 'focused' → '핀포인트 연습', 'custom' → '기업 커스텀') |
| `sections` + config         | `questionType`     | `sections`의 key로 config를 역조회해 판정('common' → '일반 질문', 'industry' → '업계별 질문') |
| `sections` + config         | `content`          | `sections`의 key로 config를 역조회해 섹션(title)을 가져와 표시용 문자열 생성 |
| `feedbackReport.id`         | `reportUrl`        | 피드백 리포트의 URL 생성                                                 |

**주의**: 
- `interviewType`과 `sections`는 `InterviewSession` 테이블에 신규 필드로 추가해야 한다
- `questionType`과 `content`는 DB에 저장하지 않고, `sections`로 config(`src/configs/service1/configs/questions.config.ts`)를 역조회해 판정·생성한다
- MySQL에서는 `sections`를 `Json` 타입, PostgreSQL에서는 `String[]` 타입으로 정의한다

---

## 테스트·확인 사항

### 개발 환경에서의 확인

- [ ] API 엔드포인트가 올바르게 동작한다
- [ ] 인증·인가가 올바르게 작동한다
- [ ] 데이터가 올바른 형식으로 반환된다
- [ ] 에러 핸들링이 적절히 구현되어 있다
- [ ] 마이페이지 TOP 화면에 이력이 표시된다
- [ ] 이력 목록 화면에 이력이 표시된다
- [ ] 페이지네이션이 동작한다(`page`와 `limit` 파라미터)

### 테스트 명령

```bash
# 개발 서버 기동
npm run dev

# 타입 체크
npm run type-check

# 린트
npm run lint
```

---

## 트러블슈팅

### 문제 1: 데이터 조회 방법의 불명확한 점

**해결됨**: `interviewType`, `sections`를 DB에 저장하고, `questionType`과 `content`는 역조회·생성하는 설계로 결정
**구현 방침**:

1. **화면 전환 시 데이터 유지**:
   - URL 파라미터로 `interviewType`, `sections`(배열)를 전달
   - **URL 파라미터 형식**: `sections`는 쉼표로 구분한 문자열로 전달
   - 마이페이지 채팅 화면 → 면담 화면(섹션 전체 선택): 
     ```
     ?interviewType=simulated&sections=gakuchika,weakness,teamwork_experience,self_directed_action,persistence_experience
     ```
   - 마이페이지 전체 질문 목록 → 면담 화면(특정 질문 선택): 
     ```
     ?interviewType=focused&sections=gakuchika
     ```
   - 기업 커스텀인 경우: 
     ```
     ?interviewType=custom&sections=...
     ```
   
   **구현 예(프론트엔드)**:
   ```typescript
   // 섹션 전체를 선택한 경우
   const sectionKeys = ['gakuchika', 'weakness', 'teamwork_experience', 'self_directed_action', 'persistence_experience'];
   const sectionsParam = sectionKeys.join(',');
   router.push(`/interview-setup/camera-check?interviewType=simulated&sections=${sectionsParam}`);
   
   // 특정 질문을 선택한 경우
   const questionKey = 'gakuchika';
   router.push(`/interview-setup/camera-check?interviewType=focused&sections=${questionKey}`);
   ```

2. **interviewSession 생성 시 저장**:
   - URL 파라미터에서 `interviewType`, `sections`(배열)를 가져와 DB에 저장
   
   **구현 예(서버 쪽)**:
   ```typescript
   // Next.js Route Handler 내부
   const searchParams = request.nextUrl.searchParams;
   const interviewType = searchParams.get('interviewType'); // 'simulated' | 'focused' | 'custom'
   const sectionsParam = searchParams.get('sections'); // 'gakuchika,weakness,...'
   const sections = sectionsParam ? sectionsParam.split(',').filter(Boolean) : [];
   
   // Prisma로 저장
   await prisma.interviewSession.create({
     data: {
       // ... 다른 필드
       interviewType,
       sections: sections, // MySQL: JSON 형식, PostgreSQL: 배열 형식으로 자동 변환
     },
   });
   ```
   
   - MySQL: `sections`를 JSON 형식으로 저장(`Json` 타입으로 정의)
   - PostgreSQL: `sections`를 배열 형식으로 저장(`String[]` 타입으로 정의)
   - `questionType`과 `content`는 저장하지 않음(나중에 역조회·생성)

3. **데이터 매핑**:
   - `interviewType`: 'simulated' → '모의 면접', 'focused' → '핀포인트 연습', 'custom' → '기업 커스텀'
   - `questionType`: `sections`의 key로 config(`src/configs/service1/configs/questions.config.ts`)를 역조회
     - `sections`의 key가 `QUESTIONS.common`의 어느 한 섹션의 `items`에 포함됨 → '일반 질문'
     - `sections`의 key가 `QUESTIONS.industry`의 어느 한 섹션의 `items`에 포함됨 → '업계별 질문'
   - `content`: `sections`의 key로 config를 참조해 섹션(title)을 가져와 표시용 문자열 생성
     - 예: `sections: ['gakuchika', 'strength']` → `content: '경험'`(첫 번째 key가 속한 섹션의 title)
     - 예: `sections: ['gakuchika']` → `content: '경험: 학창 시절 주력 활동'`(key가 하나인 경우)

### 문제 2: 면접 시간 계산 방법

**해결됨**: `created_at`과 `updated_at`의 차이를 계산해 면접 시간을 산출
**구현 방법**:

- `updated_at - created_at`의 밀리초 차이를 계산
- 분 단위로 변환(예: 720000ms → '12분')
- 1분 미만인 경우 적절히 처리(예: '1분 미만' 또는 '0분')

---

## 참고 정보

### 기존 API 엔드포인트(참고)

- `/api/users/[userId]/jobs/[jobId]/interview-sessions` - 엔트리 서비스용 면접 세션 조회(RESTful 설계 참고)
- `/api/feedback-reports/users/[userId]` - 피드백 리포트 조회
- `/api/feedback-reports/users/[userId]/jobs/[jobId]` - 채용 공고별 피드백 리포트 조회

**본 API의 설계 방침**:
- 기존 `/api/users/[userId]/jobs/[jobId]/interview-sessions` 패턴을 준수
- RESTful 설계에 따라 리소스 지향 URL(`/api/users/[userId]/interview-sessions`)을 사용
- 서비스 종류 체크는 구현 안에서 수행(URL 경로에는 포함하지 않음)
- 채용 공고 ID가 필요 없으므로 `/api/users/[userId]/interview-sessions`로 설계

### 관련 문서

- API 설계 가이드라인: `src/app/api/README.md`
- 프로젝트 지식: `.claude/project-knowledge.md`
- 컴포넌트 가이드: `.claude/component-guidelines.md`

---

## 변경 이력

| 버전       | 날짜       | 변경자 | 변경 내용                                                                | 변경 이유               |
| ---------- | ---------- | ------ | ------------------------------------------------------------------------ | ----------------------- |
| 0.6.0      | 2025-11-13 | Claude | API 엔드포인트를 RESTful 설계로 변경(/history → /interview-sessions)                        | RESTful 설계 준수       |
| 0.5.0      | 2025-11-13 | Claude | 데이터 저장 방침 확정(interviewType, sections만 저장, questionType과 content는 config에서 역조회·생성) | 설계 방침 확정          |
| 0.4.0      | 2025-11-13 | Claude | 데이터 저장 방침 확정(interviewType, content만 저장, questionType은 config에서 역조회) | 설계 방침 확정          |
| 0.3.0      | 2025-11-13 | Claude | 페이지네이션 설계를 프로젝트 표준에 맞춰 갱신(page/limit)                  | API 설계 가이드라인 준수 |
| 0.2.0      | 2025-11-13 | Claude | 데이터 매핑 요구사항 확정(dateTime, time)                                | 요구사항 구체화         |
| 0.1.0      | 2025-11-13 | Claude | 템플릿 작성                                                              | 초기 초안               |
