# フィードバックレポート 反映計画

作成日: 2026-10-17
最終更新: 2026-10-17
ステータス: 進行中

## このファイルの役割

フィードバックレポート刷新を release へ反映するための、並行して進めるレーンとレーン間の依存関係、最終画面（サマリータブ）の構成要素がどのレーンで作られるかの対応、そこから導く TODO を置く。事実は [research](../../research/2026/20261017-feedback-report.md)、論点と決定は [discussion](../../discussion/2026/20261017-feedback-report.md)。

## レーン（並行して進める作業の束）

直列のフェーズではなく、依存のないものは同時に進める。「進め方」は、今すぐ進める / 決めながら進める / 後で、の 3 つ。

| レーン | 内容 | 進め方 | 前提になるレーン |
|---|---|---|---|
| A. サマリータブ（現在の機能で作れる範囲） | 既存データで表示できる部位だけでサマリータブを作る。新基盤には乗らない。既存データの棚卸し → 取得 API → 画面 | 今すぐ進める | なし |
| B. 基盤（共通パイプライン＋評価ストリーム分散実行） | 新経路として追加する。実装イメージを Artifact にまとめて議論し、決めながら進める | 決めながら進める | E（企画と実装の対応整理） |
| C. DB | 既存テーブルと追加案（evaluation_results、AI面接評価設定）を ER 図に起こし、確定させる | 今すぐ ER 図を作り、決めながら確定 | B と相互に参照 |
| D. 評価指標 | 人物要約（全セクション横断）、スコープ評価（回答の傾向 / 自社の評価軸との適合）、根拠の出し方。観点定義と YAML の下書きは並行できる | 決めながら進める | B・C |
| E. 整理 | 単位 3〜5 の読み込み、既存への影響の棚卸し（6 面）、#2129 / #5400 の変更の 3 分類（論点 3） | 今すぐ進める | なし |
| F. 残り | 応募者向け feedback_report の新経路への移行、既存エンドポイントの扱い（論点 10）、並列実行の主体（論点 9）、横断評価のトークン長（論点 6） | 後で | E・B |

依存関係:

```mermaid
flowchart LR
    A[A. サマリータブ<br/>現在の機能で作れる範囲]
    E[E. 整理] --> B[B. 基盤]
    B <--> C[C. DB]
    B --> D[D. 評価指標]
    C --> D
    D -.->|人物要約・評価観点を<br/>新データに差し替え| A
    E --> F[F. 残り]
    B --> F
```

- A は他のレーンを待たない。D が揃ったら、A の人物要約と評価観点を新データに差し替える
- B の議論は実装イメージの Artifact、C の議論は ER 図の Artifact を使う
- 論点 9（並列実行の主体）は、E で企画と実装の対応を整理してから議論する

## 画面の構成要素とレーンの対応

評価の種類は discussion 論点 5 の決定。「現在の機能」列は research「既存データの棚卸し」の事実。出す / 非表示の決定は discussion 論点 12。

| 画面の構成要素 | 評価の種類 | 現在の機能で出せるか | レーン |
|---|---|---|---|
| 人物要約（先頭の 1 行） | 全セクション横断評価 | 出せない（面接全体の自由文要約は既存に無い。overall_evaluations は応募者向け側で、1 行要約の形ではない） | D → A |
| 話題行の話題名・開始時刻 | 評価ではない | 出せる（dialogue_evaluations の発話 timestamp から算出。既存チャプターと同じ） | A |
| 話題行の要約（箇条書き） | セクション独立評価 | 出せる（interview_summaries の要約。全企業） | A |
| 話題行の AI の所見（追加で見極めたい点 / よかった点） | セクション独立評価 | 追加見極め内容は全企業で出せる。よかった点・選考基本情報は企業別 YAML を持つ企業だけ | A |
| 評価観点「回答の傾向」 | スコープ評価 | 観点採点を持つ 7 社＋ v2 だけ出せる（総合評価の行の analysis_aspects）。「回答の傾向 / 自社の評価軸」の分け方は既存に無い | A（既存分）→ D |
| 評価観点「自社の評価軸との適合」 | スコープ評価（企業ごとの観点） | 同上 | A（既存分）→ D |
| 評価理由・応募者の発言（時刻付きの引用） | 各評価の出力に含める（論点 11） | 理由と引用文字列は観点採点企業で出せる。時刻は対話ログとの照合で付ける（論点 12-2） | A（既存分）→ D |
| 時刻ボタンからの動画再生 | 評価ではない | 出せる（既存の ChapterVideoModal） | A |
| 情報収集項目 | 未決（論点 5 の残） | 選考基本情報を持つ企業だけ出せる | A（既存分） |
| タブの器、すべて展開 / 閉じる、Table、EvaluationStar | 評価ではない | 出せる（既存部品） | A |

## 設計

### A. サマリータブ（現在の機能で作れる範囲）

決定は discussion 論点 12。既存テーブルの読み取りだけで作り、ai-backend と DB は変えない。D の差し替え後は、人物要約と評価観点を `interview_metric_evaluations` から読む（読み取り API は `GET /api/companies/{companyCode}/jobs/{jobCode}/interview-sessions/{sessionId}/interview-report/interview-metric-evaluations`）。

- 対象: 企業別カスタム（nishimatsuya-ap）を持たない全企業。default の SessionSummary（いまは EmptyState）を新しい実装に置き換える。nishimatsuya-ap のカスタム（動画チャプター）は当面そのまま
- 取得（既存 API のみ）: 発話は `GET /api/interview-sessions/[id]/feedback-report/dialogue-evaluation`、要約は `GET /api/interview-sessions/[id]/interview-report/interview-summaries`（state 省略で全行）。セクション区間と開始秒は発話の timestamp から算出する（既存チャプターと同じ方法。`useGetAgendas` は他コンポーネントの hook なので参照せず、必要なら実体を shared へ移す。移す場合はリファクタ PR を先に出す）
- 突き合わせ: 発話の `section_text` と要約行の `state` の文字列一致（既存どおり）。要約が無いセクション（挨拶・終わりなど）は話題行を出さない
- 画面の並び（上から。データが無い部位は見出しごと出さない）。大見出し（人物像・評価観点・アジェンダ毎の要約・情報収集項目）の下には罫線を引く。時刻の再生ボタンは、リンク色の 12px 太字。開閉ボタンは矢印のアイコンだけで、aria-label は残す（論点 21）
  1. 注意書き: 「AIが生成した情報のため、不正確な点や誤りが含まれる可能性があります。予めご了承ください。」。文字は評価観点の注意文と同じ `typography-body12regular text-text03`（12px）
  2. 人物像: 人物要約（`interview_metric_evaluations` の `person_summary`）。人物要約が無ければセクションごと出さない
  3. 評価観点（新データ）: 見出しの下に罫線と注意文「AI評価は参考情報です。最終的な判断は、動画・文字起こしをご確認のうえで行ってください。」を置く。グループは「回答の傾向」（`overall_evaluation`）と「自社の評価軸との適合」（`axis`）の 2 つ。各グループの `axes` を 1 軸 1 行で、行の並びは 評価軸名 | 点数（score / max_score） | 一言コメント（`short_comment`） | 開閉ボタン。行の間に罫線は引かず、行送りは 52px。スマホ幅では縦に積む。開閉の中は `reasoning` と `evidence_quotes`（応募者の発言）。発言には動画の時刻ボタンを付ける（論点 12-2。対話ログの応募者の発話と照合し、正規化した引用を含む発話 → 引用の先頭 15 文字を含む発話の順に探し、無ければ時刻を付けない。面接官の発話は照合しない）。旧名の行（`response_tendency` / `company_axis`、`aspects` キー）は出さない（論点 20）
     - 評価観点（新データが無い回）: 旧の総合評価を 1 グループで出す。「総合評価」行に `analysis_aspects` がある企業だけ。行の並びと開閉は上と同じで、一言コメントは無い。開閉の中は `reasoning`・`evidence_quotes`（時刻の付け方は上と同じ）・`next_interview_points`。判定区分だけの softbank-crew と、`assessment_status` は既存部品と同じく描かない
  4. アジェンダ毎の要約: 話題行をセクション順に並べる。話題行の間に罫線は引かず、間隔は 24px。見出し = `section_text`、時刻ボタン = 開始秒 → 既存 ChapterVideoModal。見出しの下（開閉の外）に要約（`interview_summary`）の「・」の文を出す。開閉の中（AIの所見）に、`deep_dive_points`（追加見極め内容）と `appeal_points`（よかった点。ある企業だけ）を既存 `buildSummaryItems` → SummaryContent（`size="small"`）で出す。開いた所見の文字は、小見出しが 16px / 行高 24px の太字、箇条書きが 14px / 行高 24px（SummaryContent の既定の見た目は変えない）。要約・追加見極め内容・よかった点のどれも無いセクションは話題行にしない
  5. 情報収集項目: `selection_basic_status` がある企業だけ、Table（項目 / 内容）で。markdown の `###` 見出しを項目、本文を内容にする
- 表示条件: いまの feature gate（access_code）のまま（論点 12-4）
- 部品: component-ui の Heading / Table / Button（text）/ IconButton / Divider / Icon と、既存の SummaryContent・ChapterVideoModal。観点スコアの描画は、既存の ScoreBar（r-recruit / dentsu / chuden にローカル重複）を shared に 1 つ起こして使うか、EvaluationStar（整数 0〜5）にするかを実装時に決める（max_score は 3 / 4 / 5）
- 既存への影響: 既存テーブルの読み取りのみ。既存のレポート画面（カスタム企業の部品を含む）は変更しない
- PR: company-web 1 本（default の SessionSummary の置き換えと hooks）。載せる列車は着手時に決める。サマリータブは feature gate 配下なので E2E は access_code 付きで回す

## TODO

### A. サマリータブ（現在の機能で作れる範囲）
- [x] 既存データの棚卸し: interview_summary の出力項目、セクション開始時刻、既存の観点評価（企業別）。結果は research へ
- [x] 上の表の「現在の機能で出せるか」を確定し、部位ごとに「出す / 非表示」を決める（discussion 論点 12。人物要約だけ調査後に決める）
- [x] r-recruit などの企業別カスタムの総合評価と「面接全体の印象」の出力を調べる（research「企業別カスタムの総合評価と「面接全体」の出力」）
- [x] 人物要約の扱いを決める（論点 12-3: D レーンまで非表示）
- [x] 取得 API と画面の設計（既存部品のみ）: 上の「設計 › A」
- [x] 設計の確認と、載せる列車の決定（2026-10-17 着手承認。列車は release/20261027）
- [x] 実装 PR（company-web）: [#3257](https://github.com/jsontyper/ilink/pull/3257)（base release/20261027、ブランチ feature/session-summary-default-existing-data）
- [x] #3257 のレビュー指摘の対応（判定区分だけの観点を除外、話題名を Heading level 4 に。component-ui の丸ごとモックは vitest が CSS を扱えないため据え置き）。2026-10-17 release/20261027 にマージ
- [x] E2E（access_code 付きのサマリータブ）: [#3259](https://github.com/jsontyper/ilink/pull/3259)（base release/20261027、6 シナリオ実走 pass）。release/20261027 にマージ
- [x] 対話ログか面接レポートが無い回で、サマリーが約 7 秒読み込み表示のままになる（取得 API の 404 に既定 retry 3 回が効く）: [#3261](https://github.com/jsontyper/ilink/pull/3261) で 404 をリトライしないようにした
- [x] interview-logs の README の SummaryComponent 表を #3257 に合わせる: [#3260](https://github.com/jsontyper/ilink/pull/3260)
- [x] 話題行の中身を「AIの所見を見る」で開閉するアコーディオンに入れる: [#3271](https://github.com/jsontyper/ilink/pull/3271)
- [x] 要約の「・」の文を見出しの下（アコーディオンの外）に出し、中は追加見極め内容とよかった点にする: [#3274](https://github.com/jsontyper/ilink/pull/3274)
- [x] 評価観点の見出しの下に罫線と注意文を置く: [#3269](https://github.com/jsontyper/ilink/pull/3269)
- [x] 点数を評価軸名のすぐ右に寄せる（評価軸名 | 点数 | 一言コメント | 開閉）: [#3270](https://github.com/jsontyper/ilink/pull/3270)（#3269 のブランチにマージし、#3269 と一緒に release へ）
- [x] 一言コメント（short_comment）を出す: [#3273](https://github.com/jsontyper/ilink/pull/3273)
- [x] 評価理由の「応募者の発言」に動画の時刻を付ける（対話ログとの照合）: [#3276](https://github.com/jsontyper/ilink/pull/3276)
- [x] 動画モーダルの状態の変数名を `playingChapter`（型 `PlayingChapter`）に整理する（挙動は変えない）: [#3299](https://github.com/jsontyper/ilink/pull/3299)
- [x] サマリータブ先頭の注意書きの文字を、評価観点の注意文と同じ `typography-body12regular text-text03`（12px）にする（AI面接タブの注意書きは変えない）: [#3297](https://github.com/jsontyper/ilink/pull/3297)
- [x] 評価観点の注意文の文言を「AI評価は参考情報です。最終的な判断は、動画・文字起こしをご確認のうえで行ってください。」にする: [#3298](https://github.com/jsontyper/ilink/pull/3298)
- [x] サマリータブの先頭に AI 生成の注意書きを出す: [#3284](https://github.com/jsontyper/ilink/pull/3284)
- [x] 大見出しの下に罫線を引き、人物要約の見出しを「人物像」にする（人物要約が無ければセクションを出さない）: [#3285](https://github.com/jsontyper/ilink/pull/3285)
- [x] 話題行を評価観点の下の「アジェンダ毎の要約」に移し、話題行の間の罫線をやめて間隔を 24px にする: [#3286](https://github.com/jsontyper/ilink/pull/3286)
- [x] 話題行と評価観点の開閉ボタンを下矢印のアイコンだけにする（aria-label は残す）: [#3287](https://github.com/jsontyper/ilink/pull/3287)
- [x] 評価観点の行の間の罫線をやめ、行送りを 52px に広げる: [#3288](https://github.com/jsontyper/ilink/pull/3288)
- [x] 時刻の再生ボタンをリンク色の 12px 太字にする: [#3289](https://github.com/jsontyper/ilink/pull/3289)
- [x] 開いた所見の文字の大きさをモックに合わせる（SummaryContent に任意の size small を足す。評価理由はもともとモックと同じ大きさ）: [#3292](https://github.com/jsontyper/ilink/pull/3292)

### B. 基盤
- [x] 実装イメージの Artifact（現行 / 企画 / 仮実装の経路を図で）: [評価生成の経路](https://claude.ai/artifact/P3qEJQCe6iZ9SGJsFyk6hj)
- [ ] Artifact で議論し、決定を discussion へ
- [ ] 以降の TODO は決定後に書く

### C. DB
- [x] ER 図の Artifact（既存テーブル＋ evaluation_results ＋ AI面接評価設定の案）: [評価データの ER 図](https://claude.ai/artifact/SPwtnmW8vENJPT64A1dTNW)
- [x] 論点 8（評価結果の置き方）の決定（実行状態の置き場は B レーン）
- [x] ilink-frontend に `interview_metric_evaluations` を追加する DB スキーマの PR: [ilink-frontend #5901](https://github.com/jsontyper/ilink-frontend/pull/5901)（base release/20261027。部分 unique index は migration の raw SQL、JSON 列は interview_summaries に合わせて json 型）。job_applicant_id / job_id / company_id（nullable・RESTRICT）を追加し、2026-10-17 release/20261027 にマージ
- [x] company-web への schema 同期: [#3258](https://github.com/jsontyper/ilink/pull/3258)（base release/20261027、schema.prisma のみ。InterviewerMaster.code のコメントのずれと schema 以外の既存のずれは混ぜていない）。release/20261027 にマージ
- [x] ai-backend の SQLAlchemy モデル: [ilink-ai-backend #2460](https://github.com/jsontyper/ilink-ai-backend/pull/2460)（base release/20261027。FK は interview_report_id のみ宣言、job_applicant_id / job_id / company_id は ai-backend に参照先モデルが無いため素の列。部分 unique index はモデルに宣言しない）。release/20261027 にマージ

### D. 評価指標
- [x] ai-backend: 共通パイプラインの移植（保存先 interview_metric_evaluations、既存レポートは不変）: [#2461](https://github.com/jsontyper/ilink-ai-backend/pull/2461)
- [x] ai-backend: 指標の YAML（人物要約・回答の傾向・自社の評価軸）と生成 API（`POST /api/interview_metric_evaluations/`）: [#2462](https://github.com/jsontyper/ilink-ai-backend/pull/2462)
- [x] ai-backend: 評価軸を 1 軸 1 ファイルに切り出し、版を v4・指標名を person_summary / overall_evaluation / axis に整理（discussion 論点 18）: [#2463](https://github.com/jsontyper/ilink-ai-backend/pull/2463)
- [x] ai-backend: LLM の出力を JSON Schema で縛り、保存前に score を満点の範囲で確かめる（論点 19）: [#2464](https://github.com/jsontyper/ilink-ai-backend/pull/2464)
- [x] ai-backend: harutaka_live の aspect 47 個をすべて axis に写す（指標からはまだ参照しない）: [#2465](https://github.com/jsontyper/ilink-ai-backend/pull/2465)
- [x] ai-backend: 評価軸の出力に一言コメント short_comment（30 文字程度、必須）を足す。プロンプトと schema の両方、版は v4 のまま: [#2466](https://github.com/jsontyper/ilink-ai-backend/pull/2466)
- [x] company-web: ドロワーメニュー「評価指標を解析」から生成 API を呼ぶ: [#3262](https://github.com/jsontyper/ilink/pull/3262)
- [x] ilink-frontend: ai-backend の生成クライアントを再生成し、評価指標 API の型を足す: [ilink-frontend #5903](https://github.com/jsontyper/ilink-frontend/pull/5903)
- [x] company-web: サマリータブの人物要約・評価観点を interview_metric_evaluations 読みに差し替え: 読み取り API [#3264](https://github.com/jsontyper/ilink/pull/3264)、hooks（人物要約と評価軸グループを読み、解析後に取り直す）[#3265](https://github.com/jsontyper/ilink/pull/3265)、画面と E2E [#3266](https://github.com/jsontyper/ilink/pull/3266)
- [ ] 面接終了時のリアルタイム生成（後で）

上の PR はすべて release/20261027 にマージ済みで、release/20261215 へのバックマージも済み。

### E. 整理
- [x] 単位 1 企画①の要約と論点
- [x] 単位 2 企画②の要約と論点
- [x] 単位 3 実装範囲メモ（20260907）と企画の差分
- [x] 単位 4 #2129 の中核（API → オーケストレーター → 共通パイプライン → 既存の変更箇所）
- [x] 単位 4 の残り: プロンプト YAML の出力形式（根拠・引用の有無）、企業別 feedback 設定の指標、テストの範囲
- [x] 単位 5 #5400（migration → 終了 hook → API hook）
- [x] 既存への影響の棚卸し（面接終了の入口 / API / 生成 / 保存 / 表示 / 運用）: research「既存への影響の棚卸し（初版）」。要確認 2 件も確認済み（同「要確認 2 件の確認結果」）
- [ ] #2129 / #5400 の変更の 3 分類（論点 3）

### F. 残り
- [ ] 論点 6 / 9 / 10 の決定後に書く
