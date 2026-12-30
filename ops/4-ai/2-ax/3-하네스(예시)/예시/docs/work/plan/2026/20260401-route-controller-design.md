# 라우팅 컨트롤러 설계

**작성일**: 2026-04-01
**최종 갱신**: 2026-05-01

## 배경

### 종래의 고정 플로

```
초기 설정 → [설문] → 면접 → 결과
```

B1(초기 전이 URL) → B2(면접 화면 URL) → B3(면접 결과 URL)의 3개 고정 분기점으로 제어.
각 분기점의 전이 대상은 환경 변수·DB(by-name)·cookie의 우선순위로 결정되었다.

### 앞으로의 요건: 임의의 스테이지 조합

```
Setup → Survey1 → Interview1 → Survey2 → Interview2 → Result
Survey1 → Setup → Interview1 → Interview2 → Survey2 → Result
Setup → Tutorial → Interview → Result
Setup → Movie-Seminar → Setup → Interview → Result
Setup → Interview → Result  (최소 구성)
```

job마다 스테이지의 종류·순서·횟수를 자유롭게 정의할 수 있어야 한다.
이것이 routeUrls 를 신설한 동기.

## 절대 불변의 라우팅 방침(가장 중요)

본 시스템은 다음 4가지 규칙으로 동작합니다.

1. **`job_route_urls` 가 비어 있고 `job_route_pattern_type` 이 NULL인 경우(기존 레거시)는 전혀 바뀌지 않는다**
   - Route Plan 은 생성·저장되지 않으며, 시스템의 신규 라우트 기능은 존재하지 않는 것처럼 동작해 기존 라우트에 대한 영향은 0으로 한다.
2. **Route Plan 의 해석 우선순위**
   - 엔트리 시 DB에서 `routeUrls` 를 취득해 `sessionStorage` 에 저장하고 라우트 제어를 활성화한다.
   - 우선순위는 다음과 같다:
     1. `job_route_urls`(custom: 모집 단위의 개별 설정)— `job_route_pattern_type` 유무와 관계없이 최우선
     2. `job_route_url_masters`(master: 패턴 유형별 공통 설정)— custom 이 비어 있고 `job_route_pattern_type` 이 설정되어 있을 때만 참조
   - `job_route_pattern_type` 에 값이 있지만 master 도 custom 도 비어 있으면 **설정 미비** 로 간주하고, `/not-found` 로 전이해 설정 누락을 드러낸다(기존 전이로 폴백하지 않는다).
3. **특정 화면(출구)에서 `tryControllerNext()` 를 실행해 다음 Route Plan 을 취득한다**
   - 화면이 Route Plan에서 호출되었는지와 관계없이 출구에서는 `tryControllerNext()` 를 호출한다. Route Plan이 존재하지 않는 기존 레거시의 경우는 `false` 가 되어 무시되므로 기존에 영향을 주지 않는다.
4. **Route Plan 패턴인 경우, 도중에 의도치 않게 기존 전이로 폴백하는 일은 절대 없다**
   - Route Plan이 존재하는 한 출구(`tryControllerNext`)에서는 무조건 Route Plan 이 우선되며, 처음에 기존과 신규로 갈라진 이후에는 양쪽 로직이 의도치 않게 섞이는 일이 없다.

---

## 설계 원칙

### 1. routeUrls 는 「다음에 전이해야 할 URL(Page 기반)」의 배열

routeUrls 의 각 요소는 **「현재 페이지 처리가 완료된 직후에 향해야 할 다음 목적지」** 를 가리킵니다.

```
routeUrls: [
  { order: 1, url: "/interview-setup/enter-name" },                      ← Setup 시작
  { order: 2, url: "/interview-setup/browser-check" },                   ← 브라우저 판정
  { order: 3, url: "/movie-seminar/{seminar_access_uid}/1" },            ← 동영상 세미나(플레이스홀더 포함)
  { order: 4, url: "/interview-setup/camera-check" },                    ← 디바이스 체크군의 입구
  { order: 5, url: "/interview/custom/company1" },                       ← 면접 시작
]
```

특정 화면(`enter-name`, `browser-check`, `select-interviewer`, 동영상 목록의 「동영상 시청 종료」 버튼 등)은 처리 완료 시에 `tryControllerNext()` 를 호출합니다.
Route Plan이 존재하는 경우, 이 화면들은 컴포넌트 안의 고정 전이를 버리고 Route Plan에 지정된 다음 URL로 무조건 워프합니다.

### 2. controller 는 「routePlan이 있는 경우에만」 전이를 덮어쓴다

- 레거시 job(`job_route_urls` 가 비어 있고 `job_route_pattern_type` 이 NULL)은 Route Plan 이 저장되지 않습니다. 따라서 `tryControllerNext()` 는 `false` 가 되어, 컴포넌트에 하드코딩된 기존 내부 전이(`enter-name` → `config-check` → `camera-check` ...)가 그대로 실행됩니다. 기존 라우트는 전혀 깨지지 않습니다.
- Route Plan 이 있는 job(company1-movie-seminar 등)은 `tryControllerNext()` 가 호출된 순간 무조건 다음 Route Plan 의 URL로 전이합니다. 이로써 유연한 스킵과 순서 변경이 가능해집니다.

### 3. 그룹 스테이지라는 개념

스테이지가 1페이지에 대응한다고는 할 수 없습니다. `/interview-setup/camera-check` 처럼 내부에 `mic-check` → `speaker-check` → `select-interviewer` 로 다단 화면을 가진 「그룹」도 있습니다.

- **그룹의 입구**: routeUrls 에 등록(예: `/interview-setup/camera-check`)
- **그룹 내부의 전이**: 기존의 `pushWithQuery` 기반으로 완결(routePlan 관여 없음)
- **그룹의 출구**: 마지막 화면(예: `select-interviewer`)이 `tryControllerNext()` 를 호출해 Route Plan 으로 복귀

이로써 Route Plan 은 「스테이지의 입구와 출구」만 관리하고, 내부의 세세한 전이는 스테이지의 책임으로 하는 책임 분리가 성립합니다.

### 4. isTrial / isTutorial 은 routeUrls 구성의 차이로 표현

- **isTrial**: 인증 상태의 차이(로그인 완료 or 트라이얼 사용자). controller/entry 가 인증 상태를 보고 trial 용 routeUrls 를 적용한다
- **isTutorial**: 스테이지 구성의 차이. Setup → Tutorial Interview → Interview → Result 라는 routeUrls 가 될 뿐

controller 에 `flowType` 이나 mode 플래그는 불필요. controller 는 순수하게 「routeUrls 를 순서대로 따라갈」 뿐.

### 5. entry 시에 route plan 이 있으면 적용, 없으면 기존 라우트

- DB에 routeUrls 있음(custom or master 해석 성공)→ Route Plan 을 sessionStorage 에 저장하고 `routes[0].url` 로 리다이렉트(Controller 제어 유효)
- DB에 routeUrls 없음(patternType 도 NULL)→ Route Plan 은 저장하지 않고 종래의 entry url 로 리다이렉트(Controller 제어 무효. 레거시 호환의 기존 전이가 동작함)
- patternType 이 있고 custom 도 master 도 비어 있음(또는 seminar 해석 실패 등)→ `/not-found` 로 리다이렉트해 설정 미비를 드러냄

레거시용 Route Plan 의 자동 구축은 하지 않는다. 기존 라우트는 완전히 불가침으로 한다.

## 컨트롤러 페이지 설계

### `/controller/entry/page.tsx`

**역할**: 로그인 후 최초의 동선 제어. route plan 을 구축하고 첫 스테이지로 전이한다.

**입력 파라미터** (query params):

| 파라미터 | 필수 | 용도 |
|-----------|------|------|
| `company_code` | ○ | job 취득 |
| `job_code` | ○ | job 취득 |
| `interview_scene` | - | 인계 |
| `interview_url` | - | 인계 |

**처리 플로** ([use-entry-controller.hook.ts](../../src/components/contents/controller/entry/hooks/use-entry-controller.hook.ts)):

```
1. company_code / job_code 가 미지정 → 기존 fallback URL 로
2. session 의 company/job 과 URL 의 company/job 이 불일치
   → signOut + /sign-in 에 callbackUrl 을 붙여 전이
3. /api/companies/{companyCode}/jobs/{jobCode} 를 호출
4. 응답을 판정:
   a. routeUrls 있음(비어 있지 않은 배열)
      → sortRouteUrls 로 정렬
      → RouteControlState 를 sessionStorage 에 저장
      → routes[0].url 로 리다이렉트
   b. routeControlEnabled=true 인데 routeUrls 가 비어 있음(설정 미비)
      → /not-found 로 리다이렉트
   c. routeControlEnabled=false(레거시)
      → NEXT_PUBLIC_ENTRY_URL(기존 전이)로 리다이렉트
```

### `/controller/next/page.tsx`

**역할**: 현재 스테이지 완료 후, 다음 스테이지로 전이한다.

**입력 파라미터** (query params):

| 파라미터 | 필수 | 용도 |
|-----------|------|------|
| `session_id` | - | `{sessionId}` 플레이스홀더 치환 & context 축적 |
| `company_code` | - | 인계 |
| `job_code` | - | 인계 |

**처리 플로** ([use-next-controller.hook.ts](../../src/components/contents/controller/next/hooks/use-next-controller.hook.ts)):

```
1. RouteControlState 를 sessionStorage 에서 읽기
2. query params 에서 동적 값을 context 에 축적
   예: session_id → context.sessionId (최신 값으로 덮어쓰기)
3. routes[currentIndex + 1] 을 취득(없으면 /not-found)
4. URL 내의 플레이스홀더를 context 로 해석
   예: /feedback-report/{sessionId} → /feedback-report/abc-123
5. 미해결 플레이스홀더가 있으면 error 표시(state 는 갱신하지 않음)
6. currentIndex 를 +1 해서 저장
7. 전이 대상으로 리다이렉트(query params 인계)
```

**각 스테이지에서의 호출 예**:

```typescript
// Setup 스테이지의 마지막(select-interviewer.tsx)
tryControllerNext();  // 내부에서 /controller/next 로 push

// Interview 스테이지 종료(confirm-modal-manager.tsx)
tryControllerNext({ sessionId });

// 동영상 세미나 시청 종료(EndWatchingButton)
tryControllerNext();
```

`useTryControllerNext()` 는 state 가 있으면 무조건 `/controller/next` 에 위임한다.

## URL 플레이스홀더 해석

URL에 포함된 `{key}` 플레이스홀더는 2가지 타이밍에 해석됩니다.

### entry 시 해석(서버 사이드)

**대상**: `{seminar_access_uid}` 등, 엔트리 시점에 job 단위로 정해지는 값

`/api/companies/{companyCode}/jobs/{jobCode}` 의 응답 생성 시에 [route-urls-extension.ts](../../src/libs/route-urls-extension.ts) 에서 해석하고, 해석이 끝난 URL을 `routeUrls` 에 담아 반환합니다.

```
DB: /movie-seminar/{seminar_access_uid}/1
↓ jobId 로 seminar_infos 를 조회해, 공개 중이면 uid 를 취득
↓ 해석 실패(연결 없음 / 공개 기간 밖 / isOpen=false)→ routeUrls: [] 를 반환
↓ 해석 성공
응답: /movie-seminar/<실제 uid>/1
```

### runtime 해석(클라이언트 사이드)

**대상**: `{sessionId}` 등, 플로 실행 중에 정해지는 값

`/controller/next` 에서 query params 를 context 에 축적하고, 다음 URL에 전개할 때 [route-urls-utils.ts](../../src/libs/route-urls-utils.ts) 의 `resolveRouteUrlPlaceholders` 로 해석합니다.

```
state.routes[N].url:  /feedback-report/{sessionId}
context: { sessionId: "abc-123" }
↓
해석 후: /feedback-report/abc-123
```

미해결 플레이스홀더가 남은 경우는 error 상태로 하고 state 는 갱신하지 않습니다.

## 상태 관리

### RouteControlState

```typescript
interface RouteUrlEntry {
  order: number;
  url: string;        // 스테이지의 엔트리 URL(runtime 플레이스홀더를 포함할 수 있음)
}

interface RouteControlState {
  routes: RouteUrlEntry[];   // entry 가 구축한 route plan(entry 시 플레이스홀더는 해석 완료)
  currentIndex: number;      // 현재 스테이지 위치
  context: Record<string, string>;  // 스테이지 간에 주고받는 동적 값(runtime 플레이스홀더 해석용)
}
```

### context 에 의한 스테이지 간 데이터 전달

Interview 가 여러 번 있는 경우의 sessionId 관리:

```
Interview1 완료 → /controller/next?session_id=aaa
  → context: { sessionId: "aaa" }

Interview2 완료 → /controller/next?session_id=bbb
  → context: { sessionId: "bbb" }  (최신 값으로 덮어쓰기)

Result 스테이지 → /feedback-report/{sessionId}
  → /feedback-report/bbb 로 해석
```

같은 key 는 최신 값으로 덮어써진다.

### 저장처: sessionStorage

| 이유 | 상세 |
|------|------|
| middleware 불필요 | controller 는 page 로 구현되므로 middleware 에서 state 를 참조할 필요가 없음 |
| 용량 충분 | routeUrls 의 JSON 이 4KB를 넘어도 문제없음 |
| 탭 격리 | 여러 탭에서 다른 면접을 열어도 간섭하지 않음 |
| 세션 완결 | 면접 플로는 1세션에서 완결. 탭을 닫으면 상태가 사라져도 문제없음 |

## URL → State 동기화(RoutePlanSync)

브라우저 뒤로 가기·URL 직접 입력으로 URL과 `currentIndex` 가 어긋나는 문제를 해결하는 구조.
[RoutePlanSync](../../src/components/shared/route-plan-sync/route-plan-sync.tsx) 를 `app/layout.tsx` 에서 톱 레벨에 마운트하고, `usePathname` 을 watch 해 다음 규칙으로 동기화합니다.

| pathname 과 routes 의 관계 | 동작 |
|---|---|
| 어느 것과도 일치하지 않음(스테이지 내부 전이) | 아무것도 하지 않음 |
| `routes[currentIndex]` 와 일치 | 아무것도 하지 않음 |
| `routes[k]` (k < currentIndex) 와 일치(뒤로 가는 방향) | `currentIndex` 를 k 로 감산 |
| `routes[k]` (k > currentIndex) 와 일치(앞으로 가는 방향) | state 삭제 + `/not-found` 로 replace |

**설계 의도**:
- 브라우저 뒤로 가기로 다시 조작하는 것은 자연스러운 UX이므로 허용
- URL 직접 입력으로 필수 단계(카메라 체크 등)를 건너뛰는 조작은 AI 면접의 품질을 해치므로 에러 처리
- 브라우저 「앞으로」도 결과적으로 에러가 되지만 면접 플로에서는 드묾. 오조작한 사용자는 「처음부터 다시 하는」 것이 자연스러움

state 가 없는 경우(기존 레거시)는 완전히 no-op 이며 영향을 주지 않습니다.

## 동영상 세미나 대응

### routeUrls 에의 편입

DB의 routeUrls 에 `/movie-seminar/{seminar_access_uid}/<movie_id>` 형식으로 등록합니다. `{seminar_access_uid}` 는 entry 시에 [seminars.server.ts](../../src/libs/seminars.server.ts) 의 `getSeminarAccessUidByJob(jobId)` 로 해석됩니다.

- 1 job → 1 seminar 전제(운용 규칙)
- `seminar_access_uid` 는 전역 유일(`@unique` 제약)
- 공개 기간 밖 / `isOpen=false` / 미연결인 경우는 해석 실패 → `routeUrls: []` → `/not-found`

### 「동영상 시청 종료」 버튼

[EndWatchingButton](../../src/components/contents/movie-seminar-list/components/end-watching-button/end-watching-button.tsx) 을 **동영상 목록 페이지** 의 최하단에 배치하고, `tryControllerNext()` 를 호출해 다음 Route Plan 스테이지로 진행합니다.

- 동영상 시청 페이지가 아니라 **목록 페이지** 에 두는 이유: 동영상이 여러 개인 seminar 에서의 UX 정합성
- 레거시 유입에서는 `tryControllerNext()` 가 `false` 를 반환할 뿐 아무 일도 일어나지 않음(운용상 레거시로는 동영상 세미나에 도달하지 않는다는 전제)

## 전이 플로 그림

### Route Plan 적용 예(company1-movie-seminar)

```mermaid
graph TB
    Login[로그인] --> Entry["/controller/entry"]

    Entry -->|"routeUrls 해석<br/>{seminar_access_uid} → 실제 uid"| R0["routes[0] = enter-name"]

    R0 --> EnterName["/interview-setup/enter-name"]
    EnterName -->|Submit + tryControllerNext| Next1["/controller/next"]

    Next1 --> R1["routes[1] = browser-check"]
    R1 --> Browser["/interview-setup/browser-check"]
    Browser -->|"Chrome OK + tryControllerNext"| Next2["/controller/next"]

    Next2 --> R2["routes[2] = movie-seminar/uid/1"]
    R2 --> MovieWatch["/movie-seminar/uid/1<br/>(시청 페이지)"]
    MovieWatch -.->|"동영상 목록으로 돌아가기 (내부)"| MovieList["/movie-seminar/uid<br/>(목록 페이지)"]
    MovieList -->|"동영상 시청 종료 + tryControllerNext"| Next3["/controller/next"]

    Next3 --> R3["routes[3] = camera-check"]
    R3 --> CameraGroup["[디바이스 체크 그룹]<br/>camera → mic → speaker → select-interviewer<br/>(내부 전이, routePlan 관여 없음)"]
    CameraGroup -->|"면접 시작하기 + tryControllerNext"| Next4["/controller/next"]

    Next4 --> R4["routes[4] = interview/custom/company1"]
    R4 --> Interview["/interview/custom/company1<br/>(면접 화면)"]
```

### Legacy job(routeUrls 미설정)

```mermaid
graph TB
    Entry["/controller/entry"] -->|"route plan 저장 안 함"| Setup["/interview-setup/enter-name"]
    Setup -->|"tryControllerNext() -> false"| Next["기존의 내부 전이<br/>config-check → browser-check → camera-check → ..."]
    Next --> Select["/interview-setup/select-interviewer"]
    Select -->|"tryControllerNext() -> false"| Interview["/interview/... (기존의 내부 전이)"]
```

레거시의 경우는 Route Plan 이 존재하지 않으므로 컴포넌트 안의 고정 전이가 그대로 실행되어 기존 동작이 완전히 보장됩니다.

## 구현 파일 맵

레이어 의존 방향은 `types ← libs ← components / hooks ← app` 을 엄수한다.

### 타입 정의(최하위 레이어)

| 파일 | 역할 |
|---|---|
| [src/types/route-control.ts](../../src/types/route-control.ts) | `RouteUrlEntry` / `RouteControlState` 의 타입 정의, sessionStorage 키 상수 `ROUTE_CONTROL_STATE_KEY` 를 보유. controller·hook·sync 모두의 참조원 |

### 순수 유틸리티(클라이언트·서버 겸용)

| 파일 | 역할 |
|---|---|
| [src/libs/route-urls-utils.ts](../../src/libs/route-urls-utils.ts) | `sortRouteUrls`(order 오름차순 정렬)와 `resolveRouteUrlPlaceholders`(`{key}` 를 context 로 치환)의 순수 함수. `server-only` 경계 바깥에 두어 API와 controller 양쪽에서 이용 가능 |

### 서버 사이드(API / DB 액세스)

| 파일 | 역할 |
|---|---|
| [src/libs/route-urls-extension.ts](../../src/libs/route-urls-extension.ts) | `getRouteUrlsExtension`: custom (`job_route_urls`) → master (`job_route_url_masters`) 해석과 entry 시 플레이스홀더(`{seminar_access_uid}`) 해석을 묶음. `'server-only'` 를 import 해 잘못된 클라이언트 사용을 방지 |
| [src/libs/seminars.server.ts](../../src/libs/seminars.server.ts) | `getSeminarAccessUidByJob`: jobId 로 공개 중인 세미나의 `seminar_access_uid` 를 취득. 공개 기간 밖 / `isOpen=false` / 미연결인 경우는 null 을 반환하고 extension 측에서 routeUrls 빈 배열로 폴백 |
| [src/app/api/companies/\[companyCode\]/jobs/\[jobCode\]/route.ts](../../src/app/api/companies/[companyCode]/jobs/[jobCode]/route.ts) | job 취득 API. `getRouteUrlsExtension` 을 호출해 응답에 `routeControlEnabled` / `routeUrls` 를 스프레드해 반환 |

### 컨트롤러 페이지(app / contents / hook 의 3층)

| 파일 | 역할 |
|---|---|
| [src/app/controller/entry/page.tsx](../../src/app/controller/entry/page.tsx) | `/controller/entry` 의 Next.js 페이지. `<EntryController />` 를 렌더링만 하는 얇은 래퍼 |
| [src/components/contents/controller/entry/entry-controller.tsx](../../src/components/contents/controller/entry/entry-controller.tsx) | entry 의 표시 컴포넌트. 훅을 호출해 Loading 표시를 냄 |
| [src/components/contents/controller/entry/hooks/use-entry-controller.hook.ts](../../src/components/contents/controller/entry/hooks/use-entry-controller.hook.ts) | entry 본체 로직. company/job 일치 확인 → job API 호출 → routeUrls 유무에 따라 sessionStorage 저장 / 기존 entry URL / `/not-found` 를 분기 |
| [src/components/contents/controller/entry/hooks/use-entry-controller.hook.test.ts](../../src/components/contents/controller/entry/hooks/use-entry-controller.hook.test.ts) | entry hook 의 Vitest 테스트. 각 분기(routeUrls 있음 / 비어 있음 + patternType / 레거시 / company-job 불일치)를 망라 |
| [src/app/controller/next/page.tsx](../../src/app/controller/next/page.tsx) | `/controller/next` 의 Next.js 페이지. `<NextController />` 를 렌더링 |
| [src/components/contents/controller/next/next-controller.tsx](../../src/components/contents/controller/next/next-controller.tsx) | next 의 표시 컴포넌트. 훅을 호출해 Loading / error 표시를 구분해 냄 |
| [src/components/contents/controller/next/hooks/use-next-controller.hook.ts](../../src/components/contents/controller/next/hooks/use-next-controller.hook.ts) | next 본체 로직. state 읽기 → context 축적 → 다음 URL 해석 → currentIndex 갱신 → 전이 |
| [src/components/contents/controller/next/hooks/use-next-controller.hook.test.ts](../../src/components/contents/controller/next/hooks/use-next-controller.hook.test.ts) | next hook 의 테스트. 플레이스홀더 해석 성공·실패, index 진행, state 부재 시의 `/controller/entry` 리다이렉트를 검증 |

### 「다음으로 진행」 훅

| 파일 | 역할 |
|---|---|
| [src/hooks/use-try-controller-next.hook.ts](../../src/hooks/use-try-controller-next.hook.ts) | 각 스테이지 출구에서 호출하는 `tryControllerNext()`. state가 있으면 `/controller/next`로 push하고 true를 반환하며, 없으면 아무것도 하지 않고 false를 반환한다(레거시 호환) |
| [src/hooks/use-try-controller-next.hook.test.ts](../../src/hooks/use-try-controller-next.hook.test.ts) | 훅 테스트. state 유무에 따른 동작 분기, query params 인계를 검증 |

### URL ↔ state 동기화

| 파일 | 역할 |
|---|---|
| [src/components/shared/route-plan-sync/route-plan-sync.tsx](../../src/components/shared/route-plan-sync/route-plan-sync.tsx) | `usePathname`을 watch해 뒤로 가는 방향은 `currentIndex`를 감소시키고, 앞으로 건너뛰면 state 삭제 + `/not-found` |
| [src/components/shared/route-plan-sync/route-plan-sync.test.tsx](../../src/components/shared/route-plan-sync/route-plan-sync.test.tsx) | RoutePlanSync 테스트. 일치 / 뒤로 가기 / 앞으로 건너뛰기 / state 없음의 4가지 케이스 |
| [src/app/layout.tsx](../../src/app/layout.tsx) | `RoutePlanSync`를 최상위에 마운트해 모든 화면에서 동기화가 동작하게 한다 |

### 각 스테이지에 `tryControllerNext` 삽입

| 파일 | 삽입 위치 |
|---|---|
| [src/components/features/enter-name-form/enter-name-form.tsx](../../src/components/features/enter-name-form/enter-name-form.tsx) | 이름 전송 성공 후 `tryControllerNext()`를 호출하고, Route Plan이 있으면 기존 화면 전환을 덮어쓴다 |
| [src/components/contents/interview-setup/browser-check/browser-check.tsx](../../src/components/contents/interview-setup/browser-check/browser-check.tsx) | 브라우저 체크 OK 후 `tryControllerNext()`를 호출 |
| [src/components/contents/interview-setup/select-interviewer/select-interviewer.tsx](../../src/components/contents/interview-setup/select-interviewer/select-interviewer.tsx) | 디바이스 체크 그룹의 출구. 면접관 선택 후 `tryControllerNext()`를 호출 |
| [src/components/contents/interview-forms/interview-forms.tsx](../../src/components/contents/interview-forms/interview-forms.tsx) | 폼 완료 후 `tryControllerNext()`를 호출 |
| [src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts](../../src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts) | applicant summary 생성 완료 후 `tryControllerNext()`를 호출 |

### 동영상 세미나 연동

| 파일 | 역할 |
|---|---|
| [src/components/contents/movie-seminar-list/components/end-watching-button/end-watching-button.tsx](../../src/components/contents/movie-seminar-list/components/end-watching-button/end-watching-button.tsx) | 「동영상 시청 마치기」 버튼. 클릭하면 `tryControllerNext()`를 호출 |
| [src/components/contents/movie-seminar-list/movie-seminar-list.tsx](../../src/components/contents/movie-seminar-list/movie-seminar-list.tsx) | 목록 페이지 최하단에 `EndWatchingButton`을 배치 |

### Middleware

| 파일 | 역할 |
|---|---|
| [src/middleware.ts](../../src/middleware.ts) | `matcher`에 `/controller/:path*`를 추가해 controller 페이지에도 `saveQueryParams` / `authGuard`를 적용 |

### 테스트 환경(server-only 경계 대책)

| 파일 | 역할 |
|---|---|
| [vitest-shims/server-only.ts](../../vitest-shims/server-only.ts) | `'server-only'` 패키지의 빈 shim. Vitest 환경에서 server 모듈의 import를 허용하기 위한 것 |
| [vitest.config.ts](../../vitest.config.ts) | `'server-only'`를 위 shim으로 alias 처리(테스트 때만 유효) |

### Seed

| 파일 | 역할 |
|---|---|
| [prisma/seeds/development/data/jobs.json](../../prisma/seeds/development/data/jobs.json) | 데모용 잡 `company1-movie-seminar`에 `routeUrls`를 정의(동영상 세미나를 포함한 플로 검증용) |

## 고려 사항

| 우려 | 대응 |
|------|------|
| **entry 시점에 모든 URL을 해석할 수 있는가** | `{seminar_access_uid}` 등 entry 시점의 해석은 API 쪽에서 수행. `{sessionId}` 등 runtime 해석은 `/controller/next`에서 context로부터 해석 |
| **`{sessionId}`가 entry 시점에 미확정** | 플레이스홀더 상태 그대로 route plan에 저장. `/controller/next`에서 context로부터 해석 |
| **Trial 사용자의 인증** | entry controller가 인증 상태를 판정해 trial용 route plan을 구성. controller의 로직 자체는 동일 |
| **브라우저 새로고침** | sessionStorage는 탭 안에서 유지된다. 새로고침해도 state 유지 |
| **직접 링크 접근(entry 미경유)** | sessionStorage에 state가 없으면 `/controller/next`에서 `/controller/entry`로 리다이렉트 |
| **브라우저 뒤로 가기/URL 직접 입력** | RoutePlanSync가 URL과 state를 동기화. 앞 방향의 부정한 건너뛰기는 `/not-found` |
| **스테이지 내 isTrial 판정(UI 표시용)** | URL 경로로 판정 가능(`/try/` 포함 여부). 또는 controller state에 인증 종류를 보관 |
| **query params 인계** | `useNavigationWithQuery`의 기존 패턴을 그대로 활용 |
| **DB 조회 실패 시** | API 쪽에서 `routeControlEnabled: false`로 fallback(기존 화면 전환으로 동작) |
| **server-only 모듈의 import** | `vitest.config.ts`에서 `server-only` 패키지를 빈 shim으로 alias 처리(테스트 환경에서만 유효) |

## 향후 정리

현재 사양에는 포함하지 않지만, 요건이 나왔을 때 검토할 여지가 있는 사항.

### `/controller/previous` 도입

이전 Route Plan 스테이지로 돌아가기 위한 전용 페이지. 현재는 다음 이유로 불필요하다.

- 브라우저 뒤로 가기 + RoutePlanSync로 URL ↔ state의 정합성이 유지된다
- 스테이지 내의 「뒤로」는 스테이지 자체의 책임으로 완결된다(기존 `handleBack` 등)
- UI상에 「이전 Route Plan 스테이지로 돌아가기」 버튼이 존재하지 않는다

요건이 발생하면 `back_url` 파라미터로 돌아갈 곳을 지정하는 방식으로 도입할 수 있다.

### 여러 sessionId의 개별 참조

현재는 context가 `Record<string, string>`이므로 같은 key(예: `sessionId`)는 최신 값으로 덮어써진다.

「Interview1의 sessionId와 Interview2의 sessionId를 각각 다른 URL에 전개하고 싶다」는 요건이 나오면, 플레이스홀더를 확장(예: `{sessionId:0}`, `{sessionId:1}`)해 context를 배열화하는 방식으로 대응할 수 있다.

### 레거시 전면 폐지

레거시 잡(`job_route_urls`가 비어 있고 `job_route_pattern_type`이 NULL)의 화면 전환은 현재 컴포넌트에 하드코딩돼 있다. 모든 잡의 routeUrls를 DB에 등록하는 운영으로 이행할 수 있으면 `tryControllerNext()` 안의 레거시 fallback 분기와 컴포넌트 안의 고정 화면 전환을 제거할 수 있다.
