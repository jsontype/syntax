# 화면 녹화 취소로 응시 횟수만 소비되고 면접 기록이 남지 않는다

작성일: 2026-10-29
최종 갱신: 2026-10-29
상태: 진행 중
시작점: 문의

## 이 파일의 역할

응시 횟수(`user_interview_counts.count`)와 면접 기록(`interview_sessions`)이 어긋나는 증상, 원인, 수정 필요 여부를 둔다. 수정 설계는 discussion → plan.

- 하류: `discussion/2026/20261029-interview-count-session-mismatch.md`
- 관련: 고객사 정례 회의에서의 보고(2026-10-29), 사내 Slack 스레드 https://company1.slack.com/archives/C0000000003/p0000000000000000?thread_ts=0000000000.000000&cid=C0000000003

## 환경·증상

- 발견일: 2026-10-29(고객사 정례 회의에서 보고)
- 환경: 불명(고객사 담당자의 조작. 운영인지 검증 환경인지는 미확인)
- 대상 기업: company49. 모집: 불명
- 디바이스·브라우저: 불명(화면 녹화 모달이 표시되었으므로 PC로 추정. 미확인)
- 표시된 에러: 없음

### 재현 절차·재현성

1. 1번째: 끝까지 응시한다
2. 2번째: 튜토리얼을 건너뛰고 → 「면접을 시작하시겠습니까?」에서 「면접 시작」→ 「화면 녹화를 허용해 주세요」에서 「취소」
3. 3번째: 끝까지 응시하고 완료 화면으로 이동한다

재현성: 코드상 절차 2를 밟으면 매번 발생한다(§코드 조사).

### 기대값과 실제 동작

| 항목 | 기대값(고객사) | 실제 동작 |
| --- | --- | --- |
| 응시 횟수 소비 | 3회 | 3회(「면접 시작」을 누른 시점에 소비) |
| 완료 화면 | 3건·3번째 결과는 「3회차」 | 2건만. 3번째 결과가 「2회차」로 표시되고 「다시 응시」 버튼도 나오지 않음 |
| 마이페이지 | — | 응시 상한으로 표시 |
| 면접 이력 | 3건 | 2건만 |
| 관리 화면의 실시 횟수 | 3회 | 2회 |

### 원문

사내 공유(인명은 치환):

> 오늘 company49 고객사 정례 회의에서 응시 횟수 카운트에 관한 결함 보고가 있었습니다.
>
> ■ 현상
> 화면 녹화 대화상자에서 취소한 회차가 응시 횟수로는 소비되는데 완료 화면·면접 이력·관리 화면에는 표시되지 않아 횟수가 어긋남
>
> ■ 재현 절차([고객사 담당자]의 조작)
> 1. 1번째: 끝까지 응시
> 2. 2번째: 튜토리얼 건너뛰기 → 「면접을 시작합니다」에서 「시작」→ 화면 녹화 대화상자에서 「취소」
> 3. 3번째: 끝까지 응시하고 완료 화면으로 이동
>
> ■ 현 상황
> ·응시 횟수: 3회 소비(「시작」을 누른 시점에 카운트)
> ·완료 화면: 2건만 표시. 3번째 결과가 「2회차」로 표시되고 「다시 응시」 버튼도 나오지 않음
> ·마이페이지: 응시 상한으로 표시
> ·면접 이력: 2건만 표시
> ·관리 화면: 응시 횟수가 「2회」로 표시
>
> ■ 고객사의 우려
> 학생에게는 "2번밖에 응시하지 않았는데 응시할 수 없다"로 보이고, 문의를 받은 운영 담당자도 관리 화면에서 원인을 알 수 없음
>
> ■ 고객사의 요청 사항
> ·【필수】 관리 화면의 응시 횟수를 실제 횟수(3회)로 표시
> ·【가능하면】 완료 화면·면접 이력에도 취소한 회차를 「응시 완료·내용 없음」으로 표시(표시 방법은 상의)

보관처: 위 Slack 스레드.

## 사실

### 타임라인

로그는 확보하지 않았다(코드로 원인이 확정되었기 때문).

### 코드 조사

app1-frontend / web은 `release/20261104`, app1-ai-backend는 `release/20261104`에서 확인.

**횟수 +1**

- `src/components/features/interview-limit-confirmation-modal/interview-limit-confirmation-modal.tsx:150`에서 「면접 시작」을 누를 때 `POST /api/users/[userId]/jobs/[jobId]`(`src/app/api/users/[userId]/jobs/[jobId]/route.ts:144`)를 호출해 `user_interview_counts.count`를 +1한다. 호출하는 곳은 여기뿐이다
- 이 모달은 check-job-state에서만 나온다. `interviewLimit`이 null인 모집에서는 모달을 띄우지 않고 면접 화면으로 진행하며 카운트하지 않는다(`src/components/contents/interview-setup/check-job-state/check-job-state.tsx:74`). entry 이외의 서비스는 check-job-state를 거치지 않는다

**면접 기록(`interview_sessions`) 생성**

- INSERT는 ai-backend의 `SessionManager.save_session` 1곳뿐이다(`app/services/session_manager.py:80`). 호출하는 것은 `POST /api/interview_response/` 처리 후의 백그라운드 처리뿐이며, 동시에 대화 로그(GCS)도 업로드한다(`app/api/v1/interview_response.py:214`, `:231`)
- 프런트는 화면 녹화 허용으로 녹화가 시작되고 초기 설정이 끝난 뒤 turn 0의 `interview_response`(내용은 이름·대학명으로 만드는 자기소개문)를 보낸다. 인사 음성 준비보다 앞선다(v2: `src/components/features/v2/engine1-viewer/components/vh-orchestrator.tsx:247` → `hooks/use-create-animation-request.hook.ts:191`, v1: `src/components/features/engine1-viewer/engine1-viewer.tsx:362`)
- 「화면 녹화를 허용해 주세요」의 취소는 AI 면접 스텝의 처음으로 되돌리기만 한다(`src/components/features/start-recording-modal/start-recording-modal.tsx:23`)

**각 화면이 참조하는 값**

| 화면 | 참조하는 값 |
| --- | --- |
| 시작 확인 모달·마이페이지의 시작 제어·완료 화면의 「다시 응시」와 제출 모달 | `user_interview_counts`(`GET /api/users/[userId]/jobs/[jobId]`) |
| 완료 화면(제출·리포트 계열의 도착 화면)·면접 이력 | 리포트가 생성된 `interview_sessions`만(`result-with-submission.tsx:136`, `result-with-report.tsx:108`, `recruitment-flow/interview-history/interview-history.tsx:37`). 「N회차」도 같은 집합으로 센다 |
| 관리 화면(web) 면담 로그의 실시 횟수 | 채용 플로우의 회차 + 어느 회차에도 연결되지 않은 `interview_sessions`(web `libs/composites/interview-log/attempts-sql.server.ts:18`, `:31`) |
| 자동 제출 배치(daily·minutely) | `interview_reports`의 건수(`src/services/batch/auto-submission.ts:250`) |

### 확정 사실

- 횟수는 「면접 시작」에서 +1되고, `interview_sessions`는 화면 녹화를 허용해 turn 0을 ai-backend가 처리했을 때 만들어진다. 이 사이에 이탈(취소·탭 닫기 등)하면 횟수만 소비되고 기록이 남지 않는다
- 변경 전에는 레코드와 대화 로그를 같은 turn 0 처리에서 쓰므로, "레코드는 있는데 대화 로그가 없는 회차"는 존재하지 않았다

### 미확정 사항

- 운영에서 같은 어긋남이 발생한 지원자 수(`user_interview_counts.count`와 `interview_sessions` 건수의 차이). 확인 방법: BigQuery의 EXTERNAL_QUERY로 둘을 대조한다
- 보고된 환경·모집

## 원인

횟수(`user_interview_counts`)와 면접 기록(`interview_sessions`)을 서로 다른 시점에 만들고 있고, 화면마다 어느 쪽을 보는지가 다르기 때문이다. 횟수는 「면접 시작」을 누를 때, 기록은 화면 녹화를 허용한 뒤 turn 0 처리 시에 만들어진다.

## 수정 필요 여부

필요.

- 영향 범위: 횟수 제한이 있는 모집에서 「면접 시작」부터 turn 0까지의 사이에 이탈한 회차 전부(건수는 미집계)
- 결정해야 할 논점: 어느 쪽 생성 시점에 맞출지, 생성 실패 시 처리, 내용 없는 회차의 표시, 릴리스 순서(→ discussion)
