# Company-Report 세션 만료 후 리다이렉트 문제 - 조사 리포트

## 문제 개요

### 보고된 현상
- **정상 케이스(시크릿 브라우저)**: company-report URL 직접 접근 → 로그인 화면 → 로그인 후 원래 company-report로 이동 ✅
- **이상 케이스(일반 브라우저, 30분~1시간 후)**:
  1. 처음에는 리포트가 보인다
  2. 새로고침하거나 다른 리포트 URL을 클릭 → 로그인 화면으로 이동
  3. 로그인 후 company-report로 이동하지 않는다 ❌

---

## 근본 원인 특정

### 원인 1: authGuard가 callbackUrl을 넘기지 않는다(가장 중요)

**파일**: `/src/middleware/auth-guard.ts` (71-76번째 줄)

세션 만료(`RefreshIdTokenError`) 시 `/sign-in`으로 리다이렉트할 때 **현재 경로를 callbackUrl로 넘기지 않는다**.

```typescript
// 토큰이 리프레시 에러인 경우
if (token?.error === 'RefreshIdTokenError') {
  if (isPublicPage) {
    return NextResponse.next();
  }
  // ❌ 여기서 /sign-in으로 리다이렉트하지만 callbackUrl을 추가하지 않는다
  return redirectWithQueryParams('/sign-in', req);
}
```

**파일**: `/src/utils/url-helper.ts` (16-25번째 줄)

`redirectWithQueryParams` 함수는 **원래 쿼리 파라미터를 복사할 뿐**이며 **현재 경로(pathname)를 callbackUrl로 추가하지 않는다**:

```typescript
export function redirectWithQueryParams(targetPath: string, request: NextRequest): NextResponse {
  const redirectUrl = new URL(targetPath, request.url);

  // 원래 요청의 쿼리 파라미터를 새 URL에 복사
  request.nextUrl.searchParams.forEach((value, key) => {
    redirectUrl.searchParams.set(key, value);
  });
  // ❌ callbackUrl=현재 경로를 추가하지 않는다

  return NextResponse.redirect(redirectUrl);
}
```

**문제**: company-report URL에는 보통 쿼리 파라미터가 없으므로 `/sign-in`으로 리다이렉트할 때 callbackUrl이 완전히 사라진다.

### 원인 2: JWT Callback에서 Cookie를 일찍 삭제(부차적 문제)

**파일**: `/src/app/api/auth/[...nextauth]/route.ts` (363-368번째 줄)

JWT callback에서 callbackUrl Cookie가 **signIn 트리거 시 삭제되는데**, Redirect callback은 그 뒤에 실행되므로 Cookie를 찾지 못할 가능성이 있다.

```typescript
// JWT Callback(304-369번째 줄) - Redirect Callback보다 먼저 실행된다
async jwt({ token, user, trigger, account }) {
  if (trigger === 'signIn') {
    const store = cookies();
    // ...
    // callbackUrl Cookie 삭제(일회용)
    // redirect callback에서 사용한 뒤, 재로그인 시 옛 URL로 보내지지 않도록 한다
    const callbackUrlCookie = store.get('callbackUrl');
    if (callbackUrlCookie?.value) {
      store.delete('callbackUrl');  // ← 여기서 삭제
    }
  }
  return token;
}

// Redirect Callback(272-303번째 줄) - JWT Callback 뒤에 실행된다
redirect({ url, baseUrl }) {
  const store = cookies();
  const callbackUrlCookie = store.get('callbackUrl');

  // JWT callback에서 이미 삭제된 경우 undefined가 될 가능성
  if (callbackUrlCookie?.value) {
    // ...
  }
  // 폴백 → 기본 URL로 리다이렉트
  return baseUrl;
}
```

**주**: NextAuth의 콜백 실행 순서는 `jwt` → `session` → `redirect`이므로 JWT callback에서의 삭제가 Redirect callback에 영향을 줄 수 있다.

### 원인 3: Cookie 유효 기간과 토큰 유효 기간의 불일치(부차적 문제)

| 항목 | 유효 기간 | 비고 |
|------|----------|------|
| callbackUrl Cookie | **30분** | `/src/middleware/save-query.ts` 17번째 줄 |
| idToken (JWT) | **1시간** | `/src/app/api/auth/[...nextauth]/route.ts` 371-388번째 줄 |
| NextAuth Session | 30일(기본값) | 명시적 설정 없음 |

**문제 시나리오**:
1. 사용자가 로그인(callbackUrl Cookie 생성, 30분 유효)
2. 45분 후 사용자가 company-report에 접근
3. callbackUrl Cookie는 이미 만료(30분 < 45분)
4. idToken은 아직 유효(1시간 > 45분)
5. 1시간 후 idToken 만료 → 재인증 필요
6. **callbackUrl Cookie가 없다** → 원래 URL로 돌아갈 수 없다

---

## 문제 발생 흐름 상세

### 시나리오: 일반 브라우저에서 1시간 후 company-report에 접근

```
1. 최초 로그인 시
   ├─ callbackUrl Cookie 생성(30분 유효)
   ├─ idToken 취득(1시간 유효)
   └─ JWT callback: callbackUrl Cookie 삭제
      ※ Redirect callback이 먼저 사용한 경우에만 성공

2. 30분 후
   └─ callbackUrl Cookie 만료(남아 있었다고 해도)

3. 45분 후: company-report에 접근
   ├─ idToken은 아직 유효 → 접근 성공
   └─ callbackUrl Cookie는 이미 만료

4. 1시간 후: company-report 새로고침
   ├─ idToken 만료
   ├─ JWT callback: refreshAccessToken() 실행 → 실패
   │   └─ token.error = 'RefreshIdTokenError'
   ├─ authGuard: RefreshIdTokenError 감지
   │   └─ redirectWithQueryParams('/sign-in', req) 실행
   │       ├─ 원래 쿼리 파라미터 복사(company-report에는 없음)
   │       └─ ❌ callbackUrl=현재 경로를 추가하지 않음
   └─ /sign-in으로 리다이렉트(callbackUrl 파라미터 없음)

5. /sign-in 페이지
   ├─ searchParams.get('callbackUrl') → null ← 원인 1의 결과
   ├─ callbackUrl Cookie → 없음 ← 원인 2+3의 결과
   └─ process.env.NEXT_PUBLIC_ENTRY_URL로 폴백

6. 로그인 성공
   ├─ Redirect callback: 쿼리 파라미터의 callbackUrl → null
   ├─ Redirect callback: callbackUrl Cookie → 없음
   └─ baseUrl(기본값)로 리다이렉트 ❌ 원래 company-report로 돌아갈 수 없음
```

### 문제의 핵심

**authGuard의 `redirectWithQueryParams` 함수가 세션 만료 시 리다이렉트에서 현재 경로를 callbackUrl로 추가하지 않아, 로그인 후 원래 페이지로 돌아갈 수 없다.**

---

## 관련 파일 목록

| 파일 | 역할 | 중요 줄 |
|----------|------|--------|
| `/src/app/api/auth/[...nextauth]/route.ts` | NextAuth 설정 | 272-303, 308-369, 466-474 |
| `/src/middleware.ts` | 미들웨어 체인 | 12-26, 54-67 |
| `/src/middleware/auth-guard.ts` | 인증 가드 | 65-76 |
| `/src/middleware/save-query.ts` | callbackUrl Cookie 저장 | 14-20, 32-68 |
| `/src/middleware/url-helper.ts` | 리다이렉트 헬퍼 | 16-25 |
| `/src/components/contents/sign-in/sign-in.tsx` | 로그인 UI | 53, 86 |

---

## 수정 방침(안)

### 방침 A: authGuard에서 callbackUrl을 명시적으로 추가(최우선·필수)

**수정 대상**: `/src/middleware/auth-guard.ts`

세션 만료 시 리다이렉트에서 현재 경로를 callbackUrl로 추가한다:

```typescript
// 수정 전
if (token?.error === 'RefreshIdTokenError') {
  if (isPublicPage) {
    return NextResponse.next();
  }
  return redirectWithQueryParams('/sign-in', req);
}

// 수정 후
if (token?.error === 'RefreshIdTokenError') {
  if (isPublicPage) {
    return NextResponse.next();
  }
  // 현재 경로를 callbackUrl로 추가
  const currentPath = req.nextUrl.pathname + req.nextUrl.search;
  const redirectUrl = new URL('/sign-in', req.url);
  redirectUrl.searchParams.set('callbackUrl', currentPath);
  // 원래 쿼리 파라미터도 복사
  req.nextUrl.searchParams.forEach((value, key) => {
    if (key !== 'callbackUrl') {
      redirectUrl.searchParams.set(key, value);
    }
  });
  return NextResponse.redirect(redirectUrl);
}
```

**마찬가지로 토큰이 없는 경우(65-68번째 줄)도 수정 필요**:

```typescript
// 수정 전
if (!token && !isPublicPage) {
  return redirectWithQueryParams('/sign-in', req);
}

// 수정 후
if (!token && !isPublicPage) {
  const currentPath = req.nextUrl.pathname + req.nextUrl.search;
  const redirectUrl = new URL('/sign-in', req.url);
  redirectUrl.searchParams.set('callbackUrl', currentPath);
  req.nextUrl.searchParams.forEach((value, key) => {
    if (key !== 'callbackUrl') {
      redirectUrl.searchParams.set(key, value);
    }
  });
  return NextResponse.redirect(redirectUrl);
}
```

### 방침 B: Cookie 삭제 시점 수정(검토)

**수정 대상**: `/src/app/api/auth/[...nextauth]/route.ts`

JWT callback에서의 삭제를 폐지하고, Redirect callback 안에서 사용한 뒤 삭제한다:

```typescript
// Redirect Callback(272-303번째 줄)
redirect({ url, baseUrl }) {
  const store = cookies();
  const callbackUrlCookie = store.get('callbackUrl');

  if (callbackUrlCookie?.value) {
    const savedCallbackUrl = callbackUrlCookie.value;
    // 보안 체크 후, 사용한 뒤 삭제
    if (savedCallbackUrl.startsWith('/') && !savedCallbackUrl.startsWith('//')) {
      store.delete('callbackUrl');  // ← 여기서 삭제(사용 후)
      return new URL(savedCallbackUrl, baseUrl).toString();
    }
  }
  // ...
}

// JWT Callback(363-368번째 줄)의 Cookie 삭제를 제거
// if (callbackUrlCookie?.value) {
//   store.delete('callbackUrl');  // ← 이 처리를 삭제
// }
```

### 방침 C: Cookie 유효 기간 연장(옵션)

**수정 대상**: `/src/middleware/save-query.ts`

callbackUrl Cookie의 유효 기간을 idToken과 같은 1시간으로 연장한다:

```typescript
// 수정 전(17번째 줄)
{ name: 'callbackUrl', maxAge: 60 * 30, validate: isValidCallbackUrl }

// 수정 후
{ name: 'callbackUrl', maxAge: 60 * 60, validate: isValidCallbackUrl }  // 30분 → 1시간
```

---

## 권장 수정 순서

### Phase 1: 필수 수정
1. **방침 A**(authGuard에서 callbackUrl 추가)를 구현
   - **가장 직접적이고 확실한 해결책**
   - 세션 만료 시 callbackUrl이 확실히 쿼리 파라미터로 전달된다
   - 수정 파일: `/src/middleware/auth-guard.ts`

### Phase 2: 견고성 향상(옵션)
2. **방침 B**(Cookie 삭제 시점 수정)를 검토
   - Redirect callback에서 사용한 뒤 삭제하도록 변경
   - 수정 파일: `/src/app/api/auth/[...nextauth]/route.ts`

3. **방침 C**(Cookie 유효 기간 연장)를 검토
   - 근본적인 타이밍 문제를 완화
   - 수정 파일: `/src/middleware/save-query.ts`

---

## 검증 방법

수정 후 검증 절차:

1. company-report 페이지에 로그인
2. 1시간 이상 대기(또는 개발 환경에서 토큰 유효 기간을 단축)
3. company-report 새로고침
4. 로그인 화면으로 이동하는지 확인
5. 로그인 후 원래 company-report 페이지로 이동하는지 확인

---

## 조사 완료

위 조사로 문제의 근본 원인을 특정했다. 주요 원인은 다음 3가지다:

1. **callbackUrl Cookie의 삭제 시점** - JWT callback에서 일찍 삭제된다
2. **Cookie 유효 기간 불일치** - 30분짜리 Cookie vs 1시간짜리 토큰
3. **authGuard의 리다이렉트 처리** - 현재 경로를 callbackUrl로 넘기지 않는다

이를 조합해 수정하면 문제를 해결할 수 있다.
