# 핀포인트 연습에서 면접관의 답변이 약 10초 늦어진다

작성일: 2026-09-11
최종 갱신: 2026-09-11
상태: 문제 A = 원인 특정 완료·미수정 / 문제 B = **원인 특정 완료**(클라이언트 측 QUIC의 정체와 브라우저의 HTTP/2 폴백 재전송. 앱 코드는 1번만 전송했다)·수정 필요 여부는 미결
시작점: QA

## 이 파일의 역할

service1 운영(app1-service1-prod)의 핀포인트 연습에서 "면접관의 답변이 10초 정도 늦다"고 QA가 보고한 2개 세션의 기록. **성질이 다른 2개의 문제**가 섞여 있었으므로, 원인 구분과 근거를 여기에 둔다.

- 문제 A: v4 이전(PR #5446) 후에도 남아 있는 **구 라우트 `/v3/`**가 `promptVersion="v3"` 고정으로 env를 무시하기 때문에, 구 모델 `gemini-3-flash-preview`를 사용하게 되어 LLM 호출 1회에 9.38초가 걸린다
- 문제 B: **클라이언트 측 HTTP/3(QUIC)에서 1번째 응답이 완료되지 않아, 브라우저가 7.6초 후 HTTP/2로 폴백해 같은 요청을 재전송했다**. 앱 코드는 1번만 전송했다. backend는 둘 다 처리했기 때문에 같은 턴이 2번 생성되었다

- 하류: `discussion/2026/20260911-pinpoint-practice-response-delay.md`(미작성)
- 관련: `service1-vh-stall-ipad`(서버 200 완료·클라이언트 미도달, 방아쇠는 QUIC 클라이언트 경로) — 문제 B와 **동일 계통**
- 관련: `docs/work/bug/2026/20260910-company15-vh-stall-and-mic-track-ended.md`(같은 파일의 문제 A "맞장구 중에 응답 요청이 거부되어 무언 정지". 본 건과는 다른 원인)
- 관련: PR #5446(v4 이전. `questions.config.ts`의 URL을 버전 없는 라우트로 옮기고, 버전을 env에 집약) / `docs/design/interview-route-architecture.md`(이전 계획. §193의 "`src/app/v3`를 삭제"가 미실시)
- 관련: PR #5386(`release/20260915`에만 있음. `engine1-viewer.tsx:235`의 state 가드를 넓히는 변경. **본 건의 문제 B와는 무관**하며, 넣어도 고쳐지지 않는다)

## 환경·증상

| 항목 | 내용 |
|---|---|
| 면접 실시일 | 2026-09-11 10:25~10:30 JST(세션 1) / 12:33~12:37 JST(세션 2) |
| 보고 접수일 | 2026-09-11 |
| 환경 | production(app1-service1-prod) |
| 대상 | service1 취업 핀포인트 연습(focused) |
| user_id | 204edd1d-c7f9-4eef-a0f2-3f3078eeec68(두 세션 동일) |
| 세션 1 | session_id `0b46ce55-43ca-4709-a74e-866acae1dc6c` / 화면 **`/v3/interview/focused/finance_industry_motivation/<session_id>`**(구 라우트) |
| 세션 2 | session_id `ddddc8b7-48ce-420c-a3b4-b3afb34e15b1` / 화면 **`/interview/focused/finance_market_awareness/<session_id>`**(버전 없는 라우트) |
| 공통 쿼리 | `?stt_ver=v2&tts_ver=v2-streaming&status=passwordChangeSuccessful&interview_scene=student&interview_url=...` |
| 디바이스 | PC(Edge) / `platform=Win32` · desktop · 1280x720 |
| web 리비전 | `web-service1-production-00098-6rs`(생성 2026-09-10T23:58:09Z = 09-11 08:58 JST. 두 세션보다 이전) |
| 표시된 오류 | 화면상에는 없음. 콘솔에는 Sentry의 429, `Animation manager is not initialized`, web-vitals에서 비롯된 `Cannot read properties of undefined (reading 'startTime')`뿐 |

### 재현 절차·재현성

1. service1 취업에 로그인해 핀포인트 연습을 시작한다
2. 「금융업계 지망 이유의 축」(세션 1·구 URL) 또는 「관심 있는 금융 화제」(세션 2·신 URL)를 선택한다
3. 자기소개 → 각 질문에 답변한다

재현율: 때때로. 세션 1은 6턴 중 2턴, 세션 2는 6턴 중 1턴에서 발생.

### 기대값과 실제 동작

| | 기대값 | 실제 동작 |
|---|---|---|
| 세션 1 자기소개 후 | 2~3초에 면접관이 말하기 시작한다 | **10.02초**(LLM 단독으로 9.38초) |
| 세션 1 지원 동기 후 | 위와 같음 | **7.35초**(답변 불충분 판정 후의 4850ms 대기 포함) |
| 세션 2 마지막 답변 후 | 위와 같음 | **11.48초**(같은 턴을 2번 전송) |
| 같은 3~6번째 턴(세션 1) | — | 2.06~3.06초(정상) |

### 원문

> ■핀포인트 연습_금융업계 지망 이유의 축
> 현상: 자기소개 후, 지망 이유 답변 후, 면접관의 답변이 느린 현상(10초 정도)
> ·리포트 URL
> https://app.interview-practice.service1.app0.example/v2/feedback-report/0b46ce55-43ca-4709-a74e-866acae1dc6c
> ·콘솔 로그
> https://drive.google.com/file/d/FILE_ID/view?usp=sharing

> ■핀포인트 연습_관심 있는 금융 화제
> 현상: 마지막 답변 후, 면접관의 답변이 느린 현상(10초 정도)
> ·아래 답변이 도착할 때까지 약 10초 대기
> 면접관: 「[지원자]님, 경제의 움직임을 날마다 열심히 좇고 계신 자세가 매우 인상적이었습니다. 오늘은 이상입니다. 바쁘신 중에 시간 내어 주셔서 감사드립니다.」
> ·리포트 URL
> https://app.interview-practice.service1.app0.example/v2/feedback-report/ddddc8b7-48ce-420c-a3b4-b3afb34e15b1

원문의 보관처: QA의 보고(Slack). 첨부 콘솔 로그의 파일명은 `4913_service1 취업_GCP 환경_핀포인트 연습_금융업계 지망 이유_PC(Edge)_콘솔 로그.log`(QA 시트 행 4913).

**이 콘솔 로그로는 지연의 원인 구분을 할 수 없다**. 타임스탬프가 없고, `vh-dialogue-event`도 포함되어 있지 않다(Sentry 429와 렌더링 계열 경고뿐). 이후의 사실은 모두 서버 측 로그(web / api)에서 가져왔다.

---

## 문제 A: 구 라우트 `/v3/`가 env를 무시하고 구 모델을 사용해, LLM 1회가 9.38초 걸린다

### 사실

#### 타임라인(세션 1 / 1번째 턴·자기소개 후, JST)

| 시각 | 이벤트 | 출처 |
|---|---|---|
| 10:25:51.730 | `user_speech_end` | web `jsonPayload.action_type`(클라이언트 시각) |
| 10:25:51.878 | `POST /api/tokenize_text/` 0.0076s | api httpRequest |
| 10:25:52.023 | `POST /api/ai-backend/api/interview_response` 시작 latency **9.6077s** | web httpRequest |
| 10:25:52.054 | `user_speech_check_complete` `is_sufficient=true` | web action_type |
| 10:25:52.071 | `vh_processing_start`（`VH_PROCESSING`） | web action_type |
| 10:25:52.121 | api 접수 `Request: 3a34ce63-...` | api textPayload |
| 10:25:52.147 | `ChatGoogleGenerativeAI init: model=gemini-3-flash-preview, location=global, thinking_level=minimal` | api textPayload |
| 10:26:01.605 | `HTTP Request: POST .../locations/global/publishers/google/models/gemini-3-flash-preview... "200 OK"` | api textPayload |
| 10:26:01.619 | `[PERFORMANCE] LLM call: chain=0.01 sec, invoke=**9.38 sec**, prompt_key=finance_industry_motivation_start` | api textPayload |
| 10:26:01.619 | `[PERFORMANCE] LLM response: input_tokens=471, output_tokens=26, location=global` | api textPayload |
| 10:26:01.621 | `Response time of interview_response 1: **9.50 seconds**` | api textPayload |
| 10:26:01.858 | `POST /api/v2/synthesize_speech_stream/` 0.42s（`ttfb_ms=154.4`） | api httpRequest / textPayload |
| 10:26:01.753 | `vh_speaking_start` → 발화 종료로부터 **10.02초** | web action_type |

#### 타임라인(세션 1 / 2번째 턴·지원 동기 후, JST)

| 시각 | 이벤트 |
|---|---|
| 10:26:41.678 | `user_speech_end` |
| 10:26:41.832 | `timer_start` `{timer_name: force_end, timer_duration_ms: 4850}` |
| 10:26:42.054 | `user_speech_rejected`(`is_sufficient=false`) → `IDLE`로 돌아간다 |
| 10:26:46.735 | `timer_fire` `{timer_name: force_end}`(**4.68초 대기**) |
| 10:26:46.758 | `vh_processing_force_start`(`VH_PRE_PROCESSING`) |
| 10:26:46.550 | web `interview_response` 2.328s(api 측 LLM invoke 1.90초) |
| 10:26:49.023 | `vh_speaking_start` → 발화 종료로부터 **7.35초** |

#### 운영 전체의 분포(2026-09-11 00:00~15:45 JST / `api-service1-production`)

`Response time of interview_response`: n=229 / p50 1.35초 / 5초 초과 5건.

`[PERFORMANCE] LLM call`의 `invoke`를 모델별로 집계(직전의 `ChatGoogleGenerativeAI init`의 `model=`과 대응시킴):

| 모델 | n | avg | max | 5초 초과 |
|---|---|---|---|---|
| `gemini-3.5-flash-lite` | 188 | 1.19s | **1.68s** | **0건** |
| `gemini-3-flash-preview` | 23 | 3.36s | **22.71s** | **4건** |

5초를 넘는 4건은 모두 `gemini-3-flash-preview`(22.71s / 10.23s / 9.38s / 5.43s). `gemini-3.5-flash-lite`는 188회 모두 1.68초 이내.

같은 섹션 `it_project_experience`가 두 모델에 걸쳐 나타나고 있어, 모델은 섹션이 아니라 **어느 라우트로 들어왔는지**에 따라 결정된다. `gemini-3-flash-preview`를 사용한 00:06~00:13 JST 구간은 web의 httpRequest가 전건 `/v3/interview/focused/it_project_experience`였다.

### 코드 조사

**주의**: 최초 조사에서는 작업 트리(`feature/entry-movie-step-applicant`)의 오래된 파일을 읽고, `questions.config.ts`가 `/v3/`를 가리킨다고 오인했다. 아래는 `origin/main`의 내용으로 다시 가져온 것이다.

- `origin/main:src/configs/service1/configs/questions.config.ts` — 핀포인트 연습 30개 항목의 `url`은 **모두 버전 없는 라우트** `/interview/focused/<section>/...`(PR #5446·커밋 `b8eda2769`, 2026-09-10)
- `origin/main:src/app/interview/focused/[type]/[sessionId]/page.tsx:21,43` — `readPromptVersionFromEnv()`의 반환값을 `promptVersion`에 전달한다(커밋 `e41285996`, 2026-09-10)
- `src/types/prompt-version.ts` — `NEXT_PUBLIC_PROMPT_VER`만으로 버전을 정한다. `v1`=4o-mini / `v2`=Gemini 2.5 Flash / `v3`=Gemini 3 Flash / `v4`=Gemini 3.5 Flash Lite. 미설정·잘못된 값은 `v1`
- Cloud Run `web-service1-production`의 env: **`NEXT_PUBLIC_PROMPT_VER=v4`**
- `src/app/v3/interview/focused/[type]/[sessionId]/page.tsx:35` — **`promptVersion="v3"`를 하드코딩**. env를 보지 않는다. `promptVersion="v3"` 고정 페이지는 6개(`src/app/v3/interview/{trial,focused,mobile/trial,mobile/focused}`와 `src/app/(service1)/try/interview/self-pr` 계열 2개)
- `next.config.mjs`에 `/v3/` → 버전 없는 라우트의 `rewrites` / `redirects`는 없다. 구 URL로 들어가면 구 페이지가 그대로 동작한다
- `src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:107-127` — `promptVersion`을 그대로 `interview_response`의 요청 body에 싣는다
- `../app1-ai-backend/app/services/interview_config_resolver.py:420` — `interviews/{scene}/config.{prompt_version}.yaml`을 읽는다
- `../app1-ai-backend/app/yaml/interviews/finance_industry_motivation/config.v3.yaml:25,36,47` — `competency` / `interviewer` / `evaluation`의 `model_name`이 모두 `gemini-3-flash-preview-genai-oidc`
- 같은 디렉터리의 `config.v4.yaml:25,36,47` — `gemini-3.5-flash-lite-genai-oidc`
- `config.v4.yaml`은 54개 섹션분, `config.v3.yaml`은 37개 섹션분이 있다
- `api-service1-production`의 env: `PROMPT_VERSION=v1` / `PROMPT_TENANT_NAME=trial`(`kwargs.setdefault`의 fallback 값. 프런트가 보내면 덮어쓴다)

### 확정 사실

- 세션 1의 1번째 턴 지연 10.02초 중 **9.38초가 Gemini 1회 호출**. 입력 471 토큰·출력 26 토큰이며, 재시도도 504도 없는 단발
- TTS·STT·tokenize는 모두 정상값(TTS `ttfb_ms=154.4`, tokenize 0.0076초)
- v4 이전(PR #5446)은 완료되어 있고, 운영 web의 env는 `NEXT_PUBLIC_PROMPT_VER=v4`. **버전 없는 라우트로 들어오면 v4 = `gemini-3.5-flash-lite`**가 된다(세션 2가 실측에서 그렇게 되어 있다)
- **구 URL은 `interview_url` 쿼리 파라미터를 통해 외부에서 반입되었다**. 면접의 최종 도착지는 `/interview-setup/config-check?...&interview_url=<경로>`의 `interview_url`이 결정한다. 같은 QA·같은 브라우저의 11분 전(10:13:55) 회차는 `callbackUrl=/mypage/questions...`가 붙어 `interview_url=/interview/focused/strength/`(**버전 없음**)였던 데 비해, 본 건(10:24:30)은 `callbackUrl`이 없고 `referer`도 비어 있으며 `interview_url=/v3/interview/focused/finance_industry_motivation/`이었다. **앱의 마이페이지 목록은 버전 없는 URL을 반환하고 있으므로, 구 URL은 앱 외부(QA의 절차서·북마크)에서 온 것이다**
- `src/app/v3`가 남아 있고 `next.config.mjs`에 구 URL → 버전 없는 라우트의 `rewrites`도 없으므로, 구 URL을 열면 구 페이지가 그대로 동작한다
- **배포된 JS를 실물로 확인했다**. `/mypage/questions`가 읽는 공유 청크(`/_next/static/chunks/3316-0f6421e1f8c6c376.js`와 `4008-f591bf7788973162.js`)에 포함된 것은 `/interview/focused/finance_industry_motivation`(버전 없음)뿐이고, `/v3/interview/focused`는 **0건**. 즉 현행 빌드의 마이페이지에서는 `/v3/` URL이 생성되지 않는다
- 버전 없는 빌드(리비전 00098) 가동 후 첫 버전 없는 접근은 2026-09-11 09:07 JST. **그 이후 `/v3/interview/focused`를 밟은 것은 본 건(10:25)의 1건뿐**이고, 나머지는 모두 버전 없음
- 구 빌드(`release/20260910` 계열. `questions.config.ts`의 30개 항목 전부가 `/v3/`)는 9/11 09:07 JST까지 가동했으며, **전날 9/10 17:45 JST에 동일한 `/v3/interview/focused/finance_industry_motivation`에 대한 접근 실적이 있다**. 같은 URL이 브라우저 이력·북마크·QA 관리 시트에 남을 수 있는 상태였다
- 한편 **구 라우트 `/v3/`는 env를 무시하고 `promptVersion="v3"`를 보낸다**. 세션 1은 이 구 URL로 실시되었고, `gemini-3-flash-preview`가 되었다
- `src/app/v3` 삭제(이전 계획의 마지막 단계)와 구 URL의 `rewrites`는 둘 다 미실시
- 오늘 5초를 넘은 LLM 호출 4건은 모두 `gemini-3-flash-preview`. `gemini-3.5-flash-lite`는 188회에서 최대 1.68초
- 2번째 턴의 7.35초 중 4.68초는 `force_end` 타이머(4850ms) 대기. 답변이 불충분하다고 판정된 경우에 추가 발화를 기다리는, 구현대로의 동작

#### URL로 판별하는 방법(QA용)

프롬프트 버전은 쿼리 파라미터로는 지정할 수 없고, **경로 앞에 `/v3`가 붙어 있는지**로 결정된다. 접두어 없는 경로라면 env(`NEXT_PUBLIC_PROMPT_VER`)를 따른다.

```
v4(현행) https://app.interview-practice.service1.app0.example/interview/focused/<section>/<sessionId>
v3(구)   https://app.interview-practice.service1.app0.example/v3/interview/focused/<section>/<sessionId>
```

면접 시작의 입구 URL에서는 `interview_url` 값에 나타난다(`interview_url=%2Fv3%2Finterview%2F...`라면 v3).

URL에 붙는 `stt_ver` / `tts_ver`는 음성 인식·음성 합성의 버전이며, **프롬프트 버전과는 별개**. 여기를 봐도 판별할 수 없다.

### 미확정 사항

1. **DB 설정에 의한 덮어쓰기가 본 건에 작용하지 않았는가**. `interview_config_resolver.py:194-208,321-334`는 `job_id`의 `JobInterviewConfig`가 있으면 YAML의 모델명과 섹션의 `prompt_version`을 덮어쓸 수 있다. 본 건은 "구 URL = v3 / 버전 없음 = v4"라는 실측 대응으로 설명되지만, DB 레코드의 유무 자체는 확인하지 않았다
   - 확인 방법: 해당 `job_id`의 `JobInterviewConfig` / `JobInterviewSection`을 운영 DB에서 확인한다

### 원인

v4 이전은 버전 없는 라우트(env에서 `v4`)를 대상으로 이뤄졌지만, **구 라우트 `src/app/v3/`가 `promptVersion="v3"`를 하드코딩한 채 남아 있어, 거기로 들어가면 env의 v4가 적용되지 않는다**. 구 URL로 들어온 세션 1은 `config.v3.yaml`의 `gemini-3-flash-preview`를 사용했고, 이 모델은 `location=global`이라 응답 시간의 편차가 크다(오늘 n=23에서 avg 3.36초·max 22.71초). 그 꼬리에 걸린 것이 본 건이다.

체감 지연의 또 하나의 성분은 답변 불충분 판정 후의 `force_end` 4850ms 대기다. 이쪽은 구현대로의 동작이며, QA의 「지망 이유 답변 후」가 여기에 해당한다.

### 기각한 가설

| 가설 | 기각 근거 |
|---|---|
| Gemini의 504 → 재시도(기지의 문제 E) | 오늘 `DEADLINE_EXCEEDED`는 0건. 9.38초는 1번째 호출에서 200 |
| api의 콜드 스타트 / 대기열(기지의 문제 D) | 9.50초는 api 접수부터 응답까지의 계측값이며, 그중 9.38초가 LLM invoke. 기동 로그·대기열의 흔적 없음 |
| 부하·동시 실시 | 같은 시각에 다른 3개 세션이 병행 중이었지만, 그쪽의 `interview_response`는 모두 1~2초대 |
| STT / TTS의 지연 | tokenize 0.0076초, TTS ttfb 154ms, `is_final`까지의 STT도 정상 |
| v4 이전이 미완료 | PR #5446은 `origin/main`에 머지 완료, 운영 env도 `v4`. 이전 누락은 구 라우트의 잔존뿐 |

### 발생 빈도

오늘 `gemini-3-flash-preview`를 사용한 호출은 23건(전체 211건의 11%). 그중 5초 초과가 4건. 구 라우트에 들어가면 매번 이 모델이 된다.

---

## 문제 B: 1번째 응답이 브라우저 측에서 처리되지 않아, 7.59초 후 같은 턴이 재전송된다

### 사실

#### 타임라인(세션 2 / 마지막 턴, JST)

| 시각 | 이벤트 | 출처 |
|---|---|---|
| 12:36:58.502 | `POST /api/ai-backend/api/tokenize_text` 0.268s | web httpRequest |
| 12:36:58.517 | `user_speech_end` | web action_type(클라이언트 시각) |
| 12:36:58.659 | `timer_fire` `{timer_name: nod}`(직전의 `timer_start`는 `timer_duration_ms: -50`) | web action_type |
| 12:36:58.706 | `user_speech_check_start`(`USER_SPEECH_CHECK`) | web action_type |
| 12:36:58.720 | `timer_start` `{timer_name: force_end, timer_duration_ms: 4850}` | web action_type |
| 12:36:58.934 | **`interview_response` #1** latency 2.2038s / **200** / responseSize **880 bytes** / HTTP/1.1 | web httpRequest |
| 12:36:59.511 | `user_speech_check_complete` `is_sufficient=true` | web action_type |
| 12:36:59.541 | `vh_processing_start`(`VH_PROCESSING`) | web action_type |
| 12:36:59.620 | api 접수 `Request: 18535bde-...` / `interview_response params: **5** <답변 텍스트> **5** False` | api textPayload |
| 12:37:01.114 | `LLM call: invoke=1.37 sec, prompt_key=finance_market_awareness_ing` | api textPayload |
| 12:37:01.129 | `Response time of interview_response 5: 1.51 seconds` / `request_index=5, post_section=finance_market_awareness, post_sub_status=ing, is_finished=False` | api textPayload |
| 12:37:01.161 | `Session committed successfully for requestIndex=5` | api textPayload |
| — | **7.59초의 공백**. 이 사이의 HTTP는 `upload-video-chunk` 1건(12:37:03.313)뿐. `synthesize_speech_stream`은 발행되지 않았다 | web httpRequest 전건 |
| 12:37:08.726 | **`interview_response` #2** latency 1.155s / 200 / responseSize 910 bytes / HTTP/1.1 | web httpRequest |
| 12:37:08.811 | `vh_processing_start` / 12:37:08.817 `state_transition`(`USER_SPEECH_CHECK`) / 12:37:08.820 `user_speech_check_complete` `is_sufficient=true` | web action_type |
| 12:37:08.818 | api `interview_response params: **5** <#1과 동일한 답변 텍스트> **5** False` | api textPayload |
| 12:37:08.918 | `_update_status: evaluation_result=True` → `_update_to_next_status (quantitative)` → `section=closing` | api textPayload |
| 12:37:09.871 | `LLM call: invoke=0.93 sec, prompt_key=closing` | api textPayload |
| 12:37:09.873 | `Response time of interview_response 5: 1.05 seconds` / `request_index=5, post_section=closing, is_finished=True` | api textPayload |
| 12:37:10.000 | `vh_speaking_start` → 발화 종료로부터 **11.48초** | web action_type |

`interview_response params:`의 로그 형식은 `requestIndex, applicantText, turn, reset`(`../app1-ai-backend/app/api/v1/interview_response.py:117-120`). 즉 **2번 모두 `requestIndex=5`이면서 `turn=5`**이고, 답변 텍스트도 완전히 일치한다.

#### 클라이언트 시각과 서버 시각의 어긋남

`vh-dialogue-event`의 시각은 브라우저가 발행(`jsonPayload.timestamp`)하고, httpRequest / textPayload는 GCP 측이다. 2번째는 `vh_processing_start` 12:37:08.811과 서버 접수 12:37:08.726의 차이가 0.09초지만, 1번째는 `vh_processing_start` 12:36:59.541에 대해 서버 접수가 12:36:58.934로 **0.6초 역전**되어 있다. **양쪽을 직접 뺀 값은 신뢰할 수 없다**. 턴 전체의 소요 시간(11.48초)은 클라이언트 시각만으로, API의 소요 시간은 서버 시각만으로 산출했다.

### 코드 조사

- `src/components/features/engine1-viewer/engine1-viewer.tsx:234-296` — `execVirtualHumanResponse`를 실행하는 useEffect. 가드는 `turnRef.current === 0` / `!userSendMessageRequest` / `getCurrentState() !== 'VH_PROCESSING'` 3개뿐이며, **"이 턴은 이미 전송했다"는 판정이 없다**
- 같은 파일 `287-296` — 의존 배열은 `username, userSendMessageRequest, getDialogueRequest, addRequestToQueue, getCurrentState, promptVersion, sceneType, turnRef`(`eslint-disable react-hooks/exhaustive-deps` 포함)
- `use-get-dialogue-request.hook.ts:54` — `getDialogueRequest`의 `useCallback` 시작. `148`에서 API 호출, `218-235`가 의존 배열(`api`·`isRequestIgnored`·`logAction`·`searchParams`·session의 각 속성)
- **`use-get-dialogue-request.hook.ts:182` — `requestIndexRef.current = requestIndexRef.current + 1`은 API 성공 응답을 받은 직후에 실행된다**
- `src/hooks/api/use-backend-api.ts:21` → `src/hooks/api/use-backend-api-config.ts:36` — `api`는 `useMemo(..., [config, Api])`, `config`는 `useMemo(..., [session?.idToken])`
- `use-dialogue-request-queue.hook.ts:16-23` — `addDialogueRequest`는 ignore 처리된 `request.id`를 queue에 쌓지 않는다(응답을 무음으로 버리는 경로. 다만 ignore 등록이 전제)
- `interview-screen/v1/stt/interview-screen.tsx:105-109,602-618` — 재촉 타이머 `URGING_SILENT_THRESHOLD_MS = 7350ms`. `VH_STOPS_SPEAKING` 이후에만 시작된다
- `interview-screen/v1/stt/interview-screen.tsx:362-368,452-462` — `force_end` 4850ms는 `VH_START_PROCESSING` 시에 `handleTurnRefresh`가 clear한다. 남아 있더라도 `VH_PROCESSING` 중의 `VH_FORCE_START_PROCESSING`은 `use-enhanced-conversation-state-machine.hook.ts:98-126`에서 거부된다
- `../app1-ai-backend/app/api/v1/interview_response.py:124-175` — backend는 `requestIndex`의 중복을 검사하지 않고, 매번 세션을 로드해 처리·저장한다(**멱등성 키가 없다**). 프런트의 `UserSendMessageRequest.id`는 요청 body에 포함되지 않는다
- `src/libs/ai-backend-http-client.ts` — `aiBackendAxios = axios.create()`뿐이며 **`timeout`이 설정되어 있지 않다**. 응답이 오지 않으면 promise는 영원히 pending이 되고, 오류 로그도 남지 않는다
- `src/app/api/(ai-backend)/ai-backend/[...path]/route.ts` — BFF는 `new NextResponse(response.body, ...)`로 **상류의 body를 스트림 그대로 전달**한다. 상류의 응답 헤더(`content-length` 포함)는 `transfer-encoding` / `connection` 이외에는 그대로 복사한다
- `src/components/contents/interview-screen/hooks/use-speech-sufficiency-check.hook.ts:17-25,144-167` — `isSpeechContentSufficient`는 반드시 `analyzeSpeechPOS` → `tokenize_text`의 HTTP를 호출한다. 캐시도 단축 경로도 없다
- PR #5386(`c7ebbbc76`, `release/20260915`에만 있음)은 `engine1-viewer.tsx:235`의 가드에 `VH_SPEAKING_BRIEF`를 추가하는 변경. 전송 완료 판정은 추가하지 않았다

### 확정 사실

- 동일한 답변 텍스트·동일한 `requestIndex=5`이면서 동일한 `turn=5`로 `interview_response`가 2번 전송되었다(서버 시각으로 7.59초 간격, 겹침 없음)
- **`requestIndexRef`는 성공 응답 직후에 +1 된다(`use-get-dialogue-request.hook.ts:181`. 리셋은 없고, 참조는 39 / 114 / 181의 3곳뿐). 그런데도 2번째도 `requestIndex=5`였다** ⇒ **1번째 invocation이 181행에 도달하지 않았다**(여기까지가 확정. "브라우저가 응답을 받지 않았다"까지는 확정되지 않는다. §원인의 후보를 참조)
- 1번째는 BFF가 200 / responseSize 880 bytes를 반환했다. **서버가 응답을 끝까지 보낸 것은 확정**이지만, Cloud Run의 httpRequest 로그는 브라우저 도달을 보여 주지 않는다
- 1번째에 대한 `synthesize_speech_stream`은 발행되지 않았고 재생도 되지 않았다. `dialogue-request-error` / `dialogue-request-cancelled`의 action log도 0건(예외가 되지 않았음 = pending 상태 그대로)
- 1번째에서도 backend는 세션을 커밋하고 GCS에 `dialogue_text_log.json`을 저장했다
- 2번째는 backend 측의 상태가 진행되어 있었기 때문에 `closing`으로 전이해 `is_finished=True`를 반환했다. 이것이 실제로 재생된 발화
- LLM은 1번째 1.37초 / 2번째 0.93초로, **이 11.48초에 LLM 지연은 포함되지 않는다**
- `execVirtualHumanResponse`의 useEffect에는 전송 완료 판정이 없고, `VH_PROCESSING`인 상태에서 의존의 동일성이 바뀌면 같은 `userSendMessageRequest`를 재전송하는 구조다
- **2번째는 state machine에서 비롯된 것이 아니다**. `CHECK_USER_SPEECH`가 실행되면 반드시 `tokenize_text`의 HTTP가 나가는데(캐시 없음), 12:37:08 전후에 `tokenize_text`는 없다. 따라서 `user_speech_check_start`를 동반하는 2회차는 실행되지 않았으며, 송신원은 useEffect의 재실행밖에 없다
- `aiBackendAxios`에 `timeout`이 없으므로, 응답이 오지 않는 1번째는 **영원히 pending 상태**이고, `dialogue-request-error`도 나오지 않는다(9/11의 `dialogue-request-error` 4건은 모두 다른 세션의 500)

#### 동일 턴 재전송의 7일분 실측(`interview_response params:`의 requestIndex + 답변 텍스트가 직전 행과 일치하는 것)

| 날짜 | 전송 수 | 중복 | 그중 500 재시도 | 그중 끼어들기 후(`reset=True`) | 인사 `requestIndex=0` | **200인데 재전송** |
|---|---|---|---|---|---|---|
| 09-05 | 127 | 1 | 0 | 0 | 1 | 0 |
| 09-06 | 158 | 0 | — | — | — | 0 |
| 09-07 | 65 | 0 | — | — | — | 0 |
| 09-08 | 119 | 13 | 2 | 10 | 1 | 0 |
| 09-09 | 26 | 0 | — | — | — | 0 |
| 09-10 | 214 | 20 | 8 | 9 | 3 | 0 |
| 09-11 | 233 | 7 | 1 | 3 | 3 | **1(본 건)** |

- **500 재시도**는 설계대로의 동작. gap은 "1번째의 소요 시간 + `RETRY_DELAY` 1초"가 된다. 실측 예: 2026-09-10 16:48:54에 latency **35.94초로 500** → `dialogue-request-error`(`statusCode=500`) 16:49:30.37 → 16:49:31.34에 재전송(gap 37.0초). 9/10의 gap 36.8~37.9초 클러스터 8건은 모두 이것
- **`reset=True`**는 `USER_INTERRUPTS` 후에 다시 만든 request의 재전송. 이것도 설계대로
- **인사 `requestIndex=0`의 중복**(gap 17~205초)은 다른 현상. 기지의 "인사 2번"(`coldstart-tokenize-freeze-d`의 연쇄 충돌)과 같은 유형
- **"1번째가 200인데 재전송"은 7일간 본 건 1건뿐**

`dialogue-request-error`는 `jsonPayload.action_type`에 들어간다(`jsonPayload.type`은 항상 `user-action`). 추출은 `jsonPayload.action_type="dialogue-request-error"`로 한다.

### 미확정 사항

1. **QUIC이 정체된 물리적 이유**. 클라이언트 IP는 `203.0.113.33`. 경로상의 장비가 UDP를 조이는 구성(기업 네트워크·프록시·VPN)은 일반적인 요인이지만, 지원자 측 환경이므로 특정·대처할 수 없다
2. **파기된 1번째 발화가 세션 이력·리포트에 남아 있는가**(미확인·**수정 필요 여부를 정하는 분기점**). 1번째에도 `Session committed successfully for requestIndex=5`가 나왔으므로 남아 있을 가능성이 높다. 리포트 URL `https://app.interview-practice.service1.app0.example/v2/feedback-report/ddddc8b7-48ce-420c-a3b4-b3afb34e15b1`, 또는 GCS `gs://app1-service1-prod-datalake/logs/user_id=ca5e8de9-.../dt=2026-09-11/20260911-f3ff160c-...`에서 확인할 수 있다
3. **HTTP/3가 유효한 LB의 범위**. `company1-network-platform-prod`의 LB 설정에서 HTTP/3를 비활성화하는 선택지가 있지만, 영향 범위(전 서비스 / 전 사용자)와 성능에 대한 영향은 미조사
2. **7.59초 후에 2번째가 전송된 트리거**. `execVirtualHumanResponse`의 의존 중 어느 것이 바뀌었는지는 특정하지 못했다. 공백 시간대에 `/api/auth` 요청이 없으므로 `session?.idToken` 갱신은 부정적이지만, `isRequestIgnored`·`logAction`·`searchParams`·`getCurrentState`·`addRequestToQueue`의 동일성, 그리고 컴포넌트의 unmount / remount는 미확인
   - 또한 `URGING_SILENT_THRESHOLD_MS = 7350ms`는 관측값 7.59초에 가깝지만, `VH_STOPS_SPEAKING` 이후에만 시작되므로 단독으로는 설명이 되지 않는다
   - 확인 방법: effect 첫머리에 "어떤 의존이 바뀌어 재실행되었는가"와 `userSendMessageRequest.id`를 출력하는 로그를 넣는다
3. **12:37:08.811~08.820의 3개 이벤트의 정체**. `tokenize_text`가 1번만 나온 것에서 state machine의 2회차가 아니라고 판단했지만, 로그의 중복 기록이라는 확증은 얻지 못했다
   - 같은 윈도(12:30~13:05 JST)의 집계는 `user_speech_check_start` 26 / `user_speech_check_complete` 27 / `vh_processing_start` 24. `check_start` 26 − `user_speech_rejected` 3 + `vh_processing_force_start` 1 = 24가 `vh_processing_start`와 일치하므로, **이 윈도에는 로그 누락도 존재한다**. 이벤트 수만으로는 판정할 수 없다
4. **1번째의 응답(듣지 못한 추가 질문)이 이력·리포트에 남아 있는가**. `Session committed successfully for requestIndex=5`가 1번째에도 나왔으므로 남아 있을 가능성이 높다. 리포트 URL `https://app.interview-practice.service1.app0.example/v2/feedback-report/ddddc8b7-48ce-420c-a3b4-b3afb34e15b1`에서 확인할 수 있다
5. **운영 web 리비전의 빌드 원본 커밋**. `web-service1-production-00098-6rs`가 PR #5386을 포함하는지는 미특정(Artifact Registry의 참조 권한이 없고, `serviceusage.services.use` 부족). `c7ebbbc76`은 `origin/main`에는 미머지. 다만 `NEXT_PUBLIC_PROMPT_VER=v4`와 버전 없는 라우트가 동작하고 있으므로, 적어도 PR #5446을 포함한 빌드다

### 원인

확정된 것은 "**1번째 invocation이 성공 후의 처리(`requestIndexRef`의 +1)에 도달하지 않았다**"까지다. 그 뒤는 3개 후보로 좁혀지며 **미결**(반증 리뷰에서 1개로 좁힐 수 없음이 드러남).

**앱 코드는 1번만 전송했다. 2번째는 브라우저의 네트워크 계층이 HTTP/3 → HTTP/2로 폴백하면서 한 재전송이다.**

LB 로그(공유 VPC의 `company1-network-platform-prod` 프로젝트에 있다)에 **클라이언트 측 leg의 프로토콜**이 기록되어 있으며, 동일한 클라이언트 IP `203.0.113.33`의 통신은 다음과 같았다.

| 시각(JST) | protocol | 요청 | status / statusDetails |
|---|---|---|---|
| 12:36:58.451〜58.901 | **h3** | action-logs / tokenize_text / upload-video-chunk / redis | 200 / `response_sent_by_backend` |
| 12:36:58.922 | **h3** | `interview_response` #1（latency 2.2248s） | 200 / `response_sent_by_backend` |
| 12:37:08.667 | **h3** | `upload-video-chunk` | 200 / `response_sent_by_backend` |
| 12:37:08.701 | **h2** | `/api/redis/session:f3ff160c:...` | 200 |
| 12:37:08.702 | **h2** | `interview_response` #2（latency 1.1881s） | 200 |

`h3` = HTTP/3(QUIC / UDP), `h2` = HTTP/2(TCP). **12:37:08.667부터 12:37:08.702까지의 35ms 사이에 전체 통신이 h3에서 h2로 전환되었다**. 이것은 브라우저가 QUIC 접속을 "망가졌다"고 판정해 TCP로 폴백한 순간이다.

기전:

1. #1은 HTTP/3로 전송되었고, LB는 응답을 끝까지 보냈다(`response_sent_by_backend`)
2. **QUIC의 스트림 위에서 응답이 완료되지 않았다**
3. 약 7.6초 후, 브라우저가 QUIC을 포기하고 HTTP/2로 폴백해, **같은 요청을 네트워크 계층이 재전송했다**
4. h2 시도가 성공 → axios의 promise가 resolve → TTS → 12:37:10에 발화

이것으로 모든 관측을 모순 없이 설명할 수 있다.

- **effect 재실행의 트리거를 찾지 못했다** → 존재하지 않는다. 앱은 1번만 호출했다
- **`requestIndex`와 `turn`이 둘 다 그대로** → 동일한 invocation이므로 당연
- **`dialogue-request-error`가 0건** → JS 계층은 오류를 관측하지 않았다
- **backend가 같은 턴을 2번 처리** → h3 시도도 서버 측에서는 완주했고, h2의 재전송분이 다시 한 번 처리되었다
- **7.59초의 정체** → 브라우저의 QUIC 고장 감지에 걸린 시간. 앱의 타이머가 아니다
- **공백 중에 `upload-video-chunk`가 통과했다** → 다른 스트림이며, 그 시점에는 QUIC이 아직 죽지 않았다

`service1-vh-stall-ipad`(서버 200 완료·클라이언트 미도달, 방아쇠는 QUIC 클라이언트 경로)와 **동일 계통**.

어느 경우든 backend 측에 멱등성 키가 없으므로(`interview_response.py:124-175`) 1번째의 생성 결과도 세션 이력에 남는다.

지원자 입장의 11.48초는 "1번째가 헛수고가 된 2.2초 + 공백 7.59초 + 2번째 1.16초".

### 기각한 가설

| 가설 | 기각 근거 |
|---|---|
| 프런트가 1번째 응답을 `cancelRequestId`로 파기했다 | `requestIndex`가 +1 되지 않았으므로, 응답을 받은 뒤의 분기에 들어가지 않았다. ignore list에 해당 request ID가 들어간 증거도 없다. `user_interrupt` 이벤트도 0건(세션 1의 구간에서는 1건 기록되어 있어, 이벤트 자체는 출력된다) |
| `getDialogueRequest`의 axios 재시도 | 기각(LB 로그로 확정). 2번째는 네트워크 계층의 재전송이며, JS 계층의 재시도가 아니다 |
| useEffect의 재실행(전송 완료 가드 누락) | **이번 원인은 아니다**(LB 로그로 확정). 다만 구조상의 리스크로는 남는다. effect의 의존 8개 중 6개는 `useCallback([])` 등으로 불변(`logAction`·`isRequestIgnored`·`replaceASRWords`·`getCurrentState`·`addRequestToQueue`·`turnRef`)이고, 바뀔 수 있는 3개(`api`←`session.idToken` / `searchParams` / `userSendMessageRequest`)는 모두 해당 구간에 변화의 증거가 없다 |
| PR #5386(맞장구 중의 state 가드 완화)으로 고쳐진다 | 기각. `getCurrentState`는 `useCallback(..., [])`로 동일성이 바뀌지 않으므로(`use-enhanced-conversation-state-machine.hook.ts:228-230`), 맞장구에 의한 상태 전이로는 effect가 재실행되지 않는다. #5386은 "재실행되었을 때 전송을 허용하는 상태를 1개 늘리는" 변경이며, 이중 전송을 막는 효과는 없다 |
| `force_end` 4850ms 타이머의 잔존 | `VH_START_PROCESSING`에서 clear되며, 남아 있더라도 `VH_PROCESSING` 중의 `VH_FORCE_START_PROCESSING`은 state machine이 거부한다 |
| Gemini 504 → 재시도 | 오늘 `DEADLINE_EXCEEDED` 0건. 두 호출 모두 1초대 |
| 브라우저 / BFF의 네트워크 재전송 | web의 httpRequest는 2건이 별개 레코드이고, api 측의 `Request:` ID도 다르다(`18535bde` / `99a89525`) |
| STT의 재접속에 휘말렸다 | 공백 시간대의 해당 conn(`5d0c79a9`)은 idle. 재접속은 2번째 전송과 같은 시각(12:37:08.992)이며, 원인이 아니라 결과 쪽 |
| 컴포넌트 / hook의 재초기화(remount) | `requestIndexRef`는 0에서 시작하므로, remount라면 `requestIndex=0`이 전송된다. 2번째는 5였으므로 remount가 아니다 |

### 발생 빈도

"1번째가 200인데 같은 턴이 재전송되는" 경우는 **2026-09-05~09-11의 7일간·942회 전송 중 본 건 1건뿐**(내역은 §사실의 표).

한편, 같은 effect에 전송 완료 가드가 없는 것 자체의 영향은 더 넓다. 같은 기간의 동일 턴 재전송 41건 중 11건은 500 재시도, 22건은 끼어들기 후의 재전송이며, 모두 **backend는 1번째의 생성 결과도 세션 이력에 저장한다**(멱등성 키가 없기 때문).

---

## 사용한 로그 취득 조건

모두 `.claude/skills/log-collection/scripts/fetch_logs.sh <category> app1-service1-prod <start> <end> [filter]`로 취득했고, 원본 데이터는 `.claude/logs/`에 두었다.

| 파일 | 범위(JST) | 조건 |
|---|---|---|
| `20260911152722_app1-service1-prod_web.json` | 10:20~10:50 | 지정 없음(1000건 상한으로 10:26:59까지) |
| `20260911152730_app1-service1-prod_api.json` | 10:20~10:50 | 지정 없음(1000건 상한으로 10:25:26까지) |
| `20260911152757_app1-service1-prod_web.json` | 10:24~10:55 | `jsonPayload.action_type:*` |
| `20260911152805_app1-service1-prod_web.json` | 12:30~13:05 | `jsonPayload.action_type:*` |
| `20260911152910_app1-service1-prod_api.json` | 10:25:40~10:26:10 | 지정 없음 |
| `20260911152948_app1-service1-prod_api.json` | 12:36:50~12:37:15 | 지정 없음 |
| `20260911152953_app1-service1-prod_web.json` | 12:36:50~12:37:15 | `httpRequest.requestUrl:"ai-backend"` |
| `20260911153023_app1-service1-prod_web.json` | 12:36:58~12:37:12 | 지정 없음 |

집계에 사용한 쿼리:

```bash
# 세션 특정(session_id는 web의 httpRequest.requestUrl에 들어간다. api에는 들어가지 않는다)
gcloud logging read 'resource.type="cloud_run_revision" AND timestamp>="2026-09-09T00:00:00+09:00" AND "<session_id>"' \
  --project=app1-service1-prod --limit=5 --order=asc --format='value(timestamp,resource.labels.service_name)'

# interview_response의 소요 시간 분포
gcloud logging read 'resource.labels.service_name="api-service1-production" AND timestamp>="..." AND timestamp<="..."
  AND textPayload:"Response time of interview_response"' --project=app1-service1-prod --limit=1000 --format='value(textPayload)'

# LLM invoke를 모델별로 집계(직전의 ChatGoogleGenerativeAI init과 대응시킨다)
gcloud logging read '... AND (textPayload:"PERFORMANCE] LLM call" OR textPayload:"PERFORMANCE] ChatGoogleGenerativeAI init")' \
  --project=app1-service1-prod --limit=1000 --order=asc --format='value(timestamp,textPayload)'

# 턴 이중 처리 검출(params response와 직후의 dialogue_text_log.json 저장을 session_id로 대조)
gcloud logging read '... AND (textPayload:"interview_response params response" OR textPayload:"dialogue_text_log.json")' \
  --project=app1-service1-prod --limit=1000 --order=asc --format='value(timestamp,textPayload)'
```

주의점:

- `session_id`는 web의 `httpRequest.requestUrl`에만 들어온다. api 쪽은 `user_id`와 GCS 저장 경로로 추적한다. `jsonPayload.session_id` 필드는 존재하지 않는다
- 프런트의 상태 전이는 web의 `jsonPayload.action_type`(`vh-dialogue-event`)에 들어온다. `jsonPayload.path`에 화면 경로와 session_id가 들어가므로 이것으로 좁힌다
- `"504"` 전문 검색은 청크 크기 등의 숫자에 잘못 걸린다. 504 발생 여부는 `DEADLINE_EXCEEDED`로 확인한다
- **LB(`http_load_balancer`) 로그는 service1 프로젝트에는 없고 공유 VPC 쪽인 `company1-network-platform-prod`에 있다**. `app1-service1-prod`에서 `network` 카테고리를 조회하면 0건이 되므로 "로그가 없다"고 오판하기 쉽다. **클라이언트 쪽 leg의 프로토콜(`httpRequest.protocol` = `h3`/`h2`/`HTTP/1.1`)·클라이언트 IP·`jsonPayload.statusDetails`는 여기에만 있다**. 본 건의 원인 특정은 이 로그로 결정됐다

```bash
gcloud logging read 'resource.type="http_load_balancer" AND timestamp>="..." AND timestamp<="..."
  AND httpRequest.requestUrl:"interview-practice.service1"' \
  --project=company1-network-platform-prod --limit=60 --order=asc \
  --format='value(timestamp,httpRequest.protocol,httpRequest.status,httpRequest.latency,jsonPayload.statusDetails,httpRequest.remoteIp,httpRequest.requestUrl)'
```
- **코드를 읽을 때는 작업 트리의 브랜치를 확인한다**. 이번 조사에서는 오래된 feature 브랜치의 파일을 읽어 `questions.config.ts`와 버전 없는 라우트의 `promptVersion`을 잘못 파악했다. `git show origin/main:<path>`로 다시 가져올 것

---

## 수정 필요 여부

**필요**.

영향 범위:

- 문제 A: 구 라우트 `/v3/`(및 `promptVersion` 고정인 그 밖의 5페이지)로 들어온 면접 전부. service1 운영에서 오늘 23회 호출, 그중 5초 초과 4건
- 문제 B: 운영에서 26세션 중 1건. 다만 **질문받지 않은 발화가 세션 이력·리포트에 남는 부작용**이 있으며, 같은 effect의 다른 증상(맞장구 중 무음 정지)은 `20260910-company15-vh-stall-and-mic-track-ended.md`에서 보고 완료

결정해야 할 논점 후보:

1. **문제 A를 막는 방법**. (a) `src/app/v3`를 삭제하고 `next.config.mjs`의 `rewrites`로 구 URL을 버전 없는 라우트로 보낸다(이전 계획 §193의 잔여 작업), (b) 삭제를 기다리지 않고 `/v3/` 페이지의 `promptVersion`을 `readPromptVersionFromEnv()`로 교체한다. (b)는 영향이 작지만 버전 디렉터리를 남기는 기간이 늘어난다
2. 구 URL로 들어오는 경로(북마크 / QA 시트)를 어떻게 정리할지. `rewrites`로 살릴지, QA 쪽 절차서를 고칠지
3. **문제 B에 대책을 세울지**. 방아쇠(클라이언트 쪽 QUIC 정체)는 지원자 쪽 경로라 우리가 막을 수 없다. 남는 실해는 2가지이며, 대책 여부는 이를 어떻게 평가하느냐에 달려 있다
   - 지원자가 겪는 약 10초의 대기(면접은 계속 진행됨)
   - **backend가 같은 턴을 2번 생성해 1번째 발화가 이력·리포트에 남는다**(§미확정 사항 2의 확인 결과에 따라)
4. **무엇이 효과가 있고 무엇이 효과가 없는가**
   - ✗ `aiBackendAxios`의 `timeout`: 브라우저가 투과 재전송하고 있어 JS에서는 "느린 요청 1건"으로만 보인다. 끊으면 3번째 요청을 보내게 되어 악화된다
   - ✗ 프런트의 전송 완료 가드 / PR #5386: 이번에는 앱이 1번만 전송했으므로 효과가 없다(구조상 리스크 저감은 된다)
   - ○ **backend의 멱등성**(같은 `session_id` + `requestIndex`의 2번째 요청은 재생성하지 않고 1번째 결과를 반환): 브라우저의 투과 재전송을 막을 수 없다는 전제에서 이중 생성과 이력 오염을 없앨 수 있다. 500 재시도·끼어들기 후 재전송(7일간 33건)에도 효과가 있다
   - ○ **LB의 HTTP/3 비활성화**: 방아쇠 자체를 없앨 수 있지만 영향 범위가 넓다(§미확정 사항 3). `service1-vh-stall-ipad`도 같은 계통이므로 효과는 본 건에만 그치지 않는다
5. 답변 불충분 판정 후의 `force_end` 4850ms 대기를 사양으로 유지할지. QA에는 "지연"으로 보이고 있다
