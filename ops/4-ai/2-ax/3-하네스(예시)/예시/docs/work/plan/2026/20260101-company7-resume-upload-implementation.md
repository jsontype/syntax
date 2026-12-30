# Company7 이력서 업로드 기능 구현 작업

---

## 처리 흐름 개요

```mermaid
sequenceDiagram
    autonumber
    participant User as 사용자
    participant FE as Frontend
    participant API as App Router
    participant BE as Backend
    participant DB as DB
    participant GCS as GCS

    %% Phase 1: 파일 업로드
    rect rgb(230, 245, 255)
        Note over User,GCS: Phase 1: 파일 업로드
        User->>FE: PDF 파일 선택·업로드
        FE->>FE: 유효성 검사(형식·크기)
        FE->>API: POST /api/upload-file
        API->>GCS: 파일 업로드<br/>경로: {userId}/{jobId}/{questionGroupId}/{uuid}_{filename}
        GCS-->>API: gs://bucket/{path}
        API-->>FE: fileUrl, fileName 등
        FE->>API: POST /api/user-form-responses
        API->>DB: 폼 응답 저장<br/>responseData: {value: {fileUrl, fileName, ...}}
        DB-->>API: 저장 완료
        API-->>FE: 저장 완료
    end

    %% Phase 2: 폼 완료
    rect rgb(255, 245, 230)
        Note over User,DB: Phase 2: 폼 완료
        User->>FE: 완료 버튼 누름
        FE->>API: PATCH /api/user-form-sessions
        API->>DB: 세션 상태 갱신(completed)
        DB-->>API: 갱신 완료
        API-->>FE: 갱신 완료
        FE->>FE: /generating-applicant-summary로 이동
    end

    %% Phase 3: 지원자 요약 생성
    rect rgb(230, 255, 230)
        Note over FE,GCS: Phase 3: 지원자 요약 생성
        FE->>BE: POST /applicant-summary<br/>{dataSources: {formResponses: {questionGroupId, questionNumbers}}}
        BE->>DB: UserFormResponse 조회<br/>(questionGroupId + questionNumbers 지정)
        DB-->>BE: responseData[] (fieldType: file-upload 포함)
        BE->>BE: fieldType 판정<br/>file-upload → fileUrl로 GCS에서 가져오기
        BE->>GCS: 이력서 PDF 가져오기(fileUrl 기준)
        GCS-->>BE: PDF 바이너리
        BE->>BE: PDF 텍스트 추출 + LLM 요약 생성
        BE->>DB: 지원자 요약 저장
        DB-->>BE: applicantSummaryId
        BE-->>FE: applicantSummaryId
    end

    %% Phase 4: AI 면접 시작
    rect rgb(255, 230, 255)
        Note over FE,User: Phase 4: AI 면접 시작
        FE->>User: /interview/custom/{company_code}<br/>?applicantSummaryId=xxx
    end
```

### 설계 방침

**GCS 경로 구조**:
```
gs://{bucket}/{userId}/{jobId}/{questionGroupId}/{uuid}_{filename}
```

**DataSourceConfig**:
- `resume` 데이터 소스는 삭제
- `formResponses`만 사용
- 백엔드는 각 responseData의 `fieldType`을 보고 처리를 분기:
  - `text`, `textarea` → 텍스트로 처리
  - `file-upload` → `responseData.value` 안의 `fileUrl`로 GCS 파일 가져오기

**프런트엔드→백엔드 전송 데이터**:
```json
{
  "dataSources": {
    "formResponses": {
      "questionGroupId": "company7-resume-interview-v1",
      "questionNumbers": [0]
    }
  }
}
```

### 단계별 파일 매핑

| 단계 | 컴포넌트/API | 파일 경로 |
|---------|-------------------|--------------|
| Phase 1 | FileUpload | `src/components/features/interview-forms/file-upload/file-upload.tsx` |
| Phase 1 | upload-file API | `src/app/api/upload-file/route.ts` |
| Phase 2 | InterviewForms | `src/components/contents/interview-forms/interview-forms.tsx` |
| Phase 3 | GeneratingApplicantSummary | `src/components/contents/generating-applicant-summary/generating-applicant-summary.tsx` |
| Phase 3 | useGenerateApplicantSummary | `src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts` |
| 설정 | company7 설정 | `src/configs/applicant-summary/configs/company7-resume-interview-v1.config.ts` |
| 설정 | 타입 정의 | `src/configs/applicant-summary/types.ts` |

---

## 작업 개요

**대상 URL**: `http://localhost:3000/?company_code=company7&job_code=company7-resume-interview-v1`

이력서 PDF를 업로드하고, 그 내용을 바탕으로 AI 면접을 진행하는 기능 구현.

---

## 현재 구현 상황

### ✅ 구현 완료

| 항목 | 상태 | 파일 |
|------|------|----------|
| FileUpload 컴포넌트(UI) | 90% 완성 | `src/components/features/interview-forms/file-upload/file-upload.tsx` |
| Storybook | 완성 | `file-upload.stories.tsx`(4가지 패턴) |
| 설정 파일 | 완성 | `src/configs/interview-forms/configs/company7-resume-interview-v1.config.ts` |
| 타입 정의 | 완성 | `src/configs/interview-forms/types.ts` |
| 컨테이너 통합 | 완성 | `src/components/contents/interview-forms/interview-forms.tsx` |
| 시드 데이터(회사) | 완성 | `prisma/seeds/development/company-job-data.ts` (code='company7') |
| 시드 데이터(채용 공고) | 완성 | 위와 같음 (code='company7-resume-interview-v1') |
| 폼 세션 API | 완성 | `src/app/api/user-form-sessions/route.ts` |
| 폼 응답 저장 API | 완성 | `src/app/api/user-form-responses/route.ts` |
| DB 스키마 | 완성 | `UserFormSession`, `UserFormResponse` 테이블 |

### ❌ 미구현

| 항목 | 상세 |
|------|------|
| **use-form-manager.hook.ts** | `getInitialValue`가 JSON 복합 데이터를 지원하지 않음(필요에 따라 대응) |
| **E2E 테스트** | 프런트엔드~백엔드 통합 테스트 |

---

## 남은 과제 상세

### 1. use-form-manager.hook.ts 대응(낮은 우선순위)

**현재 구현**:
```typescript
const getInitialValue = useCallback(
  (subQuestionId: string): string => {
    const response = responses[subQuestionId];
    return response?.responseData?.value || ''; // 문자열만 지원
  },
  [responses],
);
```

**문제점**: FileUpload는 JSON 형식 데이터를 저장하지만, `getInitialValue`는 문자열만 지원

---

## TODO(구현 작업)

### Phase 1: 파일 업로드 API 구현 ✅
- [x] `POST /api/upload-file` 엔드포인트 작성
- [x] S3/GCS 업로드 처리 구현
- [x] 파일 URL 생성·반환
- [x] 인증 체크, 유효성 검사 구현

### Phase 2: 커스텀 훅 구현 ✅
- [x] `use-file-upload.hook.ts` 작성
- [x] XMLHttpRequest로 진행률 추적
- [x] 단위 테스트 작성(9개 테스트 모두 pass)

### Phase 3: 컴포넌트 수정 ✅
- [x] `file-upload.tsx`의 목 부분을 실제 API로 교체
- [x] `interview-forms.tsx`에서 userId, jobId, questionGroupId 전달

### Phase 4: 품질 확인 ✅
- [x] `npm run format` 통과 확인
- [x] `npm run type-check` 통과 확인(신규 파일 에러 없음)
- [x] `npm run test` 통과 확인(9/9 테스트 pass)

### Phase 5: PR 작성 ✅
- [x] 프런트엔드 PR #2375 작성

### Phase 6: Hive 경로 형식 대응 ✅
- [x] `src/app/api/upload-file/route.ts`의 경로 생성 로직 변경
- [x] Hive 파티셔닝 형식: `resume/user_id=${userId}/${uuid}_${filename}`
- [x] 기존 `app2-development-datalake` 버킷 사용

### Phase 7: 지원자 요약 연동(프런트엔드) ✅
- [x] `src/configs/applicant-summary/types.ts`에 resume 데이터 소스 타입 추가
- [x] `src/configs/applicant-summary/configs/company7-resume-interview-v1.config.ts` 신규 작성
- [x] `use-generate-applicant-summary.hook.ts`에서 resume 데이터 소스 전송 대응

### Phase 8: 백엔드 이력서 분석 ✅
- [x] `ResumeDataSource` 클래스 신규 작성(GCS PDF 가져오기·텍스트 추출)
- [x] `ApplicantInfoService`에 LLM 요약 생성 구현(Gemini 2.5 Flash)
- [x] 백엔드 PR #998 작성

---

## PR 목록

| 리포지터리 | PR 번호 | 제목 | URL |
|-----------|--------|----------|-----|
| app1-frontend | #2375 | 이력서 업로드 기능의 API 구현 | https://github.com/company1/app1-frontend/pull/2375 |
| app1-ai-backend | #998 | 이력서 PDF 분석과 LLM 요약 생성 기능 추가 | https://github.com/company1/app1-ai-backend/pull/998 |

---

## 관련 파일 목록

### 컴포넌트
- `src/components/features/interview-forms/file-upload/file-upload.tsx`
- `src/components/features/interview-forms/file-upload/file-upload.stories.tsx`
- `src/components/features/interview-forms/index.ts`

### 컨테이너
- `src/components/contents/interview-forms/interview-forms.tsx`
- `src/components/contents/interview-forms/hooks/use-form-manager.hook.ts`

### 설정
- `src/configs/interview-forms/configs/company7-resume-interview-v1.config.ts`
- `src/configs/interview-forms/types.ts`

### API(프런트엔드)
- `src/app/api/user-form-sessions/route.ts`
- `src/app/api/user-form-responses/route.ts`
- `src/app/api/upload-file/route.ts` ✅ 신규 작성

### 지원자 요약 설정
- `src/configs/applicant-summary/types.ts` ✅ 수정
- `src/configs/applicant-summary/configs/company7-resume-interview-v1.config.ts` ✅ 신규 작성

### 커스텀 훅
- `src/components/features/interview-forms/file-upload/hooks/use-file-upload.hook.ts` ✅ 신규 작성
- `src/components/features/interview-forms/file-upload/hooks/use-file-upload.hook.test.ts` ✅ 신규 작성
- `src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts` ✅ 수정

### 시드
- `prisma/seeds/development/company-job-data.ts`

### 백엔드(app1-ai-backend)
- `app/services/applicant_info_service/data_sources/resume_data_source.py` ✅ 신규 작성
- `app/services/applicant_info_service/data_sources/__init__.py` ✅ 수정
- `app/services/applicant_info_service/main.py` ✅ 수정

---

## 비고

- 기존 동영상 업로드 기능(`/api/upload-video-chunk`)은 S3/GCS 양쪽 대응 완료 → 같은 패턴으로 구현 완료
- GCS 스토리지 경로: `resume/user_id=${userId}/${uuid}_${filename}`(Hive 파티셔닝 형식)
- 버킷: `app2-development-datalake`(기존 버킷 사용)
- LLM 모델: Gemini 2.5 Flash
