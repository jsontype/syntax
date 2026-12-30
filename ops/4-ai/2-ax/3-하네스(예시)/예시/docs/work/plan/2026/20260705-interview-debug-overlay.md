# 면접 디버그 오버레이 구현 작업 기록

작성일: 2026-07-05
최종 갱신: 2026-07-06
상태: 완료(local 검증은 Storybook 기반. 실제 면접에서의 확인은 dev 환경 배포 후)

## 개요

dev / local 환경의 면접 검증을 수월하게 하기 위해 면접 화면에 디버그 오버레이를 추가한다.

- 표시: LLM(promptVersion + 문서상의 대응 모델명), STT(v1/v2/VAD), TTS(v1/v2/v2-streaming), VH 상태 전이(현재 값 + 이력), 섹션·턴 진행, 통신 지연 시간(대화 API / TTS / STT WebSocket 상태)
- 조작: VH 음성 음소거(스피커 쪽), 마이크 음소거, 재생 배속, 상태 머신에 이벤트 주입(USER_SPEAKING 교착 상태 등의 복구 검증에 유용), 디버그 정보 JSON 복사

### 마이크 음소거 설계(2026-07-17 추가, 2026-07-21 리뷰 지적으로 수정)

- 스피커 음소거(기존)와 독립된 `isMicMuted`를 debugAudioSettings에 추가
- 적용은 `use-debug-mic-mute.hook`: MediaStreamProvider의 **공유 스트림**의 audio track을 `enabled=false`로 한다 → 그 track을 수음원으로 하는 STT(WS 전송)·사용자 녹화의 입력이 무음화
- **video-box 계열이 isMicOn 제어로 같은 track의 enabled를 다시 덮어쓰므로**, 음소거 중에는 250ms 간격으로 재적용해 상쇄한다
- **실제로는 VAD에도 적용된다**: `video-box.tsx`의 `useVoiceCaptureAndRecognition`이 같은 공유 스트림으로 `MicVAD.new({ stream })`를 호출하고, `onSpeechStartCallback`/`onSpeechEndCallback`으로 대화 상태 머신의 발화 시작/종료를 구동한다. 음소거하면 VAD의 발화 감지도 무음화된다(처음에 "VAD에는 적용되지 않는다"고 했던 주석은 오류라 정정 완료). 적용되지 않는 것은 Web Speech API(SpeechRecognition) 기반 전사뿐(브라우저가 음성을 별도로 취득하기 때문)
- **/review + Codex review 지적(2건)을 수정**: (1) 음소거 해제·unmount 때 일률적으로 `enabled=true`로 되돌리면, 앱 쪽에서 이미 `isMicOn=false` 등으로 비활성화한 track을 잘못 활성화해 버린다 → 음소거 시작 시점의 enabled 값을 기록하고 해제 때 그 값으로 복원하는 방식으로 변경. (2) 위의 VAD 주석 정정
- Provider 밖(Storybook)에서는 disabled 표시
- 발동: 기존의 `?is_debug=` → `isDebugEnabled` prop 경로를 재사용(`!isProduction && !!searchParams.is_debug`, 운영에서는 항상 false)

## 조사로 확정한 사실(근거)

- `isDebugEnabled`는 모든 면접 page.tsx에 배선되어 있지만 미사용(예: `src/app/v2/interview/ap/custom/[company]/[sessionId]/page.tsx:15`). 구 `DebugPanel`(`src/components/features/debug-panel.tsx`)은 모든 호출이 주석 처리된 죽은 기능
- VH 상태는 `useConversationStateMachine`(`src/components/contents/interview-screen/hooks/use-enhanced-conversation-state-machine.hook.ts`). states: IDLE / USER_SPEAKING / USER_SPEECH_CHECK / VH_PRE_PROCESSING / VH_PROCESSING / USER_INTERRUPTS / VH_SPEAKING / VH_SPEAKING_BRIEF / INTERVIEW_DONE
- 상태 함수는 atom 경유로 공유: `getCurrentStateScreenAtom` / `transitionScreenAtom` / `turnScreenAtom` / `currentSectionScreenAtom`(`src/components/contents/interview-screen/atoms/interview-screen-atoms.ts:101-113`). 이것들을 갱신하는 것은 v2/ap 계열(`ApInterviewScreenV2Client` + `VhOrchestrator`)
- LLM의 실제 모델명은 API 응답에 포함되지 않는다(`InterviewResponseModel`). 프런트에서 알 수 있는 최대치는 `promptVersion`. 대응표(docs/requirements/20260120_interview-versioning-scheme.md): v1=GPT-4o / v2=Gemini-2.5-flash / v3=Gemini-3.0(문서 기반의 참고 표시로 한다)
- 대화 API 호출: `src/components/features/v2/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:130`
- TTS: `src/hooks/audio-hooks/use-voice-synthesis.hook.ts`(v1/v2 API 구분 호출 + v2-streaming fetch)
- 음성 재생: `src/services/vrm-viewer/animations/lip-sync-animation.ts`의 `play()`(AudioBufferSourceNode)와 `playStreaming()`(AudioWorklet). playbackRate / mute의 기존 구현 없음
- 섹션 전이는 백엔드가 결정(`post_section`). **프런트 단독으로는 섹션 건너뛰기 불가** → 이번에는 이벤트 주입으로 대체하고, 본격 대응은 백엔드 API 추가가 필요(보류)

## 설계

### 방침

- 환경에 의존하지 않는 경량 싱글턴(`src/utils/debug/`)에 이벤트와 설정을 모으고, React 밖(services)에서도 기록할 수 있게 한다. Jotai atom은 기존 것을 읽기만 하고 신설하지 않는다
- 계측·설정 읽기는 항상 활성이어도 부작용 0(링 버퍼 쓰기와 gain/rate 참조뿐). 네트워크 전송은 하지 않는다
- 오버레이 본체는 features 컴포넌트. `isProduction` 가드를 component 안에도 둔다(DebugPanel과 같은 이중 가드)

### 신규 모듈 API(구현 에이전트는 이 계약을 따른다)

`src/utils/debug/debug-event-bus.ts`
```ts
export type DebugEventType = 'dialogue_api' | 'tts' | 'stt_ws' | 'state';
export interface DebugEvent {
  type: DebugEventType;
  label: string;                 // 예: 'response 2.3s', 'OPEN', 'IDLE→USER_SPEAKING'
  detail?: Record<string, unknown>;
  durationMs?: number;
  timestamp: number;             // Date.now()
}
export const debugEventBus: {
  push(event: Omit<DebugEvent, 'timestamp'>): void;  // 링 버퍼 200건
  getEvents(): readonly DebugEvent[];
  subscribe(listener: () => void): () => void;       // useSyncExternalStore 호환
  clear(): void;
};
```

`src/utils/debug/debug-audio-settings.ts`
```ts
export const debugAudioSettings: {
  getIsMuted(): boolean;
  setIsMuted(value: boolean): void;
  getPlaybackRate(): number;     // 기본값 1
  setPlaybackRate(value: number): void;
  subscribe(listener: () => void): () => void;
};
```

### 변경 파일 목록

신규:
- `src/utils/debug/debug-event-bus.ts` + `debug-event-bus.test.ts`
- `src/utils/debug/debug-audio-settings.ts` + `debug-audio-settings.test.ts`
- `src/components/features/debug-overlay/index.ts`
- `src/components/features/debug-overlay/debug-overlay.tsx`
- `src/components/features/debug-overlay/debug-overlay.stories.tsx`
- `src/components/features/debug-overlay/hooks/use-debug-overlay-data.hook.ts` + test
  - 기존 atom(getCurrentState / transition / turn / currentSection / isVHSpeaking / isHumanSpeaking / isStart) 구독 + 250ms 폴링으로 상태 변화를 감지해 `debugEventBus`에 'state' 이벤트를 push하고 이벤트 목록을 반환

기존 파일 편집(계측·제어 삽입, 최소 차이):
- `src/components/features/v2/engine1-viewer/hooks/use-get-dialogue-request.hook.ts` — API 호출 전후에 performance.now() 계측 → 'dialogue_api' push(성공/실패/재시도 횟수)
- `src/hooks/audio-hooks/use-voice-synthesis.hook.ts` — 합성 소요 시간 → 'tts' push(ttsVersion 포함)
- `src/components/contents/interview-screen/v2/ap/hooks/use-speech-to-text.hook.ts` — WS open/close/error → 'stt_ws' push(v2/ap만. 다른 5개 중복 파일은 건드리지 않는다)
- `src/services/vrm-viewer/animations/lip-sync-animation.ts` — `play()`: bufferSource→GainNode→destination(mute) + `bufferSource.playbackRate.value`(배속) / `playStreaming()`: worklet→GainNode→destination(mute만, 배속은 리샘플링이 필요해 미대응). analyser / recordDest로의 연결은 기존대로 직결(립싱크·녹화는 영향 없음)
- `src/components/contents/interview-screen/v2/ap/interview-screen.tsx` — `<DebugOverlay>`를 배선(isDebugEnabled + promptVersion / sttVersion / ttsVersion / sceneType / sessionId)
- `src/components/contents/interview-screen/v2/mobile-ap/interview-screen-mobile-ap.tsx`(존재하면 똑같이 배선)

### UI 구성(debug-overlay.tsx)

- 왼쪽 아래 고정·접기 가능(기본은 접힘, "DEBUG" 배지만)·z-overlay·bg-black/80 고정폭 소형 폰트
- 섹션: 기본 정보(env/scene/LLM/STT/TTS/sessionId/userId/시각※매초 갱신·로그 대조용/메모리※JS 힙 used/limit, performance.memory=Chrome 계열만) / VH 상태(현재 값 강조 + 전이 이력 10건 + 경과 ms) / 진행(turn/section/isStart/발화 중 인디케이터) / 통신(대화 API의 최근 값과 평균, TTS 최근 값, STT WS 상태) / 조작(음소거, 배속 1/1.5/2/3, 이벤트 주입 select+실행, JSON 복사, 이벤트 지우기)
- 주의 문구: LLM 모델명은 promptVersion에서 문서 기반으로 추정한 것이라는 취지를 표시
- 순수한 디버그 UI이므로 company1-component가 아니라 기본 요소를 사용(프로덕션 UI가 아니라는 점을 주석으로 명기)

### 의사 결정 기록

- **신규 오버레이 vs 구 DebugPanel 재사용**: 구 DebugPanel은 key-value 표시만 되고 조작 기능을 둘 수 없다. 사용자 지시도 "참고하되 새로 만든다" → 신규 작성. 구 DebugPanel은 삭제하지 않고 남겨 둠(이번 스코프 밖)
- **상태 전이 이력의 취득 방법**: 상태 머신 hook(4곳에 중복) 변경을 피하고, 오버레이 쪽의 250ms 폴링으로 변화를 감지. 중복 hook의 drift를 늘리지 않는다
- **섹션 건너뛰기**: 백엔드 API가 필요하므로 이번에는 미채택. 이벤트 주입(VH_FORCE_START_PROCESSING 등)으로 비슷한 검증은 가능
- **대상 화면**: v2/ap(PC)를 주 대상. atom 군을 갱신하는 것이 v2/ap 계열뿐이기 때문. 다른 계통으로의 확대는 배선 1줄로 가능(atom이 비어 있으면 「상태 미연결」 표시)

## TODO 관리

### Phase 1: 기반 + 오버레이 본체
- [x] debug-event-bus / debug-audio-settings + 테스트
- [x] debug-overlay 컴포넌트 + hooks + 테스트 + Storybook

### Phase 2: 계측·제어 삽입
- [x] 대화 API 지연 시간 계측
- [x] TTS 지연 시간 계측
- [x] STT WS 상태 이벤트(v2/ap)
- [x] lip-sync-animation의 GainNode / playbackRate
- [x] v2/ap(PC·mobile-ap 모두) interview-screen에 배선
- [x] .storybook/main.ts의 stories 허용 목록에 debug-overlay를 추가(허용 목록 방식이라 추가하지 않으면 표시되지 않는다)

### Phase 3: 품질 게이트·동작 확인
- [x] npm run format(차이 없음) / type-check(기존의 showPeriod/usagePeriod 13건뿐=Prisma 생성물 괴리, 이번 작업분 0건) / lint(클린) / test(135파일 1414건 통과)
- [x] local 동작 확인: dev 서버는 NextAuth Configuration 오류(.env 없음)로 로그인 불가 → 사전 합의대로 Storybook + Playwright의 e2e식 검증으로 fallback. 22/22 체크 통과(접기/펼치기, LLM·STT·TTS 표시, VH 상태, 진행, 통신 지표, 음소거 toggle, 배속 하이라이트, 이벤트 주입으로 transition 호출, isDebugEnabled=false 비표시)

## 테스트·확인 사항

- hook 테스트: use-debug-overlay-data(이벤트 구독·상태 변화 감지·unmount 시 정지)
- utils 테스트: 링 버퍼 상한 200, subscribe/unsubscribe, 설정의 get/set·잘못된 값 무시
- Storybook: `Features/DebugOverlay`（Default / Collapsed / Disabled / WithEvents）

### 실제 면접에서의 확인 절차(dev 환경 배포 후)
1. `/v2/interview/ap/...`의 면접 URL에 `&is_debug=1`을 붙여 접속
2. 오른쪽 아래의 「🐛 DEBUG」 배지를 클릭해 펼친다
3. 대화를 진행해 VH 상태 전이·dialogue_api 지연 시간·STT WS 상태가 갱신되는 것을 확인

## 대응 화면(2026-07-06 확장 후)

| 화면 계통 | 배선 | 상태 atom | 대화 API 계측 | STT WS 계측 | 비고 |
|---|---|---|---|---|---|
| v2/ap·mobile-ap | ✅ | ✅ | ✅ | ✅ | |
| v2/stt·vad·mobile | ✅ | ✅ | ✅ | ✅(vad는 VAD라서 대상 외) | |
| v1 PC(vad/stt, 운영 주력) | ✅ | ✅(isDebugEnabled일 때만 동기화. section 없음) | ✅(구 hook에 계측 추가) | ✅(stt) | TTS는 공유 use-voice-synthesis 경유로 계측되고 있음을 확인 |
| v1 모바일·v0·v3·presentation·tutorial | ❌ | - | - | - | 필요해진 시점에 확대 |

v1의 atom 동기화는 `isDebugEnabled`로 가드하고 있어, 비활성 시(운영 포함)에는 동기화 처리가 전혀 돌지 않는다.

## 리뷰 지적(/code-review high, 2026-07-06)과 대응

- ✅ 음소거/배속이 세션을 넘어 잔류 → DebugOverlayContent의 mount/unmount에서 `debugAudioSettings.reset()`
- ✅ 배속 중 녹화 음성 파손에 관한 주석 오류 → "배속 중의 VH 음성은 녹화에도 그대로(배속으로) 기록된다"로 정정(음소거는 녹화에 영향이 없다=원래 음성이 남는다는 것은 옳음)
- ✅ outputGain의 GainNode 누수 → `LipSyncAnimation.dispose()` 추가(AnimationManager.dispose가 처리한다)
- ✅ notify()의 예외 전파 → `listener-store.ts`로 공통화하고 try/catch로 격리(boilerplate 중복도 해소)
- ✅ TTS 비200이 성공처럼 기록 → status 확인 후 push, `실패 (HTTP xxx)` 라벨
- ✅ 세션을 넘은 이벤트 혼입 → mount 때 `debugEventBus.clear()`
- ✅ mobile-ap의 STT 계측 누락 → v2 확대 때 계측 추가
- 미채택: features→contents의 레이어링 역전(features/v2/engine1-viewer에 같은 형태의 전례가 있어 허용)

## 운영·비디버그 시의 제로 비용화(2026-07-06, QA 확인 후의 후속 조치)

사용자 지적 "prod에서도 is_debug가 없어도 성능 면에서 영향이 있을지 모른다"를 받은 대응:

| 남아 있던 비용 | 대책 |
|---|---|
| lip-sync `update()`가 매 프레임 `getIsMuted()` 참조 + gain 대입(60fps 상시) | subscribe 방식으로 변경(constructor에서 구독·`dispose()`에서 해제·변경 통지 때만 반영). 운영에서는 통지가 오지 않으므로 프레임당 비용은 0 |
| `debugEventBus.push`가 운영에서도 배열 복사 + 링 버퍼 보유 | `setArmed` 플래그 추가. 오버레이가 mount된 동안만 armed, armed가 아니면 push가 즉시 return(남는 비용은 performance.now + 조기 return뿐) |
| 오버레이 코드 일체가 운영 번들에 포함 | 본체를 `debug-overlay-content.tsx`로 분리하고 React.lazy + Suspense로 분할 로드. 가드를 통과할 때만 청크를 다운로드 |

의도적으로 남긴 것: unity GainNode(음성 경로의 곱셈 1회/sample, Web Audio 네이티브 처리라 실측이 불가능한 수준), `performance.now()` 2회/요청, v1의 isDebugEnabled 가드가 붙은 useEffect 등록(no-op).

## 학습 사항·남은 과제

- **섹션 건너뛰기는 미구현**: 섹션 전이는 백엔드(post_section)가 결정하므로 프런트 단독으로는 불가. 백엔드에 디버그용 파라미터를 추가하는 대응이 필요(백엔드 상의 필요)
- v1은 section atom을 갱신하지 않으므로 오버레이의 section은 「-」 표시
- STT hook 6개 중복 중 v1/stt·v2/stt·v2/ap·v2/mobile·v2/mobile-ap에 계측을 넣었다(interview-screen-mobile의 구 사본은 미대응). drift에 주의
- 운영 안전성: `?is_debug=`는 `!isProduction` 판정(이중 가드) + 가드를 hooks 실행 전에 적용하는 구조 + v1의 atom 동기화도 isDebugEnabled 가드(운영에서는 폴링·구독·동기화가 전혀 돌지 않는다)
- LLM 표시가 실측이 되지 않는 것은 interview_response 응답에 모델 정보가 없기 때문. 실측화는 백엔드 대응이 필요
- Storybook의 stories는 허용 목록 방식(.storybook/main.ts). 새 story를 추가해도 자동으로는 표시되지 않는다
