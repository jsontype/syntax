# AP(파트타임) 체험 면접 설계 문서

## 개요

아르바이트·파트타임(AP)용 체험 면접 기능을 추가한다.

### URL 설계

```
https://app.entry-interview.app0.example/?company_code=company1&job_code=company1-part-time-trial&interview_scene=part_time&interview_url=/interview/trial-part-time
```

| 파라미터          | 값                                      |
| ----------------- | --------------------------------------- |
| `interview_scene` | `part_time` (신규 추가)                 |
| `interview_url`   | `/interview/trial-part-time` (신규 추가) |

### 신입·경력·파트타임 비교표

| 타이밍         | 화면       | 신입 (student)                    | 경력 (career)                     | 파트타임 (part_time)                       |
| -------------- | ---------- | --------------------------------- | --------------------------------- | ------------------------------------------ |
| **면접 실시 전** | 설문     | 없음                              | 없음                              | 있음(5문항)                                |
| **면접 실시 전** | 정보 입력란 | 이름, 후리가나, 대학명         | 이름, 후리가나, 기업명            | 이름, 후리가나, 소속(설문 완료 후)         |
| **면접 실시 중** | 시작 인사 | 성함과 대학명을...               | 성함과 소속 기업을...             | 성함을...(소속 없음)                       |
| **면접 실시 중** | 질문 항목 | 학창 시절 주력 활동, 강점, 약점  | 전 직장, 이직 사유, 강점          | 과거 경험(심층 질문), 건강 상태(일문일답)  |
| **면접 실시 중** | 종료 인사 | LLM 생성(긍정 코멘트 포함)       | LLM 생성(긍정 코멘트 포함)        | 고정 문구 「오늘은 이것으로 마치겠습니다...」 |
| **면접 실시 후** | 리포트   | 있음                              | 있음                              | 없음                                       |

---

## 1. 프런트엔드 설계

### 1.1 타입 정의 추가

**파일: `src/types/interview-scene.ts`**

```typescript
// InterviewSceneType에 'part_time'을 추가
export type InterviewSceneType = 'student' | 'career' | 'public' | 'self_pr' | 'presentation' | 'part_time';

// GreetingTemplateKey에 'part_time'을 추가
export type GreetingTemplateKey = 'student' | 'career' | 'public' | 'name-only' | 'en' | 'counseling' | 'part_time';

// INTERVIEW_SCENE_TYPE_LIST에 추가
export const INTERVIEW_SCENE_TYPE_LIST: InterviewSceneType[] = ['student', 'career', 'self_pr', 'public', 'part_time'];

// ORGANIZATION_TYPE_LABEL에 추가
export const ORGANIZATION_TYPE_LABEL: Record<InterviewSceneType, string> = {
  student: '대학명',
  career: '기업명',
  self_pr: '대학명',
  public: '소속',
  presentation: '대학명',
  part_time: '소속',
};

// INTERVIEW_QUESTIONS에 추가
export const INTERVIEW_QUESTIONS = {
  ja: {
    // ... 기존 ...
    part_time: {
      title: '지금부터 면접에서 다음 항목에 대해 질문하겠습니다.',
      items: ['과거 경험', '건강 상태'],
      description: '과거 경험을 심층 질문하고 건강 상태를 확인합니다.',
      duration: '면접 시간은 약 10분입니다.',
    },
  },
  en: {
    // ... 기존 ...
    part_time: {
      title: 'We will ask you the following items in the interview.',
      items: ['Motivation', 'Health condition'],
      description: 'We will dig deeper into your motivation and confirm your health condition.',
      duration: 'The interview will last about 10 minutes.',
    },
  },
};
```

### 1.2 면접관 추가

**파일: `src/types/interviewers.ts`**

```typescript
// 인사 텍스트(「성함」만, 소속 없음)
export const GREETING_TEXT_PART_TIME = GREETING_BASE.replace('{organization}', '성함');

// 인사 템플릿 맵에 추가
export const GREETING_TEMPLATES: Record<GreetingTemplateKey, string> = {
  // ... 기존 ...
  part_time: GREETING_TEXT_PART_TIME,
};

// 면접관 ID 8, 9를 신규 추가
'8': {
  index: '8',
  name: '스즈키 하나',
  imagePath: '/images/interviewer_female_office.png',
  voiceName: 'ja-JP-NanamiNeural',
  audioPath: '/audios/female-part-time',
  greetingText: GREETING_TEXT_PART_TIME.replace('{name}', '스즈키 하나'),
  tutorialGreetingText: TUTORIAL_GREETING_TEXT.replace('{name}', '스즈키 하나'),
},
'9': {
  index: '9',
  name: '다카하시 켄',
  imagePath: '/images/interviewer_male_office.png',
  voiceName: 'ja-JP-DaichiNeural',
  audioPath: '/audios/male-part-time',
  greetingText: GREETING_TEXT_PART_TIME.replace('{name}', '다카하시 켄'),
  tutorialGreetingText: TUTORIAL_GREETING_TEXT.replace('{name}', '다카하시 켄'),
},

// 면접관 선택 ID 매핑
CAN_SELECT_INTERVIEWER_IDS = {
  ja: {
    // ... 기존 ...
    part_time: ['8', '9'],
  },
  en: {
    // ... 기존 ...
    part_time: ['3'],
  },
};
```

### 1.3 설문 설정 파일

**파일: `src/configs/interview-forms/configs/company1-part-time-trial-v1.config.ts`**

```typescript
export const company1PartTimeTrialV1Config: QuestionGroupConfig = {
  questionGroupId: 'company1-part-time-trial-v1',
  title: '설문',
  description: '사전 설문입니다',
  completionUrl: '/interview-setup/enter-name-and-org',
  autoStart: false,
  questions: [
    // 1페이지: 근무 희망(2문항)
    [
      { subQuestionId: 'working-hours', title: '1일 근로 시간에 대해', ... },
      { subQuestionId: 'work-frequency', title: '근무 빈도에 대해', ... },
    ],
    // 2페이지: 통근·휴가(2문항)
    [
      { subQuestionId: 'transportation', title: '교통수단에 대해', ... },
      { subQuestionId: 'holiday-preference', title: '휴가에 대해', ... },
    ],
    // 3페이지: 시작 시기(1문항)
    [
      { subQuestionId: 'start-date', title: '근무 시작 시기에 대해', ... },
    ],
  ],
};
```

> **주의**: `completionUrl`은 `/interview-setup/enter-name-and-org`를 사용.
> `/interview-setup/enter-name`은 미들웨어의 `interviewSetupRedirect`가 가로채 무한 리다이렉트 루프가 되므로 사용할 수 없음.

### 1.4 설문 설정 불러오기

**파일: `src/configs/interview-forms/index.ts`**

`getQuestionGroupConfig()`가 `require(\`./configs/${questionGroupId}.config\`)`로 동적 로딩하므로, 설정 파일명이 `questionGroupId`와 일치하면 자동으로 불러온다.

- 파일명: `company1-part-time-trial-v1.config.ts`
- `questionGroupId`: `'company1-part-time-trial-v1'`

### 1.5 정보 입력란 대응

설문 완료 후 **이름·후리가나·소속**을 입력한다.

**대응 방침:**

- `completionUrl: '/interview-setup/enter-name-and-org'`를 사용
- `/interview-setup/enter-name-and-org/page.tsx`는 기존 `EnterName` 컴포넌트를 재사용
- `ORGANIZATION_TYPE_LABEL['part_time']` = `'소속'`으로 소속란 라벨이 자동 표시됨

**주의: 미들웨어와의 관계**

- `interviewSetupRedirect` 미들웨어는 `pathname === NEXT_PUBLIC_ENTRY_URL`(기본값 `/interview-setup/enter-name`)인 경우에만 동작
- `/interview-setup/enter-name-and-org`는 다른 경로이므로 미들웨어가 가로채지 않음

### 1.6 라우트 구성

**디렉터리: `src/app/interview/trial-part-time/`**

```
src/app/interview/trial-part-time/
├── page.tsx              # entry: check-job-state로 / 비entry: sessionId를 생성해 이동
├── check-job-state/
│   └── page.tsx          # CheckJobState (customInterviewPath="/interview/trial-part-time")
└── [sessionId]/
    └── page.tsx          # InterviewScreen (sceneType="trial_part_time")
```

기존 `trial-career`를 바탕으로 만든다. `sceneType`은 `"trial_part_time"`을 지정.

### 1.7 음성 파일

**디렉터리:**

- `public/audios/female-part-time/` — 스즈키 하나(ID 8)용
- `public/audios/male-part-time/` — 다카하시 켄(ID 9)용

각 디렉터리에 `greeting.wav`, `continue1.wav`, `continue2.wav`, `fillers1.wav`, `fillers2.wav`, `fillers3.wav`를 배치.

---

## 2. 백엔드 설계

### 2.1 SceneType 추가

**파일: `app/types/interview_sections.py`**

```python
SceneType = Literal[
    "trial",
    "trial_changing",
    "trial_part_time",  # 추가
    # ... 기존 ...
]
```

### 2.2 인터뷰 설정 YAML 작성

**디렉터리: `app/yaml/interviews/trial_part_time/`**

**파일: `app/yaml/interviews/trial_part_time/config.v1.yaml`**

```yaml
label: trial_part_time

num_sections: 2
category_rate: 0.0001
order_rate: 0.0001
language: ja

sections:
  fixed_opening:
    - name: initial
      prompt_version: v1
    - name: greeting_part_time
      prompt_version: v1
  fixed_closing:
    - name: closing_part_time
      prompt_version: v1
  options:
    - name: motivation_part_time
      order: [0]
      weight: 1.0
      category: motivation
      prompt_version: v1
    - name: health_condition
      order: [1]
      weight: 1.0
      prompt_version: v1

competency:
  prompt_path: competency.yaml
  model_name: gpt-4o-mini-2024-07-18
  temperature: 0
  verbose: true
  competency_list: [] # 파트타임은 역량 평가 없음

interviewer:
  model_name: gpt-4o-mini-2024-07-18
  temperature: 0.7
  max_token_limit: 2000
  execute_post_process: true
  verbose: true
  debug: false
  dev: false

evaluation:
  prompt_path: evaluation.yaml
  model_name: gpt-4o-mini-2024-07-18
  temperature: 0
  verbose: true
```

### 2.3 섹션 설정 YAML 작성

#### greeting_part_time 섹션

**파일: `app/yaml/sections/greeting_part_time/config.v1.yaml`**

```yaml
section: greeting_part_time
aspects_type: null
status_list:
  - ['greeting_part_time', 'start']
```

#### motivation_part_time 섹션(과거 경험 심층 질문)

**파일: `app/yaml/sections/motivation_part_time/config.v1.yaml`**

```yaml
section: motivation_part_time
aspects_type: motivation
status_list:
  - ['motivation_part_time', 'ask']
  - ['motivation_part_time', 'digging']
  - ['motivation_part_time', 'digging_continue']
  - ['motivation_part_time', 'digging_reaction']
  - ['motivation_part_time', 'transition']
```

#### health_condition 섹션(일문일답)

**파일: `app/yaml/sections/health_condition/config.v1.yaml`**

```yaml
section: health_condition
aspects_type: null
status_list:
  - ['health_condition', 'ask']
  - ['health_condition', 'confirm']
```

#### closing_part_time 섹션

**파일: `app/yaml/sections/closing_part_time/config.v1.yaml`**

```yaml
section: closing_part_time
aspects_type: null
status_list:
  - ['closing_part_time', 'end']
```

### 2.4 프롬프트 YAML 작성

#### 시작 인사

**파일: `app/yaml/prompts/ja/status/greeting_part_time_start.yaml`**

```yaml
greeting_part_time_start:
  input_variables:
    - chat_history
    - input
    - interviewer_name
  template: |-
    안녕하세요, 오늘 담당할 {interviewer_name}입니다.
    긴장하지 말고 편하게 이야기해 주시면 됩니다. 잘 부탁드립니다.
    그럼 먼저 성함을 알려 주시겠어요?
```

#### 과거 경험 질문

**파일: `app/yaml/prompts/ja/status/motivation_part_time_ask.yaml`**

```yaml
motivation_part_time_ask:
  input_variables:
    - chat_history
    - input
    - applicant_family_name
  template: |-
    System: 당신은 채용 면접 전문가입니다. 아르바이트·파트타임 면접을 담당하고 있습니다.
    지원자에게 과거 경험에 대해 질문해 주세요.

    # 제약 조건
    - 지원자의 이름은 {applicant_family_name} 님입니다.
    - 일본어로 50자 이내로 간결하게 질문한다.
    - 정중한 말투를 쓴다.

    # Current conversation:
    {chat_history}
    지원자: {input}
    면접관:
```

#### 건강 상태 질문

**파일: `app/yaml/prompts/ja/status/health_condition_ask.yaml`**

```yaml
health_condition_ask:
  input_variables:
    - chat_history
    - input
    - applicant_family_name
  template: |-
    System: 당신은 채용 면접 전문가입니다. 아르바이트·파트타임 면접을 담당하고 있습니다.
    지원자에게 건강 상태를 확인해 주세요. 일문일답 형식으로 간결하게 물어보세요.

    # 질문 예시
    - 업무에 지장이 있는 건강상의 문제가 있습니까?
    - 정기적으로 병원에 다녀야 합니까?

    # 제약 조건
    - 지원자의 이름은 {applicant_family_name} 님입니다.
    - 일본어로 30자 이내로 간결하게 질문한다.
    - 정중한 말투를 쓴다.
    - 한 가지만 묻는다.

    # Current conversation:
    {chat_history}
    지원자: {input}
    면접관:
```

#### 종료 인사(고정 문구)

**파일: `app/yaml/prompts/ja/status/closing_part_time_end.yaml`**

```yaml
closing_part_time_end:
  input_variables:
    - chat_history
    - input
  template: |-
    오늘은 이것으로 마치겠습니다. 바쁘신 중에 시간 내 주셔서 감사합니다.
```

---

## 3. 데이터베이스 설계

### 3.1 Jobs 테이블 설정

파트타임 체험용 잡 설정(seed data):

```typescript
{
  companyCode: 'company1',
  jobCode: 'company1-part-time-trial',
  title: 'AP 면접 체험',
  interviewScene: 'part_time',
  interviewUrl: '/interview/trial-part-time',
  interviewSetupUrl: '/interview-forms/company1-part-time-trial-v1',
  allowQueryOverride: true,
}
```

### 3.2 리포트 기능 비활성화

파트타임 면접은 리포트가 없으므로 다음 대응이 필요:

- `FeedbackReport` 생성을 건너뜀
- 면접 완료 후 이동 대상을 `/thank-you`로 직접 이동

---

## 4. 구현 단계

### Phase 1: 프런트엔드 기반

- [x] 타입 정의 추가 (`interview-scene.ts`) — `'part_time'`
- [x] 면접관 ID 8, 9 추가 (`interviewers.ts`)
- [x] 설문 설정 파일 작성 (`company1-part-time-trial-v1.config.ts`)
- [x] `/interview-setup/enter-name-and-org` 라우트 생성(미들웨어 회피)
- [x] 라우트 `/interview/trial-part-time/[sessionId]` 생성
- [x] 음성 파일 배치 (`public/audios/female-part-time/`, `male-part-time/`)
- [x] Seed data 갱신 (development / production)

### Phase 2: 백엔드 기반

- [ ] SceneType `trial_part_time` 추가
- [ ] 인터뷰 설정 YAML 작성 (`trial_part_time/config.v1.yaml`)
- [ ] 섹션 설정 YAML 작성 (greeting_part_time, motivation_part_time, health_condition, closing_part_time)
- [ ] 프롬프트 YAML 작성
- [ ] 리포트 건너뛰기 대응

### Phase 3: 통합·테스트

- [ ] 프런트↔백엔드 연결 확인
- [ ] 설문→이름 입력→면접 흐름 확인
- [ ] 질문·인사 동작 확인
- [ ] 리포트 없는 동작 확인

---

## 5. 기술적 주의 사항

### 5.1 미들웨어의 영향

`interviewSetupRedirect` 미들웨어(`src/middleware/interview-setup-redirect.ts`)는 `pathname === NEXT_PUBLIC_ENTRY_URL`(기본값: `/interview-setup/enter-name`)일 때 잡 API를 호출해 리다이렉트한다.

설문의 `completionUrl`에 `/interview-setup/enter-name`을 지정하면 무한 루프가 되므로 다른 경로 `/interview-setup/enter-name-and-org`를 사용한다.

### 5.2 Cookie 오염

`getServerSideInterviewConfig()`의 우선순위: Cookie → Job → Env → Default.
파트타임 체험을 테스트한 뒤 신입 면접을 실행하면 Cookie의 `interview_scene=part_time`이 남아 「소속」 라벨이 표시된다. 시크릿 브라우저를 쓰거나 Cookie를 삭제하면 해소된다.

### 5.3 명명 규칙

| 위치                              | 표기        | 예                                      |
| --------------------------------- | ----------- | --------------------------------------- |
| TypeScript 타입 (InterviewSceneType) | snake_case  | `'part_time'`                        |
| 백엔드 SceneType                  | snake_case  | `'trial_part_time'`                     |
| URL 경로                          | kebab-case  | `/interview/trial-part-time`            |
| 상수명                            | UPPER_SNAKE | `GREETING_TEXT_PART_TIME`               |
| 음성 디렉터리                     | kebab-case  | `public/audios/female-part-time/`       |
| 설정 파일명                       | kebab-case  | `company1-part-time-trial-v1.config.ts` |

---

## 6. 미결 사항

| 항목                      | 질문                         | 답변                                        |
| ------------------------- | ---------------------------- | ------------------------------------------- |
| 면접관 이름               | 스즈키 하나 / 다카하시 켄 고정? | ID 8 (스즈키 하나), ID 9 (다카하시 켄)로 구현 완료 |
| 과거 경험 심층 질문 횟수  | 몇 번까지 심층 질문할 것인가? |                                             |
| 건강 상태 질문 내용       | 구체적인 질문 항목은?        |                                             |
| 설문의 completionUrl      | 어디로 이동하는가?           | `/interview-setup/enter-name-and-org`       |
| 음성 합성                 | 파트타임용 고정 음성은?      | `greeting.wav`를 사용(표준 경로)            |
