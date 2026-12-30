# 면접 영상에 지원자 음성은 있는데 전사가 생성되지 않음(운영·entry-interview)

지원자의 면접 영상에는 음성이 녹음돼 있으나 company-report에 전사(transcript)가 표시되지 않는다는 운영 문의. 녹화·마이크 입력은 동작했지만 음성 → 텍스트 전사만 누락된 상태.

- **발견일**: 2026-06-05
- **대상 기업**: company3 (`company_code=company3`) / `job_code=company3-32f91812-9b91-417e-a07d-b8e23de421f1` / 운영 사용 중
- **환경**: production (`https://<entry-interview-domain>`)
- **재현 URL**: https://<entry-interview-domain>/company-report/6dfc809d-70fa-4e12-acc8-49337b5138dd
- **면접 라우트**: `/interview/mobile/custom/company3/10ff066c-...`(모바일 custom 면접)
- **URL 공유일**: 2026-06-05(문의 접수일)
- **발생 일시**: 2026-05-18 10:37:22~10:40:42 JST(01:37:22~01:40:42 UTC, 면접 소요 약 3분 20초)
- **대상 사용자**: session_id=`6dfc809d-70fa-4e12-acc8-49337b5138dd`(company-report의 UUID는 **sessionId**) / user_id=`37085c94-4f22-491d-aea8-a1ddcc47571f` / report_id=12657
- **디바이스**: iPhone / iOS 18.7 / Mobile Safari(WebKit 605.1.15)
- **표시 오류/증상**: 면접 영상에 지원자 음성은 녹음돼 있으나 전사(transcript)가 생성·표시되지 않음

---

## 1. 문의 내용(원문)

> https://<entry-interview-domain>/company-report/6dfc809d-70fa-4e12-acc8-49337b5138dd 여기입니다. 면접 영상에 지원자의 음성은 들어 있는데 전사는 되어 있지 않습니다. 원인을 조사해 주세요.

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| 지원자(면접 대상자) | 미제공 | ❌ 면접 실시·녹화는 성공했으나 전사가 생성되지 않음 |
| 기업(리포트 열람자) | 미제공 | ❌ company-report에 지원자의 전사가 표시되지 않음 |

### 2.2 성공/실패의 차이(해당하는 경우)

보고 시점에는 성공 케이스가 제시되지 않았으므로 차이표는 생략한다.
원인 구분이 필요한 관점(Phase 2/3에서 확인):
- 지원자 쪽 transcript만 누락됐는가, AI(VH) 쪽 transcript도 누락됐는가
- 해당 세션만의 문제인가, 같은 기업의 다른 세션에서도 발생하는가

---

## 3. 타임라인(사실 정리 / Phase 2)

### 3.1 참조한 로그 소스

- **증상 카테고리**: 녹화는 성공·전사 누락(STT/transcription) → `api`(Backend) + `network`(LB) + GCS 저장물
- **환경 키**: `app2-entry-prod`(project: app2-entry-interview-prod)

### 3.2 사용한 쿼리

```bash
# session_id로 프로젝트 횡단 프리 텍스트 검색(service/LB/GCS 횡단)
gcloud logging read '"6dfc809d-70fa-4e12-acc8-49337b5138dd" AND timestamp>="2026-04-01T00:00:00+09:00" AND timestamp<="2026-06-05T23:59:59+09:00"' \
  --project=app2-entry-interview-prod --limit=50 --order=asc --format=json

# 당일(2026-05-18 JST)의 api 로그를 session으로 좁힘
gcloud logging read 'resource.labels.service_name="api-entry-interview-production" AND "6dfc809d-70fa-4e12-acc8-49337b5138dd" AND timestamp>="2026-05-18T00:00:00+09:00" AND timestamp<="2026-05-18T23:59:59+09:00"' \
  --project=app2-entry-interview-prod --limit=1000 --order=asc --format=json

# 저장된 전사 본문(GCS)을 직접 확인
gsutil cat "gs://app2-entry-interview-prod-datalake/transcriptions/user_id=37085c94-4f22-491d-aea8-a1ddcc47571f/dt=2026-05-18/20260518-6dfc809d-70fa-4e12-acc8-49337b5138dd-dialogue_text_log.json"
```

### 3.3 원본 로그 / 1차 소스

- `.claude/logs/20260605_session_search_api.json`(50건·횡단 검색)
- `.claude/logs/20260605_session_api_0518.json`(62건·당일 api)
- GCS: `…/transcriptions/…/20260518-10ff066c-…-dialogue_text_log.json`(dialogues 21턴)

### 3.4 추출 타임라인(본 인시던트 관련)

| 시각 (JST) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 10:37:19 | LB | GET `/interview/mobile/custom/company3/10ff066c-…?company_code=company3&job_code=…` 200 | iPhone iOS 18.7 Safari |
| 10:37:22 | BE | dialogue turn0(interviewer 인사) 저장·interview_response 200 | VH 쪽 텍스트 있음 |
| 10:37:32 | LB | POST `/api/upload-video-chunk` 200 | 녹화 청크 전송 성공 |
| 10:37:42 | LB | POST `/api/upload-video-chunk` 200 | 위와 동일 |
| 10:37:48 | BE | applicant turn1 수신. text=`...。` | 지원자 발화 텍스트가 비어 있음(플레이스홀더) |
| 10:38:05 | BE | applicant turn2 수신. text=`...。` | 위와 동일 |
| 10:38:23 | BE | applicant turn3 수신. text=`...。` | 위와 동일 |
| 10:38:41 | BE | applicant turn4 수신. text=`...。` | 위와 동일 |
| 10:39:00 | BE | applicant turn5 수신. text=`...。` | 위와 동일 |
| 10:39:23 | BE | applicant turn6 수신. text=`...。` | 위와 동일 |
| 10:39:39 | BE | applicant turn7 수신. text=`...。` | 위와 동일 |
| 10:39:57 | BE | applicant turn8 수신. text=`...。` | 위와 동일 |
| 10:40:14 | BE | applicant turn9 수신. text=`...。` | 위와 동일 |
| 10:40:40 | BE | applicant turn10 수신. text=`...。` | 위와 동일(총 10턴 모두 비어 있음) |
| 10:40:49 | BE | interview_summary / feedback_report / quality_analysis 시작 | transcription 정상 취득(0.07초), report_id=12657 기존 |
| 10:41:00 | BE | quality analysis 완료(10.40초) | 에러 없음 |
| 10:41:46 | BE | feedback_report 생성 완료(56.45초)·analysis 결과를 GCS에 저장 | 에러 없음 |

### 3.5 확정 사실

1. company-report URL 끝의 UUID는 **sessionId**다(라우트는 `company-report/[sessionId]`). session_id=`10ff066c-…`, user_id=`0d981162-…`, report_id=12657.
2. 면접은 **2026-05-18 10:37~10:40 JST**, **iPhone iOS 18.7 Mobile Safari**, **company3 모바일 custom 면접**(`/interview/mobile/custom/company3/…`)으로 실시됐다.
3. **녹화는 성공**: `/api/upload-video-chunk`가 여러 번 200. 문의의 「영상에 지원자의 음성은 들어 있다」와 정합.
4. **VH(면접관) 쪽 텍스트는 모든 턴에 존재**(인사~각 섹션 질문이 full text). 전사 파이프라인·GCS 저장·리포트 생성은 **에러 없이 완주**(report_id=12657).
5. **지원자(applicant) 쪽 텍스트는 10턴 전부가 완전히 동일한 플레이스홀더 `...。`**(`jq`로 distinct 집계 → `...。`만 10건). 즉 Backend에 도착한 지원자 발화 텍스트가 매 턴 비어 있었다.
6. 각 applicant 턴은 약 17~26초 간격으로 규칙적으로 진행됐다. VH는 빈 답변에도 다음 섹션으로 넘어갔고, 약 3분 20초 만에 면접이 종료됐다.
7. interview_response / synthesize_speech API는 모두 200이며, Backend 쪽의 처리 실패·에러 로그는 없다.

### 3.6 미확정 사항

- 지원자의 발화 텍스트가 빈 `...。`가 된 **프런트 쪽 원인**(음성 인식이 결과를 반환하지 않았는지, 인식 결과가 요청에 실리지 않았는지)은 Backend 로그만으로는 단정할 수 없다. Frontend console 로그(지원자 단말)는 미취득.
- iOS 18.7 Safari 고유의 음성 인식 동작인지, 모바일 custom 라우트 고유의 구현인지는 Phase 3의 코드 조사로 원인을 구분한다.
- 동일 job(company3)의 다른 세션에서도 같은 증상이 나오는지(횡전개)는 미조사.

---

## 4. 원인 분석(Phase 3)

### 4.1 관련 코드

| 역할 | 파일 |
|---|---|
| 면접 라우트 렌더링 | `src/app/interview/mobile/custom/[company]/[sessionId]/page.tsx` → `MobileInterviewScreen` |
| 상태 머신 / 빈 발화 폴백 | `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx`(L449: `const sendMessage = sendMessageRef.current || '...。';`) |
| STT(음성 → 텍스트) | `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts`(WebSocket으로 Google STT에 음성을 스트림 전송) |
| 녹화(리포트 영상) | `hooks/use-user-video-recording.hook.ts` + `hooks/use-upload-video-chunk.hook.ts`(STT와는 별개의 MediaRecorder) |

### 4.2 직접 원인

지원자의 발화 텍스트(`userVoiceMessage` → `sendMessageRef.current`)가 **모든 턴에서 비어 있었기** 때문에, 상태 머신이 `VH_FORCE_START_PROCESSING`의 폴백(무응답 타이머 `URGING_SILENT_THRESHOLD_MS` 경과)으로 `'...。'`를 Backend에 계속 전송했다. 이것이 GCS의 `dialogue_text_log.json`에 10턴 전부 `...。`로 기록됐다(확정 사실 5).

`userVoiceMessage`가 계속 비어 있었던 이유는 **해당 iOS 세션에서 STT WebSocket(`/ws/speech_recognition/stream`)이 한 번도 수립되지 않았기** 때문이다:
- 해당 세션 창(01:37~01:41 UTC)에 iOS 클라이언트에서 `/ws/speech_recognition/stream`으로 들어온 연결이 **1건도 존재하지 않는다**(LB·Backend 어느 쪽에도 accept 로그 없음).
- 반면 같은 날 2026-05-18의 다른 세션에서는 STT WS accept가 29건 있고, 가장 가까운 것은 03:02 UTC(본 세션 종료 후)다. **당시 STT가 전체 장애였다는 사실은 없다** → 본 세션 고유의 실패.
- STT 파이프라인(`useSpeechToText`의 MediaRecorder→WebSocket)과 리포트 영상의 녹화 파이프라인(`useUserVideoRecording`/`useUploadVideoChunk`)은 **별개 계통의 MediaRecorder**다. 녹화 계통은 `upload-video-chunk`가 모든 턴에서 200으로 성공(확정 사실 3). 이 분리가 「영상에는 음성이 있는데 전사는 없다」는 증상을 만드는 구조다.

### 4.3 배경 원인(구조)

- STT가 WebSocket 스트리밍 방식이라 연결이 수립되지 않으면 **페일 사일런트**가 된다. STT가 전혀 동작하지 않아도 면접은 무응답으로 처리되며 끝까지 진행되고, 리포트 생성도 에러 없이 완료된다(report_id=12657). 사용자·운영 쪽은 리포트를 열람할 때까지 이상을 알아챌 수 없다.
- 빈 발화 시의 `'...。'` 폴백은 「무응답으로 막히지 않게」 하기 위한 사양이지만, **「STT 연결 실패」와 「정말 무응답」을 구분할 수 없다**. 모든 턴이 `...。`라는 강한 신호가 나와도 감지·통보하는 구조가 없다.
- iOS Safari는 STT 쪽 MediaRecorder의 mimeType이 `audio/webm` 미지원이면 `audio/mp4`(AAC)로 폴백한다(`getSupportedMimeType`). 녹화 계통이 성공한 이상 마이크 권한·음성 트랙 자체는 취득한 상태이므로, STT 실패는 마이크 사용 불가가 아니라 **STT WebSocket 수립 ~ 음성 스트림 전송 경로**에 국한된다.

### 4.4 미해명점(확정하지 못한 것)

- iOS 클라이언트에서 STT WebSocket이 **왜 수립되지 않았는지**의 최종 확정은 Backend/LB 로그만으로는 불가능하다. `use-speech-to-text.hook.ts`에는 `[VTT-DEBUG]`의 상세 console 로그가 있지만 **지원자 단말의 Frontend console 로그가 미취득**이므로 아래 중 어느 것인지 단정할 수 없다:
  1. WebSocket의 `onopen` 전에 연결 실패(`onerror`/`onclose` code 1006)
  2. `start` 전송 후 `Recognition started`를 받지 못해 MediaRecorder가 시작되지 않음
  3. iOS의 `audio/mp4` 청크가 전송됐지만 Backend STT가 디코딩하지 못해 결과가 비어 있음(다만 이 경우 WS accept 로그가 남아야 하는데, 본 건은 accept 로그 자체가 없음 → 1일 가능성이 높음)
- 동일 job(company3) / 다른 iOS 지원자에게서도 같은 증상이 재현되는지(횡전개·발생 빈도)는 미조사.

### 4.5 원인 구분 방침(로그 추가 = log-planter 건)

Backend 로그만으로는 「STT WS가 수립되지 않은 이유」를 확정할 수 없으므로, **원인 특정에는 Frontend 로그 계측이 필요**하다. `use-speech-to-text.hook.ts`의 기존 `[VTT-DEBUG]`는 `console.log`에 그쳐 서버로 전송되지 않는다. 최소한 아래 항목을 `action-logs`(이미 POST 경로 있음) 등의 서버 전송 로그로 승격하면 다음 재현 시 확정할 수 있다:

| 계측 지점(hook 내) | 취득하려는 정보 |
|---|---|
| `initializeWebSocket`의 `ws.onopen` / `onerror` / `onclose` | WS 수립 여부·close code(1006인지)·URL |
| `getSupportedMimeType()`의 반환값 | iOS에서 `audio/mp4`로 폴백했는가 |
| `ws.onmessage`의 `Recognition started` 수신 여부 | 서버 쪽 인식 시작까지 도달했는가 |
| `recognition_result`의 수신 건수(턴별) | 인식 결과가 0건이었는가 |

### 4.6 결론(현시점의 확신도)

- **확정**: 지원자의 전사가 비어 있는 것은 해당 iOS 세션에서 **STT WebSocket이 수립되지 않아 음성이 스트림 전송되지 않았기** 때문이다. 녹화(영상의 음성)와 STT는 별개 계통이므로 영상에는 음성이 남았다. Backend 처리·리포트 생성·녹화는 모두 정상이며, 원인은 Backend가 아니라 **Frontend STT 경로 / iOS Safari 클라이언트 쪽**이다.
- **미확정**: STT WS가 수립되지 않은 구체적 트리거(연결 실패 / mimeType / 타이밍). 확정하려면 Frontend 계측(log-planter)이나 재현 단말에서의 console 취득이 필요하다.

---

## 6. iOS / WebKit 버전 관점의 심층 분석(Phase 3 추가 조사·2026-06-05)

사용자 가설 「**iOS 버전 / WebKit이 관련돼 있을지도 모른다**」를 검증하기 위한 추가 조사. 결론부터 쓰면 **이 가설은 일부는 맞고 일부는 틀렸다**. 「iOS Safari 고유의 STT 결함이 여러 개 존재한다」는 것은 사실이지만 「iOS Safari 26.x면 반드시 실패한다」는 것은 아니며, **같은 UA에서도 성공한다**. 해당 인시던트(10ff066c)는 그중 mimeType 결함에는 해당하지 않고, **WS가 한 번도 맺어지지 않은** 다른 경로의 실패다.

### 6.1 User-Agent의 사실(LB 로그)

해당 세션(10ff066c)의 UA(LB 로그 확정값):

```
Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.4 Mobile/15E148 Safari/604.1
```

- `CPU iPhone OS 18_7`과 `Version/26.4`(= **Safari 26.4**)가 함께 적혀 있다. Apple의 연도 기반 새 버저닝(Safari/iOS가 "26" 계열로 이행)에 따른 UA로, **새 WebKit / Safari 26 계열**을 나타낸다. 동일 job에 대한 다른 접근에는 `CPU iPhone OS 26_3_1` / `26_4_2`라는 UA도 실재하며(후술), iOS 26 계열이 실기기에서 유통되고 있음이 뒷받침된다.
- `AppleWebKit/605.1.15`는 Safari 엔진의 고정 표기값이다(버전 식별에는 쓸 수 없음). STT 경로에 영향을 주는 것은 `Version/26.x`(Safari 네이티브)인지 `CriOS/`(iOS Chrome)인지 `GSA/`(Google 앱 내)인지의 **브라우저 종류**다.

### 6.2 횡전개: company3 모바일 custom 면접(2026-05-01~06-05)의 단말별 사실

`/interview/mobile/custom/company3`에 진입한 세션을 LB 로그에서 추출해 UA와 브라우저 종류를 분류했다. iOS에도 아래 3계통이 있다:

| 브라우저 종류 | UA 예 | MediaRecorder의 webm 지원 |
|---|---|---|
| Safari 네이티브(`Version/26.x`) | `CPU iPhone OS 18_7 … Version/26.4 Safari/604.1` | **지원함**(실측, 후술 6.3) |
| iOS Chrome(`CriOS/148`) | `CPU iPhone OS 26_x … CriOS/148.0…` | WebKit 기반이라 Safari와 같은 계열. mp4 fallback 사례 있음(6.4) |
| Google 앱 내(`GSA/419`) | `CPU iPhone OS 26_4_2 … GSA/419…` | 위와 동일(WebKit) |

### 6.3 【중요】같은 iOS Safari 26.4에서도 STT 성공 세션이 존재한다

같은 UA(`iPhone OS 18_7 / Version/26.4 Safari`)의 다른 세션 **043a881e**(2026-05-10 02:55 JST, company3 모바일 custom)를 확인:

- applicant 발화 = **12턴 모두 서로 다른 실제 텍스트**(`...。`가 아님) → **STT 성공**.
- 해당 면접 창의 STT backend 로그는 모두 `Client format: 'audio/webm;codecs=opus', encoding=WEBM_OPUS`로 `Started streaming recognition`.
- 즉 **iOS Safari 26.4는 `audio/webm;codecs=opus`의 MediaRecorder를 지원하며**, `getSupportedMimeType()`이 webm을 반환해 STT가 정상 동작했다.

→ **iOS Safari 26.x라는 조건만으로는 STT 실패를 설명할 수 없다**. 해당 인시던트 10ff066c는 같은 UA에서 실패했으므로 **버전 의존이 아니라 세션 고유의 런타임 실패**다(6.6). 이는 사용자 가설에 대한 가장 중요한 반증이다.

### 6.4 또 다른 iOS 고유 결함: mp4 → LINEAR16 오디코딩(mimeType 경로)

다만 「iOS가 webm 미지원이라 `audio/mp4`로 폴백한 경우」에는 **Backend 쪽에 확정적인 결함이 있다**. 전체 기간에서 `Client format`에 `mp4`가 나타난 세션을 검색한 결과:

- 2026-06-01 05:44~의 세션 **bee836a1**(`company3_v2`, `stt=1`, UA = `iPad CPU OS 18_2_1 … CriOS/148`)이 `Client format: 'audio/mp4'`를 전송.
- Backend V1 STT(`app/api/v1/speech_recognition_streaming.py`의 `_determine_encoding_and_heartbeat`)는 **webm+opus와 linear16/pcm 이외를 모두 `LINEAR16`으로 폴백**한다. `audio/mp4`(AAC)를 raw PCM으로 잘못 해석 → `Started streaming recognition: …, LINEAR16` 로그가 연발.
- 결과적으로 이 세션의 applicant 발화는 **32턴 모두 `...。`**(= STT 전멸, 해당 인시던트와 같은 증상).

→ **iOS / iOS Chrome / iOS Google 앱에서 webm을 쓰지 못해 mp4로 폴백하면, Backend가 mp4를 LINEAR16으로 오인해 전사가 전멸한다**는, 재현성 있는 iOS 고유 결함이 별도로 존재한다. 이는 「iOS/WebKit 의존」의 한 측면으로서 사용자 가설을 뒷받침하는 부분이다. 다만 해당 인시던트 10ff066c에는 **해당하지 않는다**(WS accept 로그 자체가 없어 mp4 전송까지 가지 못함).

### 6.5 해당 인시던트 재확인(통신은 살아 있었음 / WS만 없음)

- 해당 iPhone(`Version/26.4`)은 면접 창(UTC 01:37~01:41)에서 `upload-video-chunk`(6회) / `interview_response`(4회) / `synthesize_speech`(2회) / `action-logs`(5회) / `redis`(9회)를 **모두 성공**했다. 단말의 네트워크는 정상.
- 같은 창의 `/ws/speech_recognition/stream` 요청은 iPhone에서는 **0건**. 유일하게 나타난 WS 요청(01:41:24, status 504)은 다른 단말인 **Windows Chrome**에서 `<entry-interview-api-host>`로 보낸 것으로, 본 건과는 무관하다.
- STT backend 로그(`Client format` / `Started streaming` / `Recognition started`)도 같은 창에 **0건**.
- `action-logs`는 LB에 도달했지만 본문은 기록되지 않으므로, Frontend의 STT 실패 상세(WS onerror/onclose code 등)는 서버 쪽에 남아 있지 않다.

→ 네트워크 정상·녹화/API는 전부 성공·**STT WS만 한 번도 맺어지지 않았음**을 재확인. mimeType 결함(6.4)에도 도달하지 않았다.

### 6.6 iOS / WebKit 관점의 결론

| 관점 | 판정 | 근거 |
|---|---|---|
| iOS Safari 26.x면 STT가 반드시 실패한다 | ❌ **틀림** | 동일 UA `Version/26.4`의 043a881e는 webm/opus로 STT 성공(6.3) |
| iOS에서 webm 미지원 → mp4 fallback → Backend가 LINEAR16으로 오디코딩해 전멸 | ✅ **확정(별개 사상)** | 06-01 bee836a1이 mp4→LINEAR16→32턴 전부 `...。`(6.4). 다만 해당 인시던트는 비해당 |
| 해당 인시던트 10ff066c의 직접 원인 | **WS 미수립(세션 고유의 런타임 실패)** | 통신은 정상이나 STT WS 0건·backend 로그 0건(6.5) |

**사용자 가설에 대한 답**: 「iOS/WebKit이 관련」은 **절반은 맞다**. iOS Safari/Chrome의 MediaRecorder가 webm을 내지 않고 mp4가 되는 경우에 Backend가 확정적으로 전사를 전멸시키는 결함(6.4)은 실재하며, 이는 iOS/WebKit에 의존하는 진짜 결함이다. 반면 **해당 인시던트 자체는 버전 의존으로는 설명할 수 없고**, 동일한 iOS Safari 26.4에서 성공 사례가 있으므로 **WS가 맺어지지 않은 세션 고유의 사상**으로 원인이 구분된다(mimeType보다 앞 단계에서 실패).

### 6.7 미해명점(iOS 관점에서 남는 것)

- 10ff066c에서 **왜 WS가 한 번도 `new WebSocket()`에 도달하거나 onopen되지 않았는가**. 후보:
  1. STT hook의 첫 `useEffect` 시점에 `userStream`(MediaStreamProvider 경유)의 audio track이 준비되지 않아 `initializeSpeechRecognition`이 early return(hook L515). 이후 턴마다의 `startVoiceToText`→`initializeWebSocket`도 발화하지 않았거나, `new WebSocket()`이 iOS Safari 26에서 예외 / 즉시 close됐다.
  2. iOS Safari 26의 AudioContext / getUserMedia의 suspend 상태(`use-media-stream.ts`에 resume 시도는 있지만 STT용 MediaRecorder 시작까지 도달하지 못했을 가능성).
  3. 페이지 복귀(bfcache / 백그라운드 전환)로 WS 초기화 타이밍을 놓쳤을 가능성.
- 어느 쪽이든 **Frontend console(`[VTT-DEBUG]`)이 서버로 전송되지 않기** 때문에 Backend/LB 로그만으로는 단정할 수 없다. → **log-planter로 `[VTT-DEBUG]`를 `action-logs` 등의 서버 전송 로그로 승격**하는 것이 확정에 이르는 유일한 길이다(4.5의 계측 표에 더해 `getSupportedMimeType()`의 반환값·`new WebSocket()` 예외 유무·첫 effect에서 `userStream`이 null이었는지를 반드시 포함).
- mp4→LINEAR16 결함(6.4)의 영향 범위(webm 미지원 iOS 단말 비율·다른 job의 발생 건수)는 본 조사에서 미집계. Backend 수정(mp4/AAC를 올바르게 처리 or webm 강제)의 우선순위 판단에는 별도 집계가 필요하다. → **§7에서 집계(2026-06-07)**

---

## 7. mp4 오디코딩 버그 영향 범위 집계(횡전개·2026-06-07)

§6.4의 「v1 STT가 mp4/AAC를 `LINEAR16`으로 오디코딩해 지원자 전사가 전멸하는」 버그에 대해, 수정 우선순위 판단을 위해 영향 범위를 정량화했다. **결론부터 쓰면, mp4 오디코딩과 확정적으로 연결되는 것은 최근의 집중 기간(2026-06-01~06-04) 11개 세션**이며 건수 자체는 작다. 한편 다른 경로를 포함한 「지원자 텍스트가 모든 턴에서 비어 있는(`...。`)」 세션은 같은 기간에 널리 존재하며(28일간 117건, 그중 iOS 계열 37·데스크톱 75), **mp4 버그는 그 전멸 버킷의 일부에 불과하다**. 아래 표는 집계의 입도와 한계를 명기한다.

### 7.0 집계 방법과 로그 소스

| 집계 축 | 소스 | 쿼리/방법 |
|---|---|---|
| 버그 확정 시그널(오디코딩 발생) | Cloud Run `api-entry-interview-production`의 `textPayload:"Unsupported format"` 경고 | §6.4의 `_determine_encoding_and_heartbeat`가 webm+opus / linear16 이외에서 내는 `[STT-DEBUG] Unsupported format '...'`. **이것이 나왔다 = v1이 LINEAR16으로 잘못 폴백했다는 확증** |
| 접속 포맷 분포 | 같은 `textPayload:"Client format:"`(start/resume마다 1행) | 기간 내 정상/이상 포맷의 내역 |
| 「모든 턴이 비어 있는」 세션(증상 기반) | GCS `gs://app2-entry-interview-prod-datalake/transcriptions/**/dt=YYYY-MM-DD/*-dialogue_text_log.json` | 기간 내 2,838개 파일을 일괄 DL → applicant 턴이 모두 `...。`/빈 값인 세션을 추출 |
| 단말·라우트·브랜드 | `http_load_balancer` 로그의 `httpRequest.requestUrl`(`/interview/...`) + `userAgent` | session_id로 interview 라우트의 요청만 조회해 지원자 단말의 UA를 확정 |

**중요한 주의(방법상의 한계)**:
- v1 STT의 `Unsupported format` / `Client format` / `Started streaming` 경고에는 **session_id가 실리지 않는다**(`instanceId`와 접속원 IP만). 따라서 경고는 「접속 클러스터」(120초 이상의 간격으로 끊은 묶음) 단위로만 셀 수 있고, **경고→session_id의 직접 JOIN은 불가**. 본 집계는 경고 클러스터의 시간대를 증상 기반(GCS 전멸)의 iOS 세션 면접 창과 대조해 연결했다.
- 한 번의 면접이 pause/resume으로 여러 WS 연결을 맺으므로 「접속 클러스터 수 ≥ 실제 세션 수」.
- `Unsupported format` 경고 로그는 **2025-08-25(PR: "fix: Add minimal format negotiation") 이후 계속 존재**했다. 그런데도 후술대로 06-01 이전은 0건이다. 이는 「로그가 없었다」가 아니라 「**실제로 v1에 mp4/빈 webm이 들어온 시기가 06-01~04에 집중돼 있었다**」는 것을 보여 준다(로깅 가용성에 의한 아티팩트가 아님).

### 7.1 발생 건수 집계

**(a) v1 STT 오디코딩 경고(확정 시그널) — 전체 보존 기간(2025-08-01~2026-06-07)**

| 포맷 | 경고 행 수 | 접속 클러스터 수(>120s 구분) |
|---|---|---|
| `audio/mp4`(AAC → LINEAR16 오디코딩) | 131 | **12** |
| `audio/webm; codecs=`(codecs 빈 값 → "opus" 판정 누락 → LINEAR16) | 41 | **6** |
| 합계 | 172 | **18** |

- **172행 전부가 2026-06-01~06-04에 집중**(일별: 06-01=121, 06-02=37, 06-03=3, 06-04=11). 그 이전은 경고 로그가 존재하는 상태에서도 **0건**.
- mp4 클러스터 최초 출현 = `2026-06-01T05:44:08Z`(= §6.4의 bee836a1 면접 창 05:44:13~과 일치, 후술 7.1c에서 확증).
- 같은 기간 06-01~04의 `Client format` 접속 내역(접속 클러스터/경고 행이 아니라 Cloud Run 인스턴스 단위의 하한값): `audio/webm;codecs=opus` 4,174행·`audio/webm; codecs=opus`(공백 포함·opus 있음=정상 취급) 192행에 비해, 오디코딩 대상은 `audio/mp4` 131행 / `audio/webm; codecs=`(빈 값) 41행. **정상 webm이 압도적 다수**이며 mp4/빈 webm은 소수파.

**(b) 「지원자 텍스트가 모든 턴에서 비어 있는(`...。`)」 세션 — 증상 기반(GCS, 2026-05-08~06-04, 28일간)**

- 주사 대상: dialogue_text_log **2,838개 파일**(applicant 턴이 있는 2,719개 세션).
- 분류: **모든 턴이 빈 값 117 / 부분적으로 빈 값 423 / 빈 값 없음 2,158**.
- 모든 턴이 빈 117건의 단말 내역(LB UA 기준): **데스크톱 Chrome(Win 56 + Mac 17) = 75, iOS 계열(iPhone/iPad Safari + CriOS + GSA) = 37, Android 2, UA 불명 3**.
- → **「모든 턴이 빈」 세션의 6할 이상은 데스크톱 Chrome**이며, 이들은 webm/opus를 보낼 수 있는 단말이므로 **mp4 버그로는 설명할 수 없는 다른 경로의 실패**(무음·마이크 사용 불가·WS 미수립 = 해당 인시던트 10ff066c형)다. mp4 버그는 전멸 버킷의 일부에 불과하다.

**(c) mp4/빈 webm 오디코딩에 「확정적으로 연결되는」 세션 수**

06-01~04의 iOS 계열·모든 턴이 빈 세션(12건)의 면접 창을 오디코딩 경고 클러스터의 시간대와 대조한 결과, **11개 세션이 경고 클러스터와 시각 일치**(나머지 1건 1e188085는 경계 영역):

| session_id | 면접 창(UTC) | 연결되는 오디코딩 | 라우트/브랜드 | 단말(UA) |
|---|---|---|---|---|
| bee836a1 | 06-01 05:44–05:55 | **mp4** | mobile/custom/company3_v2 | iPad CriOS/148 |
| 7d1e74c8 | 06-01 06:14–06:16 | **mp4** | mobile/custom/company3_v2 | iPad CriOS/148 |
| 927a40d1 | 06-01 06:48–06:50 | **mp4** | mobile/custom/company3_v2 | iPad CriOS/148 |
| d69dca21 | 06-01 08:04–08:09 | **mp4** | mobile/custom/company3_v2 | iPad CriOS/148 |
| 5f94e25b | 06-01 08:24–08:29 | **mp4** | mobile/custom/company3_v2 | iPad CriOS/123 |
| 683d7ebe | 06-01 08:47–08:51 | **mp4** | mobile/custom/company3_v2 | iPad Safari/18.2 |
| 42ddd5ed | 06-02 03:53–03:56 | **mp4** | mobile/custom/company3_v2 | iPad CriOS/148 |
| 1c53e596 | 06-04 03:28–03:30 | **mp4** | mobile/custom/company3 | iPhone CriOS/148(iOS 18.2.1) |
| 698a9446 | 06-04 03:52–03:54 | **mp4** | mobile/custom/company3 | iPad CriOS/148 |
| 9786b74b | 06-01 10:38–10:45 | **빈 webm** | mobile/custom/company3 | iPhone CriOS/146(iOS 26.5) |
| bc2c1f08 | 06-02 07:18–07:22 | **빈 webm** | mobile/custom/company3 | iPhone Safari/26.5 + OPT/6.5(Opera Touch?) |

→ **확정: mp4/빈 webm 오디코딩에 직접 귀속할 수 있는 것은 11개 세션**(mp4 9 + 빈 webm 2). 전부 **company3 / company3_v2의 모바일 custom 면접**이며, 전부 **iOS(iPad / iPhone, CriOS or Safari)**.
→ 경고 클러스터 쪽의 나머지(mp4 12 - 9, 빈 webm 6 - 2)는 부분 빈 세션이나 GCS 전멸 판정에 잡히지 않은 접속에 대응하는 것으로 추정(단정 불가).

### 7.2 영향 단말·조건의 특정

- **오디코딩을 일으키는 단말은 모두 iOS 계열**(iPad / iPhone). 브라우저는 **iOS Chrome(CriOS/123·146·148)과 iOS Safari(Version/18.2·26.5) 둘 다**. Android·데스크톱에서의 오디코딩 경고는 0건.
- **성공(webm/opus)과의 차이**: §6.3의 043a881e(iOS Safari 26.4)는 webm/opus로 STT 성공. **같은 iOS라도 webm을 낼 수 있는 단말은 성공하고, mp4 또는 빈 codecs를 낸 단말만 실패**했다. 즉 실패 조건은 「iOS라는 버전대」가 아니라 「**MediaRecorder가 그 실행 시에 webm+opus를 확정하지 못하고 mp4 또는 codecs 없는 webm으로 떨어졌는가**」라는 **런타임의 포맷 해석 결과**다.
- **2개의 오디코딩 경로**(모두 v1 `_determine_encoding_and_heartbeat`의 판정 누락. §6.4에서 든 mp4 단독이 아니라 빈 codecs webm도 같은 버그):
  1. `audio/mp4`(AAC) → `"webm" and "opus"` 불성립 → LINEAR16.
  2. `audio/webm; codecs=`(codecs 파라미터가 빈 문자열) → `"opus" in format`이 False → LINEAR16. **이는 「webm인데도 실패하는」 놓치기 쉬운 케이스로, §6에는 기재되지 않았던 신규 발견**이다. 프런트의 `getSupportedMimeType()`은 `audio/webm;codecs=opus`를 우선하지만, MediaRecorder가 실제로 해석한 `mediaRecorder.mimeType`(hook L242/696에서 `format`으로 전송)이 빈 codecs의 `audio/webm; codecs=`가 되는 iOS 구현이 존재한다.
- 특정 iOS/WebKit 버전대와 단순하게 대응시킬 **수 없다**(CriOS/123·146·148, Safari 18.2·26.5로 분산. 같은 Safari 26.x에서 성공 사례도 실패 사례도 있음). 로그상으로는 UA가 아니라 **전송 포맷 문자열이 유일한 결정 요인**이다.

### 7.3 영향 job·브랜드 범위

- **mp4/빈 webm 오디코딩에 확정 귀속되는 11개 세션은 모두 company3 / company3_v2**(entry-interview 브랜드, 모바일 custom 라우트). 본 집계의 보존 기간 내에서는 company3 이외의 브랜드에서 오디코딩 경고가 관측되지 않았다.
- 다만 이것이 「company3 고유의 버그」를 의미하지는 않는다. 오디코딩은 **v1 STT WebSocket 경로(`/ws/speech_recognition/stream`)에 iOS에서 mp4/빈 webm이 도착하면 job과 무관하게 발생**하는 구조다(§6.4·v1 코드). company3에 치우친 것은 해당 기간에 **iOS 지원자가 많았고, v1 경로(`stt=1` 레거시 or `stt_ver` 미지정)를 타는 운영이었기** 때문으로 추정.
- **v2 경로(`/v2/ws/speech_recognition/stream`)는 이 버그의 영향을 받지 않는다**: `app/api/v2/speech_recognition_streaming.py`의 `_determine_encoding_and_heartbeat`는 `mp4`→`MP4_AAC`, `m4a`→`M4A_AAC`, `mov`→`MOV_AAC`를 명시적으로 매핑하며, service 쪽도 ExplicitDecodingConfig / AutoDetectDecodingConfig를 지원한다(`app/services/v2/speech_recognition_streaming.py` L101-122). **버그는 v1 STT 경로 한정**이다. `company3_v2` job이라도 URL에 `stt=1`이 붙으면 v1으로 떨어지므로(§6.4의 bee836a1이 바로 이 경우) 「v2 job이니까 안전」한 것은 아니라는 점에 주의.
- 참고: 「모든 턴이 빈」 117건 쪽은 company39(29)·company3(35)·company11(12)·company20_intern(6)·company2/-ap(14)·company9·company63·company30 등 **다수 브랜드에 분산**돼 있다. 다만 전술한 대로 이 중 다수는 데스크톱 Chrome에 기인한 다른 경로의 실패이며, mp4 버그와는 별개 문제다.

### 7.4 집계의 한계·단정할 수 없는 점

- **보존 기간**: Cloud Run 로그는 400일 버킷이 있다(`Unsupported format`은 2025-08-01 기점으로 확인, 0건). 다만 06-01 이전에 v1에 mp4가 도착하지 않았던 이유(운영·라우팅 변경·iOS 점유율 변동 중 무엇인지)는 **본 집계에서는 특정하지 못했다**. 06-01 전후로 무언가가 바뀌어 iOS×v1×mp4 조합이 표면화됐을 가능성이 높지만 원인은 별도 확인이 필요.
- **session_id 미기재**: 경고 로그에 session_id가 없으므로 경고와 증상(GCS 전멸)의 연결은 **시각 대조에 의한 추정**이다. 11개 세션은 시각 일치가 명확하지만, 경고 클러스터 나머지 분의 session 특정은 달성하지 못했다.
- **실제 피해 세션 수의 하한/상한**: 확정 귀속 = 11개 세션(하한·높은 확신도). 「모든 턴이 빈」 117건 중 iOS 37건이 상한 후보지만, iOS에도 webm 성공·진짜 무음·WS 미수립(10ff066c형)이 섞여 있으므로 **mp4 버그의 실제 건수는 11~(많아도 37 미만) 범위**로 보는 것이 타당하다.
- **부분 빈 값 423건**은 본 집계에서 원인을 분해하지 않았다(일부 턴만 STT 누락. mp4 버그라면 「전멸」이 되므로 부분 빈 값은 다른 요인일 가능성이 높음).

### 7.5 횡전개의 결론(수정 우선순위 판단 자료)

> **※ 우선순위 「중~고」는 §7.8(2026-06-07 재검증)에서 「저~중」으로 하향. 이유는 §7.8.5. 본 절의 「확정 11개 세션」도 §7.8.3에서 일과성 실패를 포함한 과대 집계로 판명(확실한 진짜 AAC 단말은 높은 확신도로 1건 미만~수 건).**

- **버그의 실재와 재현성은 확정**(v1 `_determine_encoding_and_heartbeat`의 mp4/빈 codecs webm → LINEAR16 오폴백, 코드로 확인·로그로 접속 클러스터 18개·11개 세션 확증). **발생 시에는 지원자 전사가 전멸**하며, 리포트는 에러 없이 완주하므로 사일런트 피해가 된다(§6.3과 같은 구조).
- **실제 피해 건수는 현시점에서 작다**(확정 11개 세션 / 최근 4일간 집중). 다만 **iOS 점유율·v1 경로 운영이 계속되는 한 재발이 예상된다**는 점, 피해가 「지원자의 발화가 리포트에 1건도 남지 않는」 심각도 높은 증상이라는 점, **수정이 국소적**(v1의 판정에 mp4/m4a/mov/AAC 분기 추가 or v2처럼 AutoDetect, 또는 iOS를 v2 경로로 몰기/webm 강제)이라는 점에서 **우선순위는 중~고**라는 판단 자료를 제시한다(최종 판단은 task-manager/담당자).
- **부차적 발견**: §6.4에서 든 「mp4 단독」뿐 아니라 **`audio/webm; codecs=`(codecs 빈 값)도 같은 오디코딩 경로**에 들어간다. 수정 시에는 이 2개 경로를 모두 커버할 것.

### 7.6 트리거 확정: PR #4127의 `format` 전송 → #4207 리버트로 해소(§7.4 미특정점에 대한 답)

§7.4에서 「06-01 이전에 v1에 mp4가 도착하지 않은 이유는 미특정」이라고 했던 점이 릴리스 이력과의 대조로 확정됐다.

- **#4127 「STT v2의 음성 포맷 전송 수정」**(fix/stt-v2-audio-format, merged 2026-05-29, base `release/20260601`, 작성자 엔지니어)이 STT 시작 메시지(`type: 'start'`)에 `format: mediaRecorderRef.current?.mimeType || selectedMimeTypeRef.current` 필드를 **신규 추가**했다. 3개 파일의 `use-speech-to-text.hook.ts`(`interview-screen-mobile` / `v2/ap` / `v2/mobile`)에 각각 +4행. **6/1 릴리스에 포함됐다.**
- **#4207 「Revert: STT v2의 음성 포맷 전송 수정 (#4127)」**(revert/pr-4127-stt-v2-audio-format, merged 2026-06-04 02:08 UTC, `git revert -m 1`)로 같은 3개 파일에서 `format` 전송과 `selectedMimeTypeRef`를 **모두 취소했다**.
- **시계열이 §7.1의 집계와 완전히 일치**: `[STT-DEBUG] Unsupported format` 경고 172행·접속 클러스터 18개는 **모두 2026-06-01~06-04에 집중**돼 있고 그 이전은 0건이다. 이는 #4127이 6/1에 `format`을 보내기 시작하고 #4207이 6/4에 그것을 멈춘 기간과 일치한다.

**메커니즘(확정)**:
1. #4127 이전에는 start 메시지에 `format` 필드가 **없었다** → v1 backend의 `_determine_encoding_and_heartbeat`는 `format`에서 비롯한 `Unsupported format` 경고를 낼 일이 구조상 없었다(= §7.4의 「0건」은 「v1이 포맷 문자열을 받지 않았다」는 것의 반영이기도 함).
2. #4127이 `mediaRecorder.mimeType`을 그대로 `format`으로 v1에 보내게 만들었다. **#4127의 의도는 「iOS에서 audio/mp4가 된 경우 backend에 올바른 형식을 전달한다」였지만, v1 backend(§6.4)는 mp4/AAC·빈 codecs webm을 `LINEAR16`으로 잘못 폴백하므로**, 올바르게 전달한 포맷이 오히려 오디코딩을 유발해 지원자 전사가 전멸했다(역효과). `interview-screen-mobile`은 v1 STT 경로를 쓰기 때문에, 원래 v2를 위한 수정이 v1 경로까지 말려들게 했다.
3. #4207의 리버트로 `format` 전송이 사라지고 v1은 #4127 이전 동작(`format` 미지정 기본값)으로 돌아갔다 → 6/4 이후 본 오디코딩 경로는 **현재 운영에서는 해소 완료**.

**중요한 미해명점(리버트가 「진짜 수정」인가 「미루기」인가)**:
- 리버트는 #4127 이전 동작으로 되돌렸을 뿐이다. **v1 backend가 mp4를 올바르게 디코딩하지 못하는 근본 결함(§6.4)은 수정되지 않은 채 잔존**한다. `format`을 다시 v1에 보내면(별도 PR로 재도입·다른 경로에서 전송 등) 같은 전멸이 재발한다.
- **#4127 이전의 iOS×mp4 세션이 전사에 성공했는지**는 본 조사에서는 미확인(§7.1의 GCS 주사는 5/8~6/4이며 iOS×mp4를 성공/실패로 분리하지 않음).
  - 만약 #4127 이전부터 iOS×mp4가 (`format` 미지정 기본값 경유로) 성공하고 있었다면 → 리버트는 진짜 수정.
  - 만약 #4127 이전에도 iOS×mp4가 조용히 실패하고 있었다면(경고 로그가 안 나올 뿐) → 리버트는 경고를 없앴을 뿐이며, iOS×mp4 지원자의 전사 누락이라는 **본질적인 v1 결함은 지속**된다. 이 경우 §7.5의 항구 대응(v1에 AAC 분기 / v2처럼 AutoDetect / iOS를 v2 경로로)이 여전히 필요.
  - **이 원인 구분은 「6/1 이전의 iOS 단말 세션에서 지원자 전사가 나오는지」를 GCS에서 확인하면 판정 가능**(다음 액션 후보).

**당초 인시던트 10ff066c(5/18)와의 관계**: 10ff066c는 #4127 머지(5/29)·6/1 릴리스보다 **이전**이므로 본 트리거와는 무관하다. 10ff066c는 §6대로 WS 미수립(mp4 전송에 이르지 않은 세션 고유 실패)의 별개 사상이라는 원인 구분과 정합한다.

**관련 PR**:
- #4127 https://github.com/company1/app1-frontend/pull/4127(원인 도입. merged 2026-05-29, 머지 커밋 81f74de)
- #4207 https://github.com/company1/app1-frontend/pull/4207(리버트. merged 2026-06-04, 커밋 bb44b49)

### 7.7 리버트의 충분성 판정(#4207은 진짜 수정인가 / 2026-06-07)

> **※ §7.8(2026-06-07 재검증)에서 정정. 아래 §7.7의 핵심 결론 「리버트는 경고만 지운 미루기」, 「Group A=11건은 6/1 이전부터 조용히 mp4가 전멸하고 있었다」는 틀렸다.**
> 정정의 핵심: §7.7은 「WS 수립 + Started streaming + recognition_result 0건」을 **mp4/AAC 바이트 투입의 시그니처**로 읽었으나, 이는 잘못된 귀속이다. Google STT의 WEBM_OPUS는 헤더 기반이므로, **실제 바이트가 webm/opus라면 신고한 format이 무엇이든 default 경로(`format` 미전송 시의 `audio/webm;codecs=opus`)에서 정상 디코딩된다**. 반대로 「default=WEBM_OPUS로 처리해 결과 0건」은 「실제 바이트가 webm이 아니었다」는 것만 의미할 뿐, 그 내역이 (a) 실제 AAC 단말, (b) 해당 턴의 MediaRecorder가 webm을 내보내지 못한 일시적 실패, (c) 무음 중 무엇인지는 구분할 수 없다. 실데이터(같은 단말·다른 세션에서의 webm 성공)로 원인 구분을 해 보면, Group A 중 최소 4건은 **같은 단말이 몇 분 뒤에 default=WEBM_OPUS로 전사에 성공**해, 「mp4/AAC 단말」이 아니라 일시적 실패였다. 게다가 사용자 실기기 QA(리버트 후 이전 NG 단말에서 전사가 가능해짐)와 **6/4 같은 단말에서 mp4 신고 전멸 → 리버트 후 webm 성공**의 실측(§7.8)을 근거로, **리버트 #4207은 #4127이 새로 망가뜨린 부분을(webm 실제 바이트 단말에 대해서는) 진짜로 수정했다**고 판정한다. 상세는 §7.8.

§7.6에서 남겨 둔 「**#4207의 리버트는 진짜 수정인가, 아니면 경고만 지운 미루기인가**」를, **6/1(#4127 릴리스) 이전 iOS 세션의 전사 성패**를 GCS dialogue_text_log로 실측해 판정했다.

**【잘못된 결론·§7.8에서 정정】 ~~리버트 #4207은 「경고만 지운 미루기」. iOS×mp4의 전사 누락이라는 v1 backend의 본질적 결함(§6.4)은 6/1 이전부터 조용히 계속되었고, 리버트 후에도 수정되지 않은 채 남아 있다. → §7.5의 v1 항구 대응이 여전히 필요.~~**

#### 7.7.1 판정을 가능하게 한 backend 메커니즘(코드로 확정)

`app/api/v1/speech_recognition_streaming.py`의 `StreamingStartRequest`는
```python
format: str = Field(default="audio/webm;codecs=opus", ...)
```
이며, **start 메시지에 `format`이 없으면(= #4127 이전) backend는 무조건 `audio/webm;codecs=opus`를 기본값으로 채택**한다. `_determine_encoding_and_heartbeat`는 이 기본 문자열에 대해 항상 `WEBM_OPUS` 디코더를 선택한다.

즉 6/1 이전에는 **단말이 실제로 무엇으로 녹음했는지(webm/opus인지 mp4/AAC인지)와 관계없이, backend는 모든 세션을 WEBM_OPUS로 디코딩**하고 있었다. 이는 실측으로 뒷받침했다: 5/8~5/14의 `Client format` 로그는 **500줄 전부 `'audio/webm;codecs=opus'`**, `Unsupported format` 경고는 **0건**(§7.1의 「6/1 이전 0건」의 정체는 「v1이 실제 포맷 문자열을 받지 않았다」는 것).

→ 디코더 정합의 관점에서는 **6/1 전후의 본질은 같다**:
- mp4/AAC로 녹음하는 단말 → 6/1 이전: WEBM_OPUS 디코더에 AAC를 투입(기본 경로) / 6/1~6/4: LINEAR16 디코더에 AAC를 투입(`format` 경로). **둘 다 디코딩 불가로 전멸**.
- #4127의 `format` 전송은 경고 로그를 내게 하고 LINEAR16으로 분기시켰을 뿐, **「webm 외의 것을 올바르게 디코딩하지 못한다」는 결함 자체는 건드리지 않았다**. #4207의 리버트도 마찬가지로 결함 본체는 건드리지 않았다.

#### 7.7.2 실측: 6/1 이전 iOS 세션의 성패(5/8~5/31, company3/company3_v2 모바일 custom)

LB 로그에서 iOS(Safari / iOS Chrome CriOS / Google 앱 GSA)의 면접 세션을 추출(111건)하고, 그중 110건의 GCS dialogue_text_log를 DL해 applicant 턴이 전부 `...。`/빈 값인지로 분류:

| 브라우저 종류 | applicant 있음 합계 | 성공(전부 실제 텍스트) | 일부 빈 값 | 전멸(전체 턴 빈 값) |
|---|---|---|---|---|
| iOS Safari(`Version/...`) | 66 | 46 | 10 | 10 |
| iOS Chrome(`CriOS/`) | 32 | 17 | 7 | 8 |
| iOS Google 앱(`GSA/`) | 9 | 7 | 1 | 1 |
| 합계 | 107 | 70 | 18 | 19 |

(나머지 3건은 applicant 턴 없음=도중 이탈, 1건은 dialogue_text_log 없음)

- **6/1 이전에도 iOS에서 전멸 세션이 상시적으로 발생**(전멸 19건, 5/10~5/27에 분산. 최근 4일에 집중된 6/1~6/4와는 별개로, 훨씬 전부터 존재).
- 성공 세션(70건)의 applicant 텍스트는 **앞뒤가 맞는 일본어**(예: CriOS의 4e5e2bd8 「○○○라고 합니다…」, GSA의 be2ef7e4 「인터넷의 indeed에서 지원했습니다」). **WEBM_OPUS 디코더가 글자를 제대로 내고 있다 = 그것들은 webm/opus 녹음이었다**. AAC를 WEBM_OPUS에 투입해 앞뒤가 맞는 일본어가 나오는 일은 있을 수 없으므로, 성공=webm 녹음이라고 단정할 수 있다.
- **일부 빈 값(18건)은 mp4 오디코딩으로는 생길 수 없다**(mp4 오디코딩은 「전멸」이 된다). 대부분 「14턴 중 1턴만 빈 값」이며, webm 성공 + 진짜 무음 턴으로 해석할 수 있다.

#### 7.7.3 전멸 19건의 내역: 「mp4 오디코딩형」과 「10ff066c형(WS 미수립)」의 원인 구분

전멸 iOS 세션 18건(applicant 있음)에 대해, 면접 시간대의 backend STT 활동(`Started streaming recognition` 유무)으로 발생 메커니즘을 구분했다:

| 메커니즘 | started_streaming | 건수 | 해당 session(브라우저/iOS) |
|---|---|---|---|
| **A: WS 수립·음성을 전송했으나 전체 턴 빈 값 = mp4 오디코딩 시그니처** | >0 | **11** | 709b6946(CriOS18.7.8), 2194ab73(CriOS26.3.1), 32b9317d/308299d9/84117a6d(CriOS26.4.2), 3d685746(CriOS26.5), 1b5f7491(GSA26.4.2), 712ce67f/bdbcb4f4/e6556dea/b57e1d1a(Safari) |
| **B: WS가 한 번도 연결되지 않음 = 10ff066c형(mimeType 이전 단계의 실패)** | 0 | 7(+10ff066c로 계 8) | 7149bbbb/da04757f(CriOS18.2.1), a8a039a8(Safari16.1), 4a5b7842/816f1c88/9ef4bf13/cbece13f(Safari26.x). 해당 인시던트 **10ff066c도 §6.5에서 WS 미수립을 확정함**=Group B(전멸 19건 = A:11 + B:8) |

**Group A의 확증 케이스(완전 분리 시간대)**: **709b6946**(5/21, iOS Chrome 18.7.8, company3_v2, 27턴 전부 빈 값)은 면접 시간대에 다른 세션이 없어 완전히 분리된다.
- `/ws/speech_recognition/stream`(**v1 경로**)에 WS 8회 연결, `Started streaming recognition` 38회(pause/resume 포함).
- 그런데도 `recognition_result` **0건**, applicant 27턴 전부 `...。`.
- backend 로그상의 `Client format`은 당연히 기본값인 `audio/webm;codecs=opus`(`format` 미전송이므로). **「webm으로 처리했는데 디코딩 결과 0」= 투입한 바이트가 webm이 아니었다(= mp4/AAC였다)는 강한 증거**. 6/1~6/4의 bee836a1(mp4→전멸)과 메커니즘이 같고, 차이는 「경고가 나왔는가 안 나왔는가」뿐.

→ **Group A의 11건은 #4127 이전부터 `format` 미전송 상태에서 조용히 전멸하던 mp4(또는 webm으로 바뀌지 않는) 녹음 세션**. 이것이 바로 「리버트는 진짜 수정이 아니다」라는 직접 증거.

#### 7.7.4 판정의 결론(의뢰받은 판정 기준에 대한 답변)

> 6/1 이전에도 iOS×mp4가 실패했다(`format` 미전송이어도 조용히 전멸) → 리버트는 경고만 지웠을 뿐. iOS×mp4의 전사 누락이라는 본질적 결함은 계속됨 → §7.5의 v1 항구 대응이 필요

**이쪽에 해당한다.** 6/1 이전, `format`을 보내지 않던 상태에서도 iOS에서 webm을 내지 못해 mp4가 된 녹음은 **WEBM_OPUS 기본 경로에서 조용히 디코딩에 실패해 전멸**하고 있었다(Group A 11건, 확증 케이스 709b6946). #4207의 리버트는 `format` 전송을 멈춰 `Unsupported format` 경고와 LINEAR16 분기를 없앴을 뿐, **단말이 mp4를 내보내면 다시 전멸하는 v1의 결함(§6.4)은 손대지 않았다**.

- **#4127 / #4207이 바꾼 것은 「경고의 유무」와 「오디코딩 대상(LINEAR16인가 WEBM_OPUS인가)」뿐**이며, 어느 쪽도 mp4/AAC를 디코딩하지 못한다는 점은 그대로. 리버트 후의 운영은 「경고가 나지 않던 6/1 이전 상태」로 돌아갔을 뿐.
- 따라서 **§7.5의 v1 항구 대응은 여전히 필요**(v1에 mp4/m4a/mov→AAC 분기 추가 / v2처럼 AutoDetectDecodingConfig화 / iOS를 v2 경로로 유도 / webm 강제 중 하나). 우선도는 §7.5의 「중~고」를 유지. 리버트는 어디까지나 「#4127이 새로 일으킨 건수 급증(6/1~6/4의 11건)을 멈춘 응급 처치」이며 항구 대응이 아니다.

#### 7.7.5 단정할 수 없는 점·집계의 한계

- **UA만으로는 iOS×mp4와 iOS×webm을 구분할 수 없다**(의뢰에서 지적한 대로). 같은 브라우저 종류(CriOS/GSA/Safari)에서도 성공(webm)과 전멸(mp4)이 섞여 있으며, 녹음 포맷은 `mediaRecorder.mimeType`의 런타임 결정 결과에 좌우된다(§7.2의 결론과 일치). 이번 판정은 UA가 아니라 「**전멸 × WS 수립 × 결과 0건**」이라는 동작 시그니처로 mp4를 추정한 것이다. `format` 미전송이라 backend 로그에 실제 포맷이 남아 있지 않아, **개별 세션이 엄밀히 mp4였는지는 frontend 계측(log-planter) 없이는 확정할 수 없다**. 다만 「WEBM_OPUS로 처리해 전체 턴 결과 0건」이 되는 원인으로 mp4/AAC(또는 빈 codecs webm) 외에 유력한 후보는 없으므로, Group A=mp4 계열이라는 추정은 확도가 높다.
- **병행 세션 때문에 생기는 시각 대조의 한계**: 전멸 시간대의 일부(예: 84117a6d)에는 성공 세션(e82bb8f3)이 병행해, `Started streaming` 건수를 session 단위로 엄밀히 분리할 수 없는 시간대가 있다. Group A의 메커니즘 확증은 완전 분리 시간대인 709b6946에 의존한다. Group A의 나머지 10건은 「시간대 안에 WS 활동이 있고 해당 세션은 전멸」이라는 정합성 기반의 분류(병행이 있는 시간대를 포함하므로, 각각이 확실히 음성을 보냈는지는 개별로는 확증되지 않음).
- **Group B(WS 미수립 7건)는 mp4와는 다른 경로**(10ff066c와 동형: WS가 연결되지 않아 음성 전송에 이르지 못함). 이는 §7.5의 mp4 대응으로는 구제할 수 없는 별개의 문제로, frontend STT 경로의 견고화(§4.5)가 따로 필요. 오래된 iOS Safari 16.x(a8a039a8)는 MediaRecorder 자체의 제약으로 WS까지 가지 못했을 가능성이 높다.
- 이번 집계는 company3/company3_v2의 모바일 custom으로 한정(해당 인시던트의 job 계열). 다른 job의 iOS×mp4 비율은 미집계.

**로그 소스(§7.7에서 추가 취득)**:
- LB: `.claude/logs/20260607150344_app2-entry-prod_network.json` / `20260607150408_*`(company3 모바일 라우트 5/8~5/31, 총 588건)
- api STT: `.claude/logs/20260607151902_app2-entry-prod_api.json`(Client format/Started streaming/Unsupported, 5/8~5/14) 외
- GCS dialogue_text_log: iOS 110세션분(`/tmp/ios_dlogs/`, 집계만·커밋 대상 외)

---

## 7.8 §7.7의 정정: 리버트는 webm 실제 바이트 단말을 진짜로 수정(QA 실기기 증거와 정합·2026-06-07 재검증)

§7.7의 핵심 결론(「리버트는 경고만 지웠을 뿐」, 「Group A=11건은 6/1 이전부터 조용히 mp4가 전멸하고 있었다」)을, **사용자 실기기 QA 증거를 최상위 사실**로 두고 코드 재확인 + 실데이터(user_id 대조·같은 단말 다른 세션의 성패·6/4 리버트 전후의 같은 단말 비교)로 재검증해 **정정한다**.

**결론(먼저 제시)**:
- **리버트 #4207은 실제 바이트가 webm/opus인 iOS 단말(다수파로 추정)에 대해서는 #4127이 새로 망가뜨린 부분을 진짜로 수정했다.** 「경고만 지운 미루기」는 틀렸다.
- §7.7의 「Group A=11건 = 6/1 이전부터 이어진 mp4 오디코딩 시그니처」는 **과대 귀속**. 「WS 수립 + Started streaming + 결과 0건」은 mp4/AAC 바이트의 확증 시그니처가 아니며, **webm이 가능한 단말의 일시적 실패에서도 같은 시그니처가 된다**는 것이 실데이터로 판명되었다.
- 다만 **실제 바이트가 정말로 webm이 되지 않는(AAC 상당) 단말도 소수 실재한다**(완전 분리 시간대의 709b6946이 후보). 항구 대응의 필요 여부는 이 「진짜 AAC 단말」의 건수에 달려 있으며, 건수는 §7.7에서 추산한 11건보다 상당히 적을 가능성이 높다. → §7.5의 v1 항구 대응 우선도를 **「중~고」에서 「저~중」으로 하향**할 것을 제안(§7.8.5).

### 7.8.1 정정의 근거가 되는 backend 메커니즘(코드 확정)

`app/api/v1/speech_recognition_streaming.py`:
- `StreamingStartRequest.format`의 default = `"audio/webm;codecs=opus"`(L30-31 / L58-59에서 확인). **`format` 미전송(#4127 이전 / 리버트 후) → backend는 무조건 WEBM_OPUS 디코더를 선택**.
- `_determine_encoding_and_heartbeat`(L108-122)는 **신고된 format 문자열만으로** encoding을 정하며, 실제 바이트열은 보지 않는다.
- Google STT의 WEBM_OPUS 디코더는 **헤더(EBML/WebM 컨테이너) 기반**. 따라서 **실제 바이트가 webm/opus라면, 신고한 format이 무엇이든(default 경로를 타는 한) 정상적으로 디코딩된다**. 반대로 default=WEBM_OPUS로 처리해 결과가 0건이면 「실제 바이트가 webm이 아니었다」는 것만 의미하며, 그 내용물(진짜 AAC / 일시적으로 깨진 webm / 무음)은 backend 로그만으로는 구분할 수 없다.

→ §7.7의 오류는 「default=WEBM_OPUS에서 결과 0건 ⟹ 실제 바이트는 mp4/AAC」라고 일의적으로 추론한 점. 실제로 **결과 0건의 충분조건은 「webm이 아니다」뿐**이며, 일시적 실패도 포함한다.

### 7.8.2 【결정적】 6/4 리버트 전후·같은 단말에서의 mp4 전멸 → webm 성공(QA 증거의 실데이터 뒷받침)

사용자 QA 증거(「원복 후, 이전 NG 단말에서 전사가 가능해짐」)를 user_id 대조를 통해 실데이터로 재현했다.

**user `6e0eebf3`(6/4, company3 모바일 custom, 같은 단말)의 3세션**:

| session | 면접 시간대(UTC) | applicant 결과 | 해당 시간대의 backend STT(실측·시간대는 분리 확인 완료) |
|---|---|---|---|
| 1c53e596 | 03:28:21–03:29:23 | **전멸(3/3 빈 값)** | `Client format: 'audio/mp4'` ×5·`'audio/webm;codecs=opus'` ×2·Started streaming ×7. **같은 세션 안에서 mp4와 webm이 혼재**(시간대는 1c53e596 단독으로 병행 없음) |
| be53e22a | 05:23:02–05:30:52 | **성공(20/20 실제 텍스트)** | 시간대 05:20–05:45는 `Client format: 'audio/webm;codecs=opus'` 100%·`Unsupported` 0건 |
| ca874ce9 | 05:38:55–05:43:12 | **성공(11/11 실제 텍스트)** | 위와 같음(같은 시간대) |

- 성공 세션의 applicant 텍스트는 앞뒤가 맞는 일본어(「○○대학에서 왔습니다. 아오조라 타로라고 합니다…」).
- **6/4 당일의 배포 / `format` 전송 중지의 실측 타임라인**:
  - web prod revision: 00309(~03:17) → **00310을 03:17:08 UTC에 배포** → **00311을 05:18:47 UTC에 배포**(Cloud Run audit 로그).
  - `[STT-DEBUG] Unsupported format`(= `format`에서 비롯된 mp4 오판정) 경고는 **6/4 03:28이 첫 출현·03:54:23이 마지막**이며, 이후 운영에서 **두 번 다시 나오지 않았다**(6/4 03시대 11건에서 끝. §7.1의 「6/4 이후 0건」과 일치).
  - 즉 **`format` 전송은 6/4 03:54경을 경계로 운영에서 사라졌다**(#4207 리버트의 배포 반영). **1c53e596(03:28)은 `format` 전송이 살아 있던 마지막 시간대에서 mp4를 신고해 전멸, be53e22a/ca874ce9(05:23/05:38)는 `format` 전송이 멈춘 뒤라 default=WEBM_OPUS로 성공**.

→ **같은 단말이 리버트 전에는 mp4 신고 → LINEAR16 오디코딩 → 전멸, 리버트 후에는 `format` 미전송 → default WEBM_OPUS → 성공**. 이 단말의 실제 바이트는 (적어도 일부 턴은) webm/opus로 디코딩 가능했다=**리버트는 이 단말을 진짜로 수정했다**. 사용자 QA 증거와 완전히 정합하는 직접적인 실데이터.

**중요한 함의(§7.7의 가장 큰 오류)**: 1c53e596은 **같은 세션·같은 단말 안에서 mediaRecorder.mimeType이 mp4와 webm 사이에서 흔들린다**는 것을 보여 준다. iOS의 녹음 포맷은 「단말별로 고정」이 아니라 **턴/MediaRecorder 인스턴스마다의 런타임 결정으로 달라진다**. 따라서 「mp4 신고 = 그 단말은 AAC만 낼 수 있다」는 전제는 성립하지 않는다. #4127이 `mediaRecorder.mimeType`을 그대로 보낸 탓에, webm을 낼 수 있는 단말에서도 「우연히 mp4로 결정된 턴」이 LINEAR16으로 오판정되어 전멸했다. 리버트로 default에 고정함으로써 이 흔들림이 흡수되어 webm 실제 바이트가 올바르게 디코딩되게 되었다.

### 7.8.3 §7.7 Group A의 재분류(같은 단말 다른 세션의 성패로 원인 구분)

Group A 11건을 **같은 user의 다른 세션(GCS 전체 16,499개 dialogue_text_log를 user_id로 색인화해 대조)의 성패**로 재분류했다. 리버트 전(모두 6/1 이전·`format` 미전송·default=WEBM_OPUS 경로)이므로, **같은 단말이 다른 세션에서 webm에 성공했다면 「그 단말은 webm을 낼 수 있다=해당 전멸은 AAC가 아니라 일시적 실패」**라고 단정할 수 있다.

| session(전멸) | user | 같은 단말의 다른 세션 | 메커니즘 판정 |
|---|---|---|---|
| 84117a6d (5/27, 빈 값 16) | 482f9dce | **cb793ef4를 +8분 뒤에 성공(실제 텍스트 11)** | **일시적 실패**(같은 단말이 default WEBM_OPUS로 성공=AAC 단말이 아님) |
| 3d685746 (5/26, 빈 값 9) | b4559390 | **10c1e8b3을 +4분 뒤에 성공(실제 텍스트 11)** | **일시적 실패** |
| e6556dea (5/26, 빈 값 16) | f2e79816 | **55a3a27c를 +1분 뒤에 성공(실제 텍스트 13)** | **일시적 실패** |
| 1b5f7491 (5/23, 빈 값 7) | c0d873d8 | a3ad975e를 +8분 뒤에 부분 성공(13 중 실제 텍스트 3) | **일시적 실패**(같은 단말이 webm으로 디코딩 가능) |
| 32b9317d (5/17, 빈 값 10) | 3f9e024d | 308299d9도 전멸(빈 값 16)(같은 user·같은 날) | 지속 실패(AAC 단말 또는 지속적 캡처 실패. frontend 계측으로 확정 필요) |
| 308299d9 (5/17, 빈 값 16) | 3f9e024d | 32b9317d도 전멸(위의 짝) | 위와 같음 |
| 709b6946 (5/21, 빈 값 27) | 9fcaded3 | 단독 세션뿐. **시간대 16:06–16:15 완전 분리**·WS 8회 연결·Started streaming 36회·**recognition_result 0**·27개 전부 빈 값 | **진짜 AAC 후보**(webm 성공 실적 없음 / 완전 분리 상태에서 결과 0건) |
| 2194ab73 (5/10, 빈 값 8) | aa139fbf | 다른 세션은 no_applicant(이탈)라 비교 불가 | 불명 |
| 712ce67f (5/17, 빈 값 16) | 22be2543 | 단독 | 불명 |
| bdbcb4f4 (5/15, 빈 값 16) | bf952af6 | 단독 | 불명 |
| b57e1d1a (5/10, 빈 값 6) | 54cfcc0f | 단독 | 불명 |

**재분류 요약(Group A 11건)**:
- **일시적 실패(같은 단말이 default WEBM_OPUS로 성공한 실적 있음=AAC 단말이 아님): 4건**(84117a6d / 3d685746 / e6556dea / 1b5f7491). 이것들은 §7.7이 「mp4 오디코딩」으로 귀속했으나 **틀렸다**. 실제 바이트는 webm이 가능하며, 해당 턴에서만 MediaRecorder가 webm을 내보내지 못한 일시적 현상(Group B=WS 미수립과는 다른, WS는 연결됐으나 해당 음성이 비었거나 깨진 webm이었던 유형).
- **진짜 AAC 후보(webm 성공 실적 없음·완전 분리 상태에서 결과 0건): 1건**(709b6946). §7.8.1의 메커니즘상 이것은 「실제 바이트가 webm이 아니었다」고 말할 수 있는 유일한 고확도 케이스지만, 그래도 「AAC」인지 「전체 턴 깨진 webm」인지는 backend 로그만으로는 미확정(frontend 계측 필요).
- **지속 실패(같은 user의 2세션 모두 전멸): 1 user 2건**(32b9317d/308299d9). AAC 단말일 가능성은 있으나, 같은 단말의 webm 성공 실적이 없을 뿐 단정 불가.
- **불명(비교 자료 없음): 4건**(2194ab73 / 712ce67f / bdbcb4f4 / b57e1d1a).

→ **「Group A=11건 전부가 mp4 오디코딩」은 부정**. 확실히 AAC 단말이라고 할 수 있는 건수는 **0~최대 7건(진짜 AAC 후보 1 + 지속 실패 2 + 불명 4)의 범위이며, 하한은 거의 0에 가깝다**. 최소 4건은 webm이 가능한 단말의 일시적 실패로 확정.

### 7.8.4 6/1~6/4 「mp4 신고」 단말의 실제 바이트 추정(의뢰 #3에 대한 답변)

§7.1c의 11세션(mp4 신고 9 + 빈 webm 2)에 대해, 같은 user의 다른 날짜/다른 세션에서의 webm 성패로 「mp4를 신고했어도 내용은 webm일 가능성」을 추정했다.

- **mp4 신고 9건 중 user 대조로 webm 성공이 확인된 것은 1c53e596(user 6e0eebf3)뿐**이며, 이는 §7.8.2대로 **같은 단말이 mp4를 신고해 전멸 → 리버트 후 webm으로 성공**=**내용이 webm인(적어도 webm이 가능한) 단말이 mp4를 신고하고 있었다**는 직접 증거.
- 남은 mp4 신고 8건은 같은 user의 다른 세션이 no_applicant(도중 이탈)이거나 단발이라 webm 성공 비교를 할 수 없어 **실제 바이트의 webm/AAC 추정 불가**(단정 회피).
- 결론: 6/1~6/4 「mp4 신고」 단말 중 적어도 일부는 **실제 바이트는 webm이 가능한데 mediaRecorder.mimeType이 mp4로 결정되었을 뿐**(§7.8.2에서 같은 세션 내 mp4/webm 혼재도 확인). `audio/mp4` 신고 ⟹ 내용이 AAC라고 할 수는 없다. 이것이 #4127을 「역효과」로 만든 본질(올바른 mimeType을 보냈는데, 흔들리는 mimeType이 오판정을 유발했다).

### 7.8.5 정정 후의 결론(항구 대응 우선도 재평가)

- **#4127은 새로운 회귀를 낳았고, #4207 리버트는 그것을 진짜로 수정했다**(webm 실제 바이트 단말=다수파에 대해). §7.7의 「미루기」 평가는 철회한다. 운영의 현 상태(리버트 후)는 `format`을 보내지 않고 default=WEBM_OPUS로 고정함으로써, iOS의 mimeType 흔들림을 흡수해 webm 실제 바이트를 올바르게 디코딩하고 있다.
- **남은 항구 대응(§7.5)의 필요 여부는 「실제 바이트가 정말 AAC인 단말이 실재하는지·건수」에 달려 있다**. 이번 재검증에서 확실히 AAC라고 할 수 있는 단말은 **0~최대 7건(확도 높은 진짜 AAC 후보는 709b6946 1건뿐이며, 그것도 미확정)**. §7.7의 「11건」은 일시적 실패를 포함한 과대 집계였다.
- → **§7.5의 v1 항구 대응 우선도는 「중~고」를 철회하고 「저~중」으로 하향**할 것을 제안한다. 이유: (a) 다수파인 webm 단말은 리버트 후의 현 상태에서 정상, (b) 진짜 AAC 단말은 있더라도 극소수(확증 1건 미만~수 건), (c) 리스크는 「`format`을 다시 v1에 보내는 변경(별도 PR)이 들어가면 mimeType 흔들림으로 재발」하는 점에 국한. **항구 대응보다 「v1 STT 경로에 `mediaRecorder.mimeType`을 날것 그대로 보내지 않는다(default 고정 or webm 강제)」는 가드가 비용 대비 효과가 높다**. 진짜 AAC 단말을 구제하기 위한 v1 AAC 분기 / v2 AutoDetect화는, frontend 계측(§4.5)으로 「default WEBM_OPUS에서 결과 0건이면서 녹화 계열도 무음이 아닌」 세션의 실제 수를 측정한 뒤 판단해야 한다.
- **일시적 실패(§7.8.3의 4건 유형: WS는 연결됐으나 해당 턴의 webm이 비었거나 깨짐)와 Group B(WS 미수립: 10ff066c형)는 모두 mp4 대응으로는 구제할 수 없는 별개의 문제**. 최초 인시던트 10ff066c는 이쪽이며, §7.8의 정정은 10ff066c의 원인(WS 미수립)을 바꾸지 않는다.

### 7.8.6 단정할 수 없는 점·이번 재검증의 한계

- **진짜 AAC 단말의 확정은 frontend 계측 없이는 불가**. 709b6946은 「default WEBM_OPUS에서 완전 분리 시간대·결과 0건」이지만, 「실제 AAC」인지 「전체 턴이 깨진/빈 webm」인지는 backend 로그로는 구분할 수 없다(§7.8.1). `getSupportedMimeType()` 반환값·`mediaRecorder.mimeType`·실제 전송 바이트의 매직 넘버 확인을 frontend에서 기록(§4.5 / §6.7의 log-planter)해야 비로소 확정된다.
- **user_id 대조의 전제**: 「같은 user_id = 같은 단말」이라고 가정했다(지원자는 보통 1대의 단말). 다른 단말로 재응시했을 가능성은 완전히 배제할 수 없다. 다만 몇 분 뒤의 연속 세션(+1~+8분)은 같은 단말·같은 세션을 이어 가던 중의 재시도로 보는 것이 자연스러우므로, 메커니즘 판정의 타당성은 높다.
- **비교 자료 부족**: Group A 11건 중 4건, 6/1~6/4 mp4 9건 중 8건은 같은 user의 webm 성공 비교를 할 수 없어 실제 바이트 추정에 이르지 못했다(단정 회피). 이것들의 확정에도 frontend 계측이 필요.
- **리버트의 배포 반영 시각**은 `format`에서 비롯된 mp4 경고의 소멸(6/4 03:54가 마지막)로 실측했으나, revision 00310/00311 중 어느 쪽이 엄밀히 리버트를 포함하는지는 커밋~배포 대조까지는 하지 않았다(경고 소멸의 실측으로 충분히 판정 가능하므로).

**로그 소스(§7.8에서 추가 취득)**:
- GCS 전체 dialogue_text_log 경로 색인: 16,499 파일 → user_id × date × session_id 맵(`/tmp/sess2user.json` / `/tmp/user2sess.json`, 집계만·커밋 대상 외)
- Group A / 6-1~6-4 기간의 sibling 세션 dialogue_text_log: 34건(`/tmp/sibling_dlogs/`, 집계만)
- Cloud Run audit: web prod revision 배포 시각(00310 @06-04T03:17:08Z / 00311 @06-04T05:18:47Z)
- api STT: 6/4 03:25–05:45의 Client format / Unsupported / Started streaming(mp4 경고의 첫 출현 03:28·마지막 03:54), 709b6946 시간대(5/21 16:06–16:15)의 Started streaming 36 / recognition_result 0

---

## 5. 관련 파일

- `docs/work/bug/2026/20260605-company-report-applicant-transcript-missing.md`(이 파일)
- `src/app/interview/mobile/custom/[company]/[sessionId]/page.tsx`
- `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx`(L449 fallback)
- `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts`(STT WebSocket·`getSupportedMimeType` L475~·`initializeWebSocket` L130~·최초 effect의 early return L515)
- `src/types/stt-version.ts`(`getSttWebSocketPath`: 미지정이어도 v1 경로. VAD fallback이 아님)
- `src/app/interview/mobile/custom/[company]/[sessionId]/page.tsx`(`sttVersion` 미지정→component default `'v1'`, 해당 STT 경로가 상시 사용됨)
- `src/utils/media-recorder.ts`(녹화 계열의 mimeType fallback. iOS에서는 `video/mp4`)
- **`app1-ai-backend/app/api/v1/speech_recognition_streaming.py`(`_determine_encoding_and_heartbeat` L108-122: webm/opus·linear16 이외를 LINEAR16으로 잘못 fallback = mp4·빈 codecs webm 전멸의 원인. 버그 지점)**
- **`app1-ai-backend/app/api/v2/speech_recognition_streaming.py`(같은 이름의 함수 L83-108: mp4/m4a/mov를 AAC로 명시 매핑 = v2는 이 버그에 해당하지 않음)**
- **`app1-ai-backend/app/services/v2/speech_recognition_streaming.py`(L101-122: ExplicitDecodingConfig + AutoDetectDecodingConfig. v2가 mp4를 올바르게 다룰 수 있는 근거)**
- 원본 로그: `.claude/logs/20260605_session_search_api.json` / `.claude/logs/20260605_session_api_0518.json` / `.claude/logs/20260607_unsupported_format_90d.json`(§7: Unsupported format 경고 172줄)
- GCS: `gs://app2-entry-interview-prod-datalake/transcriptions/user_id=0d981162-.../dt=2026-05-18/20260518-10ff066c-...-dialogue_text_log.json`
- 횡전개 증거(GCS dialogue_text_log):
  - 성공 예(같은 UA Safari 26.4): `…/dt=2026-05-10/20260510-043a881e-…-dialogue_text_log.json`(applicant 12턴 실제 텍스트)
  - mp4 전멸 예(iOS Chrome): `…/dt=2026-06-01/20260601-bee836a1-…-dialogue_text_log.json`(applicant 32턴 `...。`)
