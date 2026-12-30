# E동영상용 지원자 등록 중계와 `/i/` 입장 논의 포인트

작성일: 2026-09-10
최종 갱신: 2026-09-10
상태: D-5-1만 미결

## 이 파일의 역할

- 상류: `research/2026/20260910-entry-movie-applicant-relay.md`
- 하류: `plan/2026/20260910-entry-movie-applicant-relay.md`
- 관련: `docs/design/applicant-entry-authentication.md` §2.2 / §2.3、`docs/work/20260903-invitation-entry-flow.md`（`origin/release/20260929`）

## 목록

| #    | 논점 | 결정 | 상태 |
| ---- | ---- | ---- | ---- |
| D-1  | 입장 URL의 형식 | `/{기호}/{invitationCode}` 형태로 한다(B-1은 `/v/`). `/entry-movie/`를 붙인 형태도 쿼리도 채택하지 않는다 | 결정 |
| D-2  | 구현의 베이스 브랜치 | `origin/release/20260929` | 결정 |
| D-3  | B-2에서 도달 확인 메일을 보낼 것인가 | 보내지 않는다. 확인 입력으로 오타만 방지한다 | 결정 |
| D-4  | B-2의 본인성 | 1요소(초대 코드만) | 결정 |
| D-5  | 입력 메일이 기존 `users`의 것이었던 경우 | 기존 user를 쓰고 `job_applicants.user_id`를 바꿔 단다 | 결정 |
| D-5-1 | 입력 메일의 소유자를 확인하지 않는 것의 타당성 | | **미결** |
| D-6  | 대상으로 삼을 더미 메일 | `@example.com`만 | 결정 |
| D-7  | 수신 창구 경로가 어느 것인가 | `web-internal`의 `POST /api/internal/…/job_candidates`(구현 완료). workspace 쪽 호출 대상 변경은 대상 밖 | 결정 |
| D-8  | 멱등 키 | `user × job`을 주로 한다. `client_entry_id` 단독도 고유 키로 성립한다 | 결정 |
| D-9  | 409의 의미 | 의뢰 문서에 맞춰, 연결 충돌은 409 이외로 한다 | 결정 |
| D-10 | app0 쪽 `Candidate.email` 갱신 | 갱신한다. workspace의 Webhook을 app1에서 호출한다(인계 사항 #5) | 결정 |
| D-11 | 중계 실패를 삼키는 처리 | 이번에는 대상 밖. app1 / app1-frontend 바깥은 다루지 않는다 | 결정 |
| D-12 | `/i/`를 독립 경로로 할지 `/v/`에 흡수할지 | 독립 경로로 한다 | 결정 |

D-7 ~ D-11은 app0-workspace와 app1(web)의 이야기이며, **app1-frontend의 `/i/` 구현을 블록하지 않는다**.
`/i/`는 「`job_applicants.invitation_code`를 가진 지원자를 입장시키는」 처리이며, 그 지원자가 어느 API를 거쳐 만들어졌는지에 의존하지 않기 때문이다.

결정의 근거 중 D-7 / D-9 / D-10은 app0-workspace의
[`docs/roadmap/app1통합_app1측_인계사항.md`](https://github.com/company1/app0-workspace/blob/feature/2609-1/vh-integration/docs/roadmap/app1-integration-handover.md)(이하 「인계 사항」)에서 양측 합의로 확정되었다.

## 논점별 상세

### D-1. 입장 URL의 형식

**배경**

같은 URL에 대해 3가지 형태가 병존한다(research §1 / §4-2 / §5-1). 지원자에게 배포하는 URL이므로, 번호를 매겨 배포하는 쪽(app1의 `buildEntryMovieInvitationUrl`)과 입장을 받는 쪽(app1-frontend)이 서로 다른 형태를 전제로 하면 배포한 URL이 열리지 않는다.

**선택지**

| 안 | 형태 | 출처 |
| --- | --- | --- |
| a | `/v/{invitationCode}` | `docs/design/applicant-entry-authentication.md` §2.2 |
| b | `/entry-movie/v/{invitationCode}` | app1 구현이 반환하는 `entry_url`(research §4-2) |
| c | `/entry-movie/entry?code={code}` | 의뢰 문서(research §1) |

**결정**

a. 2026-09-10, 책임자.

B-2에 할당할 기호는 D-12에서 정한다. 여기서 정하는 것은 형태(`/{기호}/{invitationCode}`)이지 기호 자체가 아니다.

**이유**

설계 §2.1의 「입장은 반드시 초대 코드를 경유한다」「기업 코드·모집 코드를 입장 URL에 싣지 않는다」를 충족하는 것은 a뿐이다.
b는 「녹화 전형」이라는 수단이 경로에 드러나며, 같은 초대 코드로 AI 면접에 입장시킬 때 무너진다. `docs/work/20260903-invitation-entry-flow.md`의 스텝 3에 `/entry-movie/v/` → `/v/` 변경 TODO가 이미 올라 있으므로, b를 고르면 그 결정을 뒤집게 된다.
c는 쿼리이므로 Referer와 액세스 로그에 남는 면이 넓다. URL 자체가 열쇠인 이상(같은 doc §보안), 남는 곳은 적을수록 좋다.

### D-2. 구현의 베이스 브랜치

**배경**

`/i/`는 초대 코드 해석 함수 `resolveInvitationEntry`와 `login` provider 위에 올라간다. 이 둘은 `origin/main`에 없다(research §5-2).

**선택지**

| 안 | 내용 |
| --- | --- |
| a | `origin/main`을 기점으로 한다 |
| b | `origin/release/20260929`를 기점으로 한다 |

**결정**

b. 2026-09-10, 책임자.

**이유**

a를 고르면 `resolveInvitationEntry`·`login` provider·`invitation-entry-lock.server.ts`를 `/i/` PR에서 다시 만들게 되어, release에 먼저 들어간 구현과 이중이 된다. 수정 PR은 main 베이스가 기본이지만, 이것은 기존 기능의 수정이 아니라 release 상의 미출시 기능에 대한 추가이므로 예외로 한다.

### D-3. B-2에서 도달 확인 메일을 보낼 것인가

**배경**

설계 §2.2는 B-2의 메일 입력을 「필요(등록)」라고만 적고, 그 주소에 도달 확인을 할지는 적지 않았다.

**선택지**

| 안 | 내용 | 단점 |
| --- | --- | --- |
| a | 보내지 않는다. 입력란을 2개(`email` / `email_confirmation`)로 해 오타만 방지한다 | 실재하지 않는 주소로도 입장할 수 있다 |
| b | 인증 메일을 보내고, 링크를 열게 한 뒤 입장시킨다 | 초대부터 입장까지 「메일이 도착해야 한다」는 실패 지점이 늘어난다 |

**결정**

a. 2026-09-10, 책임자.

**이유**

b를 골라도 본인성은 올라가지 않는다. D-4대로 대조할 상대가 없으므로, 메일이 증명하는 것은 「그 주소가 수신할 수 있다」는 것뿐이며 「그 사람이 초대받은 본인이다」라는 것이 아니다. 늘어나는 것은 실패 지점뿐이다.
app0의 `/i/`도 입력하면 바로 입장하며(`useLoginSessionCreate`가 성공 시에 다음 화면으로 `historyPush`, 확인 모달은 없다), 거기에 맞춘다.
실제 운영에서 곤란한 것은 오타이므로 확인 입력으로 충분하다.

### D-4. B-2의 본인성

**배경**

설계 §2.2는 「본인성이 2요소가 되는 것은 B-1뿐이다. B-2의 메일 주소는 대조할 상대가 존재하지 않으므로, B-3와 마찬가지로 초대 코드를 아는 사람이면 입장할 수 있다」고 적고 있다(research §5-1). 이 위치 설정을 `/i/` 구현에서도 유지할지를 확인한다.

**선택지**

| 안 | 내용 |
| --- | --- |
| a | 1요소로 취급한다(설계 §2.2 그대로) |
| b | 어떤 제2 요소를 더해 2요소로 한다(생년월일·지원자 번호 등) |

**결정**

a. 2026-09-10, 책임자.

**이유**

b의 후보(생년월일·지원자 번호)는 중계 리퀘스트 바디에 포함되지 않아(research §1 / §4-2), app1 쪽에 대조할 수 있는 값이 없다. 없는 값을 제2 요소로 할 수는 없다.
1요소라는 점은 B-3와 같으며, 위협 모델과 완화책(초대 코드의 강도·24시간의 절대 기한·리퀘스트마다 확인)은 `docs/work/20260903-invitation-entry-flow.md` §보안 을 그대로 적용한다. B-1의 잠금(초대 코드 단위 5회 / 10분)은 대조 실패를 세는 것이므로 B-2에는 적용하지 않는다.

### D-5. 입력 메일이 기존 `users`의 것이었던 경우

**배경**

`users.email`은 글로벌 unique(`prisma/schema.prisma`의 `model User`). 지원자가 입력한 메일을 이미 다른 user가 갖고 있으면, 더미 user의 `email`을 그대로 고쳐 쓸 수 없다.

**선택지**

| 안 | 내용 | 단점 |
| --- | --- | --- |
| a | 기존 user를 이용하고 `job_applicants.user_id`를 바꿔 단다 | 더미 user 쪽 행의 취급을 정해야 한다 |
| b | 더미 user의 `email`을 덮어쓰고, unique 위반이면 입장을 실패시킨다 | 과거에 한 번이라도 지원한 사람이 입장할 수 없다 |
| c | 다른 user를 만든다 | `users.email`의 unique 때문에 만들 수 없다 |

**결정**

a. 2026-09-10, 책임자.

**이유**

c는 성립하지 않는다. b는 「같은 기업의 다른 모집에 지원한 적이 있다」는 것만으로 입장할 수 없게 되고, 지원자가 보기에는 초대 URL이 고장 난 것과 구별이 되지 않는다.
a라면 과거의 지원·리포트와 같은 user에 매달리므로 이력이 끊기지 않는다. 바꿔 달 때 생기는 행(더미 user 쪽에 매달리는 행, 같은 모집에 기존 지원이 있는 경우)의 취급은 담당자가 정할 설계 사항으로 plan §설계 에 둔다.

**미결의 파생 논점(D-5-1): 입력된 메일 주소의 소유자를 확인하지 않는 것**

D-4(1요소)와 결합하면, B-2 초대 URL을 가진 사람이 **타인의 실재하는 메일 주소**를 입력하기만 해도 `job_applicants.user_id`가 그 사람의 `users` 행으로 바뀌어 달리고, 발급되는 cookie의 `user.id`도 그 사람이 된다. 바꿔 단 대상이 같은 모집에 유효한 지원을 갖고 있었던 경우에는 통합이 실행되어, **그 지원(면접·리포트·답변)을 이어받은 상태로 입장할 수 있다**.

B-1은 대조할 상대가 있으므로 성립하지 않고, B-3는 지원자가 메일 주소를 고를 수 없으므로 성립하지 않는다. **B-2만이 지원자의 입력으로 cookie의 연결 대상 `users` 행을 고를 수 있는** 경로가 된다.

| 안 | 내용 | 단점 |
| --- | --- | --- |
| a | 현상 그대로 받아들인다(1요소를 관철한다) | 초대 URL을 가진 사람이 메일 주소를 아는 상대의 지원을 이어받을 수 있다 |
| b | 입력 메일을 기존 `users`가 갖고 있는 경우**에만** 도달 확인 메일을 요구한다 | D-3에서 피한 「메일이 도착해야 한다」는 실패 지점이 이 분기에만 돌아온다 |
| c | 기존 user가 같은 모집에 유효한 지원을 갖고 있는 경우에는 입장을 실패시킨다(통합하지 않는다) | 그 초대 URL이 복구 불능이 된다(D-5에서 기각한 이유와 같다) |

**미결.** 구현은 a(현상)로 동작하고 있으며, 결정까지 거동은 바꾸지 않는다.

### D-6. 대상으로 삼을 더미 메일

**배경**

app1에는 2계통의 더미 메일이 있다. app0-workspace의 중계가 조립하는 `{client_entry_id}@example.com`(research §3)과, ATS 로그인리스가 조립하는 `{compoundId}@{ats}.loginless.com`(`src/app/api/ats/*/loginless/session/route.ts`).

**선택지**

| 안 | 내용 |
| --- | --- |
| a | `@example.com`만 「메일 등록이 필요한 지원자」로 간주한다 |
| b | `@*.loginless.com`도 포함한다 |

**결정**

a. 2026-09-10, 책임자.

**이유**

`@*.loginless.com`은 ATS 쪽에서 본인 특정이 끝났다는 전제의 경로이며, 설계 §2.3에서는 B-3(메일 생략 입장)에 해당한다. b를 고르면 메일을 묻지 않도록 설계한 지원자에게 메일 등록을 요구하게 되어, 설계 §2.3의 대응표와 모순된다.

### D-7. 수신 창구 경로가 어느 것인가

**배경**

의뢰받은 경로 `POST /api/companies/{companyCode}/jobs/{jobCode}/entry-movie-applicant`는 app1의 `origin/main`에 없고, 그 구현이었던 PR #2144는 CLOSED(research §4-1). 동작하는 것은 `POST /api/internal/companies/{companyCode}/jobs/{jobCode}/job_candidates`이며, 내부 전용 Cloud Run에서만 도달할 수 있다. workspace 쪽은 전자를 공개 쪽 호스트로 향해 호출하고 있고, 내부 호스트의 env `app1_COMPANY_WEB_INTERNAL_HOST`는 리포지터리 전체에서 미정의다(research §4-3).

**선택지**

| 안 | 내용 | 단점 |
| --- | --- | --- |
| a | workspace를 구현 완료 경로에 맞춘다(`app1_COMPANY_WEB_INTERNAL_HOST`를 추가하고 `client_entry_id`를 보낸다) | workspace 쪽 수정과 인프라(내부 서비스 소통)가 필요 |
| b | app1이 공개 namespace에 의뢰대로의 경로를 다시 구현한다 | `app1/docs/20260816-web-internal-design.md`의 결정을 뒤집는다. 인증 없는 지원자 생성 API가 공개 쪽에 나간다 |
| c | 공개 쪽에는 내부 서비스로의 전달만 둔다 | 도달 제어가 공개 쪽으로 돌아와 b와 같은 문제가 남는다 |

**결정**

a. 2026-09-10, 책임자.

**이유**

인계 사항 §1.1 / §3.4에서, ws ↔ app1의 서버 간 API는 신설 Cloud Run `web-internal`(ingress=INTERNAL_ONLY)의 `/api/internal/` 네임스페이스에 집약하기로 양측이 합의했다. 수신 창구는 `POST /api/internal/companies/{companyCode}/jobs/{jobCode}/job_candidates`이며, app1 쪽은 2026-08-27에 머지 완료(app1 #2290 / #2359 / #2360).
b·c는 `app1/docs/20260816-web-internal-design.md`와 인계 사항 §3.4 양쪽을 뒤집는 데다, 인증 없는 지원자 생성 API를 공개 쪽에 내놓게 된다.

남는 것은 workspace 쪽의 호출 대상 변경(환경 변수 `app1_COMPANY_WEB_INTERNAL_HOST` 추가)이며, 인계 사항 §1.1의 「workspace 쪽 구현: 미착수」가 그것에 해당한다. **D-11대로 본 건의 대상 밖**으로 한다.

### D-8. 멱등 키

**배경**

의뢰 문서는 멱등성을 언급하지 않는다. 로드맵 §9는 `external_id`, app1의 구현은 「같은 `user × job`의 지원이 1건」을 멱등 키로 하고 있다(research §1 / §4-2).

**선택지**

| 안 | 내용 | 단점 |
| --- | --- | --- |
| a | `user × job`(구현 현황) | 같은 사람이 같은 모집에 2번 초대되면 2번째는 409. `client_entry_id`가 달라도 별도 지원으로 취급할 수 없다 |
| b | `client_entry_id` 단독 | 기업을 넘나드는 고유성을 workspace 쪽이 보증하고 있어야 한다(research §미확인 사항 9) |
| c | `external_id`(workspace의 `candidate_id`) | 현재 어느 쪽 코드도 송수신하지 않는다 |

**결정**

a를 주로 하고 b도 동시에 성립시킨다. 2026-09-10, 책임자.

**이유**

`job_applicants`에는 이미 양쪽의 부분 unique index가 있다. 유효 행의 `(user_id, job_id)`(`20251018084300`)와, 유효 행의 `client_entry_id`(`add_job_applicants_client_entry_id_unique_index`). 어느 한쪽을 고를 필요는 없으며, 한쪽만 멱등 키라고 부르면 다른 쪽의 충돌이 설명할 수 없는 막다른 길이 된다.
인계 사항 §2.2도 「app1 쪽 지원자 등록 API의 멱등성(같은 email → 같은 User로 해석)에 의거한다」고 적고 있으며, `user × job`을 주로 하는 전제로 짜여 있다.
c(`external_id`)는 현재 어느 쪽 코드도 송수신하지 않으므로 채택하지 않는다.

### D-9. 409의 의미

**배경**

의뢰 문서의 409는 「E동영상 설정이 무효(공개 기간 외 / `is_open=false` / `is_entry=false`)」. 구현의 409는 「접수 기간 외」에 더해 「같은 `user × job`에 다른 `client_entry_id`가 이미 연결되어 있다」(research §1 / §4-2). 후자는 의뢰 문서에 없는 조건이며, 재시도해도 해소되지 않는다.

**선택지**

| 안 | 내용 |
| --- | --- |
| a | 구현에 맞춰 의뢰 문서를 고친다(409를 2종류로 하고, 구별할 수 있는 본문을 반환한다) |
| b | 의뢰 문서에 맞춰, 연결 충돌을 409 이외(422 등)로 바꾼다 |

**결정**

b. 2026-09-10, 책임자.

**이유**

409는 「지금은 경합하고 있지만 조건이 바뀌면 성공할 수 있다」를 의미한다. 같은 `user × job`에 다른 `client_entry_id`가 이미 연결된 상태는 재시도로 해소되지 않으며, 409인 채로는 workspace 쪽이 영원히 재시도할 수 있다. 의뢰 문서의 409(E동영상 설정이 무효)만 409에 남기고, 연결 충돌은 422로 분리한다.
a(409를 2종류로 해 본문으로 구별시키는 것)는 수신 측에 상태 코드가 아니라 본문 해석을 강요한다.

**대상**: app1(`web-internal`의 `job_candidates` route). app1-frontend의 변경은 없다.

### D-10. app0 쪽 `Candidate.email` 갱신

**배경**

더미 메일의 주석은 「app1 쪽은 지원자가 정식 email을 입력한 시점에 갱신할 것을 상정」이라고 적고 있지만, workspace 쪽에 `Candidate.email`을 갱신하는 경로가 없다(PUT / PATCH는 0건, `update_existing_candidate`는 호출하는 곳이 없는 죽은 코드. research §3). 로드맵 §10.4에서도 이 항목은 「미의뢰」.

**선택지**

| 안 | 내용 | 단점 |
| --- | --- | --- |
| a | workspace에 갱신 API를 신설하고, `/i/`의 등록 시에 app1에서 호출한다 | app1 → workspace 호출이 새로 늘어난다(지금은 workspace → app1의 단방향) |
| b | workspace가 app1을 정기 조회해 채운다 | 반영이 늦어진다. 조회용 API가 필요 |
| c | 갱신하지 않는다. app0 쪽은 `email=""`인 채로 운영한다 | app0의 후보자 목록·라이브 면담 쪽에서 메일이 빈 채로 남는다 |

**결정**

a. 2026-09-10, 책임자. 인계 사항 §0.2의 #5로 이미 의뢰가 들어와 있다.

**내용**(인계 사항 §2.2 / §3.2 / §3.3)

| 항목 | 내용 |
| --- | --- |
| 호출 대상 | `POST /api/v1/internal/webhooks/app1/candidate-email-registered`(workspace) |
| 발화 | 지원자가 E동영상 쪽에서 메일 주소를 입력·전송한 시점 |
| 본문 | `{ job_code, client_entry_id, email }` |
| 대상 | workspace 유래의 `client_entry_id`를 가진 지원자만. app1 자체 등록 지원자는 대상 밖 |
| 인증 | 불필요. VPC Connector 경유의 내부 통신으로 담보한다. 평문 JSON POST |
| 멱등 | workspace 쪽이 선착순 우선으로 흡수하고, 항상 200을 반환한다. 여러 번 발화해도 된다 |

workspace 쪽은 이 Webhook을 트리거로 §1.1 지원자 등록 API를 동기 호출하고, `candidates.interview_url`을 갱신한다.

**미확인**(plan에서 다룬다)

- 호출원을 어느 서비스에 둘 것인가. 메일을 입력하는 화면은 app1-frontend(공개 Cloud Run)이지만, 인계 사항 §3.2는 「app1 Cloud Run → workspace Cloud Run은 VPC Connector 경유의 내부 통신만」이라고 적고 있어, app1-frontend에서 도달할 수 있는지는 미확인
- b(정기 조회)·c(갱신하지 않음)는 인계 사항에서 이미 a에 합의했으므로 채택하지 않는다

### D-11. 중계 실패를 삼키는 처리

**배경**

app1 호출이 `None`을 반환했을 때, workspace는 롤백하지 않고 warning 로그만 내고 초대 생성을 성공시키며, 응답의 `interview_url`에 고정 문자열 `"https://app0-ai.example"`을 반환한다(research §2-1). #1864의 임시 분기이며, 코드 상의 TODO에는 「app1 쪽 API 구현 후에 이 분기를 502로 되돌린다」고 적혀 있다.

**선택지**

| 안 | 내용 | 단점 |
| --- | --- | --- |
| a | TODO대로 502로 되돌린다(D-7 해결 후) | 중계가 죽어 있는 동안 초대 자체를 만들 수 없게 된다 |
| b | 삼키는 처리를 남기고 warning을 모니터링에서 잡는다 | 지원자에게 `"https://app0-ai.example"`이 배포되는 상태가 남는다 |
| c | 실패한 초대를 나중에 재전송하는 큐를 둔다 | 구현량이 가장 크다 |

**결정**

이번에는 대상 밖. 2026-09-10, 책임자.

**이유**

삼키는 처리는 app0-workspace 쪽 코드(`job_candidate_invitations_api.py`의 `ignore_status_codes`)에 있으며, 본 건의 범위는 app1과 app1-frontend에 한정한다. a·b·c 모두 workspace 수정을 수반하므로 workspace 쪽 판단에 맡긴다.

이 범위 판단은 D-7의 「workspace 쪽 호출 대상 변경」에도 적용한다.

### D-12. `/i/`를 독립 경로로 할지 `/v/`에 흡수할지

**배경**

설계 §2.2는 B-2의 입구를 `/i/:invitationCode`로 정의하고 있다(research §5-1). 한편 app1 쪽은 `resolveInvitationEntry` 하나로 지원자를 해석하며, 메일 등록이 필요한지는 그 반환값에서 도출할 수 있다. app0이 경로를 나누는 것은 입장 전 정보를 가져오는 API가 B-1과 B-2에서 다르기 때문이며, `resolveInvitationEntry`로 일원화된 app1에는 해당하지 않는다.

**선택지**

| 안 | 내용 | 단점 |
| --- | --- | --- |
| a | `/i/[invitationCode]`를 독립 라우트로 추가한다 | 내용이 거의 같은 페이지가 2개가 된다. B-2 지원자가 `/v/`를 연 경우의 취급을 별도로 정해야 한다 |
| b | `/v/[invitationCode]`에 흡수하고, 해석 결과에 따라 모달 내용을 나눠 낸다 | 배포하는 URL이 B-2여도 `/v/`가 되어 설계 §2.2의 표와 문면이 어긋난다 |

**결정**

a. 2026-09-10, 책임자.

**이유**

설계 §2.2가 B-2의 입구를 `/i/`로 정의하고 있으며, b를 고르면 그 표를 고쳐 쓰게 된다. D-1이 정한 것은 URL의 **형태**(`/{기호}/{invitationCode}`)이며, B-2에 할당할 기호를 `v`로 바꾼다는 결정이 아니다.

**a의 단점에 대한 대응**(plan §설계 에서 다룬다)

배포한 URL과 지원자 상태가 어긋나는 경우가 있다. 등록을 마친 지원자가 `/i/`를 다시 열거나, 반대로 메일 등록이 필요한 지원자가 `/v/`를 여는 것 모두 일어날 수 있다. **서로 리다이렉트**해 양쪽 URL을 살린다.

| 연 URL | `needsEmailRegistration` | 거동 |
| --- | --- | --- |
| `/v/` | false | 그대로 표시(기존 B-1 / B-3) |
| `/v/` | true | `/i/`로 리다이렉트 |
| `/i/` | true | 그대로 표시(B-2) |
| `/i/` | false | `/v/`로 리다이렉트 |

화면 자체는 하나(`Login` / `LoginModal`)를 공유하고, 라우트만 나눈다. 「내용이 거의 같은 페이지가 2개가 된다」는 단점은 해석과 뷰 조립을 페이지에서 공통 server 함수로 빼내어 피한다.

**번호를 매기는 쪽에 미치는 영향**

현재 app1이 반환하는 `entry_url`은 `{NEXT_PUBLIC_APP_DOMAIN}/entry-movie/v/{invitationCode}`(research §4-2, 인계 사항 §1.1 / §3.1). 중계가 만드는 지원자는 더미 메일이므로, 본 결정에서는 `/i/{invitationCode}`를 배포해야 한다. 이 값은 workspace의 `candidates.interview_url`에 저장되어 ATS로 반환되므로, 변경에는 workspace 쪽과의 조정이 필요하다. app1 쪽 변경(`buildEntryMovieInvitationUrl`)은 `docs/work/20260901-login-methods-consolidation-plan.md`의 「번호를 매기는 쪽을 `job_applicants.invitation_code`에 맞춘다」에 포함한다.
