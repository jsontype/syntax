# 미디어 트랙 mute 감지·녹화 복구 메커니즘 설계

작성일: 2026-07-15
최종 갱신: 2026-07-15
상태: 계획 중(설계 리뷰 대기)

## 개요

- **배경**: company3 면접 중단 인시던트(`docs/work/bug/2026/20260715-company3-interview-screen-blackout.md`). iOS의 OS 레벨 인터럽트로 마이크·카메라 트랙이 mute되고, 복귀하지 못한 채 면접이 「정상 완료」됐다. 영상 프레임 0·음성 디지털 무음의 청크가 약 90초간 기록되어 지원자의 답변(후반 전 섹션)이 유실됐다
- **목적**: 트랙 mute/ended를 감지해 `getUserMedia` 재취득으로 스트림을 교체하고, **녹화를 한 번 멈춘 뒤 새 스트림으로 재개한다**. 지원자에게는 화면으로 알린다
- **사용자 결정 사항**: mute 중에도 면접 진행(대화)은 멈추지 않는다. 녹화는 stop → 새 스트림으로 재개하는 방식

### 가결정 사항(리뷰에서 확인 필요)

사용자 부재 중에 권장값으로 가결정한 항목. 변경이 있으면 설계를 수정한다.

| # | 논점 | 가결정 |
|---|---|---|
| 1 | 대상 화면 범위 | **검토 필요(사용자 판단 보류)**. QA 실기 재현(`docs/qa/20260716_media-track-mute-interruption-qa.md`)에서 재현 조건·자연 복귀 여부를 확인한 뒤 결정한다 |
| 2 | 복구 트리거 | 자동(mute 5초 지속 / ended 즉시) + visibility 복귀 시 + 실패 시에는 배너를 탭해 수동 재시도 |
| 3 | 알림 UI | 비모달 화면 내 배너(면접 진행을 방해하지 않음) |
| 4 | 재시도 정책 | 백오프 2s→4s→8s, 세션당 복구 사이클 상한 5회 |

## 전제(코드 조사로 확인한 사실)

- `MediaStreamProvider`(`src/app/providers/media-stream-provider.tsx`)에는 `replaceStream()`이 이미 있다(현재 UI에서는 미사용). `acquireStream()`은 음성 트랙에만 mute/unmute/ended 진단 리스너를 등록한다(영상 트랙은 감시 없음)
- **STT hook은 `userStream` 교체를 자동으로 따라간다**: 초기화 useEffect가 `userStream`에 의존하므로 교체하면 클린업 → 재초기화된다(`use-speech-to-text.hook.ts`의 `initializeSpeechRecognition` 의존 체인)
- **셀프 뷰도 자동으로 따라간다**: `video-box-without-vad.tsx`의 attach useEffect는 `[stream, sharedStream]` 의존
- **모바일 계열의 canvasStream도 자동으로 따라간다**: `use-sync-user-video-to-canvas-stream-atom.hook.ts`가 `userStream` 의존으로 atom을 다시 쓴다
- **녹화 hook(`use-user-video-recording.hook.ts`)만 따라가지 않는다**: MediaRecorder가 시작 시점의 combinedStream을 계속 붙잡는다. 복제본은 4개 파일(interview-screen / interview-screen-mobile / tutorial-screen / presentation-screen)이지만, tutorial-screen은 호출이 주석 처리되어 있어 실질 3개 파일. 호출하는 화면은 10곳
- 녹화는 10초마다 `recorder.stop(); recorder.start()`하는 청크 방식. 번호 매기기는 `chunk-index-persistence`(sessionStorage)로 이어 갈 수 있다
- `track.stop()`(정상 종료 경로)에서는 mute/ended 이벤트가 발생하지 않는다 → 면접 완료 처리에서 오탐이 생길 일은 없다

## 접근 방식 비교

| 안 | 내용 | 평가 |
|---|---|---|
| **안 1: Provider 집중형(채택)** | 감지·복구·상태 공개를 `MediaStreamProvider`에 집약. 녹화 hook은 「userStream 변화 시 녹화 재개」만 대응 | STT/프리뷰/canvas의 자동 추종을 최대한 활용. 복제본 수정이 최소(재개 useEffect 1개). 전 화면에 일괄 적용 |
| 안 2: hook 분산형 | 각 녹화/STT hook이 자기 트랙을 감시해 개별 복구 | 복제본 drift를 악화시킨다(STT 6중 복제 전례). 기각 |
| 안 3: 감지만 공통화·복구는 탭 기점만 | 자동 복구 없이 배너 탭으로만 replaceStream | 단순하지만 지원자가 알아차리지 못하면 이번 건과 같은 결말. 기각(자동+탭 병용이 상위 호환) |

## 설계

### 컴포넌트 구성

```
MediaStreamProvider(변경)
├─ 트랙 상태 감시: video/audio 두 트랙에 mute/unmute/ended 리스너
├─ recoverStream(): 자동 복구(acquireStream 재실행 + muted 검증 + 백오프)
└─ context 공개: mediaHealth { status, retry }
        │
        ├─ use-user-video-recording.hook(변경·실질 3개 복제본)
        │    └─ userStream 변화 && isRecording → 녹화 재개(트랙 비파괴)
        ├─ use-speech-to-text.hook(변경 없음·자동 추종)
        ├─ video-box*(변경 없음·자동 추종)
        └─ MediaInterruptedBanner(신규 shared UI)
             └─ 각 면접 화면이 mediaHealth를 구독해 표시(10개 화면)
```

### 1. MediaStreamProvider: 감지

- `acquireStream()`의 기존 음성 리스너를 전 트랙(video + audio)으로 확장
- 진단 로그: `vh-dialogue-log.ts`의 kind에 `video_track_mute` / `video_track_unmute` / `video_track_ended`를 추가(기존 `track_mute` 계열은 음성용으로 호환 유지. `MAX_TRACK_EVENT_LOGS` 상한은 진단 로그에만 적용하고, 복구 트리거는 카운트와 독립)
- 복구 트리거 조건:
  - 어느 한 트랙의 `mute`가 **5초 지속**(`RECOVERY_TRIGGER_MS = 5000`). `unmute`면 타이머 해제. 5초로 하는 이유는 착신 배너 표시만으로 몇 초간 mute → 자동 복귀하는 경우(이번 건의 AudioContext는 2.5초 만에 복귀)를 제외하기 위해서다
  - `ended`는 즉시 트리거
  - `AudioContext.state === 'interrupted'`는 **트리거로 삼지 않는다**(트랙 mute가 본질. interrupted는 진단 로그만)

### 2. MediaStreamProvider: 자동 복구 `recoverStream()`

1. `status = 'recovering'`으로 전이, 진단 로그 `media_recovery(phase=attempt)` 송신
2. 현재 deviceId로 `acquireStream()` 재실행(`replaceStream`과 같은 경로. 이전 트랙은 stop)
3. **새 스트림의 모든 트랙이 `muted === false`인지 검증**. muted 상태 그대로면 실패로 처리(OS 인터럽트가 이어지는 동안에는 muted 스트림이 반환되기 때문)
4. 실패 → 백오프 재시도(2s→4s→8s). 여기에 `visibilitychange`로 foreground에 복귀하는 순간 즉시 재시도(인터럽트 해소의 가장 유력한 신호)
5. 3회 실패 → `status = 'failed'`. 배너가 「탭해서 재개」 안내로 바뀌고, 탭(user gesture)하면 `retry()` 실행
6. 성공 → `setState`로 userStream 교체, `status = 'healthy'`, 진단 로그 `media_recovery(phase=success)`
7. 복구 사이클은 세션당 상한 5회(무한 루프 방지). 초과 후에는 `failed`로 고정
8. `getUserMedia`가 `NotAllowedError` / `NotFoundError`를 반환하면 즉시 `failed`(권한 박탈·기기 분실은 재시도가 무의미)

### 3. 녹화 hook: 녹화 재개(복제본 4개 모두 동일한 형태로 수정·이 중 녹화가 가동 중인 것은 3계통)

`use-user-video-recording.hook.ts`에 추가:

```
useEffect(() => {
  // userStream의 동일성 변화를 감지(첫 마운트는 제외)
  if (!isRecording) return;
  restartRecordingWithCurrentStream();
}, [userStream]);
```

`restartRecordingWithCurrentStream()`(재개 전용 경로. `stopRecording`은 쓰지 않는다 — 그쪽은 트랙을 stop하는 완전 종료용):

1. `intervalId` 클리어, 이전 recorder `stop()`(마지막 청크가 `ondataavailable`에서 회수되고 `onstop`에서 fileIndex가 증가하는 기존 경로를 그대로 탄다)
2. 이전 `micSource.disconnect()`
3. `getCombinedStream()` 재실행(새 userStream의 영상 + recordDest 음성. canvasStream 계열은 atom이 이미 새 스트림으로 갱신됨)
4. 새 MediaRecorder 생성·`start()`, chunk interval 재설정
5. chunk 번호는 `chunk-index-persistence`로 이어 간다(리로드 대응과 같은 메커니즘. 덮어쓰기 없음)

대상: `interview-screen/hooks` / `interview-screen-mobile/hooks` / `presentation-screen/hooks`의 3개 파일(tutorial-screen은 녹화를 쓰지 않으므로 대상 외. 다만 hook 파일 자체는 동일한 형태로 수정해 drift를 막는다)

### 4. 알림 UI: `MediaInterruptedBanner`(신규)

- `src/components/shared/media-interrupted-banner/`(순수 UI·hooks 없음·Storybook 필수)
- 표시 제어는 각 면접 화면(10곳)이 `mediaHealth.status`를 구독:
  - `recovering`: 「카메라·마이크가 일시 정지되었습니다. 복구하고 있습니다…」
  - `failed`: 「카메라·마이크가 정지되었습니다. 탭해서 재개해 주세요」(탭하면 `retry()`)
  - `healthy`: 표시하지 않음
- 비모달(면접 진행은 계속한다는 사용자 결정과 정합)

### 5. 데이터 플로(이번 인시던트를 재연해 검증)

```
07:45:01 OS 인터럽트 → video/audio track mute
   ↓ (5초)
watcher 발화 → 자동 복구 시도 → 인터럽트가 이어지는 동안에는 muted 검증에서 실패
   ↓ 배너 표시 「복구하고 있습니다…」
백오프 재시도 / 지원자가 면접 화면으로 돌아옴(visibility 복귀) → 재취득 성공
   ↓
userStream 교체
   ├─ STT: 자동 재초기화 → 이후 발화가 인식된다(「...。」가 되지 않음)
   ├─ 셀프 뷰: 재부착 → 검은 화면 해소
   └─ 녹화 hook: 녹화 재개 → 청크에 영상·음성이 돌아온다
   ↓ 배너 소등, 진단 로그로 전 과정 관측 가능
```

### 6. 오류 처리·엣지 케이스

| 케이스 | 동작 |
|---|---|
| 면접 완료 처리와 경합 | `stopRecording` 후에는 `isRecording=false`이므로 재개 경로는 no-op. provider 쪽도 화면 언마운트 시 감시 해제 |
| 정상 종료 시의 track.stop() | mute/ended 이벤트는 발생하지 않는다(사양). 오탐 없음 |
| replaceStream(기기 전환)에 의한 트랙 정지 | 위와 같음. 이전 트랙의 리스너는 트랙과 함께 사라진다 |
| 복구 중 다시 mute | 복구 사이클 상한(5회) 안에서 재실행 |
| 권한 박탈·기기 분실 | 즉시 `failed`, 배너로 안내 지속 |
| Bluetooth 불안정으로 인한 mute/unmute 진동 | 5초 지속 조건으로 디바운스. 진단 로그는 기존 상한 30건으로 억제 |

### 7. 테스트

- **provider 감시 로직**: vitest. 트랙 mock으로 mute → 5초 → 복구 호출 / unmute면 취소 / ended 즉시 / 백오프 / 상한 / muted 검증 실패
- **녹화 hook**: 기존 테스트에 추가 — userStream 교체 시 recorder 재생성·fileIndex 지속·새 스트림의 트랙을 stop하지 않을 것(복제본 3개분)
- **배너**: Storybook(recovering / failed 상태)
- **실기 검증**(자동화 불가·QA 절차서화): iOS 실기에서 착신·화면 잠금·Siri 실행 → 배너 표시·복구·청크 크기 회복 확인
- 검증에는 `/verify` + 개발 환경에서의 `chrome://webrtc-internals` 상당의 확인을 병용

### 8. 릴리스 전략(release-strategy skill을 따른 분할 방침)

- **PR1(저위험·선행)**: 감지 + 진단 로그만(video track 리스너 추가, `vh-dialogue-log` 타입 확장). 동작 변경 없음. 운영에서 mute 발생 빈도·복귀율의 실데이터를 얻을 수 있다
- **PR2**: 자동 복구 + 녹화 재개 + 배너 UI. PR1의 데이터로 발동 조건(5초)의 타당성을 확인한 뒤 진행
- feature flag는 도입하지 않는다(PR 분할로 단계 릴리스하는 편이 관리 대상이 적다)

## 범위 밖(별도 과제)

- 업로드 청크의 크기 이상 감지(서버 쪽 관측점) → 별도 Issue
- mute 중 면접 진행 일시 정지 → 사용자 결정에 따라 대상 외
- STT hook 복제본 6개의 통합 리팩터링 → 알려진 구조 과제지만 이번 건에 섞지 않는다
- 과거 세션 구제(company3 개별 대응은 문의 대응으로 완료)

## TODO 관리

### Phase 0: 설계
- [x] 코드 조사(provider / 녹화 hook / STT / canvas 추종성)
- [x] 설계 문서 작성
- [ ] QA 실기 재현(`docs/qa/20260716_media-track-mute-interruption-qa.md`, 별도 PR) → 재현 조건·자연 복귀 여부 확인
- [ ] QA 결과를 바탕으로 범위 결정·설계 리뷰(가결정 사항 4건)

### Phase 1 이후
- 설계 승인 후 writing-plans로 구현 계획 작성

## 참조

- 조사 기록: `docs/work/bug/2026/20260715-company3-interview-screen-blackout.md`
- 진단 로그 도입 경위: `docs/work/bug/2026/20260706-mobile-speaker-noise-logging.md`
- 청크 번호 영속화: `src/libs/interview-screen/chunk-index-persistence.ts`
