# 지원자 입장 방식 결정 사항과 작업

작성일: 2026-09-01
최종 갱신: 2026-09-13
상태: 입구 5가지 방식은 구현 완료. 실제 지원자를 새 방식으로 흘려보내는 배선(채번 대상 변경)이 미완

## 이 파일의 역할

**결정된 사항에 따른 구현 방침과 작업**을 적는다. 논점 자체·결정 경위·조사 사실은 적지 않는다.

- **논점과 결정 경위** → [20260901-login-methods-discussion-points.md](docs/work/discussion/2026/20260901-login-methods-discussion-points.md)
- **현황 사실·DB 구조 조사** → [20260901-login-methods-research.md](docs/work/research/2026/20260901-login-methods-research.md)
- app0의 기존 구현 → [20260901-app0-login-research.md](docs/work/research/2026/20260901-app0-login-research.md)
- 결정된 설계 자체 → `docs/design/applicant-entry-authentication.md`

## 1. 전제

**기존 메커니즘은 그대로 남긴다.** 새 방식은 기존 방식과 **병존**시켜 둘 다 사용할 수 있는 상태로 둔다.
그 위에서 공개 모집·입장에 대응할 수 있게 한다. 기존 경로의 이관은 하지 않는다. 전환은 점진적으로 진행한다.

## 2. 착수 순서

| 순서  | 대상                | 비고                     |
| --- | ------------------- | ------------------------ |
| 1   | **입장** — ATS 연동 | 여기서 시작한다           |
| 2   | **입장** — 간이 연동 |                          |
| 3   | **초대 코드**      | 메일 기능 고려가 필요   |
| 4   | **공개(공개 모집)**    | 다음 스텝으로 미룸 |

## 3. DB 구현 방침

### 3.1 컬럼을 추가한다

| 테이블         | 컬럼                        | 타입            | NULL   | 기본값 | 유일 제약                                                            | 용도                               | Phase |
| ---------------- | ------------------------- | ------------- | ------ | ---------- | ------------------------------------------------------------------- | ---------------------------------- | ----- |
| `job_applicants` | `invitation_code`         | `VARCHAR(64)` | 허용   | 없음       | 부분 UNIQUE `WHERE invitation_code IS NOT NULL AND deleted = FALSE` | 초대 코드. 입장의 열쇠               | 1     |
| `jobs`           | `skip_email_login`        | `BOOLEAN`     | 불허 | `false`    | 없음                                                                | B-3(메일 생략 입장) 전환    | 1     |
| `companies`      | `enable_invitation_entry` | `BOOLEAN`     | 불허 | `false`    | 없음                                                                | 초대 코드 방식의 기업 단위 개방 제어 | 1     |
| `jobs`           | `entry_code`              | `VARCHAR(64)` | 허용   | 없음       | UNIQUE                                                              | 엔트리 코드. 공개 지원의 입구   | 4     |

**NULL을 허용하는 이유**: `invitation_code`와 `entry_code`는 기존 행과, 해당 방식을 쓰지 않는 모집에서는 값을 갖지 않는다.
기존 행에 일괄 채번은 하지 않는다(D-9). NOT NULL로 하면 기존 데이터 이관이 필요해진다.

`job_applicants`는 지원자 1명 × 모집 1건 = 유효 1행이므로 초대 코드도 1개다.
재발급은 행을 다시 만드는 것이 아니라 `invitation_code` UPDATE로 한다(이전 코드는 즉시 무효·이력 없음).

### 3.2 컬럼을 추가하지 않고 기존 값의 전달을 고친다

| 대상                                  | 현황                                                   | 수정 내용                                     | Phase                        |
| ------------------------------------- | ------------------------------------------------------ | -------------------------------------------- | ---------------------------- |
| `src/libs/auth-options.server.ts:370` | `token.atsId`에 `tempSession.compoundId`를 넣고 있다 | `tempSession.atsId`(ATS 쪽 UserId)를 넣는다 | Phase 1 대상 외. D-7 정비 시 |
| `src/app/(ats)/ats2/route.ts:68`     | `ats_id_*` Cookie에 `client_entry_id`를 넣고 있다    | `entry_id`(ATS 쪽 UserId)를 넣는다          | 위와 동일                         |

`temporary_ats_sessions.atsId`는 ats2가 `entry_id`를 임의 수신으로 저장하므로 null이 될 수 있다.
전달을 고칠 때는 `ats_id`가 없는 경우의 처리(`client_entry_id`로 폴백할지, null인 채로 둘지)를 결정한다.

### 3.3 추가도 변경도 하지 않는 것

| 대상                                              | 판단                                                                                  |
| ------------------------------------------------- | ------------------------------------------------------------------------------------- |
| `ats_candidate_id` 컬럼                             | **신설하지 않는다.** 기존의 `ats_id`(`schema.prisma:291,457,519`)를 사용한다                 |
| `user_entry_movie_sessions.invitation_code`       | **전용하지 않는다.** 녹화 전형의 기존 경로가 사용한다. 새 방식은 `job_applicants` 쪽을 정본으로 한다     |
| `job_entry_movie_configs.entry_code`              | **전용하지 않는다.** 단위가 모집 × 플로우 스텝이어서 모집 단위의 엔트리 코드로 쓸 수 없다  |
| `temporary_ats_sessions`의 임시 세션 메커니즘     | **건드리지 않는다.** 기존 ATS 경로가 그대로 사용한다                                            |
| `job_applicants.client_entry_id` / `applicant_id` | **건드리지 않는다.** 역할은 현행 그대로                                                       |
| `users.email`의 NOT NULL 해제                    | **하지 않는다.** 더미 주소로 행을 만들고 본인이 등록한 시점에 UPDATE하는 형태로 했기 때문 |

전용하지 않는 기존 컬럼은 병존 기간 동안 남긴다. 기존 경로를 쓰지 않게 된 시점에 삭제를 별도로 판단한다.

## 4. 작업

### Phase 1. 입장 — ATS 연동

엔트리 코드는 당초 Phase 4를 상정했으나, 모집 생성 시의 채번·관리 화면의 URL 전환·외부 API가 반환하는 URL
모두가 필요로 하므로 Phase 1로 앞당긴다.

#### 브랜치

본문의 변경은 `main`이 아니라 **`release/YYYYMMDD`** 를 베이스로 한다. 구현이 순서대로 릴리스 브랜치에 들어가 있고
`main`에는 포함되지 않기 때문이다(`main` 베이스로 따면 `/v/`가 목업이던 시절의 코드에 닿는다).
규약은 [release-strategy skill](../skills/release-strategy/SKILL.md)이 정본이며, 요점은 다음 2가지다.

- backmerge는 **main → 날짜가 앞선 release → 뒤의 release**의 **일방향**
- 따라서 **날짜가 가장 앞선 open release에 올린다.** 뒤의 release에는 backmerge로 전달되지만,
  **뒤에 넣은 것은 앞으로 전달되지 않는다**

**현재 이 기능군은 `release/20260929`에만 있다.** 직전 릴리스인 `release/20260915`에는
배포 기반·Cognito·`/i/`·`/ov/` `/ovsi/` 구현 어느 것도 들어 있지 않다.
**이대로라면 20260915 릴리스에는 실리지 않는다.** 실어야 한다면 20260915에 별도 PR을 올린다
(`.claude/skills/release-strategy/sh/branch-status.sh --grep <문자열>`로 소재를 확인할 수 있다).

#### 완료

- [x] 컬럼을 추가한다(PR #5338. `job_applicants.invitation_code` / `jobs.skip_email_login` / `jobs.entry_code` / `companies.enable_invitation_entry`)
- [x] URL 패스를 예약한다(PR #5339. `/v/:invitationCode` / `/ov/:entryCode` / `/ovsi/:entryCode`)
- [x] 초대 코드 생성 함수를 마련한다(PR #5340. `generateInvitationCode()`)
- [x] 지원자 생성 시 초대 코드를 채번한다(PR #5343. `jobApplicant.create` 8곳을 `createJobApplicant()` 경유로 통일)
- [x] 모집 생성 시 엔트리 코드를 채번한다(app1 #2412. 10자 × 32자 문자 집합, 5회 재시도)
- [x] 기업 설정에 입장 방식 on/off를 추가한다(app1 #2411. `companies.enable_invitation_entry`)
- [x] 관리 화면이 표시하는 모집 URL을 on/off로 전환한다(app1 #2413)
- [x] 지원자 화면 UI를 목업으로 마련한다(PR #5342. `/v/` `/ov/` `/ovsi/` 3개 화면)
- [x] **입장 라우트 `/v/:invitationCode`를 구현한다**(B-1 / B-3). `release/20260929`에 반영 완료
- [x] **입장 라우트 `/i/:invitationCode`를 구현한다**(B-2 메일 등록 입장). PR #5442(로직) / #5443(UI) / #5441(설계).
      `/v/`와는 독립된 라우트로 했다(D-12). 더미 메일 상태의 지원자는 `/v/`에서 `/i/`로 리다이렉트한다
- [x] 같은 모집에 이미 지원한 메일 주소가 입력된 경우의 처리. PR #5476(지원 통합을 그만두고 입장 실패로 한다) /
      #5477(본인에게 기존 입장 URL을 안내하는 메일을 보낸다)
- [x] `/v/` `/i/`의 `SECRET_ACCESS_CODE` 가드를 제거한다(PR #5471)
- [x] 설계 문서의 기호(B-1 등)를 코드 내 주석에서 전부 없앤다(PR #5475)
- [x] **메일 송신 기반을 마련한다**(Phase 3을 앞당김. 아래 「Phase 3」 참조). PR #5481 / #5483 / #5491
- [x] **입장 시 Cognito 사용자를 마련한다**(논의 #5479, PR #5482 / #5487)
- [x] 관리 화면에서 지원자를 수동 등록하고 초대 URL을 복사할 수 있게 한다.
      app1 #2503(API) / #2504(모달) / #2502(URL 복사) / #2517(디자인 수정)
- [x] 수동 등록한 지원자에게도 Cognito 사용자를 마련한다. app1 #2552 / #2563
- [x] Cloud Run 환경 변수를 투입한다. app2-gcp-infra #922(배포 기반의 접속처) / #923(web의 Cognito)
- [x] **공개 지원의 입구 `/ov/:entryCode` `/ovsi/:entryCode`를 구현한다**(Phase 4를 앞당김).
      PR #5495(엔트리 코드 해석과 화면의 실데이터화) / #5496(등록과 인증 메일) / #5497(재전송).
      **목업은 전부 폐지**(`mock-applicant.ts` / `mock-job.ts` 삭제), `SECRET_ACCESS_CODE` 가드도
      `(entry)` 하위에서 없어졌다

#### 입장 플로우의 상세는 별도 문서가 담당한다

`/v/`의 인증 플로우는 [20260903-invitation-entry-flow.md](docs/work/plan/2026/20260903-invitation-entry-flow.md)(PR #5372)가
결정 사항 a~s와 4단계 TODO로 관리하고 있다. **이 파일은 그 내용을 중복해서 갖지 않는다.**
메일 등록 입장(`/i/`)은 `research` / `discussion` / `plan`의
`2026/20260910-entry-movie-applicant-relay.md` 3개(PR #5441)가 담당한다.
**slug는 중계 조사에서 시작한 흔적이며, 내용은 `/i/`의 설계다.**

**20260903의 TODO 절은 구현을 따라가지 못하고 있다.** 스텝 1(읽기)·2(입장)는 구현 완료지만 체크가 되어 있지 않고,
스텝 4도 `/v/` 쪽은 끝났다. 그쪽을 참조할 때는 TODO의 체크가 아니라 이 파일의 「완료」를 본다.

구현 완료된 요점만 적는다. `/v/:invitationCode`는 page로서 실데이터를 해석하고,
NextAuth에 **`login` provider를 신설**하여 `/api/auth/callback/login`에서 cookie 발행까지 1단계로 끝낸다.
재입장은 `token.job_applicant_id` 일치로 판정하며, cookie는 로그인부터 24시간의 절대 기한이다.
메일 대조에는 초대 코드 단위·IP 단위의 잠금(`src/libs/invitation-entry-lock.server.ts`)이 있다.

route handler와 httpOnly Cookie로 초대 코드를 URL에서 숨기는 안(PR #5354)은 채택하지 않고 클로즈했다.

#### 남은 것

**external-api의 기존 사양은 바꾸지 않는다.** 초대 코드 발급은 external-api가 아닌 곳에 **신규 API**를 만들어 처리한다.
배치 위치와 방식은 미결(아래 「미결 사항」).

| #   | 작업                                                                       | 리포지토리           | 상태   | 의존 |
| --- | -------------------------------------------------------------------------- | -------------------- | ------ | ---- |
| 1   | **초대 코드를 발급하는 새 API를 설계·구현한다**                            | 미정                 | 미착수 | —    |
| 2   | **기존 모집에 `entry_code` backfill**                                     | 운용(SQL)          | 미착수 | —    |
| 3   | **채번 쪽을 `job_applicants.invitation_code`로 맞춘다**(#5372 스텝 3) | app1(web) | 미착수 | —    |
| 4   | 지원자가 입력한 전화번호의 저장처를 결정한다                                   | app1-frontend       | 미착수 | —    |
| 5   | 기존 경로와 병존해 동작하는 것을 확인한다                                       | 양쪽                 | 미착수 | 1~4 |

**입구 구현은 갖춰졌으나 배선은 미완.** 라우트는 5가지 방식(`/v/` `/i/` `/ov/` `/ovsi/`와 `skip_email_login`) 모두
구현 완료이며, 실제 지원자를 새 방식으로 흘려보내는 것은 3이 들어간 뒤부터다.

**3은 `/v/` `/i/`를 실제로 쓸 수 있는지를 좌우한다.** app0-workspace의 중계와 관리 화면에서 만들어진 지원자의 초대 코드는
지금도 `user_entry_movie_sessions.invitation_code`에 채번되고, 배포하는 URL도 `/entry-movie/v/{code}` 그대로다.
`resolveInvitationEntry`는 `job_applicants.invitation_code`만 읽으므로,
3이 들어가기 전까지 이 지원자들은 `/v/`에도 `/i/`에도 도달할 수 없다
(QA에서는 `job_applicants.invitation_code`에 손으로 값을 넣어 검증하고 있다).
구 경로(`/entry-movie/{stepId}`)는 살아 있으므로 망가진 것은 아니다.

**4는 입력을 버리고 있는 상태.** `/ov/`의 회원 가입은 전화번호를 입력받지만,
`users`에도 `job_applicants`에도 컬럼이 없고, 추가 정보(`user_entry_movie_additional_answers`)에도
「전화번호」 마스터 행이 없다. 현재는 검증만 하고 저장하지 않는다. 컬럼을 추가할지 추가 정보 마스터에 추가할지 결정한다.

**2는 `/ov/` `/ovsi/`를 기존 모집에서 쓸 수 있는지를 좌우한다.** `jobs.entry_code`는 신규 생성 시에만 채번되므로
기존 모집에서는 해석할 수 없어 404가 된다.

#### 3(채번 쪽 정합)의 내용

web의 `ensureEntryMovieSession`은 `user_entry_movie_sessions.invitation_code`에 채번하고 있으며,
`buildEntryMovieInvitationUrl`이 `/entry-movie/v/{code}`를 조립한다.
**초대 코드의 정본은 `job_applicants.invitation_code`** 이므로 쓰기 대상과 URL 양쪽을 바꾼다.

이로써 「web이 배포한 초대 URL을 받는 곳이 app1-frontend 쪽에 없다」는 상태도 해소된다.

#### 입구 제어는 기업 설정 하나가 되었다

`SECRET_ACCESS_CODE`에 의한 미릴리스 가드는 4개 화면 모두에서 제거 완료(PR #5471 / #5495).
목업(`mock-applicant.ts` / `mock-job.ts`)도 삭제했다.

이후로는 **`companies.enable_invitation_entry`가 유일한 입구 제어**가 된다.
기본값이 `false`이므로 설정을 on으로 하지 않은 기업의 URL은 이유를 표시하지 않고 404가 된다.

#### 공개 지원(`/ov/` `/ovsi/`)에서 결정한 것

- **회사 로고와 기업 개인정보 처리방침은 표시하지 않는다.** `companies`에 컬럼이 없으므로
  컴포넌트 쪽의 기존 폴백(로고 미표시, 동의 문구는 app0의 이용약관·개인정보 처리방침만)으로 처리했다.
  컬럼 추가와 관리 화면 대응은 별도 판단
- **같은 모집에 같은 메일 주소의 지원이 이미 있으면 기존 초대 URL을 재전송한다**(다시 채번하지 않는다).
  화면 문구는 신규 등록 시와 동일하게 하여, 그 주소가 등록되어 있는지를 외부에서 판별할 수 없게 한다
- **입장 URL은 화면에 표시하지 않고 메일에만 싣는다.** 표시하면 엔트리 코드(공개)만 아는 제3자가
  타인의 메일 주소를 입력해 입장 URL을 얻을 수 있다
- **등록·재전송 API는 `/api/auth/` 하위에 둔다.** `/ov/`는 middleware의 matcher 밖이라 `__csrf`가 발행되지 않아,
  `/api/` 바로 아래에 두면 첫 POST가 반드시 403이 된다. matcher에 추가하면 미인증으로 취급되어 `/sign-in`으로 넘어간다.
  인증이 없는 공개 창구이므로 CSRF가 아니라 시도 횟수로 방어한다
- **연타 대책은 시도 자체를 센다.** `invitation-entry-lock.server.ts`는 대조의 *실패* 횟수를 세는 구조인데,
  공개 지원은 1회 시도 = 메일 1통이므로 그대로는 전용할 수 없다. 구조는 맞추되 별도로 마련했다.
  **상한값(IP 10회 / 엔트리 코드 100회·각 10분)에는 근거가 없으며, 운용 실측을 통한 조정이 필요하다.**
  엔트리 코드는 공개 URL이라 정규 지원자 다수가 동시에 사용하므로, 엄격하게 하면 인기 모집이 멈춘다
- **`client_entry_id`는 이미 사용 중인 값이면 싣지 않는다.** 유효 행 사이에서 테넌트 횡단으로 유일(부분 unique index)하므로,
  충돌하는 값을 그대로 넣으면 등록 자체가 실패한다. 쿼리명은 기존 ATS 경로(`ats6` / `ats2` / `ats4` / `ats3` /
  `service2`)에 맞춰 `client_entry_id`
- **모집 기간 외에는 화면은 열리고 전송만 실패한다.** 기간 판정은 `resolveInvitationEntry`와 마찬가지로 status를 반환하고,
  API 쪽에서 기간 내가 아니면 404로 한다. 기간 외 안내 화면을 표시할지는 미결

#### 미결 사항

**1. ATS + API 연동의 입장 방식.**
설계 문서 §2.3은 「ATS + API 연동은 초대 코드를 **연동 시에 발급**하고, 입장은 **B-3**」으로 정하고 있다.
그러나 external-api를 바꾸지 않는다면 **연동 시에 발급할 계기가 없다**. ATS가 받는 URL은 기존 그대로이며
(`{APP_URL}/{ats_integration}?company_code=&job_code=`), 지원자는 기존의 `/ats6` 등의 입구로 들어온다.
초대 코드는 입장 시에 채번되지만(#5343), 그것은 입장 후이므로 ATS에는 배포할 수 없다.

- 기존 그대로(기존 입구·기존 loginless)로 할지
- 새 API를 거쳐 발급해 `/v/`로 맞출지(ATS 쪽이 새 API를 호출해야 한다)

결정되는 대로 설계 문서 §2.3을 재검토한다.

**2. 새 API의 배치 위치.**

| 후보                        | 성질                                             | 우려                                                 |
| --------------------------- | ------------------------------------------------ | ---------------------------------------------------- |
| app1-frontend의 API Route | Prisma의 진실 원천과 loginless 세션 발행을 갖는다 | 외부 공개 API의 창구가 external-api와 2개로 나뉜다 |
| web의 API          | 기업용 BFF. 모집·기업 설정을 갖는다               | 지원자 데이터 발행을 관리 쪽에 두게 된다           |
| 새 서비스                  | 책무가 명확                                       | 초기 구축 비용이 크다                               |

참조 구현은 app0의 `POST /oauths/job_candidate_invitations`
(description: `Create JobCandidate without email`. `client_job_id` / `client_entry_id` / `name`을 받아
`interview_url`을 반환한다. 메일 필드를 갖지 않는다).

#### external-api에서의 구현은 철회했다

app1 #2414로 한 번에 구현한 뒤 #2415(채번과 지원자 행 생성)와 #2416(반환 URL 변경)으로 분할했으나,
**external-api의 기존 사양을 바꾸지 않는 방침이 되어 모두 클로즈했다**. 브랜치도 삭제 완료.
SMS 본문에 입장 URL을 복귀시키는 것(`build_sms_body()`)도 external-api 변경이 되므로 철회했다.

아래의 설계 판단은 새 API를 어디에 두더라도 유효하므로 기록으로 남긴다.

#### 2(backfill)가 필요한 이유

`jobs.entry_code`는 #2412에서 **신규 생성 시에만 채번**하며, 기존 모집에는 나중에 부여하지 않는다(D-9).
관리 화면은 `enable_invitation_entry`가 on이고 `entry_code`가 NULL인 모집에 대해
**모집 URL 행과 복사 버튼을 표시하지 않는다**(app1 #2413). 기존 URL로 폴백하면
새 방식 URL과 화면상 구별이 안 되어, 옛 URL을 배포해도 알아챌 수 없기 때문이다.

따라서 **기업을 on으로 하기 전에 그 기업의 기존 모집에 `entry_code`를 backfill해야** 한다.

#### 새 API를 만들 때의 설계 판단(배치 위치와 무관하게 유효)

**초대 코드는 지원자 행을 만드는 시점에 채번한다.** 지원자 행(`job_applicants`)이 없으면 초대 코드를 가질 수 없고,
`/v/:invitationCode`를 반환할 수 없다.

**`users`는 더미 메일(`<client_entry_id>@<ats_integration>.loginless.com`)로 만든다.**
`users.email`은 서비스 전체에서 unique이므로 실제 메일이면 같은 지원자의 다른 기업·다른 모집 지원과 충돌하고,
또한 입장 시에 app1-frontend의 loginless 세션 API가 같은 형식으로 upsert하므로,
형식을 맞추지 않으면 `users` 행이 2개로 분열된다.

**초대 코드의 생성 형식은 `src/libs/invitation-code.server.ts`와 맞춘다**
(15바이트의 암호학적 난수를 base64url로 만들고 `l` `I` `O` `0`을 `s` `x` `y` `z`로 치환).
다른 언어로 구현하는 경우에는 고정 바이트열의 input/expected를 같은 값으로 테스트에 고정한다.

**간이 연동(Phase 2)은 `/v/`를 사용하지 않는다.** 설계 문서 §2.3대로 `/ov/:entryCode`를 배포하는 형태이며,
입장 URL은 ATS를 거치지 않고 인증 메일로 지원자에게 직접 전달한다.

#### 실제 메일 주소로 `users`를 만드는 경로는 Cognito도 마련한다

입장의 열쇠는 초대 URL이며 비밀번호 개념을 갖지 않는다. 다만 `users` 행만 만들고 Cognito에 만들지 않으면,
그 지원자가 나중에 ID/PW로 들어가려고 비밀번호 재설정을 요청해도 `UserNotFoundException`이 되어,
**재설정 메일이 영원히 도착하지 않는다**. `/api/forgot-password`는 추측 방지를 위해 200을 반환하므로 화면에서는 알아챌 수 없다.

대상은 「본인이 입력한 실제 주소」로 `users`를 생성·갱신하는 경로에 한한다.
더미 주소(`@example.com` 등)로 만드는 경로는 **만들지 않는다**. 수신처가 실재하지 않아 바운스되기 때문이다.

만들 때는 다음을 지킨다.

- `MessageAction: 'SUPPRESS'` — 요청하지 않은 임시 비밀번호 메일을 보내지 않는다
- `email_verified: 'true'` — 풀의 `account_recovery_setting`이 `verified_email`이며, 확인 코드의 수신처로 이 속성을 사용한다
- **`AdminCreateUser` 직후에 `AdminSetUserPassword`(`Permanent: true`, 난수·누구에게도 전달하지 않음)를 호출한다.**
  `AdminCreateUser`만으로는 상태가 `FORCE_CHANGE_PASSWORD`에서 멈추고, 임시 비밀번호를 전달하지 않은 이상 거기서 빠져나올 수 없어,
  `AdminResetUserPassword`가 `NotAuthorizedException: User password cannot be reset in the current state.`로 거부된다
- `UsernameExistsException`은 잡고 **아무것도 하지 않는다**. 자신의 비밀번호를 가진 기존 사용자에게 확정 비밀번호를 설정하면 접속이 차단된다
- 실패해도 입장·등록은 성립시킨다. 예외는 밖으로 던지지 않는다. **메일 주소와 예외 자체는 로그에 남기지 않는다**
  (AWS SDK의 예외는 `$response`에 원본 응답을 포함한다)

구현은 app1-frontend `src/libs/aws/cognito-client.ts`와 app1 `services/web/src/libs/aws/cognito-client.ts`.
AWS 쪽 추가 설정은 필요 없다(`CognitoAdminRole`이 Cloud Run 서비스 계정을 신뢰 대상으로 가지며, 필요한 권한도 갖춰져 있다).

#### 보충

- **기업 설정의 on/off로 분기하는 것은 관리 화면뿐**(app1 #2413·머지 완료)
- 기존 지원자 행에는 초대 코드를 나중에 부여하지 않는다(D-9). 채번은 **신규 생성 시에만** 대상이다.
  다만 초대 코드가 미채번인 기존 행을 발견한 경우에는 그 행에 채번한다
  (유효 행이 1행으로 고정되어 있어 다시 만들 수 없기 때문)
- 채번은 충돌 시 5회 재시도한다. **초대 코드 이외의 유일 제약 위반은 다시 채번하지 않고 그대로 던진다**
  (유효 행의 `(user_id, job_id)` 충돌은 각 경로가 「기존 행을 다시 조회」로 복구하고 있어, 혼동하면 그것이 깨진다)
- `temporary_ats_sessions`의 `registration_code` / `email` / `name` / `registration_type`은
  **external-api가 쓰고 있다**(`app/services/job_candidates/main.py:124-138`).
  app1-frontend 쪽에서 쓰기가 없을 뿐, 미사용 컬럼은 아니다
- 지원자 행을 입장보다 앞서 만드는 설계로 하면, `GET /job_candidates/{client_entry_id}`가
  **입장 전에도 200을 반환**하게 된다(`report_submission_state=planned`).
  ATS 쪽이 이 응답으로 입장 여부를 판정하는 경우에는 동작이 바뀌므로, 연동처에 확인이 필요하다

### Phase 2. 입장 — 간이 연동

- [ ] 간이 연동을 메일 인증 있음 / 없음의 2가지 패턴으로 구현한다(기본값은 있음)
- [ ] PR #5158을 다시 만든다

### Phase 3. 초대 코드(메일 송신)

- [x] 메일 송신 기반을 마련한다(`src/libs/message-platform/`. PR #5481 / #5483 / #5491)
- [ ] 초대 코드가 포함된 URL을 메일로 전달하는 동선을 구현한다(공개 지원·재전송)

송신은 **company1-message-platform**(`POST /mail-messages`)으로 맞췄다. AWS SES는 사용하지 않는다.
Phase 1의 「지원 완료 메일 주소로의 안내 메일」이 첫 번째 이용자이며, 기반 자체는 앞당겨 마련해 두었다.

다룰 때 영향을 미치는 성질은 다음과 같다.

| 항목             | 성질                                                                                                                                  |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| 템플릿     | **기반은 갖고 있지 않다.** 제목·본문은 호출 쪽에서 조립한다(`src/libs/message-platform/templates/`)                                           |
| 인증             | Cloud Run IAM. ID 토큰 취득은 **`format=full`이 필수**(없으면 401 `SERVICE_NAME_UNRESOLVED`)                                   |
| 접속처           | `MESSAGE_PLATFORM_BASE_URL`과 `MESSAGE_PLATFORM_AUDIENCE`는 **다른 값**. 내부 LB가 Host를 바꿔 쓰므로 audience는 바뀐 쪽을 가리킨다 |
| 응답             | **200은 접수이지 도달이 아니다.** 추적할 수 있는 키는 `delivery_request_id`뿐                                                      |
| 타임아웃     | 30초. **중단해도 기반 쪽에서는 접수가 성립했을 수 있으므로**, 재전송을 추가하면 이중 송신이 된다                                           |
| QA 환경          | **더미 송신이라 실물은 나가지 않는다**(`mail dummy send (SendGrid skipped)`). 성공 여부는 화면 문구와 `delivery_request_id`로 확인한다               |
| 콜드 스타트 | QA의 기반은 `minScale=0`이라 응답에 10초 이상 걸릴 수 있다(운영은 `minScale=1`)                                                  |

### Phase 4. 공개(공개 모집)

- [x] 엔트리 코드를 신설한다(`jobs.entry_code`. PR #5338, 채번은 app1 #2412)
- [x] 공개 지원의 입구(`/ov/` `/ovsi/`)를 구현한다(PR #5495 / #5496 / #5497).
      Phase 1로 앞당겼다. 결정한 사항은 Phase 1의 「공개 지원에서 결정한 것」에 둔다
- [ ] 기존 모집에 `entry_code`를 backfill한다(남은 것 2). 들어가기 전까지 기존 모집에서는 사용할 수 없다

PR #4109의 UI는 이용하지 않았다. `/ov/` `/ovsi/` 화면은 PR #5342의 목업을 실데이터화하는 형태로 만들었다.

## 5. 참조

- PR company1/app1-frontend#5327(설계 문서·머지 완료)
- PR company1/app1-frontend#5331(현황 조사·머지 완료)
- PR company1/app1-frontend#5332(논의 포인트·머지 완료)
- PR company1/app1-frontend#4109(entry-movie 지원자 화면)
- PR company1/app1-frontend#5158(연동 비대응 ATS용 간이 연동·다시 만들 예정)
- PR company1/app1-frontend#5441 / #5442 / #5443(`/i/` 메일 등록 입장)
- PR company1/app1-frontend#5476 / #5477(지원 완료 메일 주소의 처리와 안내 메일)
- PR company1/app1-frontend#5481 / #5483 / #5491(배포 기반에서의 메일 송신)
- PR company1/app1-frontend#5479 / #5482 / #5487(Cognito 사용자 마련)
- PR company1/app1#2502 / #2503 / #2504 / #2517(관리 화면에서의 수동 지원자 등록과 초대 URL 복사)
- PR company1/app1#2552 / #2563(수동 등록한 지원자의 Cognito)
- PR company1/app2-gcp-infra#922 / #923(Cloud Run 환경 변수)
- PR company1/app1-frontend#5495 / #5496 / #5497(공개 지원 `/ov/` `/ovsi/`)
- [release-strategy skill](../skills/release-strategy/SKILL.md)(base 결정 방법과 backmerge의 방향)
