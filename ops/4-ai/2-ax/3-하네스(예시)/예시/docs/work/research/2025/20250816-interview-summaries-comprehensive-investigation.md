# Interview Summaries 종합 조사 리포트

**조사일**: 2025-08-16  
**대상**: 기업용 리포트의 `interview_summaries` 테이블(프런트엔드 표시 + 백엔드 생성 처리)

## 📋 조사 개요

기업용 리포트(`/company-report/[sessionId]`)에 표시되는 내용의 데이터 소스인 `interview_summaries` 테이블의 상세 구조와, 백엔드의 AI 요약 생성부터 데이터베이스 저장까지의 전체 흐름을 포괄적으로 조사.

---

# Part 1: 프런트엔드 표시 측 데이터 구조

## 🗄️ 데이터베이스 테이블 구조

### `interview_summaries` 테이블
```sql
CREATE TABLE interview_summaries (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  interview_report_id BIGINT NOT NULL, -- 참조: interview_reports.id
  state VARCHAR(255) NOT NULL,         -- 섹션명(예: "자기소개", "지원 동기")
  summary_content JSON NOT NULL,       -- 리포트 내용 JSON
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  deleted BOOLEAN DEFAULT FALSE,
  deleted_at TIMESTAMP NULL,
  
  INDEX idx_interview_report_id (interview_report_id),
  FOREIGN KEY (interview_report_id) REFERENCES interview_reports(id)
);
```

### 릴레이션 구조
```
InterviewSession → InterviewReport → InterviewSummary
    (1:1)             (1:N)             (1:N)
```

## 📝 summaryContent JSON 필드 구조

### TypeScript 타입 정의
```typescript
interface SummaryContent {
  appeal_points?: string;        // 어필 포인트(Markdown 형식)
  interview_summary?: string;    // 면접 요약(Markdown 형식)
  selection_basic_status?: string; // 전형 기초 상태(줄바꿈으로 구분한 목록)
}
```

### 필드 상세

#### 1. `appeal_points` - 어필 포인트
- **형식**: Markdown(제목 + 목록)
- **용도**: 후보자의 강점이나 특징적인 발언을 정리한 내용
- **표시**: 기업용 리포트의 「좋았던 점」 탭

#### 2. `interview_summary` - 면접 요약
- **형식**: Markdown(제목 + 목록)
- **용도**: 면접 전체의 인상과 답변의 특징을 요약
- **표시**: 기업용 리포트의 「요약」 탭

#### 3. `selection_basic_status` - 전형 기초 상태
- **형식**: 줄바꿈으로 구분한 텍스트(`- 항목명:평가` 형식)
- **용도**: 지망도, 입사 의욕, 기업 이해도 등의 기본 평가
- **표시**: 기업용 리포트의 「전형 기초 정보」 탭

## 🔍 구체적인 데이터 예

### Storybook에 정의된 목 데이터
```javascript
const mockInterviewSummary = {
  appeal_points: `### 어필 포인트 1
- 구체적인 성과를 수치로 제시하고 있다
팀에서 매출 목표 150%를 달성하는 결과를 남겼다
- 팀워크를 중시한 활동

### 어필 포인트 2
- 주체적인 행동력이 보인다
새로운 기획을 직접 제안하고 실행까지 주도한 경험이 있다
- 지속적인 개선 의식`,

  interview_summary: `### 면접 전체의 인상
- 명확하고 논리적인 답변
- 구체적인 예를 곁들인 설명
실제 체험담을 섞어 가며 알기 쉽게 설명하고 있다

### 답변의 특징
- 결론부터 말하는 구성
- 풍부한 체험담
학창 시절부터 아르바이트, 동아리 활동까지 폭넓은 경험이 있다`,

  selection_basic_status: `- 지망도:높음
기업 연구를 충분히 하고 구체적인 지원 이유를 말하고 있다
- 입사 의욕:강함
- 기업 이해:충분
- 질문의 질:양호`
};
```

## 🔄 프런트엔드의 데이터 조회 흐름

### 1. API 엔드포인트
```typescript
// 엔드포인트
GET /api/interview-report/[sessionId]/interview-summary?state={sectionName}

// 구현: src/app/api/interview-report/[sessionId]/interview-summary/route.ts
const summaryData = {
  appeal_points: content?.appeal_points ?? '',
  interview_summary: content?.interview_summary ?? '',
  selection_basic_status: content?.selection_basic_status ?? '',
};
```

### 2. React Hook에서의 사용
```typescript
// src/components/features/company-section-report/hooks/use-get-interview-summary.hook.ts
export const useGetInterviewSummary = (sessionId: string, sectionName: string) => {
  const [interviewSummary, setInterviewSummary] = useState<InterviewSummary | null>(null);
  
  const fetchInterviewSummary = useCallback(async () => {
    const response = await fetch(
      `/api/interview-report/${sessionId}/interview-summary?state=${encodeURIComponent(sectionName)}`
    );
    const data = await response.json();
    setInterviewSummary(data);
  }, [sessionId, sectionName]);
  
  return { interviewSummary, isLoading, error };
};
```

## 🎯 프런트엔드 표시 처리

### 컴포넌트 구조
```
CompanyReport
├── CompanySectionReport (섹션별)
│   ├── useGetInterviewSummary (데이터 조회)
│   └── SectionSummaryReport (표시)
└── SegmentedControl (탭 전환)
```

### 데이터 처리 방법

#### Markdown 파싱(appeal_points, interview_summary)
```typescript
// src/components/shared/section-summary-report/section-summary-report.tsx:38
const summaryItems: Record<string, Section[]> = {
  요약: interviewSummary.interview_summary ? parseSummary(interviewSummary.interview_summary) : [],
  좋았던점: interviewSummary.appeal_points ? parseSummary(interviewSummary.appeal_points) : [],
  // ...
};
```

#### 목록 형식 처리(selection_basic_status)
```typescript
// 줄바꿈 분할 + 선두 기호 제거
items: interviewSummary.selection_basic_status
  .split(/\n/)
  .map((line) => line.replace(/^[-・]\s*/, ''))
  .filter(Boolean)
```

---

# Part 2: 백엔드 생성 처리 상세

## 🔄 처리 흐름 전체상

### 1. **API 엔드포인트**
- **엔드포인트**: `POST /api/interview_summary/`
- **구현**: `app/api/v1/interview_summary.py`
- **파라미터**:
  ```python
  class PostInterviewSummaryRequest(BaseModel):
      session_id: str              # Interview session ID
      user_id: str                 # User ID  
      bucket_path: str | None      # S3 bucket path (optional)
      version: str = "v1"          # Summary version (default: v1)
  ```

### 2. **서비스 클래스**
- **구현**: `app/services/interview_summary/main.py`
- **클래스**: `InterviewSummaryService`
- **주요 메서드**: `summarize_interview()`

## 🗄️ 데이터베이스 모델

### InterviewSummary 모델 (`app/models/interview_summary.py`)
```python
class InterviewSummary(Base):
    __tablename__ = "interview_summaries"
    
    id = Column(BigInteger, primary_key=True, autoincrement=True)
    interview_report_id = Column(BigInteger, ForeignKey("interview_reports.id"))
    state = Column(String(191), nullable=False)        # 섹션명
    summary_content = Column(JSON, nullable=False)     # 요약 내용
    created_at = Column(DateTime(timezone=True), default=utc_now)
    updated_at = Column(DateTime(timezone=True), default=utc_now, onupdate=utc_now)
    deleted = Column(Boolean, default=False)
    deleted_at = Column(DateTime(timezone=True), nullable=True)
```

## 🧠 AI 요약 생성 처리

### 1. **데이터 조회**
```python
def _get_transcription(self, user_id: str, session_id: str, bucket_path: Optional[str]) -> Dict[str, list[list[str]]]:
    # S3/GCS에서 면접 데이터를 조회
    session_data = self._get_session_data(user_id, session_id, bucket_path)
    
    # 대화 데이터를 정형화 (greeting, closing, greeting_career는 제외)
    formatted_dialogues = {}
    for dialogue in session_data["dialogues"]:
        section = dialogue["section"]
        if section in ["greeting", "closing", "greeting_career"]:
            continue  # 요약 대상 외
            
        user_type = "면접관" if dialogue["user"] == "interviewer" else "지원자"
        formatted_dialogues.setdefault(section, []).append([user_type, dialogue["text"]])
```

### 2. **프롬프트 설정 (v1 버전)**
- **설정 파일**: `app/yaml/interview_summary/v1/summary.yaml`
- **요청 내용**: 면접 담당자로서 다음 전형이나 인사팀에 보낼 면접 인수인계 사항을 작성
- **출력 항목**:
  - `interview_summary`: 면접 요약(지원자에게서 들은 내용·면담 담당자가 전달한 내용)
  - `selection_basic_status`: 전형 기본 정보(취업 활동의 기준·타사 지원 현황)
  - `appeal_points`: 다음 면접 어필 포인트(특징적인 화제·역질문·추가 확인 내용)

### 3. **OpenAI API 호출**
```python
def _execute_prompt(self, input_variables: Dict[str, Any]) -> Dict[str, Any] | None:
    template = load_config_yaml_from_path(self.prompt_path)["summary"]["template"]
    prompt = template.format(**input_variables)
    
    completion = self.client.chat.completions.create(
        model=self.config['summary']['model_name'],
        messages=[{"role": "user", "content": prompt}],
        temperature=self.config['summary']['temperature'],
    )
    
    # JSON 형식으로 응답을 파싱
    return self._text_to_json(completion.choices[0].message.content)
```

## 💾 데이터베이스 삽입 처리

### 1. **InterviewReport 생성/조회**
```python
def _insert_interview_report(self, db: Session, user_id: str, session_id: str) -> str:
    # 기존 리포트 확인
    existing_report = db.query(InterviewReport)\
        .filter(InterviewReport.session_id == session_id).first()
    
    if existing_report:
        return str(existing_report.id)  # 기존 리포트의 ID를 반환
    
    # 신규 리포트 생성
    new_report = InterviewReport(session_id=session_id, user_id=user_id)
    db.add(new_report)
    db.flush()
    return str(new_report.id)
```

### 2. **InterviewSummary 삽입**
```python
def _insert_interview_summary(
    self, db: Session, interview_report_id: str, state: str, summary_content: Dict[str, Any]
) -> str:
    new_interview_summary = InterviewSummary(
        interview_report_id=interview_report_id,
        state=INTERVIEW_SECTIONS[state]["name"],  # 섹션명을 일본어로 변환
        summary_content=summary_content,          # AI가 생성한 요약 JSON
    )
    db.add(new_interview_summary)
    db.flush()
    return str(new_interview_summary.id)
```

## 📊 섹션 관리

### 섹션 정의 (`app/types/interview_sections.py`)
```python
INTERVIEW_SECTIONS: Dict[str, InterviewSection] = {
    'gakuchika': {
        'name': '학창 시절 주력 활동에 대해',
        'question': '학창 시절에 가장 힘을 쏟은 일에 대해 말씀해 주시겠습니까'
    },
    'strength': {
        'name': '강점에 대해', 
        'question': '강점에 대해 알려 주시겠습니까'
    },
    'company_motivation': {
        'name': '지원 동기에 대해',
        'question': '저희 회사에 지원한 이유를 알려 주세요'
    },
    # ... 업계 특화형 섹션(IT, 금융, 제조업)도 포함
}
```

### 처리 대상 섹션
- **처리 대상**: `STATUS_LIST`에 정의된 면접 섹션
- **제외 대상**: `greeting`, `closing`, `greeting_career` (인사 계열 섹션)
- **업계 특화**: IT, 금융, 제조업용 전문 섹션도 지원

## 🔧 버전 관리

### v1 (범용 요약)
- **프롬프트**: `app/yaml/interview_summary/v1/summary.yaml`
- **출력**: 기본 3항목(interview_summary, selection_basic_status, appeal_points)

### v2 (기업 특화형 분석)
- **프롬프트**: `app/yaml/interview_summary/v2/summary.yaml`
- **추가 설정**: `app/yaml/interview_summary/v2/aspects.yaml` (분석 관점 설정)
- **검증**: 구조화된 분석 결과의 검증 기능

### custom/기업 코드 (기업 전용 커스터마이즈)
- **디렉터리 구조**: `app/yaml/interview_summary/custom/{company_code}/`
- **설정 파일**: `config.yaml`, `summary.yaml`, `aspects.yaml`
- **예**: `custom/company2` - company2 전용 면접 요약 시스템
- **특징**: 기업 고유의 사업 특성·평가 관점에 특화한 프롬프트

## 🚀 비동기·백그라운드 처리

### Background Tasks
```python
@router.post("/", response_model=PostInterviewSummaryResponse)
async def post_interview_summary(params: PostInterviewSummaryRequest, background_tasks: BackgroundTasks):
    # 메인 처리: 요약 생성과 DB 저장
    interview_report_id = interview_summary_service.summarize_interview(
        db, params.user_id, params.session_id, params.bucket_path
    )
    
    # 백그라운드 태스크: Ats1 webhook 전송
    if interview_report_id:
        background_tasks.add_task(_send_ats1_webhook_background, 
                                params.session_id, interview_report_id)
```

## 📈 데이터 품질 보증

### 1. **JSON 구조 검증**
```python
def _text_to_json(self, response_text: str | None) -> Dict[str, Any] | None:
    # OpenAI API 응답에서 JSON 추출
    response_text = response_text.split('```json')[1].split('```')[0]
    response_json = json.loads(response_text)
    
    # v2 버전인 경우 추가 검증
    if self.version in VERSIONS_WITH_ASPECTS:
        if not self._validate_aspects_json_structure(response_json):
            return None
```

### 2. **에러 처리**
- **데이터 조회 실패**: S3/GCS에서 면접 데이터를 가져오는 중 에러
- **전사 부족**: 대화 데이터가 비어 있으면 처리 중단
- **AI 생성 실패**: OpenAI API 에러 시 롤백
- **DB 삽입 실패**: SQLAlchemy 에러 시 트랜잭션 롤백

---

# Part 3: 기업 전용 커스터마이즈 확장

## 🏢 기업 전용 커스터마이즈 구현

### custom/company2 구현 예

#### 디렉터리 구조
```
app/yaml/interview_summary/
├── v1/
├── v2/
└── custom/
    └── company2/
        ├── config.yaml
        ├── summary.yaml
        └── aspects.yaml
```

#### 서비스 클래스 수정안
```python
# app/services/interview_summary/main.py
def __init__(self, version: str = "v1"):
    self.version = version
    
    # custom/company 형식인 경우의 처리
    if version.startswith("custom/"):
        company_code = version.split("/")[1]
        self.config_path = f"{SUMMARY_CONFIG_BASE_PATH}/custom/{company_code}/config.yaml"
        self.prompt_path = f"{SUMMARY_CONFIG_BASE_PATH}/custom/{company_code}/summary.yaml"
        self.aspects_path = f"{SUMMARY_CONFIG_BASE_PATH}/custom/{company_code}/aspects.yaml"
    else:
        # 기존 v1, v2 처리
        self.config_path = f"{SUMMARY_CONFIG_BASE_PATH}/{version}/config.yaml"
        # ...
```

#### 프런트엔드 연동
```typescript
// company2 전용 요약인 경우
interviewSummaryApi.postInterviewSummaryApiInterviewSummaryPost({
  user_id: userId,
  session_id: sessionId,
  version: "custom/company2"  // 기업 코드 지정
})
```

#### 기업 전용 프롬프트 예
```yaml
# app/yaml/interview_summary/custom/company2/summary.yaml
summary:
  template: |-
    # company2 전용 면접 요약
    - 육아 지원·가족 대상 서비스에 대한 이해도도 평가
    - 소매업 적성과 팀워크를 중시하는 평가 관점
    
    # company2 전용 평가 항목
    - 가족층에 대한 공감력
    - 육아 경험·관심도
    - 고객 응대 서비스 적성
    # ...
```

### 확장성
- **복수 기업 대응**: `custom/{company_code}` 패턴으로 다른 기업도 쉽게 추가
- **업계 특화**: 기업의 사업 특성에 특화한 프롬프트·평가 관점
- **운용 유연성**: 기업마다 다른 출력 형식·분석 깊이에 대응

## 📊 데이터 특징

### 형식의 통일성
- **Markdown**: 구조화된 문서 형식으로 일관성 있게 표시
- **섹션 단위**: `state` 필드로 면접의 각 단계를 관리
- **JSON 저장**: 유연하게 항목을 추가할 수 있는 설계

### 성능 대책
- **캐시 기능**: 프런트엔드에 섹션 단위 캐시 구현
- **지연 로딩**: 표시할 때 필요한 섹션만 조회

### 확장성
- **기업 커스터마이즈**: `company-custom-report`로 기업 고유의 표시 형식에 대응
- **항목 추가**: JSON 형식이므로 새 평가 항목 추가가 쉬움

## 🔗 관련 파일

### 백엔드 구현
- `app/api/v1/interview_summary.py` - API 엔드포인트
- `app/services/interview_summary/main.py` - 메인 서비스 로직
- `app/models/interview_summary.py` - 데이터베이스 모델
- `app/types/interview_sections.py` - 섹션 정의

### 프롬프트 설정
- `app/yaml/interview_summary/v1/summary.yaml` - v1 요약 프롬프트
- `app/yaml/interview_summary/v1/config.yaml` - v1 설정
- `app/yaml/interview_summary/v2/summary.yaml` - v2 요약 프롬프트
- `app/yaml/interview_summary/v2/aspects.yaml` - v2 분석 관점 설정
- `app/yaml/interview_summary/v2/config.yaml` - v2 설정
- `app/yaml/interview_summary/custom/{company_code}/` - 기업 전용 커스텀 설정

### 프런트엔드 관련
- `src/app/api/interview-report/[sessionId]/interview-summary/route.ts` - 데이터 조회 API
- `src/hooks/use-interview-summary-api.ts` - 외부 API 연동 Hook
- `src/components/features/company-section-report/` - 리포트 표시 컴포넌트
- `src/components/shared/section-summary-report/` - 공통 리포트 표시
- `src/types/report.ts:50` - InterviewSummary 타입 정의

### Storybook 관련
- `src/components/shared/section-summary-report/section-summary-report.stories.tsx:58` - 목 데이터

## 💡 중요한 포인트

### 1. **섹션 단위 처리**
- 면접의 각 섹션(학창 시절 주력 활동, 강점, 지원 동기 등)마다 개별 요약을 생성
- 각 섹션은 독립된 레코드로 `interview_summaries` 테이블에 저장

### 2. **중복 처리 회피**
- 같은 `session_id`에 대한 리포트 생성은 1회만
- 기존 `interview_report`가 있으면 재사용

### 3. **업계 특화 대응**
- IT, 금융, 제조업용 전문 면접 섹션을 지원
- 섹션명은 일본어로 통일(`INTERVIEW_SECTIONS`의 `name` 필드)

### 4. **AI 요약 품질 관리**
- 프롬프트에서 구체적인 출력 형식을 지정
- 고유명사 삭제, 추측 배제 등의 품질 규칙을 적용
- JSON 구조의 엄격한 검증

### 5. **기업 전용 커스터마이즈**
- `custom/{company_code}` 패턴으로 복수 기업에 대응
- 기업의 사업 특성에 특화한 프롬프트·평가 관점
- 기존 시스템과 완전한 호환성 유지

---

**총괄**: 이 시스템은 면접 종료 후 자동으로 실행되어 프런트엔드의 기업용 리포트 기능의 기반 데이터를 생성한다. AI 기술을 활용한 고품질 면접 요약을 자동 생성해 기업의 채용 활동을 효율화한다. 기업 전용 커스터마이즈 기능으로 각 기업의 고유한 니즈에 대응하는 요약 시스템을 구축할 수 있다.