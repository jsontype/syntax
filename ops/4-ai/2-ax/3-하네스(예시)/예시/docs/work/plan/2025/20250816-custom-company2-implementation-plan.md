# Custom/company2 면접 요약 시스템 구현 계획

**작성일**: 2025-08-16  
**대상**: `interview_summary` 하위에 기업 전용 커스터마이즈 구현

## 📋 구현 TODO 목록

### Phase 1: 백엔드 기반 구현 (app1-ai-backend)

#### ✅ **Task 1: 설정 디렉터리 구조 생성** 【완료】
- [x] `app/yaml/interview_summary/custom/company2/` 디렉터리 생성
- [x] 디렉터리 권한·접근 권한 확인
- **구현 완료**: PR #422

#### ✅ **Task 2: 설정 파일 작성** 【완료】
- [x] `config.yaml` - 기본 설정(model_name, temperature)
- [x] `summary.yaml` - company2 전용 프롬프트 템플릿
- [~~] `aspects.yaml` - 기업 고유 평가 관점 설정(**불필요**: v1 기반 구현이므로)
- **구현 완료**: 필요한 파일(config.yaml, summary.yaml)은 완료

#### ✅ **Task 3: InterviewSummaryService 클래스 수정** 【완료】
- [x] `__init__` 메서드에 custom 기업 코드 형식 처리 추가
- [x] 경로 해석 로직 구현(`CUSTOM_COMPANIES` 리스트 사용)
- [x] 기존 v1/v2와의 호환성 확보
- **구현 완료**: `app/services/interview_summary/main.py` 수정 완료

#### ✅ **Task 4: 유효성 검사 처리 추가** 【완료】
- [x] custom version의 존재 체크(`CUSTOM_COMPANIES` 리스트)
- [x] 설정 파일의 정합성 검증(`check_file_exists`)
- [x] 에러 핸들링 강화(FileNotFoundError, ValueError)
- **구현 완료**: `app/utils/yaml_loader.py` 수정 완료

### Phase 2: 프런트엔드 연동 구현 (app1-frontend)

#### ✅ **Task 5: company2 전용 요약 호출 처리**
- [ ] `version: "custom/company2"` 파라미터로 API 호출
- [ ] 면접 종료 시 자동 트리거 구현
- **구현 위치**: `src/components/contents/interview-screen/hooks/use-request-feedback-analytics.hook.ts`

#### ✅ **Task 6: 기업 코드 판정 로직**
- [ ] 세션 정보에서 기업 코드 가져오기
- [ ] company2인 경우의 조건 분기 구현
- [ ] 기본값(v1)과의 전환 로직
- **검토 사항**: 
  - `session?.user?.company_code`로 판정
  - 환경 변수를 통한 제어 옵션

### Phase 3: 테스트·검증

#### ✅ **Task 7: 기능 테스트**
- [ ] custom/company2로 요약 생성 테스트
- [ ] 생성되는 JSON 구조 확인
- [ ] 프런트엔드 표시 동작 확인
- [ ] 에러 케이스(파일 없음 등) 테스트

### Phase 4: 운영·배포

#### ✅ **Task 8: 운영 환경 준비**
- [ ] 운영 환경에 설정 파일 배치
- [ ] CI/CD 파이프라인에서 설정 파일 관리
- [ ] 모니터링·로그 설정 확인

## 🔧 상세 구현 사양

### 1. **설정 파일 구성**

#### config.yaml
```yaml
summary:
  model_name: "gpt-4"
  temperature: 0.3
```

#### summary.yaml
```yaml
summary:
  input_variables:
    - interview_transcript
    - section_name
  template: |-
    # company2 전용 면접 요약 의뢰
    - company2의 인사 담당자로서 면접 인계 메모를 작성
    - 육아 지원·가족 대상 서비스에 대한 이해도를 중시
    
    # company2 전용 평가 관점
    - 가족 고객층에 대한 공감력·이해도
    - 육아 경험·관심 유무
    - 소매업·접객 서비스 적성
    - 팀워크·협조성
    - 지속성·책임감
    
    # 출력 형식(기존과 동일한 JSON 구조)
    ```json
    {
      "interview_summary": "면접 요약(company2 관점)",
      "selection_basic_status": "전형 기본 정보", 
      "appeal_points": "어필 포인트(company2 특화)"
    }
    ```
    
    # 면접 섹션: {section_name}
    # 면접 대화 데이터
    {interview_transcript}
```

### 2. **서비스 클래스 수정**

```python
# app/services/interview_summary/main.py
CUSTOM_COMPANIES = ["company2"]  # 대응 기업 리스트

def __init__(self, version: str = "v1"):
    self.version = version
    
    if version.startswith("custom/"):
        company_code = version.split("/")[1]
        if company_code not in CUSTOM_COMPANIES:
            raise ValueError(f"Unsupported custom company: {company_code}")
            
        base_path = f"{SUMMARY_CONFIG_BASE_PATH}/custom/{company_code}"
        self.config_path = f"{base_path}/config.yaml"
        self.prompt_path = f"{base_path}/summary.yaml"
        self.aspects_path = f"{base_path}/aspects.yaml"
    else:
        # 기존 처리
        self.config_path = f"{SUMMARY_CONFIG_BASE_PATH}/{version}/config.yaml"
        # ...
```

### 3. **프런트엔드 구현**

```typescript
// src/components/contents/interview-screen/hooks/use-request-feedback-analytics.hook.ts
const useRequestFeedbackAnalytics = () => {
  // 기업 코드 판정
  const getInterviewSummaryVersion = () => {
    const companyCode = session?.user?.company_code;
    
    // company2인 경우에는 커스텀 버전을 사용
    if (companyCode === 'company2') {
      return 'custom/company2';
    }
    
    // 기본값은 v1
    return 'v1';
  };

  // 요약 생성 처리
  if (isEntryService) {
    const version = getInterviewSummaryVersion();
    interviewSummaryApi
      .postInterviewSummaryApiInterviewSummaryPost({
        user_id: userId,
        session_id: sessionId,
        version: version,  // 동적으로 버전 결정
      })
      .catch((error) => console.error('Interview summary generation failed:', error));
  }
};
```

## 🚨 주의 사항·리스크

### 보안
- [ ] 기업 고유 정보 유출 방지
- [ ] 프롬프트 인젝션 대책
- [ ] 접근 권한의 적절한 설정

### 운영
- [ ] 설정 파일 버전 관리
- [ ] 장애 시 fallback 처리
- [ ] 성능 영향 모니터링

### 호환성
- [ ] 기존 v1/v2 시스템과의 공존
- [ ] 데이터베이스 구조 변경 불필요
- [ ] 프런트엔드 표시의 일관성

## 📈 구현 상황과 다음 단계

### Phase 1 구현 완료 상황 ✅
- **설정 디렉터리**: `custom/company2/` 생성 완료
- **설정 파일**: `config.yaml`, `summary.yaml` 작성 완료
- **서비스 클래스**: `InterviewSummaryService`의 custom 대응 완료
- **유효성 검사**: 파일 존재 체크·기업 코드 검증 완료
- **구현 방식**: 기업 코드를 그대로 버전으로 사용(`version: "company2"`)

### PR #422 구현 상세
```python
# 구현된 사양
CUSTOM_COMPANIES = ["company2"]

# 버전 지정 예
version = "company2"  # custom/company2가 아니라 기업 코드를 직접 지정
base_path = f"{SUMMARY_CONFIG_BASE_PATH}/custom/{version}"
```

### 성공 지표(Phase 1)
- [x] company2용 설정 디렉터리 생성
- [x] 기존 시스템에 영향 없음(v1/v2 공존)
- [x] 적절한 에러 핸들링 구현
- [x] 설정 파일 유효성 검사 구현

## 🔄 향후 확장 계획

### 다른 기업 대응
- [ ] `custom/company_b`, `custom/company_c` 추가
- [ ] 업계별 템플릿 표준화
- [ ] 동적 기업 판정 로직의 범용화

### 기능 강화
- [ ] A/B 테스트 기능
- [ ] 프롬프트 효과 측정
- [ ] 요약 품질의 정량 평가

---

## 🔄 PR #422 구현 완료 리포트

### ✅ 완료 항목
1. **백엔드 기반 구현** - Phase 1 완료
   - custom/company2 디렉터리 구조 생성
   - config.yaml, summary.yaml 설정 파일 작성
   - InterviewSummaryService 클래스의 커스텀 기업 대응
   - 파일 존재·기업 코드 검증 유효성 검사

### 📝 구현 사양 상세
- **기업 코드 방식**: `version: "company2"` (direct company code)
- **경로 해석**: `custom/{company_code}/` 자동 구성
- **유효성 검사**: `CUSTOM_COMPANIES` 리스트 + `check_file_exists`
- **호환성**: 기존 v1/v2 시스템과 완전 공존

### 🚀 다음 액션
**Phase 2**: 프런트엔드 연동 구현 (Task 5-6)
**Phase 3**: 테스트·검증 (Task 7) 
**Phase 4**: 운영 환경 배포 (Task 8)

**중요**: `version: "custom/company2"` → `version: "company2"`로 사양 변경