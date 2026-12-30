# stt_ver=v2 지정 시 발화가 정상 동작하지 않는 결함

쿼리 파라미터 `stt_ver=v2`를 지정한 경우에 ① 면접 시작 시의 VH 발화가 무음이 되고, ② 사용자 발화 도중에 끼어들기가 발생하는 2가지 증상이 운영 환경에서 확인되었다. 수정을 시도한 PR이 여러 개 OPEN 상태이지만 모두 이 결함을 해소하지 못했다고 보고되었다.

- **발견일**: 2026-06-12
- **대상 기업**: company8 (`company8`)
- **환경**: production (`https://app.entry-interview.app0.example`)
- **재현 URL**: `https://app.entry-interview.app0.example/company-report/2cdb87b7-8969-4511-a172-39f740f8e586?company_code=company8&job_code=company8-f5e788f7-5bf2-4d4a-a2ab-780ce3894639&stt_ver=v2&questionGroupId=company8-resume-interview-v1&stt=1&applicantSummaryId=4d4a9f87-7430-441e-a235-bdc247b4ea02`
- **URL 공유일**: 불명(확인 필요)
- **발생 일시**: 2026-06-11 16:04:12~16:06:22 JST(백엔드 로그에서 해당 세션을 특정. §5 참조)
- **대상 사용자**: applicantSummaryId: `4d4a9f87-7430-441e-a235-bdc247b4ea02` / company-report ID(= session_id): `2cdb87b7-8969-4511-a172-39f740f8e586` / user_id: `454fc7ae-18c6-49b1-a2fb-bc7ac558d2bc`
- **디바이스**: 불명(확인 필요)
- **표시 에러 / 증상**: ① 면접 시작 시 첫 수가 무음이 된다, ② 사용자 발화 도중에 끼어들기가 발생한다

---

## 1. 문의 내용(원문)

> 결함 대응 건입니다. stt=v2에서 발화가 안 되는 건입니다.

(추가 정보)

> - 환경: 운영 (`app.entry-interview.app0.example`)
> - 증상 1: 면접 첫 수의 시작이 무음이 되어 버린다
> - 증상 2: 사용자가 발화하는 도중에 끼어들기가 발생해 버린다
> - 위 PR·조사 자료를 참고하면서 조사를 진행하고 싶다

(관련된 기존 조사·참고 자료)

> - **app1-frontend#4182**(OPEN): 턴 종료 판정을 STT의 `is_final`에서 VAD로 일원화하는 수정 시도 PR. 이 결함은 해소하지 못했다는 보고가 있다.
> - **app1-ai-backend#1756**(OPEN): STT streaming recognition의 재접속과 음성 형식 판정을 안정화하는 수정 시도 PR. 이 결함은 해소하지 못했다는 보고가 있다.
> - **app1-frontend#4137**(OPEN): STT v1 / v2 콘솔 로그 비교 분석 문서를 추가하는 PR(코드 변경 없음).

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| 보고자(사내) | 불명(확인 필요) | ❌ `stt_ver=v2` 지정 시 증상 1·2 발생 |

### 2.2 성공/실패의 차분

| | 성공 케이스 | 실패 케이스 |
|---|---|---|
| STT 버전 | 불명(확인 필요) | `stt_ver=v2`(쿼리 파라미터 지정) |
| 단말 | 불명(확인 필요) | 불명(확인 필요) |
| 네트워크 | 불명(확인 필요) | 불명(확인 필요) |
| 기타 | 불명(확인 필요) | `stt=1`도 함께 부여되어 있음 |

---

## 3. 관련 PR·참고 자료

### 3.1 수정 시도 PR(모두 OPEN·미머지·이 결함은 미해소로 보고)

| PR | 리포지토리 | 제목 | 상태 |
|---|---|---|---|
| [#4182](https://github.com/company1/app1-frontend/pull/4182) | app1-frontend | fix(v2/ap): 턴 종료 판정을 STT의 is_final에서 VAD로 일원화 | OPEN |
| [#1756](https://github.com/company1/app1-ai-backend/pull/1756) | app1-ai-backend | fix(v2): STT streaming recognition의 재접속과 음성 형식 판정을 안정화 | OPEN |

**app1-frontend#4182의 변경 개요**

- Google STT v2에서는 `is_final`이 「1개 세그먼트의 확정」을 뜻하며 1발화 중에 여러 번 발화하므로, 턴 시작/종료 판정을 음향 VAD(silero_vad / `useVoiceCaptureAndRecognition`)로 일원화하고 STT는 전사 전담으로 책임을 분리하는 변경
- 변경 대상: `v2/ap`·`v2/stt`·`v1/stt`의 interview screen, `use-speech-to-text.hook.ts`, state machine(`VH_SPEAKING` 중의 `USER_STARTS_SPEAKING` → `USER_INTERRUPTS` 전이), `SoundOnlyViewer`(`isVHSpeaking`이 false가 되면 재생 중인 음성을 정지)

**app1-ai-backend#1756의 변경 개요**

- Google Speech v2 streaming이 일시적으로 끊길 때 stream 재생성
- WebM/Opus·MP4/AAC는 auto decoding에 맡기고 LINEAR16만 explicit decoding을 사용
- WebSocket close 후의 `send_json`을 가드

### 3.2 조사 문서 PR(코드 변경 없음)

| PR | 리포지토리 | 제목 | 상태 |
|---|---|---|---|
| [#4137](https://github.com/company1/app1-frontend/pull/4137) | app1-frontend | docs(bug): STT v1 / v2 콘솔 로그 비교 분석 | OPEN |

**#4137에 기록된 주요 관측 사실**(문서 본체 239행을 확인 완료)

| 이벤트 | v1 (company3) | v2 (company1) |
|---|---|---|
| 중간 인식 결과 (`interimResult`) | 456회 | 3회 |
| 최종 인식 결과 (`is_final`) | 27회(턴 수와 일치) | 13회(턴 수보다 많음) |
| 1턴 안의 is_final 발화 | 1회(정상) | 여러 번(누적 추가 형식) |

- v2는 중간 결과를 거의 보내지 않고, 같은 발화에 대해 `is_final=true`가 텍스트를 누적 추가하면서 여러 번 전송된다
- 기존 프런트는 「is_final = 1턴 종료」를 전제로 하므로, 2번째 이후가 `USER_INTERRUPTS → USER_STARTS_SPEAKING` 루프를 유발해 상태 머신 에러(`Unexpected state: USER_SPEAKING with event: USER_STARTS_SPEAKING`)가 빈발
- **누적 추가형 is_final은 장문 발화(1턴에 여러 문장)에서 드러나며, 단문 발화에서는 재현되지 않는다**(같은 문서 §10의 추가 검증에서 확인)
- 음성 포맷 명시화 대응(#4127 / ai-backend#1715, 머지 완료)은 비교 검증 시점에 app2-dev에 배포되지 않아 효과는 입증되지 않음
- 관련 참조 PR로 #4133(Android 인시던트 조사), #4134(병렬 전송 방지 수정), #4127 / ai-backend#1715(STT v2 음성 포맷 명시화)가 언급되어 있다

### 3.3 관련 수정의 머지·리버트 상황(2026-06-12에 gh / git으로 확인)

| 수정 | 리포지토리 | 상태 |
|---|---|---|
| #4127 STT v2의 음성 포맷(`format`) 전송 | app1-frontend | 2026-05-29에 `release/20260601`로 머지 → main 반영 후 **2026-06-04에 #4207로 리버트됨**(리버트 PR 본문에 이유 기재 없음 · 확인 필요) |
| #1715 STT v2의 음성 디코딩 설정(explicit decoding) | app1-ai-backend | main에 머지 완료 · **리버트 없음(그대로 있음)** |
| #4134 병렬 전송 방지 「수정 C」(`isFinalHandledRef`) | app1-frontend | OPEN·미머지(main에 `isFinalHandledRef`는 없음. code-researcher의 확인과 일치) |

**함의(사실 기반)**: #4127(프런트가 실제 `MediaRecorder.mimeType`을 보냄)과 #1715(백엔드가 그것을 explicit decoding에 사용)는 짝을 이루는 설계였으나 프런트 쪽만 리버트되었다. 그래서 2026-06-11의 이 결함 세션 시점의 운영은 「**프런트는 `format`을 보내지 않고, 백엔드는 기본값 `audio/webm;codecs=opus`를 전제로 ExplicitDecodingConfig(WEBM_OPUS)를 항상 적용하는**」 비대칭 상태다.

**운영 STT 서비스의 위치**: 로그 수집(§5) 결과, 면접의 WebSocket/STT 처리는 `app0-live-interview-prod`의 `app1-ai-backend-prod`가 아니라 `app2-entry-interview-prod` 프로젝트의 **`api-entry-interview-production`** 서비스에서 가동 중이다. 로그에 `speech_recognition_streaming.py`의 `_worker`에서 나온 항목이 포함되어 있으므로, app1-ai-backend의 코드가 이 서비스로 배포되어 있는 것으로 추정된다.

---

## 4. 조사 방침·구성

이 건은 증상의 발생 위치가 서로 다를 가능성이 높으므로 **2개의 버그로 나눠 조사한다**. 공통 사실(환경·재현 URL·관련 PR·운영 로그 수집 결과)은 이 허브 문서에, 증상 고유의 사실·코드 경로·로그 설계는 각 버그 문서에 기록한다.

| 버그 | 증상 | 조사 문서 | 주요 조사 대상 |
|---|---|---|---|
| 버그 ① | 면접 시작 시 첫 수가 무음이 된다 | [`20260612-stt-v2-bug1-initial-silence.md`](./20260612-stt-v2-bug1-initial-silence.md) | 면접 시작 시퀀스~greeting 음성의 획득·재생 경로 |
| 버그 ② | 사용자 발화 도중에 끼어들기가 발생한다 | [`20260612-stt-v2-bug2-interrupt-mid-speech.md`](./20260612-stt-v2-bug2-interrupt-mid-speech.md) | STT WebSocket(is_final)·state machine·VAD의 턴 제어 경로 |

### 진행 단계

1. **사전 조사**(실시 중)
   - 코드 경로 특정 + 기존 로그 목록 점검 + 추가 로그 후보 도출(버그 ①② 각 문서에 기록)
   - 운영 백엔드 로그(app1-ai-backend Cloud Run)의 선행 회수(이 허브 문서 §5에 기록)
2. **로그 설계**: 사전 조사 결과를 바탕으로 프런트(console·v1/v2 공통 포맷) + 백엔드의 추가 로그를 설계
3. **로그 삽입 구현 PR**(app1-frontend / app1-ai-backend)
4. **재현 확인 실시**(보고자) → 콘솔 로그·Cloud Run 로그 회수
5. **로그 분석 → 원인 특정 → 수정 방침 수립**

### 버그 ①②의 관련성에 대한 주의

버그 ②(is_final 복수 발화 → `USER_INTERRUPTS`)가 면접 서두에서 발생한 경우 greeting 재생이 취소되어 「첫 수 무음」으로 보일 가능성이 있으며, 두 버그의 뿌리가 같을 가능성은 배제하지 않는다. 사전 조사에서는 독립적으로 경로를 특정한 뒤 교차점(state machine·음성 재생 제어)을 명시한다.

---

## 5. 운영 백엔드 로그 수집 결과

### 5.1 참조한 로그 소스

- **증상 카테고리**: WebSocket 끊김(STT·녹음) → `api`(WebSocket 접속 부분)
- **획득 카테고리**: `api`(`api-entry-interview-production` in `app2-entry-interview-prod`)
- **보충**: `app1-ai-backend`는 `app0-live-interview-prod` 프로젝트에 존재하지만, 실제 면접 WebSocket/STT 처리는 `api-entry-interview-production`(`app2-entry-interview-prod`)에 통합되어 있음을 확인

### 5.2 사용한 쿼리

```bash
# Step 1: applicantSummaryId로 세션 시각을 특정(최근 4주)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-05-15T00:00:00+09:00" "2026-06-12T23:59:59+09:00" \
  'textPayload=~"4d4a9f87-7430-441e-a235-bdc247b4ea02" OR jsonPayload.message=~"4d4a9f87-7430-441e-a235-bdc247b4ea02"'

# Step 2: company-report ID로 세션 시각을 특정
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-05-15T00:00:00+09:00" "2026-06-12T23:59:59+09:00" \
  'textPayload=~"2cdb87b7-8969-4511-a172-39f740f8e586" OR jsonPayload.message=~"2cdb87b7-8969-4511-a172-39f740f8e586"'

# Step 3: user_id로 세션 중의 전체 로그를 획득
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-06-11T06:00:00+09:00" "2026-06-11T16:10:00+09:00" \
  'textPayload=~"454fc7ae-18c6-49b1-a2fb-bc7ac558d2bc" OR jsonPayload.message=~"454fc7ae-18c6-49b1-a2fb-bc7ac558d2bc"'

# Step 4: 세션 시각 확정 후, 면접 중의 로그를 분할 획득(1000건 상한 때문)
# Part 1: 07:04:00Z〜07:05:12Z
gcloud logging read \
  'resource.type="cloud_run_revision" AND resource.labels.service_name="api-entry-interview-production" AND timestamp>="2026-06-11T07:04:00Z" AND timestamp<="2026-06-11T07:05:12Z"' \
  --project="app2-entry-interview-prod" --limit=1000 --order=asc --format=json

# Part 2: 07:05:12Z〜07:08:00Z
gcloud logging read \
  'resource.type="cloud_run_revision" AND resource.labels.service_name="api-entry-interview-production" AND timestamp>="2026-06-11T07:05:12Z" AND timestamp<="2026-06-11T07:08:00Z"' \
  --project="app2-entry-interview-prod" --limit=1000 --order=asc --format=json
```

**주기**: `fetch_logs.sh`는 `app0-live-interview-prod`를 환경 키로 지원하지 않는다. 다음 명령을 시도했지만 에러로 종료:
```bash
.claude/skills/log-collection/scripts/fetch_logs.sh \
  "service:app1-ai-backend-prod" "app0-live-interview-prod" ...
# → Error: Unknown ENV 'app0-live-interview-prod'
```
`app0-live-interview-prod`의 `app1-ai-backend-prod`에는 `gcloud logging read`로 직접 접근해 면접 세션 시각(07:00~07:15 UTC)의 로그를 가져왔지만, 헬스 체크(/healthz 200 OK)뿐이고 WebSocket/STT 로그는 존재하지 않았다. 실제 STT 처리는 `app2-entry-interview-prod`의 `api-entry-interview-production`에 통합되어 있음을 확인했다.

### 5.3 원본 로그 파일(무가공)

- [신규 획득: ✓]
- `.claude/logs/20260612115537_app2-entry-prod_api.json`(9건) — applicantSummaryId 검색
- `.claude/logs/20260612115619_app2-entry-prod_api.json`(44건) — company-report ID 검색
- `.claude/logs/20260612115730_app2-entry-prod_api.json`(161건) — user_id 검색(세션 특정용)
- `.claude/logs/20260612120000_app0-live-interview-prod_app1-ai-backend-prod.json`(122건) — app0-live-interview-prod / app1-ai-backend-prod(헬스 체크뿐)
- `.claude/logs/20260612120300_app0-live-interview-prod_app1-ai-backend-prod_session.json`(182건) — 위와 같음, 면접 시각 윈도
- `.claude/logs/20260612120600_app2-entry-prod_api_session_full.json`(1000건) — 면접 세션 전체(07:00~07:05:12Z, 상한 도달)
- `.claude/logs/20260612120900_app2-entry-prod_api_275a4458_stt.json`(1000건) — 면접 Part 1(07:04:00~07:05:12Z)
- `.claude/logs/20260612121000_app2-entry-prod_api_275a4458_stt_part2.json`(1000건) — 면접 Part 2(07:05:12~07:06:22Z)

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장. 아래 §5.4는 관련 항목만 추출·정리한 것이다. 다른 관점으로 다시 추출할 때는 원본 로그를 다시 참조할 것(다시 가져올 필요 없음).

### 5.4 추출 타임라인(이 인시던트 관련 항목만)

**추출 기준**:
- user_id=`454fc7ae-18c6-49b1-a2fb-bc7ac558d2bc`(타깃 세션의 지원자)
- session_id=`2cdb87b7-8969-4511-a172-39f740f8e586`
- `2026-06-11T07:04:12Z~07:06:22Z`(면접 전체)
- STT/WebSocket/interview_response/synthesize_speech/에러·예외에 관련된 항목만
- 제외: 헬스 체크, 대상 외 세션(`411d7b8c` 등)의 interview_response

**건수**: 원본 로그(part1+part2) 2000건 → 추출 약 285건

**특정된 세션 정보**:
- `user_id`: `454fc7ae-18c6-49b1-a2fb-bc7ac558d2bc`
- `session_id`: `2cdb87b7-8969-4511-a172-39f740f8e586`
- 면접 실시 일시: `2026-06-11 JST 16:04:12~16:06:22`(UTC 07:04:12~07:06:22)

| 시각 (UTC) | JST | 소스 | 이벤트 | 비고 |
|---|---|---|---|---|
| 07:04:12.241Z | 16:04:12 | BE | WebSocket `/v2/ws/speech_recognition/stream` [accepted] / connection open | STT v2 WebSocket 접속 수립 |
| 07:04:12.251Z | 16:04:12 | BE | `[STT-DEBUG] Client format: 'audio/webm;codecs=opus', encoding=WEBM_OPUS, sample_rate=48000, heartbeat=False` | 포맷 확인 |
| 07:04:12.256Z | 16:04:12 | BE | `[STT-DEBUG] v2 streaming start: projects/app2-entry-interview-prod/locations/asia-northeast1/recognizers/_ (model=chirp_3, prompt_version=None)` | Chirp 3 모델로 STT v2 스트리밍 시작 |
| 07:04:12.256Z | 16:04:12 | BE | `Started streaming recognition: ja-JP, 48000Hz, WEBM_OPUS` | |
| 07:04:14.513Z | 16:04:14 | BE | `Request: POST /api/interview_response/` | |
| 07:04:14.515Z | 16:04:14 | BE | `interview_response params: 0 오늘 잘 부탁드립니다. 주식회사 company1의 (VH 페르소나명)입니다 0 False` | greeting 시작 트리거(VH 인사 텍스트·페르소나명은 마스킹) |
| 07:04:14.855Z | 16:04:14 | BE | `Response time of interview_response 0: 0.34 seconds` | |
| 07:04:14.855Z | 16:04:14 | BE | `interview_response params response: user_id=62f2c511..., request_index=0, post_section=greeting, post_sub_status=start, is_finished=False` | greeting 시작 응답(0.34초)|
| 07:04:14.994Z | 16:04:14 | BE | `Successfully saved content to gs://...275a4458...dialogue_text_log.json` | GCS 쓰기 시작(면접 중) |
| 07:04:15.976Z | 16:04:15 | BE | `[STT-DEBUG] Google Speech stream duration 상한 전에 교체합니다` | stream duration 상한에 의한 재접속(1회째) |
| 07:04:16.506Z | 16:04:16 | BE | `[STT-DEBUG] is_final=True: transcript=(지원자 발화·약 65자·요지: 도전을 끝까지 해내지 못한 경험) confidence=0.977` | is_final이 greeting 중에 도달(발화 원문은 `.claude/logs/`의 원본 로그 참조·git 관리 밖) |
| 07:04:19.556Z | 16:04:19 | BE | `[STT-DEBUG] Google Speech stream을 재생성합니다: 400 Audio Timeout Error: Long duration elapsed without audio.` | Audio Timeout Error (code:11), stream 재생성(greeting VH 발화 중) |
| 07:04:21.295Z | 16:04:21 | BE | `[STT-DEBUG] Google Speech stream을 재생성합니다: 400 Audio Timeout Error` | 위와 같음(연속) |
| 07:04:25.600Z | 16:04:25 | BE | `[STT-DEBUG] is_final=True: transcript=(지원자 발화·약 25자·요지: 좌절·실패에 대한 언급) confidence=0.974` | is_final(누적 추가형)이 greeting 중에 도달 |
| 07:04:29.392Z | 16:04:29 | BE | `[STT-DEBUG] 종료 시그널 수신` | |
| 07:04:29.804Z | 16:04:29 | BE | `[STT-DEBUG] Google Speech stream을 재생성합니다: 400 Audio Timeout Error` | |
| 07:04:29.812Z | 16:04:29 | BE | `[STT-DEBUG] 인식 워커 종료` / `Stopped streaming recognition` | STT stream 종료(greeting 중) |
| 07:04:31.462Z | 16:04:31 | BE | `[STT-DEBUG] Google Speech stream을 재생성합니다: 400 Audio Timeout Error` | Stopped 후에도 고립된 stream이 재생성을 시도 |
| 07:04:41.211Z | 16:04:41 | BE | `[STT-DEBUG] 음성 인식 시작: encoding=WEBM_OPUS, sample_rate=48000, heartbeat=False` | |
| 07:04:41.212Z | 16:04:41 | BE | `Started streaming recognition: ja-JP, 48000Hz, WEBM_OPUS` | 새 STT stream 시작(greeting 중) |
| 07:04:41.659Z | 16:04:41 | BE | `[STT-DEBUG] Google Speech stream을 재생성합니다: 400 Audio Timeout Error` | 시작 직후에 Audio Timeout Error |
| 07:04:47.963Z | 16:04:47 | BE | `Request: POST /api/interview_response/` — `interview_response params: 1 ...。 1 False` | greeting 제2턴(사용자 응답 `...。`) |
| 07:04:49.491Z | 16:04:49 | BE | `Response time of interview_response 1: 1.53 seconds` / `request_index=1, post_section=greeting, post_sub_status=start, is_finished=False` | greeting 계속 |
| 07:04:52.881Z | 16:04:52 | BE | `[STT-DEBUG] is_final=True: transcript=(지원자 발화·약 45자·요지: 행동 지침에 대한 언급) confidence=0.984` | is_final이 greeting 중에 도달 |
| 07:05:00.450Z | 16:05:00 | BE | `[STT-DEBUG] Google Speech stream을 재생성합니다: 400 Audio Timeout Error` | |
| 07:05:00.666Z | 16:05:00 | BE | `[STT-DEBUG] 종료 시그널 수신` | |
| 07:05:00.894Z | 16:05:00 | BE | `[STT-DEBUG] 인식 워커 종료` / `Stopped streaming recognition` | |
| 07:05:03.412Z | 16:05:03 | BE | `Request: POST /api/interview_response/` — `interview_response params: 2 (VH 페르소나명과 동일한 성명 단문·7자) 2 False` | 지원자 메시지가 VH 페르소나의 성명과 동일한 문장(VH 음성의 에코 혼입을 시사·검증 필요) |
| 07:05:04.927Z | 16:05:04 | BE | `Response time of interview_response 2: 1.51 seconds` / `request_index=2, post_section=policy_planning, post_sub_status=start, is_finished=False` | greeting → policy_planning으로 전이 |
| 07:05:05.731Z | 16:05:05 | BE | `Stopped streaming recognition` | |
| 07:05:12.743Z | 16:05:12 | BE | `[STT-DEBUG] 음성 인식 시작` / `Started streaming recognition: ja-JP, 48000Hz, WEBM_OPUS` | 새 STT stream 시작 |
| 07:05:17.096Z | 16:05:17 | BE | `[STT-DEBUG] Google Speech stream duration 상한 전에 교체합니다` | |
| 07:05:18.818Z | 16:05:18 | BE | `Started streaming recognition: ja-JP, 48000Hz, WEBM_OPUS` | |
| 07:05:20.292Z | 16:05:20 | BE | `[STT-DEBUG] is_final=True: transcript=(지원자 발화·약 35자·요지: 해외여행에서 오로라를 관측한 동기) confidence=0.968` | 사용자 발화 is_final(정상) |
| 07:05:24.790Z | 16:05:24 | BE | `interview_response params: 3 ...。 3 False` | policy_planning 제2턴 |
| 07:05:26.049Z | 16:05:26 | BE | `request_index=3, post_section=policy_planning, post_sub_status=start` | |
| 07:05:34.998Z | 16:05:34 | BE | `[STT-DEBUG] is_final=True: transcript=(지원자 발화·약 75자·요지: 도전 정신으로 자발적으로 임한 경험) confidence=0.991` | 사용자 발화 is_final(정상) |
| 07:05:38.745Z | 16:05:38 | BE | `[STT-DEBUG] 종료 시그널 수신` / `인식 워커 종료` / `Stopped streaming recognition` | |
| 07:05:56.094Z | 16:05:56 | BE | `v2 streaming recognition error` — `StatusCode.INTERNAL: Received RST_STREAM with error code 2` at `speech_recognition_streaming.py:150 _worker` | **gRPC RST_STREAM 에러**(1회째) |
| 07:05:58.306Z | 16:05:58 | BE | `[STT-DEBUG] 음성 인식 시작` / `Started streaming recognition: ja-JP, 48000Hz, WEBM_OPUS` | RST_STREAM 후 재개 |
| 07:05:58.793Z | 16:05:58 | BE | `[STT-DEBUG] 종료 시그널 수신` | 재개 직후에 종료 시그널 |
| 07:05:58.938Z | 16:05:58 | BE | `Request: POST /api/interview_response/` — `interview_response params: 4 네, 저기...(장문)... 3 True` | policy_planning 제3턴(장문 발화) |
| 07:06:01.197Z | 16:06:01 | BE | `Response time of interview_response 4: 2.26 seconds` / `request_index=4, post_section=policy_planning, post_sub_status=ing, is_finished=False` | |
| 07:06:12.863Z | 16:06:12 | BE | `v2 streaming recognition error` — `StatusCode.INTERNAL: Received RST_STREAM with error code 2` at `speech_recognition_streaming.py:150 _worker` | **gRPC RST_STREAM 에러**(2회째) |
| 07:06:16.205Z | 16:06:16 | BE | `[STT-DEBUG] is_final=True: transcript=(지원자 발화·장문·요지: 오로라 관측 앱 도입) confidence=0.974` | 사용자 발화 is_final(정상) |
| 07:06:20.024Z | 16:06:20 | BE | `[STT-DEBUG] 종료 시그널 수신` / `인식 워커 종료` / `Stopped streaming recognition` | STT stream 정상 종료 |
| 07:06:22.610Z | 16:06:22 | BE | `[PERFORMANCE] API Starting feedback report generation - session_id: 275a4458...` | 면접 종료·피드백 생성 시작 |

### 5.5 Audio Timeout Error 발생 위치 목록

면접 중(07:04:12~07:06:22 UTC)에 `Audio Timeout Error: Long duration elapsed without audio`(code:11)가 발생한 시각(stream 재생성):

| 시각 (UTC) | JST | 상황 |
|---|---|---|
| 07:04:00.943Z | 16:04:00 | 이전 세션 말미(대상 세션 시작 직전) |
| 07:04:09.314Z | 16:04:09 | 위와 같음 |
| 07:04:11.119Z | 16:04:11 | 위와 같음 |
| 07:04:19.557Z | 16:04:19 | greeting VH 발화 중 |
| 07:04:21.296Z | 16:04:21 | greeting VH 발화 중(연속) |
| 07:04:29.805Z | 16:04:29 | greeting VH 발화 중 |
| 07:04:31.463Z | 16:04:31 | greeting VH 발화 중 |
| 07:04:40.022Z | 16:04:40 | greeting VH 발화 중 |
| 07:04:41.660Z | 16:04:41 | 신규 stream 시작 직후 |
| 07:04:50.202Z | 16:04:50 | greeting 턴 계속 중 |
| 07:04:51.876Z | 16:04:51 | 위와 같음 |
| 07:05:00.451Z | 16:05:00 | greeting → policy_planning 전이 전후 |
| 07:05:02.123Z | 16:05:02 | 위와 같음 |
| 07:05:10.592Z | 16:05:10 | policy_planning 중 |
| 07:05:12.284Z | 16:05:12 | 위와 같음 |
| 07:05:20.868Z | 16:05:20 | policy_planning 중 |
| 07:05:22.503Z | 16:05:22 | 위와 같음 |
| 07:05:29.066Z | 16:05:29 | policy_planning 중 |
| 07:05:31.042Z | 16:05:31 | 위와 같음 |
| 07:05:32.708Z | 16:05:32 | 위와 같음 |
| 07:05:39.276Z | 16:05:39 | policy_planning 턴 종료 후 |
| 07:05:41.305Z | 16:05:41 | 위와 같음 |
| 07:05:42.865Z | 16:05:42 | 위와 같음 |
| 07:05:49.491Z | 16:05:49 | 위와 같음 |
| 07:05:51.525Z | 16:05:51 | 위와 같음 |
| 07:05:53.105Z | 16:05:53 | 위와 같음 |
| 07:06:01.695Z | 16:06:01 | policy_planning 턴 ing |
| 07:06:03.331Z | 16:06:03 | 위와 같음 |
| 07:06:11.853Z | 16:06:11 | 위와 같음 |
| 07:06:13.543Z | 16:06:13 | 위와 같음 |
| 07:06:22.074Z | 16:06:22 | 면접 종료 직후 |

### 5.6 gRPC RST_STREAM 에러 상세

면접 중에 `StatusCode.INTERNAL: Received RST_STREAM with error code 2`가 2회 발생:

```
07:05:56.094Z — google.api_core.exceptions.InternalServerError: 500 Received RST_STREAM with error code 2
  파일: /code/app/services/v2/speech_recognition_streaming.py, line 150, in _worker
  peer: ipv4:203.0.113.31:443

07:06:12.863Z — 동일
  peer: ipv4:203.0.113.32:443
```

### 5.7 면접 interview_response 시퀀스(대상 세션 275a4458만)

| 시각 (UTC) | request_index | post_section | post_sub_status | 발화 텍스트(발췌) | 응답 시간 |
|---|---|---|---|---|---|
| 07:04:14.513Z | 0 | greeting | start | 「오늘은 잘 부탁드립니다. 주식회사 company1의 (VH 페르소나 이름)입니다」 | 0.34초 |
| 07:04:47.963Z | 1 | greeting | start | `...。`(무음/단문) | 1.53초 |
| 07:05:03.412Z | 2 | greeting→policy_planning | start | (VH 페르소나 이름과 같은 성명 단문·에코 혼입 의심) | 1.51초 |
| 07:05:24.790Z | 3 | policy_planning | start | `...。`(단문) | 1.26초 |
| 07:05:58.938Z | 4 | policy_planning | ing | 장문 발화(요지: 고객 과제 특정에 대해·서두에 필러 많음) | 2.26초 |

---

### 5.8 추가 분석: 대상 세션 시간대에 v1 / v2 양쪽의 STT WebSocket이 병행 가동(2026-06-12 원본 로그 재분석)

§5.3 원본 로그의 `sourceLocation`(로그 출력원 파일:행)을 재분석한 결과, 다음을 확인했다.

**확정 사실**

1. §5.4의 `is_final` / `音声認識開始` / `streamを再作成` / `張り替え` 로그는 **모두 v1 서비스 `app/services/speech_recognition_streaming.py`에서 나온 것**(행 111 / 197 / 240 / 262 등). `services/v2/`에서 나온 인식 결과 로그는 1건도 없다(main의 v2 서비스는 인식 결과를 로그로 출력하지 않는 구현이므로, 「v2가 무엇을 인식했는지」는 로그상 관측 불가)
2. 출력원의 행 번호가 main의 해당 로그 행과 ±1행으로 일치 → **운영 배포판 ≒ app1-ai-backend main**
3. PR #1756은 **운영 미배포**(#1756이 추가하는 로그 문구는 「v2 Google Speech stream...」처럼 "v2"를 포함하지만, 운영 로그의 해당 문구에는 포함되지 않음)
4. 대상 세션 시간대에 **api/v1(`/ws/speech_recognition/stream`)과 api/v2(`/v2/ws/speech_recognition/stream`) 양쪽이 start 메시지를 수신하고 있다**(아래 표)
5. v1 경유 전사 내용(오로라 관측 동기 등)이 대상 지원자의 interview_response 내용과 일치 → **대상 세션의 음성은 적어도 일부가 v1 스트림에서 인식되었을 가능성이 높다**
6. 같은 시간대의 v2 스트림은 Audio Timeout Error(음성 미도달)를 약 8~10초 간격으로 반복하고 있다

**API 계층의 WS 이벤트 타임라인(sourceLocation별)**

| 시각 (UTC) | API 계층 | 이벤트 |
|---|---|---|
| 07:04:12.251Z | api/v2 | Client format 수신 → Started streaming recognition |
| 07:04:29.813Z | api/v1 | Stopped streaming recognition |
| 07:04:41.208Z | api/v1 | Client format 수신 → Started streaming recognition |
| 07:04:59.028Z | api/v2 | Client format 수신 → Started streaming recognition |
| 07:05:00.895Z | api/v1 | Stopped streaming recognition |
| 07:05:05.731Z | api/v2 | Stopped streaming recognition |
| 07:05:12.740Z | api/v1 | Client format 수신 → Started streaming recognition |
| 07:05:17.328Z | api/v2 | Client format 수신 → Started streaming recognition |
| 07:05:18.813Z | api/v1 | Client format 수신 → Started streaming recognition |
| 07:05:38.935Z | api/v1 | Stopped streaming recognition |
| 07:05:56.094Z | api/v2 | WebSocket error: Cannot call "send" once a close message has been sent. |
| 07:05:58.298Z | api/v1 | Client format 수신 → Started streaming recognition |
| 07:05:58.793Z | api/v1 | WebSocket disconnected |
| 07:06:12.863Z | api/v2 | WebSocket error: Cannot call "send" once a close message has been sent. |
| 07:06:20.211Z | api/v1 | Stopped streaming recognition |

**제약·주의**

- Cloud Run 로그는 서비스 전체의 출력이며, `[STT-DEBUG]` 계열 로그에는 세션·접속 식별자가 없으므로, 위의 v1/v2 이벤트가 **동일 클라이언트에서 나온 것이라는 직접 증명은 아직 없다**(다른 세션과의 교락 가능성은 남는다). 다만 v1 경유 전사 내용이 대상 지원자의 발화 내용과 일치하는 점이 강한 정황 증거
- 프론트의 어느 경로가 v1 WS에 접속했는지는 특정하지 못했다. 후보로는 `sttVersion` 기본값(v1)으로의 폴백·컴포넌트 이중 마운트 등을 생각할 수 있지만, 현시점에서는 추측(→ §6의 F8 확장·`instanceId` / `conn_id`로 검증한다)

---

## 6. 로그 추가 계획

### 6.1 후보 통합·취사선택

버그 ①의 추가 로그 후보(프론트 7건+백엔드 2건)와 버그 ②의 추가 로그 후보(프론트 5건+백엔드 1건)를 대조한 결과를 기록한다.

#### 통합·정리 판단

| 원래 후보 | 처리 | 이유 |
|---|---|---|
| ①-5.7 「`is_final` 수신 타이밍 상세 로그」(`use-speech-to-text.hook.ts:269`)와 ②-5.2 「`is_final` 수신의 번호 부여 시퀀스 로그」(같은 파일 `:268`) | **통합 → F3** | 동일 파일의 인접 행. 둘 다 `is_final` 수신에 관한 로그이며, 번호 부여 연번(②-5.2의 `isFinalCountRef`)과 state 스냅숏(①-5.7)을 한 곳에 모아 출력하는 편이 정보 밀도가 높다 |
| ①-5.4 「`VrmViewer`의 `isInitialized` 가드 확인」(`vrm-viewer.tsx:48`) | **범위를 한정해 채택 → F5** | company8이 `VrmViewer`를 사용하는지는 Redis의 `isSoundOnly` 플래그에 달려 있어 불확실. 다만 `VrmViewer`에서 무음이 되는 패턴(분기 C)을 배제할 수 없으므로 로그 포인트를 둔다. `SoundOnlyViewer` 쪽(F4)과 양쪽에 심는다 |
| ①-5.6 「`onSpeechEndCallback`의 early return 경로 식별」(`interview-screen.tsx:389`)과 ②-5.4 「`onSpeechStartCallback` / `onSpeechEndCallback` 발화 경로 식별」(`use-speech-to-text.hook.ts:264`) | **통합 → F6** | ①-5.6은 interview-screen 쪽 콜백 입구, ②-5.4는 useSpeechToText 쪽 호출원. 둘 다 세트로 심되 ID는 하나(F6)로 묶는다 |
| ①-5.1 「`execInitialSettings`의 진행 추적」(`engine1-viewer.tsx:266`) | **채택 → F1** | 버그 ① 전용이지만, greeting 재생이 큐에 쌓이기 전에 멈춰 있는지 확인할 유일한 수단 |
| ①-5.2 「`handleVrmAnimation`의 guard 발동 로그」(`engine1-viewer.tsx:156`) | **채택 → F2** | 버그 ①②의 교점. `VH_SPEAKING` guard에서 큐가 막히는 경로(분기 B) 검출 |
| ①-5.3 「`SoundOnlyViewer`의 재생 라이프사이클 전체 추적」(`sound-only-viewer.tsx:90`) | **채택 → F4** | greeting 음성이 playAudio까지 도달했는지, `controller.abort()`로 취소되었는지를 직접 관측할 수 있는 유일한 수단 |
| ②-5.3 「state machine 전체 전이의 타임스탬프 포함 기록」(`use-enhanced-conversation-state-machine.hook.ts:55`) | **채택 → F7** | 기존 `console.log('🐸 ## Change state: ...')`는 타임스탬프도 전이 후 상태도 없다. ms 단위 시각과 전이 후 상태를 덧붙이는 수정만 한다(동작 변화 없음) |
| ②-5.5 「WebSocket 라이프사이클 완전 기록」(`use-speech-to-text.hook.ts:644 / 714`) | **채택 → F8** | `startVoiceToText` / `stopVoiceToText`는 기존 로그가 있지만 WebSocket readyState와 sttVersion이 빠져 있다. 덧붙이는 수준의 변경으로 완성된다 |
| ②-5.6 「`cancelRequestId` 설정 시점의 상태 스냅숏」(`interview-screen-client.tsx:549`) | **채택 → F9** | USER_INTERRUPTS 때의 취소 발생을 정량적으로 기록한다. 기존 `🐸 🐕🐕 set cancelRequestId` 로그에 state와 userVoiceMessage 앞부분을 추가한다 |
| ① 백엔드 「start 수신 로그」(`api/v2/...py:115`, 버그 ①-5 표 안) | **기각** | 기존 `[STT-DEBUG] Client format:` 로그(`api/v2/speech_recognition_streaming.py:121`)가 완전히 같은 정보를 내고 있다. 중복 추가는 불필요 |
| ① 백엔드 「`_worker`의 `is_final` 타임스탬프」와 ② 백엔드 「Google STT 원본 응답 기록」(`services/v2/...py:160`) | **통합 → B1** | 위치가 동일. 버그 ①② 모두에 필요한 is_final 발생 횟수·텍스트 길이·timestamp를 한 곳에서 출력한다 |

**확정 로그 포인트: 프론트 9건(F1~F9), 백엔드 1건(B1), 합계 10건**

---

### 6.2 로그를 심을 대상

#### 프론트엔드(app1-frontend)

| ID | 파일:행 | 밝히려는 의문 | 로그 레벨 | 출력 내용 | 태그 | v1 비교용 |
|---|---|---|---|---|---|---|
| F1 | `src/components/features/engine1-viewer/engine1-viewer.tsx:266`(`execInitialSettings` 첫머리) 및 `:331`(`addRequestToQueue` 직전) | greeting이 큐에 쌓이기 전에 멈춰 있는지(분기 A·H) | INFO | `isFinishedInitialSettings`, `isStart`, `isInitialRequestSent`, `audioType`, `requestId`(`:331`) | `[VHV-INIT]` | 공통(stt_ver 비의존) |
| F2 | `src/components/features/engine1-viewer/engine1-viewer.tsx:157-173`(`handleVrmAnimation`의 각 guard 직후 및 guard 통과 후) | greeting을 큐에서 꺼낼 때 어느 guard에서 걸러지는지(분기 B) | INFO | `requestId`, `audioType`, guard 종류(`isHumanSpeaking` / `isWating` / `VH_SPEAKING` / `pass`) | `[VHV-ANIM]` | 공통 |
| F3 | `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:269`(`if (data.is_final)` 블록 첫머리) | 동일 턴 안에서 `is_final`이 몇 번 왔는지. v2의 누적 추가형 발생을 정량 기록 | INFO | 턴 내 연번(`isFinalCountRef`), `textLen`, `prevMessageLen`, `confidence`, `sttVersion` ※텍스트 본문은 **앞 50자만** | `[VTT-IS-FINAL]` | 양쪽 버전(v1 비교용) |
| F4 | `src/components/shared/sound-only-viewer/sound-only-viewer.tsx:90`(`playAudio` 입구), `:131`(prerecorded 분기 입구), `:138`(`fetchAudioBuffers` 완료 후), `:150`(`playAudioBuffers` 직전), `:165`(cleanup return 안) | greeting 음성이 실제로 재생 시작~종료까지 도달했는지. `controller.abort()`로 취소되었는지 | INFO | `audioType`, `bufferCount`, `aborted`(cleanup 시) | `[SOV]` | 공통 |
| F5 | `src/components/shared/vrm-viewer/vrm-viewer.tsx:48`(`useEffect` 안의 `if (isInitialized)` 분기) | VrmViewer 사용 시 `isInitialized=false`인 채로 request가 도착해 무시되고 있지 않은지(분기 C) | INFO | `isInitialized`, `requestId`, `audioType` | `[VRM]` | 공통 |
| F6a | `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:264`(`onSpeechStart?.(50)` 호출 직전) 및 `:298`(`onSpeechEnd?.()` 호출 직전) | `onSpeechStart` / `onSpeechEnd`가 is_final 경유로 몇 번 호출되었는지 | INFO | `isSpeakingBefore`(호출 전의 `isSpeakingRef.current`), `sttVersion` | `[VTT-CB]` | 양쪽 버전 |
| F6b | `src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx:346`(`onSpeechEndCallback`의 각 early return 직전) | `onSpeechEndCallback`이 걸러진 경로(`isStart=false` / `USER_SPEAKING`이 아닌 상태) 식별 | INFO | `currentState`, guard 종류 | `[IS-SCEND]` | 공통(v1/stt의 interview-screen.tsx 대응 위치에도 똑같이 추가) |
| F7 | `src/components/contents/interview-screen/hooks/use-enhanced-conversation-state-machine.hook.ts:59`(`console.log('🐸 ## Change state: ...')` 행) | state machine 전이의 ms 단위 타임스탬프와 전이 후 상태 | INFO | `ts`(`Date.now()`), `from`(currentState), `event`, `to`(newState 또는 `REJECTED`) | `[SM]` | 공통(state machine은 v1/v2 공통) |
| F8 | `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:644`(`startVoiceToText` 첫머리) 및 `:714`(`stopVoiceToText` 첫머리) | STT start/stop과 VH 발화 시작·종료의 대응 관계. 의도치 않은 이중 start/stop 검출 | INFO | `isProcessing`, `wsReadyState`, `sttVersion` | `[VTT-CTRL]` | 양쪽 버전 |
| F9 | `src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx:549`(`setCancelRequestId` 직전) — 기존 로그 확장 | 어느 타이밍에 취소가 발생하며, 그 시점의 상태와 메시지 내용 | INFO | `requestId`, `currentState`, `userVoiceMessage` 앞 50자 | `[INTERRUPT]` | v2만(v1에서는 USER_INTERRUPTS가 거의 발생하지 않음) |

#### 백엔드(app1-ai-backend)

| ID | 파일:행 | 밝히려는 의문 | 로그 레벨 | 출력 내용 | 태그 | v1 비교용 |
|---|---|---|---|---|---|---|
| B1 | `/code/app/services/v2/speech_recognition_streaming.py:154`(`for result in response.results:` 직후) | 동일 발화에서 `is_final=True`가 몇 번 발생했는지. 프론트 수신과의 시각 차이 | INFO | `is_final`, `transcript_len`(텍스트 본문은 출력하지 않음), `confidence`, `stability`(있으면), UTC 타임스탬프(ISO 형식) | `[STT-RESULT]` | v2만. v1 쪽(`app/services/speech_recognition_streaming.py`)에도 동등한 지점이 있지만, v1에서는 1발화에 1회인지 확인하는 것만이 목적이므로 이번 PR 범위 밖으로 하고, 필요하면 별도 PR에서 대응 |

---

#### §5.8의 사실을 반영한 보강(2026-06-12 추가)

§5.8에서 「v1/v2 STT WebSocket의 병행 가동(동일 클라이언트에서 나온 것으로 의심)」이 확인되었으므로, 다음을 필수로 한다.

- **F3 / F6a / F8 공통**: `useSpeechToText`의 hook이 마운트될 때마다 짧은 난수 `instanceId`를 생성해 각 로그에 포함한다(이중 마운트·이중 접속 검출)
- **F8**: 접속 대상 WS 경로(`wsPath`. 쿼리·토큰은 포함하지 않음)를 출력에 추가한다(v1 경로로의 폴백 검출)
- **B1**: api/v2의 WebSocket accept 시에 접속 ID(`conn_id`, uuid4 앞 8자리 등)를 발급해, 기존 `[STT-DEBUG] Client format:` 로그와 `[STT-RESULT]`의 모든 행에 포함한다(서비스 전체 로그에서 세션 분리)
- **F3의 출력 글자 수**: §6.2 표에는 「앞 50자」라고 되어 있지만, §6.3의 PII 방침에 따라 **앞 30자**로 통일한다

---

### 6.3 PII / 보안 배려

다음 정보는 로그에 출력하지 않는다.

| 정보 | 대응 | 대상 후보 |
|---|---|---|
| 발화 텍스트 본문 | 출력하지 않는다. 텍스트 길이(`textLen` / `prevMessageLen` / `transcript_len`)만 출력 | F3, B1 |
| 텍스트 앞부분(`slice(0, 50)` 상당) | F3·F9에서는 앞 50자를 출력하지만, PII(성명·연락처 등)가 포함되기 쉬운 첫 발화를 배려해 **앞 30자**로 좁힌다. 또한 운영 배포 전에 팀의 승인을 받을 것 | F3, F9 |
| 사용자 ID·세션 ID | 기존 로그에 포함되어 있으므로 추가 로그에는 불필요. 새로 추가하는 로그 포인트에서는 출력하지 않는다 | 전체 지점 |
| WebSocket URL·인증 토큰 | 출력하지 않는다 | F8 |
| `confidence` / `stability` | Google STT의 내부 점수이며 PII에는 해당하지 않음. 출력 가능 | F3, B1 |

**앞 30자 방침의 근거**: 버그 재현 시에는 greeting 직후의 첫 대답 등, 지원자 개인이 특정될 수 있는 발화 텍스트가 포함될 가능성이 있다. `transcript_len`과 `textLen`만으로 「is_final의 분열 횟수」 파악이 가능하므로, 텍스트 조각은 가능한 한 출력하지 않는다. 조사상 꼭 필요하다고 판단한 경우에는 그 시점에 사용자 승인을 받은 뒤 범위를 넓힐 것.

---

### 6.4 로그 포맷 통일 설계

#### 기본 방침

- 프론트는 기존 `logWithTime(tag, data)` 유틸리티를 사용한다(기존 `[VTT]` / `[VTT-DEBUG]` / `[STT-DEBUG]`에 맞춘 접두사 체계)
- 백엔드는 기존 `logger.info(...)`(Python 표준 logging)를 사용한다
- 프론트·백엔드의 시각 대조를 위해 프론트의 태그에 `ts` 필드를 항상 포함한다(`logWithTime`이 자동 부여하는 경우에는 그에 따른다. 수동 부여는 불필요)

#### 태그 체계(프론트)

| 태그 | 범위 | 대응하는 기존 태그 |
|---|---|---|
| `[VHV-INIT]` | greeting 큐 적재 경로 | 없음(신규) |
| `[VHV-ANIM]` | handleVrmAnimation guard | 없음(신규) |
| `[VTT-IS-FINAL]` | is_final 수신 | `[VTT-DEBUG] 最終結果処理中...`에 인접 |
| `[SOV]` | SoundOnlyViewer 재생 라이프사이클 | 없음(신규) |
| `[VRM]` | VrmViewer isInitialized guard | 없음(신규) |
| `[VTT-CB]` | onSpeechStart/End 호출 | `[VTT-DEBUG]` 계열에 인접 |
| `[IS-SCEND]` | onSpeechEndCallback early return | `[InterviewScreen]` 계열에 인접 |
| `[SM]` | state machine 전체 전이 | `🐸 ## Change state:`를 대체 |
| `[VTT-CTRL]` | startVoiceToText / stopVoiceToText | `[VTT] 音声認識を開始/停止します`에 인접 |
| `[INTERRUPT]` | cancelRequestId 설정 | `🐸 🐕🐕 set cancelRequestId`를 확장 |

#### 태그 체계(백엔드)

| 태그 | 기존 태그와의 관계 |
|---|---|
| `[STT-RESULT]` | `[STT-DEBUG]` 계열의 하위 카테고리로 신규 추가 |

#### 턴 식별을 위한 연번

버그 ②의 is_final 다중 발생 추적에 `isFinalCountRef`를 사용한다.

- `isFinalCountRef`는 `useRef(0)`으로 초기화하고, `is_final`을 수신할 때마다 증가시킨다
- `clearUserMessage()` 호출 시(`:740`)에 0으로 리셋한다(턴 구분)
- 로그 출력 형식: `[VTT-IS-FINAL] #N: textLen=M prevLen=P confidence=0.9xx sttVersion=v2`
- 백엔드 쪽 카운터는 불필요(프론트의 연번이 턴 내 is_final 순서를 보여 주면 충분)

#### 프론트·백엔드의 시각 대조

- 프론트: `logWithTime`은 `Date.now()` 기반의 로컬 시각을 출력한다. 운영 이용자의 브라우저 시계는 JST 기준
- 백엔드: `datetime.utcnow().isoformat()`으로 UTC를 출력
- 대조할 때는 JST → UTC 변환(-9h)을 하고, **프론트의 `[VTT-IS-FINAL] #N`과 백엔드의 `[STT-RESULT] is_final=True`의 시각 차이**를 확인한다(보통 < 100ms일 것이며, 이를 넘으면 네트워크 지연이나 stream 정체를 시사한다)

#### v1/v2 구분 출력

`sttVersion`을 각 로그 포인트에 포함한다. 이렇게 하면 v1/v2 비교를 하나의 콘솔 세션에서 할 수 있다. v1 전용·v2 전용 포인트는 위 6.2의 「v1 비교용」 열을 참조.

---

### 6.5 구현 단위 정리

#### PR-A: app1-frontend 로그 추가

**포함되는 로그 포인트**: F1, F2, F3, F4, F5, F6a, F6b, F7, F8, F9(합계 10개)

**주요 변경 파일**:

| 파일 | 변경 내용 |
|---|---|
| `src/components/features/engine1-viewer/engine1-viewer.tsx` | F1(`execInitialSettings` 첫머리·`:331`), F2(`handleVrmAnimation`의 각 분기) |
| `src/components/shared/sound-only-viewer/sound-only-viewer.tsx` | F4(`playAudio` 입구·fetch 완료·cleanup) |
| `src/components/shared/vrm-viewer/vrm-viewer.tsx` | F5(`isInitialized` 분기) |
| `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts` | F3(`is_final` 블록 첫머리: `isFinalCountRef` 추가), F6a(`onSpeechStart/End` 호출 전), F8(`startVoiceToText` / `stopVoiceToText` 첫머리) |
| `src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx` | F6b(`onSpeechEndCallback`의 early return 전), F9(`setCancelRequestId` 직전의 기존 로그 확장) |
| `src/components/contents/interview-screen/hooks/use-enhanced-conversation-state-machine.hook.ts` | F7(`console.log('🐸 ## Change state: ...')`를 `[SM]` 태그 + 타임스탬프 + 전이 후 상태로 교체) |
| `src/components/contents/interview-screen/v1/stt/interview-screen.tsx` | F6b에 대응하는 `onSpeechEndCallback`의 early return 로그(v1 경로 비교용) |

**주의**: `isFinalCountRef`는 `use-speech-to-text.hook.ts`의 호출원(`interview-screen-client.tsx`)이 아니라 hook 내부에 보관한다. hook이 `clearUserMessage`를 호출하는 곳(`:740`)에서 카운터를 리셋한다.

**로컬 검증 절차**:
1. `npm run dev`로 개발 서버를 기동
2. 브라우저 콘솔을 연 상태에서 `?stt_ver=v2`를 붙인 면접 URL에 접속
3. 면접 시작 직후에 다음 태그가 나오는 것을 확인:
   - `[VHV-INIT] execInitialSettings 시작`
   - `[VHV-INIT] greeting addRequestToQueue`
   - `[VHV-ANIM] handleVrmAnimation 통과 → setAnimationRequest`
   - `[SOV] playAudio 시작 audioType=prerecorded`
   - `[SOV] fetchAudioBuffers 완료 bufferCount=N`(N >= 1)
   - `[SOV] playAudioBuffers 호출`
4. 직접 발화해 `[VTT-IS-FINAL] #1:`이 나오는 것을 확인
5. 장문 발화 후에 `[VTT-IS-FINAL] #2:` 이후가 나오면 누적 추가형이 재현된 것
6. `[SM]` 로그에서 `USER_INTERRUPTS` 전이가 나오는지 확인

#### PR-B: app1-ai-backend 로그 추가

**포함되는 로그 포인트**: B1(합계 1개)

**주요 변경 파일**:

| 파일 | 변경 내용 |
|---|---|
| `app/services/v2/speech_recognition_streaming.py:154` | `for result in response.results:` 직후에 `logger.info("[STT-RESULT] ...")`를 추가. `datetime` 모듈의 import를 확인(기존에 없으면 추가) |

**로컬 검증 절차**:
1. 백엔드를 로컬에서 기동(`uvicorn app.main:app --reload`)
2. 프론트에서 v2 WebSocket에 접속해 발화
3. 콘솔에 `[STT-RESULT] is_final=True transcript_len=N`이 나오는 것을 확인
4. 단문 발화에서는 `#` 카운트(백엔드 쪽 카운터는 두지 않으며, is_final=True가 1행 나올 뿐)
5. 장문 발화에서는 `[STT-RESULT] is_final=True`가 여러 행 나오는 것을 확인

---

### 6.6 로그 회수 절차

#### 프론트엔드(브라우저 콘솔)

운영에서 재현할 때는 이용자(보고자)에게 다음을 요청한다.

1. Chrome DevTools → Console을 연 상태에서 면접을 실시
2. 면접 종료 후, 콘솔의 전체 로그를 「Copy all messages」 등으로 텍스트로 취득
3. 최소한 수집해야 할 태그: `[VHV-INIT]` / `[VHV-ANIM]` / `[SOV]` / `[VTT-IS-FINAL]` / `[VTT-CB]` / `[SM]` / `[VTT-CTRL]` / `[INTERRUPT]`
4. 취득한 로그를 `.claude/logs/YYYYMMDDHHMMSS_browser_console.txt`로 저장하고, 버그 조사 파일에 추가 기재한다

#### 백엔드(Cloud Run 로그)

기존 `fetch_logs.sh` 스크립트(`log-collection` 스킬)로 필터링 가능. 추가 태그는 `[STT-RESULT]`뿐.

```bash
# B1: STT is_final의 발생 횟수를 추출
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "<START_TIME>" "<END_TIME>" \
  'textPayload=~"\[STT-RESULT\]" AND textPayload=~"<session_id_or_user_id>"'
```

`[STT-RESULT]`는 기존 `[STT-DEBUG]`와 같은 접두사 체계에 속하므로, 기존 쿼리(`textPayload=~"\[STT-DEBUG\]"`)를 `"\[STT-"`로 넓히기만 하면 둘 다 취득할 수 있다.

---

### 6.7 후처리 계획

**원인 특정 후의 대응**:

| 로그 포인트 | 후처리 방침 | 남기는 경우의 이유 |
|---|---|---|
| F1 `[VHV-INIT]` | 원인 특정 후에 **삭제** | greeting 경로의 이상 상황은 수정으로 해소될 것으로 예상 |
| F2 `[VHV-ANIM]` | 원인 특정 후에 **삭제** | guard 발동 상세 로그는 평상시 운영에 불필요 |
| F3 `[VTT-IS-FINAL]` | **삭제** | is_final 연번은 수정 후에는 누적 추가형 발생이 억제되므로 의미를 잃는다 |
| F4 `[SOV]` | **삭제** | 재생 라이프사이클 상세 로그는 평상시 운영에 불필요 |
| F5 `[VRM]` | **삭제** | isInitialized guard는 보통 true라서 장황 |
| F6a `[VTT-CB]` | **삭제** | onSpeechStart/End 호출원의 상세 로그는 평상시 운영에 불필요 |
| F6b `[IS-SCEND]` | **삭제** | early return 추적 로그는 평상시 운영에 불필요 |
| F7 `[SM]` | **남김(단, 확장 내용만)** | 기존 `🐸 ## Change state:` 로그에 ms 타임스탬프와 전이 후 상태를 추가한 것. 타임스탬프가 붙은 state machine 로그는 평상시 운영에도 유용하므로, 확장판 형식을 정식 채택하는 것을 권장한다. 확인 후 판단 |
| F8 `[VTT-CTRL]` | **남김(기존 로그 확장)** | `startVoiceToText` / `stopVoiceToText`의 기존 로그에 `wsReadyState`와 `sttVersion`을 추가한 것. 접속 상태 가시화는 평상시 운영에도 유용 |
| F9 `[INTERRUPT]` | **남김(기존 로그 확장)** | 기존 `🐸 🐕🐕 set cancelRequestId` 로그에 state·userVoiceMessage 앞부분을 추가. 끼어들기 발생 기록은 평상시 운영에도 유용 |
| B1 `[STT-RESULT]` | 원인 특정 후에 **삭제** | is_final 연번 로그는 수정 후에는 불필요. 운영 로그량 증가(모든 is_final 이벤트를 기록)에 주의 |

**삭제 판단 타이밍**: Phase 2 로그 분석→원인 특정이 완료되고 수정 PR이 머지된 뒤에 삭제 PR을 별도로 작성한다. 삭제 대상은 위의 「삭제」 열에 해당하는 것. 「남김」에 해당하는 것은 fix PR과 동시에 정리하지 않고 리뷰 때 판단한다.

**log-collection 스킬의 증상 매핑 추가 필요 여부**: `[STT-RESULT]` 태그는 이번 조사 전용이므로 `log-collection/SKILL.md`의 증상 매핑에는 추가하지 않는다. `[STT-DEBUG]` 체계에 포함되므로 기존 매핑으로 대응 가능.
