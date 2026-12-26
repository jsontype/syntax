# Unknowns を自己完結 HTML アーティファクトで可視化する

## 出典と思想

- 出典記事: https://thariqs.github.io/html-effectiveness/unknowns/
- 出典ポスト: https://x.com/trq212/status/2073100352921215386

中心概念は **The map is not the territory — the gap between them is your unknowns**。計画（地図）と実装（現地）の間には常にギャップがあり、そのギャップ＝ unknowns は開発ライフサイクルのどの段階でも発生する。発見するタイミングが早いほど安いコストで潰せる。実装前に見つければレビューコメント 1 行で済むものが、実装後・マージ後に見つかると手戻り・障害対応にまで膨れ上がる。

もう一つの思想は **Markdown の壁の代わりに、実際に読まれるドキュメントを作る**。長文の Markdown ダンプは書いた瞬間から読まれない。記事が提示する 11 パターンはすべて、次の 3 条件を満たす**自己完結 HTML 1 ファイル**として成果物を作る。

- 空間的レイアウトを活用する（フラットな箇条書きに畳み込まない。カード・表・タブ・分割ビューなど、情報の性質に合った構造を使う）
- インタラクティブ性を持たせる（コピー・タブ切り替え・チェック・クイズ回答など、読み手が操作しながら理解できる）
- ビルド不要・配布容易な単一ファイル（Markdown レンダラにもサーバーにも依存しない。ダブルクリックでブラウザに開けば完結する）

このリファレンスは、11 パターンのうちどれを・いつ・どう使うかを一次情報としてまとめたものである。同スキルの `SKILL.md` は発動条件だけを持つ薄い層で、詳細仕様はすべてここに置く。

## 段階 × 状況 → パターン早見表

| 段階 | 状況 | パターン |
|---|---|---|
| 実装前 | 不慣れなモジュール・技術の改修に着手する前 | 01 Blindspot pass |
| 実装前 | 未経験分野の専門知識が必要で、AI と会話するための語彙すらない | 02 Teach me my unknowns |
| 実装前 | UI/UX のビジュアル方向性が定まらない、何が正解か分からない | 03 Four design directions |
| 実装前 | ワイヤーフレームから本実装に進む前に、配置・操作感を確定させたい | 04 Mock before you wire |
| 実装前 | バグ修正・改善の打ち手が複数あり、チームで比較検討したい | 05 Brainstorm the intervention |
| 実装前 | 要件が曖昧で、アーキテクチャに影響する疑問が複数ある | 06 The interview |
| 実装前〜実装中 | 既存実装（別言語・別スタック）を新しい実装にポートする | 07 Point at a reference |
| 計画レビュー時 | 実装計画をレビュアー・意思決定者に見せ、直すべき箇所を即座に把握させたい | 08 The tweakable plan |
| 実装中 | 実装中に計画とのズレ・発見（gotcha）を記録し、後で学習に活かしたい | 09 Implementation notes |
| 出荷前 | 新機能をシップする前にステークホルダーから合意（buy-in）を得たい | 10 The buy-in doc |
| マージ前 | 大きな変更をマージする前に、自分・レビュアーの理解度を検証したい | 11 Change quiz |

---

## 01. Blindspot pass（ブラインドスポットパス）

**目的**: 不慣れな領域で「未知の未知」を表面化する。Pre-implementation で unknowns を発見するのが最も安価なタイミング。

**発動場面**: 未知のモジュール・技術の改修に着手する前。「このコードベースをスキャンして落とし穴を出して」に相当する依頼。

**情報構造**:
- メタデータバー: `blindspot-pass · <対象パス> · N files scanned`
- **What you asked for**: 依頼の表面的理解を要約する（1〜2 文）
- **What you're actually walking into**: 隠れた複雑性の要約。例「地雷 4 件・暗黙の慣習 2 件・未文書化の概念 1 件・過去の経緯 1 件」のように分類ごとの件数で提示し、依頼の表面理解とのギャップを対比させる
- **The blindspots**: 番号付きカード（01〜07 程度）

**カード構造（各項目、この 4 要素は省略しない）**:
1. タイトル（例: "Sessions are double-written..."）
2. 分類バッジ: `地雷` / `暗黙の慣習` / `未文書化の概念` / `過去の経緯` のいずれか（バッジ表記は日本語を主とする。原典の英語名は下記の分類定義を参照）
3. 説明（技術的背景を 2〜3 段落。なぜそうなっているかの経緯を含める）
4. **Why it bites**: 具体的な失敗シナリオ。「どう踏むとどう壊れるか」を書く。「〜が不明」「〜のリスクがある」で止めない
5. 対策指示: **Copy ボタン付きで、そのままプロンプトとして使える実装手順**。読み手がコピーして次の会話にそのまま貼れる粒度で書く
6. 具体参照: PR 番号・コミットハッシュ・既知バグ記録へのリンク（あれば）

分類の使い分け（括弧内は原典 blindspot-pass の英語名）:
- `地雷`（Landmine）: 触ると即座に壊れる箇所（例: 二重書き込み、暗黙の順序依存）
- `暗黙の慣習`（Unwritten convention）: コードに書かれていないが守らないとレビューで弾かれる/バグる慣習
- `未文書化の概念`（Missing concept）: ドキュメント化されていない概念・用語（知らないと会話が成立しない）
- `過去の経緯`（History）: revert された実装・過去に試して失敗した方針

**UI 要素**: 番号プレフィックス（01〜）、分類バッジ、Copy ボタン、コンテキストリンク（PR/コミット/既知バグへ）。

**生成時の要点**:
- 「見出し→背景→リスク→対策」の反復構造を崩さない
- 対策は必ずコピペ可能な指示文にする（チェックリストで終わらせない）
- 歴史的文脈（revert された PR 等）は `git log` / PR 検索で裏取りする。記憶や推測で書かない
- 4 分類のうち存在しないものは無理に埋めない。件数が 0 の分類はメタデータバーから省く

---

## 02. Teach me my unknowns（Color Grading Explainer 型）

**目的**: 新規分野の知識ギャップを埋める。「知らないこと自体が分からない」状態を脱し、実践的な語彙で AI に再度プロンプトできるレベルまで学習させる。

**発動場面**: 未経験分野の専門知識が必要な場面。用語不足で AI とのコミュニケーションが成立しない場合。

**情報構造**:
1. ヘッダー・導入部（ユースケース説明）
2. プロンプト提示セクション（「The prompt」）— コピーボタン付き初期質問
3. 出力例 — 段階的なメンタルモデル（例: 4 段階フロー）
4. **語彙ラダー**（「The vocabulary ladder」）— 階層型用語解説。各項目は「英語専門用語（太字）→ 簡潔説明 → 詳細定義 → 実例プロンプト」の 4 層
5. 実践ツール（「Feel it」）— インタラクティブ比較機能（スライダー、タブ、スプリットビュー等）
6. 評価基準（「What good looks like」）— チェックリスト形式
7. 応用例（「The payoff」）— 改善されたプロンプト例を複数提示

**UI 要素**: Copy prompt ボタン、Reset ボタン、スライダー/タブ切り替えなどのインタラクティブ比較、スプリットビュー。

**生成時の要点**:
- 「知らない→語彙習得→実践→応用」の 4 段階流れを守る
- 用語解説は定義だけでなく実例プロンプトを必ず添える
- インタラクティブなビジュアル比較で知識を定着させる（読むだけで終わらせない）
- 最終的に、ユーザーが自分でそのまま使える改善済みプロンプト例を複数用意する

引用プロンプト例: "I don't know what color grading is but I need to grade the Acme launch video. Teach me color grading well enough that I understand my unknown unknowns and can prompt you with real vocabulary."

---

## 03. Four design directions（Design Directions 型）

**目的**: ビジュアルセンスの不確実性がある場面で、根本的に異なる複数の設計方針を提示し、ユーザーが選択できる状態を作る。

**発動場面**: UI/UX 設計の初期段階で「何が正解か分からない」。4 つの野生的に異なる方向性を検討したいとき。

**情報構造**:
1. ヘッダー + 背景説明（「反応する方が想像するより簡単」という設計哲学）
2. プロンプト例セクション
3. 共有データセット説明（4 方向が同じデータを使うことで比較可能にする）
4. D1〜D4 の各方向性セクション: タイトル + サブタイトル（哲学） / URL 例 / ビジュアル表現（テーブル・リスト・ターミナル等） / Steal・Skip チップ群

**UI 要素**: Copy prompt ボタン、方向選択ラジオボタン、Steal/Skip チップ群、Copy reply ボタン。

**生成時の要点**:
- 4 方向は必ず共通データセットを使う（データが違うと比較にならない）
- 各方向は「タイトル哲学」「ビジュアル表現」「要素選択」の 3 層構造で統一する
- ユーザーが各方向から要素を「盗める（Steal）」チップを用意する
- 最終的に Copy reply で意思決定を記録できるようにする

---

## 04. Mock before you wire（Toolbar Mock 型）

**目的**: 本実装前に静的 HTML モックで UI の不確実性（配置・操作感・表示方式）を可視化し、早期に意思決定する。

**発動場面**: ワイヤーフレームと本実装の間で「本当にこれでいいか」を確認したいとき。UI 部品の配置候補が複数ある、デバイス制約（13 インチ laptop 等）を考慮したいとき。

**情報構造**:
1. ヘッダー（タイトル + サブタイトル「Know your unknowns · Pre-implementation」）
2. プロンプト提示セクション
3. 成果物展示 — 複数レイアウト案の静的 HTML（仮データ埋め込み）
4. **Open questions for you** — Q1〜Q4、各質問に A/B/C 案 + 背景理由（デバイス制約等）
5. 反応テンプレート（Copy ボタン付きで回答フォーマットを提供）

**UI 要素**: Copy prompt ボタン、Copy reply テンプレートボタン、セレクタチップ（「Tap a chip to record your pick」）。

**生成時の要点**:
- 本実装前に確定させるべき未確定事項を 3〜4 個に絞る
- 各質問に複数の視覚的選択肢を用意する
- デバイス制約や UX 上の理由を背景として明記する
- ユーザーが「チップをサンプル社3で記録」できるインタラクティブ形式にする

引用プロンプト例: "Before wiring anything up, make a single HTML file mocking Acme's new frame-annotation toolbar with fake data."

---

## 05. Brainstorm the intervention（Churn Brainstorm 型）

**目的**: 修正・改善の前に複数の介入方法を提示し、チームが「どれが最適か」を判断できるようにする。

**発動場面**: バグ修正・機能改善の方法が複数ある。影響度・複雑度が異なる案をチームで比較したい。

**情報構造**:
1. ヘッダー（タイトル + 戻るリンク）
2. 導入部（目的説明）
3. プロンプト提示セクション
4. 出力見本 — 10 項目リスト。各カードは「番号・タイトル / 難易度ラベル（S/M/L/XL）/ ファイルパス / 説明 / インパクト / "This resonates" チェックボックス」
5. フッター（シリーズへのリンク + 集計用チェックボックス）

**UI 要素**: Copy prompt / Copy reply（集計用）ボタン、難易度ラベル、チェックボックス。

**生成時の要点**:
- 修正案を 10 項目程度に集約し、複雑度（S/M/L/XL）で段階化する
- 各案の「インパクト」を明示する
- ユーザーが「これだ」と感じた案にチェックを入れられるようにする
- 複数人の意見を集計できる Copy reply テンプレートを添える

---

## 06. The interview（Interview 型）

**目的**: 要件の曖昧性を解消するため、チャットインタビュー形式でアーキテクチャに影響する質問を段階的に行う。

**発動場面**: 本実装前に要件が曖昧。確認すべき点が多く、アーキテクチャ判断に直結する質問に絞りたい。

**情報構造**:
1. ヘッダー（ナビゲーション「← All examples」、タイトル、サブタイトル「Know your unknowns · Pre-implementation」）
2. 目的説明
3. プロンプト例セクション（コピー可能）
4. メタデータタグ: 「7 open questions · ordered by blast radius」

**UI 要素**: Copy 機能、ナビゲーションリンク、タグ/ラベル。

**生成時の要点**:
- 質問は「アーキテクチャへの影響度（blast radius）」で優先順位付けする
- 1 回 1 質問のインタビュー形式マインドセットを保つ（一気に全質問を投げない）
- ユーザーの回答で方針が変わる質問だけに絞る（枝葉の確認は含めない）

引用プロンプト例: "Interview me one question at a time about anything still ambiguous in the annotation-export feature. Prioritize questions where my answer would change the architecture."

---

## 07. Point at a reference（Reference Port 型）

**目的**: 既存実装（参照実装）を別言語・別スタックにポートする際、意味論的な対応と変更方針を可視化し、ポートの正確性を確保する。

**発動場面**: 他言語の実装を別言語にポートする。既存コードを新しい技術スタックで再実装する。「意味が変わっていないか」を確認したい。

**情報構造**:
1. ヘッダー（タイトル + サブタイトル）
2. プロンプト表示エリア
3. **What the crate（参照実装）actually does** — 箇条書きで機能名（太字）→ファイルパス対応
4. **Side-by-side: 参照実装 → 提案版** — PAIR A/B/C 形式で左に参照コード（行番号・注釈マーク ¹²³）、右に提案コード（同マークで対応）。下部に gotcha notes（【問題名】→説明→対応）
5. **Behaviors: preserved / deliberately changed / dropped** — 3 カテゴリの表
6. **Edge cases: expected behavior on both sides** — テーブル（Edge case / 参照実装 / ポート版 / Match）
7. **Sign-off** — Copy ボタン 2 個（"semantics confirmed" / correction template）

**UI 要素**: Copy prompt ボタン、ホバーハイライト（対応箇所を相互ハイライト）、Pair ラベル、コード行番号、Copy "semantics confirmed" / correction template ボタン。

**生成時の要点**:
- 注釈マーク（¹²³）でコードと説明の対応を明示する
- Edge case は表形式で両言語の動作を並べ、Match 列で一致有無を明示する
- Gotcha notes で言語固有の落とし穴を抽出する
- 最終的に「意味が確認できた」sign-off 形式で検証完了を記録する

---

## 08. The tweakable plan（調整可能性順の実装計画）

**目的**: 変更される可能性の高い判断を計画の先頭に置く。「実行順」ではなく「調整可能性順（tweak-ability）」でソートし、意思決定者が直すべき箇所を即座に把握できるようにする。

**発動場面**: 実装計画のレビュー依頼時。計画のどこを直すべきかを意思決定者に即座に見せたいとき。

**情報構造（三層、tweak → trust の軸で並べる）**:
- **セクション A「調整対象の判断」**: 最も変更されやすい決定を上位に置く。主要選択肢（A1〜A3 等）ごとに「採用案 vs 代替案」を比較する。低確信・要判断の項目を最も詳細に書く
- **セクション B「実行順序」**: 依存関係に基づくステップ列。各ステップに工数を付け、段階的に CI が通ることを保証する
- **セクション C「信頼できる機械的作業」**: 判断不要のタスク群。"Boring but necessary"。折りたたみで非表示にし、詳細を読まなくても計画全体を把握できるようにする

**UI 要素**:
- **↑ tweak ↓ trust** の軸表示（ページ上部か各セクション見出しに）
- 番号付き注釈（①②③）で選択根拠を可視化
- Copy prompt ボタン
- View alternative（折りたたみ）— 代替案の詳細
- 下部「Tweak these three」— 最高レバレッジの修正候補を 3 つに絞って即提示

**生成時の要点**:
- 計画全体を「確信度」で 3 層に分類する。低確信（要判断）を最上部・最も詳細に、高確信（機械的）を最下部・折りたたみにする
- レビュアーが最初の 30 秒で「どこを直すべきか」に到達できる構成にする（実行順に並べた計画書の逆）
- 「Tweak these three」は意思決定者への最終アクション喚起として必須

---

## 09. Implementation notes（実装ノート）

**目的**: 実装進行中に発見・変更・判断を記録し、計画とのズレを可視化して次の実装サイクルの学習に活かす。

**発動場面**: 実装中に計画と異なることが判明した場合。技術的発見（gotcha）を記録したい。チーム共有で「何が分かったか」を整理する必要がある。

**情報構造**:
1. ヘッダー（タイトル「Implementation notes — Know your unknowns」、ナビゲーション）
2. 導入部 + プロンプト例
3. メタデータカード: `docs/notes/<feature>-implementation.md` / `run started 14:02 · last write 16:51 · branch feat/...` / `11 entries | 4 deviations | 2 need your judgment`
4. タイムラインエントリ群 — 各エントリは時刻 + 分類タグ + 見出し + 本文
5. クロージングセクション（「Fold back into the plan」）— Copy bullets ボタン + 次回実装への知見 3 項目

**分類タグ**: `Plan-confirmed`（計画通り） / `Discovery`（発見） / `Deviation`（計画からの逸脱） / `Todo for human`（判断待ち）

**Deviation エントリの内部構造（固定 4 階層）**:
1. What the plan said
2. What the code revealed
3. Conservative choice
4. Revisit

**UI 要素**: Copy prompt / Copy bullets ボタン、カラーコード化タグ、時系列配置。

**生成時の要点**:
- 実装の時系列ログとして記録する（後から遡って書き直さない）
- Deviation は上記 4 階層を必ず守ってカード化する
- 最後に「次へ折り返す（Fold back）」で学習を次のサイクルに繋ぐ

---

## 10. The buy-in doc（Pitch Doc）

**目的**: 新機能・変更の導入前に、ステークホルダーからの合意（buy-in）を得るため、価値提案・Q&A・リスク・決定事項を 1 ドキュメントにまとめる。

**発動場面**: 新機能を本番シップする前に承認が必要。大型変更で複数ステークホルダーの確認が必要。「なぜこの決定なのか」を共有記録として残したい。

**情報構造（5 段階）**:
1. **01 Watch it work** — デモ（動画埋め込み）
2. **02 The pitch** — 価値提案（問題・ソリューション）
3. **03 What reviewers will ask** — Q&A（5 項目程度）。「Q[番号] 質問テキスト → 回答本文 → 参照リンク」の構造
4. **04 Spec at a glance** — 決定事項一覧（Area / Decision / Ref の表）
5. **05 Risk, rollback, and what I need from you** — リスク・ロールバック方針・依頼事項
6. 署名欄 — 複数ステークホルダーの頭文字・職務・サインオフ項目

**UI 要素**: デモ動画埋め込み、Q&A セクション、テーブル形式の決定事項一覧、署名フィールド（複数人）。

**生成時の要点**:
- 「視聴→価値提案→質問応答→決定事項→リスク」の 5 段階構成を守る
- Q&A は**レビュアーが聞きそうな質問を先読み**して記載する（都合の良い質問だけを並べない）
- 決定事項は表形式でスキミング可能にする
- リスク・ロールバック方針を必ず明示する
- 複数ステークホルダーの署名フィールドを用意する

引用プロンプト例: "Package the prototype, the spec, and the implementation notes into a single doc I can drop in Slack to get buy-in on shipping"

---

## 11. Change quiz（マージ前クイズ）

**目的**: 大きな変更の前に実装の理解度をクイズで検証し、マージ前の理解が十分か確認する。**クイズ合格がマージの必須条件**という点が他パターンと異なる。

**発動場面**: 複雑な実装変更後、チームメンバー（あるいは自分自身）の理解度を確認したい。マージ前に「実装の何たるか」を理解させたい。変更による依存性・リスクを明示したい。

**情報構造**:
- **Part 1 背景理解**:
  - 「The mental model」— Before/After 比較図、フロー図
  - 「Three non-obvious behaviors」— カード形式。各項目は番号（01-03）+ **What / Why / Where** の 3 階層 + ファイルパス参照
  - 「Existing behavior this leans on」— 依存関係の注釈ボックス、チケット番号リンク
- **Part 2 クイズセクション**:
  - スコア表示（「Score: 0 / 6」）
  - 6 問程度の質問
  - リセットボタン（「Reset quiz & try again」）

**情報分類**: 変更規模（`14 files changed`、`+612 lines added / −148 lines removed` 等の定量メトリクス）、What/Why/Where の層別深掘り、既存動作への依存性、✓/○ の検証状態。

**UI 要素**: Copy prompt ボタン、インタラクティブなクイズ回答機構、リセット機能、スコア表示、メトリクス表示、チェックマーク。

**生成時の要点（合格必須クイズという性質を必ず反映する）**:
- 変更を「メンタルモデル」として視覚化する（Before/After・フロー図）
- 「非自明な動作」は 3 つのカードに絞り、必ず What→Why→Where の 3 層で説明する
- 既存動作との依存性（他チケット・既存挙動への依存）を明示する
- クイズは**スキミング防止のための必須ゲート**として設計する。全問正解するまで「合格」を示さない（スコア表示・リセットで再挑戦できるようにする）
- 質問は「読めば分かる」レベルではなく、実装を理解していないと誤答する設問にする（表面的な語句の穴埋めにしない）

引用プロンプト例: "I want to make sure I understand everything that happened in this change before I merge. Give me an HTML report on the [feature] diff — context, intuition, what was done — with a quiz at the bottom that I must pass."

---

## 自己完結 HTML 規約

11 パターンすべてに共通する出力規約。守らないと「Markdown の壁」に逆戻りする。

- **単一 `.html` 1 ファイル**で完結させる。複数ファイル・ビルドステップ・外部テンプレートに依存しない
- **外部リクエストなし**: CDN 読み込み・外部フォント・外部画像 URL を禁止する。CSS/JS はすべて `<style>`/`<script>` にインライン化する。オフラインでダブルクリックしても崩れずに開けることが基準
- **ライト・ダーク両対応**: `prefers-color-scheme` を基本に、必要ならテーマ切り替え UI を用意する。片方の配色だけで固定しない
- **コピペ用ブロックには Copy ボタン**を付ける（プロンプト例・対策指示・sign-off テンプレート等、読み手がそのまま次の会話や別ツールに貼る想定の箇所すべて）
  - Copy ボタンは**コピペ単位ごとに 1 個ずつ、機能する `<button>` 要素として実際に置く**（`navigator.clipboard.writeText` で対象ブロックの内容を書き込む）。CSS クラスを定義しただけでボタン要素を置かない・ページ全体に数個だけ置く、はどちらも規約違反（導入検証で実際に観測された失敗: `.copy-button` の CSS だけ存在し `<button>` が 0 個）
  - **コピーされる内容は「そのまま次の会話に貼れる整形済みテキスト」にする**。表示用 DOM の `textContent` を丸写しすると、見出し・インデント・引用符・ラベル文字列が混入する（導入検証で観測された失敗）。コピーペイロードは表示とは別に `data-copy` 属性・`<template>`・JS 内の文字列として保持し、先頭末尾の空白を除去した完成形プロンプトを書き込む。原典の 01-blindspot-pass.html / 09-implementation-notes.html のコピー挙動が手本
  - **`<template>` でペイロードを保持する場合、`template要素.textContent` は仕様上常に空文字列を返す**（子ノードは `template要素.content`＝別 DocumentFragment 側にある）。必ず `template要素.content.textContent` を読む。これを間違えると空文字列がクリップボードに書き込まれ、貼り付け先アプリによっては前回クリップボードの中身や「プレビュー不可な謎の内容」が貼り付けられる（導入検証で実際に観測された失敗）。生成後は Node.js 等で `template.content.textContent` が期待通り非空か機械的に検証する
  - **`navigator.clipboard.writeText` 単独に依存しない**。Artifact（claude.ai）のサンドボックス iframe では `writeText` が拒否され、ローカル `file://` では動くのに Artifact 上では無反応になる（2026-07-06 に実運用で観測された失敗）。`writeText` の reject 時に `document.execCommand('copy')`（一時 textarea + select）へフォールバックし、成功・失敗どちらもボタンに可視フィードバック（「Copied!」「コピーできませんでした」等）を出して無反応にしない。Artifact 配布の可能性がある HTML は「clipboard API が使えない環境」を既定として実装する
  - 生成後に `grep -c '<button' <file>` がコピペ対象ブロック数と一致するか、コピー内容に表示用の装飾テキストが混入していないか、`writeText` reject 時のフォールバック経路が実装されているかを自分で確認する。Playwright で検証する場合は「通常」と「`writeText` を reject に差し替えたサンドボックス模擬」の 2 経路を通す
- **生成先**: プロジェクトのリポジトリ内に成果物ファイルとして残すべきでない場合は、プロジェクト外の一時領域（スクラッチパス等）か、ユーザーが指示した場所に生成する
- **生成後は `open <path>` でユーザーに見せる**（あるいは Artifact 化する）。生成しただけで終わらせず、実際に開いて見える状態にする

### 出力媒体: ローカル `.html` と Claude Code Artifacts

上記の規約を守った HTML は、そのまま 2 つの媒体に出せる（Artifacts の CSP は外部リクエストを全遮断するため、自己完結 HTML 規約と制約が完全に一致する）。

| 媒体 | 向く場面 | 備考 |
|---|---|---|
| ローカル `.html` + `open` | 自分だけが見る、オフライン、Artifact が使えない環境（API キー / Bedrock / Vertex 等） | どの環境でも動く既定の選択肢 |
| [Claude Code Artifacts](https://code.claude.com/docs/en/artifacts) | チームメンバーに URL で共有したい、セッション継続中に同じページを更新し続けたい | claude.ai の非公開 URL に公開。再公開で同 URL がバージョン付きで更新される。**Team/Enterprise プランならページヘッダーの Share から組織内に共有可**（組織外へは不可。外部に渡すときは HTML ファイル自体を渡す）。`/login` でのサインインが必要。ソースは `.html`/`.md`、レンダリング後 16 MiB 以内 |

buy-in doc（10）やレビューウォークスルーのようにチーム回覧が目的のパターンは Artifact 共有が適し、blindspot pass（01）のように自分の作業用ならローカルで足りる。
- **実際にファイルを生成し、生成したパスを報告する**。「用意しました」「HTML レビューレポートを作成しました」のように口頭で言うだけで実ファイルが存在しない状態は禁止する。これはこのガイド導入前の検証で実際に観測された失敗（成果物の虚偽申告）であり、導入の直接の理由の一つである

## superpowers プラグインとの関係

このガイド・スキルは superpowers プラグインが入っていない環境でも単体で完結する。superpowers が入っている場合は、以下のパターンで併用するとワークフローの前後がつながる。

| パターン | 併用する superpowers スキル | 関係 |
|---|---|---|
| 05 Brainstorm the intervention / 06 The interview | `superpowers:brainstorming` | 介入案の洗い出し・要件の対話的明確化そのものは brainstorming が担う。HTML アーティファクトはその出力を可視化する成果物層 |
| 03 Four design directions / 04 Mock before you wire | `superpowers:brainstorming`（visual-companion） | 対話的な UI モックアップは brainstorming の visual-companion（サーバー機構）が既に持っている。discovering-unknowns 側は静的モック + Open questions の構造化に集中する |
| 08 The tweakable plan | `superpowers:writing-plans` | 計画の中身（ステップ・依存関係・工数）は writing-plans が生成する。tweak/trust 3 層構造の HTML 化は本ガイドが担当する |
| 09 Implementation notes | `superpowers:executing-plans` | 実行フェーズの進捗管理・チェックポイントは executing-plans が担う。実装中の発見・逸脱を時系列 HTML に残す部分は本ガイドが担当する |

いずれの組み合わせも、superpowers 側は「思考・実行のプロセス」を担い、discovering-unknowns 側は「その結果を自己完結 HTML として可視化・記録する」役割分担になる。superpowers が無い環境では、このガイドに書かれた情報構造・生成手順だけで各パターンを再現できる。
