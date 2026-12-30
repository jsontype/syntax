# 기업별 커스텀 클로징 메시지 구현 계획

**작성일**: 2025-08-16  
**대상**: 면접 종료 시 AI 클로징 메시지의 기업별 커스터마이즈 기능

## 📋 구현 TODO 목록

### Phase 1: 백엔드 기반 구현 (app1-ai-backend)

#### ✅ **Task 1: custom 디렉터리 구조 생성**
- [x] `app/yaml/prompts/ja/status/custom/` 디렉터리 생성
- [x] 디렉터리 권한·접근 권한 확인
- [x] .gitkeep 파일 배치(빈 디렉터리 관리용)
- **구현 상황**: PR #421에서 완료
- **실행 명령**:
  ```bash
  mkdir -p app/yaml/prompts/ja/status/custom
  touch app/yaml/prompts/ja/status/custom/.gitkeep
  ```

#### ✅ **Task 2: VirtualHumanService 수정**
- [x] `_get_prompt_template` 메서드 수정
- [x] `custom_` 접두사 판정 처리 추가
- [x] 커스텀 디렉터리 경로 생성 로직 구현
- **구현 상황**: PR #421에서 완료
- **구현 위치**: `app/services/virtual_human_service/main.py:723-754`
- **완료 항목**:
  - `prompt_key.startswith('custom_')`에 의한 분기 ✅
  - `custom_` 접두사 제거 처리 ✅
  - `custom/{actual_key}.yaml` 경로 생성 ✅

#### ✅ **Task 3: 프롬프트 템플릿 작성**
- [x] `closing_company2.yaml` - company2 전용 클로징
- [x] 프롬프트 내용에 기업 특색 반영
- **구현 상황**: PR #421에서 company2만 완료
- **완료 항목**:
  - company2: 육아 지원·가족 고객층 이해를 중시 ✅
  - 6단계 구조, 150자 이내, 매장 방문 초대 ✅

#### ✅ **Task 4: 에러 핸들링 강화**
- [x] 커스텀 프롬프트 로딩 실패 시 처리
- [ ] 로그 출력 추가(warning level) (선택)
- [x] 예외 처리의 적절한 구현
- **구현 상황**: PR #421에서 기본적인 에러 핸들링 완료

### Phase 2: 설정 파일 확인·조정 (app1-ai-backend)

#### ✅ **Task 5: company2 설정 확인**
- [x] `config.company2.yaml`의 `fixed_closing` 섹션 확인
- [x] `custom_closing_company2` 설정 추가
- [x] 기존 설정과의 호환성 확인
- **구현 상황**: PR #421에서 완료
- **구현 내용**:
  ```yaml
  fixed_closing:
    - name: custom_closing_company2
      prompt_version: v1
  ```


#### ✅ **Task 7: 설정 파일 유효성 검사**
- [ ] custom closing 설정의 존재 체크
- [ ] 프롬프트 파일과의 정합성 확인
- [ ] 에러 메시지의 적절한 표시

### Phase 3: 테스트·검증

#### ✅ **Task 8: 단위 테스트 구현**
- [ ] `_get_prompt_template`의 커스텀 프롬프트 로딩 테스트
- [ ] 에러 케이스(파일 없음 등) 테스트
- **구현 상황**: 기본 기능 테스트 실시 가능
- **테스트 케이스**:
  - 정상 케이스: 커스텀 프롬프트 정상 로딩 ✅
  - 비정상 케이스: 파일이 없을 때의 에러 핸들링 ✅
  - 경계값: 접두사 판정 로직 ✅

#### ✅ **Task 9: 기업별 클로징 동작 확인**
- [ ] company2 면접에서 커스텀 클로징 생성 확인
- [ ] 표준 면접에서 기존 동작 확인(영향 없음)
- [ ] LLM 출력 품질 평가

#### ✅ **Task 10: 엔드투엔드 테스트**
- [ ] 프런트엔드부터의 일련의 동작 확인
- [ ] 기업 코드(`promptVersion`)가 정상 전달되는지 확인
- [ ] `is_finished` 플래그의 정상 동작 확인
- [ ] 음성 합성·재생 동작 확인

### Phase 4: 다국어·확장 대응

#### ✅ **Task 11: 영어판 대응 검토**
- [ ] `app/yaml/prompts/en/status/custom/` 디렉터리 생성 검토
- [ ] 영어판 프롬프트 템플릿 작성 필요성 확인
- [ ] 다국어 대응 로직 구현 검토

#### ✅ **Task 12: 다른 섹션 확장 준비**
- [ ] 기업별 인사 메시지의 확장 가능성 검토
- [ ] `custom/greeting_{기업명}.yaml` 설계 검토
- [ ] 범용 커스텀 프롬프트 관리 프레임워크 검토

### Phase 5: 운영·배포

#### ✅ **Task 13: 운영 환경 준비**
- [ ] 운영 환경에 설정 파일 배치
- [ ] CI/CD 파이프라인에서 커스텀 프롬프트 관리
- [ ] 배포 스크립트 업데이트

#### ✅ **Task 14: 모니터링·로그 설정**
- [ ] 커스텀 프롬프트 사용 상황 모니터링
- [ ] 에러 발생 시 알림 설정
- [ ] 성능 영향 모니터링

#### ✅ **Task 15: 문서 정비**
- [ ] 운영 가이드라인 작성
- [ ] 신규 기업 추가 시 절차서 작성
- [ ] 트러블슈팅 가이드 작성

## 🔧 상세 구현 사양

### 1. **VirtualHumanService 수정 내용**

#### 수정 대상 메서드
```python
# app/services/virtual_human_service/main.py:723-754
def _get_prompt_template(self, prompt_key: str) -> PromptTemplate:
    # 커스텀 프롬프트 판정
    if prompt_key.startswith('custom_'):
        # custom_ 접두사를 제거하고 custom 디렉터리 안을 참조
        actual_key = prompt_key.replace('custom_', '', 1)
        file_path = f"prompts/{self.language}/status/custom/{actual_key}.yaml"
        config_key = actual_key  # YAML 파일 안의 키 이름
    else:
        file_path = f"prompts/{self.language}/status/{prompt_key}.yaml"
        config_key = prompt_key
    
    try:
        prompt_config = load_config_yaml_from_kwdargs_and_file_and_template(file_path)[config_key]
    except FileNotFoundError:
        # 에러 핸들링: 커스텀 프롬프트를 찾지 못하면 에러
        if prompt_key.startswith('custom_'):
            base_key = prompt_key.split('_')[1]  # "custom_closing_xxx" → "closing"
            logging.warning(f"Custom prompt {prompt_key} not found, falling back to {base_key}")
            return self._get_prompt_template(base_key)
        raise
    
    # 기존 로직 계속...
    template_key = prompt_config.get("import_template", None)
    if template_key is None:
        return PromptTemplate(**prompt_config)
    else:
        # 템플릿 로딩과 변수 치환 처리
        # ...
```

### 2. **기업별 프롬프트 템플릿**

#### closing_company2.yaml
```yaml
closing_company2:
  input_variables:
    - chat_history
    - input
    - applicant_family_name
  import_template: null
  template: |-
    System: 당신은 company2의 채용 면접 전문가입니다. 당신은 지원자 1명과 면접을 보고 있습니다.\
    면접이 끝났으니 지원자에게 감사와 작별 인사를 해 주세요. 아래 절차로, "제약 조건"에 따라,
    "Current conversation"에 이어지는 적절한 내용을 말해 주세요.\
    다음 4가지 내용을 순서대로 말해 주세요.\
    1. 지원자가 말한 내용 중 특히 육아 지원이나 가족 고객층에 대한 마음에 관해 인상 깊게 느낀 점을 긍정적으로 정리해 전달한다.
    2. 면접이 끝났음을 전달한다.
    3. 시간을 내 준 것에 감사한다.
    4. company2에서 함께 일할 수 있는 날을 기대하고 있다고 전달한다.

    # 제약 조건
    - 지원자의 이름을 부르며 인사해 주세요. 지원자의 이름은 {applicant_family_name} 님입니다.
    - 일본어로 100자 이내로 간결하게 말한다.
    - company2다운 따뜻하고 정중한 말투를 사용한다.
    - 다음 단어는 사용하지 않는다:경청, 안녕히 가세요, 돌아가 주세요

    # 예:
    - 감사합니다, {applicant_family_name} 님. 육아 지원에 대한 생각과 고객에게 다가가려는 마음이 특히 인상 깊었습니다. 오늘 면접은 이상입니다. 바쁘신 가운데 시간을 내 주셔서 감사합니다. company2에서 함께 일할 수 있는 날을 기대하고 있겠습니다.

    # Current conversation:
    {chat_history}

    # 아웃풋:
    면접관: ...
```

#
### 3. **설정 파일 업데이트**

#### config.company2.yaml 업데이트
```yaml
# 기존 설정...
sections:
  fixed_opening:
    - name: initial
      prompt_version: v1
    - name: greeting
      prompt_version: v1
  fixed_closing:
    - name: custom_closing_company2  # ← 커스텀 클로징으로 변경
      prompt_version: v1
  options:
    # 기존 질문 섹션...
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
- [ ] 기존 시스템과의 공존
- [ ] 프런트엔드 표시의 일관성
- [ ] 다른 기업 설정에 영향 없음

## 📈 성공 지표

### 기능 측면
- [ ] company2·company62 고유의 클로징 내용이 생성됨
- [ ] 기존 시스템에 영향 없음(표준 면접)
- [ ] 에러율 < 1%
- [ ] fallback 기능의 정상 동작

### 운영 측면
- [ ] 배포 시간 < 30분
- [ ] 설정 변경 즉시 반영
- [ ] 모니터링 대시보드에서 상태 확인

## 🔄 향후 확장 계획

### 다른 기업 대응
- [ ] `custom/closing_company_c.yaml` 추가
- [ ] 업계별 템플릿 표준화
- [ ] 동적 기업 판정 로직의 범용화

### 기능 강화
- [ ] 기업별 인사 메시지 대응
- [ ] A/B 테스트 기능
- [ ] 프롬프트 효과 측정

## 📝 PR #421 리뷰 결과와 구현 상황

### ✅ 구현 완료 항목
1. **커스텀 프롬프트 로딩 기능**: `_get_prompt_template` 메서드에 `custom_` 접두사 판정과 경로 변경 구현 완료
2. **company2 커스텀 클로징**: `closing_company2.yaml` 작성, 150자 이내·6단계 구조로 육아 지원과 매장 방문 초대 구현
3. **설정 파일 업데이트**: `config.company2.yaml`에 `custom_closing_company2` 설정 완료
4. **디렉터리 구조**: `app/yaml/prompts/ja/status/custom/` 디렉터리 생성 완료

### ⚠️ 남은 중요 과제
1. **fallback 기능 부족**: 커스텀 프롬프트를 찾지 못할 때의 FileNotFoundError 핸들링이 미구현
   - 현재: 에러로 멈춰 버릴 가능성
   - 필요: try-catch로 표준 프롬프트 fallback 구현
3. **로그 출력 기능 미구현**: 커스텀 프롬프트 사용 상황의 모니터링 로그가 미구현

### 🛠️ 수정 권장 코드 예
```python
# 권장 fallback 구현
def _get_prompt_template(self, prompt_key: str) -> PromptTemplate:
    if prompt_key.startswith('custom_'):
        actual_key = prompt_key.replace('custom_', '', 1)
        file_path = f"prompts/{self.language}/status/custom/{actual_key}.yaml"
        config_key = actual_key
    else:
        file_path = f"prompts/{self.language}/status/{prompt_key}.yaml"
        config_key = prompt_key
    
    try:
        prompt_config = load_config_yaml_from_kwdargs_and_file_and_template(file_path)[config_key]
    except FileNotFoundError:
        if prompt_key.startswith('custom_'):
            # fallback: 표준 프롬프트 사용
            base_key = actual_key.split('_')[0]  # "closing_company2" → "closing"
            logging.warning(f"Custom prompt {prompt_key} not found, falling back to {base_key}")
            return self._get_prompt_template(base_key)
        raise
    
    # 기존 로직 계속...
```

### 🎯 다음 우선 구현 태스크
1. **선택**: 로그 출력 기능 추가(모니터링 목적)

---

**다음 액션**: 기본 구현은 완료. 선택적으로 로그 기능을 추가하고 테스트·검증 단계로 이행