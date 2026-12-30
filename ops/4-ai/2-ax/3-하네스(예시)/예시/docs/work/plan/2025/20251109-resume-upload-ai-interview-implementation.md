# Resume Upload AI Interview Feature Implementation

## Overview
이력서 PDF를 업로드해 내용을 심층 질문하는 AI 면접 시스템 구현

**작성일**: 2025-11-09
**담당**: Claude Code
**관련 Issue**: TBD
**브랜치**: `feature/resume-upload-ai-interview`

---

## 구현 단계

### Phase 1: 데이터베이스 설정과 시드 데이터 작성 ✅
- [x] 브랜치 생성: `feature/resume-upload-ai-interview`
- [x] Prisma Seed에 새 Company7 모집 추가
  - [x] Development: `company7-resume-interview-v1`로 새 job code 생성
  - [x] Production: `company7-a73d3287-af45-4cbc-a12a-13df66f93e84` (UUID 형식)
  - [x] `interviewUrl: '/interview-forms/company7-resume-interview-v1/'` 설정
  - [x] 기간: 2025-11-01 ~ 2026-03-31, 제한 횟수: 2회
- [x] Seed 파일 검증
  - [x] `npm run format` 실행
  - [x] TypeScript 타입 체크 (Storybook 타입 오류 수정 완료)
- [ ] Dev 환경에 Seed 반영 (수동 실행 필요)
  - [ ] `npx prisma migrate dev`
  - [ ] `npx prisma db seed`
- [x] Prod 환경 반영 준비
  - [x] UUID 형식 코드 설정 완료
  - [ ] 배포 시 Seed 실행(운영 환경 배포 시)

**관련 파일**:
- `prisma/seeds/development/company-job-data.ts`
- `prisma/schema.prisma`

---

### Phase 2: Interview Forms Config 작성 ✅
- [x] Question Group 설정 파일 작성
  - [x] `src/configs/interview-forms/configs/company7-resume-interview-v1.config.ts` 작성
  - [x] 단순한 구성(이력서 업로드만)으로 간소화
  - [x] 이력서 PDF Upload(file-upload) 구현
- [x] `completionUrl` 설정
  - [x] `/generating-applicant-summary/company7-resume-interview-v1`로 설정
- [x] Validation 설정
  - [x] maxFileSize: 10MB
  - [x] allowedTypes: ['application/pdf']
  - [x] required: true

**참고 파일**:
- `src/configs/interview-forms/configs/company19-case-interview-v1.config.ts`
- `src/configs/interview-forms/configs/company2-ap-interview-v1.config.ts`
- `src/configs/interview-forms/types.ts`
- `src/configs/interview-forms/README.md`

---

### Phase 3: File Upload Component 구현 ✅
- [x] Component type에 `'file-upload'` 추가
  - [x] `src/configs/interview-forms/types.ts` 갱신
  - [x] ValidationConfig에 maxFileSize, allowedTypes 추가
- [x] File Upload Feature Component 작성
  - [x] `src/components/features/interview-forms/file-upload/` 디렉터리 생성
  - [x] `file-upload.tsx` 구현
    - [x] PDF only (`accept="application/pdf"`)
    - [x] File size validation (max 10MB)
    - [x] Drag & Drop 대응
    - [x] Upload progress 표시
    - [x] Error handling 구현
    - [x] useCallback으로 parseInitialValue 최적화
  - [x] `file-upload.stories.tsx` Storybook story 작성(타입 오류 수정 완료)
  - [x] `index.ts` export barrel 작성
- [x] AutoSave 대응
  - [x] File upload 완료 시 자동 저장
  - [x] JSON.stringify()로 FileUploadData 저장
  - [x] 5초 간격 AutoSave 설정
- [x] Validation 구현
  - [x] 파일 크기 체크
  - [x] 파일 형식 체크(PDF만)
  - [x] 필수 체크(required: true일 때)
- [x] 디자인 시스템 적용
  - [x] company1 컬러(blue-blue50, green-500 등) 사용
  - [x] Icon 컴포넌트 통합(upload, document, check, attention)

**ResponseData Format**:
```typescript
{
  fileUrl: string;      // GCS or S3 URL
  fileName: string;     // Original file name
  uploadedAt: string;   // ISO datetime
  fileSize: number;     // Bytes
  mimeType: string;     // 'application/pdf'
}
```

**참고 파일**:
- `src/components/features/interview-forms/textarea-input/textarea-input.tsx`
- `src/components/features/interview-forms/date-input/date-input.tsx`
- `src/components/features/interview-forms/radio-input/radio-input.tsx`

---

### Phase 4: File Upload API 구현
- [ ] File Upload API Route 작성
  - [ ] `src/app/api/user-form-responses/file/route.ts` 작성
  - [ ] POST endpoint 구현
    - [ ] Multipart/form-data 수신
    - [ ] File validation(크기, 형식)
    - [ ] GCS or S3에 업로드
    - [ ] UserFormResponse 레코드 생성
  - [ ] 인증 체크(NextAuth session)
  - [ ] Error handling(파일 크기 초과, 형식 오류 등)
- [ ] File storage 설정
  - [ ] GCS bucket 설정 확인
  - [ ] File path pattern 정의
    - [ ] 예: `form-uploads/${userId}/${jobId}/${questionGroupId}/${timestamp}-${fileName}`
  - [ ] Signed URL 생성(접근 제한)
- [ ] Hook 갱신
  - [ ] `use-form-response.hook.ts` 갱신
  - [ ] `uploadFile` 함수 추가
  - [ ] FormData 생성과 POST 처리

**File Upload Flow**:
1. User selects PDF file
2. Frontend validates file (size, type)
3. POST to `/api/user-form-responses/file` with FormData
4. Backend uploads to GCS/S3
5. Backend creates UserFormResponse with file metadata
6. Return file URL and metadata to frontend
7. Frontend displays success and file info

**참고 파일**:
- `src/app/api/user-form-responses/route.ts`
- `src/components/contents/interview-forms/hooks/use-form-response.hook.ts`

---

### Phase 5: Applicant Summary Config 작성
- [ ] Summary Config 작성
  - [ ] `src/configs/applicant-summary/configs/company7-resume-interview-v1.config.ts` 작성
  - [ ] Data sources 설정
    - [ ] `formResponses`: 필요한 질문 번호 지정
    - [ ] `transcription`: 향후 AI 면접 음성 대응(현시점에서는 비워 두어도 OK)
    - [ ] **`resumeFile`**: PDF 파일 정보 조회 설정 추가
- [ ] Config index 갱신
  - [ ] `src/configs/applicant-summary/index.ts`에 config 등록
- [ ] Summary types 갱신(필요에 따라)
  - [ ] `src/configs/applicant-summary/types.ts`
  - [ ] `DataSourceConfig`에 `resumeFile?` 필드 추가

**Summary Config Example**:
```typescript
export const company7ResumeInterviewV1SummaryConfig: ApplicantSummaryConfig = {
  summaryConfigId: 'company7-resume-interview-v1',
  displayName: '이력서 분석 중',
  description: '이력서와 답변 내용을 분석해 AI 면접을 준비하고 있습니다.',
  dataSources: {
    formResponses: {
      questionGroupId: 'company7-resume-interview-v1',
      questionNumbers: [1, 2, 3, 4], // 성명, 생년월일, PDF, 지원 동기
    },
    resumeFile: {
      questionNumber: 3, // PDF 업로드 질문 번호
      subQuestionId: 'resume-upload',
    },
    transcription: {
      source: 'db', // 향후 대응
      tableName: 'user_applicant_summaries',
      fieldName: 'summaryData',
    },
  },
};
```

**참고 파일**:
- `src/configs/applicant-summary/configs/company19-case-interview-v1.config.ts`
- `src/configs/applicant-summary/types.ts`

---

### Phase 6: Generating Applicant Summary Integration
- [ ] Summary Generation Hook 갱신
  - [ ] `use-generate-applicant-summary.hook.ts` 갱신
  - [ ] Resume file metadata 조회 로직 추가
  - [ ] Backend API에 전달하는 데이터 구조 갱신
- [ ] Backend API 연동
  - [ ] `/generating-applicant-summary/[questionGroupId]` 페이지 확인
  - [ ] Backend endpoint 확인: `POST /api/applicant-summary/applicant-summary`
  - [ ] Resume file URL을 data sources에 포함
  - [ ] Embedded questions 생성(questionGroupId 지정)
- [ ] Redirect 대상 확인
  - [ ] `/interview/custom/company7`로 리다이렉트
  - [ ] `applicantSummaryId` 쿼리 파라미터 부여

**API Request Example**:
```typescript
await applicantSummaryApi.createApplicantSummaryApiApplicantSummaryApplicantSummaryPost({
  userId: session.user.id,
  jobId: session.user.job_id,
  dataSources: {
    userFormResponses: {
      questionGroupId: 'company7-resume-interview-v1',
      questionNumbers: [1, 2, 3, 4],
    },
    resumeFile: {
      fileUrl: 'gs://bucket/path/to/resume.pdf',
      fileName: 'resume.pdf',
      uploadedAt: '2025-11-09T12:00:00Z',
    },
    transcription: {
      source: 'db',
      path: null,
    },
  },
});
```

**참고 파일**:
- `src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts`
- `src/components/contents/generating-applicant-summary/generating-applicant-summary.tsx`

---

### Phase 7: Testing & Quality Assurance
- [ ] Unit Tests 작성
  - [ ] `file-upload.test.ts` - File Upload Component test
  - [ ] `use-form-response.hook.test.ts` 갱신 - File upload hook test
  - [ ] API route tests - `/api/user-form-responses/file` test
- [ ] Storybook Stories 작성
  - [ ] `file-upload.stories.tsx`
  - [ ] 각종 배리에이션(empty, uploaded, error, loading)
- [ ] Visual Regression Testing
  - [ ] Chromatic 실행: `npm run chromatic`
- [ ] Integration Testing
  - [ ] Form 입력부터 Summary 생성까지의 E2E 플로우 확인
  - [ ] Dev 환경에서 테스트
- [ ] Code Quality Checks
  - [ ] `npm run format` 실행
  - [ ] `npm run type-check` 실행
  - [ ] `npm run lint` 실행
  - [ ] `npm run test` 실행

---

### Phase 8: Documentation & PR 준비
- [ ] README 갱신
  - [ ] `src/configs/interview-forms/README.md` 갱신
  - [ ] `file-upload` component 추가
  - [ ] 사용 예 추가
- [ ] CLAUDE.md 갱신
  - [ ] File upload component 추가
  - [ ] 새 패턴 추가
- [ ] Migration 절차서 작성(필요에 따라)
- [ ] PR Description 작성
  - [ ] 구현 개요
  - [ ] 스크린샷
  - [ ] 테스트 결과
  - [ ] Breaking changes 확인
- [ ] Commit 준비
  - [ ] **`npm run format` 실행(필수)**
  - [ ] `git status` 확인
  - [ ] 파일을 개별 지정해 `git add`
  - [ ] Commit message 작성

---

## Technical Specifications

### Database Schema (Existing - No Changes Required)

**UserFormResponse** 테이블:
```prisma
model UserFormResponse {
  id             String   @id @default(uuid())
  userId         String   @map("user_id")
  jobId          String   @map("job_id")
  questionGroupId String  @map("question_group_id")
  questionNumber Int      @map("question_number")
  subQuestionId  String   @map("sub_question_id")
  label          String   @db.Text
  fieldType      String   @map("field_type") // 'file-upload'
  responseData   Json     @map("response_data") // { fileUrl, fileName, uploadedAt, fileSize, mimeType }
  isCompleted    Boolean  @default(false)
  submittedAt    DateTime?
  createdAt      DateTime @default(now())
  updatedAt      DateTime @updatedAt
  deleted        Boolean  @default(false)

  @@unique([userId, jobId, questionGroupId, questionNumber, subQuestionId])
  @@map("user_form_responses")
}
```

### API Endpoints

**File Upload**:
```
POST /api/user-form-responses/file
Content-Type: multipart/form-data

Request Body:
- file: File (PDF, max 10MB)
- userId: string
- jobId: string
- questionGroupId: string
- questionNumber: number
- subQuestionId: string
- label: string

Response:
{
  success: true,
  data: {
    id: string,
    fileUrl: string,
    fileName: string,
    fileSize: number,
    uploadedAt: string
  }
}

Error Response:
{
  success: false,
  error: string,
  details?: any
}
```

### Component Props Interface

```typescript
interface FileUploadProps {
  config: SubQuestionConfig;
  questionNumber?: number;
  onDataChange?: (subQuestionId: string, data: FileUploadData) => void;
  initialValue?: FileUploadData;
  currentValuesRef?: React.MutableRefObject<Record<string, FileUploadData>>;
  currentSession?: UserFormSession | null;
  onTimeUp?: () => void;
  onStartSession?: () => void;
}

interface FileUploadData {
  fileUrl: string;
  fileName: string;
  uploadedAt: string;
  fileSize: number;
  mimeType: string;
}
```

### Validation Rules

```typescript
interface FileUploadValidationConfig {
  maxFileSize?: number; // bytes (default: 10MB)
  allowedTypes?: string[]; // ['application/pdf']
  required?: boolean;
  message?: string;
}
```

---

## Dependencies & Tools

**기존 의존성(변경 불필요)**:
- Next.js 14 (App Router)
- Prisma (Database ORM)
- TypeScript
- Tailwind CSS
- company1 Component Library
- NextAuth.js

**신규 의존성(검토 중)**:
- GCS Client Library(기존에 있으면 불필요)
- File upload progress tracking library(react-dropzone 등, 검토)

---

## Risk & Mitigation

| 리스크 | 영향 | 대책 |
|--------|------|------|
| File size 초과로 인한 업로드 실패 | 높음 | Frontend/Backend 양쪽에서 validation 구현 |
| GCS/S3 접근 권한 오류 | 높음 | Signed URL 사용, 적절한 IAM 설정 |
| PDF parsing 실패 | 중간 | Backend 쪽에서 에러 핸들링, 사용자에게 명확한 에러 메시지 |
| Session timeout during upload | 중간 | Upload 전에 session 연장, retry 기능 구현 |
| Breaking changes on existing forms | 낮음 | 기존 form config는 변경하지 않고 신규 config만 추가 |

---

## Success Criteria

- [ ] Company7용 신규 모집이 Dev/Prod 환경에 생성된다
- [ ] PDF Upload form이 정상 동작한다
- [ ] 파일이 GCS/S3에 정상 업로드된다
- [ ] Applicant Summary API가 이력서 데이터를 포함해 호출된다
- [ ] 전체 테스트가 Pass(`npm run test`)
- [ ] Type check가 Pass(`npm run type-check`)
- [ ] Lint가 Pass(`npm run lint`)
- [ ] Storybook stories가 작성된다
- [ ] Chromatic visual test가 Pass
- [ ] Backend 연동이 정상 동작한다(app1-ai-backend 쪽 구현 후)

---

## Next Steps (Backend 쪽 - app1-ai-backend)

**이 프론트엔드 구현 완료 후**:
1. PDF parsing 기능 구현(PyPDF2, pdfplumber 등)
2. Resume content extraction(구조화 데이터 추출)
3. AI prompt generation(이력서 내용에 기반한 심층 질문 생성)
4. Applicant Summary generation(이력서+form 답변 통합 분석)
5. Embedded questions generation(동적 질문 생성)

---

## 진행 관리

**시작일**: 2025-11-09
**완료 예정일**: TBD
**실제 완료일**: 미완료

**Phase 완료 상황**:
- Phase 1: ✅ 완료 (2025-11-09) - Seed 설정, 타입 체크 완료
- Phase 2: ✅ 완료 (2025-11-09) - Interview Forms Config 작성
- Phase 3: ✅ 완료 (2025-11-09) - File Upload Component 구현, Storybook 작성
- Phase 4: 🚧 미착수 - File Upload API endpoint(목 데이터 사용 중)
- Phase 5: 🚧 미착수 - Applicant Summary Config
- Phase 6: 🚧 미착수 - Generating Applicant Summary 통합
- Phase 7: 🚧 미착수 - 테스트·품질 체크
- Phase 8: 🚧 미착수 - 커밋·PR 작성

---

## 참고 자료

- [Interview Forms README](../src/configs/interview-forms/README.md)
- [Applicant Summary Config README](../src/configs/applicant-summary/README.md)
- [CLAUDE.md - Project Guidelines](../CLAUDE.md)
- [API Integration Guide](./api-integration.md)
- COMPANY19 Case Interview Implementation (참고 구현)
- company2 AP Interview Implementation (참고 구현)

---

## 구현에서 얻은 지견

### 1. File Upload Component의 설계 패턴

**JSON 문자열화가 필요한 이유:**
- `UserFormResponse.responseData`는 `{ [key: string]: string }` 타입
- `FileUploadData` 객체는 `JSON.stringify()`로 문자열화해 저장
- 읽을 때는 `JSON.parse()`로 파싱

**useCallback 활용:**
```typescript
const parseInitialValue = useCallback((): FileUploadData | null => {
  if (!initialValue) return null;
  try {
    return JSON.parse(initialValue) as FileUploadData;
  } catch {
    return null;
  }
}, [initialValue]);
```
- `initialValue`가 변경될 때만 재계산
- 무한 루프를 방지

### 2. company1 디자인 시스템 적용

**컬러 팔레트:**
- Primary: `blue-blue50`, `blue-blue10`
- Success: `green-500`, `green-50`, `green-100`, `green-600`
- Border: `gray-300`
- Interactive: `fill-interactive01`

**Icon 컴포넌트:**
- `name="upload"` - 업로드 아이콘
- `name="document"` - 문서 아이콘
- `name="check"` - 체크 표시
- `name="attention"` - 에러 표시

### 3. Storybook 타입 정의의 주의점

**initialValue는 string 타입:**
```typescript
// ❌ 잘못된 예
initialValue: {
  fileUrl: 'https://example.com/resume.pdf',
  // ...
}

// ✅ 올바른 예
initialValue: JSON.stringify({
  fileUrl: 'https://example.com/resume.pdf',
  // ...
})
```

### 4. Production 환경의 코드 규칙

**UUID 형식 사용:**
- Development: `company7-resume-interview-v1` (사람이 읽기 쉬움)
- Production: `company7-a73d3287-af45-4cbc-a12a-13df66f93e84` (UUID 형식)

### 5. 설계 간소화

**당초 계획(질문 6개):**
1. Intro 화면
2. 성명 입력
3. 생년월일 입력
4. 이력서 업로드
5. 지원 동기
6. 자기 PR

**구현 버전(질문 1개):**
1. 이력서 업로드만

→ 단순한 구성으로 사용자 경험이 좋아지고 유지보수가 쉬워짐

---

## 변경 이력

| 날짜 | 변경 내용 | 담당 |
|------|----------|------|
| 2025-11-09 | 초판 작성 | Claude Code |
| 2025-11-09 | Phase 1-3 완료, 지견 섹션 추가 | Claude Code |
