# 운영 web 에러 대량 발생 조사

- **발생 환경**: 운영 / `app2-entry-prod`(project: `app2-entry-interview-prod`)
- **대상 서비스**: Cloud Run `web-entry-interview-production`(지원자 프런트)
- **보고**: 「운영에서 대량의 에러가 나고 있다」(사용자 보고 2026-06-07)
- **조사 시작**: 2026-06-07 19:33 JST
- **상태**: Phase 1~3 완료 / ★리뷰① 통과(MediaPipe WASM 크래시를 추적하기로 결정) → ★리뷰②(원인·수정 방침) 대기

---

## §1. 로그 집약(Phase 1)

### 취득 조건
- 로그: `web`(Cloud Run `web-entry-interview-production`), `severity>=ERROR`
- 당일 시간대: 2026-06-07 16:30–19:34 JST → **199건**
- 비교 시간대(전날 같은 시각): 2026-06-06 16:30–19:34 JST → **59건**
- 원본 로그:
  - 당일 `.claude/logs/20260607193407_app2-entry-prod_web.json`
  - 전날 `.claude/logs/20260607193552_app2-entry-prod_web.json`

### 확정 사실
1. **당일 에러는 전날 같은 시간대의 약 3.4배(199 vs 59). 명확한 스파이크.**
2. **직근 배포는 2026-06-04(rev 00311). 당일 배포는 없음** → 신규 릴리스에 기인한 회귀가 아니다.
3. 에러의 시계열은 16:30–19:33에 걸쳐 연속 발생. 단발 배포 시점의 스파이크가 아니다.
4. action-log 에러의 **97/103건이 company `company20`**(`company20_intern` 인턴 면접)에 집중. 전날 company20은 13건.
   → **company20의 면접 이벤트로 인한 동시 접속 증가가 스파이크의 주원인**.

### 에러 종류별 내역(당일 / 전날)

| 종류 | 당일 | 전날 | 구분 |
|---|---|---|---|
| Requested device not found(디바이스 미검출) | 27 | 4 | 환경 노이즈(트래픽 비례) |
| Permission denied by system(권한 거부) | 15 | 0 | 환경 노이즈 |
| The request is not allowed by the user agent…(권한 거부) | 6 | 0 | 환경 노이즈 |
| Could not start video source / Device in use / Timeout | 15 | 3 | 환경 노이즈(카메라 경합) |
| NotAuthorizedException: Incorrect username or password | 63 | 18 | 환경 노이즈(로그인 실패) |
| **memory access out of bounds(WASM)** | **7** | **0** | ★신규·실해 |
| **Aborted(native code called abort())(WASM)** | **7** | **0** | ★신규·실해 |
| **Aborted(Module.arguments…)(WASM)** | **2** | **0** | ★신규·실해 |
| **createImageBitmap … width is 0** | **3** | **0** | ★신규·실해(같은 계통) |
| Uncaught React error #419 | 10 | 1 | 관찰 필요 |
| Loading chunk 1217 failed / chunk 취득 실패 | 2 | 0 | 경미(오래된 탭) |
| Failed to find Server Action "x"(세대 불일치) | 2 | 0 | 경미(오래된 탭) |

### ★신규 실해 시그널: MediaPipe selfie_segmentation WASM 크래시
- **16건**(어제 0건). 모두 면접 화면 `/interview/custom/company20_intern/{session}`에서 발생.
- 스택 트레이스의 발생원은 외부 CDN:
  `cdn.jsdelivr.net/npm/@mediapipe/selfie_segmentation@0.1/selfie_segmentation_solution_simd_wasm_bin.wasm`
  → 앱의 **가상 배경(selfie segmentation)** 기능.
- 영향: **면접 세션 8개 / 지원자 약 7명**(Chrome·Edge / Windows·macOS, PC 환경).
- `createImageBitmap … width is 0`(3건)도 같은 MediaPipe의 `onResults` 콜백에서 나온 것으로 같은 계통.
- **사실로서**: 이 WASM은 외부 CDN에서 **부동 버전 `@0.1`**로 로드되고 있다(patch 업데이트로 앱을 수정하지 않아도 동작이 바뀔 수 있는 구성). ※원인 단정은 Phase 3.

### React #419(10건 / 전날 1건)
- path: `/interview-setup/enter-name-with-applicant-id`(4), `/interview-setup/select-interviewer`(2), 면접 화면(4). 모두 company20 / Chrome.
- Suspense 관련 에러. 트래픽 증가로 표면화했을 가능성. 추가 조사 필요.

---

## §2. 영향 범위 정리(리뷰용)

- **「대량의 에러」의 주원인**: company `company20`(company20_intern)의 면접 이벤트에 의한 트래픽 증가.
  디바이스 권한·로그인 실패 등 **환경에 좌우되는 노이즈가 건수에 비례해 늘어난 것**이며, 코드에 기인한 신규 버그가 아니다.
- **코드/의존성에 기인해 새로 발생하고 있는 실해**:
  1. **MediaPipe selfie_segmentation WASM 크래시(16건, 면접 화면, 지원자 약 7명)** ← 최우선으로 추적해야 함
  2. React #419(10건) ← 차순위

---

## §3. 다음 액션

- [ ] ★사용자 리뷰①: 위의 영향 범위 인식이 맞는지, 어느 시그널을 우선할지 확인
- [x] Phase 2: log-collector로 MediaPipe WASM 크래시 대표 세션의 상세 로그·타임라인 구축 → 완료(§5 참조)
- [x] Phase 3: code-researcher로 가상 배경/MediaPipe 로드 지점(CDN `@0.1` 지정 지점)과 React #419 해당 코드 특정

---

## §4. 코드 조사 결과(Phase 3)

### §4.1 해당 코드 지점

#### (A) CDN URL / 버전 지정

| 파일 | 행 | 내용 |
|---|---|---|
| `src/components/shared/video-box/video-box.tsx:307` | 307 | `locateFile: (file) => \`https://cdn.jsdelivr.net/npm/@mediapipe/selfie_segmentation@0.1/${file}\`` |
| `src/components/shared/video-box-without-vad/video-box-without-vad.tsx:217` | 217 | 위와 같음 |
| `src/utils/browser-info.ts:958` | 958 | 진단용 테스트 URL(`selfie_segmentation.binarypb`의 HEAD 접근)에서도 `@0.1`을 사용 |

**버전 지정의 사실**:
- `package.json`의 npm 의존성: `"@mediapipe/selfie_segmentation": "^0.1.1675465747"` — `^`로 패치 업데이트를 허용하지만, npm install 시 고정됨(package-lock.json에 `0.1.1675465747`로 고정).
- CDN URL: `@0.1`이라는 **메이저.마이너만 지정**(patch 번호 없음). npm 레지스트리에는 `0.1.*` 계열 버전이 총 4개(`0.1.1632777926`, `0.1.1657300547`, `0.1.1671057942`, `0.1.1675465747`) 존재한다. CDN의 `@0.1` 지정은 jsdelivr가 최신 `0.1.*` 패치로 라우팅하는 부동 지정이 되므로, **앱을 수정하지 않아도 CDN 쪽 콘텐츠가 바뀔 수 있다**.

#### (B) SelfieSegmentation을 사용하는 컴포넌트·hook

| 파일 | 행 | 역할 |
|---|---|---|
| `src/components/shared/video-box/video-box.tsx:306-444` | 306–444 | `useEffect` 안에서 `SelfieSegmentation`을 생성·Camera를 기동·`onResults` 콜백 설정. VAD 있는 버전. |
| `src/components/shared/video-box-without-vad/video-box-without-vad.tsx:216-326` | 216–326 | 같은 구조의 VAD 없는 버전. |

두 컴포넌트의 `blurBackground` prop 기본값은 `true`(가상 배경 ON이 기본).

#### (C) `onResults` 콜백과 `createImageBitmap` 사용 지점

`createImageBitmap`은 `onResults` 콜백 안에서 직접 호출되지 않지만, MediaPipe WASM이 `results.image`를 생성하는 내부 처리가 `createImageBitmap`을 사용한다. 에러 `Failed to execute 'createImageBitmap' on 'Window': The image source's width is 0.`는 `onResults` 콜백으로의 입력(`results.image`)이 폭 0인 상태로 전달될 때 WASM 내부에서 발생한다.

- `video-box.tsx:364-375`: `results.image` / `results.segmentationMask`의 null 체크, 그리고 `sourceWidth <= 0` 가드는 **구현되어 있음**.
- 다만 이 가드들은 `onResults` 콜백 내부(앱 쪽)에 도달한 뒤의 이야기이며, **WASM이 `results.image`를 생성하기 전 단계에서의 크래시(`memory access out of bounds` / `Aborted`)를 막는 수단은 아니다**.

#### (D) WASM 크래시 시 에러 핸들링 유무

| 파일 | 행 | 내용 |
|---|---|---|
| `video-box.tsx:336-341` | 336–341 | `selfieSegmentationRef.current.send({ image: videoElement })`를 try/catch로 감싸 에러를 `console.error`로 기록할 뿐. WASM abort 예외가 여기서 포착되면 **면접 화면은 계속된다**. |
| `video-box-without-vad.tsx:233` | 233 | `send()` 호출에 **try/catch 없음**. WASM abort가 throw되면 `onFrame` async 함수 안에서 포착되지 않아 Camera 루프가 붕괴할 가능성 있음. |
| 프로젝트 전체 | — | React `ErrorBoundary` 컴포넌트는 존재하지 않는다(`grep`으로 히트 없음). |

**fallback(가상 배경 OFF로 자동 전환)은 구현되어 있지 않다**. WASM이 abort하면 `blurBackground=true` 상태 그대로 컴포넌트가 남아, 영상이 표시되지 않는 상태(canvas만 있고 video는 `hidden`)가 될 수 있다.

### §4.2 영향 범위

#### 호출 체인(면접 화면 `/interview/custom/company20_intern/{session}`의 경우)

```
src/app/interview/custom/[company]/[sessionId]/page.tsx
  → InterviewScreenV1VAD (src/components/contents/interview-screen/v1/vad/interview-screen.tsx:807)
      → InterviewVideoBox (src/components/features/interview-video-box/interview-video-box.tsx:113)
          blurBackground 기본값 true(호출하는 쪽에서 미지정)
          → VideoBox (src/components/shared/video-box/video-box.tsx:306)
              SelfieSegmentation({ locateFile: @0.1 CDN })
```

#### VideoBox / VideoBoxWithoutVad 호출부 목록

| 파일 | 컴포넌트 | blurBackground |
|---|---|---|
| `src/components/features/interview-video-box/interview-video-box.tsx:113` | `InterviewVideoBox` | 기본값 `true`(prop으로 넘기지 않는 한 ON) |
| `src/components/features/interview-video-box-without-vad/interview-video-box-without-vad.tsx:107` | `InterviewVideoBoxWithoutVad` | 기본값 `true` |
| `src/components/contents/interview-setup/camera-check/camera-check.tsx:200` | 카메라 확인 화면 | 미지정 → 기본값 `true` |
| `src/components/contents/interview-setup/mic-check/mic-check.tsx` | 마이크 확인 화면 | 확인 필요 |
| `src/components/contents/interview-screen/v1/vad/interview-screen.tsx:807` | v1 VAD 면접 화면 | 미지정 → `true` |
| `src/components/contents/interview-screen/components/video-box-manager.tsx:41` | VideoBoxManager(v2) | isMobile=false일 때 → 기본값 `true`, isMobile=true일 때 → `false` |
| `src/components/contents/interview-screen/components/video-box-vad-manager.tsx:46` | VideoBoxVADManager(v2) | 미지정 → `true` |
| `src/components/contents/presentation-screen/presentation-screen.tsx` | 프레젠테이션 화면 | 확인 필요 |
| `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx` | 모바일 면접 화면 | 확인 필요 |
| `src/components/contents/tutorial-screen/tutorial-screen.tsx` | 튜토리얼 | 확인 필요 |

#### 파급되는 기능

- **가상 배경 ON이 기본**이므로, company20_intern 이외의 모든 면접 세션(데스크톱)도 동일한 CDN URL `@0.1`을 사용하고 있다.
- `InterviewVideoBoxWithoutVad`를 경유해 `video-box-without-vad.tsx`의 `send()`를 호출하는 경로(VideoBoxManager)에는 **try/catch가 없으므로**, WASM abort가 발생했을 때의 부작용이 더 클 가능성이 있다.
- camera-check 화면(`/interview-setup/camera-check`)에서도 같은 CDN URL의 WASM이 로드된다.

---

## §5. 타임라인(Phase 2 / log-collector)

### §5.1 참조한 로그 소스

- **증상 카테고리**: 프런트엔드 런타임 크래시(WASM)
- **취득 카테고리**: `web`(action-log, severity 필터 없음), `api`(면접 지속 확인)

### §5.2 사용한 쿼리

```bash
# 기존 캐시 재사용(Phase 1에서 취득 완료, severity>=ERROR)
# .claude/logs/20260607193407_app2-entry-prod_web.json

# session 570ae340 / user 66662629: web 로그(severity 필터 없음)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-06-07T07:29:00+00:00" "2026-06-07T08:29:00+00:00" \
  'jsonPayload.user_id="08fd844e-89d4-4c63-a968-b378838c6548"'

# session b8d2dce3 / user 79920bb0: web 로그(severity 필터 없음)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-06-07T09:56:00+00:00" "2026-06-07T10:56:00+00:00" \
  'jsonPayload.user_id="a8239b2f-3b82-4bb8-a950-bcdbe943bb78"'

# api 로그(WASM 크래시 시간대의 면접 지속 확인)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-06-07T07:59:00+00:00" "2026-06-07T08:01:00+00:00"
```

### §5.3 원본 로그 파일(가공 없음)

- [캐시 재사용: 1건 / 신규 취득: 3건]
- `.claude/logs/20260607193407_app2-entry-prod_web.json`(199건, severity>=ERROR, 기존 캐시)
- `.claude/logs/20260607194050_app2-entry-prod_web.json`(1000건, user=66662629, UTC 07:46–08:25)
- `.claude/logs/20260607194053_app2-entry-prod_web.json`(38건, user=79920bb0, UTC 10:22–10:28)
- `.claude/logs/20260607194204_app2-entry-prod_api.json`(1000건, UTC 07:59–08:01, 필터 없음)

※ api 로그는 textPayload 형식이라 jsonPayload에 session_id / user_id가 없어 세션 단위로 좁힐 수 없다. 크래시 시간대의 전 세션이 섞인 로그를 참조.
※ 아래 §5.4는 관련 엔트리만 추출·정리한 것. 다른 관점으로 다시 추출할 때는 원본 로그를 재참조할 것(재취득 불필요).

### §5.4 추출 타임라인(이 인시던트 관련 엔트리만)

**추출 기준**:
- user_id = `66662629`(session `570ae340`) 및 `79920bb0`(session `b8d2dce3`)
- 각 크래시 발생 시각의 전후 30분
- 제외: 헬스 체크, 대상 외 사용자, vh-dialogue-event의 대량 건수는 건수로 묶어 기재

**건수**: web 원본 로그 1038건 → 대표 이벤트 추출(vh-dialogue-event는 건수만 기록)

---

#### 세션 A: `737b01e5-267b-4816-a50a-e629436943f9`

- **지원자**: user `66662629`
- **브라우저/OS**: Edge 148.0.0.0 / Windows 10/11(GPU: AMD Radeon, D3D11)

| 시각 (JST) | 시각 (UTC) | 소스 | 이벤트 | 비고 |
|---|---|---|---|---|
| 16:46:54 | 07:46:54 | BE | `/interview-setup/config-check` → `/browser-check` → `/camera-check` | 셋업 시작(3화면 연속) |
| 16:52:12 | 07:52:12 | BE | `/interview-setup/mic-check` | |
| 16:53:07 | 07:53:07 | BE | `/interview-setup/speaker-check` | |
| 16:55:13 | 07:55:13 | BE | `/interview-setup/select-interviewer` | 면접관 선택(1회차) |
| 16:58:28~16:59:34 | 07:58:28~07:59:34 | BE | `/select-interviewer` → `/speaker-check` → `/mic-check` → `/speaker-check` → `/select-interviewer` | 면접관 선택·확인 화면을 여러 번 오감 |
| 16:59:36 | 07:59:36 | BE | `/interview/custom/company20_intern` | 면접 화면으로 전환 |
| 16:59:37 | 07:59:37 | BE | `/interview/custom/company20_intern/check-job-state` | 잡 상태 확인 |
| **16:59:43.918** | **07:59:43.918** | **BE** | `/interview/custom/company20_intern/570ae340-...` | **면접 화면 로드** |
| **16:59:45.253** | **07:59:45.253** | **BE** | **ERROR: `RuntimeError: memory access out of bounds`** | **WASM 크래시(1번째), 면접 로드로부터 약 1.3초 후** |
| **16:59:45.273** | **07:59:45.273** | **BE** | **ERROR: `Aborted(native code called abort())`** | **WASM 크래시(2번째), 1번째로부터 20ms 후** |
| 16:59:49 | 07:59:49 | BE | `vh-dialogue-event` x2 | **크래시 4초 후에도 VH 응답 이벤트 지속** |
| 17:00:09~17:10:05 | 08:00:09~08:10:05 | BE | `vh-dialogue-event` 지속(976건/1000건) | 면접의 VH 대화가 계속 진행 중 |
| **17:10:28** | **08:10:28** | **BE** | `/interview-results/submission/570ae340-...` | **면접 결과 제출 페이지로 전환(면접 완료)** |
| 17:10:45 | 08:10:45 | BE | `/interview-setup/camera-check` | 같은 사용자가 다시 셋업 시작 |
| 17:14:36~17:14:50 | 08:14:36~08:14:50 | BE | `/mic-check` → `/speaker-check` → `/select-interviewer` → `/company20_intern` → `/check-job-state` | 2회차 셋업 |
| **17:14:50** | **08:14:50** | **BE** | `/interview/custom/company20_intern/b959bf0a-...` | **2회차 면접 세션(다른 세션 ID) 시작** |
| 17:14:50~17:25:22 | 08:14:50~08:25:22 | BE | `vh-dialogue-event` 지속(b959bf0a 세션) | 2회차 면접도 정상 진행. WASM 크래시 없음 |

**api 로그(UTC 07:59~08:01, 크래시 전후)**:

| 시각 (UTC) | 소스 | 엔드포인트 | 상태 코드 | 레이턴시 |
|---|---|---|---|---|
| 07:59:00 | BE | `interview_response` | 200 | 1.7s |
| 07:59:00 | BE | `synthesize_speech` | 200 | 71ms |
| 07:59:01~08:01:00 | BE | `interview_response`, `synthesize_speech`, `tokenize_text` 각 여러 건 | 모두 200 | 정상 범위 |

(api 로그는 세션이 섞여 있어 해당 세션 특정은 불가. WASM 크래시 전후 시간대에 api 쪽 5xx / 타임아웃은 확인되지 않음)

---

#### 세션 B: `b45f382a-c80b-4df2-a321-ea33c4db782a`

- **지원자**: user `79920bb0`
- **브라우저/OS**: Chrome 148.0.0.0 / macOS 10.15.7(GPU: Apple M4, Metal)

| 시각 (JST) | 시각 (UTC) | 소스 | 이벤트 | 비고 |
|---|---|---|---|---|
| 19:22:26 | 10:22:26 | BE | `/`(루트) → `/not-found` | 첫 접속(URL 해석 에러) |
| 19:24:27 | 10:24:27 | BE | `/` | 재접속 |
| 19:25:52 | 10:25:52 | BE | `/interview-setup/enter-name-with-applicant-id` | 이름 입력 |
| 19:26:00 | 10:26:00 | BE | `/config-check` → `/browser-check` → `/camera-check` | 셋업 시작(3화면 연속) |
| 19:26:03 | 10:26:03 | BE | `/interview-setup/select-interviewer` | 면접관 선택 |
| 19:26:04 | 10:26:04 | BE | `/interview/custom/company20_intern` | 면접 화면으로 전환 |
| 19:26:05 | 10:26:05 | BE | `/interview/custom/company20_intern/check-job-state` | 잡 상태 확인 |
| **19:26:07.121** | **10:26:07.121** | **BE** | `/interview/custom/company20_intern/b8d2dce3-...` | **면접 화면 로드** |
| **19:26:07.571** | **10:26:07.571** | **BE** | **ERROR: `RuntimeError: memory access out of bounds`** | **WASM 크래시(1번째), 면접 로드로부터 약 450ms 후** |
| **19:26:07.578** | **10:26:07.578** | **BE** | **ERROR: `Aborted(native code called abort())`** | **WASM 크래시(2번째), 1번째로부터 7ms 후** |
| 19:26:08 | 10:26:08 | BE | `vh-dialogue-event` x2 | **크래시 약 1초 후에도 VH 응답 이벤트 지속** |
| 19:26:28~19:26:38 | 10:26:28~10:26:38 | BE | `vh-dialogue-event` 총 20건 | 면접의 VH 대화가 지속 |
| **19:26:44.225** | **10:26:44.225** | **BE** | `exit-confirm-click`(면접 화면) | **지원자가 종료 버튼을 클릭** |
| **19:26:44.378** | **10:26:44.378** | **BE** | `/interview-results/submission/b8d2dce3-...` | **면접 결과 제출 페이지로 전환(면접 완료)** |
| 19:28:31 | 10:28:31 | BE | `/` | 세션 종료 |

### §5.5 영향의 심각도(로그에서 읽어 낼 수 있는 사실)

#### 면접 지속 가능 여부

| 세션 | 크래시 후의 VH 응답 | 면접 화면에서 이탈한 방법 | 결과 |
|---|---|---|---|
| `570ae340`(Edge/Windows) | 크래시 4초 후에 `vh-dialogue-event` 재개, 이후 976건 지속(약 10분간) | `/interview-results/submission/`으로 전환 | **면접 완료** |
| `b8d2dce3`(Chrome/macOS) | 크래시 1초 후에 `vh-dialogue-event` 재개, 총 20건 지속(약 37초간) | `exit-confirm-click` → `/interview-results/submission/`으로 전환 | **면접 완료** |

- 두 세션 모두 WASM 크래시 후에도 `vh-dialogue-event`가 지속되고, `/interview-results/submission/`으로 정상 전환되었다.
- api 쪽(크래시 시간대)에 5xx / 타임아웃은 확인되지 않았다.
- session `570ae340`의 user는 면접 완료 후 다시 셋업해 2회차 면접(session `b959bf0a`)을 실시했다. 2회차에는 WASM 크래시 로그가 기록되지 않았다.

#### 면접 지속에 관한 로그상의 불확정 요소

- `vh-dialogue-event`의 지속이 「가상 배경 없이 면접이 이어졌다」를 나타내는지, 「가상 배경 ON 상태에서 canvas만 갱신되고 있었다」인지는 web 로그만으로는 구분할 수 없다(FE console 필요).
- session B(`b8d2dce3`)는 면접 소요 시간이 37초로 짧다(19:26:07 면접 시작 → 19:26:44 종료 버튼). 크래시가 면접 경험에 영향을 주었을 가능성이 있으나, 로그로는 단정할 수 없다.

---

## §6. 원인 분석과 수정 방침(Phase 3 / 리뷰②용)

### §6.1 사실 정리
- MediaPipe `selfie_segmentation`(가상 배경)의 WASM이, 면접 화면 로드 **450ms~1.3초 후(첫 프레임 처리 시)** 에 `memory access out of bounds` → 직후 `Aborted(native code called abort())`로 연속 크래시.
- WASM은 외부 CDN `cdn.jsdelivr.net/.../@mediapipe/selfie_segmentation@0.1/`에서 **부동 버전 `@0.1`**로 로드(`video-box.tsx:307`, `video-box-without-vad.tsx:217`). npm 의존성은 `0.1.1675465747`로 고정이지만 CDN URL은 patch가 부동.
- `blurBackground`는 데스크톱 면접에서 기본 ON → 모든 데스크톱 면접이 같은 CDN/WASM에 의존.
- 에러 핸들링: `video-box.tsx`는 `send()`를 try/catch(console.error만, fallback 없음). `video-box-without-vad.tsx`는 **try/catch 없음**. 가상 배경 OFF로의 자동 fallback·ErrorBoundary는 **모두 미구현**.
- 심각도(로그 사실): 대표 2세션 모두 **면접은 완료**, VH 대화 지속, api 5xx 없음 → 전면 다운이 아니라 **가상 배경의 기능 저하**일 가능성이 높다. 다만 영상이 표시되고 있었는지는 web 로그만으로는 단정 불가.

### §6.2 「당일 급증」의 설명 후보(단정하지 않음)
- (a) company20의 높은 동시 접속 때문에, 특정 브라우저 버전(Chrome/Edge 148–149)·GPU/드라이버 조합에서 WASM이 불안정해져 발생 확률이 표면화했다.
- (b) CDN `@0.1` 부동 지정 때문에 CDN 배포물이 바뀌었을 가능성(다만 현시점에서 npm `0.1.*` 최신 = 고정 버전과 일치하며, 변화는 미확인).
- → 어느 쪽도 당일 배포 없이 급증한 사실과 모순되지 않는다. 확정하려면 FE console / 환경별 재현이 필요.

### §6.3 수정 방침 후보
1. **페일 세이프(권장·최소 diff)**: WASM abort가 치명적이 되지 않게 한다. `video-box-without-vad.tsx`의 `send()`에 try/catch를 추가하고, 두 컴포넌트에서 abort 감지 시 `blurBackground`를 OFF로 해 **원본 카메라 영상으로 자동 fallback**. 지원자 경험을 보장(원인에 의존하지 않고 효과가 있음).
2. **CDN 버전 고정(방어·낮은 리스크)**: `@0.1` → npm lock과 같은 `@0.1.1675465747`로 고정(2~3곳). CDN 쪽의 예고 없는 변화 리스크를 제거하고 동작을 재현 가능하게 한다.
3. **WASM 셀프 호스팅**: jsdelivr 의존을 없애고 `public/`에서 배포. 외부 CDN 의존을 배제(diff 큼).
4. **근본 원인 심층 조사 우선**: 환경별 재현·MediaPipe 버전 업데이트/`@mediapipe/tasks-vision` 이전을 검토(공수 큼).

권장은 **1 + 2 병용**(지원자 영향을 즉시 지혈하면서 부동 의존 위험 요소를 없앤다. 낮은 리스크·최소 diff).

### §6.4 추가 사실: 브라우저의 「STATUS_BREAKPOINT」 크래시 페이지(사용자 보고)

- 지원자/보고에서 「**이 페이지에 문제가 있습니다**」, 「**Error code: STATUS_BREAKPOINT**」(Chrome/Edge의 "Aw, Snap!" 상당)가 나타나고 있다.
- `STATUS_BREAKPOINT`(`0x80000003` = `EXCEPTION_BREAKPOINT`) = 프로세스가 `abort()`/트랩 명령으로 강제 정지했음을 나타내는 코드.
- 이번 건 로그의 **`Aborted(native code called abort())`**와 일치. MediaPipe WASM이 `memory access out of bounds` → Emscripten `abort()` → **렌더러 프로세스가 트랩 → 탭째 크래시**, 라는 연쇄가 **브라우저 수준에서 나타난 것**.

#### 심각도 판정의 수정(§5.5 / §6.1을 덮어쓰는 중요한 사실)
- 같은 WASM 불안정성에서 **두 가지 결말**이 나오고 있다:
  1. **소프트**: JS가 포착·보고할 수 있고 면접이 지속(= action-log에 남은 16건. 샘플 2세션은 이 유형으로 완주).
  2. **하드**: 렌더러째 트랩되어 **STATUS_BREAKPOINT로 탭이 죽음(면접 화면째 다운)**.
- **하드 크래시는 web action-log에 남지 않는다**(프로세스가 죽은 뒤에는 에러를 전송하는 JS가 동작할 수 없다).
  → **16건은 「살아남은 분량」뿐. STATUS_BREAKPOINT로 죽은 지원자는 로그상 보이지 않으며, 실제 피해는 16건보다 클 가능성이 높다.**

#### 수정 방침에 미치는 영향
- §6.3 안 1(try/catch + 가상 배경 OFF fallback)은 **소프트형에는 유효하지만, 하드 크래시(STATUS_BREAKPOINT)는 막지 못한다**(JS 실행 전에 프로세스가 죽음).
- 하드 크래시까지 멈추려면 「위험한 WASM을 main 스레드에서 실행하지 않는」 방향이 필요:
  - WASM/모델의 버전 고정(§6.3 안 2)·셀프 호스팅(§6.3 안 3)으로 배포물을 검증된 정상 버전에 고정
  - segmentation을 **Web Worker / OffscreenCanvas로 격리**해 크래시를 워커의 죽음에 가둔다(메인 탭을 끌어들이지 않음)
  - 불안정한 환경에서는 **가상 배경을 기본 OFF**로 한다

### §6.5 크래시 16건의 환경 내역(근본 원인의 단서)

| 브라우저/버전 | OS | 건수 |
|---|---|---|
| Chrome 149 | Windows 10/11 | 8 |
| Edge 149 | Windows 10/11 | 2 |
| Edge 148 | Windows 10/11 | 2 |
| Chrome 148 | Windows 10/11 | 2 |
| Chrome 148 | macOS 10.15.7 | 2 |

GPU: Intel Iris Xe 10 / NVIDIA RTX5070 2 / Apple M4 2 / AMD Radeon 2(분산).

- **Chromium 148–149(최신 버전)에 집중**. GPU는 4개 벤더에 분산 → 특정 GPU의 버그가 아니라, **최근의 Chromium 업데이트가 방아쇠**일 가능성이 높다.
- 이는 「CDN 배포물의 변화」보다 「**브라우저 쪽의 동작 변화**」를 시사 → §6.3 안 2(CDN 고정) 단독으로는 지혈이 다 되지 않을 가능성. fallback 병용 + 환경별 근본 원인 지속 조사의 가치가 높다.

---

## §7. 확정 수정 방침(리뷰② 승인: 즉시 지혈 = CDN 고정 + fallback)

### A. MediaPipe CDN 버전 고정(중복 상수화 포함)
- 현재 `@mediapipe/selfie_segmentation@0.1`(부동)이 3곳에 하드코딩 중복:
  - `src/components/shared/video-box/video-box.tsx:307`
  - `src/components/shared/video-box-without-vad/video-box-without-vad.tsx:217`
  - `src/utils/browser-info.ts:958`
- → CDN 베이스 URL(**고정 버전 `@0.1.1675465747`**, package-lock과 일치)을 **한 곳의 상수**로 집약해 3곳에서 참조한다(CLAUDE.md 「설정과 로직 분리」, 「중복 정의 금지」, 「의존 방향 types←libs←components」를 따른다. `src/utils/`(libs)와 `src/components/` 양쪽에서 참조하므로 `src/types/` 등 최하층에 상수를 정의).
  - 예: `MEDIAPIPE_SELFIE_SEGMENTATION_CDN_BASE = 'https://cdn.jsdelivr.net/npm/@mediapipe/selfie_segmentation@0.1.1675465747'`

### B. 소프트 실패 시의 fallback(가상 배경 OFF → 원본 카메라 영상)
- `video-box-without-vad.tsx:233`의 `send()`에 try/catch를 추가(현재 없음. `video-box.tsx:336-342`와 같은 패턴).
- 두 컴포넌트: WASM 전송/초기화가 JS에서 포착 가능한 형태로 실패하면 `hasSegmentationError` 등의 state를 세우고, **가상 배경 처리를 멈춰 원본 카메라 영상(video 요소)을 표시**한다. canvas 검은 화면/무표시를 회피.
- ⚠️ 주기: 이것은 **소프트 실패(JS 포착 가능) 전용 구제책**. 하드 크래시(STATUS_BREAKPOINT=렌더러째 트랩)는 JS로 포착할 수 없어 이번 수정으로는 멈추지 않는다. 하드 크래시 대책은 근본 원인(Chromium 버전 기인) 조사의 지속 과제.

### C. 테스트(회귀, TDD 선행)
- CDN URL이 고정 버전을 가리키고 부동 `@0.1`을 포함하지 않는 것을 assert(가장 중요·쉬움).
- 가능하면 send() 실패 시 fallback state가 서는 것을 검증.

### D. 병행: 근본 원인의 지속 조사(이번 PR에는 포함하지 않음)
- Chromium 148–149 / MediaPipe selfie_segmentation의 알려진 issue 조사, 워커 격리 or 기본 OFF의 필요 여부 판단.
