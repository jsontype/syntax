# 면접 계열 `[sessionId]` page의 프롬프트 버전 / 컴포넌트 버전 목록

작성일: 2026-09-08
최종 갱신: 2026-09-08
상태: 완료(조사만·구현 없음)

## 개요

`src/app/interview` / `src/app/v0/interview` / `src/app/v2` / `src/app/v3` 하위의
`[sessionId]` 세그먼트를 포함하는 `page.tsx`를 전건 뽑아내어, 각 페이지가

- LLM 프롬프트의 버전(`promptVersion` / `feedbackPromptVersion` prop)
- 실제로 렌더링되는 면접 화면 컴포넌트의 버전(import 이름과, barrel을 해석한 실체)

각각을 무엇으로 설정하고 있는지 대조한 자료.

**배경**: 라우트의 디렉터리 이름(`v0` / `v2` / `v3`)과 컴포넌트의 버전 번호가 일치하지 않아,
「이 URL은 어느 화면 구현으로 어느 프롬프트를 쓰는가」를 코드를 따라가지 않으면 알 수 없는 상태이기 때문.

대상 파일 수: **40**(그중 면접 화면 34 / 비면접 6)

### 조사 방법

```bash
# 대상 page 열거
find src/app/interview src/app/v0/interview src/app/v2 src/app/v3 \
  -path "*[[]sessionId[]]*" -name "page.tsx" | sort

# 각 페이지의 버전 정보 추출
grep -nE "promptVersion|sceneType|InterviewScreen|InterviewComponent" <page.tsx>
```

barrel(`index.ts`)을 경유하는 import는 재익스포트 대상까지 따라가 「실체」 열에 기재한다.

---

## 1. `src/app/interview/`(접두어 없음 = v1 계열 라우트)

| 라우트 | sceneType | promptVersion | feedbackPromptVersion | 컴포넌트(import 이름) | 실체 |
|---|---|---|---|---|---|
| `custom/[company]/[sessionId]` | `custom` | `{company}` | `{company}` | `InterviewScreenV1STT` / `InterviewScreenV1VAD` 전환 | `contents/interview-screen/v1/{stt,vad}` |
| `en/trial/[sessionId]` | `trial_en` | `v1` | — | V1STT / V1VAD 전환 | `contents/interview-screen/v1` |
| `focused/[type]/[sessionId]` | `{type}` | `v1` | — | V1STT / V1VAD 전환 | `contents/interview-screen/v1` |
| `trial/[sessionId]` | `trial` | `v1` | — | V1STT / V1VAD 전환 | `contents/interview-screen/v1` |
| `trial-career/[sessionId]` | `trial_changing` | `v1` | — | V1STT / V1VAD 전환 | `contents/interview-screen/v1` |
| `trial-part-time/[sessionId]` | `trial_part_time` | `v1` | — | V1STT / V1VAD 전환 | `contents/interview-screen/v1` |
| `trial-applicant/[sessionId]` | `trial_applicant` | `v1` | `trial_applicant` | V1STT / V1VAD 전환 | `contents/interview-screen/v1` |
| `tutorial/[sessionId]` | `tutorial` | `v1` | — | `TutorialScreen` | `contents/tutorial-screen` |
| `presentation/[sessionId]` | `presentation` | `v1` | — | `PresentationScreen` | `contents/presentation-screen` |
| `mobile/custom/[company]/[sessionId]` | `custom` | `{company}` | `{company}` | `MobileInterviewScreen` | `contents/interview-screen-mobile` |
| `mobile/focused/[type]/[sessionId]` | `{type}` | `v1` | — | `MobileInterviewScreen` | `contents/interview-screen-mobile` |
| `mobile/trial/[sessionId]` | `trial` | `v1` | — | `MobileInterviewScreen` | `contents/interview-screen-mobile` |
| `mobile/trial-career/[sessionId]` | `trial_changing` | `v1` | — | `MobileInterviewScreen` | `contents/interview-screen-mobile` |
| `mobile/tutorial/[sessionId]` | `tutorial` | `v1` | — | `MobileInterviewScreen` | `contents/interview-screen-mobile` |
| `mobile/trial-part-time/[sessionId]` | `trial_part_time` | `v1` | — | **`MobileApInterviewScreenV2`** | **`contents/interview-screen/v2/mobile-ap`** ⚠️ |

## 2. `src/app/v0/interview/`

| 라우트 | sceneType | promptVersion | feedbackPromptVersion | 컴포넌트(import 이름) | 실체 |
|---|---|---|---|---|---|
| `custom/[company]/[sessionId]` | `custom` | `{company}` | `{company}` | `InterviewScreenV2`(`contents/v2/interview-screen` 경유) | **`InterviewScreenV1STT`** ⚠️ 옛 명명 별칭 |
| `focused/[type]/[sessionId]` | `{type}` | `v2` | — | `InterviewScreenV2STT` / `InterviewScreenV2VAD` 전환 | `contents/interview-screen/v2/{stt,vad}` |
| `trial/[sessionId]` | `trial` | `v1` | — | V2STT / V2VAD 전환 | `contents/interview-screen/v2` ⚠️ |
| `mobile/custom/[company]/[sessionId]` | `custom` | `{company}` | `{company}` | `MobileInterviewScreen` | `contents/interview-screen-mobile`(v1 계열) |
| `mobile/trial/[sessionId]` | `trial` | `v1` | — | `MobileInterviewScreenV2` | `contents/interview-screen/v2/mobile` ⚠️ |

## 3. `src/app/v2/`

| 라우트 | sceneType | promptVersion | feedbackPromptVersion | 컴포넌트(import 이름) | 실체 |
|---|---|---|---|---|---|
| `interview/custom/[company]/[sessionId]` | `custom` | `{company}` | `{company}` | `InterviewScreenV2STT`(STT 고정) | `contents/interview-screen/v2/stt` |
| `interview/ap/custom/[company]/[sessionId]` | `custom` | `{company}` | `{company}` | `ApInterviewScreenV2` | `contents/interview-screen/v2/ap` |
| `interview/focused/[type]/[sessionId]` | `{type}` | `v2` | — | V1STT / V1VAD 전환 | `contents/interview-screen/v1` ⚠️ |
| `interview/trial/[sessionId]` | `trial` | `v2` | — | V1STT / V1VAD 전환 | `contents/interview-screen/v1` ⚠️ |
| `interview/trial-career/[sessionId]` | `trial_changing` | `v2` | — | V1STT / V1VAD 전환 | `contents/interview-screen/v1` ⚠️ |
| `interview/selected/[sessionId]` | `selected` | `v2` | — | V1STT / V1VAD 전환 | `contents/interview-screen/v1` ⚠️ |
| `interview/mobile/custom/[company]/[sessionId]` | `custom` | `{company}` | `{company}` | `MobileInterviewScreenV2` | `contents/interview-screen/v2/mobile` |
| `interview/mobile/ap/custom/[company]/[sessionId]` | `custom` | `{company}` | `{company}` | `MobileApInterviewScreenV2` | `contents/interview-screen/v2/mobile-ap` |
| `interview/mobile/ap/trial/[sessionId]` | `trial` | `v2` | — | `MobileApInterviewScreenV2` | `contents/interview-screen/v2/mobile-ap` |
| `interview/mobile/selected/[sessionId]` | `selected` | `v2` | — | `MobileInterviewScreen` | `contents/interview-screen-mobile`(v1 계열) ⚠️ |

## 4. `src/app/v3/`

| 라우트 | sceneType | promptVersion | 컴포넌트(import 이름) | 실체 |
|---|---|---|---|---|
| `interview/focused/[type]/[sessionId]` | `{type}` | `v3` | V1STT / V1VAD 전환 | `contents/interview-screen/v1` ⚠️ |
| `interview/trial/[sessionId]` | `trial` | `v3` | V1STT / V1VAD 전환 | `contents/interview-screen/v1` ⚠️ |
| `interview/mobile/focused/[type]/[sessionId]` | `{type}` | `v3` | `MobileInterviewScreen` | `contents/interview-screen-mobile`(v1 계열) |
| `interview/mobile/trial/[sessionId]` | `trial` | `v3` | `MobileInterviewScreen` | `contents/interview-screen-mobile`(v1 계열) |

## 5. 면접 화면이 아닌 `[sessionId]` page(`promptVersion` 없음)

| 라우트 | 컴포넌트 |
|---|---|
| `interview/result/[sessionId]` | `Result`（`contents/result`） |
| `interview/thank-you/[sessionId]` | `ThankYou`（`contents/thank-you`） |
| `interview/thank-you/service3/[sessionId]` | `ThankYouService3` |
| `interview/thank-you/service2/[sessionId]` | `ThankYouService2` |
| `interview/thank-you/service4/[sessionId]` | `ThankYouService4` |
| `v2/feedback-report/[sessionId]` | `FeedbackReportService1`（`contents/service1/feedback-report`） |

---

## 컴포넌트 이름 → 실체 대응표(barrel 해석)

`src/components/contents/interview-screen/index.ts` 등의 재익스포트를 해석한 결과.

| import 이름 | import 원본 | 실체 디렉터리 |
|---|---|---|
| `InterviewScreenV1VAD` | `contents/interview-screen` / `.../v1` | `contents/interview-screen/v1/vad` |
| `InterviewScreenV1STT` | `contents/interview-screen` / `.../v1` | `contents/interview-screen/v1/stt` |
| `InterviewScreenV2VAD` | `contents/interview-screen` / `.../v2` | `contents/interview-screen/v2/vad` |
| `InterviewScreenV2STT` | `contents/interview-screen` / `.../v2/stt` | `contents/interview-screen/v2/stt` |
| `ApInterviewScreenV2` | `contents/interview-screen/v2/ap` | `contents/interview-screen/v2/ap` |
| `MobileInterviewScreenV2` | `contents/interview-screen/v2/mobile` | `contents/interview-screen/v2/mobile` |
| `MobileApInterviewScreenV2` | `contents/interview-screen/v2/mobile-ap` | `contents/interview-screen/v2/mobile-ap` |
| `MobileInterviewScreen` | `contents/interview-screen-mobile` | `contents/interview-screen-mobile`(v1 계열·독립 구현) |
| **`InterviewScreen`** | `contents/interview-screen` | **`InterviewScreenV1VAD`의 별칭** |
| **`InterviewScreenV2`** | `contents/interview-screen` | **`InterviewScreenV1STT`의 별칭**(옛 명명 규칙) |
| **`InterviewScreenV2`** | `contents/v2/interview-screen` | **`InterviewScreenV1STT`의 별칭**(하위 호환용 재익스포트) |

barrel 쪽에도 「하위 호환성을 위한 별칭」「※옛 명명 규칙」이라는 주석이 남아 있다.

---

## 알게 된 점·주의점

### 1. 디렉터리의 `v0` / `v2` / `v3`는 「프롬프트 버전」이지 「컴포넌트 버전」이 아니다

`v2/` `v3/` 하위의 `trial` / `trial-career` / `focused` / `selected`는 `promptVersion`만
`v2` / `v3`로 올렸고, 렌더링은 **V1 컴포넌트** 그대로다.
반대로 `v0/`는 접두어 없는 것보다 새로운 V2 컴포넌트를 사용하는 곳이 있어, 번호와 실태가 역전되어 있다.

### 2. 최대의 함정: `v0/interview/custom/[company]/[sessionId]`

`InterviewScreenV2`라는 이름으로 import하고 있지만,
`contents/v2/interview-screen/index.ts`가
`export { InterviewScreenV1STT as InterviewScreenV2 }`를 하고 있을 뿐이며, **실체는 V1 STT**.
import 이름만 보고 「v2 컴포넌트」라고 판단하면 틀린다.

### 3. `custom` 계열의 `promptVersion`은 버전 문자열이 아니라 기업 코드

`custom` 계열 라우트는 `promptVersion={company}` / `feedbackPromptVersion={company}`를 넘긴다.
`v1` `v2` `v3` 같은 버전 값이 들어가는 것은 비 custom 라우트뿐이다.

`feedbackPromptVersion`을 명시적으로 넘기는 것은 custom 계열 8개 라우트와
`interview/trial-applicant`(`"trial_applicant"`)뿐이며, 그 외에는 미지정.

### 4. STT / VAD 전환은 거의 모든 페이지에서 `stt_version` 쿼리에 의존

PC 계열은 공통으로 다음 패턴이다:

```ts
const sttVersion = readSttVersionFromServerSearchParams(searchParams); // or Client 버전
const InterviewComponent = sttVersion !== null ? InterviewScreenV1STT : InterviewScreenV1VAD;
```

예외:
- `v2/interview/custom/[company]` … `InterviewScreenV2STT` 고정(VAD 분기 없음)
- 모바일 계열(`interview-screen-mobile` / `v2/mobile` / `v2/mobile-ap`)… 내부에서 `vttMode: 'stt'` 고정

### 5. Server Component / Client Component가 혼재

세션 정보의 취득 경로가 2계통 병존한다.

| 취득 경로 | 해당 |
|---|---|
| `'use client'` + `useInterviewSession(sessionId)` 훅 | 접두어 없는 `interview/`의 14개 라우트, `v0/interview/custom/[company]`, `v0/interview/mobile/custom/[company]` |
| Server Component + `await getInterviewSession(sessionId)` | `interview/mobile/trial-part-time`, `v0`의 나머지 3개 라우트, `v2/` `v3/`의 전 라우트 |

접두어 없는 `interview/` 하위에서도 `mobile/trial-part-time`만 Server Component이고,
`v0/` 하위는 custom 계열 2건만 Client Component인 들쭉날쭉한 상태.

### 6. 단발성 예외 라우트

- `interview/mobile/trial-part-time` … 접두어 없는 디렉터리인데 `MobileApInterviewScreenV2`(v2 계열 AP 화면)를 사용
- `v0/interview/trial` … `promptVersion="v1"`인데 컴포넌트는 V2
- `v0/interview/mobile/trial` … `promptVersion="v1"`인데 `MobileInterviewScreenV2`
- `v2/interview/mobile/selected` … 같은 `v2/` 하위의 다른 모바일 라우트가 `MobileInterviewScreenV2`를 쓰는데,
  이곳만 v1 계열의 `MobileInterviewScreen`

---

## 참조

- `src/components/contents/interview-screen/index.ts` — 별칭 정의(`InterviewScreen` / `InterviewScreenV2`)
- `src/components/contents/v2/interview-screen/index.ts` — 하위 호환 재익스포트
- `src/components/contents/interview-screen/v1/index.ts` / `v2/index.ts` — 버전별 barrel
- `src/types/stt-version.ts` — `readSttVersionFrom{Client,Server}SearchParams`
- `src/types/tts-version.ts` — `readTtsVersionFrom{Client,Server}SearchParams`
