# 음량이 "다음 면접에서 과보정되어 반영"되는 버그(원인 ②)의 수정 방침

> ⚠️ **취소(2026-06-14)**: 이 방침(원인 ② = 디바이스 ID 읽기를 `forceRefresh`로 최신화)은 사용자 지적에 따라 **음량 증상에 대해 빗나간 대책**이라고 판단했다. PR #4358은 클로즈·브랜치 삭제 완료. 디바이스 ID는 음량의 대리 지표에 지나지 않으며 **같은 디바이스에서의 음량 변동에는 효과가 없다**. **진짜 원인은 원인 ①**(마이크 EC/AGC와 재생이 같은 AudioContext에 동거 → 통신 모드의 더킹/펌핑. [bug §6](docs/work/bug/2026/20260605-company2-ipad-audio-quality.md) / [정규화 설계 §6](docs/work/plan/2026/20260610-tts-output-normalization-design.md)). 아래는 경위 기록으로 남긴다.

관련:
- 버그 기록: [`../bug/20260605-company2-ipad-audio-quality.md`](docs/work/bug/2026/20260605-company2-ipad-audio-quality.md)
- 정규화 설계(원인 ①의 음량 레벨 쪽 / 별도 축): [`20260610-tts-output-normalization-design.md`](docs/work/plan/2026/20260610-tts-output-normalization-design.md)
- 관련 PR: #4347(`AudioContext.setSinkId`로 선택한 스피커를 출력 대상에 적용·`release/20260617`에 머지 완료) / #4292(출력 정규화·OPEN)

## 0. 증상과 원인 구분(확정)

- 증상: AI 음성이 "커진 다음에 작아지는" 식으로 진동하고, **조정이 실시간으로 먹히지 않다가 다음에 면접을 실시할 때 반영되며, 과보정으로 비정상적으로 작아진다**.
- 사용자 확인으로 **패턴은 "면접을 다시 할 때마다 바뀐다"(= 세션을 넘나든다)**로 확정.
  - 세션 내 펌핑(원인 ① = 마이크 EC/AGC와 재생이 같은 AudioContext에 동거 → 통신 모드)과는 별도 축. 원인 ①은 이 문서의 대상 외(§6에서 별도 태스크).
- → 이 문서는 **원인 ②(설정을 mount 시 1회만 읽고 + stale 캐시라서 다음 면접에서야, 그것도 오래된 값으로 반영된다)**의 수정 방침으로 좁힌다.

## 1. 근본 원인(코드 근거 포함·확정)

### 결함 A: `getValue`의 캐시 선조회가 staleTime을 무시한다

`src/hooks/use-redis.ts:82-88`
```ts
// 캐시 확인
const cached = queryClient.getQueryData(['redis', key]);
if (cached !== undefined) {
  logger.logCache(key, true, 'Redis Cache');
  setLoading(false);
  return cached;            // ← staleTime을 전혀 보지 않고 즉시 반환
}
```
- 전역 설정 `src/app/providers.tsx:24-25`: `staleTime: 7일 / gcTime: 7일`.
- `forceRefresh: true`(`use-redis.ts:71-80`)를 넘길 때만 `fetchQuery({ staleTime: 0 })`로 최신화된다. **device 계열을 읽는 곳은 어디도 `forceRefresh`를 넘기지 않는다.**
- 결과: 한 번 캐시에 올라간 값은 `setValue`(같은 클라이언트에서 `setQueryData` 갱신)나 하드 리로드, `forceRefresh`/invalidate가 있기 전까지 **최대 7일(사실상 리로드 전까지) 오래된 채로 반환된다**.
- **공유 계정 운영(company2는 전체 지원자가 계정 1개를 공용)에서는 심각**: 이전 지원자가 키오스크 단말에서 고른 `selectedSpeaker`가 캐시에 남아, 다음 지원자의 면접에서 그 오래된 값이 읽힐 수 있다.

### 결함 B: provider가 설정을 mount 시 1번만 읽는다(실시간 미반영)

- **출력(스피커 = 음량에 직결)** — `src/app/providers/audio-context-provider.tsx`(#4347):
  ```ts
  useEffect(() => {
    if (!email) return;
    const deviceId = await getValue(`${hashEmail(email)}:selectedSpeaker`); // ← forceRefresh 없음
    if (...) setSelectedSinkId(deviceId);
  }, [email, getValue]);   // ← selectedSpeaker가 변해도 재실행되지 않음(mount 시에만)
  ```
  읽은 값을 다른 effect(deps `[state.audioContext, selectedSinkId]`)에서 `ctx.setSinkId(selectedSinkId)`해 출력 디바이스를 전환한다 = **디바이스마다 음량이 달라진다**.
- **입력(마이크/카메라)** — `src/app/providers/media-stream-provider.tsx:133-142`:
  ```ts
  const [camera, mic] = await Promise.all([
    getValue(`${emailHash}:selectedCamera`).catch(...),  // ← forceRefresh 없음
    getValue(`${emailHash}:selectedMic`).catch(...),     // ← forceRefresh 없음
  ]);
  // ...acquireStream(...)에서 getUserMedia
  }, [status, session?.user?.email, getValue, acquireStream]);  // ← device 값이 변해도 재실행되지 않음
  ```
  마이크의 `autoGainControl` 등의 제약도 이 getUserMedia 시점에만 적용된다.
- provider가 다시 mount되는 것은 **면접 layout이 재마운트될 때**(예: interview-setup → interview 라우트 이동, 면접 다시 하기). `src/app/**/interview*/layout.tsx`(v0/v2/v3/(service1) 등 다수)가 provider를 감싼다.

### 왜 "큼 → 작음 → 과소·다음 실시에서 반영"이 되는가(인과)

1. 설정 변경은 **mount 시에만 읽힌다**(결함 B) → 실시간으로 먹히지 않고 **다음 면접(재 mount)에서 처음 적용** = "다음에 실시했을 때 반영".
2. 그 읽기가 **stale 캐시**(결함 A)면 적용되는 값이 **현재 선택과 어긋난다**(오래된 값·공유 계정의 타인 값). 사용자는 "아직 이상하다"며 재조정 → 적용이 한 박자 늦고 + 옛 값이므로 **의도한 값을 지나친다(오버슈트) → "과보정으로 비정상적으로 작다"**라는 지연 피드백 발진이 된다.
3. 디바이스가 바뀌면 음량도 크게 달라지므로(내장/외부/Bluetooth/통화용 이어피스 등), 이 어긋남이 "큼 → 작음"의 진폭으로 체감된다.

→ **본질은 "사용자가 고른 설정이 해당 면접에 확실하게·즉시·정확하게 적용되지 않는" 것.** 수정은 "항상 최신 선택을 읽고(fresh) + 반영 시점을 선택 시점에 가깝게 당기는" 것으로 이를 해소한다.

## 2. 수정 방침(안 비교)

| 안 | 내용 | 고치는 결함 | 영향 범위/리스크 | 평가 |
|---|---|---|---|---|
| **안 1(권장)** | device 계열 읽기를 **`getValue(key, { forceRefresh: true })`**로 한다(`audio-context-provider`의 selectedSpeaker / `media-stream-provider`의 selectedCamera·selectedMic) | A(stale 제거) | **극소**. 기존 공개 옵션을 쓸 뿐. device 키에만 한정 | ◎ 최소 diff·낮은 리스크로 확정 증상 해소 |
| 안 2 | `getValue`의 캐시 선조회 자체를 staleTime에 맞게 고친다(`use-redis.ts:83-88`을 `fetchQuery`로) | A(전체 caller) | **큼**. route-plan / ATS params 등 `getValue`의 모든 caller와 7일 캐시 전제에 파급. 광범위한 QA 필수 | △ 별도 태스크에 적합(횡단 개선) |
| 안 3 | 설정 변경을 provider에 실시간 반영(mount 시 1회 읽기를 없애고 focus/visibility에서 다시 읽거나 Jotai로 선택값을 공유해 재적용) | B(반영 시점) | 중간. provider 라이프사이클/재취득 설계 추가 | ○ 면접 중 즉시 전환이 요건이 되면 추가(이번 확정 증상 = 세션 간 문제에는 안 1로 충분) |

### 권장: 안 1(+ 안 3은 follow-up 후보)

- 확정 증상은 "**다음 면접에서** 반영·과보정" = 재 mount 경계에서 일어난다. 안 1은 **그 재 mount 시의 읽기를 반드시 최신화**하므로 "면접에 들어간 시점의 selected 값 = 사용자가 지금 고른 값"이 되어 **어긋남·오버슈트가 사라진다**.
- `forceRefresh`는 `use-redis.ts`가 "뒤로 가기 버튼으로 돌아온 경우 등 확실히 최신 값이 필요한 경우"를 위해 **이미 마련해 문서화**한 옵션이다. 새 추상화를 만들지 않고 기존 패턴을 따른다(형제 구현과 통일).
- 안 2의 횡단적 캐시 의미 변경은 blast radius가 크므로 **이번 건에서는 채택하지 않는다**(필요하면 별도 태스크).

## 3. 영향 파일(안 1)

| 파일 | 변경 내용 |
|---|---|
| `src/app/providers/audio-context-provider.tsx` | selectedSpeaker 읽기를 `getValue(\`${hashEmail(email)}:selectedSpeaker\`, { forceRefresh: true })`로 |
| `src/app/providers/media-stream-provider.tsx` | `:selectedCamera` / `:selectedMic` 읽기(L134, L138)에 `{ forceRefresh: true }`를 붙인다 |
| (선택)`src/components/contents/interview-setup/speaker-check/speaker-check.tsx` | 복원용 `getValue(:selectedSpeaker)`(L87)에도 `forceRefresh`를 붙여 setup 화면 표시와 저장값의 일치를 보장(읽기만·낮은 리스크) |

- 모두 **타입·시그니처 불변**(`getValue`의 두 번째 인수를 넘길 뿐). `setValue` 쪽은 현행 유지(저장 시 `setQueryData` 즉시 갱신은 부작용 없음).

## 4. 테스트 계획(구현 시에는 frontend 스킬 testing.md에 따른다)

- **provider 단위(기존 테스트에 추가 기재)**:
  - `src/app/providers/audio-context-provider.test.tsx`(#4347에서 추가 완료): selectedSpeaker 읽기가 **`{ forceRefresh: true }`를 붙여 호출되는지** assert.
  - `src/app/providers/media-stream-provider.test.tsx`(기존): selectedCamera/selectedMic 읽기가 `{ forceRefresh: true }`를 붙여 호출되는지 assert.
- **MECE 관점**: (a) device 값 있음 → fresh 읽기로 getUserMedia/setSinkId에 전달 (b) 값 없음 → 기본값 지속 (c) 취득 실패 → 경고 후 계속(기존 동작 불변).
- **회귀**: `forceRefresh`를 붙여도 **값 자체의 해석·적용 로직은 불변**임을 확인(차이는 "캐시를 무시하고 최신 값을 읽는 것"뿐).

## 5. 실기기 확인 절차(수정의 타당성 검증·필수)

정적 분석만으로는 "과보정"의 실시간 트리거를 완전히 재구성할 수 없으므로, 수정 후 실기기에서 검증한다.

1. 면접 ① 실시 → 스피커 체크에서 Speaker A 선택 → 음량 체감.
2. 스피커 체크로 돌아가 Speaker B(음량이 확실히 다른 출력 대상)로 변경 → 저장.
3. 면접 ② 실시 → **들어간 순간부터 B의 음량으로 소리가 나는지**(A 그대로가 아니고 / B를 지나쳐 극소가 되지 않는지) 확인.
4. 2–3을 A↔B로 여러 번 반복 → **매번 "지금 고른 쪽"과 일치**하고 진동·과보정이 일어나지 않을 것.
5. 단말을 바꾸지 않고 같은 계정으로 연속 실시(키오스크 재사용 상정)해 이전 값이 남지 않는지 확인.
6. (대조) 수정 전 빌드에서 같은 절차를 수행해 진동·지연이 재현되는 것을 기록.

## 6. 브랜치 / 릴리스 방침

- 변경 대상인 `audio-context-provider.tsx`의 selectedSpeaker 읽기는 **#4347에서 온 것**으로, `release/20260617`에는 있지만 현재 `main`/`app1-frontend`에는 아직 반영되지 않았다.
- → 이번 수정은 **`release/20260617`을 시작점**으로 브랜치를 따는 것이 가장 빠르다(QA 중인 빌드에 그대로 실린다). `media-stream-provider.tsx` 쪽은 main에도 있으므로, main을 시작점으로 하면 audio-context 쪽이 적용되지 않는 점에 주의.
- 릴리스 반영(forward-merge / cherry-pick 선택)은 release-strategy 스킬에 따라 별도 확정.

## 7. 대상 외(명시)

- **원인 ①**(세션 내 펌핑 = 마이크 EC/AGC와 재생이 같은 AudioContext에 동거 → 통신 모드): 별도 축·별도 태스크(bug §6). 이번 수정에서는 다루지 않는다.
- **출력 음량 레벨 자체**(폭음/작은 소리의 절대값): #4292(정규화) / `TTS_MASTER_GAIN`의 영역. 이번 수정은 "고른 출력 대상이 확실히 적용되는" 것을 고치는 것으로, 레벨 정규화와는 독립적이다.
- **`getValue` 전역의 캐시 의미 변경**(안 2): 횡단 개선으로 별도 태스크 후보.

## TODO

- [x] 방침 리뷰(이 문서) → 합의
- [x] 구현(안 1·frontend 스킬 로드 → TDD로 테스트 선행)
- [x] 품질 게이트: format → type-check → lint → test
- [ ] 실기기 확인(§5) + 대조(수정 전 재현)
- [ ] PR(base = `release/20260617`) / 릴리스 반영 방침 확정

## 구현 결과(2026-06-14)

- 브랜치: `fix/audio-device-setting-stale-read`(`release/20260617` 시작점·격리 worktree에서 구현).
- **당초 설계는 파일 3개를 상정했으나, `/review`(완전성 체크)에서 "device 설정을 읽는 곳이 더 있어 일부만 fresh·나머지는 stale"이라는 불일치가 드러났다. 같은 종류의 읽기를 모두 `forceRefresh`로 통일**(아래).
- 변경 파일 10개(프로덕션 8 + 테스트 2) — 모두 `getValue(:selected{Camera,Mic,Speaker}, { forceRefresh: true })`:
  - provider(면접 시 적용): `audio-context-provider.tsx`(speaker→setSinkId) / `media-stream-provider.tsx`(camera·mic→getUserMedia).
  - 면접 화면의 디바이스 적용: `interview-video-box.tsx` / `interview-video-box-without-vad.tsx`(camera·mic·speaker).
  - 셋업 복원: `speaker-check.tsx` / `camera-check.tsx` / `mic-check.tsx`.
  - 디바이스 체크: `device-check-modal.tsx`(camera·mic·speaker).
  - 테스트: `audio-context-provider.test.tsx` / `media-stream-provider.test.tsx`에서 device 읽기가 `{ forceRefresh: true }`로 호출되는지 assert(TDD·수정 전 RED → 수정 후 GREEN).
- 의도적으로 대상 외: `selectedInterviewer`(select-interviewer / use-interview-session) = 디바이스/음량이 아니라 "어느 AI 면접관인가"이므로 이번 건의 스코프 밖.
- TDD: 테스트를 먼저 갱신 → 수정 전 6 failed(RED) → 구현 → GREEN.
- 품질 게이트(10개 파일 반영 후): format / type-check / lint(--max-warnings=0) / 전체 테스트(**1144 passed | 16 skipped**) 모두 green.
- 스코프 경계: "면접을 다시 할 때마다(= 재 mount)" 발생하는 지연·과보정은 이번 수정으로 해소. **면접 중 라이브 전환**(재 mount를 동반하지 않음)은 미대응 = Option 3의 follow-up 후보.
- 트레이드오프: `forceRefresh`는 매번 `/api/redis`를 읽으므로, 이 엔드포인트에 도달하지 못하면 캐시 값이 아니라 기본 디바이스로 fallback한다(같은 오리진·graceful하므로 허용).
- 미실시: 실기기 확인(§5)·PR 작성(사용자 지시 대기).
