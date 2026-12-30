# 커스텀 기업 설정 패턴

## 기본 방침

**판단이 헷갈리면 기존의 다른 모집 설정을 확인해 기존 설계를 참고한다**

```bash
# 기존 설정 확인
ls app/yaml/interviews/custom/
cat app/yaml/interviews/custom/config.company3.yaml
cat app/yaml/interviews/custom/config.company28.yaml
```

---

## greeting/closing 설정 패턴

### 일반 패턴(커스텀 인사 없음)

기존 greeting/closing 을 쓰고 기본 프롬프트를 사용.

```yaml
# config.{company}.yaml
sections:
  fixed_opening:
    - name: initial
      prompt_version: v1
    - name: greeting
      prompt_version: v1  # 기본값
  fixed_closing:
    - name: closing
      prompt_version: v1  # 기본값
```

**필요 파일:**
- 없음(기존 파일 사용)

---

### 커스텀 패턴(기업 고유 인사말)

`prompt_version` 으로 기업 고유 프롬프트를 지정.

```yaml
# config.{company}.yaml
sections:
  fixed_opening:
    - name: initial
      prompt_version: v1
    - name: greeting
      prompt_version: {company}  # 기업 고유
  fixed_closing:
    - name: closing
      prompt_version: {company}  # 기업 고유
```

**필요 파일:**

1. 섹션 설정
```yaml
# app/yaml/sections/greeting/config.{company}.yaml
section: greeting
aspects_type: null
status_list:
  - ["custom_greeting_{company}", "start"]
```

```yaml
# app/yaml/sections/closing/config.{company}.yaml
section: closing
aspects_type: null
status_list:
  - ["custom_closing_{company}", "start"]
```

2. 프롬프트 파일
```yaml
# app/yaml/prompts/ja/status/custom/greeting_{company}_start.yaml
greeting_{company}_start:
  input_variables:
    - chat_history
    - input
    - interviewer_name
  import_template: null
  template: |-
    안녕하세요. 오늘 면담을 담당하는 {interviewer_name}입니다.
    ...
```

```yaml
# app/yaml/prompts/ja/status/custom/closing_{company}_start.yaml
closing_{company}_start:
  import_template: null
  template: |-
    System: 당신은 {company}의 채용 면접 전문가입니다.
    ...
    오늘 면담은 이것으로 마치겠습니다....
```

3. 상태 등록
```python
# app/types/interview_sections.py
START_STATUS_LIST: List[str] = [
    # ... 기존 항목 ...
    "custom_greeting_{company}",  # 추가
]

END_STATUS_LIST = [
    # ... 기존 항목 ...
    "custom_closing_{company}",  # 추가
]
```

---

## 프롬프트 파일 명명 규칙

| 패턴 | 파일 경로 | 키 이름 |
|---------|-------------|--------|
| 커스텀 greeting | `prompts/ja/status/custom/greeting_{company}_start.yaml` | `greeting_{company}_start:` |
| 커스텀 closing | `prompts/ja/status/custom/closing_{company}_start.yaml` | `closing_{company}_start:` |

---

## Frontend: company-custom-helper.ts 설정 예

```typescript
// src/utils/company-custom-helper.ts
{company}: {
  'feedback-report': false,       // 피드백 리포트 비표시
  'company-report': false,        // 기업 리포트 비표시
  'interview-results': false,     // 면접 결과 비표시
  'interview-audio': true,        // 커스텀 음성 사용
  'disable-submission': false,    // 제출 기능 유효
  'chat-sidebar': true,           // 채팅 사이드바 표시
  tutorial: false,                // 튜토리얼 없음
  customInterviewer: {
    '1': { greetingTemplate: 'student', name: '소라노 하나코' },
    '2': { greetingTemplate: 'student', name: '소라노 타로' },
  },
},
```

### customInterviewer 의 greetingTemplate 옵션

| 템플릿명 | 용도 |
|--------------|------|
| `student` | 신입용 표준 인사 |
| `career` | 경력용 표준 인사 |
| `counseling` | 카운슬링용 |
| `name-only` | 이름 확인만 |
| `greetingText` | 풀 커스텀 인사말(템플릿이 아닌 자유 텍스트) |

---

## Seed 설정의 기본 패턴

```jsonc
// prisma/seeds/{env}/data/jobs.json
{
  "companyCode": "{company}",
  "code": "{company}",
  "title": "{모집명}",
  // ...
  "interviewScene": "student",  // 또는 "career"
  "interviewUrl": "/interview/custom/{company}",
  "interviewEndUrl": "/interview-results/custom/{company}",
  "allowQueryOverride": false,
  "interviewLimit": 100,        // 실시 횟수 제한(기본은 있음)
  "atsConfig": {
    "daysAfterMax": 1,          // 최대 일수
    "daysAfterDefault": 100     // 기본 일수
  }
}
```

---

## 참고: 기존 기업 설정 예

### COMPANY39(company39)
- 커스텀 greeting/closing: 있음
- 평가 점수 비표시: 있음
- 음성 파일: 있음

### Company3
- 커스텀 greeting/closing: 있음
- 커스텀 종료 화면: 있음
- 섹션 수: 7-9

### Company28
- 커스텀 greeting/closing: 있음
- 음성 파일: 있음

**신규 구현 시에는 위의 기존 설정을 참고한다**
