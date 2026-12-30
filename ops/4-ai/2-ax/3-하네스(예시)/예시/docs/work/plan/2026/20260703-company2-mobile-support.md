# company2(company2) 스마트폰 대응 구현 작업 기록

작성일: 2026-07-03
최종 갱신: 2026-07-03
상태: 구현 완료(Phase 1~4)·PR 분할 완료·실기기 QA 대기

## 구현 결과 요약

Phase 1~4의 구현은 완료. release-strategy 스킬에 따라 영향 범위와 리스크 수준이 다른 3개의 PR로 분할했다(company2 전용 말단 표시 컴포넌트만 건드리는 리포트·착지 화면은 저위험, 공유 코드인 middleware / `interview-screen-mobile.tsx`를 건드리는 튜토리얼은 중위험이므로 개별로 QA한다).

| Phase | PR | 내용 |
|---|---|---|
| 1·2 | 튜토리얼 면접의 모바일 대응(PR) | middleware에 `/interview/tutorial`의 모바일 리다이렉트 추가, 모바일용 생성 페이지 신설, `sceneType` 수정, `MobileInterviewScreen`에 `isTutorialMode` 추가(녹화·분석 생략, 전용 모달, 이동처 분기) |
| 3 | 리포트의 모바일 대응(PR) | `feedback-custom-report-company2.tsx`를 단일 컬럼화 + iframe lazy화 |
| 4 | 착지 화면의 소폭 수정(PR) | `custom-result/company2/result.tsx`에 좌우 padding·버튼 flex-wrap 추가 |

전체 테스트 134파일/1389건 통과(기존 skip 2파일/16건 제외), type-check/lint는 변경 파일에 오류 없음(기존의 무관한 선행 오류 제외). Phase 5의 실기기 확인(iOS Safari/Android Chrome)은 미실시이며 QA 환경에서 확인이 필요.

## 개요

- **목적**: company2(companyCode: `company2`, 신입 AI 면접) 1개사에 한정해 지원자용 플로의 스마트폰 대응을 실현한다
- **스코프**: 튜토리얼 면접(`/interview/tutorial`)의 모바일 동선·화면, 커스텀 피드백 리포트, 면접 종료 착지 화면. **company7 등 다른 회사로의 일반화는 하지 않는다**
- **전제**: dev 환경의 채용 공고 `company2-limit-2`는 `enableSmartphoneSupport: true`를 설정 완료(`prisma/seeds/development/data/jobs.json:1933`). middleware의 전 페이지 통과(`mobile-redirect.ts`)는 이 플래그로 이미 작동한다
- company2의 채용 공고 설정(`prisma/seeds/development/data/jobs.json:1918-1943`):
  - `interviewScene: "student"` / `interviewUrl: "/interview/custom/company2?stt=1"`
  - `interviewEndUrl: "/interview-results/custom/company2"` / `interviewSetupUrl: "/interview-setup/tutorial/enter-name"`(튜토리얼 플로 사용)
  - `interviewLimit: 2` / `enableTutorial: false`(※배선되지 않은 플래그. 튜토리얼 발동은 `interviewSetupUrl` 직접 기재 + `CUSTOM_COMPANIES_CONFIG` 하드코딩에 의한다)

## 현황 조사 결과

### 지난번 전사 횡단 조사에서의 정정(중요)

1. **"커스텀 피드백 리포트(company2)는 fluid라서 문제없음"은 오류**. `feedback-custom-report-company2.tsx:65-102`는 2컬럼 레이아웃이고, 오른쪽 컬럼에 **`w-96`(384px) 고정 YouTube 동영상 사이드바**(`:85`)가 있다. 브레이크포인트가 전혀 없어 375px 단말에서는 왼쪽 컬럼(`flex-1`)이 짓눌리고 가로 오버플로가 발생한다. **모바일 대응 수정이 필요**
2. tutorial-screen의 `w-96` 채팅 사이드바(`tutorial-screen.tsx:658-662`)는 `isChatSidebarVisible(companyCode)`로 가드되어 있고, **company2는 `chat-sidebar: false`라서 표시되지 않는다**(`src/utils/company-custom-helper.ts:79-87`). 사이드바 자체는 company2 모바일 대응의 장애물이 아니다(그 밖의 고정 레이아웃은 남는다)
3. mobile-interview-redirect의 처리는 rewrite가 아니라 **`NextResponse.redirect`**(`src/utils/url-helper.ts:16-24`의 `redirectWithQueryParams`). 동작 이해의 정정(설계에는 영향 없음)

### 사실 목록(file:line)

**미들웨어**
- `src/middleware/mobile-redirect.ts:22-25, 69-78` — env `ENABLE_SMARTPHONE_SUPPORT=true` 또는 job의 `enableSmartphoneSupport === true`이면 전 페이지 통과. 지난번 조사대로 문제없음
- `src/middleware/mobile-redirect.ts:15-16` — `/interview-setup/tutorial/enter-name`은 EXCLUDED_PATHS에 등록 완료(미로그인 첫 착지에서도 튕기지 않는다)
- `src/middleware/mobile-interview-redirect.ts:6-18` — EXCLUDED_PATHS(=모바일 리다이렉트 대상)에 **`/interview/tutorial`이 포함되지 않는다**. `/interview/custom/`은 `:9`에 포함되며 `:111-116`에서 `/interview/mobile/custom/{company}`로 리다이렉트된다(실전 면접은 기존 메커니즘으로 모바일 대응 완료)
- `src/middleware/mobile-interview-redirect.ts:83-86` — env가 false이면 job 단위의 `enableSmartphoneSupport`를 API로 확인(`:44-74`). **company2 한정 활성화는 이 per-job 게이트로 담보된다**

**튜토리얼 면접(PC 고정 레이아웃)**
- `src/app/interview/tutorial/page.tsx:10-13` — uuid를 생성해 `/interview/tutorial/{sessionId}`로 리다이렉트(생성 페이지)
- `src/app/interview/tutorial/[sessionId]/page.tsx:35-36` — `TutorialScreen`을 `sceneType="tutorial"`로 렌더링
- `src/components/contents/tutorial-screen/tutorial-screen.tsx`의 고정 레이아웃:
  - `:578` 루트 `h-screen w-full`(브레이크포인트 없음)
  - `:587` `flex h-[calc(100vh-64px)] gap-3 p-6 pt-[10px]`(PC를 전제한 여백·높이)
  - `:631-635` 경과 시간 표시 `absolute right-4 top-4`
  - `:645-655` 본인 영상 `absolute bottom-[14px] right-2` + `InterviewVideoBox`(**PC용 VAD 버전**. 모바일 면접 화면은 `InterviewVideoBoxWithoutVad`를 사용)
  - `:658-662` `w-96` 채팅 사이드바(company2는 비표시, 앞에서 설명)
- 튜토리얼 특유의 동작(모바일 버전에서도 이어받아야 하는 차이):
  - `:134-137` 녹화 비활성(`isRecordingDisabled = true`의 더미 값, chunk upload 없음)
  - `:541-545` 종료 시에는 `interviewConfig.interviewUrl`(=실전 면접)로 이동(`useInterviewConfig` 경유)
  - `:676-689` `TutorialExitConfirmModal` / `TutorialCompletionModal`(완료→실전 면접 시작, 취소→`/interview-setup/camera-check`)
  - `:681-685` `ResumeInterviewConfirmModal`(연속 무발화 시 재개 확인)

**모바일용 튜토리얼 라우트(기능 불능·미참조)**
- `src/app/interview/mobile/tutorial/[sessionId]/page.tsx:37-38` — **`MobileInterviewScreen`을 `sceneType="trial"`로 렌더링**하고 있어 튜토리얼로 기능하지 않는다(지난번 조사대로). 게다가 `MobileInterviewScreen`은 녹화·리포트 생성·`interviewEndUrl` 이동을 수행하므로 sceneType 변경만으로는 불충분(후술)
- 이 라우트로 가는 동선은 grep상 0건(middleware에도 navigation에도 없음). 생성 페이지 `/interview/mobile/tutorial/page.tsx`도 존재하지 않는다
- `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx` — **tutorial 관련 분기는 전혀 없음**(grep 0건). 지난번 조사대로
  - `:135-145, 219-225` 사용자 영상 녹화 + chunk 업로드가 항상 활성(`StartRecordingModal` :700-709)
  - `:549-557` 종료 시 `updateFinishType` + `requestFeedbackAnalytics()`(리포트 생성 트리거)를 반드시 실행
  - `:560-574` 완료 후에는 `${interviewEndUrl}/${sessionId}`로 이동(`:725-733` `CompletionModal`)
  - `:638` 루트는 `h-svh w-screen`의 모바일 레이아웃, `:686` `InterviewVideoBoxWithoutVad`
  - `ResumeInterviewConfirmModal`(연속 무발화→재개)은 존재하지 않는다(모바일 버전의 기존 사양)

**셋업 플로(튜토리얼용) — 반응형 대응 완료로 문제없음**
- 플로: `enter-name`(`isTutorialMode=true`, `src/app/interview-setup/tutorial/enter-name/page.tsx:8`)→ `enter-name-form.tsx:142` → `tutorial/config-check`(`page.tsx:15`에서 `tutorial/browser-check`로)→ `browser-check.tsx:223` → `tutorial/camera-check` → `camera-check.tsx:133` → `tutorial/select-interviewer` → `select-interviewer.tsx:78-80`에서 **`/interview/tutorial`로 이동**
- 각 화면은 `md:` 브레이크포인트 구현 완료: `enter-name.tsx:47-49` / `select-interviewer.tsx:145-146,181-182` / `camera-check.tsx:182,205` / `browser-check.tsx:249`(`w-full` + `md:w-[552px]` 패턴)
- entry 서비스의 경우: `/interview/mobile/custom/[company]/page.tsx:14-15` → `check-job-state` 경유. 모바일 버전 `check-job-state` 페이지도 구현 완료(`src/app/interview/mobile/custom/[company]/check-job-state/page.tsx`). 횟수 제한 모달에서 취소하면 `tutorial/select-interviewer`로 돌아가는 분기 있음(`check-job-state.tsx:75-79`)

**커스텀 피드백 리포트(수정 필요)**
- 라우트: `/feedback-report/custom/[company]/[sessionId]`(`src/app/feedback-report/custom/[company]/[sessionId]/page.tsx`)→ `get-company-component.ts:15-16`에서 company2 컴포넌트로 해석
- `src/components/contents/feedback-custom-report/company2/feedback-custom-report-company2.tsx`:
  - `:62` 루트 `h-screen`(안쪽 `overflow-y-auto`를 전제한 고정 높이)
  - `:65` `flex size-full gap-8` — 2컬럼을 무조건 가로로 나열
  - `:67` 왼쪽 컬럼 `flex-1 overflow-y-auto`
  - `:85` 오른쪽 컬럼 **`w-96` 고정**(YouTube 동영상 3개, iframe은 `:89` `h-40 w-full`)
  - `:78` `CompetencyExplanationReportV2`는 `maxWidth="1069px"`. 구현은 `style={{ maxWidth }}`로 상한을 지정하며 내용은 fluid(`competency-explanation-report.tsx:48`)→ 리포트 본문 자체는 문제없음
- 지원자의 진입 동선: 착지 화면의 `FeedbackReportList` → `HistoryRow`가 `window.open`으로 연다(`src/components/shared/history-row/history-row.tsx:117-120`, `generateFeedbackReportPath` → `/feedback-report/custom/company2/{sessionId}`). **모바일에서도 도달하므로 대응 필수**

**면접 종료 착지 화면(거의 문제없음·소폭 수정만)**
- 라우트: `/interview-results/custom/[company]/[sessionId]`(`page.tsx` → `custom-result/get-company-component.ts:15-16`). `interviewEndUrl`에는 모바일 면접 화면이 `/${sessionId}`를 붙여 이동한다(`interview-screen-mobile.tsx:567`)
- `src/components/contents/custom-result/company2/result.tsx`는 가운데 정렬 fluid 구현(`:265` `flex flex-col items-center`, `:274` `max-w-[520px]`, `:312` `max-w-screen-sm`)이고 고정 컬럼 없음. **큰 틀은 모바일 표시 가능**
- 소폭 수정 후보: `:274` `max-w-[520px]`와 `:312` 블록에 좌우 padding이 없음(화면 끝에 글자가 닿는다), `:291` 버튼 행 `inline-flex gap-4`에 `flex-wrap`이 없어 large 버튼 2개(「면접 다시 보기」+「설문 조사는 여기」)가 375px에서 넘칠 가능성
- `FeedbackReportList` / `HistoryRow`에 고정 폭 지정 없음(grep 확인 완료)

**커스텀 인사·음성·기타**
- company2(신입 `company2`)에 `customInterviewer`(커스텀 인사)는 **설정 없음**. `public/audios/custom/` 아래에도 `company2` 디렉터리는 없음(`company2-ap`만 존재하며 이는 AP·경력 계열로 이번 스코프 밖)→ 커스텀 음성의 모바일 대응은 불필요
- `company-custom-report/company2`·`section-custom-summary-report/company2`는 기업(채용 담당자)용 리포트로, 지원자 모바일 대응의 스코프 밖
- `src/configs/interview-forms/configs/company2-ap-*.config.ts`, `recruitment-flow` 아래의 company2 언급은 모두 `company2-ap`(AP 계열)로 스코프 밖

## TODO 관리(Phase별)

### Phase 1: 튜토리얼 면접의 모바일 동선(middleware + 라우트) — 완료(튜토리얼 PR)
- [x] `src/middleware/mobile-interview-redirect.ts`의 EXCLUDED_PATHS에 `/interview/tutorial`을 추가
- [x] 같은 파일에 리다이렉트 핸들러를 추가(bare route `/interview/tutorial` → `/interview/mobile/tutorial`. `/interview/trial`과 같은 exact-match 패턴을 채택, subpath 대응은 불필요하다고 판단)
- [x] `src/app/interview/mobile/tutorial/page.tsx`(uuid 생성 페이지)를 신규 작성
- [x] `src/app/interview/mobile/tutorial/[sessionId]/page.tsx`를 수정: `sceneType="trial"` → `"tutorial"`

### Phase 2: 모바일 튜토리얼 화면 구현 — 완료(튜토리얼 PR)
- [x] `MobileInterviewScreen`에 `isTutorialMode?: boolean`(default false)을 추가
  - [x] 녹화 생략·chunk upload effect 억제·`StartRecordingModal` 비표시
  - [x] 종료 처리 교체: `updateFinishType`/`requestFeedbackAnalytics` 생략, `TutorialCompletionModal`로 교체
  - [x] 퇴장 모달을 `TutorialExitConfirmModal`로 교체
  - [x] `useInterviewConfig`에서 `interviewUrl`을 취득
- [x] 신규 hook은 없음(기존 hook에 분기 추가만). 컴포넌트 테스트 `interview-screen-mobile.test.tsx`를 신규 추가(6케이스, isTutorialMode true/false 각 시나리오)

### Phase 3: 커스텀 피드백 리포트의 모바일 대응 — 구현 완료·실기기 확인은 미실시(리포트 PR)
- [x] `feedback-custom-report-company2.tsx`를 단일 컬럼화(모바일은 리포트→동영상 세로 쌓기, `lg:` 이상은 현행 2컬럼)
- [x] YouTube iframe에 `loading="lazy"`를 부여
- [ ] 실기기 폭(375px / 390px)에서 가로 오버플로가 없는지·리포트 표시 속도를 확인(QA 환경에서의 실기기 확인 대기)
- [ ] lazy로도 모바일 실기기에서 무거운 경우에만: facade 패턴으로의 전환을 검토(실기기 확인 결과에 따라 판단)

### Phase 4: 착지 화면의 소폭 수정 — 완료(착지 화면 PR)
- [x] `custom-result/company2/result.tsx`에 좌우 padding 추가
- [x] 버튼 행에 `flex-wrap justify-center`를 추가

### Phase 5: 검증·QA
- [ ] dev 환경 + 실기기(iOS Safari / Android Chrome)에서 E2E 플로 확인(아래 「테스트·확인 사항」)

## 구현 상세

### 변경 파일 목록

| 파일 | 변경 내용 |
|---|---|
| `src/middleware/mobile-interview-redirect.ts` | EXCLUDED_PATHS에 `/interview/tutorial` 추가 + tutorial용 리다이렉트 핸들러 추가 |
| `src/app/interview/mobile/tutorial/page.tsx` | **신규**. uuid 생성 → `/interview/mobile/tutorial/{sessionId}`로 리다이렉트 |
| `src/app/interview/mobile/tutorial/[sessionId]/page.tsx` | `sceneType="tutorial"`로 수정, `isTutorialMode`를 전달 |
| `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx` | `isTutorialMode` prop 추가(녹화·분석·완료/퇴장 모달·이동처 분기) |
| `src/components/contents/feedback-custom-report/company2/feedback-custom-report-company2.tsx` | 모바일은 단일 컬럼화(동영상은 리포트 하단), iframe에 `loading="lazy"` 부여 |
| `src/components/contents/custom-result/company2/result.tsx` | 좌우 padding / flex-wrap 소폭 수정 |

### 구현 방침·코드 예시

**방침 의사 결정: 모바일 튜토리얼 화면은 `MobileInterviewScreen`의 props 분기로 구현한다(새 contents는 만들지 않는다)**
- PC는 `TutorialScreen`(`interview-screen`을 복사해 파생)이 별도 contents로 존재하지만, 모바일에서 같은 방식을 택하면 `interview-screen-mobile.tsx`(755행)를 거의 통째로 복제하게 되어 STT/상태 머신의 버그 수정이 이중 유지보수가 된다(STT 복구 설계 PR #4680 등 향후 수정이 들어가는 영역)
- 모바일 화면은 company2에서는 채팅 사이드바도 없고, 튜토리얼과의 차이는 "녹화 없음 / 분석 없음 / 완료·퇴장 모달과 이동처"의 4가지로 한정되므로 props 분기가 최소 차이
- 대안(`contents/tutorial-screen-mobile` 신설, PC와 대칭)은 위의 중복 비용 때문에 기각. 다만 리뷰에서 분기가 너무 많다고 판단되면 재검토

**1) middleware(`mobile-interview-redirect.ts`)**

```typescript
const EXCLUDED_PATHS = [
  '/interview/trial',
  '/interview/tutorial', // 추가(startsWith 판정. /interview/trial과는 전방 일치하지 않으므로 간섭 없음)
  ...
];

// Handle tutorial interview pages(custom 패턴 답습)
const tutorialMatch = pathname.match(/^\/interview\/tutorial(\/.*)?$/);
if (tutorialMatch) {
  const subpath = tutorialMatch[1] || '';
  return redirectWithQueryParams(`/interview/mobile/tutorial${subpath}`, req);
}
```

- 리다이렉트는 job 단위의 `enableSmartphoneSupport` 게이트(`:83-86`)를 거치므로 **company2(와 활성화한 채용 공고) 외에는 동작 불변**. PC 사용자도 `isMobileOrTabletRequest` 가드(`:34`)로 불변
- `/interview/tutorial`(생성 페이지)째로 리다이렉트하므로 모바일용 생성 페이지를 신설한다(`/interview/mobile/custom/[company]/page.tsx:11-20`의 미러. tutorial은 company 분기·check-job-state가 불필요하므로 `/interview/tutorial/page.tsx:10-13`과 같은 형태의 uuid 생성만)

**2) 모바일 튜토리얼 화면(`interview-screen-mobile.tsx`에 분기를 추가하는 요점)**

```typescript
type Props = {
  ...
  isTutorialMode?: boolean; // 추가
};

// 녹화: isTutorialMode일 때는 TutorialScreen(:134-137)과 마찬가지로 시작 완료로 취급해
// StartRecordingModal(:700-709)과 chunk upload effect(:219-225)를 생략

// 종료 처리(:549-557): isTutorialMode일 때는 updateFinishType / requestFeedbackAnalytics를 호출하지 않는다
// (호출하면 tutorial 세션에 대해 리포트 생성이 돌아 버린다)

// INTERVIEW_DONE(:725-733): CompletionModal → TutorialCompletionModal
//   onStart: pushWithQuery(interviewConfig?.interviewUrl || '/interview/trial')  // tutorial-screen.tsx:541-545와 동일
//   onCancel: pushWithQuery('/interview-setup/camera-check')
// 퇴장 확인: ExitInterviewConfirmModal → TutorialExitConfirmModal
```

- `sceneType="tutorial"` / `promptVersion="v1"`은 PC 버전 `/interview/tutorial/[sessionId]/page.tsx:36-37`과 같은 값을 page 쪽에서 전달한다(백엔드 대응은 PC에서 실적 있음)
- 튜토리얼 완료 → `interviewUrl`(`/interview/custom/company2?stt=1`)로 이동 → middleware가 기존 메커니즘으로 `/interview/mobile/custom/company2`로 유도하므로 실전 면접 쪽 추가 대응은 불필요
- PC 버전에 있는 `ResumeInterviewConfirmModal`(연속 무발화→재개)은 모바일 면접 화면에 존재하지 않으므로, 모바일 버전 튜토리얼도 기존 모바일 사양(재촉만)에 맞춘다

**3) 피드백 리포트(`feedback-custom-report-company2.tsx`)**

레이아웃 방침: **모바일은 단일 컬럼(리포트 본문 → 동영상을 페이지 하단)**. 현재 DOM 순서가 왼쪽 열(리포트)→오른쪽 열(동영상)이므로 `flex-col lg:flex-row`로만 바꾸면 동영상은 자연히 리포트 하단으로 내려간다(순서 교체는 불필요).

동영상 무게 대책: **iframe에 `loading="lazy"`를 부여**한다. YouTube embed는 iframe이 DOM에 올라가면 즉시 1MB 안팎의 JS를 읽지만, 동영상은 긴 리포트 아래에 위치하므로 lazy 지정으로 스크롤이 도달할 때까지 로딩을 0으로 만들 수 있다. 데스크톱(2컬럼)에서는 사이드바가 초기 표시 영역에 들어오므로 기존 동작 그대로.
참고로 "모바일에서는 동영상 컬럼을 CSS로 숨기는" 안은 채택하지 않음: `display:none`(`hidden lg:flex`)이어도 브라우저는 iframe의 src를 읽으므로 통신량이 줄지 않고 콘텐츠도 잃는다. lazy로도 실기기에서 무거운 경우의 차선책은 facade 패턴(섬네일 `i.ytimg.com` + 탭하면 iframe 주입)으로 하고, JS의 디바이스 조건부 렌더링에 의한 컬럼 삭제는 최후 수단.

```tsx
// :62 h-screen → min-h-svh(모바일은 페이지 전체 스크롤)
<div className="flex min-h-svh flex-col items-center bg-white pt-[24px]">
  ...
  {/* :65 모바일은 세로 쌓기(동영상은 리포트 하단), lg 이상은 현행 2컬럼 */}
  <div className="flex size-full flex-col gap-8 lg:flex-row">
    {/* :67 왼쪽 열: 모바일은 자연스러운 높이, lg에서만 내부 스크롤 */}
    <div className="flex flex-1 flex-col gap-6 p-1 lg:h-full lg:overflow-y-auto">...</div>
    {/* :85 오른쪽 열: w-96 → w-full lg:w-96 */}
    <div className="flex w-full flex-col gap-4 lg:w-96">
      {/* :89 iframe: h-40 → aspect-video(전체 폭일 때도 16:9 유지) + loading="lazy" */}
      <iframe className="aspect-video w-full" loading="lazy" ... />
```

**4) 착지 화면(`custom-result/company2/result.tsx`)**

```tsx
// :274 텍스트 블록에 px-4 추가
<div className="inline-flex w-full max-w-[520px] flex-col ... px-4">
// :291 버튼 행을 줄바꿈 가능하게
<div className="inline-flex flex-wrap items-start justify-center gap-4 px-4">
// :312 목록 블록에도 px-4(FeedbackReportList 자체에 고정 폭 없음)
```

## 테스트·확인 사항

### 개발 환경에서의 확인(dev + 실기기 iOS Safari / Android Chrome, `company2-limit-2` 채용 공고)
- [ ] `interviewSetupUrl` 착지 → enter-name → config-check → browser-check → camera-check → select-interviewer가 깨짐 없이 이동한다(기존 반응형의 회귀 확인)
- [ ] select-interviewer 완료 후 `/interview/tutorial` → `/interview/mobile/tutorial/{sessionId}`로 리다이렉트되고, **튜토리얼 인사(sceneType=tutorial)가 재생될 것**
- [ ] 튜토리얼 중에 녹화 허용 모달이 뜨지 않고 GCS로의 chunk upload가 발생하지 않을 것(DevTools 네트워크 확인)
- [ ] 튜토리얼 완료 모달 → 「면접 시작하기」로 `/interview/mobile/custom/company2/{sessionId}`의 실전 면접에 들어갈 것(`stt=1` 쿼리 유지)
- [ ] 실전 면접 완료 → `/interview-results/custom/company2/{sessionId}`가 375px에서 가로 스크롤 없이 표시되고 제출 모달 조작이 가능할 것
- [ ] 착지 화면에서 리포트를 열면 `/feedback-report/custom/company2/{sessionId}`가 단일 컬럼(리포트→동영상 순)으로 표시되고, 초기 표시 때 동영상 iframe이 로딩되지 않으며(lazy), 스크롤로 동영상 영역에 도달하면 16:9로 재생될 것
- [ ] 튜토리얼 세션이 면접 횟수(`interviewLimit: 2`)에 카운트되지 않고 리포트가 생성되지 않을 것
- [ ] **PC 회귀**: PC에서 `/interview/tutorial`이 기존대로 `TutorialScreen`을 표시할 것(middleware는 모바일 UA만 리다이렉트)

### 테스트 명령
```bash
npm run type-check && npm run lint && npm run test
npm run test -- src/middleware/  # middleware에 테스트가 있으면 tutorial 경로의 단위 테스트를 추가
```

## 주의 사항·우려점

- **PROJ-185(튜토리얼 설계 재검토)와의 충돌 가능성**: `enableTutorial`은 seeds에 존재하지만 배선되어 있지 않고, 튜토리얼 발동은 `interviewSetupUrl` 직접 기재 + `CUSTOM_COMPANIES_CONFIG.tutorial`(`company-custom-helper.ts:86`)의 하드코딩에 의존한다(설계서 `docs/design/tutorial-mode-architecture.md`). 이번 대응은 이 **기존 메커니즘 위에 얹기만** 하고 `enableTutorial`의 재배선은 하지 않는다. PROJ-185 쪽에서 메커니즘이 바뀌는 경우에도 middleware의 경로 추가와 모바일 화면 분기를 그대로 유용할 수 있는 단위로 둔다
- **company10에의 영향**: `tutorial: true`는 company10에도 설정되어 있다(`company-custom-helper.ts:273-281`). middleware / `MobileInterviewScreen` 변경은 공통 코드지만 per-job `enableSmartphoneSupport` 게이트에 의해 **company10의 동작은 불변**(활성화하는 순간 같은 경로를 탄다는 점은 인지해 둔다)
- **`MobileInterviewScreen`은 STT 복구 대응(PR #4680 계열)이 진행 중인 영역**. props 분기는 최소로 하고 상태 머신·STT 주변은 건드리지 않는다
- **프로젝트 규약**: 3계층 컴포넌트 설계(contents/features/shared)를 유지. 신규/변경 컴포넌트의 Storybook은 필수지만, 면접 화면 계열은 대대로 `.stories.tsx.disable` 운용(`interview-screen-mobile.stories.tsx.disable` 등)이므로 답습 여부는 리뷰에서 확인. 신설 hook에는 테스트 필수(`vi.fn()` 사용). 커밋 전 `npm run format` 필수
- **구현 전에 `.claude/skills/frontend`(및 middleware를 건드린다면 `nextjs-api`)의 skill을 읽을 것**(CLAUDE.md 규약)
- company1 `Modal`(TutorialCompletionModal / TutorialExitConfirmModal / 제출 계열 모달)의 모바일 폭은 실기기 확인이 필요. 모바일 면접 화면의 기존 패턴 `<div className="mx-4 md:mx-0">` 래핑(`interview-screen-mobile.tsx:701,710,726`)을 답습한다
- YouTube iframe은 모바일 회선에서의 로딩·자동 재생 제한이 있으므로 Phase 3의 실기기 확인에서 재생 가능 여부를 반드시 확인한다
- 이 문서는 dev seed(`company2-limit-2`)를 근거로 한다. **운영의 job 설정(interviewSetupUrl / interviewLimit / atsConfig)은 운영 DB에서 확인한 뒤 릴리스를 판단할 것**(seed와 실제 DB의 괴리 사례 있음: `.claude/` 지식 project_prisma_schema_db_drift)
