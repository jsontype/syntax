# ATS1 ATS 파일 연동 기능 구현 계획

## 작성 일시
- 2025/09/30
- 작성자: Claude Assistant

## 배경
ATS1 ATS 연동 기능의 일환으로, AI 면접 피드백 리포트(PDF 파일)를 ATS1 ATS에 업로드하는 기능을 구현한다.

기존 요건 정의서(`docs/requirements/20250707_ats1-integration.md`)에는 다음 기능이 정의되어 있다.
1. CompoundId 관리 기능(Issue #58)
2. 웹 검사 결과 연동 POST 기능(Issue #56)

이번에는 여기에 더해 **파일 연동 기능**을 구현한다.

## 구현 개요

### 파일 연동 API 사양
- **엔드포인트**: `https://api.ats1.example/fileupload/FileUpload`
- **메서드**: POST
- **용도**: 피드백 리포트 PDF 파일을 ATS1 ATS에 업로드
- **제약**: 연결할 대상자의 요청 전송 후 72시간 이내

### 필수 헤더
| 헤더명 | 필수 | 설명 |
|---|---|---|
| Authorization | ✓ | 구독 키 |
| Content-Type | ✓ | `application/pdf` 또는 `application/zip` |
| X-Ats1-Identification-Type | ✓ | ID 정보 종류(`CompoundId`) |
| X-Ats1-Identification-Value | ✓ | CompoundId 값 |
| X-Ats1-File-Filename | - | 파일명(Base64UrlEncode) |
| X-Ats1-File-Tags | - | 태그(Base64UrlEncode) |

## 구현 단계

### Phase 1: CompoundId 관리 기반 구현(전제)
- [x] 데이터베이스 스키마 업데이트
  - [x] `companies` 테이블에 `ats_integration` 컬럼 추가(구현 완료)
  - [x] `temporary_ats_sessions` 테이블 생성(구현 완료)
  - [x] `interview_sessions` 테이블에 `ats_id`, `ats_integration` 컬럼 추가(구현 완료)
  - [x] `interview_reports` 테이블에 `ats_id`, `ats_integration`, `ats_sync_status`, `ats_synced_at` 컬럼 추가(구현 완료)
- [x] `/ats1` 엔드포인트 구현(구현 완료: `src/app/(ats)/ats1/route.ts`)
- [x] NextAuth.js 세션 관리 확장(구현 완료: JWT·세션에서 ATS 정보 관리)
- [x] 면접 세션 생성 시 ATS 정보 저장(구현 완료: 다이얼로그 API로 ATS 정보 전송)

### Phase 2: 웹 검사 결과 연동 구현(전제)
- [x] ATS1 WebTestResults API 클라이언트 구현(구현 완료: `Ats1WebhookService`)
- [x] 피드백 리포트 생성 후 URL 전송 처리(구현 완료: 자동 제출 처리 통합)
- [x] 전송 상태 관리(구현 완료: `reportSubmissionState` 관리)

### Phase 3: 파일 연동 기능 구현(이번 대상)
- [ ] PDF 파일 생성/조회 서비스 구현
- [ ] ATS1 FileUpload API 클라이언트 구현
- [ ] 파일 업로드 처리 구현
- [ ] 에러 핸들링과 재시도 기능

## 상세 설계

### 1. PDF 파일 생성 서비스

#### 1.1 피드백 리포트 PDF 생성
```typescript
// src/services/ats/report-pdf-generator.service.ts
interface ReportPdfGeneratorService {
  // HTML에서 PDF 생성
  generatePdfFromHtml(html: string): Promise<Buffer>;
  
  // 피드백 리포트 ID로 PDF 생성
  generateReportPdf(reportId: string): Promise<Buffer>;
  
  // 생성한 PDF를 임시 저장
  saveTempPdf(reportId: string, pdfBuffer: Buffer): Promise<string>;
  
  // 임시 저장한 PDF 조회
  getTempPdf(reportId: string): Promise<Buffer | null>;
}
```

#### 1.2 PDF 생성 라이브러리 선정
- **Puppeteer** 채택
  - 피드백 리포트의 HTML을 완전히 재현 가능
  - CSS, JavaScript, 이미지를 포함한 복잡한 레이아웃에 대응
  - 헤드리스 Chrome에서 렌더링

### 2. ATS1 FileUpload API 클라이언트

#### 2.1 API 클라이언트 구현
```typescript
// src/services/ats/ats1/ats1-file-upload.service.ts
interface Ats1FileUploadService {
  // PDF 파일 업로드
  uploadReportPdf(params: {
    compoundId: string;
    pdfBuffer: Buffer;
    filename?: string;
    tags?: string[];
  }): Promise<void>;
  
  // Base64UrlEncode 처리
  encodeBase64Url(text: string): string;
  
  // 재시도 포함 업로드
  uploadWithRetry(params: UploadParams): Promise<void>;
}
```

#### 2.2 헤더 구성
```typescript
const headers = {
  'Authorization': process.env.ATS1_SUBSCRIPTION_KEY,
  'Content-Type': 'application/pdf',
  'X-Ats1-Identification-Type': 'CompoundId',
  'X-Ats1-Identification-Value': compoundId,
  'X-Ats1-File-Filename': encodeBase64Url(filename),
  'X-Ats1-File-Tags': tags.map(encodeBase64Url).join(',')
};
```

### 3. 통합 흐름

#### 3.1 피드백 리포트 생성 후 처리 흐름
```mermaid
sequenceDiagram
    participant User as 사용자
    participant System as AI 시스템
    participant PDF as PDF 생성 서비스
    participant WebTest as WebTestResults API
    participant FileUpload as FileUpload API
    participant DB as 데이터베이스

    User->>System: 피드백 생성
    System->>DB: interview_report 생성
    System->>WebTest: 리포트 URL 전송
    
    Note over System, FileUpload: 파일 연동 처리(비동기)
    System->>PDF: PDF 파일 생성
    PDF-->>System: PDF 바이너리
    System->>FileUpload: PDF 업로드
    
    alt 업로드 성공
        FileUpload-->>System: 201 Created
        System->>DB: ats_file_sync_status 갱신
    else 업로드 실패
        FileUpload-->>System: 에러
        System->>System: 재시도 또는 에러 기록
        System->>DB: 에러 상태 저장
    end
```

#### 3.2 데이터베이스 확장(신규 추가분만)
```sql
-- interview_reports 테이블에 추가(파일 연동용)
ALTER TABLE interview_reports ADD COLUMN
  ats_file_sync_status VARCHAR(20) NULL, -- 'pending', 'success', 'failed'
  ats_file_synced_at TIMESTAMP NULL;
```

**참고**: 웹 검사 결과 연동용 컬럼(`ats_id`, `ats_integration`, `ats_sync_status`, `ats_synced_at`)은 이미 구현되어 있다. 파일 연동용 상태 관리 컬럼만 추가하면 된다.

### 4. 에러 핸들링

#### 4.1 에러 종류와 대응
| HTTP 상태 | 에러 종류 | 대응 |
|---|---|---|
| 400 | 유효성 검사 에러 | 재시도 불필요, 로그 기록 |
| 415 | 미디어 타입 에러 | 파일 형식 확인 후 재시도 |
| 429 | 속도 제한 | Retry-After 헤더에 따라 재시도 |
| 500/504 | 서버 에러 | 최대 3회 재시도 |

#### 4.2 재시도 전략
```typescript
const retryConfig = {
  maxRetries: 3,
  initialDelay: 1000, // 1초
  maxDelay: 30000,    // 30초
  backoffFactor: 2,   // 지수 백오프
};
```

### 5. 보안 고려 사항

#### 5.1 기밀 정보 보호
- 구독 키는 환경 변수로 관리
- CompoundId 검증 처리
- PDF 파일의 임시 저장은 암호화 또는 메모리 내 처리

#### 5.2 72시간 제한 관리
```typescript
// 전송 가능 기한 체크
const canUploadFile = (sessionDate: Date): boolean => {
  const hoursSinceSession = (Date.now() - sessionDate.getTime()) / (1000 * 60 * 60);
  return hoursSinceSession <= 72;
};
```

## 구현 태스크 상세

### TODO(체크박스 형식)

#### 기반 준비
- [ ] Prisma 스키마 업데이트(`ats_file_sync_status`, `ats_file_synced_at` 컬럼 추가)
- [ ] 마이그레이션 파일 작성·실행
- [ ] 환경 변수 추가(ATS1_SUBSCRIPTION_KEY)

#### PDF 생성 서비스
- [ ] Puppeteer 설치와 설정
- [ ] PDF 생성기 서비스 구현
- [ ] 피드백 리포트 HTML 조회 처리
- [ ] PDF 생성 처리 구현
- [ ] PDF 임시 저장 처리(선택)

#### ATS1 FileUpload API 클라이언트
- [ ] OpenAPI 사양에서 TypeScript 타입 정의 생성
- [ ] Base64UrlEncode 처리 구현
- [ ] API 클라이언트 클래스 구현
- [ ] 재시도 로직 구현
- [ ] 에러 핸들링 구현

#### 통합 처리
- [ ] 피드백 리포트 생성 후 훅 구현
- [ ] 비동기 파일 업로드 처리
- [ ] 상태 갱신 처리
- [ ] 72시간 제한 체크 처리

#### 테스트
- [ ] PDF 생성 서비스 단위 테스트
- [ ] API 클라이언트 단위 테스트
- [ ] 통합 테스트(mock API 사용)
- [ ] 에러 케이스 테스트

#### 문서
- [ ] API 사양서 업데이트
- [ ] 구현 가이드 작성
- [ ] 운영 절차서 작성

## 구현 우선순위

1. **전제 조건**(구현 완료)
   - Phase 1: CompoundId 관리 기반(✅ **완전 구현 완료**)
   - Phase 2: 웹 검사 결과 연동(✅ **완전 구현 완료**)

2. **높은 우선도**(이번 주요 태스크)
   - 파일 연동용 데이터베이스 스키마 추가
   - PDF 생성 서비스 구현
   - FileUpload API 클라이언트 구현
   - 기본 통합 처리

3. **중간 우선도**(기능 확장)
   - 상세한 에러 핸들링
   - 재시도 기능 강화

4. **낮은 우선도**(운영 개선)
   - 모니터링·알림 기능
   - 수동 재전송 기능

## 리스크와 대책

### 기술 리스크
1. **PDF 생성 부하**
   - 대책: 비동기 처리, 큐 관리, 리소스 제한

2. **72시간 제한 관리**
   - 대책: 정기 배치 처리, 기한 만료 경고

3. **대용량 파일 처리**
   - 대책: 스트리밍 처리, 청크 전송

### 운영 리스크
1. **API 장애 시 대응**
   - 대책: 재시도 기능, 수동 재전송 기능

2. **구독 키 관리**
   - 대책: 정기 갱신, 복수 키 관리

## 다음 단계

1. 이 문서의 리뷰와 승인
2. **Phase 1-2 구현 상황 확인**(✅ **완료: 모두 구현됨**)
3. 파일 연동용 데이터베이스 스키마 추가
4. PDF 생성 라이브러리 선정과 도입
5. **Phase 3: 파일 연동 기능** 구현 시작

## 참고 자료

- 요건 정의서: `docs/requirements/20250707_ats1-integration.md`
- ATS1 ATS API 사양서
- GitHub Issue: #37, #56, #57, #58

---

**참고**: 
- 이 문서는 구현 계획서이며, 실제 구현 시 상세 내용이 변경될 수 있다
- Phase 1-2의 구현이 완료된 것이 전제이다
- 보안에 관한 정보(구독 키 등)는 운영 환경의 관리 절차에 따라 취급한다