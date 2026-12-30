# Ats1의 연동용 ID와 표시용 ID를 나눠 기록한다 논의 포인트

작성일: 2026-11-12
최종 갱신: 2026-11-13
상태: 진행 중

## 이 파일의 역할

Ats1의 compound_id를 `client_entry_id`로 옮기면서 정해야 하는 논점과, 그 결정·경위를 둔다. 사실은 bug, 설계는 plan에 둔다.

- 상류: `bug/2026/20261112-ats1-compound-id-in-applicant-id.md`
- 하류: `plan/2026/20261112-ats1-compound-id-in-applicant-id.md`
- 관련: PR #6315(이전 수정. 다시 만듦)

## 목록

| #    | 논점                                                                                                                     | 결정                                                                                                                                                             | 상태   |
| ---- | ------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| D-1  | compound_id의 저장 위치                                                                                                     | `client_entry_id`에 넣고 `applicant_id`는 비워 두고 만든다                                                                                                              | 결정   |
| D-2  | 기존 응모(`applicant_id`에 compound_id, `client_entry_id`는 비어 있음)의 처리                                                | 2단계 대조(fallback)를 넣는다. 찾은 행은 고쳐 쓰지 않는다. 기존 행은 D-14의 절차로 고친다                                                                 | 결정   |
| D-3  | 옮겨 적을 때 `applicant_id`의 compound_id를 비울지                                                                | 재입장 때는 비우지 않는다(재검토). D-14의 SQL로 비운다                                                                                                     | 결정   |
| D-4  | 동시 입장으로 유일 제약에 걸렸을 때의 처리                                                                                   | 제약 위반(P2002)을 잡아, 먼저 만들어진 응모의 User로 입장시킨다                                                                                                    | 결정   |
| D-5  | 로그인해서 들어오는 경로(`/ats1`)를 범위에 넣을지                                                                         | 이번에는 대상 외. 이번 흐름(D-14)이 끝난 뒤 따로 대응한다                                                                                                       | 결정   |
| D-6  | `interview_sessions.ats_id` / `client_entry_id`를 범위에 넣을지                                                         | 영향이 없으므로 대상 외                                                                                                                                             | 결정   |
| D-7  | 아젠다 v2의 ATS ID 항목을 ATS 연동 중에도 노출할지                                                                       | ATS 미연동 기업과 Ats1 연동 기업에만 노출한다. 값의 저장 위치는 지금처럼 `applicant_id`                                                                                     | 결정   |
| D-8  | 「ATS ID를 노출하는 모집이 있으면 ATS 연동을 저장할 수 없다」 가드                                                         | 남긴다. Ats1은 미연동과 같게 처리한다                                                                                                                             | 결정   |
| D-9  | 항목명 「ATS ID」를 「연동용 ID」로 바꾸는 범위                                                                               | 마스터의 이름을 바꿔 모든 기업에서 바꾼다                                                                                                                               | 결정   |
| D-10 | 1단계 대조(`client_entry_id`)로 찾은 행의 `applicant_id`가 compound_id 그대로일 때 비울지                 | 재입장 때는 비우지 않는다(재검토). D-14의 SQL로 비운다                                                                                                     | 결정   |
| D-11 | 2단계 대조(`applicant_id`)에서 `client_entry_id`에 값이 있는 행도 대상으로 할지                                           | `client_entry_id`가 비어 있는 행만 대상으로 한다                                                                                                                       | 결정   |
| D-12 | 로그인해서 들어오는 경로(`/ats1`)의 변경 범위(`release/20261125`용)                                                    | `/ats1`에 대응할 때 정한다                                                                                                                                  | 미채택 |
| D-13 | 같은 모집에 같은 compound_id의 응모가 이미 있어 `client_entry_id`의 유일 제약에 걸릴 때의 처리(`release/20261125`용) | `/ats1`에 대응할 때 정한다                                                                                                                                  | 미채택 |
| D-14 | 기존 행(`applicant_id`에 compound_id)을 고치는 절차                                                                      | 릴리스 전에 수동으로 실행하는 SQL로 `client_entry_id`에 복사 → 릴리스 후 SQL로 `applicant_id`를 비운다(company23 → 전체 회사) → 그 이후 릴리스에서 2단계 대조를 없앤다 | 결정   |
| D-15 | Ats1 기업에서 지원자 목록·면담 로그·CSV에 「ATS ID」 열(`applicant_id`)을 노출할지                                       | Ats1의 모든 기업에 노출한다. 공유 URL의 리포트 화면에는 노출하지 않는다                                                                                                        | 결정   |

## 논점별 상세

### D-1. compound_id의 저장 위치

**배경**

Ats1의 로그인리스는 연동용 compound_id를 표시용 `applicant_id`에 넣고 있다(bug §코드 조사). 요청은 「연동용 ID와 표시용 ID를 올바르게 기록할 것」이다. Ats1에서 오는 ID는 compound_id뿐이므로, 그 밖에 `applicant_id`에 넣을 수 있는 값은 없다.

**선택지**

- A: compound_id를 `client_entry_id`에 넣고 `applicant_id`는 비워 두고 만든다. `applicant_id`에는 지원자가 입력한 값만 들어간다
- B: 양쪽에 넣는다(PR #6315의 방식). 표시에 compound_id가 나오는 문제는 남는다

**결정**

A. 요청 측의 요건을 담당자가 정리해 결정(2026-11-12).

**이유**

요청이 문제 삼는 것은 `applicant_id`에 compound_id가 들어가는 것이므로 B로는 해결되지 않는다. ats2·ATS3·web은 이미 「대조는 `client_entry_id`, `applicant_id`는 덮어써질 수 있는 표시용」으로 다루고 있다.

### D-2. 기존 응모의 처리

**배경**

2026-07-21 이후에 만들어진 Ats1 응모는 `applicant_id`에 compound_id가 들어가 있고 `client_entry_id`는 비어 있는 상태다(bug §타임라인). 대조를 `client_entry_id`로만 하면 이 사람들은 재입장 때 기존 응모를 찾지 못한다. 새 User가 생기고 면접 횟수(User×모집 단위로 센다)가 0으로 돌아가며, web에서는 같은 사람이 2행이 된다.

**선택지**

- A: 코드에 fallback을 넣는다. `client_entry_id`로 찾지 못하면 `applicant_id` = compound_id로도 찾고, 찾으면 `client_entry_id`에 옮겨 적는다(PR #6315와 동일)
- B: 릴리스 때 SQL로 기존 행을 고치고, 코드는 `client_entry_id`만으로 대조한다

**결정**

A 중에서 대조 fallback(2단계)만 넣는다. 찾은 행을 `client_entry_id`에 옮겨 적는 처리는 넣지 않는다. 기존 행은 D-14의 절차(수동 실행 SQL로 복사 → SQL로 비우기)로 고친다. 담당자가 결정(2026-11-13. 한때 「옮겨 적는다. SQL은 실행하지 않는다」로 했으나 아래 이유로 재검토했다).

**이유**

- 행을 움직이는 것은 수동 실행 SQL로만 하여, 먼저 1개사에서 시험한 뒤 전체 회사로 넓힐 수 있게 한다. 재입장할 때마다 코드가 고쳐 쓰면 시험하기 전에 전체 회사의 행이 움직인다
- 기업 화면의 `applicant_id`에 compound_id와 지원자 입력값이 섞이지 않게 하려면, 재입장하지 않는 사람의 행도 고쳐야 한다
- Ats1의 행은 `interview_sessions`(`ats_integration = 'ats1'`)의 `ats_id`나 `temporary_ats_sessions`(`ats_integration = 'ats1'`)의 `compound_id`와 대조하면 골라낼 수 있다. 운영 집계(2026-11-12)에서 이 조건으로 8개사 1,571행이 나왔다(bug §확정 사실)

이전 이유:

- 응모 행에는 Ats1의 것이라는 표시가 없어, SQL로 Ats1의 행을 확실하게 골라낼 수 없다. 임시 세션(`temporary_ats_sessions`)과 대조하는 방법은 있지만, 임시 세션이 남아 있는지는 미확인
- A라면 재입장한 사람부터 차례로 고쳐진다
- 재입장하지 않는 사람의 행은 옮겨 적히지 않은 채 남지만 결함은 되지 않는다. 재입장 대조는 fallback으로, web의 ATS에서의 리포트 열람은 `applicant_id` 재조회로 찾을 수 있다. 표시도 바뀌지 않는다(기업 단위 화면은 어느 쪽이든 compound_id가 나오고, 모집 단위의 열은 Ats1에서는 나오지 않는다)
- 나중에 fallback을 없앨 때는 SQL이 필요하다

### D-3. 옮겨 적을 때 `applicant_id`의 compound_id를 비울지

**배경**

D-2에서 옮겨 적는 행은 `applicant_id`에 compound_id가 들어 있다. 그대로 두면 그 사람의 입력란 초깃값에 compound_id가 계속 나온다.

**선택지**

- A: 옮겨 적을 때 `applicant_id`가 compound_id와 같은(지원자가 고쳐 쓰지 않은) 경우에만 비운다
- B: 비우지 않고 남긴다

**결정**

재입장 때는 비우지 않는다. `applicant_id`의 compound_id는 D-14의 SQL로 비운다. 담당자가 결정(2026-11-13. 한때 A로 했으나 D-2 재검토로 재입장 시의 쓰기를 그만뒀다).

**이유**

D-2 재검토와 동일. 행을 움직이는 것은 수동 실행 SQL로만 한다.

이전 이유:

새로운 사람(D-1에 따라 `applicant_id`가 비어 있음)과 기존 사람의 상태가 맞춰진다. compound_id는 같은 시점에 `client_entry_id`로 옮겨 가므로 비워도 잃는 것은 없다. 재입장 대조와 리포트 열람은 `client_entry_id`로 찾을 수 있고, Ats1로의 회신은 `interview_sessions.ats_id`를 사용한다.

### D-4. 동시 입장으로 유일 제약에 걸렸을 때의 처리

**배경**

같은 모집의 유효한 응모에서 `client_entry_id`를 1건까지로 제한하는 부분 unique index가 있다(`job_applicants_job_id_client_entry_id_active_key`). D-1에 따라 `client_entry_id`에 넣으면 이 제약이 Ats1에도 적용된다. 같은 compound_id의 요청이 거의 동시에 2개 오면(더블 클릭·탭 2개) 둘 다 「기존 응모 없음」으로 판단해, 두 번째 응모 생성이 P2002가 된다. 지금 route는 이를 잡지 않으므로 500을 반환한다. 변경 전에는 제약에 걸리지 않고 응모가 2건 생겼다.

**선택지**

- A: P2002를 잡아 다시 한번 찾고, 먼저 만들어진 응모의 User로 입장시킨다(PR #6315, ATS3와 동일). 두 번째 요청이 먼저 만든 User 행은 사용되지 않고 남는다
- B: 잡지 않고 500 그대로 둔다

**결정**

A. 담당자가 결정(2026-11-12).

**이유**

지원자에게 에러를 보이지 않아도 되고, 다른 ATS와 같은 처리가 된다.

### D-5. 로그인해서 들어오는 경로(`/ats1`)를 범위에 넣을지

**배경**

`/ats1`로 들어오면 지원자가 자신의 계정으로 로그인한 뒤 면접에 들어간다. 이때 모든 ATS 공통의 로그인 처리가 `applicantId: token.clientEntryId ?? token.atsId`로 응모를 만든다(`src/libs/auth-options.server.ts:933`). Ats1에서는 compound_id가 `applicant_id`에 들어가고 `client_entry_id`는 비어 있다. 이 경로는 재입장을 이메일 주소로 찾으므로 대조 문제는 없고, 남는 것은 표시 문제뿐이다. PR #6315 조사에 따르면 운영에도 이 경로의 Ats1 응모가 있다.

**선택지**

- A: 11/18의 대상에서 제외하고 로그인리스만 고친다
- B: 범위에 넣는다. 공통 처리를 바꾸므로 ats2 등 다른 ATS의 로그인에 미치는 영향을 다시 조사해야 한다

**결정**

A. 이번(11/18)의 대상에서 제외한다. 하지 않는 것이 아니라 뒤로 미루는 것이며, 이번 흐름(D-14)이 끝난 뒤 따로 대응한다. 담당자가 결정(2026-11-13. 「`release/20261125`용 별도 PR」 → 「별도 PR도 만들지 않는다」 → 「뒤로 미뤄 대응한다」로 재검토했다).

**이유**

- `/ats1`에서도 `client_entry_id`에 쓰면, 같은 사람이 `/ats1`과 `/ats1/v2` 양쪽에서 같은 모집에 들어왔을 때 유일 제약에 걸린다. 이 처리(D-13)를 정해 구현해야 한다
- 바꾸는 곳이 모든 ATS 공통의 로그인 처리(`src/libs/auth-options.server.ts`)라서 11/18에 끼워 넣기에는 무겁다
- `/ats1`의 재입장은 로그인한 계정으로 찾으므로, 이번 코드·SQL 어느 것에도 영향받지 않는다. 나중에 단독으로 넣을 수 있다
- 운영 집계(2026-11-12)에서 `/ats1`로 들어온 Ats1의 행은 656행이다(company39 549, company71 46, company7 24, company72 21, company2 15, company23 1)

「별도 PR도 만들지 않는다」로 했을 때의 이유:

`/ats1`의 재입장은 로그인한 계정(`users.email`) × `job_id`로 응모를 찾는다(`src/libs/auth-options.server.ts:920-934`). Ats1로의 회신도 로그인 시 임시 세션의 compound_id가 토큰에 실려(같은 파일 `:807-820`) `interview_sessions.ats_id`를 사용한다. `job_applicants`의 compound_id는 어디에도 쓰지 않으므로, 지원자가 `applicant_id`를 고쳐 써도 깨지지 않는다. 남는 것은 입력란 초깃값에 compound_id가 나오는 것뿐이다. 반면 `/ats1`에서도 `client_entry_id`에 쓰면, 같은 사람이 `/ats1`과 `/ats1/v2` 양쪽에서 들어왔을 때 유일 제약에 걸리는 문제(D-13)가 새로 생긴다. web의 연동용 URL은 `/ats1/v2`만 출력하므로(`services/web/src/libs/jobs.ts:14`), `/ats1`을 쓰는 기업은 앞으로 늘지 않는다.

이전 이유:

11/18에 끼워 넣는 작업이므로, 모든 ATS 공통 처리를 건드려 영향 범위를 넓히지 않는다. 요청문도 로그인리스를 대상으로 하고 있다.

### D-6. `interview_sessions.ats_id` / `client_entry_id`를 범위에 넣을지

**배경**

요청 측의 요건 정리에서 「영향이 있으면 고치고, 없으면 이번에는 대상 외」로 정해졌다.

**선택지**

검토한 대안 없음. 영향 유무로 정한다.

**결정**

대상 외. 담당자가 결정(2026-11-12). 조건으로, Ats1 로그인리스의 세션 토큰의 `atsId: tempSession.compoundId`(`src/app/api/ats/ats1/loginless/session/route.ts:221`)는 바꾸지 않는다.

**이유**

두 컬럼의 값은 임시 세션의 compound_id에서 세션 토큰과 jwt를 거쳐 들어간다. `job_applicants`에서 값을 가져오는 경로는 없다. 두 컬럼을 읽는 것은 Ats1로의 결과 전송·web의 면접 목록·dbt이며, 어느 쪽도 읽는 값은 바뀌지 않는다(코드상. 운영 데이터는 미확인). `atsId`를 바꾸면 Ats1로의 회신 대상이 바뀐다.

### D-7. 아젠다 v2의 ATS ID 항목을 ATS 연동 중에도 노출할지

**배경**

web의 설정 화면은 `companies.ats_integration`에 값이 있으면(종류 불문) 항목 목록에서 ATS ID를 제외한다(web `src/components/features/agenda/recruitment-flow-contents/personal-info-content/hooks/use-personal-info.hook.ts:154-158,241`). 지원자 화면(app1-frontend)은 ATS 연동을 보지 않고, 모집 설정에서 ON인 항목을 그대로 노출한다. 이번에 이용하는 기업은 아젠다 v2를 쓰며, 지원자가 이 항목에 ID를 입력하게 하고 싶어 한다.

항목의 값은 지금도 저장·초깃값 모두 `applicant_id`를 사용한다(`src/libs/entry-movie-additional-answer.server.ts:662-667,677`). `client_entry_id`를 읽고 쓰는 경로는 없다.

**선택지**

검토한 대안 없음. 요청 측의 요건.

**결정**

설정 화면에 노출하는 것은 ATS 연동을 하지 않은 기업과 Ats1 연동(`companies.ats_integration = 'ats1'`) 기업뿐이다. 다른 ATS·알 수 없는 값에서는 지금까지처럼 숨긴다. 값의 저장 위치는 바꾸지 않는다(지금처럼 `applicant_id`). 담당자가 결정(2026-11-13. 한때 「ATS 연동 중에는 모두 노출한다」로 했으나 아래 이유로 재검토했다).

**이유**

- 이 항목에 입력한 값은 `applicant_id`에 들어간다. ATS6는 재입장 대조에 `applicant_id`를 사용하므로(`src/app/api/ats/ats6/loginless/session/route.ts:64`), 고쳐 써지면 기존 응모를 찾지 못하게 된다
- ats2와 ATS3는 `client_entry_id`로 대조하지만, `applicant_id`에도 ATS의 ID를 넣고 있다
- Ats1은 D-1·D-14에 따라 compound_id를 `client_entry_id`에 보유하므로, `applicant_id`가 고쳐 써져도 재입장 대조가 어긋나지 않는다

이전 이유:

D-1 이후 Ats1 응모의 `applicant_id`는 비어 있는 상태로 생성되고, 지원자가 이 항목에 입력한 값만 들어간다. 이로써 표시용 ID를 지원자에게서 받을 수 있다.

### D-8. 「ATS ID를 노출하는 모집이 있으면 ATS 연동을 저장할 수 없다」 가드

**배경**

web은 기업의 ATS 연동을 「미설정 → 종류 있음」으로 저장할 때, ATS ID 항목을 노출하는 모집이 있으면 저장을 막는다(web `src/libs/jobs.server.ts:521-526`, 문구는 `src/types/ats-integration.ts:320`). 연동하면 설정 화면에서 항목이 사라져 OFF로 되돌릴 수 없게 되는 것을 막기 위한 것이다. D-7에서 연동 중에도 항목을 노출하므로 이 이유는 없어진다.

**선택지**

- A: 가드를 제거한다
- B: 남긴다. 연동 중에도 항목은 나오지만, 항목을 ON으로 둔 채 연동을 시작하는 것만 불가능하다

**결정**

B에 가까운 형태로 남긴다. Ats1은 연동하지 않은 기업과 같게 처리한다. 미설정·Ats1에서 Ats1 이외의 종류로 바꾸는 저장은, 항목을 표시하는 모집이 있으면 막는다. 미설정과 Ats1 사이의 저장은 막지 않는다. 문구의 항목명은 「연동용 ID」로 한다. 담당자가 결정(2026-11-13. 한때 A로 했으나, D-7 재검토로 Ats1 이외에서는 항목을 숨기기로 했기 때문).

**이유**

Ats1 이외의 ATS에서는 연동하면 항목이 숨겨지므로, OFF로 되돌릴 수 없게 되는 것을 막는다는 가드의 이유가 남는다. Ats1에서 항목을 ON으로 한 모집이 있는 기업이 ATS6 등으로 전환할 때도 같은 이유로 막는다.

이전 이유:

이유가 없어진 가드를 남기면, 연동 중인 기업에서는 ON으로 할 수 있는데 ON 상태에서 연동을 시작하는 것만 불가능한 불일치가 생긴다.

### D-9. 항목명 「ATS ID」를 「연동용 ID」로 바꾸는 범위

**배경**

요청 측의 요건으로 항목명을 「ATS ID」에서 「연동용 ID」로 바꾼다. 항목명은 마스터(`user_additional_info_masters.name`, code=`ats_id`)에 있으며 모든 기업이 공통이다. 정본은 web의 seed CSV(`prisma/seeds/master/csv/user-additional-info-masters.csv:2`)이며, 운영에 반영하려면 DB 갱신(seed 실행 또는 SQL)이 필요하다.

**선택지**

- A: 마스터의 이름을 바꾼다. ATS 연동을 하지 않은 기업을 포함해 모든 기업의 설정 화면과 지원자 화면에 「연동용 ID」로 나온다(UI 변경)
- B: 마스터는 바꾸지 않고, ATS 연동 중인 기업만 코드에서 「연동용 ID」로 구분해 표시한다

**결정**

A. 담당자가 결정(2026-11-12).

**이유**

변경이 1곳으로 끝난다. 이 항목을 사용하는 기업 수는 미확인.

DB 반영(2026-11-13에 확인): web은 배포할 때마다 seed 작업을 실행하고, CSV 내용으로 마스터를 code 기준 upsert하여 name도 덮어쓴다(web `cloudbuild.yaml`의 seed 단계, `prisma/seeds/master/seed-from-csv.ts`). CSV를 바꾼 PR이 배포된 환경에서는 이름이 바뀌므로, migration도 수동 실행 SQL도 필요 없다. 각 환경의 트리거에서 seed 작업이 동작하는 것은 코드를 읽어 확인한 것뿐이며, 실행 기록은 미확인.

### D-10. 1단계 대조로 찾은 행의 `applicant_id`가 compound_id 그대로일 때 비울지

**배경**

2026-07-21의 migration으로 `client_entry_id`에 옮겨 적힌 행은 `client_entry_id`와 `applicant_id` 양쪽에 compound_id가 들어 있다. 이 행은 1단계(`client_entry_id`) 대조에서 찾아지므로 D-2의 옮겨 적기가 일어나지 않는다. D-3은 옮겨 적을 때의 결정이므로, 이대로면 `applicant_id`에 compound_id가 남아 그 사람의 입력란 초깃값에 compound_id가 나온다.

**선택지**

- A: 1단계에서 찾은 행도 `applicant_id`가 compound_id와 같으면 비운다
- B: 옮겨 적었을 때만 비운다(1단계에서 찾은 행은 건드리지 않음)

**결정**

재입장 때는 비우지 않는다. 두 컬럼에 compound_id가 있는 행의 `applicant_id`는 D-14의 SQL로 비운다. 담당자가 결정(2026-11-13. 한때 A로 했으나 D-2 재검토로 재입장 시의 쓰기를 그만뒀다).

**이유**

D-2 재검토와 동일. 행을 움직이는 것은 수동 실행 SQL로만 한다.

이전 이유:

D-3에서 맞추고 싶었던 「기존 사람도 새로운 사람과 같은 상태」로 만들기 위해. compound_id는 `client_entry_id`에 들어 있으므로, `applicant_id`를 비워도 잃는 것은 없다.

### D-11. 2단계 대조(`applicant_id`)에서 `client_entry_id`에 값이 있는 행도 대상으로 할지

**배경**

`applicant_id`는 지원자가 「연동용 ID」란에 직접 입력하는 칸이며, 입력값의 내용은 확인하지 않는다(`src/libs/entry-movie-additional-answer.server.ts:662-666`). 지원자 X가 타인 Y의 compound_id를 입력하면, X의 행은 `client_entry_id` = X의 compound_id, `applicant_id` = Y의 compound_id가 된다. Y가 처음 입장하면 1단계에서는 찾지 못하고 2단계에서 X의 행이 걸려, Y가 X의 User로 들어간다(`interview_sessions.user_id`와 면접 횟수가 X의 것이 된다). 변경 전 코드에도 같은 경로가 있었다. 지원자가 타인의 compound_id를 알 수 있는지는 미확인.

2단계에서 찾아야 하는 본인의 행은 반드시 `client_entry_id`가 비어 있다. Ats1 로그인리스 행에 `client_entry_id`를 쓰는 것은 2026-07-21의 migration(그 시점의 `applicant_id` 값을 옮겨 적음), 이번의 신규 생성, D-14의 복사 SQL뿐이고, 그 밖에 기존 행의 `client_entry_id`를 고쳐 쓰는 것은 ats2와 ATS3의 route뿐이다.

**선택지**

- A: 2단계는 `client_entry_id`가 비어 있는 행만 찾는다
- B: `client_entry_id`에 값이 있는 행도 찾되, 찾아도 그 행에는 쓰지 않는다(PR #6315와 동일)

**결정**

A. 담당자가 결정(2026-11-12).

**이유**

타인의 행으로 들어가는 것을 막을 수 있다. 2단계에서 찾아야 하는 행은 `client_entry_id`가 비어 있으므로, 찾고 싶은 행은 줄지 않는다. `client_entry_id`에 값이 있고 `applicant_id`가 compound_id인 행이 운영에 있는지는 미확인(bq 권한 없음).

### D-12. 로그인해서 들어오는 경로(`/ats1`)의 변경 범위(`release/20261125`용)

**배경**

로그인해서 들어왔을 때 응모를 만드는 처리(`src/libs/auth-options.server.ts:933`)는 ATS 공통이며, 초대 코드 로그인 등 ATS 이외의 경로도 지난다. 입장 후 로그인 화면으로 보내는 ATS는 Ats1의 `/ats1`뿐이고, ats2·ATS3·ATS6는 로그인리스로 보낸다.

**선택지**

- A: Ats1일 때만 compound_id를 `client_entry_id`에 넣고 `applicant_id`를 비운다
- B: 공통 처리로 전부 바꾼다

**결정**

미채택. `/ats1`은 이번 대상에서 제외했다(D-5). `/ats1`에 대응할 때 정한다. 검토 시점(2026-11-12)에는 A(Ats1일 때만 바꿈)로 했었다.

**이유**

영향 범위를 넓히지 않는다.

### D-13. 같은 모집에 같은 compound_id의 응모가 이미 있을 때의 처리(`release/20261125`용)

**배경**

D-12 변경 후에는 `/ats1/v2`(로그인리스)와 `/ats1`(로그인)이 모두 `client_entry_id`에 compound_id를 쓴다. 같은 사람이 두 입구로 같은 모집에 들어오면, 나중에 만드는 쪽의 응모가 `job_applicants_job_id_client_entry_id_active_key`에 걸린다.

- `/ats1`이 나중인 경우: 지금 처리는 에러를 로그에 남기기만 하고, 응모 행이 없는 채로 진행된다
- `/ats1/v2`가 나중인 경우: 로그인 행은 대조 대상(로그인리스 행만)에 들지 않으므로 새로 만들려다 500이 된다

PR #6315의 운영 조사(2026-11-09 시점)에서는 company2에, 같은 모집에서 같은 compound_id의 행이 2개(로그인리스와 로그인) 있는 조합이 6조 있었다.

**선택지**

- A: 나중에 만드는 쪽은 `client_entry_id`를 비워 두고 만든다
- B: 나중에 만드는 쪽은 지금처럼 `applicant_id`에 compound_id를 넣고 만든다

**결정**

미채택. `/ats1`은 이번 대상에서 제외했으므로(D-5) 이번에는 이 문제가 생기지 않는다. `/ats1`에 대응할 때 정한다. 검토 시점에는, A로 하면 나중에 만드는 행이 `/ats1/v2`의 행일 때 어느 컬럼에도 compound_id가 없어 재입장할 때마다 새 User가 된다는 문제가 있었다.

### D-14. 기존 행(`applicant_id`에 compound_id)을 고치는 절차

**배경**

운영 집계(2026-11-12)에서는 Ats1의 로그인리스(`/ats1/v2`)로 `applicant_id`에 compound_id가 들어간 행이 915행 있다(bug §확정 사실). D-2 재검토에 따라 이 행은 재입장 때 고쳐 쓰지 않고, 수동 실행 SQL로 고치기로 했다. 고치는 방법과 순서에서 다음 2가지가 문제가 된다.

- compound_id를 `applicant_id`에서 지우는 갱신을 새 코드가 운영에 나가기 전에 실행하면, 지금 코드(`applicant_id`로만 대조)는 행을 찾지 못해, 그 사이에 재입장한 사람이 다른 User가 된다
- `client_entry_id`가 비어 있는 채로 「연동용 ID」 항목이 ON이 되면, 지원자가 입력란의 초깃값(compound_id)을 고쳐 써서 저장할 수 있다. 행에서 compound_id가 사라져, 다음 재입장에서는 1단계에서도 2단계에서도 찾지 못하고, 나중에 SQL로도 고칠 수 없다

**선택지**

- A: 1회의 갱신으로 compound_id를 `client_entry_id`로 옮기고 `applicant_id`를 비운다. 코드가 운영에 나간 뒤에 실행해야 하며, 그때까지 항목이 ON이 되면 위의 두 번째 문제가 생긴다
- B: 2단계로 나눈다. 먼저 `client_entry_id`에 복사하고(`applicant_id`는 남김), 코드가 운영에 나간 뒤에 `applicant_id`를 비운다
- C: 재입장할 때마다 코드가 고쳐 쓴다(D-2·D-3·D-10의 이전 결정)

**결정**

B. 담당자가 결정(2026-11-13).

1. 복사: `applicant_id`의 compound_id를 `client_entry_id`에 복사하는 SQL을 릴리스 전에 수동으로 실행한다. `applicant_id`는 남긴다. 대상은 Ats1 `/ats1/v2`의 전체 회사. 복사부터 릴리스까지의 사이에 지금 코드가 만든 행을 잡기 위해, 릴리스 직후 같은 SQL을 한 번 더 실행한다(한때 migration으로 만들어 PR #6367을 올렸으나, 수동 실행 결정에 맞춰 닫았다. 2026-11-13)
2. 지우기: 릴리스 후에, `applicant_id`가 `client_entry_id`와 같은 값인 행의 `applicant_id`를 비우는 SQL을 수동으로 실행한다. 먼저 company23(company23, 69행)에서 시험하고, 문제가 없으면 전체 회사에 실행한다
3. 그 이후 릴리스에서 2단계 대조(fallback)를 없앤다. 없애기 전에, 1의 SQL이 유일 제약을 피해 건너뛴 행이 남아 있지 않은지 센다

새로 만드는 응모는 두 컬럼이 아니라 `client_entry_id`에만 넣는다(D-1 그대로).

**이유**

- `applicant_id`를 남기고 복사만 한다면, 옛 코드(`applicant_id`로 대조)에서도 새 코드(`client_entry_id`로 대조)에서도 행을 찾을 수 있다. 릴리스 전에 실행할 수 있다
- `client_entry_id`에 compound_id가 들어 있으면, 지원자가 「연동용 ID」란에서 `applicant_id`를 고쳐 써도 재입장은 1단계에서 찾는다. Ats1의 전체 회사에서 항목을 쓸 수 있게 해도, 고쳐 쓰기 때문에 다른 User가 되는 일이 없다
- `applicant_id`를 비우는 갱신은 1개사에서 시험한 뒤 전체 회사로 넓힐 수 있다
- 새 응모를 두 컬럼에 넣으면, 입력란 초깃값에 compound_id가 나오고, 비워야 할 대상도 계속 늘어난다

SQL과 실행 절차는 `docs/operations/manual/20261113-ats1-compound-id-to-client-entry-id.md`에 둔다.

### D-15. Ats1 기업에서 지원자 목록·면담 로그·CSV에 「ATS ID」 열을 노출할지

**배경**

web의 모집 단위 지원자 목록·면담 로그·면담 로그 CSV·지원자 목록 CSV는 「ATS ID」 열에 `applicant_id`를 출력한다. 열을 낼지는 `shouldShowApplicantId`로 정해지는데(web `src/utils/job-applicant.ts`), Ats1은 `shouldShowApplicantId: false`(web `src/types/ats-integration.ts`)이므로 입장 화면이 지원자 ID 입력 화면인 모집에서만 나온다. 아젠다 v2의 Ats1 모집에서는 지원자가 「연동용 ID」에 입력해도, 기업은 이 화면에서도 CSV에서도 값을 볼 수 없다. 기업 단위(횡단)의 면담 로그는 `client_entry_id`를 우선해 출력하므로 compound_id가 나온다. 열 이름 「ATS ID」는 바꾸지 않는다(2026-11-13에 담당자가 결정).

**선택지**

- A: Ats1의 설정을 `shouldShowApplicantId: true`로 한다. Ats1의 모든 기업에서 화면 2개와 CSV에 열이 나온다. `/ats1`로 들어온 행(D-5에서 대상 외)과, D-14의 SQL을 실행하기 전의 행에는 compound_id가 나온다. CSV는 맨 앞에 열이 1개 늘어난다
- B: 「연동용 ID」 항목을 ON으로 한 모집에서만 노출한다
- C: 이번에는 노출하지 않는다

**결정**

A. 다만 기한이 있는 공유 URL의 리포트 화면에서는 Ats1 연동 기업의 ATS ID를 노출하지 않는다. 담당자가 결정(2026-11-13). PR은 company1/app1 #3731.

**이유**

지원자가 입력한 연동용 ID를 기업이 화면과 CSV에서 볼 수 있게 한다. Ats1의 기존 응모는 `applicant_id`에 compound_id가 들어 있고, compound_id와 기업·모집 코드가 있으면 `/ats1/v2`에서 지원자 본인으로 입장할 수 있다. 로그인하지 않은 열람자가 보는 공유 URL 화면에는 이 값을 노출하지 않는다. web에는 지원자 목록 CSV가 없어, CSV에서 바뀌는 것은 모집 단위의 면담 로그 CSV뿐이다(2026-11-13에 확인). 기업별 CSV 열 설정을 가진 company2·company22-crew·company39는 Ats1 연동이며, CSV 맨 앞에 열이 1개 늘어난다.
