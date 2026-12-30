# 기업별 커스텀 클로징 메시지 구현 - 통합 조사 리포트

**작성일**: 2025-08-16  
**담당자**: Claude Code  
**목적**: 기업마다 다른 클로징 메시지를 커스터마이즈할 수 있게 하기 위한 종합 조사와 구현 방침

## 📋 조사 개요

이번 조사에서는 면접 종료 시 AI가 말하는 클로징 문구를 기업별로 커스터마이즈하는 기능의 구현에 관해 프런트엔드·백엔드·인프라 전반을 포괄적으로 조사했다.

## 🔍 프런트엔드 구현 조사 결과

### 현재 구현 구조

면접 종료 시의 AI 클로징 메시지는 다음 흐름으로 처리된다.

1. **백엔드 API**: `/api/interview/response`에서 AI 응답 생성
2. **프런트엔드**: 응답의 `is_finished` 플래그를 감시해 면접 종료 판정
3. **음성 재생**: 마지막 메시지를 음성 합성해 재생한 뒤 면접 완료 상태로 전환

### 구현 위치 상세

#### 1. 백엔드 API 연동 부분

**파일**: `src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts`

```typescript
// 90행: API 응답으로 DialogueRequest 구성
const request: DialogueRequest = {
  ...BASE_REQUEST,
  id: requestId,
  requestIndex: server_response.request_index,
  streamIndex: 0,
  userSentence: newMessage,
  selectedInterviewerId: selectedInterviewerId,
  assistantSentence: server_response.interviewer_response, // ← 클로징 메시지
  audio: { type: 'generated' },
  is_finished: server_response.is_finished, // ← 면접 종료 플래그
};
```

**API 호출**: `indexApiInterviewResponsePost`
- `promptVersion`: 기업 코드가 전달됨(예: `company` 파라미터)
- `sceneType`: 면접 장면 타입
- `interviewerId`: 선택된 면접관 ID

#### 2. 면접 종료 판정과 이벤트 발생

**파일**: `src/components/features/engine1-viewer/engine1-viewer.tsx`

```typescript
// 300행 부근: 음성 재생 종료 시 처리
request.onEnded = () => {
  if (request.is_finished) {
    transition('INTERVIEW_FINISHED'); // ← 면접 종료 이벤트 발생
  } else {
    transition('VH_STOPS_SPEAKING');
  }
};
```

#### 3. 상태 관리와 모달 표시

**파일**: `src/components/contents/interview-screen/hooks/use-enhanced-conversation-state-machine.hook.ts`

```typescript
// 12행: 면접 완료 상태
INTERVIEW_DONE: 'INTERVIEW_DONE',

// 26행: 면접 종료 이벤트
INTERVIEW_FINISHED: 'INTERVIEW_FINISHED',
```

**파일**: `src/components/contents/interview-screen/interview-screen.tsx`

```typescript
// INTERVIEW_DONE 상태에서 CompletionModal 표시
{getCurrentState() == 'INTERVIEW_DONE' && <CompletionModal handleInterviewClose={handleInterviewClose} />}
```

### 기업별 커스터마이즈 구현 상황

#### 현재 기업 코드 전달 방법

**파일**: `src/app/interview/custom/[company]/[sessionId]/page.tsx`

```typescript
// 35-36행: 기업 코드를 promptVersion으로 전달하고 있음
<InterviewScreen
  sceneType="custom"
  promptVersion={company} // ← URL 파라미터의 기업 코드
  feedbackPromptVersion={company}
  // ...
/>
```

#### 데이터 흐름

```
1. URL: /interview/custom/[company]/[sessionId]
   ↓
2. InterviewScreen: promptVersion={company}
   ↓
3. VirtualHumanViewer: API 호출 시 promptVersion 전달
   ↓
4. Backend API: promptVersion에 따라 클로징 메시지 생성
   ↓
5. Frontend: is_finished 플래그에 따라 AI 음성 재생 후 면접 종료
```

## 🔍 백엔드 구현 조사 결과

### AI 클로징 메시지 구현 위치

**`assistantSentence: server_response.interviewer_response`의 생성 흐름**:

1. **promptVersion 활용**: 프런트엔드에서 전달받은 기업 코드(`promptVersion`)로 설정 파일 결정
   - `interviews/{scene}/config.{prompt_version}.yaml`

2. **상태 관리**: 면접이 `closing` 상태가 되면 `is_finished=true` 설정

3. **프롬프트 템플릿**: `app/yaml/prompts/ja/status/closing.yaml`로 클로징 메시지 생성
   - 지원자 이름을 포함한 4단계의 감사·작별 인사
   - 100자 이내, 정중한 말투

### 클로징 메시지 생성의 전체 흐름

```
API Endpoint → DialogueManager → VirtualHumanService → 프롬프트 템플릿 → LLM
```

#### 1. API 엔드포인트 계층

**파일**: `app/api/v1/interview_response.py`

```python
# 107-113행: DialogueManager에서 interviewer_response 가져오기
interviewer_response, is_finished = (
    dialogue_manager.get_interview_response(
        request.applicantText,
        request.turn,
        request.reset,
    )
)

# 135-139행: 응답 구성
return InterviewResponseModel(
    request_index=request.requestIndex,
    interviewer_response=interviewer_response,  # ← 프런트엔드에 반환됨
    is_finished=is_finished,                   # ← 면접 종료 플래그
)
```

#### 2. 대화 관리 계층

**파일**: `app/services/dialogue_manager.py`

```python
# 67-69행: promptVersion에 따른 설정 파일 로딩
self.config_yaml = load_config_yaml_from_kwdargs_and_file_and_template(
    "interviews/{scene}/config.{prompt_version}.yaml", **kwargs
)

# 558-560행: 면접 종료 판정
if self.status in END_STATUS_LIST:  # ["closing", "closing_tutorial"]
    self.is_finished = True
    return
```

**상태 관리**: `app/types/interview_sections.py`
```python
END_STATUS_LIST = ["closing", "closing_tutorial"]
```

#### 3. 설정 파일 계층

**promptVersion 사용 예**:
- `interviews/custom/config.company11.yaml` (company62사)
- `interviews/custom/config.company2.yaml` (company2사)

**공통 클로징 설정**:
```yaml
# config.{promptVersion}.yaml 안
fixed_closing:
  - name: closing
    prompt_version: v1  # 프롬프트 템플릿 지정
```

#### 4. AI 응답 생성 계층

**파일**: `app/services/virtual_human_service/main.py`

```python
# generate_response 메서드에서 상태에 따른 응답 생성
elif status in END_STATUS_LIST:  # "closing" 또는 "closing_tutorial"
    # MODE_DIALOGUE에서 프롬프트 템플릿 사용
    response: AIMessage = self._create_interview_response(
        previous_result=applicant_text, 
        prompt_key=status,  # "closing" 또는 "closing_tutorial"
        **kwargs
    )
```

#### 5. 프롬프트 템플릿 계층

#### 일반 면접용 클로징

**파일**: `app/yaml/prompts/ja/status/closing.yaml`

```yaml
closing:
  template: |-
    System: 당신은 채용 면접 전문가입니다. 면접이 끝났으니,
    지원자에게 감사와 작별 인사를 해 주세요. 아래 절차로 말해 주세요.
    
    다음 4가지 내용을 순서대로 말해 주세요.
    1. 지원자가 말한 내용 중 인상 깊게 느낀 점·코멘트하고 싶은 점을 긍정적으로 정리해 전달한다.
    2. 면접이 끝났음을 전달한다.
    3. 시간을 내 준 것에 감사한다.
    4. 가까운 시일 안에 면접 결과를 연락하겠다는 뜻을 전달한다.

    # 제약 조건
    - 지원자의 이름을 부르며 인사해 주세요. 지원자의 이름은 {applicant_family_name} 님입니다.
    - 일본어로 100자 이내로 간결하게 말한다.
    - 채용 면접에 어울리는 정중한 말투를 사용한다.
    - 다음 단어는 사용하지 않는다:경청, 안녕히 가세요, 돌아가 주세요

    # 예:
    - 감사합니다, {applicant_family_name} 님의 ...라는 이야기가 특히 인상 깊었습니다.
      오늘 면접은 이상입니다. 전형 결과는 며칠 안에 알려 드리겠습니다.
```

#### 튜토리얼용 클로징

**파일**: `app/yaml/prompts/ja/status/closing_tutorial.yaml`

```yaml
closing_tutorial:
  template: |-
    System: 당신은 채용 면접 전문가입니다. 튜토리얼이 끝났으니,
    지원자에게 수고의 인사와 튜토리얼 완료 확인,
    실전 면접을 향한 격려 메시지를 전해 주세요.
    
    다음 내용을 순서대로 말해 주세요.
    1. 수고하셨습니다, 튜토리얼이 끝났음을 전달한다.
    2. 실제 면접에서도 긴장을 풀고 자연스럽게 말하도록 격려한다.
    3. 실전 면접으로 넘어갈 준비가 되었음을 전달한다.

    # 제약 조건
    - 지원자의 이름을 부르며 인사해 주세요. 지원자의 이름은 {applicant_family_name} 님입니다.
    - 일본어로 80자 정도로 간결하게 말한다.
    - 튜토리얼에 어울리는 친근하고 격려하는 말투를 사용한다.
    - 다음 단어는 사용하지 않는다: 전형, 결과, 연락, 면접관
```

## 🏗️ 기업별 폴더 분리 구현 방침

### 현재 프롬프트 로딩 구조

**프롬프트 템플릿 로딩 흐름**:
```
1. VirtualHumanService._get_prompt_template(prompt_key)
   ↓ prompt_key 예: "closing", "custom_closing_company2"
2. load_config_yaml_from_kwdargs_and_file_and_template()
   ↓ 경로 생성: f"prompts/{language}/status/{prompt_key}.yaml"
3. 최종 경로: app/yaml/prompts/ja/status/custom_closing_company2.yaml
```

**중요한 제약**:
- 파일 경로가 고정적으로 생성됨
- `prompts/{language}/status/` 하위에서만 검색
- 하위 디렉터리 대응은 현재 미구현

### ✅ 실현 가능한 접근 방법

#### 접근법 1: 하위 디렉터리 구조 도입(권장)

**폴더 구조**:
```
app/yaml/prompts/ja/status/
├── closing.yaml                    # 공통 클로징
├── closing_tutorial.yaml           # 튜토리얼용
├── custom/                         # 기업 커스텀 전용 폴더
│   ├── closing_company2.yaml
│   ├── closing_company11.yaml
│   └── greeting_company2.yaml
└── [그 밖의 표준 프롬프트]
```

**구현에 필요한 변경**:
1. `_get_prompt_template` 메서드 수정
2. 프롬프트 키에 따른 경로 분기 로직

```python
def _get_prompt_template(self, prompt_key: str) -> PromptTemplate:
    # 커스텀 프롬프트인 경우 하위 디렉터리 사용
    if prompt_key.startswith('custom_'):
        # custom_ 접두사를 제거하고 custom 디렉터리 안을 참조
        actual_key = prompt_key.replace('custom_', '', 1)
        file_path = f"prompts/{self.language}/status/custom/{actual_key}.yaml"
        config_key = actual_key  # YAML 파일 안의 키 이름
    else:
        file_path = f"prompts/{self.language}/status/{prompt_key}.yaml"
        config_key = prompt_key
    
    prompt_config = load_config_yaml_from_kwdargs_and_file_and_template(file_path)[config_key]
    # 이하 동일...
```

#### 접근법 2: 기업별 디렉터리 구조

**폴더 구조**:
```
app/yaml/prompts/ja/status/
├── closing.yaml                    # 공통
├── companies/                      # 기업별 폴더
│   ├── company2/
│   │   ├── closing_company2.yaml
│   │   └── greeting_company2.yaml
│   └── company11/
│       └── closing_company11.yaml
└── [그 밖의 표준 프롬프트]
```

### 설정 파일에서의 지정 방법

**기존 요건에 대응한 설정**:
```yaml
# config.company2.yaml
fixed_closing:
  - name: custom_closing_company2  # ← 기업 고유 프롬프트 키
    prompt_version: v1                 # ← 기존 prompt_version은 유지
```

**프롬프트 키와 파일명의 대응**:
- 설정: `custom_closing_company2` → 파일: `custom/closing_company2.yaml`
- 설정: `custom_greeting_company2` → 파일: `custom/greeting_company2.yaml`
- 설정: `custom_{섹션}_{기업명}` → 파일: `custom/{섹션}_{기업명}.yaml`

## 💡 기술적 구현 상세

### 1. 프롬프트 로딩 부분 수정

**대상 파일**: `app/services/virtual_human_service/main.py`

```python
def _get_prompt_template(self, prompt_key: str) -> PromptTemplate:
    # 커스텀 프롬프트 판정
    if prompt_key.startswith('custom_'):
        # custom_ 접두사를 제거하고 custom 디렉터리 안을 참조
        actual_key = prompt_key.replace('custom_', '', 1)
        file_path = f"prompts/{self.language}/status/custom/{actual_key}.yaml"
        config_key = actual_key  # YAML 파일 안의 키 이름
    else:
        # 기존 표준 프롬프트
        file_path = f"prompts/{self.language}/status/{prompt_key}.yaml"
        config_key = prompt_key
    
    try:
        prompt_config = load_config_yaml_from_kwdargs_and_file_and_template(file_path)[config_key]
    except FileNotFoundError:
        # fallback: 커스텀을 찾지 못하면 표준을 사용
        if prompt_key.startswith('custom_'):
            base_key = prompt_key.split('_')[1]  # "custom_closing_xxx" → "closing"
            return self._get_prompt_template(base_key)
        raise
    
    # 이하 기존 로직...
```

### 2. 에러 핸들링과 fallback

**안전성 확보를 위한 구조**:
```python
def _get_prompt_template_with_fallback(self, prompt_key: str) -> PromptTemplate:
    try:
        return self._get_prompt_template(prompt_key)
    except FileNotFoundError:
        if prompt_key.startswith('custom_'):
            # 커스텀 프롬프트를 찾지 못하면 표준 프롬프트로 fallback
            base_key = prompt_key.replace('custom_', '').split('_')[0]
            logging.warning(f"Custom prompt {prompt_key} not found, falling back to {base_key}")
            return self._get_prompt_template(base_key)
        raise
```

### 3. 설정 파일 측 호환성

**현재 설정과의 완전한 호환성**:
```yaml
# config.company2.yaml - 변경 없음
fixed_closing:
  - name: custom_closing_company2  # 프롬프트 키만 지정
    prompt_version: v1                 # 기존 prompt_version은 유지

# 새 기업도 같은 형식
fixed_closing:
  - name: custom_closing_newcompany
    prompt_version: v1
```

## 🔄 장단점 비교

### 접근법 1: 하위 디렉터리 구조

**장점**:
- ✅ 구현이 가장 단순
- ✅ 기업 프롬프트가 한곳에 모임
- ✅ 기존 코드에 대한 영향이 최소
- ✅ 파일 검색·관리가 쉬움

**단점**:
- ⚠️ 기업 수가 늘면 `custom/` 폴더가 비대해짐
- ⚠️ 기업 간 파일명 중복 리스크 있음

### 접근법 2: 기업별 디렉터리 구조

**장점**:
- ✅ 기업별 완전 분리
- ✅ 대규모 운영 시의 확장성
- ✅ 기업 고유 파일의 관리가 명확

**단점**:
- ⚠️ 프롬프트 키에서 기업명을 추출하는 로직이 필요
- ⚠️ 구현 복잡도가 다소 높음
- ⚠️ 디렉터리 구조의 깊이가 늘어남

## 🎯 권장 구현 전략

### Phase 1: 접근법 1 구현(권장)
```
app/yaml/prompts/ja/status/custom/
├── closing_company2.yaml
├── closing_company11.yaml
└── [앞으로의 기업 고유 프롬프트]
```

**이유**:
- 최소한의 구현으로 요건 충족
- 기존 시스템에 대한 영향이 최소
- 장래에 접근법 2로 이행하는 것도 가능

### Phase 2: 필요에 따라 접근법 2로 이행

**이행 조건**:
- 기업 수가 20곳 이상
- 기업당 프롬프트 수가 5개 이상
- 기업 간 프롬프트 관리의 독립성이 필요

## 🚨 구현 시 주의점

### 1. 하위 호환성
- 기존 표준 프롬프트(`closing.yaml` 등)는 변경 없음
- 기존 설정 파일의 동작에 영향 없음

### 2. 테스트 전략
```python
# 테스트 케이스 예
def test_custom_prompt_loading():
    # 커스텀 프롬프트가 정상적으로 로딩되는지
    assert load_custom_prompt("custom_closing_company2")
    
def test_fallback_to_standard():
    # 커스텀 프롬프트를 찾지 못할 때의 fallback
    result = load_prompt_with_fallback("custom_closing_nonexistent")
    assert result.template == load_prompt("closing").template
```

### 3. 개발·운영 흐름
1. **신규 기업 추가 시**: `custom/` 폴더에 기업 고유 프롬프트 추가(예: `closing_newcompany.yaml`)
2. **설정 업데이트**: `config.{기업}.yaml`에서 `custom_{type}_{기업}` 지정(예: `custom_closing_newcompany`)
3. **테스트**: 커스텀 프롬프트가 정상 동작하는지 확인

## 📈 기대 효과

### 비즈니스 측면
- 기업 브랜딩에 맞는 클로징 메시지
- 지원자 경험 향상
- 기업별 전형 프로세스 차별화

### 기술 측면
- 기존 시스템과의 완전한 호환성
- 신규 기업 추가 시 신속한 대응
- 표준화된 커스터마이즈 기법

### 운영 측면
- 프롬프트의 일원 관리
- 변경 이력 추적 가능
- 품질 보증 프로세스 확립

## 🔄 향후 확장 가능성

### 다국어 대응
- 영어판 프롬프트: `app/yaml/prompts/en/status/custom/`
- 각 기업의 해외 전개에 대응

### 다른 섹션으로의 전개
- 기업별 인사 메시지: `custom/greeting_{기업명}.yaml`
- 기업별 질문 프롬프트: `custom/{섹션}_{기업명}.yaml`

### 동적 설정 기능
- 관리 화면에서 프롬프트 편집
- A/B 테스트 기능
- 효과 측정·개선 사이클

## 🏁 결론

**실현 가능성**: ✅ 완전히 실현 가능

**권장 접근법**: 접근법 1(하위 디렉터리 구조)
- 구현 공수: 낮음
- 유지보수성: 높음
- 확장성: 중간

**요구 사양에 대한 대응**:
```yaml
# config.company2.yaml
fixed_closing:
  - name: custom_closing_company2  # ← 커스텀 프롬프트 지정
    prompt_version: v1                 # ← 기존 형식 유지
```

**실제 파일 배치**:
- 설정: `custom_closing_company2`
- 파일: `app/yaml/prompts/ja/status/custom/closing_company2.yaml`
- YAML 키: `closing_company2`

기업 고유의 커스터마이즈를 `custom/` 하위 디렉터리로 분리해 기존 표준 프롬프트와 명확히 구별할 수 있는 구조가 최적의 해법이다.

---

**다음 단계**: 이번 조사 결과를 바탕으로 구체적인 구현 계획(TODO 리스트)을 수립하고 단계적 구현 시작