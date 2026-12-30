# prod-error-watch 진행 불가 스레드 답글 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** prod-error-watch 루프에서 blocking 확정 세션을 검출하면, 본 요약 게시물의 스레드 답글로 「① 사내 CS 대응 ② 지원자용 문안 ③ 고객 기업용 속보」 3블록 대응 문안을 낸다.

**Architecture:** 구현의 중심은 known-errors.yaml(리포트 생성 오류를 blocking으로 재분류)과 SKILL.md(서브에이전트 반환 확장·새 단계 4.5 스레드 답글·사상→CS 조작 매핑·포맷)이다. aggregate_errors.py는 코드 변경이 필요 없다(session_id 확정 추출은 기존대로 단계 3 서브에이전트가 원시 로그에서 한다). Slack 스레드는 `slack_send_message`의 `thread_ts`로 본 게시물의 message_ts에 매단다.

**Tech Stack:** YAML(known-errors.yaml), Markdown(SKILL.md·에이전트 운용 절차), Python3+pyyaml(aggregate_errors.py: 검증만), Slack MCP(thread_ts).

설계서: `docs/work/plan/2026/20260621-prod-error-watch-blocking-thread-design.md`

---

## File Structure

- Modify: `.claude/skills/prod-error-watch/known-errors.yaml` — 리포트 생성 계열 5xx를 blocking:true로 재분류
- Modify: `.claude/skills/prod-error-watch/SKILL.md` — 사상→CS 조작 매핑 추가 / 단계 3 반환 확장 / 단계 4.5 신설 / 포맷 절 갱신
- 변경 없음: `.claude/skills/prod-error-watch/scripts/aggregate_errors.py`(검증 명령에서만 사용)

커밋은 사용자가 요청할 때만 한다(프로젝트 규약. known-errors.yaml 첫머리에도 명기되어 있음). 각 태스크의 Commit 단계는 사용자가 커밋을 원한 경우에 실행한다.

---

## Task 1: 리포트 생성 오류를 blocking으로 재분류(known-errors.yaml)

**대상(blocking:false → true로 바꾸는 4개 패턴):**
- `feedback-report-5xx`(지원자용 리포트 생성 5xx·랜딩 화면 멈춤)
- `feedback-report-generate-500-api`(동일·api 직접 URL)
- `interview-summary-5xx`(기업용 요약 생성 5xx)
- `interview-summary-update-500-api`(기업용 요약 갱신 5xx)

**유지(blocking:false 그대로·의도적으로 범위 밖):**
- `feedback-report-config-not-found` / `interview-summary-config-not-found`: config.yaml 배포 누락. 수정은 CS 드롭다운 조작이 아니라 **dev의 config 배치**이므로 이 기능(재분석으로 CS 대응)의 대상으로 하지 않는다. 재발 시에는 서브에이전트가 「dev 대응: config 배치」로 따로 지적
- `example-answers-task-fail` / `improvements-task-fail` / `response-relevance-task-fail` / `feedback-report-json-parse-fail`: 리포트 일부 섹션의 분석 태스크 실패. 대부분 재시도로 회복하며 랜딩 화면 전체가 멈추지는 않는 기지 노이즈
- `quality-monitor-*` / `ops-benign` / `gemini-resource-exhausted` 등: 산출물이 아님·운영자 노이즈·LLM 혼잡. 변경 없음

**Files:**
- Modify: `.claude/skills/prod-error-watch/known-errors.yaml`

- [ ] **Step 1: `feedback-report-5xx`를 blocking:true로 변경**

`.claude/skills/prod-error-watch/known-errors.yaml`의 해당 블록을 치환:

구:
```yaml
  - id: feedback-report-5xx
    match: '/api/ai-backend/api/feedback_report/generate (500|504)'
    layer: http
    category: backend-5xx
    cause: 피드백 리포트 생성 지연·실패
    blocking: false
    since: 2026-06-07
    note: 면접 후 산출물에 영향. 늘어나면 리포트가 생성되지 않은 세션을 확인
```
신:
```yaml
  - id: feedback-report-5xx
    match: '/api/ai-backend/api/feedback_report/generate (500|504)'
    layer: http
    category: backend-5xx
    cause: 피드백 리포트 생성 지연·실패. 지원자용 리포트를 생성하지 못해 랜딩 화면이 장시간 로딩되거나 표시되지 않음
    blocking: true
    since: 2026-06-07
    note: '2026-06-21 blocking:false→true 재분류(랜딩 화면 멈춤 = 지원자 영향). 권장 CS 조작=지원자용 리포트 재분석. Gemini 혼잡이 원인이면 회복되기도 하므로 서브에이전트가 미회복을 확인했을 때만 @here/스레드. session_id가 body 쪽에 있어 스크립트로 못 가져오는 경우가 있으므로 서브에이전트가 원시 로그에서 확정'
```

- [ ] **Step 2: `interview-summary-5xx`를 blocking:true로 변경**

구:
```yaml
  - id: interview-summary-5xx
    match: '/api/interview_summary (500|504)'
    layer: http
    category: backend-5xx
    cause: 요약 생성 지연(504)·실패(500). 500은 커스텀 기업의 요약 설정 누락(interview-summary-config-not-found)에서 비롯되기도 함
    blocking: false
    since: 2026-06-07
    note: 부분 일치로 web 경유(/api/ai-backend/api/interview_summary)·api 직접(/api/interview_summary) 양쪽의 500/504를 잡는다. 면접 후 산출물뿐이라 진행에는 영향 없음
```
신:
```yaml
  - id: interview-summary-5xx
    match: '/api/interview_summary (500|504)'
    layer: http
    category: backend-5xx
    cause: 요약 생성 지연(504)·실패(500). 기업용 리포트를 생성하지 못해 최신 리포트를 제출/열람할 수 없음. 500은 커스텀 기업의 요약 설정 누락(interview-summary-config-not-found)에서 비롯되기도 함
    blocking: true
    since: 2026-06-07
    note: '2026-06-21 blocking:false→true 재분류(기업용 리포트 생성 불가). 권장 CS 조작=기업용 리포트 재분석. 단, config 누락(interview-summary-config-not-found 동시 발생)이 직접 원인이면 CS 재분석으로는 고쳐지지 않으며 dev 대응(config 배치) 필요. 서브에이전트가 직접 원인과 미회복을 판정. 부분 일치로 web 경유·api 직접 양쪽의 500/504를 잡는다'
```

- [ ] **Step 3: `interview-summary-update-500-api`를 blocking:true로 변경**

구:
```yaml
  - id: interview-summary-update-500-api
    match: 'PUT /api/interview_summary/update/? 500'
    layer: http
    category: backend-5xx
    cause: 면접 요약 갱신 엔드포인트의 500(api-server 계층의 interview-summary-config-not-found와 동일 요청)
    blocking: false
    since: 2026-06-16
    note: 같은 시각의 api-server FileNotFoundError와 쌍으로 나온다. 계속 늘어나면 대상 기업의 config.yaml 배포 누락을 확인
```
신:
```yaml
  - id: interview-summary-update-500-api
    match: 'PUT /api/interview_summary/update/? 500'
    layer: http
    category: backend-5xx
    cause: 면접 요약 갱신 엔드포인트의 500. 기업용 리포트를 갱신/제출할 수 없음(api-server 계층의 interview-summary-config-not-found와 동일 요청인 경우가 있음)
    blocking: true
    since: 2026-06-16
    note: '2026-06-21 blocking:false→true 재분류(기업용 리포트 갱신 불가). 권장 CS 조작=기업용 리포트 재분석. config 누락이 직접 원인이면 dev 대응(config 배치). 같은 시각의 api-server FileNotFoundError와 쌍으로 나온다. 서브에이전트가 직접 원인과 미회복을 판정'
```

- [ ] **Step 4: `feedback-report-generate-500-api`를 blocking:true로 변경**

구:
```yaml
  - id: feedback-report-generate-500-api
    match: 'POST /api/feedback_report/generate/? 500'
    layer: http
    category: backend-5xx
    cause: ai-backend 직접 URL에서 관측되는 feedback_report/generate 500(web 경유 feedback-report-5xx 및 api-server feedback-report-config-not-found와 동일 요청)
    blocking: false
    since: 2026-06-17
    note: web 경유(/api/ai-backend/...)와 이중 카운트되므로 집계할 때 같은 시각의 중복에 주의. config 누락 외(LLM 지연 등)에도 500이 될 수 있음
```
신:
```yaml
  - id: feedback-report-generate-500-api
    match: 'POST /api/feedback_report/generate/? 500'
    layer: http
    category: backend-5xx
    cause: ai-backend 직접 URL에서 관측되는 feedback_report/generate 500. 지원자용 리포트를 생성하지 못해 랜딩 화면이 멈춤(web 경유 feedback-report-5xx와 동일 요청)
    blocking: true
    since: 2026-06-17
    note: '2026-06-21 blocking:false→true 재분류. 권장 CS 조작=지원자용 리포트 재분석. web 경유(feedback-report-5xx)와 이중 카운트되므로 같은 시각의 중복에 주의. config 누락(feedback-report-config-not-found 동시 발생)이 직접 원인이면 dev 대응. 서브에이전트가 직접 원인과 미회복을 판정'
```

- [ ] **Step 5: YAML이 깨지지 않았는지 + blocking 반영을 검증**

Run:
```bash
cd /Users/dev2/work/app1-frontend-4 && python3 -c "import yaml; d=yaml.safe_load(open('.claude/skills/prod-error-watch/known-errors.yaml')); ids={p['id']:p['blocking'] for p in d['patterns']}; print({k:ids[k] for k in ['feedback-report-5xx','feedback-report-generate-500-api','interview-summary-5xx','interview-summary-update-500-api','feedback-report-config-not-found','example-answers-task-fail']})"
```
Expected: `{'feedback-report-5xx': True, 'feedback-report-generate-500-api': True, 'interview-summary-5xx': True, 'interview-summary-update-500-api': True, 'feedback-report-config-not-found': False, 'example-answers-task-fail': False}`

- [ ] **Step 6: 과거 로그로 재집계해 blocking 판정이 의도대로인지 확인(선택·해당 로그가 있으면)**

`.claude/logs/`에 feedback_report/generate 500이나 interview_summary 500이 든 과거 파일이 있으면, 그것을 지정해 재집계하고 해당 패턴이 `"blocking": true`로 나오는지와 session 배열의 동작을 확인:
```bash
cd /Users/dev2/work/app1-frontend-4 && ls .claude/logs/*_app2-entry-prod_*.json | tail -4
# 해당 로그가 있으면 aggregate_errors.py에 넘겨 by_pattern을 확인(없으면 이 단계는 건너뜀)
```
Expected: 해당 패턴이 by_pattern에 `blocking: true`로 나온다. 해당 로그가 없으면 건너뛰어도 된다(Task 6의 드라이런으로 담보).

- [ ] **Step 7: Commit(사용자가 커밋을 원한 경우에만)**

```bash
cd /Users/dev2/work/app1-frontend-4 && git add .claude/skills/prod-error-watch/known-errors.yaml && git commit -m "prod-error-watch: 리포트 생성 오류를 blocking으로 재분류"
```

---

## Task 2: 사상→CS 조작 매핑을 SKILL.md에 추가

**Files:**
- Modify: `.claude/skills/prod-error-watch/SKILL.md`(「## 사이클 절차」 앞, 기본 정보 섹션 바로 뒤에 새 섹션 추가)

- [ ] **Step 1: 매핑 섹션 추가**

`.claude/skills/prod-error-watch/SKILL.md`의 「### state.json 스키마」 블록 **바로 뒤**(「## 사이클 절차」 바로 앞)에 다음을 삽입:

```markdown
## 사상 → CS 조작 매핑(진행 불가 스레드용)

blocking 확정 세션의 「① 사내 CS 대응」에 낼 권장 조작. web 면접 로그 상세 드로어 >「···」 메뉴의 조작에 대응.

| 사상 카테고리(대표 패턴 id) | 권장 CS 조작 | 효과·주의 |
|---|---|---|
| 면접 진행 불가(interview-response-5xx / -5xx-api / dialogue-request-error / interview-response-valueerror-empty-max / -empty-content / synthesize-speech-5xx / -5xx-api / tts-* / llm-chain-invoke-fail-competency) | **면접 횟수 리셋** | 세션 삭제 + 횟수 리셋 + 리포트 비표시·**취소 불가**. 사전에 리포트 확인. → 재응시 가능 |
| 지원자용 리포트 생성 오류(feedback-report-5xx / feedback-report-generate-500-api) | **지원자용 리포트 재분석** | 지원자용 리포트 재생성 |
| 기업용 리포트 생성 오류(interview-summary-5xx / interview-summary-update-500-api) | **기업용 리포트 재분석** | 기업용 요약 재생성 |
| 제출 완료를 되돌리는 운용 판단 시(자동 검지하지 않음) | **반려** | 제출 완료→제출 예정 |

- config.yaml 누락(feedback-report-config-not-found / interview-summary-config-not-found)이 직접 원인인 생성 실패는 **CS 재분석으로는 고쳐지지 않는다**. 서브에이전트는 「dev 대응: 대상 기업의 config.yaml 배치」로 안내한다(CS 조작 권장은 붙이지 않음)
- 리셋은 되돌릴 수 없다. 서브에이전트가 「진행 불가·미회복」이라고 확증을 가진 경우에만 권장한다
- 매핑은 이 표를 데이터로 참조한다(처리는 범용으로 유지)
```

- [ ] **Step 2: 삽입 위치와 Markdown 깨짐 확인**

Run:
```bash
cd /Users/dev2/work/app1-frontend-4 && grep -n "사상 → CS 조작 매핑\|## 사이클 절차" .claude/skills/prod-error-watch/SKILL.md
```
Expected: 매핑 헤딩이 「## 사이클 절차」보다 앞 줄 번호로 나온다.

- [ ] **Step 3: Commit(사용자가 원할 때만)** ※ Task 4까지 묶어서 커밋해도 됨

---

## Task 3: 단계 3 서브에이전트 반환에 blocking 세션 배열 추가(SKILL.md)

**Files:**
- Modify: `.claude/skills/prod-error-watch/SKILL.md`(「### 3. 서브에이전트 분석」의 반환 형식)

- [ ] **Step 1: 반환 형식에 blocking 세션 배열 추기**

「### 3. 서브에이전트 분석」 안의 반환 형식 기술(「- 반환 형식: 신규 후보별 ...」 줄)을 다음으로 치환:

구(해당 줄):
```markdown
- 반환 형식: 신규 후보별 {해석, 권장 중요도, known-errors.yaml 추기안}, api 쪽 소견
```
신:
```markdown
- 반환 형식:
  - 신규 후보별 {해석, 권장 중요도, known-errors.yaml 추기안}, api 쪽 소견
  - **`confirmed_blocking_sessions`**: blocking 확정(미회복)으로 판정한 세션 배열. 각 요소:
    `{ session_id, user_id(없으면 null), ts_jst, event_plain(사상의 평이한 표현. 발화/응답 본문·기술 스택은 포함하지 않음),
       recommended_op(reset | reanalyze_applicant | reanalyze_company | dev_config | revert),
       company_name(referer/job_code에서 추출, 불명이면 null), job_code(추출 가능하면, 없으면 null)}`
  - blocking 패턴이 계상되어 있어도 **회복 완료(System B 일시적 현상 등)**면 confirmed_blocking_sessions에 넣지 않는다(@here/스레드를 내지 않기 위해)
  - recommended_op는 「사상 → CS 조작 매핑」 표에 따라 하나를 고른다. config 누락이 직접 원인이면 dev_config
  - **`should_at_here`**: confirmed_blocking_sessions가 1건 이상이거나 대응 필요로 판정한 신규가 있으면 true
```

- [ ] **Step 2: 반영 확인**

Run:
```bash
cd /Users/dev2/work/app1-frontend-4 && grep -n "confirmed_blocking_sessions\|should_at_here" .claude/skills/prod-error-watch/SKILL.md
```
Expected: 두 단어가 「### 3.」 섹션 안에서 나온다.

---

## Task 4: 단계 4.5(진행 불가 스레드 답글)를 SKILL.md에 신설

**Files:**
- Modify: `.claude/skills/prod-error-watch/SKILL.md`(「### 4. Slack 게시」와 「### 5. 후처리」 사이에 신설)

- [ ] **Step 1: 단계 4.5 삽입**

「### 4. Slack 게시」 블록 끝(「다음 사이클에서 2회분을 모아 게시한다」 뒤)과 「### 5. 후처리」 사이에 다음을 삽입:

````markdown
### 4.5 진행 불가 스레드 답글(confirmed_blocking_sessions가 있을 때만)

단계 3 서브에이전트의 `confirmed_blocking_sessions`가 1건 이상이면, 본 요약 게시의 반환값
`message_ts`를 부모로 **세션마다 스레드 답글 1개**를 게시한다(`slack_send_message`의 `thread_ts`에
본 게시물의 `message_ts`를 지정). `@here`는 본 게시물에만·스레드에는 붙이지 않는다.

- 최대 5세션까지. 초과분은 마지막 스레드 답글 끝에 「그 외 N건(session_id 열거)」
- `recommended_op` → 조작명/안내문 대응:
  - `reset` → 「면접 횟수 리셋」(⚠ 세션 삭제 + 리포트 비표시 + 취소 불가. 사전에 리포트 확인)
  - `reanalyze_applicant` → 「지원자용 리포트 재분석」
  - `reanalyze_company` → 「기업용 리포트 재분석」
  - `revert` → 「반려」
  - `dev_config` → 「dev 대응: 대상 기업의 config.yaml 배치(CS 드롭다운 조작으로는 고쳐지지 않음)」
- `{기업명}`은 company_name, 없으면 「귀사」
- jobCode를 추출했으면 ①에 `/jobs/{job_code}/dashboard/interview-logs`를 병기, 없으면 절차만
- 리포트 링크: `https://company.entry-interview.app0-ai.example/company-report/{session_id}`
- 개인정보: 스레드에도 지원자 발화·VH 응답 본문은 싣지 않는다. 플레이스홀더 `{지원자명}{면접URL}{문의처}`는 CS가 보완

**스레드 답글 포맷(1세션=1답글):**
```
🚨 대응 필요 세션({i}/{n})｜사상: {event_plain}
session_id: {session_id} / user_id: {user_id} / 발생: {ts_jst}
상세·리포트: https://company.entry-interview.app0-ai.example/company-report/{session_id}

①【사내 CS 대응】권장 조작: {조작명}
   web 면접 로그 상세 드로어 >「···」>「{조작명}」
   {jobCode 추출 시: /jobs/{job_code}/dashboard/interview-logs}
   {reset인 경우: ⚠ 세션 삭제 + 리포트 비표시 + 취소 불가. 사전에 리포트 확인}
   → 조작 완료 후 ②를 지원자에게 송부(필요한 경우)

②【지원자용 문안(복사해 붙여 넣기·대응 완료 후 송부)】
   {지원자명} 님
   AI 면접 도중 오류가 발생하여 불편을 드려 죄송합니다.
   {reset 시: 응시 횟수를 리셋했사오니, 번거로우시겠지만 다시 응시해 주시기 바랍니다.}
   {reanalyze 시: 리포트를 다시 생성했습니다.}
   {면접 URL or 리포트 URL} / 문의: {문의처}

③【고객 기업(HR)용 속보】
   {기업명}의 지원자 1명이 AI 면접에서 {event_plain}을(를) 겪었습니다. {대응} 완료했습니다.
   대상: session_id {session_id}({ts_jst})
```

- 게시에 실패하면 1회 재시도. 다시 실패해도 본 요약에 추기하거나(편집 불가이므로) 다음 사이클로 이월하지 않고,
  메인 응답에 「스레드 게시 실패(session_id 열거)」를 기록하고 계속한다(본 요약은 게시 완료이므로 이중 게시하지 않는다)
````

- [ ] **Step 2: 삽입 확인**

Run:
```bash
cd /Users/dev2/work/app1-frontend-4 && grep -n "### 4.5 진행 불가 스레드 답글\|### 5. 후처리" .claude/skills/prod-error-watch/SKILL.md
```
Expected: 4.5가 5.보다 앞 줄 번호로 나온다.

- [ ] **Step 3: @here 룰과의 정합 확인**

「### 4. Slack 게시」의 @here 룰(발동 조건)에 스레드는 본 ts에 연결된다는 내용이 모순되지 않는지 눈으로 확인.
필요하면 @here 룰 끝에 1줄 추기:
```markdown
  - confirmed_blocking_sessions가 있으면 본 게시 후 단계 4.5에서 스레드 답글을 단다(@here는 본 게시물에만)
```

- [ ] **Step 4: Commit(사용자가 원할 때만)**

```bash
cd /Users/dev2/work/app1-frontend-4 && git add .claude/skills/prod-error-watch/SKILL.md && git commit -m "prod-error-watch: 진행 불가 스레드 답글(단계 4.5)과 사상→CS 조작 매핑을 추가"
```

---

## Task 5: 드라이런 검증(포맷 조립·PII 없음)

실제 blocking 인시던트를 기다리지 않고, 샘플 데이터로 스레드 문안 조립이 깨지지 않는지·개인정보가 섞이지 않는지 확인한다.

**Files:**
- 읽기 전용(SKILL.md의 포맷과 매핑)

- [ ] **Step 1: 샘플 confirmed_blocking_sessions로 3개 패턴의 문안을 실제로 조립**

다음 샘플(과거의 실제 세션 ID를 써도 되지만 발화/응답 본문은 사용하지 않음)로 메인이 문안을 조립하고 출력을 눈으로 확인한다:
- reset 예: `{session_id: 90394a58-..., user_id: abaa16e5-..., ts_jst: "6/19 16:16", event_plain: "VH 응답을 가져오지 못해 면접 계속 불가", recommended_op: "reset", company_name: "company2", job_code: "company2-xxx"}`
- reanalyze_applicant 예: `{session_id: <임의>, user_id: null, ts_jst: "...", event_plain: "지원자용 리포트 생성 오류(랜딩 화면 로딩 지속)", recommended_op: "reanalyze_applicant", company_name: null, job_code: null}`
- reanalyze_company 예: `{recommended_op: "reanalyze_company", event_plain: "기업용 리포트 생성 오류", ...}`

Expected:
- 3블록이 깨지지 않고, 권장 조작명·⚠주의(reset만)·jobCode 병기(추출 시만)·기업명 fallback(null→「귀사」)이 올바르게 분기
- 발화·VH 응답 본문이 전혀 포함되지 않음
- 리포트 링크가 `company-report/{session_id}` 형식

- [ ] **Step 2: blocking 없음·회복 완료에서 스레드가 나가지 않는 것 확인**

최근의 평상 사이클(예: cycle #39나 #40의 로그)로 재집계 → 서브에이전트 판정이 confirmed_blocking_sessions=[]가 되고 단계 4.5가 건너뛰어지는(스레드를 내지 않는) 것을 절차상으로 확인.

- [ ] **Step 3: 설계서와 커버리지 대조**

`docs/work/plan/2026/20260621-prod-error-watch-blocking-thread-design.md`의 섹션 2~7을 하나씩 보고 Task 1~4 중 어느 것이 구현하는지 대응시켜 누락이 없는지 확인. 누락이 있으면 태스크 추가.

---

## Self-Review(계획 작성자의 확인·기록)

- **Spec coverage**: 설계§2(트리거/blocking 재분류)=Task1+Task3, §3(조작 매핑)=Task2, §4(포맷/복수/cap/@here)=Task4, §5(데이터 흐름/SKILL 반영)=Task3+Task4, §6(PII)=Task4+Task5, §7(오류 내성)=Task4 Step1. 커버 완료.
- **Placeholder scan**: 포맷 안의 `{...}`는 CS가 보완하는 의도적 플레이스홀더(구현 시 미확정 값이 아님). TBD/TODO 없음.
- **Type consistency**: recommended_op 열거(reset/reanalyze_applicant/reanalyze_company/dev_config/revert)를 Task3·Task4에서 일치. confirmed_blocking_sessions/should_at_here 단어를 Task3·Task4에서 일치.
- **판단 보류점(사용자 리뷰에서 확인)**: Task1의 「config-not-found와 task-fail 계열은 blocking:false 유지」, 「update-500도 blocking화」의 선 긋기.
