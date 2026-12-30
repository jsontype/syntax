# AI 면접관이 이름을 밝히지 않은 지원자를 「야마다 씨」라고 불렀다

운영 환경의 피드백 리포트 화면에서, 지원자가 이름을 밝히지도 입력하지도 않았는데 AI 면접관(VH)이 지원자를 「야마다 씨」라고 부르는 장면이 확인됐다. 문의자는 「어제까지의 실시에서는 발생하지 않았다」는 점에서 발생 빈도가 낮다고 보고 있으며, 프롬프트 등에 예시로 「야마다 씨」가 들어 있지 않은지 우려하고 있다.

- **발견일**: 2026-05-27
- **대상 기업**: company6 (`company6`)
- **환경**: production (`https://app.entry-interview.app0.example`)
- **재현 URL**: `https://app.entry-interview.app0.example/feedback-report/custom/company6/0ebb8b86-ec34-4def-a936-918b83fd84af?company_code=company6&job_code=company6-4b7f4a7e-9dc4-4efd-a5e5-85d279767954&status=passwordChangeSuccessful&questionGroupId=company6-case-interview-solution&sessionId=c62a0e07-9e45-4f88-a7ce-374409b6b424&applicantSummaryId=b40f62e9-6cc0-4303-a1e0-6f2ad0b915ce`
- **URL 공유일**: 2026-05-27(문의 접수일)
- **발생 일시**: ⚠️ 미확정(피드백 리포트 열람은 2026-05-27. 「야마다 씨」라고 부른 면접 세션의 실시 일시는 보고 원문에 기재 없음)
- **대상 사용자**: sessionId `c62a0e07-9e45-4f88-a7ce-374409b6b424` / applicantSummaryId `b40f62e9-6cc0-4303-a1e0-6f2ad0b915ce`
- **디바이스**: 기재 없음
- **표시 오류/증상**: AI 면접관(VH)의 응답에 「야마다 씨」라는 호칭이 포함돼 있었다(지원자는 이름을 밝히지 않았고 성명 입력도 없음)

### 식별자 목록

| 항목                    | 값                                               |
| ----------------------- | ------------------------------------------------ |
| company_code            | `company6`                                      |
| job_code                | `company6-4b7f4a7e-9dc4-4efd-a5e5-85d279767954` |
| questionGroupId         | `company6-case-interview-solution`              |
| sessionId               | `c62a0e07-9e45-4f88-a7ce-374409b6b424`           |
| applicantSummaryId      | `b40f62e9-6cc0-4303-a1e0-6f2ad0b915ce`           |
| feedback-report path id | `0ebb8b86-ec34-4def-a936-918b83fd84af`           |

---

## 1. 문의 내용(원문)

> 이름을 말한 기억도 적은 기억도 없는데 면접관이 저를 「야마다 씨」라고 부른 장면이 있었습니다. 어제까지의 실시에서는 발생하지 않았으므로 빈도는 낮은 것으로 생각됩니다만, 프롬프트 등 내부에 예시로 「야마다 씨」가 들어 있지는 않은지 조금 걱정하고 있습니다.

### 사건 요약(보고에 첨부된 보충 설명)

- 운영 환경의 피드백 리포트 화면에서 확인된 사건
- 지원자가 이름을 밝히지도 입력하지도 않았는데 AI 면접관(VH)이 지원자를 「야마다 씨」라고 부른 장면이 있었다
- 「어제까지의 실시에서는 발생하지 않았다」 → 발생 빈도는 낮다
- 사용자의 우려: 프롬프트 등에 예시로 「야마다 씨」가 들어 있지 않은가

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장                              | 시도 단말·회선 | 결과                                            |
| --------------------------------- | -------------- | ----------------------------------------------- |
| 지원자(sessionId `7268d563...`) | 기재 없음         | ❌ VH 응답에 「야마다 씨」라는 제공한 적 없는 호칭이 출현 |

### 2.2 성공/실패의 차이(해당하는 경우)

|          | 성공 케이스(어제까지)         | 실패 케이스(본 건)                               |
| -------- | ------------------------------ | ------------------------------------------------ |
| 발생 여부 | 「야마다 씨」 호칭 발생하지 않음     | 「야마다 씨」 호칭 발생                           |
| 기타   | (차이의 구체적 내용은 보고에 기재 없음) | sessionId `c62a0e07-9e45-4f88-a7ce-374409b6b424` |

> 주: 「어제까지는 발생하지 않았다」는 보고자의 관찰(증언)이다. 성공 케이스의 구체적인 sessionId·실시 조건은 보고에 포함돼 있지 않다.

---

## 3. 코드 조사로 파악한 데이터 흐름(사실)

company6 커스텀 리포트(`src/components/contents/feedback-custom-report/company6`)는 2개 탭으로 구성된다.
컴포넌트는 **경로 끝의 `f0aa67a8...`을 `sessionId`로** 각 API에 넘긴다.

| 화면 요소           | API                                                   | 참조 테이블/컬럼                                 |
| ------------------ | ----------------------------------------------------- | --------------------------------------------------- |
| 제목           | `/api/interview-sessions/{sessionId}`                 | `interview_sessions`(`user.name_kanji` 등)        |
| 탭 목록           | `/api/feedback/{sessionId}/session-evaluation-states` | `session_evaluations.state`                         |
| 분석과 조언   | `/api/feedback/{sessionId}/session-evaluation?state=` | `session_evaluations.evaluation_content`(Json)      |
| 평가 포함 전사 | `/api/feedback/{sessionId}/messages`                  | `dialogue_evaluations.evaluation_of_dialogue`(Json) |

→ 모든 API 공통으로 `prisma.interviewSession.findUnique({ where: { id: sessionId } })`.
　즉 화면은 **`interview_sessions.id` = `f0aa67a8...`** 을 전제로 동작한다.
　**⚠️ ID 정합성 확인 사항**: 쿼리의 `sessionId=7268d563...`과 경로 끝의 `f0aa67a8...`이 다르다.
　어느 쪽이 `interview_sessions.id`인지는 Phase 2의 SQL①로 확정한다.

## 4. 데이터 소재 맵

### DB（AlloyDB / PostgreSQL）

| 데이터                      | 테이블.컬럼                                                                  | 키                          |
| --------------------------- | -------------------------------------------------------------------------------- | ----------------------------- |
| 지원자의 등록명              | `users.name_kanji` / `name_kana`                                                 | `interview_sessions.user_id`  |
| 서머리                    | `user_applicant_summaries.summary_data`(Json)                                    | `id = applicantSummaryId`     |
| 분석과 조언(LLM 생성) | `session_evaluations.evaluation_content`(Json)                                   | `feedback_reports.session_id` |
| 평가 포함 전사(대화)  | `dialogue_evaluations.evaluation_of_dialogue`(Json)                              | `feedback_reports.id`         |
| 세션 기본 정보          | `interview_sessions`(user_id, job_id, session_date, transcript_url, video_url) | `id`                          |

### GCS(`gs://app2-entry-interview-prod-datalake`, 모두 `user_id`로 파티션)

| 데이터                    | 경로                                                                                   |
| ------------------------- | -------------------------------------------------------------------------------------- |
| 전사(STT) + 대화 로그 | `transcriptions/user_id=<userId>/dt=<YYYY-MM-DD>/<날짜>-<UUID>-dialogue_text_log.json` |
| 분석 결과                  | `transcriptions/user_id=<userId>/dt=<YYYY-MM-DD>/<날짜>-<UUID>-analysis_result.json`   |
| LLM 프롬프트/응답(GPT)   | `logs/user_id=<userId>/...`(구조는 user_id 취득 후 확인)                             |

→ **GCS는 user_id가 필수**. DB의 SQL①로 `user_id`와 `session_date`를 먼저 취득한 뒤 가져온다.

## 5. 「야마다」의 출처에 대한 원인 구분 방침(단정은 사실 확인 후)

| 케이스                                              | 판정 자료                                                     |
| --------------------------------------------------- | ------------------------------------------------------------ |
| 프롬프트 템플릿에 예시로 「야마다 씨」        | GCS `logs/`의 LLM 입력(system/user prompt)                    |
| STT 오인식(지원자의 발화가 「야마다」로 잘못 변환)         | GCS `transcriptions/.../dialogue_text_log.json`의 지원자 발화 |
| LLM 환각(입력에 없는데 출력에 「야마다」) | 프롬프트에는 없고 LLM 출력에만 「야마다」                      |
| 지원자가 실제로 이름을 밝힘 / 등록명이 야마다               | `users.name_kanji`, STT 지원자 발화                            |

---

## 6. Phase 2: 데이터 취득용 SQL(읽기 전용 / 갱신 없음)

> AlloyDB에서 실행 → 결과를 「§7 취득 결과」에 붙여 넣는다.
> 목적: ① 세션 확정 + user_id/session_date 취득 + 등록명 + 대화 JSON의 「야마다」 유무, ② 분석의 「야마다」 유무, ③ 서머리 본문.

```sql
-- ============================================================
-- ① 세션 해석 + 지원자의 등록명 + 리포트 존재 여부 + 대화 JSON의 「야마다」 유무
--    f0aa67a8과 7268d563 중 어느 쪽이 interview_sessions.id인지 확정한다
-- ============================================================
SELECT
  s.id                                            AS session_id,
  s.user_id,
  s.job_id,
  s.session_date,
  s.created_at                                    AS session_created_at,
  s.is_finished,
  s.finish_type,
  s.interview_type,
  s.transcript_url,
  s.video_url,
  s.deleted                                       AS session_deleted,
  u.name_kanji,
  u.name_kana,
  u.email,
  fr.id                                           AS feedback_report_id,
  fr.deleted                                      AS report_deleted,
  (de.evaluation_of_dialogue::text LIKE '%山田%')  AS dialogue_has_yamada
FROM "public"."interview_sessions" s
JOIN "public"."users" u                      ON u.id = s.user_id
LEFT JOIN "public"."feedback_reports" fr     ON fr.session_id = s.id
LEFT JOIN "public"."dialogue_evaluations" de ON de.report_id = fr.id
WHERE s.id IN (
  '0ebb8b86-ec34-4def-a936-918b83fd84af',
  'c62a0e07-9e45-4f88-a7ce-374409b6b424'
);
```

```sql
-- ============================================================
-- ② 분석과 조언(session_evaluations)의 「야마다」 유무
-- ============================================================
SELECT
  se.id,
  se.state,
  se.deleted,
  (se.evaluation_content::text LIKE '%山田%') AS eval_has_yamada
FROM "public"."session_evaluations" se
JOIN "public"."feedback_reports" fr ON fr.id = se.report_id
WHERE fr.session_id IN (
  '0ebb8b86-ec34-4def-a936-918b83fd84af',
  'c62a0e07-9e45-4f88-a7ce-374409b6b424'
);
```

```sql
-- ============================================================
-- ③ 서머리(user_applicant_summaries) + 「야마다」 유무 + 본문
-- ============================================================
SELECT
  uas.id,
  uas.user_id,
  uas.job_id,
  uas.question_group_id,
  uas.created_at,
  (uas.summary_data::text LIKE '%山田%') AS summary_has_yamada,
  uas.summary_data
FROM "public"."user_applicant_summaries" uas
WHERE uas.id = 'b40f62e9-6cc0-4303-a1e0-6f2ad0b915ce';
```

```sql
-- ============================================================
-- ④ (①에서 확정한 세션에 대해) 평가 포함 전사 = 대화 전문 덤프
--    {{session_id}}는 ①에서 존재가 확인된 쪽의 UUID로 치환해 실행
-- ============================================================
SELECT de.evaluation_of_dialogue
FROM "public"."dialogue_evaluations" de
JOIN "public"."feedback_reports" fr ON fr.id = de.report_id
WHERE fr.session_id = '{{session_id}}';
```

## 7. Phase 2: 취득 결과

### 7.1 DB 취득 결과(AlloyDB / 2026-05-27 실행)

- `f0aa67a8...`과 `7268d563...`은 **동일 사용자의 서로 다른 세션**(둘 다 `interview_sessions.id`로 실재).
  - `user_id = e3055912-8d16-4cf4-a9e5-4ed31bfc3554`(**QA 테스트 계정**)
  - `name_kanji = "[QA]아오조라 타로"` / `name_kana = "아오조라 타로"` / `email = dev3+test0527_1@company1.jp`
  - → **지원자의 등록명은 「아오조라 타로」. 「야마다」가 아니다.**
  - `7268d563`(session_date 01:44, `is_finished=false`, feedback_report **없음**) = 중단 세션. URL 쿼리에 남아 있던 것.
  - `f0aa67a8`(created 01:44, `is_finished=true / completed`, **feedback_report_id=14960**) = **표시·보고 대상 세션**.
- **DB상의 「야마다」 유무는 모두 false**:
  - `dialogue_evaluations.evaluation_of_dialogue`(평가 포함 전사): `dialogue_has_yamada = false`
  - `session_evaluations.evaluation_content`(분석과 조언·5 state): 전부 `eval_has_yamada = false`
  - `user_applicant_summaries.summary_data`(서머리, applicantSummaryId): `summary_has_yamada = false`
  - → **정형화를 마친 DB 데이터에는 「야마다」가 남아 있지 않다**(후술하는 GCS 원본 로그와의 차이).

### 7.2 GCS 취득 결과(`gs://app2-entry-interview-prod-datalake`, `user_id=91f194c9.../dt=2026-05-27`)

로컬 저장 위치: `.claude/logs/gcs/`(transcriptions / logs, 총 81개 파일).
해당 사용자는 2026-05-27에 4개 세션을 실시했다(`7268d563` / `cfd73eba` / `f0aa67a8` / `ffe162f5`).

- 「야마다」(한자)가 나타난 파일: 주로 **`f0aa67a8`** 의 로그 묶음과 **`cfd73eba`** 의 대화 로그. 히라가나/가타카나/로마자 표기는 **0건**.
- **VH(면접관 스즈키 하나)가 실제로 「야마다 씨」라고 발화한 것은 `f0aa67a8` 세션에서 1회뿐**:
  - 시각 `01:53:30`(로그 `...-dialogue_text_all_logs/20260527_015330.json`), section=`case_status`, focus_aspect=「구체화시키기」
  - VH 출력:
    > 「그렇게 일상적으로 이용하는 고객은 객수나 객단가, 이용 빈도, 구매량 중 어느 것을 가장 크게 움직일 것이라고 **야마다 씨**는 생각하시나요?」
  - 반면 지원자는 턴 1에서 「**아오조라 타로**입니다」라고 이름을 밝혔고, VH도 다른 턴에서는 「**아오조라 씨**」라고 올바르게 부르고 있다(예: 02:03:13 「아오조라 씨…」).
- **「야마다」의 출처 = LLM 프롬프트 템플릿의 예문**:
  - JSON 경로: `dialogues[N].virsual_human.current_prompt_template.kwargs.template`
  - 케이스 면접의 심층 질문 생성 템플릿(case_premise / case_status / case_breakdown / case_whyhow / case_action의 focus_aspect 생성 턴에서 사용) 안, `# interviewer_statement의 기본형` 섹션의 **「의견 던지기형」 예문**에 성명이 하드코딩돼 있다:
    > - 저는 신규 고객보다 기존 고객의 이용 빈도를 먼저 봐야 한다고 생각하는데, **야마다 씨**는 어느 쪽을 우선하시겠어요?
  - 이 템플릿은 심층 질문 턴의 거의 전부에 투입됐지만(야마다 포함), LLM(gemini-2.5-flash, temp=0.7)이 **예문의 성명을 그대로 출력에 가져다 쓴 것은 1회뿐** → 보고의 「빈도는 낮다」와 정합한다.
  - greeting / 지원자의 단순 발화 턴(`014433`, `014506`)에는 템플릿에 야마다가 없다.
- **재발성**: 다른 세션 `cfd73eba`의 대화 로그에도 「야마다」가 나타남 → 동일 템플릿이 원인이므로 여러 세션에 걸쳐 낮은 빈도로 발생할 수 있다(systemic).

### 7.3 「야마다」 출현 위치 정리(사실)

| 계층                                  | 「야마다」    | 비고                                                                  |
| ----------------------------------- | ----------- | --------------------------------------------------------------------- |
| 지원자의 등록명(DB users)            | 없음        | 「아오조라 타로」                                                         |
| 지원자의 발화(STT)                   | 없음        | 밝힌 이름은 「아오조라 타로」                                                 |
| **LLM 프롬프트 템플릿의 예문** | **있음**    | `# interviewer_statement의 기본형`의 의견 던지기형 예문에 「야마다 씨」 |
| VH의 LLM 출력(발화)                   | 있음(1회) | 예문의 성명을 가져다 씀. `f0aa67a8` 01:53:30                                 |
| DB 정형화 대화/평가/서머리       | 없음        | 후단 처리에서는 남아 있지 않음                                              |

---

## 8. 원인(Phase 3 / 사실에 기반한 결론)

**근본 원인**: AI 면접 백엔드(app1-ai-backend 쪽)의 케이스 면접 **심층 질문 생성 프롬프트 템플릿**에, 지원자를 가리키는 예문으로 **성명 「야마다 씨」가 하드코딩**돼 있다(`# interviewer_statement의 기본형`의 의견 던지기형 예문).

LLM(gemini-2.5-flash, temperature 0.7)이 이 예문의 구문·성명을 그대로 모방·유용하는 일이 있어, 원래는 지원자 이름(아오조라 씨)으로 부르거나 이름 없이 불러야 할 장면에서 「야마다 씨」라고 출력했다. temperature와 모방에 좌우되므로 **빈도는 낮지만**, 템플릿에 남아 있는 한 재발할 수 있다.

→ **사용자의 우려(프롬프트에 예시로 야마다 씨가 들어 있지 않은가)는 사실이다**.

### 예상 대응(프런트엔드가 아닌 app1-ai-backend의 프롬프트 수정)

- 해당 템플릿의 예문에서 성명을 제거하거나, 중립적인 플레이스홀더(예: 「○○ 씨」 / 이름을 쓰지 않는 표현)로 치환한다.
- 아울러 「예문 속 고유명사를 그대로 쓰지 말 것」이라는 지시를 명기하는 것을 검토한다.
- ※ 본 리포지터리(app1-frontend)에는 해당 프롬프트가 없으며, 수정 대상은 다른 리포지터리다.

### 8.1 대상 프롬프트 파일(app1-ai-backend에서 특정 완료)

본 인시던트의 직접 원인:

- **`app/yaml/prompts/ja/template/case_step_ing.yaml:105`**
  ```
  # interviewer_statement의 기본형
  ...
  - 저는 신규 고객보다 기존 고객의 이용 빈도를 먼저 봐야 한다고 생각하는데, 야마다 씨는 어느 쪽을 우선하시겠어요?
  ```
  케이스 면접 심층 질문 생성 템플릿(case_step "ing"). runtime 로그의 `current_prompt_template.kwargs.template`(`# interviewer_statement의 기본형`~`# 출력 전 체크`)과 **완전히 일치**한다. company6의 케이스 면접(case_status 등)에서 사용.

같은 종류의 잠재 리스크(면접관 질문 템플릿에 지원자 성명이 하드코딩된 예문):

| 파일                                            | 행  | 성명                      |
| --------------------------------------------------- | --- | ------------------------- |
| `app/yaml/prompts/ja/template/case_step_ing.yaml`   | 105 | **야마다 씨** ← 이번 원인 |
| `app/yaml/prompts/ja/template/ing_future.yaml`      | 49  | 스즈키 씨                  |
| `app/yaml/prompts/ja/template/start_applicant.yaml` | 40  | 다나카 씨                  |

→ 3개 파일 모두 「예문의 고유명사를 LLM이 가져다 쓰는」 동일한 리스크가 있다. 이번에는 야마다 씨가 표면화됐다. 3곳을 한꺼번에 수정하는 것이 바람직하다.

보충: `app/yaml/applicants/*`(dx_consultant_v1 / housewife_v1 등의 「야마다 타로」「야마다 게이코」), `fairness_test/`, `tests/`, `docs/custom/company6/`의 야마다는 **AI 지원자 페르소나 / 공정성 테스트 / 테스트 케이스**이며, 면접관 발화 프롬프트가 아니다(별건).

조사 시점의 app1-ai-backend 브랜치: `feature/selected-v2-add-career-vision-student`(행 번호는 운영 브랜치에서 약간 다를 수 있으며, 문자열 일치로 특정 가능).
</content>
