# Frontend Review Comments

コードレビューで指摘された改善パターンを蓄積するドキュメント。同じ指摘を繰り返さないための参照用。

---

## 1. サーバーコンポーネントを優先する

### 指摘

**基本原則: サーバーコンポーネントを優先的に利用する。**

`'use client'` はクライアントサイドの機能（useState, useEffect, イベントハンドラ等）が必要な場合にのみ使用する。まずサーバーコンポーネントで実装できないか検討し、できない場合のみクライアントコンポーネントにする。

### Before

```tsx
'use client';

import { usePathname } from 'next/navigation';

export default function Page() {
  const pathname = usePathname();
  const pathParts = pathname.split('/');
  const jobCode = pathParts[pathParts.findIndex((p) => p === 'jobs') + 1];

  return <Component jobCode={jobCode} />;
}
```

### After

```tsx
// サーバーコンポーネント - paramsから直接取得
interface PageProps {
  params: Promise<{ jobCode: string }>;
}

export default async function Page({ params }: PageProps) {
  const { jobCode } = await params;

  return <Component jobCode={jobCode} />;
}
```

### 理由

- サーバーコンポーネントはバンドルサイズに含まれない
- `params`から直接取得でき、パス解析ロジックが不要
- データフェッチもサーバーサイドで完結できる

---

## 2. デザインライブラリのAPIを正しく使う

### 指摘

**jsontyper-componentでは基本的に`className`でスタイルを上書きしない。**

コンポーネントが提供するprops（`width`, `justifyContent`, `size`等）を使用する。propsで対応できない場合のみ、親要素でラップしてスタイルを調整する。

### Before

```tsx
<Button className="w-fit">ボタン</Button>
```

### After

```tsx
<Button width="fit-content">ボタン</Button>
```

### 確認方法

jsontyper-componentのソースコードを確認し、利用可能なpropsを把握する:
- `width`, `justifyContent`, `isSelected`, `isDisabled`, `before`, `after` など

---

## 3. 設定駆動で動的に生成する

### 指摘

**ハードコードはしない。文字列もマジックナンバーとして扱う。**

条件分岐をハードコードせず、設定データから動的に生成する。文字列のタイポ（例: `'applicants'` → `'applicant'`）による真偽判定ミスを防ぐため、文字列リテラルを複数箇所に書かない。

### Before

```tsx
const navItems = [
  { key: 'interview-logs', label: '面談ログ', icon: 'document' },
  { key: 'applicants', label: '応募者一覧', icon: 'user' },
];

// ハードコードされた条件分岐
onClick={() => {
  if (item.key === 'interview-logs') {
    router.push(`/jobs/${code}/interview-logs`);
  }
}}
isDisabled={item.key !== 'interview-logs'}

// パス判定もハードコード
const getCurrentPath = () => {
  if (pathname.includes('/interview-logs')) return 'interview-logs';
  if (pathname.includes('/applicants')) return 'applicants';
  return 'interview-logs';
};
```

### After

```tsx
const navItems = [
  { key: 'interview-logs', label: '面談ログ', icon: 'document', path: 'interview-logs', enabled: true },
  { key: 'applicants', label: '応募者一覧', icon: 'user', path: 'applicants', enabled: false },
];

// 設定から動的に生成
onClick={() => router.push(`/jobs/${code}/${item.path}`)}
isDisabled={!item.enabled}

// パス判定も設定から
const getCurrentPath = () => {
  const found = navItems.find((item) => pathname.includes(`/${item.path}`));
  return found?.key ?? navItems[0].key;
};
```

### 理由

- 新しい項目追加時に設定を追加するだけで済む
- 条件分岐の漏れがなくなる
- 一覧性が高く、メンテナンスしやすい

---

## 4. コンポーネント内で必要なデータは自分で取得する

### 指摘

親から渡されたデータを使うより、コンポーネント内で必要なデータを自分で取得する方がシンプルになる場合がある。

### Before

```tsx
// layout.tsx
const pathname = usePathname();
const currentPath = getCurrentPath(pathname);
return <Sidebar currentPath={currentPath} />;

// sidebar.tsx
interface Props {
  currentPath: string;
}
```

### After

```tsx
// layout.tsx
return <Sidebar />;

// sidebar.tsx - 自分でpathnameを取得
const pathname = usePathname();
const currentPath = getCurrentPath();
```

### 判断基準

- データが複数の子コンポーネントで使われる → 親で取得してprops渡し
- データが特定のコンポーネントでしか使われない → そのコンポーネント内で取得

---

## 5. DOMは1つのreturn文で返す

### 指摘

**DOMを返すreturn文は1つに統一する。**

早期リターンで複数箇所からDOMを返すと、共通部分（Header等）の修正時に全てのreturn文を修正する必要があり、修正漏れが発生する。三項演算子を使って1つのreturn文にまとめる。

### Before

```tsx
if (isLoading) {
  return (
    <div>
      <Header />
      <Loading />
    </div>
  );
}

if (error) {
  return (
    <div>
      <Header />
      <Error />
    </div>
  );
}

return (
  <div>
    <Header />
    <Content />
  </div>
);
```

### After

```tsx
return (
  <div>
    <Header />
    {isLoading ? (
      <Loading />
    ) : error ? (
      <Error />
    ) : (
      <Content />
    )}
  </div>
);
```

### 理由

- 共通部分（Header）が1箇所にまとまる
- 構造の全体像が見えやすい
- 修正漏れが起きにくい

---

## 6. ネイティブHTML要素ではなくjsontyper-componentを必ず利用する

### 指摘

**ネイティブHTML要素（`<button>`, `<input>`, `<textarea>`, `<select>` 等）の直接使用は禁止。必ずjsontyper-componentの対応コンポーネントを使用する。**

特に以下のパターンに注意：
- `<input type="date">` → `<TextInput type="date" />`
- `<input type="time">` → `<TextInput type="time" />`
- `<input type="number">` → `<TextInput type="number" />`
- `<button>` → `<Button />` または `<IconButton />`
- `<textarea>` → `<TextArea />`
- `<select>` → `<Select />`

TextInputは `Omit<InputHTMLAttributes<HTMLInputElement>, 'size' | 'className'>` を継承しているため、**すべてのHTML5 input typeをサポートしている**。`className`は受け付けないので、スタイル調整は親要素のラッパーで行う。

### Before

```tsx
{/* NG: ネイティブinput要素を直接使用 + Tailwindでスタイリング */}
<input
  type="date"
  value={startDate}
  onChange={handleStartDateChange}
  className="border-uiBorder02 focus:border-activeInput h-10 w-full rounded border px-3 text-base outline-none"
/>

<input
  type="time"
  value={startTime}
  onChange={handleStartTimeChange}
  className="border-uiBorder03 focus:border-activeInput h-10 w-full rounded border px-3 py-2 text-base outline-none"
/>
```

### After

```tsx
{/* OK: jsontyper-componentのTextInputを使用 */}
<TextInput
  type="date"
  size="large"
  value={startDate}
  onChange={handleStartDateChange}
/>

<TextInput
  type="time"
  size="large"
  value={startTime}
  onChange={handleStartTimeChange}
/>
```

### 理由

- デザインの一貫性が保たれる（ボーダー色、フォーカススタイル等が統一）
- アクセシビリティが担保される
- 手動Tailwindスタイリングが不要になり、lint/Prettierエラーを防止
- デザイントークンが自動適用される
- ilink-frontendでもこのパターンで実装されている（参考: `InterviewFormsDateInput`）

---

## 7. コード品質ツールのルールに従う

### 指摘

**ESLint・Prettierのルールに違反するコードを書かない。コミット前に `pnpm run lint` と `pnpm run format:check` を実行する。**

このプロジェクトではlefthookによるpre-commitフックが設定されており、コミット時に自動でlint fixとformatが実行される。しかし、大量のエラーがある場合はコミットが失敗する。

主な注意点：
- **printWidth: 120** — 1行は120文字以内
- **singleQuote: true** — シングルクォートを使用
- **trailingComma: 'all'** — 末尾カンマを付ける
- **prettier-plugin-tailwindcss** — Tailwindクラスの順序はPrettierが自動ソート
- **eslint-config-prettier** — PrettierルールがESLintルールとして実行される

### Before

```tsx
// NG: 長すぎる行、ダブルクォート、Tailwindクラスの手動ソート
<div className="flex flex-col items-start justify-start gap-2 self-stretch inline-flex">
  <input type="date" value={startDate} onChange={handleStartDateChange} placeholder="日付を選択" className="border-uiBorder02 focus:border-activeInput h-10 w-full rounded border px-3 text-base outline-none" />
</div>
```

### After

```tsx
// OK: jsontyper-component使用で短いJSX、printWidth内に収まる
<TextInput type="date" size="large" value={startDate} onChange={handleStartDateChange} />
```

### 理由

- jsontyper-componentを使うことで、長いclassName文字列が不要になり、lint/Prettierエラーが大幅に減少
- pre-commitフックの失敗を防止
- コードの可読性が向上

---

## 追加方法

新しいレビューコメントを追加する際は、以下のフォーマットで追記:

```markdown
---

## N. タイトル

### 指摘

何が問題か、どう改善すべきか。

### Before

問題のあるコード例

### After

改善後のコード例

### 理由

なぜこの改善が必要か。
```
