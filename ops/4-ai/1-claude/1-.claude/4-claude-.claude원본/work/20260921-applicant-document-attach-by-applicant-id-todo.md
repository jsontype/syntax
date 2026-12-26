# 応募者IDで既存の応募者に書類を紐付ける TODO

作成日: 2026-09-20
最終更新: 2026-09-22
ステータス: **実装完了（Step 0 / A / B / C すべて `release/20260929` にマージ済み）。確認は一部残り**

一括登録（`20260920-applicant-document-bulk-registration-todo.md`）の後続。
**突合キーを応募者ID 一本にし、既存の応募者に書類を紐付けられるようにする。**

当初は登録名での突合を想定していたが、同姓同名を人が解消できないため ID に切り替えた
（2026-09-21 にユーザー判断）。

## 全体の順序

| Step | 内容 | PR |
|---|---|---|
| **0** | ATS の選択に「その他」を足し、それを選んだ企業で応募 URL と応募者ID列が出るようにする | [#2720](https://github.com/jsontyper/ilink/pull/2720) |
| **A** | 応募者ID列の出し分けを Step 0 の「その他」に繋ぐ | [#2720](https://github.com/jsontyper/ilink/pull/2720) |
| **B** | ファイル名を `{ID}_{登録名}.{拡張子}` にする。新規作成時は ID も保存する | [#2723](https://github.com/jsontyper/ilink/pull/2723) / [#2724](https://github.com/jsontyper/ilink/pull/2724) |
| **C** | ID で既存の応募者を引き当てて紐付ける | [#2725](https://github.com/jsontyper/ilink/pull/2725) |
| — | E2E（応募者一覧・一括登録） | [#2726](https://github.com/jsontyper/ilink/pull/2726) |
| — | 手動確認の手順 | [#2737](https://github.com/jsontyper/ilink/pull/2737) / [#2738](https://github.com/jsontyper/ilink/pull/2738) |

## 確定している前提

| # | 項目 | 決定 | 根拠 |
|---|---|---|---|
| 1 | 突合キー | **`job_applicants.applicant_id` のみ** | 登録名は突合に使わない（2026-09-21） |
| 2 | 登録名の役割 | **検証のみ。** ID で引いた相手が本当にその人かを確かめる | 同上 |
| 3 | ID が一致し登録名が違う行 | **取り込まない。** 理由を出す | 同上。ID の取り違えで**別人の履歴書をその人に紐付ける**のは個人情報事故 |
| 4 | ID が無いファイル | **受け付けない** | 同上。突合キーが無いものは扱わない |
| 5 | 新規作成時の ID | **保存する** | 保存しないと、作った直後の応募者が ID 無しになり次回の取り込みで引けない |
| 6 | 同じ ID の応募者が 2 人以上 | 取り込まない | どの人か決められない |
| 7 | ID 列の出し方 | **ATS の選択に「その他」を足し、それを選んだら出す** | 同上 |
| 8 | 「その他」のときの応募 URL | **出す**。`generateJobUrl` に例外を入れる | 連携の実体が無く、応募者は公募 URL から入るため |
| 9 | 受け取った経路（`source`） | **`admin` に一本化。** `admin_single` / `admin_bulk` は廃止 | 画面ごとに分ける意味が無い（2026-09-21） |
| 10 | 同一内容の判定 | **確定前のチェック段階で行ごとに出す** | 一括では全体をまとめて評価しても意味をなさない（2026-09-21） |

### 応募者側の ID 入力は考慮しない

`applicant_id` は本来、応募者が入場時に自分で入力する番号で、その導線（`enter-name-with-applicant-id`）が
既にある。**今回はそちらとの整合は考慮しない。** 応募者側に ID を入力させる機構も作らない。

そのため `applicant_id` の書き手は**一括取り込みだけ**という前提で設計する。本人が別の番号を
入れたときに何が起きるかは、この TODO の範囲外。

### `client_entry_id` ではない

`job_applicants` には ID 列が 2 つある。**混同しないこと。**

| 列 | 意味 | 画面 |
|---|---|---|
| `applicant_id` | 応募者番号（受験番号・マイページID 等） | 応募者一覧の「ATS ID」列に出る |
| `client_entry_id` | ATS 連携で受け渡される識別子 | 出ない |

突き合わせるのは **`applicant_id`**。index もある。

なお `libs/ats-report-access.server.ts` が `where: { applicantId: clientEntryId }` と、
`client_entry_id` の値で `applicant_id` を引いている。2 つの列の使い分けが崩れていないか、
Step A の前に確認したい。

### ATS の選択と応募者ID列は今は繋がっていない

**この 2 つは別々の仕組み**で、そのままでは連動しない。Step 0 で繋ぐ。

- 応募者ID列の表示は `showApplicantId = isEnterNameWithApplicantIdUrl(job.interviewSetupUrl)`。
  **募集の「面接前の情報入力画面」の設定**で決まる
- ATS の選択（`company.atsIntegration`）は ATS 連携の設定で、ID 列とは繋がっていない

さらに `atsIntegration` を選ぶと 2 つの副作用がある。**どちらも Step 0 で手当てする。**

| 副作用 | 手当て |
|---|---|
| `generateJobUrl` が `atsIntegration !== null` のとき**空文字を返す**ため、**応募 URL が出なくなる** | 「その他」のときは URL を出す例外を入れる |
| `atsIntegration` は **Company 単位**（`company.ats_integration`）なので、企業内の全募集に効く | 仕様として受け入れる |

2 つ目は特に注意が要る。募集編集画面の ATS 選択は、見た目は募集の設定だが
`updateCompanyAtsIntegration(existingJob.companyId, ...)` で **Company の行を更新している**。
1 つの募集で「その他」を選ぶと、同じ企業の他の募集の応募 URL と ID 列の出方も変わる。

## 設計

### ファイル名のルール

```
{ID}_{登録名}.{拡張子}
```

**ID は必須。** `_` が無いファイルは取り込まない。

**最初の `_` で切る。** 登録名の文字種は制限していないので `_` を含みうるが、区切りを
「最初の 1 つ」に固定すれば解釈が一意に決まる。

ID 側の形式は検証しない。応募者IDの桁数・文字種は ilink-frontend の
`APPLICANT_ID_VALIDATION_RULES` に**企業コード単位**で定義されていて company-web は知らない。
ここで独自ルールを作ると企業ごとの実態とずれる。

登録名側は現行の検証（32 文字以内・姓と名の間に空白）をそのまま通す。

### 突合

```
applicant_id で完全一致を引く
├ 1 人  → 登録名も一致する？
│         ├ する  → その応募者に紐付ける
│         └ しない → 取り込まない（ID と登録名が食い違う）
├ 0 人  → 新規作成する（ID も保存）
└ 2 人+ → 取り込まない（候補が複数）
```

登録名の比較は `normalizeApplicantName` を**両側に通してから**行う。片側だけだと
「全機現　太郎」と「全機現 太郎」が食い違い扱いになる。

### 行の状態

| 状態 | 条件 |
|---|---|
| 既存に紐付ける | ID が 1 人に一致し、登録名も一致 |
| 新規登録する | ID が誰にも一致しない |
| 取り込まない（ID が無い） | ファイル名に `_` が無い |
| 取り込まない（ID と登録名が食い違う） | ID は一致するが登録名が違う |
| 取り込まない（候補が複数） | 同じ ID の応募者が 2 人以上 |
| 取り込まない（バッチ内で重複） | 選んだファイルの中に同じ ID が 2 つ以上 |
| 取り込まない（同一内容） | その応募者に同じ内容の書類が既にある |
| 取り込まない（登録名・形式・サイズ） | 現行どおり |

プレビューで「新規登録」と「既存に紐付け」を見分けられるようにする。

### 同一内容の事前判定

**確定を押す前に、行ごとに「同じ内容の書類が既にある」ことを出す。**

今はサーバーが確定時に `content_hash` を突き合わせて `duplicated: true` を返すが、
画面はそれを見ておらず「登録しました」と出している。

事前に出すには次の 2 つが要る。

1. 書類一覧の API が `contentHash` を返す。`JOB_APPLICANT_DOCUMENT_SELECT` は既に
   `contentHash` を引いているが、`toItem` が DTO に載せていないので足す
2. クライアントがファイルの SHA-256 を計算する（`crypto.subtle.digest`）

**ハッシュを計算するのは「既存に紐付ける」行だけでよい。** 新規作成の行には比較相手がいない。
ID を解決してから対象を絞れば、読むファイルの数を減らせる。

確定時のサーバー側判定はそのまま残す。プレビューからの時間差で同じ内容が入ることがあり、
そこが最後の砦になる。

### `source` を `admin` に一本化する

現在は入口ごとに `admin_single` / `admin_bulk` を分けているが、画面で区別する意味が無いため
**`admin` に統一する**。

- `DOCUMENT_SOURCE` を `ADMIN: 'admin'` / `EXTERNAL: 'external'` にする
- ラベルは「管理画面」「外部連携」
- サーバーはボディの形で経路を推測する必要がなくなる。**`job-applicant-documents/route.ts` の
  分岐に付けた「別の呼び出し元が `applicantName` を使い始めるとこの対応が崩れる」という
  但し書きも消える**
- `source` は `VarChar(50)` なので **DB の変更は不要**
- 開発環境に残る `admin_single` / `admin_bulk` の行は、画面のフォールバック
  （`DOCUMENT_SOURCE_LABELS[...] ?? document.source`）で生の値が出る。未リリースなので直さない

### API

`POST .../job-applicant-documents` は既に `jobApplicantId`（既存に付ける）と `applicantName`
（新しく作って付ける）の排他で受けられる。**既存に付ける経路はそのまま使える。**

Step B で `applicantName` 経路に `applicantId` を足す。

版の扱いも既存の `attachJobApplicantDocument` がそのまま効く。

- 同一 応募者 × 書類種別 → `version` が積み上がる。**上書きではない**
- 同一内容（`content_hash` 一致）→ 新しい版を作らず `duplicated: true` を返す

## TODO

### Step 0. ATS の選択に「その他」を足す

ATS 連携の実体は無いが、応募者ID を運用で使っている企業向けの選択肢。
**これを選ぶと応募 URL と応募者ID列の両方が出る。**

- [x] `types/ats-integration.ts` に `ATS_TYPE_OTHER = 'other'` を足す
  - [x] `ATS_PARAM_MAPPING` にラベル付きで登録する。`ATS_OPTIONS` はこのマップから作られるので、
        足すだけで選択肢に出る
  - [x] `identifierKey` / `atsTypeKey` / `apiEndpoint` は連携の実体が無いので意味を持たない。
        **company-web 内ではこの 3 つはどこからも参照されていない**（確認済み）が、値に意味が
        無いことをコメントで明示する
  - [x] `isAtsType` が通るようになるので、募集 API（`jobs/route.ts` / `jobs/[jobCode]/route.ts`）の
        検証は自動で通る。`ats_integration` は `VarChar(50)` なので **DB の変更は不要**
- [x] `generateJobUrl`（`libs/jobs.ts`）に例外を入れる
  - [x] 今は `atsIntegration !== null` で空文字を返す。**「その他」のときは URL を出す**
  - [x] 「ATS から入場するので公募 URL が無い」という前提が「その他」には当てはまらないことを
        コメントに残す。条件を変えるので、理由が無いと元に戻される
- [ ] ilink-frontend 側で `ats=other` が悪さをしないか確認する
  - [ ] `/oauths/*` の入場経路が `ats` クエリと `ATS_COOKIE_NAMES` を見ている
  - [ ] 「その他」は連携の実体が無いため、応募者は**公募 URL から入る**想定でよいか確認する

### Step A. 応募者ID列を出せるようにする

**判定が 3 箇所に散っている。** 同じ式が別々に書かれているので、まず 1 箇所にまとめる。

| 箇所 | 用途 |
|---|---|
| `app/api/.../jobs/[jobCode]/job-applicants/route.ts:59` | 応募者一覧 |
| `app/api/.../jobs/[jobCode]/users/route.ts:153` | 面談ログの一覧 |
| `libs/composites/interview-log/csv.server.ts` | 面談ログの CSV |

- [x] 判定を 1 箇所にまとめる。`isEnterNameWithApplicantIdUrl(job.interviewSetupUrl)` に
      「または `company.atsIntegration === 'other'`」を足した形にする
  - [x] 3 箇所とも `job` は引いているが `company.atsIntegration` は引いていない。select に足す
- [ ] 応募者一覧・面談ログ・面談ログ CSV の 3 つで列が出ることを確認する
- [ ] `libs/ats-report-access.server.ts` が `applicant_id` を `client_entry_id` の値で引いている
      意図を確認する

### Step B. `{ID}_{登録名}.{拡張子}` に対応する

- [x] `types/job-applicant-document.ts` にファイル名の解釈を足す
  - [x] 最初の `_` で ID と登録名に割る。`_` が無ければ ID 無しとして取り込まない
  - [x] 戻りを `{ applicantId: string; applicantName: string } | null` にする
  - [x] 登録名側の検証（32 文字・姓名の空白区切り）は現行のまま通す
  - [x] テスト: ID 付き / `_` 無し / `_` が複数 / ID が空（`_太郎.pdf`）/ 登録名が空（`123_.pdf`）
- [x] `POST .../job-applicant-documents` の `applicantName` 経路に `applicantId` を足す
  - [x] `createManualApplicant` が `applicantId` を受けられるようにする
- [x] `DOCUMENT_SOURCE` を `admin` / `external` に変える
  - [x] ルートの経路推測の分岐と但し書きを消す
- [x] プレビューの表に ID 列を足す

### Step C. ID で既存の応募者に紐付ける

- [x] 一覧の取得を ID 付きに変える。戻りは `Map<applicant_id, { jobApplicantId, applicantName }[]>`
  - [x] `fetchJobApplicantNames` は実態と合わなくなるので名前を変える
  - [x] `limit` を明示する点と、本番の表示フィルタで隠れた応募者は拾えない点は現行のまま
- [x] 突合を ID 一本にする。登録名は一致の検証にだけ使う
- [x] `BULK_ROW_BLOCKER` を整理する
  - [x] 追加: ID が無い / ID と登録名が食い違う / 候補が複数 / 同一内容
  - [x] 削除: `APPLICANT_NAME_EXISTS`（登録名では突合しなくなるため）
  - [x] `DUPLICATED_IN_BATCH` は判定を登録名から ID に変える
- [x] 同一内容を確定前に判定する
  - [x] 書類一覧の DTO に `contentHash` を足す（`toItem` が載せていない）
  - [x] クライアントで `crypto.subtle.digest('SHA-256', ...)` を計算する
  - [x] **「既存に紐付ける」行だけ**ハッシュを計算する
- [x] 確定の呼び出しを、行ごとに `jobApplicantId` / `applicantName` + `applicantId` で出し分ける
- [x] プレビューと結果で「新規登録」と「既存に紐付け」を見分けられるようにする

### 確認

手順は `20260922-applicant-document-bulk-registration-manual-check.md`。
2026-09-22 にローカルで通した分を消化済みにしている。

- [x] `_` の無いファイルが取り込まれないこと
- [x] ID が誰にも一致しないファイルで、ID 付きの応募者が新規作成されること
- [x] ID は一致するが登録名が違うファイルが、理由付きで取り込まれないこと
- [x] 同じ内容の書類が既にある行が、**確定前に**「同一内容」として出ること
- [ ] ATS の選択に「その他」が出て、選んで保存できること
- [ ] 「その他」を選んだあと、応募 URL が出ること（他の ATS を選ぶと出ないままであること）
- [ ] 「その他」を選ぶと**同じ企業の他の募集**にも効くこと（Company 単位である確認）
- [ ] **ID が 1 人に一致し登録名も合うファイルで、その人に紐付くこと**
      （2026-09-22 の確認では、ID が一致する行が同一内容で弾かれたため**成功経路を見ていない**）
- [ ] 応募者一覧以外（面談ログ・面談ログ CSV）で応募者ID列が出ること
      （応募者一覧に出ることだけ確認済み。ただし出ている理由が
      「情報入力画面のURL」側か「その他」側かは未切り分け）
- [ ] 同じ ID の応募者が 2 人いる募集で、取り込まれないこと
- [ ] 同じ種別の書類を持つ応募者に別内容で入れて、版が積み上がること（上書きされないこと）
- ~~「経路」列が「管理画面」になること~~
      → **列そのものを削除した**（[#2749](https://github.com/jsontyper/ilink/pull/2749)）ため確認不要

## 実装で設計から変わったところ

| 項目 | 設計時 | 実装 | 理由 |
|---|---|---|---|
| 応募者ID列・応募URLの出し分け | `atsIntegration === 'other'` を直接比較 | `ATS_PARAM_MAPPING` に `shouldShowApplicantId` / `shouldShowJobUrl` を持たせ、`getAtsBehavior()` で引く | 種別を増やすときにロジックを触らずに済む。必須フィールドなので設定漏れは tsc が止める |
| マッピングに無い `ats_integration` | 想定していなかった | 安全側（どちらも出さない）に倒したうえで `console.error` を出す | **ilink-frontend にだけある `kanrikun` が実在する。** 例外にすると応募者一覧・募集一覧・面談ログが 500 になり、判定の重さに釣り合わない |
| ファイル名の解釈 | `indexOf` / `slice` | 正規表現 1 本（`APPLICANT_FILE_NAME_PATTERN`）に寄せる | 命名規則が変わったときに差し替える場所を 1 箇所にする |
| `source` の表示 | 「経路」列に出す | 列ごと削除（[#2749](https://github.com/jsontyper/ilink/pull/2749)） | 事前登録しか扱わない画面で値が実質 1 種類に寄るため |

`DOCUMENT_SOURCE_LABELS` は列の削除で参照元が自分のテストだけになった。消すかは保留。

## 積み残し

- **`kanrikun` を `ATS_PARAM_MAPPING` に足すか。** 足さない判断をしたので、管理くん連携の企業では
  リクエストごとに `console.error` が出続ける。検知としては機能するが、既知の状態の通知になる
- **ilink-frontend の ATS 種別一覧と company-web の一覧がずれている。**
  `kanrikun` は ilink-frontend だけ、`other` は company-web だけ

## 今回やらないこと

| # | 内容 | 理由 |
|---|---|---|
| 1 | 応募者ID の形式検証 | 桁数・文字種は ilink-frontend に企業コード単位で定義されていて company-web は知らない |
| 2 | 応募者側に ID を入力させる機構 | 今回は作らない。`applicant_id` の書き手は一括取り込みだけという前提 |
| 3 | 本人が入場時に別の ID を入れたときの整合 | 2 と同じ理由で範囲外 |
| 4 | ATS 選択を募集単位にする | `company.ats_integration` は Company 単位。分けるなら schema から変わる |
| 5 | 登録名での突合 | 同姓同名を人が解消できない。登録名は検証にだけ使う |
| 6 | 突合ルールの設定画面・`job_document_matching_rules` | ファイル名ルールは固定のまま |
| 7 | LLM によるファイル内容の解釈 | company-web に LLM SDK も PDF/Excel のテキスト抽出も無い |
| 8 | メールアドレスでの突合 | ID だけを扱う |
| 9 | 書類の差し替え（上書き） | 版を積み上げる現行の挙動を変えない |

## 前提として引き継ぐ既知の穴

一括登録（前段）から引き継ぐもの。今回も解消しない。

- **本番の表示フィルタで隠れた応募者**（`@jsontyper.jp` / `[QA]` 始まり）は突合から漏れる。
  その人には紐付かず新規に作られる
- **応募者 10,000 人超の募集は取りこぼす**（`limit=500` × 20 ページで打ち切り）
- **書類を論理削除しても GCS の実体が残る。** `company_id=…/user_id=…` の階層は prefix 削除の
  ために選んだ並びなのに、消すコードがどこにも無い
