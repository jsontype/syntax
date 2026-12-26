# Frontend Component Conventions

このドキュメントは、`wing`（company-web）におけるフロントエンド開発の詳細な規約を定義します。

## 1. ディレクトリ構造規約

### 1.1 アーキテクチャ原則

このプロジェクトは**コンポーネント駆動開発**を採用し、以下の原則に従います：

- **疎結合**: 各コンポーネントは独立して動作
- **共通化の抑制**: 影響範囲を明確にするため、過度な共通化を避ける
- **責務の分離**: app（ルーティング）とcomponents（表示）を明確に分離

### 1.2 ディレクトリ構造

```
src/
├── app/                    # URLパス制御のみ（表示ロジックなし）
│   ├── interview/[id]/
│   │   └── page.tsx       # → contents/interview-screen を呼び出すだけ
│   └── feedback-report/
│       └── page.tsx       # → contents/feedback-report を呼び出すだけ
│
├── components/
│   ├── contents/           # ページ全体の表示（hooks あり）
│   │   ├── interview-screen/
│   │   │   ├── hooks/     # ✅ interview-screen固有のhooks
│   │   │   └── ...
│   │   └── feedback-report/
│   │       ├── hooks/     # ✅ feedback-report固有のhooks
│   │       └── ...
│   │
│   ├── features/           # ロジックを含むビジネスコンポーネント（hooks あり）
│   │   ├── virtual-human-viewer/
│   │   │   ├── hooks/     # ✅ virtual-human-viewer固有のhooks
│   │   │   └── ...
│   │   └── completion-modal/
│   │
│   └── shared/             # 純粋なUIコンポーネント（hooks なし）
│       ├── brand-logos/
│       │   ├── partner-b/
│       │   ├── jobsite-a/
│       │   └── ucareer/   # ❌ hooksディレクトリは作成しない
│       └── common-ui/
│
└── hooks/                  # アプリ全体で使う共通機能のみ
    ├── use-auth.hook.ts           # 認証（全体で使用）
    └── use-media-query.hook.ts    # メディアクエリ（全体で使用）
```

### 1.3 app ディレクトリの責務

`app/` は**URLパス制御のみ**を担当し、表示ロジックを含みません。

```typescript
// app/interview/[id]/page.tsx
// ✅ GOOD: 表示をcontentsに委譲
import { InterviewScreen } from '@/components/contents/interview-screen';

export default function InterviewPage({ params }: { params: { id: string } }) {
  return <InterviewScreen interviewId={params.id} />;
}

// ❌ BAD: app内に表示ロジックを書かない
export default function InterviewPage({ params }: Props) {
  const [data, setData] = useState(null);
  useEffect(() => { /* fetch data */ }, []);
  return <div>...</div>;  // NG
}
```

### 1.4 コンポーネント分類

| 階層     | 責務                     | hooks    | APIリクエスト | 例                   |
| -------- | ------------------------ | -------- | ------------- | -------------------- |
| app      | URLパス制御のみ          | なし     | なし          | page.tsx, layout.tsx |
| contents | ページ全体の表示         | **あり** | あり          | interview-screen     |
| features | ビジネスロジックを含むUI | **あり** | あり          | virtual-human-viewer |
| shared   | 純粋なUI（ロジックなし） | **なし** | なし          | brand-logo           |

### 1.5 hooks 配置ルール

**原則**: 影響範囲を閉じ込めるため、hooksはできるだけコンポーネント直下に配置

```
# 配置基準

src/hooks/                → アプリ全体で使う共通機能（認証、メディアクエリ等）
コンポーネント/hooks/     → そのコンポーネントに関連する機能
```

```typescript
// ✅ GOOD: アプリ全体で使う共通機能
src/hooks/use-auth.hook.ts           // 認証は全体で使用
src/hooks/use-media-query.hook.ts    // レスポンシブ対応は全体で使用

// ✅ GOOD: コンポーネント固有の機能はコンポーネント直下に配置
src/components/contents/interview-screen/hooks/use-voice-to-text.hook.ts
src/components/contents/interview-screen/hooks/use-screen-recording.hook.ts

// ❌ BAD: 特定コンポーネントでしか使わないのに src/hooks/ に配置
src/hooks/use-interview-timer.hook.ts  // interview-screen でしか使わない
```

### 1.6 分類判断フローチャート

```
新しいコードを追加する
    ↓
Q1. URLルーティングの定義か？
    → Yes: app/ に配置（表示はcontentsに委譲）
    → No: 次へ
    ↓
Q2. ページ全体を構成するコンポーネントか？
    → Yes: contents/
    → No: 次へ
    ↓
Q3. APIリクエスト等のビジネスロジックを含むか？
    → Yes: features/ （hooksディレクトリ作成可）
    → No: shared/ （純粋なUI、hooksディレクトリなし）
```

## 2. ファイル命名規約

### 2.1 ファイル名パターン

```
# コンポーネント
component-name.tsx           # メインコンポーネント
component-name.stories.tsx   # Storybook
component-name.test.tsx      # コンポーネントテスト（optional）

# Hooks
use-feature-name.hook.ts     # Hook実装
use-feature-name.hook.test.ts # Hookテスト（MANDATORY）

# ユーティリティ
helper-name.ts               # ヘルパー関数
helper-name.test.ts          # ヘルパーテスト

# 型定義
types.ts                     # ローカル型定義
index.ts                     # 公開型定義
```

### 2.2 禁止パターン

```bash
# NG: camelCase
componentName.tsx
useFeature.hook.ts

# NG: PascalCase directories
ComponentName/
Hooks/

# NG: 接尾辞なし
use-feature.ts  # .hook.ts が必要

# OK: kebab-case throughout
component-name/
use-feature.hook.ts
```

## 3. TypeScript規約

### 3.1 型定義パターン

```typescript
// Props定義: interface を使用
interface ComponentNameProps {
  // 必須propsを先に
  value: string;
  onChange: (value: string) => void;

  // オプショナルpropsは後に
  size?: 'small' | 'medium' | 'large';
  isDisabled?: boolean;

  // ReactNode系は最後に
  children?: ReactNode;
  className?: string;
}

// Union types: type を使用
type ButtonVariant = 'primary' | 'secondary' | 'danger';
type Size = 'small' | 'medium' | 'large';

// 複雑な型: type を使用
type FormState = {
  values: Record<string, unknown>;
  errors: Record<string, string>;
  touched: Record<string, boolean>;
};
```

### 3.2 Import規約

```typescript
// 1. React/Next.js
import { useState, useCallback, type ReactNode } from 'react';
import { useRouter } from 'next/navigation';

// 2. External libraries
import { clsx } from 'clsx';
import { useAtom } from 'jotai';

// 3. Internal absolute imports (@/)
import { Button } from '@member-3inc/component-ui';
import { useFormManager } from '@/hooks/use-form-manager.hook';

// 4. Relative imports (同一コンポーネント内のみ)
import { SubComponent } from './components/sub-component';
import { useLocalHook } from './hooks/use-local.hook';
import type { LocalType } from './types';
```

**重要: クロスコンポーネントインポートは必ず `@/` 絶対パスを使用する**

```typescript
// ✅ GOOD: 他のコンポーネントを参照する場合は @/ 絶対パス
import { AtsIntegration } from '@/components/features/ats-integration';
import { Drawer } from '@/components/shared/drawer';

// ❌ BAD: 親ディレクトリ遡り（../）で他コンポーネントを参照
import { AtsIntegration } from '../ats-integration';
import { Drawer } from '../../shared/drawer';

// ✅ OK: 同一コンポーネント内のサブモジュールは相対パス
import { useJob } from './hooks/use-job.hook';
import { FormField } from './components/form-field';
```

**ルール:**
- `./` — 同一コンポーネントディレクトリ内のファイル参照に使用
- `@/` — 異なるコンポーネント・ディレクトリへの参照に使用
- `../` — **使用禁止**（`@/`絶対パスに置き換える）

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

## 4. Reactコンポーネント規約

### 4.1 関数コンポーネント定義

```typescript
// 推奨: function宣言
export function ComponentName({ value, onChange, size = 'medium' }: ComponentNameProps) {
  return (
    <div className="...">
      {/* content */}
    </div>
  );
}

// 許可: アロー関数（forwardRef使用時）
export const ComponentName = forwardRef<HTMLDivElement, ComponentNameProps>(
  function ComponentName({ value, onChange }, ref) {
    return <div ref={ref}>{/* content */}</div>;
  }
);
```

### 4.2 Props Destructuring

```typescript
// OK: デフォルト値付きdestructuring
function Button({ variant = 'primary', size = 'medium', isDisabled = false, children, ...rest }: ButtonProps) {
  // ...
}

// NG: propsオブジェクトそのまま使用
function Button(props: ButtonProps) {
  const variant = props.variant || 'primary'; // NG
}
```

### 4.3 条件付きレンダリング

```typescript
// OK: 早期リターン
function Component({ isLoading, data }: Props) {
  if (isLoading) {
    return <Loading />;
  }

  if (!data) {
    return <Empty />;
  }

  return <Content data={data} />;
}

// OK: 論理AND演算子（単純な条件）
function Component({ showIcon, children }: Props) {
  return (
    <div>
      {showIcon && <Icon name="check" />}
      {children}
    </div>
  );
}

// OK: 三項演算子（二択）
function Component({ isActive }: Props) {
  return (
    <div className={isActive ? 'bg-blue-500' : 'bg-gray-200'}>
      {isActive ? 'Active' : 'Inactive'}
    </div>
  );
}
```

## 5. Hooks規約

### 5.1 Custom Hook構造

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

### 5.2 Hook テスト（必須）

```typescript
// use-feature-name.hook.test.ts
import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { renderHook, act, waitFor } from '@member-5library/react';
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

## 6. Styling規約

### 6.1 jsontyper-component 必須利用ルール

**ネイティブHTML要素を直接使用せず、必ずjsontyper-componentの対応コンポーネントを使用する。**

```typescript
// NG: ネイティブ要素 + Tailwindでスタイリング
<input
  type="date"
  value={date}
  onChange={handleChange}
  className="border-uiBorder02 focus:border-activeInput h-10 w-full rounded border px-3 text-base outline-none"
/>

// OK: jsontyper-component を使用（Tailwindスタイリング不要）
<TextInput type="date" size="large" value={date} onChange={handleChange} />

// NG: ネイティブbutton + Tailwind
<button className="rounded bg-interactive01 px-4 py-2 text-textOnColor" onClick={handleClick}>
  送信
</button>

// OK: jsontyper-component を使用
<Button variant="fill" size="medium" onClick={handleClick}>送信</Button>
```

**対応表:**
- `<input type="text|date|time|number|email">` → `TextInput` (type propで指定)
- `<input type="password">` → `PasswordInput`
- `<input type="file">` → `FileInput`
- `<input type="checkbox">` → `Checkbox`
- `<input type="radio">` → `Radio`
- `<button>` → `Button` / `IconButton`
- `<textarea>` → `TextArea`
- `<select>` → `Select`
- `<h1>`〜`<h5>` → `Heading` (level propで指定)

### 6.2 Tailwind CSS使用

Tailwind CSSはjsontyper-componentで対応できないレイアウトやラッパー要素のスタイリングに使用する。

```typescript
// OK: レイアウト用のラッパー要素にTailwindを使用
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

// OK: デザイントークン使用
<div className="bg-uiBackground01 text-text01 border-uiBorder01" />

// NG: inline styles（特別な理由がない限り）
<div style={{ backgroundColor: '#fff' }} />

// NG: CSS modules（このプロジェクトでは不使用）
import styles from './component.module.css';
```

### 6.2 clsx パターン

jsontyper-component に部品がない要素（レイアウト用のラッパーなど）に使う。ボタンや入力欄を clsx で組まない（6.1）。文字は `typography-*`、色はデザイントークンのクラスを使う（[figma-to-code.md](figma-to-code.md)）。

```typescript
import { clsx } from 'clsx';

const cardClasses = clsx(
  // 基本スタイル
  'flex flex-col gap-2 rounded-lg border',

  // バリアント
  {
    'border-uiBorder01 bg-uiBackground01 text-text01': variant === 'default',
    'border-selectedUiBorder bg-selectedUi text-text01': variant === 'selected',
    'border-supportError bg-uiBackgroundError text-text01': variant === 'error',
  },

  // サイズ
  {
    'p-3 typography-body13regular': size === 'small',
    'p-4 typography-body14regular': size === 'medium',
    'p-6 typography-body16regular': size === 'large',
  },

  // 状態
  isDisabled && 'opacity-50 cursor-not-allowed',

  // カスタムクラス
  className,
);
```

## 7. Storybook規約

### 7.1 Story構造

```typescript
import type { Meta, StoryObj } from '@storybook/nextjs-vite';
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
        component: 'コンポーネントの説明文',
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
      description: 'ボタンのバリアント',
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

### 7.2 Story パターン

```typescript
// 基本ストーリー
export const Default: Story = {
  args: {
    children: 'Button',
  },
};

// バリアントショーケース
export const Variants: Story = {
  render: () => (
    <div className="flex gap-4">
      <ComponentName variant="primary">Primary</ComponentName>
      <ComponentName variant="secondary">Secondary</ComponentName>
      <ComponentName variant="danger">Danger</ComponentName>
    </div>
  ),
};

// インタラクティブ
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

## 8. エラーハンドリング規約

### 8.1 Try-Catch パターン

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

## 9. アクセシビリティ規約

### 9.1 必須ARIA属性

```typescript
// ボタン
<button
  type="button"
  aria-label="Close dialog"
  aria-pressed={isPressed}
  disabled={isDisabled}
>

// 入力フィールド
<input
  id="email"
  type="email"
  aria-describedby="email-error"
  aria-invalid={hasError}
/>
{hasError && <span id="email-error" role="alert">{errorMessage}</span>}

// モーダル
<div
  role="dialog"
  aria-modal="true"
  aria-labelledby="dialog-title"
  aria-describedby="dialog-description"
>
```

### 9.2 キーボードナビゲーション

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

## 10. データフェッチ規約

### 10.1 サーバーサイドprefetch

pageコンポーネント（サーバーコンポーネント）で初期表示に必要なデータをprefetchし、`initialData` propsとしてcontentsコンポーネントに渡す。`libs/*.server.ts` の共有関数を使ってPrisma直接クエリを実行する。

```typescript
// app/page.tsx — サーバーコンポーネントでprefetch + initialData渡し
import { getServerSession } from '@/libs/auth.server';
import { getJobs } from '@/libs/jobs.server';
import { JobList } from '@/components/contents/job-list';

export default async function Page() {
  const session = await getServerSession();
  const jobs = await getJobs(session.companyCode);

  return <JobList initialData={jobs} />;
}
```

```typescript
// app/(entry)/jobs/[jobCode]/dashboard/agenda/page.tsx — params付きの例
import { getServerSession } from '@/libs/auth.server';
import { getInterviewConfig } from '@/libs/interview-config.server';
import { Agenda } from '@/components/contents/agenda';

interface AgendaPageProps {
  params: Promise<{ jobCode: string }>;
}

export default async function AgendaPage({ params }: AgendaPageProps) {
  const { jobCode } = await params;
  const session = await getServerSession();
  const interviewConfig = await getInterviewConfig(session.companyCode, jobCode);

  return <Agenda companyCode={session.companyCode} jobCode={jobCode} initialData={interviewConfig} />;
}
```

**ルール:**
- pageコンポーネントは `libs/*.server.ts` の共有関数を呼び出してデータ取得
- 取得したデータを `initialData` props としてcontentsコンポーネントに渡す
- pageコンポーネント内に Prisma クエリを直接書かない（共有関数に切り出す）

### 10.2 React Query の initialData 設定

contentsコンポーネントはpropsで受け取った `initialData` をフックに渡し、フック内の `useQuery` で `initialData` を設定する。

```typescript
// contents/job-list/hooks/use-job.hook.ts
interface UseJobParams {
  companyCode: string;
  initialData?: Job[];
}

export const useJob = ({ companyCode, initialData }: UseJobParams) => {
  const queryClient = useQueryClient();

  const { data: jobs = [], isLoading, error } = useQuery<Job[]>({
    queryKey: QUERY_KEY_JOBS(companyCode),
    initialData,
    queryFn: async () => {
      const response = await fetch(`/api/companies/${companyCode}/jobs`);
      if (!response.ok) throw new Error('募集一覧の取得に失敗しました');
      return response.json();
    },
    enabled: !!companyCode,
  });

  // ...mutations
};
```

**ルール:**
- contentsコンポーネントは `initialData` を props で受け取り、フックに渡す
- フック内の `useQuery` で `initialData` を設定する
- `initialData` は optional とし、クライアントナビゲーション時はフォールバックの `queryFn` で取得
- `initialDataUpdatedAt` を設定する場合は `initialData` 内のタイムスタンプ（`updatedAt` 等）から純粋に導出する（`Date.now()` はサーバーコンポーネントのpurity ruleに違反するため使用禁止）

### 10.3 React Query グローバル設定

```typescript
// app/providers.tsx
const [queryClient] = useState(
  () =>
    new QueryClient({
      defaultOptions: {
        queries: {
          staleTime: 7 * 24 * 60 * 60 * 1000, // 1週間
          gcTime: 7 * 24 * 60 * 60 * 1000, // 1週間
          refetchOnWindowFocus: false, // ウィンドウフォーカス時の再取得を無効化
        },
      },
    }),
);
```

**ルール:**
- `staleTime: 1週間`, `gcTime: 1週間`, `refetchOnWindowFocus: false` がグローバルデフォルト
- mutation成功時は `queryClient.invalidateQueries` でキャッシュ無効化
- Query Keys は `src/types/` にリソース型と一緒に定義（例: `src/types/agenda.ts` の `QUERY_KEYS`）

## 11. パフォーマンス規約

### 11.1 メモ化

```typescript
// useMemo: 計算コストの高い値
const sortedItems = useMemo(
  () => items.sort((a, b) => a.name.localeCompare(b.name)),
  [items]
);

// useCallback: イベントハンドラ（子コンポーネントに渡す場合）
const handleClick = useCallback((id: string) => {
  setSelectedId(id);
  onSelect?.(id);
}, [onSelect]);

// memo: 純粋コンポーネント（頻繁に親が再レンダリングする場合）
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

### 11.2 遅延読み込み

```typescript
import dynamic from 'next/dynamic';

// 重いコンポーネントの遅延読み込み
const VirtualHumanViewer = dynamic(
  () => import('./virtual-human-viewer').then((mod) => mod.VirtualHumanViewer),
  {
    loading: () => <Loading />,
    ssr: false, // クライアントサイドのみ
  }
);
```

## 12. Lint・フォーマット規約

### 12.1 ESLint設定

プロジェクトはESLint 9 (flat config) を使用。以下のルールセットが適用される：

- **nextVitals** — Next.js Core Web Vitals
- **nextTs** — Next.js TypeScript
- **eslintConfigPrettier** — Prettier競合ルールの無効化
- **pluginPrettierRecommended** — PrettierをESLintルールとして実行
- **storybook/flat/recommended** — Storybook

### 12.2 Prettier設定

```json
{
  "printWidth": 120,
  "tabWidth": 2,
  "useTabs": false,
  "semi": true,
  "singleQuote": true,
  "trailingComma": "all",
  "bracketSpacing": true,
  "plugins": ["prettier-plugin-tailwindcss"]
}
```

**重要ルール:**
- **printWidth: 120** — 1行は120文字以内に収める
- **singleQuote** — 文字列はシングルクォート
- **trailingComma: 'all'** — 末尾カンマ必須
- **prettier-plugin-tailwindcss** — TailwindクラスはPrettierが自動ソート（手動で並び順を気にする必要なし）

### 12.3 Pre-commitフック (lefthook)

コミット時に `services/company-web/` 配下の `.ts/.tsx/.js/.jsx` ファイルに対して自動実行される：

1. `pnpm run lint -- --fix` — ESLint自動修正
2. `pnpm run format` — Prettier自動フォーマット

**コードを書く際の注意:**
- jsontyper-componentを使えば長いclassName文字列が不要になり、printWidth超過エラーを大幅に削減できる
- ネイティブHTML要素 + Tailwindの組み合わせはlintエラーの主要原因
- コミット前に `pnpm run lint` と `pnpm run format:check` で事前確認可能

### 12.4 実装時のチェックリスト

コード実装時は以下を必ず確認：

- [ ] ネイティブHTML要素ではなくjsontyper-componentを使用しているか
- [ ] `className`でjsontyper-componentのスタイルを上書きしていないか
- [ ] 1行が120文字以内に収まっているか
- [ ] シングルクォートを使用しているか
- [ ] 末尾カンマを付けているか
- [ ] `import type` で型のみのインポートを明示しているか

## 関連ドキュメント

- [SKILL.md](SKILL.md) - スキル概要
- [component-guidelines.md](component-guidelines.md) - Jsontyperコンポーネントライブラリ
- [review-comments.md](review-comments.md) - レビュー指摘事項の蓄積（実装時に必ず確認）
- [testing.md](testing.md) - テスト戦略
