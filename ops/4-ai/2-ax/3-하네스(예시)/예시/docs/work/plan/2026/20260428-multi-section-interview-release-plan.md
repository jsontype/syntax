# 복수 섹션 연결 면접 릴리스 계획 / PR 분할 계획

- 작성일: 2026-04-28
- 최종 갱신: **2026-05-01**
- 관련 문서: `20260428-multi-section-interview-implementation.md`
- 대상 릴리스: **release/20260518**(2026-05-18 릴리스 예정)
- 대상 리포지토리:
  - `app1-frontend` (`/Users/dev1/work/app1-frontend`)
  - `app1-ai-backend` (`/Users/dev1/work/app1-ai-backend`)

## 진행 상황 요약(2026-05-01)

- ✅ Phase 0 (PR-3) 완료
- ✅ Phase 1 선행 3건(PR-1 / PR-2 / **PR-1.5 ※계획 외 추가**) 완료
- 🟡 PR-4(frontend atoms) OPEN 리뷰 대기
- ⏳ Phase 1 중반(PR-5 / PR-6 / PR-7) 미착수 ← **다음 작업은 여기부터**
- ⏳ Phase 1 후반(PR-8 / PR-9 / PR-10) 미착수

> **PR-1.5(계획 외 추가)**: PR-1 리뷰 과정에서 "options[]를 YAML에 나열하면 `STATUS_LIST`와 이중 관리가 된다"는 지적을 받아, `InterviewConfigResolver._build_selected_options`에서 동적으로 주입하는 방식으로 변경했다. 당초 계획의 PR-1에서 resolver 수정분을 떼어내 별도 PR로 만들었다(#1562, `feature/multi-section-resolver-selected-options` 브랜치, release/20260518 베이스).

---

## 1. 릴리스 개요

`/interview/selected/[sessionId]?sections=...`를 새 엔트리로 하여 multi-section 면접 기능을 도입한다. **PR은 기능 단위로 10건으로 분할**해, 병렬 작업성과 리뷰 용이성을 최대화한다.

### 큰 방침

| 규칙 | 내용 |
|------|------|
| **R1: 베이스 브랜치 선택** | 기존 동작에 영향이 없는 PR → `main` 직행 / 영향이 있는 PR → `release/20260518` |
| **R2: PR 크기** | PR 1건당 기능 1개·100~250 LOC 정도(YAML/테스트 제외) |
| **R3: 어중간한 배선을 만들지 않는다** | 「호출하는 쪽은 미구현인 채 인터페이스만 추가」 같은 TODO 주석을 남기지 않는다. 인터페이스는 「호출되지 않을 때의 기본 동작」이 완결된 형태로 도입한다 |
| **R4: 병렬화** | 의존성이 없는 PR은 병행한다. 의존성이 있는 PR은 「의존 대상 PR 브랜치를 base로 한 stacked PR」로 선행 착수한다 |
| **R5: 하위 호환** | 기존 focused / trial / custom 면접의 동작은 일절 바꾸지 않는다 |

### 브랜치 운용

```
main
 └─ release/20260518 ── 영향이 있는 PR을 여기에 모은다 → 5/18 릴리스
       └─ feature/multi-section-* ── 각 기능 브랜치
              └─ 의존 관계가 있으면 부모 브랜치를 base로 하여 stacked PR
```

---

## 2. PR 목록(합계 10건)

### 범례
- 🟢 **영향 없음**(**신규 파일 추가만**, 기존 코드 무수정) → 베이스: `main`
- 🟡 **영향 있음**(기존 파일 변경을 포함. 하위 호환이어도 기존 차분은 릴리스 관리 대상) → 베이스: `release/20260518`
- 🟣 **의존 있음** → 베이스: 의존 대상 PR 브랜치(머지 후 release/20260518로 전환)

> **판단 기준 보충**: 「기존 파일에 추가 기재·타입 확장·하위 호환 옵셔널 인수 추가」도 기존 코드 변경으로 보고 🟡로 분류한다.
> 동작에 영향을 줄 위험이 극히 작더라도, 릴리스 시점의 차분 관리상 release 브랜치에 올려야 할 책무가 있다.

### Phase 0: `main`에 병렬로 올리는 1건(순수한 신규 파일 추가)

| # | 리포 | 제목 | 베이스 | 영향 | 예상 LOC | 상태 |
|---|------|---------|--------|------|---------|------|
| **PR-3** | app1-frontend | feat: sections 쿼리 파서 parseSectionsQuery 추가 | `main` | 🟢 | ~30 + 테스트 100 | ✅ MERGED (#3828) |

> PR-1(YAML 추가 + SceneType Literal 확장) / PR-2(기존 메서드에 인수 추가) / PR-4(기존 atoms.ts 끝에 추가 기재)는 모두 기존 파일을 편집하므로 Phase 1로 재분류했다.

### Phase 1: `release/20260518`에 쌓아 올리는 10건(PR-1.5를 계획 외 추가)

| # | 리포 | 제목 | 베이스 | 영향 | 예상 LOC | 의존 | 상태 |
|---|------|---------|--------|------|---------|------|------|
| **PR-1** | app1-ai-backend | feat: selected 계열 전용 YAML + SceneType + SELECTED_AVAILABLE_SECTIONS 추가 | `release/20260518` | 🟡 | YAML 80 + types 30 | (병렬) | ✅ MERGED (#1554) |
| **PR-1.5** | app1-ai-backend | feat: InterviewConfigResolver에서 selected scene의 options[]를 동적 주입 | `release/20260518` | 🟡 | ~30 | PR-1 | ✅ MERGED (#1562) |
| **PR-2** | app1-ai-backend | feat: SectionTransitionManager에 requested_sections 필터 기능 추가 | `release/20260518` | 🟡 | ~80 + 테스트 200 | (병렬) | ✅ MERGED (#1555) |
| **PR-4** | app1-frontend | feat: multi-section용 Jotai atom 추가 | `release/20260518` | 🟡 | ~40 + 테스트 60 | (병렬) | 🟡 OPEN (#3829) |
| **PR-5** | app1-ai-backend | feat: DialogueManager와 interview_response 엔드포인트에서 sections를 실제 처리에 연결 | `release/20260518` | 🟡 | ~70 + 테스트 150 | PR-1, PR-2 | ⏳ 다음 착수 |
| **PR-6** | app1-ai-backend | feat: SessionManager에서 sections를 DB에 영속화 | `release/20260518` | 🟡 | ~30 + 테스트 80 | (병렬) | ⏳ 미착수 |
| **PR-7** | app1-frontend | feat: middleware에 sections 쿼리의 Cookie 저장 추가 | `release/20260518` | 🟡 | ~10 + 테스트 40 | (병렬) | ⏳ 미착수 |
| **PR-8** | app1-frontend | feat: /interview/selected/[sessionId] 엔트리 page 추가 | 🟣 PR-7 브랜치 | 🟡 | ~150 + 테스트 80 | PR-3, PR-4, PR-7 | ⏳ 미착수 |
| **PR-9** | app1-frontend | feat: VH 오케스트레이터와 dialogue 전송 hook을 multi-section 대응 | 🟣 PR-8 브랜치 | 🟡 | ~120 + 테스트 120 | PR-5, PR-8 | ⏳ 미착수 |
| **PR-10** | app1-frontend | feat: 진행 인디케이터와 종료 화면의 multi-section 대응 | 🟣 PR-9 브랜치 | 🟡 | ~150 + 테스트 100 + Storybook 80 | PR-9 | ⏳ 미착수 |

---

## 3. 각 PR의 상세 사양

### PR-1: selected 계열 전용 YAML 추가 🟡

- **리포**: app1-ai-backend
- **베이스**: `release/20260518`
- **브랜치**: `feature/multi-section-selected-yaml`

#### 포함 파일
- 신규: `app/yaml/interviews/selected/config.v1.yaml`
- **수정**: `app/types/interview_sections.py`(`SceneType` Literal에 `"selected"` 추가, `SELECTED_SCENE_TYPE` 상수 추가, `ALL_SCENE_TYPES` 확장)

#### 내용
- `fixed_opening: [initial, greeting]` / `fixed_closing: [closing]`은 기존 YAML과 같은 형식
- `options[]`에 Phase 1에서 상정하는 표준 섹션(service1 `QUESTION_ITEMS_MAP` 기준 10~15건)을 빠짐없이 나열
- `competency_list`, `interviewer`, `evaluation`도 기존 YAML과 같은 파라미터

#### 영향 범위와 회귀 방지책
- **영향 범위**: `interview_sections.py`의 타입/상수를 **확장**한다(기존 값은 불변). `interview_scene=selected`를 발행하는 경로는 본 PR 시점에 없으므로 동작 영향은 없다
- **회귀 방지**: pytest 전체 실행으로 기존 scene(trial / gakuchika / custom)이 그대로 통과하는지 확인

#### 테스트
- pytest: 기존 YAML 로드(trial / gakuchika / custom.company2)에 에러가 없을 것
- pytest: 새 YAML이 `load_config_yaml_from_kwdargs_and_file_and_template`로 올바르게 읽힐 것
- pytest: `SceneType` Literal 확장으로 기존 Pydantic validation이 깨지지 않을 것

---

### PR-2: SectionTransitionManager에 requested_sections 필터 기능 추가 🟡

- **리포**: app1-ai-backend
- **베이스**: `release/20260518`
- **브랜치**: `feature/multi-section-transition-filter`

#### 포함 파일
- 수정: `app/services/section_transition_manager.py`
- 신규: `app/services/__tests__/test_section_transition_manager.py`(기존 파일이 있으면 추가 기재)

#### 내용
```python
class SectionTransitionManager:
    def __init__(
        self,
        config_yaml: ConfigDict,
        requested_sections: Optional[List[str]] = None,  # 추가
    ):
        all_options = config_yaml["sections"]["options"]
        if requested_sections:
            name_to_opt = {o["name"]: o for o in all_options}
            self.section_options = [
                name_to_opt[name] for name in requested_sections
                if name in name_to_opt
            ]
        else:
            self.section_options = all_options
        # 이하 기존 로직
```

#### 영향 범위와 회귀 방지책
- **영향 범위**: `SectionTransitionManager.__init__`의 시그니처를 **확장**(옵셔널 인수 추가). 기본값 `None`이면 기존 동작과 완전히 일치하지만, 기존 파일 변경에 해당하므로 릴리스 관리 대상
- **회귀 방지**:
  - pytest 전체 실행으로 기존 테스트(trial / gakuchika / custom 경유 동작)가 그대로 통과하는지 확인
  - 호출하는 쪽(DialogueManager)은 본 PR에서 건드리지 않는다(None 전달 유지)
  - 신규 테스트 8케이스로 「`None`일 때의 기존 동작」을 명시적으로 담보

#### 테스트
- 기존 trial/custom YAML에서 None 지정 → 전체 섹션
- 기존 trial YAML에서 `["gakuchika"]` 지정 → 1건으로 필터
- 존재하지 않는 이름 `["xxx"]` 지정 → 빈 배열(스킵)
- 순서 유지 테스트: `["strength", "gakuchika"]` 지정 시 역순으로 정렬됨

---

### PR-3: sections 쿼리 파서 parseSectionsQuery 추가 🟢

- **리포**: app1-frontend
- **베이스**: `main`
- **브랜치**: `feature/multi-section-query-parser`

#### 포함 파일
- 신규: `src/libs/sections-query.ts`
- 신규: `src/libs/__tests__/sections-query.test.ts`

#### 내용
```typescript
// src/libs/sections-query.ts
export function parseSectionsQuery(value: string | null): string[] {
  if (!value) return [];
  return value
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}
```

#### 영향이 없는 근거
- 신규 파일만 있다. 기존의 어디에서도 import되지 않는다(후속 PR에서 처음 참조)
- `parseInterviewUrl`은 일절 건드리지 않는다

#### 테스트
- 빈 문자열 / null / undefined에 해당 → `[]`
- `"a,b,c"` → `["a","b","c"]`
- `"a, b , c"` → `["a","b","c"]`(trim)
- `"a,,b"` → `["a","b"]`(빈 요소 제거)
- `"a"` → `["a"]`

---

### PR-4: multi-section용 Jotai atom 추가 🟡

- **리포**: app1-frontend
- **베이스**: `release/20260518`
- **브랜치**: `feature/multi-section-atoms`

#### 포함 파일
- 수정: `src/components/contents/interview-screen/atoms/interview-screen-atoms.ts`
- 신규: `src/components/contents/interview-screen/atoms/__tests__/multi-section-atoms.test.ts`

#### 내용
```typescript
// 기존 파일 끝에 추가
export const requestedSectionsAtom = atomWithReset<string[]>([]);
export const completedSectionsAtom = atomWithReset<string[]>([]);
export const sectionProgressAtom = atom<{ current: number; total: number }>(
  (get) => ({
    current: get(completedSectionsAtom).length,
    total: get(requestedSectionsAtom).length,
  })
);
```

#### 영향 범위와 회귀 방지책
- **영향 범위**: `interview-screen-atoms.ts` 끝에 **export 추가**(기존 atom들은 무수정). 본 PR 시점에는 아무도 구독하지 않으므로 동작 영향은 없다
- **회귀 방지**:
  - 기존 atom(`currentSectionScreenAtom` 등)에 `git diff`상 변경이 없는지 리뷰에서 확인
  - `npm run test -- --run`으로 기존 테스트 전체에 영향이 없는지 확인

#### 테스트
- 초깃값이 `[]`, `[]`, `{current:0,total:0}`일 것
- requested에 값을 넣으면 total이 갱신된다
- completed에 값을 넣으면 current가 갱신된다
- reset하면 초깃값으로 돌아간다

---

### PR-5: DialogueManager와 interview_response에서 sections를 실제 처리에 연결 🟡

- **리포**: app1-ai-backend
- **베이스**: `release/20260518`
- **브랜치**: `feature/multi-section-dialogue-wiring`
- **의존**: PR-1, PR-2(main에 머지 완료이고, release/20260518에도 main 머지 후 backmerge되어 있을 것)

#### 포함 파일
- 수정: `app/services/dialogue_manager.py`
- 수정: `app/api/v1/interview_response.py`

#### 내용

```python
# dialogue_manager.py
class DialogueManager:
    def __init__(
        self,
        ...,
        requested_sections: Optional[List[str]] = None,  # 추가
    ):
        ...
        self.section_transition_manager = SectionTransitionManager(
            config_yaml=self.config_yaml,
            requested_sections=requested_sections,
        )
```

```python
# interview_response.py
def index(request, ...):
    # selected scene일 때만 sections를 유효화(부정한 조합 가드)
    requested_sections: Optional[List[str]] = None
    if request.sceneType == "selected":
        requested_sections = _validate_sections(
            request.sections,
            allowed=_load_selected_options(),
        )
        if not requested_sections:
            raise HTTPException(400, "sections is required for selected scene")
    elif request.sections:
        logger.warning(
            "sections ignored for non-selected scene: scene=%s",
            request.sceneType,
        )

    dialogue_manager = DialogueManager(
        ...,
        requested_sections=requested_sections,
    )
```

#### 영향 있음
- 기존 scene에서도 `request.sections`를 **읽으러 가게** 된다(단, scene≠selected면 무시)
- 기존 client는 `sections`를 빈 배열로 보내고 있어 실해는 전혀 없지만, release/20260518에서 동작을 확인해야 한다

#### TODO를 남기지 않는 이유
- 이 PR 시점에 `selected` scene의 YAML(PR-1)이 이미 있고 + 필터 기능(PR-2)도 동작한다
- 밸리데이션·무시 가드까지 완결시킨다
- 프런트 쪽에서 아직 `selected` URL에 접근할 수 없어도, cURL로 백엔드만으로 동작 확인이 가능하다

#### 테스트
- pytest: scene=selected + sections=["gakuchika"] → 해당 YAML에서 gakuchika만 실행
- pytest: scene=trial + sections=["xxx"] → 경고 로그 + 기존 동작 유지
- pytest: scene=selected + sections=[] → 400

---

### PR-6: SessionManager에서 sections를 DB에 영속화 🟡

- **리포**: app1-ai-backend
- **베이스**: `release/20260518`
- **브랜치**: `feature/multi-section-session-persistence`
- **의존**: 없음(PR-5와 병렬 가능)

#### 포함 파일
- 수정: `app/services/session_manager.py`

#### 내용
- 이미 `save_session(..., sections, ...)`의 인수로 받고 있지만 DB에 저장되지 않으므로, `InterviewSession.sections` 컬럼에 대입하는 처리를 구현
- `load_session`에서 복원하는 경로도 정비한다

#### 영향 있음
- DB 쓰기 컬럼이 1개 늘어난다(기존 컬럼은 `nullable=True, default=[]`로 호환성 있음)

#### 테스트
- pytest: sections=["a","b"]로 저장 → 같은 sessionId로 조회해 sections=["a","b"] 복원
- pytest: 기존 세션(sections=null)을 읽으면 sections=[]가 반환되는 하위 호환

---

### PR-7: middleware에 sections 쿼리의 Cookie 저장 추가 🟡

- **리포**: app1-frontend
- **베이스**: `release/20260518`
- **브랜치**: `feature/multi-section-middleware`
- **의존**: 없음(PR-8이 소비하지만 본 PR 단독으로 완결)

#### 포함 파일
- 수정: `src/middleware.ts`
- 수정: `src/middleware/__tests__/save-query.test.ts`(기존 파일이 있으면)

#### 내용
```typescript
saveQueryParams([
  'interview_scene',
  'interview_url',
  'sections',          // 추가
  'company_code',
  'job_code',
  { name: 'callbackUrl', maxAge: 60 * 30, validate: isValidCallbackUrl },
]),
```

#### 영향 있음
- 모든 요청에서 `?sections=`의 Cookie 저장이 동작한다
- 단, 다른 경로(focused/trial/custom)는 Cookie 값을 읽지 않으므로 실해 없음

#### TODO를 남기지 않는 이유
- middleware의 동작으로서 「쿼리가 있으면 Cookie에 저장한다」만으로 완결
- 「저장한 Cookie를 아무도 읽지 않는」 기간이 잠시 생기지만, PR-8과 PR-7을 **동일 릴리스에 반드시 둘 다 포함**함으로써 운용상의 불일치는 발생하지 않는다

#### 테스트
- middleware test: `?sections=a,b`가 Cookie에 저장된다
- 기존 테스트에 회귀 없음

---

### PR-8: /interview/selected/[sessionId] 엔트리 page 추가 🟡 + 🟣

- **리포**: app1-frontend
- **베이스**: `feature/multi-section-middleware`(PR-7의 브랜치. PR-7 머지 후 release/20260518로 전환)
- **브랜치**: `feature/multi-section-entry-page`
- **의존**: PR-3, PR-4, PR-7

#### 포함 파일
- 신규: `src/app/interview/selected/[sessionId]/page.tsx`
- 수정: `src/hooks/use-interview-config.ts`(sections 배열을 반환하는 경로 추가)

#### 내용
- `searchParams.sections` 또는 Cookie에서 sections를 조회
- `parseSectionsQuery`로 파싱
- `useInterviewConfig`를 거쳐 화이트리스트 대조(부정한 섹션 이름은 제외)
- 기존 `interview-screen` v2 계열에 sections / sceneType="selected"를 전달
- `interview_scene !== "selected"`이면 에러 표시로 리다이렉트

#### 영향 있음
- 새 URL `/interview/selected/[sessionId]`가 공개된다
- focused/trial/custom 계열의 page는 일절 건드리지 않는다

#### 테스트
- Vitest: page에서 쿼리/Cookie의 섹션이 `sections` 프로퍼티에 올바르게 전파된다
- Vitest: 화이트리스트에 없는 섹션 이름이 제거된다

---

### PR-9: VH 오케스트레이터와 dialogue 전송 hook을 multi-section 대응 🟡 + 🟣

- **리포**: app1-frontend
- **베이스**: `feature/multi-section-entry-page`(PR-8의 브랜치. PR-8 머지 후 release/20260518로 전환)
- **브랜치**: `feature/multi-section-dialogue-flow`
- **의존**: PR-5, PR-8

#### 포함 파일
- 수정: `src/components/features/v2/engine1-viewer/components/vh-orchestrator.tsx`
- 수정: `src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts`
- 수정: `src/components/features/v2/engine1-viewer/hooks/use-get-dialogue-request.hook.ts`

#### 내용
- selected 계열이면 `parseSectionsQuery(Cookie.get('sections'))`로 sections를 조회해 API에 전송
- `vh-orchestrator`에서 `is_finished + post_section` 조합으로 「섹션 완료→다음 섹션」과 「면접 전체 종료」를 구별
- `currentSectionScreenAtom`에 더해 `completedSectionsAtom`을 갱신

#### 영향 있음
- focused/trial 계열의 로직은 건드리지 않는다(selected 계열만의 분기로 구현)
- 기존 경로에 테스트망을 쳐서 회귀 방지

#### 테스트
- Vitest: scene=selected에서 dialogue request에 sections 배열이 포함된다
- Vitest: post_section 전환에서 completedSectionsAtom이 갱신된다
- Vitest: 마지막 섹션이 아닌데 is_finished=true가 와도 VH가 계속 진행한다

---

### PR-10: 진행 인디케이터와 종료 화면의 multi-section 대응 🟡 + 🟣

- **리포**: app1-frontend
- **베이스**: `feature/multi-section-dialogue-flow`(PR-9의 브랜치. PR-9 머지 후 release/20260518로 전환)
- **브랜치**: `feature/multi-section-progress-ui`
- **의존**: PR-9

#### 포함 파일
- 수정: `src/components/contents/interview-screen/components/agenda-manager.tsx`
- 수정: `src/components/contents/thank-you/...`
- 신규: 진행 인디케이터의 Storybook

#### 내용
- agenda-manager에 `sectionProgressAtom`을 구독하는 `n/m` 인디케이터 추가
- thank-you에 「실시한 섹션 목록」 표시
- selected 계열일 때만 표시(focused/trial에서는 비표시)

#### 영향 있음
- UI 변경(기존 사용자에게는 보이지 않지만 Storybook에 영향 있음)

#### 테스트
- Vitest + Storybook: 진행 상황 0/3, 1/3, 2/3, 3/3 표시
- chromatic으로 시각 회귀

---

## 4. 의존 관계 다이어그램

```
[Phase 0: main 직행]
PR-3                       (frontend parser, 순수한 신규 파일)
        ↓ (main 머지 후 release/20260518에 backmerge)

[Phase 1: release/20260518]
PR-1 ─┐                    (backend YAML + SceneType 확장, 독립)
PR-2 ─┤                    (backend filter, 독립)
PR-4 ─┘                    (frontend atoms, 독립)
       ※위 3건은 Phase 1 내에서 병렬 착수 가능. 서로 의존 없음

PR-1+PR-2 ──→ PR-5 ─┐      (backend dialogue 연결)
                    │
                    PR-6  ※병렬 가능  (backend session 영속화)
                    │
                    PR-7  ※병렬 가능  (frontend middleware)
                    ↓
PR-3+PR-4+PR-7 ──→ PR-8    (frontend 엔트리 page, PR-7을 base)
                    ↓
       PR-5+PR-8 ──→ PR-9   (frontend dialogue 연결, PR-8을 base)
                    ↓
              PR-9 ──→ PR-10 (frontend UI, PR-9를 base)
```

### 병렬성 정리

| 병렬 그룹 | 내역 | 병렬 수 |
|-------------|------|-------|
| **Phase 0** | PR-3 | 1건(순수 신규 추가) |
| **Phase 1 선행(독립)** | PR-1, PR-2, PR-4 | 최대 3병렬 |
| **Phase 1 중반** | PR-5, PR-6, PR-7 | 최대 3병렬 |
| **Phase 1 후반** | PR-8 → PR-9 → PR-10 | 직렬(stacked PR로 선행 착수는 가능) |

### Stacked PR 운용

PR-8/9/10은 각각 **의존 대상 PR 브랜치를 base로 하여 선행 생성**할 수 있다.

```bash
# 예: PR-8을 PR-7 머지 전에 시작하는 경우
git fetch origin
git checkout -b feature/multi-section-entry-page origin/feature/multi-section-middleware
# 개발...
gh pr create --base feature/multi-section-middleware --title "feat: ..."

# PR-7이 release/20260518에 머지되면 base를 전환
gh api repos/company1/app1-frontend/pulls/<PR8번호> -X PATCH -f base=release/20260518
```

이렇게 하면 리뷰어는 작은 차분만 보면 되고, Phase 1 전반의 3건이 리뷰 중이어도 Phase 1 후반을 병행해 구현할 수 있다.

---

## 5. 일정(5/18 릴리스 역산)

오늘: **2026-04-28(월)**, 릴리스: **2026-05-18(월)**, **3주**

| 주 | 기간 | 할 일 |
|----|------|---------|
| **Week 1** | 4/28(월) ~ 5/4(월) | Phase 0 PR-3을 main에 머지 → release에 backmerge. Phase 1 선행 3건(PR-1, PR-2, PR-4)을 release/20260518에 생성·리뷰·머지 |
| **Week 2** | 5/5(화) ~ 5/11(월) | Phase 1 중반(PR-5, PR-6, PR-7) 생성·release/20260518 머지. 병행해서 PR-8을 stacked로 착수 |
| **Week 3** | 5/12(화) ~ 5/18(월) | Phase 1 후반(PR-8, PR-9, PR-10) 머지. dev 환경 결합 동작 확인, QA, 릴리스 |

### PR별 공수 기준

| PR | 예상 공수(구현+리뷰 대응) |
|----|-------------------------------|
| PR-1 | 0.5인일 |
| PR-2 | 1.5인일 |
| PR-3 | 0.5인일 |
| PR-4 | 0.5인일 |
| PR-5 | 2인일 |
| PR-6 | 1인일 |
| PR-7 | 0.5인일 |
| PR-8 | 2인일 |
| PR-9 | 2인일 |
| PR-10 | 2인일 |
| **합계** | **12.5인일** |

병렬화에 따라 **실제 달력 기간 12~15영업일**(≒3주)에 완수 가능.

---

## 6. 브랜치·PR 운용 규칙

### 브랜치 명명

- Phase 0: `feature/multi-section-<area>` (예: `feature/multi-section-query-parser`)
- Phase 1: 위와 동일 + 추가 브랜치도 같은 명명 규칙
- 베이스 브랜치가 release/20260518인지 main인지는 PR상에서 판별(브랜치명에 넣지 않는다)

### 커밋 메시지

각 PR의 첫 커밋은 `feat:` 접두사에 일본어 제목. 상세 내용은 본 문서의 「내용」을 따른다.

### PR Description 템플릿

각 PR에는 다음을 반드시 기재:
- 본 문서(릴리스 계획) 참조
- 이 PR이 몇 번째인지(예: `Phase 1 / PR-8`)
- 의존 PR 목록
- 영향 범위(어느 scene/page/middleware에 작용하는지)
- 리뷰 관점(특히 「건드리지 않기로 약속한 기존 코드」의 확인 방법)

### 머지 조건

- main 대상: 1 reviewer approve + CI green
- release/20260518 대상: 1 reviewer approve + CI green + main의 최신 backmerge 완료

### main → release/20260518 backmerge

Phase 0의 각 PR이 main에 머지되면 즉시 main → release/20260518로 backmerge한다(`backmerge` 스킬 이용). 이렇게 하면 Phase 1의 각 PR이 항상 최신 main + 자기 변경을 가진 상태로 개발할 수 있다.

---

## 7. 「TODO 주석을 남기지 않기」 위한 규칙

어중간한 배선·미사용 코드를 피하기 위한 구체 규칙:

| 상황 | 대응 |
|------|------|
| **PR-2: requested_sections 인수 추가** | 기본값 None으로 기존 동작이 완결. 테스트로 두 동작을 담보 |
| **PR-3: parseSectionsQuery 추가** | 단위 테스트로 함수의 정확성만 담보. 아무도 호출하지 않는 것을 허용(다음 PR에서 소비) |
| **PR-4: atom 추가** | 단위 테스트로 초깃값·갱신을 담보. 아무도 구독하지 않는 것을 허용 |
| **PR-7: middleware 추가** | Cookie에 저장하는 동작만으로 완결. 읽기는 PR-8에서 생기지만 동일 릴리스에 함께 들어가므로 운용상의 구멍 없음 |
| **PR-5: scene=selected 가드** | 「selected scene일 때만 sections를 해석」으로 자기 완결. 프런트가 selected를 호출하지 않아도 cURL로 동작 확인 가능 |

**금지 사항**:
- 「다음 PR에서 사용할 예정」 같은 TODO 주석
- 「여기는 나중에 연결한다」 같은 미배선 플래그
- 피처 플래그식 분기(필요하면 이름 있는 상수로 영구화)

---

## 8. 리스크와 유의점

| 리스크 | 대응 |
|--------|------|
| Phase 0의 4PR이 모두 5/4까지 main에 머지되지 못함 | Phase 0이 늦어지면 Phase 1 전체가 밀린다. 각 PR의 구현+리뷰 대응을 1일에 돌린다는 전제로 움직인다(PR-2만 1.5일 예상) |
| backmerge 누락으로 release/20260518이 낡아짐 | Phase 0의 각 PR 머지 직후 반드시 backmerge하는 것을 루틴화 |
| Stacked PR의 base 전환 누락 | Week 3에 「모든 PR의 base가 release/20260518인지」 확인하는 체크포인트를 둔다 |
| Phase 1 후반의 직렬 의존(PR-8→9→10) | Stacked PR로 선행 착수하고 리뷰를 병행해 돌린다 |
| LLM의 섹션 간 일관성이 예상대로 나오지 않음 | dev 환경에서 Week 2 말까지 최소 1회의 전 구간 동작 확인을 필수화. 문제가 있으면 PR-9의 스코프에 `memory_history` 수정을 추가 |
| YAML의 `options[]`에 필요한 섹션이 부족 | Week 1 중에 service1 쪽 섹션 목록을 확정하고 PR-1에서 빠짐없이 나열 |

---

## 9. 릴리스 완료의 정의

다음을 모두 충족한 시점에 **2026-05-18 릴리스 가능**하다고 판단한다:

- [ ] PR-1 ~ PR-10이 모두 release/20260518에 머지 완료
- [ ] release/20260518에서 `npm run format / type-check / lint / test --run` 전부 통과
- [ ] release/20260518에서 pytest 전부 통과(app1-ai-backend)
- [ ] dev 환경에서 `/interview/selected/<id>?sections=gakuchika,strength,self_pr`의 전 구간 동작 확인
- [ ] dev 환경에서 focused/trial/custom 기존 면접의 회귀 없음 확인
- [ ] QA 시트(`/qa-review` 출력)의 전 항목 체크 완료

---

## 10. 다음에 할 일

1. **본 릴리스 계획의 리뷰·합의**
2. Phase 0의 4PR 착수(병렬로 4명 or 순차로 1명)
3. Phase 1 시작 전에 backmerge를 실행하는 운용 플로 준비
