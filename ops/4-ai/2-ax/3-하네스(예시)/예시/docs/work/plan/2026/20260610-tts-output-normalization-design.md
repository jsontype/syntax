# TTS 출력 음량의 정규화: 설계와 수정 범위

관련: [bug §5/§9](docs/work/bug/2026/20260605-company2-ipad-audio-quality.md) / [음성 데이터 조사](docs/work/research/2026/20260606-company2-audio-data-investigation.md)

## 0. 배경과 목적

- 현재 AI 음성의 출력 경로에는 **정규화·리미터가 전혀 없고**, `sound-only`만 고정 `×0.6`(#4241)을 가진다. 출력 음량 = TTS 원음 진폭 × 게인 × OS/단말 라우팅 × 단말 음량.
- 그 결과 단말·상황에 따라 「폭음 / 극소 / 음 깨짐」이 불안정하게 나타난다(iPhone 크게/iPad 작게, Android에서 폭음↔극소의 반전). 고정 게인으로는 **절대 음량을 일정하게 만들 수 없다**(bug §9).
- **목적**: 출력 신호를 「일정하고 상한이 있는(폭음/클립이 없는)」 것으로 만든다. 소스(사전 녹음 인사 / 생성 TTS / 스트리밍)나 화면(sound-only / VRM)에 의존하지 않고 예측 가능한 레벨로 만든다.

### 본 설계가 「고치는 것 / 고치지 않는 것」(중요)

| 증상 | 본 설계(정규화)로 고쳐지는가 |
|---|---|
| 사전 녹음 인사와 TTS의 음량 차(처음만 크다 등) | ✅ 고쳐짐(소스 레벨을 맞춤) |
| 폭음·클립(음 깨짐의 한 원인) | ✅ 고쳐짐(리미터로 천장을 설정) |
| 화면 차(sound-only / VRM에서 레벨이 다름) | ✅ 고쳐짐(전 경로를 동일 마스터로) |
| 단말의 음량 조절 의존 | △ 완화(상한이 일정해져 다루기 쉬워지지만, 최종 음량은 단말 음량에 달림. 별도로 음량 UI 검토 여지) |
| **Android의 폭음↔극소 반전** | ❌ **이것만으로는 고쳐지지 않을 가능성이 큼**. 주원인이 「EC/AGC 마이크와 재생이 동일 AudioContext → 통신 모드 전환(출력이 통화 음량으로 관리됨)」이라면, **마이크 경로 분리**라는 별도 대응이 필요(§6). 정규화는 신호 쪽을 일정하게 할 뿐. |

→ **정규화는 필요하지만 충분하지 않다**. Android의 반전은 실기기에서 「통신 모드인지」를 확인하고(§6), 필요하면 별도 태스크로 대응한다.

## 1. 출력 경로 전량(조사 확정)

AI 음성이 스피커(`destination`)로 나가는 경로는 운영에서는 **2계통뿐**. 모두 **동일 AudioContext**(`audio-context-provider.tsx`가 1개 생성·공유)를 사용한다.

| # | 경로 | 파일(접속점) | 현재 게인 | 사용 화면 |
|---|---|---|---|---|
| 1 | sound-only(buffer / streaming) | `sound-only-viewer.tsx:49 / :108` | `×0.6` | company2 등 AP(sound-only) |
| 2 | VRM lip-sync(buffer / streaming) | `lip-sync-animation.ts:137 / :177` | 없음 | company3 등(VRM·v1/v2 공통) |
| - | sound-viewer | `sound-viewer/hooks/use-audio-player.hook.ts` | 없음 | **운영 미사용**(Storybook과 자기 참조뿐) → 대상 밖 |
| - | speaker-check `/audios/test.wav` | `<audio>` (HTMLMediaElement) | 네이티브 | 성질이 다름 → 대상 밖 |

- 녹음 `recordDest`는 **원음 레벨 그대로**(녹화 확인에 영향을 주지 않음). 정규화는 `destination`(스피커) 쪽만.
- VRM의 `analyser`(입 모양 해석)는 현행대로 source 직결을 유지(상대 진폭으로 동작하므로 영향 없음).

## 2. 설계: 마스터 출력 체인으로 집약

전 경로가 동일 AudioContext를 공유하므로, **provider에 마스터 출력 노드를 하나만 만들고 모든 source를 거기에 접속**한다(흩어진 게인을 한 곳에 집약).

```
[각 source / worklet] ──▶ masterGain ──▶ limiter(DynamicsCompressor) ──▶ destination
                       └▶ recordDest(원음·종전대로 별도 계통)
                       └▶ analyser(VRM만·종전대로)
```

- **masterGain**: 목표/메이크업 게인(#4241의 고정 0.6을 치환). 이름 있는 상수.
- **limiter**: `DynamicsCompressorNode`를 상한용으로 설정(threshold 부근을 천장으로). **폭음·클립을 구조적으로 불가능하게 만든다**. 스트리밍도 사전 스캔 없이 실시간 처리할 수 있는 것이 장점.
- 이로써 「큰 소스는 천장에서 억제하고, 작은 소스는 메이크업으로 끌어올려」 레인지가 압축되어, **실시간으로 실질적인 라우드니스 정규화**가 된다(음성 용도로는 충분·아티팩트 작음).

### 상수(`설정과 로직의 분리`·튜닝 가능하게)

```ts
// 값은 §5의 실측(사전 녹음 vs TTS의 dBFS)으로 최종 결정한다
const TTS_MASTER_GAIN = 1.0;            // 메이크업/목표(0.6을 치환)
const TTS_LIMITER = {
  threshold: -3,   // dBFS 천장
  knee: 0,
  ratio: 20,       // 실질 리미터
  attack: 0.003,
  release: 0.25,
} as const;
```

### 임의 보강(소스 레벨 엄밀 일치)
buffer 계열(사전 녹음/생성)은 사전에 피크 정규화해 동일 목표로 투입하면, 리미터의 부담이 줄어 깔끔하다.
- 신규 util `src/libs/audio/normalize-audio-buffer.ts`(`types ← libs ← components`를 준수): `AudioBuffer`의 피크 → `TARGET_PEAK_DBFS`에 맞추는 게인 산출.
- 적용점: `use-voice-synthesis.hook.ts`(generated/streaming 취득 시)·`use-audio-buffer-fetcher.hook.ts`(prerecorded 취득 시).
- 스트리밍은 사전 스캔이 불가하므로 limiter에 맡긴다(util 불필요).

## 3. 수정 범위(파일별·Phase별)

### Phase 1: 마스터 출력 + sound-only(= 이번 인시던트를 최소 diff로 해소)

| 파일 | 변경 내용 |
|---|---|
| `src/app/providers/audio-context-provider.tsx` | `masterGain → limiter → destination`을 생성. context 값에 `masterOut`(입력 노드 = masterGain)과 타입을 추가. `recordDest`는 종전대로. |
| `src/hooks/audio-hooks/use-audio-context.ts` | `useMasterOut()` 접근자 추가(+ `AudioContextType`에 항목 추가) |
| `src/components/shared/sound-only-viewer/sound-only-viewer.tsx` | buffer(L48-49)·streaming(L107-108)을 `connect(masterOut)`으로. 로컬 `TTS_PLAYBACK_GAIN`(0.6)을 철거. `recordDest` 접속은 유지. |

→ Phase 1 완료 시점에 company2(sound-only)는 「상한 있음·소스 레벨 일정」이 되며, #4241의 불안정한 고정 게인을 치환할 수 있다.

### Phase 2: VRM lip-sync(company3 등도 동일 정규화 아래로)

`AudioContext`/`recordDest`가 흐르는 경로에 `masterOut`을 하나 더할 뿐(같은 패턴 답습).

| 파일 | 변경 내용 |
|---|---|
| `src/services/vrm-viewer/animations/lip-sync-animation.ts` | constructor에 `masterOut` 추가. buffer(L137)·streaming(L177)을 `connect(masterOut)`으로. `analyser`/`recordDest`는 유지. |
| `src/services/vrm-viewer/animation-manager.ts` | `initializeVrmScene`(L43)→`addAnimation`(L53)→`new LipSyncAnimation`(L63)에 `masterOut`을 전달해 배선. |
| VRM 뷰어의 호출 지점(`initializeVrmScene`을 호출하는 곳. `shared/vrm-viewer/...`와 `shared/v2/vrm-viewer/...`의 hook/컴포넌트. 이미 AudioContext/recordDest를 넘기고 있음) | `useMasterOut()`을 취득해 `masterOut`을 넘긴다. ※구현 시에 정확한 호출 행을 특정 |

### 임의: 소스 레벨 정규화(Phase 1.5 / 별도 PR 가능)
| 파일 | 변경 내용 |
|---|---|
| `src/libs/audio/normalize-audio-buffer.ts`(신규) | 피크 정규화 util(+ `.test.ts` 필수) |
| `src/hooks/audio-hooks/use-voice-synthesis.hook.ts` / `use-audio-buffer-fetcher.hook.ts` | 취득한 buffer에 util 적용 |

### 대상 밖(명시)
- `sound-viewer`(운영 미사용·레거시)
- speaker-check `/audios/test.wav`(HTMLMediaElement·별도 계통)
- 녹음 `recordDest`의 레벨(**의도적으로 불변**)
- Android 통신 모드·라우팅(§6에서 별도)

## 4. 테스트·검증

- **유닛(Vitest 필수 대상)**: `normalize-audio-buffer`(util), `useMasterOut`(접근자). `shared` 본체(sound-only-viewer)는 본 프로젝트 방침에 따라 Storybook 검증(#4241과 마찬가지로 `.test.tsx`는 두지 않음).
- **Storybook**: sound-only / VRM의 재생이 masterOut 경유로 울리는 것을 확인.
- **회귀**: 녹음(`recordDest`)의 레벨이 종전과 동일(정규화가 녹음에 새지 않음)할 것.
- **실기기**: Android / iPhone(iOS26) / iPad에서 (a) 폭음이 사라지고 (b) 인사와 TTS의 레벨 차가 사라지고 (c) 클립(0dB)이 나오지 않는 것을 확인. **Android의 반전이 남는지**도 확인(남으면 §6으로).

## 5. 실측 필요(목표값의 근거 마련·먼저 실시 권장)
- `public/audios/`(사전 녹음 인사)와 DL 완료한 녹화의 TTS 구간의 **dBFS**를 `ffmpeg volumedetect`로 계측해 `TTS_MASTER_GAIN`/`TARGET_PEAK_DBFS`/`threshold`를 결정.
- 이로써 「낮춤/높임/상한」을 감이 아니라 실측으로 설정한다.

## 6. 별도 태스크 후보: Android 통신 모드(정규화로 고쳐지지 않는 부분)
- 계기 후보(확정 사실): 마이크를 `echoCancellation/noiseSuppression/autoGainControl = true`로 취득(`media-stream-provider.tsx:16-18`)하고, **재생과 같은 AudioContext에 접속**(`use-user-video-recording.hook.ts:64-65`).
- 대응 방향(실기기 원인 구분 후에 설계): 녹음용 마이크를 재생용 AudioContext에서 분리 / 녹음만 별도 AudioContext·`MediaRecorder` 직결로 함 / EC·AGC 제약의 재검토.
- **정규화(본 설계)와는 독립**. 둘 다 해야 비로소 Android의 안정화를 기대할 수 있다.

## 7. 기존 PR과의 관계
- #4241(sound-only 고정 0.6) → **본 설계의 masterGain으로 치환**(철거).
- #4242(재생 중 정지) → 무관·병존 가능.
- #4244(VRM에 게인·CLOSED) → 본 설계 Phase 2가 정식판으로서 대체.

## TODO
- [x] §5 실측(dBFS) → 인사 사전 녹음의 peak ≈ -2.7 dBFS(천장에 근접 = 「인사가 크다」와 정합)를 확인. 상수는 초기값을 설정하고 실기기 QA에서 최종 조정
- [x] Phase 1 구현(master output + sound-only, 0.6 철거)
- [x] Phase 2 구현(VRM 배선)
- [x] (임의) 소스 레벨 정규화 util → 이번에는 미채택(limiter+makeup으로 대체·최소 구성)
- [ ] 실기기 검증(폭음 해소·레벨 일정·녹음 불변) + 상수 튜닝
- [ ] Android 반전의 잔존 확인 → 남으면 §6을 별도 태스크화
- [ ] main 반영 방법 확정(forward-merge / cherry-pick)
- [ ] 커밋·push·PR(release/20260615 대상) ※사용자 지시 대기

## 구현 결과(2026-06-10)

- 브랜치: `fix/tts-output-normalization`(`release/20260615` 기점). #4241의 0.6 철거는 본 브랜치에 통합(독립 revert 없음).
- 변경 14개 파일(프로덕션 7 + STT 테스트 mock 7):
  - `audio-context-provider.tsx`: `masterGain → limiter(DynamicsCompressor) → destination`을 생성하고 `masterOut`을 공개.
  - `use-audio-context.ts`: `useMasterOut()` 추가.
  - `sound-only-viewer.tsx`: buffer/streaming을 `masterOut` 경유로. `TTS_PLAYBACK_GAIN=0.6` 철거.
  - `lip-sync-animation.ts` / `animation-manager.ts` / `use-vrm-animation.hook.ts`(v1,v2): `masterOut`을 배선(buffer/streaming).
  - STT hook 테스트 7개: mock에 `masterOut`을 보완(타입 정합).
- 녹음 `recordDest`는 4곳 모두 원음 유지(master를 거치지 않음) = 녹화 확인에 영향 없음.
- 상수(**실기기 QA에서 조정 필요**): `TTS_MASTER_GAIN = 0.8`(구 0.6의 치환·comfortable 레벨의 주 노브), limiter `threshold=-6 / ratio=12 / knee=3 / attack=0.003 / release=0.25`(폭음·클립의 천장).
- 품질 게이트: format / type-check / lint / test(1128 passed·전체 스위트) 모두 green.
- 커버: ✅ 인사와 TTS의 레벨 차·폭음/클립·화면 차(sound-only + VRM). ❌ Android 통신 모드 반전(§6·별도 태스크).
