# 복수 섹션 연결 면접 구현 방침 정리

- 작성일: 2026-04-28
- 기안: dev1
- 상태: **Phase 1 중반 구현 중**(최종 갱신: 2026-05-01)
- 관련 리포지토리:
  - `app1-frontend` (`/Users/dev1/work/app1-frontend`)
  - `app1-ai-backend` (`/Users/dev1/work/app1-ai-backend`)
- 관련 문서:
  - 릴리스 계획: `docs/work/plan/2026/20260428-multi-section-interview-release-plan.md`
  - PR 체크리스트: `docs/work/plan/2026/20260428-multi-section-interview-pr-checklist.md`

---

## 0. 구현 상태(2026-05-01 갱신)

### 머지 완료

| # | 리포 | PR | 내용 |
|---|------|----|------|
| PR-3 | frontend | #3828 | `parseSectionsQuery` 추가(`src/utils/query-params.ts`) |
| PR-1 | ai-backend | #1554 | `selected/config.v2.yaml` 신규 + `SceneType` Literal에 `selected` 추가 + `SELECTED_AVAILABLE_SECTIONS` 상수 추가 |
| PR-2 | ai-backend | #1555 | `SectionTransitionManager`에 `requested_sections` 필터를 추가(지정 순서 존중 + 0부터 시작하는 재인덱스) |
| PR-1.5 | ai-backend | #1562 | `InterviewConfigResolver`에서 `selected` scene일 때 `SELECTED_AVAILABLE_SECTIONS`로부터 options[]를 동적으로 주입(prompt_version은 YAML 경로와 같은 값을 전파) |

### OPEN(리뷰 대기)

| # | 리포 | PR | 내용 |
|---|------|----|------|
| PR-4 | frontend | #3829 | multi-section용 Jotai atom(`requestedSectionsAtom` / `completedSectionsAtom` / `sectionProgressAtom`) |

### 미착수(Phase 1 중반~후반)

| # | 리포 | 내용 | 의존 |
|---|------|------|------|
| **PR-5** | ai-backend | DialogueManager + interview_response에서 sections를 실제 처리에 연결 | PR-1, PR-2(머지 완료) |
| PR-6 | ai-backend | SessionManager에서 sections를 DB에 영속화 | (병렬) |
| PR-7 | frontend | middleware에 sections 쿼리의 Cookie 저장을 추가 | (병렬) |
| PR-8 | frontend | `/interview/selected/[sessionId]` 엔트리 page를 신규 작성 | PR-3, PR-4, PR-7 |
| PR-9 | frontend | VH 오케스트레이터와 dialogue 전송 hook의 multi-section 대응 | PR-5, PR-8 |
| PR-10 | frontend | 진행 표시기·종료 화면의 multi-section 대응 | PR-9 |

### 다음에 착수할 것

**PR-5(API 배선)**: 머지 완료된 PR-1/PR-2 위에서 DialogueManager와 API 엔드포인트를 연결한다. 이것이 완료되면 **`/api/v1/interview-response`를 cURL/TestClient로 호출하면 selected scene + sections 필터가 동작하는** 상태가 되어 API 기반 통합 테스트가 성립한다.

### 당초 계획과의 차이

- **YAML 전략 변경**: 당초에는 `selected/config.v1.yaml`의 `options[]`에 표준 섹션을 빠짐없이 열거하는 안(B안)이었다. 구현 단계에서 「`STATUS_LIST`가 이미 진실의 원천인데 이중 관리는 불필요하다」는 리뷰 지적을 받아, `SELECTED_AVAILABLE_SECTIONS`를 `app/types/interview_sections.py`에 정의하고 resolver에서 동적으로 주입하는 방식(C안 수정)으로 변경(PR-1.5 #1562로 독립 PR화).
- **prompt_version 설계**: PR-1.5에서 `_build_selected_options`가 `prompt_version`을 인수로 받아 YAML 경로 템플릿 `interviews/{scene}/config.{prompt_version}.yaml`의 값을 전파하는 설계로 통일(매직 리터럴 배제).
- **scene 이름의 v1 → v2화**: `selected/config.v1.yaml`이 아니라 v2로 시작(trial v2와 같은 `gemini-2.5-flash-genai-oidc` 구성, `career_vision`은 v2 yaml이 없어 제외, 총 28건).

---

## 1. 개요·배경·목적

### 하고 싶은 것

service1 취업에서 제공하는 것과 같은 **「여러 면접 섹션(질문 테마)을 선택해 하나의 면접으로 연속 실행하는」** 기능을 app1 플랫폼에서 실현하고 싶다.

### 현재의 전제

| 항목 | 현황 |
|------|------|
| 동일 URL에서의 면접 베리에이션 전환 | 쿼리 파라미터 `interview_scene` / `interview_url`로 실현 완료 |
| 단일 섹션만 실행(focus 상당) | URL 경로 `/interview/focused/[type]/[sessionId]/`의 `[type]`으로 실현 완료 |
| 모의 면접(trial/mock) | `/interview/trial/[sessionId]/`로 실현 완료 |
| **복수 섹션을 하나의 면접으로 연결** | **미구현**(받는 창구만 존재) |

### 사용자 인식과의 대조

- 사용자는 「focus 파라미터로 1개 섹션만 실행할 수 있다」고 표현했지만, 구현상으로는 **쿼리 파라미터 `focus`가 아니라 URL 경로 `/interview/focused/[type]/`로 지정하는 방식**. 이 문서에서는 「focused 방식」이라고 부른다.
- 이미 `interview_url`에는 여러 path segment를 쓸 여지가 있고, `parseInterviewUrl()`은 **`sections: string[]`을 배열로 반환하는 설계**로 되어 있다(`src/configs/service1/index.ts:70-92`).

---

## 2. 중요한 발견(조사 하이라이트)

### ✅ 받는 창구는 양쪽 레이어에 이미 구현돼 있음

| 계층 | 위치 | 상태 |
|----|------|------|
| Frontend API request | `src/types/typescript-axios/api.ts:1165-1274` `InterviewRequestModel.sections: Array<string>` | **전송 필드 정의 완료** |
| Frontend hook (focused 계열) | `src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:88-111` | **배열로 전송하는 경로는 구현 완료**(참조원을 `parseInterviewUrl`에서 `parseSectionsQuery`로 바꾸면 selected 계열에서도 유용 가능) |
| Frontend middleware | `src/middleware.ts:17-23` `saveQueryParams` | **확장 용이**(배열에 `'sections'`를 추가하기만 하면 됨) |
| Backend request | `app/api/v1/interview_response.py:59-61` `sections: List[str]` | **수신 필드 정의 완료** |
| Backend session | `app/models/interview_session.py:48` `sections: Column(JSON)` | **DB 컬럼 정의 완료** |
| Backend YAML | `app/yaml/interviews/custom/config.*.yaml`의 `options[]` | **섹션 순서 정의의 틀 완비** |

### ❌ 실제 처리가 미연결

```
[Frontend] (selected 계열의 입구가 미구현)
           InterviewRequestModel.sections (타입은 정의 완료)
                                        ↓ (전송 경로는 focused 계열에 존재, selected 계열에서는 신규 분기)
[Backend]  request.sections (수신)  ──╳── (미사용, SessionManager.save_session의 인수로 넘겨질 뿐)
                                        ↓
           DialogueManager (YAML config의 전체 섹션을 실행) ← 필터 미구현
```

즉 **「Backend는 배열을 받는 타입을 갖고 있지만 실제 처리에 흘려보내지 않는다」, 「Frontend는 selected 계열 전용 엔트리가 없다」**는 상태.
양쪽 끝을 이으면 multi-section이 동작한다.

---

## 3. 현재 아키텍처 정리

### 3.1 Frontend

#### 쿼리 파라미터 → Cookie → Hook의 흐름

```
URL ?interview_scene=&interview_url=/interview/focused/gakuchika/strength/
   ↓ (middleware: src/middleware.ts:17-23)
Cookie 저장 (saveQueryParams)
   ↓
useInterviewConfig (src/hooks/use-interview-config.ts)
  - 우선순위: Cookie > DB(JobInterviewConfig) > Env > Default
  - allowQueryOverride=false인 Job에서는 Cookie 무시
   ↓
parseInterviewUrl()로 { interviewType, sections[] }로 분해
   ↓
InterviewRequestModel.sections로 API 전송
```

#### 주요 파일

| 역할 | 경로 |
|------|------|
| Middleware | `src/middleware.ts:17-23` / `src/middleware/save-query.ts` |
| 설정 hook (CSR) | `src/hooks/use-interview-config.ts:27-79` |
| 설정 (SSR) | `src/libs/interview-config.ts:22-144` |
| URL parser | `src/configs/service1/index.ts:70-92` |
| Focused 라우트 | `src/app/interview/focused/[type]/[sessionId]/page.tsx:9-49` |
| Trial 라우트 | `src/app/interview/trial/[sessionId]/page.tsx:10-53` |
| 면접 화면 v1/v2 | `src/components/contents/interview-screen/{v1,v2}/...` |
| VH 오케스트레이터 | `src/components/features/v2/engine1-viewer/components/vh-orchestrator.tsx:149-176` |
| 현재 섹션 atom | `src/components/contents/interview-screen/atoms/interview-screen-atoms.ts:96-97` `currentSectionScreenAtom` |
| 질문 가이드 연동 | `src/components/contents/interview-screen/components/agenda-manager.tsx` |

### 3.2 Backend (app1-ai-backend)

#### 섹션 정의의 이중 구조

1. **Python 코드** (`app/types/interview_sections.py`)
   - `STATUS_LIST`(110건 이상), `START_STATUS_LIST`, `END_STATUS_LIST`
   - `INTERVIEW_SECTIONS`: 각 섹션의 question / name 정의
   - `SceneType` Literal: API 검증

2. **YAML 설정** (`app/yaml/interviews/{trial,custom,...}/config.*.yaml`)
   - `fixed_opening` → `options[]` → `fixed_closing` 구성
   - `options[]`의 `name` / `order` / `prompt_version`으로 순서 있게 나열
   - 60개 이상의 커스텀 기업 설정이 존재

#### 진행 로직

```
POST /api/interview_response
  ↓
DialogueManager (app/services/dialogue_manager.py)
  ├─ status_list = section_transition_manager.get_opening_status_list()
  │     ↑ 여기서 YAML의 전체 섹션을 전개
  ├─ current_status_index로 현재 위치를 보관
  ├─ _update_status()로 섹션 간 전환
  │   - SUB_STATUS_START → ING → 평가 → 다음 섹션으로
  │   - binary_question에서 「합격 취급」이면 섹션 건너뛰기 가능
  └─ END_STATUS_LIST에 도달하면 is_finished=True
  ↓
SectionTransitionManager (app/services/section_transition_manager.py)
  - section_options를 YAML에서 전체 읽기(여기가 필터 지점)
  ↓
Memory: app/services/custom_memory/memory_history.py
  - 섹션별로 이력 분리(크로스 섹션 참조는 제한적)
```

---

## 4. 구현 방침안

### 설계의 3축

1. **어떻게 여러 섹션을 지정할 것인가**(URL/Query 설계)
2. **백엔드에서 지정한 섹션만 동적으로 구성할 것인가**(실행 제어)
3. **UX상 어떻게 이을 것인가**(중간 화면·진행 표시·종료 판정)

### 4.1 섹션 지정 방식(프런트 쪽 IF)

| 안 | 예 | 평가 |
|----|----|------|
| A. 경로 세그먼트 연결 | `/interview/focused/gakuchika/strength/self_pr/.../[sessionId]/` | **❌ 기각**: Next.js의 파일 기반 라우팅과 URL이 밀결합돼 있어, catch-all로 기술적으로는 흡수할 수 있어도 **섹션 10개 선택 시 URL이 극단적으로 길어져** 가독성·운용성 모두 부적합. 기존 focused/trial 개념에도 묶여 책임이 섞인다 |
| B. 구분 문자 | `/interview/focused/gakuchika+strength/[sessionId]/` | **❌ 기각**: URL 설계가 독자 사양이 되고 Next.js 관점에서도 부자연스럽다. focused 단일 섹션 계열에 multi-section 개념을 혼재시키게 된다 |
| **C. 전용 엔트리 + 쿼리(권장)** | `/interview/selected/[sessionId]?sections=gakuchika,strength,self_pr` | **✅ 권장**: 라우팅은 단일 `[sessionId]`만으로 완결. focused/trial과 완전히 분리한 독립 플로. 섹션 수가 늘어도 URL 구조는 불변. `saveQueryParams` 배열에 `sections`를 추가하기만 하면 Cookie를 통한 전파도 기존 패턴을 탄다 |

#### C안의 상세 설계

**새 라우트**:
```
src/app/interview/selected/[sessionId]/page.tsx
```

**URL 예**:
```
/interview/selected/abc123?sections=gakuchika,strength,self_pr
```

**Cookie 저장(middleware 확장)**:
```typescript
// src/middleware.ts:17-23
saveQueryParams([
  'interview_scene',
  'interview_url',
  'sections',          // ← 추가
  'company_code',
  'job_code',
  { name: 'callbackUrl', maxAge: 60 * 30, validate: isValidCallbackUrl },
])
```

**새 파서**(`src/configs/service1/index.ts`의 `parseInterviewUrl`은 **사용하지 않는다**. focused 계열의 레거시 IF와 분리한다):
```typescript
// src/libs/sections-query.ts (신설)
export function parseSectionsQuery(value: string | null): string[] {
  if (!value) return [];
  return value
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}
```

**`interview_url` Cookie와의 관계**:
- `interview_url`은 **focused/custom 계열의 레거시 IF**로 남긴다
- `selected` 계열에서는 `interview_url`을 참조하지 않는다(읽지도 않는다)
- `sections`는 단일 진실의 원천으로 독립 관리 → 이중 관리 문제가 발생하지 않는다
- `interview_scene`은 **공통 이용**(`selected` 계열에서도 `student` / `career` 등의 톤을 전환하기 위해)

**장점 정리**:
- 라우트 1개 파일 추가로 끝난다(catch-all이나 복합 segment 불필요)
- 섹션 수가 늘어도 URL 구조가 변하지 않아 로그·분석·URL 생성의 운용 비용이 일정
- `parseInterviewUrl`의 책임 비대화를 막을 수 있다(focused 계열의 순수성 유지)
- 향후 「섹션을 동적 UI로 고르게 하는 화면」을 만드는 경우에도 그 화면이 `?sections=...`를 조립해 리다이렉트하기만 하면 된다

### 4.2 백엔드 실행 제어 방침

`SectionTransitionManager` 초기화 시 「YAML의 전체 options」를 「요청 쪽 sections만」으로 필터한다.

```python
# 수정 포인트 (app/services/section_transition_manager.py)
class SectionTransitionManager:
    def __init__(
        self,
        config_yaml: ConfigDict,
        requested_sections: Optional[List[str]] = None,  # 추가
    ):
        all_options = config_yaml["sections"]["options"]
        if requested_sections:
            # 지정 순서를 존중하면서 필터
            name_to_opt = {o["name"]: o for o in all_options}
            self.section_options = [
                name_to_opt[name] for name in requested_sections
                if name in name_to_opt
            ]
        else:
            self.section_options = all_options
```

`DialogueManager.__init__`에서 `request.sections`를 위에 전달한다. `fixed_opening`과 `fixed_closing`은 YAML 그대로(greeting / closing은 항상 필요).

### 4.3 Backend에서 읽어 들이는 YAML 전략(중요: MVP 전에 반드시 확정)

#### 현재의 YAML 해석 로직

`app/services/interview_config_resolver.py:79-92`에서 경로는:
```python
"interviews/{scene}/config.{prompt_version}.yaml"
```

즉 `interview_scene`이 그대로 **YAML 디렉터리 이름**에 대응하는 설계. `app/yaml/interviews/` 아래를 들여다보면:

| 종류 | 예 | 구조 |
|------|----|------|
| 단일 섹션 면접 | `interviews/gakuchika/config.v1.yaml` | `options[]`에 `gakuchika` 1건뿐 |
| 모의 면접 | `interviews/trial/config.v1.yaml` | `options[]`에 `gakuchika, strength, weakness` 3건 |
| 커스텀 기업 | `interviews/custom/config.company2.yaml` | `options[]`에 기업별로 순서 있는 섹션 |
| 템플릿 | `interviews/_template/config.yaml` | DB화를 상정한 원본 소재(주석에 TODO) |

모든 YAML이 `fixed_opening: initial + greeting` / `fixed_closing: closing`을 **거의 같은 내용**으로 갖고 있다. 다른 것은 `options[]`와 운용 파라미터(model_name, competency_list 등).

#### selected 계열에서는 어느 YAML을 읽는가

| 안 | 내용 | 평가 |
|----|------|------|
| A. 기존 scene YAML 유용 | `?interview_scene=trial&sections=gakuchika,strength`로 `trial/config.v1.yaml`을 읽어 필터 | **❌ 기각**: 원래 YAML의 `options[]`에 없는 섹션(예: trial에는 `presentation`이 없음)을 지정하면 비게 된다. 「scene과 sections의 조합 가능성」을 문서로 운영하지 않으면 사고가 난다 |
| **B. 전용 YAML 신설(권장)** | `app/yaml/interviews/selected/config.v1.yaml`을 신규 작성하고 `options[]`에 **전체 표준 섹션을 빠짐없이 열거**. `?interview_scene=selected`를 필수화 | **✅ 권장**: resolver 수정 불필요, 임의의 섹션 조합 가능, selected 계열 전용 운용 파라미터를 독립적으로 가질 수 있고, `_template`의 DB화 TODO 방침과도 정합 |
| C. 동적 options 주입 | resolver를 수정해 `options[]`를 YAML 밖(`INTERVIEW_SECTIONS` / DB)에서 동적으로 구축 | **❌ 기각**: 「YAML이 진실의 원천」이라는 원칙이 무너지고 resolver 수정 범위도 넓다. Phase 3 이후의 DB화 페이즈에서 재검토 |

#### B안의 구체적인 이미지

신규 `app/yaml/interviews/selected/config.v1.yaml`:

```yaml
label: selected
num_sections: 1   # 런타임에 request.sections의 길이로 덮어씀
category_rate: 0.0001
order_rate: 0
language: ja

sections:
  fixed_opening:
    - name: initial
      prompt_version: v1
    - name: greeting
      prompt_version: v1
  fixed_closing:
    - name: closing
      prompt_version: v1
  options:
    # selected에서 이용 가능한 전체 표준 섹션을 빠짐없이 열거
    # (request.sections에 포함된 것만 SectionTransitionManager에서 필터를 통과)
    - { name: gakuchika,             order: [0], weight: 1.0, category: gakuchika, prompt_version: v1 }
    - { name: strength,              order: [1], weight: 1.0, prompt_version: v1 }
    - { name: weakness,              order: [2], weight: 1.0, prompt_version: v1 }
    - { name: self_pr,               order: [3], weight: 1.0, prompt_version: v1 }
    - { name: presentation,          order: [4], weight: 1.0, prompt_version: v1 }
    - { name: career_priority,       order: [5], weight: 1.0, prompt_version: v1 }
    - { name: career_vision,         order: [6], weight: 1.0, prompt_version: v1 }
    - { name: company_motivation,    order: [7], weight: 1.0, prompt_version: v1 }
    - { name: teamwork_experience,   order: [8], weight: 1.0, prompt_version: v1 }
    - { name: persistence_experience,order: [9], weight: 1.0, prompt_version: v1 }
    # ... 필요에 따라 추가
    # 업계별 섹션(Phase 2 이후에 추가 검토)
    # finance 계열·it 계열·manufacturing 계열 등

competency:
    prompt_path: competency.yaml
    model_name: gpt-4o-mini-2024-07-18
    temperature: 0
    competency_list:
      - 주체적 행동력
      - 지속적 행동력
      - 협조성
      - 성실성
      - 도전 정신

interviewer:
    model_name: gpt-4o-mini-2024-07-18
    temperature: 0.7
    max_token_limit: 2000
    execute_post_process: true

evaluation:
    prompt_path: evaluation.yaml
    model_name: gpt-4o-mini-2024-07-18
    temperature: 0
```

#### MVP(Phase 1)에 포함할 options의 범위

**110건 이상 전부를 첫날부터 망라할 필요는 없다.** Phase 1에서는 **service1의 `QUESTION_ITEMS_MAP`에서 실제로 제공할 예정인 섹션만**으로 좁히고, Phase 2 이후에 업계별 섹션을 추가한다:

- 프런트 쪽 `src/configs/service1/configs/questions.config.ts`에서 공개 중인 섹션군(`common.experience` / `common.values_behavior` / `common.aspirations_goals`)을 시작점으로, 처음에는 10~15건 정도로 시작
- 업계별(finance / it / manufacturing)은 Phase 2에서 추가

#### 검증(validation) 방침

- 백엔드에서 `request.sections` 중 `selected/config.v1.yaml`의 `options[]`에 없는 이름은 **경고 로그를 남기고 무시**한다(실패시키지 않는다)
- 전부 무시되어 비게 된 경우에만 400 에러
- 프런트의 `parseSectionsQuery`에도 동일한 화이트리스트 대조를 넣어 URL이 부정하면 조기에 걸러 낸다

#### scene과 sections의 조합 규칙

- `selected` 계열 기동 시에는 `interview_scene=selected`를 **필수**로 한다
- `interview_scene=custom`, `interview_scene=trial`, `interview_scene=gakuchika` 등의 경우 `/interview/selected/[sessionId]` 라우트는 오류(부정 조합으로 걸러 냄)
- middleware 또는 엔트리 page 안에서 가드

---

### 4.4 UX 설계

| 관점 | 방침 |
|------|------|
| **첫 인사** | 전체 섹션 시작 전에 1번만(기존 `fixed_opening` 유용) |
| **섹션 사이** | 짧은 구두 전환(VH 쪽 대사)으로 자연스럽게 잇는다. 중간 화면은 일부러 넣지 않는다(흐름을 끊지 않음) |
| **진행 표시** | 사이드바에 `2/5` 형식의 진행 표시기를 추가(기존 agenda-manager 확장) |
| **종료 판정** | 모든 `requested_sections`가 `END_STATUS_LIST`에 도달한 시점에 `is_finished=true` |
| **클로징** | `fixed_closing`을 1번만(기존 것 유용) |
| **focused 단일 섹션** | `sections.length === 1`의 특수 케이스로 동일 플로에서 처리(현재 동작과 호환) |

---

## 5. 필요한 변경 지점 목록

### 5.1 Frontend

| 우선도 | 파일 | 변경 내용 | 예상 LOC |
|--------|---------|---------|---------|
| A | `src/app/interview/selected/[sessionId]/page.tsx` | **신규 작성**. focused/trial과 독립한 엔트리. `searchParams.sections`를 읽어 면접 화면에 sceneType + sections를 전달 | ~80 |
| A | `src/middleware.ts:17-23` | `saveQueryParams` 배열에 `sections`를 추가 | ~3 |
| A | `src/libs/sections-query.ts` | **신규**. `parseSectionsQuery(value: string \| null): string[]`를 구현(쉼표 구분, trim, 빈 요소 제거) | ~20 |
| A | `src/hooks/use-interview-config.ts` | `selected` 계열용으로 `sections` 배열을 반환하도록 확장(Cookie 우선 → 환경/Default) | ~30 |
| A | `src/components/features/v2/engine1-viewer/components/vh-orchestrator.tsx:149-176` | `is_finished + post_section` 조합 판정으로 섹션 계속 vs 면접 전체 종료의 2단계 제어 | ~50 |
| A | `src/components/contents/interview-screen/atoms/interview-screen-atoms.ts` | `requestedSectionsAtom`, `completedSectionsAtom`, `sectionProgressAtom` 추가 | ~30 |
| A | `src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:88-111` | `selected` 계열에서는 `parseInterviewUrl`이 아니라 `parseSectionsQuery`를 쓰도록 분기(focused 계열은 현상 유지) | ~30 |
| B | `src/components/contents/interview-screen/components/agenda-manager.tsx` | 진행 표시기(n/m) 추가, 복수 섹션의 아젠다 통합 표시 | ~80 |
| B | `src/hooks/use-interview-session.ts` | `initialInterviewHistory`의 복수 섹션 재개 대응 확인 | ~30 |
| B | `src/hooks/use-trial-session.ts` | trial에서 multi-section을 허용할지 방침 결정(권장: 불가) | ~10 |
| C | `src/utils/company-custom-helper.ts` | 커스텀 기업의 multi-section 대응 여부 플래그 추가 | ~20 |
| C | `src/components/contents/thank-you/...` | 종료 화면에 「실시한 섹션 목록」을 표시 | ~40 |
| - | 테스트(parseSectionsQuery / hook / atom) | Vitest 단위 테스트 추가 | +200 |
| - | Storybook | 진행 UI 스토리 추가 | +60 |

**건드리지 않음(중요)**:
- `src/app/interview/focused/[type]/[sessionId]/page.tsx`
- `src/app/interview/trial/[sessionId]/page.tsx`
- `src/configs/service1/index.ts`의 `parseInterviewUrl`

→ 레거시 IF는 현재 동작 그대로 보존하고, `selected`를 완전 분리 레인으로 추가하기만 한다.

### 5.2 Backend (app1-ai-backend)

| 우선도 | 파일 | 변경 내용 | 예상 LOC |
|--------|---------|---------|---------|
| A | `app/yaml/interviews/selected/config.v1.yaml` | **신규 작성**. `fixed_opening` / `fixed_closing`은 기존과 같은 형식, `options[]`에 Phase 1에서 상정한 표준 섹션(10~15건)을 빠짐없이 열거 | ~80 (YAML) |
| A | `app/types/interview_sections.py` `SceneType` | `Literal`에 `"selected"`를 추가 | ~3 |
| A | `app/services/section_transition_manager.py:45-47` | `requested_sections` 인수 추가, `section_options` 필터. 지정 순서를 존중하면서 필터한다 | ~40 |
| A | `app/services/dialogue_manager.py:84-96` | `requested_sections`를 받아 TransitionManager에 전파 | ~20 |
| A | `app/api/v1/interview_response.py:91-194` | `request.sections`를 DialogueManager 초기화에 전달. `scene=selected`일 때만 활성화(다른 scene에서는 무시 + 경고) | ~30 |
| A | `app/services/session_manager.py:27-37` | `sections`를 실제로 DB에 저장·복원 | ~15 |
| A | `app/api/v1/interview_response.py` 검증(validation) | `selected/config.v1.yaml`의 `options[]`에 없는 섹션 이름은 경고 로그를 남기고 무시. 전부 무시되어 비면 400 | ~30 |
| B | `app/api/v1/interview_response.py` `InterviewResponseModel` | `completed_sections`, `remaining_sections`, `section_progress` 필드 추가 | ~30 |
| B | `app/services/custom_memory/memory_history.py` | 크로스 섹션 일관성을 위한 요약 전달 검토 | ~50 |
| C | `app/services/interview_config_resolver.py` | DB의 `JobInterviewConfig`로 multi-section 프리셋 저장을 지원(_template의 TODO 방침과 통합) | ~40 |
| C | `app/yaml/interviews/selected/config.v1.yaml` 업계별 추가 | Phase 2에서 finance/it/manufacturing 계열 섹션을 `options[]`에 추가 | 의존 |
| - | pytest | DialogueManager / TransitionManager / parseSectionsQuery 동등 로직의 단위 테스트 추가 | +300 |

### 5.3 횡단(DB / 설정)

| 항목 | 내용 |
|------|------|
| `JobInterviewConfig` (Prisma) | `interviewUrl`에 복수 섹션을 저장하는 운용 규칙 명문화(스키마 변경은 불필요할 전망) |
| `allowQueryOverride` | multi-section 지정 시의 동작 확인(false이면 DB 값이 절대적) |
| 인가·트라이얼 분기 | trial에서 multi-section을 허용할지(권장: 불가, 기업 면접만) |

---

## 6. 유지보수성 관점

### 6.1 좋은 점(채택해야 할 포인트)

1. **focused/trial과 완전히 분리한 새 엔트리 `/interview/selected/[sessionId]`를 만든다**
   - 레거시 IF(`parseInterviewUrl` / `focused/[type]` 라우트)에는 일절 손대지 않는다 → 기존 면접의 회귀 위험 제로
   - 새 플로는 새 파일만으로 완결되며 책임이 섞이지 않는다
   - 향후 multi-section 사양이 바뀌어도 `selected` 계열만 독립적으로 발전시킬 수 있다

2. **YAML의 `options[]`를 진실로 삼고, 요청은 필터로 다룬다**
   - 섹션 정의의 단일 정보원을 YAML로 유지
   - 새 섹션을 추가할 때는 YAML만 고치면 프런트·백 모두 따라갈 수 있다

3. **`fixed_opening` / `fixed_closing`은 기존 로직 유용**
   - greeting / closing 삽입은 이미 견고하게 동작하고 있다
   - 건드리지 않음으로써 회귀 위험을 최소화

4. **DialogueManager의 진행 로직은 건드리지 않는다**
   - status_list를 조립하는 단계에서 필터하기만 한다
   - 전환·평가·LLM 호출 본체는 무변경

5. **`saveQueryParams`의 기존 패턴에 태운다**
   - middleware 배열에 `'sections'`를 한 줄 추가하기만 하면 Cookie 저장·유효 기한·SameSite 등의 동작이 기존과 통일된다
   - Cookie 핸들링을 새로 작성하지 않는다

6. **`interviews/selected/config.v1.yaml`을 신설해 기존 YAML군과 같은 규약으로 나란히 둔다**
   - `interview_config_resolver.py`의 경로 해석 로직(`interviews/{scene}/config.{prompt_version}.yaml`)은 수정 불필요
   - `fixed_opening` / `fixed_closing`은 기존 YAML과 같은 내용으로 맞추며, Phase 3의 DB화 방침(`_template/config.yaml`의 TODO 주석)에도 그대로 올라탈 수 있다
   - `options[]`를 「selected에서 이용 가능한 전체 섹션의 화이트리스트」로 다룸으로써 부정 요청의 검증 기반도 겸한다

### 6.2 나쁜 설계를 피하기 위한 가드

| 주의점 | 대책 |
|--------|------|
| 매직 넘버 / 리터럴 참조 | `sections[0]` 직접 참조는 금지. `DEFAULT_FOCUSED_SECTION` 등 이름 있는 상수로 의도를 명시 |
| 매핑 하드코딩 | 섹션 이름 → 표시 이름의 매핑은 Record로 `src/types/`에 집약(CLAUDE.md 「설정과 로직을 분리한다」 원칙) |
| 타입 이중 정의 | `sections: string[]`의 타입은 API 타입(`InterviewRequestModel.sections`)을 import해 재사용하고 자체 정의하지 않는다 |
| 레이어 역류 | `types/` ← `libs/` ← `components/` 방향을 유지. `parseSectionsQuery`는 `libs/` 아래에 둔다 |
| 쿼리 파싱 구현 중복 | `parseSectionsQuery`를 공통화하고 page / hook / 다른 곳에서 매번 `value.split(',')`를 작성하지 않는다 |
| 프런트·백 사양 불일치 | `parseSectionsQuery`의 테스트 케이스를 backend 쪽 pytest에도 옮겨 적어 어긋남을 검출 |
| 커스텀 기업 설정과의 충돌 | `interview_scene=custom`일 때 `selected` 계열 기동을 허용할지·무효화할지 방침 결정(권장: `selected`는 `student/career` 등의 표준 scene만 허용) |

### 6.3 기존 지식과의 정합(CLAUDE.md에서)

- ✅ **기존 패턴 답습**: `saveQueryParams`의 등록 방식을 그대로 유용(자체 Cookie 핸들링을 작성하지 않음)
- ✅ **페어 설정 원칙**: `selected` 계열에서는 `interview_scene`과 `sections`를 페어로 다룬다(한쪽만 있으면 무효로 취급)
- ✅ **통일 로직**: 프런트의 `parseSectionsQuery` 테스트 케이스를 backend pytest에도 옮겨 적어 어긋남을 검출
- ✅ **테스트 주도**: parser / hook / atom / DialogueManager 모두에 단위 테스트 추가
- ✅ **책임 분리**: focused/trial과 selected를 URL 레벨에서 분리해 각 플로의 코드가 서로 섞이지 않는 설계

---

## 7. 공수 산정

### 전제
- 1인 환산, 프런트/백 양쪽을 다룰 수 있는 엔지니어
- 사양이 확정된 상태에서 시작(사양 책정 미팅은 미포함)

### 내역

| 공정 | 내용 | 공수 |
|------|------|------|
| **설계 페이즈** | URL 설계 확정, 진행 UI 설계, 엣지 케이스 도출, API I/F 정의 | 2~3인일 |
| **Backend P1** | TransitionManager / DialogueManager 필터 구현 | 2~3인일 |
| **Backend P2** | 엔드포인트·SessionManager 연결, 응답 확장 | 1~2인일 |
| **Backend 테스트** | pytest 단위·진행 시나리오 망라 | 1.5~2인일 |
| **Frontend P1** | catch-all 라우팅, atom 추가, API 전송 정합 | 2~3인일 |
| **Frontend P2** | VH 오케스트레이터의 전환 판정, 진행 UI, agenda 통합 | 2~3인일 |
| **Frontend 테스트** | Vitest hook / parser, Storybook | 1.5~2인일 |
| **통합 동작 확인** | dev 환경에서 scene/sections 조합 망라 | 1.5~2인일 |
| **QA 대응·수정 버퍼** | 버그 수정, UX 미세 조정 | 2~3인일 |
| **합계** | | **15.5~23인일(약 3~5주)** |

### 단계 릴리스 권장

| Phase | 내용 | 공수 |
|-------|------|------|
| **Phase 1: MVP** | 단일 기업(service1 상당)에서만 multi-section 동작. 중간 UX 최소, 진행 표시 없음 | 7~10인일 |
| **Phase 2: UX 강화** | 진행 표시기, agenda 통합, 종료 화면의 실시 섹션 표시 | 4~6인일 |
| **Phase 3: 확대 적용** | 커스텀 기업 대응, `JobInterviewConfig` 프리셋 저장, 운용 도구 정비 | 4~7인일 |

---

## 8. 리스크와 주의점

### 8.1 기술 리스크

| 리스크 | 영향 | 완화책 |
|--------|------|--------|
| LLM이 「여러 섹션에 걸친 일관성」을 유지하지 못해 대화가 단절 | UX 저하 | Phase 1에서는 섹션 간 요약 전달 없이 동작 확인, Phase 2에서 memory_history 수정을 별도 태스크로 분리 |
| `is_finished=true`의 2단계 의미(섹션 완료 vs 면접 완료) 구분을 틀림 | 면접이 중간에 끝난다/끝나지 않는다 | Backend 응답에 `interview_finished`를 신설(기존 `is_finished`는 마지막에만 true로 통일) |
| 커스텀 기업의 YAML과 충돌 | 기업 면접의 동작 변경 | `selected` 계열은 커스텀 기업 scene을 허용하지 않는 방침(또는 `interview_scene=custom`으로 `/interview/selected/` 기동 시에는 에러 or 무시 + 경고 로그) |
| `selected`와 `focused`의 책임 혼입 | 코드 유지보수성 저하 | URL 레벨·page 레벨·parser 레벨에서 완전 분리. `parseInterviewUrl`과 `parseSectionsQuery`를 다른 파일에 둔다 |
| VAD/VRM 에셋의 프리로드가 섹션 수에 의존 | 초회 로딩 지연 | `useInterviewPreload`의 발화 타이밍 변경이 불필요함을 확인(CLAUDE.md에 기재된 hook) |
| `?sections=`의 쿼리 문자열이 길어짐 | URL 길이 제한 / 공유 시 보기 좋지 않음 | 섹션 이름 1개는 20자 정도, 상정 최대인 10섹션이어도 200~300자 정도. 실용상 문제없지만 Phase 3에서 「사전 등록한 프리셋 ID 참조」 방식(`?preset=interview_2026q1`)으로의 이행을 선택지로 남긴다 |

### 8.2 사양 리스크

| 리스크 | 완화책 |
|--------|--------|
| 「어떤 섹션 조합을 허용할지」의 UI/UX가 미정의 | Phase 1은 고정 프리셋만, Phase 3에서 동적 선택 UI |
| trial(모의 면접)에서 multi-section을 허용할지 | 권장: 불가(평가·리포트 설계가 복잡해짐). 사양 확정 때 명문화 |
| FeedbackReport / Competency 평가가 복수 섹션을 전제로 하는지 | 기존 DB 스키마 확인 필요(`SessionEvaluations`, `UserCompetencies`) |

---

## 9. 오픈 퀘스천(사양 확정 전에 정리해야 할 점)

1. **대상 브랜드**: service1만? service4 / Service2 / App0 어디까지?
2. **상정 섹션 조합 수**: UI상 2~5섹션 상정? 최댓값은?
3. **시간 제약**: 1섹션 약 X분 × N으로 총 시간이 늘어나는데 상한을 둘 것인가?
4. **기존 `interview_scene=custom`(기업별 고정 YAML)과의 관계**:
   - `selected` 계열은 `student / career / public` 등의 표준 scene만 허용하고 `custom`은 금지하는 방침으로 괜찮은가?
   - 아니면 custom의 `options[]`를 클라이언트 쪽에서 다시 선택할 수 있게 할 것인가?
5. **리포트 출력**: Feedback Report는 전체 섹션을 통합해 낼 것인가, 섹션별로 나눌 것인가?
6. **진행 표시 단위**: 섹션 단위만? 아니면 각 섹션 안의 질문 수까지?
7. **중도 이탈 시 재개**: multi-section에서 두 번째 섹션 도중에 이탈한 경우, 재개 시 두 번째 섹션부터 복귀시킬 것인가, 처음부터인가?
8. **selected/config.v1.yaml의 초기 options[] 범위**: Phase 1에서 나열할 섹션 목록 확정(service1의 `QUESTION_ITEMS_MAP` 기준으로 10~15건 상정). 업계별 섹션은 Phase 2에서 추가하면 되는가?
9. **`interview_scene` 값**: `selected` 계열 기동 시 `interview_scene=selected`를 필수로 하는 방침으로 괜찮은가? 아니면 `student / career` 등 톤 차이를 허용할 것인가?(허용할 경우 YAML을 `interviews/selected/config.{tone}.yaml` 형식으로 여러 개 둔다)

---

## 10. 권장 진행 방식

1. **이 문서 리뷰** → 이해관계자와 방침 합의(특히 섹션 9)
2. **요건 정의서 작성** → `docs/requirements/20260428_multi-section-interview.md`(CLAUDE.md 준거)
3. **Phase 1 구현 계획 상세화** → 별도로 `docs/work/`에 Phase 1 전용 TODO 문서
4. **PoC 구현**(최소 경로): `/interview/selected/[sessionId]?sections=gakuchika,strength`로 2섹션 연속 실행을 dev에서 동작 확인
5. **Phase 1 → 2 → 3 단계 릴리스**

---

## 11. 참고: 조사 때의 주요 힌트

### Frontend 쪽 「여기에 변경이 집중되는」 4곳

1. `src/app/interview/selected/[sessionId]/page.tsx` → **신규 작성**(focused/trial과 분리한 독립 엔트리)
2. `src/middleware.ts:17-23` + `src/libs/sections-query.ts` → `sections` 쿼리의 Cookie 저장과 파싱 구현
3. `src/components/features/v2/engine1-viewer/components/vh-orchestrator.tsx:149-176` → 섹션 전환 판정
4. `src/components/contents/interview-screen/atoms/interview-screen-atoms.ts` → 진행 상태 atom 추가

### Backend 쪽 「여기에 변경이 집중되는」 4곳

1. `app/yaml/interviews/selected/config.v1.yaml` → **신규 YAML 작성**(selected 계열 전용 설정, `options[]`에 표준 섹션을 빠짐없이 열거)
2. `app/services/section_transition_manager.py` → `requested_sections`에 의한 섹션 필터
3. `app/services/dialogue_manager.py:84-96` → 요청 sections 전파
4. `app/api/v1/interview_response.py:91-194` → 수신 경로 연결 + scene=selected 한정 검증

### 이미 「대응이 끝난 인프라」 목록(추가 구현 불필요)

- ✅ `InterviewRequestModel.sections`의 송수신 정의
- ✅ `interview_sessions.sections` 컬럼
- ✅ `currentSectionScreenAtom`에 의한 현재 섹션 추적
- ✅ `useInterviewPreload`의 VRM/VAD 프리로드
- ✅ middleware의 `saveQueryParams` 구조(확장만 하면 이용 가능)
- ✅ `interview_scene` Cookie의 취급(selected 계열에서도 공용)

### 채택하지 않는 기존 자산

- ❌ `parseInterviewUrl()`(focused 계열의 순수성을 유지하기 위해 selected 계열에서는 사용하지 않음)
- ❌ `interview_url` Cookie(selected 계열에서는 참조하지 않고 레거시 IF 전용으로 보존)

---

**Next Step**: 섹션 9의 오픈 퀘스천에 대한 답변이 모두 갖춰지는 대로 Phase 1 구현 계획 문서를 작성한다.
