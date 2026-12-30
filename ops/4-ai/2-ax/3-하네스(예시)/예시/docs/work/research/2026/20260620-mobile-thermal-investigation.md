# 모바일 단말 발열(서멀) 조사 작업 기록

작성일: 2026-06-20
최종 갱신: 2026-06-20
상태: 조사 완료(대책은 미착수)

## 개요

- **배경/목적**: iPad·iPhone이 v2 모바일 AP 면접(`/v2/interview/mobile/ap/custom/[company]/[sessionId]`) 중에 발열한다. 웹 쪽에서 계측해 원인을 구분할 수 있는가.
- **결론(먼저 제시)**:
  - 녹화 인코딩은 두 단말 모두 **HW(H.264/mp4)**라서 제외. 카메라도 480×640@24로 가벼워서 제외.
  - **iPad(약한 단말)는 발열로 throttle → fps 57→34의 실제 피해. `cpuBench`/`fps`로 감지 가능.**
  - **iPhone(고성능)은 뜨거워도 throttle 없이 fps 60 유지 → 웹 계측으로는 감지 불가("전력 발열").**
  - 제어 가능한 최대 CPU 소비원은 **TTS(VH 발화)**. throttle 시 187ms급 스파이크.

## 조사용 PR

| PR        | 내용                                                                        | head → base                                                         | 상태     |
| --------- | --------------------------------------------------------------------------- | ------------------------------------------------------------------- | -------- |
| **#4507** | device-performance 로거 본체(rAF fps / frame 통계 / 단말 스냅샷) | `feature/device-performance-logging` → `release/20260727`           | 머지 완료 |
| **#4511** | 추가 메트릭(`cpuBenchMs` / 녹화 코덱 판정 / 실제 해상도·fps)         | `feature/device-performance-metrics-r20260727` → `release/20260727` | Draft    |

**구현 파일**(#4507 + #4511):

| 파일                                                                                      | 역할                                                       |
| --------------------------------------------------------------------------------------------- | ---------------------------------------------------------- |
| `src/hooks/use-device-performance-logger.hook.ts`                                             | 계측 훅 본체                                             |
| `src/components/contents/interview-screen/v2/mobile-ap/interview-screen-mobile-ap-client.tsx` | 훅 호출(`getContext`로 녹화/state/실제 해상도를 부여) |
| `src/hooks/use-device-performance-logger.hook.test.ts`                                        | 테스트                                                     |

> 계측은 **조사용**. 원인을 특정한 뒤에는 제거할 예정.

## 계측 메트릭

`/api/action-logs`(`actionType="device-performance"`) → stdout → Cloud Logging. 전송은 기존 logger와 같은 `sendBeacon`→`fetch`. 10초마다 + mount/visibilitychange/unmount.

| 필드                                                      | 의미                                               | 비고                                      |
| --------------------------------------------------------------- | -------------------------------------------------- | ----------------------------------------- |
| `effectiveFps` / `avgFrameMs` / `maxFrameMs` / `longFrameCount` | rAF 간격 = 렌더링/메인 스레드의 부드러움             | jank = 50ms 초과 프레임 수                    |
| `cpuBenchMs`                                                    | 고정 계산(`Math.sqrt`×200만)의 소요 ms = CPU의 실제 속도 | **상승 = CPU 혼잡 or throttle**             |
| `device.recorderMimeType` / `device.encodePath`                 | 녹화 코덱 = HW/SW 판정                          | `software-likely`(VP8) = CPU 인코딩 = 뜨겁다 |
| `videoWidth/Height/FrameRate`                                   | 실제 카메라 설정(`track.getSettings()`)              | 제약이 적용되는지 보는 실측값                  |
| `recording` / `state`                                           | 녹화 중 여부·대화 state                                | 상관 분석용                                |
| `device.{clientDevice,os,cpuCores,gpuInfo,screen}`              | 단말 스냅샷(mount 시)                    | iPad/iPhone 판정 포함                       |
| `jsHeapUsedMb`                                                  | JS 힙                                           | **iOS는 항상 null**                        |

## iOS Safari에서 얻을 수 있는 것 / 없는 것

| 지표                                             | iOS | 비고                        |
| ------------------------------------------------ | --- | --------------------------- |
| rAF fps / frame timing                           | ✅  |                             |
| `cpuBench`(고정 루프 계측)                     | ✅  | CPU의 실제 속도 = throttle의 대리 지표 |
| `track.getSettings()` / `MediaRecorder.mimeType` | ✅  |                             |
| 단말 온도                                         | ❌  | 웹 표준 API 없음              |
| Battery Status API                               | ❌  | iOS 미지원                   |
| Compute Pressure API(CPU 압력)                  | ❌  | Chromium 전용                |
| Network Information API(회선/무선)             | ❌  | iOS 미지원                   |
| Long Tasks API                                   | ❌  | Safari 미지원                |
| `performance.memory`                             | ❌  | null                        |

## 주요 발견

| 요소 / 가설                        | 판정                   | 근거                                                 |
| ---------------------------------- | ---------------------- | ---------------------------------------------------- |
| 동영상 소프트웨어 인코딩(VP8)이 열원    | ❌ 제외                | 두 단말 모두 `recorderMimeType=video/mp4`(H.264 HW)  |
| 카메라 과잉 취득이 열원               | ❌ 제외                | 480×640@24(제약 적용 완료)                           |
| 무선(업로드/STT)의 발열 기여 | ❓ **미계측/불명**     | iOS에 계측 API 없음·`cpuBench`는 CPU 밖의 열을 볼 수 없음    |
| CPU throttle(단발·식은 상태 7~9분) | ❌ 발생하지 않음            | 비VL `cpuBench` 평탄·fps 유지(iPhone60/iPad57) |
| CPU throttle(연속/장시간·뜨거운 상태)  | ✅ **iPad에서 발생**      | fps 57→34, jank 0.6→8%, 비VL `cpuBench` +56%         |
| iPhone의 발열                       | throttle하지 않음          | 뜨거워도 fps60·`cpuBench` 평상 = **감지 불가**         |
| 제어 가능한 최대 CPU 소비원            | **TTS(VH_SPEAKING)** | 비VL 대비 스파이크. throttle 시 187ms                   |

## 실측 데이터(felt-heat 확증, 2026-06-20)

| 단말   | 상황                 |   길이 |      fps | 비VL cpuBench | 결론                             |
| ------ | -------------------- | -----: | -------: | ------------: | -------------------------------- |
| iPad   | 식은 상태                   |  7.4분 |     56.7 |        24.0ms | throttle 없음                     |
| iPad   | 뜨거움(연속 후·체감상 뜨거움) | 6.25분 | **34.0** |        37.4ms | **심한 throttle**(`5ec6814e`)   |
| iPhone | 식은 상태                   |  9.1분 |     59.9 |        11.5ms | throttle 없음                     |
| iPhone | 뜨거움(체감상 뜨거움)         |  6.6분 |     59.9 |        10.3ms | **뜨거운데 무반응**(`508ec689`) |

**iPad는 열이 쌓이면서 단계적으로 성능 저하**(연속 실행):

| 시각  | 상황 |      fps | 비VL cpuBench |
| ----- | ---- | -------: | ------------: |
| 13:15 | 식음   |     56.8 |        23.8ms |
| 13:44 | —    |     56.7 |        24.0ms |
| 13:57 | 미지근   |     48.1 |        38.2ms |
| 14:27 | 뜨거움   | **34.0** |        37.4ms |

## 결론: iPad vs iPhone

|              | iPad(약한 단말)                  | iPhone(고성능)           |
| ------------ | --------------------------------- | -------------------------- |
| 체감 열     | 뜨겁다                              | 뜨겁다                       |
| 실제 동작       | **throttle(fps34·끊김 8%)** | throttle 없음(fps60)      |
| 웹에서 감지    | ✅ 가능                         | ❌ 불가능                |
| 사용자 영향 | **면접이 끊기는 실제 피해**            | 체감 열뿐(동작은 쾌적) |

## TTS vs IDLE(뜨거운 iPad `5ec6814e`·state별 cpuBench)

| state                  | cpuBench 평균 | 비고                                                    |
| ---------------------- | -----------: | ------------------------------------------------------- |
| **VH_SPEAKING(TTS)** |   **49.1ms** | 최악. 74~**187ms**의 거대 스파이크 집중(fps→3이 되는 순간도) |
| VH_PROCESSING          |       44.7ms | 103ms 스파이크 있음                                       |
| IDLE                   |       33.8ms | throttle에 의한 바닥 상승. 거의 일정하고 스파이크 없음                |

→ **TTS(VH 발화)가 가장 문제**. throttle된 CPU에 TTS 부하가 얹혀 거대 스파이크 = 끊김의 주범. IDLE의 상승은 throttle에 의한 "바닥 상승"이며 일정하다.

## 재현 방법

1. 대상 브랜치(`release/20260727` = #4507+#4511 반영 완료)를 **development(app2-development)**에 배포.
2. 대상 단말(iPad / iPhone)에서 mobile-AP 커스텀 면접을 실행: `/v2/interview/mobile/ap/custom/[company]/[sessionId]`.
3. **throttle 재현**은 "연속 실행 or 장시간(단말을 데운다)". 식은 상태의 단발 실행에서는 나타나지 않는다. 체감상 뜨거워진 시각도 메모해 두면 대조할 수 있다.
4. 로그 취득(gcloud 인증 필요: `gcloud auth login`):
   ```bash
   .claude/skills/log-collection/scripts/fetch_logs.sh web app2-dev \
     "<START+09:00>" "<END+09:00>" 'jsonPayload.action_type="device-performance"'
   ```
5. Cloud Logging 직접 필터:
   ```
   jsonPayload.component="action-log" AND jsonPayload.action_type="device-performance"
   ```
6. **분석의 요점**:
   - `metadata.sessionId`로 세션 분할(면접 1건 = sessionId 1개).
   - **비VL(state≠VH_SPEAKING)의 `cpuBench`가 시간에 따라 상승 = throttle**(가장 중요·state 차이를 제거한 판정).
   - `fps` 저하·`longFrameCount`(jank) 상승 = throttle.
   - `device.encodePath` / `recorderMimeType`으로 HW/SW 인코딩 확인.
   - state별 `cpuBench`로 TTS 부하를 본다.

## 향후(대책 후보)

- **TTS(VH_SPEAKING)의 CPU 절감**(최우선·효과를 `cpuBench`의 VH_SPEAKING 값으로 측정 가능). 실시간 resample 회피 / 처리를 Worker로 옮기기 등(`src/hooks/audio-hooks/use-voice-synthesis.hook.ts`).
- iPad의 throttle 여유 확보 = 총부하 절감(카메라/인코딩/무선 업로드 빈도 재검토).
- 무선의 기여는 수동 계측 불가. 확인하려면 **A/B(업로드 간격·STT 빈도 변경) + felt-heat**뿐.
- iPhone의 발열은 "실제 피해 없음·감지 불가". 대책은 총부하 절감뿐(효과는 felt-heat에 의존).

## 계측의 한계(중요)

`fps`/`cpuBench`는 **throttle하는 단말(iPad)의 발열은 감지할 수 있지만**, **throttle하지 않는 단말(iPhone)의 발열은 원리적으로 감지할 수 없다**(온도·전력을 읽는 API가 iOS에 없기 때문).
