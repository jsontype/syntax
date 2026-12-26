---
name: qa-review
description: PR（引数で渡された PR、無ければ現在のブランチ）の差分をレビューし、QAシートにコピペ可能なQA確認観点を生成するスキル。「/qa-review」コマンドで手動呼び出し。QAシートに1発で貼り付けられる11カラムのTSVを生成してpbcopyする。差分分析、QA観点生成、レビュー準備に関する質問で発動。「/qa-share」で呼ぶセッションモードでは、このセッションで実装した内容をQAさん向けの観点テキスト（▪️環境/▪️観点/▪️URL）にまとめてpbcopyする。QAさんへの観点共有・実装内容のQA向け整理でも発動。
---

# QA Review Skill (wing monorepo)

対象の PR（引数で渡された PR。無ければ現在のブランチの PR）の差分を分析し、QAシートにコピペ可能な形式でQA確認観点を生成する。

**前提:** wing は monorepo（`services/company-web` Next.js + `services/external-api` FastAPI + `infra` Terraform）。
- company-web は **企業向け** Web アプリ（管理画面・レポート閲覧）
- external-api は ATS/OAuth 連携用 API
- 応募者の面接実行画面は別リポジトリ（wing-frontend）

以下はブランチ差分モード。セッションモード（`/qa-share`）は後述。

## ワークフロー

1. 対象の PR を決め、差分と反映先ブランチを取得
2. 行のまとめ方を決める（関連する PR は 1 行にまとめる）
3. 変更内容を分析
4. 環境と観点を決定
5. QA用URLを生成（募集は DB で確かめたものだけを書く）
6. QAシート用の11カラムTSVを生成（関連slack はこのセッションの会話から拾う）
7. 変更が QA環境に届いているか（backmerge 済みか）を確かめ、届いていなければ backmerge を促す
8. QAシートに渡す（TSVをクリップボードに自動コピーする。Google Sheets のツールが使えるときは、シートへ直接書き込むこともできる）

## Step 1: 対象の PR と差分を取得

対象は次の順で決める。

- 引数に PR の URL・番号がある: その PR。複数あればすべて対象にする。wing・wing-ai-backend の PR も同じ手順で扱う
- 引数が「〜の件」のような指定: このセッションで作成・更新した PR から、その件の PR を選ぶ
- 引数なし: 現在のブランチの PR。PR が無ければ現在のブランチの差分

```bash
# PR があるとき（{pr} は PR の URL。現在のブランチの PR なら省略できる）
gh pr view {pr} --json url,title,body,baseRefName,author,state,files
gh pr diff {pr}

# PR が無いとき（{base} は PR を出す予定の反映先ブランチ。main とは限らない）
git diff origin/{base}...HEAD --name-only
```

手元のブランチが PR と違うとき（引数で渡された PR、マージ済みの PR）は、変更ファイルを `git show origin/{反映先ブランチ}:{path}`（未マージなら PR のブランチ）で読む。手元のファイルは別の版のことがある。

## Step 2: 行のまとめ方を決める

QAシートの 1 行は、PR ではなく、**QAさんが一続きの操作で確かめる変更**に対応させる。

- 対象の PR が複数でも、同じ変更の一部（フロントとバックエンド、あとから足した修正の PR など）なら 1 行にまとめる。迷ったら 1 行にする
- 行を分けるのは、リリース日が違うときと、確かめるサービスが違うとき（ミライ就活と AI面接 など）だけ

## Step 3: 変更内容を分析

変更ファイルを読み、以下を特定する：
- 対象サービス（company-web / external-api / infra）
- 変更の種類（機能追加/バグ修正/UI変更/API変更/設定変更/インフラ変更）
- 影響範囲（全環境/特定環境）
- 確認が必要な項目

## Step 4: 環境判定ルール

### company-web (Next.js)

| 変更パス/内容 | 環境 |
|---------------|------|
| `services/company-web/prisma/`, 認証関連, `middleware.ts` | 全環境（企業管理画面） |
| `services/company-web/src/app/(entry)/` | 企業管理画面（ログイン後） |
| `services/company-web/src/app/(ats)/` | ATS/OAuth 連携 |
| `services/company-web/src/app/(entry)/jobs/` | 募集管理 |
| `services/company-web/src/app/(entry)/company-report/` | 面接レポート |
| `services/company-web/src/app/api/` | 企業管理画面のBFF API |
| `services/company-web/src/components/shared/` | 企業管理画面全体 |
| `services/company-web/src/components/features/` | 該当機能ページ |

### external-api (FastAPI)

| 変更パス/内容 | 環境 |
|---------------|------|
| `services/external-api/app/api/` | ATS/外部連携API |
| `services/external-api/app/services/` | ATS/外部連携API（ロジック） |
| `services/external-api/app/models/` | 全環境（DBスキーマ依存） |

### インフラ (Terraform)

| 変更パス/内容 | 環境 |
|---------------|------|
| `infra/environments/development/` | QA環境 |
| `infra/environments/staging/` | ステージング環境 |
| `infra/environments/production/` | 本番環境 |
| `infra/modules/` | 全環境（適用先による） |

### ほかのリポジトリの PR

| 変更パス/内容 | 環境 |
|---------------|------|
| wing-frontend の変更 | 変更した画面のサービス（AI面接・ミライ就活・jobsite-a。共通の部品・認証は全環境） |
| wing-ai-backend の `app/yaml/interviews/custom/config.{企業}.yaml` | AI面接(企業設定のみ) |
| wing-ai-backend の共通の処理 | 全環境 |

## Step 5: QA用URLの生成

変更内容に関連するQA確認用URLを生成する。募集を指す URL（企業管理画面の `/jobs/{jobCode}/...` を含む）は、**DB で「観点を確かめられる設定であること」を確かめた募集だけ**を書く。応募者として受験する観点なら、「いま入場できること」も確かめる。過去の QA 観点や記憶にある募集コードは、募集期間が切れていたり設定が変わっていたりするので、そのまま書かない。

### ベースURL

企業管理画面（company-web）と応募者画面（wing-frontend）の URL は、[session-qa-points.md](references/session-qa-points.md) の「▪️ URL」の表を使う。

### external-api ベースURL

| 環境 | URL |
|------|-----|
| QA環境 | `https://api-nest-development-000000000000.asia-northeast1.run.app` |
| ステージング | `https://api-nest-staging-000000000000.asia-northeast1.run.app` |
| 本番環境 | `https://api-entry-interview-production-000000000000.asia-northeast1.run.app` |

### URL生成パターン

**company-web ページ変更:**
- 該当ルート（例: `/jobs/[jobCode]/dashboard`）に、下の「募集を DB で確かめる」で確かめた募集の `job_code` を当てたURLを記載
- 募集が複数ある場合は代表ケースを2件まで列挙

**company-web BFF API変更:**
- API を呼び出すページのURLを記載（直接APIを叩く検証ではなく、UI経由でのQA）

**external-api 変更:**
- ATS/OAuth 連携経由でしか到達できないため、連携元（ATS側の操作 or OAuthフロー）の手順を観点に記載
- URLは external-api のエンドポイントを参考情報として記載

**インフラ変更:**
- 対応する環境のスモークテストURLを記載

### 募集を DB で確かめる

`sh/qa-jobs.sh` が QA環境（`dev`）と本番環境（`prod`）の DB を読む。▪️ URL に書く環境ごとに実行する。列と項目の意味は `--help` で出る。

```bash
# 企業の募集を、入場できるか（enterable）と面接まわりの設定つきで一覧する（最大 30 件）
bash .claude/skills/qa-review/sh/qa-jobs.sh dev --company {companyCode}
# 企業の中で、その面接画面へ進む募集に絞る
bash .claude/skills/qa-review/sh/qa-jobs.sh dev --company jsontyper --url /interview/trial-career
# 企業が決まっていないとき: その面接画面へ進む入場できる募集を、企業をまたいで探す
bash .claude/skills/qa-review/sh/qa-jobs.sh dev --url /v2/interview/ap/custom
# 面接以外の画面（マイページ・応募フォームなど）: 採用フローの順路にその画面がある募集を探す
bash .claude/skills/qa-review/sh/qa-jobs.sh dev --step myPage
# URL に書く募集を 1 件ずつ確かめる（設定の全項目と entry_url が出る）
bash .claude/skills/qa-review/sh/qa-jobs.sh dev --job {jobCode}
```

1. **候補を出す**
   - このセッションで動作確認に使った募集があれば、それを最初の候補にする
   - 企業設定の変更: その企業を `--company` で引く。募集が複数ある場合（新卒・中途等）は、それぞれを候補にする
   - 全環境向けの変更: 社内の検証用企業（`--company jsontyper`）から、代表的な募集を 1〜2 件選ぶ。変更した面接画面が決まっていれば `--url` を併せて付ける（jsontyper は募集が多く、一覧の 30 件に入らない募集がある）
   - 特定の機能を使う企業が分からない変更: その面接画面を `--url` だけで引き、企業をまたいで探す
   - 面接以外の画面の変更（マイページ・面接履歴・応募フォームなど）: 順路にその画面がある募集を `--step` で引く
2. **選ぶ**: `enterable` が true で、観点を確かめられる設定の募集を選ぶ
   - 実際に進む面接画面は `interview_screen` に出る。変更した画面へ進む募集を選ぶ
   - スマホの観点は `smartphone`、チュートリアルは `tutorial`、DB アジェンダは `db_agenda` を見る
   - `period_end_jst` がリリース日より前の募集は選ばない（QA の途中で期間外になる）
   - 条件の違う募集（上限あり・なし、設定のオン・オフ）がそろわないときは、1 つの募集の設定を管理画面で切り替えて確かめる書き方にする。観点に「事前準備」と「確認後に元へ戻す」を書く
3. **1 件ずつ確かめて写す**: 選んだ募集を `--job` で引き、観点に関わる設定（`interview_screen`・`route_urls`・`job.interview_end_url`・`job.interview_limit`・`job.requires_submission` など）を読む。合っていれば、出力の `entry_url` をそのまま ▪️ URL に写す。募集コードを手で組み立てない。必要に応じて追加クエリパラメータを付与する（例: `&stt_ver=v1`, `&interview_scene=student`）。企業管理画面の URL は、確かめた募集の `job_code`（一覧の `job_code` 列。`--job` では `job.code`）をルートに当てて書く。応募者として受験しない観点なら、`enterable` が false で `entry_url` が出ない募集でもよい
4. **確かめていない URL は書かない**: 条件に合う募集が無い環境と、DB を読めなかった環境は、URL の代わりに `（確認できる募集なし：{必要な設定}）` と書き、チャットで伝える

### 本番環境の募集

- 本番環境も QAさんに確かめてもらう前提で、確かめた募集の URL を書く。企業の実際の募集でよく、ATS 連携のある企業の募集も書いてよい。ATS への送信は、入口で連携用の token・ID を受け取った受験だけが対象になる
- loginless・招待コードの入口の URL を本番環境に書くときは、チャットでその旨を伝える。この入口では、メールアドレスが `@member-7` にならない（`example.jp` のまま）ことがある
- 本番の DB 読み取りが権限で拒否されたときは、別の方法で読もうとしない。ユーザーに `! bash .claude/skills/qa-review/sh/qa-jobs.sh prod --company {companyCode}` の実行を頼み（コマンドを pbcopy する）、出力から選んだ募集の `--job` も同じように頼む。待たずに先へ進むときは、本番環境の行を `（確認できる募集なし：本番の DB を読めていない）` にする

## Step 6: 出力フォーマット（QAシート 11カラム TSV）

QAシートの行に1発で貼り付けられる、**タブ区切り・ヘッダー行なし**の TSV を生成する。1項目 = 1レコード。
記載先は、スプレッドシート「AI QA進捗」の「リリース管理」タブの A〜K 列（見出しは 6 行目）。J・K 列は AI面接のリリース日と確認status で、その右の L〜O 列（jobsite-a・ミライ就活のリリース日と確認status）、P 列（数式）、Q 列（備考）は書かない。

| # | カラム | 値 |
|---|--------|-----|
| 1 | リポジトリ | PR のリポジトリ名（プルダウン列。`wing` / `wing-frontend` / `wing-ai-backend` のどれか）。複数のリポジトリの PR をまとめた行は、変更の中心になっている PR のリポジトリ |
| 2 | 反映先ブランチ | PRのベースブランチ（`main` または `release/YYYYMMDD`）。複数の PR をまとめた行は、1 列目と同じ PR のもの |
| 3 | 項目 | 変更内容の説明（改行なしの1行） |
| 4 | QA確認観点 | ▪️環境 / ▪️観点 / ▪️URL の複数行テキスト。セル内改行を含むため**全体をダブルクォートで囲む**（内部の `"` は `""` にエスケープ） |
| 5 | PR | PRのURL。複数の PR をまとめた行は、セルをダブルクォートで囲み、セル内改行で並べる |
| 6 | 開発担当 | PR作成者の姓（シートの表記に合わせる。複数人なら `井出, 道谷`）。Step 1 の `author.login` から決める：`Orust` → `井出`、`Hiroki9759` → `岩名`、`en-yuma-ogawa` → `小川`、`masanari9256` → `道谷`。ここに無い人は `author.name`（空なら `author.login`）のまま書いてチャットで伝える。PRなしの場合は `git config user.name`（`TatsuroIde` → `井出`） |
| 7 | QA環境確認 | 固定値 `QA確認待ち`（プルダウン列） |
| 8 | 関連slack | この項目の経緯が分かる Slack スレッドの URL。無ければ空欄。判定ルールは下記 |
| 9 | 確認者 | 空欄（QA実施者が記入する列） |
| 10 | リリース日 | `8/25` のような `M/D` 形式（ゼロ埋めなし）。年が今年と違うときだけ `2027/1/5` のように年を付ける。判定ルールは下記 |
| 11 | 確認status | 固定値 `QA確認待ち`（プルダウン列） |

**反映先ブランチの判定：**
- PRのベースブランチを確認（`gh pr view --json baseRefName`）
- mainへのマージ: `main`
- releaseブランチへのマージ: `release/YYYYMMDD`

**リリース日の判定：**
- 反映先ブランチが `release/YYYYMMDD` の場合: その日付を `M/D` に変換（例: `release/20260825` → `8/25`）
- 反映先ブランチが `main` の場合: リモートの `release/*` ブランチから直近の日付（今日以降で最も近いもの。無ければ最新）を採用して推測する
- 年が今年と違うとき（12 月に翌年 1 月のリリース日を書くときなど）は、`YYYY/M/D` で書く（例: `release/20270105` → `2027/1/5`）。シートは `M/D` を今年の日付として受け取るので、年を省くと前の年の日付になる。年を付けた日付は、シートにも年つきで表示される

```bash
git ls-remote --heads origin 'release/*' | sed 's|.*refs/heads/release/||' | sort
```

**関連slackの判定：**

```bash
bash .claude/skills/qa-review/sh/slack-links.sh
```

このセッションの会話に出てきた Slack リンクが、初出の日付・出どころ（`user`＝ユーザーの発言 / `tool`＝ツールの結果 / `assistant` / `summary`＝会話の要約）・前後の文つきで出る。`user` はユーザーが貼ったリンクで、項目の発端であることが多い。何週間も続くセッションには別件のリンクも混じるので、初出の日付と前後の文で、その項目の作業のリンクかを見分ける。

- 書くのは、その項目の**発端か根拠になったスレッド**（依頼、不具合報告・問い合わせ、仕様の相談や決定）。項目と関係のない話題のリンクと、PR 作成後の連絡（レビュー依頼など）は書かない
- 項目との関係を会話から読み取れないリンクは書かず、チャットで候補として挙げる。関係する投稿は分かっているのに URL が会話に無いとき（Slack の検索結果だけに出た投稿など）も、同じくチャットで挙げる
- 同じスレッドのリンクが複数あるときは、発端にいちばん近い 1 本にする
- URL はスクリプトの出力をそのまま写す（`?thread_ts=` の付いたスレッド内のリンクもそのまま）。記憶から書いたり、ID を補ったりしない
- 1 項目に複数あるときは、セルをダブルクォートで囲み、セル内改行で並べる。複数項目のときは、項目ごとに関係するリンクだけを書く
- ユーザーがリンクを指定したときは、それを書く
- 1 件も無ければ空欄にする。スクリプトが会話の記録を読めなかったとき（終了コード 1）は、会話に見えている URL をそのまま写す
- チャットに値を示すときは、書いたリンクと、候補にあったが外したリンクを分けて示す

**QA確認観点セルの中身：**

観点の書き方は [session-qa-points.md](references/session-qa-points.md) の「書き方のルール」に従う（セッションモードと共通）。

```
▪️ 環境
・環境名

▪️ 観点
・確認項目1
・確認項目2

▪️ URL
・QA環境：https://company.development.nest.tsubasa-dev.example/...
・本番環境：https://company.entry-interview.tsubasa.example/...
```

環境ごとに URL が 1 件のときは上の形で書く。URL を書けない環境は `・本番環境：（確認できる募集なし：{必要な設定}）` と書く。

**複数ページがある場合のURL記載例：**

```
▪️ URL
（QA環境）
・https://company.development.nest.tsubasa-dev.example/jobs/{jobCode}/dashboard
・https://company.development.nest.tsubasa-dev.example/company-report/{sessionId}
（本番）
・https://company.entry-interview.tsubasa.example/jobs/{jobCode}/dashboard
・https://company.entry-interview.tsubasa.example/company-report/{sessionId}
```

チャットには TSV 本体をコードブロックで示す。書き方は「[チャットへの報告](#チャットへの報告両モード共通)」に従う。

## Step 7: QA環境に届いているかを確かめる

QA環境は最新の release ブランチからビルドされる。それより前の release や main にマージした変更は、backmerge されるまで QA環境に出ないので、QAシートに渡す前に確かめる。対象の PR をすべて渡す（ほかのリポジトリの PR も調べられる）。PR が無いときは、この Step を飛ばす。

```bash
bash .claude/skills/qa-review/sh/qa-env.sh {PR の URL}...
```

| 終了コード | 意味 | 対応 |
|---|---|---|
| `0` | QA環境のブランチに入っている | そのまま Step 8 に進む |
| `2` | backmerge が要る PR がある | 下の「backmerge が要るとき」のとおりにする |
| `3` | 未マージの PR がある | マージされるまで QA環境に出ないことを伝える。マージ後に backmerge が要るかは、PR ごとの出力に出る |
| `1` | 確かめられなかった（引数の誤り・GitHub を読めない） | エラーの内容と、QA環境に届いているかを確かめられていないことを伝える |

`0` 以外のまま Step 8 に進むときは、QA環境にまだ出ていない（または確かめられていない）ことを、QAシートに渡す前にユーザーに伝える。

**backmerge が要るとき：**

- ユーザーが backmerge まで頼んでいるときは、続けて実行する。頼まれていないときは、どのリポジトリで要るかを伝え、「続けて backmerge しますか」と聞く
- この作業ディレクトリのリポジトリの PR なら、`bash .claude/skills/backmerge/sh/backmerge.sh` を実行し、終了コードごとの対応は [backmerge スキル](../backmerge/SKILL.md) に従う（コンフリクトは自動で解決しない）
- ほかのリポジトリの PR は、そのリポジトリで `/backmerge` が要ることを伝える。ほかの作業ディレクトリは操作しない
- 実行したあと、もう一度 `qa-env.sh` で届いたことを確かめる。届いたあとも、QA環境に出るのはビルドが終わってから

## Step 8: QAシートに渡す

渡し方は、クリップボードへのコピー（既定）と、シートへの直接書き込みの 2 つ。どちらの場合も TSV のファイルは作る。

### クリップボードにコピーする

Step 6 で生成した TSV を `pbcopy` でクリップボードに自動コピーする（手動で `/copy` を実行させない）。タブ文字はヒアドキュメント直書きだと壊れやすいため、**Writeツールで一時ファイルに書き出してから `pbcopy < ファイル`** とする。

1. スクラッチパッド等に `qa-review.tsv` を Write する
   - 区切りは**実タブ文字**（`\t` というエスケープ表記ではない）
   - QA確認観点セルはダブルクォートで囲み、セル内改行は実改行で書く
   - 複数項目は1レコード=1行で連結し、まとめて1回でコピーする（クォート内の改行はレコード区切りではない）
2. `pbcopy < qa-review.tsv`
3. `diff <(pbpaste) qa-review.tsv` で欠損なくコピーされたことを検証する

レコードの例（`→` は実タブを表す。確認者は空欄＝連続タブで列位置を維持する。関連slack が無いときも同じく空欄にする）：

```
wing→release/20260825→面接レポートの表示修正→"▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・確認項目1

▪️ URL
・QA環境：https://..."→https://github.com/jsontyper/wing/pull/xxxx→開発担当名→QA確認待ち→{関連slackのURL}→→8/25→QA確認待ち
```

- `pbcopy` はmacOS専用コマンド。実行環境がmacOS以外の場合はこのステップをスキップし、TSVの内容をコードブロックで提示する

### シートに直接書き込む

Google Sheets のツール（`mcp__claude_ai_Google_Sheets__get_values`・`update_values`）が使えるときの渡し方。ユーザーが書き込みを頼んでいて、Step 7 の終了コードが `0` だったときはそのまま書き込む。それ以外のときは、コピーまで済ませたうえで「L{行番号} に書き込みますか」と聞く（Step 7 で届いていない PR があったときは、そのことも添える）。スプレッドシートの ID は `1ErBbZAb0gF4jkPV4wJlVARJKtTw1kd5w_WaIU-G9TGE`。

1. **書く行を決める**: データの最後の行を探す。`get_values` で `リリース管理!A{s}:B{s+49}` を読む（s は 900 から。前に書いた行番号が分かっていれば、その 20 行手前から）。末尾の空行は切り詰められて返るので、50 行そろって返ってきたら次の 50 行へ進み、50 行に満たなければ「s + 返ってきた行数」を n とする（1 行も返ってこなければ s を 50 戻す）。続けて `リリース管理!A{n-1}:K{n+1}` を読み、n−1 行目に値があり、n 行目と n+1 行目が空であることを確かめる。合わなければ n をずらして確かめ直す。空き行にも P 列の数式と入力規則が入っているので、`append_values` ではなく行を指定して書く
2. **同じ PR の行を探す**: `リリース管理!E{n-60}:E{n-1}` を読み、同じ PR の URL があれば、行を足さず、その行をどう直すかをユーザーに確認する
3. **書き込む**: `update_values` で `リリース管理!A{n}:K{n}` に、11 個の値を 1 行で渡す。セル内改行は改行文字のまま渡し、TSV 用のダブルクォートは付けない。空欄の列は空文字にする。値はシートに手で打ち込んだときと同じ扱いで入る（`11/18` は今年の日付になる）。`=` `+` `-` で始まる値は数式や数値として扱われるので、先頭に `'` を付けて渡す（`'` はセルに出ず、文字列として入る）
4. **読み戻す**: `get_values` で同じ範囲を読み、渡した値と一致することを確かめる。チャットでは行番号を `L{n}` の形で伝える（QAさんとのやりとりでは、項目をこの番号で呼ぶ）

## 観点テンプレート

### UI/デザイン変更（company-web）

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・Figmaに記載のデザインが反映されていること
・PC、モバイル端末で表示に問題がないこと
・既存のページに影響がないこと

▪️ URL
・QA環境：{該当ページのURL}
・本番環境：{該当ページのURL}
```

### 機能追加（company-web）

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・{機能}が正常に動作すること
・エラー時の挙動が適切であること
・既存機能に影響がないこと
・権限制御（ログインユーザ/企業境界）が適切であること

▪️ URL
・QA環境：{該当機能のURL}
・本番環境：{該当機能のURL}
```

### 面接レポート変更

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・レポートが正常に表示されること
・各種カスタムレポートで仕様通りに表示されること
・既存セッションのレポートで表示崩れがないこと

▪️ URL
・QA環境：https://company.development.nest.tsubasa-dev.example/company-report/{sessionId}
・本番環境：https://company.entry-interview.tsubasa.example/company-report/{sessionId}
```

### ATS/OAuth 連携変更（external-api または `(ats)` ルート）

```
▪️ 環境
・ATS連携（全環境）

▪️ 観点
・OAuth候補者登録フローが正常に動作すること
・ATS側からのアクセストークン認証が成功すること
・OAuth経由のレポート表示が正常であること
・既存連携先に影響がないこと

▪️ URL
・QA環境：{OAuth エントリポイントのURL}
・本番環境：{OAuth エントリポイントのURL}
```

### API 変更（company-web BFF または external-api）

```
▪️ 環境
・{対象環境}

▪️ 観点
・APIが期待通りのレスポンスを返すこと
・APIを呼び出すフロント画面で正常に表示・動作すること
・認証/権限制御が正しく機能すること
・後方互換性が保たれていること（既存呼び出しが壊れない）
```

### バグ修正

```
▪️ 環境
・{環境}

▪️ 観点
・報告された不具合が修正されていること
・修正による副作用がないこと

▪️ URL
・QA環境：{再現手順のURL}
・本番環境：{再現手順のURL}
```

### インフラ変更（Terraform）

```
▪️ 環境
・{対象環境}

▪️ 観点
・terraform plan/apply に想定外の差分が出ていないこと
・対象環境のアプリケーションが正常に起動・動作すること
・関連リソース（Cloud Run / AlloyDB / シークレット等）が想定通り構成されていること

▪️ URL
・QA環境：{該当環境のスモークURL}
・本番環境：{該当環境のスモークURL}
```

### 依存ライブラリ/Next.js/React 更新

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・主要画面（home / jobs / dashboard / company-report）が正常に表示されること
・ビルド・起動・認証フローに問題がないこと
・コンソールエラー/警告が増えていないこと

▪️ URL
・QA環境：{代表的なページのURL}
・本番環境：{代表的なページのURL}
```

## セッションモード（QAさんへの観点共有）

`/qa-share` で呼ばれたとき、または「このセッションの実装をQAさんに共有したい」「観点を整理して」と頼まれたときに使う。
上の Step 1〜8（ブランチ差分 → 11カラム TSV → QAシート）は使わず、**このセッションで実装した内容**を、QAさんがそのまま読んで確認できる観点テキストにまとめる。▪️ URL に書く募集の確かめ方（Step 5）と、QA環境に届いているかの確かめ方（Step 7）は共通。
書き方・テンプレート・実例は [session-qa-points.md](references/session-qa-points.md) を正とする。

### 手順

1. **対象を集める**: このセッションの会話で作成・更新した PR を、リポジトリ（wing / wing-frontend / wing-ai-backend）をまたいですべて挙げる。会話に出てこない PR は含めない。範囲が曖昧なら、書き始める前にユーザーに確認する
2. **中身を確かめる**: 各 PR を `gh pr view <番号> --repo jsontyper/<repo> --json title,body,baseRefName,files,url` と `gh pr diff` で読む。画面に出る文言・質問の順番・CSV の列名などは、実装（YAML・プロンプト・定数・コンポーネント）から引用する。推測で書かない
3. **まとめる単位を決める**: PR ごとではなく、**QAさんが一続きの操作で確かめる機能**ごとに 1 ブロックにする（複数リポジトリの PR が 1 ブロックになってもよい）
4. **ブロックを書く**: [session-qa-points.md](references/session-qa-points.md) のテンプレートとルールに従う。ブロックの前に QAシートの「項目」列に入れる 1 行を置き、▪️ 環境 は省かない。募集を指す URL は、Step 5「募集を DB で確かめる」の手順で確かめた募集の `entry_url` だけを書く
5. **QA環境に届いているか確かめる**: 対象の PR をすべて Step 7 の `qa-env.sh` に渡す。終了コードごとの対応は Step 7 と同じで、`0` 以外のときは、出力するときにどの PR が届いていないかをチャットで伝える
6. **出力する**: チャットにコードブロックで示し、同じ内容をスクラッチパッドの `qa-share.txt` に Write して `pbcopy < qa-share.txt` でクリップボードにコピーし、`diff <(pbpaste) qa-share.txt` で欠けがないか確かめる。ブロックが複数あるときは、空行 1 行で区切ってまとめてコピーする
7. **確認できなかった点を添える**: 実装から裏付けられなかった点（QA 用の募集・セッション ID、対象の企業など）はブロックに書かず、チャットで「要確認」として 1 項目 1 行で挙げる

## チャットへの報告（両モード共通）

ユーザーへの報告は端的にする。

- 書くのは、観点テキスト／TSV 本体のコードブロックと、最大 3 行の要点（QA環境に届いているか・要確認があれば 1 行ずつ）だけ
- 募集の選定理由・DB で確かめた手順・ファイルパスは書かない。クリップボードへのコピーは「コピー済み」と一言だけ
- 要確認は 1 項目 1 行。理由を長く説明しない

## 詳細パターン

詳細なQA観点パターンは [qa-examples.md](references/qa-examples.md) を参照。

- [lessons-learned.md](lessons-learned.md) - 過去の失敗と再発防止策（レビュー時に必ず確認）
- [session-qa-points.md](references/session-qa-points.md) - セッションモード（/qa-share）のテンプレートと実例
- [sh/qa-jobs.sh](sh/qa-jobs.sh) - ▪️ URL に書く募集を DB で確かめる（入場できるか・面接まわりの設定）
- [sh/slack-links.sh](sh/slack-links.sh) - このセッションの会話に出てきた Slack リンクを列挙する
- [sh/qa-env.sh](sh/qa-env.sh) - PR の変更が QA環境のブランチに届いているか（backmerge 済みか）を確かめる
