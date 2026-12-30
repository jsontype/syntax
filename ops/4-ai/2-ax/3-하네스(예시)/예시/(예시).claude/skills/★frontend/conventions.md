# Frontend Component Conventions

이 문서는 app1-frontend 프로젝트의 프론트엔드 개발 상세 규약을 정의한다.

## 1. 디렉터리 구조 규약

### 1.1 아키텍처 원칙

이 프로젝트는 **컴포넌트 주도 개발**을 채택하고 다음 원칙을 따른다:

- **느슨한 결합**: 각 컴포넌트는 독립적으로 동작
- **공통화 억제**: 영향 범위를 명확히 하기 위해 과도한 공통화를 피한다
- **책임 분리**: app(라우팅)과 components(표시)를 명확히 분리

### 1.2 디렉터리 구조

```
src/
├── app/                    # URL 경로 제어만 담당 (표시 로직 없음)
│   ├── interview/[id]/
│   │   └── page.tsx       # → contents/interview-screen을 호출할 뿐
│   └── feedback-report/
│       └── page.tsx       # → contents/feedback-report를 호출할 뿐
│
├── components/
│   ├── contents/           # 페이지 전체 표시 (hooks 있음)
│   │   ├── interview-screen/
│   │   │   ├── hooks/     # ✅ interview-screen 고유의 hooks
│   │   │   └── ...
│   │   └── feedback-report/
│   │       ├── hooks/     # ✅ feedback-report 고유의 hooks
│   │       └── ...
│   │
│   ├── features/           # 로직을 포함한 비즈니스 컴포넌트 (hooks 있음)
│   │   ├── engine1-viewer/
│   │   │   ├── hooks/     # ✅ engine1-viewer 고유의 hooks
│   │   │   └── ...
│   │   └── completion-modal/
│   │
│   └── shared/             # 순수 UI 컴포넌트 (hooks 없음)
│       ├── brand-logos/
│       │   ├── service1/
│       │   ├── service2/
│       │   └── service4/   # ❌ hooks 디렉터리는 만들지 않는다
│       └── common-ui/
│
└── hooks/                  # 앱 전체에서 쓰는 공통 기능만
    ├── use-auth.hook.ts           # 인증 (전체에서 사용)
    └── use-media-query.hook.ts    # 미디어 쿼리 (전체에서 사용)
```

### 1.3 app 디렉터리의 책임

`app/`은 **URL 경로 제어만** 담당하며 표시 로직을 포함하지 않는다.

```typescript
// app/interview/[id]/page.tsx
// ✅ GOOD: 표시를 contents에 위임
import { InterviewScreen } from '@/components/contents/interview-screen';

export default function InterviewPage({ params }: { params: { id: string } }) {
  return <InterviewScreen interviewId={params.id} />;
}

// ❌ BAD: app 안에 표시 로직을 쓰지 않는다
export default function InterviewPage({ params }: Props) {
  const [data, setData] = useState(null);
  useEffect(() => { /* fetch data */ }, []);
  return <div>...</div>;  // NG
}
```

### 1.4 컴포넌트 분류

| 계층     | 책임                     | hooks    | API 요청 | 예                   |
| -------- | ------------------------ | -------- | ------------- | -------------------- |
| app      | URL 경로 제어만          | 없음     | 없음          | page.tsx, layout.tsx |
| contents | 페이지 전체 표시         | **있음** | 있음          | interview-screen     |
| features | 비즈니스 로직을 포함한 UI | **있음** | 있음          | engine1-viewer |
| shared   | 순수 UI (로직 없음) | **없음** | 없음          | brand-logo           |

### 1.5 hooks 배치 규칙

**원칙**: 영향 범위를 가두기 위해 hooks는 가능한 한 컴포넌트 바로 아래에 둔다

```
# 배치 기준

src/hooks/                → 앱 전체에서 쓰는 공통 기능 (인증, 미디어 쿼리 등)
컴포넌트/hooks/     → 그 컴포넌트에 관련된 기능
```

```typescript
// ✅ GOOD: 앱 전체에서 쓰는 공통 기능
src/hooks/use-auth.hook.ts           // 인증은 전체에서 사용
src/hooks/use-media-query.hook.ts    // 반응형 대응은 전체에서 사용

// ✅ GOOD: 컴포넌트 고유 기능은 컴포넌트 바로 아래에 배치
src/components/contents/interview-screen/hooks/use-voice-to-text.hook.ts
src/components/contents/interview-screen/hooks/use-screen-recording.hook.ts

// ❌ BAD: 특정 컴포넌트에서만 쓰는데 src/hooks/에 배치
src/hooks/use-interview-timer.hook.ts  // interview-screen에서만 사용
```

### 1.6 분류 판단 플로우차트

```
새 코드를 추가한다
    ↓
Q1. URL 라우팅 정의인가?
    → Yes: app/에 배치 (표시는 contents에 위임)
    → No: 다음으로
    ↓
Q2. 페이지 전체를 구성하는 컴포넌트인가?
    → Yes: contents/
    → No: 다음으로
    ↓
Q3. API 요청 등 비즈니스 로직을 포함하는가?
    → Yes: features/ (hooks 디렉터리 생성 가능)
    → No: shared/ (순수 UI, hooks 디렉터리 없음)
```

## 2. 파일 명명 규약

### 2.1 파일명 패턴

```
# 컴포넌트
component-name.tsx           # 메인 컴포넌트
component-name.stories.tsx   # Storybook
component-name.test.tsx      # 컴포넌트 테스트 (optional)

# Hooks
use-feature-name.hook.ts     # Hook 구현
use-feature-name.hook.test.ts # Hook 테스트 (MANDATORY)

# 유틸리티
helper-name.ts               # 헬퍼 함수
helper-name.test.ts          # 헬퍼 테스트

# 타입 정의
types.ts                     # 로컬 타입 정의
index.ts                     # 공개 타입 정의
```

### 2.2 금지 패턴

```bash
# NG: camelCase
componentName.tsx
useFeature.hook.ts

# NG: PascalCase directories
ComponentName/
Hooks/

# NG: 접미사 없음
use-feature.ts  # .hook.ts가 필요

# OK: kebab-case throughout
component-name/
use-feature.hook.ts
```

## 3. TypeScript 규약

### 3.1 타입 정의 패턴

```typescript
// Props 정의: interface를 사용
interface ComponentNameProps {
  // 필수 props를 먼저
  value: string;
  onChange: (value: string) => void;

  // 선택 props는 뒤에
  size?: 'small' | 'medium' | 'large';
  isDisabled?: boolean;

  // ReactNode 계열은 마지막에
  children?: ReactNode;
  className?: string;
}

// Union types: type을 사용
type ButtonVariant = 'primary' | 'secondary' | 'danger';
type Size = 'small' | 'medium' | 'large';

// 복잡한 타입: type을 사용
type FormState = {
  values: Record<string, unknown>;
  errors: Record<string, string>;
  touched: Record<string, boolean>;
};
```

### 3.2 Import 규약

```typescript
// 1. React/Next.js
import { useState, useCallback, type ReactNode } from 'react';
import { useRouter } from 'next/navigation';

// 2. External libraries
import { clsx } from 'clsx';
import { useAtom } from 'jotai';

// 3. Internal absolute imports (@/)
import { Button } from '@company1-inc/component-ui';
import { useFormManager } from '@/hooks/use-form-manager.hook';

// 4. Relative imports
import { SubComponent } from './components/sub-component';
import { useLocalHook } from './hooks/use-local.hook';
import type { LocalType } from './types';
```

### 3.3 Explicit Type Imports

```typescript
// OK: type import
import type { ReactNode, ComponentPropsWithoutRef } from 'react';
import type { NextRequest } from 'next/server';

// OK: combined import
import { useState, type Dispatch, type SetStateAction } from 'react';

// NG: implicit type import
import { ReactNode } from 'react';
```

## 4. React 컴포넌트 규약

### 4.1 함수 컴포넌트 정의

```typescript
// 권장: function 선언
export function ComponentName({ value, onChange, size = 'medium' }: ComponentNameProps) {
  return (
    <div className="...">
      {/* content */}
    </div>
  );
}

// 허용: 화살표 함수 (forwardRef 사용 시)
export const ComponentName = forwardRef<HTMLDivElement, ComponentNameProps>(
  function ComponentName({ value, onChange }, ref) {
    return <div ref={ref}>{/* content */}</div>;
  }
);
```

### 4.2 Props Destructuring

```typescript
// OK: 기본값이 있는 destructuring
function Button({ variant = 'primary', size = 'medium', isDisabled = false, children, ...rest }: ButtonProps) {
  // ...
}

// NG: props 객체를 그대로 사용
function Button(props: ButtonProps) {
  const variant = props.variant || 'primary'; // NG
}
```

### 4.3 조건부 렌더링

```typescript
// OK: 조기 반환
function Component({ isLoading, data }: Props) {
  if (isLoading) {
    return <Loading />;
  }

  if (!data) {
    return <Empty />;
  }

  return <Content data={data} />;
}

// OK: 논리 AND 연산자 (단순한 조건)
function Component({ showIcon, children }: Props) {
  return (
    <div>
      {showIcon && <Icon name="check" />}
      {children}
    </div>
  );
}

// OK: 삼항 연산자 (양자택일)
function Component({ isActive }: Props) {
  return (
    <div className={isActive ? 'bg-blue-500' : 'bg-gray-200'}>
      {isActive ? 'Active' : 'Inactive'}
    </div>
  );
}
```

## 5. Hooks 규약

### 5.1 Custom Hook 구조

```typescript
// use-feature-name.hook.ts
import { useState, useCallback, useEffect } from 'react';

interface UseFeatureNameOptions {
  initialValue?: string;
  onSuccess?: () => void;
}

interface UseFeatureNameReturn {
  value: string;
  setValue: (value: string) => void;
  isLoading: boolean;
  error: Error | null;
  reset: () => void;
}

export function useFeatureName(options: UseFeatureNameOptions = {}): UseFeatureNameReturn {
  const { initialValue = '', onSuccess } = options;

  const [value, setValue] = useState(initialValue);
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<Error | null>(null);

  const reset = useCallback(() => {
    setValue(initialValue);
    setError(null);
  }, [initialValue]);

  return {
    value,
    setValue,
    isLoading,
    error,
    reset,
  };
}
```

### 5.2 Hook 테스트 (필수)

```typescript
// use-feature-name.hook.test.ts
import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { renderHook, act, waitFor } from '@testing-library/react';
import { useFeatureName } from './use-feature-name.hook';

describe('useFeatureName', () => {
  beforeEach(() => {
    vi.useFakeTimers();
  });

  afterEach(() => {
    vi.useRealTimers();
    vi.clearAllMocks();
  });

  describe('initialization', () => {
    it('should initialize with default values', () => {
      const { result } = renderHook(() => useFeatureName());

      expect(result.current.value).toBe('');
      expect(result.current.isLoading).toBe(false);
      expect(result.current.error).toBeNull();
    });

    it('should accept initial value from options', () => {
      const { result } = renderHook(() => useFeatureName({ initialValue: 'test' }));

      expect(result.current.value).toBe('test');
    });
  });

  describe('setValue', () => {
    it('should update value', () => {
      const { result } = renderHook(() => useFeatureName());

      act(() => {
        result.current.setValue('new value');
      });

      expect(result.current.value).toBe('new value');
    });
  });

  describe('reset', () => {
    it('should reset to initial value', () => {
      const { result } = renderHook(() => useFeatureName({ initialValue: 'initial' }));

      act(() => {
        result.current.setValue('changed');
      });
      expect(result.current.value).toBe('changed');

      act(() => {
        result.current.reset();
      });
      expect(result.current.value).toBe('initial');
    });
  });
});
```

## 6. Styling 규약

### 6.1 Tailwind CSS 사용

```typescript
// OK: Tailwind CSS classes
function Component({ isActive }: Props) {
  return (
    <div
      className={clsx(
        'flex items-center gap-2 rounded-lg p-4',
        'transition-colors duration-200',
        isActive ? 'bg-interactive01 text-textOnColor' : 'bg-uiBackground01 text-text01'
      )}
    >
      {/* content */}
    </div>
  );
}

// OK: 디자인 토큰 사용
<div className="bg-uiBackground01 text-text01 border-uiBorder01" />

// NG: inline styles (특별한 이유가 없는 한)
<div style={{ backgroundColor: '#fff' }} />

// NG: CSS modules (이 프로젝트에서는 사용하지 않음)
import styles from './component.module.css';
```

### 6.2 clsx 패턴

company1-component에 부품이 없는 요소(레이아웃용 래퍼 등)에 사용한다. 버튼이나 입력란을 clsx로 조립하지 않는다([lessons-learned.md](lessons-learned.md)「company1-component를 우선한다」). 글자는 `typography-*`, 색은 디자인 토큰 클래스를 사용한다([figma-to-code.md](figma-to-code.md)).

```typescript
import { clsx } from 'clsx';

const cardClasses = clsx(
  // 기본 스타일
  'flex flex-col gap-2 rounded-lg border',

  // 변형
  {
    'border-uiBorder01 bg-uiBackground01 text-text01': variant === 'default',
    'border-selectedUiBorder bg-selectedUi text-text01': variant === 'selected',
    'border-supportError bg-uiBackgroundError text-text01': variant === 'error',
  },

  // 크기
  {
    'p-3 typography-body13regular': size === 'small',
    'p-4 typography-body14regular': size === 'medium',
    'p-6 typography-body16regular': size === 'large',
  },

  // 상태
  isDisabled && 'opacity-50 cursor-not-allowed',

  // 커스텀 클래스
  className,
);
```

## 7. Storybook 규약

### 7.1 Story 구조

```typescript
import type { Meta, StoryObj } from '@storybook/react';
import { fn } from '@storybook/test';
import { ComponentName } from './component-name';

const meta: Meta<typeof ComponentName> = {
  title: 'Features/ComponentName',
  component: ComponentName,
  tags: ['autodocs'],
  parameters: {
    layout: 'centered',
    docs: {
      description: {
        component: '컴포넌트 설명문',
      },
    },
  },
  args: {
    onClick: fn(),
  },
  argTypes: {
    variant: {
      control: 'select',
      options: ['primary', 'secondary', 'danger'],
      description: '버튼의 변형',
      table: {
        defaultValue: { summary: 'primary' },
      },
    },
    size: {
      control: 'radio',
      options: ['small', 'medium', 'large'],
    },
    isDisabled: {
      control: 'boolean',
    },
  },
};

export default meta;
type Story = StoryObj<typeof ComponentName>;
```

### 7.2 Story 패턴

```typescript
// 기본 스토리
export const Default: Story = {
  args: {
    children: 'Button',
  },
};

// 변형 쇼케이스
export const Variants: Story = {
  render: () => (
    <div className="flex gap-4">
      <ComponentName variant="primary">Primary</ComponentName>
      <ComponentName variant="secondary">Secondary</ComponentName>
      <ComponentName variant="danger">Danger</ComponentName>
    </div>
  ),
};

// 인터랙티브
export const Interactive: Story = {
  args: {
    children: 'Click me',
  },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getByRole('button'));
  },
};
```

## 8. 에러 처리 규약

### 8.1 Try-Catch 패턴

```typescript
async function handleSubmit() {
  setIsLoading(true);
  setError(null);

  try {
    const result = await submitData(formData);
    onSuccess?.(result);
  } catch (err) {
    const message = err instanceof Error ? err.message : 'Unknown error';
    setError(message);
    console.error('Submit failed:', err);
  } finally {
    setIsLoading(false);
  }
}
```

### 8.2 Error Boundary

```typescript
'use client';

import { Component, type ReactNode, type ErrorInfo } from 'react';

interface Props {
  children: ReactNode;
  fallback?: ReactNode;
}

interface State {
  hasError: boolean;
  error?: Error;
}

export class ErrorBoundary extends Component<Props, State> {
  state: State = { hasError: false };

  static getDerivedStateFromError(error: Error): State {
    return { hasError: true, error };
  }

  componentDidCatch(error: Error, errorInfo: ErrorInfo) {
    console.error('Error caught by boundary:', error, errorInfo);
  }

  render() {
    if (this.state.hasError) {
      return this.props.fallback ?? <div>Something went wrong</div>;
    }

    return this.props.children;
  }
}
```

## 9. 접근성 규약

### 9.1 필수 ARIA 속성

```typescript
// 버튼
<button
  type="button"
  aria-label="Close dialog"
  aria-pressed={isPressed}
  disabled={isDisabled}
>

// 입력 필드
<input
  id="email"
  type="email"
  aria-describedby="email-error"
  aria-invalid={hasError}
/>
{hasError && <span id="email-error" role="alert">{errorMessage}</span>}

// 모달
<div
  role="dialog"
  aria-modal="true"
  aria-labelledby="dialog-title"
  aria-describedby="dialog-description"
>
```

### 9.2 키보드 내비게이션

```typescript
function handleKeyDown(event: KeyboardEvent<HTMLDivElement>) {
  switch (event.key) {
    case 'Enter':
    case ' ':
      event.preventDefault();
      handleSelect();
      break;
    case 'Escape':
      handleClose();
      break;
    case 'ArrowDown':
      event.preventDefault();
      focusNext();
      break;
    case 'ArrowUp':
      event.preventDefault();
      focusPrevious();
      break;
  }
}
```

## 10. 성능 규약

### 10.1 메모이제이션

```typescript
// useMemo: 계산 비용이 높은 값
const sortedItems = useMemo(
  () => items.sort((a, b) => a.name.localeCompare(b.name)),
  [items]
);

// useCallback: 이벤트 핸들러 (자식 컴포넌트에 넘기는 경우)
const handleClick = useCallback((id: string) => {
  setSelectedId(id);
  onSelect?.(id);
}, [onSelect]);

// memo: 순수 컴포넌트 (부모가 자주 리렌더링하는 경우)
const ExpensiveList = memo(function ExpensiveList({ items }: Props) {
  return (
    <ul>
      {items.map((item) => (
        <li key={item.id}>{item.name}</li>
      ))}
    </ul>
  );
});
```

### 10.2 지연 로딩

```typescript
import dynamic from 'next/dynamic';

// 무거운 컴포넌트의 지연 로딩
const VirtualHumanViewer = dynamic(
  () => import('./engine1-viewer').then((mod) => mod.VirtualHumanViewer),
  {
    loading: () => <Loading />,
    ssr: false, // 클라이언트 사이드 전용
  }
);
```

## 관련 문서

- [SKILL.md](SKILL.md) - 스킬 개요
- [component-guidelines.md](component-guidelines.md) - company1 컴포넌트 라이브러리
- [testing.md](testing.md) - Hook 테스트 설계·테스트 전략
