# 통합 플로우 세션(전형 전체 세션 관리) — 조사 자료

작성일: 2026-08-15
최종 갱신: 2026-08-15
상태: 완료(구현 계획은 [20260815-unified-flow-session-implementation.md](20260815-unified-flow-session-implementation.md))

## 0. 조사 목적

AI 면접의 `InterviewSession`과는 별도로, 채팅 전형·폼 전형·개인정보 입력·동영상 시청 등
전형 플로우 전체를 묶는 세션을 새로 만들려고 한다. 목표는 다음 두 가지다.

1. **재개**: 채팅까지 답변하고 이탈한 지원자가 다음에 로그인했을 때 다음 단계(폼)부터 답변할 수 있다
2. **부분 리포트**: 채팅까지 답변했다면, 리포트 쪽에서 채팅 답변 내용을 표시할 수 있다

이를 위해 사실로서 다음 6가지를 확인했다.

1. 「세션」이라는 이름이 붙은 것이 현재 몇 개이고, 각각 무엇을 갖고 있는가(§1)
2. 전형 플로우(routeUrls)의 구조와 단계 진행이 어떻게 제어되는가(§2)
3. 각 단계의 답변이 어디에 저장되는가(§3)
4. 중도 이탈 → 재로그인 시의 현재 동작(§4)
5. 리포트가 어떤 데이터를 바탕으로 만들어지는가(§5)
6. app1(web)과의 계약에서 깨지기 쉬운 부분은 어디인가(§6)

---

## 1. 「세션」 현황 정리

「세션」은 현재 **인증 계열 4개·진행 계열 5개**가 함께 존재하고, 역할이 겹치는 것은 없지만,
**「지원자가 플로우의 어느 단계까지 진행했는가」를 갖고 있는 것은 하나도 없다**.

### 1-1. 인증 세션

| 이름 | 실체 | 단위 | 수명 | 정의 |
|---|---|---|---|---|
| next-auth 세션 | JWT cookie(adapter 없음) | 사용자 | 30일(기본값) | `src/libs/auth-options.server.ts`(provider 3종 :204/:229/:274) |
| loginless 세션 | `temporary_ats_sessions` 행 → HS256 JWT → next-auth로 승격 | 지원 | JWT 30분 → next-auth 30일 | `prisma/schema.prisma:504` / `src/libs/session-token.ts:13-35` |
| trial 세션 | 서명 없는 cookie `anonymous_user_id` | 익명 | 1년 | `src/middleware/trial-anonymous-id.ts:9-37` / `src/libs/get-trial-session.ts:20-39` |
| `TemporaryAtsSession` | ATS 진입용 임시 세션(consumed로 소비) | 엔트리 | expiresAt | `prisma/schema.prisma:504-529` |

`session.user`에는 DB에서 다시 조회한 사용자 정보(ids/email/성명 등)와, JWT에 넣어 둔 지원 컨텍스트
(`company_code` / `job_code` / `job_id` / `ats_integration` / `ats_id` / `client_entry_id`)가 실린다
(`src/libs/auth-options.server.ts:500-522`). 로그인할 때 `JobApplicant`를 반드시 upsert한다(:432-456).

### 1-2. 진행 상황 세션

| 이름 | 대상 | 저장 위치 | 생성자 | 상태 |
|---|---|---|---|---|
| Route Plan(`route_control_state`) | 전형 플로우의 현재 단계 | **sessionStorage만** | entry controller | 가동 중. **탭을 닫으면 사라진다** |
| `InterviewSession` | AI 면접 1회 | DB | **ai-backend의 save_session만**(FE는 create하지 않음) | 가동 중 |
| `UserFormSession` | /interview-forms 계열의 응시 1회 | DB | FE API | 가동 중(company8 등 구계통만) |
| `UserEntryMovieSession` | 녹화 전형의 진행 상황 | DB | FE lib | **진행 컬럼이 모두 죽어 있다**(§1-3) |
| Redis `session:{id}:interviewHistory` | AI 면접 발화 이력 | Redis(TTL 1일) | 면접 화면 | 가동 중. 면접 중 표시·복원 전용 |

### 1-3. 「중간 상태」 설계는 3번 시도했지만, 3번 모두 연결이 끊겨 있다

| 컬럼 | 의도한 값 | 실제 |
|---|---|---|
| `user_form_sessions.session_status`(schema:538) | started/in_progress/completed/abandoned | started→completed의 2개 값만 쓰인다. in_progress로 올리는 API(`src/app/api/user-form-sessions/[sessionId]/route.ts:121-127`)는 호출하는 곳이 없다 |
| `user_form_responses.is_completed`(schema:568) | true/false | **항상 false**. 클라이언트 전송 타입에 `isCompleted`가 없다(`use-form-response.hook.ts:10-20`) |
| `user_entry_movie_sessions.interview_status`(schema:696) | 0/1/2 | **항상 0**. `2`를 세우는 `/complete`(`src/libs/entry-movie-session.server.ts:246-249`)를 호출하는 곳이 src 아래에 0건 |
| `user_entry_movie_sessions.current_entry_movie_question_id`(schema:697) | 재개 위치 | 갱신 API가 없어 사실상 죽은 컬럼 |

→ 통합 세션을 만든다면, **이 죽은 컬럼들을 되살리기보다 책임이 분명한 새 테이블을 추가하는 편이 안전하다**
(기존 컬럼은 녹화 전형 전용의 의미를 갖고 있어, 전형 플로우 전체의 진행 상황과는 단위가 맞지 않는다).

### 1-4.
