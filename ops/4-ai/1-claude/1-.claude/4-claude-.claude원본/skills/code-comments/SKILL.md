---
name: code-comments
description: コードコメントの記述ルール。コードの実装・修正・リファクタリング・レビュー時に自動的に使用。コメントを書くか迷った時、既存コメントの更新・削除判断、JSDoc の書き方に関する質問で発動。
allowed-tools: Read, Grep, Glob
---

# Code Comments Skill

このリポジトリにおけるコードコメントの記述ルール。

## 大原則

**コメントは「コードが語れないこと」だけを書く。デフォルトは「書かない」。**

コードは「何を・どうやって」を語れるが、「なぜ・なぜ他の方法でないか」は語れない。
コメントが担うのは後者だけ。前者をコメントで繰り返すことは、ノイズであり将来の嘘（コメントとコードのずれ）の温床になる。

> Comments should describe things that aren't obvious from the code.
> — John Ousterhout, *A Philosophy of Software Design*

## コメントを書く前の判断フロー

```
コメントを書きたくなった
    ↓
Q1. コードを読めば分かる内容か？
    → Yes: 書かない
    ↓
Q2. 命名・関数抽出・型・定数化で表現できるか？
    → Yes: コードをリファクタして、書かない
      （例: コメント付きの複雑な条件式 → 意図を名前にした boolean 変数に抽出）
    ↓
Q3. レビュアー向け・タスク管理向けの一時的な情報か？
    → Yes: PR 説明・PR コメント・issue に書く。コードには書かない
    ↓
Q4. 「コードが示せない制約・理由」が残っているか？
    → Yes: それだけを 1〜2 行で書く
    → No: 書かない
```

## 書くべきコメント（このリストにあるものだけ）

| 種類 | 内容 | 例 |
|---|---|---|
| Why / Why not | 一見不自然・非効率・冗長に見える実装を選んだ理由 | `// FastAPI 側は末尾スラッシュ付きで定義されており、無しだと 307→405 になる` |
| 制約・落とし穴 | 違反するとコードの見た目からは想像できない壊れ方をする制約 | `// interviewScene に 'custom' を保存すると応募者側で無効扱いになるため interviewUrl を直接更新する` |
| 外部要因の回避策 | ブラウザ・ライブラリのバグ回避、外部 API の仕様都合（可能なら仕様・issue の URL を添える） | `// Safari は AudioContext の自動再開に対応していないため明示的に resume する` |
| 非自明な値・境界 | 単位、タイムゾーン、境界条件、マジックナンバーの根拠（定数名で表現できない場合のみ） | `// タイムアウトは Cloud Run のリクエスト上限 (60s) より短くする必要がある` |
| 公開インターフェースの JSDoc | 複数レイヤーから使われる関数・型で、シグネチャから読み取れない事項（副作用・事前条件・デフォルト値）のみ | `/** @default 'medium' */` |
| 引用元 | コピーしたコード・アルゴリズムの出典リンク | `// https://stackoverflow.com/a/xxxx を元に実装` |

## 書いてはいけないコメント

### 1. コードの復唱（What コメント）

読めば分かることを日本語に翻訳しない。

```typescript
// ❌ セミナー一覧を取得する
const seminars = await fetchSeminars(companyCode);

// ❌ isOpen が true の場合のみ処理する
if (isOpen) {
```

### 2. セクション見出しコメント

`// バリデーション` `// API リクエスト` のような区切りコメントは、関数抽出や空行で構造として表現する。見出しを書きたくなったら関数が長すぎるサイン。

### 3. タスク管理情報

issue 番号・チケット番号・フェーズ名・「〜対応」「将来追加予定」は書かない。その情報は issue / PR が持つ。コードに残ると、タスク完了後も永久に残り続ける。

```typescript
// ❌ #1941 対応: デフォルト公開に変更
// ❌ Phase 2 で削除予定
// ❌ TODO: 将来的にエラーハンドリングを追加
```

TODO / FIXME はマージに含めない。残作業は issue 化する（コメントに issue 番号を書くのではなく、issue 側にコードの場所を書く）。

### 4. 経緯・変更履歴・言い訳

「〜から移動」「以前は〜だった」「実データからの意図的な逸脱」のような経緯説明は git log / PR に残る。コードには現在の姿だけを書く。fixture・テストデータへの経緯コメントも同様に書かない。

### 5. 規約通りの定型実装への説明

Route Handler・Prisma クエリ・CRUD・hook の定型部分など、**リポジトリの規約（各 skill）に従っただけの実装に説明は不要**。同一ルールで書かれた層では「規約からの逸脱」だけがコメントに値する。

```typescript
// ❌ リクエストボディをパースしてバリデーションする
const body = schema.parse(await request.json());

// ❌ 会社コードでセミナーを絞り込む
const seminars = await prisma.seminar.findMany({ where: { companyCode } });
```

### 6. コメントアウトされたコード

削除する。履歴は git にある。

### 7. JSDoc での型・引数名の言い換え

型情報は TypeScript が持っている。`@param {string}` のような型注釈や、引数名を言い換えるだけの `@param` は書かない。JSDoc 自体、シグネチャで伝わるなら不要。

```typescript
// ❌
/**
 * セミナーを取得する
 * @param companyCode 会社コード
 * @returns セミナーの配列
 */
export async function fetchSeminars(companyCode: string): Promise<Seminar[]> {
```

## 量の目安

- コメントは**希少**であるべき。数行おきにコメントがあるファイルは、コメント過多かコードの表現力不足のどちらか
- 1 つのコメントは 1〜2 行。長い説明が必要なら、設計をドキュメント（`docs/` / PR / issue）に書き、コードには書かない

## メンテナンス

- **コードを変更したら、その周辺のコメントが嘘になっていないか必ず確認する。** ずれたコメントは「コメント無し」より有害（読者は嘘を信じてデバッグする）
- 嘘になったコメントは更新するか削除する。迷ったら削除
- コメントは対象コードの直前または同一行に置く。離れた場所のコメントは変更時に見落とされてずれる
- 既存コードの禁止リスト該当コメントは、そのファイルを変更するついでに削除してよい（削除だけの大規模 PR は作らない）

## 言語

コメントは日本語で書く（既存コードに合わせる）。技術用語・識別子は英語のまま使う。

## レビュー時のチェック観点

- [ ] 差分に「書いてはいけないコメント」（復唱・見出し・issue 番号・経緯・定型実装への説明）が含まれていないか
- [ ] 変更したコードの周辺コメントが変更後も正しいか
- [ ] コメントで補っている内容が、命名・関数抽出で表現できないか

## 参考資料

- [A Philosophy of Software Design (John Ousterhout)](https://www.goodreads.com/work/quotes/61938796-a-philosophy-of-software-design) — 「コメントはコードから自明でないことを書く」
- [Best practices for writing code comments (Stack Overflow Blog)](https://stackoverflow.blog/2021/12/23/best-practices-for-writing-code-comments/) — コードの複製禁止・Why の説明・出典リンク
- [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html) — 情報を追加しないコメント/JSDoc の禁止
- [Comments (refactoring.guru)](https://refactoring.guru/smells/comments) — コメントは code smell、リファクタで解消する
