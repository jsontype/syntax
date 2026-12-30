# STT / TTS 대응 정리

**작성일:** 2026-05-06
**최종 갱신:** 2026-05-07
**목적:** STT (Speech-to-Text)와 TTS (Text-to-Speech) 양쪽 대응에 대해 PR별 위치·진척·남은 태스크를 정리한다.

---

## 🎯 목표

**service1 취업 브랜드만 STT / TTS를 새 방식으로 전면 전환한다.**

- TTS: 기존 v1 → **v2-streaming**(Chirp3 HD 스트리밍)으로 전환
- STT: 기존 VAD → **STT v2 (Chirp 3)**로 전환
- **그 밖의 브랜드(Service2 / service4 / App0 등)는 현행 그대로 유지**

즉 「service1 취업 사용자가 면접을 시작하면 항상 새 음성 합성·새 음성 인식이 쓰이는」 상태가 목표다. 쿼리 파라미터로 옵트인시키는 것이 아니라, service1 취업을 경유한 플로우에서는 기본값으로 전환되어 있어야 한다.

### service1 취업의 면접 플로우 실태

`src/configs/service1/configs/questions.config.ts`에 모든 질문의 이동 대상 URL이 정의되어 있다:

```ts
gakuchika:    { url: '/v3/interview/focused/gakuchika/' }
weakness:     { url: '/v3/interview/focused/weakness/' }
strength:     { url: '/v3/interview/focused/strength/' }
self_pr:      { url: '/v3/interview/focused/self_pr/' }
// ... 모든 항목이 /v3/interview/focused/... 를 가리킨다
```

→ service1 취업의 메인 면접 플로우는 **`/v3/interview/focused/[type]/[sessionId]/page.tsx`**를 사용.
→ 이는 PR #3816의 스코프에 포함되어 있으며, `stt_ver` 쿼리 대응 완료.

### 현황의 갭(service1 전면 전환 기준)

| 관점 | 현황 | 목표와의 갭 |
|------|------|------|
| **service1 주 플로우** `/v3/interview/focused/[type]/[sessionId]` | `stt_ver` / `tts_ver` 쿼리 읽기 대응 완료. **단, 기본값은 v1 (VAD)** | 쿼리가 없어도 service1 경유라면 v2가 쓰여야 한다 → **브랜드 판정에 따른 기본값 전환 로직을 추가하는 PR이 필요** |
| **service1 체험** `/(service1)/try/interview/self-pr/[sessionId]` | PR #3816 후속에서 STT/VAD 전환 대응 완료(`?stt_ver=v2`로 동작). `tts_ver` 쿼리 읽기(기본값 v1) | service1 경유라면 무조건 v2 계열을 써야 하므로 기본값 변경이 필요 |
| **service1 체험(모바일)** `/(service1)/try/interview/mobile/self-pr/[sessionId]` | `MobileInterviewScreen` 고정, `tts_ver` 읽기 없음 | **STT/TTS 전환 대응 자체가 미구현** |
| **service1 모의 면접** `chat-conversations.config.ts`의 `key: 'trial'` | URL 정의 없음(확인 필요) | 이동 대상·라우트 확인이 필요 |

→ **공통 기반은 완료. 다음 단계는 「브랜드 판정에 따른 기본값 전환」+「service1 전용 라우트의 STT/TTS 대응」**. 자세한 내용은 §5를 참조.

---

## 0. 대응 전체상(최신 상황)

| 계통 | 목적 | 상태 |
|------|------|------|
| **TTS** | 음성 합성을 Chirp3 HD의 **스트리밍**으로 전환 (`?tts_ver=v2-streaming`) | ✅ **완료** — frontend #3474 / backend app1-ai-backend #1436 모두 머지 완료 |
| **STT** | 음성 인식을 Google STT V2 + **Chirp 3**로 전환할 수 있게 함 (`?stt_ver=v1\|v2`) | ✅ **완료** — frontend #3815 / #3816 / #3826 모두 머지 완료, backend는 사전 구현 완료 (`/v2/ws/speech_recognition/stream`) |

**용어 정리(본 문서 내):**
- `tts_ver` = TTS의 API 버전 지정 쿼리(기존: `v1` / `v2`, 추가: `v2-streaming`)
- `stt_ver` = STT의 API 버전 지정 쿼리(`v1` / `v2`). `tts_ver`와 같은 방식.
- 기존 `?stt=1` = STT를 「쓴다／쓰지 않는다」 플래그(VAD와 STT의 전환). `stt_ver` 도입 후에는 레거시 별칭으로 남긴다.

---

## 1. TTS(텍스트→음성) 대응 ✅ 완료

### 1-1. 개요
Google Cloud Text-to-Speech의 **Chirp3 HD `StreamingSynthesize` API**를 사용해 PCM 음성을 실시간으로 스트리밍 반환받아 재생한다. 기존 v1/v2(비스트리밍) 경로는 변경 없음.

### 1-2. 구현 완료 내용(머지 완료)

> frontend [#3474](https://github.com/company1/app1-frontend/pull/3474) / backend [app1-ai-backend #1436](https://github.com/company1/app1-ai-backend/pull/1436) 모두 **머지 완료**. 자세한 내용은 이력 참조.

### 1-3. TTS 진척

- [x] frontend: 스트리밍 수신 → 디코드 → 재생 경로 구현(PR #3474 머지 완료)
- [x] frontend: VRM 립싱크의 스트리밍 대응(`lip-sync-animation.ts`)
- [x] backend: `/api/v2_stream/synthesize_speech` 구현·머지(PR #1436)
- [ ] E2E 동작 확인(spec은 `src/e2e/specs/flows/companies/qa-test-company/voice-versions/` 하위)
  - [x] `?tts_ver=v2-streaming`으로 스트리밍 재생됨(`tts-v2-streaming.spec.ts`)
  - [x] `?tts_ver=v2`의 기존 동작이 유지됨(`tts-v2.spec.ts`)
  - [x] `?tts_ver=v1`의 기존 동작이 유지됨(`tts-v1.spec.ts`)

---

## 2. STT(음성→텍스트) 대응 ✅ 완료

### 2-1. 개요
Google Cloud Speech-to-Text V2 + **Chirp 3** 모델을 단계적으로 도입하기 위해 `?stt_ver=v1|v2` 쿼리로 버전을 전환할 수 있게 한다. 일본어 CER 개선이 기대된다. 일괄 이전은 위험이 높으므로 옵트인 방식.

**설계의 핵심:**
- 기존 `?stt=1`(STT 활성/비활성 플래그)과 **별개의** `stt_ver`를 마련
- 「STT를 쓸지／쓰지 않을지(VAD)」와 「STT 버전」을 분리해 관리
- 기존에 운용 중인 `?stt=1`은 **`?stt_ver=v1`의 레거시 별칭**으로 계속 유지(Phase 4에서 제거 예정)

| URL | 동작 |
|-----|------|
| `/interview/trial` | VAD(기본값, 기존 동작) |
| `/interview/trial?stt=1` | STT v1(레거시, 호환 유지) |
| `/interview/trial?stt_ver=v1` | STT v1(명시 지정) |
| `/interview/trial?stt_ver=v2` | **STT v2(Chirp 3)** 신규 추가 |

**백엔드 구현은 URL별 엔드포인트 방식:**
- v1: `/ws/speech_recognition/stream`
- v2: `/v2/ws/speech_recognition/stream`(Chirp 3)

`app1-ai-backend`의 `app/main.py`에서 V2 라우터는 `prefix="/v2"`로 등록되어 있다.

### 2-2. 구현 완료 내용(머지 완료)

> frontend [#3815](https://github.com/company1/app1-frontend/pull/3815)(설계) / [#3816](https://github.com/company1/app1-frontend/pull/3816)(구현) / [#3826](https://github.com/company1/app1-frontend/pull/3826)(URL 전환 대응) 모두 **머지 완료**. 자세한 내용은 이력 참조.
> backend(`app1-ai-backend`)의 V2 라우트는 사전에 구현 완료(`app/api/v2/speech_recognition_streaming.py`).

### 2-3. STT 진척

- [x] frontend: 설계 문서 작성·머지(PR #3815)
- [x] frontend: `stt_ver` 구현·머지(PR #3816 + 추가 리팩터링 commit)
  - [x] `src/types/stt-version.ts` 타입 + 헬퍼(순수 함수만으로 완결되므로 types 계층에 통합)
  - [x] hook 군의 `sttVersion` 인수 대응(6개 파일)
  - [x] interview-screen의 props 추가(STT 계열 6 + VAD 계열 2)
  - [x] **`InterviewComponent`를 사용하는 모든 page.tsx에 `sttVersion`을 전달**(21개 파일 / Server·Client 양쪽)
  - [x] VAD 고정이던 5개 page(`(service1)/try/self-pr` / `interview/trial-career` / `trial-applicant` / `trial-part-time` / `en/trial`)에 STT/VAD 전환을 신규 도입
- [x] frontend: WebSocket URL 전환 대응·머지(PR #3826 + 추가 리팩터링 commit)
  - [x] `getSttWebSocketPath()` 헬퍼를 `src/types/stt-version.ts`에 추가
  - [x] 6개 hook에서 `sttVersion` 인수를 활용해 URL을 `v1` / `v2`로 전환
  - [x] `start` 메시지에서 dead code인 `stt_version` 필드 삭제
  - [x] Vitest 22개 케이스, format / lint / type-check / test pass
- [x] backend: V2 STT(`/v2/ws/speech_recognition/stream` + Chirp 3)는 사전 구현 완료
- [ ] E2E 동작 확인(spec은 `src/e2e/specs/flows/companies/qa-test-company/voice-versions/` 하위)
  - [x] `?stt_ver=v1`로 V1 엔드포인트(`/ws/speech_recognition/stream`)에 접속(`stt-v1.spec.ts`)
  - [ ] `?stt_ver=v2`로 V2 엔드포인트(`/v2/ws/speech_recognition/stream`, Chirp 3)에 접속(`stt-v2.spec.ts`)
  - [x] `?stt=1` 기존 URL에서 V1과 같은 동작이 유지됨(`stt-legacy.spec.ts`)
  - [x] 쿼리 없이 VAD가 동작(`stt-no-query.spec.ts`)
  - [x] 잘못된 값 `?stt_ver=v3`은 VAD로 fallback(`stt-invalid.spec.ts`)
- [ ] E2E 동작 확인: B 그룹(PR #3816 후속에서 VAD 고정 → STT/VAD 전환을 신규 도입한 라우트)
  - [ ] `/interview/trial-career/[sessionId]`(`base-pages/trial-career.spec.ts`로 구현, `qa_job_type_career` seed를 사용)
  - [ ] `/(service1)/try/interview/self-pr/[sessionId]`(**별도 브랜드·별도 PR에서 대응**: qa_test_company로는 재현 불가)
  - [ ] `/interview/trial-applicant/[sessionId]`(**별도 PR에서 대응**: 전용 seed가 없음)
  - [ ] `/interview/trial-part-time/[sessionId]`(**별도 PR에서 대응**: 전용 seed가 없음)
  - [ ] `/interview/en/trial/[sessionId]`(**별도 PR에서 대응**: 영어 로케일, 전용 seed가 없음)

---

## 3. 릴리스 일정 / 운용 관점

- STT frontend(PR #3815, #3816)는 **release/20260513을 거쳐 5/13 릴리스**에 포함될 전망(머지 완료)
- TTS frontend(PR #3474) / STT URL 전환(PR #3826)은 **release/20260518을 거쳐 5/18 릴리스**에 포함될 전망(머지 완료)
- backend의 TTS streaming·STT V2는 둘 다 릴리스 완료 / 제공 중

---

## 4. STT / TTS 공통 기반 진척(service1 전환 대응의 전제가 되는 하부 작업)

### 머지 계열 ✅ 모두 완료
- [x] frontend #3474(TTS streaming) 머지 완료
- [x] backend #1436(TTS streaming) 머지 완료
- [x] frontend #3815(STT 설계 doc) 머지 완료
- [x] frontend #3816(STT 구현) 머지 완료
- [x] frontend #3826(STT URL 전환) 머지 완료
- [x] backend STT V2(`/v2/ws/speech_recognition/stream` + Chirp 3) 사전 구현 완료

### 검증 계열(E2E 동작 확인)
상세 패턴은 §1-3(TTS) / §2-3(STT·B 그룹)의 TODO를 참조.

---

## 5. service1 취업 전면 전환 TODO(다음 단계: 이 건의 목표와 직결)

> **목적:** service1 취업을 경유한 면접 플로우에서 쿼리가 없어도 항상 STT v2(Chirp 3) / TTS v2-streaming이 쓰이는 상태로 만든다.
> **전제:** §4의 공통 기반 태스크는 **모두 완료**. 다음은 브랜드 판정과 기본값 전환.

### 5-1. 설계·조사
- [ ] **service1 취업 브랜드의 판정 로직 방침 결정**
  - 후보: 라우트 그룹 `(service1)` 하위에서의 이동 감지 / referer / 세션 정보 / cookie / 브랜드 식별 query 등
  - 공유 라우트(`/v3/interview/focused/...`)에서 「service1 경유인지 아닌지」를 식별하는 장치가 필요
  - 기존 판정 헬퍼가 있는지 조사(`sentry-service-helper.ts` / `service-type.ts` 주변)
- [ ] service1 취업에서 쿼리 파라미터를 명시했을 때의 우선순위 확정(쿼리 > 브랜드 기본값 순으로 괜찮은지)
- [ ] **「전면 전환」이 커버하는 범위 확정**
  - 메인 면접 플로우(`/v3/interview/focused/...`)
  - 체험(`/(service1)/try/interview/self-pr/...`)
  - 채팅(`/(service1)/mypage/chat`)이나 자기 분석 서포트(`self_analysis_support`)도 음성 기능을 쓴다면 대상에 포함할지
- [ ] service1 취업 모의 면접(`chat-conversations.config.ts`의 `key: 'trial'`)의 이동 대상 URL 확인

### 5-2. 공유 라우트(service1의 메인 플로우)
- [ ] `/v3/interview/focused/[type]/[sessionId]/page.tsx`에서 service1로 판정됐을 때의 기본값을 `stt_ver=v2`, `tts_ver=v2-streaming`으로 변경(다른 브랜드는 기존 동작 유지)
- [ ] `/v3/interview/trial/[sessionId]/page.tsx`도 동일(service1 모의 면접 이동 대상 확인 후)

### 5-3. service1 전용 라우트
- [ ] `/(service1)/try/interview/self-pr/[sessionId]/page.tsx`의 `ttsVersion` 기본값을 `'v1'` → `'v2-streaming'`으로 변경
  - STT 전환은 PR #3816 후속 대응에서 대응 완료(`?stt_ver=v2`로 동작). 기본값을 바꿔야 하면 조정
- [ ] `/(service1)/try/interview/mobile/self-pr/[sessionId]/page.tsx`를 STT v2 / TTS v2-streaming 대응으로 수정
  - 현재 `tts_ver` 읽기조차 없음 → 추가하고 `'v2-streaming'`을 기본값으로

### 5-4. 테스트·QA
- [ ] 유닛 테스트: 브랜드 판정 헬퍼의 단위 테스트
- [ ] 유닛 테스트: 각 page.tsx에서 브랜드별로 기본값이 전환되는지 테스트
- [ ] QA: service1 취업을 경유해 쿼리 없이 접근 → STT v2 / TTS v2-streaming이 쓰인다
- [ ] QA: Service2 / service4 / App0을 경유해 쿼리 없이 접근 → 기존 동작 그대로
- [ ] QA: service1 취업 경유에서 `?stt_ver=v1`을 명시하면 쿼리 우선(service1에서도 v1이 된다)
- [ ] QA: service1 체험(PC / 모바일)에서도 v2 계열이 쓰인다

---

## 6. 변경 이력

| 날짜 | 내용 |
|------|------|
| 2026-05-06 | 초판 작성. TTS / STT의 PR 정리와 TODO 도출.|
| 2026-05-06 | 목표(service1 취업만 전면 전환)를 추가 기재. service1 취업 플로우 실태 조사 결과를 반영하고, service1 전용 TODO를 독립 섹션(§5)으로 분리.|
| 2026-05-06 | STT frontend #3815 / #3816 머지 완료를 반영. §2-2의 머지 완료 PR 상세를 삭제하고 진척·남은 태스크를 최신화. InterviewComponent를 사용하는 전체 페이지에 대한 `sttVersion` 전달 대응, 타입을 `src/types/`로 통합한 추가 리팩터링도 반영.|
| 2026-05-06 | TTS backend #1436 머지 완료를 반영. §1-2에서 backend 상세를 삭제하고 §1-3과 §4의 체크·태스크를 갱신. TTS 남은 태스크는 frontend #3474뿐이 되었다.|
| 2026-05-07 | TTS frontend #3474 / STT URL 전환 #3826 머지 완료를 반영. 공통 기반은 모두 완료. backend는 STT V2가 `/v2/ws/speech_recognition/stream`에 사전 구현되어 있었음이 조사로 확인되었고, PR #3826의 URL 전환 방식이 backend와 정합하는 정답이었다는 점도 추가 기재. `getSttWebSocketPath` 헬퍼로의 집약(추가 리팩터링 commit)도 반영. 남은 태스크는 QA 검증과 §5의 service1 취업 전면 전환 대응뿐.|
| 2026-05-07 | E2E 동작 확인용 Playwright spec을 9건 추가(`src/e2e/specs/flows/companies/qa-test-company/voice-versions/`에 8건, `base-pages/trial-career.spec.ts`에 1건). 수동 QA에서 E2E로 이행을 진행하기 위한 기반. B 그룹의 남은 4개 page는 seed가 없거나 별도 브랜드이므로 별도 PR에서 대응.|
| 2026-05-08 | TTS streaming fetch의 path를 `/api/v2_stream/synthesize_speech`에서 backend 정규 경로인 `/api/v2/synthesize_speech_stream`으로 수정(`${API_DOMAIN}` 호스트는 그대로). CORS로 실패하던 `tts-v2-streaming.spec.ts`의 통과를 노린다.|
| 2026-05-08 | TTS streaming fetch를 `/api/ai-backend/api/v2/synthesize_speech_stream`(Next.js proxy 경유)으로 변경. 동기 TTS(`useBackendApiConfig`)와 같은 패턴으로 맞춘다. `${API_DOMAIN}`을 직접 호출하면 Cloud Run 직접 URL이 CORS Allow-Origin을 반환하지 않아 `tts-v2-streaming.spec.ts`가 실패하고 있었다.|
