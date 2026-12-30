# React 19 + Next.js 15/16 마이그레이션 영향 조사 기록

작성일: 2026-07-12
최종 갱신: 2026-07-14
상태: Phase 1·2 완료(#4884/#4885/#4886/#4907을 release/20260725에 머지 완료). 남은 작업은 Phase 3(선택적 후속)와 실기기 QA, #1617의 DatePicker PR화

## 개요

- 배경: company1/app1#1617 「【지원자】【디자인 조정】날짜 선택으로 변경」에서 component-ui의 DatePicker를 도입했더니 React 18에서는 위치 지정이 깨진다(상세는 `docs/work/20260630-company1-datepicker-react18-incompat.md` = `feature/company1-date-picker` 브랜치에 있음). 근본 해결책 중 하나가 React 19 마이그레이션이므로 그 영향 범위를 실측했다.
- 조사 방법: (1) Next 15 영향 코드 스캔, (2) React 19 파괴적 변경 코드 스캔, (3) 의존 패키지 호환 조사(npm registry / tarball 실측), (4) worktree에서 시험 마이그레이션(React 19.2.7 + Next 15.5.20을 실제 install → codemod → type-check → vitest).
- 기준 커밋: dda766dd6(origin/main 2026-07-12 시점)

## 결론 요약

**마이그레이션의 장벽은 예상보다 낮다.** src 코드는 React 19에서 삭제된 API에 전혀 저촉되지 않고, 작업량이 가장 많은 Next 15 async API화(약 185파일)는 공식 codemod로 거의 자동 변환할 수 있다. 시험 마이그레이션에서는 codemod 적용 후 남은 타입 에러가 97건(그중 86건은 테스트의 params를 `Promise.resolve()`로 감싸는 기계적 작업)이고, **vitest 1693건은 수정 없이 전부 통과**. 판단이 필요한 것은 의존성 4건(next-auth bump / react-spring v10 / react-audio-visualize 교체 / vad-react 삭제)뿐이다.

한편 component-ui 1.21.1(latest)에서도 InternalButton의 forwardRef 누락은 **미수정·upstream 미보고**. peerDeps는 `react ^18 || ^19`를 선언해 React 18 지원을 표방하고 있으므로, 라이브러리 쪽 1행 수정도 병행할 정당성이 있다. **React 19에서는 ref-as-prop에 의해 이 버그가 자연 해소된다**(createButton이 restProps를 `<button>`에 spread하기 때문).

## 실측 결과

### 1. React 19 파괴적 변경(코드 스캔: src 1,725파일 / 테스트 192 / stories 96)

| 항목 | 건수 | 대응 |
|---|---|---|
| 삭제 API(defaultProps/propTypes/string ref/ReactDOM.render/test-utils/react-test-renderer) | **0** | 불필요 |
| 인자 없는 `useRef()`(19 타입에서는 인자 필수) | **0**(528개 호출 모두 인자 있음) | 불필요 |
| 전역 `JSX.Element` 타입 주석 | **78** | codemod `scoped-jsx`로 전자동 |
| `RefObject`/`MutableRefObject` 명시 주석 | 44(약 24파일) | 대부분 그대로 통과. 케이스별 리뷰 필요 |
| `forwardRef` | 실질 3개 컴포넌트 | 19에서도 동작. 선택 |
| `useFormState` / 삭제된 타입(ReactChild 등) | **0** | 불필요 |
| 테스트 기반(vitest+happy-dom+RTL16) | 깨지는 요인 없음 | RTL을 16.1+로 bump만 |
| Storybook | 8.6.18에서 React 19 대응 | framework는 react-vite(preview의 `nextjs.appDirectory` 병용 형태만 확인 필요) |

### 2. Next 14→15 영향(코드 스캔: page 187 / layout 44 / route.ts 74)

| 항목 | 건수 | 대응 |
|---|---|---|
| 동기 params/searchParams(page/layout) | **110**(그중 'use client' 25건은 `React.use()`로 전환, 육안 확인 필요) | codemod `next-async-request-api`로 자동 |
| route.ts 두 번째 인자 `{ params }` | **39** | 위와 같음 |
| `cookies()`/`headers()` 동기 호출 | 약 35 | 위와 같음. 다만 `src/libs/device.server.ts`의 `isMobileOrTabletRsc()`는 동기 헬퍼라서 async화 + 호출부 연쇄 수정이 **수동** |
| next.config.mjs | 2곳 | `experimental.serverComponentsExternalPackages`→최상위 `serverExternalPackages`로 이름 변경, `experimental.instrumentationHook` 삭제(수동) |
| GET route의 비캐시화 | 41건 해당하나 실제 피해는 거의 없음(모두 동적 or Prisma) | 확인만 |
| server fetch의 no-store 기본값화 | **0**(서버는 Prisma 직접 접근, RSC 안에 fetch 없음) | 불필요 |
| middleware(geo/ip 삭제) | **0** | 불필요 |

- 이미 마이그레이션한 선례 있음: movie-seminar 계열 6개 페이지 + smart-header.tsx는 이미 `await params` 적용 완료.

### 3. 시험 마이그레이션 실측(worktree: `app1-frontend/docs/worktrees/agent-ad49135ffe2d4a9f0`, 계측용·폐기 가능)

- 도달: react 19.2.7 / next 15.5.20 / @types 19. 그냥 `npm install`하면 ERESOLVE 실패 → `--legacy-peer-deps`로 성공. 하드 블로커는 `@alexgorbatchev/storybook-addon-jotai@3.0.6`(react-dom ^18 peer).
- 타입 에러 추이: 초기 **57** → `next-async-request-api`(168파일 변환 / 실패 1 = `api/auth/[...nextauth]/route.ts`) → **109**(테스트 쪽 TS2739가 신규 86건) → `types-react-codemod preset-19 --yes`(17파일) → **97**.
- 남은 97건의 내역:
  - TS2739×86: API route 테스트 9개 파일에서 params를 일반 객체로 전달 → `Promise.resolve({...})`로 감싸는 기계적 작업
  - TS2339×7: `[...nextauth]/route.ts`(codemod 실패 파일)의 `cookies()` 동기 호출 → 수동으로 await화(v4 콜백은 Awaitable 허용)
  - TS2322×3: react-spring `animated.div`의 React 19 타입 비호환 → v10으로
  - TS2345×1: codemod가 출력한 `use(searchParams)`의 undefined 가드
- **vitest: 157 files / 1693 tests 전부 통과(fail 0)**. 런타임이 깨지는 징후 없음.
- 미계측: `next build`(env 의존), E2E, 실제 브라우저에서의 Next 15 캐시 동작(client router cache 기본값 변경 등).

### 4. 의존 패키지 호환 매트릭스(대응 필요한 것만)

| 패키지 | 현행 | 필요한 대응 |
|---|---|---|
| next-auth | ^4.24.8 | **4.24.14로 bump만(v5 마이그레이션 불필요)**. 4.24.11에서 react ^19 peer, 4.24.14는 `await cookies()` 대응 완료임을 tarball로 실측 확인 |
| react-spring | ^9.7.5 | **v10.0.4**(React 19 대응은 10 계열뿐). 사용처는 3개 파일의 useTransition+animated뿐이라 breaking에 해당 없음 |
| react-audio-visualize | ^1.2.0 (latest) | **교체/벤더링 필수**. React 18의 internal(`__SECRET_INTERNALS...ReactCurrentOwner`)을 번들에 포함하고 있어 React 19에서는 import 즉시 크래시. 실제 import는 `use-audio-visualizer.hook.tsx`의 LiveAudioVisualizer 1곳 |
| @ricky0123/vad-react | ^0.0.24 | **삭제 권장**(src에 import가 0건. 실제 사용은 vad-web의 동적 import뿐) |
| @alexgorbatchev/storybook-addon-jotai | ^3.0.6 | **10.0.1로**(react ^18\|\|^19). install의 하드 블로커 |
| @testing-library/react | ^16.0.1 | 16.3.x로(16.1.0 이후가 react 19 peer) |
| eslint-config-next | 14.2.5 | 15.5.x로(eslint 8 그대로 OK) |
| 그대로 사용 가능 | — | @tanstack/react-query 5 / jotai 2 / Storybook 8.6.18 일체 / @sentry/nextjs 9 / @next/third-parties / vitest 3 / @vitejs/plugin-react 4 |

Next 16은 @sentry/nextjs 10 계열 등이 추가로 필요하므로 이번 범위 밖(web은 Next 16이지만 단계를 나눈다).

## Next 16 추가 조사(2026-07-13)

"Next 15에서 필요한 작업"에 대해 Next 16의 **추가** 비용을 같은 worktree에서의 실측 + 공식 가이드/npm 실측으로 확인했다.

### 실측(worktree를 next 16.2.10으로 추가 bump)

- 타입 에러: 97 → **99(+2)**. Next 15의 97건은 1건도 변화 없음. 순증 2건은 `device.server.ts`의 `UnsafeUnwrappedCookies/Headers` 타입이 Next 16에서 삭제되었기 때문(= 15에서 필요했던 동기 헬퍼의 async화를 16은 강제할 뿐이다. 새로운 작업 종류는 아니다).
- vitest: 실질 차이 0(1회차의 1 fail은 병렬 부하 시에만 간헐적으로 발생하는 기존 플레이키 테스트 `use-get-interview-limit`. 단독·재실행에서 전부 통과).
- `next@16.2.10` engines: `node >=20.9.0` → Docker builder 20.13.1 / runner NodeSource 20.x / TS 5.7 모두 충족.
- `--webpack` 플래그의 존재를 CLI로 확인(Turbopack이 기본값이 되고 webpack은 옵트아웃 쪽. 삭제나 deprecated 선언은 없음).

### Next 16 고유의 추가 비용(15에서는 불필요했던 것)

| # | 항목 | 공수 | 비고 |
|---|---|---|---|
| 1 | **번들러 판단**: 최소 대응은 dev/build 스크립트에 `--webpack` 부여. 조치하지 않으면 webpack 커스텀이 있는 `next build`는 **즉시 실패**하는 사양 | 극소 | Turbopack 완전 전환은 별도 PR(webpack() 삭제. externals는 `serverExternalPackages`로 일원화가 끝났으므로 실질적으로 `.mjs fullySpecified`와 `ignoreIssue` 검증. VAD/onnxruntime 실기기 확인 필수) |
| 2 | **@sentry/nextjs 9→10**(9 계열 peer는 next ^15까지. 16 대응은 10.20.0+) | 소~중 | 삭제된 API 사용이 0임을 grep으로 실측 완료. withSentryConfig의 현행 옵션은 deprecated 경고와 함께 전부 동작. **Sentry 10은 next ^14도 peer에 포함하므로 Next 14인 채로 먼저 bump 가능** |
| 3 | **ESLint 8→9 + flat config**(eslint-config-next@16의 peer가 `>=9.0.0`) | 중 | eslint-config-next@15를 남겨 두면 뒤로 미룰 수 있음(next 본체에 대한 peer 없음) |
| 4 | `publicRuntimeConfig` 삭제(16에서 완전 삭제) | 극소 | 사용 코드(getConfig)가 0인 죽은 설정임을 grep으로 실측 완료. 3행 삭제 |
| 5 | @next/third-parties는 16 계열로 / @storybook/nextjs는 **의존성에서 삭제**(framework는 react-vite라 import 0, preview의 `parameters.nextjs`는 비활성) | 극소 | storybook-nextjs를 삭제하면 Storybook 8→9 메이저 업그레이드를 피할 수 있음 |
| 6 | middleware→proxy 이름 변경 | **0(16에서는 deprecated지만 동작)** | 향후 버전에서 삭제 예정. 이름을 바꿀 때는 nodejs runtime 고정화의 동작 확인 필요 |
| 7 | next/image 기본값 변경(quality 75 고정·minimumCacheTTL 4h 등)의 QA | 극소 | 코드 변경 없음. quality prop 사용 0 실측 완료 |

패러렐 라우트의 default.js 필수화는 `@navigation/default.tsx`가 이미 있어 충족. next lint / AMP / images.domains / legacyBehavior / revalidateTag / scroll-behavior는 모두 해당 없음(grep 실측).

### 14→15→16 2단계 vs 14→16 직행

**직행 권장**(당초 안의 "PR-2에서 Next 16"을 개정). 이유: (1) 무거운 작업(async API화·React 19 전환·config 이름 변경)은 15든 16이든 같은 내용, (2) 16 고유 비용은 Sentry 10 / ESLint 9 / `--webpack`의 3가지로 모이며 모두 **Next 14인 채로 선행 PR화 가능**, (3) 15의 "동기 접근 경고부 호환"에 의존하면 16에서 일을 두 번 하게 됨, (4) **web이 이미 Next 16**이라 사내 지식이 16 전제이고, 15는 사내 어디에서도 쓰지 않는 중간 상태가 된다.

## 대응 방침(권장)

**2트랙 병행**을 권장.

### Track A: issue #1617의 단기 해소(component-ui 1행 수정)

- company1/company1-component에 issue 등록 + PR: `InternalButton`을 forwardRef화(`var InternalButton = forwardRef((props, ref) => createButton({ ...props, ref }))`에 해당하는 것을 TS 소스로). React 18/19 모두 대응하며 web도 깨지지 않는다.
- 릴리스 후 이 리포지토리에서 component-ui를 bump → `feature/company1-date-picker`의 구현을 그대로 살릴 수 있다.
- 근거: peerDeps가 React 18 지원을 선언한 이상 라이브러리 버그. #1617이 React 19 마이그레이션 완료를 기다릴 필요가 없어진다.

### Track B: React 19 + Next 16 마이그레이션(단계별 PR, 2026-07-13 개정: 15를 거치지 않고 16 직행)

- **PR-0a(React 18 / Next 14 유지·React 19 사전 준비)**: next-auth 4.24.14 / RTL 16.3 / addon-jotai 10.0.1 / vad-react 삭제 / react-audio-visualize 교체(hook 1개를 자체 구현 or 벤더링). 단독 릴리스·단독 QA 가능.
- **PR-0b(Next 14 유지·Next 16 사전 준비)**: @sentry/nextjs 9→10(peer가 next ^14를 포함하므로 선행 가능) / ESLint 9 + flat config(뒤로 미루는 경우 eslint-config-next@15를 남겨 두는 우회로 있음) / @storybook/nextjs를 의존성에서 삭제(react-vite 구성에서는 비활성).
- **PR-1(본체)**: react/react-dom/@types 19 + **next 16** + codemod 2종 + 남은 수작업 99건(테스트 params 86 / nextauth route의 await화 7 / react-spring v10으로 3 / use() 가드 1 / device.server.ts async화 = UnsafeUnwrapped 2건의 본수정) + next.config(`serverExternalPackages` 이름 변경·`instrumentationHook` 삭제·`publicRuntimeConfig` 삭제) + dev/build 스크립트에 `--webpack` + @next/third-parties 16. 약 190파일·대부분 정형적인 diff.
- **PR-2(후속·선택)**: Turbopack 완전 전환(webpack 커스텀 제거·VAD/onnxruntime 실기기 검증), middleware→proxy 이름 변경, Storybook 9/10 계열, forwardRef 3건의 ref-prop화, `<Context.Provider>` 57건 간소화.
- QA 중점: `next build --webpack` 성공 확인, AI 면접 플로 일체(VRM/음성/녹화/VAD), 인증 플로(next-auth), 캐시 동작 변화(client router cache staleTime 0화·next/image minimumCacheTTL 4h화), E2E(company2 AP).

## TODO 관리

### Phase 0: 의사 결정
- [x] Track A(component-ui 수정)를 진행한다(2026-07-13 PR 준비 지시를 받음)
- [x] Track B의 PR 분할 방침(PR-0a/0b/0c로 분할. ESLint 9는 독립 PR화)
- [x] 머지 완료(2026-07-14): 4개 모두 base를 main → **release/20260725**로 바꾸고 #4884 → #4885 → #4886 → #4907 순으로 머지. #4886/#4907의 lock 충돌은 "base 쪽 채택 + `npm install` 재생성"으로 해소(src의 실제 충돌은 0). 머지 후 release 최신 커밋에서 type-check / lint / vitest / `next build --webpack`을 재검증 완료. main에는 릴리스 플로로 전파

### Phase 1: 사전 준비(React 18 / Next 14 유지) — **draft PR 작성 완료(2026-07-13)**
- [x] **Track A = company1-component#598**: InternalButton forwardRef화(button.tsx + 회귀 방지 테스트 2건. 테스트 환경이 React 19이므로 "forwardRef임"을 확인하는 구조 테스트로 회귀를 고정)
- [x] **PR-0a = #4885**(`chore/react19-prep-dependencies`): next-auth 4.24.14 / RTL 16.3 / addon-jotai 10 bump, vad-react 삭제, react-audio-visualize를 `shared/live-audio-visualizer/`에 자체 구현(mirror-audio-visualizer의 형제 구현, SoundViewer는 Storybook 전용으로 판명). 주: addon-jotai v10의 `storybook/preview-api` import를 SB8.6에서 동작시키는 Vite alias를 main.ts에 추가(SB9로 올리면 삭제 가능)
- [x] **PR-0b = #4884**(`chore/next16-prep-sentry10`): @sentry/nextjs 10.65로 전환(deprecated 옵션 2개는 `webpack.treeshake.removeDebugLogging` / `webpack.reactComponentAnnotation`으로 이전), @storybook/nextjs 의존성 삭제 + preview의 `parameters.nextjs` 삭제
- [x] **PR-0c = #4886**(`chore/eslint9-flat-config`): ESLint 9.39 + flat config(eslint-config-next 15.5 / plugin-storybook 0.12 / plugin-tailwindcss 3.18. 1655파일을 검사했고 기존 설정과 print-config가 동일함을 확인 완료). 주: Next 14의 `next build`는 flat config를 감지하지 못해 빌드 시 lint가 건너뛰어진다(CI의 Lint job으로 담보, Next 16 전환으로 해소)
- [ ] QA: dev 배포에서 Sentry 이벤트/소스맵 확인(#4884), Storybook 표시 확인(#4885), component-ui 릴리스 후 React 18 실기기에서 DatePicker 위치 확인(#598 → feature/company1-date-picker)

### Phase 2: 본체 마이그레이션(PR-1, React 19 + Next 16 직행) — **draft PR = #4907(2026-07-14, stacked on #4884/#4885/#4886)**
- [x] react/react-dom/@types 19 + next 16 + eslint-config-next 16 + @next/third-parties 16 + react-spring 10으로 bump(prep 3개의 효과로 npm install이 그대로 성공)
- [x] codemod 2종 일괄 적용(185파일) + 'use client' 20개 페이지의 use() 변환을 전건 육안 확인(로직 이상 없음·표기 아티팩트 19건 수정)
- [x] 남은 타입 에러 해소 97→0(테스트 params 87 / nextauth route 7 / device.server.ts 2 / use() 가드 1. react-spring의 3건은 v10 bump만으로 해소)
- [x] next.config.mjs: `serverExternalPackages` 이름 변경 / `instrumentationHook` 삭제 / `publicRuntimeConfig` 삭제, dev/build에 `--webpack` 부여
- [x] **`next build --webpack`이 exit 0으로 완주**(컴파일→TS→정적 생성까지 전부 성공) / vitest 1740 전부 통과 / lint / format / build-storybook + smoke-test 통과
- [x] 계획에 없던 필수 대응: ①NextAuth 설정을 `libs/auth-options.server.ts`로 추출(Next 16이 route의 예약 export `config`를 정적 분석해 fatal이 되기 때문. 참조하는 65개 파일은 import 교체만) ②eslint-config-next@16의 flat config 네이티브화에 맞춤(FlatCompat 순환 참조→직접 import. react-hooks v6의 Compiler 계열 5개 규칙은 기존 238곳이 저촉되므로 off = 기존과 동일) ③.storybook/main.ts의 alias를 CJS 실체를 직접 가리키도록 변경(#4885의 shim 경유는 rollup이 해석하지 못함. **#4885에 백포트 권장**) ④tsconfig.json의 Next 16 강제 변경
- [x] 머지 완료(2026-07-14, release/20260725). 상세는 Phase 0의 기재를 참조
- [ ] E2E(company2 AP) / dev 배포에서의 실기기 QA(면접 플로·인증·캐시 동작 변화·Sentry 이벤트/소스맵)
- [ ] 릴리스 후: `feature/company1-date-picker`를 rebase해 #1617의 DatePicker 교체를 PR화(React 19에서 위치 지정 버그가 해소된 환경이 된다)

### Phase 3: 후속(별도 PR·선택)
- [ ] Turbopack 완전 전환(webpack 커스텀 제거 + VAD/onnxruntime 실기기 검증)
- [ ] middleware.ts → proxy.ts 이름 변경(nodejs runtime 고정화의 동작 확인 포함)
- [ ] Storybook 9/10 계열 전환 / forwardRef 제거

## 참조

- GitHub Issue: company1/app1#1617
- 선행 조사: `docs/work/20260630-company1-datepicker-react18-incompat.md`(`feature/company1-date-picker` 브랜치에 있음, PR 미작성)
- 시험 마이그레이션 worktree: `app1-frontend/docs/worktrees/agent-ad49135ffe2d4a9f0`(계측용 dirty 상태. 구현 시에는 origin/main에서 새로 딴다)
- next-auth peer 변천: 4.24.9에서 next ^15, 4.24.11에서 react ^19, 4.24.14에서 await cookies() 대응(npm view / tarball 실측)
- component-ui 1.21.1 dist L218 `var InternalButton = (props) => { return createButton(props); };`(forwardRef 없음 = 미수정)

## 배운 점

- component-ui의 DatePicker 버그는 React 19의 ref-as-prop 사양으로 "자연 해소"되는 구조(createButton이 restProps를 button에 spread). 거꾸로 말하면 React 18에서만 드러나므로 upstream의 React 19 환경(web)에서는 재현되지 않는다.
- `next-async-request-api` codemod는 애플리케이션 코드는 고치지만 **테스트 코드의 params 전달은 고치지 않아**, 적용 직후에는 타입 에러가 일시적으로 늘어난다(57→109). 악화가 아니라 작업의 이동이다.
- react-audio-visualize처럼 react를 dependencies에 두지 않고 jsx-runtime을 번들에 포함하는 패키지는 peer 범위를 통과해도 React 19에서 즉사한다. peer 범위뿐 아니라 dist의 internal 접근도 확인한다.
