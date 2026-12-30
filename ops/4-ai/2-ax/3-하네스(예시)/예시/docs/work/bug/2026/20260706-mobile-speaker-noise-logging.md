# 모바일 스피커 결함(노이즈·음량 불안정) 조사 로그 심기 작업 기록

작성일: 2026-07-06
최종 갱신: 2026-07-06
상태: 구현 중(Phase 1 구현 완료·PR 리뷰 대기)

## 개요

운영 환경의 모바일 면접에서 「스피커에서 노이즈가 발생한다」「음량이 안정되지 않는다」는 결함이 보고되었지만, 모바일 면접 화면은 서버 영속 로그가 거의 연결되어 있지 않아 상황을 파악할 수 없다. 원인 특정을 위한 진단 로그를 심고, QA 환경(dev)에서의 재현 + Cloud Logging 분석으로 원인을 확정한다.

- 관련 PR: #4527(echoCancellation false 전환·6/21) → #4538(revert·6/22) → #4639(다시 false 전환 + console 진단 로그·OPEN)
- 본 작업은 **PR #4639와는 별도 대응**. 동작 변경(echoCancellation)은 포함하지 않고 로그만 먼저 진행한다
- QA 담당자의 환경에서 증상이 재현되는 것을 확인 완료(dev 검증으로 결론 가능)

## 확정 사실(조사 결과)

1. **모바일 면접 화면 3개 구현(`interview-screen-mobile` / `v2/mobile` / `v2/mobile-ap`)에는 VH dialogue 로그가 전혀 없다**(PC 버전에는 `useVHDialogueLogger`를 거쳐 `/api/action-logs` → Cloud Logging 전송이 있다). 모바일에서 서버에 도달하는 것은 `useSttActionLogger`의 VTT_WS 계열뿐
2. 재생 경로는 모바일 주 경로가 `SoundOnlyViewer`(공유 AudioContext + AudioBufferSourceNode / AudioWorkletNode → destination + recordDest). **현재 코드에 GainNode / volume 제어는 존재하지 않는다** → 현재의 음량 변동은 OS / 디바이스 계층에서 발생하고 있다. 다만 과거에는 존재했다: **PR #4241에서 TTS 출력에 0.6배의 GainNode(TTS_PLAYBACK_GAIN)가 삽입되었고, 2026-07-01에 revert(#4636)되어 1.0배로 돌아왔다**. #4241의 존재 자체가 「소리가 너무 크다」는 문제 인식이 이전부터 있었음을 보여 준다
3. `MOBILE_AUDIO_CONSTRAINTS`(echoCancellation 등)는 getUserMedia 인수가 아니라 **취득 후의 `applyConstraints`로 나중에 적용**되며, **실패해도 catch에서 묵살된다**(`media-stream-provider.tsx:48-65`) → 실효값이 관측되지 않는다
4. 현재의 main / dev / 운영은 모두 `echoCancellation: true`
5. 개발자의 iPhone(스피커·dev)에서는 재현되지 않음 → 단말·상황 의존. 「일부 단말에서 OS가 통화 모드(voice-processing)에 들어간다」는 #4527의 기술과 정합
6. **스피커 체크 화면(`interview-setup/speaker-check`)은 면접 화면과 다른 재생 방식(HTMLAudioElement)**으로 소리를 내며, 흐름이 「카메라 → 마이크 → 스피커」 순이라 **재생 시점에 이미 마이크를 취득한 상태**. QA 증언(아래)에서 이 화면에서도 소리 깨짐 → 서로 다른 재생 방식 양쪽에서 깨진다 = 재생 코드 기인설이 약해지고, 「마이크 취득 후의 단말 상태(통화 모드)」 기인설(H1)이 강해진다
7. **2026-07-01~07-02에 음성 관련 수정 4건이 main에 머지**되었다(QA 히어링에서 언급된 「얼마 전에 들어간 수정」에 해당): 7/1 11:52 #4241 게인 revert(음량 0.6→1.0배) / 7/1 16:06 #4642 VH 발화 중에는 마이크 음성을 STT 서버로 보내지 않음 / 7/1 19:56 v2 모바일 전형의 인사 TTS 수정 / 7/2 06:28 인사 누수 수정. **검증 환경에 어느 것이 들어가 있는지에 따라 동작이 달라지는** 점에 주의

## QA 히어링 결과(2026-07-06)

| 질문 | 답변 | 해석 |
|---|---|---|
| AI 면접 중에만 발생하는가? | 면접 중뿐 아니라 **스피커 체크 화면에서 시험 삼아 소리를 재생할 때도 소리가 깨지는 경우가 있다**(단말에 따라) | 다른 재생 방식에서도 깨짐 → 재생 코드 기인설이 약해지고 H1 강화(확정 사실 6) |
| 재현 가능한가? | 이전에는 **면접 화면에 다시 들어갈 때마다 음량이 바뀌는** 현상이 있었다. 7/1 수정(확정 사실 7) 후에는 동작이 바뀌었을 가능성. QA 환경 조사는 다른 담당자가 진행 중 | 「다시 들어가기 = 마이크 재취득」 때마다 바뀜 → H1과 정합 |
| 노이즈는 어떻게 들리는가? | **지직지직·찌릿찌릿·드득드득 깨지는 계열. 큰 음량일 때 특히 찌릿찌릿** | 클리핑(소리 깨짐)의 전형 → peak / clipped_ratio 계측을 설계에 추가(로그 4). 톡톡 끊기는 계열은 아님 → worklet 언더런 계측은 미채택 |
| 음량 상세(보충) | **스피커 설정 때와 면접 때의 음량이 연동되지 않는다**. 동일 계정으로 연속 면접을 할 때, 설정 화면에서 음량을 최소로 해도 **면접 시작 시에는 최대에 가까워지는** 일이 있었다. 「이전 면접 때의 음량을 이어받는」 것처럼 보인다 | 아래 H1-b(iOS 음량 슬롯)로 설명 가능. 앱에 음량을 저장·복원하는 코드는 없으므로(확정 사실 2), 이어받고 있는 것은 OS 쪽 |

미답변(후속 확인 필요): 증상 발생 시의 화면이 아바타 표시인지 음성 전용인지(VRM 경로 대응 필요 여부) / 재현된 것이 7/1 수정 전인지 후인지.

검증 환경은 **dev에서 실시하기로 결정**(2026-07-06). dev에는 7/1-2 수정이 들어가 있고, 운영과의 차이는 음량 조정(게인 revert) 정도라는 판단.

## 원인 가설

| # | 가설 | 판별하는 로그 |
|---|---|---|
| H1 | AEC 활성 → OS 통화 모드 → 출력 왜곡·음량 저하(PR #4639의 가설·가장 유력) | audio_env_snapshot(outputLatency / sampleRate의 변화) + vh_playback_end의 RMS |
| H1-b | H1의 구체적 메커니즘: **iOS의 음량 슬롯 전환**. iOS는 「미디어 음량」과 「통화 음량」을 독립적으로 기억한다. 마이크 취득(AEC 활성)으로 통화 모드에 들어가면 적용 대상이 통화 음량 슬롯으로 바뀌어, **이전 통화(=이전 면접)의 음량을 이어받는다** → 「설정 화면에서 최소로 했는데 면접 시작 시에는 최대에 가깝다」「이전 음량을 이어받은 것처럼 보인다」를 설명. 작게 만든 신호를 통화 음량 최대로 증폭하면 클리핑(찌릿찌릿)으로도 이어진다 | 단말의 물리 음량은 Web에서 읽을 수 없으므로 직접 관측은 불가. 간접 관측: (a) audio_env_snapshot의 모드 전이 마커, (b) **「로그상의 신호(RMS/peak)는 정상인데 체감은 폭음·소리 깨짐」이라는 조합 자체가 OS 출력단의 증거**(소거법) |
| H2 | AudioContext state 전이(iOS `interrupted` / suspended)에 의한 재생 중단 | audio_ctx_state_change |
| H3 | 재생 데이터 단계(암묵적 리샘플링·버퍼 이음매·decode) | vh_playback_start의 sample_rate_mismatch, planned vs actual duration |
| H4 | 출력 경로 변화(Bluetooth / 이어폰) | audio_route_change |
| H5 | 특정 기종·OS 의존 | userAgent(useActionLogger가 자동 부여) 집계 |

## 로그 설계(8종)

### 전체 그림(왜 이 8종인가)

증상은 「모바일에서 노이즈가 나고 음량이 안정되지 않는다」. 앱에는 음량을 바꾸는 코드가 존재하지 않으므로, 범인은 앱 바깥(스마트폰의 OS·단말의 오디오 처리)에 있다. 다만 console.log는 지원자의 단말 안에만 남아 운영에서는 볼 수 없으므로, **모든 로그를 기존 서버 전송 기반(→ Cloud Logging)에 실어, 세션 ID로 「그 면접에서 음성 주변에 무슨 일이 있었는지」의 연표를 나중에 조회할 수 있게 하는** 것이 목적. 8종의 로그는 각각 원인 후보(가설 H1~H5)의 흑백을 가리는 「질문」에 1:1로 대응한다:

| 답하고 싶은 질문 | 로그 |
|---|---|
| 마이크 취득 순간에 설정은 적용되었는가? 출력 특성이 바뀌었는가?(H1) | 1. audio_env_snapshot |
| 재생 엔진이 OS에 의해 중단되지 않았는가?(H2) | 2. audio_ctx_state_change |
| VH는 언제 말하고 있었는가?(모든 로그의 시간축 기준) | 3. vh_speaking_start/end |
| 그 재생은 물리적으로 정상이었는가? 음량 실측치는?(H1/H3) | 4. vh_playback_start/end·5. vh_playback_error |
| AEC를 끄면 VH의 목소리가 정말 마이크로 되돌아 들어오는가?(false 전환의 부작용 측정) | 6. mic_level_summary |
| Bluetooth·이어폰 전환이 증상과 겹치지 않는가?(H4) | 7. audio_route_change |
| 면접 전(스피커 체크) 시점에 이미 소리가 깨지는 단말 상태인가?(H1) | 8. 스피커 체크 화면의 로그 |

단말의 기종·OS(H5)는 전송 기반이 userAgent를 자동 부여하므로 전용 로그는 불필요.

전송 기반: contents 계층은 `useVHDialogueLogger`(session_id 포함), providers / shared 계층은 `useActionLogger` + `actionType: 'vh-dialogue-event'`(`useSttActionLogger`와 같은 방식. sessionId는 pathname에서 베스트 에포트로 추출). 이벤트 상수는 `src/types/vh-dialogue-log.ts`의 `VH_EVENTS`에 추가.

### 1. `audio_env_snapshot`(media-stream-provider.tsx)

**왜 추가하는가**: 스마트폰 OS는 echoCancellation(AEC)이 켜진 상태로 마이크가 취득되면 「이건 통화다」라고 해석해 단말 전체를 통화 모드로 전환하는 경우가 있으며, 그 경우 스피커 출력에도 통화용 음성 처리가 적용되어 왜곡·음량 변동이 일어난다. 이것이 가장 유력한 가설(H1). 이 로그는 건강 검진의 스냅숏처럼 **마이크 취득·설정 적용의 각 순간의 「실제 상태」**를 기록한다. 구체적으로는 (a) echoCancellation 등이 **지정한 대로 적용되었는지**(단말은 아무 말 없이 무시할 수 있고, 현재 코드는 실패를 묵살한다), (b) 취득 전후로 **소리의 출력 특성(outputLatency / sampleRate)이 바뀌었는지**(바뀌었다면 통화 모드 전이의 직접 증거).

- phase: `gum_success`(getUserMedia 성공 직후) / `constraints_applied` / `constraints_failed`(applyConstraints 성공 여부) / `stream_replaced`(replaceStream 후)
- fields: `echo_cancellation` / `noise_suppression` / `auto_gain_control` / `mic_sample_rate`(track.getSettings()의 **실효값**), `apply_error_name`, `ctx_state` / `ctx_sample_rate` / `base_latency` / `output_latency`(공유 ctx를 참조할 수 있는 경우)
- 목적: H1의 직접 증거(마이크 취득 전후의 출력 특성 변화) + 「echoCancellation 변경이 실제로 적용되었는가」 관측

### 2. `audio_ctx_state_change`(audio-context-provider.tsx)

**왜 추가하는가**: 브라우저의 음성 재생 엔진(AudioContext)은 전화 착신·다른 앱의 소리·OS 사정 등으로 일시 정지(suspended)되거나 중단(iOS 고유의 interrupted)되는 경우가 있다. 재생 끊김이나 음량 급변이 「엔진의 상태 변화」와 같은 시각에 일어났다면 원인은 거기에 있고(H2), 일어나지 않았다면 이 가설을 제외할 수 있다. 엔진의 상태가 바뀐 순간을 모두 기록한다.

- 기존 statechange 리스너(117행)는 selectedSinkId가 있을 때만 등록되는 조건부이므로, **상설 감시 useEffect를 신설**. ctx 생성 직후에 최초 스냅숏(`phase: 'ctx_created'`)도 전송
- fields: `ctx_state`(running / suspended / interrupted), `ctx_sample_rate`, `output_latency`

### 3. `vh_speaking_start` / `vh_speaking_end`(기존 이벤트의 모바일 이식)

**왜 추가하는가**: 「VH가 언제부터 언제까지 말했는가」라는 연표의 뼈대가 되는 로그. 다른 모든 로그는 이 연표와 시각을 대조해 「VH 발화 중에 무슨 일이 있었는지」를 읽으므로, 이것이 없으면 분석이 성립하지 않는다. PC 버전 면접 화면에는 이미 있지만 모바일 3개 화면에는 없으므로, 같은 구조를 그대로 이식한다.

- 위치: 각 화면의 `addTransitionCallback(events.VH_START_SPEAKING / VH_STOPS_SPEAKING)` 안
  - `v2/mobile-ap/interview-screen-mobile-ap-client.tsx:456,469`
  - `interview-screen-mobile/interview-screen-mobile.tsx:464,476`
  - `v2/mobile/interview-screen-mobile.tsx`의 동등한 위치
- PC 버전 `v2/ap/interview-screen-client.tsx:147(logger 초기화),503,518`과 같은 패턴

### 4. `vh_playback_start` / `vh_playback_end`(sound-only-viewer.tsx·신규)

**왜 추가하는가**: 「음량이 안정되지 않는다」는 체감을 수치로 만들기 위한 로그. 실제로 스피커로 소리를 내보내는 부품(SoundOnlyViewer) 안에서, 재생 중인 소리의 크기(RMS ≒ 음량 실측치)를 0.2초마다 측정해 발화 1회분의 통계(최소/평균/최대)로 기록한다. 「3번째 발화부터 평균 음량이 절반으로 떨어졌다」처럼 읽을 수 있다. QA 답변에서 노이즈가 「찌릿찌릿 깨지는 계열(클리핑)」로 판명되었으므로, **peak(최대 진폭)와 clipped_ratio(진폭이 상한 근처에 붙은 샘플 비율)를 추가**해 소리 깨짐을 직접 검출한다. 아울러 노이즈의 다른 원인 후보(H3)도 감지한다: 음성 데이터와 재생 엔진의 샘플레이트 불일치(브라우저가 암묵적으로 변환해 음질이 열화될 수 있음)와, 예정 재생 시간과 실측의 어긋남(소리가 막히거나 끊긴 증거).

**읽을 때의 주의**: RMS / peak는 OS의 음량 증폭 **전**의 신호 레벨. 「로그상으로는 정상인데 체감은 폭음·소리 깨짐」이라면 원인은 OS 출력단(H1/H1-b)이라고 판정할 수 있다(소거법으로 기능한다).

- start: `audio_type`, `buffer_count`, `buffer_sample_rate`, `ctx_sample_rate`, `sample_rate_mismatch`, `ctx_state`, `output_latency`
- end: `planned_duration_ms`(Σ buffer.duration), `actual_duration_ms`(실측), `rms_min/avg/max`, `rms_samples`, **`peak`, `clipped_ratio`(QA 답변을 받아 추가)**, `ended_reason`(completed / aborted)
- RMS 계측: 재생 노드에서 AnalyserNode로 분기 접속(출력에 영향 없음), 200ms 간격으로 축적 → 발화 종료 시에 집계해 1건 전송

### 5. `vh_playback_error`(sound-only-viewer.tsx catch 151행)

**왜 추가하는가**: 재생이 실패해도 현재는 브라우저 console에만 출력되므로 운영에서는 아무도 알아차릴 수 없다. 에러 발생 자체가 증상의 중요한 단서이므로 서버에 남긴다.

- 현재 console.error뿐인 재생 에러를 서버로

### 6. `mic_level_summary`(모바일 2개의 use-speech-to-text.hook.ts)

**왜 추가하는가**: echoCancellation을 끄면(false로 함 = PR #4639의 변경), VH의 목소리가 스피커 → 공기 → 마이크로 되돌아오는 「에코 유입」으로 발화 오검지나 전사 혼입이 일어날 우려가 있다(이전 revert #4538의 이유. 다만 실측된 적은 한 번도 없다). 이 로그는 **VH가 말하는 동안의 마이크 음량**과 **지원자 턴 중의 마이크 음량**을 나누어 기록한다. VH 발화 중에 마이크가 크게 울린다면 에코 유입은 실재하며 그 크기도 알 수 있다. false 전환의 부작용을 처음으로 데이터에 근거해 판단할 수 있게 된다.

- PR #4639의 계측 코드를 토대로 수정: ① 예비 `new AudioContext()` 생성 삭제(공유 ctx가 없으면 건너뜀) ② cleanup에 disconnect 추가 ③ 2초마다 console에 흘려보내던 것 → **구간 집계 후 서버 전송**
- `isVHSpeaking`을 ref/getter로 hook에 전달하고, `segment: 'vh_speaking' | 'user_turn'`으로 RMS를 구분해 축적. 구간 전환 시에 직전 구간의 통계를 1건 전송
- fields: `segment`、`duration_ms`、`rms_min/avg/max`
- 목적: AEC 무효화 시의 에코 유입(#4538의 우려) 정량 관측

### 7. `audio_route_change`(media-stream-provider.tsx)

**왜 추가하는가**: 소리의 출구·입구(내장 스피커 ⇄ Bluetooth ⇄ 이어폰)가 면접 중에 바뀌면, 그것만으로 음량 급변이나 노이즈가 발생할 수 있다(H4). 증상 발생 시각과 경로 변화가 겹치지 않는지 확인하기 위한 배제용 로그. 마이크가 OS 쪽 사정으로 일시적으로 무효화(mute)된 경우도 잡을 수 있다.

- `devicechange` + audio track의 `mute` / `unmute` / `ended`
- fields: `kind`, 디바이스 수(devicechange 시)

### 8. 스피커 체크 화면의 로그(speaker-check.tsx·QA 답변을 받아 추가)

**왜 추가하는가**: QA 답변에서 「스피커 체크 화면에서도 소리가 깨진다」고 판명. 이 화면은 면접 화면과 다른 재생 방식(HTMLAudioElement)이면서 마이크를 취득한 상태에서 소리를 내므로, **면접에 들어가기 전 시점에 「단말이 이미 소리가 깨지는 상태(통화 모드)에 들어가 있는지」를 관측할 수 있다**. 기존 이벤트를 유용해, 체크음 재생 시작 시에 `audio_env_snapshot`(phase: `speaker_check_play`)을 전송한다(공유 AudioContext의 출력 특성 + 마이크 트랙의 실효값). 전용 신규 이벤트는 늘리지 않는다.

### 미채택(판단 기록)

- **AudioWorklet의 버퍼 언더런 계측(톡톡 끊김의 직접 검출)**: QA 답변에서 노이즈는 「깨지는 계열」이며 「끊기는 계열」이 아니라고 판명되었으므로 미채택. 증상의 성질이 바뀌면 재검토

로그량 견적: 약 100건/면접(PC 버전 dialogue 로그와 같은 수준).

## 결정 사항(2026-07-06 조율)

- sound-only-viewer(shared 계층)의 로그는 **내부에서 useActionLogger를 직접 사용**(이미 hooks를 사용하고 있는 실태를 고려해, 변경을 1개 파일에 가둔다)
- contents 계층의 logger 편입은 **모바일 3개 화면 전부**
- VRM 경로(`lip-sync-animation.ts`)의 RMS 계측은 **보류** — QA 담당자의 재현 화면이 아바타 표시인지 음성 전용인지 확인한 뒤 판단
- 설정 변경(echoCancellation)은 본 작업에 포함하지 않는다

## 결정 사항(2026-07-06 QA 답변 후 추가)

- `vh_playback_end`에 **peak / clipped_ratio를 추가**(노이즈가 「깨지는 계열」로 판명되었기 때문. 클리핑의 직접 검출)
- **스피커 체크 화면에도 로그를 추가**(로그 8. `audio_env_snapshot`의 phase 확장으로 대응, 신규 이벤트는 늘리지 않음)
- **worklet 언더런 계측(끊김 검출)은 미채택**(증상이 깨지는 계열이므로)
- `mic_level_summary`의 대상은 **STT hook 3개 파일**(`interview-screen-mobile` / `v2/mobile-ap` 외에 `v2/mobile`에도 독자 hook이 존재하는 것으로 판명되어, 「3개 화면 전부」 방침에 맞춰 확대)
- **검증은 dev 환경에서 실시**(7/1-2 수정이 들어간 상태. 운영과의 차이는 음량 조정 정도라는 판단)
- **기업·세션에 따른 로그 좁히기는 하지 않는다**(양은 문제없는 규모·분석 시에는 event_type / session_id 쿼리로 좁힐 수 있음·단말 의존 문제이므로 전체에 심어야 발생 분포를 얻을 수 있다. 운영 릴리스 때 양이 신경 쓰이는 경우에만 환경 변수 온/오프 추가를 검토)
- **로그는 영구 운영을 전제로 한다**(전부 넣고, 분석 후에 의미 없었던 것을 삭제해 나가는 방침). 삭제 판단을 위해, 분석 후에 각 로그가 판정에 쓰였는지를 본 파일에 기록한다
- **전사 본문은 Cloud Logging에 출력하지 않는다**(민감한 개인정보·DB의 면접 이력으로 대체 가능). 「VH 발화 중 인식 결과 수신 + 글자 수」 메타데이터 추가안은 **미채택**. 필요해진 시점에 임시 로그로 추가한다

## 발생 빈도와 전송량 최적화(2026-07-06 승인 시 지적 대응)

음성 청크 전송(100ms마다)이나 WebSocket 메시지 단위로는 로그를 남기지 않는다. **계측은 고빈도(단말 내 축적)·전송은 집계 후에만**이 모든 로그의 공통 원칙. 1회 면접(15~20분·VH 발화 15회)당 견적과 억제책:

| 로그 | 전송 타이밍 | 통상 건수 | 억제책 |
|---|---|---|---|
| 1 env_snapshot | 마이크 취득·설정 적용·전환·ctx 생성 각 1회 | 3~6 | 불필요 |
| 2 ctx_state_change | 상태 변화 시에만 | 0~5 | **직전과 같은 state는 보내지 않음**(플래핑 대책) |
| 3 speaking start/end | 발화마다 2건 | 30~40 | 불필요(PC 버전 실적) |
| 4 playback start/end | 발화마다 2건(RMS 계측은 단말 내에서만) | 30~40 | 불필요 |
| 5 playback_error | 에러 시에만 | 0 | 불필요 |
| 6 mic_level_summary | VH 발화⇄지원자 턴 전환 시에만 | 약 30 | **1초 미만 구간은 단독 전송하지 않음**(구간 진동 대책) |
| 7 route_change | 디바이스 변화 시 | 0~3 | **devicechange에 1초 디바운스 + track mute/unmute는 세션 상한 30건**(iOS의 연발 대책) |
| 8 speaker_check | 재생 버튼을 누를 때마다 1건 | 1~3 | 불필요 |

- 합계: **약 100~130건/면접**(기존 PC 버전 dialogue 로그와 같은 수준)
- **전체 안전판**: 진단 logger 내부에 페이지 로드당 총 전송 상한(300건)을 둔다. 초과 시에는 전송을 멈추고, 멈췄다는 사실만 1건 보낸다(예상 밖의 폭주가 노이즈·과금으로 번지는 것을 구조적으로 방지)

## TODO 관리

### Phase 1: 로그 구현(동작 변경 제로) — 2026-07-06 구현 완료
- [x] `src/hooks/use-audio-diag-logger.hook.ts`(신규) — 진단 로그 전송 hook(sessionId의 path 추출·총 상한 300건의 안전판 포함) + 테스트
- [x] `src/hooks/use-mic-level-meter.hook.ts`(신규) — 마이크 레벨 구간 계측 hook(3개의 STT hook에서 공용·중복 구현 회피) + 테스트
- [x] `src/types/vh-dialogue-log.ts` — VH_EVENTS 상수 8종(capped 포함) + 메타데이터 타입 추가
- [x] `src/app/providers/media-stream-provider.tsx` — audio_env_snapshot / audio_route_change(devicechange 1초 디바운스 + track 이벤트 상한 30건)
- [x] `src/app/providers/audio-context-provider.tsx` — audio_ctx_state_change(상설 감시·동일 state 건너뜀) + ctx_created
- [x] `src/components/shared/sound-only-viewer/sound-only-viewer.tsx` — vh_playback_start/end/error + RMS + peak/clipped_ratio
- [x] `src/components/contents/interview-setup/speaker-check/speaker-check.tsx` — 체크음 재생 시의 audio_env_snapshot(phase: speaker_check_play)
- [x] `v2/mobile-ap/interview-screen-mobile-ap-client.tsx` — useVHDialogueLogger + vh_speaking_start/end + isVHSpeakingRef
- [x] `interview-screen-mobile/interview-screen-mobile.tsx` — 위와 같음
- [x] `v2/mobile/interview-screen-mobile-client.tsx` — 위와 같음
- [x] `interview-screen-mobile/hooks/use-speech-to-text.hook.ts` — mic_level_summary(useMicLevelMeter 이용)
- [x] `v2/mobile-ap/hooks/use-speech-to-text.hook.ts` — 위와 같음
- [x] `v2/mobile/hooks/use-speech-to-text.hook.ts` — 위와 같음
- [x] 테스트·품질 게이트 — 신규 hook 테스트 15건 + 관련 기존 테스트 82건 통과 / type-check / eslint(--max-warnings=0) / prettier 모두 통과

구현 시 배운 점: 진단 코드의 예외가 본 처리(스트림 취득)를 죽이지 않도록, logger 쪽의 값 읽기(getSettings / ctx metrics)는 방어적으로 구현했다(기존 테스트의 목 track에서 드러남).

### Phase 2: dev 배포 + QA 검증
- [ ] QA 담당자에게 확인(남은 2건): 재현 화면이 아바타 표시인지 음성 전용인지(VRM 경로 대응 필요 여부 판단) / 재현된 것이 7/1 수정 전인지 후인지
- [ ] QA 환경 조사 담당자와 연계(조사 중복 회피·관찰 정보 공유)
- [ ] QA 담당자에게 재현 실시를 요청(기종·OS·증상 발생 시각·세션 URL 메모)
  - **음량 조작을 재현 절차에 포함**: 스피커 체크 때 단말 음량을 최소로 → 면접 시작 → 시작 직후의 체감 음량(작은 채로/커졌음)을 시각과 함께 기록(H1-b 검증)
- [ ] `fetch_logs.sh`(app2-dev)로 해당 세션의 vh-dialogue-event를 취득·분석
- [ ] 증상 시각과 snapshot / state_change / RMS·peak·clipped_ratio를 대조 → 가설 판정
  - 「로그상의 신호는 정상인데 체감은 폭음·소리 깨짐」이면 OS 출력단(H1/H1-b)으로 판정

### Phase 3: echoCancellation 판단
- [ ] dev에서 `echoCancellation: false` 상태에서도 QA 재현(A/B 비교)
- [ ] true의 해악(H1)과 false의 해악(에코 유입)을 정량 비교 → PR #4639 머지 가부 판단
- [ ] (판단 후) 운영 릴리스 → 로그로 효과 측정

## QA 담당자에게 확인·요청할 사항

1. 재현 시 화면에 3D 아바타가 표시되었는지, 음성 전용이었는지(미답변·후속 확인 필요)
2. 재현에 사용한 단말의 기종·OS 버전
3. 재현된 것이 7/1 수정(음량 게인 revert 등) 전인지 후인지(미답변·후속 확인 필요)
4. (로그 배포 후) 재현 실시 + 증상 발생 시각·세션 URL 기록 + 음량 조작 절차(스피커 체크에서 최소 → 면접 시작 시의 체감 음량을 메모)

## 참조 정보

- PC 버전 logger 구현 예: `src/components/contents/interview-screen/v2/ap/interview-screen-client.tsx:147,503,518`
- 전송 hook: `src/hooks/use-vh-dialogue-logger.hook.ts` / `src/hooks/use-action-logger.hook.ts`
- 같은 방식의 선례(STT 로그의 서버 영속화): `src/hooks/use-stt-action-logger.hook.ts`
- 이벤트 정의: `src/types/vh-dialogue-log.ts`
- 로그 취득: `.claude/skills/log-collection/`(ENV_KEY: app2-dev)
