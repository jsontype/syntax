# service3 취업 동의 획득 모달 기능 - 구현 계획

## 구현 개요

service3 취업(service3)을 거쳐 유입된 사용자에게 보여 줄 개인정보 제공 동의 모달을 구현한다.

## Phase 1: 모달 컴포넌트 작성

### 1.1 커스텀 훅 작성

**파일**: `src/components/features/service3-consent-modal/hooks/use-service3-consent.hook.ts`

```typescript
import Cookies from 'js-cookie';

const CONSENT_COOKIE_KEY = 'service3_consent';

export const useService3Consent = () => {
  const { data: session, status } = useSession();
  
  // serviceType 가져오기
  const serviceType = process.env.NEXT_PUBLIC_SERVICE_TYPE;
  
  // 동의 상태 관리
  const [hasAgreed, setHasAgreed] = useState(false);
  
  // Cookie에서 동의 상태 로딩
  useEffect(() => {
    const agreed = Cookies.get(CONSENT_COOKIE_KEY);
    setHasAgreed(agreed === 'agreed');
  }, []);
  
  // 동의 모달을 표시해야 하는지 판정
  const shouldShowConsent = useMemo(() => {
    return (
      serviceType === SERVICE_TYPE_SERVICE3 &&
      status !== 'loading' &&
      !session &&
      !hasAgreed
    );
  }, [serviceType, status, session, hasAgreed]);
  
  // 동의 상태 설정
  const setAgreed = useCallback(() => {
    Cookies.set(CONSENT_COOKIE_KEY, 'agreed', {
      expires: 30, // 30일간 유효
      sameSite: 'lax',
      secure: process.env.NODE_ENV === 'production',
    });
    setHasAgreed(true);
  }, []);
  
  return {
    shouldShowConsent,
    setAgreed,
  };
};
```

### 1.2 모달 컴포넌트 작성

**파일**: `src/components/features/service3-consent-modal/service3-consent-modal.tsx`

```typescript
type Props = {
  isOpen: boolean;
  onAgree: () => void;
};

export const Service3ConsentModal = ({ isOpen, onAgree }: Props) => {
  return (
    <Modal isOpen={isOpen}>
      <Modal.Header>제휴사에 대한 정보 제공 안내</Modal.Header>
      <Modal.Body>
        <div className="space-y-4 p-6">
          <p className="text-sm text-gray-700">
            「service1 취업」을 이용하시는 경우, 당사(주식회사 company1)는 제휴 인재 소개 회사(주식회사 service3. 이하 「제휴사」라 합니다)에 이용자에 관한 다음 정보를 제공합니다.
          </p>
          <ul className="list-disc space-y-2 pl-6 text-sm text-gray-700">
            <li>서비스 내에서 입력하신 정보</li>
            <li>「service1 취업」의 피드백 리포트</li>
          </ul>
          <p className="text-sm text-gray-700">
            제휴사는 위 정보를 인재 소개 서비스 및 커리어 지원에 이용합니다.
          </p>
          <p className="text-sm text-gray-700">
            위 정보는 제휴사 이외의 제3자에게 제공되지 않습니다.
          </p>
        </div>
      </Modal.Body>
      <Modal.Footer>
        <div className="flex w-full flex-wrap items-center justify-center gap-4">
          <Button variant="fill" size="large" onClick={onAgree}>
            동의합니다
          </Button>
        </div>
      </Modal.Footer>
    </Modal>
  );
};
```

### 1.3 Storybook 작성

**파일**: `src/components/features/service3-consent-modal/service3-consent-modal.stories.tsx`

- 일반 표시
- 인터랙티브 동작 확인
- 닫힌 상태

### 1.4 테스트 작성

**파일**: `src/components/features/service3-consent-modal/hooks/use-service3-consent.hook.test.ts`

- serviceType 판정 테스트
- Cookie 조작 테스트
- 인증 상태에 따른 표시 판정 테스트
- Cookie의 유효 기간과 보안 설정 테스트

## Phase 2: Top 컴포넌트에 통합

### 2.1 Top 컴포넌트 수정

**수정 위치**:

1. **import 추가**
   ```typescript
   import { useService3Consent } from '@/components/features/service3-consent-modal';
   import { Service3ConsentModal } from '@/components/features/service3-consent-modal';
   ```

2. **훅 사용**
   ```typescript
   const { shouldShowConsent, setAgreed } = useService3Consent();
   const [showConsentModal, setShowConsentModal] = useState(shouldShowConsent);
   ```

3. **버튼 클릭 처리**
   ```typescript
   const handleGoogleSignIn = async () => {
     await signIn('cognito', { callbackUrl });
   };
   
   const handleSubmit = async (event: FormEvent<HTMLFormElement>) => {
     // 일반 계정 등록 처리
   };
   ```

4. **모달 배치**
   ```typescript
   return (
     <>
       {/* 기존 콘텐츠 */}
       <Service3ConsentModal
         isOpen={showConsentModal}
         onAgree={() => {
           setAgreed();
           setShowConsentModal(false);
         }}
       />
     </>
   );
   ```

## Phase 3: 동작 확인과 테스트

### 3.1 동작 확인 항목

- [ ] serviceType=service3 환경에서 최초 접속 시 모달 표시
- [ ] 닫기 버튼이 없어 동의할 때까지 닫을 수 없음
- [ ] 동의 후에는 계정 등록/로그인 가능
- [ ] 브라우저를 닫아도 Cookie에 동의 상태가 30일간 유지
- [ ] 다른 탭에서도 동의 상태가 공유됨
- [ ] 다른 serviceType에서는 표시되지 않음
- [ ] 로그인한 사용자에게는 표시되지 않음

### 3.2 통합 테스트

- E2E 테스트 작성(필요에 따라)
- 각 serviceType에서 동작 확인

## 구현 시 주의점

1. **환경 변수 확인**
   - `NEXT_PUBLIC_SERVICE_TYPE`이 올바르게 설정되어 있는지

2. **기존 패턴 답습**
   - Modal, Button 등은 `@company1-inc/component-ui` 사용
   - 파일 배치, 명명 규칙은 기존 패턴을 따름

3. **TypeScript**
   - 타입 정의를 명확하게
   - strict 모드 컴파일 확인

4. **포맷**
   - 구현 후에는 반드시 `npm run format` 실행

## TODO 관리

- [x] Phase 1.1: 커스텀 훅 작성
- [x] Phase 1.2: 모달 컴포넌트 작성
- [x] Phase 1.3: Storybook 작성
- [x] Phase 1.4: 단위 테스트 작성
- [x] Phase 2.1: Top 컴포넌트에 통합
- [x] Phase 3.1: TypeScript·Lint·Format 체크
- [ ] Phase 3.2: 동작 확인(환경 변수 설정 후)

---

**작성일**: 2025-09-21  
**갱신일**: 2025-09-24  
**상태**: 구현 완료·동작 확인 대기

## 변경 이력

| 날짜 | 변경 내용 |
|------|----------|
| 2025-09-21 | 초판 작성 |
| 2025-09-24 | Cookie 구현으로 변경, 체크박스 삭제, 닫기 버튼 삭제, 코드 간소화 |

## 구현 완료 내용

### 작성한 파일
1. `/src/components/features/service3-consent-modal/hooks/use-service3-consent.hook.ts`
2. `/src/components/features/service3-consent-modal/hooks/use-service3-consent.hook.test.ts`
3. `/src/components/features/service3-consent-modal/service3-consent-modal.tsx`
4. `/src/components/features/service3-consent-modal/service3-consent-modal.stories.tsx`
5. `/src/components/features/service3-consent-modal/index.ts`

### 수정한 파일
1. `/src/components/contents/top/top.tsx` - 모달 통합

### 확인 완료 항목
- [x] TypeScript 체크: 기존 에러만 있음(Prisma 관련)
- [x] ESLint 체크: 기존 경고만 있음
- [x] Prettier 포맷: 완료
- [x] 단위 테스트: 전체 8건 통과