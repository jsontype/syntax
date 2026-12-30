# 테스트 설계 가이드라인

vitest로 작성하는 유닛 테스트의 방침. 대상은 libs / utils / services의 함수, hooks, middleware, provider, 컴포넌트. E2E(Playwright, `src/e2e/`)는 다루지 않는다.

app1(web)과 app1-frontend는 동일한 구성 가이드라인을 가진다. 제목에 **【리포지토리 고유】** 라고 붙인 절만 리포지토리마다 다르고, 그 외 본문은 두 리포지토리에서 동일함.

## 목차

1. 무엇을 테스트할 것인가 / 안 할래
2. 실행 환경과 테스트 저장소【리포지토리 고유】
3. 시험 작성 방법
4. 쓰지 않는 테스트
5. 코드를 복사했을 때의 테스트
6. 언제 어떤 테스트를 실행할 것인가
7. 실행 명령어와 실례【리포지토리 고유】
8. 체크리스트

---

## 1. 무엇을 테스트할 것인가 / 안 할래

테스트는 '망가지면 떨어지기' 위해 존재한다. 구현이 망가져도 통과하는 테스트와, 구현을 바꾸지 않았는데도 떨어지는 테스트는 모두 유지보수 비용만을 발생시킨다.

| 대상 | 테스트 내용 | 수단 |
|---|---|---|
| libs / utils / services 함수 | 입력과 출력, 분기, 경계값 | 순수 함수의 유닛 테스트(node) |
| hooks | state의 전이와 부작용(어떤 API를 언제 호출하는지, 결과가 state에 어떻게 반영되는지) | `renderHook` (DOM이 필요함) |
| middleware | 통과 / 튕김 / 리다이렉트 판정 | `NextRequest`를 만들어 함수를 직접 호출하기 |
provider | 자식에게 전달할 값과 초기화 시 부작용 | `renderHook` + wrapper |
| 구성 요소(`<*.test.tsx>`) | **대접만**: 조작 시 호출되는 콜백과 인수, 조건에 따라 요소가 나타나거나 나타나지 않는지, 입력이 전송 내용에 어떻게 반영되는지 | `render` + Testing Library |
| 외관(레이아웃·색·문구·className·DOM 구조) | 테스트하지 않기 | Storybook |

### hook 안의 순수 계산은 함수로 분리한다

`renderHook` 는 DOM 환경이 필요하며, node보다 실행이 느리다. hook 안에서 인수로부터 값만 만드는 계산(선택지 생성, 정렬, 검증, payload 조립)은 hook 밖의 함수로 분리하여 node로 테스트한다. `renderHook`으로 검증하는 것은 `useState` / `useEffect` / 데이터 취득이 관련된 **state의 전이와 부작용**만으로 한다.

```typescript
// ❌ 계산만 하고 있다 hook을 renderHook으로 검증하기
const { result } = renderHook(() => useGraduationYearOptions({ dbGraduationYear: 2025 }));
expect(result.current).toEqual(EXPECTED_OPTIONS);

✅ 계산을 함수로 만들고 node로 검증하며, hook은 useMemo로만 호출하도록 한다
expect(buildGraduationYearOptions({ dbGraduationYear: 2025, currentYear: 2026 })).toEqual(EXPECTED_OPTIONS);
```

현재 시각과 같은 암묵적인 입력을 인수로 받는 형태로 하면, `vi.useFakeTimers()` 없이 경계값을 나열할 수 있다.

### 테스트하기 쉬운 설계

테스트가 쓰기 어렵다고 느끼면, 테스트가 아니라 구현 설계를 다시 검토한다.

| 특징 | 이유 |
|---|---|
| 단일 책임 | 하나의 함수 / hook가 하나의 기능만 가지고 있으면 테스트의 초점이 명확해진다 |
| 의존성 주입 API·인증·현재 시간을 외부에서 전달할 수 있으면, 목업이 최소화된다 |
| 상태 공개 | `isLoading` / `isReady` 와 같은 내부 상태가 반환값으로 나타나면 검증할 수 있다 |
| 부작용의 분리 | `useEffect`의 내용이 함수로 분리되어 있으면, 타이밍에 의존하지 않고 검증할 수 있다 |

목업 설정이 길어지는 여러 책임을 1. 책의 테스트로 확인하고 있는 것, 내부 상태를 들여다보기 위해 구현을 export 하는 것, 둘 다 설계를 재검토할 징후.

---

## 2. 실행 환경과 테스트 저장소【리포지토리 고유】

### 실행 환경

`vitest.config.ts` `test.projects`에서 테스트는 **node**와 **happy-dom** 두 개의 프로젝트로 나뉜다. 배분은 파일명으로 결정된다.

| 프로젝트 | 대상 | setup |
|---|---|---|
happy-dom | `HAPPY_DOM_PATTERNS`에 해당하는 파일: `**/*.test.tsx`·`**/use-*.test.ts`·`**/*.hook.test.ts`·`src/hooks/**/*.test.ts`와 같이, 거기에 개별로 나열한 파일들 | `vitest.setup.ts`(`next/navigation`·`next-auth/react` 등의 목업) |
| node | 그 외 | 없음 |

- DOM이 필요한 테스트(`renderHook`, `render`, `document` / `window` / `localStorage`를 다루는 테스트)는 위의 글로브에 해당하는 이름으로 한다. hook 테스트는 `use-<name>.hook.test.ts`, JSX를 포함하는 테스트는 `.test.tsx`로 작성.
- 이름으로 표현할 수 없을 때(libs나 utils 테스트가 `window`를 건드리는 등)만 `HAPPY_DOM_PATTERNS`에 파일을 나열한다. 먼저, DOM에 닿는 부분을 인수로 받아서 node로 처리할 수 없을지 생각한다.
- 나열한 파일을 이동·개명하면 `HAPPY_DOM_PATTERNS`도 고친다. 고치지 않으면 안 돼 node에서 실행되며, `document is not defined` 그리고 꺼진다.
- 파일 맨 앞의 `// @vitest-environment` 로 개별 전환하지 않는다. `vitest.setup.ts`가 읽히지 않아, 분배가 설정에서 읽히지 않게 된다.
-node 테스트에는 `vitest.setup.ts` 목(mock)이 작동하지 않는다. `next/navigation` 등이 필요하다면, 그 파일에서 `vi.mock` 한다.
- `server-only`는 `vitest.config.ts`의 alias로
