# interview_response의 멱등화 설계·구현 계획

작성일: 2026-09-11
최종 갱신: 2026-09-11
상태: 진행 중

## 이 파일의 역할

D-4의 결정(backend의 멱등화)에 기초한 설계와 구현 TODO를 둔다. 결정 경위는 discussion, 사실과 근거는 bug를 참조하며 다시 싣지 않는다.

- 상류: `bug/2026/20260911-pinpoint-practice-response-delay.md`, `discussion/2026/20260911-pinpoint-practice-response-delay.md`(D-3 / D-4)
- 문서의 정본 리포지토리: app1-frontend
- **구현 리포지토리: app1-ai-backend**(`../app1-ai-backend`)

## 전제

브라우저의 네트워크 계층이 HTTP/3 → HTTP/2 fallback 시에 같은 요청을 재전송하면, backend는 첫 번째를 처리 완료로 인식하지 못해 같은 턴을 다시 생성한다. 그 결과 지원자가 듣지 않은 발화와 중복된 답변이 이력·리포트에 남는다. 이를 backend 쪽에서 막는다.

따르는 결정: D-3(대책을 세움), D-4(backend의 멱등화).

스코프 밖:

- 문제 A(옛 `/v3/` 라우트) — D-1 / D-2가 미결
- LB의 HTTP/3 비활성화 — D-4에서 이번에는 채택하지 않기로 결정
- 프런트의 `timeout` 추가·송신 완료 가드 — D-4에서 효과가 없다고 판단
- `force_end` 4850ms 재검토 — D-5가 미결

## 설계

### 용어

| 말 | 의미 |
|---|---|
| 투과 재전송 | 브라우저의 네트워크 계층이 JS 계층에 알리지 않고 동일한 요청을 재전송하는 것. 애플리케이션에서 보면 느린 요청 1건 |
| 처리 완료 턴 | 어떤 `client_turn`에 대해, 지원자 발화와 면접관 응답의 쌍이 이미 대화 이력에 기록된 상태 |

### 플로우

```mermaid
flowchart TD
    A[POST /api/interview_response/] --> B[load_session]
    B --> C{request.reset?}
    C -- true --> R[reset_to_previous_state<br/>→ 통상 처리] --> G
    C -- false --> D{기존 세션?}
    D -- no --> G[get_interview_response<br/>LLM 생성]
    D -- yes --> E{같은 client_turn의 지원자 발화가<br/>같은 텍스트로 이력에 있고<br/>바로 뒤에 면접관 응답이 있는가?}
    E -- no --> G
    E -- yes --> H[기록된 응답을 반환<br/>LLM을 호출하지 않음<br/>save_session / upload_dialogue_log를 등록하지 않음]
    G --> I[save_session / upload_dialogue_log를<br/>BackgroundTask로 등록]
    I --> J[응답 반환]
    H --> J
```

판정은 4개 조건을 모두 충족할 때만 「처리 완료」로 한다.

1. `request.reset == False`(끼어들기 후의 재전송은 의도적인 재생성이므로 대상 외. `reset_to_previous_state`가 되감는다)
2. 기존 세션이 읽혔다(`session is not None`)
3. `client_turn`이 일치하는 지원자 발화가 이력에 있고, **`applicantText`가 일치한다**
4. 그 바로 뒤에 면접관의 응답이 기록돼 있다

텍스트 일치를 조건에 넣는 이유: 같은 `client_turn`으로 내용이 다른 요청이 온 경우에는 신규로 처리하게 한다.

고르지 않은 안: `request_index`만으로 판정한다. 투과 재전송이든 끼어들기 재전송이든 같은 값이 되므로, 정상적인 재생성을 잘못 거부한다.

고르지 않은 안: `dialogue_manager.py:326-328`의 주석 처리된 turn 검증을 예외로 되살린다. 500이 되어 프런트가 3회 재시도해 더 나빠진다(D-4 §이유).

**대상 외가 되는 케이스**: `client_turn == 0`(페이지 초기화 시의 priming 호출)은 지원자 발화가 대화 이력에 기록되지 않으므로(`dialogue_manager.py:466`의 `if client_turn != 0`) 이 멱등화가 적용되지 않는다. 기존에 알려진 「인사 2회」(`coldstart-tokenize-freeze-d`의 연쇄)는 별개 문제로 남는다.

### 데이터

**신규 테이블·신규 컬럼은 없다.** 기존 것을 읽기만 한다.

| 참조 대상 | 역할 |
|---|---|
| `DialogueLogger.dialogues`(`app/services/dialogue_logger.py:38`) | 각 턴의 발화. `client_turn` / `text` / `user` / `virtual_human` / `section` / `sub_status` / `is_finished`를 가진다. `get_dialogues()`(:91)로 가져올 수 있다 |
| `InterviewSession.request_index` | 기존 컬럼. `save_session`의 stale 가드(`app/services/session_manager.py:55`)에서 이미 쓰고 있다. 이번에는 참조만 하고 변경하지 않는다 |

세션은 pickle화해 `InterviewSession.data`에 저장하므로, `DialogueLogger`의 내용은 세션 복원 시 그대로 읽을 수 있다.

### API·화면

엔드포인트·요청·응답의 형태는 **변경하지 않는다**. `InterviewResponseModel`(`app/api/v1/interview_response.py:72-96`)과 같은 형태로, 기록된 값을 채워 반환한다.

| 필드 | 처리 완료 시 반환하는 값 |
|---|---|
| `request_index` | 요청의 `requestIndex` |
| `interviewer_response` | 기록된 면접관 발화 |
| `is_finished` / `post_section` / `post_sub_status` | 기록된 면접관 발화 엔트리의 값 |
| `pre_section` / `pre_sub_status` | 기록된 지원자 발화 엔트리의 값 |
| `should_acknowledge_next_user_response` | `dialogue_manager`의 현재 값 |

화면 측 변경은 없다. 프런트는 통상의 200 응답으로 받아 같은 발화를 한 번만 재생한다.

### 관측

처리 완료로 판정했을 때 `logger.warning`을 남긴다. 문구에 `session_id` / `client_turn` / `request_index`를 포함해, 발생 빈도를 나중에 셀 수 있게 한다.

## TODO

### Step 1: 멱등화 구현(app1-ai-backend)

작업 위치: `../app1-ai-backend/docs/worktrees/interview-response-idempotency`(브랜치 `fix/interview-response-idempotency`, `origin/main`의 `36007151` 시작점)

- [x] `app/services/dialogue_logger.py`에 `find_recorded_turn(client_turn, applicant_text)`을 추가(`dialogues`를 훑어, `client_turn`과 `text`가 일치하는 지원자 발화 바로 뒤에 있는 같은 턴의 면접관 응답을 쌍으로 반환. 없으면 `None`)
- [x] `app/api/v1/interview_response.py`의 `get_interview_response` 호출 전에 판정을 추가. 처리 완료라면 기록된 응답을 반환하고, `get_interview_response`도 2개의 `background_tasks.add_task`도 실행하지 않는다
- [x] 처리 완료 판정 시의 `logger.warning("Duplicate request detected: ...")`를 추가(`session_id` / `user_id` / `turn` / `request_index` 포함)
- [x] 테스트 10개 추가(`tests/app/services/test_dialogue_logger_find_recorded_turn.py` 6개 / `tests/app/api/test_interview_response.py` 4개)
- [ ] PR 작성·리뷰·머지

확인 결과(2026-09-11):

- `tests/app/api/test_interview_response.py` + `tests/app/services/test_dialogue_logger_find_recorded_turn.py` = **24 passed**
- 수정 전 코드로 되돌려 실행하면 신규 4개 중 3개가 실패하는 것을 확인 완료(테스트가 제 기능을 하는지 확인)
- `black --check` / `isort --check` / `ruff check` 모두 통과

확인 방법(실적): `.env`는 쓰기가 차단되므로 만들지 않고, 환경 변수를 직접 지정해 실행했다.

```bash
cd ../app1-ai-backend/docs/worktrees/interview-response-idempotency
DATABASE_URL='sqlite:///:memory:' VERSION='0.0.0-test' TITLE='test' ENV='test' \
  python3 -m pytest tests/app/api/test_interview_response.py \
                    tests/app/services/test_dialogue_logger_find_recorded_turn.py -q
```

커밋에 `Co-Authored-By`는 붙이지 않는다(ai-backend의 규약).

### Step 2: 운영에서의 확인

- [ ] 배포 후 `logger.warning` 건수를 집계해 투과 재전송의 실제 발생 빈도를 파악한다
- [ ] 재발 시 이력이 오염되지 않은 것을 GCS의 대화 이력으로 확인한다

확인 방법:

```bash
gcloud logging read 'resource.labels.service_name="api-service1-production" AND textPayload:"Duplicate request detected"' \
  --project=app1-service1-prod --limit=100 --format='value(timestamp,textPayload)'
```

## 참조

- `../app1-ai-backend/app/api/v1/interview_response.py:106-200` — 대상 엔드포인트. `load_session` → `reset_to_previous_state` → `get_interview_response` → `background_tasks.add_task` 순
- `../app1-ai-backend/app/api/v1/interview_response.py:72-96` — `InterviewResponseModel`
- `../app1-ai-backend/app/services/dialogue_logger.py:38,46-67,91` — 대화 이력의 보관과 취득
- `../app1-ai-backend/app/services/session_manager.py:45-64` — 기존의 stale 가드(같은 사상의 선례)
- `../app1-ai-backend/app/services/dialogue_manager.py:326-328` — 주석 처리된 turn 검증. 예외로 만들지 않는다
- `../app1-ai-backend/app/services/dialogue_manager.py:532-` — `reset_to_previous_state`(`reset=True`를 대상 외로 하는 근거)
