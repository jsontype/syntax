# 마이크 입력 진단 로그 설계·구현 계획

작성일: 2026-09-24
최종 갱신: 2026-09-25
상태: 진행 중

## 이 파일의 역할

마이크에서 소리가 들어오는지를 서버 진단 로그(action-logs → Cloud Logging)로 알 수 있게 하기 위한 설계와 구현 TODO를 둔다.

- 상류: `bug/2026/20260924-interview-mic-digital-zero.md`, `discussion/2026/20260924-interview-mic-digital-zero.md`
- 관련: PR #5650

## 전제

운영(company13, PC 면접 v1/STT)에서 지원자의 음성이 STT에도 녹화에도 디지털 제로로 도착했다. 로그로 단말 쪽이 원인이라고는 판정할 수 있었지만, 마이크 확인 시점에 이미 무음이었는지는 기록되지 않아 원인 구분에 시간이 걸렸다.

이 계획에서 따르는 결정(discussion D-1~D-5):

- 알고 싶은 것은 「마이크에서 소리가 들어오는가」뿐이다. 기존 음량 로그 `mic_level_summary`를 내보내는 화면을 늘려 알 수 있게 한다
- 로그를 심는 것에 한정한다. 면접과 마이크 확인의 기존 동작은 바꾸지 않는다
- 새 파일·새 이벤트는 만들지 않는다. 기존 음량 계측 `useMicLevelMeter`를 연결하기만 한다
- 마이크 종류(Bluetooth·USB 등)나 디바이스명은 기록하지 않는다
- 마이크 음소거·연결 해제는 기존 `audio_route_change`(`track_mute` / `track_ended`)로 잡을 수 있으므로 추가하지 않는다

스코프 외:

- 모바일 면접. 이미 `useMicLevelMeter`가 연결되어 있다
- PC 면접의 VAD판(`v1/vad`·`v2/vad`). STT 스트림을 사용하지 않기 때문
- 무음을 지원자에게 알리는 UI

## 설계

### 용어

| 용어 | 의미 |
|---|---|
| 디지털 제로 | 마이크에서 소리가 오지 않아 입력이 완전히 0인 상태. 말하지 않을 때의 주변음(RMS 0.001 전후)과는 구별한다 |
| 지원자 턴 | 면접에서 `startVoiceToText`부터 `stopVoiceToText`까지의 구간 |

### 내보내는 로그: `mic_level_summary`(기존 이벤트. 내보내는 화면을 늘림)

기존 진단 로그와 같은 `actionType: 'vh-dialogue-event'`로 전송한다. 마이크 음량을 200ms마다 단말 안에서 측정하고, 구간이 끝났을 때 최소·평균·최대를 1건 전송한다. 1초 미만의 구간은 전송하지 않는다.

| 시점 | 화면 | 구간 |
|---|---|---|
| 마이크를 전환했을 때·화면을 벗어났을 때 | 마이크 확인 화면(VideoBox가 직접 마이크를 취득한 경우) | 취득부터 해제까지 |
| 지원자 턴이 끝났을 때(`stopVoiceToText`) | PC 면접 v1/STT·v2/STT | 지원자 턴 1개 |

```jsonc
{
  "path": "/interview/trial/<sessionId>",
  "actionType": "vh-dialogue-event",
  "metadata": {
    // useActionLogger·useAudioDiagLogger가 붙이는 공통 항목(userAgent / session_id / document_id / event_seq 등)은 생략
    "event_type": "mic_level_summary",
    "segment": "user_turn",   // 이 2개 화면에서는 VH 발화 중 여부를 넘기지 않으므로 항상 user_turn
    "duration_ms": 8400,
    "rms_min": 0.0006,
    "rms_avg": 0.0213,
    "rms_max": 0.1812,
    "rms_samples": 42
  }
}
```

읽는 법:

- 지원자 턴의 `rms_max`가 거의 0 → 해당 턴은 마이크에서 소리가 오지 않았다
- 마이크 확인 화면의 `rms_max`도 거의 0 → 면접 전부터 무음이었다(단말 쪽)
- 마이크 확인에서는 소리가 들어오고 면접에서 0 → 면접 화면으로 이동한 뒤 무음이 되었다
- 마이크 확인에서 전환한 마이크마다 1건이 나오므로, 어느 전환에서 소리가 들어왔는지 알 수 있다

### 변경할 파일

| 파일 | 변경 |
|---|---|
| `src/components/shared/video-box/video-box.tsx` | 직접 취득한 음성 포함 스트림에서 `useMicLevelMeter`를 시작하고, 해제 시 정지한다 |
| `src/components/contents/interview-screen/v1/stt/hooks/use-speech-to-text.hook.ts` | `startVoiceToText`에서 `useMicLevelMeter`를 시작하고, `stopVoiceToText`와 언마운트에서 정지한다 |
| `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts` | v1/STT와 같음 |
| v1/STT·v2/STT의 기존 테스트 | 계측 시작·정지 호출을 검증하는 케이스를 추가 |

### 로그 양

| 화면 | 건수 |
|---|---|
| 마이크 확인 화면 | 취득한 마이크 1개당 1건 |
| PC 면접 v1/STT·v2/STT | 지원자 턴마다 1건(30턴이면 30건) |

기존 진단 로그의 페이지당 상한(300건) 안에 들어간다.

## TODO

### Step 1: PR #5650을 위 설계로 축소

- [x] 새로 만든 hook·lib와 그 테스트를 삭제한다
- [x] 신규 이벤트 `mic_input_state`와 마이크 분류를 삭제한다(`use-audio-diag-logger.hook.ts`·`vh-dialogue-log.ts`는 release와 동일하게 되돌림)
- [x] VideoBox와 v1/STT·v2/STT를 `useMicLevelMeter`의 시작·정지만 하도록 한다
- [x] `speech-to-text-restart-sends-start.test.ts`에 넣은 action-logs 목을 되돌린다(신규 이벤트를 삭제했으므로 불필요)
- [x] 품질 게이트(format / type-check / lint / test)를 통과시킨다
- [ ] dev에서의 확인(미실시)
- 확인 방법: 단위 테스트. dev에서 마이크 확인 화면과 PC 면접(v1/STT·v2/STT 각각)을 끝까지 진행하고, Cloud Logging에 `mic_level_summary`가 위의 건수로 나오는지 본다. OS에서 마이크를 음소거했을 때 `rms_max`가 거의 0이 되는지 본다

## 참조

- 기존 음량 계측: `src/hooks/use-mic-level-meter.hook.ts`
- PC 면접 v2/STT: `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts`
- 모바일에서의 연결 예: `src/components/contents/interview-screen/v2/mobile/hooks/use-speech-to-text.hook.ts`
- 마이크 음소거·연결 해제 로그: `src/app/providers/media-stream-provider.tsx`(`audio_route_change`)
- 마이크 확인 화면의 마이크 취득: `src/components/shared/video-box/video-box.tsx`(`getMediaStream`)
