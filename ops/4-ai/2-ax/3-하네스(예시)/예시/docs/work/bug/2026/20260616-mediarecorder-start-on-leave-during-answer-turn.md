# 답변 턴 중 중도 이탈 시 `MediaRecorder.start()`가 NotSupportedError를 던진다

## 메타 정보

| 항목 | 내용 |
| --- | --- |
| 보고일 | 2026-06-16 |
| 환경 | QA(app2-dev) |
| 영향 | **콘솔에 에러가 나올 뿐**. 이미 이탈한 상태이므로 면접 경험에는 영향 없음 |
| 재현성 | 답변 턴 중에 중도 이탈하면 발생(STT 버전과 무관. company64 확인·STT=V2 확인 양쪽에서 발생) |
| 에러 문구 | `NotSupportedError: Failed to execute 'start' on 'MediaRecorder': There was an error starting the MediaRecorder.` |
| 발생 계기 | 2025-10-22 [PR #1737](https://github.com/company1/app1-frontend/pull/1737)로 PC v2 면접 화면이 WebSocket 기반 STT로 전환된 이후. mobile은 PR #1070(2025-08-19) 이후 |
| 진짜 원인 | **특정 완료(높은 확신도)**: WS의 `Recognition started` 수신 후에 호출하는 `MediaRecorder.start(100)`가, 페이지 이탈로 MediaStream 트랙이 이미 종료된 상태에서 호출되어 throw. 게다가 **try/catch의 라벨이 「JSON 파싱 에러」로 되어 있어 잘못 분류**되고 있다 |
| 대응 방침 | §6 참조(최소 수정으로 로그 노이즈 해소. 동작 영향 없음. 우선도: 낮음) |

---

## 1. 문의 원문

> QA 환경에서, 그렇게 중요하지는 않은 것으로 보입니다만, 이전까지는 발생하지 않았던 에러 문구가 발생하고 있었습니다. 에러 문구가 표시되는 타이밍은, 이쪽이 답변하는 턴 상태에서 중도 이탈하면 발생하는 것 같습니다(이탈했으므로 면접에는 영향 없음). company64 확인이나 STT=V2 확인 어느 쪽에서도 발생했으므로, STT 버전에 관계없이 중도 이탈 시 발생하는 것 같습니다.
>
> 에러 내용
>  `[VTT-DEBUG] JSON 파싱 에러: NotSupportedError: Failed to execute 'start' on 'MediaRecorder': There was an error starting the MediaRecorder.`
>  `[VTT] 메시지 처리 에러: NotSupportedError: Failed to execute 'start' on 'MediaRecorder': There was an error starting the MediaRecorder.`
>
> 현재로서는 에러가 나올 뿐 특별히 문제는 없어 보이지만 만약을 위해 보고드립니다.

콘솔 로그(Drive): https://drive.google.com/file/d/FILE_ID/view

---

## 2. 전제 용어

| 용어 | 설명 |
| --- | --- |
| `Recognition started` | 서버 쪽 음성 인식 세션이 준비를 마쳤음을 클라이언트에 알려 주는 WebSocket 메시지 |
| `MediaRecorder.start()` | 브라우저 표준 API. 마이크 음성 녹음을 시작하는 함수 |
| `MediaStream` | 마이크/카메라의 음성·영상 스트림. 페이지 이탈 시 종료된다 |
| `NotSupportedError` | 종료된 스트림에 대해 `MediaRecorder.start()`를 호출하면 브라우저가 던지는 예외 |
| `onmessage` | WebSocket의 메시지 수신 핸들러 |

---

## 3. 보고 요약(간결판)

> **발생 계기**: 2025-10-22의 PR [#1737](https://github.com/company1/app1-frontend/pull/1737)로 PC v2 면접 화면이 WebSocket 기반 STT로 전환된 이후. 그 이전부터 mobile에는 같은 패턴이 존재(PR [#1070](https://github.com/company1/app1-frontend/pull/1070), 2025-08-19).
>
> **본체**: 매 턴 본인 답변을 시작할 때, 서버에서 `Recognition started`를 수신한 것을 계기로 `MediaRecorder.start()`를 호출하는 설계로 되어 있다. 답변 턴 중에 이탈하면, MediaStream이 종료된 뒤에 이 응답이 늦게 도착해 `NotSupportedError`로 실패한다.
>
> **잘못된 라벨 문제**: 본래는 MediaRecorder 기동 실패로 다뤄야 할 예외이지만, `onmessage` 전체를 JSON 파싱용 try/catch로 감싸고 있어서 거기에 섞여 들어가 「JSON 파싱 에러」「메시지 처리 에러」라는 실태와 다른 이중 로그로 출력되고 있다.
>
> **영향**: 이미 이탈한 상태이므로 면접 경험에는 영향 없음. 콘솔 로그 노이즈와, 잘못된 라벨 때문에 앞으로 진짜 JSON 파싱 문제가 생겼을 때 원인 구분이 어려워지는 것뿐.

---

## 4. 확정 사실(코드 분석)

### 4-1. 해당 코드와 출력 로그의 일치

WebSocket의 `onmessage` 안에서 `data.type === 'status'`이고 `data.message === 'Recognition started'`를 받은 직후에 `MediaRecorder.start(100)`를 호출하고 있다.

[`src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:358-397`](../../src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts#L358-L397):

```ts
} else if (data.type === 'status') {
  console.log('[VTT-DEBUG] 상태 메시지:', data.message);
  if (data.message === 'Recognition started') {
    recognizerReadyRef.current = true;
    // 서버 준비 완료 후에 MediaRecorder를 시작
    if (mediaRecorderRef.current) {
      if (mediaRecorderRef.current.state === 'inactive') {
        console.log('[VTT-DEBUG] 서버 준비 완료 후, MediaRecorder 시작');
        mediaRecorderRef.current.start(100);   // ← 여기서 throw한다
      } ...
    }
  }
  ...
} catch (error) {
  console.error('[VTT-DEBUG] JSON 파싱 에러:', error);   // ← 실태는 MediaRecorder 예외
  console.error('[VTT] 메시지 처리 에러:', error);
}
```

`onmessage` 전체가 하나의 try/catch로 감싸여 있기 때문에, JSON.parse 이외의 예외(`MediaRecorder.start()` 포함)도 이 catch로 빨려 들어가 **실태와 다른 「JSON 파싱 에러」 라벨**로 출력된다. 이것이 로그의 1행째(`[VTT-DEBUG] JSON 파싱 에러`)와 2행째(`[VTT] 메시지 처리 에러`)의 정체.

### 4-2. 같은 패턴이 5개 파일에 공통

| 파일 | `Recognition started` 후의 start | 공통 catch |
| --- | ---: | ---: |
| `v2/stt/hooks/use-speech-to-text.hook.ts` | L366 | L395-396 |
| `v2/ap/hooks/use-speech-to-text.hook.ts` | L367 | L396-397 |
| `v2/mobile/hooks/use-speech-to-text.hook.ts` | L395 | L424-425 |
| `v2/mobile-ap/hooks/use-speech-to-text.hook.ts` | L374 | L403-404 |
| `v1/stt/hooks/use-speech-to-text.hook.ts` | L366 | L395-396 |
| `interview-screen-mobile/hooks/use-speech-to-text.hook.ts` | L365 | L394-395 |

모든 변형이 같은 구조 → 「STT 버전에 관계없이 발생」한다는 사용자 관찰과 정합.

### 4-3. 설계상의 「서버 응답 대기 창」

이 코드베이스는 **「서버가 OK라고 응답한 뒤에야 처음으로 MediaRecorder를 start하는」 설계**로 되어 있으며, 상시 녹음하는 것은 아니다.

```
답변 턴 시작
  └─ startVoiceToText() 호출
      ├─ WS에 {type:'start'}를 송신
      └─ MediaRecorder는 inactive인 채로 대기  ← ★여기가 핵심
                ↓ (서버가 응답할 때까지 수십~수백ms)
  서버에서 {type:'status', message:'Recognition started'} 수신
  └─ onmessage가 MediaRecorder.start(100)를 호출  ← ★여기서 비로소 녹음 시작

답변 턴 종료
  └─ stopVoiceToText()
      ├─ MediaRecorder.stop() → state = inactive
      └─ WS에 {type:'stop'}(접속 자체는 유지)
```

[`use-speech-to-text.hook.ts:362`](../../src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts#L362)의 주석에도 명시:

```ts
// 서버 준비 완료 후에 MediaRecorder를 시작
```

**왜 이런 설계인가?** 서버 쪽 음성 인식 세션이 올라오기 전에 클라이언트에서 음성 청크를 보내면 서버가 놓칠 가능성이 있기 때문에, 핸드셰이크 구조로 되어 있다.

### 4-4. 「답변하는 턴에 이탈」하는 시나리오

1. **사용자 답변 턴 진입**: `startVoiceToText`가 호출되고, `initializeWebSocket()`으로 WS 접속 → 서버에 `{type:'start'}` 송신([`use-speech-to-text.hook.ts:644-711`](../../src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts#L644-L711))
2. **사용자 이탈**(탭을 닫음 / 뒤로 가기 / 다른 페이지로 이동)
3. 언마운트로 cleanup이 실행되어 MediaStream의 트랙이 종료된다(또는 `userStream` 공급원이 멈춘다)
4. 그러나 WebSocket의 클로즈 핸드셰이크가 끝나기 전에, 서버에서 비동기로 `{type:'status', message:'Recognition started'}`가 도착한다
5. `onmessage` 핸들러가 `mediaRecorderRef.current.start(100)`를 호출한다
6. **뒤쪽의 MediaStream 트랙이 이미 `ended`**이므로 브라우저는
   `NotSupportedError: Failed to execute 'start' on 'MediaRecorder': There was an error starting the MediaRecorder.`를 throw
7. 바깥 try/catch에 잡혀 「JSON 파싱 에러」 라벨로 출력된다

### 4-5. 첫 회 / 2번째 왕복 이후의 차이

`stopVoiceToText`는 WS 접속을 닫지 않고 `recognizerReadyRef.current`만 리셋한다. 다음 턴의 `startVoiceToText`에서 다시 `{type:'start'}`를 보내고 `Recognition started`를 기다린다. **매 턴 같은 「서버 응답 대기 창」이 열리기** 때문에, 첫 회에 한정된 버그가 아니다.

| | 첫 턴 | 2번째 왕복 이후 |
| --- | --- | --- |
| WS 접속 | 이제부터 확립(수십~수백ms) | 이미 open |
| 서버 쪽 인식 세션 | 초기화 | 재기동 |
| `MediaRecorder.start()`까지의 대기 시간 | **길다** | 짧다 |
| 재현 확률 | **상대적으로 높다** | 상대적으로 낮지만 **0은 아니다** |

---

## 5. 발생 계기 특정(regression timeline)

`Recognition started` 수신 후에 `MediaRecorder.start()`를 호출하는 「서버 응답 대기」 패턴의 도입 경위:

| 시기 | PR | 내용 | 영향 범위 |
| --- | --- | --- | --- |
| **2025-08-19** | [#1070 Feature/add google stt copy](https://github.com/company1/app1-frontend/pull/1070) (엔지니어) | 커밋 `091af400` "feat(음성 인식): WebSocket 대응과 MediaRecorder 추가"(엔지니어)에서 WebSocket + MediaRecorder 초기 구현. `Recognition started` 수신을 기다렸다가 `start(100)`를 호출하는 패턴과, `onmessage` 전체를 하나의 try/catch로 감싸 「JSON 파싱 에러」 라벨로 출력하는 구조도 이 시점에 함께 들어갔다. | `interview-screen-mobile` |
| **2025-10-22** | [#1737 refactor: migrate v2 interview to WebSocket-based speech recognition](https://github.com/company1/app1-frontend/pull/1737) (dev1) | PC v2 interview-screen이 브라우저 표준 SpeechRecognition에서 위의 WebSocket+MediaRecorder 구현으로 이행. `v2/stt`, `v2/ap`, `v2/mobile`, `v2/mobile-ap`, `v1/stt` 5개 파일에 같은 구조가 복제된다. | v2 계열 전체 + v1/stt |

**「이전에는 나오지 않았던」 것은, 브라우저 표준 SpeechRecognition을 사용하던 시기에는 `MediaRecorder.start()` 호출 자체가 존재하지 않았기 때문**. `#1737`(2025-10-22) 이후 PC에서도 보이게 된 것이 이 건의 시작점.

---

## 6. 수정 방침(제안)

우선도: **낮음**(기능 영향 없음, 로그 노이즈뿐).

### 수정 방침(간결판)

> 에러로 catch하는 대신, `MediaRecorder.start()` 직전에 MediaStream의 트랙 생존 체크(`track.readyState === 'live'`)를 넣고, 종료된 상태라면 info 로그를 남기고 건너뛴다.
> 아울러 `onmessage`의 try/catch를 「JSON 파싱용」「메시지 처리용」으로 분리해 잘못된 라벨 출력을 막는다.

### 안 A: `Recognition started` 핸들러 안에서 MediaStream 생존 체크(필수)

`mediaRecorderRef.current.start(100)`를 호출하기 전에 `userStream`의 트랙이 live인지 확인한다. 종료된 상태라면 info 로그로 「이탈 감지로 건너뜀」을 출력하고 아무것도 하지 않는다. 이렇게 하면 예외 자체가 발생하지 않게 된다.

```ts
if (mediaRecorderRef.current?.state === 'inactive') {
  const tracksLive = userStream?.getTracks().some((t) => t.readyState === 'live') ?? false;
  if (!tracksLive) {
    logWithTime('[VTT] MediaStream이 이미 종료되어 MediaRecorder.start를 건너뜀(이탈 감지)');
    return;
  }
  try {
    mediaRecorderRef.current.start(100);
  } catch (error) {
    // 사전 가드를 빠져나간 잔여 레이스(이탈 직후에 track이 ended로 바뀐 경우 등)
    console.warn('[VTT] MediaRecorder 기동 실패(이탈 중일 가능성):', error);
  }
}
```

대상: 5개 파일(v2/stt, v2/ap, v2/mobile, v2/mobile-ap, v1/stt, interview-screen-mobile).

### 안 B: try/catch의 라벨 분리(병용 권장)

`onmessage` 전체를 덮는 하나의 try/catch를 「JSON 파싱용」과 「메시지 처리용」으로 분리한다. 이렇게 하면 이 건 이외의 진짜 JSON 파싱 문제가 발생했을 때도 올바른 라벨로 로그가 남는다(운영 시 원인 구분 용이성 확보).

```ts
ws.onmessage = (event) => {
  let data: { type?: string; message?: string; [k: string]: unknown };
  try {
    data = JSON.parse(event.data);
  } catch (error) {
    // ① 프로토콜 위반(서버 쪽 메시지가 JSON이 아님)
    console.error('[VTT] WebSocket 메시지의 JSON 파싱 실패:', error, event.data);
    return;
  }

  try {
    if (data.type === 'recognition_result') {
      // ...
    } else if (data.type === 'status') {
      // ...(안 A의 가드가 붙은 start)
    } /* ... */
  } catch (error) {
    // ② 디스패치 중의 로직 예외(프로토콜 drift / 버그)
    console.error('[VTT] WebSocket 메시지 처리 에러:', { type: data.type, error });
  }
};
```

### 예상되는 에러와 수정 후의 라벨 정리

| 예상되는 예외 | 수정 후의 라벨 | 레벨 |
| --- | --- | --- |
| `JSON.parse(event.data)`의 `SyntaxError` | `[VTT] WebSocket 메시지의 JSON 파싱 실패` | `error`(서버 프로토콜 위반, 진짜 결함) |
| dispatch 안의 `TypeError`(`data.transcript` 등의 구조 불일치) | `[VTT] WebSocket 메시지 처리 에러 (type=...)` | `error`(프로토콜 drift, 진짜 결함) |
| 이번의 `MediaRecorder.start()` 실패(이탈 직후) | `[VTT] MediaStream이 이미 종료되어 MediaRecorder.start를 건너뜀(이탈 감지)` | `info`(사전 가드로 `error` 취급하지 않음) |
| 위의 잔여 레이스(만일의 경우) | `[VTT] MediaRecorder 기동 실패(이탈 중일 가능성)` | `warn` |

→ 이 건은 **애초에 `error`로 취급해서는 안 된다**. 이탈 중 정상 종료의 여파이므로 `info` / `warn`으로 충분.

---
