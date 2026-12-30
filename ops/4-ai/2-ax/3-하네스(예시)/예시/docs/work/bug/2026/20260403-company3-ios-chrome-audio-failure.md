# Company3 면접 iOS Chrome 음성 불능으로 인한 면접 불가

- **날짜**: 2026-04-01 (조사: 2026-04-03)
- **기업**: company3
- **사용자 ID**: f44082db-1c33-4ceb-a0e5-6a54f0ca9f3e
- **디바이스**: iPhone / iOS 26.3.1 / Chrome (CriOS) 146→147 / 화면 402x874
- **환경**: app2-entry-interview-prod

## 개요

사용자가 company3 커스텀 면접에 응시하려 했으나 카메라/마이크 권한 문제가 반복해서 발생했다. 결국 면접 화면에 도달했지만 음성이 전혀 출력·입력되지 않아 면접을 진행할 수 없게 됐다. 면접 세션을 2회 시도했으나 둘 다 greeting(인사) 단계에서 중단됐다.

## 전체 타임라인

### 1차 시도 (04:56 JST) - Chrome 146

| 시각 (UTC) | 이벤트 | 종류 |
|------------|---------|------|
| 04:56:46 | config-check → browser-check → camera-check | page-transition |
| 04:56:48 | **ERROR camera-check**: `The request is not allowed by the user agent or the platform in the current context, possibly because the user denied permission.` | error |
| 04:56:54 | camera-check ↔ enter-name-with-birthday를 오감(재시도) | page-transition |
| 04:56:58 | **ERROR camera-check** 다시 같은 에러 | error |
| - | **포기** | - |

### 2차 시도 (08:28) - Chrome 146

| 시각 (UTC) | 이벤트 | 종류 |
|------------|---------|------|
| 08:28:29 | `/` → sign-in → enter-name-with-birthday | page-transition |
| 08:28:45 | config-check → browser-check → camera-check | page-transition |
| 08:28:47 | **ERROR camera-check** 같은 에러 | error |
| 08:28:49 | camera-check → **mic-check로 이동** (카메라 에러에도 진행 가능했음) | page-transition |
| 08:28:54 | **ERROR mic-check** 같은 에러 | error |
| 08:29:03 | mic-check → camera-check로 복귀 | page-transition |
| 08:29:06 | **ERROR camera-check** 재발 | error |
| - | **포기** | - |

### 3차 시도 (08:33) - Chrome 147 (브라우저 업데이트)

| 시각 (UTC) | 이벤트 | 종류 |
|------------|---------|------|
| 08:33:24 | camera-check(신규 세션 시작) | page-transition |
| 08:33:27 | **ERROR camera-check** Chrome 147에서도 여전히 에러 | error |
| 08:34:02 | camera-check 재시도(35초 후, 권한을 허용했을 가능성) | page-transition |
| 08:34:18 | camera-check → mic-check **통과** | page-transition |
| 08:34:23 | mic-check → speaker-check **통과** | page-transition |
| 08:34:41 | select-interviewer | page-transition |

### 세션 1: `85307f51` (08:34:53 - 08:35:48)

| 시각 (UTC) | 이벤트 | 소스 |
|------------|---------|--------|
| 08:34:48 | /interview/mobile/custom/company3(베이스 페이지) | FE |
| 08:34:50 | check-job-state(job 제한 체크) | FE |
| 08:34:53 | check-job-state → 85307f51 면접 화면 이동 | FE |
| 08:34:53 | 에셋 로딩: JS chunks, VRM(female-n1.vrm 14MB), 배경 이미지 | FE |
| 08:34:53 | Redis session:user / interviewHistory 저장, 사용자 정보 취득 | FE |
| 08:34:57 | `POST /api/interview_response/` request_index=0, greeting_part_time/start (0.16초, 200 OK) | BE |
| 08:34:57 | GCS에 세션 데이터 저장 | BE |
| 08:35:15-56 | video-chunk 업로드 x4 (각 1.1MB) | FE |
| **08:35:48** | **면접 화면 → check-job-state로 복귀** | FE |
| 08:35:52 | STT WebSocket 연결 끊김 | BE |

**세션 1의 상태**:
- greeting (request_index=0)만 처리. request_index=1 이후의 요청 없음
- 면접 화면에 약 55초 머물렀으나 진행되지 않음
- **chunk 동영상**: 4개 파일 x 1.1MB = 약 40초 분량. **영상 있음, 음성 없음(VH 음성도 사용자 음성도 없음)**

### 세션 2: `95a77add` (08:36:01 - 08:36:18)

| 시각 (UTC) | 이벤트 | 소스 |
|------------|---------|--------|
| 08:35:48 | check-job-state에서 interview-sessions 취득 | FE |
| 08:36:01 | 면접 횟수 증가 → 95a77add 면접 화면 이동 | FE |
| 08:36:03 | STT WebSocket 연결 시작 (WEBM_OPUS, 48000Hz) | BE |
| 08:36:07 | `POST /api/interview_response/` request_index=0, greeting_part_time/start (0.16초, 200 OK) | BE |
| **08:36:18** | **exit-confirm-click (경과 시간: 0:11)** | FE |
| 08:36:18 | interview-session PATCH, submission-state POST | FE |
| 08:36:18 | interview_summary 생성 (sections: [] 비어 있음) | BE |
| 08:36:18 | feedback_report 생성 (전체 analyzer 0개 태스크) | BE |
| 08:36:18 | interview-results 화면 이동 | FE |

**세션 2의 상태**:
- greeting (request_index=0)만 처리. 11초 만에 사용자가 종료
- **chunk 동영상**: 2개 파일 x **5B** = MediaRecorder가 사실상 동작하지 않음

## 근본 원인 분석

### 직접 원인: 음성 입출력의 완전한 불능

- VH(버추얼 휴먼)의 인사 음성이 재생되지 않았다
- 사용자의 음성도 녹음되지 않았다
- 세션 1: 카메라 영상은 정상이지만 음성 트랙이 완전히 무음
- 세션 2: MediaRecorder 자체가 기능 불능(5B만 기록)

### 배경 원인: iOS Chrome의 미디어 권한 문제

1. `getUserMedia()` 에러가 **6회** 발생(Chrome 146에서 5회, Chrome 147에서 1회)
2. 에러 메시지: `The request is not allowed by the user agent or the platform in the current context, possibly because the user denied permission.`
3. 사용자는 Chrome을 146→147로 업데이트해 다시 시도할 만큼 곤란을 겪었다
4. Chrome 147에서도 첫 시도는 에러가 났지만 35초 후 재시도에서 통과

### 추정 메커니즘

- iOS 권한 대화상자에서 「카메라만 허용·마이크 거부」했거나, 권한이 불안정한 상태로 부여됐을 가능성
- 카메라 체크 화면은 영상 표시만 확인하고 **음성 트랙 상태는 검증하지 않는다**
- 체크를 「통과」했지만 실제로는 audio 트랙이 정상적으로 취득되지 않았다
- 면접 화면에 도달한 뒤 음성 재생(Web Audio API)도 음성 입력(MediaRecorder/STT)도 동작하지 않았다

## 세션 간 화면 전환의 불일치

### 브라우저 히스토리 문제

세션 1 → 세션 2 전환이 부자연스럽다:

- 면접 화면의 뒤로 가기 제어(popstate 핸들러)가 정상 동작했다면 뒤로 가기 → 확인 모달 → **select-interviewer**로 이동해야 한다
- 그러나 실제로는 **check-job-state**로 이동했다
- 이는 면접 화면의 React 컴포넌트가 에러로 깨져 popstate 리스너가 해제된 상태에서 뒤로 가기가 발생했을 가능성을 시사한다

### 브라우저 히스토리 스택

```
① select-interviewer                    ← router.push()로 추가
② /interview/mobile/custom/company3      ← redirect()로 check-job-state에 치환
   → check-job-state                    ← ②를 대체
③ 85307f51 (면접 화면)                    ← router.push()로 추가
④ 85307f51 (더미 엔트리)              ← window.history.pushState()로 추가
```

정상: 뒤로 가기 → popstate → 확인 모달 → select-interviewer
실제: 뒤로 가기 → (popstate 핸들러 없음) → **check-job-state** (히스토리 엔트리 ②)

## Backend 쪽 상태

- **모든 요청 정상 응답**(에러 로그 없음)
- interview_response: 0.16초에 200 OK(두 세션 모두)
- interview_summary: sections=[]로 정상 생성(빈 면접 데이터)
- feedback_report: 전체 analyzer 0개 태스크로 정상 생성
- LLM 모델: gpt-4o-mini-2024-07-18 (version=company3)

## GCS 저장 데이터

### chunk-movie/chunk-user-movie/

| 세션 | 파일 | 크기 | 생성 일시 | 내용 |
|-----------|---------|-------|---------|------|
| 85307f51 | chunk-001.webm | 1.1 MB | 17:35:15 | 영상 있음, 음성 없음 |
| 85307f51 | chunk-002.webm | 1.1 MB | 17:35:24 | 영상 있음, 음성 없음 |
| 85307f51 | chunk-003.webm | 1.1 MB | 17:35:56 | 영상 있음, 음성 없음 |
| 85307f51 | chunk-004.webm | 1.1 MB | 17:35:56 | 영상 있음, 음성 없음 |
| 95a77add | chunk-001.webm | **5 B** | 17:36:16 | 사실상 빈 파일 |
| 95a77add | chunk-002.webm | **5 B** | 17:36:18 | 사실상 빈 파일 |

## 문제점과 개선 제안

### 1. 카메라 체크 화면에서 에러가 나도 다음으로 진행할 수 있다
- camera-check에서 에러가 난 뒤에도 mic-check로 이동할 수 있었다(08:28:49)
- 체크 화면의 가드 처리를 확인해 권한 에러 시에는 다음 단계로 진행하지 못하게 한다

### 2. 음성 트랙 검증이 없다
- 카메라 체크는 영상만 확인하고 있을 가능성
- `getUserMedia()`로 취득한 MediaStream의 audio 트랙이 유효한지도 검증해야 한다
- `track.enabled` / `track.muted` / `track.readyState` 확인

### 3. 면접 화면의 음성 재생·녹음 상태 모니터링
- VH 음성의 재생 성공 여부와 MediaRecorder 상태를 프론트엔드의 action-log에 기록하는 장치가 없다
- 음성 재생 실패나 MediaRecorder 이상 시 사용자에게 알리는 장치가 필요하다

### 4. 면접 화면의 에러 바운더리
- 면접 화면의 React 컴포넌트가 깨지면 popstate 핸들러가 해제되어 뒤로 가기 제어가 무효가 된다
- Error Boundary로 적절한 폴백 UI를 표시해 사용자를 안전하게 리다이렉트해야 한다

## 관련 로그 파일

- Backend: `downloaded-logs-20260403-101044.csv`
- Frontend: `downloaded-logs-20260403-100954.csv`
- 카메라 체크 에러: `downloaded-logs-20260403-102938.csv`
