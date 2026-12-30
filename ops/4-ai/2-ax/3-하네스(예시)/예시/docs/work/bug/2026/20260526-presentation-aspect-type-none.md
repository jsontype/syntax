# 케이스 면접(presentation)의 구두 발표 턴에서 500 에러 후 VH가 무응답이 됨

QA에서 「자신의 생각을 구두 발표」하는 장면에서 발화했더니, 프런트 쪽에서 `AxiosError: Request failed with status code 500`이 최대 재시도 횟수(attempt 3/3)까지 발생하고, 그 뒤 타임아웃까지 VH가 무응답인 채로 면접이 진행되지 않는 현상이 관측되었다. 백엔드 쪽 로그에서는 `POST /api/interview_response/`가 500을 반환하며, `'NoneType' object has no attribute 'startswith'` 예외가 `app/main.py:182 log_requests`를 거쳐 발생하고 있다.

- **발견일**: 2026-05-26
- **발견자**: 미제공
- **대상 PR**: 미제공
- **반영 대상 브랜치**: 미제공
- **환경**: development(QA 환경 / app2-development)
- **재현 URL**: `https://app.development.app2.app0-dev.example/?company_code=company6&job_code=company6-solution`
- **대상 기업**: company6 (`company6`) / 채용 공고 코드 `company6-solution`
- **디바이스**: 미제공
- **표시 에러/증상**:
  - 프런트 화면 쪽: `API request failed (attempt 3/3): AxiosError: Request failed with status code 500`(QA 시트 첨부 「사진 2번째 장」에 표시) / 그 후 면접 타임아웃까지 VH가 무응답
  - 백엔드 쪽 stack trace 말단: app1-ai-backend의 `app/services/virtual_human_service/aspects_manager/main.py:418`에서 `'NoneType' object has no attribute 'startswith'`(`POST /api/interview_response/`가 500을 반환)

---

## 1. QA 관점/기대값/실제 동작

### 1.1 QA 시트 행(원문)

QA 시트 행 중 사용자가 제시한 증상 기술 부분(원문):

> ② 「자신의 생각을 구두 발표」하는 장면에서 구두로 발표를 했을 때 API request failed (attempt 3/3): AxiosError: Request failed with status code 500 에러가 발생하고, 그 이후 시간 초과까지 아무 일도 일어나지 않게 되었습니다(사진 2번째 장 참조).

보충:
- QA 시트 행 번호: ②
- 반영 대상 브랜치·대상 PR·QA 확인 관점(환경/관점/URL 블록 원문): 미제공
- 첨부 자료: 본문에서 「사진 2번째 장」으로 참조되어 있으나, 실제 파일 경로·URL은 미제공

### 1.2 기대값과 실제 동작 비교

| | 기대값(QA 관점) | 실제 동작(QA에서 관측) |
|---|---|---|
| 결과 | 미제공(QA 관점 블록 원문이 미제공이라 QA가 명시한 기대값은 기록할 수 없음). 현상의 성질상 구두 발표에 대해 VH가 응답을 돌려주고 면접이 계속되기를 기대했을 것으로 추정되지만, QA 원문에 명시는 없음 | 프런트 쪽에서 `API request failed (attempt 3/3): AxiosError: Request failed with status code 500` 발생 |
| 표시/상태 | 미제공 | 위 에러 표시(QA 시트 첨부 「사진 2번째 장」 참조, 실제 이미지는 미제공) |
| 후속 동작 | 미제공 | 「그 이후 시간 초과까지 아무 일도 일어나지 않게 되었습니다」(타임아웃까지 VH 무응답, 면접 진행 정지) |

---

## 2. 재현 절차·재현성

### 2.1 재현 절차

QA가 제공한 범위에서 확정된 절차(그 이상의 단계는 미제공):

1. 재현 URL `https://app.development.app2.app0-dev.example/?company_code=company6&job_code=company6-solution`에 접속
2. 케이스 면접(presentation 섹션)에 도달
3. 「자신의 생각을 구두 발표」하는 장면에서 구두 발표를 한다
4. → 프런트 쪽에서 `API request failed (attempt 3/3): AxiosError: Request failed with status code 500` 발생
5. → 그 후 타임아웃까지 VH가 무응답

### 2.2 재현성·커버리지

| 시도 조건 | 결과 |
|---|---|
| development 환경 / 기업 코드 `company6` / 채용 공고 코드 `company6-solution` / presentation 섹션 구두 발표 턴 | ❌(QA에서 재현) |
| 같은 절차로의 재현 횟수(몇 번 중 몇 번) | 미제공 |
| PC / Chrome | 미제공 |
| 모바일 / iOS Safari | 미제공 |
| 모바일 / Android Chrome | 미제공 |
| 다른 기업 코드 | 미제공 |
| 쿼리 파라미터 차이 | 미제공 |

### 2.3 첨부 자료

- 동영상: 미제공
- 스크린샷: QA 시트 본문에 「사진 2번째 장」이라는 참조 있음. 실제 파일 경로/URL은 미제공
- 브라우저 콘솔 로그: 미제공(QA 시트 본문의 "API request failed (attempt 3/3): AxiosError: Request failed with status code 500" 문구만)
- 백엔드 로그(사용자가 제공한 발췌, development 환경):

  발생 시각: 2026-05-26T06:25:34Z ~ 06:25:35Z

  요청 ID: `c7d22075-cf3e-4e55-aa91-e7bfd0d0f3b1`(1번째), `f8317f60-dfd1-48be-aa96-ec34cde16082`(2번째)

  ```
  ERROR 2026-05-26T06:25:34.106357Z Unexpected error: c7d22075-cf3e-4e55-aa91-e7bfd0d0f3b1 'NoneType' object has no attribute 'startswith'
  ...
  File "/code/app/main.py", line 182, in log_requests
      response: Response = await call_next(request)
  ...
  DEFAULT 2026-05-26T06:25:34.106494Z INFO: 169.254.169.126:42194 - "POST /api/interview_response/ HTTP/1.1" 500 Internal Server Error
  ```

  에러 직전 로그(2번째 요청):

  ```
  INFO interview_response params: 2 네 음 마케팅에서 제가 생각하고 있는 것은...(음성 텍스트)... 2 False
  INFO CompetencyManager: 모델명 = gpt-4o-mini-2024-07-18, 온도 = 0
  INFO VirtualHumanService: 모델명 = gpt-4o-mini-2024-07-18, 온도 = 0.7
  INFO EvaluatingQualityOfDialogue: 모델명 = gpt-4o-mini-2024-07-18, 온도 = 0
  INFO preprocess_interview_context START: turn=2, num_total_turns=2, section=presentation, status=presentation, sub_status=start
  INFO _update_status: SUB_STATUS_START branch
  INFO _update_status: calling _increment_turns (before: 2)
  INFO _update_status: _increment_turns completed (after: 3)
  INFO _update_status COMPLETED: section=presentation, status=presentation, sub_status=ing, num_total_turns=3, num_turns_each_part=1
  INFO preprocess_interview_context COMPLETED: num_total_turns=3
  INFO 섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다
  ERROR Unexpected error: ... 'NoneType' object has no attribute 'startswith'
  ```

  백엔드 쪽 stack trace 말단: `app/services/virtual_human_service/aspects_manager/main.py:418`(사용자 제시 정보)

---

## 관련 정보

- **같은 에러 문구·같은 call stack의 과거 사례 있음**: [`docs/work/bug/2026/20260422-aspect-type-none-startswith.md`](./20260422-aspect-type-none-startswith.md)
  - 이 파일은 2026-05-26에 QA를 시작점으로 독립적으로 새로 등록한 것이며, 위 과거 파일과 동일한지·근본 원인이 같은지는 Phase 1에서 판단하지 않는다(가설 수립·유사 사례 대조는 code-researcher의 역할). 사실로서 「같은 에러 문구(`'NoneType' object has no attribute 'startswith'`)」「같은 "애스펙트 타입 「None」" 로그 출력」「presentation 섹션」이라는 공통점이 관측되었다는 것만 기록한다.

- **관련 리포지토리**:
  - 프런트엔드: `/Users/dev1/work/app1-frontend`(이 파일의 배치 위치)
  - 백엔드: `/Users/dev1/work/app1-ai-backend`(stack trace 말단이 있는 리포지토리)

---

## 3. 로그 집약

- **프로젝트**: `app2-development`
- **서비스**: `api-app2-development`(Cloud Run, asia-northeast1)
- **리비전**: `api-app2-development-00882-wtt`(생성 2026-05-25T05:29:16Z, 24.9시간 뒤 에러 발생)
- **에러 문구**: `'NoneType' object has no attribute 'startswith'`
- **발생일**: 2026-05-26(최근 30일 동안 다른 날짜 없음. 당일 9건뿐)
- **총건수(당일)**: 9건
- **발생 시간대(UTC)**:

| # | 시각(UTC) | JST 환산 | 건수 | request_id(앞부분) | user_id | session_id |
|---|---|---|---|---|---|---|
| 세션 A-1 | 05:55:28, 29, 30 | 14:55:28-30 | 3 | `002ed66e` / `6332662f` / `cbbf5048` | `9df0fb30-efd1-40a1-a3dd-fceeab1ab837` | `734a1cd2-c13d-410a-a901-e58fb1bae867` |
| 세션 A-2 | 05:56:19, 21, 22 | 14:56:19-22 | 3 | `ff66ad60` / `aacb5ebc` / `307f95f6` | `9df0fb30-efd1-40a1-a3dd-fceeab1ab837` | `734a1cd2-c13d-410a-a901-e58fb1bae867` |
| 세션 B | 06:25:32, 34, 35 | 15:25:32-35 | 3 | `1d418e32` / `4b4f1789` / `06b7f567` | `6e9dbf75-3353-4a61-a729-493b44dae2b1` | `1b9faecd-e193-4075-a960-38dcd1bb736e` |

- **발생 패턴**: 각 그룹 모두 1초 간격으로 3회 연속(재시도 가능성)
- **영향 엔드포인트**: `POST /api/interview_response/`(`interview_response.py:196`의 `index` 함수)
- **에러 위치**: `app/services/virtual_human_service/aspects_manager/main.py:500` — `aspect_type.startswith("custom/")` 호출 시 `aspect_type`이 `None`

### 3.1 공통 조건(전체 9건)

로그에서 읽어 낼 수 있는 공통 사항:

| 항목 | 값 |
|---|---|
| 에러 시 section | `presentation` |
| 에러 시 status | `presentation` |
| 에러 시 sub_status | `start` |
| `special_request_check` | `repetition=False, silence=False, unclear=False` |
| 직전 출력 | `섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다` |
| `job_id` | `6d20bffe-2e3e-4ee6-a30a-f77ff8605699`(두 세션 공통) |
| `[ConfigResolver]` 출력 | `해결 소스=YAML 직접 읽기 (DB 레코드 없음 또는 job_id 미지정)`(두 세션의 첫 interview_response에서 출현) |
| `question_group_id`(집계 시) | `company6-case-interview-solution`(두 세션 공통) |
| `prompt_version`(집계 후 interview-question-guides/options/ 호출) | `company6-solution`(두 세션 공통, `scene_type=custom`) |
| 모델 | `gpt-4o-mini-2024-07-18, 온도 = 0.7`(VirtualHumanService) |

### 3.2 Stack trace(call stack)

```
interview_response.py:196          index
  └─ dialogue_manager.py:284       get_interview_response
       └─ virtual_human_service/main.py:456   generate_response
            └─ virtual_human_service/main.py:1279  _set_interviewer_response_kwargs
                 └─ aspects_manager/main.py:96  wrapper
                      └─ aspects_manager/main.py:500  _get_aspects_from_type  ← AttributeError
```

**과거 사례 `20260422-aspect-type-none-startswith.md`와의 차이(사실만·해석 없음)**:

| 항목 | 2026-04-22 (과거) | 2026-05-26 (이번 건) |
|---|---|---|
| 경로(VHS 내 entry) | `generate_silence_response` → `_generate_easier_response` → `_create_interview_response` → `_create_llm_for_chain` → `_build_interviewer_response_schema` → `get_all_aspects` | `generate_response` → `_set_interviewer_response_kwargs` → `get_aspects_prompts_kwargs` |
| `aspects_manager/main.py` 행 번호 | `:418` | `:500` |
| `aspects_manager/main.py` wrapper 행 번호 | `:102` | `:96` |
| `interview_response.py` 행 번호 | `:144` | `:196` |
| `dialogue_manager.py` 행 번호 | `:274` | `:284` |
| `special_request_check.silence` | `True`(침묵 텍스트 `...。`) | `False`(실제 발화 있음) |
| section | `greeting` / `greeting_part_time` / `audio_check_name` | `presentation`(전체 9건) |
| 환경 | production (`api-entry-interview-production`) | development (`api-app2-development`) |
| 「애스펙트 타입 『None』」 로그 | 출력 있음 | 출력 있음 |
| `'NoneType' object has no attribute 'startswith'` | 동일 문구 | 동일 문구 |

---

## 4. 타임라인

### 4.1 참조한 로그 소스

- **증상 카테고리**: 면접 중 VH가 응답하지 않음·지연(500 에러로 인한 무응답)
- **수집 카테고리**: `api`
- **ENV_KEY**: `app2-dev`(고정) / project_id: `app2-development`

### 4.2 사용한 쿼리

```bash
# 1. 인시던트 시각 전후의 컨텍스트(±5~10분)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev \
  "2026-05-26T06:20:00+00:00" "2026-05-26T06:35:00+00:00"

# 2. 당일 전체의 NoneType.startswith 발생 건수(같은 종류의 에러 전수)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev \
  "2026-05-26T00:00:00+00:00" "2026-05-26T23:59:59+00:00" \
  'textPayload=~"NoneType.*startswith"'

# 3. 최근 30일의 같은 종류 에러 유무 확인
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev \
  "2026-04-26T00:00:00+00:00" "2026-05-27T00:00:00+00:00" \
  'textPayload=~"NoneType.*startswith"'

# 4. interview-question-guides/options/에서 prompt_version 특정
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev \
  "2026-05-26T00:00:00+00:00" "2026-05-26T23:59:59+00:00" \
  'textPayload=~"interview-question-guides"'

# 5. 다른 한 세션(세션 A) 전후의 컨텍스트
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev \
  "2026-05-26T05:50:00+00:00" "2026-05-26T06:00:00+00:00"

# 6. 리비전 정보
gcloud run revisions list --service=api-app2-development --region=asia-northeast1 \
  --project=app2-development --limit=10
```

### 4.3 원본 로그 파일(무가공)

신규 수집(캐시 없음):

| 파일 | 건수 | 범위 |
|---|---|---|
| `.claude/logs/20260526154429_app2-dev_api.json` | 283 | 06:20:00〜06:35:00 UTC |
| `.claude/logs/20260526155434_app2-dev_api.json` | 9 | 당일 `NoneType.*startswith` 전체 |
| `.claude/logs/20260526155453_app2-dev_api.json` | 9 | 최근 30일 `NoneType.*startswith`(전부 5/26뿐) |
| `.claude/logs/20260526155520_app2-dev_api.json` | 20 | 당일 `interview-question-guides` 전체 |
| `.claude/logs/20260526155634_app2-dev_api.json` | 1000 | 05:50:00~06:00:00 UTC(상한 도달) |

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장. 아래 §4.4~4.5는 이번 버그와 관련된 엔트리만 추출·정리한 것.

### 4.4 추출 타임라인: 세션 B(사용자 보고 현상)

**추출 기준**:
- `user_id=6e9dbf75-3353-4a61-a729-493b44dae2b1` 또는 `session_id=1b9faecd-e193-4075-a960-38dcd1bb736e`를 포함하는 엔트리
- 시각 범위: 2026-05-26T06:24:33~06:26:17
- 노이즈 제외: tokenize_text의 health 계열 소형 요청, azure 인증의 상세 헤더 로그

**건수**: 원본 로그 283건 → 추출 약 40건

| 시각 (UTC) | JST | 소스 | severity | 이벤트 | 비고 |
|---|---|---|---|---|---|
| 06:24:33.851 | 15:24:33 | BE | INFO | Request `c7f3f6b4` POST `/api/interview_response/` | request_index=0, 최초 |
| 06:24:33.853 | 15:24:33 | BE | INFO | `interview_response params: 0 오늘 잘 부탁드립니다. ○○대학의 지원자 A입니다 0 False` | turn=0, reset=False, applicantText=자기소개 |
| 06:24:33.922 | 15:24:33 | BE | INFO | `[ConfigResolver] 해결 소스=YAML 직접 읽기 (DB 레코드 없음 또는 job_id 미지정): job_id=6d20bffe-2e3e-4ee6-a30a-f77ff8605699` | **설정 해결 소스: YAML 직접 읽기** |
| 06:24:33.965 | 15:24:33 | BE | INFO | `preprocess_interview_context START: turn=0, section=initial, status=initial, sub_status=start` | 최초 컨텍스트 |
| 06:24:33.966 | 15:24:33 | BE | INFO | `special_request_check: repetition=False, silence=False, unclear=False` | |
| 06:24:33.968 | 15:24:33 | BE | INFO | `_update_status COMPLETED: section=greeting, status=greeting, sub_status=start, num_total_turns=1` | initial → greeting 전이 |
| 06:24:33.969 | 15:24:33 | BE | INFO | `시각 기반 인사말: 현재 시각(JST)=2026-05-26 15:24:33, 시=15` | |
| 06:24:33.972 | 15:24:33 | BE | INFO | `Response time of interview_response 0: 0.12 seconds` | |
| 06:24:33.972 | 15:24:33 | BE | INFO | `interview_response params response: user_id=fa3b1877-..., request_index=0, post_section=greeting, post_sub_status=start, is_finished=False` | |
| 06:24:33.976 | 15:24:33 | BE | INFO | `Response: c7f3f6b4 200` POST `/api/interview_response/` 200 OK | 정상 응답 |
| 06:25:01.627 | 15:25:01 | BE | INFO | Request `2befe26e` POST `/api/interview_response/` | request_index=1(2번째) |
| 06:25:01.629 | 15:25:01 | BE | INFO | `interview_response params: 1 어 오늘 아무쪼록 잘 부탁드리겠습니다 전기권의 지원자 A입니다 1 False` | turn=1, reset=False |
| 06:25:01.643 | 15:25:01 | BE | INFO | `preprocess_interview_context START: turn=1, section=greeting, status=greeting, sub_status=start` | |
| 06:25:01.645 | 15:25:01 | BE | INFO | `special_request_check: silence=False` | |
| 06:25:01.647 | 15:25:01 | BE | INFO | `_update_status COMPLETED: section=presentation, status=presentation, sub_status=start, num_total_turns=2` | greeting → **presentation 전이** |
| 06:25:03.130 | 15:25:03 | BE | INFO | `[PERFORMANCE] LLM call: chain=0.01 sec, invoke=1.47 sec, prompt_key=presentation_start` | presentation_start 프롬프트 사용, LLM 정상 응답 |
| 06:25:03.132 | 15:25:03 | BE | INFO | `interview_response params response: request_index=1, post_section=presentation, post_sub_status=start` | |
| 06:25:03.135 | 15:25:03 | BE | INFO | `Response: 2befe26e 200` | 정상 응답 |
| 06:25:03.213 | 15:25:03 | BE | INFO | Request `3aace593` POST `/api/synthesize_speech/` | 텍스트 「지원자 A 님, 그럼 프레젠테이션을 시작해 주시겠습니까?」 |
| 06:25:03.943 | 15:25:03 | BE | INFO | `Response: 3aace593 200` | 음성 합성 200 OK |
| 06:25:32.845 | 15:25:32 | BE | INFO | Request `1d418e32` POST `/api/interview_response/` | **1번째 재시도**(request_index=2) |
| 06:25:32.847 | 15:25:32 | BE | INFO | `interview_response params: 2 네 음 마케팅에서 제가 생각하고 있는 것은...(프레젠테이션 답변 본문) 2 False` | turn=2, reset=False, applicantText=실제 발화 |
| 06:25:32.860 | 15:25:32 | BE | INFO | `preprocess_interview_context START: turn=2, num_total_turns=2, section=presentation, status=presentation, sub_status=start` | |
| 06:25:32.865 | 15:25:32 | BE | INFO | `special_request_check: repetition=False, silence=False, unclear=False` | **silence=False(침묵이 아님)** |
| 06:25:32.870 | 15:25:32 | BE | INFO | `_update_status COMPLETED: section=presentation, status=presentation, sub_status=ing, num_total_turns=3` | sub_status: start → ing |
| 06:25:32.875 | 15:25:32 | BE | INFO | `섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다` | **aspect_type=None임을 확인** |
| 06:25:32.887 | 15:25:32 | BE | ERROR | `Unexpected error: 1d418e32 'NoneType' object has no attribute 'startswith'` | stack trace 말단 `aspects_manager/main.py:500` |
| 06:25:32.887 | 15:25:32 | BE | INFO | `POST /api/interview_response/ HTTP/1.1 500 Internal Server Error` | 500 응답 |
| 06:25:34.065 | 15:25:34 | BE | INFO | Request `4b4f1789` POST `/api/interview_response/` | **2번째 재시도**(이전부터 1.22초 뒤) |
| 06:25:34.067 | 15:25:34 | BE | INFO | `interview_response params: 2 네 음 마케팅에서... 2 False` | 동일한 applicantText |
| 06:25:34.098 | 15:25:34 | BE | INFO | `섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다` | |
| 06:25:34.106 | 15:25:34 | BE | ERROR | `Unexpected error: 4b4f1789 'NoneType' object has no attribute 'startswith'` | 동일한 stack trace |
| 06:25:34.106 | 15:25:34 | BE | INFO | `POST /api/interview_response/ HTTP/1.1 500 Internal Server Error` | |
| 06:25:35.300 | 15:25:35 | BE | INFO | Request `06b7f567` POST `/api/interview_response/` | **3번째 재시도**(이전부터 1.23초 뒤) |
| 06:25:35.303 | 15:25:35 | BE | INFO | `interview_response params: 2 네 음 마케팅에서... 2 False` | |
| 06:25:35.329 | 15:25:35 | BE | INFO | `섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다` | |
| 06:25:35.336 | 15:25:35 | BE | ERROR | `Unexpected error: 06b7f567 'NoneType' object has no attribute 'startswith'` | 동일한 stack trace |
| 06:25:35.336 | 15:25:35 | BE | INFO | `POST /api/interview_response/ HTTP/1.1 500 Internal Server Error` | 3번째에서 중단 |
| 06:25:35.887 | 15:25:35 | BE | INFO | Request `b8e3f369` **GET** `/api/interview_response/` → 405 Method Not Allowed | 무관/불명의 GET |
| (약 23초의 공백 — 타임아웃까지 프런트는 무응답 상태) |  |  |  |  |  |
| 06:25:58.690 | 15:25:58 | BE | INFO | Request `b070efb9` POST `/api/feedback_report/generate/` | **집계 단계 시작**(타임아웃 후 프런트가 집계로 넘어갔을 가능성) |
| 06:25:58.692 | 15:25:58 | BE | INFO | `[PERFORMANCE] API Starting feedback report generation - user_id: fa3b1877-..., session_id: e8d727e6-...` | |
| 06:25:58.698 | 15:25:58 | BE | INFO | Request `ae988828` POST `/api/interview_summary/` | |
| 06:25:58.709 | 15:25:58 | BE | INFO | Request `118dd37e` POST `/api/quality-monitor/quality/` | |
| 06:25:58.749 | 15:25:58 | BE | INFO | Request `179a204f` POST `/api/applicant_summary/applicant-summary/` | |
| 06:25:58.753 | 15:25:58 | BE | INFO | `Creating applicant summary for user_id=fa3b1877-..., question_group_id=company6-case-interview-solution, version=v1` | **question_group_id 판명** |
| 06:26:01.572 | 15:26:01 | BE | INFO | GET `/v1/interview-question-guides/options/?scene_type=custom&prompt_version=company6-solution` 200 OK | **prompt_version 판명(scene_type=custom)** |
| 06:26:03.754 | 15:26:03 | BE | INFO | GET 위와 동일 200 OK | |
| 06:26:08.137 | 15:26:08 | BE | INFO | GET 위와 동일 200 OK | |
| 06:26:09.082 | 15:26:09 | BE | INFO | `[PERFORMANCE] API Response time of feedback_report/generate session_id e8d727e6-...: 10.39 seconds` | |
| 06:26:17.099 | 15:26:17 | BE | INFO | `[PERFORMANCE] Interview summary completed - session_id: e8d727e6-..., report_id: 13264, DB: 0.04 sec, Total: 18.39 sec` | report_id=13264 |

### 4.5 추출 타임라인: 세션 A(같은 날의 다른 에러 세션, 참고)

**추출 기준**:
- `user_id=6246813b-...` 또는 `session_id=fb335b83-...`를 포함하는 엔트리
- 시각 범위: 2026-05-26T05:54:10~05:56:55

**건수**: 원본 로그 1000건 → 추출 약 30건

| 시각 (UTC) | JST | 소스 | severity | 이벤트 | 비고 |
|---|---|---|---|---|---|
| 05:54:10.090 | 14:54:10 | BE | INFO | `interview_response params: 0 오늘 잘 부탁드립니다. 아오조라대학의 아오조라 타로입니다 0 False` | request_index=0, 테스트 이름 「아오조라 타로」 |
| 05:54:10.119 | 14:54:10 | BE | INFO | `[ConfigResolver] 해결 소스=YAML 직접 읽기 (DB 레코드 없음 또는 job_id 미지정): job_id=6d20bffe-2e3e-4ee6-a30a-f77ff8605699` | **동일한 job_id** |
| 05:54:10.171 | 14:54:10 | BE | INFO | `request_index=0, post_section=greeting, post_sub_status=start` | 200 OK |
| 05:54:38.895 | 14:54:38 | BE | INFO | `interview_response params: 1 아오조라대학에서 온 아오조라 타로라고 합니다 1 False` | |
| 05:54:40.536 | 14:54:40 | BE | INFO | `request_index=1, post_section=presentation, post_sub_status=start` | 200 OK, greeting → presentation 전이 |
| 05:54:45.587 | 14:54:45 | BE | INFO | `interview_response params: 2 ...오늘 면접 기회를 주셔서 감사합니다... 1 True` | **reset=True** |
| 05:54:46.581 | 14:54:46 | BE | INFO | `request_index=2, post_section=presentation, post_sub_status=start` | 200 OK |
| 05:55:28.573 | 14:55:28 | BE | INFO | Request `002ed66e` POST `/api/interview_response/` | **1번째 재시도**(세션 A-1) |
| 05:55:28.576 | 14:55:28 | BE | INFO | `interview_response params: 3 네 저로서는 역시 신상품 개발을 진행하면서...(프레젠테이션 본문) 2 False` | turn=3, requestIndex=2, reset=False |
| 05:55:28.605 | 14:55:28 | BE | INFO | `섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다` | |
| 05:55:28.638 | 14:55:28 | BE | ERROR | `Unexpected error: 002ed66e 'NoneType' object has no attribute 'startswith'` | 500 |
| 05:55:29.767 | 14:55:29 | BE | INFO | Request `6332662f` POST `/api/interview_response/` | **2번째 재시도**(1.17s 후) |
| 05:55:29.798 | 14:55:29 | BE | INFO | `섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다` | |
| 05:55:29.811 | 14:55:29 | BE | ERROR | `Unexpected error: 6332662f 'NoneType' object has no attribute 'startswith'` | 500 |
| 05:55:30.928 | 14:55:30 | BE | INFO | Request `cbbf5048` POST `/api/interview_response/` | **3번째 재시도**(1.16s 후) |
| 05:55:30.961 | 14:55:30 | BE | INFO | `섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다` | |
| 05:55:30.973 | 14:55:30 | BE | ERROR | `Unexpected error: cbbf5048 'NoneType' object has no attribute 'startswith'` | 500, 1번째 재시도 묶음(3건) 중단 |
| 05:56:19.820 | 14:56:19 | BE | INFO | Request `ff66ad60` POST `/api/interview_response/` | **재시도 1번째**(이전 묶음부터 약 49초 뒤) |
| 05:56:19.822 | 14:56:19 | BE | INFO | `interview_response params: 3 네 저로서는 역시...(반각 공백 포함) 2 True` | **reset=True**, 텍스트가 반각 공백이 들어간 것으로 변화 |
| 05:56:19.850 | 14:56:19 | BE | INFO | `섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다` | |
| 05:56:19.858 | 14:56:19 | BE | ERROR | `Unexpected error: ff66ad60 ...` | 500 |
| 05:56:20.982 | 14:56:20 | BE | INFO | Request `aacb5ebc` POST `/api/interview_response/` | 재시도 2번째(1.16s 후) |
| 05:56:21.013 | 14:56:21 | BE | INFO | `섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다` | |
| 05:56:21.021 | 14:56:21 | BE | ERROR | `Unexpected error: aacb5ebc ...` | 500 |
| 05:56:22.152 | 14:56:22 | BE | INFO | Request `307f95f6` POST `/api/interview_response/` | 재시도 3번째(1.17s 후) |
| 05:56:22.183 | 14:56:22 | BE | INFO | `섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다` | |
| 05:56:22.190 | 14:56:22 | BE | ERROR | `Unexpected error: 307f95f6 ...` | 500, 2번째 재시도 묶음(3건) 중단 |
| 05:56:33.206 | 14:56:33 | BE | INFO | `get_session_data_from_gcs: transcriptions/user_id=6246813b-.../...-fb335b83-...-dialogue_text_log.json` | 집계 단계 시작 |
| 05:56:33.385 | 14:56:33 | BE | INFO | `Creating applicant summary for user_id=6246813b-..., question_group_id=company6-case-interview-solution, version=v1` | **동일한 question_group_id** |
| 05:56:55.880 | 14:56:55 | BE | INFO | GET `/v1/interview-question-guides/options/?scene_type=custom&prompt_version=company6-solution` 200 OK | **동일한 prompt_version** |

### 4.6 세션 A / 세션 B 공통점(사실만)

| 항목 | 세션 A | 세션 B |
|---|---|---|
| job_id | `6d20bffe-2e3e-4ee6-a30a-f77ff8605699` | `6d20bffe-2e3e-4ee6-a30a-f77ff8605699`(**동일**) |
| ConfigResolver 출력 | `해결 소스=YAML 직접 읽기 (DB 레코드 없음 또는 job_id 미지정)` | 위와 같음(**동일**) |
| question_group_id(집계 시) | `company6-case-interview-solution` | `company6-case-interview-solution`(**동일**) |
| prompt_version(집계 후 options API) | `company6-solution` | `company6-solution`(**동일**) |
| scene_type | `custom` | `custom`(**동일**) |
| 에러 직전의 section / status / sub_status | `presentation` / `presentation` / `start` → `ing` | 위와 같음(**동일**) |
| 에러 시 `aspect_type` | `None`(로그에 명시) | 위와 같음(**동일**) |
| 직전 LLM 프롬프트 키 | (해당 엔트리 없음, 에러는 LLM 호출 전에 발생) | 1번째 정상 응답 시에는 `presentation_start`(재시도 시에는 에러로 미도달) |
| applicantText 종류 | 실제 발화(프레젠테이션 답변 본문) | 실제 발화(프레젠테이션 답변 본문) |
| silence 플래그 | False | False |
| reset 플래그 | A-1: False, A-2: True | False |
| 3회 연속 재시도 간격 | 약 1.16~1.17초 | 약 1.22~1.23초 |
| 재시도 후의 종결 | 집계 단계로 전이(FeedbackReport 생성) | 집계 단계로 전이(report_id=13264 생성) |

### 4.7 배포 정보

**리비전 이력(최근 10건, `api-app2-development`)**

| 리비전명 | 생성 일시 (UTC) | STATUS |
|---|---|---|
| api-app2-development-00882-wtt | 2026-05-25T05:29:16Z | True ← **에러 발생 리비전** |
| api-app2-development-00881-dz8 | 2026-05-25T04:15:12Z | True |
| api-app2-development-00880-cj5 | 2026-05-22T22:16:28Z | True |
| api-app2-development-00879-99j | 2026-05-22T11:51:17Z | True |
| api-app2-development-00878-jr4 | 2026-05-22T11:12:28Z | True |
| api-app2-development-00877-c9c | 2026-05-22T10:10:50Z | True |
| api-app2-development-00876-7ld | 2026-05-22T07:19:28Z | True |
| api-app2-development-00875-nwp | 2026-05-22T03:46:28Z | True |
| api-app2-development-00874-2jl | 2026-05-21T01:27:31Z | True |
| api-app2-development-00873-5pz | 2026-05-20T09:58:52Z | True |

**에러 발생 리비전**: `api-app2-development-00882-wtt`  
(전체 9건의 에러 로그에서 `resource.labels.revision_name = api-app2-development-00882-wtt`를 확인)

**배포 타임라인**:

| 시각 (UTC) | 이벤트 |
|---|---|
| 2026-05-25T05:29:16Z | 리비전 `00882-wtt` 생성(배포) |
| 2026-05-26T05:55:28Z | 최초 에러 발생(배포 약 24.4시간 후, 세션 A-1) |
| 2026-05-26T05:56:19Z | 2번째 에러 묶음(세션 A-2, 약 50초 후) |
| 2026-05-26T06:25:32Z | 3번째 에러 묶음(세션 B, 최초 에러로부터 약 30분 후, 사용자 보고 현상) |

### 4.8 시퀀스 다이어그램(세션 B / 대표 케이스)

```mermaid
sequenceDiagram
    autonumber
    participant FE as Frontend (QA)
    participant BE as api-app2-development
    participant LLM as OpenAI (gpt-4o-mini)
    participant Azure as Speech Studio

    Note over FE,BE: 15:24:33 — 최초 인사 턴
    FE->>BE: POST /api/interview_response/<br/>(turn=0, section=initial)
    BE->>BE: ConfigResolver: YAML 직접 읽기 (job_id=885d7ac4)
    BE->>BE: section: initial → greeting
    BE-->>FE: 200 OK (post_section=greeting)

    Note over FE,BE: 15:25:01 — 2번째 턴(자기소개)
    FE->>BE: POST /api/interview_response/<br/>(turn=1, section=greeting)
    BE->>BE: section: greeting → presentation (sub_status=start)
    BE->>LLM: prompt_key=presentation_start
    LLM-->>BE: 200 (1.47s)
    BE-->>FE: 200 OK (post_section=presentation)
    BE->>Azure: synthesize_speech("프레젠테이션을 시작해...")
    Azure-->>BE: audio data
    BE-->>FE: 200 (synthesize_speech)

    Note over FE,BE: 15:25:32 — 3번째 턴(프레젠테이션 답변)
    FE->>BE: POST /api/interview_response/ (req 1d418e32)<br/>(turn=2, section=presentation, sub_status=start)
    BE->>BE: special_request_check: silence=False
    BE->>BE: _update_status: sub_status start → ing (num_total_turns=3)
    BE->>BE: aspects_manager: aspect_type=None
    BE-->>FE: 500 Internal Server Error<br/>(AttributeError: NoneType.startswith)

    Note over FE,BE: 1.22s 후 — 재시도 2/3
    FE->>BE: POST /api/interview_response/ (req 4b4f1789)
    BE->>BE: aspect_type=None
    BE-->>FE: 500

    Note over FE,BE: 1.23s 후 — 재시도 3/3
    FE->>BE: POST /api/interview_response/ (req 06b7f567)
    BE->>BE: aspect_type=None
    BE-->>FE: 500 (중단)

    Note over FE,BE: ~23s 무응답 (프런트 타임아웃 대기)

    Note over FE,BE: 15:25:58 — 집계 단계로 전이
    FE->>BE: POST /api/feedback_report/generate/
    FE->>BE: POST /api/interview_summary/
    FE->>BE: POST /api/quality-monitor/quality/
    FE->>BE: POST /api/applicant_summary/...<br/>(question_group_id=company6-case-interview-solution)
    FE->>BE: GET /v1/interview-question-guides/options/<br/>?scene_type=custom&prompt_version=company6-solution
    BE-->>FE: 200
```

---

## 확정 사실(Phase 2 시점)

로그·사용자 제공 정보로 뒷받침이 확보된 사실만:

1. **같은 날 2026-05-26에 같은 종류의 에러 `'NoneType' object has no attribute 'startswith'`가 9건 발생**. 최근 30일에는 2026-05-26뿐.
2. 에러는 **3개 묶음의 3회 연속 재시도**로 발생(세션 A-1: 05:55:28-30, 세션 A-2: 05:56:19-22, 세션 B: 06:25:32-35). 재시도 간격은 약 1.16~1.23초.
3. 전체 9건이 **`POST /api/interview_response/`**에 대한 500 응답.
4. 전체 9건에서 직전에 **`섹션 「presentation」의 애스펙트 타입 「None」을 취득했습니다`**가 로그에 출력되었다.
5. 전체 9건의 stack trace 말단은 **`app/services/virtual_human_service/aspects_manager/main.py:500`의 `aspect_type.startswith("custom/")`**.
6. 에러 시 상태는 전 건 **section=presentation, status=presentation, sub_status=start(직후 `ing`로 갱신)**.
7. 에러 시의 `special_request_check.silence`는 **False**(실제 발화 입력 시 발생).
8. 2개 세션 모두 **`job_id = 6d20bffe-2e3e-4ee6-a30a-f77ff8605699`**에서 발생(동일 job).
9. 2개 세션 모두 첫 `interview_response` 때 **`[ConfigResolver] 해결 소스=YAML 직접 읽기 (DB 레코드 없음 또는 job_id 미지정)`**을 로그에 출력.
10. 2개 세션 모두 집계 단계에서 **`question_group_id=company6-case-interview-solution`**, `/v1/interview-question-guides/options/?scene_type=custom&prompt_version=company6-solution` 200 OK를 관측.
11. 에러 발생 리비전은 **`api-app2-development-00882-wtt`**(2026-05-25T05:29:16Z 배포, 에러는 배포 약 24~25시간 후 발생).
12. 세션 B의 사용자 보고 request_id(`4b4f1789`, `06b7f567`)는 재시도 2/3와 3/3에 해당. 실제 **재시도 1/3은 `d3371f3c-66e1-4b45-abe2-80ce93ffc9df`**(사용자 보고에는 포함되지 않았음).
13. 사용자가 보고한 stack trace의 행 번호(`:418`)와 실제 로그의 행 번호(`:500`)가 다르다. 실제 코드상의 행 번호는 **`:500`**.
14. 5/26의 에러 경로는 `generate_response` → `_set_interviewer_response_kwargs` → `get_aspects_prompts_kwargs`. 과거 4/22 케이스의 `generate_silence_response` 경유와는 **다른 경로**.
15. 각 세션 모두 재시도 중단 후, 프런트 쪽 타임아웃 경과를 거쳐 집계 단계(feedback_report / interview_summary / quality / applicant_summary)로 전이했고, `report_id=13264`(세션 B)가 생성되었다.

## 미확정 사항(추가 조사·추가 로그가 필요한 점)

1. **`aspect_type`이 `None`이 되는 구체적인 로드 경로** — 로그에는 `애스펙트 타입 「None」` 출력은 있지만, aspect_type 값이 어디에서(DB / YAML / 기본값) 어떻게 설정되어 None이 되었는지는 코드를 읽지 않으면 알 수 없다.
2. **`prompt_version=company6-solution`의 `presentation` 섹션 설정에 aspect_type 정의가 있는지 여부** — `interview-question-guides/options/`는 200으로 응답했지만, 그 응답 내용이 aspect_type에 무엇을 반환하는지는 로그만으로는 알 수 없다.
3. **`[ConfigResolver] 해결 소스=YAML 직접 읽기 (DB 레코드 없음 또는 job_id 미지정)`의 의미** — 「DB 레코드 없음」과 「job_id 미지정」 중 어느 쪽에 해당했는지 불명(메시지가 OR 표현). job_id가 명시적으로 출력되었으므로 「DB 레코드 없음」으로 추정되지만, 확정하려면 코드 쪽 참조가 필요.
4. **`prompt_version=company6-solution`이 해당 job_id의 정규 prompt_version인지 여부** — `/v1/interview-question-guides/options/`에서 200이 반환되므로 값 자체는 API에 등록되어 있지만, `company6-case-interview-solution`의 question_group과 일치·정합하는지는 미확인.
5. **`reset=True`가 발생한 경위**(세션 A-2에서 출현) — 프런트 쪽 재시도 로직이 reset을 전환하는 트리거는 무엇인가.
6. **과거 4/22 케이스와 근본 원인의 동일성** — 같은 에러 문구·같은 aspects_manager지만, 5/26에는 호출 경로(`generate_response` 경유)도 section(`presentation`만)도 `silence=False`도 다르다. 동일한 근본 원인인지 다른 버그인지는 Phase 3의 코드 조사 결과 대기.
7. **운영(app2-entry-interview-prod / service1 / service2)에서 같은 종류의 에러 발생 유무** — Phase 2에서는 development만 조사. 운영 영향은 별도 확인 필요(호출한 쪽의 판단).
8. **3번째 묶음(세션 B)만 「재시도 1회」로 중단된 이유** — 세션 A는 2회(재시도 묶음 × 2) 발생했지만 B는 1회뿐. 프런트 쪽의 재시도 상한/리셋 조건 차이인지, 사용자 조작의 차이인지는 미확정.

---

## 5. 원인 분석(해당 코드 특정)

Phase 2의 확정 사실을 코드와 대조해, 500 에러가 어떤 구현 조건에서 발생하는지 특정했다. 이 섹션은 「코드상 어떻게 구현되어 있는가/어떤 조건에서 `None`이 되는가」까지의 **사실 기술**로 한정한다(근본 원인의 최종 판정·수정 패치 선정은 이 섹션의 범위 밖).

### 5.1 에러 발생 위치와 직전 호출(aspects_manager)

파일: `app1-ai-backend/app/services/virtual_human_service/aspects_manager/main.py`

| 행 | 내용 | 역할 |
|---|---|---|
| L500 | `if aspect_type.startswith("custom/"):` | **AttributeError 발생 행**. `aspect_type=None`으로 `None.startswith(...)`를 호출 |
| L477-503 | `_get_aspects_from_type(self, aspect_type: str) -> ...` | 인자 `aspect_type`은 타입 힌트상 `str` 필수지만 `None` 체크·early return은 없음 |
| L96 | `aspects, title, aspects_criteria, score_labels = self._get_aspects_from_type(aspects_type)` | 데코레이터 `_ensure_section_exists_decorator.wrapper` 내부. **`_get_aspects_from_type`의 유일한 호출처** |
| L86-133 | `_ensure_section_exists_decorator` | `self.aspects_list[section]`이 미등록이면 새로 생성. L92에서 `_get_section_aspects_config(section)`로부터 `aspects_type`을 받아 L96에서 `_get_aspects_from_type(aspects_type)`에 전달 |
| L92 | `aspects_type, suppress_unchanged_aspect_enabled = self._get_section_aspects_config(section)` | aspects_type 값이 결정되는 지점 |
| L455-462 | `aspects_type = config_data["aspects_type"]; logger.info("...의 애스펙트 타입 「{aspects_type}」을 취득했습니다")` | **「애스펙트 타입 「None」을 취득했습니다」 로그의 출력 지점**. YAML에서 읽은 값을 그대로 `aspects_type`에 대입하고 `None`을 호출처에 반환 |

L450에 `if "aspects_type" not in config_data: raise ValueError(...)`라는 **키 존재 체크는 있지만 값의 None 체크는 없다**. YAML에 `aspects_type: null`이라고 적혀 있으면 키는 존재하고 값이 None이므로 예외 없이 그대로 통과한다.

### 5.2 해당 YAML 파일의 내용(presentation 섹션 설정)

파일: `app1-ai-backend/app/yaml/sections/presentation/config.v1.yaml`

```yaml
section: presentation
aspects_type: null            # ← 이 값이 L455에서 읽히고 L96을 거쳐 L500에 도달
status_list:
  - ["presentation", "start"]
  - ["presentation", "ing"]   # ← 후술하는 5.4의 commit 6166cabd에서 추가
evaluation:
  presentation: [1, 5, "check_presentation", 2, 500, 1000, 1500, 5000, 90, 120]
```

`aspects_type: null`은 **최초 커밋 3c038cf9 (2025-09-14 "add presentation")**부터 존재했으며 새로 들어온 것이 아니다.

### 5.3 ConfigResolver와 YAML 경로 해결

파일: `app1-ai-backend/app/services/interview_config_resolver.py`

| 행 | 내용 |
|---|---|
| L62-64 | `if self._db is None or self._job_id is None: return False`(DB/job_id 중 하나라도 없으면 즉시 use_database=False) |
| L65-74 | `JobInterviewConfig` 테이블에서 `job_id`로 검색해, 레코드가 없으면 `use_database=False`를 반환 |
| L97-103 | `use_database=False`일 때 `logging.info("[ConfigResolver] 해결 소스=YAML 직접 읽기 (DB 레코드 없음 또는 job_id 미지정): job_id=%s", self._job_id)`를 출력하고 `self.config_yaml`을 그대로 반환 |
| L304-325 | `_resolve_from_yaml`: `interviews/{scene}/config.{prompt_version}.yaml`을 읽음. `label == SELECTED_SCENE_TYPE`일 때 `SELECTED_AVAILABLE_SECTIONS`에서 options를 동적 주입 |

로그 `[ConfigResolver] 해결 소스=YAML 직접 읽기 (DB 레코드 없음 또는 job_id 미지정): job_id=885d7ac4-...`의 해석:
- `job_id`는 명시적으로 출력되어 있어 `None`이 아니다(→ 「job_id 미지정」이 아님)
- L62의 early return에 걸리지 않으므로 L65의 DB 검색이 실행됨
- 로그 메시지로 볼 때 L74의 `record is not None` 판정이 `False`(= DB에 레코드 없음)였음이 확정
- → **DB에 `JobInterviewConfig(job_id=885d7ac4-...)` 레코드가 존재하지 않는다**는 것이 사실로 확정

### 5.4 presentation 씬에서 `aspects_manager`가 발화하게 된 경로

`aspects_manager.get_aspects_prompts_kwargs(section)`이 호출되는 경로는 다음과 같다:

파일: `app1-ai-backend/app/services/virtual_human_service/main.py`

| 행 | 내용 |
|---|---|
| L419-491 | `generate_response(self, applicant_text, section, status, sub_status, ...)` |
| L453 | `elif status in STATUS_LIST:` — `STATUS_LIST`에 `"presentation"`이 포함된다(`app/types/interview_sections.py:43`) |
| L456 | `kwargs = self._set_interviewer_response_kwargs(...)` |
| L1223-1292 | `_set_interviewer_response_kwargs` 본체 |
| **L1275-1280** | **`if sub_status == "ing":` → `self.aspects_manager.get_aspects_prompts_kwargs(section)`을 호출한다**(`sub_status == "start"`인 경우에는 호출되지 않는다) |

`get_aspects_prompts_kwargs`에는 L265에서 `@_ensure_section_exists_decorator`가 붙어 있어, `section="presentation"` 첫 호출 시 데코레이터 안의 L86-110에서 SectionAspects를 초기화하는 흐름에 들어간다 → L92→L96에서 `_get_aspects_from_type(None)` → L500 AttributeError.

**로그와의 정합**:
- 타임라인 06:25:32.870 `_update_status COMPLETED: section=presentation, status=presentation, sub_status=ing, num_total_turns=3`(sub_status가 `start` → `ing`로 갱신 완료)
- 06:25:32.875 `섹션 「presentation」의 애스펙트 타입 「None」을 가져왔습니다`(L460 로그)
- 06:25:32.887 `Unexpected error: ... NoneType ... startswith`(L500 예외)

### 5.5 과거 4/22 케이스와의 관계(동일 근본/다른 경로)

**근본 원인(aspects_type=None을 `_get_aspects_from_type`에 넘기는 결함)은 동일**하지만, **거기에 도달하는 호출 경로와 발화 조건은 다르다**.

| 항목 | 4/22 (과거) | 5/26 (본 건) |
|---|---|---|
| 진입 status | `START_STATUS_LIST` 안의 `greeting_part_time` / `custom_greeting_company29` / `audio_check_name` | `STATUS_LIST` 안의 `presentation` |
| sub_status | `start`(침묵 silence=True) | `ing`(실제 발화 silence=False) |
| VHS 엔트리 | `generate_silence_response` → `_generate_easier_response` → `_create_interview_response` → `_create_llm_for_chain` → `_build_interviewer_response_schema` → `aspects_manager.get_all_aspects(section)` | `generate_response` → `_set_interviewer_response_kwargs` → `aspects_manager.get_aspects_prompts_kwargs(section)` |
| 해당 section의 `aspects_type` 값(사실) | `sections/greeting_part_time/config.{prompt_version}.yaml` 등에서 `aspects_type: null` 상당(과거 파일에서 「애스펙트 타입 「None」」 로그를 관측) | `sections/presentation/config.v1.yaml`에서 `aspects_type: null`(코드 본체에서 확인 완료) |
| 행 번호 | aspects_manager `:418` / wrapper `:102` / interview_response `:144` / dialogue_manager `:274` | aspects_manager `:500` / wrapper `:96` / interview_response `:196` / dialogue_manager `:284` |

행 번호 차이는 그 사이에 코드가 refactor되었음을 보여 준다(aspects_manager는 `d94bb7f7 fix(vhs): SectionAspects의 이중 정의를 해소하고 단일 진실 공급원으로 삼는다`, `265bc271 Merge feature/aspect-deep-dive-checker`, `6bddb0a1 company6 대응` 등에서 함수 본체가 확장되었다). **같은 파일 안의 같은 메서드 `_get_aspects_from_type`의 `aspect_type.startswith("custom/")` 행이라는 점은 확인**.

### 5.6 presentation 씬에서 본 건이 드러난 계기(git history)

PR `#1678 feat/presentation-time-limit`(2026-05-23 Merge, 리비전 `00882-wtt`(2026-05-25 배포)에 포함)가 다음 변경을 도입했다:

| commit | 변경 내용 |
|---|---|
| `ffad61a4 feat(presentation): 시간 제한에 의한 복수 왕복과 강제 종료를 지원` | `sections/presentation/config.v1.yaml`의 `evaluation`을 10개 요소로 만들고, `max_turns`를 1→5로 완화 |
| `6166cabd refactor(presentation): forced_end_reason API를 폐지하고 YAML만으로 다중 턴화` | **`status_list`에 `("presentation", "ing")`를 추가**(커밋 메시지 원문 「지금까지는 start뿐 → 1번째 턴에서 반드시 closing으로 넘어갔다」) |
| `4e62fc96 refactor(presentation): presentation_ing을 template + status 분리 구조로 변경` | `prompts/ja/status/presentation_ing.yaml`을 신규 작성 |

이에 따라 지금까지 `presentation_start`만으로(manual 응답 경로, `aspects_manager`를 호출하지 않음) 완결되던 presentation 씬에 `presentation_ing` 턴이 추가되었고, `sub_status="ing"`로 `_set_interviewer_response_kwargs` 안의 L1275 분기에 도달하게 되었다. `aspects_type: null`은 2025-09-14부터 존재했지만, 지금까지는 `aspects_manager` 경로를 타지 않아 발화하지 않았다.

**로그와의 정합**:
- 리비전 `00882-wtt`(2026-05-25T05:29:16Z 배포)부터 본 건 9건의 에러가 발생
- 그 이전 리비전 `00881-dz8` 이하에서는 같은 종류의 에러 발생 기록 없음(최근 30일 중 5/26뿐)

### 5.7 프런트 측 재시도와 VH 무응답화 경로

파일: `app1-frontend/src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts`

| 행 | 내용 |
|---|---|
| L23 | `const MAX_RETRIES = 3;` |
| L24 | `const RETRY_DELAY = 1000; // 1초` |
| L128 | `while (retries < MAX_RETRIES) { try { ... } catch (error) { retries++; ... await delay(RETRY_DELAY); } }` |
| L153 | `console.error(`API request failed (attempt ${retries}/${MAX_RETRIES}):`, error);` ← **QA 시트 첨부 「2번째 사진」의 문구와 일치** |
| L167-169 | `if (retries >= MAX_RETRIES) throw new Error(\`Failed to get dialogue request after ${MAX_RETRIES} attempts\`);` |

파일: `app1-frontend/src/components/features/engine1-viewer/engine1-viewer.tsx`

| 행 | 내용 |
|---|---|
| L201 | `if (getCurrentState() !== 'VH_PROCESSING') return;` |
| L205-212 | `const request = await getDialogueRequest(...)` |
| L239-241 | `catch (error) { console.error('Error in execVirtualHumanResponse:', error); }` ← **3회 재시도 실패 후의 예외를 `console.error`로만 처리하고 삼킨다. 상태 전이 `transition(...)`을 호출하지 않는다** |

**결과**: 500이 3번 이어지면 VH는 `VH_PROCESSING` 상태로 굳고, `onEnded` 콜백(L217-223)도 호출되지 않으므로 `INTERVIEW_FINISHED` / `VH_STOPS_SPEAKING`으로의 상태 전이가 일어나지 않는다. 이는 「타임아웃까지 VH가 무응답」이라는 사용자 보고와 일치한다.

재시도 간격: 코드에서는 `RETRY_DELAY = 1000ms`. 로그 실측 1.16~1.23초(500 응답까지의 백엔드 처리 시간 + 1s 지연)와 정합.

### 5.8 세션 B만 재시도가 1개 그룹에서 끊긴 이유(코드 근거 유무)

Phase 2 미확정 사항 §8.

- A는 실제 발화 직후 에러 → 49초 후 **`reset=True`**로 재요청(수동 리셋 상당, 또는 다른 UI 조작) → 다시 에러(A-2) → 총 6건
- B는 1개 세션에서 3연속 에러뿐 → 재시도 묶음 종료 후 집계 페이즈로 전이

`reset=True`로 전환하는 트리거는 `use-get-dialogue-request.hook.ts` 안에는 보이지 않는다(요청 조립 시점에 `reset` 필드는 `UserSendMessageRequest` 등에서 전달된다. 훅 안에 `MAX_RETRIES` 초과 시 reset=true를 다시 넣는 로직은 없음). **사용자 측 조작("한 번 더 발화"에 해당하는 UI 조작)의 차이로 추정되지만, 코드상에서 reset=True의 발화 경로를 하나로 특정할 근거는 로그에도 구현에도 없었다**(추정 마크 부여).

### 5.9 가설(사실에서 도출되는 후보, 판정은 호출자의 책임)

> 아래는 「사실 5.1~5.7에서 생각할 수 있는 설명」이며 확정 사실이 아니다. **마크: [가설]**

- **[가설 H1]** PR #1678 동작 확인 시 `sections/presentation/config.v1.yaml`의 `aspects_type: null`이 그대로 방치되었다. `presentation_ing` 턴을 실제로 돌려 보는 QA가 development에서 충분히 이루어지지 않아, 리비전 `00882-wtt`에서 처음으로 실기에서 밟혔다.
- **[가설 H2]** 4/22 케이스에서 `aspects_type=None`이 드러났는데도, `_get_aspects_from_type` 입구에 `None` 가드를 넣는 수정이 (행 번호 :418 → :500 차이에서 보이는 refactor 중에) 이루어지지 않았다. aspects_type=None YAML 설정 자체는 여러 section에 남아 있어, 입구 가드를 넣었다면 본 건은 막을 수 있었을 가능성이 있다.
- **[가설 H3]** company6-solution URL `/?company_code=company6&job_code=company6-solution`을 거치는 흐름에서는 `interview-forms/configs/company6-case-interview-solution.config.ts:7 completionUrl: '/interview/presentation/'` 지시에 따라 `/interview/presentation/[sessionId]`로 전이하고, 프런트에서 `sceneType="presentation"`, `promptVersion="v1"`로 `/api/interview_response/`가 호출된다(하드코딩 값). 따라서 백엔드 측은 `interviews/presentation/config.v1.yaml` → `sections/presentation/config.v1.yaml` 조합으로 읽혔다. 한편 ConfigResolver 로그에 있는 `prompt_version=company6-solution`은 집계 페이즈(applicant_summary / interview-question-guides/options/) 쪽 값이며, interview_response 경유와는 별개다.

---

## 6. 수정 방침(후보·열거)

> 아래는 이 파일 5장의 사실에서 도출할 수 있는 **수정 패치 선택지**다. 최종 채택은 task-manager / 호출자 판정 범위. 여러 후보는 배타적이지 않으며 조합할 수 있다.

### 6.1 후보 A: `aspects_manager` 측에 `aspect_type=None`을 허용하는 가드 추가

**대상**: `app1-ai-backend/app/services/virtual_human_service/aspects_manager/main.py`

`_get_section_aspects_config` 또는 `_get_aspects_from_type` 입구에서 `aspect_type is None`인 경우 명시적 fallback(`DEFAULT_ASPECT`를 반환하거나, `_ensure_section_exists_decorator`의 `except` 절(L116-129)과 동등한 동작)으로 보내거나, `get_aspects_prompts_kwargs` 쪽에서 aspects_type=None인 section을 판정해 빈 kwargs를 반환한다.

**장점**:
- 입구에 가드를 넣으면 앞으로 다른 section에 `aspects_type: null`이 정의되어도 죽지 않는다
- 기존 테스트에 대한 영향이 최소(`raise`를 `fallback`으로 바꾸기만 함)

**주의**:
- aspects_type이 정의되지 않은 section에서는 프롬프트에서 관점 정보가 사라진다 → LLM 응답 품질이 달라질 가능성. 「presentation 섹션에서는 관점 프롬프트를 쓰지 않는다」가 의도된 사양인지 요건 측 확인이 필요

### 6.2 후보 B: `sections/presentation/config.v1.yaml`에 `aspects_type` 정의

**대상**: `app1-ai-backend/app/yaml/sections/presentation/config.v1.yaml`

`aspects_type: null`을 삭제하고 `presentation`용 애스펙트 정의(예: `aspects_type: presentation` → `app/yaml/prompts/ja/aspect/presentation.yaml` 신규 작성) 또는 기존 aspects_type을 재사용한다.

**장점**:
- 수정 범위가 YAML 1개 파일 + 필요에 따라 aspect 정의 1개 파일
- presentation 씬의 LLM 프롬프트에 관점 정보를 실을 수 있어 평가 품질을 높일 수 있다

**주의**:
- presentation 씬의 사양(요건 문서 `docs/requirements/20260523_presentation-time-limit.md`)과 정합시켜야 한다
- 마찬가지로 `aspects_type: null`을 가질 가능성이 있는 다른 section(과거 4/22 케이스에서 드러난 `greeting_part_time` / `custom_greeting_company29` / `audio_check_name` 계열)은 별도 대응이 필요

### 6.3 후보 C: `_set_interviewer_response_kwargs` 측에서 aspects_manager 호출 건너뛰기

**대상**: `app1-ai-backend/app/services/virtual_human_service/main.py` L1275-1285

`sub_status == "ing"` 분기 앞에 「section의 aspects_type이 None이면 aspects_manager 계열 kwargs를 채우지 않는다」 판정을 넣는다.

**장점**:
- VHS 측에서 section 특성을 보고 분기할 수 있다
- aspects_manager 자체는 변경하지 않는다

**주의**:
- VHS가 aspects_type 유무를 판정할 책임을 지게 되어 레이어 책임이 섞인다
- 같은 판정이 다른 `aspects_manager.get_*` 호출 지점에도 필요(`_create_llm_for_chain`의 `get_all_aspects`, `_store_aspect_scores_from_response`의 `store_aspect_scores_for_next_turn` 외)

### 6.4 후보 D: presentation 씬의 `status_list` 설계 재검토(roll-back / 부분 채택)

**대상**: `app1-ai-backend/app/yaml/sections/presentation/config.v1.yaml`, `app/yaml/prompts/ja/status/presentation_ing.yaml`

PR #1678에서 추가한 `("presentation", "ing")`를 **제거**한다(commit `6166cabd`에서 도입한 ing 턴 확장을 일부 revert). 요건 「2분 이내에 5턴까지 왕복」은 다른 경로로 구현한다(타임 매니저 + 고정 맞장구 등).

**장점**:
- 「aspects_manager 호출 경로를 건드리지 않는다」는 가장 보수적인 선택
- presentation 씬을 PR #1678 이전 동작(1턴 응답)으로 되돌린다

**주의**:
- PR #1678의 기능 요건(다중 턴 왕복)이 훼손된다
- 롤백 후 동작이 요건 `docs/requirements/20260523_presentation-time-limit.md`의 허용 범위인지 확인 필요

### 6.5 후보 E: 프런트 측에서 500 연속 실패 시 VH 상태를 명시적으로 전이

**대상**: `app1-frontend/src/components/features/engine1-viewer/engine1-viewer.tsx` L239-241

catch 블록에서 `transition('VH_STOPS_SPEAKING')` 또는 `transition('INTERVIEW_FINISHED')`를 호출하거나, UI에 에러 모달을 띄워 재시도 UX를 제공한다.

**장점**:
- 백엔드 원인으로 재시도가 소진됐을 때 「VH가 무응답인 채로 타임아웃을 기다리는」 상태를 막는다
- 본 건(500 기인) 외에 네트워크 단절이나 다른 종류의 API 실패 시에도 보험으로 작동한다

**주의**:
- 이것은 **대증요법**이다(백엔드의 500 자체는 멈추지 않는다)
- 상태 전이 선택지(continue / finish / error)에 대한 UX 설계가 별도로 필요
- 후보 A~D 중 하나와 **병용**하는 형태가 된다

### 6.6 수정 대상의 최소 diff 원칙

5.6에서 보인 대로, 500 에러는 「PR #1678의 status_list 확장」과 「최초 커밋에서 유래한 `aspects_type: null`」의 조합으로 드러났다. 최소 diff로 확실히 막으려면 **후보 A(aspects_manager 가드)** 또는 **후보 B(presentation YAML에 aspects_type 추가)**가 후보다. 전자는 앞으로 같은 종류의 YAML 설정 누락에 강하고, 후자는 presentation 씬 고유로 의도를 명시하는 형태가 된다. **후보 E(프런트 측 보험)는 병용 권장**(백엔드 쪽 다른 요인으로 500이 연발할 때도 유효).

채택 판정은 task-manager → 호출자(사용자)의 책임.

### 6.7 영향 범위(코드상)

| 수정 후보 | 영향받는 파일 | 영향받는 기능 |
|---|---|---|
| A | `aspects_manager/main.py` | 모든 section의 aspects 취득(`get_aspects_prompts_kwargs` / `get_all_aspects` / `get_target_aspects` 외). 같은 manager를 쓰는 모든 씬에서 동작이 달라질 수 있다 |
| B | `sections/presentation/config.v1.yaml`, 필요에 따라 `prompts/ja/aspect/presentation.yaml` | presentation 씬의 LLM 응답 품질. 새 aspects 정의로 평가 라벨·관점의 출력 형식이 바뀐다 |
| C | `virtual_human_service/main.py` L1275-1285 주변 | presentation 이외도 포함한 `sub_status="ing"` 전체 턴 |
| D | `sections/presentation/config.v1.yaml`, `prompts/ja/status/presentation_ing.yaml`, `virtual_human_service/main.py`의 presentation 관련 분기 | presentation 씬의 턴 구조 전체 |
| E | `engine1-viewer.tsx`, 상태 머신 정의 | 모든 씬의 VH 상태 전이. 500 계열 에러 시 UX |

### 6.8 회귀 테스트 관점(test-implementer 인계용)

| 관점 | 검증 내용 |
|---|---|
| presentation 씬 정상 케이스 | `sceneType=presentation, promptVersion=v1`에서 `presentation_start` → `presentation_ing` 전이가 200 OK로 돌아오는지 확인 |
| presentation 씬 강제 종료 | 2분(120초) 초과 시 `is_finished=true`가 반환되는지 확인 |
| 다른 section의 aspects 취득 | `gakuchika` / `weakness` 등 aspects_type이 정의된 section에서 종전대로 aspects 프롬프트가 포함되는지 확인 |
| 4/22 케이스의 section | `greeting_part_time` / `custom_greeting_company29` / `audio_check_name`의 silence 턴이 500이 되지 않는지 확인 |
| 프런트 retry 상한 동작 | 500을 3번 반환했을 때 VH가 `VH_PROCESSING`에서 굳지 않고 정해진 상태 전이 또는 에러 UI로 넘어가는지 확인(후보 E 채택 시) |

---

## 7. 채택된 수정 방침(사용자 리뷰 ②에서 확정)

### 7.1 채택 내용

- **후보 B**(`sections/presentation/config.v1.yaml`에 aspects_type 정의)를 채택
- **aspects_type 값**: `star`(기존 STAR 프레임워크 aspect 정의를 재사용)
- **프런트엔드 측(후보 E)은 이번에는 실시하지 않는다**(백엔드 수정으로 500이 멈추면 현상이 해소되므로)

### 7.2 수정 대상

- **리포지토리**: app1-ai-backend(별도 워크트리)
- **파일**: `app/yaml/sections/presentation/config.v1.yaml`
- **변경**: L2 `aspects_type: null` → `aspects_type: star`(1개 파일 1행)

### 7.3 검토 경위(기록)

- 사용자로부터 「aspects를 정의하지 않는 형태로는 안 되는가」라는 질문이 있었고, 기존 구현 L116-129의 기본 fallback 메커니즘(`DEFAULT_ASPECT`)이 `aspects_type: null`을 잡지 못하는 설계 버그임을 확인한 뒤, `config.v1.yaml`의 `aspects_type`을 명시적으로 정의하는 방향으로 결정.
- `prompts/ja/aspect/case_interview.yaml`(Title: 케이스 면접의 심층 질문 10가지 관점)이 presentation의 용도(케이스 면접)에 의미상 더 맞는 후보로 존재한다는 점도 제시했으나, 사용자 판단으로 `star`를 채택.

