# STT의 WebSocket 재접속에 판정과 상한을 넣는다 설계·구현 계획

작성일: 2026-09-09
최종 갱신: 2026-09-09
상태: 진행 중

## 이 파일의 역할

재접속의 판정 조건과 상한을 어떻게 구현할지에 대한 설계와, 거기서 도출하는 구현 TODO를 둔다.
결정 경위는 discussion, 증상과 로그 실측값은 bug를 참조하고 다시 싣지 않는다.

- 상류: `bug/2026/20260909-stt-ws-reconnect-loop.md`, `discussion/2026/20260909-stt-ws-reconnect-loop.md`
- 정본 리포지토리: app1-frontend

## 전제

음성을 보낼 수 없는 상태에서도 WebSocket 재접속이 무제한 반복되어, 1개 세션에서 영구 정지 에러가 212건 발생했다.
재접속 가부를 판정하고, 연속 실패에 상한을 두어 멈춘다.

따르는 결정: D-1(연속 5회에서 중단한다 · 상한은 보험), D-2(FE가 가진 상태로 판단), D-3(BE는 바꾸지 않는다),
D-4(지원자에게 표시하지 않는다), D-5(7개 파일에 같은 변경 · 공통화는 별도 PR), D-6(마이크 재취득은 포함하지 않는다).

스코프 외: BE 변경, UI 변경, `getUserMedia` 재취득, 공통 훅으로의 분리,
변환 출력 0(별개 증상)에 대한 대응, 리포트의 평가가 0건인 건(bug §확인할 것).

## 설계

### 용어

- **판정**: 재접속해도 되는지에 대한 평가. `onclose`와 `ondataavailable` 두 곳의 재접속 경로에서 공통으로 쓴다
- **보류**: 판정이 NG라 재접속하지 않는 상태. 재개 계기가 오면 다시 판정한다
- **연속 실패 카운터**: 판정을 통과해 재접속했는데, 0이 아닌 청크를 1건도 보내지 못한 채 닫힌 횟수

### 플로우

```mermaid
flowchart TD
  A[ws.onclose / ondataavailable에서 절단을 감지] --> B{판정}
  B -- NG --> C[보류. 카운터는 늘리지 않는다]
  B -- OK --> D{카운터 < 5}
  D -- No --> C
  D -- Yes --> E[카운터 +1 하고 1초 후 재접속]
  F[재개 계기] --> G[카운터를 0으로 되돌리고 다시 판정]
  G --> B
  H[0이 아닌 dataavailable] --> I[카운터를 0으로 되돌린다]
```

### 판정 조건

모두 충족할 때만 재접속한다.

1. `isUnmountedRef.current === false`
2. close code가 1000 이외(1000은 의도적 종료)
3. MediaRecorder가 존재한다
4. 상태가 `recording`인 경우, 직전 5초 이내에 0이 아닌 `dataavailable`이 있다
5. audio track이 존재하고, `readyState === 'live'`이며 `muted === false`
6. `document.visibilityState === 'visible'`

**평가 시점**: `onclose` 첫머리에서 MediaRecorder의 상태를 가져와, 그 값으로 판정한다.
같은 `onclose`가 뒤에서 `stop()`을 호출하므로, 나중에 평가하면 항상 `inactive`가 되어 재접속이 전혀 일어나지 않게 된다.
택하지 않은 안: `onclose`에서의 `stop()`을 그만둔다(판정의 범위를 넘는 동작 변경이 된다).

**구현에서 드러난 제약**: 당초에는 「녹음이 `recording` 또는 `paused`일 것」을 필수로 했으나,
기존의 의도 「발화 턴 밖에서 끊겨도 다시 연결한다(다음 턴의 첫머리를 놓치지 않기 위해)」와 충돌해,
이를 담보하는 기존 테스트가 실패했다. 턴 밖에서는 녹음이 정지된 상태(`inactive`)이기 때문이다.
따라서 녹음 정지 자체는 불가로 하지 않고, **마이크를 쓸 수 있는가(조건 5)와 표시 상태(조건 6)를 필수 조건**으로 하며,
녹음 상태는 조건 4의 정체 판정에만 쓴다. 본 건의 사고는 마이크가 멈춰진 상태였으므로, 조건 5로 1회째에 멈춘다.
택하지 않은 안: 녹음 상태를 필수로 둔 채 기존 테스트를 고쳐 쓴다(다음 턴 첫머리의 누락이 재발한다).

조건 4의 5초는, `recorder.start(100)`으로 100ms마다 청크가 오는 것에 대한 유예.
`paused` 동안에는 청크가 나오지 않으므로 대상에서 제외한다.

### 연속 실패 카운터

- 상한 5. 도달하면 보류에 들어간다
- 늘리는 것은 「판정을 통과해 재접속했는데, 0이 아닌 청크를 1건도 보내지 못한 채 닫힌」 경우뿐. 판정 NG일 때는 연결하지 않으므로 늘리지 않는다
- 0이 아닌 `dataavailable`이 발생하면 0으로 되돌린다. WebSocket이 없어도 발생하므로, 상한 도달 후의 복귀를 막지 않는다
- 택하지 않은 안: 송신 성공으로 리셋한다(WebSocket이 닫혀 있는 동안에는 성공할 수 없어, 상한 도달 후 영구 정지한다)
- 청크 기록은 세대 판정보다 앞에서 한다. 버리는 청크라도 녹음기가 동작하고 있다는 사실은 변하지 않는다

### 보류와 재개 계기

보류 중에는 다음 중 하나가 일어나면 카운터를 0으로 되돌리고 판정을 다시 한다.

- `visibilitychange`로 `visible`이 되었을 때
- audio track의 `unmute`
- 0이 아닌 `dataavailable`

택하지 않은 안: `pageshow`(bfcache) / Page Lifecycle의 `resume` / `online` / `AudioContext.statechange`도 계기에 추가한다.
7개 파일로의 복제로 차분이 커지므로, 우선은 3개로 좁힌다. 누락이 관측되면 추가한다.

### 대상이 되는 재접속 경로

같은 판정과 카운터를 3곳에 통과시킨다. 모두 변경 전에는 무제한이다.

- `ws.onclose` — 1초 후에 재접속
- `ondataavailable`의 송신 스킵 시 — WebSocket이 CLOSED이고 처리 중이면 즉시 재접속
- 접속 확립 타임아웃(10초간 CONNECTING 상태) — 퇴역시키고 즉시 재접속

pong 응답 없음의 연속 실패는 `ws.close()`를 호출할 뿐이므로, `onclose`의 판정을 거친다.

## TODO

### Step 1: 참조 구현 1개 파일에 판정 · 카운터 · 보류를 넣는다

- [x] `interview-screen-mobile/hooks/use-speech-to-text.hook.ts`에 판정 함수와 연속 실패 카운터를 추가하고, 3곳의 재접속 경로를 통과시킨다
- [x] 보류와 재개 계기(`visibilitychange` / `unmute` / 0이 아닌 `dataavailable`)를 추가
- [x] 기존 hook 테스트에 6개 시나리오를 추가: 마이크가 멈춰져 있으면 다시 연결하지 않는다 / 녹음 중에는 다시 연결한다 /
      close code 1000에서는 다시 연결하지 않는다 / 연속 5회에서 중단한다 / 0이 아닌 청크로 리셋된다 / 음소거 해제와 전면 복귀로 재개한다
- 확인 결과: `pnpm vitest run`의 해당 파일에서 26건 통과. migration · feature flag 없음. PR #5420

### Step 2: 나머지 6개 파일에 같은 변경

- [x] `interview-screen/v1/stt`
- [x] `interview-screen/v2/ap`
- [x] `interview-screen/v2/mobile`
- [x] `interview-screen/v2/mobile-ap`
- [x] `interview-screen/v2/stt`
- [x] `tutorial-screen`
- 확인 결과: 7개 파일에서 판정 · 카운터 · 보류의 차분이 동일. 테스트도 같은 6개 시나리오를 추가.
  `pnpm test` 전체에서 2516건 통과(skip 16), `pnpm type-check` / `pnpm lint` / `pnpm format`도 통과. PR #5420

### 함께 고친 테스트 목

- [x] 목 음성 트랙에 `addEventListener` / `removeEventListener`를 추가(`unmute` 구독에서 실패하기 때문)
- [x] 녹음기 목에 `stream.getAudioTracks()`를 추가(판정이 마이크 상태를 읽기 때문)
- [x] `interview-screen-mobile`과 나머지 6개 파일의 테스트에서 action-logs를 no-op으로 목 처리(전면 복귀 발화로 실제 네트워크를 호출하기 때문)

## QA 확인 관점

development에서의 재현 절차와 봐야 할 점.

- iPhone + Chrome에서 면접을 시작해, 몇 턴 진행한 뒤 다른 탭으로 이동한다
- 마이크가 멈춘 뒤, 재접속이 1회에서 멈출 것(`vtt_ws_open`이 1분마다 계속 늘지 않을 것)
- 전면으로 되돌렸을 때 인식이 재개될 것
- 로그 보는 법: web 서비스의 로그를 `jsonPayload.metadata.event_type=~"vtt_"`로 조회해, `vtt_ws_open`의 연속 횟수를 센다

## 반영 후 확인

- `v2 streaming recognition error` 건수(반영 전에는 1개 세션에서 최대 212건)
- 연속 `vtt_ws_open` 분포에 6회 이상이 나오지 않을 것(반영 전 실측은 discussion D-1의 분포를 참조)
- 쿼리는 bug §타임라인에 실은 것을 다시 실행해 비교한다

## 참조

- `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts:654`(`start(100)`), `:686`(fatal로 close), `:761-764`(onclose에서 recorder를 stop), `:772-796`(무조건 재접속), `:921-925`(ondataavailable에서의 재접속), `:1155-1158`(recorder 생성은 마운트 시에만)
- `src/app/providers/media-stream-provider.tsx:195`(track의 mute를 로그로 남기는 곳)
- `src/hooks/use-audio-diag-logger.hook.ts:304`(`visibilitychange`를 로그로 남기는 곳)
