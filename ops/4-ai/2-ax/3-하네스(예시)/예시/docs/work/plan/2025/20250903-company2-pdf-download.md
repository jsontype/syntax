# company2사 대상 PDF 다운로드 기능 구현

## 개요
company2사 대상 기업 커스텀 리포트의 각 탭(피드백 리포트·전사)에 PDF 다운로드 기능을 구현한다.

## 구현 계획

### Phase 1: 기반 구축
- [ ] 필요한 패키지 설치(html2canvas, jspdf)
- [ ] PDF 생성용 커스텀 hook 작성 (`usePDFGenerator`)
- [ ] PDF 다운로드 버튼 컴포넌트 작성
- [ ] 기본 PDF 생성 기능 구현

### Phase 2: UI 통합
- [ ] company2 커스텀 리포트 컴포넌트에 통합
- [ ] 각 탭(report/transcript)에 다운로드 버튼 배치
- [ ] 로딩 상태·에러 핸들링 구현
- [ ] 사용성 테스트

### Phase 3: 최적화·품질 향상
- [ ] PDF 전용 스타일링 구현
- [ ] 파일명 자동 생성(날짜·세션 ID 포함)
- [ ] 화질·파일 크기 최적화
- [ ] 복수 섹션 대응(피드백 리포트)

## 기술 사양

### 의존 패키지
```bash
npm install html2canvas jspdf
npm install --save-dev @types/html2canvas
```

### API 설계
```typescript
interface PDFDownloadOptions {
  sessionId: string;
  tabType: 'report' | 'transcript';
  sectionNames?: string[]; // report 탭인 경우
  filename?: string;
  quality?: number; // 0.1 - 1.0
}

interface PDFGenerator {
  generatePDF: (options: PDFDownloadOptions) => Promise<void>;
  isGenerating: boolean;
  error: string | null;
}
```

### 파일 구성
```
src/components/shared/pdf-download-button/
├── index.ts
├── pdf-download-button.tsx
├── pdf-download-button.stories.tsx
└── hooks/
    ├── use-pdf-generator.hook.ts
    └── use-pdf-generator.hook.test.ts
```

## UI/UX 설계

### 버튼 배치
- **피드백 리포트 탭**: 오른쪽 위에 다운로드 버튼
- **전사 탭**: 마찬가지로 오른쪽 위에 다운로드 버튼
- **버튼 라벨**: "PDF 다운로드"
- **로딩 상태**: 버튼 비활성화 + 스피너 표시

### 파일명 규칙
```
company2_report_YYYYMMDD_HHMMSS.pdf
company2_transcript_YYYYMMDD_HHMMSS.pdf
```

## 구현 상세

### 1. PDF 생성 hook
```typescript
export const usePDFGenerator = () => {
  const [isGenerating, setIsGenerating] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const generatePDF = async (options: PDFDownloadOptions) => {
    // html2canvas + jsPDF implementation
  };

  return { generatePDF, isGenerating, error };
};
```

### 2. 통합 지점
- `company-custom-report-company2.tsx`의 각 탭 섹션에 배치
- 기존 `SegmentedControl` 옆에 버튼 배치
- `CompanySectionReport` 컴포넌트와의 연동

### 3. 테스트 전략
- [ ] 각 탭에서 PDF 생성 테스트
- [ ] 대량 데이터 생성 테스트
- [ ] 모바일·데스크톱에서 표시 확인
- [ ] 일본어 폰트 표시 확인

## 주의점
- PDF 생성은 무거운 처리이므로 로딩 표시 필수
- 메모리 사용량에 주의(큰 리포트의 경우)
- 브라우저의 인쇄 제한 고려
- 기존 리포트 표시에 영향을 주지 않도록 배려

## 완료 조건
- [ ] 각 탭에서 PDF 다운로드가 정상 동작
- [ ] 일본어가 올바르게 표시됨
- [ ] 로딩·에러 핸들링이 적절함
- [ ] 테스트가 모두 통과
- [ ] 사용성이 양호

## 비고
- 프로젝트의 PDF 생성 패턴으로서 타사 커스텀 리포트에도 전개 예정
- 성능·품질을 중시한 구현으로 한다
- 기존 컴포넌트 구조를 존중하고 파괴적 변경은 피한다