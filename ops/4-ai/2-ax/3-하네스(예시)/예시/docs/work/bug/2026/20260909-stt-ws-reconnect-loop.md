# STT의 WebSocket이 1분마다 재접속되고 영구 중단 오류가 대량 발생한다

작성일: 2026-09-09
최종 갱신: 2026-09-09
상태: 진행 중
시작점: 오류 로그

## 이 파일의 역할

company3의 세션 하나에서 STT가 무음이 되고, WS 재접속이 1분마다 반복되어 영구 중단 오류가 대량 발생한 건의
환경·증상·원인·수정 필요 여부를 둔다. 재접속 상한이나 판정 방법의 설계는 두지 않는다.

- 하류: `discussion/2026/20260909-stt-ws-reconnect-loop.md` → `plan/2026/20260909-stt-ws-reconnect-loop.md`
- 관련: PR #5420(본 건의 수정), PR #1966(과거의 429 대책·머지 완료), PR #2130(변환 출력 0의 진단 로그·다른 증상)

## 환경·증상

- 발견일: 2026-09-09(Slack의 Cloud Run ERROR 알림으로 탐지)
- 환경: production
- 서비스: `api-entry-interview-production`(asia-northeast1) / 리비전 `api-entry-interview-production-00200-2ts`
- 대상 기업·모집: `company_code=company3` / `job_code=company3-73767a14-4073-4a94-aebd-5035cbb0b296`(급증분은 100% 이 모집 1건)
- 대상 세션: `session_id=0592506e-7bd5-4632-a3c3-eb422a9bbda2` / `user_id=55b68d6c-0b0e-4f7e-a345-684e0fd95679`
- 화면 경로: `/interview/mobile/custom/company3_v2/0592506e-7bd5-4632-a3c3-eb422a9bbda2`
- ATS 연동: `ats3`
- 디바이스: iPhone(iOS 26.6.1) + Chrome iOS(CriOS 152)
- 표시된 오류: 서버 측 `v2 streaming recognition error`(`google.api_core.exceptions.Aborted: 409 Stream timed out after receiving no more client requests.`). 지원자 화면에는 아무것도 표시되지 않았다

### 재현 절차·재현성

1. iPhone의 Chrome에서 AI 면접을 시작하고, 몇 턴을 정상적으로 진행한다
2. 면접 중에 다른 탭으로 이동한다(또는 알림·화면 슬립으로 브라우저가 전면에서 벗어난다)
3. 약 60초 기다리면 iOS가 마이크 트랙을 mute한다
4. 그대로 전면으로 돌아오지 않는다
5. 서버 측에서 약 58초마다 영구 중단 오류가 계속 나오고, 페이지를 닫을 때까지 멈추지 않는다

재현율: 미검증(운영 로그로부터의 재구성뿐). 다만 7일간 `track_mute`는 5개 세션에서 발생했고, 그중 전면으로 돌아오지 않은 1건이 이 증상이 됐다.

### 기대값과 실제 동작

오류 로그가 시작점이므로 탐지 조건·건수·기간으로 기재한다.

- 탐지 조건: `textPayload:"v2 streaming recognition error"`(`api-entry-interview-production`)
- 건수: 9/7 2건 / 9/8 39건 / 9/9 40건(로그 81행·80 conn)
- 그중 78건(96%)이 단일 세션 `e525105a`에서 유래
- 기간: 2026-09-08 23:18Z ~ 2026-09-09 00:39Z(JST 09-09 08:18~09:39, 83분)
- 같은 구간에 Google로의 `streaming_recognize`는 약 409회(409로 인한 재생성 331회 + 영구 중단 78회 = 4.9회/분)
- 기대값: 음성을 보낼 수 없는 접속을 무제한으로 재접속하지 않는다. 지원자에게도 상태가 전달된다

### 원문

Slack 알림(production):

```
[production] 🔴 Cloud Run Service ERROR
Service: api-entry-interview-production
Region: asia-northeast1
Severity: ERROR
Time: 2026-09-09 09:24:21 JST
v2 streaming recognition error
Traceback (most recent call last):
  ...
grpc.aio._call.AioRpcError: <AioRpcError of RPC that terminated with:
    status = StatusCode.ABORTED
    details = "Stream timed out after receiving no more client requests."
>
google.api_core.exceptions.Aborted: 409 Stream timed out after receiving no more client requests.
```

## 사실

### 타임라인

시각은 JST. 전날 저녁에 면접이 깨졌고, 다음 날 아침 페이지가 다시 움직이기 시작했을 때 오류가 대량 발생했다.

| 시각 | 무엇이 일어났는가 | 출처 |
|---|---|---|
| 09-08 17:44:20 | 면접 페이지를 열고, 녹음 준비가 끝났다 | web `vtt_recorder_created`(`document_id=81b2pmvo`) |
| 17:46:14~17:56:33 | 면접이 정상적으로 진행된다. 25턴 분량의 음성이 서버에 도달했다(1턴당 음성 청크 8~35개) | web `vtt_turn_audio_summary` turn=1..25 |
| 17:56:00~17:56:01 | **면접이 완료 처리된다**(`is_finished=true` / `finish_type=manual`). `manual`은 종료 확인 모달 또는 브라우저 뒤로 가기로 빠져나왔을 때의 값 | DB `interview_sessions` |
| 17:56:56 | 지원자가 화면을 벗어난다. 다른 탭·다른 앱·화면 슬립 중 어느 것인지는 로그로 구분할 수 없다 | web `page_visibility_change`(hidden) |
| 17:57:06 | 10초 동안만 화면으로 돌아온다 | 위와 같음(visible) |
| 17:57:07 | 다시 벗어난다. **이후, 돌아온 기록은 한 번도 없다** | 위와 같음(hidden) |
| 17:58:14 | 벗어난 지 67초 뒤, iOS가 마이크를 멈춘다. 여기서부터 음성을 전혀 얻을 수 없게 된다 | web `audio_route_change`(track_mute), `audio_ctx_state_change`(interrupted) |
| 17:59:48 | 서버와의 접속이 오류로 끊긴다. **면접은 여기서부터 1턴도 진행되지 않았다** | web `vtt_ws_error` |
| 09-09 02:50:39 | 단말이 잠깐 깨어나 접속했다가 다시 끊긴다(1회뿐) | web `vtt_ws_error` / `vtt_ws_close` |
| 08:18:04 | 페이지가 다시 움직이기 시작하고, 1분마다의 접속 재시도가 시작된다 | web `audio_ctx_state_change`(running), api |
| 08:18~09:39 | 마이크는 멈춘 상태라 음성은 1바이트도 전송되지 않는다. 서버는 음성이 오지 않은 채 약 58초에 그 접속의 인식을 중단한다. 이를 78회 반복했다(접속 80회 / 절단 79회) | web `vtt_ws_open` / `vtt_ws_close`(close code 1005·clean), api `恒久停止`(영구 중단) |
| 09:39:20 | 마지막 절단 | web `vtt_ws_close` |
| 09:40:02 | 페이지가 닫히고 로그가 끊긴다 | web `audio_ctx_state_change`(interrupted) |
| 09:39 이후 | 새로운 중단은 발생하지 않았다(09-09 10:10 시점) | api |

서버 측은 접속 1건마다 다음을 반복한다. 약 11초 기다린 뒤 "음성이 오지 않는다"며 Google에 의해 끊기고, 접속을 다시 맺는다.
이를 5회 연속하고 포기한 뒤, 인식을 중단하고 지원자 측에 오류를 보낸다. 합계 대략 58초(11초 × 5 + 대기 3.0초).
중단했을 때 지원자의 접속이 이미 없으면 그 오류는 도달하지 않는다.

루프의 주기(인접 간격의 중앙값 59.7초)는 이 58초에 지원자 측의 재접속 대기 1초와 접속 수립 시간을 더한 것과 일치한다.

원본 로그: `.claude/logs/20260908101059_app2-entry-prod_api.json` 외. 집계에 사용한 쿼리는 `resource.labels.service_name`과 `timestamp`에 더해,
`textPayload=~"streamを再作成します"`(stream을 재생성합니다) / `textPayload=~"恒久停止"`(영구 중단) / `jsonPayload.metadata.event_type=~"vtt_"` / `jsonPayload.metadata.session_id="<id>"`.

### 코드 조사

FE(동일한 구현이 7개 파일에 복제되어 있다. 아래 행 번호는 `interview-screen-mobile`)

- `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts:686` — `data.fatal`을 받아 `ws.close()`(인수 없음=close code 1005)
- 같은 파일 `:761-764` — `onclose`에서 `MediaRecorder.stop()`(state가 `recording`일 때)
- 같은 파일 `:772-796` — `onclose`에서 `code !== 1000`이면 **1초 뒤 무조건 재접속**. 횟수 상한·백오프·녹음 상태 확인은 모두 없다
- 같은 파일 `:655-663` — `Recognition started` 수신 시 녹음을 되돌리는 길은 `state === 'paused'`일 때의 `resume()`뿐. `stop()`된 상태(`inactive`)는 대상 외
- 같은 파일 `:1155-1158` — MediaRecorder를 만드는 `initializeSpeechRecognition`은 마운트 시의 effect에서만 호출된다. 재접속 경로가 호출하는 것은 `initializeWebSocket()`뿐
- `src/app/providers/media-stream-provider.tsx:195` — track의 `mute`는 로그만 남긴다(복구 처리 없음)
- `src/hooks/use-audio-diag-logger.hook.ts:304` — `visibilitychange`는 로그만 남긴다(동일)
- `src/hooks/use-wake-lock.hook.ts` — iOS Chrome에서는 Screen Wake Lock을 쓸 수 없으며, 운영 로그에서도 매번 `wake_lock_action=request_failed / NotAllowedError`

동일한 재접속 코드를 가진 7개 파일:

```
src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts
src/components/contents/interview-screen/v1/stt/hooks/use-speech-to-text.hook.ts
src/components/contents/interview-screen/v2/ap/hooks/use-speech-to-text.hook.ts
src/components/contents/interview-screen/v2/mobile/hooks/use-speech-to-text.hook.ts
src/components/contents/interview-screen/v2/mobile-ap/hooks/use-speech-to-text.hook.ts
src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts
src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.ts
```

BE(`app1-ai-backend`)

- `app/services/v2/speech_recognition_streaming.py:75-77` — `MAX_CONSECUTIVE_STREAM_FAILURES = 5`, 백오프 0.2~4.0초
- 같은 파일 `:456-487` — 복구 대상(Aborted / OutOfRange / DeadlineExceeded / InternalServerError)을 상한까지 재생성하고, 넘으면 `logger.exception("v2 streaming recognition error")` → `is_running = False` → fatal 통지
- 같은 파일 `:531` — 응답을 1건이라도 수신하면 연속 실패 카운터는 0으로 돌아간다
- `app/api/v2/speech_recognition_streaming.py:110-120` — `start` 메시지에서 `session.restart()`

### 확정 사실

- 영구 중단 81행(80 conn·9/7~9/9) 중 78행이 단일 세션에서 유래. 기업 횡단 장애가 아니다
- 9/8 이후 stream 재생성이 나온 206 conn 중 **201 conn은 음성을 1바이트도 받지 않았다**(`最終音声受信 なし`(최종 음성 수신 없음)뿐). 음성을 받은 5 conn은 모두 회복했고, 영구 중단되지 않았다
- UA별로는 영구 중단 78건 전부가 iPhone Chrome(CriOS). Windows Edge / Windows Chrome / Mac / iPhone Safari / Android는 0건
- 루프 중에 `vtt_recorder_created`는 한 번도 나오지 않았다. `vtt_start`도 0건. 따라서 보내야 할 음성은 존재하지 않는다
- 루프 중에 `page_visibility_change`는 0건. `hidden`인 채로 상태가 바뀌지 않았다
- `audio_route_change kind=track_mute`는 7일간(9/2~9/9) 5개 세션, 모두 iPhone. 전면으로 돌아온 3건은 `track_unmute`되어 면접을 이어 갔다(그중 1건은 mute 뒤 9턴 지속). 돌아오지 않은 1건이 이 증상
- app1-service1-prod에서도 같은 유형의 연쇄가 1건(9/8 02:09~02:45Z·36회·`/interview/trial/`의 체험 면접·Windows Chrome). **iOS 고유의 문제가 아니다**
- service2는 영구 중단 0건
- **해당 세션의 면접은 완료되어 있다**. `is_finished=true` / `finish_type=manual` / `updated_at=2026-09-08 17:56:01 JST` / `has_video=true`(DB `interview_sessions`). 루프가 일어난 것은 면접이 끝난 뒤
- 상한·영구 중단 코드는 2026-07-29(`202dd602`)에 main에 들어갔으며, 9/8의 급증은 로그 추가에 따른 보이는 방식의 변화가 아니다

### 미확정 사항

**확인한 것**

면접이 완료 처리인지(재응시 안내의 필요 여부 판단) → **완료되어 있었다. 재응시 안내는 불필요**. 2026-09-09에 production의 AlloyDB에서 확인.

```sql
SELECT id, user_id, job_id, session_date, is_finished, finish_type,
       video_url IS NOT NULL AS has_video, transcript_url IS NOT NULL AS has_transcript,
       scene_type, interview_type, created_at, updated_at, deleted
FROM interview_sessions
WHERE id = '0592506e-7bd5-4632-a3c3-eb422a9bbda2';
```

결과: `is_finished=true` / `finish_type=manual` / `session_date=2026-09-08T08:56:00Z` / `created_at=2026-09-08T08:44:25Z` /
`updated_at=2026-09-08T08:56:01Z` / `has_video=true` / `has_transcript=false` / `scene_type=custom` / `interview_type=null` / `deleted=false`。

**확인할 것**

| 확인할 것 | 방법 | 무엇을 위해 필요한가 |
|---|---|---|
| 이 세션의 리포트에 평가가 들어 있지 않은 이유는 무엇인가 | `feedback_reports.id=28177`(`generated_at=2026-09-08T08:44:57Z`)에 대해 `session_evaluations`가 0건. `transcript_url`도 미설정. 백엔드의 리포트 생성 로그를 조회한다 | 본 건의 루프와는 다른 현상일 가능성이 있다. 기업에 대한 리포트 제공에 영향이 있는지 원인 구분한다 |

**확인할 수 없는 것**

- 09-09 08:18에 페이지가 다시 움직이기 시작한 계기. 단말 측 상태는 로그에 남지 않고 `visible`도 기록되지 않아 특정할 수 없다
- 지원자가 화면을 벗어나 간 곳(다른 탭 / 다른 앱 / 화면 슬립). 어느 조작이든 똑같이 `hidden`이 되므로 구분할 수 없다
- `company2-ap`의 `session_id=872ba957-0e85-4fd0-ac9f-6f38ca179dc1`(9/3)에서 마이크가 멈춘 뒤의 동작. 로그가 그 시점에서 끊겨 있어 추적할 수 없다

## 원인

**근본 원인: FE가 "음성을 보낼 수 없는 상태"를 판정하지 않고, WebSocket 재접속만 무조건 반복하는 것.**

1. 백그라운드 전환(`hidden`) 67초 뒤 iOS가 마이크 트랙을 mute한다. WebKit은 복귀 시 이를 `unmute`하지 않을 때가 있다(WebKit Bug 218815. `track.muted`를 JS에서 되돌릴 수단은 없고, `getUserMedia` 재취득이 유일한 회복책)
2. FE에는 mute / `interrupted`에 대한 복구 처리가 없고, 로그만 남긴다(`media-stream-provider.tsx:195`, `use-audio-diag-logger.hook.ts:304`)
3. `onclose`가 MediaRecorder를 `stop()`하는 반면, 재접속 후 녹음을 되돌리는 길은 `paused → resume()`뿐이고 `inactive`는 대상 외(`:655-663`). MediaRecorder를 다시 만드는 경로는 마운트 시에만 있다(`:1155-1158`)
4. 그 상태에서도 `onclose`는 1초 뒤에 재접속한다(`:772-796`). 상한이 없어 페이지를 닫을 때까지 계속된다
5. BE 측의 `Aborted 409` → 5회 재생성 → 영구 중단 → fatal은 **설계대로의 하류 증상**. BE의 버그가 아니다

기각한 가설과 근거:

- **ffmpeg의 변환 출력 0이 원인** → 기각. 영구 중단 80 conn 중 변환 출력이 0이었던 것은 1 conn뿐. 변환 출력 0은 9/2~9/8에 15 conn(1~6건/일) 있지만, 영구 중단에 이른 것은 그 1건뿐이고 나머지 14건은 회복했다. 다른 증상으로 다룬다
- **429 `received metadata size exceeds hard limit`(과거의 원인)** → 기각. PR #1966에서 gRPC의 메타데이터 상한을 해제했고, 9월은 0건
- **서버 장애·기업 횡단 문제** → 기각. 96%가 1개 세션이고, 다른 기업은 9/8 모수 20개 기업 중 연쇄 없음
- **iOS 고유** → 기각. service1에서 Windows Chrome의 같은 유형 연쇄를 실측

## 수정 필요 여부

**필요.**

영향 범위

- 지원자에 대한 실제 피해: 이번 세션에서는 **없음**(면접은 완료되었고 루프는 종료 후에 일어났다). 다만 면접 도중에 같은 상태가 되면 무음인 채로 계속할 수 없게 된다. 7일간의 마이크 정지 5건 중 전면으로 돌아오지 않은 것은 이번 1건뿐이며, 그것도 완료 후였다
- 운영에 대한 실제 피해: 방치된 페이지 1개가 83분 동안 영구 중단 78건·Google `streaming_recognize` 약 409회를 발생시킨다. 오류 건수가 "장애의 확산"을 나타내지 못하게 되고, 알림이 한 사람 분량만으로 임계값을 넘는다
- 환경: production의 entry / service1 두 계통. service2에서는 미발생
- 대상 코드: FE 7개 파일(동일 구현)

결정해야 할 논점 후보(discussion에서 다룬다)

1. FE의 WS 재접속에 상한을 둘 것인가. 둔다면 횟수와 상한 도달 시의 동작
2. 재접속 가부를 무엇으로 판정할 것인가(무조건 / track·recorder의 상태 / BE에서 이유를 수신)
3. BE의 stream 재생성 상한 5회(약 58초)를 바꿀 것인가
4. 상한 도달 시 지원자에게 무엇을 표시할 것인가(UI 변경)
5. 7개 파일에 같은 변경을 넣을 것인가, 공통화할 것인가
6. 마이크 다시 잡기(`getUserMedia` 재취득)를 이번 범위에 포함할 것인가
