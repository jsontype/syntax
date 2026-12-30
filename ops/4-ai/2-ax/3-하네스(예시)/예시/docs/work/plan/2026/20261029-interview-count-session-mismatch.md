# 면접 화면을 열었을 때 면접 기록 생성 설계·구현 계획

작성일: 2026-10-29
최종 갱신: 2026-10-30
상태: 진행 중

## 이 파일의 역할

discussion의 결정에 기반한 3개 리포지토리의 설계와 구현 TODO를 둔다. 결정 경위는 discussion, 사실은 bug를 참조한다.

- 상류: `bug/2026/20261029-interview-count-session-mismatch.md`, `discussion/2026/20261029-interview-count-session-mismatch.md`
- 관련: app1-frontend [#6094](https://github.com/company1/app1-frontend/pull/6094)·[#6095](https://github.com/company1/app1-frontend/pull/6095)(service1 이력), app1 [#3465](https://github.com/company1/app1/pull/3465), app1-ai-backend [#2514](https://github.com/company1/app1-ai-backend/pull/2514)(모두 release/20261104), app1-ai-backend [#2516](https://github.com/company1/app1-ai-backend/pull/2516)(제거, release/20261125), 문서 app1-frontend [#6079](https://github.com/company1/app1-frontend/pull/6079)
- 정본 리포지토리: app1-frontend

## 전제

횟수(`user_interview_counts`)와 기록(`interview_sessions`)이 서로 다른 시점에 만들어져 어긋난다. 기록을 면접 화면을 열었을 때 만들도록 바꾼다.

따르는 결정: D-1~D-10.

스코프 밖: 횟수 +1 시점(D-3), AI 면접의 완료 화면·면접 이력 표시(D-6), 자동 제출(D-8), 구제 배치의 코드.

## 설계

### 용어

- 내용 없는 회차: 면접 화면을 열어 레코드는 생겼지만 turn 0까지 진행하지 않은 회차. `data`가 빈 바이트열인 채로 남는다
- 생성: 프런트가 면접 화면을 열었을 때 `interview_sessions` 행을 만드는 것. 같은 id가 있으면 아무것도 하지 않는다

### 플로우

```mermaid
sequenceDiagram
  participant S as 면접 화면(FE / web 프리뷰)
  participant API as PUT /api/interview-sessions/{id}
  participant DB as interview_sessions
  participant BE as ai-backend /api/interview_response/

  S->>API: 화면을 열었을 때(화면 녹화 모달보다 앞)
  API->>DB: 없으면 생성(ON CONFLICT DO NOTHING)
  alt 실패
    S->>API: 1초 간격으로 합계 3회까지
    Note over S: 3회 실패 → turn 0도 인사도 보내지 않고 멈춤(에러 화면 없음)
  end
  Note over S: 화면 녹화 허용(튜토리얼·모바일은 자동)
  S->>BE: 생성 성공을 기다린 뒤 turn 0
  BE->>DB: save_session(행이 있으면 갱신하고 빈 열을 채움 / 없으면 INSERT + warning)
```

구제 배치가 내용 없는 회차를 가져갔을 때: 리포트 계열 4개 API의 `has_enough_answered_turns`가 `data` 길이를 보고 0이면 대화 로그를 읽지 않고 skipped(info 로그). 기존의 「3왕복 미만」과 마찬가지로 report_skip_reason을 기록하므로 다음부터는 구제 배치 대상에서 제외된다.

### 데이터

`interview_sessions`(변경 없음. 생성 시의 값):

| 열 | 프런트의 생성 시 | 이후 |
| --- | --- | --- |
| `id` | 면접 ID(URL의 sessionId) | — |
| `user_id` | 로그인 중인 사용자(없으면 체험 세션). 프리뷰는 담당자 | — |
| `job_applicant_id` | null(기본값) | 기존대로 |
| `request_index` | 0 | ai-backend가 저장할 때마다 갱신 |
| `data` | 빈 바이트열 | ai-backend가 turn 0 이후 pickle을 저장 |
| `session_date` | 생성 시각 | — |
| `is_finished` | false(기본값) | 기존대로 |
| `finish_type` | null | 기존대로 |
| `started_at` | null | ai-backend가 최초에만 넣음(기존대로) |
| `ended_at` | null | 기존대로 |
| `post_process_attempts` | 0(기본값) | 구제 배치 |
| `video_url` | null | 동영상 합성 |
| `transcript_url` | null | ai-backend |
| `ats_id` | 서버 측 세션의 값(없으면 null) | — |
| `ats_integration` | 서버 측 세션의 값(없으면 null) | — |
| `client_entry_id` | 서버 측 세션의 값(없으면 null) | — |
| `interview_type` | turn 0과 같은 계산(`src/libs/interview-response-scope.ts`. cookie `interview_url`의 `/interview/` 다음. 선발 씬은 null) | — |
| `scene_type` | 그 화면의 sceneType(ai-backend에 보내는 값과 동일) | — |
| `sections` | `[]`(기본값) | ai-backend가 비어 있으면 채움 |
| `created_at` | 생성 시각(기본값) | — |
| `deleted` | false(기본값) | 기존대로 |
| `deleted_at` | null | 기존대로 |
| `updated_at` | 생성 시각(기본값) | 갱신할 때마다 |
| `job_id` | 서버 측 세션의 job_id(없으면 null). 프리뷰는 null | — |
| `user_applicant_summary_id` | null | ai-backend가 최초에만 넣음(기존대로) |

migration 없음.

### API·화면

**app1-frontend `PUT /api/interview-sessions/[sessionId]`**(`src/app/api/interview-sessions/[sessionId]/route.ts`. DB 처리는 `libs/resources/interview-sessions/interview-sessions.server.ts`의 `createInterviewSessionIfAbsent`)

- body: `{ sceneType, interviewType }`(sceneType은 비어 있지 않은 50자 이내 문자열, interviewType은 50자 이내 문자열 또는 null. 다르면 400)
- 본인: 로그인 세션 → 없으면 체험 세션의 cookie(ai-backend 프록시와 같은 순서). `job_id`는 서버 측 세션
- `createMany({ skipDuplicates: true })`. 만들었으면 201 / 자신의 행이 이미 있으면 200(아무것도 바꾸지 않음) / 타인의 행 403 / 미인증 401 / DB 실패 500

**app1-frontend 생성과 대기**

- `src/hooks/use-interview-session-creation.hook.ts`: 마운트 시 생성을 시작하고 1초 간격으로 합계 3회까지 시도한다. 결과는 면접 ID별로 페이지 안에서 1개 보관하고, `waitForInterviewSession()`이 성공 여부를 반환한다. 실패는 `logAction`(`interview-session-create-error`, turn 0을 보내지 않았을 때는 `dialogue-request-skipped`)
- 시작 지점: v2의 5개 화면은 `VhOrchestrator` → `useCreateAnimationRequest`의 마운트 시. v1의 5개 화면(stt·vad·interview-screen-mobile·presentation·tutorial)은 화면의 맨 앞. v1의 VH는 `dynamic(ssr:false)`로 늦게 마운트되고, 그 사이에도 모달의 취소를 누를 수 있기 때문. 채택하지 않은 안: 각 진입점의 `page.tsx`에서 생성(리로드·프리페치로 늘어나고, 실패를 화면에 전달할 수 없음)
- 대기: 인사를 큐에 올리기 전(v1 `engine1-viewer.tsx`의 `execInitialSettings`, v2 `createGreeting`). turn 0만 멈추면 인사 후 지원자 차례로 넘어가 버리기 때문. 재개(대화 이력 있음)는 기다리지 않는다

**web `PUT /api/interview-sessions/[sessionId]`**(프리뷰 면접용)

- userId는 서버 측 세션(body는 읽지 않음). `createMany({ skipDuplicates: true })`. 201 / 200 / 401 / 400 / 500, 감사 로그 `INTERVIEW_SESSION.PUT`
- `components/contents/interview-screen/v2/preview/utils/ensure-interview-session.ts`에서 합계 3회까지 시도하고, 성공한 뒤 `isFinishedInitialSettings`를 세운다(인사와 turn 0은 이를 기다림)
- 채택하지 않은 안: server component에서 생성(화면이 client component이므로, 실패를 turn 0에 전달하는 구조가 따로 필요)

**app1-ai-backend**

- `save_session`: 행이 있으면 저장하고, `job_id`·`ats_integration`·`ats_id`·`client_entry_id`·`interview_type`·`sections`·`scene_type` 중 빈 열을 채운다. `sections` 이외는 프런트가 생성 시에 넣으므로 실제로 채워지는 것은 `sections`뿐(ai-backend가 면접 순서를 계산하는 값이라 프런트에서는 만들 수 없음). 없으면 변경 전과 같은 INSERT를 하고 warning을 1줄 출력(D-5. Step 6에서 제거)
- `load_session`: `data`가 비어 있으면 None(새 면접)
- `answered_turns.has_enough_answered_turns`: 대화 로그를 읽기 전에 `length(data)`만 SELECT하고, 0이면 답변 0으로 기존 skipped 경로로(info 로그). 행이 없거나 `data`가 있는 경우는 기존대로 읽으며, NotFound도 500 그대로

**service1 면담 이력**(`src/components/shared/service1/history-row/history-row.tsx`, [#6094](https://github.com/company1/app1-frontend/pull/6094)와는 별도 PR [#6095](https://github.com/company1/app1-frontend/pull/6095))

- `reportUrl`이 비어 있는 행은 「리포트 URL」 버튼과 「URL 복사」를 `isDisabled`로. story `WithoutReport` 추가

## TODO

### Step 1: app1-ai-backend(release/20261104, [#2514](https://github.com/company1/app1-ai-backend/pull/2514))

- [x] `save_session`·`load_session`·`answered_turns` 변경과 테스트(black / isort / ruff / pytest 통과)
- [x] 별도 Opus 리뷰(승인 상당, 지적 반영 완료)
- [x] PR 생성·머지(후속 release에 backmerge 완료)

### Step 2: app1-frontend(release/20261104, [#6094](https://github.com/company1/app1-frontend/pull/6094))

- [x] 생성 API(DB 처리는 `src/libs/resources/interview-sessions/interview-sessions.server.ts`의 `createInterviewSessionIfAbsent`)·hook·전체 면접 화면의 시작 지점과 대기
- [x] type-check / lint / format / 전체 테스트
- [x] 별도 Opus 리뷰(지적 반영 완료)
- [x] PR 생성·머지(후속 release에 backmerge 완료)

### Step 2b: service1 면담 이력의 버튼(release/20261104, [#6095](https://github.com/company1/app1-frontend/pull/6095))

- [x] 리포트가 없는 회차의 「리포트 URL」「URL 복사」를 비활성화, story 추가
- [x] type-check / lint / format / 전체 테스트
- [x] PR 생성·머지(후속 release에 backmerge 완료)

### Step 3: app1 web(release/20261104, [#3465](https://github.com/company1/app1/pull/3465))

- [x] 프리뷰 면접의 생성 API·대기
- [x] type-check / lint / format / 변경 부분 테스트
- [x] 별도 Opus 리뷰(승인, 지적 반영 완료)
- [x] PR 생성·머지(후속 release에 backmerge 완료)

### Step 4: QA（dev）

- [ ] 횟수 제한이 있는 모집에서 「화면 녹화를 허용해 주세요」를 취소 → 관리 화면의 실시 횟수에 반영된다. 횟수와 레코드 수가 일치한다
- [ ] 면접 화면을 리로드해도 레코드가 늘지 않는다
- [ ] 생성 API를 차단 → PUT이 3회 나간 뒤, 인사도 `interview_response`도 나가지 않고 멈춘다(에러 화면 없음)
- [ ] 모바일 튜토리얼(모달 없이 자동 시작)·presentation·service1 `/try`·web 프리뷰에서 면접이 시작된다
- [ ] service1의 면담 이력에서 리포트가 없는 회차의 버튼 2개를 누를 수 없다
- [ ] 내용 없는 회차를 구제 배치가 가져가도 500이 되지 않고 skipped(ai-backend의 로그가 info), report_skip_reason이 기록된다

### Step 5: 릴리스(11/04)

- [ ] 릴리스 담당자에게 「ai-backend를 먼저 배포한 뒤 app1-frontend·web」을 전달한다

### Step 6: ai-backend의 「행이 없으면 생성」 제거(release/20261125, [#2516](https://github.com/company1/app1-ai-backend/pull/2516))

- [ ] 제거 전에 11/04 이후의 warning(행이 없어 INSERT함)이 거의 나오지 않았는지 로그로 확인한다. 나왔다면 프런트의 대응 누락을 먼저 고친다
- [ ] base를 release/20261125로 바꾼다(지금의 base는 클로즈된 app1-ai-backend #2515의 브랜치)
- [ ] 행이 없으면 저장하지 않고 에러 로그를 출력하는 형태로 바꾼다(테스트도 맞춤)

## 참조

- 작업 worktree(브랜치 `fix/create-interview-session-on-screen-open`): `app1-frontend-wt-session-on-open`, `app1-ai-backend-wt-session-on-open-1104`, `app1-wt-session-on-open-1104`
- 사실과 file:line은 bug §코드 조사
