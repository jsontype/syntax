# 면접 라우트 설계의 바람직한 모습 논점 정리

작성일: 2026-09-08
최종 갱신: 2026-09-10
상태: 논의 중(결정을 추가해 나간다)

## 개요

면접 계열 라우트가 「프롬프트 버전 / 씬 / 기업 / 디바이스 / AP / 컴포넌트 구현 버전」을
전부 정적 디렉터리로 표현하고 있어, 페이지가 40개·layout이 34개까지 증식했다.
이 구조를 어떻게 접을지 논의하고, 정해진 것부터 추가해 나간다.

현황의 전체 페이지 목록은 [`research/2026/20260908-interview-route-version-matrix.md`](../../research/2026/20260908-interview-route-version-matrix.md),
버전별 이용 실태(기업·경로·실제 트래픽)는 [`research/2026/20260910-interview-route-version-usage.md`](../../research/2026/20260910-interview-route-version-usage.md)를 참조.

---

## 결정 로그

새로 정해진 것은 이 섹션에 추가한다.

| 날짜 | 논점 | 결정 | 비고 |
|---|---|---|---|
| 2026-09-08 | promptVersion을 경로에 낼 것인가, 쿼리로 할 것인가 | **경로(`[promptVersion]` 동적 세그먼트)** | 「쿼리로 바꿀 이야기가 아니다」. 리소스의 동일성 그 자체이며, 운영자가 실행 시에 전환하는 스위치가 아니다 |
| 2026-09-08 | 디바이스 축(`mobile/`)을 동시에 접을 것인가 | **동시에는 하지 않는다. 단, 나중에 접을 수 있는 형태로 설계를 제약한다** | SSR 캐시 리스크가 있고 스코프도 부푼다. 상세는 §5 |
| 2026-09-10 | promptVersion을 경로에 낼 것인가, env에 둘 것인가(09-08 결정을 재검토) | **env(`NEXT_PUBLIC_PROMPT_VER`). 경로에는 내지 않는다** | 버전 관리를 인프라 쪽으로 모은다. **09-08의 「경로」 결정을 교체.** 쿼리 덮어쓰기는 두지 않고 1배포 단위 = 1버전. §9 |
| 2026-09-10 | 버전 디렉터리 `/v0` `/v2` `/v3`를 삭제할 것인가 | **삭제한다. 배포 단위별로 단계적으로** | service1 → service2 → entry 순. `/v2/interview/{custom,ap/custom,mobile}`는 실고객 7개사가 사용 중이라 §4의 결착 대기. **`src/app/v2/feedback-report`는 삭제 대상 외** |
| 2026-09-10 | 컴포넌트 구현 버전을 쿼리 + env에 둘 것인가(구·미결 0) | **보류(조정 필요)** | 실고객 7개사에 영향이 있어 별도로 조정한다. 결착까지 해당 라우트는 남긴다 |
| 2026-09-10 | v2에만 존재하는 `selected` / `ap` 계열의 받아 줄 곳 | **`/interview` 하위에 신설하고, 구 URL은 `rewrites`로 유지** | `interview_url`은 Service2가 외부 링크로 생성하므로 FE 단독으로는 바꿀 수 없다 |
| 2026-09-10 | service1의 배포 단위 버전(모의 면접 v1과 본편 질문 v3가 병용되고 있었음) | **env = `v4`** | 사용하는 31개 씬 전부에 `config.v4.yaml`이 있어 추가는 불필요. **모의 면접과 본편 질문 양쪽이 v4로 바뀌므로 QA 필요**. `self_perception`의 v3 누락(기존의 500)도 이행으로 해소된다 |
| 2026-09-10 | service2의 배포 단위 버전(주요 동선 v1과 `selected` v2가 병용되고 있었음) | **env = `v4`** | `interviews/selected/config.v4.yaml` 1개 파일 추가가 전제 조건(대상 섹션 29건은 v4 완비). 주요 동선 6,223 req가 v1 → v4로 바뀌므로 QA 필요 |

## 미결 논점

| # | 논점 | 정해지지 않으면 곤란한 것 |
|---|---|---|
| 0 | 컴포넌트 구현 버전을 V1 / V2 중 어느 쪽으로 모을 것인가(§4. 2026-09-10에 「보류(조정 필요)」로 결정) | **`/v0`과 `/v2/interview/{custom,ap,mobile}`를 삭제할 수 없다.** 실고객 7개사가 사용 중이고, `/interview/mobile/trial-part-time`이 V2 계열을 사용하므로 일괄 폐기도 할 수 없다 |
| 1 | ai-backend의 `InterviewRequestModel`에 `companyCode`를 추가할 수 있는가(논점 2 Phase 2) | 전제로 할 수 없는 경우, 3축→1문자열 어댑터가 영구화된다. **단 env화는 Phase 2 없이도 진행할 수 있다** |
| 2 | §6의 `MediaStreamProvider` 누락을 단발 버그로 먼저 고칠 것인가, 이행 중에 없앨 것인가 | DB에서 해당 라우트를 가리키는 것은 dev의 1모집뿐. 운영에 해당 모집이 없다면 이행으로 사라진다 |
| 3 | **entry의 배포 단위 버전을 `v1`로 그대로 둘 것인가, `v4`로 올릴 것인가** | v4로 올리려면 `tutorial` / `trial_changing` / `trial_part_time` / `trial_applicant` / `trial_en`의 5개 씬에 `config.v4.yaml`을 추가해야 한다(없는 버전을 요청하면 500). 그대로 둔다면 추가는 불필요 |
| 4 | company1 사내 12모집(`/v2/interview/trial`)을 entry의 env 값으로 모아도 되는가 | entry를 `v1`로 그대로 두면 사내 테스트 모집의 프롬프트 버전이 v2 → v1로 내려간다. 사내 합의 필요 |
| 6 | **v4(`gemini-3.5-flash-lite`)는 운영에서 한 번도 사용되지 않은 버전**이라는 점을 어떻게 다룰 것인가 | service1·service2의 전 동선이 실적 없는 버전에 실린다. v3(`gemini-3-flash-preview`)보다 가벼운 티어에 `thinking_level: minimal`이므로, 심층 질문 품질과 응답 속도의 검증 범위를 정해야 한다 |
| 5 | company3 1모집을 `/interview/custom/company3`로 이행했을 때의 동작 차이 | `/v0/interview/custom/*`는 `applicantSummaryId`를 넘기지 않는다. 이행으로 지원자 요약의 취급이 달라질 가능성이 있다(실기기 확인 필요) |

---

## 1. 현황 — 라우트 경로에 6개 축이 접혀 들어가 있다

| 축 | 의미 | 현재의 표현 | 비고 |
|---|---|---|---|
| A. 프롬프트 버전 | ai-backend의 `config.<ver>.yaml` | 정적 디렉터리 `버전 표기 없음` / `v0` / `v2` / `v3` | 디렉터리명과 실제 값이 어긋나 있다(`v0/trial`은 `promptVersion="v1"`) |
| B. 씬 | 면접 정의·섹션 | 정적 또는 `[type]` | `focused/[type]`만 이미 `[]`화 완료 |
| C. 기업 | 커스텀 프롬프트 | `[company]` + **게다가 `promptVersion`에도 다시 투입** | §3 |
| D. 디바이스 | PC / SP | 정적 디렉터리 `mobile/` | middleware에 185행의 변환표 |
| E. AP | 아르바이트용 UI | 정적 디렉터리 `ap/` | |
| F. 구현 버전 | 컴포넌트 구현 | **암묵적**(어느 디렉터리에 두었는지) | §4 |

한편 **STT / TTS 버전만은 쿼리 + env**로 갖고 있다(`src/types/stt-version.ts`, `NEXT_PUBLIC_STT_VER`).
「버전을 갖는 방법」이 두 계통으로 분열되어 있고, 어느 쪽을 쓸지의 기준이 없는 것이 근본이다.

### 정적 디렉터리로 갖고 있는 데 따른 귀결(코드로 확인 완료)

- 페이지 **40개** / layout **34개**. 내용은 거의 같은 형태의 복사본
- **망라가 듬성듬성**: `v3`에 custom / selected / trial-career가 없다. `v0`에 focused의 mobile이 없다
- **고아 라우트**: `/v2/interview/mobile/ap/trial/[sessionId]`는 구현이 있는데 production에서의 참조가 0
  (참조는 `src/hooks/use-audio-diag-logger.hook.test.ts:57`뿐)
- **우연히 동작하고 있다**: `/interview/trial-career`가 SP 리다이렉트의 allowlist를 통과하는 것은
  `'/interview/trial'`의 `startsWith`에 걸리는 것일 뿐
- **등록 누락이 곧 버그**: 새 라우트는 `src/middleware.ts`의 matcher /
  `src/middleware/mobile-interview-redirect.ts`의 `EXCLUDED_PATHS` / 같은 파일의 정규식 매핑의
  3곳에 등록이 필요하다. `/interview/trial-applicant`·`/interview/en/trial`·`/v2/interview/trial`은 SP 리다이렉트 대상 외

---

## 2. 판단 축 — 어느 축을 어디에 둘 것인가

각 축을 둘 곳은 「**그 값이 바뀌었을 때 무엇이 바뀌는가**」로 정한다.

| 기준 | 둘 곳 | 이유 |
|---|---|---|
| 지원자가 보는 면접의 내용이 바뀐다 | **경로(`[]`)** | 별개 리소스. 공유·로그·E2E에서 식별할 수 있어야 한다 |
| 같은 면접을 「어떻게 전달할지」만 바뀐다 | **쿼리 + env** | 경험의 동일성은 유지된다. 운영자가 전환하는 축 |
| 기업·모집별로 고정으로 정해진다 | **DB** | 지원자는 고를 수 없다 |

적용 결과:

| 축 | 내용이 바뀌는가 | 바람직한 둘 곳 | 현황 |
|---|---|---|---|
| sceneType | 바뀐다 | 경로 | ✅ `[type]`(focused만) |
| companyCode | 바뀐다 | 경로 | ✅ `[company]` |
| promptVersion | 바뀐다 | **경로** | ❌ 정적 디렉터리 |
| componentVersion | 바뀌지 않는다 | **쿼리 + env** | ❌ 정적 디렉터리 |
| STT / TTS 버전 | 바뀌지 않는다 | 쿼리 + env | ✅ |
| 디바이스 | 바뀌지 않는다 | 라우트 내 분기 | ❌ 정적 디렉터리 + 변환표 |

**현황의 문제는 「축마다 둘 곳의 기준이 제각각」인 것이지, 개개의 선택이 틀린 것은 아니다.**

---

## 3. 논점: custom과 promptVersion의 중첩

### 의존 관계(중요)

`[promptVersion]`을 동적 세그먼트로 하면 allowlist 검증이 필수가 된다.
그런데 **현황의 `promptVersion`에는 기업 코드가 들어가므로 allowlist를 만들 수 없다**.
따라서 **이 논점을 풀지 않으면 `[]`화를 구현할 수 없다**.

### 중첩이 이미 실제 피해를 내고 있다는 증거

`src/utils/company-custom-helper.ts`의 주석:

> 프롬프트 버전별 customInterviewer 오버라이드
> 동일 companyCode라도 버전(예: `company3` / `company3_v2`)에 따라 인사말이 다른 경우에 사용

실제로 `src/utils/company-custom-helper.ts:337`에 `'company8_v2'` 키가 있고,
`src/components/contents/custom-result/company3_v2/`라는 디렉터리도 존재한다.

**기업 축과 버전 축을 하나의 문자열로 뭉갠 탓에, 기업 프롬프트의 버전을 올릴 때마다 「새 기업」이 생겨나고 있다.**

### backend는 이미 3축으로 분리 완료

`interview_section_masters`의 유니크 제약은 `(code, companyCode, promptVersion)`이며,
마스터 측은 company와 version을 별도 컬럼으로 갖는다. 접고 있는 것은 frontend와 API 계약뿐이다.

다만 `src/types/typescript-axios/api.ts`의 `InterviewRequestModel`에 **`companyCode`가 없다**:

```
sessionId, userId, jobId, applicantFamilyName, applicantText, turn, requestIndex,
reset, sceneType, interviewerId, interviewerName, promptVersion, language,
atsIntegration, atsId, clientEntryId, applicantSummaryId, interviewType, sections,
applicantSpeechStartOffsetMs
```

`jobId`는 있지만 프롬프트 해석에는 사용되지 않는다. 기업을 전달하는 유일한 경로가 `promptVersion`이 되어 있다.

### 바람직한 모습과 이행안

최종 형태:

```
sceneType     : 어느 면접 정의/섹션인가
companyCode   : 어느 기업의 커스텀인가(custom일 때만)
promptVersion : v1 | v2 | v3(LLM 세대만. enum)
```

- **Phase 1(FE 단독으로 완결)**: FE 내부의 타입을 3축으로 분리한다

  ```ts
  type InterviewPromptTarget = {
    sceneType: InterviewSceneType;
    companyCode?: string;
    version: PromptVersion; // 'v1' | 'v2' | 'v3'
  };
  ```

  API 송신 직전에, 현행의 하나의 문자열로 **접는 어댑터를 한 곳에만** 둔다.
  라우팅도 컴포넌트도 3축으로 작성할 수 있게 되고, API 계약은 그대로 둔다.
- **Phase 2**: backend에 `companyCode`를 추가하고, 어댑터를 삭제(**미결 논점 1**)

FE 내부 타입의 `DialogueRequest`(`src/types/dialogue-request-type.ts`)에는 이미 `companyCode?: string`이 있어,
받아 줄 곳은 부분적으로 존재한다.

---

## 4. 논점: 컴포넌트 구현 버전을 어디에 둘 것인가

| 안 | 평가 |
|---|---|
| 라우트 디렉터리(현황) | ✗ 지원자 경험이 바뀌지 않는 축을 URL에 내고 있다. 듬성듬성함과 고아 라우트의 직접 원인 |
| **쿼리 + env** | ◎ 기존 STT/TTS와 같은 패턴. 배포 기본값 + 개별 검증 URL이 양립 |
| DB(jobs 설정) | ✗ 기업·모집별로 구현 버전을 고를 의미가 없다. 운영자가 설정할 수 있는 것은 사고의 원인 |
| 애초에 갖지 않는다 | ◎ 최종적으로는 이것이 정답 |

### 방침

> **2026-09-10 시점: 보류(조정 필요).** 아래는 09-08에 검토한 안이며, 결정이 아니다.
> `/v2/interview/{custom,ap/custom}`을 실고객 7개사가 사용 중임이 실데이터로 판명되었기 때문에
> ([이용 실태 조사 §2](../../research/2026/20260910-interview-route-version-usage.md)),
> V1 / V2 중 어느 쪽으로 모을지는 별도로 조정한다. 그때까지 해당 라우트는 남긴다.

**쿼리 + env로 갖는다. 단 「영구적인 version 축」으로 설계하지 않는다.**

STT/TTS는 영구적으로 여러 계통이 있을 수 있는 축(브라우저 차·회선 차).
한편 InterviewScreen의 V1/V2는 **V2 = Server Component + client 분할로의 아키텍처 이행판**
(`interview-screen-client.tsx`의 유무)이며, 이행이 끝나면 한쪽을 지우는 것이다.
영구 API로 설계하면 지울 수 없게 된다.

- `src/types/screen-version.ts`에 env 기본값 + 쿼리 덮어쓰기 reader를 1개 둔다
- 타입·주석에 「이행 스위치이며, 이행 완료 시에 삭제한다」는 것을 명시한다
- barrel의 alias(`InterviewScreenV2` → 실체 `InterviewScreenV1STT`)는 이행의 잔해이므로 동시에 지운다
  (`src/components/contents/interview-screen/index.ts`, `src/components/contents/v2/interview-screen/index.ts`)

목표는 **V1을 지워 버전이라는 개념을 없애는 것**. 쿼리+env는 거기에 이르는 과정에서 두는 곳이다.

---

## 5. 디바이스 축 — 별도 대응이지만, 설계에 반영할 제약

디바이스 축의 폐지는 별도 대응으로 한다(결정 로그 참조).
다만 `[]`화 시점에 아래를 지키면, 나중의 분리가 「어느 컴포넌트를 반환할지」만의 차분이 된다.

### (a) 변환표는 `[]`화만 해도 12개 → 1개가 된다

현재의 185행은 「버전 × 씬」의 직적을 하나씩 정규식으로 작성하고 있기 때문이다.
경로가 `/interview/{pv}/{scene}/...`로 통일되면 범용 규칙 1개로 접을 수 있다:

```
/interview/{pv}/{scene}/...  →  /interview/{pv}/mobile/{scene}/...
```

`EXCLUDED_PATHS`도 불필요해진다. **디바이스 축을 폐지하지 않아도 변환표 문제의 대부분은 풀리므로**, 다시 작성하는 것은 한 번으로 끝난다.

### (b) page는 「해석」만 하게 한다. 화면 선택은 컴포넌트 계층에 둔다

```tsx
export default async function InterviewPage({ params, searchParams }) {
  const { promptVersion, sceneType, sessionId } = await resolveInterviewRoute(params, searchParams);
  const session = await getInterviewSession(sessionId);
  return <InterviewScreen target={{ sceneType, companyCode, version: promptVersion }} {...session} />;
}
```

현재 page.tsx가 「어느 컴포넌트를 import하는가」로 구현을 정하고 있는
(`InterviewComponent = sttVersion !== null ? STT : VAD`를 40곳에 복사) 것을, 선택 로직을 한 곳으로 모은다.

### (c) layout을 먼저 통합해 둔다 ← 실제의 장애물

| Provider | 현재 두는 곳 |
|---|---|
| `AudioContextProvider` + `validateSessionAndCookie()` | 각 트리의 루트 4개(`interview` / `v0` / `v2` / `v3`)에 동일한 내용이 복사 |
| `MediaStreamProvider` | **씬별 layout에 개별 기술(약 30곳)** |
| `mobile-root` 클래스 | mobile layout에 개별 기술 |

`/interview/[promptVersion]/layout.tsx` 1개로 집약하면, 디바이스 축을 접을 때 layout을 손댈 필요가 없어진다
(`MediaStreamProvider`는 PC/SP 공통이므로, 위로 올리면 디바이스와 무관해진다).

`mobile-root`는 내용이 `@apply typography-body14regular`뿐이므로(`src/app/globals.css:12`),
컴포넌트 측의 wrapper로 옮기는 것은 쉽다. 장애물이 되지 않는다.

### (d) 디바이스 판정의 이전처 — 먼저 결론을 내 둔다

접을 때는 판정이 middleware(redirect) → page(분기)로 옮겨 간다. 여기에 **캐시의 함정**이 있다.

- 현황: URL이 다르므로, CDN / Next의 Full Route Cache가 PC용 HTML을 SP에 내려 주는 일은 없다
- 접은 후: 동일 URL에서 HTML이 바뀌므로, **동적 렌더링 강제나 Vary 관리가 필수**.
  빠뜨리면 「SP에 PC 화면이 전송되는」 사고가 된다

**이 리스크가, 동시에 하지 않는다는 판단의 근거.** 설계상으로는 「접을 때는 동적 렌더링이 전제」라고 정해 둔다.

판정 재료는 UA만으로는 부족하다(iPadOS / iPhone의 데스크톱 모드는 UA로 판별이 불가능해 `client_device` cookie를 병용).
cookie는 Server Component에서도 읽을 수 있으므로 이전 자체는 가능하지만, **cookie가 아직 기록되지 않은 첫 접근의 동작**은 이전 전에 검증이 필요하다.

---

## 6. 부수적으로 발견된 결함(정적 해석 기반·실기기 확인 필요)

**`/v3/interview/mobile/trial/[sessionId]`에 `MediaStreamProvider`가 없다.**

- `src/app/v3/interview/mobile/` 하위에 layout이 있는 것은 `focused/[type]`뿐이고, `trial`에는 없다
- 부모는 `src/app/v3/interview/layout.tsx`(`AudioContextProvider`만)
- `MobileInterviewScreen`은 `use-screen-recording.hook.ts:31`과 `use-speech-to-text.hook.ts`에서
  `useMediaStream()`을 참조하며, Context 기본값은 `userStream: null`
- `src/middleware/mobile-interview-redirect.ts`는 `/v3/interview/trial` → `/v3/interview/mobile/trial`로 redirect한다

→ **이 라우트를 사용하는 모집이 있으면 SP에서 녹화와 STT가 동작하지 않는다.**
다른 mobile 라우트(버전 표기 없음 / v0 / v2 / v3 focused)는 모두 `MediaStreamProvider`를 가지므로,
v3에서 trial을 복사할 때 layout만 누락된 형태.

§5(c)의 layout 통합은, 이런 종류의 누락을 구조적으로 일으킬 수 없게 하는 변경이기도 하다.

---

## 7. 통합한 바람직한 형태

> **2026-09-10 갱신.** promptVersion을 env에 두는 결정에 따라 이 절을 다시 썼다.
> 09-08판은 `/interview/[promptVersion]/[sceneType]/[sessionId]`를 최종 형태로 하고 있었다(경위는 §9).

```
/interview/<sceneType>/[sessionId]
/interview/custom/[companyCode]/[sessionId]
```

| 축 | 둘 곳 |
|---|---|
| promptVersion | **env(`NEXT_PUBLIC_PROMPT_VER`, 배포 단위. 쿼리 덮어쓰기 없음)** |
| sceneType | 경로(현행의 정적 디렉터리를 유지) |
| companyCode | 경로(custom일 때만) |
| 디바이스 | 라우트 내에서 분기(별도 대응. §5) |
| AP | 라우트 내에서 분기(Route Plan으로 이미 판정 가능) |
| 컴포넌트 버전 | 미결(§4) |
| STT / TTS | 쿼리 + env(현상 유지) |

- **버전 디렉터리 `/v0` `/v2` `/v3`는 폐지한다.** `[sessionId]`를 가진 page는 40개 → 21개, layout은 15개 줄어든다
- `<sceneType>`의 동적 세그먼트화는 하지 않는다. URL은 운영 DB의 데이터이고, 씬 이름과 씬 코드가 1 대 1이 아니므로(`trial-career` → `trial_changing`) 이행 비용에 편익이 맞지 않는다
- `thank-you` / `result`는 promptVersion을 갖지 않는 별개 리소스이므로 대상 외

---

## 8. 이행 순서와 제약

> **2026-09-10 갱신.** env화에 따라 순서를 다시 썼다. 구현 TODO는
> [`plan/2026/20260910-interview-route-prompt-version-env.md`](../../plan/2026/20260910-interview-route-prompt-version-env.md)에 둔다.

1. **env reader** — `src/types/prompt-version.ts`를 추가하고, `/interview` 하위의 비 custom page가 env를 읽는다(기본값 `v1` = 동작 불변)
2. **infra** — 6개 배포 단위에 `_NEXT_PUBLIC_PROMPT_VER`을 추가. `cloudbuild/web.yaml`의 참조가 배포 브랜치에 반영된 후 apply
3. **service1** — `questions.config.ts`의 30건을 버전 표기 없는 라우트로 + env `v3` → `src/app/v3` 삭제
4. **service2** — `/interview/selected` 신설 + `rewrites` → `/v2/interview/selected` 삭제
5. **entry** — company1 사내 12모집과 company3 1모집의 DB 행을 이행 → `src/app/v0` 삭제
6. **컴포넌트 버전** — 결착 후에 `/v2/interview/{custom,ap/custom,mobile}`을 삭제
7. **디바이스 축** — 라우트를 접는다(동적 렌더링 전제)
8. **논점 3 Phase 2** — backend에 `companyCode` 추가, 어댑터 삭제

### 최대의 제약 — 라우트는 운영 DB의 데이터

`prisma/schema.prisma:124`의 `jobs.interview_url`이 자유 문자열이며,
해석 순서는 Cookie → Job → Env(`NEXT_PUBLIC_INTERVIEW_URL`) → Default(`INTERVIEW_URL_DEFAULT = '/interview/trial'`, `src/libs/interview-config.ts:21`).
**라우트 경로는 코드가 아니라 데이터**이며, 모집별로 운영 DB에 들어 있다.

- 이행 시에는 `redirects`가 아니라 **`rewrites`**를 사용한다(이력을 더럽히지 않는다. 종료 화면에서 popstate 관련 사고 이력이 있기 때문)
- DB 측은 seed가 적용되지 않으므로 직접 UPDATE가 필요
- rewrite가 있으면 DB 이행을 서두르지 않아도 된다

### 기타 제약

- `src/e2e/`가 URL을 직접 작성하고 있으므로(예: `/interview/mobile/trial-part-time`), E2E의 추종이 필요
- `sceneType`의 allowlist는 `InterviewRequestModelSceneTypeEnum`(`src/types/typescript-axios/api.ts:1744`~, 60종 이상)이 진실의 원천

---

## 9. 논점: promptVersion을 경로에 낼 것인가, env에 둘 것인가(2026-09-08 결정의 교체)

**배경**

09-08은 「promptVersion은 리소스의 동일성 그 자체이며, 운영자가 실행 시에 전환하는 스위치가 아니다」
라는 이유로 경로(`[promptVersion]`)에 두기로 정했다.

그 후 「버전 관리는 인프라 측이 갖게 하고, 버전 디렉터리는 삭제한다」는 방침이 제시되어 재검토했다.
판단 재료로서 이용 실태를 실데이터로 조사한 결과, 다음이 확정되었다
([이용 실태 조사](../../research/2026/20260910-interview-route-version-usage.md)).

- 가동 중인 배포 단위는 6개(entry dev/stg/prod, service1 prod, service2 prod/stg). service3 / service4는 폐지 완료
- entry 운영은 1개 Cloud Run 서비스에 약 130개 기업이 동거하며, 기업별 호스트·경로·backend는 존재하지 않는다
- **모집 단위로 「프롬프트 버전」을 나누고 있는 운영 모집은 company1 사내 12건뿐**. 실고객이 사용하는 `/v2`는 모두 `custom` 형식이며, `promptVersion`에는 기업 코드가 들어간다(env의 영향을 받지 않는다)
- `/v3`는 service1 전용(`questions.config.ts`의 30건). entry 운영에서는 2025-11 이후 0건

**선택지**

| 안 | 평가 |
|---|---|
| 경로(`[promptVersion]`, 09-08 결정) | ✗ 버전 디렉터리는 접을 수 있지만, 버전이라는 축이 URL에 계속 남는다. allowlist와 rewrites의 유지 비용이 든다 |
| 쿼리 ?? env ?? 기본값 | △ 모집 단위 전환(`jobs.interview_url`에 `?prompt_ver=v2`)을 유지할 수 있고, 스키마 변경도 불필요. 단 버전의 출처가 2계통으로 늘어난다 |
| **env만** | ◎ 버전 관리가 배포 단위로 일원화된다. 전환·롤백 경로가 하나가 된다 |
| DB 컬럼(`jobs.prompt_version`) 신설 | ✗ 의미는 명확해지지만, 모집 단위 전환이 실운용에서 쓰이지 않으므로(사내 12건뿐) 투자에 걸맞지 않다 |

**결정**

**env만(`NEXT_PUBLIC_PROMPT_VER`). 쿼리 덮어쓰기는 두지 않는다.** 1배포 단위 = 1버전으로 통일한다. 결정일 2026-09-10.

**이유**

- 버전의 롤아웃은 배포 단위의 작업이며, `_NEXT_PUBLIC_STT_VER` / `_NEXT_PUBLIC_TTS_VER`과 같은 운영에 올라간다
- 모집 단위 전환을 버려도 잃는 것이 작다(실적은 사내 테스트 모집뿐)
- 쿼리 덮어쓰기를 두면 「env와 DB 중 어느 쪽이 적용되는지」를 매번 쫓아야 하는 일이 남는다. 버전의 출처를 하나로 고정하는 편이 조사 비용이 내려간다
- 기각한 「쿼리 ?? env」는, 모집 단위 전환이 필요해진 시점에 재검토한다(§4.1의 전제로서 설계 문서에 명기했다)

**귀결(감수하는 비용)**

- 운영에서 1모집만 먼저 새 버전을 시험할 수는 없다. 새 버전 검증은 dev / stg의 배포 단위로 한다
- 버전 전환은 빌드 + 배포를 동반한다. 롤백도 재배포
- 신규 substitution 1개 추가는 6개 단위에서 18개 파일·24곳. `cloudbuild/web.yaml`의 참조가 배포 브랜치에 반영된 후 apply해야 하는 순서 제약이 있다

---

## 참조

- `src/middleware.ts:100-125` — matcher(`/v0` `/v2` `/v3`를 개별 등록)
- `src/middleware/mobile-interview-redirect.ts` — allowlist + 변환표(185행)
- `src/libs/interview-config.ts` — interviewUrl / interviewScene의 해석 순서
- `prisma/schema.prisma:123-124` — `interview_scene` / `interview_url`
- `src/types/typescript-axios/api.ts:1693,1744` — `promptVersion` / `InterviewRequestModelSceneTypeEnum`
- `src/types/stt-version.ts` — 쿼리+env reader의 기존 패턴
- `src/types/dialogue-request-type.ts` — `companyCode?`를 받아 줄 곳
- `src/utils/company-custom-helper.ts:337` — `'company8_v2'`
- `src/components/contents/interview-screen/index.ts` — 구 명명 alias
- `src/app/globals.css:12` — `mobile-root`
