# SmartHeader 단계적 릴리스 계획

## 참고 PR

- **원래 PR**: [#2675](https://github.com/company1/app1-frontend/pull/2675) - 45개 파일 일괄 변경에 문제가 있어 단계적 릴리스로 변경

## 목적

1. **재렌더링 방지** - 페이지를 이동해도 헤더가 다시 그려지지 않는 구조
2. **데이터 fetch 최적화** - 기업명 등을 매번 fetch하지 않는 구조
3. **단계적 릴리스** - 화이트리스트→블랙리스트로 이행

## 현재 문제점

### InterviewHeader 재렌더링 원인
```typescript
// 문제: useEffect + setState로 데이터를 가져올 때마다 재렌더링
useEffect(() => {
  const data = await fetchJobDetail();
  setCompanyJobDetail(data);  // ← 재렌더링 발생
}, [fetchJobDetail, companyJobDetail, companyCode, jobCode]);
```

### 현재 PR #2675의 문제
- 45개 파일 일괄 변경으로 영향 범위가 큼
- 디자인이 깨질 위험
- 롤백이 어려움

## 설계 방침: ContactUs 패턴 참고

ContactUs는 다음 구조다:
```typescript
// contact-us.tsx - 자체 관리형 표시 제어
const BASE_SHOW_CONTACT_PAGE_URL_PATTERNS = [
  '/privacy-policy',
  '/interview-setup/(.*)',
  // ... 화이트리스트
];

// ServiceType에 따른 분기
const serviceType = (process.env.NEXT_PUBLIC_SERVICE_TYPE as ServiceType) ?? SERVICE_TYPE_DEFAULT;
if (serviceType !== SERVICE_TYPE_SERVICE1) {
  effectiveUrlPatterns.push(...NON_SERVICE1_ADDITIONAL_PATHS);
}

const isShowPage = patterns.some((p) => p.test(pathname));
if (!isShowPage) return null;
```

---

## ServiceType 대응

### 현재 ServiceType 정의
```typescript
// src/types/service-type.ts
export type ServiceType = 'service1' | 'entry' | 'service4' | 'service2' | 'service3';
export const SERVICE_TYPE_DEFAULT: ServiceType = 'service1';
```

### InterviewHeader에서의 ServiceType 사용

| ServiceType | 로고 | 상단 링크 | 도움말 링크 |
|-------------|------|-------------|-------------|
| service1 | Service1Logo | https://service1.app0.example | https://service1.app0.example/#faq |
| entry | App0Logo | - | https://app0.example/faq/candidate?faqtag=ai |
| service4 | Logo | - | - |
| service2 | Service2Logo | - | - |
| service3 | Service3Logo | - | - |

### SmartHeader의 ServiceType 대응 방침

```typescript
// constants.ts
type RouteConfig = {
  pattern: string;
  headerType: 'interview' | 'none';
  // ServiceType별 추가 패턴은 ContactUs와 동일하게 처리
};

// ServiceType별 추가 패턴(필요에 따라)
const SERVICE_TYPE_ADDITIONAL_PATTERNS: Partial<Record<ServiceType, RouteConfig[]>> = {
  service1: [
    // service1 고유 패턴
  ],
  // 다른 ServiceType도 필요에 따라 추가
};
```

```typescript
// smart-header.tsx (Server Component)
export async function SmartHeader() {
  const headersList = await headers();
  const pathname = headersList.get('x-pathname') || '/';

  // ServiceType 가져오기(환경 변수에서)
  const serviceType = (process.env.NEXT_PUBLIC_SERVICE_TYPE as ServiceType) ?? SERVICE_TYPE_DEFAULT;

  // 화이트리스트 + ServiceType별 패턴으로 매칭
  const config = getHeaderConfig(pathname, serviceType);
  if (!config || config.headerType === 'none') return null;

  // ...
}
```

---

## Phase 1: 기반 구축(영향 없이 머지 가능)

### 변경 파일
- `src/components/features/smart-header/smart-header.tsx`
- `src/components/features/smart-header/constants.ts`
- `src/app/layout.tsx`

### 구현 내용

#### 1. SmartHeader를 화이트리스트 방식으로 변경

```typescript
// constants.ts
import type { ServiceType } from '@/types/service-type';

type RouteConfig = {
  pattern: string;
  headerType: 'interview' | 'none';
};

// Phase 1: 빈 화이트리스트로 시작(아무것도 표시하지 않음)
export const HEADER_WHITELIST: RouteConfig[] = [
  // Phase 3 이후에 단계적으로 추가
];

// ServiceType별 추가 패턴
export const SERVICE_TYPE_PATTERNS: Partial<Record<ServiceType, RouteConfig[]>> = {
  // 필요에 따라 추가
};

// 향후 블랙리스트(Phase 1에서는 사용하지 않음)
export const HEADER_BLACKLIST_PATTERNS: string[] = [
  // 현재 블랙리스트를 여기로 이동(주석 처리 상태)
];

// 헤더 설정 가져오기
export function getHeaderConfig(pathname: string, serviceType: ServiceType): RouteConfig | null {
  // 기본 화이트리스트를 확인
  const baseMatch = HEADER_WHITELIST.find((config) =>
    new RegExp(`^${config.pattern.replace(/\*\*/g, '.*')}$`).test(pathname)
  );
  if (baseMatch) return baseMatch;

  // ServiceType별 패턴을 확인
  const servicePatterns = SERVICE_TYPE_PATTERNS[serviceType] ?? [];
  const serviceMatch = servicePatterns.find((config) =>
    new RegExp(`^${config.pattern.replace(/\*\*/g, '.*')}$`).test(pathname)
  );
  if (serviceMatch) return serviceMatch;

  return null;
}
```

#### 2. SmartHeader를 자체 관리형으로

```typescript
// smart-header.tsx
import { headers } from 'next/headers';
import type { ServiceType } from '@/types/service-type';
import { SERVICE_TYPE_DEFAULT } from '@/types/service-type';
import { getHeaderConfig } from './constants';

export async function SmartHeader() {
  const headersList = await headers();
  const pathname = headersList.get('x-pathname') || '/';

  const serviceType = (process.env.NEXT_PUBLIC_SERVICE_TYPE as ServiceType) ?? SERVICE_TYPE_DEFAULT;

  // Phase 1: 화이트리스트에 포함된 페이지만 표시
  const config = getHeaderConfig(pathname, serviceType);
  if (!config) return null;  // 화이트리스트에 없으면 아무것도 표시하지 않음

  // 기존 헤더는 그대로 각 페이지에서 표시됨
  // Phase 2 이후에 구현
  return null;
}
```

#### 3. layout.tsx에 추가(기존 헤더와 공존)

```typescript
// layout.tsx
<body>
  <Providers>
    <SmartHeader />  {/* Phase 1에서는 아무것도 표시하지 않음 */}
    <div className="flex-1">
      {children}  {/* 기존 헤더는 페이지 안에서 표시 */}
    </div>
    <ContactUs />
  </Providers>
</body>
```

### Phase 1의 효과
- **머지 가능**: 기존 동작에 영향 없음
- **기반 준비 완료**: Phase 2 이후의 추가가 쉬움
- **ServiceType 대응**: 환경 변수로 전환할 수 있는 구조

---

## Phase 2: 데이터 fetch 최적화

### 문제: InterviewHeader가 매번 fetch함

```typescript
// 현재: 각 페이지에서 useEffect 실행
const { fetchJobDetail } = useCompanyJob({ companyCode, jobCode });
useEffect(() => {
  fetchJobDetail();  // 매번 API 호출
}, [...]);
```

### 해결책: Server Component에서 프리페치

```typescript
// smart-header.tsx (Server Component)
import { getServerSession } from 'next-auth';
import { authOptions } from '@/app/api/auth/[...nextauth]/auth-options';

export async function SmartHeader() {
  const headersList = await headers();
  const pathname = headersList.get('x-pathname') || '/';

  const serviceType = (process.env.NEXT_PUBLIC_SERVICE_TYPE as ServiceType) ?? SERVICE_TYPE_DEFAULT;
  const config = getHeaderConfig(pathname, serviceType);
  if (!config || config.headerType !== 'interview') return null;

  // Server 측에서 데이터 가져오기(캐시 활용)
  const session = await getServerSession(authOptions);
  const companyCode = session?.user?.company_code;
  const jobCode = session?.user?.job_code;

  let companyName = '';
  let jobTitle = '';

  if (companyCode && jobCode) {
    // Server Component 안에서 직접 fetch(Next.js가 캐시)
    const data = await fetch(`${process.env.API_URL}/companies/${companyCode}/jobs/${jobCode}`, {
      next: { revalidate: 3600 }  // 1시간 캐시
    });
    const jobDetail = await data.json();
    companyName = jobDetail.company?.name ?? '';
    jobTitle = jobDetail.job?.title ?? '';
  }

  // Client Component에 props로 전달(다시 fetch할 필요 없음)
  return (
    <InterviewHeaderClient
      serviceType={serviceType}
      companyName={companyName}
      jobTitle={jobTitle}
    />
  );
}
```

### InterviewHeaderClient (신규)

```typescript
// interview-header-client.tsx
'use client';

import React from 'react';
import type { ServiceType } from '@/types/service-type';
import {
  SERVICE_TYPE_SERVICE1,
  SERVICE_TYPE_ENTRY,
  SERVICE_TYPE_SERVICE4,
  SERVICE_TYPE_SERVICE2,
  SERVICE_TYPE_SERVICE3,
} from '@/types/service-type';
import { App0Logo } from '@/components/shared/app0-logo';
import { Service1Logo } from '@/components/shared/service1/logo';
import { Logo } from '@/components/shared/logo';
import { Service2Logo } from '@/components/shared/service2-logo';
import { Service3Logo } from '@/components/shared/service3-logo';
import { IconButton } from '@company1-inc/component-ui';

// 서비스 타입별 최상위 페이지 URL
const TOP_LINK: Record<ServiceType, string> = {
  service1: 'https://service1.app0.example',
  entry: '',
  service4: '',
  service2: '',
  'service3': '',
} as const;

// 서비스 타입별 도움말 페이지 URL
const HELP_LINK: Record<ServiceType, string> = {
  service1: 'https://service1.app0.example/#faq',
  entry: 'https://app0.example/faq/candidate?faqtag=ai',
  service4: '',
  service2: '',
  'service3': '',
} as const;

type Props = {
  serviceType: ServiceType;
  companyName: string;
  jobTitle: string;
};

export const InterviewHeaderClient: React.FC<Props> = React.memo(
  ({ serviceType, companyName, jobTitle }) => {
    const topLink = TOP_LINK[serviceType];
    const helpLink = HELP_LINK[serviceType];

    const handleHomeClick = () => {
      if (topLink) {
        window.location.href = topLink;
      }
    };

    const handleHelpClick = () => {
      if (helpLink) {
        window.open(helpLink, '_blank');
      }
    };

    return (
      <div className="flex w-full items-center justify-between px-10 py-6">
        <div className="flex items-center gap-4">
          <div className="relative w-32">
            {serviceType === SERVICE_TYPE_SERVICE1 && <Service1Logo />}
            {serviceType === SERVICE_TYPE_SERVICE4 && <Logo />}
            {serviceType === SERVICE_TYPE_SERVICE2 && <Service2Logo />}
            {serviceType === SERVICE_TYPE_SERVICE3 && <Service3Logo />}
            {serviceType === SERVICE_TYPE_ENTRY && <App0Logo />}
          </div>
          {topLink && <IconButton icon="home" variant="outline" onClick={handleHomeClick} />}
          {companyName && jobTitle && (
            <div className="font-sans text-sm font-bold leading-4 text-[#2F3233]">
              {companyName} {jobTitle}
            </div>
          )}
        </div>
        {helpLink && (
          <div className="flex items-center gap-4">
            <IconButton icon="help" variant="text" onClick={handleHelpClick} />
          </div>
        )}
      </div>
    );
  }
);

InterviewHeaderClient.displayName = 'InterviewHeaderClient';
```

---

## Phase 3: 위험이 낮은 페이지부터 단계 적용

### 대상 페이지(우선순위)

1. **thank-you 페이지** - 면접 종료 후, 영향 작음
2. **result 페이지** - 결과 표시, 영향 작음
3. **interview-setup 페이지** - 설정 흐름

### 구현 방법

```typescript
// constants.ts - 화이트리스트를 단계적으로 추가
export const HEADER_WHITELIST: RouteConfig[] = [
  // Phase 3-1: thank-you
  { pattern: '/interview/thank-you/**', headerType: 'interview' },
  { pattern: '/thank-you/**', headerType: 'interview' },

  // Phase 3-2: result
  { pattern: '/interview/result/**', headerType: 'interview' },

  // Phase 3-3: interview-setup
  { pattern: '/interview-setup/**', headerType: 'interview' },
];
```

### 각 페이지의 헤더 삭제

화이트리스트에 추가한 페이지부터 차례로:
```typescript
// 예: thank-you.tsx
// 삭제: import { InterviewHeader } from '...';
// 삭제: <InterviewHeader />
```

---

## Phase 4: 블랙리스트 방식으로 이행

모든 페이지 대응 완료 후:

```typescript
// constants.ts
// 화이트리스트에서 블랙리스트로 전환
export const USE_BLACKLIST_MODE = true;

export const HEADER_BLACKLIST_PATTERNS = [
  '/interview/trial/*',
  '/interview/custom/*',
  '/interview/mobile/*',
  // ...
];
```

---

## 구현 순서

### PR 1: Phase 1 기반(바로 머지 가능)
- [ ] SmartHeader를 화이트리스트 방식으로 변경
- [ ] 빈 화이트리스트로 시작
- [ ] ServiceType 대응 구조 구현
- [ ] layout.tsx에 추가(영향 없음)

### PR 2: Phase 2 데이터 fetch 최적화
- [ ] InterviewHeaderClient 생성(ServiceType 대응)
- [ ] Server Component에서 프리페치

### PR 3: Phase 3-1 thank-you
- [ ] 화이트리스트에 thank-you 추가
- [ ] thank-you 페이지에서 헤더 삭제

### PR 4: Phase 3-2 result
- [ ] 화이트리스트에 result 추가
- [ ] result 페이지에서 헤더 삭제

### PR 5 이후: 나머지 페이지

---

## 검증 방법

각 PR에서:
1. 대상 페이지에서 헤더가 올바르게 표시된다
2. **각 ServiceType에서 로고·링크가 올바르게 표시된다**
3. 대상이 아닌 페이지에서 기존 동작이 유지된다
4. 페이지를 이동해도 헤더가 재렌더링되지 않는다(React DevTools로 확인)
5. Network 탭에 불필요한 API 호출이 없다

### ServiceType별 검증
- `NEXT_PUBLIC_SERVICE_TYPE=service1` → Service1Logo, 홈·도움말 링크 있음
- `NEXT_PUBLIC_SERVICE_TYPE=entry` → App0Logo, 도움말 링크만
- `NEXT_PUBLIC_SERVICE_TYPE=service4` → Logo, 링크 없음
- `NEXT_PUBLIC_SERVICE_TYPE=service2` → Service2Logo, 링크 없음
- `NEXT_PUBLIC_SERVICE_TYPE=service3` → Service3Logo, 링크 없음

---

## 주요 파일

- `src/components/features/smart-header/smart-header.tsx`
- `src/components/features/smart-header/constants.ts`
- `src/components/features/smart-header/interview-header-client.tsx`(Phase 2에서 신규 생성)
- `src/app/layout.tsx`
- `src/types/service-type.ts`(참조만)
- `src/components/features/v2/interview-header/interview-header.tsx`(Phase 2에서 참고)
