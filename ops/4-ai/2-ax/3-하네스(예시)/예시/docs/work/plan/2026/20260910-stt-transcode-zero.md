# STT 음성 청크의 송신 순서 유지 설계·구현 계획

작성일: 2026-09-28
최종 갱신: 2026-09-28
상태: 진행 중

## 이 파일의 역할

`ondataavailable`의 송신 순서가 어긋나는 문제를 고치는 설계와 구현 TODO를 둔다.
사실은 bug, 결정 경위는 discussion을 참조한다.

- 상류: `bug/2026/20260910-stt-transcode-zero.md`, `discussion/2026/20260910-stt-transcode-zero.md`
- 관련: PR #(미작성)
- 정본 리포지토리: app1-frontend

## 전제

브라우저에서 보내는 음성 청크의 순서가 뒤바뀌어, 서버 측 ffmpeg가 WebM을 디코딩하지 못하게 된다.
타입 B(ffmpeg 즉사·1턴 누락)의 원인으로 확정됐다. 타입 A(ffmpeg가 아무 말 없이 멈춰 복귀하지 않음)도
같은 원인일 가능성이 높지만 미확정이다(bug §원인).

따르는 결정:
- D-12: 송신의 직렬화는 Promise 체인으로 구현한다

스코프 밖:
- D-1~D-4(서버 측 무기한 await의 유한화). 별도 수정으로 다룬다
- D-5 / D-10(적체 감지 후 `fatal` 송출·transcoder 재생성)
- D-9(확정용 3차 로그)
- 타입 A가 정말 같은 원인인지의 확정. 이번 수정을 넣은 뒤 타입 A가 멈추는지로 원인을 구분한다

## 설계

### 용어

| 말 | 의미 |
|---|---|
| 청크 | `MediaRecorder.ondataavailable`이 한 번에 넘기는 Blob |
| 슬라이스 | 청크를 `MAX_STT_AUDIO_CHUNK_BYTES`로 나눈 송신 단위. 1청크가 여러 슬라이스가 된다 |
| 송신 체인 | 직렬화를 위해 보관하는 Promise. 다음 처리를 `.then()`으로 이어 나간다 |

### 플로우

현황. `await`가 완료되는 순서대로 보내므로 발생 순서와 송신 순서가 어긋난다.

```mermaid
sequenceDiagram
    participant R as MediaRecorder
    participant H as ondataavailable (async)
    participant F as FileReader
    participant W as WebSocket
    R->>H: chunk A (작음)
    R->>H: chunk B (큼)
    H->>F: A를 base64 변환
    H->>F: B를 base64 변환
    F-->>H: A 완료
    F-->>H: B 완료
    Note over H,W: 완료 순서가 뒤바뀌면 송신 순서가 바뀐다
    H->>W: send(B)
    H->>W: send(A)
```

수정 후. 핸들러는 동기로 끝나고, 체인이 발생 순서를 유지한다.

```mermaid
sequenceDiagram
    participant R as MediaRecorder
    participant H as ondataavailable (동기)
    participant C as 송신 체인
    participant W as WebSocket
    R->>H: chunk A
    H->>C: A를 체인에 연결(동기·여기서 순서가 확정)
    R->>H: chunk B
    H->>C: B를 체인에 연결
    C->>W: A를 base64 변환해 send
    C->>W: B를 base64 변환해 send
```

### 구현

각 `use-speech-to-text.hook.ts`에 송신 체인 ref를 두고, 핸들러에서 `async`를 뗀다.

```ts
const sendChainRef = useRef<Promise<void>>(Promise.resolve());

recorder.ondataavailable = (event) => {              // async를 뗀다
  if (recordingGenerationRef.current !== wsGenerationRef.current) return;
  const target = websocketRef.current;
  if (!(event.data.size > 0 && target?.readyState === WebSocket.OPEN && recognizerReadyRef.current)) {
    /* 기존의 스킵 처리와 로그, WebSocket 재연결은 그대로 */
    return;
  }

  const blob = event.data;                            // 여기까지 동기. 체인에 연결하는 순서 = 발생 순서
  sendChainRef.current = sendChainRef.current
    .then(async () => {
      const base64Chunks = await splitBlobIntoBase64Chunks(blob);
      for (const data of base64Chunks) {
        if (recordingGenerationRef.current !== wsGenerationRef.current) break;
        if (websocketRef.current !== target || target.readyState !== WebSocket.OPEN) break;
        target.send(JSON.stringify({ type: 'audio', data }));
      }
    })
    .catch((error) => {
      console.error('[VTT] 음성 청크 송신에 실패했습니다', error);
    });
};
```

요점:

- **`async`를 뗀다**. 핸들러 본체가 동기로 끝나므로, 다음 이벤트가 `await` 틈으로 끼어들 수 없다
- **`.then()`으로 잇는다**. base64 변환의 소요 시간과 관계없이 이은 순서대로 실행된다
- **`.catch()`를 반드시 둔다**. 한 번의 실패로 체인이 reject된 채 남으면 이후 송신이 모두 멈춘다
- 루프 안의 세대·연결 체크는 현행 그대로 남긴다. 연결이 교체됐을 때 보내지 않는 동작은 바꾸지 않는다

고르지 않은 안: 큐 + 단일 워커(D-12의 (b)). 상한 관리를 넣기 쉽지만,
먼저 순서를 고치고 관측하는 편이 diff가 작다.

### 대상 파일

같은 구현이 파일 7개에 있다. 공통화할지는 D-13에서 미결.

| 파일 | 행 |
|---|---|
| `src/components/contents/interview-screen/v1/stt/hooks/use-speech-to-text.hook.ts` | 865 |
| `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts` | 865 |
| `src/components/contents/interview-screen/v2/ap/hooks/use-speech-to-text.hook.ts` | 864 |
| `src/components/contents/interview-screen/v2/mobile/hooks/use-speech-to-text.hook.ts` | 915 |
| `src/components/contents/interview-screen/v2/mobile-ap/hooks/use-speech-to-text.hook.ts` | 882 |
| `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts` | 900 |
| `src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.ts` | 863 |

### 지나치게 쌓이는 것에 대한 대비

외부 리뷰(codex)의 지적. 직렬화의 부작용으로 다음이 있다.

- base64 변환이 100ms의 생성 페이스를 따라가지 못하면 대기 행렬이 늘어난다
- 단말 슬립 등으로 거대한 Blob이 나올 수 있다(`start(100)`은 발생 주기를 보장하지 않는다)
- base64는 raw의 약 1.33배이고, JSON화도 메모리를 먹는다

이 plan에서는 상한 자체는 넣지 않고 **판단 재료를 위한 계측만 먼저 넣는다**.
`WebSocket.bufferedAmount`와, 체인에 연결한 뒤 송신이 끝날 때까지의 체류 시간을 로그에 남긴다.
상한이 필요하다고 판명된 시점에, 건수가 아니라 바이트 수로 관리하는 안(D-12의 (b))으로 넓힌다.

## TODO

### Step 1: v1의 파일 1개에서 직렬화한다

- [ ] `interview-screen/v1/stt/hooks/use-speech-to-text.hook.ts`에 `sendChainRef`를 추가하고 핸들러에서 `async`를 뗀다
- [ ] 기존 테스트 `use-speech-to-text.hook.test.ts`가 통과하는지 확인한다
- [ ] 송신 순서를 검증하는 테스트를 추가한다(base64 변환의 완료 순서를 의도적으로 뒤집어, `send` 호출 순서가 발생 순서대로인 것)
- 확인 방법: `pnpm test -- --run`, QA 환경에서 면접 1건을 끝까지 진행해 `수신 청크 seq=1..3`이 항상 `1a45dfa3` → Cluster 순서인 것

### Step 2: 나머지 6개 파일로 전개한다

- [ ] D-13을 정한 뒤 착수한다(개별 수정인가 공통화인가)
- [ ] v2 stt / v2 ap / v2 mobile / v2 mobile-ap / interview-screen-mobile / tutorial에 반영한다
- 확인 방법: 각 hook의 테스트가 통과하는 것. QA에서 v2와 mobile 면접을 1건씩 진행

### Step 3: 적체 계측을 넣는다

- [ ] 체인에 연결한 시각과 송신 완료 시각의 차, `bufferedAmount`를 로그에 남긴다
- 확인 방법: QA 면접에서 적체가 거의 0인 것. 상한이 필요한지의 판단 재료로 쓴다

### Step 4: 타입 A가 멈추는지 관측한다

- [ ] 운영 반영 후, `close wait 완료 pending>0` / `변환이 정지했습니다` / `변환 후 0.0초(20KB 이상)`의 3개 지표를 추적한다
- 확인 방법: 타입 A가 나오지 않게 되면 같은 원인으로 확정한다. 계속 나오면 D-9(3차 로그)로 진행

## 참조

- `src/utils/stt-audio-chunk.ts` — `splitBlobIntoBase64Chunks` / `blobToBase64`
- `app1-ai-backend/app/services/audio_transcoder.py` — `_write_loop`의 「선두가 EBML 헤더가 아닌 입력을 받으면 ffmpeg는 출력도 stderr도 내지 않고 계속 기다린다」
- app1-ai-backend PR #2130 / #2147 — 이 건의 진단 로그
