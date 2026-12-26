# 応募者提出書類の一括登録（新規応募者登録のみ）TODO

作成日: 2026-09-20
最終更新: 2026-09-20
ステータス: **完了**（実装・実画面での確認とも。既存応募者への紐付けは後続で、設計は別の作業記録に分けてある）

| PR | 内容 | 状態 |
|---|---|---|
| #2704 | Step 0: API 資源名の改名 | マージ済み |
| #2705 | 型・定数・ファイル名からの登録名取り出し | マージ済み |
| #2706 | サーバー（`applicantName` 対応） | マージ済み |
| #2708 | 一括登録の画面 | マージ済み |
| #2710 | 応募者一覧からの導線 | マージ済み |
| #2712 | 登録名を応募者側のルールに合わせ、ドラッグ&ドロップを足す | **OPEN** |

実装の過程で当初の設計から変えた点:

- **API は 1 本も新設しなかった。** プレビューは既存の応募者一覧をそのまま引いてクライアントで突合する。
  当初案の `?names=` は、GET のクエリが監査ログの `parameters` に丸ごと入るため取りやめた
  （`AUDIT_LOG.APPLICANTS.POST` は氏名を理由に `skipBodyParams` を付けているのに GET は素通し）
- **登録名の検証は応募者側（ilink-frontend の `useNameValidation`）に合わせた。** 32 文字以内・
  姓と名の間に空白・文字種は制限しない。当初は文字種を絞る案だったが、応募者側が漢字欄に
  文字種チェックを掛けていないため、ここだけ厳しくすると本人が入場後に直せなくなる（#2712）
- **正規化は突き合わせる両側に掛ける。** `normalizeApplicantName` を切り出した。片側だけだと
  「全機現　太郎」と「全機現 太郎」が別人になる
- **ロールバックは例外経路も拾う。** `attachJobApplicantDocument` は版番号の採番が枯渇したときに
  throw するため、`error` 返却だけを見ていると書類の無い応募者が残る

1 名ずつの取り込み（`.claude/work/20260918-applicant-document-ingestion-implementation.md`）の後続。
**一括で「新規応募者を作って書類を付ける」ところだけ**を対象にする。

- 要件書: `services/company-web/docs/requirements/20260905-applicant-document-ingestion-requirements.md` の R4
- 決定の経緯: `.claude/work/20260905-applicant-document-ingestion-discussion.md` の Q4 / Q5 / Q13 / Q15

## スコープ

| 要件 | 今回 |
|---|---|
| R4-1 一括アップロードの操作フロー | **対象**。ただしプレビューは「ファイル名から取れた氏名と可否」だけ |
| R4-2 ファイル名ルールによる突合 | **`{氏名}.{拡張子}` に固定**。設定不可 |
| R4-2 LLM によるファイル内容の解釈 | 対象外 |
| R4-3 突合ルールの設定画面 | **対象外**。`job_document_matching_rules` は今回も作らない |
| R4-4 100 件規模・行単位の失敗許容 | **対象** |
| R4-5 既存応募者への紐付け（置き換え） | **対象外**。新規登録のみ |

「新規応募者登録」モーダルでやっていることを、ファイル名から氏名を取って N 件ぶん繰り返す機能、という位置付け。

**着手の前に Step 0（`jobApplicant` の改名）を単独の PR で通す。** 拡張するルートが規約に反した名前のままだと、改名と機能追加が同じ差分に混ざって読みにくくなるため。

## 確定している前提

| # | 項目 | 決定 | 根拠 |
|---|---|---|---|
| 1 | 入力するのは氏名だけ | メールアドレスは受け取らない | ユーザー判断（2026-09-20） |
| 2 | ファイル名ルール | `{氏名}.{拡張子}` のみ | 同上 |
| 3 | 既存応募者への紐付け | 行わない。常に新規作成 | 同上 |
| 4 | 同姓同名 | 取り込まず、理由が分かる形で出す | 同上 |
| 5 | 新規テーブル | **不要**。`job_applicant_documents` と既存の応募者登録で足りる | 下の「DB 変更が不要な理由」 |
| 6 | 新規 API | **不要**。既存 2 本にパラメータを足す | 下の「なぜ新設しないか」 |
| 7 | 書類種別 | **1 回につき 1 種別**。画面上部の Select で選ぶ | ユーザー判断（2026-09-20） |
| 8 | 同名判定の範囲 | **この募集の応募者だけ** | 同上 |
| 9 | 受け取った経路 | **`admin_bulk` を足す**。一覧の「経路」列で一括と分かるようにする | 同上 |
| 10 | 表示フィルタで隠れた応募者 | **取りこぼしを許容する**。API は変えない | 同上 |

### DB 変更が不要な理由

既存の手動登録 API（`POST /api/companies/{companyCode}/jobs/{jobCode}/job-applicants`）が、
**メールアドレス未入力の登録を既にサポートしている**。

- `validateManualApplicantInput`（`libs/resources/job-applicants/job-applicants.server.ts`）が、email 未指定なら
  `{uuid}@example.com` のダミーアドレスを採番する。`users.email` が unique なので、
  同じダミー値を使い回さず 1 件ごとに採番している
- `findOrCreateUserByEmail` が `users` を作る。`name_kana` は空文字
- ダミーアドレスのときは Cognito ユーザーを作らない（バウンス防止）
- `@example.com` は本番の一覧フィルタ（`getFilteredEmailDomainCondition`）の対象外なので、
  一覧に出る

つまり「氏名だけで応募者を作る」経路は既にあり、一括はそれを N 回呼ぶ形で成立する。

## 設計

### 操作フロー

```
1. 応募者一覧 →「一括登録」
        ↓
2. 書類種別を選ぶ + ファイルをまとめて選ぶ
        ↓  ファイル名から氏名を取り、募集の応募者一覧を引いて突合（副作用なし）
3. プレビュー … 1 行 1 ファイルで「氏名 / 取り込む・取り込まない / 理由」
        ↓  確定
4. 行ごとに アップロード → 応募者作成 + 書類紐付け
        ↓
5. 結果 … 取り込んだ件数と、取り込めなかった行の一覧
```

**アップロードは確定を押すまで行わない。** ファイル名だけで判定が付くので、弾かれるファイルを
先に送る必要がない。要件書 R4-1 の「プレビューは副作用を持たない」もこれで満たせる。

### 行の状態

| 状態 | 条件 | 確定時の扱い |
|---|---|---|
| 登録する | 氏名が取れて、重複が無い | 応募者を作って書類を付ける |
| 登録しない（同名が既にいる） | **この募集内に**同じ氏名の応募者が既にいる | **取り込まない**。置き換えは今後 |
| 登録しない（バッチ内で重複） | 選んだファイルの中に同じ氏名が 2 つ以上ある | **どれも取り込まない**。どの人か決められない |
| 登録しない（氏名が取れない） | 拡張子を除いた部分が空 / 長すぎる | 取り込まない |
| 登録しない（形式・サイズ） | 許可外の拡張子 / 10MB 超 | 取り込まない |

「同姓同名」は上の 2 行に分かれる。どちらも理由の文言を分けて出す。

### 氏名の取り出しと正規化

ファイル名から最後の `.` 以降を落とした残りを氏名とする。そのうえで:

- 前後の空白を落とす
- 全角スペースを半角スペースに寄せ、連続する空白を 1 つに畳む

**これ以上の正規化（姓名の分離・カナ・異体字・大文字小文字）はやらない。** 正規化を強くすると
別人を同一視してしまうため。逆に弱すぎると同姓同名を見逃すが、見逃した側は「別の新規応募者」として
登録されるだけで、既存データを壊さない。迷ったら人に判断させる側へ倒す。

保存するのは正規化後の氏名。`users.name_kanji` に入れ、`name_kana` は空文字（既存の登録と同じ）。

### API

**新設しない。既存の 2 本にパラメータを足すだけで足りる。**

以下のパスは **Step 0 の改名を通したあと**の名前で書いている
（改名前は `.../job-applicants` と `.../job-applicant-documents`）。

`.claude/skills/nextjs-api/conventions.md` の §1.1（URL はリソースを表す・動詞を含めない）、
§1.3（行の絞り込みはクエリパラメータ／必要な行が既存ルートで取得できる場合は新設せず流用する）に従う。

| 用途 | エンドポイント | 変更 |
|---|---|---|
| 同名の既存応募者を知る（プレビュー用） | `GET .../job-applicants` | **変更なし**。既存の一覧をそのまま使い、突合はクライアントで行う |
| 応募者を作って書類を付ける（確定） | `POST .../job-applicant-documents` | ボディに `applicantName` を追加。`jobApplicantId` と排他 |

#### なぜ新設しないか

当初 `bulk-preview` と `with-new-applicant` を新設する想定だったが、どちらも URL に動詞・前置詞が入り
§1.1 に反する。資源として見直すと、必要なものは既存の資源で表せる。

**プレビューは資源ではない。** サーバーに要るのは「この募集に、この氏名の応募者が既にいるか」だけで、
これは `job_applicants` の行の読み取りに過ぎない。バッチ内の重複・拡張子・サイズの判定は
クライアントだけで完結する。§1.3 の「判定・射影は呼び出し側（hooks）の責務」に従い、
サーバーは行を返すだけにする。

**確定で作られる主リソースは書類の行。** 応募者の指定方法が「既存の id」か「新しく作る氏名」かの
違いでしかないので、パスを分けずボディで表す。複数テーブルに書くこと自体は既存の作法で、
既存の `POST .../job-applicants` も `users` と `job_applicants` の 2 テーブルに書いて応募者の行を返している。

#### 氏名をクエリパラメータに載せない

当初 `GET .../job-applicants?names=` で完全一致フィルタを足す案だったが、**やめる**。

`libs/audit-log.server.ts` の `extractBodyParams` は、GET のとき
`request.nextUrl.searchParams` を丸ごと監査ログの `parameters` に入れる。
`AUDIT_LOG.APPLICANTS.POST` は「ボディに応募者の氏名・メール（個人情報）が入るため」
`skipBodyParams: true` を付けているのに、GET 側には付いていない。
`?names=` を足すと、プレビューのたびに氏名が 100 件ぶん監査ログに載る。

代わりに、**既存の一覧をそのまま取ってクライアント側で突合する**。

- 監査ログにもアクセスログにも氏名が載らない
- API の変更が要らない（§1.3 の「既存ルートで取得できる場合は新設せず流用する」）
- 判定がクライアントに寄るのは §1.3 のとおり

引くときの注意:

- **`limit` を明示する。** 既定は 20 件なので、そのままだと 20 人しか見ずに同名を取りこぼす
- **本番のフィルタに注意。** 一覧の GET は `getFilteredEmailDomainCondition` で
  `@jsontyper.jp` と `[QA]` で始まる氏名を本番では除外する。除外された応募者は
  同名判定からも漏れ、同じ人をもう 1 人作ってしまう。**表示のためのフィルタを重複判定に流用しない**
  判断が要る（判断事項に挙げた）

#### `POST .../job-applicant-documents` の注意

- `jobApplicantId` と `applicantName` はどちらか一方だけを受ける。両方・両方無しは 400
- `applicantName` のときは `findOrCreateUserByEmail`（ダミーアドレス採番）→ `createManualApplicant`
  → 既存の `attachJobApplicantDocument` の順に呼ぶ。新しい保存ロジックは書かない
- **確定時のサーバー側チェックが同名判定の本体になる。** プレビューはクライアントの判定なので、
  時間差で同名が増える場合も含め、ここで必ずもう一度見る。見つかったら 409 + `code` を返す
- 書類の紐付けが失敗したときの後始末を決める。`createManualApplicant` の前に
  `findOrCreateUserByEmail` が `users` 行も作るため、応募者だけ消すと**氏名だけの users 行が残る**。
  - 案 A: `job_applicants` を論理削除し、`users` は残す（既存の論理削除と揃う。ゴミは残る）
  - 案 B: 先に書類を確定できる状態まで検証してから応募者を作る（失敗の窓を狭める）
- 1 行 1 リクエストにする。要件書 R4-4 の「確定が途中で失敗しても成功分は確定する」を素直に満たせ、
  100 件を 1 リクエストにまとめると Cloud Run のタイムアウトに当たるため

### 画面

- 応募者一覧の「新規応募者登録」の隣に「一括登録」を置く（どちらも既存のフィーチャーゲート内）
- 書類種別は画面上部の Select で **1 回につき 1 種別**。混在するときは種別ごとに分けて実行してもらう
- 100 件のプレビュー表を出すので `Modal` では狭い。`components/shared/fullscreen-modal` を使う
- 進捗は「確定した件数 / 全体」。失敗した行は結果一覧に理由付きで残す

## TODO

### 0. `jobApplicant` の命名を規約に合わせる（先にやる）

`src/app/api/companies/[companyCode]/jobs/[jobCode]/job-applicants/` が API 規約に反している。
このルートを使う前に、改名だけを単独の PR で通す。`job-applicant-documents` も同じ違反をしているので一緒に直す。

違反している点:

| # | 現状 | 規約 |
|---|---|---|
| 1 | `jobApplicant`（camelCase） | 資源名は kebab-case（`conventions.md` §1.1） |
| 2 | 単数形 | 「ID を用いる場合はリソース名を複数形にする」（`api/README.md`）。同階層の資源も `interview-sessions` / `job-entry-movie-configs` / `job-route-urls` / `seminars` / `users` と複数形が優勢 |
| 3 | `route.ts` の JSDoc が `.../applicants` | 実際のパスと違う。GET 側のコメントだけ別名になっている |

**改名先: `job-applicants`**

- [x] ディレクトリを `jobApplicant` → `job-applicants` に改名する
- [x] 参照を差し替える（company-web の 7 箇所）
  - [x] `src/app/api/.../job-applicants/route.ts` … GET 側の JSDoc も実パスに直す
  - [x] `src/app/api/.../job-applicants/__tests__/route.test.ts`
  - [x] `src/libs/job-applicants.ts:31`（`registerJobApplicant` の POST 先）
  - [x] `src/components/features/applicant-list/hooks/use-get-job-applicant.hook.ts:75`（一覧の GET 先）
  - [x] `src/libs/__tests__/job-applicants.test.ts:59`
  - [x] `src/libs/__tests__/role-permission.test.ts:160`
  - [x] `src/types/job-applicant.ts:44` と `src/types/audit-log.ts:195`（どちらもコメント）
- [x] 作業記録側のパス表記も直す（`.claude/work/20260905-applicant-document-ingestion-research.md`）

**外部からの参照は無い。** company-web の `src` 以外（external-api / ilink-frontend / e2e）に
このパスの文字列は無く、BFF ルートで CSRF 前提のため固定 URL を持つ外部連携も無い。
画面から叩く経路だけなので、改名は 1 PR で閉じられる。

#### `job-applicant-documents` も一緒に複数形にする

今回の一連の PR で作ったばかりだが、同じ規約に反している。単数形のまま `[documentId]` を持つため、
上の表の 2「ID を用いる場合は複数形」に当たる。

- [x] ディレクトリを `job-applicant-documents` → `job-applicant-documents` に改名する
- [x] 参照を差し替える
  - [x] ルート 3 本（`route.ts` / `[documentId]/route.ts` / `upload-url/route.ts`）の JSDoc も実パスに直す
  - [x] `src/libs/job-applicant-documents.ts` の `documentBasePath`
  - [x] `src/libs/role-permission.ts` の `MANAGEMENT_READ_API_PATTERNS`（#2686 で足した正規表現）
  - [x] テスト 3 本（route / role-permission / hook のモック）
  - [x] `src/types/job-applicant-document.ts` と `src/types/audit-log.ts` のコメント
- [x] 作業記録のパス表記（`.claude/work/20260918-applicant-document-ingestion-implementation.md`）

ファイル名（`libs/job-applicant-documents.ts` / `types/job-applicant-document.ts`）は API の資源名とは
別の規約なので、**今回は触らない**。`libs/{model}.server.ts`・`types/{model}.ts` は単数形のモデル名で
揃っており（`job-applicant-documents.server.ts` / `job-applicant.ts`）、そちらを崩さない。

こちらも company-web の外に参照は無い。

#### Step 0 とは分けて判断したいこと（この改名で見つけた）

**EVALUATOR が応募者一覧を読める。** `role-permission.test.ts:154-161` が
`GET .../job-applicants` を「read 許可領域 = EVALUATOR 可」として明示している。
この GET は氏名・メールアドレス・ATS ID・招待コードを返す。

一方で兄弟パスの `/jobs/{jobCode}/users`（面談ログの一覧）は `MANAGEMENT_READ_API_PATTERNS` に
入れて HR_STAFF 以上に絞ってある。#2686 で `job-applicant-documents` を同じ扱いにしたのと
同じ食い違いが、応募者一覧本体に残っている。

招待コードについては、`/v/{invitationCode}` も `/i/{invitationCode}` も ilink-frontend 側で
ログイン画面を描画するため、コードだけで入場できるわけではない。ただし一括登録は
**メールアドレスを持たない応募者を大量に作る**（`needsEmailRegistration` が true の状態）ので、
その状態の招待コードが誰に見えてよいかは、一括を入れる前に決めておきたい。

改名でパスが変わるため、`MANAGEMENT_READ_API_PATTERNS` に足すならこの PR と同時が都合がよい。

### 1. 既定として決めたもの（異論があれば変える）

判断が要る 4 点はユーザー確認済みで、前提表の 7〜10 に入れた。残りは既定値を置いて進める。

| 項目 | 既定 | 理由 |
|---|---|---|
| 1 回の上限件数 | **200 件** | 要件は 100 件規模。倍の余裕を見つつ、ブラウザ側の処理時間が読める範囲に収める |
| 取り込めなかった行の持ち出し | **画面表示のみ**。CSV は出さない | まず運用に乗せて、必要になってから足す |
| 同時アップロードの並列度 | **4 本** | ブラウザの同時接続数の範囲。増やしても署名付き URL の発行が律速になる |
| 紐付け失敗時のロールバック | **`job_applicants` を論理削除し、`users` は残す** | `findOrCreateUserByEmail` が作る `users` 行まで消すと他の応募との関係が壊れる。既存の論理削除の作法にも揃う |

### 2. API（新設なし）

- [x] `GET .../job-applicants` は**変更しない**。プレビューは既存の一覧をそのまま使う
  - [x] 呼び出し側で `limit` を明示する（既定 20 件のままだと同名を取りこぼす）
- [x] `POST .../job-applicant-documents` のボディに `applicantName` を追加
  - [x] `jobApplicantId` と排他にする。両方指定・両方未指定は 400
  - [x] `applicantName` のときは `findOrCreateUserByEmail`（ダミーアドレス採番）→ `createManualApplicant`
        → 既存の `attachJobApplicantDocument` の順に呼ぶ。新しい保存ロジックは書かない
  - [x] 確定の直前にもう一度同名チェックを行い、見つかったら 409 + `code` を返す
  - [x] 書類の紐付けが失敗したら、作った応募者を消して行ごと失敗にする（書類の無い応募者を残さない）
  - [x] `withAuditLog` の `skipBodyParams: true` は既に付いている（氏名が入るので外さない）
- [x] `DOCUMENT_SOURCE` に `admin_bulk` を追加し、ラベルを「一括登録」にする
  - [x] `job_applicant_documents.source` は `VARCHAR(50)` なので **DB の変更は不要**
  - [x] `applicantName` で新規作成したときだけ `admin_bulk` を入れる。**クライアントからは受け取らない**
        （#2689 の「経路は入口ごとにサーバーが決める」を崩さない）
  - [x] 「`applicantName` を使う = 一括画面から」という前提でサーバーが判定している旨をコメントに残す。
        別の呼び出し元が増えたらこの前提が崩れる
  - [x] ドロワーの「経路」列は `DOCUMENT_SOURCE_LABELS` 経由なので、ラベルを足せばそのまま出る

### 3. 型・クライアント

- [x] `types/job-applicant-document.ts` に一括登録の DTO と行の状態を追加
- [x] 氏名の取り出しと正規化を `types/` 側の純粋関数にする（サーバーとクライアントで同じ物を使う）
- [x] `libs/job-applicant-documents.ts` にプレビューと確定の呼び出し口を追加

### 4. 画面

- [x] `components/features/applicant-document-bulk-registration/` を新設
  - [x] ファイル選択（複数）・書類種別の Select・プレビュー表・進捗・結果一覧
  - [x] hook（`use-bulk-registration.hook.ts`）とそのテスト
  - [x] Storybook（meta に `title` を書かない）
- [x] 応募者一覧に「一括登録」ボタンを追加。既存のフィーチャーゲート内に置く
- [x] 登録後に一覧を再取得する

### 5. 確認（**完了**）

- [x] 同じ登録名の応募者が既にいる募集での見え方
- [x] 同じ登録名のファイルを 2 つ選んだときの見え方
- [x] ダミーアドレスで作られた応募者が一覧に出て、招待 URL から入場できること
- [x] ドラッグ&ドロップの見え方（#2712）
- [x] 文字サイズは `text-*` で書く（`typography-*` はフォントサイズが効かない。
      `.claude/` のメモ `typography-utils-drop-font-size` 参照）

対象外にしたもの:

- 100 件で確定したときの所要時間と、途中で 1 件失敗させたときの挙動
  （2026-09-21 にユーザー判断で不要）

確認に使ったダミーファイルは `.claude/logs/dummy-resumes/`（20 名ぶんの xlsx と PDF）。
登録名はすべて `{姓} {名}` の空白入りで、32 文字以内・姓と名の空白区切りのルールを通る。

## 今回やらないこと

| # | 内容 | 理由 |
|---|---|---|
| 1 | 既存応募者への紐付け（置き換え） | ユーザー判断。同名は「取り込めなかった人」として出すに留める |
| 2 | 突合ルールの設定画面・`job_document_matching_rules` | 同上。ファイル名ルールは `{氏名}.{拡張子}` 固定 |
| 3 | LLM によるファイル内容の解釈 | company-web に LLM SDK も PDF/Excel のテキスト抽出も無い |
| 4 | ATS ID・メールアドレスでの突合 | 氏名だけを扱う |
| 5 | 画像 PDF の警告 | 検出手段が無い |
| 6 | 一括専用の API 新設 | 既存の `GET .../job-applicants` と `POST .../job-applicant-documents` で足りる |

## 気づいた点（この TODO の範囲外）

- 「新規応募者登録」モーダル（`applicant-registration-modal.tsx`）が `typography-label14bold` /
  `typography-body13regular` を使っており、フォントサイズが効いていない。書類ドロワーは #2687 で
  直したが、こちらは未対応
- 同名の応募者を 2 人作れてしまう状態は今も同じ。1 名ずつの登録でも同名チェックは無い。
  今回は一括側にだけ入れる想定だが、1 名ずつ側にも要るなら別途
- **応募者一覧の GET は検索語が監査ログに載る。** `AUDIT_LOG.APPLICANTS.POST` は氏名・メールを
  理由に `skipBodyParams: true` を付けているのに、GET は `?search=` が素通しで `parameters` に入る。
  今回は `?names=` を足さない判断でこの問題を増やさずに済むが、既存の穴としては残っている
- **一覧 GET の `limit` に上限が無い。** `parseInt(searchParams.get('limit') || '20', 10)` で
  そのまま `take` に渡している。プレビューで大きい `limit` を使うなら、上限を決めておきたい
