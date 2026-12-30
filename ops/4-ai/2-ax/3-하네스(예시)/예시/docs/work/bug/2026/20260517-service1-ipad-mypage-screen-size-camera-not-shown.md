# service1 취업 iPad 마이페이지 경로에서 면접 화면 크기가 맞지 않아 응시자 카메라 영상이 표시되지 않는다

service1 취업을 iPad에서 마이페이지를 경유해 실시하면 면접 화면 크기가 화면에 들어가지 않아 세로 스크롤이 생기고, 초기 표시에서는 응시자 자신의 영상이 보이지 않는다(아래로 스크롤하면 나온다). 신규 계정 등록 후의 경로(마이페이지를 경유하지 않음)에서는 같은 iPad에서도 화면 크기가 정상이며, Android / iPhone에서도 이 현상은 발생하지 않는다.

- **발견일**: 2026-05-17
- **발견자**: QA 담당자(담당자E). 릴리스 관리표 L366으로 재확인한 보고
- **대상 PR**: #3757 (fix: 엔트리 포인트에 기인한 화면 크기 버그를 수정)
- **반영 대상 브랜치**: 불명(대상 PR #3757의 머지 대상 `release/20260427`로 대용)
- **환경**: development(QA 환경)
- **재현 URL**: 미제공(마이페이지 경유로 iPad에서 면접 화면으로 전환한 상태. 구체 URL은 미확인)
- **대상 기업**: service1 취업(service1 계열. 기업 코드 미확인 / Phase 3의 code-researcher에서 특정할 예정)
- **디바이스**: iPad(구체적인 iPadOS 버전·Safari 버전·모델·화면 크기는 모두 미확인 → Phase 2에서 추가 확인)
- **표시 에러/증상**:
  - 마이페이지 경유로 면접 화면에 들어가면 화면 크기가 viewport에 들어가지 않아 세로 스크롤 발생
  - 초기 표시에서 응시자 카메라 영상(자신의 모습)이 화면 밖(아래쪽)으로 밀려 표시되지 않음
  - 아래로 스크롤하면 응시자 카메라 영상은 확인 가능
  - 면접 자체는 실시 가능(조작은 통함)
  - 에러 메시지 등의 텍스트 출력은 확인되지 않음(캡처는 별도 제공 예정)

---

## 1. QA 관점/기대값/실제 동작

### 1.1 QA 시트 행(원문)

> ※ 표준 포맷(반영 대상 브랜치/항목/QA 확인 관점/URL/PR)의 전기는 없음. 보고 원문만 공유되었으므로 아래에 원문을 그대로 인용한다.
>
> 릴리스 관리_L366의 「iPad 화면 크기 조정」에서
> 이전에 보고한 「service1 취업(마이페이지에서 실시)을 iPad로 실시했을 때 면접 화면 크기가 맞지 않는」 건을 iPad로 확인했는데, 현재도 화면 크기가 맞지 않는 것을 확인했습니다.
>
> 이번에도 지난번과 마찬가지로, 아래 내용으로 실시할 때 화면 크기가 달라지는 형태입니다.
> ·신규 계정 등록 후 실시에서는 화면 크기가 정상
> ·마이페이지에서 실시하면 화면 크기가 맞지 않아 스크롤이 되어 버림
>
> service1 취업을 iPad로 실시했을 때 응시자의 화상이 나오지 않는 현상이 발생해서 공유드립니다.
> 재현성이 있었습니다.
> ※Android, iPhone에서 실시했을 때는 발생하지 않습니다.
> ※Android 태블릿은 미확인
>
> 죄송합니다, 원인을 알았을지도 모르겠습니다.
> 이건 이전에 담당자E 쪽에서 보고가 올라왔던 「service1 취업의 iPad에서 화면 크기가 맞지 않는」 문제네요.(L366) 결국 이 건은 4월 28일 시점에도 해소되지 않아서 아직 발생하고 있는 것으로 보입니다.
> 그래서 이 화면을 아래로 스크롤하면 자신의 모습이 나올 것 같습니다(이 현상을 잊고 있었습니다. 죄송합니다).
>
> ＞면접은 진행할 수 있는 상태였나요?
> 면접은 진행할 수 있었습니다.
>
> ＞AI 면접·Service2 쪽은 어떤가요?
> AI 면접은 문제없었습니다.(같은 iPad 사용)
> Service2는 미확인입니다.
>
> ＞뭔가 에러를 확인할 수 있나요?
> 캡처를 취득했으니 확인 부탁드립니다.

### 1.2 기대값과 실제 동작 대비

| | 기대값(QA 관점) | 실제 동작(QA에서 관측) |
|---|---|---|
| 결과 | iPad의 마이페이지 경유에서도 면접 화면이 viewport에 들어가고 신규 계정 등록 경로와 같은 레이아웃이 된다 | 마이페이지 경유에서는 화면 크기가 맞지 않아 페이지 전체에 세로 스크롤이 발생한다 |
| 표시/상태 | 응시자 카메라 영상(자신의 모습)이 초기 표시에서 화면 안에 보인다 | 초기 표시에서는 응시자 카메라 영상이 화면 밖(아래쪽)에 있어 스크롤하지 않으면 보이지 않는다 |
| 후속 동작 | 면접의 각 조작을 실시할 수 있음 | 면접의 각 조작은 실시 가능(조작 자체는 통함) |
| 다른 경로와의 비교(같은 iPad) | 신규 계정 등록 경로에서도 마이페이지 경유에서도 같은 레이아웃 | 신규 계정 등록 경로에서는 화면 크기 정상, 마이페이지 경유에서만 현상 발생 |
| 다른 디바이스와의 비교(같은 마이페이지 경로) | iPad / Android / iPhone에서 같은 레이아웃 | Android / iPhone에서는 발생하지 않음. Android 태블릿은 미검증 |
| 다른 서비스와의 비교(같은 iPad) | service1 취업과 동등한 레이아웃 | AI 면접은 같은 iPad에서 문제없음. Service2는 미검증 |

---

## 2. 재현 절차·재현성

### 2.1 재현 절차

1. iPad에서 QA 환경(development)에 접속(구체적인 URL은 미제공)
2. service1 취업의 마이페이지에 로그인
3. 마이페이지의 채팅 등에서 면접을 시작(**새 탭**에서 면접 화면에 들어가는 경로로 추정. QA의 명시는 없음)
4. 면접 화면에 도달한 시점에 화면 크기가 viewport에 들어가지 않아 세로 스크롤 발생
5. 초기 표시에서는 응시자 카메라 영상(자신의 모습)이 화면 밖에 있고 아래로 스크롤하면 영상을 확인할 수 있음

※ 「새 탭으로 여는지」는 원문에 명기가 없다. 대상 PR #3757의 검증 절차에는 「마이페이지의 채팅 등에서 면접을 시작해 새 탭에서 면접 화면에 들어간다」고 기재되어 있어 QA도 이 경로를 따랐을 가능성이 높지만, **확증이 없으므로 Phase 2에서 추가 확인**.

### 2.2 재현성·커버리지

| 시도 조건 | 결과 |
|---|---|
| iPad / 마이페이지 경유(기존 계정) | ❌(현상 발생·재현성 있음) |
| iPad / 마이페이지 경유(기존 계정·캐시 삭제 후) | ❌(현상 발생·캐시 기인이 아님) |
| iPad / 마이페이지 경유(신규 계정) | ❌(현상 발생·**신규 계정에서도 재현**. 계정 상태에 의존하지 않음) |
| iPad / 신규 계정 등록 직후 실시(마이페이지를 경유하지 않는 경로) | ✅(화면 크기 정상) |
| iPad / 같은 단말에서 AI 면접 | ✅(문제없음) |
| iPad / 같은 단말에서 Service2 | ✅(**현상 발생하지 않음**. service1 취업 고유) |
| iPhone / 마이페이지 경유 | ✅(현상 발생하지 않음) |
| Android 스마트폰 / 마이페이지 경유 | ✅(현상 발생하지 않음) |
| Android 태블릿 / 마이페이지 경유 | 미검증 |
| PC / Chrome | 미검증(이번 건은 iPad 특유의 현상으로 보고됨) |
| 구체적인 iPadOS / Safari 버전 | 미확인(QA 담당자에게 추가 확인 필요) |
| 구체적인 iPad 모델·화면 크기 | 미확인(QA 담당자에게 추가 확인 필요) |
| 표시 URL(쿼리 파라미터 포함) | 미확인 |

### 2.3 첨부 자료

- 동영상: 미제공
- 스크린샷: 미제공(QA 담당자가 캡처를 취득했다고 언급. 나중에 첨부 예정)
- 브라우저 콘솔 로그: 미제공
- 관련 릴리스 관리 항목: L366 「iPad 화면 크기 조정」
- 관련 PR: #3757 (`fix/screen_size_by_entry_points` → `release/20260427`, 2026-04-22 머지 완료)
- 과거 조사 파일(4/28 전후의 L366 관련): 확인되지 않음(교차 참조 없이 진행)

### 2.4 추가 검증에서 판명된 중요한 차이 요인(2026-05-17 QA 추가 보고)

QA 담당자의 추가 검증으로 다음이 판명됐다.

- **캐시 삭제 후에도 재현** → 클라이언트 캐시 기인이 아님
- **신규 계정에서도 재현** → 계정 상태(기존/신규)에 의존하지 않음. 당초 보고의 「신규 계정 등록 후는 정상」은 정확히는 「신규 계정 등록 **직후의 전환 경로**(마이페이지를 경유하지 않고 면접 화면에 도달하는 경로)에서는 정상」을 의미한다
- **Service2는 같은 iPad에서 발생하지 않음** → iPad 전체의 레이아웃 문제가 아니라 service1 취업 고유의 문제

**차이 요인 좁히기**: 「마이페이지 경유 vs 신규 등록 직후의 전환 경로」라는 **엔트리 포인트(면접 화면까지의 도달 경로)의 차이**가 진짜 차이 요인. 대상 PR #3757의 제목 「fix: 엔트리 포인트에 기인한 화면 크기 버그를 수정」과 완전히 일치하는 관점.

---

## 3. 코드 조사 결과(Phase 3 / code-researcher)

### 3.1 PR #3757의 차분(사실)

- **머지 완료**: 2026-04-22T07:02:46Z `release/20260427`로
- **headRefName**: `fix/screen_size_by_entry_points`
- **커밋**: `0eb65e653b6f` 「fix: 엔트리 포인트에 기인한 화면 크기 버그를 수정」
- **변경 파일**: `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx`(+1 / -1)
- **차분**(`gh pr diff 3757`):
  ```diff
  -    <div className={`flex h-dvh w-screen flex-col items-center justify-start ${isService1Service ? 'bg-white' : ''}`}>
  +    <div className={`flex h-svh w-screen flex-col items-center justify-start ${isService1Service ? 'bg-white' : ''}`}>
  ```
- **PR 본문의 의도(요약)**: `MobileInterviewScreen`의 루트 요소는 `h-dvh`, `app/layout.tsx`의 `<body>`는 `h-svh`로 어긋나 있었고, iPad Safari에서는 `dvh > svh`가 되므로 마이페이지에서 새 탭으로 열었을 때 페이지 전체에 세로 스크롤이 발생. `h-svh`로 맞춰 overflow를 해소했다는 내용.
- **PR 검증 절차의 특기 사항**: 「**iPad 또는 DevTools의 iPad 에뮬레이션(UA 포함)**으로 `/try`에서 면접 setup을 진행해 모바일 면접 화면에 도달」이라고 적혀 있다. **DevTools 에뮬레이션은 UA에 `iPad` 문자열을 포함하므로 후술하는 middleware 판정을 통과한다**. 실기 iPad Safari는 다르게 동작한다(후술).

### 3.2 해당 코드 위치(사실)

#### 3.2.1 면접 화면 컴포넌트군과 viewport 높이 지정 현황

`Grep` 결과, 면접 화면 계열 컴포넌트의 루트 컨테이너 높이는 다음처럼 제각각이다.

| 파일:행 | 높이 클래스 | 상태 |
|---|---|---|
| `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:635` | `h-svh` | PR #3757에서 수정 완료 |
| `src/components/contents/interview-screen/v2/mobile/interview-screen-mobile.tsx:48` | `h-dvh` | **미수정** |
| `src/components/contents/interview-screen/v2/mobile-ap/interview-screen-mobile-ap.tsx:51` | `h-dvh` | **미수정** |
| `src/components/contents/interview-screen/v2/ap/interview-screen.tsx:55` | `h-dvh` | **미수정(PC판 취급)** |
| `src/components/contents/interview-screen/v1/vad/interview-screen.tsx:733` | `h-screen` | **미수정** |
| `src/components/contents/interview-screen/v1/stt/interview-screen.tsx:724` | `h-screen` | **미수정** |
| `src/components/contents/interview-screen/v2/vad/interview-screen.tsx:61` | `h-screen` | **미수정** |
| `src/components/contents/interview-screen/v2/stt/interview-screen.tsx:61` | `h-screen` | **미수정** |
| `src/app/layout.tsx:80` | `h-svh`(body) | 레이아웃 기준 |

PR #3757은 **`MobileInterviewScreen`(`src/components/contents/interview-screen-mobile/`)의 파일 1개 1행만** 수정했다. 같은 화면 크기 문제를 안고 있는 다른 interview-screen 군(특히 **iPad 실기 Safari가 데스크톱으로 판정된 경우 표시되는 `v1/*/interview-screen.tsx` / `v2/*/interview-screen.tsx`**)은 미수정 상태 그대로다.

#### 3.2.2 마이페이지에서 면접 화면에 도달하는 엔트리 포인트

service1 취업 마이페이지에서 면접 화면으로의 전환:

- `src/components/contents/service1/chat/chat.tsx:68-97`의 `handleStartPractice()`
  - 모의 면접(trial) 선택 시: `interview_url: '/interview/trial/'`을 Cookie 경유로 전달하고 `/interview-setup/config-check`를 **새 탭**으로 연다
    - `chat.tsx:82` : `window.open(url, '_blank', 'noopener,noreferrer')`
  - 그 외 질문 선택 시: `getQuestionUrl(lastAnsweredKey)`의 URL을 마찬가지로 새 탭으로 연다
    - `chat.tsx:92` : `window.open(url, '_blank', 'noopener,noreferrer')`
- 새 탭 전환 대상: `/interview-setup/config-check`
  - `src/app/interview-setup/config-check/page.tsx:8-19` : `useInterviewConfig()`가 쿠키(`interview_scene`·`interview_url`)에서 면접 URL을 해석해 `/interview-setup/browser-check` 이후의 플로로
  - `src/components/contents/interview-setup/select-interviewer/select-interviewer.tsx:77-83` : 최종적으로 `pushWithQuery(interviewURL)`로 면접 화면에 전환(`/try/interview/self-pr/` / `/interview/trial/` 등)

#### 3.2.3 mobile / tablet 리다이렉트 middleware(핵심)

iPad에서 `/interview/trial/[sessionId]` 등으로 전환했을 때 Mobile 버전(`/interview/mobile/trial/[sessionId]` = `MobileInterviewScreen`)으로 리다이렉트되는지는 `src/middleware/mobile-interview-redirect.ts`의 판정에 달려 있다.

- `src/middleware.ts:8,25` : `mobileInterviewRedirect`를 `authGuard`보다 먼저 실행
- `src/middleware/mobile-interview-redirect.ts:33` : `isMobileOrTabletUserAgent(userAgent)`가 **false이면 리다이렉트하지 않음**
- `src/utils/device-detection.ts:9,15` :
  - `MOBILE_DEVICE_REGEX = /iphone|android(.+)?mobile/`
  - `TABLET_DEVICE_REGEX = /ipad|android(?!.*mobile)/`
  - **iPad Safari가 데스크톱 사이트 표시 모드(iPadOS 13 이후의 기본값)인 경우 UA에 `iPad` 문자열을 포함하지 않고 Mac OS X로 송출되므로** 이 정규식에서는 tablet으로 판정되지 않는다(=리다이렉트되지 않음)

이 동작은 프로젝트 안에서도 인지되어 있다. `src/utils/browser-info.ts:349-364`에는 iPadOS의 데스크톱 모드 위장에 관한 주석과 `navigator.maxTouchPoints > 1`로 판정하는 로직이 있으나, 이는 **클라이언트 측 유틸리티에서만 사용**되며 **middleware(서버 측 UA 판정)에는 반영되어 있지 않다**.

게다가 `src/middleware/mobile-interview-redirect.ts:89-100`의 URL 판정은 다음과 같다.
```ts
if (pathname === '/interview/trial') {
  return redirectWithQueryParams('/interview/mobile/trial', req);
}
// ...
if (pathname === '/try/interview/self-pr') {
  return redirectWithQueryParams('/try/interview/mobile/self-pr', req);
}
```
이는 `pathname === '/interview/trial'`의 **완전 일치**이므로 `/interview/trial/[sessionId]`처럼 동적 segment가 붙은 경로에서는 middleware 리다이렉트가 발화하지 않는다(실제로는 `select-interviewer.tsx:77`의 `pushWithQuery('/try/interview/self-pr/')`처럼 부모 경로로 전환한 뒤 redirect가 걸리는 상정). `/try/interview/self-pr` 부모 경로로 전환할 때 리다이렉트 처리가 실행되므로 이 부분은 설계상 문제가 없지만, UA 판정이 빗나가면 그냥 통과한다는 점은 같다.

### 3.3 영향 범위

- **호출원**:
  - `src/app/interview/trial/[sessionId]/page.tsx`(desktop trial)
  - `src/app/interview/mobile/trial/[sessionId]/page.tsx`(mobile trial)→ `MobileInterviewScreen`
  - `src/app/(service1)/try/interview/self-pr/[sessionId]/page.tsx`(trial self-pr / desktop)→ `InterviewScreenV1*`
  - `src/app/(service1)/try/interview/mobile/self-pr/[sessionId]/page.tsx`(trial self-pr / mobile)→ `MobileInterviewScreen`
  - 그 외 v2 / v3 / focused / custom 각 interview 페이지
- **호출 대상**:
  - 응시자 카메라 영상: `src/components/features/interview-video-box-without-vad`(`InterviewVideoBoxWithoutVad`)
  - `MobileInterviewScreen` 안 `interview-screen-mobile.tsx:682-691`에서 `absolute bottom-4 right-4`로 배치
- **파급되는 기능**:
  - service1 취업 외(Service2 등)에서 iPad 접속을 허용하는 케이스 전반
  - 같은 `h-dvh`를 쓰는 v2 mobile / v2 mobile-ap / v2 ap의 면접 화면
  - iPad에서의 카메라 체크·스피커 체크 등 `interview-setup` 아래의 각 화면(같은 middleware가 적용됨)

### 3.4 근본 원인 후보(추측 - 확증은 아직 없음)

#### 후보 A: iPad Safari가 데스크톱 모드라서 middleware가 tablet을 감지하지 못하고, PR #3757에서 수정한 `MobileInterviewScreen`이 아니라 데스크톱판(`InterviewScreenV1*` / `InterviewScreenV2*`, `h-screen`)에 도달하고 있다

- **근거**:
  - `MOBILE_DEVICE_REGEX` / `TABLET_DEVICE_REGEX`는 `iPad` 문자열에 의존하는데, iPadOS 13+ Safari의 데스크톱 사이트 요청 모드에서는 UA에 `iPad` 문자열이 포함되지 않는다
  - PR #3757의 검증 절차는 「**DevTools의 iPad 에뮬레이션(UA 포함)**」을 포함하고 있어 실기 iPad의 동작과 괴리되어 있을 가능성이 있다
  - 기존 코드 `src/utils/browser-info.ts:349-364` 자체에 「iPadOS 데스크톱 모드에서는 UA가 macOS로 위장된다」고 명기되어 있다
  - QA는 동일 iPad에서 AI 면접 / Service2는 문제없음 → 이들이 `MobileInterviewScreen`을 쓰지 않거나 다른 경로로 데스크톱판에 가는 설계일 가능성
- **이 후보가 맞는 경우 추가 근거 확인에 필요한 것**:
  - QA 담당자의 iPad에서 발생 시의 **실제 UA 문자열**과 브라우저의 「**데스크톱용 웹사이트 표시**」 설정(켬/끔)
  - 발생 시의 최종 URL(`/interview/trial/[sessionId]`인지 `/interview/mobile/trial/[sessionId]`인지)
  - 표시되는 컴포넌트의 스크린샷/DOM 구조(chrome devtools에서 `<body>` 아래의 `h-svh` vs `h-screen`을 보면 판별 가능)

#### 후보 B: 실기 iPad Safari는 middleware에서 올바르게 tablet으로 판정되어 `MobileInterviewScreen`에 도달하지만, 자식 요소의 `absolute bottom-4 right-4` 배치가 특정 iPad 모델(화면 크기)과 Safari의 **viewport 동적 확대·축소**(주소창 표시 상태) 경계 조건에서 `bottom-4`(=16px)가 주소창 영역에 가려진다

- **근거**:
  - `app/layout.tsx:80`의 `<body class="flex h-svh flex-col">`는 `svh` = small viewport height = **주소창 표시 중(viewport가 줄어든) 상태의 높이**
  - 초기 로드 시 iPad Safari가 주소창을 표시한 상태라면 `svh` 값이 정해지고, 이후 주소창이 숨겨져도 `svh`는 변하지 않는다(사양)
  - `MobileInterviewScreen`의 카메라 영상은 `bottom-4 right-4`(`interview-screen-mobile.tsx:682`)로 배치되어 `svh` 기준 bottom에서 16px 위 → 상황에 따라 하단이 화면 밖이 된다
  - 다만 svh는 본래 「최소 viewport로 고정」이므로 overflow하지 않아야 한다. 이와 모순되는 현상이 있으면 다른 요인
- **이 후보가 맞는 경우 추가 근거 확인에 필요한 것**:
  - 실기 iPad에서 발생 시의 주소창 표시 상태
  - 스크린샷에서 화면 하단에 「**스크롤하지 않으면 카메라가 보이지 않는**」 만큼의 여분 높이가 어디에서 오는지(hud 영역 / safari toolbar)

#### 후보 C: PR #3757에서 수정한 `h-svh`가 service1 취업 마이페이지에서 **새 탭으로 연 직후**의 특정 상태(visualViewport API 값이 확정되기 전)에서 `svh` 해석이 지연되어 0이나 유효하지 않은 값이 되고, 자식 요소의 `flex-1 overflow-hidden`(`interview-screen-mobile.tsx:644`)이 예상 밖의 크기가 된다

- **근거**:
  - 새 탭으로 연 직후의 iPad Safari는 `window.innerHeight` / visualViewport 초기값이 안정되지 않는다(과거에 알려진 WebKit 버그가 있음)
  - 「신규 계정 등록 경로(마이페이지를 경유하지 않음)」에서는 new tab 없이 같은 세션 안에서 전환하므로 viewport 계산이 안정되어 있을 가능성
- **이 후보가 맞는 경우 추가 근거 확인에 필요한 것**:
  - 발생 시 같은 탭을 리로드했을 때의 동작(해소되는가)
  - 같은 탭 전환(`target="_blank"`를 쓰지 않고 보통의 push)을 했을 때의 동작

### 3.5 추정되는 수정 방침(다음 단계에서 fix-implementer가 검토할 재료)

> **주의**: 여기는 **방향성 제시일 뿐**이다. 원인이 후보 A/B/C 중 어느 것인지 확정되기 전까지는 구체적인 수정을 확정하지 않는다.

- **방향성 1(후보 A 전제)**: middleware의 UA 판정을 `maxTouchPoints` 등 클라이언트 측 정보도 쓸 수 있게 확장하거나, iPad Safari의 데스크톱 모드를 sec-ch-ua(Client Hints) 등으로 감지한다
  - 리스크: middleware는 edge runtime에서 동작하므로 서버 측에서 취득할 수 있는 정보에 제약이 있다. Client Hints 헤더(`Sec-CH-UA-Mobile`, `Sec-CH-UA-Platform`)를 보는 것이 현실적일지
- **방향성 2(후보 A 전제·다른 접근)**: middleware에서 판정하지 않고 면접 화면 컴포넌트 쪽에서 `useEffect` + `navigator.maxTouchPoints`를 보고, iPad로 판정되면 `<MobileInterviewScreen>`을 render하도록 page.tsx를 분기
- **방향성 3(후보 B 전제)**: `MobileInterviewScreen`의 카메라 영상 배치를 `bottom-4`에서 `safe-area-inset-bottom`을 고려한 값으로 변경하거나, `app/layout.tsx`의 `<head>`에 `<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">`를 추가해 `env(safe-area-inset-bottom)`이 적용되게 한다
- **방향성 4(횡단 대응)**: PR #3757에서 빠진 다른 interview-screen 군(`v2/mobile/`, `v2/mobile-ap/`, `v2/ap/`의 `h-dvh`, `v1/*` / `v2/*`의 `h-screen`)도 `h-svh`로 통일한다(후보 A가 맞았을 때 「iPad 데스크톱 모드로 데스크톱판에 간 경우」도 막기 위해)

### 3.6 로그 부족·추가 정보 요청

아래 정보가 없으면 원인을 A/B/C 중 하나로 확정할 수 없다.

1. **실기 iPad의 User-Agent 문자열**(QA 환경의 브라우저 console에서 `navigator.userAgent` 값)
2. **발생 시의 최종 URL**(`/interview/...`인지 `/interview/mobile/...`인지, `/try/interview/self-pr/...`인지 `/try/interview/mobile/self-pr/...`인지)
3. **발생 시의 DOM 루트 요소 클래스**(`h-svh`인지 `h-dvh`인지 `h-screen`인지)—QA의 스크린샷에서 Safari Web Inspector를 띄울 수 있으면 빠르다
4. **iPad 브라우저 설정**(「데스크톱용 웹사이트 표시」 켬/끔)
5. **iPad 모델명·화면 크기·iPadOS 버전·Safari 버전**

이것들이 있으면 후보 A/B/C의 원인 구분이 가능하다. 적어도 (1)(2)(3)은 재현 테스트에서 취득 가능.
