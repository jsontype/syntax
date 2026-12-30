# Interview Summary 분석 실패 (company2 / job_expectation 섹션)

- **발견일**: 2026-04-15
- **발생 일시**: 2026-04-13 05:08:03 ~ 05:08:18 (UTC)
- **대상 서비스**: api-entry-interview-production (Cloud Run)
- **대상 사용자**: user_id `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx` (개인정보이므로 가림)
- **세션**: session_id `b034fc26-de81-4d39-aaa9-f4e861291d08`
- **영향**: 면접 요약이 생성되지 않아 결과 화면에 표시되지 않음

---

## 개요

company2 커스텀 면접의 Interview Summary 생성 때, 8개 섹션 중 `job_expectation` 섹션만 OpenAI API의 400 에러로 실패했다. 에러 핸들링이 all-or-nothing이어서, 성공한 7개 섹션까지 포함해 DB에 전혀 저장되지 않았다.

재분석(2026-04-14 07:52 UTC)에서는 8개 섹션이 모두 정상 완료됐다.

---

## 에러 내용

```
openai.BadRequestError: Error code: 400 - {
  'error': {
    'message': "We could not parse the JSON body of your request.
      (HINT: This likely means you aren't using your HTTP library correctly.
      The OpenAI API expects a JSON payload, but what was sent was not valid JSON.)",
    'type': 'invalid_request_error',
    'param': None,
    'code': None
  }
}
```

**발생 위치**: `/code/app/services/interview_summary/main.py` line 538

```python
model = self._create_llm_instance()
response = model.invoke([HumanMessage(content=prompt)])  # ← 여기서 400
```

---

## 타임라인

| 시각 (UTC) | 이벤트 |
|---|---|
| 05:08:03.487 | `POST /api/interview_summary/` 요청 수신 |
| 05:08:03.492 | InterviewSummaryService 초기화 (model: `gpt-4o-mini-2024-07-18`, version: `company2`) |
| 05:08:03.569 | 8개 섹션 병렬 처리 시작 (ThreadPoolExecutor) |
| 05:08:03.663 | `job_expectation` LLM API 호출 시작 |
| 05:08:14~18 | 나머지 7개 섹션 모두 정상 완료 (10~15초) |
| **05:08:18.373** | **`job_expectation`이 400 에러로 실패** |
| 05:08:18.377 | API 응답 HTTP 200 (에러는 catch됐지만 DB 저장 없음) |
| 05:09:00~06 | 프런트엔드가 report-status를 2초 간격으로 폴링 (ready가 되지 않음) |
| **04-14 07:52** | **재분석에서 8개 섹션 모두 성공, DB에 저장** |

---

## 섹션별 결과 (최초 분석)

| 섹션 | 결과 | 소요 시간 |
|---|---|---|
| gakuchika | 성공 | 14.77s |
| persistence_experience | 성공 | 13.37s |
| company_motivation | 성공 | 13.58s |
| career_priority | 성공 | 12.47s |
| career_vision_student | 성공 | 11.08s |
| offer_status | 성공 | 10.64s |
| can_transfer | 성공 | 10.59s |
| **job_expectation** | **실패 (400)** | - |

---

## DB 상태 확인

```sql
SELECT s.id, s.state, s.created_at, LENGTH(s.summary_content::text) AS content_length
FROM interview_summaries s
JOIN interview_reports r ON r.id = s.interview_report_id
WHERE r.session_id = 'b034fc26-de81-4d39-aaa9-f4e861291d08'
ORDER BY s.state, s.created_at;
```

- 최초 분석(2026-04-13) 레코드: **0건** (전체 섹션 미저장)
- 재분석(2026-04-14) 레코드: **8건** (전체 섹션 정상)

→ `job_expectation` 1개 섹션의 실패 때문에, 성공한 7개 섹션까지 저장되지 않았다.

---

## 원인 조사

### 검증 1: 전사 텍스트의 잘못된 문자 → 제외

GCS의 전사 데이터(`dialogue_text_log.json`)를 검사:

```
gs://app2-entry-interview-prod-datalake/transcriptions/
  user_id=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx/dt=2026-04-13/
  20260413-b034fc26-de81-4d39-aaa9-f4e861291d08-dialogue_text_log.json
```

| 검사 항목 | 결과 |
|---|---|
| NULL 바이트 (`\x00`) | 없음 |
| 제어 문자 (`\x01`-`\x1f` except `\n\r\t`) | 없음 |
| 잘못된 Unicode 서로게이트 | 없음 |
| BMP 밖 문자 | 없음 |
| JSON 직렬화 테스트 | 전체 섹션 성공 |

`job_expectation`은 8개 섹션 중 가장 작은 편이다 (426자, 1272바이트, 4개 엔트리). 텍스트 내용에는 문제가 없다.

### 검증 2: ThreadPoolExecutor의 스레드 세이프 문제 → 제외

백엔드 코드(`interview_summary/main.py`)를 확인:

- 2026-02-24 커밋 `3d61f123` (PR #1279)에서 수정 완료
- 기존 코드: `self.model`을 스레드 간에 공유 → `RuntimeError: dictionary changed size during iteration`
- 현재 코드: `_create_llm_instance()`로 스레드마다 새 인스턴스 생성 → 스레드 세이프

```python
def _create_llm_instance(self):
    """각 스레드에서 사용할 LLM 인스턴스를 생성한다."""
    return get_llm_model_of(
        self.model_name, temperature=self.temperature
    ).get_llm()
```

### 결론: OpenAI API의 일시적인 에러

| 가설 | 결과 |
|---|---|
| 전사 텍스트의 잘못된 문자 | **제외** - 잘못된 문자 0건, JSON 직렬화 OK |
| ThreadPoolExecutor의 스레드 세이프 문제 | **제외** - 2월에 수정 완료 |
| **OpenAI API의 일시적인 에러** | **가장 유력** |

근거:
- 같은 데이터로 재분석이 성공 → 내용이 아니라 타이밍에 좌우됨
- 전사 텍스트는 완전히 깨끗함
- 스레드 세이프는 조치 완료
- OpenAI 서버 측의 일시적인 처리 에러, 또는 네트워크 경로상의 페이로드 손상이 원인으로 추정됨

---

## 영향의 본질

400 에러 자체는 일시적이라 막기 어렵지만, **진짜 문제는 `_process_all_sections`의 all-or-nothing 동작**에 있다. 1개 섹션 실패 → 전체 섹션 미저장이라는 동작 때문에, 성공한 7개 섹션의 LLM 처리 비용(합계 약 90초)이 낭비되고, 사용자에게 요약이 표시되지 않는 상태가 이어졌다.

---

## 대책안

### 1. 재시도 메커니즘 추가 (권장)

`_execute_prompt` 안에서 400/500번대 에러가 나면 1-2회 재시도한다.

```python
# _execute_prompt 안
for attempt in range(max_retries + 1):
    try:
        model = self._create_llm_instance()
        response = model.invoke([HumanMessage(content=prompt)])
        return response
    except openai.BadRequestError as e:
        if attempt < max_retries:
            logger.warning(f"Retry {attempt + 1} for section {section}: {e}")
            continue
        raise
```

### 2. 부분 저장 구현 (권장)

`_process_all_sections`에서 성공한 섹션만 DB에 저장한다.

```python
# 전체 섹션의 결과를 수집 (실패한 섹션은 None)
results = {}
for section, future in futures.items():
    try:
        results[section] = future.result()
    except Exception as e:
        logger.error(f"Section {section} failed: {e}")
        results[section] = None

# 성공한 섹션만 저장
successful = {k: v for k, v in results.items() if v is not None}
if successful:
    self._save_to_db(successful)
```

### 3. 프런트엔드의 부분 표시 대응 (낮은 우선순위)

요약이 일부만 저장된 경우에도 표시할 수 있도록 프런트엔드의 결과 화면을 대응시킨다.

---

## 로그 조회 쿼리

```
resource.type = "cloud_run_revision"
resource.labels.service_name = "api-entry-interview-production"
resource.labels.location = "asia-northeast1"
severity>=DEFAULT
jsonPayload.user_id = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
timestamp >= "2026-04-13T05:08:00Z"
timestamp < "2026-04-13T05:10:00Z"
```

## 관련 파일

- **백엔드**: `app/services/interview_summary/main.py` (line 335-448: `_process_all_sections`, line 530-553: `_execute_prompt`)
- **프런트엔드**: `src/components/contents/result/hooks/use-report-status.hook.ts` (폴링 로직)
- **Prisma 스키마**: `prisma/postgresql/schema.prisma` (InterviewSummary model, line 363-377)
- **GCS 전사**: `gs://app2-entry-interview-prod-datalake/transcriptions/user_id=xxxxxxxx-.../dialogue_text_log.json`
