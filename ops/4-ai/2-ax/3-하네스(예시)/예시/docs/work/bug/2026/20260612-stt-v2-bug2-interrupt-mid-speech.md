# 버그 ② stt_ver=v2: 사용자 발화 도중에 끼어들기가 발생한다

상위 문서: [`20260612-stt-v2-speech-failure.md`](./20260612-stt-v2-speech-failure.md)(환경·재현 URL·관련 PR 등 공통 사실은 그쪽에 기록)

- **증상**: 사용자가 말하는 도중에 끼어들기가 발생한다(발화 도중 턴이 잘리고 VH가 응답을 시작하거나 응답이 취소되는 동작을 포함하는 것으로 추정)
- **환경**: production / company8(상세는 상위 문서 참조)
- **불명(확인 필요)**: 「끼어들기」가 구체적으로 어떻게 보이는지(VH가 말하기 시작한다 / 전사가 분열된다 등) / 장문 발화 때만인지

---

## 1. 조사 범위

- 마이크 음성 → `MediaRecorder` → WebSocket(`/v2/ws/speech_recognition/stream`) → 백엔드 STT → `interim` / `is_final` 수신 → state machine 전이(`USER_STOPS_SPEAKING` / `USER_INTERRUPTS` / 취소)의 전체 경로
- 프런트: `use-speech-to-text.hook.ts`(v1/stt·v2/stt·v2/ap), `use-enhanced-conversation-state-machine.hook.ts`, VAD hook(`use-voice-capture-and-recognition`)
- 백엔드(app1-ai-backend): `app/api/v2/speech_recognition_streaming.py`, `app/services/v2/speech_recognition_streaming.py`의 is_final 송출 로직과 기존 로그
- v1 경로와의 차분

## 2. 이미 알려진 관련 사실(STT v1/v2 로그 비교 분석 문서 = PR #4137에서)

- v2(Chirp 3)는 중간 결과(interim)를 거의 보내지 않고, **같은 발화에 대해 누적 추가 형식의 `is_final=true`를 여러 번 발화**한다
- 기존 프런트는 「is_final = 1턴 종료」를 전제로 한다. 첫 번째 is_final에서 `CHECK_USER_SPEECH → VH_START_PROCESSING`(API 호출 시작)으로 전이하고, 두 번째 이후의 is_final이 `USER_STARTS_SPEAKING → USER_INTERRUPTS` 경로로 **진행 중인 API 요청을 취소**하는 연쇄가 실제 로그에서 확인됐다
- 상태 머신 이상 `Unexpected state: USER_SPEAKING with event: USER_STARTS_SPEAKING`이 v2에서 빈발
- 이 현상은 **장문 발화(1턴에 여러 문장)에서 드러나며**, 단문 발화에서는 재현되지 않는다
- 음성 포맷 명시화 대응(frontend#4127 / ai-backend#1715, 머지 완료)은 비교 검증 시점에 app2-dev에 배포되지 않았으므로 **효과는 입증되지 않았다**
- **2026-06-12 추기**: 그 후 frontend 쪽 #4127은 2026-06-04의 #4207에서 **리버트됨**(이유는 PR 본문에 기재 없음 · 확인 필요). backend #1715는 main에 그대로 있다. 현재 운영은 프런트가 `format`을 보내지 않고, 백엔드가 기본값 `audio/webm;codecs=opus`로 ExplicitDecodingConfig(WEBM_OPUS)를 항상 적용하는 비대칭 상태(상세는 허브 문서 §3.3)
- 병렬 전송 방지 수정(#4134 「수정 C」 `isFinalHandledRef`: 첫 is_final만 상태 전이)은 방향성이 실제 로그로 뒷받침되지만, 누적 텍스트 처리·발화 확정 타이밍·상태 머신의 v2 대응이 남은 과제로 되어 있다
- 수정을 시도한 PR #4182(턴 판정을 VAD로 일원화)·ai-backend#1756(stream 재접속 안정화)은 **둘 다 미머지이며 이 결함을 해소하지 못했다**는 보고가 있다

## 3. 코드 경로 특정(사전 조사)

### 3.1 수정 C(`isFinalHandledRef`)의 main 반영 상황

`isFinalHandledRef`라는 심볼을 main 브랜치 전체에서 검색한 결과 **해당 없음**. PR #4134의 수정 C는 main에 머지되지 않았다.

### 3.2 `stt_ver=v2`일 때 사용자 발화 처리의 전체 경로

#### 3.2.1 마이크 획득 → MediaRecorder → WebSocket 전송

| 단계 | 파일·행 | 처리 내용 |
|---|---|---|
| 마이크 획득 | `src/hooks/use-media-stream.ts`(`useMediaStream`)| `MediaStreamProvider` 공유 스트림을 획득 |
| MediaRecorder 초기화 | `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:500-609`(`initializeSpeechRecognition`)| `audio/webm;codecs=opus` → `audio/webm` → 기본값의 우선순위로 mimeType을 골라 `MediaRecorder`를 생성 |
| WebSocket URL 결정 | 같은 파일 `:129-187`(`initializeWebSocket`)| `sttVersion='v2'` → `getSttWebSocketPath('v2')` → `/v2/ws/speech_recognition/stream`. 운영 호스트 `app.entry-interview.app0.example`은 `FRONTEND_DOMAIN_PRODUCTION_HOSTS`에 포함되므로 `wss://app.entry-interview.app0.example/v2/ws/speech_recognition/stream`에 접속 |
| start 메시지 전송 | 같은 파일 `:237-243` | `{ type: 'start', language_code: 'ja-JP', sample_rate: 48000 }`을 전송(**`format` 필드 없음**) |
| MediaRecorder 시작 | 같은 파일 `:360-373` | 서버에서 `Recognition started`를 수신한 뒤 `mediaRecorderRef.current.start(100)`를 호출해 100ms마다 `ondataavailable` 이벤트를 발화 |
| 음성 데이터 전송 | 같은 파일 `:559-597` | `ondataavailable`에서 blob을 base64 인코딩해 `{ type: 'audio', data: base64 }`로 WebSocket 전송 |

#### 3.2.2 백엔드: Google STT Chirp 3 → `is_final` / interim의 프런트 송출

| 단계 | 파일·행 | 처리 내용 |
|---|---|---|
| WebSocket 접수 | `app/api/v2/speech_recognition_streaming.py:75`(`websocket_streaming_recognition`)| `/v2/ws/speech_recognition/stream`을 FastAPI WebSocket으로 접수 |
| start 수신 → `StreamingSpeechRecognizerV2.start()` | 같은 파일 `:115-139` | `format` 필드의 기본값은 `"audio/webm;codecs=opus"`. `_determine_encoding_and_heartbeat`가 `WEBM_OPUS`를 반환하고 `recognizer_v2.start(encoding='WEBM_OPUS')`를 호출 |
| ExplicitDecodingConfig 구성 | `app/services/v2/speech_recognition_streaming.py:101-119`(`_requests_iter`)| `WEBM_OPUS`는 `explicit_encoding` 테이블에 포함되므로 `ExplicitDecodingConfig(encoding=WEBM_OPUS, audio_channel_count=1)`가 설정된다. 다만 프런트에서 `format`이 오지 않으면 기본값 `"audio/webm;codecs=opus"`가 적용된다 |
| Google STT 스트리밍 | 같은 파일 `:145-186`(`_worker`)| 별도 스레드에서 `client.streaming_recognize(requests=_requests_iter())`를 실행. `interim_results=True`가 설정되어 있다 |
| is_final / interim 송출 | 같은 파일 `:150-173` | `result.is_final`을 그대로 `recognition_result` 메시지에 담아 `websocket.send_json()`으로 프런트에 전송. Chirp 3의 「1발화 중에 `is_final=True`가 여러 번 발화」하는 특성은 여기서 전혀 필터링되지 않고 날것 그대로 프런트에 도달한다 |

**백엔드에는 is_final에 관한 가드가 없다.** 백엔드는 Google STT가 반환한 `result.is_final`을 그대로 프런트로 전달한다.

#### 3.2.3 프런트: is_final / interim을 받아 onSpeechStart/onSpeechEnd가 어떻게 발화하는가

`use-speech-to-text.hook.ts`(`v2/stt`와 `v2/ap`는 동일한 파일 내용)의 `ws.onmessage`(`:247-398`):

**interim(`is_final=false`) 수신 시**
- `isSpeakingRef.current === false`면 `isSpeakingRef.current = true`로 하고 `onSpeechStart?.(50)`를 호출(행 `:264-267`)
- `stability >= 0.8`인 코드 경로는 모두 주석 처리됨(행 `:306-347`)
- `transcriptRef.current = resultText`만 갱신하고 `onSpeechEnd`는 호출하지 않는다

**is_final(`is_final=true`) 수신 시(매번 실행됨)**
- `isSpeakingRef.current === false`면 `onSpeechStart?.(50)`를 호출(행 `:264-267`)
- 텍스트를 연결해 `userMessageRef.current`, `userVoiceMessage` state를 갱신(행 `:281-294`)
- `isSpeakingRef.current === true`면 `isSpeakingRef.current = false`로 하고 **`onSpeechEnd?.()`를 호출**(행 `:297-300`)

**중요: `isFinalHandledRef`에 의한 가드는 없다(수정 C가 미머지이므로)**. 따라서 Chirp 3가 같은 발화에 대해 `is_final=true`를 N번 보내오면:
- 1번째: `onSpeechEnd` 호출
- 2번째: `isSpeakingRef.current=false` → `onSpeechStart` 호출 → 직후에 `onSpeechEnd` 호출
- 3번째 이후: 위와 같음

즉 **is_final의 발화 횟수만큼 `onSpeechStart` / `onSpeechEnd` 쌍이 발화한다**.

**v2/ap의 차분**: `onSpeechStartCallback` 안에 `volume > 10` 조건이 있지만(행 `:329`), `is_final`을 경유한 `onSpeechStart`는 `volume=50`(더미)으로 호출되므로 조건은 항상 통과한다. v2/ap은 `forceVhNod` atom이 없는 것만 다르다.

#### 3.2.4 state machine의 관련 전이

`use-enhanced-conversation-state-machine.hook.ts`(`interview-screen/hooks/` 공통)가 관리하는 상태 전이:

**is_final 복수 발화가 일으키는 전이 연쇄(구체적인 코드 경로):**

```
[1번째 is_final]
onSpeechEnd → interview-screen-client.tsx:345 onSpeechEndCallback
  → 조건: getCurrentState() === USER_SPEAKING → OK
  → transition(USER_STOPS_SPEAKING) → 상태: IDLE
  → setTimeout(1ms) → transition(CHECK_USER_SPEECH) → 상태: USER_SPEECH_CHECK
  → speechForceEndTimerRef: 5000ms 후 VH_FORCE_START_PROCESSING
  → CHECK_USER_SPEECH callback: 비동기 processUserSpeechAndDetermineAction()
    → isSufficient == true → transition(VH_START_PROCESSING) → 상태: VH_PROCESSING
      → VH_PROCESSING callback: API 호출 시작

[2번째 is_final(사용자가 아직 말하는 중)]
onSpeechStart(50) → onSpeechStartCallback
  → 조건: getCurrentState() === VH_SPEAKING → false(VH_PROCESSING이면 통과)
  → 조건: volume > 10 → true(50 > 10)
  → transition(USER_STARTS_SPEAKING)
    - 현재 상태가 USER_SPEECH_CHECK → 상태: USER_INTERRUPTS
    - 현재 상태가 VH_PRE_PROCESSING → 상태: USER_INTERRUPTS
    - 현재 상태가 VH_PROCESSING → 상태: USER_INTERRUPTS
    - 현재 상태가 USER_SPEAKING → Unexpected state: USER_SPEAKING with event: USER_STARTS_SPEAKING
→ USER_INTERRUPTS callback(:542-554): userSendMessageRequest가 있으면 setCancelRequestId + vhLogger.USER_INTERRUPT
→ transition(USER_STARTS_SPEAKING) → 상태: USER_SPEAKING
onSpeechEnd → onSpeechEndCallback
  → 조건: getCurrentState() === USER_SPEAKING → OK
  → transition(USER_STOPS_SPEAKING) → 상태: IDLE → ...(이하 반복)
```

**VH_SPEAKING 상태 중에 USER_STARTS_SPEAKING이 온 경우**: state machine의 `VH_SPEAKING` 케이스에는 `USER_STARTS_SPEAKING` 전이가 정의되어 있지 않아 `console.warn('Unexpected state: VH_SPEAKING with event: USER_STARTS_SPEAKING')`만 발생하고 상태 전이는 하지 않는다(`:108-113`). 이는 `onSpeechStartCallback`의 `if (getCurrentState() === states.VH_SPEAKING) return;` 가드(:329)로 사전에 막히지만, 이 가드는 `onSpeechStartCallback`에만 있고 `onSpeechEndCallback`에는 대응하는 가드가 없다.

#### 3.2.5 VAD hook(`useVoiceCaptureAndRecognition`)의 v2/stt 경로에서의 사용 상황

`v2/stt/interview-screen-client.tsx`와 `v2/ap/interview-screen-client.tsx`를 전문 확인한 결과, `useVoiceCaptureAndRecognition`은 **import도 호출도 없다**.

main 브랜치의 v2/stt 경로에서는 턴 감지를 STT의 `is_final` 시그널(`useSpeechToText` 안의 `onSpeechEnd`)만이 담당하며 VAD는 사용되지 않는다. PR #4182의 변경(VAD 일원화)은 main에 미머지.

#### 3.2.6 v1(company3) 경로와의 차분

| 비교 항목 | v1 경로 | v2 경로 |
|---|---|---|
| WebSocket 경로 | `/ws/speech_recognition/stream` | `/v2/ws/speech_recognition/stream` |
| `useSpeechToText` 구현 파일 | `v1/stt/hooks/use-speech-to-text.hook.ts` | `v2/stt/hooks/use-speech-to-text.hook.ts` |
| 소스 코드의 차분 | **동일한 내용**(텍스트 비교에서 차이 없음) | **동일한 내용** |
| `format` 필드 전송 | start 메시지에 `format` 없음 | start 메시지에 `format` 없음(같음) |
| 백엔드의 is_final 가드 | 없음 | 없음(같음) |
| is_final의 발화 특성 | 1발화에 1회 → `onSpeechEnd` 1회 | 1발화에 여러 번 → `onSpeechEnd` 여러 번(**이것이 차분의 본질**) |
| `isFinalHandledRef` 가드 | 없음 | 없음(수정 C 미머지) |
| VAD 사용 | 없음 | 없음 |

v1과 v2에서 **프런트 코드는 완전히 공통**이다. 차이는 백엔드의 Google STT v1(company3 경유)과 v2(Chirp 3)의 `is_final` 발화 특성 차이뿐이다.

#### 3.2.7 「발화 도중의 끼어들기」가 사용자에게 어떻게 보이는지를 좌우하는 분기

다음 분기를 열거한다(원인 단정이 아니라 코드상의 동작으로서).

1. **VH의 응답 시작**: 1번째 `is_final`에서 `VH_START_PROCESSING`으로 전이해 API 호출을 시작. 사용자가 아직 말을 계속하고 있어도 VH가 응답 처리를 시작한다
2. **진행 중인 API 요청 취소**: 2번째 이후의 `is_final`에 의한 `USER_INTERRUPTS` 전이 시에 `userSendMessageRequest`가 있으면 `cancelRequestId`가 설정되어 VH Orchestrator의 API 요청이 취소된다(`interview-screen-client.tsx:549-551`)
3. **전사의 분열**: `handleTurnChange` → `clearUserMessage`가 `VH_START_SPEAKING` callback에서 호출되므로, 취소 → 재기동한 경우에는 텍스트가 지워진다
4. **재생 중인 음성 정지**: `VH_START_SPEAKING` callback에서 `stopVoiceToText()`를 호출한다. VH가 음성을 재생 중(`VH_SPEAKING` state)이면 `onSpeechStartCallback`이 조기 return하므로 음성 정지는 트리거되지 않지만, `VH_PROCESSING` 중의 `USER_INTERRUPTS`에서는 음성 취소 + `USER_SPEAKING` 재개가 발생한다

---

## 4. 기존 로그 목록 점검

### 4.1 프런트 쪽 로그 목록

#### `use-speech-to-text.hook.ts`(v2/stt·v2/ap·v1/stt 공통)

| 로그 문구 | 파일:행 | 알 수 있는 것 |
|---|---|---|
| `[VTT-DEBUG] 전송할 시작 메시지:` | `:242` | start 메시지의 내용(`format` 필드 유무를 확인할 수 있음) |
| `[VTT-DEBUG] WebSocket URL: ... sttVersion:` | `:186` | 어느 WS 경로에 접속하는지(v1/v2 판별) |
| `[VTT] 최종 인식 결과:` | `:296` | is_final을 수신할 때마다 출력된다. **여러 번 나오면 누적 추가형이라는 증거** |
| `[VTT] 중간 인식 결과:` | `:353` | interim 수신 시. v2에서는 거의 나오지 않음 |
| `[VTT] 사용자 메시지를 클리어` | `:740` | 턴 구분 타이밍 |
| `[VTT-DEBUG] 최종 결과 처리 중...` | `:271` | is_final 수신을 감지 |
| `[VTT-DEBUG] 현재 userMessage:` / `이번 resultText:` / `갱신 후 userMessage:` | `:272-294` | is_final 수신 시의 텍스트 연결 상황을 추적할 수 있음 |
| `[VTT] WebSocket 연결이 수립되었습니다` | `:210` | WS 접속 타이밍 |
| `[VTT] WebSocket 연결이 끊어졌습니다` | `:439` | WS 끊김 타이밍 |
| `[VTT-DEBUG] WebSocket 연결 끊김:` | `:426` | 끊김 코드·이유·clean 플래그 |
| `[VTT] 음성 인식을 정지합니다` | `:719` | `stopVoiceToText` 호출 |
| `[VTT] 음성 인식을 시작합니다` | `:660` | `startVoiceToText` 호출 |

#### `interview-screen-client.tsx`(v2/stt·v2/ap)

| 로그 문구 | 파일:행(v2/stt 예) | 알 수 있는 것 |
|---|---|---|
| `[InterviewScreen] onSpeechStartCallback triggered, volume (>10):` | `:330` | onSpeechStart 발화와 volume 값 |
| `[InterviewScreen] onSpeechEndCallback triggered` | `:353` | onSpeechEnd 발화(= is_final 수신을 의미) |
| `【callback】USER_STARTS_SPEAKING: 사용자 발화 시작` | `:423` | state machine USER_STARTS_SPEAKING 전이 |
| `✋✋✋【callback】USER_STOPS_SPEAKING: 사용자 발화 종료` | `:429` | state machine USER_STOPS_SPEAKING 전이 |
| `✋✋【callback】CHECK_USER_SPEECH: 발화 내용 확인` / `완료` | `:437-443` | CHECK_USER_SPEECH의 비동기 처리 경계 |
| `🐸 ## Change state: XXX --> YYY` | state machine `:59` | 모든 전이 시도를 로그 출력(Unexpected state도 포함)|
| `Unexpected state: ... with event: ...` | state machine `:68` 외 | 예상 밖 전이의 증거. `USER_SPEAKING with event: USER_STARTS_SPEAKING` 등 |
| `🧪 [테스트] USER_INTERRUPTS 상태, 이벤트:` | state machine `:98` | USER_INTERRUPTS 상태에서의 모든 이벤트를 기록 |
| `✅ [테스트] USER_STOPS_SPEAKING 처리 완료 → USER_SPEECH_CHECK` | state machine `:101` | USER_INTERRUPTS로부터의 정상 회복 |
| `🐸【state】USER_INTERRUPTS: VH의 발화 시작 전 사용자의 발화` | client `:543` | USER_INTERRUPTS state callback 발화 |
| `🐸 🐕🐕 set cancelRequestId` | client `:550` | 취소 ID 설정(= API 요청 취소) |
| `🚫 상태가 변경되었으므로 처리를 중단:` | client `:449` | CHECK_USER_SPEECH 비동기 완료 후에 상태가 바뀌어 있던 경우 |
| `🚫 사용자가 발화 중이므로 처리를 중단(새 발화로 처리됨)` | client `:455` | CHECK_USER_SPEECH 중에 isHumanSpeakingRef가 true가 된 경우 |
| `🔍 [MAIN] sendMessageRef에 설정:` | client `:412` | userVoiceMessage의 변화(= setUserVoiceMessage의 호출 타이밍)|

#### `use-voice-capture-and-recognition.ts`（VAD）

v2/stt·v2/ap에서는 **사용되지 않으므로**(main 브랜치) 로그는 출력되지 않는다.

### 4.2 백엔드 쪽 로그 목록

| 로그 문구 | 파일:행 | 알 수 있는 것 |
|---|---|---|
| `[STT-DEBUG] Client format: '...', encoding=..., sample_rate=..., heartbeat=...` | `api/v2/...py:121` | start 메시지 수신과 encoding 판정 결과 |
| `Started streaming recognition: ..., ...Hz, ...` | `api/v2/...py:137` | 인식 시작 파라미터 |
| `[STT-DEBUG] v2 streaming start: .../recognizers/_ (model=chirp_3, prompt_version=...)` | `services/v2/...py:68` | 인식 리소스와 prompt_version |
| `v2 streaming recognition error` | `services/v2/...py:176` | 예외 발생(스택 트레이스 포함)|
| `WebSocket disconnected` | `api/v2/...py:211` | WS 끊김 |
| `WebSocket error: ...` | `api/v2/...py:213` | WS 에러 |
| `Paused streaming recognition` | `api/v2/...py:165` | pause 커맨드 수신 |
| `Stopped streaming recognition` | `api/v2/...py:204` | stop 커맨드 수신 |

**백엔드에는 Google STT의 원본 응답을 로그로 출력하는 구현이 없다.** `is_final`·텍스트 길이·타임스탬프를 기록하는 로그는 존재하지 않는다.

---

## 5. 추가 로그 후보(로그 설계의 밑재료)

### 5.1 백엔드: Google STT 원본 응답 기록

**삽입 위치**: `app/services/v2/speech_recognition_streaming.py:160-173`(`_worker`의 `for result in response.results:` 안)

**얻고 싶은 정보**:
```python
logger.info(
    "[STT-RESULT] is_final=%s transcript_len=%d confidence=%s stability=%s ts=%s",
    result.is_final,
    len(transcript),
    result.alternatives[0].confidence if result.alternatives else None,
    getattr(result, "stability", None),
    datetime.utcnow().isoformat(),
)
```

**v1/v2 둘 다에 넣어야 하는가**: v2만. v1(`app/services/speech_recognition_streaming.py`)에도 같은 구조가 있다면 비교용으로 추가할 가치가 있다.

**알 수 있는 것**: 같은 발화에서 `is_final=True`가 몇 번 발화했는지, 텍스트 길이의 추이, confidence의 변화. 프런트 로그와 시각으로 대조하면 「프런트가 수신하기까지의 지연」도 측정할 수 있다.

---

### 5.2 프런트: is_final 수신의 번호 매긴 시퀀스 로그

**삽입 위치**: `use-speech-to-text.hook.ts:268-300`(`if (data.is_final)` 블록의 맨 앞)

`isFinalCountRef`(`useRef(0)`)를 추가하고:

```typescript
isFinalCountRef.current += 1;
logWithTime(`[VTT] is_final #${isFinalCountRef.current}:`, {
  text: resultText.slice(0, 50),  // 앞 50자
  textLen: resultText.length,
  prevMessageLen: userMessageRef.current.length,
  stability: data.stability,
  confidence: data.confidence,
  sttVersion,
});
```

`clearUserMessage` 호출 시 `isFinalCountRef.current = 0`으로 리셋.

**v1/v2 둘 다에 넣어야 하는가**: 둘 다. v1에서는 1을 넘지 않음을 확인하기 위한 비교용.

**알 수 있는 것**: 같은 턴 안에서 is_final이 몇 번 왔는지. v2 특유의 누적 추가형 발생을 정량적으로 기록할 수 있다.

---

### 5.3 프런트: state machine 모든 전이의 타임스탬프 포함 기록

**삽입 위치**: `use-enhanced-conversation-state-machine.hook.ts:55`(`transition` 함수의 맨 앞)

현재의 `console.log('🐸 ## Change state: ...')`는 전이 전 상태만 출력하므로, 전이 후 상태와 타임스탬프를 덧붙인다:

```typescript
const ts = Date.now();
console.log(`[SM] ${ts} ${currentState} --[${event}]--> ${newState ?? 'REJECTED'}`);
```

**v1/v2 둘 다에 넣어야 하는가**: 둘 다(state machine은 공통).

**알 수 있는 것**: is_final 복수 발화에 따른 전이의 시계열을 ms 단위로 추적할 수 있다. `USER_INTERRUPTS`가 몇 번, 어떤 간격으로 일어났는지 알 수 있다.

---

### 5.4 프런트: `onSpeechStartCallback` / `onSpeechEndCallback`의 발화 경로 식별

**삽입 위치**: `use-speech-to-text.hook.ts:264-300`(`onSpeechStart?.(50)`와 `onSpeechEnd?.()`의 호출 위치)

```typescript
logWithTime('[VTT] onSpeechStart 발화: is_final 경유', { isSpeakingBefore: isSpeakingRef.current });
// 또는
logWithTime('[VTT] onSpeechEnd 발화: is_final 경유', { isSpeakingBefore: isSpeakingRef.current });
```

**v1/v2 둘 다에 넣어야 하는가**: 둘 다. v1에서는 is_final 1번째에 END가 나오고 2번째는 오지 않지만, v2에서는 여러 번 나온다는 것을 비교하기 위해.

**알 수 있는 것**: `onSpeechEnd`가 1턴 안에서 몇 번 호출됐는지 직접 확인할 수 있다. 로그 파일에서 `[VTT] onSpeechEnd 발화`의 출현 횟수 = is_final 발화 횟수의 간접 증거가 된다.

---

### 5.5 프런트: WebSocket 라이프사이클의 완전 기록

**삽입 위치**: `use-speech-to-text.hook.ts`의 `startVoiceToText`(`:644`)와 `stopVoiceToText`(`:714`)에 다음을 추가:

```typescript
logWithTime('[VTT] startVoiceToText called', {
  isProcessing: isProcessingRef.current,
  wsState: websocketRef.current?.readyState,
  sttVersion,
});
logWithTime('[VTT] stopVoiceToText called', {
  isProcessing: isProcessingRef.current,
  wsState: websocketRef.current?.readyState,
  sttVersion,
});
```

**v1/v2 둘 다에 넣어야 하는가**: 둘 다.

**알 수 있는 것**: VH 발화 시작·종료와 STT start/stop의 대응 관계. 의도치 않은 이중 start나 stop이 발생하지 않는지.

---

### 5.6 프런트: `cancelRequestId` 설정 시의 상태 스냅숏

**삽입 위치**: `interview-screen-client.tsx:549`(`setCancelRequestId(requestIdRef.current)` 직전)

```typescript
logWithTime('[INTERRUPT] cancelRequestId 설정', {
  requestId: requestIdRef.current,
  currentState: getCurrentState(),
  userVoiceMessage: sendMessageRef.current?.slice(0, 50),
  ts: Date.now(),
});
```

**v1/v2 둘 다에 넣어야 하는가**: v2만(v1에서는 USER_INTERRUPTS가 거의 발생하지 않음).

**알 수 있는 것**: 어느 타이밍에 취소가 발생했는지와 그 시점의 메시지 내용·상태가 기록된다.
