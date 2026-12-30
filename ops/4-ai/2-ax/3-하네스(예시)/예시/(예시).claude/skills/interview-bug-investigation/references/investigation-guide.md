# 면접 버그 조사 가이드

## 조사 플로우

```
1. 원인 구분(Backend vs Frontend)
   ↓
2-A. Backend 기인 → 로그 분석 → API 지연·턴 제어 확인
   ↓
2-B. Frontend 기인 → 환경 기인 vs 로직 기인
   ↓
3. 근본 원인 특정 → 리포트 작성
```

## 1. 원인 구분 체크리스트

### Backend 기인의 징후
- [ ] API 응답이 느리다(interview_response > 3초)
- [ ] synthesize_speech API 가 느리다(> 1초)
- [ ] 턴 제어 불일치(동일 사용자가 여러 요청)
- [ ] 에러 로그가 나온다

### Frontend 기인의 징후
- [ ] 상태 전이 로그에 이상이 있다
- [ ] 콜백이 발화하지 않는다
- [ ] Web Speech API 타임아웃(14초)
- [ ] 특정 브라우저/환경에서만 발생

## 2. Backend 로그 분석

### 취득 커맨드
```bash
.claude/skills/interview-bug-investigation/scripts/fetch_backend_logs.sh \
  "2025-01-08T10:00:00+09:00" \
  "2025-01-08T11:00:00+09:00" \
  all \
  production
```

### 확인 포인트

#### interview_response API
- 처리 시간(정상: 1-3초, 이상: 5초 이상)
- 요청 파라미터의 타당성
- LLM 응답 지연 유무

#### synthesize_speech API
- TTS 처리 시간(정상: 0.2-0.8초)
- 음성 합성 에러

#### tokenize_text API
- 텍스트 분할 처리 시간(정상: 5-30ms)

### 로그 분석 패턴

```
# 지연 시간 추출 예
grep "elapsed_time" log.csv | awk -F',' '{print $3}'

# 에러 추출
grep -E "ERROR|Exception|Failed" log.csv
```

## 3. Frontend 로그 분석

### 상태 전이 확인 포인트

#### 정상 플로우
```
IDLE → USER_SPEAKING → USER_STOPS_SPEAKING → IDLE
  → CHECK_USER_SPEECH → VH_START_PROCESSING → VH_PROCESSING
  → VH_START_SPEAKING → VH_SPEAKING → VH_STOPS_SPEAKING → IDLE
```

#### 이상 패턴
1. **CHECK_USER_SPEECH 콜백 미발화**
   - 상태가 USER_SPEECH_CHECK 로 전이했으나 콜백 로그가 없다
   - VH_FORCE_START_PROCESSING 이 'do nothing' 으로 무시된다

2. **Web Speech API 타임아웃**
   - `recognition.stop()` 이 호출되지 않아 14초 대기
   - `onsoundend` 발화 후 재초기화

3. **사용자 끼어들기 처리**
   - USER_INTERRUPTS 가 올바르게 처리되는가
   - 타이머가 클리어되는가

### 중요한 로그 키워드
```
## Change state:     # 상태 전이
CHECK_USER_SPEECH:  # 발화 내용 확인
VH_START_PROCESSING: # VH 처리 시작
VH_READY_TO_SPEAK:  # VH 응답 준비 완료
stopVoiceToText:    # 음성 인식 정지
onSpeechEndCallback: # 발화 종료 감지
caseType:           # CASE 판정 결과
```

## 4. 시각화 패턴

### 타임라인 표

| 시각 | 상태 전이 | 이벤트 | 비고 |
|------|----------|----------|------|
| 17:01:53.761 | - | onSpeechEndCallback | 발화 종료 감지 |
| 17:01:53.767 | USER_SPEAKING → IDLE | USER_STOPS_SPEAKING | |

### Gantt 차트(지연 내역 시각화)

```mermaid
gantt
    title 지연 내역
    dateFormat YYYY-MM-DD HH:mm:ss
    axisFormat %H:%M:%S

    section Delay Phases
    API Processing (3s)    :crit, a1, 2025-01-01 17:00:00, 3s
    TTS Synthesis (1s)     :active, a2, after a1, 1s
```

### 시퀀스 다이어그램(처리 플로우 시각화)

```mermaid
sequenceDiagram
    participant User
    participant WSA as Web Speech API
    participant SM as 상태 머신
    participant VH as Virtual Human
    participant BE as Backend

    User->>WSA: 발화
    WSA->>SM: onSpeechEndCallback
    SM->>BE: interview_response API
    BE-->>SM: LLM 응답
    SM->>BE: synthesize_speech API
    BE-->>SM: 음성 데이터
    SM->>VH: VH_START_SPEAKING
```

## 5. 알려진 문제 패턴

### I. 시스템 기인(Frontend)

#### 상태 전이·상태 관리

**패턴 1: VH 응답 정지/30초 지연**
- 증상: VH 가 응답하지 않거나 30초 지연
- 원인: CHECK_USER_SPEECH 콜백 미발화 + VH_FORCE_START_PROCESSING 'do nothing'
- 참조: `docs/work/bug/2025/20251212-30sec-latency-edge-webspeechapi.md`

**패턴 2: 상태 전이 정의 부족**
- 증상: 「Unexpected state」 경고
- 원인: 상태 머신의 전이 정의가 불완전(USER_SPEECH_CHECK 에서의 전이 등)

#### 음성 인식·음성 처리

**패턴 3: 음성 도중 정지(끼어들기 시)**
- 증상: USER_INTERRUPTS 상태에서 음성 인식이 정지, 「already active」 에러
- 원인: stopVoiceToText/startVoiceToText 의 순서가 비동기라서 앞뒤가 바뀜

**패턴 4: 음성 앞부분 누락**
- 증상: 사용자 발화의 첫 단어가 인식되지 않음(예: 「学生」(학생) → 「時代は...」(시절은...))
- 원인: Web Speech API 초기화에 약 1초의 지연이 있고, VAD 감지 후에 시작하기 때문

**패턴 5: 음성 인식 결과의 문자열 손상**
- 증상: 형태소 분석에 전달되는 문자열의 중간 부분이나 끝부분이 누락
- 원인: mergeMessages 함수의 알고리즘 버그(maxOverlap vs maxOverlapIndex)

**패턴 6: 의문문의 불충분 판정**
- 증상: 「それは、どういった意味でしょうか」(그것은 어떤 의미인가요)가 「불충분한 발화」로 판정
- 원인: 조사 「か」가 CASE1 조건(종조사만)에 미대응

#### 동영상·미디어 처리

**패턴 7: 녹화 청크 손상**
- 증상: GCS 업로드 청크가 합계 0초, 동영상 재생 불가
- 원인: 동적 스트림 전환(removeTrack/addTrack)으로 MediaRecorder 정지

**패턴 8: 카메라 영상이 표시되지 않음(Windows)**
- 증상: 카메라 테스트에서는 나오지만 면접 화면에서는 나오지 않음
- 원인: VAD/VideoBox 가 동일 스트림에서 AudioSource 를 여러 개 생성(Windows 는 배타 제어가 엄격)

### II. 지원자 환경 기인

#### OS/브라우저 고유

**패턴 9: iOS Safari 음성 입력 불가**
- 증상: iPhone 14 Pro 에서 음성 입력 불가, 화면 백화, VH 음성 지지직거림
- 원인: AudioContext suspended 상태 + 메모리 부족(48MP + ProMotion 120Hz)
- 대상: iOS 17/18

**패턴 10: iOS 17 mimeType 에러**
- 증상: `NotSupportedError: mimeType is not supported`
- 원인: WebM/Opus 미지원(MP4/H.264/AAC 만 지원)

**패턴 11: Edge Web Speech API 지연**
- 증상: 약 30초 지연(VH 응답 정지와 유사한 증상)
- 원인: Web Speech API 14초 타임아웃 + 재초기화 후 음성 입력 대기 12초

#### 통신·디바이스

**패턴 12: 모바일 성능 저하**
- 증상: 단말 발열, 메모리 부족, 앱 크래시
- 원인: WebGL(Three.js) + WebRTC + VAD/ONNX + 다중 녹화 처리의 동시 실행

**패턴 13: WebSocket 접속 실패**
- 증상: 연결이 수립되지 않음, onopen 미발화
- 원인: 방화벽/SSL 인증서/CORS 설정 문제

### III. Backend 관련

**패턴 14: turn 수 카운트 문제**
- 증상: 끼어들기 시 turn 수가 리셋/잘못 카운트
- 원인: 백엔드의 turn 관리와 상태 전이의 동기화 불일치

**패턴 15: API 지연(10초+)**
- 증상: VH 응답이 10초 정도 지연
- 원인: interview_response API 지연(LLM 처리) + TTS 처리 시간
- 조사: Backend 로그에서 각 API 의 처리 시간을 확인

## 6. 리포트 작성

### 출력 위치
`docs/work/bug/YYYY/YYYYMMDD-slug.md`. `docs/work/_template/bug.md` 를 복사해 채운다.

### 작성할 절
템플릿의 제목을 따른다. 타임라인은 `## 사실` › `### 타임라인`, 뒷받침 유무는 `### 확정 사실` / `### 미확정 사항`, 원인은 `## 원인`, 수정 필요 여부는 `## 수정 필요 여부`. 수정 설계는 bug 에 쓰지 말고 discussion → plan 으로(`docs/work/README.md`).
