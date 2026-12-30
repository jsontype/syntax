# aspect_type이 None이 되어 면접 응답 생성이 실패한다

운영 `api-entry-interview-production`에서 `aspects_manager` 안의 `aspect_type.startswith("custom/")`에 `None`이 전달되어 `AttributeError`가 발생했다. 2026-04-22 하루에만 24건, 1초 간격 3연속 × 8세션의 발생 패턴이 확인됐다.

- **발견일**: 2026-04-22
- **대상 기업**: 불명 (로그에서 특정하지 못함)
- **환경**: production (`api-entry-interview-production` / Cloud Run, asia-northeast1)
- **재현 URL**: 불명 (`/api/v1/interview_response` 엔드포인트 경유)
- **URL 공유일**: 해당 없음
- **발생 일시**: 2026-04-22T01:03:14+09:00 ~ 2026-04-22T15:45:37+09:00 (전체 8세션)
- **대상 사용자**: `28a627ed-0fdf-4060-a0dc-86b31f482f9d` (15:45:37 JST 요청) / `c491ba10-a62b-4cc8-a739-9247fef91cde` (06:45:35 UTC 요청)
- **디바이스**: 불명
- **표시 에러/증상**: `AttributeError: 'NoneType' object has no attribute 'startswith'` (서버 측 에러, 사용자 쪽 표시는 불명)

---

## 1. 문의 내용 (원문)

> [production] Cloud Run Service ERROR
> Service: api-entry-interview-production
> Region: asia-northeast1
> Severity: ERROR
> Time: 2026-04-22 15:45:37 JST
>
> Unexpected error: 28a627ed-0fdf-4060-a0dc-86b31f482f9d 'NoneType' object has no attribute 'startswith'
> Traceback (most recent call last):
>   File "/code/app/main.py", line 180, in log_requests
>     response: Response = await call_next(request)
>   ... (중략·FastAPI/Starlette 미들웨어 통과) ...
>   File "/code/app/api/v1/interview_response.py", line 144, in index
>     dialogue_manager.get_interview_response(
>   File "/code/app/services/dialogue_manager.py", line 274, in get_interview_response
>     response, _ = self.virtual_human_service.generate_silence_response(
>   File "/code/app/services/virtual_human_service/main.py", line 645, in generate_silence_response
>     return self._generate_easier_response(
>   File "/code/app/services/virtual_human_service/main.py", line 1129, in _generate_easier_response
>     response: AIMessage = self._create_interview_response(
>   File "/code/app/services/virtual_human_service/main.py", line 976, in _create_interview_response
>     llm_for_chain = self._create_llm_for_chain(status_version, section)
>   File "/code/app/services/virtual_human_service/main.py", line 907, in _create_llm_for_chain
>     response_schema = self._build_interviewer_response_schema(
>   File "/code/app/services/virtual_human_service/main.py", line 892, in _build_interviewer_response_schema
>     aspect_names = self.aspects_manager.get_all_aspects(section)
>   File "/code/app/services/virtual_human_service/aspects_manager/main.py", line 102, in wrapper
>     self._get_aspects_from_type(aspects_type)
>   File "/code/app/services/virtual_human_service/aspects_manager/main.py", line 418, in _get_aspects_from_type
>     if aspect_type.startswith("custom/"):
> AttributeError: 'NoneType' object has no attribute 'startswith'

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| 불명 사용자 (request_id: fa151d80-...) | 불명 | ❌ `AttributeError` 발생 (15:45:37 JST) |
| 불명 사용자 (request_id: d4b48fdb-...) | 불명 | ❌ `AttributeError` 발생 (06:45:35 UTC) |

성공 케이스는 보고에 포함돼 있지 않다.

### 2.2 성공/실패의 차이

성공 케이스가 보고에 포함돼 있지 않아 생략.

---

## 3. 로그 취합 (Phase 1 완료)

- **프로젝트**: `app2-entry-interview-prod`
- **서비스**: `api-entry-interview-production` (Cloud Run, asia-northeast1)
- **에러 문구**: `'NoneType' object has no attribute 'startswith'`
- **발생일**: 2026-04-22뿐 (최근 30일 중 다른 날 없음)
- **총건수**: 24건
- **발생 시간대 (UTC)**:

| # | 시각 (UTC) | JST 환산 | 건수 |
|---|---|---|---|
| 1 | 01:03:14, 15, 16 | 10:03:14-16 | 3 |
| 2 | 01:13:36, 37, 38 | 10:13:36-38 | 3 |
| 3 | 03:11:41, 42, 43 | 12:11:41-43 | 3 |
| 4 | 03:26:33, 34, 35 | 12:26:33-35 | 3 |
| 5 | 03:34:23, 24, 25 | 12:34:23-25 | 3 |
| 6 | 05:50:51, 53, 54 | 14:50:51-54 | 3 |
| 7 | 05:57:23, 24, 25 | 14:57:23-25 | 3 |
| 8 | 06:45:34, 35, 37 | 15:45:34-37 | 3 |

- **발생 패턴**: 1초 간격 3회 연속 × 8그룹 = 같은 세션이 3번 재시도했을 가능성 (재시도 횟수 확인은 Phase 2 이후)
- **영향 엔드포인트**: `POST /api/v1/interview_response` (`interview_response.py:144`의 `index` 함수)
- **에러 위치**: `app/services/virtual_human_service/aspects_manager/main.py:418` — `aspect_type.startswith("custom/")` 호출 시 `aspect_type`이 `None`

### 콜 스택 (에러까지의 경로)

```
interview_response.py:144          index
  └─ dialogue_manager.py:274       get_interview_response
       └─ virtual_human_service/main.py:645   generate_silence_response
            └─ virtual_human_service/main.py:1129  _generate_easier_response
                 └─ virtual_human_service/main.py:976  _create_interview_response
                      └─ virtual_human_service/main.py:907  _create_llm_for_chain
                           └─ virtual_human_service/main.py:892  _build_interviewer_response_schema
                                └─ aspects_manager/main.py:102  wrapper
                                     └─ aspects_manager/main.py:418  _get_aspects_from_type  ← AttributeError
```

---

## 4. 타임라인

### 4.1 사용한 쿼리

```bash
# 대표 케이스 request_id 트레이스
gcloud logging read 'resource.type="cloud_run_revision" resource.labels.service_name="api-entry-interview-production" textPayload=~"28a627ed-0fdf-4060-a0dc-86b31f482f9d"' \
  --project=app2-entry-interview-prod --limit=100 --freshness=2d --format='value(timestamp,severity,textPayload)' --order=asc

# 전체 24건의 에러 request_id 목록
gcloud logging read 'resource.type="cloud_run_revision" resource.labels.service_name="api-entry-interview-production" timestamp>="2026-04-22T00:00:00Z" timestamp<="2026-04-22T23:59:59Z" textPayload=~"Unexpected error:"' \
  --project=app2-entry-interview-prod --limit=50 --freshness=2d --format='value(timestamp,textPayload)' --order=asc

# 각 세션 부근의 컨텍스트 로그 (예: 06:45 UTC)
gcloud logging read 'resource.type="cloud_run_revision" resource.labels.service_name="api-entry-interview-production" timestamp>="2026-04-22T06:45:34Z" timestamp<="2026-04-22T06:45:38Z"' \
  --project=app2-entry-interview-prod --limit=50 --freshness=2d --format=json --order=asc

# interview-question-guides에서 prompt_version 특정
gcloud logging read 'resource.type="cloud_run_revision" resource.labels.service_name="api-entry-interview-production" timestamp>="2026-04-22T00:00:00Z" timestamp<="2026-04-22T23:59:59Z" textPayload=~"interview-question-guides"' \
  --project=app2-entry-interview-prod --limit=50 --freshness=2d --format='value(timestamp,textPayload)' --order=asc

# 리비전 이력
gcloud run revisions list --service=api-entry-interview-production --region=asia-northeast1 \
  --project=app2-entry-interview-prod --limit=10 --format='table(metadata.name,metadata.creationTimestamp,status.conditions[0].status)'

# 에러 로그에서 리비전 이름 조회
gcloud logging read 'resource.type="cloud_run_revision" resource.labels.service_name="api-entry-interview-production" timestamp>="2026-04-22T06:45:37Z" timestamp<="2026-04-22T06:45:38Z" textPayload=~"28a627ed-0fdf-4060-a0dc-86b31f482f9d"' \
  --project=app2-entry-interview-prod --limit=5 --freshness=2d --format='value(timestamp,resource.labels.revision_name,textPayload)' --order=asc
```

### 4.2 대표 케이스 (세션 8 / 15:45 JST)의 시계열 표

| 시각 (UTC) | JST | 소스 | severity | 이벤트 | 비고 |
|---|---|---|---|---|---|
| 06:45:34.717800Z | 15:45:34 | BE | - | (빈 줄) | 로그 구분 |
| 06:45:34.726702Z | 15:45:34 | BE | INFO | Request: `20b95538` POST `/api/interview_response/` | 선행 재시도 1/3 |
| 06:45:34.728930Z | 15:45:34 | BE | INFO | `interview_response params: 1 ...。 1 False` | turn=1, requestIndex=1, reset=False, applicantText=`...。` |
| 06:45:34.752406Z | 15:45:34 | BE | INFO | `preprocess_interview_context START: turn=1, section=greeting_part_time, status=greeting_part_time, sub_status=start, text='...。...'` | 침묵 텍스트 |
| 06:45:34.754799Z | 15:45:34 | BE | INFO | `special_request_check: repetition=False, silence=True, unclear=False` | silence=True로 EARLY_RETURN |
| 06:45:34.754960Z | 15:45:34 | BE | INFO | `preprocess_interview_context EARLY_RETURN: special request detected` | |
| 06:45:34.768407Z | 15:45:34 | BE | INFO | `섹션 「greeting_part_time」의 aspect 타입 「None」을 가져왔습니다` | aspect_type이 None임이 판명 |
| 06:45:34.781110Z | 15:45:34 | BE | ERROR | `Unexpected error: 20b95538 'NoneType' object has no attribute 'startswith'` | HTTP 500 |
| 06:45:35.971904Z | 15:45:35 | BE | INFO | `preprocess_interview_context START: section=greeting_part_time, status=greeting_part_time, text='...。...'` | 선행 재시도 2/3 (`d4b48fdb`) |
| 06:45:35.974311Z | 15:45:35 | BE | INFO | `special_request_check: silence=True → EARLY_RETURN` | 같은 경로 |
| 06:45:35.990467Z | 15:45:35 | BE | INFO | `섹션 「greeting_part_time」의 aspect 타입 「None」을 가져왔습니다` | |
| 06:45:35.999814Z | 15:45:35 | BE | ERROR | `Unexpected error: d4b48fdb 'NoneType' object has no attribute 'startswith'` | HTTP 500 |
| 06:45:37.097873Z | 15:45:37 | BE | - | (빈 줄) | |
| 06:45:37.101463Z | 15:45:37 | BE | INFO | Request: `fa151d80` POST `/api/interview_response/` | 마지막 재시도 3/3 (대표 케이스) |
| 06:45:37.103923Z | 15:45:37 | BE | INFO | `interview_response params: 1 ...。 1 False` | |
| 06:45:37.155422Z | 15:45:37 | BE | INFO | `preprocess_interview_context START: section=greeting_part_time, status=greeting_part_time, text='...。...'` | |
| 06:45:37.157884Z | 15:45:37 | BE | INFO | `special_request_check: silence=True → EARLY_RETURN` | |
| 06:45:37.172779Z | 15:45:37 | BE | INFO | `섹션 「greeting_part_time」의 aspect 타입 「None」을 가져왔습니다` | |
| 06:45:37.180288Z | 15:45:37 | BE | ERROR | `Unexpected error: fa151d80 'NoneType' object has no attribute 'startswith'` | HTTP 500 |
| 06:45:37.176868Z | 15:45:37 | BE | INFO | Request: `059334f0` GET `/api/interview_response/` → 405 Method Not Allowed | 무관한 요청 |

**엔드포인트**: `POST http://api-entry-interview-production-100000000011.asia-northeast1.run.app/api/interview_response/`
(경로 파라미터·쿼리 파라미터 없음. 파라미터는 모두 JSON 요청 본문으로 전달된다)

**`InterviewRequestModel`의 파라미터 구조** (`app/api/v1/interview_response.py` L23-62 기준):

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| sessionId | str | 필수 | 고유 세션 ID |
| userId | str | 필수 | 고유 사용자 ID |
| jobId | Optional[str] | 선택 | 잡 ID |
| applicantFamilyName | str | 필수 | 지원자 성명 |
| applicantText | str | 필수 | 지원자 발화 텍스트 (이번에는 `...。`) |
| turn | int | 필수 | 대화 턴 번호 (이번에는 `1`) |
| requestIndex | int | 필수 | 요청 인덱스 (이번에는 `1`) |
| reset | bool | 기본값 False | 리셋 플래그 (이번에는 `False`) |
| sceneType | SceneType | 필수 | 면접 씬 타입 |
| interviewerId | str | 필수 | 면접관 ID |
| promptVersion | str | 필수 | 프롬프트 버전 |
| language | "ja" \| "en" | 기본값 "ja" | 언어 |
| atsIntegration | Optional[str] | 선택 | ATS 연동 식별자 |
| atsId | Optional[str] | 선택 | ATS ID |
| applicantSummaryId | Optional[str] | 선택 | 지원자 요약 ID |
| interviewType | Optional[str] | 선택 | 면접 타입 (trial, focused, custom) |
| sections | List[str] | 기본값 [] | 질문 섹션 목록 |

로그에서 읽어 낸 요청 값: `turn=1, requestIndex=1, reset=False, applicantText=...。` (침묵 텍스트)

### 4.3 3연속 재시도 3건 개요 (세션 8)

| # | request_id | 시각 (UTC) | JST | section | status | aspect_type |
|---|---|---|---|---|---|---|
| 1/3 | `8f10d9aa-b028-4bfc-a4b2-a959ec839dca` | 06:45:34.781110Z | 15:45:34 | greeting_part_time | greeting_part_time | None |
| 2/3 | `c491ba10-a62b-4cc8-a739-9247fef91cde` | 06:45:35.999814Z | 15:45:35 | greeting_part_time | greeting_part_time | None |
| 3/3 | `28a627ed-0fdf-4060-a0dc-86b31f482f9d` | 06:45:37.180288Z | 15:45:37 | greeting_part_time | greeting_part_time | None |

3건 모두 `section=greeting_part_time, status=greeting_part_time, sub_status=start, turn=1, applicantText=...。`(침묵)로 동일 조건.  
각 요청 간격: 약 1.2~1.2초. 전건 HTTP 500 응답.

### 4.4 전체 24건의 영향 범위

**전체 세션의 section / status / prompt_version 목록**

| # | 세션 | 시각 (UTC) | JST | section | status | prompt_version | 모델 |
|---|---|---|---|---|---|---|---|
| 1 | 세션 1 | 01:03:14~16 | 10:03 | greeting | custom_greeting_company29 | company29 | gpt-4o-mini-2024-07-18 |
| 2 | 세션 2 | 01:13:36~38 | 10:13 | audio_check_name | audio_check_name | company9 | gpt-4o-mini-2024-07-18 |
| 3 | 세션 3 | 03:11:41~43 | 12:11 | greeting | custom_greeting_company29 | company29 | gpt-4o-mini-2024-07-18 |
| 4 | 세션 4 | 03:26:33~35 | 12:26 | greeting | custom_greeting_company29 | company29 | gpt-4o-mini-2024-07-18 |
| 5 | 세션 5 | 03:34:23~25 | 12:34 | greeting | custom_greeting_company29 | company29 | gpt-4o-mini-2024-07-18 |
| 6 | 세션 6 | 05:50:51~54 | 14:50 | greeting_part_time | greeting_part_time | 특정 불가 (주1) | gemini-2.5-flash-oidc |
| 7 | 세션 7 | 05:57:23~25 | 14:57 | greeting_part_time | greeting_part_time | 특정 불가 (주1) | gemini-2.5-flash-oidc |
| 8 | 세션 8 | 06:45:34~37 | 15:45 | greeting_part_time | greeting_part_time | 특정 불가 (주1) | gemini-2.5-flash-oidc |

(주1) `greeting_part_time` 세션(세션 6~8)은 `interview-question-guides/options/`의 GET 요청이 해당 시각 부근 로그에 없어, 로그에서 `prompt_version`을 특정할 수 없었다. `greeting_part_time`이 `sceneType=part_time`에 대응하는 고정 섹션일 가능성이 있다.

**고유 section 종류**

| section | status | 해당 세션 |
|---|---|---|
| greeting | custom_greeting_company29 | 세션 1, 3, 4, 5 |
| audio_check_name | audio_check_name | 세션 2 |
| greeting_part_time | greeting_part_time | 세션 6, 7, 8 |

**고유 prompt_version (로그에서 확인된 것)**

| prompt_version | 해당 세션 |
|---|---|
| company29 | 세션 1, 3, 4, 5 |
| company9 | 세션 2 |
| (greeting_part_time 계열, 미특정) | 세션 6, 7, 8 |

**같은 날 정상 동작한 prompt_version (참고)**:  
로그상 같은 날 `/v1/interview-question-guides/options/`가 호출된 prompt_version:  
`company29`, `company9`, `company2`, `company10`, `company3`, `company28`, `company39`  
(이 중 일부는 에러 세션과는 다른 사용자의 정상 세션)

**공통 패턴 (전체 24건)**:
- `applicantText = "...。"` (침묵 텍스트)
- `special_request_check: silence=True`
- `preprocess_interview_context EARLY_RETURN: special request detected`
- 그 후 `섹션 「{section}」의 aspect 타입 「None」을 가져왔습니다`가 반드시 출력됨
- 직후에 `AttributeError` 발생

### 4.5 배포 정보

**리비전 이력 (최근 10건)**

| 리비전 이름 | 생성 일시 (UTC) | STATUS |
|---|---|---|
| api-entry-interview-production-00146-77f | 2026-04-22T00:14:37Z | True |
| api-entry-interview-production-00145-wxr | 2026-04-21T00:42:47Z | True |
| api-entry-interview-production-00144-t9g | 2026-04-15T02:56:43Z | True |
| api-entry-interview-production-00143-mkf | 2026-04-14T06:03:38Z | True |
| api-entry-interview-production-00142-snp | 2026-04-13T23:42:48Z | True |
| api-entry-interview-production-00141-vj5 | 2026-04-12T23:33:01Z | True |
| api-entry-interview-production-00140-r96 | 2026-04-10T05:09:46Z | True |
| api-entry-interview-production-00139-cs5 | 2026-04-08T23:17:09Z | True |
| api-entry-interview-production-00138-892 | 2026-04-08T00:03:55Z | True |
| api-entry-interview-production-00137-bbv | 2026-04-05T23:19:20Z | True |

**에러 발생 리비전**: `api-entry-interview-production-00146-77f`  
(전체 24건의 에러 로그에서 `resource.labels.revision_name = api-entry-interview-production-00146-77f` 확인)

**배포 타임라인**:

| 시각 (UTC) | 이벤트 |
|---|---|
| 2026-04-22T00:14:37Z | 리비전 `00146-77f` 생성 (배포) |
| 2026-04-22T00:15:07Z | 인스턴스 기동 (MANUAL_OR_CUSTOMER_MIN_INSTANCE) × 4 |
| 2026-04-22T01:03:14Z | 첫 에러 발생 (배포 후 약 49분) |
| 2026-04-22T07:17:54Z | 마지막 에러 발생 (배포 후 약 7.0시간) |

### 4.6 추가 조사: 4/21 로그 유무·URL

**일별 에러 건수 (`NoneType.*startswith`를 textPayload에서 검색, 기간 지정)**

| 날짜 (UTC) | 건수 |
|---|---|
| 2026-04-20 | 0 |
| 2026-04-21 | 0 |
| 2026-04-22 | 26 |

- 4/20·4/21은 쿼리 결과가 비어 있다. 「2026-04-22에만 발생」은 확정.
- 4/22의 총건수는 **26건** (§4.1의 최초 집계 24건 + 추가로 판명된 07:17 UTC의 2건).

**추가로 판명된 4/22 에러 세션 (세션 9)**

| # | request_id | 시각 (UTC) | section | status |
|---|---|---|---|---|
| 25 | `7973d203-1ff0-48dc-a678-0f44e67d63a0` | 07:17:49.486Z | greeting | custom_greeting_company29 |
| 26 | `fbe0843b-57df-4fd7-af28-8db37edbb8b3` | 07:17:54.776Z | greeting | custom_greeting_company29 |

세션 9는 2연속 재시도 (간격 약 5초). §4.1의 company29 세션 합계는 4 → 5로 수정 (총 14건).

**에러 요청의 URL (전체 26건 공통)**

```
POST http://api-entry-interview-production-100000000011.asia-northeast1.run.app/api/interview_response/
```

- 전체 26건의 `Request:` 로그 행에서 URL은 동일.
- 경로 파라미터·쿼리 파라미터는 **포함되지 않는다**.
- `company_code` / `job_code` / `session_id` / `user_id`는 JSON 요청 본문에 포함되는 설계이므로, `Request:` 행 로그(URL만 기록)에서는 직접 읽어 낼 수 없다.
- 앞 항 §4.1까지에서 판명된 기업 식별자(`prompt_version` = `company29` / `company9`)는 애플리케이션 측이 다른 로그 행으로 출력한 것으로, `Request:` 행과는 다른 경로.

**이전 리비전 `00145-wxr`에서의 같은 에러**: 로그 검색으로 확인되지 않음 (`NoneType` 에러는 `00146-77f`에만 있음)
