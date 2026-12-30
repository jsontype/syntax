# E동영상용 지원자 등록 API(workspace 중계) 조사

작성일: 2026-09-10
최종 갱신: 2026-09-10
상태: 진행 중

## 이 파일의 역할

app0-workspace가 「메일 없는 지원자 등록 → app1 중계」에서 무엇을 보내고 무엇을 기대하는지, app1 쪽 수신부가 지금 어떻게 되어 있는지의 사실을 둔다.

- 하류: `discussion/2026/20260910-entry-movie-applicant-relay.md` → `plan/2026/20260910-entry-movie-applicant-relay.md`
- 관련: `docs/design/applicant-entry-authentication.md`、`docs/work/20260903-invitation-entry-flow.md`（`origin/release/20260929`）

## 목적과 범위

다음 두 가지 구현 판단에 필요한 사실을 모은다.

1. app1 쪽 수신부 `POST /api/companies/{companyCode}/jobs/{jobCode}/entry-movie-applicant`
2. `/i/:invitationCode`(B-2 메일 등록 입장) — 더미 메일로 등록된 지원자가 정식 메일을 입력하는 경로

대상 외: 구현 방침·설계 판단(하류의 discussion / plan), app2-gcp-infra의 Terraform 실체, Slack에서 오간 대화.

조사 시점의 브랜치와 커밋.

| 리포지토리 | 참조 | 커밋 |
|---|---|---|
| `app1-frontend`(정본) | `origin/main` | `348b35cf8` |
| `app0-workspace` | `main` | `82055f9ed`（2026-09-10） |
| `app1` | `origin/main` | 2026-09-06 시점 |

외부 리포지토리의 경로에는 `app0-workspace/...` / `app1/...` 접두사를 붙인다. 접두사가 없으면 `app1-frontend`다.

## 결론

- 의뢰 문서의 사양(body는 `email` / `name`뿐, 응답은 `user_id` / `entry_url`, 멱등성 기술 없음)과 app1 측에서 실제로 동작하는 구현(`client_entry_id` 필수, 멱등 키는 `user × job`)은 일치하지 않는다.
- 의뢰받은 경로 `POST /api/companies/{companyCode}/jobs/{jobCode}/entry-movie-applicant`는 `app1`의 `origin/main`에 존재하지 않는다. 구현은 다른 경로 `POST /api/internal/companies/{companyCode}/jobs/{jobCode}/job_candidates`로 `origin/main`에 있으며, 내부 전용 Cloud Run(`web-internal-*`)에서만 도달할 수 있다.
- workspace 측 클라이언트는 옛 경로에 `{"email", "name"}`만 POST한다. 중계가 실패해도 502가 되지 않고, warning 로그를 남기고 초대 생성은 성공한다(#1864의 임시 분기).
- 더미 메일 `{client_entry_id}@example.com`은 workspace의 초대 API가 리터럴로 조립한다. 정식 메일을 입력한 뒤 workspace 측의 `candidates.email`을 갱신하는 경로는 없다.
- app1 구현이 반환하는 `entry_url`은 `{NEXT_PUBLIC_APP_DOMAIN}/entry-movie/v/{invitationCode}`이고, 채번 대상은 `user_entry_movie_sessions.invitation_code`다. app1-frontend 측 설계에서는 초대 코드의 정본이 `job_applicants.invitation_code`이고 URL도 `/v/`로 되어 있다(미구현).

## 사실

### 1. 의뢰 문서(app0-workspace)의 API 사양

출처: `app0-workspace/docs/roadmap/app1API설계_E동영상용_지원자등록.md`(333행).

**엔드포인트·인증**

| 항목 | 내용 | 근거 |
|---|---|---|
| 경로 | `POST /api/companies/{companyCode}/jobs/{jobCode}/entry-movie-applicant` | `:106-110` |
| 인증 | 불필요(workspace BE ↔ app1 web을 같은 VPC 안의 내부 통신으로 취급) | `:36`, `:116` |
| CSRF | 적용 없음(내부 API로 취급하는 것을 상정) | `:117` |
| 설계 참고 | 구현 완료된 `GET /api/companies/{companyCode}/ai-interview-usage`와 같은 「workspace BE ↔ app1 내부 통신」 패턴 | `:40` |

**경로 파라미터**(`:127-128`)

| 이름 | 타입·제약 |
|---|---|
| `companyCode` | 문자열·필수. `^[a-zA-Z][a-zA-Z0-9-]*$`. app1 `companies.code`와 일치 |
| `jobCode` | 문자열·필수. `^[a-zA-Z0-9-]+$`. app1 `jobs.code`(= workspace `job_app1_links.app1_job_code`) |

**요청 본문**(`:140-141`)

| 이름 | 타입·필수·최대 길이 |
|---|---|
| `email` | 문자열(Email 형식)·필수·255 |
| `name` | 문자열·필수·100 |

`client_entry_id` / `language` / `entry_route`는 body에 포함되어 있지 않다. 문서 스스로 「현시점에 workspace 측이 필수라고 생각하는 필드만 열거했다. app1 측에서 추가가 필요한 필드(언어 지정·응모 경로 등)가 있으면 지적해 주었으면 한다」고 적고 있다(`:152`).

**응답(200 OK)**(`:162-163`)

| 이름 | 설명 | 타입 |
|---|---|---|
| `user_id` | app1 측에서 발급한 지원자 ID(`users.id`에 해당) | 문자열 |
| `entry_url` | E동영상 엔트리 URL(지원자가 응시로 나아가기 위한 URL) | 문자열 |

`entry_url`의 예는 `https://company.entry-interview.app0.example/entry-movie/entry?code=AB12CD`(`:170`). 보충 설명으로 「workspace를 거친 지원자는 이 URL을 열기만 하면 E동영상의 엔트리 화면(설문·자기소개 동영상 촬영 등)으로 진행할 수 있다」「지원자에게 보낼 URL로 그대로 이용 가능」이라고 적혀 있다(`:174-176`). 상태 코드는 200뿐이고 201에 대한 기재는 없다.

**에러 응답**(`:184-187`)

| 상태 | 조건 | 본문 |
|---|---|---|
| 400 | 요청 본문의 검증 에러 | `{"error": "Invalid request body", "field": "email"}` |
| 404 | 해당 `companyCode`가 없거나, `jobCode`가 해당 company에 없음 | `{"error": "Job not found"}` |
| 409 | E 동영상 설정이 무효(예: 모집의 공개 기간 밖 / `is_open=false` / `is_entry=false`) | `{"error": "Entry-movie is not accepting applicants"}` |
| 500 | app1 측의 처리 에러(DB 장애 등) | `{"error": "Internal server error"}` |

403(기업 이용 정지)에 대한 기재는 없다.

**멱등성**: 이 문서에는 기술이 없다. 같은 지원자를 2번 등록했을 때의 동작은 적혀 있지 않다.

**app1 측에 기대하는 DB 조작**: 시퀀스 다이어그램에 `app1->>IDB: UserEntryMovieSession 생성` 1행뿐(`:66`). `User` / `JobApplicant` 생성은 언급하지 않는다.

**그림·시퀀스**: 2개가 있다.

- `:45-83` 성공 계열. workspace 측은 3 페이즈(Phase 1 DB 읽기 → Phase 2 외부 API 호출 → Phase 3 COMMIT)이며, app1 호출은 `BEGIN TX + INSERT candidates` 뒤, `COMMIT` 앞에 놓인다(`:327-333`의 §4-4도 같음)
- `:84-102` 실패 계열. app1이 4xx / 5xx / 타임아웃을 반환하면 workspace도 `ROLLBACK`하고 ATS에 502를 반환한다

**로드맵 측의 상정 사양과의 차이**

같은 주제를 다루는 `app0-workspace/docs/roadmap/E동영상대응-2609-1/README.md` §9(`:163-241`)는 의뢰 문서와 다른 사양을 「app1 측에 기대되는 API 사양(상정)」으로 적고 있다.

| 항목 | 로드맵 §9 | 의뢰 문서 |
|---|---|---|
| 요청 | `{ external_id: <workspace candidate_id>, email, name, language, entry_route }`(`:192`) | `{ email, name }`(`:140-141`) |
| 응답 | `{ user_id, entry_url, entry_code: <6자리 엔트리 코드> }`(`:193`) | `{ user_id, entry_url }`(`:162-163`) |
| 멱등성 | 같은 `external_id`로 재등록하면 기존 레코드를 반환(`:194`) | 기술 없음 |

§9의 설계 요약은 그 밖에도 다음을 적고 있다.

- 중계 실행 방식은 동기 중계(`:176`)
- `interview_url`은 app1 측 E동영상 초대 URL을 우선(`:177`)
- 초대 API(`POST /oauths/job_candidate_invitations`)는 「초대 단계에서는 email을 아직 취득하지 않았으므로 app1 중계를 **보류**. workspace `candidates`만 생성하고, 지원자가 email을 입력한 뒤 『응모 완료』 시점에 app1 중계를 실행」(`:178`)
- app1 실패 시에는 workspace 측 트랜잭션을 롤백 → 502(`:179`)

§10.4의 의뢰 요약에서는 「E동영상 지원자의 email 사후 갱신(초대를 거쳐 더미 email로 등록된 지원자를 정식 email로 갱신하는 경로)」은 **미의뢰**이며, 「app1 측에서 『email 미확정 지원자』를 어떻게 취급할지 협의가 필요」하다고 적혀 있다(`:299`).

§10.5(`:304-364`)는 모의(mock) 사양. `app1_ENTRY_MOVIE_APPLICANT_MOCK=true`이면 HTTP를 호출하지 않고 합성 응답을 반환한다. `(companyCode, jobCode, email)`의 SHA-256 앞 12자리로 `user_id` / `entry_url`을 결정적으로 만들고 `_mock: true`를 포함한다. 「운영 환경에서는 절대 `true`로 하지 않는다」「mock이 반환하는 `entry_url`은 실재하지 않으므로 리다이렉트하면 404가 된다」는 주의 문구가 있다.

### 2. 호출 측 구현(workspace BE)

#### 2-1. 초대 API `POST /api/v1/oauths/job_candidate_invitations`

`app0-workspace/services/api/app/api/v1/oauths/job_candidate_invitations/job_candidate_invitations_api.py`(396행).

**`JobCandidate`에 해당하는 것은 `Candidate` 모델이다.** 요청은 `client_job_id` / `client_entry_id` / `name` / `language`(기본 `ja`)/ `client_entry_route`(`app0-workspace/services/api/app/schemas/job_candidate_invitation.py:14-30`)이며, email은 받지 않는다.

생성 처리는 다음 순서다(`:230-265`).

1. `Candidate(company_id, job_id, client_entry_id, email="", name)`를 `db.add` → `flush`(`:231-239`). **email은 빈 문자열로 등록한다**(`:235`에 주석 「메일 주소 없이 등록」)
2. `LiveRoom(live_channel_id=await generate_unique_live_room_code(db), ...)`（`:242-248`）
3. `CandidateDetail(interview_url=f"{CANDIDATE_LIVE_HOST}/candidate/live/{live_channel_id}/entering", ...)`（`:251-265`）

`invitation_code`에 해당하는 채번은 없다. 채번하는 것은 `LiveRoom.live_channel_id`뿐이다(아래 §3).

**app1 중계 타이밍**: `job.has_app1`이 참일 때만, `db.commit()`(`:348`) **전**에 호출한다(`:267-345`). docstring의 Warning(`:90-98`)이 이유를 적고 있다.

> `has_app1=true`(라이브 + E동영상)인 경우, app1 측 E동영상으로의 지원자 중계(`create_entry_movie_applicant`)를 workspace 측 `commit()` 전에 호출한다. 초대 단계에서는 email을 아직 취득하지 않았으므로 `{client_entry_id}@example.com` 더미 email을 전송한다. app1 성공 후 workspace `commit()`이 실패하면 app1 측에 더미 email 레코드가 남지만 롤백할 수 없다. 운용 시에는 재전송에 의한 멱등 흡수를 기대하며, 501 이상 상태는 502로 통지한다.

같은 취지의 Warning은 지원자 등록 API 측 `job_candidates_api.py:110-118`에도 있고, 그쪽은 「설계 판단으로서 이 케이스는 502를 반환하고, app1 측에 남은 레코드는 (a) 지원자 측의 재전송으로 멱등 흡수하거나 (b) 운용 시 수동 확인으로 대처한다」고 적는다. 「롤백 불가」는 workspace 측 DB 트랜잭션은 되돌릴 수 있어도 app1 측에서 생성이 끝난 레코드는 되돌릴 수 없다는 의미로 쓰였다.

**중계가 실패했을 때 실제로 일어나는 일**: 2가지로 나뉜다.

| 케이스 | 동작 | 근거 |
|---|---|---|
| `app1_job_code` 또는 `tenant_code`를 얻을 수 없음(workspace 측 데이터 부정합) | `db.rollback()` → 502 `MSG_app1_JOB_CREATE_FAILED` | `:289-305` |
| app1 호출이 `None`을 반환했거나 `entry_url`이 없음 | **롤백하지 않고 warning 로그만 남김**. 초대 생성은 성공 | `:325-341` |

후자에는 주석이 붙어 있다(`:326-333`).

> #1864: app1 측 E동영상용 지원자 등록 API가 2609-1 시점에 미구현이므로, 호출 실패(None)는 warning 로그만 남기고 넘어가며 workspace 측 초대 생성은 성공시킨다. interview_url은 워크스페이스 로그인 URL 그대로 둔다.
> TODO(2610-1 이후 / app1 측 API 구현 후): 이 분기를 「502로 실패」로 되돌린다 / mock 모드(app1_ENTRY_MOVIE_APPLICANT_MOCK) 폐지

즉 현재 코드는 의뢰 문서 `:84-102`와 로드맵 §9 `:179`가 적은 「app1 실패 → ROLLBACK → 502」로 되어 있지 않다.

**응답의 `interview_url`**(`:351-359`, `:371-378`)

| 조건 | 반환하는 값 |
|---|---|
| 중계 성공(`entry_url` 있음) | app1에서 반환된 `entry_url`. 같은 값으로 `candidate_detail.interview_url`도 덮어쓴다(`:343-345`) |
| 그 외 | 고정 문자열 `"https://app0-ai.example"`(`:359`. 「TODO: AI 면담 기능과 통합할 때는 공모 URL을 DB에 저장할지 검토 필요」가 붙어 있음) |

DB에 저장되는 `CandidateDetail.interview_url`은 중계가 성공하지 않으면 `live_channel_id` 기반의 app0 자체 URL 그대로다(`:254`). 응답으로 돌아가는 것은 app0 자체 URL이 아니라 위 표의 어느 하나다.

**기존 `client_entry_id`의 취급**: 같은 `company_id × client_entry_id`의 지원자가 이미 있으면 409를 반환하고 중계는 호출하지 않는다(`:210-228`). 지원자 등록 API 측(`job_candidates_api.py:251-270`)은 409가 아니라 기존 데이터를 그대로 반환하며(멱등), 이쪽도 중계를 호출하지 않는다.

#### 2-2. 클라이언트 `create_entry_movie_applicant`

`app0-workspace/services/api/app/core/app1_company_web_client.py:408-486`。

**base_url**: `settings.app1_COMPANY_WEB_HOST`를 `rstrip("/")`한 것(`:57-59`). 기본값은 `http://172.20.0.1:3010`(`app0-workspace/services/api/app/core/settings.py:161-164`). 환경별 템플릿의 값은 다음과 같으며, 모두 공개 측 서비스(`web-*`)를 가리킨다.

| 환경 | 값 | 근거 |
|---|---|---|
| local | `http://172.20.0.1:3010` | `app0-workspace/services/api/.env.local.template:30` |
| dev | `https://web-app2-development-100000000012.asia-northeast1.run.app` | `app0-workspace/services/api/.env.dev.template:29` |
| stg | `https://web-app2-staging-100000000015.asia-northeast1.run.app` | `app0-workspace/services/api/.env.stg.template:29` |
| prod | `https://web-entry-interview-production-100000000011.asia-northeast1.run.app` | `app0-workspace/services/api/.env.prod.template:30` |

타임아웃은 `settings.app1_COMPANY_WEB_TIMEOUT`(기본 30초. `settings.py:166-173`).

**mock 모드의 조건과 합성 응답**(`:438-463`)

```python
if settings.app1_ENTRY_MOVIE_APPLICANT_MOCK:
    digest = hashlib.sha256(f"{code}:{job_code}:{email}".encode("utf-8")).hexdigest()[:12]
    mock_user_id = f"mock_usr_{digest}"
    mock_entry_url = (
        f"{settings.app1_ENTRY_MOVIE_APPLICANT_MOCK_BASE_URL}/"
        f"entry-movie/entry?code={digest.upper()}"
    )
    ...
    return {"user_id": mock_user_id, "entry_url": mock_entry_url, "_mock": True}
```

플래그는 환경 변수 `app1_ENTRY_MOVIE_APPLICANT_MOCK`(기본 `false`), 호스트는 `app1_ENTRY_MOVIE_APPLICANT_MOCK_BASE_URL`(기본 `https://company.entry-interview.app0.example`)(`settings.py:185-193`). 합성 `entry_url`의 경로 형태는 `/entry-movie/entry?code=...`이며, app1 구현이 반환하는 형태(아래 §4)와는 다르다.

**실제로 보내는 HTTP**(`:465-476`)

```python
result = await self._request_json(
    method="POST",
    url=(f"{self.base_url}/api/companies/{code}/jobs/{job_code}/entry-movie-applicant"),
    json_body={"email": email, "name": name},
    operation="create_entry_movie_applicant",
    log_context={"code": code, "job_code": job_code},
    ignore_status_codes={404, 409},
    auth_cookie=auth_cookie,
)
```

body는 `email`과 `name`뿐이다. `client_entry_id` / `language`는 보내지 않는다. `code`에는 `extract_tenant_code(company.tenant_id)`의 반환값(`tenant_id`에서 끝의 `-XXXXX`를 떼어 낸 `tenant_code`. `app0-workspace/services/api/app/core/tenant_utils.py:11-31`)을 넘긴다.

**`ignore_status_codes={404, 409}`의 효과**: `_request_json`(`:690-793`)은 2xx 이외를 일률적으로 `None`으로 반환한다. `ignore_status_codes`에 들어 있는 코드는 로그가 `"app1 %s ignored status"`(warning)가 되고, 들어 있지 않은 4xx는 `"app1 %s client error"`(warning), 5xx는 error가 된다(`:747-771`). 404 / 409는 둘 다 4xx라서 로그 레벨은 warning 그대로이고, **반환값도 `None`으로 같다**. 호출 규약상의 의미 부여(「예상 범위 내의 실패」)를 나타내는 지정이며, 제어 흐름은 바뀌지 않는다.

**`auth_cookie`의 전달**: `_request_json`이 `cookies = {settings.AUTH_COOKIE_NAME: auth_cookie}`를 조립해 보낸다(`:712-714`). docstring은 「app1의 인증 middleware를 통과시키기 위해 전달한다」(`:708-709`). `AUTH_COOKIE_NAME`의 기본값은 `company1_auth_session`(`settings.py:174-177`). 헤더에는 `Content-Type: application/json`과 `Origin: settings.WORKSPACE_HOST`를 붙인다(`:730-736`).

값의 출처는 `extract_auth_token_for_app1(http_request)`(`app0-workspace/services/api/app/utils/app1_auth.py:9-31`). `Authorization: Bearer `로 시작하면 그 뒤를, 아니면 Cookie `AUTH_COOKIE_NAME`을 반환한다. 상정하는 것은 「FE Server Action이 Firebase JWT를 Bearer에 싣는」 경우(`:12-19`). 다만 초대 API에 들어오는 `Authorization`은 ATS의 OAuth 액세스 토큰이고, 형식은 `Bearer token={access_token}`(`job_candidate_invitations_api.py:103-115`)이다. 이 경로에서는 Bearer 분기가 `token=<access_token>`이라는 문자열을 잘라 내어, 그것을 `company1_auth_session` Cookie로 app1에 보내게 된다(Firebase JWT가 아니다).

### 3. 더미 메일의 취급

**`{client_entry_id}@example.com`을 조립하는 곳은 2군데 있다.**

| 경로 | 구현 | 근거 |
|---|---|---|
| 초대 API(이번 건) | 그 자리의 리터럴 f-string. 상수도 헬퍼도 쓰지 않음 | `app0-workspace/.../job_candidate_invitations_api.py:310` |
| 지원자 등록 API(`email=""`로 들어온 경우) | pydantic validator가 `generate_dummy_email(client_entry_id)`를 호출 | `app0-workspace/services/api/app/schemas/job_candidate.py:105-124` |

상수와 헬퍼는 존재한다.

- `DUMMY_EMAIL_DOMAIN = "example.com"`(`app0-workspace/services/api/app/core/constants.py:29`). 주석에 「`example.com`은 RFC 2606에서 예약된 『실재하지 않음이 보장된 도메인』이므로, 만에 하나 버그 등으로 메일 발송이 일어나도 사용자에게 도달하지 않는 안전성을 담보한다」(`:26-29`)
- `generate_dummy_email(client_entry_id) -> f"{client_entry_id}@{DUMMY_EMAIL_DOMAIN}"`（`app0-workspace/services/api/app/utils/email.py:10-18`）

초대 API 측에도 같은 취지의 주석이 있다(`:307-309`). 「초대 단계의 더미 email. app1 측은 지원자가 정식 email을 입력한 시점에 갱신하는 것을 상정. dummy 판별을 위해 예약 도메인 `example.com`을 사용(실제 발송 불가).」

**「app1 측은 지원자가 정식 email을 입력한 시점에 갱신하는 것을 상정」의 출처**

| 위치 | 문구 |
|---|---|
| `app0-workspace/.../job_candidate_invitations_api.py:269-271` | 「초대 단계에서는 email을 아직 취득하지 않았으므로 `{client_entry_id}@example.com` 형식의 더미 email을 전송하고, app1 측은 지원자가 정식 email을 입력한 시점에 갱신하는 것을 상정 (roadmap §9 / §10.5).」 |
| `app0-workspace/.../job_candidate_invitations_api.py:307-309` | 「app1 측은 지원자가 정식 email을 입력한 시점에 갱신하는 것을 상정.」 |
| `app0-workspace/docs/roadmap/E동영상대응-2609-1/README.md:350`(§10.5의 주석) | 「app1 측 API 구현 시에는 『나중에 지원자가 입력한 실제 email로 갱신하는』 경로가 필요해진다(본 로드맵의 app1 팀 의뢰 사항 §10.4에 추가)」 |
| 같은 문서 `:299`(§10.4) | 이 항목의 의뢰 상황은 「**미의뢰**」 |

**workspace 측에는 정식 메일 입력 후 `Candidate.email`을 갱신하는 경로가 없다.**

- `candidates`를 갱신하는 API 엔드포인트가 없다. `services/api/app/api/v1/jobs/candidates_api.py`와 `services/api/app/api/v1/oauths/job_candidates/`에 `@router.put` / `@router.patch`는 0건
- `update_existing_candidate(candidate, job_id, request_data)`(`candidate.email = request_data["email"]` 포함. `app0-workspace/.../job_candidates/job_candidates_utils.py:110-116`)는 정의되어 있지만, 리포지토리 안에 호출하는 곳이 없다
- 지원자 등록 API는 기존 지원자를 찾으면 갱신하지 않고 기존 데이터를 반환한다(`job_candidates_api.py:251-270`)
- `Candidate.email`에 대한 대입은 신규 생성 시뿐(`job_candidate_invitations_api.py:235`, `job_candidates_utils.py:103`, `services/api/app/api/v1/jobs/candidates_api.py:201`, `:221`)

**workspace의 `Candidate`에 `invitation_code`에 해당하는 것은 없다.** 모델의 열은 `id` / `candidate_id` / `job_id` / `company_id` / `client_entry_id` / `name` / `email` / `registration_type` / `deleted_at` / `created_at` / `updated_at`(`app0-workspace/services/api/app/models/candidate.py:32-65`). `services/api/app` 전체를 `invitation_code` / `invite_code`로 grep해도 결과는 0건. 초대 API가 채번하는 것은 `LiveRoom.live_channel_id`이며, `generate_unique_live_room_code(db)`가 발번한다(`job_candidate_invitations_api.py:242-246`). 지원자별 입장 코드에 해당하는 것은 workspace 측에서는 이 `live_channel_id`(라이브 면담용)뿐이다.

### 4. app1 측 수신부의 현황

#### 4-1. 의뢰받은 경로는 없다. 다른 경로에 구현 완료

`app1`의 `origin/main`에서 `services/web/src` 아래를 `entry-movie-applicant`로 검색해도 파일은 없다(`git ls-tree -r --name-only origin/main`).

대신 다음이 있다.

```
app1/services/web/src/app/api/internal/companies/[companyCode]/jobs/[jobCode]/job_candidates/route.ts
```

경위는 2단계다.

1. 의뢰받은 경로 그대로의 구현이 PR #2144(브랜치 `origin/feature/entry-movie-applicant-api`)에 있었다. 이 PR은 **CLOSED(머지되지 않음)**, `updatedAt` 2026-08-18
2. `app1/docs/20260816-web-internal-design.md`의 결정에 따라 내부 전용 서비스의 `/api/internal/` namespace로 교체되었고, 경로 끝도 `job_candidates`로 바뀌었다. 머지된 커밋은 `d88f7877`(「지원자 등록 API를 테이블 단위 lib로 분할하고 경로를 job_candidates로 변경」)과 `53386591`(「지원자 등록의 멱등 판정을 user x job의 기존 응모로 일원화」)

`app1/docs/work/20260816-web-internal-implementation.md:12`는 「PR #2144는 이 계획이 완료된 뒤 클로즈한다」고 적고 있다. 같은 계획의 목표 namespace는 `/api/internal/v1/`이지만(`:5`), `origin/main`에 들어간 것은 `v1`이 없는 `/api/internal/`이다.

#### 4-2. 구현 완료된 엔드포인트의 사양

`app1/services/web/src/app/api/internal/companies/[companyCode]/jobs/[jobCode]/job_candidates/route.ts`(97행).

**도달성**: `/api/internal/` 아래는 `internalNamespaceGuard`(`app1/services/web/src/middleware/internal-namespace-guard.ts:29-34`)가 제어한다. `isInternalApiHost()`가 참이 아니면 **404**(401이 아니다. 「401이면 API의 존재를 알려 주게 된다」`:23-27`). 참이 되는 조건은 `:13-20`.

- `NEXT_PUBLIC_ENV === 'local'` 또는
- `ENABLE_WS_INTERNAL_API === 'true'` **이고** `K_SERVICE`가 `web-internal-`로 시작

설계서(`app1/docs/20260816-web-internal-design.md`)는 web과 동일한 이미지를 ingress=`INTERNAL_ONLY`·LB 미접속으로 두 번째 배포하고, `web-internal-{project}-{env}`라는 이름으로 한다고 적고 있다. 인증·CSRF는 적용되지 않는다(`route.ts:16-17`).

**요청**(`app1/services/web/src/libs/job-applicants.server.ts:41-75`)

| 이름 | 필수 | 제약 | 400이 되는 조건 |
|---|---|---|---|
| `client_entry_id` | ◯ | 문자열·빈 문자열 불가·255 이하 | 문자열 아님 / 빈 문자열 / 256자 이상 |
| `email` | ◯ | 문자열·255 이하. **빈 문자열 허용** | 문자열 아님 / 256자 이상 / 빈 문자열이 아니면서 `/^[^\s@]+@[^\s@]+\.[^\s@]+$/`에 일치하지 않음 |
| `name` | ◯ | 문자열·빈 문자열 불가·100 이하 | 문자열 아님 / 빈 문자열 / 101자 이상 |
| `language` | – | `'ja'` / `'en'` 중 하나. 기본 `'ja'` | 그 외의 값 |

`email`이 빈 문자열이면 `` `${client_entry_id}@example.com` ``으로 치환한다(`:73`). 더미 메일 생성은 app1 측에도 같은 형태로 존재한다. `language`는 「받기는 하지만 저장할 곳이 없으므로 검증만 한다」(`route.ts:22-24`).

**응답**(`route.ts:88-97`)

```json
{ "user_id": "...", "client_entry_id": "...", "name": "...", "email": "...", "entry_url": "..." }
```

- 신규 **201** / 등록 완료 건의 재전송 **200**(`route.ts:79-81`)
- `entry_url` = `` `${process.env.NEXT_PUBLIC_APP_DOMAIN}/entry-movie/v/${invitationCode}` ``. `NEXT_PUBLIC_APP_DOMAIN`이 설정되지 않았으면 **`null`**(`app1/services/web/src/libs/user-entry-movie-sessions.server.ts:12-17`)
- 의뢰 문서에 있던 `entry_url`의 형태(`/entry-movie/entry?code=...`)와는 다르다. `entry_code`는 반환하지 않는다

**에러**

| 상태 | 조건 | 근거 |
|---|---|---|
| 400 | 위 표의 검증 | `job-applicants.server.ts:41-74` |
| 403 | 기업이 이용 정지(`companies.deleted = true`) | `app1/services/web/src/libs/companies.server.ts:248-257` |
| 404 | 기업이 존재하지 않음 | 같은 파일 `:246` |
| 404 | 모집이 존재하지 않음 / 다른 기업의 모집 | `app1/services/web/src/libs/jobs.server.ts:101-107` |
| 404 | 모집 본체의 E동영상 config(`flowStepType: null`)가 없음 = E동영상 모집이 아님 | `app1/services/web/src/libs/job-entry-movie-configs.server.ts:871-876` |
| 409 | 접수 기간 밖(`isOpen=false` / `openFrom` 전 / `openTo` 후) | 같은 파일 `:878-880` |
| 409 | 같은 `user × job`에 다른 `client_entry_id`가 연결되어 있음 | `job-applicants.server.ts:11-14`, `:144` |
| 500 | 예외 | `route.ts:82-85` |

AI 면접 OFF(`companies.isActive = false`)는 `findCompanyOrError(companyCode, { includeInactive: true })`로 통과시킨다. 「E동영상은 AI 면접을 사용하지 않기 때문」(`route.ts:50-52`). 의뢰 문서 `:186`이 409의 예로 든 `is_entry=false`는 판정에 사용되지 않는다(설계서도 「isEntry는 요구하지 않는다」고 명기).

**멱등성**(`job-applicants.server.ts:114-178`)

멱등 키는 `client_entry_id`가 아니라 **같은 `user × job`의 응모가 1건**이라는 것이다. ATS의 재전송은 같은 email → 같은 `User`로 해석되므로 기존 응모가 걸린다는 구성이다. 기존 응모가 있는 경우는 3가지로 분기한다.

| 기존 행의 `client_entry_id` | 동작 |
|---|---|
| 같은 값 | 생성하지 않고 기존 것을 반환(`created: false` → 200) |
| `null`(공모 경유 등) | `updateMany({ where: { id, clientEntryId: null } })`로 연결하고 기존 것을 반환. 0건 갱신이면 다시 조회하고, 다른 ID면 409 |
| 다른 값 | 409 `Applicant already registered with a different client_entry_id` |

기존 응모가 없으면 `jobApplicant.create({ userId, jobId, clientEntryId, isLoginless: true })`. P2002(부분 unique index 위반)는 `client_entry_id`로 기존 행을 다시 조회해 멱등 응답으로 회복시킨다(`:165-178`). 이 index는 app1-frontend 측의 migration(아래 §5)이다.

**생성되는 행**

| 테이블 | 내용 | 근거 |
|---|---|---|
| `users` | `findOrCreateApplicantUser(email, name)`. email로 조회해 없으면 만든다 | `route.ts:73` |
| `job_applicants` | `userId` / `jobId` / `clientEntryId` / `isLoginless: true` | `job-applicants.server.ts:166-169` |
| `user_entry_movie_sessions` | `ensureEntryMovieSession(jobApplicantId)`. `job_applicant_id`는 unique이므로 기존 것이 있으면 초대 코드를 재사용. **발번한 `invitation_code`만 가지며, 요청 본문에서 온 값은 저장하지 않는다** | `user-entry-movie-sessions.server.ts:31-64`, `route.ts:22-24` |

**감사 로그**: `respondWithAudit`로 수동 기록. 「지원자의 name / email(개인정보)을 남기지 않도록 parameters에는 `{ companyCode, jobCode, client_entry_id }`만 넘기고, 요청 본문은 기록하지 않는다. 본 API는 인증을 거치지 않으므로 감사 로그의 조작자 email은 비게 된다」(`route.ts:27-29`).

#### 4-3. workspace의 호출 대상과 app1 구현이 가리키는 것의 차이

| 항목 | workspace가 보내는 것 | app1 구현이 기대하는 것 |
|---|---|---|
| 경로 | `{app1_COMPANY_WEB_HOST}/api/companies/{code}/jobs/{job_code}/entry-movie-applicant` | `/api/internal/companies/{companyCode}/jobs/{jobCode}/job_candidates` |
| 호스트 | 공개 측 서비스(`web-*`)를 가리키는 env 템플릿 | 내부 전용 서비스(`web-internal-*`). 공개 측에서는 `/api/internal/`이 404 |
| body | `{email, name}` | `{client_entry_id, email, name, language?}`. `client_entry_id`가 없으면 400 |

`app1/docs/20260816-web-internal-design.md`의 「workspace 측 의뢰 사항」은 다음을 들고 있다.

1. env `app1_COMPANY_WEB_INTERNAL_HOST`를 추가하고, E동영상 지원자 등록 API 호출은 그쪽(web-internal의 run.app URL)으로 향하게 한다. 기존 API(기업 동기화·ai-interview-usage)는 현행 접속 대상 그대로
2. 요청에 인증 정보는 불필요(현시점). Origin 헤더도 필수가 아니다
3. 「API 계약의 전제」(`client_entry_id`의 유일성 보장)에 대한 인식 맞추기

`app1_COMPANY_WEB_INTERNAL_HOST`는 app0-workspace 리포지토리 전체를 grep해도 결과 0건(미정의).

같은 설계서가 명기하는 「API 계약의 전제」(workspace 측 보증 사항, 2026-08-16 결정)는 2가지다.

1. 같은 `client_entry_id`를 다른 `jobCode`로 전송하는 일은 발생하지 않는다는 전제(`client_entry_id`는 응모 단위로 유일하며, 다른 모집에 돌려쓰지 않는다)
2. 빈 email의 더미 값 `[client_entry_id]@example.com`은 `client_entry_id`가 기업을 넘어 충돌하지 않는다는 전제(충돌하면 `User.email`의 글로벌 unique 때문에 같은 User로 모인다)

스코프 밖으로 「호출원 인증의 도입」을 들고, 「현상의 도달 제어는 ingress=INTERNAL_ONLY에 의한 『공유 VPC 안에서의 도달성』뿐이며, 호출원 서비스나 테넌트를 증명하지 않는다」「기존 `client_entry_id`를 지정한 응답에서 지원자의 이름·메일 주소·초대 URL을 취득할 수 있는 리스크도 수용한다」고 적고 있다.

#### 4-4. 참고할 수 있는 기존 내부 API(`ai-interview-usage`)

`app1/services/web/src/app/api/companies/[companyCode]/ai-interview-usage/route.ts`(37행). 의뢰 문서 `:40`이 「설계 참고」로 든 것이다.

- 배치는 **공개 namespace**(`/api/companies/...`). `/api/internal/`이 아니다
- `withAuditLog(AUDIT_LOG.AI_INTERVIEW_USAGE.GET, ...)`로 감싼다(`:13`)
- 쿼리 검증 → `findCompanyOrError(companyCode, { includeDeleted: true, includeInactive: true })` → 집계 순서(`:18-32`)
- 에러 형식은 일관되게 `NextResponse.json({ error: <message> }, { status })`. `findCompanyOrError` / 검증 함수가 반환하는 `{ message, status }`를 그대로 흘려보낸다
- catch는 `console.error` 뒤에 500 `{ error: 'Internal server error' }`(`:33-36`)

`job_candidates` 측과의 차이는 감사 로그를 감싸는 방법(`withAuditLog`인가 `respondWithAudit`인가)과 namespace다. `respondWithAudit`를 쓰는 이유는 「지원자의 개인정보를 남기지 않기」 위해서다(`job_candidates/route.ts:27-31`).

### 5. app1-frontend의 초대 코드 관련 현황

#### 5-1. 설계상의 위치

`docs/design/applicant-entry-authentication.md` §2.2의 형식 목록(`:37-60`).

| # | 방식 | 입구 | 본인성 요소 | 메일 입력 | 용도 |
|---|---|---|---|---|---|
| B-1 | 표준 입장 | `/v/:invitationCode` | 초대 코드(비밀) × 지원자 본인의 메일 주소 | 필요 | 기본 |
| B-2 | 메일 등록 입장 | `/i/:invitationCode` | 초대 코드 × 새로 등록하는 메일 주소 | 필요(등록) | 초대 시점에 지원자의 메일을 보유하지 않은 경우 |
| B-3 | 메일 생략 입장 | `/v/:invitationCode`(`skip_email_login=true`) | 초대 코드만 | 불필요 | 초대 코드 발행처가 지원자 본인을 특정한 경우 |

「본인성이 2요소가 되는 것은 B-1뿐이다. B-2의 메일 주소는 대조할 상대가 존재하지 않으므로, B-3와 마찬가지로 초대 코드를 아는 사람이면 입장할 수 있다」(`:54-55`).

§2.3의 이용 케이스 대응(`:66-71`).

| 이용 케이스 | 초대 코드 발행 | 입장 |
|---|---|---|
| app0만 / 공모 동선 | A-1(재발송은 A-2) | B-1 |
| app0만 / 사전 등록 | A를 거치지 않음 | B-1(메일 주소 미취득이면 **B-2**) |
| ATS + API 연동 | A를 거치지 않음(연동 시 발행) | **B-3** |
| ATS + 간이 연동 | A-1(재발송은 A-2) | B-1 |

「ATS + app0를 API 연동해 이용하는 경우」의 설명은 「ATS가 지원자 데이터를 연동하고, 그 시점에 초대 코드를 발행한다. 본인 특정은 ATS 측에서 끝나 있으므로 입장 시 메일 주소를 요구하지 않는다」(`:89-95`).

#### 5-2. 구현의 현재 위치

| 대상 | 상태 | 근거 |
|---|---|---|
| `/v/:invitationCode` | 라우트는 존재하지만 **mock**. 쿼리 `access_code`가 상수 `SECRET_ACCESS_CODE`와 일치하지 않으면 `notFound()`. 지원자는 `findMockApplicantByInvitationCode`에서 조회한다 | `src/app/(entry)/(auth)/v/[invitationCode]/page.tsx:7`, `:18-24` |
| `/i/:invitationCode` | **라우트가 존재하지 않음**(`src/app` 아래에 `i` 디렉터리 없음) | `find src/app -type d -name "i"`가 0건 |
| `resolveInvitationEntry` | **존재하지 않음**(`src` / `docs` / `.claude`를 grep해서 0건). `docs/work/20260903-invitation-entry-flow.md`의 스텝 1에서 「`src/libs/`에 추가」로 되어 있는 미착수 TODO | 같은 work doc의 TODO 목록 |
| `createJobApplicant` | 존재한다. `job_applicants.invitation_code`를 채번해 `JobApplicant`를 만든다 | `src/libs/job-applicants.server.ts:30-47` |

`createJobApplicant`(`:30-47`)는 `generateInvitationCode()`를 최대 5회까지 다시 채번한다. 부분 unique index 위반인지 여부는 P2002의 `meta.target`에 `invitation_code`가 포함되는지로 판정하고(`:16-23`), 그 밖의 유일 제약 위반(유효 행의 `(user_id, job_id)` 충돌 등)은 그대로 던진다. `generateInvitationCode()`는 15바이트 난수를 base64url로 만들고, 헷갈리는 `l` `I` `O` `0`을 `s` `x` `y` `z`로 치환한다(`src/libs/invitation-code.server.ts:4-13`).

호출하는 곳은 ATS loginless 5개 경로(`src/app/api/ats/{ats4,ats6,ats1,ats2,ats3}/loginless/session/route.ts`), `src/app/api/jobs/[jobId]/users/[userId]/applicant/route.ts:177`, `src/libs/movie-log.server.ts:38`, `src/libs/auth-options.server.ts:462`다.

같은 파일의 `findJobApplicantOrError(userId, jobId)`(`:54-70`)는 `userId + jobId`로 조회해 404를 반환한다. `clientEntryId`로는 조회하지 않는다.

#### 5-3. 초대 코드의 저장 위치가 2군데 있다

| 테이블·열 | 타입 | 채번하는 구현 |
|---|---|---|
| `job_applicants.invitation_code` | `VARCHAR(64)`, 부분 unique(`WHERE invitation_code IS NOT NULL AND deleted = FALSE`) | app1-frontend의 `createJobApplicant` |
| `user_entry_movie_sessions.invitation_code` | `VARCHAR(50)`, `@unique` | app1 web의 `ensureEntryMovieSession` |

Prisma 정의는 `prisma/schema.prisma`의 `model JobApplicant`와 `model UserEntryMovieSession`. migration은 다음 2개다.

- `prisma/migrations/20260902000000_add_invitation_code_and_entry_code/migration.sql` — `job_applicants.invitation_code`, `job_applicants_invitation_code_active_key`(부분 unique), `jobs.skip_email_login`(NOT NULL DEFAULT false), `jobs.entry_code`(unique), `companies.enable_invitation_entry`(NOT NULL DEFAULT false). PR #5338
- `prisma/migrations/20260816000000_add_job_applicants_client_entry_id_unique_index/migration.sql` — `job_applicants_client_entry_id_active_key`(`WHERE client_entry_id IS NOT NULL AND deleted = FALSE`). 주석에 「client_entry_id는 테넌트 횡단으로 유일(workspace 측에서 보증)하므로 단독 컬럼으로 건다」

`docs/work/20260903-invitation-entry-flow.md`(`origin/release/20260929`. 작성 2026-09-03 / 최종 갱신 2026-09-07 / 상태 「계획 중」)의 결정 사항이 이 2군데를 어떻게 합칠지 적고 있다.

| # | 내용 | 상태 |
|---|---|---|
| a | 초대 코드의 정본은 `job_applicants.invitation_code`. web의 `ensureEntryMovieSession`은 `user_entry_movie_sessions.invitation_code`에 쓰고 있으므로, 쓰기 대상을 `job_applicants.invitation_code`로 바꾼다. 관리 화면의 지원자 등록(app1 측 PR)도 같은 함수를 호출하므로 같은 수정이 필요하다 | 결정 |
| b | 이행 기간에 읽는 쪽에서 `job_applicants` → 없으면 `user_entry_movie_sessions`로 fallback할 것인가 | **하지 않는다**. a를 먼저 끝내고 `job_applicants`만 읽는다 |

같은 doc의 스텝 3「채번 측의 정합(app1 / web)」은 미착수 TODO로 다음 2건을 든다.

- `ensureEntryMovieSession`의 쓰기 대상을 `job_applicants.invitation_code`로 변경
- `buildEntryMovieInvitationUrl`의 URL을 `/entry-movie/v/` → `/v/`로 변경

같은 doc의 「개요」는 `/i/`(B-2)를 명시적으로 **스코프 밖**으로 둔다(`:15`). `/v/` 입장은 NextAuth에 Credentials provider `login`을 추가해서 처리하는 방침(결정 사항 d)이고, B-1 / B-3 분기는 `jobs.skip_email_login`을 서버가 보고 결정한다(결정 사항 q, `docs/design/applicant-entry-authentication.md` §2.2의 「B-3 판정은 서버가 이 설정값만으로 한다」). `/v/` 페이지와 `authorize()`는 같은 해석 함수로 `companies.deleted / is_active / enable_invitation_entry`, `jobs.deleted / is_active`, `users.deleted`, `job_applicants.deleted`, `usage_periods`의 기간 내 여부를 확인한다(결정 사항 q).

## 미확인 사항

| # | 내용 | 확인 방법 |
|---|---|---|
| 1 | 각 환경의 `app1_COMPANY_WEB_HOST` 실제 값 | env 템플릿만 봤다. Cloud Run의 리비전 env / Secret Manager를 `gcloud run services describe`로 확인한다 |
| 2 | `web-internal-*`가 실제로 development / staging / production에 배포되어 있는지 | app2-gcp-infra의 `setup_company_web.tf`와 `gcloud run services list`. 인프라 담당자에게 확인 |
| 3 | 각 환경의 `NEXT_PUBLIC_APP_DOMAIN`(`entry_url`의 호스트가 된다) | 위와 같음. web과 web-internal에서 같은 값인지도 확인 필요 |
| 4 | app1 측이 다른 경로(`/api/internal/.../job_candidates`)로 구현을 마쳤다는 것이 workspace 팀에 전달되었는지. 전달되었다면 workspace 측 수정(호출 대상 URL·`client_entry_id` 전송·`app1_COMPANY_WEB_INTERNAL_HOST` 추가) 예정 | Slack `#app1-workspace` / `app0-rearchitecture` 스레드. workspace 측 담당자에게 확인 |
| 5 | 의뢰 문서와 로드맵 §9 중 어느 쪽이 현재의 합의인지(`external_id` / `entry_code` / `language` / `entry_route`의 필요 여부) | 의뢰원인 workspace 담당자에게 확인. PR #2144의 Notes는 「`client_entry_id` 필수화는 합의 완료」라고 적고 있고, `external_id`는 사용되지 않았다 |
| 6 | 현재 `app1_ENTRY_MOVIE_APPLICANT_MOCK`이 dev / stg에서 활성화되어 있는지. 활성화되어 있다면 mock `entry_url`을 가진 candidate가 이미 만들어져 있을 가능성 | workspace의 각 환경 env를 확인. `candidate_details.interview_url`에 `/entry-movie/entry?code=`를 포함하는 행을 SQL로 센다 |
| 7 | `/i/:invitationCode`(B-2)의 설계 문서가 존재하는지 | `docs/design/applicant-entry-authentication.md` §2.2에 방식 정의가 있을 뿐이고 플로 설계는 찾지 못했다. `docs/work/20260903-invitation-entry-flow.md`는 스코프 밖이라고 명기하고 있다 |
| 8 | 더미 메일로 만들어진 app1 `users` 행이 정식 메일 입력 시 어떻게 취급되는지(같은 `User`의 email을 갱신하는지, 다른 `User`를 만드는지)를 결정한 기록이 있는지 | 로드맵 §10.4에서는 「미의뢰」. app1 측에도 해당 구현은 찾지 못했다 |
| 9 | workspace의 「API 계약의 전제」(`client_entry_id`의 테넌트 횡단 유일성)가 workspace 측에서 실제로 보증되는지 | workspace의 `candidates`는 `(company_id, client_entry_id)` unique. 기업을 넘는 유일성은 스키마상으로는 담보되지 않는다. ATS 사업자 측 채번 규칙의 확인이 필요 |
| 10 | PR #2144를 클로즈한 뒤, 의뢰 문서 측(app0-workspace)을 갱신하기로 이야기되었는지 | 의뢰 문서는 2026-09-10 시점에 경로·body 모두 옛 사양 그대로 |

## 참조

**app1-frontend(정본)**

- `docs/design/applicant-entry-authentication.md`
- `docs/work/20260903-invitation-entry-flow.md`（`origin/release/20260929`）
- `src/libs/job-applicants.server.ts`、`src/libs/invitation-code.server.ts`
- `src/app/(entry)/(auth)/v/[invitationCode]/page.tsx`
- `prisma/schema.prisma`（`JobApplicant` / `UserEntryMovieSession`）
- `prisma/migrations/20260902000000_add_invitation_code_and_entry_code/migration.sql`（#5338）
- `prisma/migrations/20260816000000_add_job_applicants_client_entry_id_unique_index/migration.sql`

**app0-workspace**

- `docs/roadmap/app1API설계_E동영상용_지원자등록.md`
- `docs/roadmap/E동영상대응-2609-1/README.md`(§9 / §10.3 / §10.4 / §10.5)
- `services/api/app/api/v1/oauths/job_candidate_invitations/job_candidate_invitations_api.py`
- `services/api/app/api/v1/oauths/job_candidates/job_candidates_api.py`、`.../job_candidates_utils.py`
- `services/api/app/core/app1_company_web_client.py`、`.../settings.py`、`.../constants.py`、`.../tenant_utils.py`
- `services/api/app/utils/app1_auth.py`、`.../email.py`
- `services/api/app/models/candidate.py`、`services/api/app/schemas/job_candidate.py`、`.../job_candidate_invitation.py`

**app1**

- `docs/20260816-web-internal-design.md`
- `docs/work/20260816-web-internal-implementation.md`
- `services/web/src/app/api/internal/companies/[companyCode]/jobs/[jobCode]/job_candidates/route.ts`
- `services/web/src/libs/job-applicants.server.ts`、`.../user-entry-movie-sessions.server.ts`、`.../job-entry-movie-configs.server.ts`、`.../companies.server.ts`、`.../jobs.server.ts`
- `services/web/src/middleware/internal-namespace-guard.ts`
- `services/web/src/app/api/companies/[companyCode]/ai-interview-usage/route.ts`
- PR #2144(CLOSED), 브랜치 `origin/feature/entry-movie-applicant-api`
- PR #2359(내부 API 지원자 등록 테스트, 2026-08-27 머지)
