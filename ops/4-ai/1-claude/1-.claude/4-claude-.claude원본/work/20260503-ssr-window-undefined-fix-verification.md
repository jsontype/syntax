# 動作確認手順：画面が表示されない不具合の修正確認

作成日: 2026-05-03
対象環境: **development（検証環境）**
URL: https://company.development.nest.tsubasa-dev.example/

## 検証ステータス

- 状態: ✅ **検証完了**
- 検証日: 2026-05-03
- 検証環境: development
- 検証PR: [#1232](https://github.com/jsontyper/wing/pull/1232)
- 結果サマリ:
  - パート1（SSR 500解消・4項目）: 全OK
  - パート2（クエリ引き継ぎ回帰確認・6項目）: 全OK
  - パート3（余計な `?` が付かないこと）: OK

## なにを確認するの？

development環境で「画面を開いてもエラーで表示されない」不具合が起きていました。これを直したので、ちゃんと表示されるようになったか確認してください。

加えて、最近追加された **「画面を移動してもURLの後ろの`?`以降の部分が引き継がれる」** 機能が、この修正で壊れていないかも確認します。

---

## 準備するもの

- パソコン（普段使っているブラウザでOK：Chrome / Edge / Safari など）
- development環境にログインできるアカウント

## 始める前に

1. ブラウザで development環境（ https://company.development.nest.tsubasa-dev.example/ ）にアクセスしてログインしてください
2. **エンジニアから動作確認用の `access_code` の値を受け取ってください**
   - この手順書では `<ACCESS_CODE>` と書いてある場所すべてを、受け取った値に置き換えて使ってください
   - 例：`<ACCESS_CODE>` → `abcd1234-...`（エンジニアから渡された値）
3. ログインと値の準備ができたらこの手順書に進んでください

---

## 用語の補足

このページで使う言葉の説明です。

- **URL欄**: ブラウザの一番上にある、`https://...` と書いてあるところ
- **`?` 以降の部分**: URLの中で `?` から後ろにある文字。例えば `https://example.com/page?access_code=abc` の `?access_code=abc` のところ

---

# パート1：画面が正しく表示されるか

## ✅ 確認1-1：トップページ（ホーム）

### 手順

1. ブラウザのURL欄に以下を**コピペ**して開く

```
https://company.development.nest.tsubasa-dev.example/?access_code=<ACCESS_CODE>
```

### 期待される結果

- [x] エラー画面ではなく、**募集一覧の画面**が普通に表示される
- [x] 画面の上部に **tsubasa のロゴ** が表示されている

> ❌ もし「Application error」や「500」「真っ白な画面」が出たら、修正が効いていない可能性があります。エンジニアに報告してください。

---

## ✅ 確認1-2：募集新規作成ページ

### 手順

1. URL欄に以下をコピペして開く

```
https://company.development.nest.tsubasa-dev.example/jobs/new?access_code=<ACCESS_CODE>
```

### 期待される結果

- [x] エラー画面ではなく、**募集の新規作成フォーム**が普通に表示される

---

## ✅ 確認1-3：動画セミナー一覧

### 手順

1. URL欄に以下をコピペして開く

```
https://company.development.nest.tsubasa-dev.example/movie-seminar?access_code=<ACCESS_CODE>
```

### 期待される結果

- [x] エラー画面ではなく、**動画セミナー一覧**が普通に表示される

---

## ✅ 確認1-4：募集ダッシュボード

### 手順

1. 確認1-1で開いたトップページに戻る
2. **募集の一覧から、任意の募集をクリック**する
3. 開いた募集ダッシュボードのURLをそのまま使い、URL欄の最後に `?access_code=<ACCESS_CODE>` を**追加**してEnterキーを押す
   - 例：`https://company.development.nest.tsubasa-dev.example/jobs/ABC123/dashboard/interview-logs` → `https://company.development.nest.tsubasa-dev.example/jobs/ABC123/dashboard/interview-logs?access_code=<ACCESS_CODE>`

### 期待される結果

- [x] エラー画面ではなく、**ダッシュボード画面**が普通に表示される

---

# パート2：画面移動してもURLの後ろが引き継がれるか

ここでは「URL欄の後ろにくっついた `?access_code=...` のような文字が、別の画面に移動したあとも残っているか」を確認します。

## ✅ 確認2-1：ロゴクリックで引き継ぎ

### 手順

1. URL欄に以下をコピペして開く

```
https://company.development.nest.tsubasa-dev.example/jobs/new?access_code=<ACCESS_CODE>
```

2. 募集新規作成フォームが表示されたら、**画面左上の tsubasa のロゴ** をクリック
3. 移動先のURL欄を見る

### 期待される結果

- [x] トップページに戻る
- [x] 戻ったあとのURL欄が `https://company.development.nest.tsubasa-dev.example/?access_code=<ACCESS_CODE>` になっている（**`?access_code=...` が消えていないこと**）

---

## ✅ 確認2-2：ホームアイコンで引き継ぎ

### 手順

1. URL欄に以下をコピペして開く

```
https://company.development.nest.tsubasa-dev.example/jobs/new?access_code=<ACCESS_CODE>
```

2. 募集新規作成フォームが表示されたら、**画面左上のホーム（家のアイコン）** をクリック
3. 移動先のURL欄を見る

### 期待される結果

- [x] トップページに戻る
- [x] 戻ったあとのURL欄が `https://company.development.nest.tsubasa-dev.example/?access_code=<ACCESS_CODE>` になっている

---

## ✅ 確認2-3：動画セミナー一覧から編集画面への引き継ぎ

### 手順

1. URL欄に以下をコピペして開く

```
https://company.development.nest.tsubasa-dev.example/movie-seminar?access_code=<ACCESS_CODE>
```

2. 一覧の中から **任意のセミナータイトル（青字のリンク）** をクリック
3. 移動先のURL欄を見る

### 期待される結果

- [x] セミナー編集画面が開く
- [x] URL欄の最後に `?access_code=<ACCESS_CODE>` がついている

---

## ✅ 確認2-4：動画セミナー一覧の「レポートを見る」ボタンで引き継ぎ

### 手順

1. URL欄に以下をコピペして開く

```
https://company.development.nest.tsubasa-dev.example/movie-seminar?access_code=<ACCESS_CODE>
```

2. 一覧の中から任意のセミナーの **「レポートを見る」ボタン** をクリック
3. 移動先のURL欄を見る

### 期待される結果

- [x] レポート画面が開く
- [x] URL欄の最後に `?access_code=<ACCESS_CODE>` がついている

---

## ✅ 確認2-5：トップページから募集ダッシュボードへの引き継ぎ

### 手順

1. URL欄に以下をコピペして開く

```
https://company.development.nest.tsubasa-dev.example/?access_code=<ACCESS_CODE>
```

2. 一覧から **任意の募集** をクリック
3. 移動先のURL欄を見る

### 期待される結果

- [x] 募集ダッシュボード画面が開く
- [x] URL欄の最後に `?access_code=<ACCESS_CODE>` がついている

---

## ✅ 確認2-6：トップページから「新規募集」ボタンへの引き継ぎ

### 手順

1. URL欄に以下をコピペして開く

```
https://company.development.nest.tsubasa-dev.example/?access_code=<ACCESS_CODE>
```

2. 画面の **「+ 新規募集」ボタン** をクリック
3. 移動先のURL欄を見る

### 期待される結果

- [x] 募集新規作成画面が開く
- [x] URL欄が `https://company.development.nest.tsubasa-dev.example/jobs/new?access_code=<ACCESS_CODE>` になっている

---

# パート3：URLに `?` が付いていない時の挙動

URLに `?access_code=...` などをつけずに普通に画面を移動した時、**勝手に `?` だけついた変なURL** にならないかの確認です。

## ✅ 確認3-1：余計な `?` が付かないこと

### 手順

1. URL欄に以下をコピペして開く（`?` 以降を**つけない**）

```
https://company.development.nest.tsubasa-dev.example/
```

2. 画面の **「+ 新規募集」ボタン** をクリック
3. 移動先のURL欄を見る

### 期待される結果

- [x] URL欄が `https://company.development.nest.tsubasa-dev.example/jobs/new` になっている
- [x] **`?` がついていないこと**（`/jobs/new?` のように `?` だけ残っていないか確認）

---

# 全部終わったら

## すべての項目にチェックがついた場合

✅ 動作確認OKです。エンジニアに「動作確認完了しました」と連絡してください。

## どこかで失敗した場合

❌ 失敗した項目をエンジニアに報告してください。報告内容は以下のフォーマットで：

```
- 失敗した項目: 確認X-X
- 開いたURL: （URL欄の内容をコピペ）
- 実際に起きたこと: （画面の見え方を一文で）
- スクリーンショット: （あれば添付）
```

---

# 補足：このテストで使ったaccess_code

このドキュメントに出てくる `<ACCESS_CODE>` は development 環境用のテスト値です。

**本番環境では使わないでください。** 本番では別の値が必要なので、エンジニアに確認してください。
