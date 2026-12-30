# AI 면접 E2E 자동화 — Phase 1: 구현 계획

> **본 문서의 위치**: `20260429-ai-interview-loadtest-feasibility.md`(Phase 0: 실현 가능성 확인)의 합의 사항을 바탕으로, **초기 범위=면접 1건의 E2E 자동화(테스트 공수 절감·초기 품질 향상)**를 실현하기 위한 구현 계획과 PR을 나누는 방식을 정의한다.
> **부하 테스트(동시 1000 접속·리포트 생성 부하 관측)는 본서의 범위 밖**(후속 Phase B로 개요만 기재).
> **진행의 기본**: 로컬에서 면접 1건이 완주하는 상태를 담보 → 이후 Cloud Run Job화.

---

## 0. 진행 상황(2026-05-03 시점)

| Step | 상태 | PR |
|---|---|---|
| A-1 골격 셋업 | ✅ Done | [#3842](https://github.com/company1/app1-frontend/pull/3842)(main 머지 완료) |
| A-2 NextAuth Cookie 주입 + 입구 화면 도달 | ✅ Done | [#3844](https://github.com/company1/app1-frontend/pull/3844)(main 머지 완료) |
| 구성 정책(3계층 + 대칭 배치)의 README 반영 | ✅ Done | [#3849](https://github.com/company1/app1-frontend/pull/3849)(main 머지 완료) |
| 구현 계획 진행 상황 반영(A-1/A-2 후) | ✅ Done | [#3851](https://github.com/company1/app1-frontend/pull/3851)(main 머지 완료) |
| A-3 Setup 플로 Page Object화 + company1 3개 job 완주 | ✅ Done | [#3853](https://github.com/company1/app1-frontend/pull/3853)(main 머지 완료) |
| 구현 계획 진행 상황 반영(A-3 후) | ✅ Done | [#3854](https://github.com/company1/app1-frontend/pull/3854)(main 머지 완료) |
| A-4 음성 생성 도구(VoiceVox / Docker) | ✅ Done | [#3855](https://github.com/company1/app1-frontend/pull/3855)(main 머지 완료, 로컬에서 WAV 생성 확인 완료) |
| A-5 Chromium fake audio + 면접 화면의 발화 확인 | ✅ Done | [#3857](https://github.com/company1/app1-frontend/pull/3857)(main 머지 완료) |
| A-6 퇴실 → 착지 페이지 도달(Phase 5–6) | ✅ Done | [#3871](https://github.com/company1/app1-frontend/pull/3871)(main 머지 완료, 2026-05-02) |
| A-6a 멀티턴 플로 대응 + section-driven cursor | ✅ Done | [#3872](https://github.com/company1/app1-frontend/pull/3872)(main 머지 완료) |
| A-6 Phase 7–8(리포트 페이지 도달) | ✅ Done | 주석 처리 해제 완료(구현 계획서 정리 PR에서 다시 유효화) |
| A-7 | ⏳ Pending | — |

A-1~A-5에서 확립한 사실:

- 테스트 대상 URL: `https://app.development.app2.app0-dev.example`(`app.` 서브도메인 필수)
- 인증 Cookie: **`__Secure-next-auth.session-token`** 1개만으로 `authGuard`를 통과한다(CSRF Cookie는 GET 내비게이션에는 불필요)
- 입구 URL: `/interview-setup/enter-name?company_code=company1&job_code=company1-v1`(`company_code`/`job_code`를 query로 넘기지 않으면 middleware에서 `/not-found`로 튕긴다)
- 구성 방침: `pages/`(src/app 미러) → `flows/{default,companies}`(인수화 + seed 단위) → `specs/`(pages/flows와 대칭 배치)
- session-token은 **login 시의 job_code에 묶인다**(`validateSessionAndCookie`에서 엄밀 대조). 다른 job을 시험하려면 state.json을 다시 받아 `E2E_AUTH_JOB_CODE=<jobCode>`로 실행
- Playwright launch options에 `--use-fake-ui-for-media-stream` / `--use-fake-device-for-media-stream`을 추가해 `MediaStreamProvider`의 `getUserMedia()`를 headless에서 통과시키고 있다
- **음성 주입(A-5에서 확립)**: `--use-file-for-fake-audio-capture`는 VAD에는 도달하지만 AI 인사 중에도 루프 재생되어 Phase 1과 충돌하므로 채택하지 않는다. 대신 Web Audio API(`MediaStreamDestination`) + `getUserMedia` override의 init script로 WAV를 주입하고, AI 인사가 끝난 타이밍에 `playApplicantAudio()`를 호출하는 방식으로 확립
- **AudioContext의 autoplay 문제**: `--autoplay-policy=no-user-gesture-required`를 추가하지 않으면 `AudioContext`가 `suspended` 상태 그대로라 재생되지 않는다. A-5에서 추가 완료
- **MediaStreamTrack의 clone 필수**: setup 각 화면이 `stream.getTracks().forEach(t => t.stop())`를 호출하므로 `getUserMedia` override에서 `masterTrack.clone()`을 넘긴다. master track을 직접 넘기면 setup 종료 시 track이 `ended`가 되어 면접 화면에서 소리가 흐르지 않는다
- **Web Speech API(STT)에는 getUserMedia override가 닿지 않는다**: v1/vad의 `use-voice-to-text.hook.ts`가 `new window.SpeechRecognition()`으로 OS 기본 마이크에 직접 접속하므로, WAV 주입으로는 `onresult`가 발화하지 않는다. init script에서 `window.webkitSpeechRecognition` / `window.SpeechRecognition`을 `FakeSpeechRecognition` 스텁으로 바꾸고, `emitRecognitionResult(page, text, isFinal)`로 임의의 텍스트를 `onresult`에 흘려 넣는 방식으로 해결(`stt-injection.ts`)
- **STT 스텁의 텍스트는 voice-gen YAML에서 단일 소스화**: `src/e2e/voice-gen/sample/script-applicant-greeting.yaml`의 `- applicant:` 행을 `loadApplicantTranscript()`로 읽어 WAV와 전사를 동기화한다
- **production의 STT 선행 start**: `VH_STOPS_SPEAKING`(AI 인사 종료) callback에서 `recognition.start()`가 즉시 호출되므로, `sttStartedCount`는 Phase 2(사용자 발화 검출) 시점에 이미 1 이상이다. Phase 2.5에서는 차분 +1을 기다리지 않고 「1 이상」이면 충분
- dev 환경에서 동일 Cookie 병렬 세션이 충돌하는 것을 피하기 위해 `fullyParallel: false` / `workers: 1`
- 공통 타입은 `src/e2e/types.ts`에 모으고(`InterviewSetupQuery` / `SetupFlowOptions`), 공통 지원자 기본값은 `src/e2e/helpers/test-user.ts`의 `DEFAULT_APPLICANT`
- `flows/companies/{company}/{job}.flow.ts`는 `JOB` 상수(companyCode / jobCode / expectedInterviewUrlPattern) + `DEFAULT_APPLICANT`의 spread로 얇게 쓰는 형태로 확립
- `setup.flow.ts`의 중간 단계(camera/mic/speaker)는 `MIDDLE_STEPS` 배열에 나열해 for 루프로 처리(testing.md의 input/expected 나열 패턴 준수)
- 지원자 역 WAV: `voice-gen/sample/` 아래에 3종의 대본을 두는 운용으로 재편 완료(A-6a에서 확정)
  - `script-applicant-greeting.yaml`: 자기소개 1턴분의 긴 발화(turn 0에서 재생)
  - `script-applicant-vad-trigger.yaml`: 「次、お願いします。」(다음 부탁드립니다)만 있는 짧은 발화(turn 1+의 VAD 트리거에 돌려 써서 턴 교대의 리드 타임을 단축)
  - `script-applicant-multi-turn.yaml`: section/turns 계층 형식의 긴 대본(opening 1 + gakuchika/strength/weakness 각 6 = 총 19턴 준비)
  - 출력은 모두 mono / 16kHz / 16bit PCM. `output/`은 gitignore 처리되어 WAV는 커밋하지 않는다

---

## 1. 범위와 목적 재확인

### 1.1 초기 범위(본서)

| 항목 | 내용 |
|---|---|
| 주목적 | 초기 품질 향상(E2E 자동화를 통한 회귀 검지) |
| 부차 목적 | 후속 부하 테스트(Phase B)의 발판 만들기 |
| 대상 환경 | app2-development(프런트 `https://app.development.app2.app0-dev.example` 상정. **최종 확인 필요**) |
| 대상 화면 | 첫 경로 1개: `/interview-setup/enter-name` → `/interview/trial/[sessionId]`의 범용 플로. 최종적으로는 모든 패턴을 망라 |
| 병렬도 | 로컬 브라우저 1개만 |
| 인증 | 수동으로 취득한 NextAuth 세션 Cookie를 Playwright로 주입 |
| sessionId 공급 | 시드하지 않고 화면 플로에서 자연스럽게 발행된 것을 사용 |
| 본체 수정 | **기본적으로 0**. 막히는 곳이 나온 경우에만 최소한을 허용 |

### 1.2 범위 밖(Phase B: 후속)

- 동시 1000 접속의 수평 스케일 테스트
- 리포트 생성 부하 관측 대시보드
- VRM 렌더링 억제 옵션(본체 수정)
- 전용 디버그 API(동기 트리거 등)
- Cloud Run Jobs화(app2-gcp-infra에 배치)

> Phase B는 Phase A 완료 후에 별도 문서 `20XXXXXX-ai-interview-loadtest-phase-b.md`로 작성한다.

---

## 2. 단계적 스텝(A-1 ~ A-7)

### 2.1 스텝 전체상

| Step | 내용 | 완주 체크 | 상태 |
|---|---|---|---|
| **A-1** | 골격 셋업 | 더미 spec이 `npm run e2e`로 통과 | ✅ Done (#3842) |
| **A-2** | NextAuth Cookie 주입 헬퍼 + 입구 화면 도달 | `__Secure-next-auth.session-token` 주입으로 `authGuard`를 통과해 `/interview-setup/enter-name` URL에 도달 | ✅ Done (#3844) |
| **A-3** | Setup 플로 Page Object화 + 통과 | `enter-name → ... → select-interviewer` 답파 → `/interview/trial/[sessionId]` 도달 | ✅ Done (#3853) |
| **A-4** | 음성 생성 도구 도입(VoiceVox / Docker) | `src/e2e/voice-gen/`에서 지원자 역 WAV 생성(로컬에서 5.7MB / 185.5초 / 16kHz mono 확인 완료) | ✅ Done (#3855) |
| **A-5** | Chromium fake audio + 면접 화면의 발화 확인 | WebSocket 접속 성공 + AI 첫 발화 + 턴 교대 2~3회 관측 | ✅ Done (#3857) |
| **A-6** | 퇴실 → 리포트 화면 도달(**E2E 완주**) | 퇴실 → 리포트 생성 완료 → `feedback-report` 화면 도달 | ✅ Done(Phase 5–8 전부 유효화 완료) |
| **A-6a** | 멀티턴 플로 대응 + section-driven cursor | N턴 루프 대응, AI section 전환 관측, `is_finished`로 종료 | ✅ Done (#3872) |
| **A-7** | 시나리오 구동 + 관측 아티팩트 | JSON 시나리오 + screenshot/trace 출력. **파일 1개만 흘려 넣으면 면접 1건 E2E가 돈다** | ⏳ Pending |

### 2.2 각 스텝의 상세

#### A-1: 골격 셋업 ✅ Done (#3842)

**목적**: `src/e2e/`의 틀과 Playwright 실행 기반을 갖춘다.

**생성·변경 파일**

```
playwright.config.ts                    # 신설(testDir: './src/e2e/specs', Chromium 전용)
src/e2e/
  README.md                             # 사용법 최소판
  pages/.gitkeep
  flows/.gitkeep
  helpers/.gitkeep
  specs/smoke.spec.ts                   # 더미 spec(about:blank로 goto해 title이 비어 있는지 확인만 함)
  scenarios/.gitkeep
.gitignore                              # src/e2e/.auth/, src/e2e/test-results/, src/e2e/scenarios/local-*.json 추가
tsconfig.json                           # exclude에 "src/e2e/**" 추가
vitest.config.ts                        # exclude(기존 항목이 있으면)에 "src/e2e/**" 추가
.eslintrc.* / eslint.config.*           # 기존 규칙에 걸리지 않도록 필요하면 e2e용 override 추가
package.json
  devDependencies에 @playwright/test
  scripts에
    "e2e": "playwright test",
    "e2e:headed": "playwright test --headed",
    "e2e:install": "playwright install chromium"
```

**완주 체크**

```bash
npm run e2e:install    # 최초 1회만
npm run e2e            # smoke.spec.ts가 pass
```

**주의**:
- Next.js 빌드(`npm run build`)와 기존 유닛 테스트(`npm run test`)가 깨지지 않을 것(`tsconfig` / `vitest.config`의 exclude가 핵심).
- 본체 코드 변경은 0. `src/e2e/` 추가와 각 config의 exclude 추가만 한다.

---

#### A-2: NextAuth Cookie 주입 헬퍼 + 입구 화면 도달 ✅ Done (#3844)

**목적**: 수동으로 취득한 Cookie를 Playwright에 주입해, `/interview-setup/enter-name`에 **인증된 상태로** 도달할 수 있는 상태를 만든다.

**실제 확립 내용**(#3844 / #3849에서 확정):

- 필요한 Cookie는 `__Secure-next-auth.session-token` **1개뿐**(CSRF 계열은 GET 내비게이션에는 불필요)
- 입구 URL은 `?company_code=company1&job_code=company1-v1` 필수(query가 없으면 `/not-found`로 튕긴다)
- spec은 `specs/auth/session-injection.spec.ts`에 배치(대칭 배치 원칙에 따라 `auth/` 아래)
- `state.json.sample`을 track하고 `cp` + `value` 치환만으로 동작하는 절차를 정비

**생성·변경 파일**

```
src/e2e/helpers/
  auth.ts                               # storageState를 읽어 context.addCookies 등으로 주입하는 헬퍼
  config.ts                             # 환경 변수에서 target URL 취득
src/e2e/.auth/                          # gitignore 대상. 수동으로 취득한 state.json을 둔다
src/e2e/specs/
  setup-entry.spec.ts                   # /interview-setup/enter-name에 도달해 이름 입력란이 보이는지 확인
src/e2e/README.md                       # Cookie 취득 절차 추가
```

**Cookie 취득 절차(README에 쓸 내용)**

1. 브라우저에서 `https://app.development.app2.app0-dev.example`에 로그인
2. DevTools → Application → Cookies에서 다음을 취득:
   - `next-auth.session-token`(또는 `__Secure-next-auth.session-token`)
   - 필요에 따라 `next-auth.csrf-token`, `__Host-next-auth.csrf-token`
3. `src/e2e/.auth/state.json`을 다음 형식으로 저장(`storageState` 형식):
   ```json
   {
     "cookies": [
       { "name": "next-auth.session-token", "value": "...", "domain": "development.app2.app0-dev.example", "path": "/", "expires": -1, "httpOnly": true, "secure": true, "sameSite": "Lax" }
     ],
     "origins": []
   }
   ```
4. spec 쪽은 `test.use({ storageState: 'src/e2e/.auth/state.json' })`로 주입

**완주 체크**

```bash
npm run e2e -- src/e2e/specs/setup-entry.spec.ts --headed
# /interview-setup/enter-name에 직접 이동해, 인증 가드에 걸리지 않고 이름 입력란이 보인다
```

---

#### A-3: Setup 플로 Page Object화 + 통과 ✅ Done (#3853)

**실제 확립 내용**(#3853에서 확정):

- `pages/interview-setup/`에 page object 6개(browser-check / camera-check / mic-check / speaker-check / select-interviewer / enter-name)를 src/app과 1:1로 배치
- `flows/default/setup.flow.ts`로 범용 플로화. 중간 step은 `MIDDLE_STEPS` 배열 + for 루프로 처리(testing.md 패턴 준수)
- `flows/companies/company1/`에 3개 job의 프리셋(company1-v1 / company1-llm-v2 / company1-llm-v3). `JOB` 상수 + `DEFAULT_APPLICANT`의 spread 형식
- 공통 타입을 `src/e2e/types.ts`에 모음(`InterviewSetupQuery` / `SetupFlowOptions`)
- 공통 상수를 `src/e2e/helpers/test-user.ts`에 모음(`DEFAULT_APPLICANT`)
- `playwright.config.ts`에 fake media flag 추가(`MediaStreamProvider.getUserMedia()`를 headless 통과) + `workers: 1`(병렬 세션 충돌 회피)
- `mic-check`의 `webkitSpeechRecognition`이 막힐 우려는 **fake media flag로 해소**(본체 수정 없음)
- session-token은 login 시의 job_code에 묶이므로, `E2E_AUTH_JOB_CODE` 환경 변수로 대응하는 state.json이 지정된 경우에만 llm-v2/v3 spec을 실행하는 skip 가드를 추가
- 동작 확인: `npm run e2e`로 11 pass / 2 skip(company1-llm-v2/v3는 별도의 state.json이 필수라 skip)

**목적**: `/interview-setup/enter-name`에서 면접 화면 URL(`/interview/trial/[sessionId]`)까지 답파한다. **새 디렉터리 구조(3계층 + 대칭 배치)에 따라 구현하는** 첫 스텝.

**생성·변경 파일**

```
src/e2e/pages/interview-setup/         # src/app/interview-setup의 각 화면에 1:1
  browser-check.page.ts
  camera-check.page.ts
  mic-check.page.ts
  speaker-check.page.ts
  select-interviewer.page.ts
  enter-name.page.ts                   # 표준
  # enter-name의 다른 변형(only / with-applicant-id / 등)은 당분간 뒤로 미룸
  index.ts                             # barrel

src/e2e/flows/default/
  setup.flow.ts                        # runSetupFlow(page, { companyCode, jobCode, kanji, kana, university })

src/e2e/flows/companies/company1/  # 3개 job 전부를 A-3에서 망라
  company1-v1.flow.ts              # → /interview/trial/[sessionId](v1 프롬프트 세대)
  company1-llm-v2.flow.ts          # → /v2/interview/trial/[sessionId](Gemini v2 세대)
  company1-llm-v3.flow.ts          # → /v3/interview/trial/[sessionId](Gemini v3 세대)
  index.ts                         # 3개 flow의 barrel

src/e2e/specs/pages/interview-setup/   # pages의 단위 검증(화면 도달과 요소 표시)
  enter-name.spec.ts
  browser-check.spec.ts
  camera-check.spec.ts
  mic-check.spec.ts
  speaker-check.spec.ts
  select-interviewer.spec.ts

src/e2e/specs/flows/default/
  setup.spec.ts                        # runSetupFlow를 호출해 /interview/trial/[sessionId]에 도달

src/e2e/specs/flows/companies/company1/  # 3개 job 전부를 망라
  company1-v1.spec.ts
  company1-llm-v2.spec.ts
  company1-llm-v3.spec.ts
```

**company1의 3개 job 구조**

| Job | scene | URL |
| --- | --- | --- |
| `company1-v1` | `student` | `/interview/trial/[sessionId]` |
| `company1-llm-v2` | `student` | `/v2/interview/trial/[sessionId]` |
| `company1-llm-v3` | `student` | `/v3/interview/trial/[sessionId]` |

3개는 Setup 플로 자체가 동일하고, 최종 도달 URL이 **`/interview/trial`** / **`/v2/interview/trial`** / **`/v3/interview/trial`**로 다른 점만 있다(프롬프트 세대 차이). `flows/default/setup.flow.ts`를 호출하고 `expectedInterviewUrlPattern`만 바꾸는 형태로 코드 중복을 억제한다.

**Page Object / Flow의 설계 방침**

- Page Object는 **셀렉터와 조작**만. 본체 코드(`@/components/...`)는 import하지 않는다
- `flows/default/setup.flow.ts`는 인수(`companyCode` / `jobCode` / `expectedInterviewUrlPattern` 등)를 받아 범용적으로 동작한다
- `flows/companies/company1/*.flow.ts`는 `flows/default/setup.flow.ts`를 호출해 고정값을 넘기기만 하는 프리셋
- 대기는 `expect(locator).toBeVisible()` 계열로 작성하고 고정 sleep은 쓰지 않는다

**예상되는 막힘 지점**(Phase 0의 검증 C)

- `mic-check`의 `webkitSpeechRecognition`이 헤드리스에서 막힐 가능성 → 우선 `--headed` 모드에서 동작하는지, `language-not-supported`로 빠져 다음으로 진행할 수 있는지를 먼저 확인
- 빠지지 않는 경우에만, 본체에 최소 플래그 추가(`?loadtest=1` 등)를 A-3 안에서 예외적으로 허용할지 별도 판단(§9-3)

**완주 체크**

```bash
npm run e2e -- src/e2e/specs/flows/default/setup.spec.ts --headed
npm run e2e -- src/e2e/specs/flows/companies/company1/ --headed
# company1-v1 → /interview/trial/<sessionId>
# company1-llm-v2 → /v2/interview/trial/<sessionId>
# company1-llm-v3 → /v3/interview/trial/<sessionId>
# 어느 쪽에도 도달할 수 있는지 확인
```

---

#### A-4: 음성 생성 도구 도입(VoiceVox / Docker)✅ Done (#3855)

**목적**: fake audio로 흘려보낼 지원자 음성 WAV를 생성할 수 있는 상태로 만든다.

**실제 확립 내용**(#3855 / 로컬에서 생성 확인 완료):

- 파일 일습(9개 파일)을 `src/e2e/voice-gen/` 아래에 배치:
  - `Dockerfile` / `docker-compose.yml` / `generate.sh` / `generate.py`
  - `requirements.txt`(requests + pyyaml의 최소 의존)
  - `.dockerignore` / `.gitignore`(output/ 제외)
  - `sample/script-applicant-5min.yaml`(카스카베 츠무기 ID 8, 발화 20개 + pause 11개)
  - `README.md`
- 2단 샘플링 레이트 구성: VoiceVox 출력(24kHz) → ffmpeg로 16kHz mono 16bit PCM으로 변환
- voicevox 서비스에 `/version` curl healthcheck를 두고, generator는 `service_healthy`로 기다린다
- `--split` 모드(화자별 출력)는 생략(지원자 단독으로 충분하므로)
- app0 쪽 `interview-voice-gen`은 **참고만 하고 직접 복사는 하지 않았다**

**실측값**(로컬에서 생성):

- 출력: `src/e2e/voice-gen/output/script-applicant-5min/applicant.wav`
- 크기: **5.7 MB**
- 길이: **185.5초(약 3분 5초)**
- 포맷: **WAVE / Microsoft PCM / 16 bit / mono / 16000 Hz** ← Chromium fake audio가 요구하는 형식과 완전 일치
- 5분 분량을 노렸지만 실측 3분 남짓. Chromium은 파일 끝에서 루프 재생하므로 A-5 이후 hold_sec이 길어도 흡수된다

**실행 절차**(로컬에서 확인 완료):

```bash
# 최초 1회만(Docker Desktop이 실행 중인 상태에서)
cd src/e2e/voice-gen
./generate.sh --build                                 # Python image 빌드
./generate.sh sample/script-applicant-5min.yaml       # WAV 생성

# 검증
file output/script-applicant-5min/applicant.wav       # WAVE PCM 16bit mono 16000Hz
afplay output/script-applicant-5min/applicant.wav     # 시청(macOS)
```

**막힌 지점과 대처**(로컬에서 발생한 것):

- Docker의 디스크 용량 부족으로 apt-get install 실패 → `docker system prune -a -f --volumes`로 37GB를 확보해 회피
- 첫 build에서 pip install 중 DNS resolution 실패 → Docker Desktop 재시작으로 해소
- VoiceVox engine image는 **1.89GB**라 첫 pull에 시간이 걸린다

---

#### A-5: Chromium fake audio + 면접 화면의 발화 확인 ✅ Done (#3857)

**목적**: WAV를 Chromium에 주입해, 면접 화면에서 AI와의 턴 교대를 관측할 수 있는지 확인한다.

**실제 확립 내용**(#3857에서 확정):

당초 계획의 `--use-file-for-fake-audio-capture`는 채택하지 않았다(AI 인사 중에도 루프 재생되어 Phase 1과 충돌). 대신 Web Audio API + `getUserMedia` override의 init script 방식을 채택했다. 또한 v1/vad의 STT(Web Speech API)가 `getUserMedia` override에 닿지 않는 것이 판명되어, `FakeSpeechRecognition` 스텁을 추가해 전사 파이프라인 전체를 e2e에서 재현했다.

- `--autoplay-policy=no-user-gesture-required`를 `playwright.config.ts`의 Chromium args에 추가(AudioContext autoplay 문제 해소)
- `helpers/audio-injection.ts`(신규): `getUserMedia`를 override해 Web Audio `MediaStreamDestination` 경유로 WAV를 주입. 각 `getUserMedia` 호출에 `masterTrack.clone()`을 넘겨, setup 화면의 `stop()`이 면접 화면에 영향을 주지 않도록 분리
- `helpers/stt-injection.ts`(신규): `window.webkitSpeechRecognition` / `window.SpeechRecognition`을 `FakeSpeechRecognition` 스텁으로 교체. `emitRecognitionResult(page, text, isFinal)`로 임의의 텍스트를 `onresult`에 흘려 넣을 수 있다
- `voice-gen/sample/script-applicant-5min.yaml` → `script-applicant-greeting.yaml`로 교체(면접 1턴분의 짧은 인사 대본. STT 스텁의 텍스트와 WAV를 단일 소스화)
- `helpers/observers.ts`: STT 계열 카운터(`sttStartedCount` / `sttResultCount` / `sttSoundStartCount` / `sttSoundEndCount`) 추가
- `types.ts`: `ObserverCounters` / `InterviewFlowResult`에 STT 계열 카운터 추가. `InterviewFlowOptions`에 `applicantTranscript?: string` 추가
- `flows/default/interview.flow.ts`(신규): 4페이즈 플로
  - Phase 1: `vhStopsSpeakingCount >= 1`(AI 첫 발화 종료)
  - Phase 1.5: `playApplicantAudio()`로 WAV를 Web Audio 경유로 흘리기 시작
  - Phase 2: `userStartsSpeakingCount`가 +1(VAD가 지원자 발화를 검출)
  - Phase 2.5: `sttStartedCount >= 1`을 확인한 뒤, `emitRecognitionResult`로 중간 2회 + 최종 1회를 흘린다. 텍스트는 `script-applicant-greeting.yaml`의 `- applicant:` 행을 `loadApplicantTranscript()`로 읽어 온다
  - Phase 3: `vhStartSpeakingCount`가 +1(AI의 실제 응답 시작. speech check 통과 → LLM → TTS 도달의 증거)
  - Phase 4: `vhStopsSpeakingCount`가 +1(AI의 실제 응답 종료)
- `specs/flows/default/interview.spec.ts`(신규): `attachAudioInjection` → `attachSttInjection` → `observer.start` → `runcompany1V1Setup` → `runInterviewFlow` 순

**실측 결과**(로컬에서 `npm run e2e -- src/e2e/specs/flows/default/interview.spec.ts`):

- 테스트 시간: 약 1.1분에 통과
- `speechSufficientCount: 1`(speech check 통과), `vhStartProcessingCount: 1`(LLM 호출), `sttResultCount: 1`(전사 흘려 넣기 성공)
- 채팅 패널에 사용자 발화가 표시되는 것·AI가 실제 응답을 반환하는 것을 4페이즈로 순서 보장

**Phase 0 검증 A·B의 답 맞추기**:

| 검증 | 결과 |
|---|---|
| A. fake audio → silero VAD 발화 | ✅ Web Audio injection으로 해결. WAV를 `MediaStreamDestination` → `getUserMedia`로 흘리면 VAD가 `USER_STARTS_SPEAKING`을 발화한다 |
| B. silero VAD의 루프 재생 시 발화 | ✅ 짧은 WAV(인사만)로 바꿨기 때문에 문제없음. AI 인사 종료 후 `playApplicantAudio()`로 타이밍 제어 |

**완주 체크**

```bash
# applicant.wav 생성(미생성인 경우만)
cd src/e2e/voice-gen && ./generate.sh sample/script-applicant-greeting.yaml
# spec 실행
npm run e2e -- src/e2e/specs/flows/default/interview.spec.ts
# AI 인사 → 사용자 발화 → AI 실제 응답 시작 → AI 실제 응답 종료의 4페이즈가 통과
```

---

#### A-6: 퇴실 → 리포트 화면 도달(E2E 완주)

**목적**: 면접 1건의 전 페이즈(setup → 면접 → 퇴실 → 리포트)를 end-to-end로 완주시킨다.

---

##### A-6 제1탄: 퇴실 → 착지 페이지 도달(Phase 5–6)✅ Done (#3871, 2026-05-02 머지)

**실제 확립 내용**(#3871에서 확정):

- 계획서의 `runAiInterviewFlow` 일원화는 채택하지 않고, A-5에서 정착한 「3개 함수를 spec 쪽에서 순서대로 나열하는 스타일」을 따라 `runPostInterviewFlow`를 독립 함수로 추가
- **신규 Page Object(4개 파일)**
  - `src/e2e/pages/interview/exit-confirm-modal.page.ts`: 종료 확인 모달(waitForVisible / confirm)
  - `src/e2e/pages/interview/result.page.ts`: 착지 페이지(`/interview/result/[sessionId]`). HistoryRow의 리포트 버튼 enabled 대기 + `delayed` 판정
  - `src/e2e/pages/feedback-report/feedback-report.page.ts` + `index.ts`: 리포트 페이지(Phase 8에서 사용, 현시점에서는 호출되지 않음)
- **신규 Flow(1개 파일)**: `src/e2e/flows/default/post-interview.flow.ts`(Phase 5–6 실행, Phase 7–8은 주석 처리)
- `src/e2e/types.ts`: `PostInterviewFlowOptions` / `PostInterviewFlowResult`(`reportUrl?` 일시적으로 optional) 추가
- `src/e2e/pages/interview/trial.page.ts`: `clickExit()` 추가
- `src/e2e/flows/companies/company1/company1-v1.flow.ts`: `runcompany1V1PostInterview` 프리셋 추가
- `interview.spec.ts`: test timeout을 360s → 540s로 확장

**실측 결과**(Phase 5–6 확립 시): done 로그가 순서대로 나오며 **49.2s에 1 passed** 확인 완료.

```
[runPostInterviewFlow] Phase 5 done (exit confirmed)
[runPostInterviewFlow] Phase 6 done (landing page ready): https://.../interview/result/<sessionId>?...
```

**2026-05-03 갱신**: Phase 7(HistoryRow의 리포트 버튼 enabled 대기) / Phase 8(새 탭에서 리포트 페이지 렌더링 확인)의 주석 처리를 해제하고, `runPostInterviewFlow` 안에서 순서대로 실행하도록 되돌렸다. `PostInterviewFlowResult.reportUrl`도 optional에서 필수로 되돌려, 리포트 페이지 URL을 결과 요약에 포함해 반환한다.

---

##### A-6a: 멀티턴 플로 대응 + section-driven cursor ✅ Done (#3872, main 머지 완료)

**목적**: A-5에서 확립한 1턴 플로를 N턴으로 확장해, AI가 `/api/interview_response/`로 반환하는 `post_section`을 관측하면서 「현재 section에 대응하는 대본」을 턴마다 골라 진행할 수 있게 한다. A-6 완주(퇴실 → 리포트 도달)의 전제 인프라로 구현.

**확립 내용**(#3872):

- 대본 YAML을 **section/turns 계층 형식**으로 통일(`opening` / `gakuchika` / `strength` / `weakness`의 4섹션, 주요 section은 심층 질문 여유분을 포함해 6턴씩 준비)
- `voice-gen/parse_dialogue_csv.py`(신규): `start_dialogue.main`의 대화 로그 CSV에서 applicant 행을 추출해 YAML로 써내는 보조 스크립트
- `voice-gen/generate.py`의 YAML 파서를 section/turns 계층 형식과 플랫 형식 양쪽 대응으로
- VAD 트리거 전용의 짧은 WAV(`script-applicant-vad-trigger.yaml`)를 도입하고, turn 1+에서 돌려 써서 턴 교대의 리드 타임을 단축
- `helpers/applicant-script.ts`(신규): `loadApplicantTranscripts()`(플랫)와 `loadApplicantSections()`(계층)의 YAML 로더
- `helpers/observers.ts`: `page.on('response')`로 `/api/interview_response/`를 intercept하고, `pre_section` / `post_section` / `is_finished`를 추출하는 `SectionEvent` 추가. production 코드를 바꾸지 않고 section 전환을 관측하는 구조
- `helpers/browser-args.ts`: greeting / vad-trigger 2종 WAV의 존재 판정과 경로 취득(`hasApplicantWav` / `hasApplicantTriggerWav`)
- `flows/default/interview.flow.ts`：
  - 입력 대본의 우선순위 `applicantSections > applicantTranscripts > applicantTranscript > greeting YAML`
  - section 모드에서는 `observer.getCurrentSection()`으로 해당 plan section을 찾아 transcript를 고르는 section-driven cursor(준비한 개수를 넘으면 마지막 transcript를 재사용)
  - Phase 4 루프는 `Date.now() < phase4Deadline`으로 상한을 두고, `is_finished=true`인 마지막 턴은 grace 기간 후 navigation 경로로 빠져나간다(무한 루프 불가)
  - `applicantTranscripts`의 플랫 모드는 하위 호환으로 남긴다
- `types.ts`: `SectionEvent` / `ApplicantSection` / `InterviewFlowSectionResult` 추가. `ConsoleObserver`에 `getSectionEvents()` / `getCurrentSection()` / `isInterviewFinished()` 추가
- spec 분할: `interview-single.spec.ts`(1턴 관측) / `interview-multi.spec.ts`(section-driven N턴 관측)

**대본 갱신 절차**:

```bash
# app1-ai-backend 쪽에서 대화 로그 생성
python -m cli.local.start_dialogue.main \
  --use_ai_applicant \
  --persona-file prompt_applicant_2.yaml \
  --save-dialogue-log dialogue_log.csv

# app1-frontend 쪽에서 YAML로 변환(플랫 형식의 초안을 생성. section/turns로의 수작업 편집 필요)
python src/e2e/voice-gen/parse_dialogue_csv.py \
  /path/to/dialogue_log.csv \
  --output src/e2e/voice-gen/sample/script-applicant-multi-turn.yaml
```

---

##### A-6 제2탄: Phase 7–8(리포트 페이지 도달)✅ Done

**실시 내용**(2026-05-03):

- `post-interview.flow.ts` 내 Phase 7 / 8 블록의 주석 처리 해제
- `types.ts`의 `PostInterviewFlowResult.reportUrl`을 optional에서 필수로 되돌림
- 기존 `InterviewResultPage`(`waitForReportReady` / `isReportDelayed` / `clickReportButton`)와 `FeedbackReportPage`(`waitForReady`)는 그대로 재사용(A-6 제1탄에서 구현 완료)

**완주 체크**

```bash
npm run e2e -- src/e2e/specs/flows/default/interview-multi.spec.ts --headed
# Phase 1–8의 done 로그가 나오고, 리포트 페이지 도달까지 완주
```

---

#### A-7: 시나리오 구동 + 관측 아티팩트

**목적**: 시나리오 JSON 파일 1개 + 커맨드 1개로 면접 1건을 돌릴 수 있는 상태로 만든다. Phase B(Cloud Run화)의 발판을 만든다.

**생성·변경 파일**

```
src/e2e/runner/
  types.ts                              # Zod 스키마
  scenario-schema.json                  # 자동 생성
  load-scenario.ts                      # JSON 읽기 + Zod 검증
  run-scenario.ts                       # 시나리오 → ai-interview-flow를 1회 실행(병렬 없음)
  result.ts                             # 결과 JSON 출력(성공/실패, 각 페이즈 소요 시간, screenshot/trace 경로)
  index.ts                              # CLI 엔트리
src/e2e/scenarios/
  example.json                          # 시나리오 샘플
package.json
  scripts에 "e2e:scenario": "tsx src/e2e/runner/index.ts" 추가(또는 playwright test의 projects로 표현)
```

**시나리오 JSON 스키마(지원자 단독 모델)**

```jsonc
{
  "$schema": "./scenario-schema.json",
  "run_id": "local-2026-04-29-trial-001",
  "description": "trial 경로의 면접 1건 E2E",
  "target": {
    "base_url": "https://app.development.app2.app0-dev.example",
    "entry_path": "/interview-setup/enter-name",
    "auth_state_file": "src/e2e/.auth/state.json"
  },
  "participant": {
    "display_name": "테스트 타로",
    "audio_file": "src/e2e/voice-gen/output/script-applicant-5min/applicant.wav"
    // 이후 단계에서 gs:// URI 대응
  },
  "session": {
    "hold_sec": 300,
    "report_timeout_sec": 180
  },
  "debug": {
    "screenshot": true,
    "trace": true,
    "output_dir": "src/e2e/test-results"
  }
}
```

**완주 체크**

```bash
npm run e2e:scenario -- src/e2e/scenarios/example.json
# 면접 1건이 완주하고, test-results/에 screenshot/trace + 결과 JSON이 나온다
```

---

## 3. PR 전략

### 3.1 기본 규칙

- **1스텝 = 1 PR**을 원칙(A-1 ~ A-7로 7 PR)
- 브랜치 명명: `feature/e2e-{step}-{topic}`
  - 예: `feature/e2e-a1-skeleton`, `feature/e2e-a2-cookie-injection`, `feature/e2e-a3-setup-flow`, `feature/e2e-a4-voice-gen`, `feature/e2e-a5-fake-audio`, `feature/e2e-a6-report-arrival`, `feature/e2e-a7-scenario-driven`
- **Draft로 생성**하고, 로컬에서 `npx playwright test`가 통과한 시점에 Ready for Review
- **기존 코드를 건드리지 않는다**(`src/app/`, `src/components/`, `src/hooks/` 등). 차분은 `src/e2e/` 아래(`voice-gen/` 포함), `playwright.config.ts`, 각종 config의 exclude, `package.json`(의존·scripts 추가)뿐
- **작은 수정은 PR 1건에 하나만**. 예를 들어 mic-check의 Web Speech 막힘이 확인된 경우에만 A-3 PR에서 최소 플래그를 추가. 처음에는 건드리지 않는 방침으로 임한다
- **의존 관계는 직렬**(A-1 → A-2 → ...). 병렬 브랜치로 진행하는 것은 기본적으로 하지 않는다

### 3.2 각 PR에서 반드시 다룰 것

```markdown
## 개요
이 스텝으로 무엇이 동작하게 되는지

## 변경 내용
- 추가 파일 나열
- 수정 설정(tsconfig 등)의 이유

## 동작 확인 절차
1. `npm install`
2. (A-2 이후) NextAuth Cookie를 `src/e2e/.auth/state.json`에 저장(취득 절차는 README 참조)
3. `npm run e2e -- src/e2e/specs/<해당 spec>.spec.ts --headed`
4. 기대 결과: <어디까지 진행되는가>

## 확인 스크린샷 / 동영상
(필요에 따라)

## 다음 PR
A-x: <다음에 할 일>
```

### 3.3 머지 전략

- **main에 머지한 뒤 다음 스텝으로 진행한다**(의존이 있으므로)
- 리뷰 속도를 위해 A-1 → A-3처럼 setup 계열을 연결해 머지해도 된다(로컬에서 동작하기만 하면)
- A-7 완료 시점에 `npm run e2e:scenario -- src/e2e/scenarios/example.json` 커맨드 1개로 면접 1건 E2E가 완주하는 상태

### 3.4 보안·운용상의 주의

- **Cookie / 개인정보를 절대 커밋하지 않는다**
  - `.gitignore`：`src/e2e/.auth/`、`src/e2e/test-results/`、`src/e2e/scenarios/local-*.json`
- **WAV 파일도 커밋하지 않는다**(`.gitignore`로 제외)
- **테스트 대상 URL은 하드코딩하지 않는다**(환경 변수 + 시나리오 JSON으로 전달)
- **Cookie 유효 기한 만료 대응**: 당분간은 수동 재취득. CI화할 때 refresh 플로를 설계

---

## 4. 디렉터리 구조(최종형)

3계층으로 나누어 배치한다. 의존 방향은 일방통행: `specs/` → `flows/` → `pages/`.
`specs/`는 `pages/` `flows/`의 경로에 **대칭 배치**한다(`pages/interview/trial.page.ts`의 test는 `specs/pages/interview/trial.spec.ts`).

| 계층 | 책무 |
| --- | --- |
| `pages/` | 화면 1개의 「셀렉터 + 조작」. `src/app/`의 각 화면에 1:1 대응(assertion 없음) |
| `flows/default/` | pages를 조합한 범용 절차(`companyCode` / `jobCode` 등을 인수로 받음) |
| `flows/companies/` | seed 단위(company × job)의 고정값 프리셋. 우수 고객사의 독자적인 동작도 여기서 담보 |
| `specs/` | 테스트 케이스(assertion). `pages/` `flows/`의 경로에 대칭 배치 |

```
app1-frontend/
├── src/
│   ├── app/                            # Next.js 본체(건드리지 않음)
│   ├── components/                     # 〃
│   ├── ...                             # 〃
│   └── e2e/                            # Next.js 빌드에서는 exclude
│       ├── README.md
│       ├── pages/                      # src/app의 화면에 1:1
│       │   ├── interview-setup/
│       │   │   ├── browser-check.page.ts
│       │   │   ├── camera-check.page.ts
│       │   │   ├── mic-check.page.ts
│       │   │   ├── speaker-check.page.ts
│       │   │   ├── select-interviewer.page.ts
│       │   │   ├── enter-name.page.ts
│       │   │   ├── enter-name-only.page.ts
│       │   │   ├── enter-name-with-applicant-id.page.ts
│       │   │   ├── enter-name-with-birthday.page.ts
│       │   │   ├── enter-name-school-name.page.ts
│       │   │   └── enter-name-and-adviser.page.ts
│       │   ├── interview/
│       │   │   ├── trial.page.ts
│       │   │   ├── trial-career.page.ts
│       │   │   ├── trial-applicant.page.ts
│       │   │   ├── trial-part-time.page.ts
│       │   │   ├── custom.page.ts        # /interview/custom/[company]
│       │   │   ├── focused.page.ts
│       │   │   ├── presentation.page.ts
│       │   │   ├── tutorial.page.ts
│       │   │   ├── thank-you.page.ts
│       │   │   ├── result.page.ts
│       │   │   └── mobile/...
│       │   ├── interview-forms/
│       │   │   └── interview-forms.page.ts
│       │   └── feedback-report/
│       │       └── feedback-report.page.ts
│       ├── flows/
│       │   ├── default/                  # 범용 플로(인수화)
│       │   │   ├── setup.flow.ts
│       │   │   ├── interview.flow.ts
│       │   │   └── ai-interview.flow.ts
│       │   └── companies/                # seed 단위(company × job)
│       │       ├── company1/
│       │       │   └── company1-v1.flow.ts
│       │       ├── company2/
│       │       └── ...
│       ├── helpers/                      # 공통 유틸리티
│       │   ├── applicant-script.ts       # 지원자 대본 YAML 로더(loadApplicantSections / loadApplicantTranscripts)
│       │   ├── audio-injection.ts        # getUserMedia 덮어쓰기 + Web Audio로 WAV 주입
│       │   ├── auth.ts                   # storageState 주입
│       │   ├── browser-args.ts           # Chromium fake media 관련 실행 인수 + WAV 존재 판정
│       │   ├── config.ts                 # 베이스 URL / state.json 경로
│       │   ├── observers.ts              # console / interview_response 관측
│       │   ├── stt-injection.ts          # Web Speech API 스텁(FakeSpeechRecognition)
│       │   └── test-user.ts              # DEFAULT_APPLICANT
│       ├── specs/                        # pages / flows와 같은 경로로 배치
│       │   ├── smoke.spec.ts
│       │   ├── auth/                     # 인증·기반 smoke
│       │   │   └── session-injection.spec.ts
│       │   ├── pages/                    # 화면 단독 검증
│       │   │   ├── interview-setup/
│       │   │   │   ├── enter-name.spec.ts
│       │   │   │   ├── browser-check.spec.ts
│       │   │   │   └── ...
│       │   │   └── interview/
│       │   │       ├── trial.spec.ts
│       │   │       └── ...
│       │   └── flows/                    # 절차·E2E 검증
│       │       ├── default/
│       │       │   ├── setup.spec.ts
│       │       │   ├── interview.spec.ts
│       │       │   └── ai-interview.spec.ts
│       │       └── companies/
│       │           ├── company1/
│       │           │   └── company1-v1.spec.ts
│       │           └── ...
│       ├── runner/                       # 시나리오 구동 엔트리(A-7)
│       ├── scenarios/                    # 부하 테스트 파라미터(Phase B용)
│       ├── voice-gen/                    # VoiceVox를 이용한 지원자 역 WAV 생성
│       │   ├── Dockerfile
│       │   ├── docker-compose.yml
│       │   ├── generate.sh
│       │   ├── generate.py
│       │   ├── parse_dialogue_csv.py     # start_dialogue.main의 CSV → 초안 YAML
│       │   ├── requirements.txt
│       │   ├── sample/
│       │   │   ├── script-applicant-greeting.yaml      # turn 0용 자기소개(긴 분량)
│       │   │   ├── script-applicant-vad-trigger.yaml   # turn 1+용 VAD 트리거(짧은 분량)
│       │   │   └── script-applicant-multi-turn.yaml    # section/turns 계층 형식의 긴 대본
│       │   └── output/                   # gitignore
│       ├── .auth/                        # gitignore(state.json.sample만 track)
│       │   └── state.json.sample
│       └── test-results/                 # gitignore
├── playwright.config.ts
├── package.json                          # e2e / e2e:headed / e2e:trace / e2e:ui / e2e:report / e2e:install
├── tsconfig.json                         # exclude: src/e2e/**
├── tsconfig.test.json                    # exclude: src/e2e/**
├── vitest.config.ts                      # exclude: src/e2e/**
├── .eslintrc.json                        # ignorePatterns: src/e2e/**
└── ...
```

---

## 5. NextAuth Cookie 주입의 구체 절차(A-2 확립 완료)

> 상세는 `src/e2e/README.md`의 「인증」 섹션을 참조. 본서에서는 결론만.

### 5.1 필요한 것

- **Cookie 1개만으로 충분**: `__Secure-next-auth.session-token`(HTTPS 환경의 Secure 접두사 포함)
- CSRF 계열 Cookie(`__Host-next-auth.csrf-token` / `__csrf`)는 GET 내비게이션에는 **불필요**

### 5.2 셋업

```bash
# 1. 샘플 복사
cp src/e2e/.auth/state.json.sample src/e2e/.auth/state.json

# 2. 브라우저에서 dev 환경에 로그인(쿼리 파라미터 포함)
# https://app.development.app2.app0-dev.example/?company_code=company1&job_code=company1-v1

# 3. DevTools → Application → Cookies → __Secure-next-auth.session-token의 Value를 복사

# 4. state.json을 에디터로 열어 "value"의 "REPLACE_ME"를 3.의 값으로 치환
```

### 5.3 주입(spec 쪽)

```ts
import { getAuthStateFile, hasAuthState } from '../../helpers/auth';

test.skip(!hasAuthState(), 'src/e2e/.auth/state.json이 없으므로 skip');
test.use({ storageState: getAuthStateFile() });
```

`hasAuthState()`로 skip하므로, Cookie를 배치하지 않은 환경(CI 등)에서도 `npm run e2e`는 실패하지 않는다.

### 5.4 기한 만료 대응(당분간 수동)

- `/sign-in`으로 리다이렉트되어 spec이 실패하게 되면 5.2의 2~4를 다시 실행
- CI화(후속) 단계에서 refresh 토큰을 이용한 자동 갱신을 설계

### 5.5 다른 job을 시험하려면(A-3에서 확립)

`validateSessionAndCookie()`가 session-token의 job_code와 Cookie의 job_code를 엄밀히 대조하므로, `state.json`을 취득했을 때의 job_code에 해당하는 spec만 동작한다. 다른 job은 state.json을 다시 받는다:

| job | 절차 |
| --- | --- |
| `company1-v1` | 기본. `?job_code=company1-v1`로 로그인 → `npm run e2e` |
| `company1-llm-v2` | `?job_code=company1-llm-v2`로 로그인해 state.json 다시 취득 → `E2E_AUTH_JOB_CODE=company1-llm-v2 npm run e2e` |
| `company1-llm-v3` | 마찬가지로 `E2E_AUTH_JOB_CODE=company1-llm-v3 npm run e2e` |

---

## 6. 로컬에서 담보하는 품질 게이트

- A-1 착수 시점에 다음을 충족할 것:
  - `npm run build`가 깨지지 않는다(Next.js 본체 빌드에 `src/e2e/`가 섞이지 않는다)
  - `npm run test`가 깨지지 않는다(Vitest가 `src/e2e/`를 수집하지 않는다)
  - `npm run lint`가 깨지지 않는다(ESLint는 `src/e2e/`도 대상이지만 경고는 최소화)
- A-7 완료 시점에 다음을 충족할 것:
  - `npm run e2e:scenario -- src/e2e/scenarios/example.json`으로 면접 1건 E2E가 완주한다
  - 실패 시 screenshot + trace가 `src/e2e/test-results/`에 나온다

---

## 7. 불확실성과 검증 매핑(Phase 0 인계)

Phase 0(feasibility)에서 든 검증 항목을 각 스텝에 매핑한다:

| 검증 항목(Phase 0 §4.4) | 답 맞추기를 하는 스텝 | 막힌 경우의 대처 |
|---|---|---|
| A. fake audio + opus → Speech 인식 정확도 | A-5 | 프롬프트 세대 전환·샘플 레이트 재검토·WAV 재생성 |
| B. silero VAD의 fake audio 발화 | A-5 | 루프 이음새에 짧은 무음을 넣는 WAV 재생성 |
| C. mic-check의 Web Speech 헤드리스 동작 | A-3 | ✅ 해결(`--use-fake-ui-for-media-stream` / `--use-fake-device-for-media-stream`으로 통과. 본체 수정 불필요) |
| D. VRM 렌더링 부하 | Phase B(초기 범위에서는 병렬도 1이므로 후순위) | Phase B에서 계측 |
| E. sessionId 대량 공급 | (Phase B만) | 화면 플로를 통한 자연 발행을 계속 |
| F. 테스트 대상 환경 | app2-development로 확정 | — |

---

## 8. Phase B(후속) 개요

Phase A 완료 후에 착수. 본서에서는 범위 밖.

| Step | 내용 |
|---|---|
| B-1 | `Dockerfile`, `runner/`의 Cloud Run Job용 엔트리 정비(기존 `runner/`에 환경 분기 추가) |
| B-2 | `app2-gcp-infra` 쪽에 `modules/run-job-loadtest/`를 신설하고 `environments/development/setup_loadtest.tf`에서 호출 |
| B-3 | GCS 버킷 `load-test-ai-interview-development` / Cloud Build 트리거 / SA / IAM / 고정 IP(Cloud NAT) |
| B-4 | 병렬도 1 → 10 → 100 → 1000으로 단계적 확장, sizing 관측 |
| B-5 | 리포트 생성 페이즈의 계측 대시보드(Cloud Logging / Monitoring) |

> Phase B 착수 시 app0-live-interview 리포지토리는 참고만 한다. **코드·모듈의 직접 복사는 하지 않는다**(라이선스·운용 경계의 관점에서).

---

## 9. 남은 과제

1. ~~**테스트 대상 URL**: `https://app.development.app2.app0-dev.example`이 맞는지~~ → ✅ 확정(A-2에서 실제 통신 확인 완료)
2. ~~**A-4의 음성 생성 도구 위치**: `src/e2e/voice-gen/`~~ → ✅ 확정
3. ~~**A-3에서 mic-check이 막힌 경우의 최소 플래그 추가**~~ → ✅ 해결(fake media flag로 통과, 본체 수정 불필요)
4. ~~**`package.json`의 scripts 이름**: `e2e` / `e2e:headed` / `e2e:install` / `e2e:scenario`~~ → ✅ A-1에서 확정(`e2e:trace` `e2e:ui` `e2e:report`도 추가 완료)

A-4 착수 전에 추가로 판단하고 싶은 점은 없다. VoiceVox / Docker를 이용한 지원자 음성 생성으로 진행할 수 있다.

---

## 10. 관련 문서

- 전 단계: `docs/work/research/2026/20260429-ai-interview-loadtest-feasibility.md`(Phase 0: 실현 가능성 확인)
- 참고(읽기 완료·복사 금지):
  - `../app0-live-interview/services/loadtest-webrtc-lt/`
  - `../app0-live-interview/services/web/e2e/helpers/`
  - `../app0-live-interview/services/interview-voice-gen/`
  - `../app0-live-interview/infra/environments/staging_loadtest/`
  - `../app2-gcp-infra/modules/run-job/`、`../app2-gcp-infra/environments/development/`

---

## 11. 진행 방법

1. ~~A-1 PR 착수~~ → ✅ Done(#3842 머지 완료)
2. ~~A-2 PR 착수~~ → ✅ Done(#3844 머지 완료)
3. ~~A-3 PR 착수~~ → ✅ Done(#3853 머지 완료)
4. ~~A-4 PR 착수~~ → ✅ Done(#3855 머지 완료, 로컬에서 WAV 생성 확인 완료)
5. ~~A-5 PR 착수~~ → ✅ Done(#3857 머지 완료): Web Audio injection + FakeSpeechRecognition 스텁으로 4페이즈 완주 확인
6. ~~A-6 제1탄 PR~~ → ✅ Done(#3871 머지 완료, 2026-05-02): Phase 5–6(퇴실 → 착지 페이지 도달) 완주 확인
7. ~~A-6a PR~~ → ✅ Done(#3872 머지 완료): section-driven cursor로 N턴 대화 + AI section 전환 관측 + `is_finished` 종료
8. ~~A-6 제2탄~~ → ✅ Done(구현 계획서 정리 PR에서 다시 유효화): Phase 7–8(HistoryRow 리포트 버튼 enabled 대기 + 새 탭에서 리포트 페이지 렌더링 확인)
9. **다음에 착수**: A-7 PR: 시나리오 구동 + 관측 아티팩트
10. A-7 완료 = 로컬에서 면접 1건 E2E 완주 = Phase A 완료
11. Phase B(Cloud Run화·부하 테스트)는 별도 문서로 작성한다
