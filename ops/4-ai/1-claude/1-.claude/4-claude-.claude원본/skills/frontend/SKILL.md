---
name: frontend-component-design
description: React/Next.js コンポーネント設計ガイドライン。新規コンポーネント作成、ファイル構造設計、Props定義、命名規則の適用時に自動的に使用。フロントエンド開発、UIコンポーネント実装、Reactパターンに関する質問で発動。Figma から実装するとき（Figma の URL を渡されたとき、Figma MCP を使うとき、Dev Mode のコードを見るときを含む）にも発動。
allowed-tools: Read, Grep, Glob, Bash(npm:*)
---

# Frontend Component Design Skill

このSkillは、`ilink`（company-web）におけるReact/Next.jsコンポーネントの設計・実装ガイドラインを提供します。

> **前提: Tailwind CSS v4 と jsontyper-component v2 を使う company-web 向けです。** Tailwind CSS v3 のプロジェクトにコピーして使わないでください。設定の読み込み方やクラス名（角丸など）が違います。

## Quick Start

1. コンポーネントの種類（contents/features/shared）を決定
2. 適切なディレクトリ構造でファイルを作成
3. Props interfaceを定義
4. Storybook story を作成
5. 必要に応じてhookとテストを追加

## アーキテクチャ概要

このプロジェクトは**コンポーネント駆動開発**を採用し、各コンポーネントの**疎結合**を重視しています。
共通化は極力排除し、影響範囲を明確にする設計です。

### ディレクトリ構造

```
src/
├── app/              # URLパス制御のみ（表示ロジックを含まない）
├── components/
│   ├── contents/     # ページ全体の表示コンポーネント（hooks あり）
│   ├── features/     # ロジックを含むビジネスコンポーネント（hooks あり）
│   └── shared/       # 純粋なUIコンポーネント（hooks なし）
└── hooks/            # アプリ全体で使う共通機能（認証、メディアクエリ等）
```

### app ディレクトリの役割

`app/` はNext.js App RouterによるURLパス制御のみを担当します。

```typescript
// app/interview/[id]/page.tsx
// URLパス制御のみ - 表示ロジックはcontentsに委譲
import { InterviewScreen } from '@/components/contents/interview-screen';

export default function InterviewPage({ params }: { params: { id: string } }) {
  return <InterviewScreen interviewId={params.id} />;
}
```

### コンポーネント階層

| 階層     | 役割                            | hooks    | 例                                     |
| -------- | ------------------------------- | -------- | -------------------------------------- |
| contents | 1ページ全体の表示を構成         | あり     | interview-screen, feedback-report      |
| features | APIリクエスト等のロジックを含む | あり     | virtual-human-viewer, completion-modal |
| shared   | 純粋なUI（ロジックなし）        | **なし** | brand-logo, button-wrapper             |

### hooks の配置ルール

```
# 影響範囲を明確にするための設計原則

src/hooks/              # アプリ全体で使う共通機能のみ
├── use-auth.hook.ts           # 認証（全体で使用）
└── use-media-query.hook.ts    # メディアクエリ（全体で使用）

src/components/contents/interview-screen/hooks/   # interview-screen固有
├── use-voice-to-text.hook.ts
└── use-screen-recording.hook.ts

src/components/features/virtual-human-viewer/hooks/  # virtual-human-viewer固有
└── use-vrm-animation.hook.ts

# shared/ には hooks ディレクトリを作成しない
src/components/shared/brand-logo/   # UIのみ、hooksなし
└── brand-logo.tsx
```

**影響範囲の閉じ込め**: 特定コンポーネントに関連するhooksは、そのコンポーネント直下に配置して影響範囲を明確化

### 選択基準フローチャート

```
新しいコンポーネントを作成する
    ↓
Q1. URLパスのルーティングか？
    → Yes: app/ に配置（表示はcontentsに委譲）
    → No: 次へ
    ↓
Q2. ページ全体を構成するか？
    → Yes: contents/
    → No: 次へ
    ↓
Q3. APIリクエスト等のビジネスロジックを含むか？
    → Yes: features/ （hooksディレクトリ作成可）
    → No: shared/ （純粋なUI、hooksなし）
```

## ファイル構造パターン

### contents / features コンポーネント（hooks あり）

```
component-name/
├── index.ts                    # Export barrel
├── component-name.tsx          # Main component
├── component-name.stories.tsx  # Storybook stories
└── hooks/                      # コンポーネント固有のhooks
    ├── use-*.hook.ts           # Hook implementation
    └── use-*.hook.test.ts      # Hook tests (MANDATORY)
```

### shared コンポーネント（hooks なし）

```
component-name/
├── index.ts                    # Export barrel
├── component-name.tsx          # Main component（純粋なUI）
└── component-name.stories.tsx  # Storybook stories
# ❌ hooks/ ディレクトリは作成しない
```

### 複雑なコンポーネント（contents / features のみ）

```
component-name/
├── index.ts
├── component-name.tsx
├── component-name.stories.tsx
├── components/                 # Sub-components
│   ├── sub-component/
│   │   ├── index.ts
│   │   └── sub-component.tsx
├── hooks/                      # コンポーネント固有のhooks
│   ├── use-feature.hook.ts
│   └── use-feature.hook.test.ts
├── types/
│   └── index.ts               # Shared types
└── utils/
    └── helpers.ts             # Helper functions
```

コンポーネントの外（`../utils/` を含む）から参照される関数は `src/utils/` に置く（[utils/README.md](/services/company-web/src/utils/README.md)）。

## 命名規則

### ファイル名

- **kebab-case**: すべてのファイルとディレクトリ
- **接尾辞パターン**:
  - `.tsx` - Reactコンポーネント
  - `.hook.ts` - Custom hooks
  - `.hook.test.ts` - Hook tests
  - `.stories.tsx` - Storybook stories
  - `.test.ts` / `.spec.ts` - Unit tests

### コンポーネント名

- **PascalCase**: `InterviewScreen`, `FeedbackReport`
- **ファイル名との一致**: `interview-screen.tsx` → `InterviewScreen`

### Props命名

```typescript
// Interface定義
interface ComponentNameProps {
  // Required props first
  value: string;
  onChange: (value: string) => void;

  // Optional props with defaults documented
  /** @default 'medium' */
  size?: 'small' | 'medium' | 'large';
  isDisabled?: boolean;
  className?: string;
}
```

### 変数・関数命名

| 種類           | パターン                   | 例                                      |
| -------------- | -------------------------- | --------------------------------------- |
| Boolean        | `is/has/should/can` prefix | `isLoading`, `hasError`, `shouldRender` |
| Event handlers | `handle[Event]`            | `handleClick`, `handleSubmit`           |
| Callbacks      | `on[Event]`                | `onClick`, `onSubmit`                   |
| Custom hooks   | `use[Feature]`             | `useFormManager`, `useVoiceToText`      |
| Constants      | UPPER_SNAKE_CASE           | `MAX_RETRY_COUNT`, `API_BASE_URL`       |

## Props設計パターン

### 基本パターン

```typescript
import type { ReactNode, ComponentPropsWithoutRef } from 'react';

interface ButtonProps extends ComponentPropsWithoutRef<'button'> {
  variant?: 'primary' | 'secondary' | 'danger';
  size?: 'small' | 'medium' | 'large';
  isLoading?: boolean;
  leftIcon?: ReactNode;
  rightIcon?: ReactNode;
  children: ReactNode;
}
```

### Compound Component パターン

```typescript
interface ModalProps {
  isOpen: boolean;
  onClose: () => void;
  children: ReactNode;
}

interface ModalHeaderProps {
  children: ReactNode;
}

// Usage
<Modal isOpen={isOpen} onClose={handleClose}>
  <Modal.Header>Title</Modal.Header>
  <Modal.Body>Content</Modal.Body>
  <Modal.Footer>Actions</Modal.Footer>
</Modal>
```

### Polymorphic Component パターン

```typescript
interface ButtonProps<T extends React.ElementType = 'button'> {
  as?: T;
  children: ReactNode;
}

// Usage
<Button as="a" href="/link">Link Button</Button>
<Button as={Link} to="/page">Next Link</Button>
```

## Hooks設計ルール

### 必須ルール

1. **hook の state の遷移と副作用にはテストを書く** (`*.hook.test.ts`)。引数から値を作るだけの計算は関数に切り出し、node でテストする
2. **単一責任**: 1つのhookは1つの機能のみ
3. **型安全**: 戻り値の型を明示的に定義

### 命名パターン

```typescript
// use-[機能].hook.ts
export function useFormManager(): UseFormManagerReturn {
  // ...
}

// 戻り値の型を明示
interface UseFormManagerReturn {
  values: FormValues;
  errors: FormErrors;
  handleChange: (field: string, value: unknown) => void;
  handleSubmit: () => Promise<void>;
  isSubmitting: boolean;
}
```

### テスト

何をテストするか・書き方・書かないテスト・実行のしかたは [testing.md](testing.md) に従う。テストを書く前に必ず読む。

## Storybook設計

### 基本テンプレート

```typescript
import type { Meta, StoryObj } from '@storybook/nextjs-vite';
import { ComponentName } from './component-name';

const meta: Meta<typeof ComponentName> = {
  title: 'Contents/ComponentName', // または Features/, Shared/
  component: ComponentName,
  tags: ['autodocs'],
  parameters: {
    layout: 'centered', // または 'fullscreen', 'padded'
  },
  argTypes: {
    variant: {
      control: 'select',
      options: ['primary', 'secondary'],
    },
  },
};

export default meta;
type Story = StoryObj<typeof ComponentName>;

export const Default: Story = {
  args: {
    children: 'Button Text',
  },
};

export const WithVariants: Story = {
  render: () => (
    <div className="flex gap-4">
      <ComponentName variant="primary">Primary</ComponentName>
      <ComponentName variant="secondary">Secondary</ComponentName>
    </div>
  ),
};
```

### Jotai State付きStory

```typescript
import { withJotai } from '@alexgorbatchev/storybook-addon-jotai';
import { myAtom } from '@/atoms/my-atom';

export const WithState: Story = {
  decorators: [withJotai([[myAtom, initialValue]])],
  // ...
};
```

## 詳細ガイドライン

詳細な規約とパターンについては以下を参照:

- [conventions.md](conventions.md) - 完全な規約リスト
- [component-guidelines.md](component-guidelines.md) - Jsontyperコンポーネントライブラリ
- [testing.md](testing.md) - テスト設計ガイドライン（テストを書く前に必ず確認）
- [figma-to-code.md](figma-to-code.md) - Figma（Figma MCP の出力・Dev Mode のコード）から jsontyper のクラス・props への読み替え（Figma から実装するときに必ず確認）
- [review-comments.md](review-comments.md) - レビュー指摘事項の蓄積（実装時に必ず確認）

## Examples

### 新規コンポーネント作成時

```bash
# 1. ディレクトリ作成
mkdir -p src/components/features/my-feature

# 2. ファイル作成
touch src/components/features/my-feature/{index.ts,my-feature.tsx,my-feature.stories.tsx}

# 3. hooks追加（必要な場合）
mkdir -p src/components/features/my-feature/hooks
touch src/components/features/my-feature/hooks/{use-my-feature.hook.ts,use-my-feature.hook.test.ts}
```

### コンポーネント実装チェックリスト

- [ ] Props interfaceを定義
- [ ] デフォルト値をJSDocでドキュメント化
- [ ] index.tsでexport
- [ ] Storybook storyを作成
- [ ] hooksにはテストを作成（[testing.md](testing.md)）
- [ ] Tailwind CSSでスタイリング
- [ ] アクセシビリティ属性を追加
