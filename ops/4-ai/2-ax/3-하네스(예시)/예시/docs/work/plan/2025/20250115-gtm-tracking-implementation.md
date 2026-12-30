# GTM 트래킹 구현

## 실시일
2025-01-15

## 개요
Google Tag Manager(GTM)를 사용한 사용자 행동 트래킹 구현. 특히 신규 사용자 등록의 자동 감지와 로그인 이벤트 전송 기능을 추가.

## 구현 내용

### 1. 환경 설정
- [x] 환경 변수 `NEXT_PUBLIC_GTM_ID` 설정 확인
- [x] `layout.tsx`에 `GoogleTagManager` 컴포넌트 추가
- [x] GTM ID: `GTM-XXXXXXX` 사용

### 2. 로그인 이벤트 트래킹
- [x] 로그인 이벤트는 복잡성을 피하기 위해 삭제
- [x] 신규 사용자 등록에만 초점을 맞춘 단순한 구현

### 3. 신규 사용자 등록 자동 감지(개선판)
- [x] NextAuth.js 확장
  - `shouldSendSignUpEvent` 플래그 추가
  - `provider` 정보 추가(cognito/credentials)
- [x] NextAuth.js의 `jwt` 콜백 안에서 확실한 신규 사용자 판정
  - `trigger === 'signIn'`: 실제 로그인 조작 시에만
  - `account.provider === 'cognito'`: Google 경유만
  - `!existingUser`: 신규 사용자만
- [x] `useGTMNewUserTracking` hook 개선
  - 세션 복원 시의 오발화 방지
  - `shouldSendSignUpEvent` 플래그 기반의 확실한 판정
- [x] 강제 테스트 플래그 삭제(운영 환경 대응)

## 기술적 검토 사항

### 1. localhost 환경의 제한
- Google Analytics와 GTM은 localhost에서 오는 요청을 제한하는 경우가 있다
- 프리로드 경고는 발생하지만 실제 이벤트 전송은 정상 동작
- 운영 환경에서는 문제없이 동작하는 것을 확인

### 2. 이벤트 설계의 관점
- **`sign_up` 이벤트**: 실제 신규 사용자 등록 완료를 추적(DB 신규 생성 시)
- 복잡성을 피하기 위해 로그인 이벤트는 넣지 않고 단순하게 구현
- Google 경유의 신규 사용자 등록만 트래킹

### 3. 신규 사용자 판정의 정확도 향상
- **문제**: 세션 복원 시의 오발화, 기존 사용자의 자동 로그인
- **해결**: NextAuth.js의 `jwt` 콜백 안에서 아래 3가지 조건을 충족할 때만 발화
  1. `trigger === 'signIn'`(실제 로그인 조작)
  2. `account.provider === 'cognito'`(Google 경유)
  3. `!existingUser`(신규 사용자)

### 3. 프로바이더 판별 로직
- CognitoProvider(Google 로그인): `provider: 'cognito'`
- CredentialsProvider(이메일/비밀번호): `provider: 'credentials'`
- 이메일 주소로 판별하지 않고 인증 프로바이더로 정확하게 판별

### 4. 컴포넌트 배치의 설계 판단(개선판)
책임 분리 관점에서 최종적으로 다음 구현을 채택:

```tsx
// src/app/layout.tsx - 앱 초기화 처리로 배치
<Providers session={session}>
  <GTMTracker />  {/* 앱 초기화 처리 */}
  <div className="flex-1">
    <Dayjs>{children}</Dayjs>
  </div>
  <ContactUs className="flex items-center justify-center py-4" />
</Providers>

// src/app/providers.tsx - Provider 책임에만 집중
<SessionProvider session={session}>
  <JotaiProvider>
    <ToastProvider>
      {children}  {/* GTMTracker는 제외 */}
    </ToastProvider>
  </JotaiProvider>
</SessionProvider>
```

**개선 이유**:
- **책임 명확화**: Provider는 상태 관리, layout은 초기화 처리
- **유지보수성 향상**: GTM 같은 기능 추가는 `layout.tsx`에서 관리
- **일관성**: `GoogleTagManager` 컴포넌트도 `layout.tsx`에 있다
- **설계 원칙**: 각 파일이 단일 책임을 가진다

## 최종 구현 상황(2025-01-15)

### 완료한 기능
1. **GTM 기본 설정**: layout.tsx 통합 완료
2. **신규 사용자 감지**: NextAuth.js 콜백 안에서의 확실한 신규 사용자 판정
3. **운영 환경 대응**: 강제 테스트 플래그 삭제, 운영용 클린 코드로 정리
4. **단순한 구현**: 로그인 이벤트를 삭제하고 sign_up 이벤트에만 집중
5. **책임 분리 개선**: GTMTracker를 layout.tsx로 옮겨 각 파일의 책임을 명확화

### 동작 확인 완료 사항
- 신규 사용자 등록 시 `sign_up` 이벤트 전송
- 세션 복원 시의 오발화 방지
- Cognito User Pool에 신규 사용자 생성
- GTM 컨테이너에서 이벤트 수신
- Google/ID·비밀번호 등록의 정확한 판별

### 기술적 특징
- NextAuth.js JWT 콜백 안에서 3가지 조건을 충족할 때만 이벤트 전송
  1. `trigger === 'signIn'`(실제 로그인 조작)
  2. `account.provider === 'cognito'`(Google 경유)  
  3. `!existingUser`(신규 사용자)
- `useGTMNewUserTracking` hook에 의한 자동 이벤트 전송
- 이중 전송 방지 기능 포함

## 향후 확장 가능성

1. **추가 이벤트 구현**
   - 사용자 프로필 완성도
   - 면접 완료 이벤트
   - 피드백 전송 이벤트

2. **커스텀 측정기준**
   - 기업 코드(company_code)
   - 모집 코드(job_code)
   - 사용자 유형(학생/경력)

3. **에러 트래킹**
   - 로그인 실패 사유
   - 등록 에러의 상세

## 참고 정보
- [Next.js Third Parties - Google Tag Manager](https://nextjs.org/docs/app/building-your-application/third-party-libraries/google-tag-manager)
- [NextAuth.js Callbacks](https://next-auth.js.org/configuration/callbacks)