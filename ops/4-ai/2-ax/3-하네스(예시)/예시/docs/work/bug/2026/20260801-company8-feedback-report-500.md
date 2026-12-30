# company8 2차 면접(다른 ES)에서 피드백 리포트 생성 500 오류

QA 환경의 company8(company8)에서 2번째 응시로 1번째와는 다른 ES를 업로드해 면접을 진행했더니, 면접 자체는 끝까지 진행할 수 있었지만 면접 완료 후 `Feedback report generation failed: AxiosError: Request failed with status code 500`이 발생해 학생용·기업용 리포트가 모두 생성되지 않았다. 리포트 URL에 접속해도 전사 없이 영상 합성만 된 상태였고, 면접 중에는 TTS 낭독의 도중 끊김(QUIC 프로토콜 오류)과 면접관 응답 지연도 함께 관측됐다.

- **발견일**: 2026-07-31
- **발견자**: QA 담당자
- **대상 PR**: 불명(QA 시트에 구체적인 PR 번호 기재 없음. 확인 필요)
- **반영 대상 브랜치**: 불명(QA 시트에 기재 없음. 확인 필요)
- **환경**: development(QA 환경 / app2-dev)
- **재현 URL**: https://app.development.app2.app0-dev.example/company-report/577e4dc7-cf8a-498a-a749-37dfa7be267c?company_code=company8&job_code=company8&tts_ver=v2-streaming&stt_ver=v2&questionGroupId=company8-resume-interview-v1&stt=1&applicantSummaryId=ba023697-06e3-41ac-af40-fc057b79715d
- **대상 기업**: company8 (`company8` / job_code: `company8`)
- **디바이스**: 기재 없음(QA 보고 원문에 OS·브라우저·화면 크기 기재 없음)
- **표시 오류/증상**:
  - 주 증상(①): `Feedback report generation failed: AxiosError: Request failed with status code 500`으로 학생용·기업용 리포트가 생성되지 않았고, 리포트 URL에 접속해도 전사 없이 영상 합성만 된 상태
  - 부 증상(②): TTS 낭독 중 `net::ERR_QUIC_PROTOCOL_ERROR.QUIC_TOO_MANY_RTOS` / `TypeError: network error`가 발생해 면접관의 낭독이 도중에 끊겼다(17:14경)
  - 부 증상(③): 17:15경, 면접관의 답변에 시간이 걸렸다

---

## 1. QA 관점/기대값/실제 동작

### 1.1 QA 시트 행(원문)

> 반영 대상 브랜치: 불명(QA 시트에 기재 없음)
>
> 항목: 「company8에서 ES 재업로드·재분석이 되도록 수정」의 ② 「다른 파일을 업로드해 보기」
>
> QA 확인 관점:
> ▪️ 환경
> ·development(QA 환경 / app2-dev)
>
> ▪️ 관점
> ·company8에서 ES 재업로드·재분석이 되도록 수정의 ② 「다른 파일을 업로드해 보기」 확인
>
> ▪️ URL
> ·QA 환경: https://app.development.app2.app0-dev.example/company-report/577e4dc7-cf8a-498a-a749-37dfa7be267c?company_code=company8&job_code=company8&tts_ver=v2-streaming&stt_ver=v2&questionGroupId=company8-resume-interview-v1&stt=1&applicantSummaryId=ba023697-06e3-41ac-af40-fc057b79715d
> ·운영 환경: 기재 없음
>
> PR: 불명(QA 시트에 기재 없음)

QA 담당자 코멘트(원문·그대로 인용):

> QA 환경의 company8에서 2번째로, 다른 ES를 업로드해 면접을 진행해 보니, 면접 자체는 끝까지 진행할 수 있었습니다만, 그 후
> Feedback report generation failed: AxiosError: Request failed with status code 500
> [requestFeedbackAnalytics] 📊 학생용 리포트 생성 오류: AxiosError: Request failed with status code 500
> 위 오류가 발생하여 학생용, 기업용 리포트가 생성되지 않았고(콘솔상으로는 기업용 리포트 생성 완료로 되어 있지만), 착지 화면 URL에서 만든 리포트 URL을 만들어 봐도 전사조차 없이 영상 합성만 되어 있는 상태였습니다.
>
> 여담이지만, 진행 중에 그 밖에도
> ② net::ERR_QUIC_PROTOCOL_ERROR.QUIC_TOO_MANY_RTOS 200 (OK) / Error processing speech request: TypeError: network error
> 위 오류가 발생하여 면접관의 낭독이 도중에 끊겼습니다(17:14경 「디자인 씽킹을 활용해 업무 프로세스를 분해하고, 현장의 데이터 수집과 경영 니즈의~」 부분)
> ③ 17:15 면접관의 답변에 시간이 걸린 부분 있음
> 면접관의 답변에 시간이 걸린 건에 대해서는 지금 다른 쪽에서 대응해 주고 계신 부분이기도 합니다만, company8의 경우 다소 특수한 모집이라 문구 생성 등에 시간이 걸리고 있을 가능성도 있지 않을까 생각하고 있습니다.

### 1.2 기대값과 실제 동작 대비

| | 기대값(QA 관점) | 실제 동작(QA에서 관측) |
|---|---|---|
| 결과 | 항목 「company8에서 ES 재업로드·재분석이 되도록 수정」에 근거한 확인 대상이며, 다른 ES를 업로드한 2번째 응시에서도 면접 완료 후 학생용·기업용 피드백 리포트가 생성되는 것이 확인 관점으로 보인다(QA 확인 관점란에 기대값의 명시적인 기재는 없음) | 면접 자체는 끝까지 진행할 수 있었지만, 면접 완료 후 `Feedback report generation failed: AxiosError: Request failed with status code 500` 및 `[requestFeedbackAnalytics] 📊 학생용 리포트 생성 오류: AxiosError: Request failed with status code 500`이 발생해 학생용·기업용 리포트가 모두 생성되지 않았다 |
| 표시/상태 | (QA 관점에 명기 없음. 위 결과에 따라, 착지 화면 URL에서 생성되는 리포트 URL에 정상적인 전사·영상 합성을 포함한 리포트가 표시될 것으로 상정됨) | 착지 화면 URL에서 만든 리포트 URL에 접속해도 전사가 없고 영상 합성만 되어 있는 상태. 콘솔상에는 「기업용 리포트 생성 완료」로 표시되어 있었지만, 실제로는 리포트가 생성되지 않았다 |
| 후속 동작 | (QA 관점에 명기 없음) | 면접 진행 중에 TTS 낭독이 `net::ERR_QUIC_PROTOCOL_ERROR.QUIC_TOO_MANY_RTOS` / `TypeError: network error`로 도중에 끊겼다(17:14경 「디자인 씽킹을 활용해 업무 프로세스를 분해하고, 현장의 데이터 수집과 경영 니즈의~」 부분). 또 17:15경, 면접관의 답변에 시간이 걸린 부분이 있었다 |

---

## 2. 재현 절차·재현성

### 2.1 재현 절차

1. QA 환경(development / app2-dev)의 재현 URL(위)에 접속
2. company8(company8)의 모집에서 1번째와는 다른 ES를 업로드하고, 2번째 응시로 면접을 시작
3. 면접을 끝까지 진행(완료까지 도달)
4. 면접 진행 중, 17:14경에 TTS 낭독이 도중에 끊기는 현상(②), 17:15경에 면접관의 답변이 지연되는 현상(③)을 관측
5. 면접 완료 후, `Feedback report generation failed: AxiosError: Request failed with status code 500` 및 `[requestFeedbackAnalytics] 📊 학생용 리포트 생성 오류: AxiosError: Request failed with status code 500`이 발생(①)
6. 착지 화면 URL에서 만든 리포트 URL(위 재현 URL)에 접속해, 전사가 없고 영상 합성만 된 상태임을 확인

### 2.2 재현성·커버리지

| 시도 조건 | 결과 |
|---|---|
| company8·2번째 면접(1번째와는 다른 ES 업로드) | ❌ 실제 동작 발생(Feedback report generation failed: 500, 리포트 미생성) |
| company8·1번째 면접의 성공 여부 | 미검증(QA 보고 원문에 직접적인 기술 없음. 로그 분석으로 확인이 필요한 사항) |
| PC / Chrome 등 디바이스 종류 | 미검증(QA 보고 원문에 디바이스 정보 기재 없음) |
| 모바일 / iOS·Android | 미검증(QA 보고 원문에 디바이스 정보 기재 없음) |
| company8 이외 기업에서의 리포트 생성 | 미검증(본 보고의 대상 외) |
| ② TTS 낭독 중단(QUIC 프로토콜 오류) | 발생(17:14경, 1회 관측. 재현성 반복 시도는 미실시) |
| ③ 면접관 응답 지연 | 발생(17:15경, 1회 관측. 재현성 반복 시도는 미실시) |

### 2.3 첨부 자료

- 동영상: 기재 없음(QA 보고 원문에 첨부 언급 없음)
- 스크린샷: 기재 없음(QA 보고 원문에 첨부 언급 없음)
- 브라우저 콘솔 로그: `.claude/logs/4337_QA_L635_company8에서, ES 재업로드·재분석이 되도록 수정②다른 파일을 업로드해 보기_콘솔 로그.log`(약 24,422행. 리포지터리 안에 저장 완료. Phase 2에서 qa-log-collector가 분석하는 것을 상정)

---

## 3. 타임라인(1번째=성공 / 2번째=실패 대비)

같은 콘솔 로그 파일 안에, 시간 순으로 서로 다른 2회분의 면접 세션이 기록되어 있다.

| 시각 (JST) | 세션 | 이벤트 | 결과 |
|---|---|---|---|
| 16:57:34 | 1번째 `865d8fbc-9c09-4eb2-ad9a-9678fa6722c3` | requestFeedbackAnalytics 시작 | - |
| 16:57:40.505 | 1번째 | 기업용 리포트 생성 완료 | 성공 |
| 16:57:42.354 | 1번째 | 품질 확인 완료 | 성공 |
| 16:58:02.536 | 1번째 | 학생용 리포트 생성 완료 | **성공** |
| 16:59:15.594 | 1번째 | 영상 합성 완료 | 성공 |
| 17:14:45경 | 2번째 `577e4dc7-cf8a-498a-a749-37dfa7be267c` | `POST /api/ai-backend/api/interview_response` 500(면접 중) | 실패(재시도 있음) |
| 17:14경 | 2번째 | TTS 낭독 중 `ERR_QUIC_PROTOCOL_ERROR.QUIC_TOO_MANY_RTOS` / `TypeError: network error` | 부 증상②(낭독 중단) |
| 17:15경 | 2번째 | 면접관 응답 지연 | 부 증상③ |
| 17:26:46 | 2번째 | requestFeedbackAnalytics 시작 | - |
| 17:26:53.268 | 2번째 | 기업용 리포트 생성 완료(콘솔 표시) | 표시상으로는 성공 |
| 17:26:53경 | 2번째 | `POST /api/ai-backend/api/feedback_report/generate` 500 (Internal Server Error) | **실패** |
| 17:26:53.558 | 2번째 | 학생용 리포트 생성 오류(`[requestFeedbackAnalytics] 📊 학생용 리포트 생성 오류`) | **실패(주 증상①)** |
| 17:26:58.022 | 2번째 | 품질 확인 완료 | 성공 |
| 17:28:17.171 | 2번째 | 영상 합성 완료 | 성공(영상만, 전사 없음) |

가장 중요한 차이: **1번째는 같은 기업(company8)에서 정상적으로 리포트 생성이 완료된 반면, 2번째는 다른 ES를 업로드해 면접한 회차에서 리포트 생성 500이 발생했다.**

---

## 4. 확정 사실

- 로그 파일 1건에 2회분의 면접이 포함되어 있다(1번째 `865d8fbc-9c09-4eb2-ad9a-9678fa6722c3`은 성공, 2번째 `577e4dc7-cf8a-498a-a749-37dfa7be267c`=보고 대상은 실패)
- 두 회차 모두 userId `0ae90639-e591-477e-af4a-5098123c22c9` / jobId `18e59693-c4b5-432f-aa32-6693c5e06727` / feedbackPromptVersion `company8` / interviewLimit `null` / serviceType `entry`
- 리포트 제출 상태(DB상): 1번째 interviewReportId `21036`, 2번째 `21038`. 둘 다 `planned`로의 변경 자체는 성공
- 2번째 리포트 생성에서 `POST /api/ai-backend/api/feedback_report/generate`가 500 (Internal Server Error)을 반환했고, `Feedback report generation failed`(콘솔 로그 L20031) → 학생용 리포트 생성 오류(L24402, 17:26:53.558)가 발생
- 면접 중(2번째)의 장애 로그:
  - L9211: `POST /api/ai-backend/api/v2/synthesize_speech_stream` `net::ERR_QUIC_PROTOCOL_ERROR.QUIC_TOO_MANY_RTOS` 200 (OK)
  - L11328: `Error processing speech request: TypeError: network error`
  - L13691: 17:14:45경 `POST /api/ai-backend/api/interview_response` 500 (Internal Server Error) → L13935 `API request failed (attempt 1/3)`(재시도로 계속)
  - L1937 / L2185 / L6451 / L7281: vrm 파일 취득 시 `ERR_QUIC_PROTOCOL_ERROR`
- 환경: development(QA 환경 / app2-dev). 발생 일시는 2026-07-31 16:47~17:28 JST

---

## 5. 서버 측 로그(확정 사실)

취득원: Cloud Logging / `api-app2-development`(`.claude/logs/20260801*_app2-dev_api.json`).

### 5.1 ① `feedback_report/generate` 500의 예외(2026-07-31 17:26:53 JST)

```
08:26:53.622587 ERROR Analyzer task 'example_answers' failed after 0.00 seconds with exception: bad operand type for unary -: 'str'
08:26:53.622811 INFO  [PERFORMANCE] All analyzer tasks completed in 6.49 seconds (tasks: response_relevance: 6.49s, concreteness: 0.00s, example_answers: 0.00s)
08:26:53.663246 ERROR Unexpected error: cd3d58fa-3b4e-4842-ac83-fb1feb4d0150 'FeedbackReportAnalyzer' object has no attribute 'result_competency'
  File "/code/app/api/v1/feedback_report.py", line 57, in generate_feedback_report
  File "/code/app/services/feedback_report/main.py", line 113, in generate_and_save_report
  File "/code/app/services/feedback_report/analyzer.py", line 209, in analyze
  File "/code/app/services/feedback_report/analyzer.py", line 464, in format_results
    self.result_competency,
AttributeError: 'FeedbackReportAnalyzer' object has no attribute 'result_competency'. Did you mean: 'result_concreteness'?
08:26:53.663426 INFO: "POST /api/feedback_report/generate/ HTTP/1.1" 500 Internal Server Error
```

competency의 LLM 호출 자체는 6건 모두 성공했다(`LLM API call completed for target: competency` × 6, 2.21~4.08초).
모델은 `gemini-3-flash-preview-genai-oidc` / temperature 0.1 / **`structured_output = False`**.

### 5.2 1번째(성공)와의 대비

| | 1번째 `b01f460a`(16:57:34) | 2번째 `3ef606ad`(17:26:46) |
|---|---|---|
| `Competency analyzer: Processing N sections` | 6 sections | 6 sections |
| competency LLM 호출 | 성공 | 성공(6건) |
| `Competency analyzer completed` | **5.15 sec(LLM 5.07 / post-process 0.08)** | **출력 없음=post-process에서 예외** |
| `Example_answers chain` | 27.68 sec | 출력 없음 |
| HTTP | **200 OK / 28.05초** | **500** |

같은 코드·같은 설정이며, 차이는 post-process의 정렬 처리뿐이다.

### 5.3 ③ 면접관 응답 지연/`interview_response` 500(17:14:43~17:15:34 JST)

```
08:14:43.651 Request: 4468b6ab POST /api/interview_response/
08:14:43.654 interview_response params: 13 기존 네트워크의 역시, 어, 애초에 오래된 시스템을 사용하고 있었기 때문에 거기가 병목이라고 생각하고 있었습니다. 12 False
08:14:55.967 HTTP Request: POST .../gemini-3-flash-preview:generateContent "HTTP/1.1 504 Gateway Timeout"
08:14:55.969 WARNING LLM invoke failed (attempt 1/3), retrying in 1.0s: 504 DEADLINE_EXCEEDED.
08:15:09.001 HTTP/1.1 504 Gateway Timeout  → LLM invoke failed (attempt 2/3), retrying in 2.0s
08:15:23.098 HTTP/1.1 504 Gateway Timeout
08:15:23.100 ERROR LLM invoke failed after 3 attempts: 504 DEADLINE_EXCEEDED.
08:15:25.577 ERROR Unexpected error: 4468b6ab Failed to invoke LLM chain
  File "/code/app/services/virtual_human_service/response_strategy/runtime/response_runtime.py", line 248, in create_interview_response
08:15:25.577 INFO: "POST /api/interview_response/ HTTP/1.1" 500 Internal Server Error
08:15:26.700 Request: c04482ff POST /api/interview_response/   ← FE 재시도(동일 request_index=13)
08:15:33.990 HTTP/1.1 200 OK
08:15:34.012 Response time of interview_response 13: 7.31 seconds → 200 OK
```

- 사용자 입장의 대기 시간: **약 51초**(17:14:43 → 17:15:34)
- 직전 턴(request_index=12)은 **2.07초**에 정상 응답(08:14:24)
- 원인은 Vertex AI의 `DEADLINE_EXCEEDED`. 프롬프트 길이·모집의 특수성을 보여 주는 증거는 로그에 없다

### 5.4 ② TTS 낭독 도중 끊김(17:14 JST)

```
08:14:25.203 Request: 767eb928 POST /api/v2/synthesize_speech_stream/
08:14:25.222 Response: 767eb928 200        ← 19ms에 200, 서버 측 오류 없음
```

서버 측은 정상. 클라이언트 측 콘솔에만 `ERR_QUIC_PROTOCOL_ERROR.QUIC_TOO_MANY_RTOS`.
같은 종류의 QUIC 오류는 VRM 파일 취득에서도 4회 발생(콘솔 로그 L1937 / L2185 / L6451 / L7281)해, TTS 고유의 문제는 아니다.

### 5.5 기업용 리포트(`interview_summary`)는 성공

```
08:26:48.799 [PERFORMANCE] API Starting interview summary - session_id: 3ef606ad-...
08:26:53.369 [PERFORMANCE] Interview summary completed - session_id: 3ef606ad-..., report_id: 21038, DB: 0.04 sec, Total: 4.56 sec
08:26:53.372 INFO: "POST /api/interview_summary/ HTTP/1.1" 200 OK
```

`interview_summary`는 `feedback_report/generate`와는 별개의 엔드포인트다. 콘솔의 「기업용 리포트 생성 완료」는 이 200을 가리키며, DB 쓰기도 완료됐다.

---

## 6. 원인(확정)

### 6.1 ① 리포트 500·전사 누락 — 단일 근본 원인

1. `app1-ai-backend/app/services/feedback_report/analyzers/competency_analyzer.py:82-91`이 섹션별 상위 컴피턴시를 추출할 때 점수를 내림차순 정렬하면서 **단항 마이너스**를 사용하고 있다.

   ```python
   top_two_strengths = [
       k for k, _ in sorted(
           valid_scores_dict.items(),
           key=lambda item: (
               -item[1],                                       # ← 여기(:87)
               self.config['competency_definition'][item[0]],
           ),
       )[: self.config['num_selected_competency']]
   ]
   ```

2. `*_score`의 값은 LLM 출력을 그대로 사용한다. 프롬프트의 출력 형식은 `"policy_planning_score": <기술력을 활용한 방침 수립 점수>`(`app/yaml/feedback/company8/feedback_competency.yaml:159-169`)이며, **타입은 강제되지 않는다**(`structured_output = False`). LLM이 `4`가 아니라 `"4"`를 반환하면 `-"4"`에서 `TypeError: bad operand type for unary -: 'str'`.

3. 이 처리는 `_create_example_answers()`(`analyzer.py:393-399`) 안에 있으며, `_parallel_execution()`의 결과 수집 루프의 `except Exception`(`analyzer.py:302-310`)이 **예외를 로그에 남기기만 하고 삼켜 버린다**. 그 결과 `result_competency` / `result_improvements` / `result_example_answers` 3개가 설정되지 않은 채 처리가 계속된다.

4. `format_results()`(`analyzer.py:464`)가 `self.result_competency`를 **존재 확인 없이 참조** → `AttributeError` → FastAPI가 500으로 처리.
   같은 함수 안에서도 `result_fit` / `result_binary_question` / `result_axis_strength`는 `getattr(self, ..., None)`으로 안전하게 다루는데(`analyzer.py:440-442`), competency 계열만 맨 속성 참조로 되어 있다.

5. 저장은 `analyze()`가 완주한 뒤(`main.py:140-177`의 단일 트랜잭션)이므로, 500에서는 `feedback_reports` / `dialogue_evaluations` / `session_evaluations`가 **1행도 남지 않는다**.

6. company-report의 전사는 `feedbackReport.dialogueEvaluation.evaluationOfDialogue`에서 읽는다(`src/app/api/feedback/[sessionId]/messages/route.ts:9-30`). 행이 없으므로 404 → `use-get-messages.hook.ts:43-46`이 `messages`를 `[]`인 채로 둔다 → **제목만 있는 빈 틀**(오류 표시는 나오지 않는다).
   영상은 GCS 서명 URL의 별도 경로(`/api/interview-sessions/[sessionId]/video-url`)라서 영향을 받지 않아, "영상만 있는" 상태가 된다.

**따라서 「리포트 미생성」과 「전사가 없음」은 별개의 현상이 아니라, 동일한 500의 귀결이다.**

### 6.2 ES의 차이는 방아쇠이지 원인이 아니다

1번째는 같은 사용자·같은 기업·같은 코드로 성공했다(§5.2). 다른 ES로 바꾼 것 때문에 프롬프트 입력이 달라졌고, LLM 출력의 타입이 흔들린 결과로 표면화된 것이며, **ES 내용에 의존하지 않는 재발 가능성이 있다**. 같은 ES로 다시 실행해도 발생할 수 있고, 다른 ES라도 통과할 때가 있다.

`structured_output`은 competency의 어느 기업 설정에도 지정이 없어(`app/yaml/feedback/*/feedback_competency.yaml`에 해당 키 없음), company8 고유의 문제가 아니다. **전 기업에 공통인 잠재 버그**.

### 6.2.1 같은 리포지터리 안에 이미 방어 구현이 있다(=구현 누락임을 뒷받침)

같은 ai-backend 안에서 동종의 "점수 내림차순 정렬"은 **이미 타입 변환이 되어 있다**:

- `app/utils/analyzed_data_postprocessor/main.py:503-505`
  ```python
  sorted_competencies = sorted(
      competencies_with_score,
      key=lambda x: (-int(x["score"]), x["competency"]),   # ← int() 적용됨
  )
  ```
- `app/utils/llm_utils.py:40-56`에 전용 헬퍼 `check_score_and_cast(raw_score) -> int`가 존재(`"1"`~`"5"`의 문자열 및 숫자를 포함한 문자열에서 수치를 꺼내고, 범위를 벗어나면 `ValueError`)

`competency_analyzer.py:87`만 이 방어가 빠져 있다.

### 6.2.2 버그는 `origin/main`에도 존재한다

`git show origin/main:app/services/feedback_report/analyzers/competency_analyzer.py`로 동일 코드(`-item[1]`)를 확인함. ES 재업로드 기능(release/20260804 한정)과는 독립적이므로, **수정은 main 기반으로 한다**.

### 6.2.3 QA 검증 대상인 ES 재업로드 기능(참고)

「ES 재업로드·재분석이 되도록 수정」의 구현은 아래 3건. 모두 `release/20260804`에만 머지되었고 `main`에는 도달하지 않았다.

| 리포지터리 | PR | 내용 |
|---|---|---|
| app1-frontend | #4970 | 응시 이력의 스키마·마이그레이션(1/2) |
| app1-frontend | #5028 | company8 응시 이력의 앱 측 구현(2/2) |
| app1-ai-backend | #1942 | 응시 단위 요약 관리·면접 요약 연결 |

**이번 500은 이 기능의 결함이 아니다**(§6.1·§6.2.2). 다만 기능 측의 잠재 리스크로 다음이 지적되었다(이번 현상의 원인은 아니다):

- 요약 동결(seal)이 `interview_sessions.user_applicant_summary_id` 저장에 의존하는데, 그 컬럼은 `save_session`의 background task를 통해서만 기록된다. 첫 턴이 500으로 실패해 `interview_sessions` 행이 만들어지지 않으면, 다음 응시에서 새 응시가 만들어지지 않고 이전 응시가 이어질 수 있다(`applicant_info_service/main.py:389-406`, `interview_response.py:180-185`)
- `_get_latest_attempt_summary`의 정렬 순서가 응시의 `started_at`이 아니라 요약의 `created_at desc`다(`applicant_info_service/main.py:499-514`). 기존 행을 덮어쓰는 경로에서는 `created_at`이 갱신되지 않으므로, 3번째 이후에는 "직전 응시" 판정이 어긋날 수 있다(PR #1942 본문에 follow-up으로 기재됨)

### 6.3 ②③은 ①과 무관한 별개 현상

- ②는 클라이언트↔LB 간의 QUIC 장애(서버는 200·오류 없음, VRM 취득에서도 동종 오류)
- ③은 Vertex AI의 `DEADLINE_EXCEEDED` × 3회 재시도(약 42초). FE 재시도로 복구됨
- 면접 중의 `interview_response` 500(③)과 리포트 생성의 500(①)은 **원인이 다르다**(전자는 LLM 호출 타임아웃, 후자는 post-process의 타입 오류)

---

## 7. ES 재분석의 검증 결과(QA 검증 항목 그 자체) — **정상 동작**

서버 로그(2026-07-31 17:04:52~17:05:01 JST)로 확정:

```
08:04:52.502 Request: a5c3fabd POST /api/applicant_summary/applicant-summary/
08:04:52.507 Creating applicant summary for user_id=ead7cbd4-..., question_group_id=company8-resume-interview-v1, version=company8-v1
08:04:52.538 프롬프트 템플릿을 읽어 들였습니다: app/yaml/applicant_summary/company8-v1/episode_extraction.yaml
08:05:01.485 Successfully generated applicant summary
08:05:01.505 Resolved applicant summary id=ba023697-06e3-41ac-af40-fc057b79715d status=generated
08:05:01.517 "POST /api/applicant_summary/applicant-summary/ HTTP/1.1" 201 Created
```

- **`status=generated`(`cached`가 아님)** = 다른 ES의 내용 해시 불일치를 감지해 **실제로 재분석이 실행됐다**(LLM 약 9초). §6.2.3의 분기 G에 해당하며, 설계대로의 동작
- 발행된 새 ID는 `ba023697-06e3-41ac-af40-fc057b79715d`로, **QA가 공유한 재현 URL의 `applicantSummaryId`와 일치**. URL은 올바르다
- 콘솔 로그 17:04:26 JST(L6417/L6424, mic-check)에 나온 `d4aba9fb-8de8-4759-a470-8c4d171d9ce6`은 **재분석 전=1번째의 요약 ID**. 17:05:01의 재분석 완료 후 `73e860a8-...`로 바뀌었다

**결론: 「ES 재업로드·재분석이 되도록 수정」의 ② 「다른 파일을 업로드해 보기」는 정상 동작. 이번 500과는 무관.**

---

## 8. 미확인·남은 과제

- ②의 QUIC 오류가 QA 단말의 회선 고유 문제인지, dev 환경의 LB 설정에서 기인하는지는 원인 구분 전
- ③의 Vertex AI `DEADLINE_EXCEEDED` 발생 빈도·타 기업에서의 재현성은 미조사(별도로 대응 중인 건 있음)
- LLM이 `*_score`를 문자열로 반환하는 발생률(이번에는 2회 중 1회). `structured_output`을 활성화해야 할지는 별도 판단이 필요
- ②의 QUIC 오류가 QA 단말의 회선 고유 문제인지, dev 환경의 LB 설정에서 기인하는지는 원인 구분 전
- ③의 Vertex AI `DEADLINE_EXCEEDED` 발생 빈도·타 기업에서의 재현성은 미조사(별도로 대응 중인 건 있음)
