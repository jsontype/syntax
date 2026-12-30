# 회원가입 처리의 Prisma 트랜잭션 타임아웃

- **발견일**: 2026-04-09
- **대상 서비스**: web-entry-interview-production (Cloud Run)
- **조사 기간의 로그**: 2026-03-10 ~ 2026-04-02
- **영향**: 사용자가 신규 등록을 완료할 수 없다

---

## 개요

회원가입 API(`/api/auth/signup`)에서 `PrismaClientKnownRequestError: Transaction not found` 에러가 발생해 신규 사용자 등록이 실패하는 사례가 확인됐다.

Prisma의 인터랙티브 트랜잭션 안에서 외부 API(Cognito)를 호출하고 있어, Cognito 응답 지연으로 트랜잭션이 타임아웃되고 DB와 Cognito 사이에 불일치가 발생한다.

---

## 에러 분류와 건수

조사 기간 중 회원가입 에러 총 19건의 내역:

| 에러 종류 | 건수 | 원인 |
|---|---|---|
| `Transaction not found` | 7건 | 시스템 원인 |
| `UsernameExistsException` (트랜잭션 에러 후 재시도) | 4건 | 시스템 원인(2차 피해) |
| `Invalid email address format.` | 5건 | 사용자 입력 원인 |
| `UsernameExistsException` (순수한 중복 등록) | 3건 | 사용자 원인 |

**시스템 원인 11건 (58%) : 사용자 원인 8건 (42%)**

---

## 발생 메커니즘

### 해당 코드

`src/app/api/auth/signup/route.ts` (92-108번째 줄)

```typescript
const result = await prisma.$transaction(async (tx) => {
  const newUser = await tx.user.create({ ... });  // 1. DB에 사용자 생성
  await client.send(command);                      // 2. Cognito API 호출 ← 문제 지점
  return newUser;
});
```

### 장애 시퀀스

```
1. 트랜잭션 시작
2. DB에 user 레코드를 INSERT(미커밋)
3. Cognito AdminCreateUser API 호출
4. Cognito 응답 지연(네트워크 지연, API 스로틀링 등)
5. Prisma 인터랙티브 트랜잭션 타임아웃(기본 5초)
6. DB 쪽: 트랜잭션 롤백 → user 레코드는 사라진다
7. Cognito 쪽: 사용자 생성이 완료돼 있다
   → DB와 Cognito 사이에 불일치 발생
```

### 재시도 시 장애 시퀀스

```
1. 사용자가 다시 회원가입을 시도
2. DB에 user 레코드가 없으므로 「신규 사용자」로 판정된다
3. Cognito AdminCreateUser를 다시 실행
4. Cognito에는 사용자가 이미 존재한다
   → UsernameExistsException이 발생해 다시 등록 실패
5. 사용자는 몇 번을 재시도해도 등록할 수 없는 상태에 빠진다
```

---

## 영향을 받은 사용자의 상황

Transaction not found 에러가 발생한 사용자 7명에 대해 Cognito를 확인한 결과, **전원 Cognito에 사용자가 존재**했고 이메일 확인 완료 상태도 전원 「예」였다.

DB에는 사용자 레코드가 존재하지 않으므로(롤백 완료) **DB와 Cognito의 불일치가 확정**됐다.

| 사용자 | 1회째 에러 | 2회째 이후 | 복구 대응 |
|---|---|---|---|
| User A | 03-10 03:46 | - | Cognito 비밀번호 강제 변경으로 복구 |
| User B | 03-11 08:13 | - | 확인 완료(직접 등록 완료) |
| User C | 03-12 03:03 | UsernameExistsException ×3 (03:05, 03:07, 03:08) | Cognito 비밀번호 강제 변경으로 복구 |
| User D | 03-14 00:02 | UsernameExistsException (00:06) | 확인 완료(직접 등록 완료) |
| User E | 03-14 23:34 | UsernameExistsException (03-16 11:36) | 확인 완료(직접 등록 완료) |
| User F | 03-16 04:42 | UsernameExistsException (04:44) | 확인 완료(직접 등록 완료) |
| User G | 03-16 05:41 | - | 확인 완료(직접 등록 완료) |

※ 「Cognito 비밀번호 강제 변경으로 복구」= Cognito에서 비밀번호를 재설정해 로그인할 수 있게 한 대응
※ 「확인 완료」= 사용자가 다른 방법으로 등록을 완료했거나 운영으로 대응 완료

---

## 사용자 입력 원인의 에러(참고)

| 패턴 | 건수 | 예 |
|---|---|---|
| `mailto:` 접두어 포함 | 2건 | `mailto:xxx@example.ac.jp` |
| 끝에 잘못된 문자 | 1건 | `user2@example.com]` |
| 불완전한 도메인 | 1건 | `xxx@example-u.` (TLD 없음) |
| 연속된 점(RFC 위반) | 1건 | `a..b@example.ne.jp` |

이들은 Cognito의 `InvalidParameterException`으로 올바르게 걸러지고 있으며 시스템상의 문제는 없다.

---

## 근본 원인

**Prisma의 인터랙티브 트랜잭션 안에서 외부 API(Cognito)를 호출하고 있다.**

- Prisma의 인터랙티브 트랜잭션에는 기본 타임아웃(5초)이 있다
- 트랜잭션 안에 외부 API 호출을 넣으면 네트워크 지연이 그대로 트랜잭션의 생존 시간을 압박한다
- 외부 API는 DB 트랜잭션에 참여하지 않으므로 롤백되지 않는다
- 결과적으로 DB와 Cognito 사이에 불일치가 발생한다

---

## 수정 방침(안)

### A안: Cognito 호출을 트랜잭션 밖으로 이동 + 보상 처리

```
1. Cognito에 사용자 생성(트랜잭션 밖)
2. 성공하면 DB에 사용자 생성(트랜잭션 안, DB 조작만)
3. DB 생성이 실패하면 Cognito 사용자를 삭제(보상 트랜잭션)
```

장점: 트랜잭션 안에는 DB 조작만 남아 타임아웃 리스크가 급감
단점: 보상 처리(Cognito 삭제) 구현이 필요

### B안: 재시도 시 Cognito 불일치 복구

```
1. 신규 사용자 처리에서 UsernameExistsException이 발생한 경우
2. DB에 사용자가 존재하지 않으면 「불일치 상태」로 판정
3. DB에 사용자를 생성해 복구
```

장점: 기존의 불일치 상태도 자동 복구할 수 있다
단점: 근본 원인(트랜잭션 안의 외부 API 호출)은 남는다

---

## 결정 방침: Cognito-first + 불일치 복구(2026-04-15 결정)

A안(Cognito를 TX 밖으로 이동) + B안(불일치 복구)을 병용한다. 다만 A안의 보상 처리(Cognito 삭제)는 불필요한 것으로 한다.

### 처리 순서

```
1. Cognito에 사용자 생성(TX 밖)
   → 성공: DB에 사용자 생성(TX 불필요, 단순 INSERT)
   → UsernameExistsException: 불일치 복구(후술)
   → 그 밖의 에러: 처리 종료(DB는 건드리지 않음. 불일치 없음)

2. 불일치 복구(UsernameExistsException 시)
   DB에 해당 이메일의 사용자가 존재하는지 확인
   → 있음: 정상적인 기존 사용자 → 기존 사용자 흐름
   → 없음: DB/Cognito 불일치 → DB에 사용자를 생성해 복구
```

### 보상 처리(Cognito 삭제)가 불필요한 이유

- Cognito가 먼저이므로 「DB 있음 / Cognito 없음」 불일치는 구조상 발생하지 않는다
- 「DB 없음 / Cognito 있음」 불일치는 다음 재시도 때 UsernameExistsException → 복구로 자동 수정
- 보상 처리 자체가 실패할 리스크를 없앨 수 있다

### 설계 원칙

1. **외부 API는 트랜잭션 안에 넣지 않는다** — TX 타임아웃의 근본 원인 해소
2. **불일치가 생겨도 감지·자동 복구할 수 있다** — 운영 대응을 불필요하게 한다
3. **사용자 입장에서 「몇 번을 해도 등록할 수 없는」 상태는 절대 만들지 않는다**

### 구현 계획

자세한 내용은 `docs/work/plan/2026/20260415-signup-transaction-fix.md`를 참조.
