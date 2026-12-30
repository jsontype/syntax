# interview-setup: mic-check 후에 마이크가 남는다 / 뒤로 가기 전환에서 「마이크」와 「마이크와 카메라」 이중 권한 요청

AI 면접 전 셋업 흐름(camera-check → mic-check → speaker-check)에서,
(1) mic-check를 벗어난 뒤에도 마이크 스트림이 남아 있는 것 같고,
(2) speaker-check에서 「뒤로」를 눌러 mic-check로 돌아가면 **「마이크」** 권한과 **「마이크와 카메라」** 권한이 둘 다 표시되며,
(3) 애초에 mic-check는 「마이크」 권한만으로 충분할 것이라는 보고.

- **발견일**: 2026-06-11
- **대상**: `src/components/contents/interview-setup/`(camera-check / mic-check / speaker-check)
- **관련**: [`20260610-iphone-mic-not-released-after-interview.md`](20260610-iphone-mic-not-released-after-interview.md)(면접 화면 쪽의 iOS 마이크 해제 문제. **같은 「disconnect하지 않은 MediaStreamAudioSourceNode × iOS」 패턴이 setup 쪽에도 있다**)

---

## 1. 전제(setup 흐름의 구조)

- 레이아웃: `src/app/interview-setup/layout.tsx` = **`AudioContextProvider`뿐**. `MediaStreamProvider`는 **없다**.
  - → AudioContext는 **setup 전체 화면(camera/mic/speaker/select-interviewer)에 걸쳐 생존**한다.
  - → 각 화면의 `VideoBox`는 공유 스트림이 없으므로 **화면마다 직접 `getUserMedia`**를 한다(화면 전환마다 획득→해제를 반복하는 설계).
- camera-check: `<VideoBox videoDeviceId={selectedCamera} isRunningVAD={!isMobileDevice} />`（`camera-check.tsx:195`）
- mic-check: `<VideoBox audioDeviceId={selectedMic} hasBorder />`(`mic-check.tsx:167`) ※ `isRunningVAD` 미지정 → **기본값 true(모바일에서도 VAD 동작)**
- speaker-check: `getUserMedia` 없음(`enumerateDevices` + `<audio>` 재생뿐)

---

## 2. 확정 사실(코드 근거)

### (A) 「마이크」 단독 권한 대화상자의 정체 = mic-check의 SpeechRecognition 실제 세션 시작

`mic-check.tsx:46-71` `checkSpeechApiSupport()`:

```ts
const recognition = new SpeechRecognition();
recognition.lang = 'en-US';
recognition.interimResults = true;
...
recognition.start();   // ← 지원 여부 판정만을 위해 실제 세션을 시작
```

- **Web Speech API는 getUserMedia와 별개 계통의 마이크 권한**을 요구한다 → 이것이 「마이크」만 묻는 프롬프트.
- **`stop()`/`abort()`가 어디에도 없고 effect의 cleanup도 없다**. 시작한 세션은 방치된다(무음 타임아웃으로 자연 종료될 때까지 마이크를 점유).
- `recognition`은 로컬 변수이고 종료 수단도 없다.
- effect 의존성은 `[hashedEmail, getValue]`. `hashedEmail`은 session 로딩이 끝나면 `hash('')`→`hash(email)`로 바뀌므로 **effect가 다시 실행되어 `recognition.start()`가 중복 실행될 수 있다**.
- 부차 버그: API 미지원 브라우저에서는 `new SpeechRecognition()`(undefined)이 **try/catch 밖에서 throw**한다(지원 여부 판정 함수인데 미지원이면 죽는다).

### (B) 「마이크와 카메라」 권한 = VideoBox가 video를 반드시 요구하는 구조

`video-box.tsx:118-121`:

```ts
const baseConstraints: MediaStreamConstraints = {
  video: videoDeviceId ? { deviceId: { exact: videoDeviceId } } : true,  // ← 미지정이어도 true
  audio: audioDeviceId ? { deviceId: { exact: audioDeviceId } } : true,
};
```

- mic-check는 `audioDeviceId`만 넘기지만, **`videoDeviceId` 미지정 → `video: true`**가 되어 카메라를 포함한 획득 = 「마이크와 카메라」 프롬프트.
- fallback(`:129`)도 `{ video: true, audio: true }`.
- ※ mic-check는 camera-check에서 고른 카메라 deviceId를 넘기지 않으므로 **미리보기는 기본 카메라**가 된다(선택값이 반영되지 않는 작은 부정합).

→ 뒤로 가기 전환에서의 **이중 프롬프트 내역**: 「마이크」=(A) SpeechRecognition, 「마이크와 카메라」=(B) VideoBox의 getUserMedia. 마운트할 때마다 둘 다 실행된다. 화면마다 획득→해제를 반복하므로 iOS Safari에서는 다시 들어올 때마다 다시 프롬프트가 뜰 수 있다.

### (C) mic-check를 벗어난 뒤 마이크가 남는 경로

1. **VideoBox 자체의 해제는 올바르다**: unmount 시 직접 만든 스트림의 모든 트랙을 stop(`video-box.tsx:300-304`). VAD도 `pause()`→`destroy()`(`use-voice-capture-and-recognition.ts:207-234`).
2. **그러나 `getMicrophoneVolume()`이 발화를 감지할 때마다 누수**(`use-voice-capture-and-recognition.ts:48-78`):

```ts
const source = audioContext.createMediaStreamSource(streamRef.current); // 발화가 시작될 때마다 새로 생성
const analyser = audioContext.createAnalyser();
source.connect(analyser);
// ← disconnect가 전혀 없다. 발화할 때마다 source+analyser가 누적
```

- 이 `audioContext`는 **layout 레벨의 공유 AudioContextProvider**다. mic-check를 벗어나도(speaker-check 표시 중에도) **disconnect하지 않은 `MediaStreamAudioSourceNode`가 AudioContext 위에 생존**한다.
- 이는 면접 화면 쪽에서 확정한 **「disconnect하지 않은 source 노드가 남으면 iOS가 마이크를 해제하지 않는」 패턴과 동일**하다(track.stop()을 마쳤어도 해제되지 않는다).
- mic-check는 `isRunningVAD` 미지정 = **모바일에서도 VAD가 동작**하므로 iPhone에서도 발화할 때마다 이 누수가 발생한다(camera-check는 모바일에서 VAD off, PC에서는 같은 누수가 있음).
3. **(A)의 SpeechRecognition 방치 세션**도 자연 종료까지 마이크를 점유한다(일시적이지만 체감된다).

### (D) 보충(측정 로직의 부차 버그)

`getMicrophoneVolume`은 `connect` 직후에 `getByteTimeDomainData`를 한 번만 읽기 때문에, Analyser에 데이터가 쌓이기 전의 값(거의 무음=128 부근)을 반환할 가능성이 높다. 음량 값으로서 사실상 기능하지 않는다는 의심(이번 증상과는 별개의 품질 문제).

---

## 3. 증상과 원인의 매핑

| 보고 증상 | 원인(확정) |
|---|---|
| 「마이크」 권한이 뜬다 | (A) `checkSpeechApiSupport`의 `recognition.start()`(Web Speech API의 별개 계통 권한 · 지원 여부 판정만을 위해 실제로 시작) |
| 「마이크와 카메라」 권한이 뜬다 | (B) VideoBox가 `videoDeviceId` 미지정이어도 `video: true`를 강제 |
| 뒤로 갈 때마다 다시 프롬프트 | 화면 단위로 획득→해제를 반복하는 설계(setup에 공유 스트림 없음) × iOS의 재프롬프트 동작 |
| mic-check 후에도 마이크가 남는다 | (C) layout 공유 AudioContext 위의 disconnect하지 않은 `MediaStreamAudioSourceNode` 누적(발화마다) + (A)의 방치 세션. 면접 화면과 동일한 iOS 패턴 |

---

## 4. 수정 방향(구현 미착수 · 후보)

1. **(A) 지원 여부 판정에서 실제 세션을 시작하지 않는다**: `typeof (window.SpeechRecognition || window.webkitSpeechRecognition) !== 'undefined'` 존재 확인으로 교체(최소 · 저위험. 「마이크」 프롬프트와 방치 세션이 사라진다). 꼭 실제 기동이 필요하다면 cleanup에서 `abort()` + 결과를 세션 내 캐시. 미지원 브라우저에서 throw하는 부차 버그도 동시에 고쳐진다.
2. **(C) `getMicrophoneVolume`의 `source`/`analyser`를 측정 후 `disconnect()`**(또는 한 번만 생성해 재사용). 면접 화면에서 실시한 수정과 같은 형태.
3. **(B)는 사양 판단**: mic-check의 UI는 영상 미리보기 + 녹색 테두리이므로 현재 사양 그대로라면 카메라 권한이 필요하다. 권한을 「마이크만」으로 하려면 (i) VideoBox에 audio-only 모드(`video`를 요구하지 않는 옵션)를 추가하고 미리보기를 음성 비주얼라이저(기존 `mirror-audio-visualizer` 등)로 바꾸거나, (ii) setup 레이아웃에 공유 스트림(MediaStreamProvider 상당)을 두어 권한을 최초 1회로 모은다(재프롬프트 자체가 사라지지만 영향 범위가 크다).
4. 소규모 수정: mic-check의 VideoBox에 camera-check에서 선택한 `videoDeviceId`를 넘긴다(미리보기의 일관성).

> 권장 최소 세트 = 1 + 2(프롬프트 1개 감소 · 마이크 잔류 해소). 3은 「마이크 권한만 요청해야 하는가」라는 제품 판단이 필요하므로 별도.

---

## 5. 대응 현황

### 구현 완료(후보 1+2 = PR #4297 · `release/20260615` 시작점)
- `mic-check.tsx`: `checkSpeechApiSupport`를 존재 확인(`!!SpeechRecognition`)으로 교체. 실제 세션 시작·방치·미지원 브라우저 throw를 해소.
- `use-voice-capture-and-recognition.ts`: `getMicrophoneVolume()` 측정 후 `source.disconnect()` 추가(노드 누적 해소).
- `use-voice-capture-and-recognition.test.ts` 신규: 회귀 3건(disconnect 1회 / 2회에도 누적 없음 / onSpeechEnd 보전). 수정 전 FAIL → 수정 후 PASS.
- 게이트: format / type-check / lint / test 전체 1131건 PASS.

### 미대응(사양 판단 · 별도 과제)
- 후보 3: mic-check의 권한을 「마이크만」으로 한다(VideoBox의 audio-only 모드 or setup 공유 스트림화).
- 후보 4: mic-check의 VideoBox에 camera-check에서 선택한 카메라를 넘긴다.
- §2(D): `getMicrophoneVolume`의 측정 타이밍(connect 직후에 읽어 값이 거의 무음으로 고정된다는 의심).
- iPhone 실기기 확인: (1) mic-check에 다시 들어갈 때 「마이크」 단독 프롬프트가 뜨지 않는지 (2) speaker-check 중에 마이크 표시가 사라져 있는지.
