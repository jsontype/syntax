# Figma から実装するときの読み替え

Figma MCP（推奨）の出力や Dev Mode のコードから実装するときに、jsontyper-component のクラスと props へ読み替えるためのガイドです。値は company-web が使っている `@jsontyper-inc/component-ui` 2.0.0-rc.2 のものです。

Figma MCP の出力（`get_design_context` のコード）は参考のコードです。そのまま貼らず、このガイドの表で読み替えてください。

> **前提: Tailwind CSS v4 と jsontyper-component v2 向けです。** Tailwind CSS v3 のプロジェクト（jsontyper-component v1 系）にコピーして使わないでください。角丸などのクラス名が v3 と v4 で違うため、このガイドどおりに書くと見た目がずれます。

## 基本の考え方

- **Figma を正とする。** ただし、jsontyper-component の公開されている props や部品の組み合わせで出せない見た目は、**実装（jsontyper-component の標準）を正とする**。`className` での上書きや、部品を使わない回避はしない（[review-comments.md](review-comments.md)「2. デザインライブラリのAPIを正しく使う」）
- **Figma MCP の出力や Dev Mode に出る px・色の値をそのまま書かない。** まずスタイル名と変数名を見て、下の表でクラスに読み替える。px は、読み替えた結果が合っているかの確認に使う
- Figma のコンポーネントに対応する部品があれば、必ずその部品を使う（[component-guidelines.md](component-guidelines.md)「ネイティブHTML要素の使用禁止」）

## 読み替えの手順

1. Figma のコンポーネント名から、使う部品を決める
   - jsontyper のライブラリ（`JSONTYPER_Component`）の部品は、Figma とコードで同じ名前（`Button`、`Tab`、`PasswordInput` など）
   - 使っているバージョンにその部品があるかは、型定義 `services/company-web/node_modules/@jsontyper-inc/component-ui/dist/index.d.ts` の末尾の `export { ... }` で確かめる。無ければ、自作する前に確認する
   - 名前が `_` で始まる部品（例: `_NavigationHeader`）は、プロダクト側で組んだ部品のことが多い。jsontyper の部品ではないので、まず `src/components/` の既存の実装を探す
2. 文字は、テキストスタイル名を `typography-*` に読み替える（→ 文字）
3. 色は、変数名をカラートークンのクラスに読み替える（→ 色）
4. 余白は、px を 4 で割って Tailwind の値にする（→ 余白）。角丸は値で選ぶ（→ 角丸）
5. 下の「Figma の値をそのまま使わない箇所」に当たらないか確かめる

## 文字

Figma MCP の出力や Dev Mode では、テキストのスタイル名（例: `Body/Body16_Regular`）を確認できる。スタイル名を小文字にしてつなげ、`typography-` を付ける。

| Figma のテキストスタイル | クラス | 大きさ / 太さ / 行間 |
| --- | --- | --- |
| `Heading/H1` 〜 `Heading/H5` | `typography-h1` 〜 `typography-h5` | 32 / 24 / 20 / 16 / 14px、Bold |
| `Body/Body16_Regular`、`Body/Body16_Bold` | `typography-body16regular`、`typography-body16bold` | 16px、行間 180% |
| `Body/Body14_Regular`、`Body/Body14_Bold` | `typography-body14regular`、`typography-body14bold` | 14px、行間 171% |
| `Body/Body13_Regular`、`Body/Body13_Bold` | `typography-body13regular`、`typography-body13bold` | 13px、行間 153% |
| `Body/Body12_Regular`、`Body/Body12_Bold` | `typography-body12regular`、`typography-body12bold` | 12px、行間 133% |
| `Label/Label16_Regular` 〜 `Label/Label11_Bold` | `typography-label16regular` 〜 `typography-label11bold` | 16 / 14 / 13 / 12 / 11px、行間 100% |

- スタイル名に `_` が入っていてもいなくても（`Body16_Regular` / `Body16Regular`）、同じクラスになる
- **スタイル名だけで太さを決めない。** スタイル名が `Regular` でも、太さだけ変数で Bold にしていることがある。Figma の太さ（`font-weight`）が 700 なら `bold` のクラスにする
- `text-sm`、`text-[13px]`、`font-bold`、`leading-[1.71]` などの素の Tailwind で組まない

## 色

Figma MCP の出力や Dev Mode では、色の変数名（例: `Tokens/Text/Text01`）を確認できる。変数名の最後の部分を camelCase にし、用途の接頭辞を付ける。

| Figma の変数 | クラス |
| --- | --- |
| `Tokens/Text/Text01` | `text-text01` |
| `Tokens/Background/UiBackground01` | `bg-uiBackground01` |
| `Tokens/Border/UiBorder01` | `border-uiBorder01` |
| `Tokens/Interactive/Interactive01` | 文字は `text-interactive01`、背景は `bg-interactive01` |
| `Tokens/Icon/Icon01` | `fill-icon01`（`Icon` を使うときは `color="icon01"`） |
| `Tokens/Selected/SelectedUi` | `bg-selectedUi` |

- 接頭辞は用途で選ぶ: 文字 `text-`、背景 `bg-`、枠 `border-`、アイコン `fill-`
- hover・active の変数（`Tokens/Hover/*`、`Tokens/Active/*`）は `hover:` / `active:` を付けて使う（例: `hover:bg-hover02`）
- `Primitive/Colors/Blue/Blue50` のような primitive の変数は `bg-blue-blue50` になるが、同じ色のセマンティックトークン（`Tokens/*`）があればそちらを使う
- **色を HEX で書かない**（`text-[#1f2121]` ✗ → `text-text01` ○）。値しか出ていないときは、[component-guidelines.md](component-guidelines.md) のカラーシステム（主な色だけ）か、公式の `color-specification.md`（下の「迷ったときに見る資料」）から同じ値のトークンを探す

## 余白

Tailwind の余白は 4px が 1 単位。**Figma の px をそのまま数字にしない。**

| Figma | クラス | よくある誤り |
| --- | --- | --- |
| 4px | `p-1` / `gap-1` | `p-4`（16px になる） |
| 8px | `p-2` / `gap-2` | `p-8`（32px になる） |
| 12px | `p-3` / `gap-3` | |
| 16px | `p-4` / `gap-4` | |
| 24px | `p-6` / `gap-6` | |
| 32px | `p-8` / `gap-8` | |
| 40px | `p-10` / `gap-10` | |

- Auto Layout の間隔（`gap`）は `gap-*`、padding は `p-*` / `px-*` / `py-*` などにする
- 余白に `spacing/2` のような変数が付いているときは、`/` の後の数字がそのままクラスの数字になる（`spacing/2` は 8px で `p-2` / `gap-2`）
- `p-[12px]` のような任意の値は使わない

## 角丸

Figma の角丸の変数は、Tailwind CSS v3 の名前と値になっている。company-web の Tailwind CSS v4 では、小さい側のクラス名が 1 段ずれているので、**変数名をそのままクラス名にしない。**

| Figma の変数 | 値 | クラス（v4） |
| --- | --- | --- |
| `radius/rounded-none` | 0px | `rounded-none` |
| `radius/rounded-sm` | 2px | `rounded-xs`（`rounded-sm` と書くと 4px になる） |
| `radius/rounded` | 4px | `rounded-sm`（`rounded` も 4px） |
| `radius/rounded-lg` | 8px | `rounded-lg` |

- `rounded-sm` は v4 にもあるのでエラーにならず、角が丸くなりすぎたまま気づきにくい
- 迷ったら、値（px）で選ぶ

## アイコン

`Icon` と `IconButton` を使う。SVG を直接書かない。

| 部品 | size | 大きさ |
| --- | --- | --- |
| `Icon` | `x-small` / `small` / `medium` / `large` / `x-large` | 12 / 16 / 24 / 32 / 40px |
| `IconButton` | `small` / `medium` / `large` | ボタン 24 / 32 / 40px（中のアイコンは 16 / 24 / 24px） |

- Figma の `IconButton` は、外寸（24 / 32 / 40px）で `size` を決める
- アイコンの種類も、Figma の部品名を見て合わせる（例: 並べ替えが `arrow-up` / `arrow-down` か `angle-up` / `angle-down` か）

## Figma の値をそのまま使わない箇所

Figma の値（Figma MCP の出力や Dev Mode に出る値）と、jsontyper-component の部品やクラスの値が違うことがある。次の箇所は、**Figma の値に合わせて上書きしない**。

| 箇所 | Figma | 実装 | 理由 |
| --- | --- | --- | --- |
| `Tag`（medium）の高さ | 18px | 20px | 部品の寸法を正とする |
| `Select` の左右の余白 | 9px など | 16px（部品の標準） | 部品の標準を正とする。そのぶん幅が広く出るが、上書きしない |
| 開閉・並べ替えの山形のアイコン | `angle-small-down` / `angle-small-up` | `angle-down` / `angle-up` | `angle-small-*` は今後使わない方針のため |

ほかにも、部品の寸法・余白・色が Figma と違い、props だけでは合わせられないものは、上と同じく実装を正とする。

## 迷ったときに見る資料

このファイルで判断できるときは、ほかの資料を読まない。次の場面に当たったときだけ、表の順（上ほど軽く、使っているバージョンと確実に一致する）に見る。

| 場面 | 見るもの |
| --- | --- |
| props や variant の名前・型が分からない | 手元の型定義 `services/company-web/node_modules/@jsontyper-inc/component-ui/dist/index.d.ts`（`declare function Select` や `declare const Button` のように部品名で探し、引数の型（`Props$a` など）の定義をたどる） |
| Figma の見た目を props で出せるか迷う。部品の使い分けや状態の扱いが分からない | 公式の仕様書 `docs/component/<部品名>-specification.md`（下の「公式の資料」） |
| 文字や色の定義そのものを確かめたい | 公式の仕様書 `typography-specification.md`、`color-specification.md` |
| 部品の見た目や状態を目で確かめたい（人が見るとき） | 公式の Storybook |

### 公式の資料

- 仕様書: `https://github.com/jsontyper/jsontyper-component/blob/v<バージョン>/docs/component/<部品名>-specification.md`
  - `<バージョン>` は `services/company-web/package.json` の `@jsontyper-inc/component-ui` の値（例: `v2.0.0-rc.2`）。`main` の仕様書は、使っているバージョンより新しいことがある
  - 本文だけ読むときは `https://raw.githubusercontent.com/jsontyper/jsontyper-component/v<バージョン>/docs/component/<部品名>-specification.md`
- Storybook: https://storybook.jsontyper.co.jp/
  - v1 系の最新を表示する。部品の見た目と使い方は v2 と基本的に同じ。使っているバージョンと差があることがあるので、props の確認には型定義を使う

## Figma を読むときの注意

- **インスタンスの外寸は、メインコンポーネントと比べる。** インスタンスごとに高さや幅が上書きされていることがある（例: ヘッダーは、高さ 49px に上書きしたインスタンスがあるが、正しくは下線込みの 48px）
- **同じ名前の部品が複数あることがある。** 渡されたリンクのノードそのものを見る
- Figma に描かれていない状態（hover・active・disabled・focus-visible・selected）も実装する。jsontyper-component の部品を使えば、状態の見た目は部品に入っている
