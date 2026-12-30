# Sentry 모니터링 도구 도입 구현 (app1/app2 분리 설계)

## 📅 작성일: 2025/12/05

## 개요

app1-frontend 프로젝트에 Sentry 에러 모니터링 도구를 도입하고, ToC(app1)와 ToB(app2)를 분리해 관리한다. `NEXT_PUBLIC_SERVICE_TYPE` 환경 변수로 서비스를 식별하고, 각각 전용 Sentry 프로젝트와 Slack 채널에서 모니터링한다.

### 서비스 분류

- **app1 (ToC)**: service1(service1 취업 활동), service3, service2
- **app2 (ToB)**: entry(AI 면접관), service4

---

## 🎯 구현 계획

### Phase 1: 사전 준비(수동 작업)

#### 1.1 Sentry 프로젝트 생성(4개 프로젝트)

- [ ] **app1-prod** (ToC 운영 환경)
- [ ] **app1-dev** (ToC 개발 환경)
- [ ] **app2-prod** (ToB 운영 환경)
- [ ] **app2-dev** (ToB 개발 환경)

#### 1.2 Slack 채널 생성(4개 채널)

- [ ] `#app1_alert_prod`
- [ ] `#app1_alert_dev`
- [ ] `#app2_alert_prod`
- [ ] `#app2_alert_dev`

#### 1.3 Sentry-Slack 연동 설정

- [ ] app1-prod → #app1_alert_prod
- [ ] app1-dev → #app1_alert_dev
- [ ] app2-prod → #app2_alert_prod
- [ ] app2-dev → #app2_alert_dev

#### 1.4 SENTRY_AUTH_TOKEN 발급

- [ ] Sentry Auth Token 발급·보관

### Phase 2: 패키지·설정 파일

- [ ] @sentry/nextjs@9.22.0 설치
- [ ] instrumentation-client.ts 작성(서비스 분기 로직 구현)
- [ ] sentry.server.config.ts 작성(서비스 분기 로직 구현)
- [ ] sentry.edge.config.ts 작성(서비스 분기 로직 구현)
- [ ] instrumentation.ts 작성
- [ ] next.config.mjs 수정(서비스별 project명 설정)

### Phase 3: 에러 바운더리

- [ ] src/app/error.tsx 작성
- [ ] src/app/global-error.tsx 작성

### Phase 4: 문서·환경 변수

- [ ] .env.example 갱신(새 환경 변수 추가)
- [ ] docs/sentry-setup.md 작성

### Phase 5: 테스트·검증

- [ ] 로컬 테스트(app1/app2 모두)
- [ ] 빌드 테스트
- [ ] Dev 환경 배포·검증
- [ ] Prod 환경 배포

---

## 기술 사양

### 환경 변수 구성

```bash
# 서비스 식별(필수)
NEXT_PUBLIC_SERVICE_TYPE=service1|service3|service2|entry|service4

# 환경 식별(필수)
REACT_APP_ENV=prod|dev

# Sentry 설정(환경별로 다른 DSN = Data Source Name)
NEXT_PUBLIC_SENTRY_DSN=<환경별 Sentry 프로젝트의 DSN>
SENTRY_AUTH_TOKEN=<Sentry API 토큰>  # 빌드할 때만
```

### 서비스·환경 매트릭스

| NEXT_PUBLIC_SERVICE_TYPE       | 서비스       | REACT_APP_ENV | Sentry 프로젝트    | Slack 채널               |
| ------------------------------ | ------------ | ------------- | ------------------ | ------------------------ |
| service1 / service3 / service2 | app1 (ToC)  | prod          | app1-prod         | #app1_alert_prod  |
| service1 / service3 / service2 | app1 (ToC)  | dev           | app1-dev          | #app1_alert_dev   |
| entry / service4                | app2 (ToB) | prod          | app2-prod        | #app2_alert_prod |
| entry / service4                | app2 (ToB) | dev           | app2-dev         | #app2_alert_dev  |

### Sentry 프로젝트 구성

```
Sentry Organization: company1
├── app1-prod (ToC 운영)
│   └── Slack: #app1_alert_prod
├── app1-dev (ToC 개발)
│   └── Slack: #app1_alert_dev
├── app2-prod (ToB 운영)
│   └── Slack: #app2_alert_prod
└── app2-dev (ToB 개발)
    └── Slack: #app2_alert_dev
```

### 파일 구성

```
app1-frontend/
├── sentry.server.config.ts           # 서버 Sentry 설정
├── sentry.edge.config.ts             # Edge Sentry 설정
├── .env.example                      # 환경 변수 템플릿
├── next.config.mjs                   # withSentryConfig 통합
├── docs/
│   └── sentry-setup.md              # 셋업 가이드
└── src/
    ├── instrumentation.ts           # Next.js instrumentation
    ├── instrumentation-client.ts    # 클라이언트 Sentry 초기화
    ├── app/
    │   ├── error.tsx               # 페이지 레벨 에러
    │   └── global-error.tsx        # 글로벌 에러
    └── utils/
        └── sentry-service-helper.ts  # 서비스 식별 헬퍼
```

---

## 구현 상세

### 1. 서비스 식별 헬퍼 함수

**src/utils/sentry-service-helper.ts (신규 작성)**

```typescript
/**
 * NEXT_PUBLIC_SERVICE_TYPE에서 서비스 타입(app1/app2)을 판정
 */
export function getSentryServiceType(): 'app1' | 'app2' | null {
  const serviceType = process.env.NEXT_PUBLIC_SERVICE_TYPE;

  if (!serviceType) return null;

  // app1 (ToC): service1, service3, service2
  if (['service1', 'service3', 'service2'].includes(serviceType)) {
    return 'app1';
  }

  // app2 (ToB): entry, service4
  if (['entry', 'service4'].includes(serviceType)) {
    return 'app2';
  }

  return null;
}

/**
 * Sentry 프로젝트명을 가져온다
 * 예: "app1-prod", "app2-dev"
 */
export function getSentryProjectName(): string | null {
  const service = getSentryServiceType();
  const env = process.env.REACT_APP_ENV;

  if (!service || !env) return null;

  return `${service}-${env}`;
}

/**
 * Sentry 환경명을 가져온다
 */
export function getSentryEnvironment(): string | null {
  const service = getSentryServiceType();
  const env = process.env.REACT_APP_ENV;

  if (!service || !env) return null;

  return `${service}-${env}`;
}
```

### 2. 클라이언트 측 Sentry 초기화

**src/instrumentation-client.ts**

```typescript
import { captureRouterTransitionStart, init } from '@sentry/nextjs';
import { getSentryEnvironment } from '@/utils/sentry-service-helper';

// prod/dev 환경에서만 Sentry 활성화
if (process.env.REACT_APP_ENV === 'prod' || process.env.REACT_APP_ENV === 'dev') {
  const environment = getSentryEnvironment();

  if (environment && process.env.NEXT_PUBLIC_SENTRY_DSN) {
    const isProd = process.env.REACT_APP_ENV === 'prod';

    init({
      dsn: process.env.NEXT_PUBLIC_SENTRY_DSN,
      tracesSampleRate: 1.0,
      debug: !isProd,
      environment, // "app1-prod", "app1-dev", "app2-prod", "app2-dev"
    });
  }
}

export const onRouterTransitionStart = captureRouterTransitionStart;
```

### 3. 서버·Edge 측 Sentry 설정

**sentry.server.config.ts**

```typescript
import * as Sentry from '@sentry/nextjs';
import { getSentryEnvironment } from './src/utils/sentry-service-helper';

if (process.env.REACT_APP_ENV === 'prod' || process.env.REACT_APP_ENV === 'dev') {
  const environment = getSentryEnvironment();

  if (environment && process.env.NEXT_PUBLIC_SENTRY_DSN) {
    const isProd = process.env.REACT_APP_ENV === 'prod';

    Sentry.init({
      dsn: process.env.NEXT_PUBLIC_SENTRY_DSN,
      tracesSampleRate: 1.0,
      debug: !isProd,
      environment,
    });
  }
}
```

**sentry.edge.config.ts**

```typescript
import * as Sentry from '@sentry/nextjs';
import { getSentryEnvironment } from './src/utils/sentry-service-helper';

if (process.env.REACT_APP_ENV === 'prod' || process.env.REACT_APP_ENV === 'dev') {
  const environment = getSentryEnvironment();

  if (environment && process.env.NEXT_PUBLIC_SENTRY_DSN) {
    const isProd = process.env.REACT_APP_ENV === 'prod';

    Sentry.init({
      dsn: process.env.NEXT_PUBLIC_SENTRY_DSN,
      tracesSampleRate: 1.0,
      debug: !isProd,
      environment,
    });
  }
}
```

### 4. Next.js Instrumentation

**src/instrumentation.ts**

```typescript
import { captureRequestError } from '@sentry/nextjs';

export async function register(): Promise<void> {
  if (process.env.NEXT_RUNTIME === 'nodejs') {
    await import('../sentry.server.config');
  }

  if (process.env.NEXT_RUNTIME === 'edge') {
    await import('../sentry.edge.config');
  }
}

export const onRequestError = captureRequestError;
```

### 5. Next.js 설정 통합

**next.config.mjs (수정 부분만)**

```javascript
// 파일 첫머리에 추가
// Sentry 헬퍼 함수의 동적 import용
function getSentryProjectName() {
  const serviceType = process.env.NEXT_PUBLIC_SERVICE_TYPE;
  const env = process.env.REACT_APP_ENV;

  if (!serviceType || !env) return null;

  // app1 (ToC): service1, service3, service2
  if (['service1', 'service3', 'service2'].includes(serviceType)) {
    return `app1-${env}`;
  }

  // app2 (ToB): entry, service4
  if (['entry', 'service4'].includes(serviceType)) {
    return `app2-${env}`;
  }

  return null;
}

// ... 기존 설정 ...

const nextConfig = {
  reactStrictMode: false,
  output: 'standalone',
  basePath: '',
  assetPrefix: '',
  experimental: {
    instrumentationHook: true,  // 추가
    serverActions: {
      allowedOrigins:
        process.env.NEXT_PUBLIC_SERVICE_TYPE === 'entry'
          ? [
              'app.ats1.example',
              'app.entry-interview.app0.example',
              'app.development.app2.app0-dev.example',
              'localhost:3000',
            ]
          : undefined,
    },
  },
  // ... 기존 설정 ...
};

const withAnalyzer = withBundleAnalyzer({
  enabled: process.env.ANALYZE === 'true',
});

// Sentry 통합(prod/dev 환경만)
if (process.env.REACT_APP_ENV === 'prod' || process.env.REACT_APP_ENV === 'dev') {
  const { withSentryConfig } = await import('@sentry/nextjs');
  const projectName = getSentryProjectName();

  if (projectName) {
    export default withSentryConfig(withAnalyzer(nextConfig), {
      org: 'company1',
      project: projectName,  // "app1-prod", "app1-dev", "app2-prod", "app2-dev"
      silent: !process.env.CI,
      widenClientFileUpload: true,
      tunnelRoute: '/monitoring',
      disableLogger: true,
      reactComponentAnnotation: { enabled: true },
      authToken: process.env.SENTRY_AUTH_TOKEN,
    });
  } else {
    export default withAnalyzer(nextConfig);
  }
} else {
  export default withAnalyzer(nextConfig);
}
```

### 6. 에러 바운더리 구현

**src/app/error.tsx**

```typescript
'use client';

import { useEffect } from 'react';
import * as Sentry from '@sentry/nextjs';

interface ErrorProps {
  error: Error & { digest?: string };
  reset: () => void;
}

export default function Error({ error, reset }: ErrorProps) {
  useEffect(() => {
    Sentry.captureException(error);
  }, [error]);

  if (process.env.NODE_ENV === 'development') {
    console.error('Error:', error.digest, error.message);
  }

  return (
    <div className="flex min-h-screen flex-col items-center justify-center gap-6 bg-gray-50 p-6">
      <div className="text-center">
        <h2 className="mb-4 text-2xl font-bold text-gray-900">
          에러가 발생했습니다
        </h2>
        <p className="mb-6 text-gray-600">
          일시적인 문제가 발생했습니다.
          <br />
          잠시 후 다시 시도해 주세요.
        </p>
        <button
          onClick={reset}
          className="rounded-md bg-blue-600 px-4 py-2 text-white hover:bg-blue-700"
        >
          다시 시도
        </button>
      </div>
    </div>
  );
}
```

**src/app/global-error.tsx**

```typescript
'use client';

import { useEffect } from 'react';
import NextError from 'next/error';
import * as Sentry from '@sentry/nextjs';

export default function GlobalError({
  error,
}: {
  error: Error & { digest?: string };
}) {
  useEffect(() => {
    Sentry.captureException(error);
  }, [error]);

  return (
    <html>
      <body>
        <NextError statusCode={0} />
      </body>
    </html>
  );
}
```

### 7. 환경 변수 설정 예

**.env.example**

```bash
# ========================================
# 서비스 식별(필수)
# ========================================
# app1 (ToC): service1, service3, service2
# app2 (ToB): entry, service4
NEXT_PUBLIC_SERVICE_TYPE=service1

# ========================================
# 환경 식별(필수)
# ========================================
# prod: 운영 환경
# dev: 개발 환경(스테이징 포함)
REACT_APP_ENV=dev

# ========================================
# Sentry 설정
# ========================================
# 서비스·환경마다 다른 DSN을 설정
# 예:
# - app1-prod: https://xxx@xxx.ingest.us.sentry.io/xxx
# - app1-dev: https://xxx@xxx.ingest.us.sentry.io/xxx
# - app2-prod: https://xxx@xxx.ingest.us.sentry.io/xxx
# - app2-dev: https://xxx@xxx.ingest.us.sentry.io/xxx
NEXT_PUBLIC_SENTRY_DSN=

# 빌드할 때만 필요(Docker Secret 권장)
SENTRY_AUTH_TOKEN=
```

### 8. 디바이스 에러 대응(선택)

**src/utils/sentry-device-error.ts**

```typescript
import * as Sentry from '@sentry/nextjs';

interface DeviceErrorContext {
  selectedCamera?: string;
  selectedMicrophone?: string;
  selectedSpeaker?: string;
  errorType: 'camera' | 'microphone' | 'speaker' | 'network';
  additionalInfo?: Record<string, unknown>;
}

/**
 * 디바이스 에러 발생 시 Sentry에 상세 정보를 전송
 */
export function captureDeviceError(error: Error, context: DeviceErrorContext): void {
  Sentry.setContext('device', {
    selectedCamera: context.selectedCamera || 'not-selected',
    selectedMicrophone: context.selectedMicrophone || 'not-selected',
    selectedSpeaker: context.selectedSpeaker || 'not-selected',
    errorType: context.errorType,
    browser: navigator.userAgent,
    ...context.additionalInfo,
  });

  Sentry.captureException(error);
}
```

**사용 예**:

```typescript
// 카메라 에러 발생 시
try {
  await navigator.mediaDevices.getUserMedia({ video: true });
} catch (error) {
  captureDeviceError(error as Error, {
    errorType: 'camera',
    selectedCamera: selectedCameraId,
  });
  throw error;
}
```

---

## 배포 설정 예

### app1 (ToC) 개발 환경

```bash
NEXT_PUBLIC_SERVICE_TYPE=service1
REACT_APP_ENV=dev
NEXT_PUBLIC_SENTRY_DSN=<app1-dev-dsn>
SENTRY_AUTH_TOKEN=<token>
```

### app1 (ToC) 운영 환경

```bash
NEXT_PUBLIC_SERVICE_TYPE=service1
REACT_APP_ENV=prod
NEXT_PUBLIC_SENTRY_DSN=<app1-prod-dsn>
SENTRY_AUTH_TOKEN=<token>
```

### app2 (ToB) 개발 환경

```bash
NEXT_PUBLIC_SERVICE_TYPE=entry
REACT_APP_ENV=dev
NEXT_PUBLIC_SENTRY_DSN=<app2-dev-dsn>
SENTRY_AUTH_TOKEN=<token>
```

### app2 (ToB) 운영 환경

```bash
NEXT_PUBLIC_SERVICE_TYPE=entry
REACT_APP_ENV=prod
NEXT_PUBLIC_SENTRY_DSN=<app2-prod-dsn>
SENTRY_AUTH_TOKEN=<token>
```

---

## 테스트 전략

### 로컬 테스트(app1)

```bash
# .env.local
NEXT_PUBLIC_SERVICE_TYPE=service1
REACT_APP_ENV=dev
NEXT_PUBLIC_SENTRY_DSN=<app1-dev-dsn>

npm run dev
# 브라우저 콘솔: throw new Error('Test app1 Error');
# Sentry app1-dev 프로젝트에서 확인
```

### 로컬 테스트(app2)

```bash
# .env.local
NEXT_PUBLIC_SERVICE_TYPE=entry
REACT_APP_ENV=dev
NEXT_PUBLIC_SENTRY_DSN=<app2-dev-dsn>

npm run dev
# 브라우저 콘솔: throw new Error('Test app2 Error');
# Sentry app2-dev 프로젝트에서 확인
```

### 빌드 테스트

```bash
export SENTRY_AUTH_TOKEN=<your-auth-token>
export NEXT_PUBLIC_SERVICE_TYPE=service1
export REACT_APP_ENV=dev
export NEXT_PUBLIC_SENTRY_DSN=<app1-dev-dsn>

npm run build

# 빌드 로그에서 "Uploading source maps to Sentry" 메시지 확인
```

---

## 완료 조건

### Sentry 설정

- [ ] Sentry 프로젝트 `app1-prod` 생성
- [ ] Sentry 프로젝트 `app1-dev` 생성
- [ ] Sentry 프로젝트 `app2-prod` 생성
- [ ] Sentry 프로젝트 `app2-dev` 생성

### Slack 설정

- [ ] Slack 채널 `#app1_alert_prod` 생성
- [ ] Slack 채널 `#app1_alert_dev` 생성
- [ ] Slack 채널 `#app2_alert_prod` 생성
- [ ] Slack 채널 `#app2_alert_dev` 생성

### Sentry-Slack 연동

- [ ] app1-prod → #app1_alert_prod 연동
- [ ] app1-dev → #app1_alert_dev 연동
- [ ] app2-prod → #app2_alert_prod 연동
- [ ] app2-dev → #app2_alert_dev 연동

### 코드 구현

- [ ] sentry-service-helper.ts 구현
- [ ] instrumentation-client.ts 구현
- [ ] sentry.server.config.ts 구현
- [ ] sentry.edge.config.ts 구현
- [ ] instrumentation.ts 구현
- [ ] next.config.mjs 수정
- [ ] error.tsx 구현
- [ ] global-error.tsx 구현
- [ ] .env.example 갱신
- [ ] sentry-device-error.ts 구현(선택)
- [ ] docs/sentry-setup.md 작성

### 테스트

- [ ] app1-dev 환경 테스트 성공
- [ ] app2-dev 환경 테스트 성공
- [ ] Slack 알림 확인(4개 채널 전부)
- [ ] Source Map 적용 확인
- [ ] app1-prod 환경 배포
- [ ] app2-prod 환경 배포

---

## 주의 사항

### 서비스 분리의 중요성

- **ToC(app1)와 ToB(app2)를 완전히 분리**한 모니터링 체제
- 서비스마다 에러 경향·대응 우선순위가 달라 분리 관리가 중요
- Slack 채널도 분리해 적절한 팀에 알림 가능

### 환경 변수 조합

- `NEXT_PUBLIC_SERVICE_TYPE`과 `REACT_APP_ENV`의 조합으로 4개 환경을 식별
- 둘 중 하나라도 설정이 빠지면 Sentry가 초기화되지 않음
- 빌드 시 환경 변수 설정에 특히 주의

### DSN 관리

- **4개의 서로 다른 DSN**을 적절히 관리해야 함
- 환경별 DSN을 잘못 지정하면 에러가 다른 프로젝트로 전송됨
- CI/CD 파이프라인의 환경 변수 주입에 주의

### 보안

- **SENTRY_AUTH_TOKEN은 기밀 정보**: Docker Secret이나 CI/CD의 시크릿 기능 사용
- .env 파일이 .gitignore에 추가되어 있는지 확인
- DSN은 프런트엔드에 공개되므로 문제없음(NEXT*PUBLIC*)

### 비용 관리

- 에러 수집률: 100% (tracesSampleRate: 1.0)
- 세션 리플레이: 비활성(비용 절감)
- 알림 임계값: 1시간에 동일 에러 10회 이상이면 알림

### 성능

- tunnelRoute 사용으로 광고 차단기 회피
- Source Map 자동 업로드(빌드 시간 증가에 주의)
- disableLogger로 번들 크기 절감

---

## 참고 자료

### app0-live-interview 구현

- `services/web/next.config.js`: withSentryConfig 통합 패턴
- `services/web/src/instrumentation-client.ts`: 클라이언트 초기화
- `services/web/sentry.server.config.ts`: 서버 설정
- `services/web/src/app/error.tsx`: 에러 바운더리

### Sentry 공식 문서

- [Next.js Manual Setup](https://docs.sentry.io/platforms/javascript/guides/nextjs/manual-setup/)
- [Source Maps Configuration](https://docs.sentry.io/platforms/javascript/sourcemaps/)
- [Environment Configuration](https://docs.sentry.io/platforms/javascript/configuration/environments/)

---

## 비고

- **기존 Datadog**: app1-frontend에서는 Datadog을 사용하지 않으므로 병행 운영은 고려할 필요 없음
- **확장성**: 새 서비스 타입을 추가할 때는 헬퍼 함수만 수정하면 대응 가능
- **cost 최적화**: 서비스·환경별 독립 프로젝트로 비용 가시화
- **운영 효율**: ToC/ToB 특성에 맞춰 서로 다른 알림 설정 가능
- **디바이스 에러**: 카메라·마이크 등 디바이스 에러가 났을 때만 추가 컨텍스트 전송(구현은 선택)
- **Next.js 14 대응**: instrumentation-client.ts 방식(Next.js 15 이후와 다름)

---

## 🔄 갱신 이력

- 2025/12/05: 초판 작성(app1/app2 분리 설계)
