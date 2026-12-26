# Jsontyper Component Guidelines

このドキュメントでは、Jsontyperコンポーネントライブラリの使用方法とガイドラインについて説明します。

## パッケージ構成

Jsontyperコンポーネントライブラリは以下の4つのパッケージで構成されています：

| パッケージ                       | 説明                     | 参照元                        |
| -------------------------------- | ------------------------ | ----------------------------- |
| `@jsontyper-inc/component-ui`     | コンポーネントライブラリ | `/packages/component-ui/`     |
| `@jsontyper-inc/component-theme`  | テーマ関連の設定         | `/packages/component-theme/`  |
| `@jsontyper-inc/component-config` | Tailwind CSSの設定       | `/packages/component-config/` |
| `@jsontyper-inc/component-icons`  | アイコンコンポーネント   | `/packages/component-icons/`  |

## 利用可能なコンポーネント

### フォームコンポーネント

#### Button

**Props:**

- `size?: 'small' | 'medium' | 'large'` (default: 'medium')
- `variant?: 'fill' | 'fillDanger' | 'outline' | 'text'` (default: 'fill')
- `isSelected?: boolean` (default: false)
- `isDisabled?: boolean`
- `width?: CSSProperties['width']`
- `borderRadius?: CSSProperties['borderRadius']`
- `justifyContent?: 'start' | 'center'` (default: 'center')
- `before?: ReactNode` - ボタン前に表示する要素
- `after?: ReactNode` - ボタン後に表示する要素
- `elementAs?: ElementType` - ポリモーフィック要素指定

**使用例:**

```tsx
import { Button } from '@jsontyper-inc/component-ui';

<Button variant="fill" size="medium">送信</Button>
<Button elementAs="a" href="/link">リンクボタン</Button>
```

#### TextInput

**Props:**

- `size?: 'medium' | 'large'` (default: 'medium')
- `value: string` - 必須
- `isError?: boolean` (default: false)
- `onClickClearButton?: () => void` - クリアボタン表示・クリック処理
- `disabled?: boolean` (default: false)
- `type?: string` - HTML input type（`"text"`, `"date"`, `"time"`, `"number"`, `"email"`, `"password"` 等すべてのHTML5 input typeをサポート）
- その他HTMLInputElement属性（`Omit<InputHTMLAttributes<HTMLInputElement>, 'size' | 'className'>` に基づく）

**重要**: TextInputは `className` を受け付けない。スタイル調整は親要素のラッパーで行うこと。

**子コンポーネント:**

- `TextInput.HelperMessage` - 補足テキスト
- `TextInput.ErrorMessage` - エラーメッセージ（`isError={true}` 時のみ表示）

**使用例:**

```tsx
import { TextInput } from '@jsontyper-inc/component-ui';

// 通常のテキスト入力
<TextInput
  value={inputValue}
  onChange={(e) => setInputValue(e.target.value)}
  placeholder="入力してください"
  onClickClearButton={() => setInputValue('')}
/>;

// 日付入力 - ネイティブ <input type="date"> ではなく TextInput を使用
<TextInput
  type="date"
  size="large"
  value={dateValue}
  onChange={handleDateChange}
>
  <TextInput.HelperMessage>YYYY-MM-DD形式</TextInput.HelperMessage>
</TextInput>;

// 時間入力
<TextInput
  type="time"
  size="large"
  value={timeValue}
  onChange={handleTimeChange}
/>;

// 数値入力
<TextInput
  type="number"
  size="large"
  value={numberValue}
  onChange={handleNumberChange}
  min="0"
  max="100"
>
  <TextInput.HelperMessage>0〜100の数値を入力</TextInput.HelperMessage>
</TextInput>;
```

#### Select

**Props:**

- `size?: 'x-small' | 'small' | 'medium' | 'large'` (default: 'medium')
- `variant?: 'outline' | 'text'` (default: 'outline')
- `width?: CSSProperties['width']`
- `maxWidth?: CSSProperties['maxWidth']`
- `placeholder?: string`
- `placeholderIcon?: IconName`
- `selectedOption?: SelectOption | null`
- `optionListMaxHeight?: CSSProperties['height']`
- `isDisabled?: boolean` (default: false)
- `onChange?: (option: SelectOption | null) => void`

**使用例:**

```tsx
import { Select } from '@jsontyper-inc/component-ui';
import type { IconName } from '@jsontyper-inc/component-icons';

const options = [
  { id: '1', label: '選択肢A', value: 'A', icon: 'add' as IconName },
  { id: '2', label: '選択肢B', value: 'B', icon: 'check' as IconName },
];

<Select selectedOption={selectedOption} onChange={setSelectedOption} placeholder="選択してください">
  {options.map((option) => (
    <Select.Option key={option.id} option={option} />
  ))}
</Select>;
```

### レイアウトコンポーネント

#### Modal

**Props:**

- `width?: CSSProperties['width']` (default: 480)
- `height?: CSSProperties['height']`
- `isOpen: boolean` - 必須
- `onClose?: () => void`
- `portalTargetRef?: MutableRefObject<HTMLElement | null>`

**子コンポーネント:**

- `Modal.Header` - ヘッダー部分
- `Modal.Body` - ボディ部分
- `Modal.Footer` - フッター部分

**使用例:**

```tsx
import { Modal } from '@jsontyper-inc/component-ui';

<Modal isOpen={isModalOpen} onClose={() => setIsModalOpen(false)}>
  <Modal.Header>タイトル</Modal.Header>
  <Modal.Body>コンテンツ</Modal.Body>
  <Modal.Footer>
    <Button onClick={() => setIsModalOpen(false)}>閉じる</Button>
  </Modal.Footer>
</Modal>;
```

### その他のコンポーネント

以下のコンポーネントも利用可能です：

- **Avatar** - ユーザーアバター表示
- **Breadcrumb** - パンくずナビゲーション
- **Checkbox** - チェックボックス
- **Dropdown** - ドロップダウンメニュー
- **EvaluationStar** - 評価星表示
- **Heading** - 見出し
- **Icon** - アイコン表示
- **IconButton** - アイコンボタン
- **Loading** - ローディング表示
- **NotificationInline** - インライン通知
- **Pagination** - ページネーション
- **Radio** - ラジオボタン
- **Search** - 検索入力
- **Tab** - タブ
- **Table** - テーブル
- **Tag** - タグ
- **TextArea** - テキストエリア
- **Toast** - トースト通知
- **Toggle** - トグルスイッチ
- **Tooltip** - ツールチップ
- **Typography** - タイポグラフィ

## アイコンシステム

### 利用可能なアイコン

100種類以上のアイコンが利用可能です。主なカテゴリ：

**ナビゲーション系:**
`add`, `close`, `angle-down`, `angle-up`, `arrow-left`, `arrow-right`, `caret-down`, `caret-right`

**ユーザー系:**
`user`, `user-add`, `user-remove`, `user-group`, `user-multi`, `user-one`, `user-photograph`

**アクション系:**
`edit`, `delete`, `copy`, `download`, `upload`, `search`, `filter`, `sort`

**メディア系:**
`play`, `pause`, `video`, `volume`, `volume-off`, `picture-in-picture`

**通知・状態系:**
`success-filled`, `warning`, `attention`, `information`, `check`, `close`

**ファイル・ドキュメント系:**
`document`, `documents`, `pdf`, `image`, `download-document`

### アイコンの使用

```tsx
import { Icon } from '@jsontyper-inc/component-ui';
import type { IconName } from '@jsontyper-inc/component-icons';

<Icon name="add" size="medium" />
<IconButton icon="close" variant="text" />
```

## デザイントークンシステム

### カラーシステム

参照元: `/packages/component-config/src/tokens/tokens.ts`

#### テキスト色

- `text01`: `#1F2121` - プライマリテキスト
- `text02`: `#5C6366` - セカンダリテキスト
- `text03`: `#838789` - ターシャリテキスト
- `textPlaceholder`: `#A4A5A6` - プレースホルダー
- `textOnColor`: `#FFFFFF` - カラー背景上のテキスト

#### 背景色

- `uiBackground01`: `#FFFFFF` - プライマリ背景
- `uiBackground02`: `#F3F4F5` - セカンダリ背景
- `uiBackgroundBlue`: `#F1F7FD` - ブルー背景
- `uiBackgroundSuccess`: `#ECFBF4` - 成功背景
- `uiBackgroundError`: `#FCEFF3` - エラー背景
- `uiBackgroundWarning`: `#FFFADC` - 警告背景

#### インタラクション色

- `interactive01`: `#177EE5` - プライマリアクション
- `hover01`: `#1366B9` - ホバー状態
- `active01`: `#0E4B87` - アクティブ状態
- `focus`: `#177EE5` - フォーカス状態

#### サポート色

- `supportSuccess`: `#29B471` - 成功
- `supportError`: `#C6244D` - エラー
- `supportWarning`: `#FCD200` - 警告
- `supportInfo`: `#177EE5` - 情報

### タイポグラフィシステム

#### 見出し

- `h1`: 32px, Bold, 125% line-height
- `h2`: 24px, Bold, 133% line-height
- `h3`: 20px, Bold, 160% line-height
- `h4`: 16px, Bold, 150% line-height
- `h5`: 14px, Bold, 171% line-height

#### ボディテキスト

- `body16_Regular/Bold`: 16px, 180% line-height
- `body14_Regular/Bold`: 14px, 171% line-height
- `body13_Regular/Bold`: 13px, 153% line-height
- `body12_Regular/Bold`: 12px, 133% line-height

#### ラベル

- `label16_Regular/Bold`: 16px, 100% line-height
- `label14_Regular/Bold`: 14px, 100% line-height
- `label13_Regular/Bold`: 13px, 100% line-height
- `label12_Regular/Bold`: 12px, 100% line-height
- `label11_Regular/Bold`: 11px, 100% line-height

### タイポグラフィの使用

```tsx
// Tailwind CSSクラスとして使用
<p className="typography-body16regular">本文テキスト</p>
<h2 className="typography-h2">見出し</h2>
<span className="typography-label14bold">ラベル</span>
```

Figma のテキストスタイル名や色の変数名からクラスへの読み替えは、[figma-to-code.md](figma-to-code.md) を参照。

## 実装パターン

### ポリモーフィックコンポーネント

多くのコンポーネントは`elementAs`プロパティで任意のHTML要素としてレンダリング可能：

```tsx
// button要素として
<Button>ボタン</Button>

// a要素として
<Button elementAs="a" href="/link">リンクボタン</Button>

// Next.jsのLinkとして
<Button elementAs={Link} href="/page">ページリンク</Button>
```

### 条件付きスタイリング

コンポーネント内ではclsxを使用した条件付きスタイリングを採用：

```tsx
const classes = clsx('base-classes', {
  'conditional-class': condition,
  'size-small': size === 'small',
  'variant-outline': variant === 'outline',
});
```

## Tailwind CSS設定

### 設定の読み込み

jsontyper-component v2 は Tailwind CSS v4 専用です。`tailwind.config.mjs` と JS プリセット（`presets: [componentConfig]`）は使いません。`src/app/globals.css` で、jsontyper-component が配布する CSS を import します。

```css
/* src/app/globals.css */
@import 'tailwindcss' source('../');
@import '@jsontyper-inc/component-ui/styles';
```

- `@jsontyper-inc/component-ui/styles` が、デザイントークンの読み込みと、コンポーネントが内部で使うクラスの検出（`@source`）をまとめて行います。`.pnpm` の実体パスを指す `@source` や safelist は書きません。
- `source('../')` は、アプリ側のクラスを探す起点を `src` に固定する指定です。外すと、Turbopack でアプリ自身のクラスが生成されなくなります。
- `package.json` に直接書く依存は `@jsontyper-inc/component-ui` と `@jsontyper-inc/component-icons` の 2 つです。必ず同じバージョンに揃えます。`component-config` と `component-theme` は `component-ui` の依存として入ります。

### カスタムユーティリティ

コンポーネントライブラリから以下のカスタムユーティリティが利用可能：

- `typography-*`: タイポグラフィクラス
- カラートークンベースの色クラス
- コンポーネント固有のスタイリングクラス

### デザイントークンクラス名の使用

デザイントークンは直接クラス名として使用可能です：

```tsx
// 背景色の使用例
<div className="bg-uiBackground01">プライマリ背景</div>
<div className="bg-uiBackground02">セカンダリ背景</div>

// テキスト色の使用例
<p className="text-text01">プライマリテキスト</p>
<p className="text-text02">セカンダリテキスト</p>

// ボーダー色の使用例
<div className="border border-uiBorder01">ボーダー付きコンテナ</div>
```

**注意**: 以前使用されていた`bg-Tokens-Background-UiBackground01`のようなTokensプレフィックス付きクラス名は廃止されました。代わりに`bg-uiBackground01`のような短縮形を使用してください。

## 開発ガイドライン

### ネイティブHTML要素の使用禁止（必須ルール）

**jsontyper-componentに該当するコンポーネントがある場合、ネイティブHTML要素の直接使用は禁止です。**

以下の対応表に従い、必ずjsontyper-componentのコンポーネントを使用してください：

| ネイティブHTML要素 | 使用すべきコンポーネント | 備考 |
|---|---|---|
| `<button>` | `Button` または `IconButton` | すべてのボタンに適用 |
| `<input type="text">` | `TextInput` | |
| `<input type="date">` | `TextInput type="date"` | ネイティブdate inputは禁止 |
| `<input type="time">` | `TextInput type="time"` | ネイティブtime inputは禁止 |
| `<input type="number">` | `TextInput type="number"` | |
| `<input type="email">` | `TextInput type="email"` | |
| `<input type="password">` | `PasswordInput` | |
| `<input type="file">` | `FileInput` | |
| `<input type="checkbox">` | `Checkbox` | |
| `<input type="radio">` | `Radio` | |
| `<textarea>` | `TextArea` | |
| `<select>` | `Select` | |
| `<h1>`〜`<h5>` | `Heading` | level propで指定 |

**理由:**
- デザインの一貫性が保たれる
- アクセシビリティが自動的に担保される
- デザイントークン（色、サイズ、フォーカススタイル等）が正しく適用される
- 手動でのTailwindクラスによるスタイリングが不要になり、lint エラーを防止

**ilink-frontendでの参考実装:**

```tsx
// ilink-frontend の date-input コンポーネントパターン
// TextInput に type="date" を渡してネイティブ日付入力として使用
<TextInput type="date" value={value} onChange={handleChange} onBlur={handleBlur} />
```

### コンポーネント選択指針

1. **Button vs IconButton**: テキストが必要な場合はButton、アイコンのみの場合はIconButton
2. **Select vs Dropdown**: フォーム用途はSelect、メニュー用途はDropdown
3. **Modal vs Toast**: 重要な情報や操作確認はModal、軽い通知はToast
4. **TextInput (type指定)**: 日付、時間、数値等の入力にはTextInputの`type`propを使う。ネイティブ`<input>`は使わない

### アクセシビリティ

- 適切なARIA属性の使用
- キーボードナビゲーション対応
- 色だけに依存しない情報伝達
- 適切なコントラスト比の確保

### パフォーマンス

- 必要なコンポーネントのみimport
- 重いコンポーネントは遅延読み込みを検討
- アイコンは事前最適化済み

## 参考リンク

- [コンポーネントライブラリリポジトリ](https://github.com/jsontyper/jsontyper-component)
- [Storybook](https://storybook.jsontyper.co.jp/) - コンポーネントの確認
- 迷ったときにどの資料を見るかは [figma-to-code.md](figma-to-code.md) の「迷ったときに見る資料」を参照
