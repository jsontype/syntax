# 회원 가입 처리 트랜잭션 불일치의 영구 수정

- **작성일**: 2026-04-15
- **관련 조사**: `docs/work/bug/2026/20260409-signup-transaction-timeout.md`
- **관련 절차서**: `docs/operations/cognito-signup-inconsistency-cleanup.md`
- **대상 파일**: `src/app/api/auth/signup/route.ts`

---

## 배경

`/api/auth/signup`의 Prisma 인터랙티브 트랜잭션 안에서 Cognito API를 호출하고 있어, Cognito 응답이 지연되면 TX 타임아웃(5초)이 발생해 DB와 Cognito 간에 불일치가 생긴다.

조사 기간(2026-03-10~04-02) 동안 19건 중 11건(58%)이 시스템 원인. 7명의 사용자에게서 DB/Cognito 불일치가 확정되어 운영 대응이 필요해졌다.

---

## 현재 코드의 문제

`src/app/api/auth/signup/route.ts` L92-108:

```typescript
const result = await prisma.$transaction(async (tx) => {
  const newUser = await tx.user.create({ ... });  // DB INSERT(미커밋)
  await client.send(command);                      // Cognito API ← 문제 지점
  return newUser;
});
```

### 불일치가 발생하는 시나리오

| # | DB INSERT | Cognito API | TX 결과 | DB | Cognito | 재가입 |
|---|---|---|---|---|---|---|
| 1 | 성공 | 성공 | 커밋 | 있음 | 있음 | - (정상) |
| 2 | 성공 | 성공했으나 TX timeout | 롤백 | **없음** | **있음** | **불가** |
| 3 | 성공 | 실패(timeout→TX timeout) | 롤백 | **없음** | **있음** | **불가** |
| 4 | 성공 | 실패(Cognito 오류) | 롤백 | 없음 | 없음 | 가능 |
| 5 | 실패 | 미도달 | 롤백 | 없음 | 없음 | 가능 |

**#2, #3이 문제**: Cognito 처리는 완료됐지만 TX 롤백으로 DB만 사라진다.

### 재시도 시 영구 루프

1. `findUnique` → DB에 없음 → 신규로 취급
2. TX 안에서 `AdminCreateUser` → `UsernameExistsException`
3. TX 실패 → catch에서 성공 응답 → 사용자에게는 성공으로 보이지만 실제로는 미등록
4. 몇 번을 해도 동일 → **영구히 가입 불가**

---

## 결정한 수정 방침: Cognito-first + 불일치 복구

### 설계 원칙

1. **외부 API는 트랜잭션 안에 넣지 않는다**
2. **불일치가 생겨도 감지·자동 복구할 수 있다**
3. **사용자 입장에서 「몇 번을 해도 가입할 수 없는」 상태를 절대 만들지 않는다**

### 수정 후 처리 플로

```
1. DB에서 기존 사용자 확인(변경 없음)
   → 기존 사용자: 기존 메일 전송(변경 없음)

2. Cognito에 사용자 생성(TX 밖)
   → 성공: Step 3으로
   → UsernameExistsException: Step 4로(불일치 복구)
   → 그 외 오류: 로그 출력, 성공 응답(불일치 없음)

3. DB에 사용자 생성(TX 불필요, 단순 INSERT)
   → 성공: 정상 완료
   → 실패: Cognito 사용자가 남는 불일치
     → 다만 다음 재시도 때 Step 4에서 자동 복구된다
     → 보상 처리(Cognito 삭제)는 불필요

4. 불일치 복구(UsernameExistsException 시)
   DB에 해당 메일의 사용자가 존재하는지 확인
   → 있음: 정상적인 기존 사용자 → 기존 사용자 플로
   → 없음: 불일치 상태 → DB에 사용자를 생성해 복구
```

### 보상 처리(Cognito 삭제)가 불필요한 이유

- Cognito가 먼저이므로 「DB 있음 / Cognito 없음」 불일치는 구조적으로 발생하지 않는다
- 「DB 없음 / Cognito 있음」 불일치는 다음 재시도 때 UsernameExistsException → 복구로 자동 복구
- 보상 처리 자체가 실패할 위험을 고려하지 않아도 된다

### 의사 코드

```typescript
export async function POST(request: Request) {
  const startTime = Date.now();
  const { username } = await request.json();
  const client = await createCognitoClient();

  try {
    // Step 1: 기존 사용자 확인(변경 없음)
    const existingUser = await prisma.user.findUnique({ where: { email: username } });
    if (existingUser) {
      await sendExistingUserEmail({ email: username });
      await enforceMinResponseTime(startTime, 200);
      return successResponse();
    }

    // Step 2: Cognito에 사용자 생성(TX 밖)
    const tempPassword = generateTempPassword();
    const command = new AdminCreateUserCommand({ ... });

    try {
      await client.send(command);
    } catch (cognitoError) {
      if (isUsernameExistsException(cognitoError)) {
        // Step 4: 불일치 복구
        console.log('[SIGNUP][RECOVERY] UsernameExistsException detected, checking DB...');
        const dbUser = await prisma.user.findUnique({ where: { email: username } });
        if (!dbUser) {
          console.log('[SIGNUP][RECOVERY] DB/Cognito inconsistency detected, creating DB record...');
          await prisma.user.create({ data: { email: username, nameKanji: '', nameKana: '', university: '' } });
          console.log('[SIGNUP][RECOVERY] Recovery successful');
        } else {
          console.log('[SIGNUP][RECOVERY] User exists in both DB and Cognito, treating as existing user');
          await sendExistingUserEmail({ email: username });
        }
        await enforceMinResponseTime(startTime, 200);
        return successResponse();
      }
      throw cognitoError;
    }

    // Step 3: DB에 사용자 생성(TX 밖, 단순 INSERT)
    await prisma.user.create({
      data: { email: username, nameKanji: '', nameKana: '', university: '' },
    });

    await enforceMinResponseTime(startTime, 200);
    return successResponse();
  } catch (error) {
    console.error(`[SIGNUP] Error during user registration for ${username}:`, error);
    await enforceMinResponseTime(startTime, 200);
    return successResponse();
  }
}
```

---

## 고려 사항

### 1. 보안
- 타이밍 공격 대책(`enforceMinResponseTime`)은 모든 경로에서 유지
- 오류 시에도 성공 응답을 반환하는 설계는 유지
- 복구 경로에서도 동일

### 2. B안 복구 시 Cognito 사용자 상태
- `FORCE_CHANGE_PASSWORD` 상태 그대로
- 최초 초대 메일(임시 비밀번호 포함)은 이미 발송 완료
- 임시 비밀번호가 만료된 경우: 사용자가 다시 회원 가입 → 복구 → 기존 사용자 취급 → 재발송 필요
  - 이 대응은 별도 검토(스코프 외)

### 3. 동시 요청
- 같은 메일로 동시에 요청이 온 경우
- DB의 email unique 제약으로 한쪽이 실패 → catch에서 성공 응답
- Cognito는 첫 번째가 생성을 마쳤으므로 두 번째는 UsernameExistsException → 복구

### 4. 로그 설계
- `[SIGNUP]` 프리픽스를 유지
- 복구 경로: `[SIGNUP][RECOVERY]`로 식별

### 5. TX 불필요 판단
- `user.create`는 단일 테이블에 대한 INSERT뿐
- 다른 테이블과의 원자성은 불필요
- `prisma.user.create()`로 충분

---

## 테스트 계획

### 유닛 테스트
- [ ] 정상 케이스: 신규 사용자 → Cognito 성공 → DB 성공
- [ ] 정상 케이스: 기존 사용자 → SES 메일 전송
- [ ] 복구: UsernameExistsException → DB에 사용자 없음 → DB 생성 성공
- [ ] 복구: UsernameExistsException → DB에 사용자 있음 → 기존 사용자 취급
- [ ] 오류: Cognito 기타 오류 → 로그 출력, 성공 응답
- [ ] 오류: DB 생성 실패 → 로그 출력, 성공 응답
- [ ] 보안: 모든 경로에 타이밍 공격 대책이 적용된다

### 수동 테스트
- [ ] 신규 회원 가입이 정상 동작한다
- [ ] 기존 사용자가 재가입하면 기존 사용자용 메일이 전송된다
- [ ] 불일치 상태(DB 없음 / Cognito 있음)의 사용자가 재시도하면 자동 복구된다

---

## 구현 TODO

- [x] 방침 결정·설계 문서 작성
- [ ] `src/app/api/auth/signup/route.ts` 수정
- [ ] 테스트 작성
- [ ] `npm run format` / `npm run type-check` / `npm run lint` / `npm run test`
- [ ] 절차서 갱신(B안 복구로 운영 대응이 자동화된다는 취지)
