# 20260619 routePlan 기동 플로우 설계서

## 목적

middleware에서 job 정보를 보고, `routeUrls`가 설정된 job이면 `/controller/entry`를 거쳐 routePlan을 기동하기 위한 플로우를 정리한다.

`routes[0] === NEXT_PUBLIC_ENTRY_URL`일 때 middleware가 다시 발화해 루프에 빠지는 문제가 있으므로, URL marker를 이용한 억제 장치를 추가한다.

---

## 상정하는 기동 플로우

### 처리 흐름(middleware의 판정)

```mermaid
flowchart TD
    A[user: NEXT_PUBLIC_ENTRY_URL 접속] --> B{middleware에서 job 정보 취득}
    B --> C{routeUrls 있음?}
    C -->|있음| D["/controller/entry로 redirect (신규 추가)"]
    C -->|없음| E{interviewSetupUrl 있음?}
    E -->|있음| F[interviewSetupUrl로 redirect '기존']
    E -->|없음| G[일반 플로우 계속]

    D --> H["/controller/entry 렌더링"]
    H --> I[useEntryController가 initialize'sorted']
    I --> J[sessionStorage에 routePlan 저장]
    J --> K["replaceWithQuery'routes[0]'"]
    K --> L[routePlan active로 routes 0 페이지 렌더링]
```

`/controller/entry`의 책임은 "routePlan 구축·저장·최초 전환"이다. middleware에서 보내는 경로를 추가한다.

---

## 루프 문제의 소재

`routes[0]`와 `NEXT_PUBLIC_ENTRY_URL`의 관계만으로 동작이 달라진다.

### 케이스 1: `routes[0] !== NEXT_PUBLIC_ENTRY_URL`(예: company2-ap-v3, routes[0]=`/transaction/`)

```mermaid
sequenceDiagram
    autonumber
    actor U as user
    participant MW as middleware
    participant CE as /controller/entry
    participant SS as sessionStorage
    participant P as routes[0] page

    U->>MW: GET NEXT_PUBLIC_ENTRY_URL
    MW->>MW: job 정보 취득 / routeUrls 있음
    MW-->>U: 302 redirect → /controller/entry
    U->>CE: GET /controller/entry
    CE->>CE: useEntryController가 initialize
    CE->>SS: routePlan 저장 (currentIndex=0)
    CE-->>U: client navigate → /transaction/
    U->>MW: RSC fetch /transaction/
    Note over MW: pathname이 NEXT_PUBLIC_ENTRY_URL이 아니므로<br/>middleware는 반응하지 않는다
    MW-->>U: 통과 (NextResponse.next)
    U->>P: /transaction/ 페이지 렌더링
    Note over P: routePlan active로 정상 렌더링 ✅
```

**문제없음.**

### 케이스 2: `routes[0] === NEXT_PUBLIC_ENTRY_URL`(예: company1-movie-seminar, routes[0]=`/interview-setup/enter-name`)

```mermaid
sequenceDiagram
    autonumber
    actor U as user
    participant MW as middleware
    participant CE as /controller/entry
    participant SS as sessionStorage
    participant EN as /interview-setup/enter-name

    U->>MW: GET NEXT_PUBLIC_ENTRY_URL
    MW->>MW: job 정보 취득 / routeUrls 있음
    MW-->>U: 302 redirect → /controller/entry
    U->>CE: GET /controller/entry
    CE->>SS: routePlan 저장
    CE-->>U: client navigate → /interview-setup/enter-name (= routes[0])
    U->>MW: RSC fetch /interview-setup/enter-name
    Note over MW: pathname = NEXT_PUBLIC_ENTRY_URL에 다시 매치
    MW->>MW: job 정보 취득 / routeUrls 있음
    MW-->>U: 302 redirect → /controller/entry
    U->>CE: GET /controller/entry (2번째)
    CE->>SS: routePlan을 다시 저장 (currentIndex=0으로 리셋)
    CE-->>U: client navigate → /interview-setup/enter-name
    U->>MW: RSC fetch /interview-setup/enter-name
    Note over MW,U: 루프 ❌
```

middleware는 soft navigation(RSC fetch)에서도 다시 실행되므로, 되돌리는 redirect가 연쇄한다.

### "/controller/entry를 URL에 직접 지정한 상태"의 동작

URL 바가 `/controller/entry?company_code=...&job_code=...`인 상태에서 직접 접속한 경우:

```mermaid
sequenceDiagram
    autonumber
    actor U as user
    participant MW as middleware
    participant CE as /controller/entry
    participant SS as sessionStorage
    participant P as routes[0] page

    U->>MW: GET /controller/entry
    Note over MW: pathname이 NEXT_PUBLIC_ENTRY_URL에<br/>매치하지 않으므로 middleware는 반응하지 않는다
    MW-->>U: 통과
    U->>CE: GET /controller/entry
    CE->>SS: routePlan 저장
    CE-->>U: client navigate → routes[0]
    U->>MW: RSC fetch routes[0]
    alt routes[0] !== NEXT_PUBLIC_ENTRY_URL
        Note over MW: 반응하지 않음
        MW-->>U: 통과
        U->>P: routes[0] 렌더링 ✅
    else routes[0] === NEXT_PUBLIC_ENTRY_URL
        Note over MW: routeUrls를 검출해 /controller/entry로 되돌린다
        MW-->>U: 302 → /controller/entry
        Note over U,MW: → 케이스 2와 같은 루프 ❌
    end
```

"`/controller/entry`에 직접 들어가는" 것은 문제없고, **문제는 "`/controller/entry`에서 `routes[0]=NEXT_PUBLIC_ENTRY_URL`로 navigate하면 루프한다"**는 한 가지뿐이다.

| 상황 | 문제 유무 |
|---|---|
| routes[0] !== NEXT_PUBLIC_ENTRY_URL | **없음**(단순한 수정으로 동작) |
| routes[0] === NEXT_PUBLIC_ENTRY_URL | **middleware가 되돌리는 redirect로 루프** |

---

## 해결책: URL marker를 이용한 loop 억제

middleware에 보조 장치로 **URL query marker**를 넣는다. 발동 조건을 엄격히 좁혀 cookie 안의 약점(cross-tab / 시간 의존)을 구조적으로 해소한다.

### 왜 sessionStorage(기존 routePlan 저장 위치)에 판정 정보를 넣을 수 없는가

가장 자연스러워 보이는 방법은 "`/controller/entry`가 `sessionStorage`에 쓴 `routePlan`을 middleware도 보고 '초기화 완료면 skip'한다"이지만, **구조적으로 불가능**하다. 이유를 정리한다.

| 저장 위치 | server(middleware)에서 읽을 수 있는가 | 스코프 | 채택 여부 |
|---|---|---|---|
| **sessionStorage** | ❌ **읽을 수 없음**(client 전용 API) | 탭별 | 채택 불가 |
| localStorage | ❌ **읽을 수 없음**(client 전용 API) | origin 단위(탭 간 공유) | 채택 불가 |
| Cookie | ✅ 읽을 수 있음 | origin 단위(탭 간 공유) | cross-tab에서 fallback으로 빠짐 |
| next-auth session | ✅ 읽을 수 있음 | user 단위(탭 간 + 디바이스 간 공유) | 위와 동일 + 인증 session을 UI 상태로 오염시키는 anti-pattern |
| **URL query marker** | ✅ **읽을 수 있음** | **탭별**(URL 바가 탭별) | **채택** |

#### 상세

- **sessionStorage**: browser의 Web Storage API로 client 전용이다. `window.sessionStorage`는 server 쪽(Node.js)에는 존재하지 않는다. middleware는 server 환경에서 동작하므로 물리적으로 접근할 수 없다
- **localStorage**: 마찬가지로 client 전용 + 탭 간 공유(cross-tab에서 다른 탭이 빈 상태인데도 skip → fallback). sessionStorage보다 상황이 나빠진다
- **Cookie**: server에서 읽을 수 있지만, cookie는 origin 단위로 탭 간 공유되므로 sessionStorage가 빈 다른 탭에서 열면 middleware가 skip → Provider에 plan 없음 → legacy fallback으로 빠진다(cookie 안의 미채택 이유와 동일)
- **next-auth session**: server에서 읽을 수 있지만 cookie 기반이므로 같은 문제가 있다. 게다가 인증용 session에 UI 상태를 섞는 것은 책임 분리 위반이다
- **URL query marker**: server에서 읽을 수 있고(`req.nextUrl.searchParams`), **URL 바가 탭별이라 per-tab signal로 기능하는** 유일한 선택지

즉 "server에서 읽을 수 있음 + per-tab 스코프"를 양립할 수 있는 유일한 수단이 URL marker라는 구조적 제약에 따른 선택이다.

### URL 바에 `_route_plan=1`이 잠깐 보이는 점에 대해

`/controller/entry`에서 `replaceWithQuery`로 marker가 붙은 URL로 전환하므로, `RoutePlanMarkerCleanup`이 지우기 전까지 URL 바에 표시된다. 실태:

- **운영(캐시가 데워진 상태)**: 100~500ms 정도. "리다이렉트 중의 내부 쿼리"로 거의 지각되지 않는다
- **dev mode**: 핫 컴파일이 발생하면 몇 초간 보일 수 있다(QA 때 인지해 둘 항목)
- **지원자에게 미치는 영향**: 주소창을 응시하지 않는 한 알아채지 못한다. 알아채도 기능상 문제는 없다
- **공유 / bookmark 리스크**: 클린업 전에 URL을 복사 / bookmark하면 marker가 남는다. 실용상 밀리초 단위의 틈이라 발생 빈도는 낮다

### 설계의 골자

1. middleware는 기존대로 job 정보를 취득한다
2. `routeUrls`가 없으면 기존대로 `interviewSetupUrl` 판정 또는 일반 플로우로 진행한다
3. `routeUrls`가 있으면 먼저 `routes[0]`를 본다
   - **`routes[0] !== NEXT_PUBLIC_ENTRY_URL`**: 그대로 `/controller/entry`로 redirect(케이스 1과 동일, 루프하지 않음)
   - **`routes[0] === NEXT_PUBLIC_ENTRY_URL`**이고 URL에 `_route_plan=1`이 **없음**: `/controller/entry`로 redirect
   - **`routes[0] === NEXT_PUBLIC_ENTRY_URL`**이고 URL에 `_route_plan=1`이 **있음**: redirect를 **억제**하고 그대로 page를 렌더링
4. `/controller/entry`는 `routes[0] === NEXT_PUBLIC_ENTRY_URL`일 때만 `?_route_plan=1`을 붙여 전환한다
5. entry page 쪽에 작은 client component(`RoutePlanMarkerCleanup`)를 두고, mount 후 URL에서 `_route_plan`을 삭제한다

### marker의 의미와 발동 조건

- marker는 "`/controller/entry`가 초기화를 마치고 돌아왔다"는 시그널
- middleware는 **`routes[0] === NEXT_PUBLIC_ENTRY_URL` AND `_route_plan=1`**이 **둘 다 성립**할 때만 skip한다
- → 다른 job이나 다른 path에서 우연히 marker가 붙은 URL이 공유되어도, routes[0]가 다르면 middleware는 일반 redirect를 하므로 fallback으로 빠지지 않는다
- → "**marker는 loop가 생길 수 있는 케이스의 억제 전용**"이라는 의미가 구조적으로 지켜진다

### marker의 클린업(`RoutePlanMarkerCleanup`)

```typescript
// 개념 구현
'use client';
import { useEffect } from 'react';

export const RoutePlanMarkerCleanup = () => {
  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    if (params.has('_route_plan')) {
      params.delete('_route_plan');
      const newSearch = params.toString();
      const newUrl =
        window.location.pathname + (newSearch ? `?${newSearch}` : '') + window.location.hash;
      window.history.replaceState(null, '', newUrl);
    }
  }, []);
  return null;
};
```

#### 왜 `router.replace()`가 아니라 `window.history.replaceState()`인가

- `router.replace()`는 Next.js navigation → RSC fetch 발화 → middleware 재실행
- marker를 지운 URL로 middleware가 다시 판정 → `routes[0]=NEXT_PUBLIC_ENTRY_URL`인 routeUrls 검출 → 다시 `/controller/entry`로 보냄 → **재루프**
- `window.history.replaceState()`는 **purely client-side로 URL 바 표시만 바꿀 뿐**, navigation도 RSC fetch도 일으키지 않는다
- → marker 표시 클린업이 목적이라면 `history.replaceState()`가 정답

#### 왜 클린업은 destination 쪽인가

marker가 필요한 것은 "`/controller/entry`에서 `NEXT_PUBLIC_ENTRY_URL`로 돌아온 request를 middleware에 통과시키기 위해서"뿐이다. middleware를 통과해 entry page가 mount한 시점에 marker의 역할은 끝난다.

`/controller/entry` 쪽에서 `replaceWithQuery(routes[0])` 직후에 `history.replaceState()`를 호출하는 안도 검토했으나, `router.replace()`는 동기적으로 전환 완료를 보장하지 않으므로 `setTimeout`이나 route change 감지 같은 타이밍 제어가 필요해져 취약하다. **destination 쪽에서 mount 후에 지우는 것이 timing상 자연스럽다**.

### 배치

- 여러 entry page를 내다보고, entry 계열 layout이나 Providers 아래에 `RoutePlanMarkerCleanup`을 둔다
- 모든 페이지에서 동작해도 `_route_plan`이 없으면 no-op이라 부작용은 작다

### 알려진 트레이드오프

- marker 클린업 전의 아주 짧은 시간에 bookmark / URL 복사를 하면 marker가 붙은 URL이 남는다
  - 타인 / 다른 탭에서 열면 middleware skip + sessionStorage 빈 상태 → legacy fallback으로 빠진다
  - 실용상 밀리초 단위의 틈이며 영향은 작다
- 같은 탭에서 클린업 후 리로드하면 middleware는 다시 `/controller/entry`로 보낸다
  - `routes[0]`로 다시 초기화될 뿐이며 **재접속 시 currentIndex=0 리셋**이라는 의미론에도 부합
  - 1홉이 더 늘지만 결과는 올바르다

### 변경 범위

- middleware: `routes[0] === NEXT_PUBLIC_ENTRY_URL`이고 `_route_plan=1`일 때만 redirect를 억제하는 판정 추가
- `/controller/entry`: `routes[0] === NEXT_PUBLIC_ENTRY_URL`일 때만 marker를 붙여 `replaceWithQuery(routes[0])`
- 신규: `RoutePlanMarkerCleanup` client component(Providers 아래 또는 entry 계열 layout에 배치)

---

## 채택안의 시퀀스

### 케이스 2를 URL marker로 해소했을 때의 흐름

```mermaid
sequenceDiagram
    autonumber
    actor U as user
    participant MW as middleware
    participant CE as /controller/entry
    participant SS as sessionStorage
    participant EN as /interview-setup/enter-name
    participant CL as RoutePlanMarkerCleanup

    U->>MW: GET NEXT_PUBLIC_ENTRY_URL
    MW->>MW: job 정보 취득 / routeUrls 있음
    Note over MW: routes 0 == NEXT_PUBLIC_ENTRY_URL<br/>이고 marker 없음 → redirect
    MW-->>U: 302 → /controller/entry

    U->>CE: GET /controller/entry
    CE->>SS: routePlan 저장
    Note over CE: routes 0 == NEXT_PUBLIC_ENTRY_URL이므로<br/>marker를 붙여 전환
    CE-->>U: client navigate → /interview-setup/enter-name?_route_plan=1

    U->>MW: RSC fetch /interview-setup/enter-name?_route_plan=1
    MW->>MW: job 정보 취득 / routeUrls 있음
    Note over MW: routes 0 == NEXT_PUBLIC_ENTRY_URL<br/>이고 marker 있음 → skip
    MW-->>U: 통과 (NextResponse.next)

    U->>EN: enter-name page 렌더링
    Note over EN: routePlan active 렌더링 ✅
    EN->>CL: RoutePlanMarkerCleanup mount
    CL->>U: history.replaceState로<br/>URL에서 _route_plan 삭제
    Note over U: URL 바: ?_route_plan=1이 사라진다<br/>navigation은 일어나지 않는다
```

### 같은 탭 refresh 시의 동작(허용 트레이드오프)

```mermaid
sequenceDiagram
    autonumber
    actor U as user
    participant MW as middleware
    participant CE as /controller/entry
    participant SS as sessionStorage
    participant EN as /interview-setup/enter-name

    Note over U: URL 바에는 marker 없음<br/>(클린업 완료)
    U->>MW: F5 reload → GET /interview-setup/enter-name
    MW->>MW: job 정보 취득 / routeUrls 있음
    Note over MW: routes 0 == NEXT_PUBLIC_ENTRY_URL<br/>이고 marker 없음 → redirect
    MW-->>U: 302 → /controller/entry

    U->>CE: GET /controller/entry
    CE->>SS: routePlan을 다시 저장 (currentIndex=0)
    CE-->>U: client navigate → enter-name?_route_plan=1

    U->>MW: RSC fetch (marker 포함)
    Note over MW: skip
    MW-->>U: 통과
    U->>EN: 렌더링 ✅
    Note over U,EN: 1홉이 더 늘지만 결과는 올바르다<br/>재접속 시 currentIndex=0 리셋의 의미론에 부합
```

---

## 관련 파일

### 손대는 곳
- [src/middleware/interview-setup-redirect.ts](../../src/middleware/interview-setup-redirect.ts) — `routes[0] === NEXT_PUBLIC_ENTRY_URL`이고 `_route_plan=1`일 때의 skip 판정 추가
- [src/components/contents/controller/entry/hooks/use-entry-controller.hook.ts](../../src/components/contents/controller/entry/hooks/use-entry-controller.hook.ts) — `routes[0] === NEXT_PUBLIC_ENTRY_URL`일 때만 marker를 붙여 전환

### 신규
- `RoutePlanMarkerCleanup` client component(배치 위치: Providers 아래 또는 entry 계열 layout)

### 참조
- [src/app/providers/route-plan-provider.tsx](../../src/app/providers/route-plan-provider.tsx) — `RoutePlanProvider`
- [src/types/route-control.ts](../../src/types/route-control.ts) — 타입 정의
- [prisma/seeds/development/data/jobs.json](../../prisma/seeds/development/data/jobs.json) — dev seed의 routeUrls 정의
- [prisma/seeds/production/data/jobs.json](../../prisma/seeds/production/data/jobs.json) — production seed의 routeUrls 정의
