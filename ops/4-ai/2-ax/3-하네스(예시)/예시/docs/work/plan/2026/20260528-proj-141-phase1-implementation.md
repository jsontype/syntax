# PROJ-141: MediaStreamProvider에 사용자 선택 디바이스 대응 구현 (Phase 1)

**작성일**: 2026-05-27 ~ 2026-05-28
**상위 티켓**: [PROJ-140](https://company1.backlog.com/view/PROJ-140) 면접 화면에서 사용자가 선택한 디바이스(카메라/마이크/스피커)가 반영되지 않는 문제 수정
**브랜치**: `fix/proj-141-media-stream-provider` (base: `release/20260608`)
**PR**: [#4117](https://github.com/company1/app1-frontend/pull/4117) (Draft)
**시작점**: Slack <https://company1.slack.com/archives/C0000000003/p0000000000000000>

---

## 1. 배경

interview-setup(camera-check / mic-check / speaker-check)에서 선택한 디바이스가 면접 화면에 반영되지 않고 시스템 기본값이 쓰이는 문제. 자세한 내용은 PR #3135 (`docs/work/bug/2025/20250220-device-selection-not-applied.md`) 참조.

### 수정 접근법 정리(A안 / B안 / A+B안)

PR #3135의 조사 문서에서 제시된 3개 안. 본 Phase 1 이후는 **A+B안**(A와 B 둘의 조합)으로 진행한다.

| 안 | 대상 | 개요 | 장점 | 단점 |
|---|---|---|---|---|
| **A안** | `MediaStreamProvider` | 초기화 시 Redis의 디바이스 설정을 읽어 `getUserMedia`에 `deviceId`를 전달한다. `replaceStream()`으로 면접 중 교체도 가능하게 한다. | 한 곳의 수정으로 전체에 반영 | 영향 범위가 넓고, Provider 계층의 전제가 늘어남 |
| **B안** | `VideoBox` | sharedStream의 deviceId와 props를 비교해, 불일치하면 자체적으로 getUserMedia 한다／Provider의 `replaceStream()`을 호출한다. | 영향 범위가 한정적 | 복수 스트림 관리가 필요, STT 단독으로는 고쳐지지 않음 |
| **A+B안** | 둘 다 | A로 Provider를 근본 수정하면서 B를 방어책(세이프티 넷)으로 병용. STT도 Provider를 경유하므로 자동으로 수정된다. | 가장 견고 | 변경점이 넓음 |

### 경위(중요)

- Issue company1/app1#64에서 과거에 제기
- PR #1431 (2025-09-28 MERGED): **A안**(MediaStreamProvider 수정)을 구현했으나, 그 후 revert / 재복원을 반복
- 2025-10-16 커밋 `a991fd9a4`「불필요한 파일을 일괄 삭제하는 리팩터링」으로 MediaStreamProvider가 일단 삭제됨
- 다시 추가된 현행판이 **deviceId를 전혀 참조하지 않는 초기판으로 돌아가 있음**

→ 과거 PR (#1431 / #1613)은 그대로 다시 적용할 수 없다. **현재 코드에 맞춰 A+B안을 새로 구현한다. 본 Phase 1은 그중 A안 부분에 해당한다**.

---

## 2. Phase 구성(PROJ-140 하위)

A+B안을 다음 Phase로 분할해 진행한다(Phase 1~2가 A안, Phase 3이 B안, Phase 4는 A안의 응용, Phase 5는 검증).

| Phase | Backlog | 안 | 내용 | PR |
|---|---|---|---|---|
| 1 | PROJ-141 | **A안** | MediaStreamProvider에 Redis 읽기 + `replaceStream()` 추가 | #4117 (이번 대응) |
| 2 | PROJ-142 | A안 | `useMediaStream` 훅에 `{ full: true }` 오버로드 추가(`replaceStream`을 꺼낼 수 있도록) | - |
| 3 | PROJ-143 | **B안** | VideoBox / VideoBoxWithoutVAD의 디바이스 ID 가드 | - |
| 4 | PROJ-144 | A안 응용 | DeviceCheckModal에서 `replaceStream` 호출(면접 중 전환) | - |
| 5 | PROJ-145 | 검증 | 통합 검증(복수 디바이스 환경 + 모바일 + 회귀) | - |

---

## 3. Phase 1의 구현 내용

### 3.1 `src/app/providers/media-stream-provider.tsx`

- Context 타입 확장: `currentVideoDeviceId`, `currentAudioDeviceId`, `replaceStream`을 추가
- `useSession()` + `useRedis()`를 사용해, 인증된 상태면 `${hashedEmail}:selectedCamera` / `selectedMic`를 읽어 온다
- `getUserMedia({ deviceId: { exact: ... } })`로 지정 디바이스 우선
- exact 실패 시에는 기본 constraints (`{ video: true, audio: true }`)로 fallback
- `replaceStream(videoDeviceId, audioDeviceId)`를 공개(Phase 4에서 DeviceCheckModal이 이용할 예정)
- `isCancelled` 플래그로 StrictMode 이중 실행·unmount race를 억제
- `status === 'loading'`인 동안은 초기화를 보류

### 3.2 유닛 테스트: `media-stream-provider.test.tsx`(신규 7개 케이스)

MECE 분해로:

- **정상계**: Redis 읽기 + 스트림 생성(3개 케이스) / fallback(1개 케이스) / replaceStream(1개 케이스)
- **이상계**: session loading 중의 보류 / 전부 실패 시의 에러 UI(2개 케이스)

happy-dom + MediaStream 스텁으로 실제 환경 의존 없이 실행 가능.

### 3.3 기존 테스트의 추종 수정

Context 타입 확장에 따라, 다음 7개 파일의 `mediaStreamValue` 리터럴에 `currentVideoDeviceId`, `currentAudioDeviceId`, `replaceStream`을 추가.

- `interview-screen-mobile/hooks/use-speech-to-text.{hook,}.test.ts`
- `interview-screen/v1/stt/hooks/use-speech-to-text.hook.test.ts`
- `interview-screen/v2/{ap,mobile-ap,mobile,stt}/hooks/use-speech-to-text.hook.test.ts`

### 3.4 품질 게이트 결과

- `npm run format` ✅
- `npm run type-check` ✅(MediaStreamProvider 관련 에러 0건)
- `npm run lint` ✅
- `npm run test` 관련 16개 파일 109개 테스트 ✅

---

## 4. E2E 검증 구축

유닛 테스트에 더해, Playwright로 「실제 플로우 전체에서 사용자가 선택한 deviceId가 `getUserMedia`에 전달되는지」를 검증하는 장치를 정비했다.

### 4.1 추가한 E2E 자산

| 파일 | 내용 |
|---|---|
| `src/e2e/helpers/media-instrumentation.ts` (신규) | `enumerateDevices`를 복수의 fake 디바이스로 교체 + `getUserMedia`를 spy하는 헬퍼 |
| `src/e2e/pages/interview-setup/mic-check.page.ts` (확장) | `selectMic(currentLabel, targetLabel)` 메서드를 추가 |
| `src/e2e/pages/interview-setup/camera-check.page.ts` (확장) | `selectCamera(currentLabel, targetLabel)` 메서드를 추가 |
| `src/e2e/specs/flows/default/device-selection.spec.ts` (신규) | 디바이스 선택 → 면접 화면의 `getUserMedia` constraints 검증 spec |

### 4.2 spec 설계

- `addInitScript`로 `navigator.mediaDevices.{enumerateDevices, getUserMedia}`를 래핑
- `enumerateDevices`는 spec에서 정의한 fake 디바이스 2개(Default / Secondary)를 반환
- `getUserMedia`는 호출의 constraints를 `window.__capturedGetUserMediaCalls`에 기록(실체는 Chromium fake stream으로 fallback)
- 면접 화면 이동 직전에 이력을 클리어 → 이동 후의 Provider 호출만 관측
- 「`exact: 'fake-camera-secondary'` 및 `exact: 'fake-mic-secondary'`가 실려 있음」을 assert

---

## 5. E2E 구축 과정의 시행착오(기록)

E2E 환경 셋업에서 여러 문제를 만났으므로, 재발 방지용으로 기록한다.

### 5.1 인증 세션의 불안정성

state.json에 NextAuth 세션 cookie (`__Secure-next-auth.session-token`)를 붙여 넣어 인증을 주입하는 방식. 여러 번의 시도에서 결과가 달랐다:

| 시도 | 결과 | 원인 추정 |
|---|---|---|
| 1회차 | 로그인 화면으로 튕김 | cookie를 인식하지 못함 |
| 2회차 | 위와 동일 | cookie 취득 시의 job_code가 불일치였을 가능성 |
| 3회차 | camera-check 도달(인증 OK) | 올바른 URL `?company_code=company1&job_code=company1-v1`로 다시 로그인한 뒤의 cookie |
| 4회차 | 404 | 불명(session 또는 middleware의 상태에 기인) |
| 5회차(다음 날 아침) | 완주 | dev DB 복구 + cookie 재취득 |

**교훈**:

- `validateSessionAndCookie`는 **session token과 Cookie의 job_code를 엄밀히 대조한다**. state.json 취득 시의 로그인 URL에 반드시 `?company_code=company1&job_code=company1-v1`을 붙일 것
- dev DB는 20:00 ~ 다음 날 아침까지 정지한다. 야간 검증은 불가
- cookie가 만료된 경우에는 재시도하기 전에 다시 취득

### 5.2 Dropdown 셀렉터의 시행착오

`@company1-inc/component-ui`의 Dropdown은 trigger label이 동적으로 바뀌므로, 셀렉터 설계에 시행착오가 있었다.

| 시도한 셀렉터 | 결과 | 원인 |
|---|---|---|
| `getByRole('button', { name: /^カメラを選択$/ })` | 실패 | camera-check는 시작 시 `enumerateDevices()`의 첫 번째 디바이스를 자동 선택한다. placeholder 「카메라 선택」은 표시되지 않고 Dropdown trigger는 「Default Camera」가 되어 있음 |
| `getByRole('button').filter({ hasNotText: /고정 라벨/ }).first()` | 실패 | `.first()`가 헤더의 「？」 아이콘에 걸려 FAQ 페이지로 이동해 버렸음 |
| `getByRole('button', { name: 'Default Camera', exact: true })` | 실패 | Dropdown 내부에 chevron SVG가 포함되어 accessible name이 「Default Camera」만과 엄밀히 일치하지 않음 |
| `getByRole('button', { name: 'Default Camera' })`(부분 일치)| **성공** | 부분 일치라면 chevron SVG의 영향을 받지 않음 |

**최종형(page object)**:

```ts
async selectCamera(currentLabel: string, targetLabel: string): Promise<void> {
  await this.page.getByRole('button', { name: currentLabel }).click();
  await this.page.locator('ul li button', { hasText: targetLabel }).click();
}
```

호출하는 쪽에서 `currentLabel`을 지정하는 설계로 하면, 자동 선택 여부나 초기 상태에 의존하지 않고 Dropdown을 확실히 열 수 있다.

### 5.3 Dropdown의 DOM 구조(레퍼런스)

Playwright 셀렉터 설계를 위해 `node_modules/@company1-inc/component-ui/dist/index.js`를 확인한 결과:

- Dropdown trigger: `<button type="button" class="...">{icon}{label}{arrow}</button>`
- Dropdown.Menu: `isVisible && <ul class="z-dropdown w-max overflow-y-auto rounded ...">`(`isVisible`로 표시 제어)
- Dropdown.Item: `<li class="..."><button class="..." onClick={...}>{children}</button></li>`

---

## 6. 검증 결과

### 6.1 Phase 1 머지 전(negative test)

5번째 시도에서 spec이 완주해 assertion 단계에 도달. **Phase 1 머지 전의 development 환경**에서 다음을 관측했다:

```json
[
  { "audio": true, "video": true, "timestamp": ... },
  { "video": { "facingMode": "user", "width": 640, "height": 480 }, "timestamp": ... }
]
```

→ **어느 `getUserMedia` 호출에도 `deviceId: { exact: ... }`가 포함되어 있지 않다**.

이는 PROJ-140의 근본 문제 자체를 E2E로 재현할 수 있었음을 의미한다. E2E는 「현재의 문제를 가시화하는 negative test」로 기능하고 있다.

### 6.2 Phase 1 머지 후(green 확인 ✅)

PR #4117을 release/20260608에 머지 → development 환경에 배포가 반영된 후, **같은 spec을 다시 실행해 green을 확인**했다.

```
✓  1 [chromium] › flows/default/device-selection.spec.ts:65:7
   Phase 1: setup에서 두 번째 카메라·마이크를 선택 → 면접 화면의 getUserMedia에 exact가 전달됨 (13.2s)
1 passed (17.7s)
```

negative(아침 검증 시 exact 지정이 없음을 관측) → green(배포 후 exact 지정이 실리는 것을 관측)의 전환을 확보했으므로, **Phase 1의 효과가 E2E로 실증**되었다.

### 6.3 주의점(Phase 1 단독으로는 완전한 green이 되지 않을 가능성)

VideoBox의 `sharedStream` 우선 로직(Phase 3에서 대응)이 남아 있으므로, 설정 화면의 VideoBox가 개별로 getUserMedia를 호출할 가능성이 있다. 이번 spec의 검증 단계는 「면접 화면 이동 직전에 클리어 → 이동 후의 호출만 관측」하므로 Provider에서 온 `exact` 지정이 실린 호출을 잡을 수 있었다. `facingMode: 'user'` 계열의 VideoBox 유래 호출은 Phase 3 완료 후에 「VideoBox 경유에서도 같은 deviceId가 실리는」지 추가 검증을 넣을 예정.

---

## 7. Phase 1 머지 후의 확인 절차

1. PR #4117을 리뷰 → 머지
2. development 환경으로의 자동 배포를 기다린다(통상 main 경유)
3. 로컬에서 다시 E2E 실행:
   ```bash
   npm run e2e:headed -- src/e2e/specs/flows/default/device-selection.spec.ts
   ```
4. spec이 green이 되는지 확인
5. 만약 spec이 여전히 fail하는 경우:
   - 스크린샷·trace를 확인
   - `facingMode: 'user'`의 getUserMedia 호출원을 grep (`facingMode.*user`)
   - VideoBox 경유의 호출이면 Phase 3에서 대응할 논점으로 정리

---

## 8. 다음 액션

- [x] Phase 1 유닛 테스트 추가
- [x] Phase 1 구현
- [x] Phase 1 품질 게이트
- [x] Phase 1 드래프트 PR 작성 (#4117)
- [x] E2E spec / helpers / page object 확장
- [x] E2E 시험 실행 → Phase 1 수정 전의 동작을 포착(negative test로 기능 확인)
- [x] 검증 기록의 문서화(본 파일)
- [x] E2E 차분을 PR #4117에 추가 커밋
- [x] Backlog PROJ-141에 진척 추가 기재
- [x] PR #4117을 리뷰 → 머지
- [x] development 배포 후 E2E 재실행으로 **green 전환을 확인**
- [x] Backlog PROJ-141을 「완료」 상태로 갱신
- [ ] Phase 2 (PROJ-142) 착수

---

## 9. 참고 링크

- Slack: <https://company1.slack.com/archives/C0000000003/p0000000000000000>
- PR #3135(조사 문서): <https://github.com/company1/app1-frontend/pull/3135>
- PR #4117(본 Phase 1 PR): <https://github.com/company1/app1-frontend/pull/4117>
- 과거 PR #1431(동일한 수정, revert 완료): <https://github.com/company1/app1-frontend/pull/1431>
- 과거 PR #1612 / #1613(과거 조사·대응, 미머지): <https://github.com/company1/app1-frontend/pull/1612>, <https://github.com/company1/app1-frontend/pull/1613>
- 원 Issue company1/app1#64: <https://github.com/company1/app1/issues/64>
- Backlog 상위 PROJ-140: <https://company1.backlog.com/view/PROJ-140>
- Backlog 하위 PROJ-141 ~ 145: 위와 동일 141-145
