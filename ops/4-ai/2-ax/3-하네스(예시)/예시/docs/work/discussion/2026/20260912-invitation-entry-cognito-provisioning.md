# 초대 코드 입장 지원자에게 Cognito 계정을 준비할 것인가 논의 포인트

작성일: 2026-09-12
최종 갱신: 2026-09-12
상태: D-5만 미결

## 이 파일의 역할

- 상류: 없음(운영 중 겪은 현상이 시작점)
- 하류: `plan/2026/20260912-invitation-entry-cognito-provisioning.md`(미작성)
- 관련: `docs/design/applicant-entry-authentication.md`, `docs/work/discussion/2026/20260910-entry-movie-applicant-relay.md`의 D-5-1

## 목록

| #   | 논점 | 결정 | 상태 |
| --- | ---- | ---- | ---- |
| D-1 | 초대 코드 입장 지원자에게 Cognito 계정을 만들 것인가 | **만든다. 다만 메일 주소가 확정되었을 때만** | 결정 |
| D-2 | 만드는 계기를 어디에 둘 것인가 | 등록이 성공한 직후. DB 트랜잭션 바깥 | 결정 |
| D-3 | 생성 시에 Cognito의 임시 비밀번호 메일을 보낼 것인가 | 보내지 않는다(`MessageAction: 'SUPPRESS'`) | 결정 |
| D-4 | 이미 Cognito에 있는 경우의 처리 | `UsernameExistsException`을 잡아 아무것도 하지 않는다 | 결정 |
| D-5 | Cognito가 없는 지원자에게 `/sign-in` 동선을 보여 줄 것인가 | | 미결 |

## 논점별 상세

### D-1. 초대 코드 입장 지원자에게 Cognito 계정을 만들 것인가

**계기**

초대 URL로 입장한 지원자가 다른 모집에 ID/PW로 들어가려고 비밀번호 재설정을 요청했지만 메일이 도착하지 않았다.
dev 로그에 `UserNotFoundException: User does not exist.`(`app/api/forgot-password/route.js`)가 2건 남아 있다.

`/api/forgot-password`는 `AdminResetUserPasswordCommand`로 Cognito에 던진다. 초대 코드 입장(`login` provider)은
`users` 행을 만들 뿐 Cognito에는 사용자를 만들지 않으므로, Cognito 쪽에 존재하지 않아 실패한다.
이때 route는 **추측 방지를 위해 200을 반환하므로**, 화면상으로는 성공과 구별되지 않는다.

**선택지**

| 안 | 내용 | 단점 |
| --- | --- | --- |
| A | 현상 유지. 초대 코드 입장은 `users`만 | ID/PW로는 영원히 들어갈 수 없다. 「메일이 오지 않는다」가 남는다 |
| B | 메일 주소가 확정된 시점에 Cognito도 만든다 | 2계통을 유지하게 된다(폐지 방향과 충돌한다) |
| C | `/sign-in` 동선을 보여 주지 않는다 | 들어갈 수 없는 것은 달라지지 않는다. 헤매지 않게 할 뿐 |
| D | ID/PW 로그인 자체를 완전히 폐지한다 | 기존 이용 기업에 대한 영향이 크다 |

**결정**

B. 2026-09-12, 책임자.

**이유**

「어떤 형태로 모집에 들어오는지는 기업에 따라 다르다. ATS를 연동한 기업도 있고 하지 않은 기업도 있으며,
이미 user가 등록되어 있는 케이스도 있다」(책임자). 초대 코드 입장만으로 닫힌다는 전제가 현실에 맞지 않는다.

`docs/design/applicant-entry-authentication.md`는 ID/PW 로그인을 「대상 밖·현상 그대로 남긴다」고 두고 있지만,
그것은 **적극적으로 없애겠다는 결정이 아니다**. 입장 경로가 기업마다 혼재하는 이상, 나중에 ID/PW에 합류할 수 있는 길을 남긴다.

더미 메일(`{client_entry_id}@example.com`) 단계에서는 만들지 않는다. Cognito는 사용자 생성 시에 본인에게 메일을 보내므로,
RFC 2606의 예약 도메인 앞으로 보낸 것이 모두 반송된다. **만들 수 있는 것은 B-2에서 본인의 메일 주소가 확정된 뒤뿐이다**.

### D-2. 만드는 계기를 어디에 둘 것인가

**결정**: a. 2026-09-12, 책임자.

후보는 다음 두 가지였다.

| 안 | 내용 | 단점 |
| --- | --- | --- |
| a | B-2의 등록 성공 직후(`authorize()` 안, DB 트랜잭션 바깥) | 입장할 때마다 Cognito를 호출할지의 판정이 필요 |
| b | 비동기 백필(배치) | 반영이 늦어진다. 실패의 가시화가 필요 |

`/api/auth/signup`은 「Cognito-first: 외부 API를 트랜잭션 바깥에서 먼저 호출한다」는 방침을 취하고 있다.
`registerInvitationEntryEmail`은 `prisma.$transaction` 안이므로, **Cognito 호출은 그 바깥**에 둘 필요가 있다.

**Cognito 실패로 입장을 실패시켜서는 안 된다.** 지원자는 초대 코드로 이미 본인 확인이 끝났고,
Cognito는 어디까지나 후속 ID/PW를 위한 부수 처리다. 실패는 로그에 남기고 입장은 성립시킨다.

b(배치)를 채택하지 않는 것은 반영이 늦어지는 데다, 실패를 가시화하는 구조를 따로 만들어야 하기 때문이다.
a라면 생성 계기가 「메일 주소가 확정된 순간」과 일치해, 대상 판정이 필요 없다.

### D-3. 생성 시에 Cognito의 임시 비밀번호 메일을 보낼 것인가

**결정**: b. 2026-09-12, 책임자.

| 안 | 내용 | 단점 |
| --- | --- | --- |
| a | `/api/auth/signup`과 동일(`MessageAction` 지정 없음 → 임시 비밀번호 메일이 발송된다) | 초대 URL로 입장한 직후에 요청하지 않은 「임시 비밀번호」 메일이 도착한다 |
| b | `MessageAction: 'SUPPRESS'`로 보내지 않는다. 나중에 forgot-password로 설정하게 한다 | 풀에 self-service account recovery가 필요 |

**이유**

초대 코드 입장은 「URL 자체가 열쇠. 비밀번호라는 개념이 없다」는 설계이며, a는 그 전제와 맞물리지 않는다.

당초 b는 「`AdminResetUserPassword`가 `FORCE_CHANGE_PASSWORD` 상태의 사용자에게 통하는지 미검증」이었지만,
[API 레퍼런스](https://docs.aws.amazon.com/cognito-user-identity-pools/latest/APIReference/API_AdminResetUserPassword.html)
에서 확인한 결과, **대상 사용자의 상태에 따른 제한은 적혀 있지 않다**.

또한 같은 레퍼런스에 「if email verification is selected and a verified email exists for the user,
calling this API will also result in sending a message」라고 되어 있으므로, **`email_verified: true`를 붙여서 만들면,
작성 시의 메일을 억제해도 나중의 forgot-password에서는 코드가 도착한다**.

**전제**: 같은 레퍼런스는 "your user pool must have self-service account recovery configured"라고 적고 있다.
운영의 `/api/forgot-password`가 동작하고 있는 이상 설정되어 있을 것이지만, **dev 풀은 미확인**.

### D-4. 이미 Cognito에 있는 경우의 처리

**결정**: `UsernameExistsException`을 잡아 아무것도 하지 않는다. 2026-09-12, 책임자.

입력한 메일 주소의 소유자가 이미 Cognito에 있는 경우가 있다(과거에 signup한 지원자).
`AdminCreateUserCommand`는 `UsernameExistsException`을 던진다.

`/api/auth/signup`에는 이미 이 예외를 받아 DB/Cognito의 부정합을 복구하는 분기가 있다
(`[SIGNUP][RECOVERY]`). 같은 사고방식으로 「이미 있으면 아무것도 하지 않는」 것으로 충분한지,
`users` 쪽과의 대조까지 필요한지를 정한다.

**`users`에는 Cognito를 가리키는 열이 없다.** 대조는 `email` 문자열뿐이며, 이것이 부정합의 온상이 되고 있다.

`/api/auth/signup`의 `[SIGNUP][RECOVERY]`는 「Cognito에는 있지만 DB에는 없는」 것을 복구하는 분기지만,
이번 경로에서는 `users` 행이 먼저 있으므로(초대 코드 입장에서 해석 완료), 그 방향의 부정합은 일어나지 않는다.
이미 있으면 아무것도 하지 않는 것으로 충분하다.

### D-5. Cognito가 없는 지원자에게 `/sign-in` 동선을 보여 줄 것인가

**미결.**

D-1에서 B를 채택해도 **더미 메일 그대로인 지원자에게는 Cognito가 없다**. 그 사람이 `/sign-in`에 오면
이번과 같은 「메일이 오지 않는다」가 된다. 안 C를 병용할지 여부.
