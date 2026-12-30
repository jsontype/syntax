# public 씬의 스마트폰 면접에서 아바타를 표시하는 구현 계획

작성일: 2026-10-23
최종 갱신: 2026-10-23
상태: 구현 완료

**Goal:** 스마트폰 v1·v2 mobile·presentation의 3개 화면에서 면접관 ID가 '6'일 때 음성 전용 모드로 만드는 판정을 없애고 항상 아바타를 표시한다.

**Architecture:** 판정 함수 `isSoundOnlyInterviewer`와 상수 `SOUND_ONLY_INTERVIEWER_ID`를 삭제하고, 호출하는 3개 화면의 표시 방식을 `'animation'`으로 고정한다. AP 화면의 `AP_IS_SOUND_ONLY`와 Redis의 `isSoundOnly` 플래그는 건드리지 않는다.

**Tech Stack:** Next.js 14(App Router)/ TypeScript / Vitest / pnpm 11

설계: [20261023-public-mobile-avatar-design.md](20261023-public-mobile-avatar-design.md)

---

## 전제

- worktree: `~/vh/app1-frontend-worktrees/public-mobile-avatar`(브랜치 `fix/public-mobile-avatar`, `release/20261027`에서 생성)
- Node: 22.23.4(`package.json`의 engines가 `>=22.23.4 <23`, `pnpm-workspace.yaml`의 `engineStrict: true`). pnpm 명령 앞에 `export PATH="$HOME/.asdf/installs/nodejs/22.23.4/bin:$PATH"`를 둔다
- 의존성 설치: `pnpm install`(새 worktree이므로 처음에 1회)
- 수정 커밋: `1227120d6`

## Task 1: 스마트폰 v1 화면

**Files:** Modify `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:62,262-271`

- [x] import를 삭제한다

```tsx
import { isSoundOnlyInterviewer } from '@/libs/interview-sound-only';
```

- [x] 표시 방식의 effect를 다음으로 교체한다

```tsx
  // 면접관이 정해지면 VRM으로 표시한다(면접관 ID와 관계없음)
  const [ViewType, setViewType] = useState<string | undefined>(undefined);
  useEffect(() => {
    if (selectedInterviewerId === '0') return;
    setViewType('animation');
  }, [selectedInterviewerId]);
```

## Task 2: presentation 화면

**Files:** Modify `src/components/contents/presentation-screen/presentation-screen.tsx:49,215-224`

- [x] Task 1과 마찬가지로 import를 삭제하고, 표시 방식의 effect를 Task 1의 코드로 교체한다

## Task 3: v2 mobile 화면

**Files:** Modify `src/components/contents/interview-screen/v2/mobile/interview-screen-mobile.tsx:11,44-46,81`

- [x] import를 삭제한다
- [x] 표시 방식의 산출을 다음으로 교체한다

```tsx
  // 면접관 ID와 관계없이 VRM으로 표시한다
  const viewType = 'animation';
```

- [x] `vhRenderingConfig`의 `isSoundOnly`를 `isSoundOnly: false`로 한다. `VhRenderingConfig`의 타입은 AP 화면도 사용하므로 바꾸지 않는다

## Task 4: 판정 함수·상수·테스트 삭제

**Files:**
- Modify `src/libs/interview-sound-only.ts:1-6,20-21`
- Modify `src/types/interviewers.ts:318-323`
- Modify `src/libs/interview-sound-only.test.ts:3,27-33`

- [x] `interview-sound-only.ts`의 `SOUND_ONLY_INTERVIEWER_ID` import와 `isSoundOnlyInterviewer`를 삭제하고, 첫머리 주석을 다음과 같이 한다

```ts
/**
 * 음성 전용 모드(VRM을 불러오지 않고 정지 이미지로 진행)의 판정.
 * 화면마다 규칙이 다르므로 2개의 규칙을 여기에 나란히 둔다.
 */
```

- [x] `interviewers.ts`의 `SOUND_ONLY_INTERVIEWER_ID`와 그 JSDoc을 삭제한다
- [x] `interview-sound-only.test.ts`의 import에서 `isSoundOnlyInterviewer`를 제외하고, `describe('isSoundOnlyInterviewer', ...)`를 삭제한다

## Task 5: 확인

- [x] 참조가 남아 있지 않을 것

```bash
git grep -nE 'isSoundOnlyInterviewer|SOUND_ONLY_INTERVIEWER_ID' -- src
# 기대: 출력 없음
```

- [x] 품질 게이트

```bash
pnpm format
pnpm type-check
pnpm lint
pnpm test src/libs/interview-sound-only.test.ts src/types/interviewers.test.ts
# 기대: 모두 성공
```

- [x] `git diff --stat`에서 변경이 6개 파일뿐일 것

## 실행 결과(2026-10-23)

- `pnpm format`: 차이 변화 없음(6개 파일, +9 / -40)
- `pnpm type-check`: 성공
- `pnpm lint`: 성공
- `pnpm test --run src/libs/interview-sound-only.test.ts src/types/interviewers.test.ts`: 2개 파일 13건 성공
- `pnpm test --run --exclude '**/*.db.test.ts'`: 293개 파일 4293건 성공(16건 건너뜀)

## 트러블슈팅

### 실제 DB 테스트가 로컬에서 실패한다

**증상**: `pnpm test --run`에서 `src/services/__tests__/user-entry-movie-answer-storage.db.test.ts`의 20건이 「The column show_free_text_flag does not exist in the current database.」로 실패한다
**원인**: worktree의 `.env`(`~/vh/app1-frontend/.env`를 가리키는 심볼릭 링크)의 `DATABASE_URL`이 가리키는 로컬 DB에 마이그레이션이 적용되어 있지 않다. 이 테스트는 `DATABASE_URL`이 있을 때만 동작하며 CI에서는 실행되지 않는다. vitest가 `.env`를 읽으므로 `env -u DATABASE_URL`로는 막히지 않는다
**해결책**: `--exclude '**/*.db.test.ts'`를 붙여 실행한다. 이번 변경과는 관계없다
