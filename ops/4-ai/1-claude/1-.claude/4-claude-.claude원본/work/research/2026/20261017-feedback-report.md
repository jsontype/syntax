# フィードバックレポート 情報整理

作成日: 2026-10-17
最終更新: 2026-10-17
ステータス: 進行中

## このファイルの役割

フィードバックレポート刷新に関する現状の事実を整理する。判断・提案は置かない（論点と決定は [discussion](../../discussion/2026/20261017-feedback-report.md)）。

## 資料の一覧と読み順

読む順に並べる。状態は 2026-10-17 時点。

| # | 種別 | 資料 | 状態 |
|---|---|---|---|
| 1 | 企画 | ilink-ai-backend [`docs/requirements/20260818-evaluation-metric-common-pipeline.md`](https://github.com/jsontyper/ilink-ai-backend/blob/main/docs/requirements/20260818-evaluation-metric-common-pipeline.md)（評価共通化） | main にあり（198 行）。§5「未解決の論点」に 5.1 セクション横断評価の入力トークン長 / 5.2 移行方針 |
| 2 | 企画 | ilink-ai-backend [`docs/requirements/20260818-evaluation-stream-distributed-execution.md`](https://github.com/jsontyper/ilink-ai-backend/blob/main/docs/requirements/20260818-evaluation-stream-distributed-execution.md)（評価ストリームによる分散実行） | main にあり（192 行）。§6「懸念事項・検討中の事項」に 6.1 並列実行の実行主体と完了検知方式 / 6.2 実行可能な評価ストリーム一覧を取得する API / 6.3 既存の `/api/feedback_report`・`/api/interview_summary` の扱い |
| 3 | 実装メモ | ilink-ai-backend [`docs/requirements/20260907-evaluation-stream-implementation.md`](https://github.com/jsontyper/ilink-ai-backend/blob/feature/feedback_report_upgrade/docs/requirements/20260907-evaluation-stream-implementation.md)（評価ストリームの実装範囲） | #2129 のブランチにのみ存在（55 行）。main には無い |
| 4 | 仮実装 | [ilink-ai-backend #2129](https://github.com/jsontyper/ilink-ai-backend/pull/2129) feedback report の刷新 | open・base main・31 ファイル（+4558 / -26）・最終更新 2026-09-29・main と衝突（mergeable_state: dirty）・レビューなし |
| 5 | 仮実装 | [ilink-frontend #5400](https://github.com/jsontyper/ilink-frontend/pull/5400) feedback reportの刷新 | open・base main・9 ファイル（+725 / -268）・最終更新 2026-09-29・レビュー待ち（mergeable_state: blocked）・PR 本文に「backend #2129 との同時反映が必要」 |

## 仮実装の変更ファイル

### ilink-ai-backend #2129

- 新規（API）: `app/api/v1/evaluation_metrics.py`
- 新規（サービス）: `app/services/evaluation_metric/{__init__,execution_service,main}.py`、`app/services/report_execution_service.py`
- 新規（モデル）: `app/models/evaluation_result.py`
- 新規（YAML）: `app/yaml/evaluation_metric/v1/{config,competency_list,feedback_competency,feedback_concreteness,feedback_example_answers,feedback_improvements,feedback_response_relevance}.yaml`
- 新規（文書）: `docs/requirements/20260907-evaluation-stream-implementation.md`
- 既存の変更: `app/main.py`、`app/models/__init__.py`、`app/models/interview_session.py`、`app/services/feedback_report/analyzer.py`、`app/services/feedback_report/analyzers/competency_analyzer.py`、`app/services/feedback_report/main.py`、`app/services/interview_summary/main.py`、`app/utils/analyzed_data_postprocessor/main.py`
- テスト: `tests/app/api/v1/{test_evaluation_metrics,test_report_generation_integration}.py`、`tests/app/services/evaluation_metric/`、`tests/app/utils/test_competency_rating_selection.py`

### ilink-frontend #5400

- 新規: `prisma/migrations/20260903000000_add_evaluation_results/migration.sql`、`src/hooks/api/use-evaluation-metrics-api.ts`、`src/types/evaluation-metric.ts`
- 既存の変更: `prisma/schema.prisma`、`src/components/contents/interview-screen/hooks/use-request-feedback-analytics.hook.ts`、`src/components/contents/interview-screen-mobile/hooks/use-request-feedback-analytics.hook.ts`（各テスト含む）

### #5400 が追加するテーブル `evaluation_results`

| 列 | 型 | 制約 |
|---|---|---|
| id | BIGSERIAL | PK |
| session_id | VARCHAR(191) | NOT NULL・FK → `interview_sessions.id`（ON DELETE RESTRICT）・index |
| metric_key | VARCHAR(191) | NOT NULL |
| scope | VARCHAR(50) | NOT NULL |
| target_sections | JSON | NOT NULL |
| evaluation_content | JSON | NOT NULL |
| created_at / updated_at | TIMESTAMPTZ(6) | NOT NULL DEFAULT CURRENT_TIMESTAMP |

## 関連（本件との関係は未確認）

- [ilink-frontend #5898](https://github.com/jsontyper/ilink-frontend/pull/5898/changes)（募集ラベルの 3 テーブルを追加する）

## 画面イメージ

- [面談ログ 再構成案](https://claude.ai/artifact/P45X3XpSUfr4yfx1B4cNGQ)（サマリータブを企業専用レポートの構成に合わせた版。2026-10-17）
- [20261017-feedback-report-screens.html](20261017-feedback-report-screens.html)（上の Artifact と同じ内容の単体 HTML）

## 議論用の図

- [評価生成の経路：現行・企画・仮実装](https://claude.ai/artifact/P3qEJQCe6iZ9SGJsFyk6hj)（基盤レーン。2026-10-17。仮実装は API 定義・設定ファイルの実物と PR 本文による）
- [評価データの ER 図：既存テーブルと追加案](https://claude.ai/artifact/SPwtnmW8vENJPT64A1dTNW)（DB レーン。2026-10-17。既存の列は release/20261027 の schema.prisma、追加案は #5400 の migration と AI面接評価設定の設計案。2026-10-17 に論点 8 の決定（企業向け評価テーブル）を反映して作り直し）

## 読んだ資料の要約

### 1. 企画①評価共通化（20260818-evaluation-metric-common-pipeline.md）

作成 2026-07-30・ステータス「ドラフト（実装前に要検討事項の解消が必要）」。

- 評価方法を入力の作り方（scope）で 2 分類する。`section_independent`（セクションごとに LLM を 1 回。例: 具体性・コンピテンシー・相性）と `cross_section`（対象セクションの書き起こしを結合して LLM を 1 回。例: 一貫性）。面接全体の評価は全セクションを対象にした `cross_section` の特例
- 共通パイプラインは「指標定義 YAML（プロンプト・scope・target_sections）→ プロンプト構成 → 非同期 LLM 呼び出し → 指標ごと 1 レコード保存」。`evaluation_content`（JSON）の内部構造は scope で異なる
- 運用の基本方針: 応募者向け（feedback-report）に出す項目はセクション独立評価、企業向け（company-report）に出す項目はセクション横断評価。逸脱は禁止しないが、フロントの汎用レポートページはこの方針に沿って実装される想定
- 現状の `feedback_report` と `interview_summary` は骨格が同じで細部に差（リトライの有無、構造化出力、保存前の合成）。共通化の対象は「YAML 読み込み → プロンプト → LLM → パース → 保存」のみで、`feedback_report` の指標間依存（competency → improvements → example_answers）と後処理合成は置き換えない
- セクション独立評価と面接全体評価を両方出す場合は、独立評価の出力を集約せず、全セクション対象の横断評価として切り離して実行する（方針 2）。乖離を抑えるため、ルーブリック文言を共有することを推奨
- 出力テーブルは未確定。最低限、セッション ID・対象セクション（単一 / 複数の多重度差あり）・LLM の生出力
- 未解決の論点: 5.1 横断評価の入力トークン長（対象セクションが多いと上限超過。要約圧縮・対象の絞り込みは別途設計）、5.2 移行方針（既存を一度に置き換えず、新経路として追加し、依存のない新規指標から段階的に乗せる）

既存との対応（事実）:

- #5400 の `evaluation_results` の列（session_id / metric_key / scope / target_sections / evaluation_content）は §4.4 の最低限の情報と一致する
- 今日の画面（サマリータブ）の評価観点は企業向けレポートに出す項目なので、§4.1 の基本方針ではセクション横断評価に当たる。画面の「評価理由」には時刻付きの根拠（発話の引用）がある

### 2. 企画②評価ストリームによる分散実行（20260818-evaluation-stream-distributed-execution.md）

作成 2026-08-18・ステータス「ドラフト（懸念事項の解消が必要）」。企画①の scope の概念を前提にする。

- 背景: 現状は「評価軸 × セクション」単位の LLM 呼び出しを、ネストした `ThreadPoolExecutor`（`FeedbackReportAnalyzer._parallel_execution` → `BaseAnalyzer._analyze_target`）で並列実行している。複数の面接のレポート生成が重なるとインスタンスのプロセス / スレッド上限を超え、キューイングで生成全体が大幅に遅延する問題が起きている
- 評価ストリーム: 逐次実行する評価プロンプトの集合（1 本、または `competency → improvements` のような直列チェーン）。分岐・合流は持たない（直線のみ）
- 評価 API をストリーム単位で独立させ、別インスタンスへ分散する。共通化（企画①）が済んでいることが前提
- 実行粒度: セクション独立評価は 1 つの定義から対象セクション数分のストリームに分解する（「評価軸 × セクション」）。この粒度なら `ThreadPoolExecutor` が不要になり、逐次 await で足りる
- 設定: 全ストリームを 1 つの `config.yaml` にまとめる（既存パターン踏襲）。ストリーム内の実行順は「YAML の記述順」（案 A）か「order 値」（案 B）で未確定
- 具体例: 現行 feedback_report v1（response_relevance / concreteness / competency チェーン）をセクション 2 つで 6 ストリームに分解。全ストリーム完了を検知した後、既存の後処理でセクション単位に合成し、`dialogue_evaluations` / `session_evaluations` / `user_competencies` に保存する
- 多段プロンプトの応用（アイデア段階）: 証拠抽出 → 採点の分離（採点根拠を発言の引用に紐づける）、下書き → 自己批判、仮説スコア → 根拠十分性チェック（信頼度）、同一判断の複数トーン変換。段数に比例してレイテンシとコストが増える
- 懸念事項: 6.1 並列実行の主体（フロントエンド主体 / バックエンド主体）が未確定。フロントエンド主体の短所はブラウザの同時接続数制限（同一オリジン 6 本程度）、ページを閉じると残りのストリームと後処理が実行されない、フロントを介さない起点に対応できない。6.2 実行可能なストリーム一覧を取得する API が未存在（「実行可能」の判定基準も未確定。完了検知に必要）。6.3 既存の `/api/feedback_report`・`/api/interview_summary` を薄いラッパーにするか別の形で残すか未確定

既存との対応（事実。PR 本文から）:

- #5400: フロントの `evaluateAllMetrics` が実行一覧を取得し、各ストリームを `Promise.allSettled` で並列実行した後に完了 API を呼ぶ。「ページを閉じた後の実行完了保証や永続キューは追加しません」。6.1 のフロントエンド主体に当たる
- #2129: `POST /api/evaluation_metrics/runs/` で対話と実行一覧を保存（6.2 の一覧 API に当たる）、`/runs/{run_id}/streams/{stream_id}/` で 1 ストリームを実行、`/runs/{run_id}/finalize/` で揃った対象を既存のレポート形式へ保存。YAML の scope と順序付き `prompts` 配列で実行を定義（案 A）。2 セクションの標準ケースは 8 リクエスト。「既存個別 API の生成処理は維持」（6.3 は既存を残す側）

### 3. 実装範囲メモ（20260907-evaluation-stream-implementation.md、#2129 のブランチ）

エンジニアが実装時に決めた範囲。企画 2 本を要件として参照している。

- 実行主体は frontend。`evaluateAllMetrics` が実行一覧を取得し、ストリームごとの独立 HTTP を並列に呼び、`Promise.allSettled` の後に完了処理を呼ぶ。タスクキューは追加しない。ページを閉じると未送信リクエストと完了処理が中断し、画面離脱後の完了保証は含まない
- API は 3 本。`POST /runs/`（実行一覧を作る。LLM は呼ばない）、`POST /runs/{run_id}/streams/{stream_id}/`（user_id を検証して 1 ストリームだけ実行・保存）、`POST /runs/{run_id}/finalize/`（揃ったレポートだけ既存形式に合成・保存。LLM は呼ばない）
- 既存の個別レポート API は既存実装のまま維持。新経路から旧レポートの生成メソッドは呼ばず、入力整形・特性選択・出力合成・保存を再利用する
- 実行単位: feedback/v2 の基本ストリームは response_relevance / concreteness / competency → improvements → example_answers の 3 種類。streams は共通 config.yaml の順序付き prompts 配列（企画②の案 A）。section_independent は 1 セクション 1 ストリーム、cross_section は対象セクション群を結合して 1 回
- 企業向け（interview_summary）も新経路の対象。セクション別の要約と、対象バージョンの全体・観点別要約を独立ストリームにする
- モデルは共通 `evaluation_metric/v1/config.yaml` の Gemini。企業ごとのテンプレート・温度・構造化出力・再試行条件は既存設定を使う
- 保存は既存の `evaluation_results` を使い、DB スキーマは追加しない。`metric_key = report_run` の行（行 ID が run_id）に実行時のリクエスト・対話スナップショット・実行一覧・保存済みレポート結果を持ち、`metric_key = report/{run_id}/{stream_id}` の行に各ストリームの成否と各ステップの生出力を持つ
- 成功済みストリームへの再送は保存済み状態を返す。失敗ストリームは同じ run_id・stream_id で再実行できる。保存時・完了時は run 行をロックし、完了処理の再送で保存・通知を重複させない。異なる実行の同時開始や同じ未完了ストリームの同時呼び出しによる LLM 重複は抑止しない
- 通知は既存の BackgroundTasks 方式。永続キューによる配信保証は追加しない
- 検証はローカル（人工対話・実 Gemini・PostgreSQL 16）。GCS 入出力・品質確認・動画合成は fixture、webhook は無効。生成文には入力にない事実の補完と、特性見出しと詳細の不一致が残っている

企画との対応（事実）:

| 項目 | 企画 | 実装メモ |
|---|---|---|
| 並列実行の主体 | 未確定（企画② 6.1） | frontend |
| 実行可能なストリーム一覧 | 未確定（企画② 6.2） | `POST /runs/` を新設 |
| 既存エンドポイントの扱い | 未確定（企画② 6.3） | 維持。新経路は内部処理を再利用 |
| ストリーム内の実行順の表現 | 案 A / 案 B | 案 A（prompts 配列） |
| 実行粒度 | 評価軸 × セクション | 同じ |
| 保存 | 指標ごと 1 行の出力テーブル（企画① 4.4 は未確定）＋既存テーブルへ合成 | `evaluation_results` に run 行とストリーム行を持ち、完了 API で既存形式へ合成 |
| 企業向け interview_summary | 企画①は共通化の対象。企画②の具体例は feedback_report のみ | 対象に含む（セクション別＋全体・観点別） |
| 画面離脱後の完了保証 | 懸念として記載 | 含まない（明記） |

## 既存データの棚卸し（A レーン、2026-10-17）

company-web は release/20261027、ai-backend は引用箇所が origin/release/20261027 と差分なし。根拠は `path:line`。

### 企業向けのセクション要約（interview_summaries）

- 保存単位はセクション 1 つ = 1 行。`state` はセクションコードではなく**表示名**（例: gakuchika → 「ガクチカについて」）。総合評価の行だけ `state = "総合評価"`（ai-backend `app/services/interview_summary/main.py:729-749, 1425-1433`、`app/types/interview_sections.py:297-308`）
- 親の `interview_reports` は `session_id` が unique で、面接 1 回に 1 つ。`overall_evaluations` は応募者向け `feedback_reports` に 1:1（`report_id` unique）で、企業向け側には無い（company-web `prisma/schema.prisma`、release/20261027）
- v1 の出力キーは `interview_summary`（要約）と `deep_dive_points`（追加見極め内容）の 2 つだけ。値は markdown 文字列。モデルは gpt-4o-mini（`app/yaml/interview_summary/v1/summary.yaml:146-158`、`v1/config.yaml:5`）
- `appeal_points`（よかった点）と `selection_basic_status`（選考基本情報）は v1 に無く、企業別 YAML の一部にだけある（aiu 系・altius-link・br-campus 系・century-and・chiba-u・city-odawara・city-shiojiri・goldwin・ishimitsu 系・mii-maruho・nishimatsuya 系・plenus 系・scsk・solasto 系・universcape・welcia-yakkyoku 系。選考基本情報は nishimatsuya / nishimatsuya_v2 を除く）
- company-web は 4 キーだけを読み、見出しを固定で写す（interview_summary → 要約 / deep_dive_points → 追加見極め内容 / appeal_points → よかった点 / selection_basic_status → 選考基本情報）。markdown は `###` で分割して小見出しと箇条書きにする（`src/components/shared/section-summary-report/summary-content/summary-items.ts:13-62`）
- 取得 API は `GET /api/interview-sessions/[id]/interview-report/interview-summaries`。state 省略で全行、指定で 1 行（`src/app/api/interview-sessions/[sessionId]/interview-report/interview-summaries/route.ts:13-74`）
- 面接全体の自由文要約（人物要約に相当するもの）は v1 にも企業別 YAML にも無い。全セクションを入力にするのは総合評価の行だけで、出力は観点採点か判定区分（`main.py:731-777`）

### セクションの開始時刻と発話の時刻

- 既存の動画チャプター（西松屋AP）は、開始秒を `dialogue_evaluations.evaluation_of_dialogue`（発話の配列）の `timestamp` から算出する。連続する同一 `section` を 1 区間とし、先頭発話と最初の発話の差を開始秒にする。タイトルは `section_text`（`use-get-video-chapters.hook.ts:76`、`use-get-agendas.hook.ts:9-57`）
- 要約との突き合わせは `section_text` と `interview_summaries.state` の文字列一致（`use-get-video-chapters.hook.ts:37, 52-68`）
- 1 発話の形: timestamp（ISO）、videoOffsetMs（録画基準 ms。sidecar がある場合のみ。company-web は未使用）、section（コード）、section_text（表示名）、message ほか（ai-backend `app/utils/analyzed_data_postprocessor/types/output.py:20-36`、company-web `src/types/interview-history.d.ts:1-19`）
- `interview_sessions.sections`（JSONB）はセクション名の並び順だけで、時刻は持たない（ai-backend `app/services/section_transition_manager.py:700-722`）
- ライトプランでも `dialogue_evaluations` は LLM なしで同じ形で保存される（`app/services/v2/feedback_report/dialogue_evaluations/main.py:1-11`）

### 観点採点（aspects）

- `aspects.yaml` を持つ企業: chuden / cr-mufg / dentsu / momotaro / r-recruit / towayakuhin / toyota（ほかに汎用 v2）。観点採点を行う版は `VERSIONS_WITH_ASPECTS`（`main.py:182-191`）
- 定義の形: `analysis_aspects: { <セクションコード or "総合評価">: [ {name, max_score, criteria, scoring_guideline: {1: …}} ] }`（`custom/r-recruit/aspects.yaml:2-22, 151`）
- 出力の形（summary_content）: `{ analysis_aspects: [ {aspect_name, score, max_score, reasoning, evidence_quotes: string[], next_interview_theme, next_interview_points: string[]} ] }`。r-recruit の総合評価だけ `assessment_status` が付く（`app/yaml/interview_summary/schema/summary_aspects.yaml`、`main.py:199-204, 924-930`）
- **`evidence_quotes` は文字列の配列だけで、発話の時刻・セクション参照・発話 id は無い。LLM に渡す transcript も `[話者, text]` で時刻を含まない**（`main.py:650-675`）
- 総合評価がある版: r-recruit / softbank-crew / towayakuhin / cr-mufg（`main.py:192-197`）。置き場は `interview_summaries` の `state = "総合評価"` の行（別テーブルではない）。softbank-crew は score ではなく判定区分 `category`（`custom/softbank-crew/overall_evaluation.yaml:4-30`）
- 表示: r-recruit / towayakuhin / cr-mufg は同じ部品で「総合評価」の行だけを表示し、`analysis_aspects` の score / max_score / reasoning / evidence_quotes / next_interview_points を描く（`company-report/get-company-component.ts:32-35`、`custom-report-r-recruit.tsx:14, 44`、`shared/section-summary-report/custom/r-recruit/section-custom-summary-report-r-recruit.tsx:6-17, 40, 106-134`）

### 面接全体の評価（応募者向け側）

- `overall_evaluations`（feedback_reports に 1:1）の中身: `{schemaVersion, extractedCompetencies[{name, description, evidences[]}], overallAxes[{key, name, score, reasoning, evidences[]}], summary{expectedPerformances[], suitablePositions[], growthPotentials[]}, nextRoundFocus[{theme, points[]}]}`。evidence の形は {timestamp "HH:MM:SS", text, label, contribution} だが、プロンプトは「文字起こしに timestamp が無いので evidences は必ず空配列」と指示している（ai-backend `app/schemas/feedback_report/overall_evaluation.py:1-80`、`app/yaml/feedback/v1/overall_evaluation.yaml:49-51`）
- プロンプトがある版: feedback/{v1, v2, v4, canon, cr-mufg, mitsui-kanri, nichia, nichia-resume, suzuyo, trans-cosmos}。企業向け画面で読むのは jsontyper-ai-intv だけ。企業フラグ overallEvaluation はプラン standard = true / light = false（`src/types/company-feature-plan.ts:20-39`）

### サマリータブの現状

- 企業コードが nishimatsuya-ap のときだけカスタム（動画チャプター）、それ以外は「この企業向けのサマリーはありません」の EmptyState（`session-summary/get-session-summary-component.ts:12-18`、`session-summary/default/session-summary.tsx:6`）
- サマリータブは URL の access_code が定数と一致するときだけ表示。初期タブは AI面接（`session-detail-tabs.tsx:52, 93, 105`、`src/hooks/use-feature-accessible.hook.ts:8-11`、`src/libs/feature-gate.ts:18-21`）

## 読んだ資料の要約（続き）

### 4. ai-backend #2129 の中核（API / オーケストレーター / 共通パイプライン / 既存ファイルの変更）

ブランチ `feature/feedback_report_upgrade` の実物を読んだ。プロンプト YAML の出力形式とテストは別途。

#### API（`app/api/v1/evaluation_metrics.py`、prefix `/api/evaluation_metrics`）

- `POST /runs/`: `ReportGenerationRequest`（session_id / user_id / targets 1〜3 種・重複不可 / prompt_version / summary_version / scene / bucket_path / enable_webhook）。`feedback_report` と `dialogue` の同時指定は不可。webhook は `interview_summary` を含むときだけ。返り値は `{run_id, streams[{id, name, scope, target_sections}]}`（:135-209）
- `POST /runs/{run_id}/streams/{stream_id}/`: `{user_id}` を受け、1 ストリームだけ実行（:212-223）
- `POST /runs/{run_id}/finalize/`: 揃った対象を既存形式へ保存し、対象別の status を返す。`enable_webhook` のときは `SonarWebhookService.send_interview_summary_result` を BackgroundTasks で送る（:226-257）
- `POST /evaluate/`（`{session_id, metric_key, bucket_path}`）と `GET /{session_id}/`（`metric_key` で絞り込み）: 指標 1 つを単独で実行・取得する別の入口（:76-127）
- エラー: 設定不備 422 / セッション無し 404 / user_id 不一致 403（:190-199）

#### オーケストレーター（`app/services/report_execution_service.py`）

- `prepare`: セッションと user_id を照合し、共通設定 `app/yaml/evaluation_metric/v1/config.yaml` を読み、`FeedbackReportService(prompt_version, scene)` と `InterviewSummaryService(version = summary_version or prompt_version or "v1")` を組む。GCS から対話データを取り、氏名をカナに置換する（:106-126）
- feedback_report のストリーム: 共通設定の `streams`（3 本）に加え、企業別 feedback 設定に `fit` / `binary_question` / `axis_strength` があればそれぞれ 1 プロンプトの section_independent ストリームとして足す。対象セクションは定義の target_sections（無ければ設定の `sections`）と実施済みセクションの共通部分。section_independent は 1 セクション 1 ストリーム、cross_section は全対象で 1 ストリーム（:128-168）
- interview_summary のストリーム: 実施済みセクションごとに 1 ストリーム（観点採点の版なら観点の変数、そうでなければ transcript と section）。総合評価を持つ版は全セクションを対象にした cross_section ストリームを観点ごとに足す（:169-217）
- 実行一覧は `evaluation_results` に `metric_key = "report_run"` の 1 行として保存。`evaluation_content` に request・model_name・**対話データ全体（raw）**・username・streams・outcomes を持つ。`target_sections` は `session.sections`（:218-245）
- `execute_stream`: 完了済みなら再実行せず `completed` を返す。feedback_report のストリームは、既存の各 analyzer の `_process_transcription` と プロンプト YAML を使い、**モデルは共通設定の `model_name`（Gemini 3.7 Flash）を `get_llm_model_of` で作って既存 analyzer に渡す**（温度は feedback 設定の値、timeout は `LLM_LONG_TASK_TIMEOUT_SECONDS`）。競合する `competency → improvements → example_answers` はストリーム内で順に await し、improvements / example_answers は選ばれた特性ごとにプロンプトを回す（:270-453）
- interview_summary のストリームも **`summary.model_name` を共通設定の値で上書き**してから、既存の構造化出力・パース・再試行条件で実行する（:287-312）
- 結果は `metric_key = "report/{run_id}/{stream_id}"` の行に `{status, output}`（失敗時は error も）で保存。保存前に run 行を `with_for_update` でロックし、完了済みがあれば上書きしない（:313-341）
- `finalize`: run 行をロックし、対象ごとに全ストリームが completed のときだけ保存する。interview_summary は既存の `_parse_summary_content` → `save_summary(commit=False)`、dialogue は既存の `DialogueEvaluationService` の内部関数、feedback_report は既存 analyzer の `result_<key>` にストリーム出力を詰めて `format_results(use_selected_competency=True)` → `save_report(commit=False)`。feedback_report を保存すると dialogue の outcome も同じにする。揃っていない対象は `failed`（"Report streams are incomplete"）（:455-564）
- `finalize` の feedback_report 保存前に `analyzer.report_id = 1` を固定で代入している（:514-518。用途は未確認）

#### 共通パイプライン（`app/services/evaluation_metric/main.py`、`execution_service.py`）

- `EvaluationMetricPipeline.from_yaml(config, metric_key)` → `evaluate_and_save`: 指標 1 つを対象ごとに `asyncio.gather` で実行し、`metric_key` ごとの行として保存する（企画①の「指標ごと 1 行」）。`/evaluate/` から使う。`/runs/` の経路はこのクラスの `generate`（テンプレート整形・再試行・JSON パース）と `run_stream`（逐次実行）だけを使う（main.py:80-211）
- transcript は対話の `section`（無ければ `status`）で絞り、話者を「応募者 / 面接官」で並べる。cross_section は `## セクション: {name}` で結合する。時刻は含めない（main.py:213-263）
- JSON 出力は OpenAI なら `response_format=json_object`、Gemini / Vertex なら `response_mime_type=application/json` を bind（main.py:99-105）

#### 既存ファイルの変更（8 ファイル、+134 / -26）

- `app/main.py`: ルーター登録のみ。`app/models/__init__.py`・`interview_session.py`: モデルの export と relationship 追加のみ
- `app/services/feedback_report/analyzer.py`: `format_results` に `use_selected_competency`（既定 False）を追加。既定値では既存どおり
- `app/services/feedback_report/analyzers/competency_analyzer.py`: `analyze` の後処理を `select_competencies` に切り出し（挙動は同じ）
- `app/services/feedback_report/main.py`: `generate_and_save_report` の保存部分を `save_report(commit=True)` に切り出し
- `app/services/interview_summary/main.py`: `summarize_interview` の保存部分を `save_summary(commit=True)` に、`_get_transcription` の整形部分を静的メソッド `format_transcription` に切り出し
- `app/utils/analyzed_data_postprocessor/main.py`: `process_competency_ratings` に `use_selected_competency` の分岐を追加（既定 False では既存どおり）。特性の表示名は `COMPETENCIES` → `competency_jp_title` の順で引き、無ければ警告して見出しから外す

### 5. ilink-frontend #5400（終了 hook の置換と migration）

ブランチ `feature/feedback_report_upgrade` の実物を読んだ。

- 新規 hook `useEvaluationMetricsApi.evaluateAllMetrics`（`src/hooks/api/use-evaluation-metrics-api.ts`）: `POST {basePath}/api/evaluation_metrics/runs/` で実行計画を受け取り、`streams` ごとに `POST …/runs/{run_id}/streams/{id}/` を `Promise.allSettled` で並列に呼び、最後に `POST …/runs/{run_id}/finalize/` を呼んで対象別の結果を返す。クライアントは `aiBackendGenerateAxios`（既存の応募者向けレポート生成と同じ「generate」系の接続先）と `useBackendGenerateApiConfig`（:11-36）
- 型 `src/types/evaluation-metric.ts`: `ReportGenerationRequest`（session_id / user_id / targets / prompt_version / summary_version / scene / bucket_path / enable_webhook）、`ReportGenerationResponse`（status: completed / partial_failed / failed と対象別の outcome）、`ReportPlan`
- 終了 hook `use-request-feedback-analytics.hook.ts`（PC と モバイルで同じ変更）: 既存の 3 呼び出し（標準プランの `FeedbackReportApi.generate`、ライトプランの `FeedbackReportV2Api.evaluateDialogue`、Entry の `InterviewSummaryApi.post`）を `evaluateAllMetrics` 1 回に置き換える。targets はライトなら `dialogue`、標準なら `feedback_report`、Entry サービスなら `interview_summary` を追加。`prompt_version` は `feedbackPromptVersion || NEXT_PUBLIC_FEEDBACK_REPORT_PROMPT_VERSION`（既存と同じ値を feedback / summary の両方に渡す）、`enable_webhook` は Entry かつ interviewLimit === 1（既存と同じ条件）（:110-131）
- 呼び出しは await せず `.then` で結果をログに出すだけで、提出状態更新・品質確認・動画合成・二重実行防止（useRef と sessionStorage）は既存どおり（:100-170）
- **切替フラグは無い。** この hook がデプロイされた環境では、すべての面接終了が新経路で実行される（既存の 3 API を呼ぶ分岐は残っていない）
- `prisma/schema.prisma` に `EvaluationResult` モデル（`evaluation_results`）と `InterviewSession.evaluationResults` を追加。migration は `20260903000000_add_evaluation_results`。company-web 側には未同期
- テストは PR 本文によると hook / PC / モバイルで 47 件（各ストリームが別 POST になること、全件 settle 前に完了 API を呼ばないこと、一部失敗・開始失敗・完了失敗の動作）。中身は未読

## 企業別カスタムの総合評価と「面接全体」の出力（A レーン 論点 12-3、2026-10-17）

ai-backend は origin/release/20261027、company-web は release/20261027。

- 面接全体を入力にして自由文（印象・人物像・総評）を 1 つ出す出力は、企業別 YAML（custom/*）にも v1〜v4 にも無い。全 summary*.yaml と overall_evaluation.yaml の出力キーを列挙して確認
- 面接全体を入力にする呼び出しは総合評価だけ（r-recruit / softbank-crew / towayakuhin / cr-mufg）。いずれも観点ごとの評価で、自由文の総評キーは無い（`app/services/interview_summary/main.py:188-193, 750-776`）
- r-recruit の総合評価: 観点は「地頭」「対人柔軟性」「主体的思考/行動力」の 3 つ（max_score 5）。観点ごとに overall_evaluation.yaml を 1 回ずつ呼び、state「総合評価」の 1 行の analysis_aspects に連結する。1 観点の出力キーは aspect_name / evaluation_process（step1〜7）/ reasoning（150〜200 字）/ evidence_quotes（応募者発言の配列）/ next_interview_theme / next_interview_points / score / max_score / assessment_status（evaluable | insufficient_evidence。r-recruit だけ）（`custom/r-recruit/aspects.yaml:151-251`、`custom/r-recruit/overall_evaluation.yaml:51-74`、`main.py:199-201, 836-880`）
- towayakuhin は r-recruit と aspects / summary が同一で、overall_evaluation は assessment_status の行が無いだけ。cr-mufg は「前に踏み出す力」「考え抜く力」「チームで働く力」の 3 観点（max_score 4）、evaluation_process は extracted_facts と score_1〜4（`custom/cr-mufg/aspects.yaml:5-41`、`custom/cr-mufg/overall_evaluation.yaml:40-56`）
- softbank-crew は観点採点ではなく判定区分: 「コミュニケーション能力」「コンプライアンス意識」の 2 観点で、出力は aspect_name / category（区分の数値）/ reasoning / evidence_quotes。score・max_score は無い。プロンプトの目的は「人事担当者向けの AI 所感」だが全体の自由文キーは無い（`custom/softbank-crew/overall_evaluation.yaml:4-29, 76-95`）
- company-web の表示: r-recruit / towayakuhin / cr-mufg は同じ部品で「総合評価」だけを描く。描画順は、観点名と ScoreBar → 評価理由（reasoning）→ 発言例（evidence_quotes）→ 次回面接ポイント（next_interview_points）。evaluation_process と assessment_status は描かない（`src/components/shared/section-summary-report/custom/r-recruit/section-custom-summary-report-r-recruit.tsx:6-14, 91-141`）
- `overview`（「面接全体の印象を簡潔にまとめた概要」）を出すのは custom/nishimatsuya_v2/summary.yaml だけで、セクションごとの呼び出しで出る（セクション数ぶんできる）。company-web のレポート系で overview を読む部品は無い（`custom/nishimatsuya_v2/summary.yaml:30, 37-46, 191-193`）
- 汎用 v2: 出力は analysis_aspects（aspect_name / score / max_score / reasoning / evidence_quotes / next_interview_theme / next_interview_points）。aspects.yaml は teamwork_experience セクションだけ（3 観点、max_score 4）。総合評価は無い。"v2" を固定で渡すコード経路は ilink-frontend に無く、env は全 6 デプロイ単位で "v1"（`v2/aspects.yaml:3-23`、ilink-frontend `.claude/work/research/2026/20260910-interview-route-version-usage.md:183`）
- ScoreBar は共通部品ではなく、r-recruit / dentsu / chuden の 3 ファイルにローカル定数として同じ実装が重複している。props は { score, maxScore } で、maxScore 個の丸を並べる（上限の固定値なし。ai-backend は max_score を 3 / 4 / 5 に制限）。momotaro と nttdata-force は「score/max_score点」の文字表示（`section-custom-summary-report-r-recruit.tsx:20-33`、`main.py:1337-1341`）

### 4 の続き. ai-backend #2129 の残り（プロンプト出力 / 企業別設定 / テスト / ブランチの鮮度）

B は `origin/feature/feedback_report_upgrade`、R は `origin/release/20261027`。

- **一括生成（/runs/）が実際に読むプロンプトは企業別・版別の feedback YAML**（analyzer の config の prompt_path。解決先は `app/yaml/{scene}/{prompt_version}/`）。`evaluation_metric/v1/` の YAML を直接読むのは `/evaluate/`（単体評価）だけ。`prepare` が共通設定から使うのは `streams` と `model_name` のみ（B `report_execution_service.py:109-129, 225, 361-362`、`execution_service.py:13`）
- `evaluation_metric/v1/` の出力キー（時刻やタイムスタンプを返すキーは無い。位置の参照は response_relevance の `question_index` だけ）: response_relevance は配列で question_index / quality_evaluation（response_relevance_score 1〜5 と 6 項目の YES/NO）/ reason。concreteness は specificity_* と logical_consistency の YES/NO、score（1〜5）、reason。competency は 5 特性の *_evidence（応募者発言の抜粋を「/」区切り）と *_score。improvements は 3 観点 × （_evaluation / _advice）。example_answers は example_answer のみ（B `feedback_*.yaml`）
- `evaluation_metric/v1/` は分岐時点（2026-09-17）の `feedback/v2` のコピー。R の `feedback/v1・v2・v4` と比べて response_relevance / concreteness / improvements / competency_list はバイト一致、competency（根拠の書き方が「文章」→「発言抜粋」、差分 75 行）と example_answers（制約条件 4 行の有無）が異なる。R の feedback/v2 は 2026-09-27 の ae9799f54 で v1 と同じ内容（モデルは Gemini 3.1 Pro）に変わっている
- 企業別 feedback 設定（R、120 ディレクトリ）で、新経路が拾う `streams` 3 本と fit / binary_question / axis_strength 以外のトップレベルキー: momotaro（company_culture / competencies / job_information。fit の入力）、techvibes（score_labels / competency_section_mapping / enable_fit_analysis）、language（nttdata-force / socio-future / softbank-crew / toyota）。新経路での扱いは未確認
- feedback 設定の model_name（R）: v2 = gemini-3.1-pro / v4 と 11 社 = gemini-3.7-flash / 8 社（ana・br-campus 系・realizegroup 系・solasto_v2・universcape）= gemini-2.5-flash / v1 と残りの全企業 = gpt-4o-mini。新経路はこれを使わず共通設定の gemini-3.7-flash で実行する（B `report_execution_service.py:225, 368-372`）
- interview_summary の model_name（R）: v1〜v3 = gpt-4o-mini、v4 = gemini-3.7-flash。企業別 104 社は gemini-3.7-flash 11 社 / gemini-3.5-flash 1 社（cr-mufg）/ gemini-2.5-pro 2 社（r-recruit・towayakuhin）/ gemini-2.5-flash 7 社 / gpt-4o-mini 83 社。新経路は要約も共通設定で上書きする（B `:287`）
- `analyzer.report_id = 1`: 既存経路も常に 1 を渡す（R `feedback_report/main.py:120`）。参照先は debug の print と後処理の結果 dict の reportId だけで、DB 保存は実 ID を使う。害は無い
- 新経路の `_feedback_stream` は `_upload_analysis_result`（各 analyzer の生結果を GCS の `intermediate/...` に保存）を呼ばない。既存経路は保存する（R `base_analyzer.py:352-405`）
- テスト（B）: LLM はすべてモック。HTTP テスト 10 本（/evaluate/、GET、finalize の対象別 report_id・通知・部分失敗・入力検証・404/422）、SQLite 統合テスト 9 本（r-recruit の総合評価が独立ストリーム、cross_section の結合、標準 8 ストリームで既存テーブルへ保存しモデルが gemini-3.7-flash だけ、ライトは応募者向け LLM なし、再送の重複防止、通知 1 回、失敗チェーンの再実行、他人の user_id 拒否）、パイプライン単体、特性選択の後処理。**既存の `/api/feedback_report`・`/api/interview_summary` を呼ぶ回帰テストは無い**
- `test_loads_v1_metric_with_unchanged_feedback_v2_prompt` は `evaluation_metric/v1` のプロンプトが `feedback/v2` とバイト一致することを assert する。R の feedback/v2 は変わっているので、積み直すと競合と前提崩れが起きる
- ブランチの鮮度: B の先頭は 50ee02250（2026-09-18）で、release/20261027 から 754 コミット遅れ。分岐点は 2026-09-17
- 実装範囲メモに書かれた未対応: 画面離脱後の完了保証なし / 同時実行時の LLM 重複は抑止しない / 通知の配信保証なし / 検証はローカル限定（ログイン・面接画面・本番インフラは未確認）/ React Strict Mode で既存の取得 hook が CancelledError / 生成文の品質課題（入力にない事実の補完、特性見出しと詳細の不一致）

## 既存への影響の棚卸し（E レーン、初版、2026-10-17）

仮実装（#2129 / #5400）をそのまま入れた場合。「種類」は 追加 / 置換 / 削除 / 無し。

| 面 | 既存 | 仮実装 | 種類 |
|---|---|---|---|
| 面接終了の入口 | 2 つ。(1) 終了 hook（面接画面 8 種とプレゼン画面）が 3 API を直接呼ぶ。ライトは対話保存だけ、Entry は interview_summary も。(2) ilink-frontend の分次の後処理バッチが、10 分以上更新のない面接（試行 3 回未満・tutorial 以外。本番は 2026-10-20 JST 以降の面接のみ）に同じ 3 API を投げる | 終了 hook だけを評価 API 1 回（runs → streams → finalize）に置き換え。切替フラグなし。バッチは変更されず旧経路のまま（2 経路が並走する） | 置換（hook）・無し（バッチ） |
| API | 生成 3 本（`/api/feedback_report/generate/`・`/api/v2/feedback_report/evaluate/dialogue/`・`/api/interview_summary/`）と、手動再解析が呼ぶ 3 本（`/api/feedback_report/update/`・`/api/v2/feedback_report/evaluate/overall/`・`/api/interview_summary/update/`） | `/api/evaluation_metrics/*` 5 本を追加。生成 3 本は後処理バッチから、再解析 3 本は company-web から呼ばれ続ける。external-api・ai-backend 内部・他リポジトリからの呼び出しは無い | 追加（既存は残る） |
| 生成 | 版・企業別 YAML のプロンプトと model_name。入れ子のスレッドプールで並列。中間結果を GCS に保存 | プロンプトは同じ版・企業別 YAML。model_name は共通設定で上書き（論点 13）。ストリーム単位の HTTP。中間結果の GCS 保存なし。企業別の追加キー（momotaro / techvibes / language）の扱いは要確認 | 置換（モデル）・削除（中間保存） |
| 保存 | 既存テーブル群 | 既存テーブル群（完了処理で合成）＋ `evaluation_results`（run 行・ストリーム行。対話データ全体を含む。論点 14） | 追加 |
| 表示 | 既存テーブルを読む | 変更なし（完了処理が既存形式で保存する。company-web の schema 同期は要る） | 無し |
| 運用 | 失敗時は API を再呼び出し（全体をやり直し）。webhook は BackgroundTasks | 失敗ストリームだけ再実行。完了処理は冪等。ページ離脱で残りが止まる。同時開始の LLM 重複は抑止しない。webhook は同じ。既存経路の回帰テストなし | 変更 |

### 要確認 2 件の確認結果（2026-10-17）

引用は origin/release/20261027（新経路は origin/feature/feedback_report_upgrade）。

既存 3 API の呼び出し元（終了 hook 以外）:

- 後処理バッチ（ilink-frontend `src/services/batch/interview-post-process.ts`）: ライト以外に `POST /api/feedback_report/generate/`（:261）、ライトに `POST /api/v2/feedback_report/evaluate/dialogue/`（:249）、面談要約に `POST /api/interview_summary/`（enable_webhook は常に false。:318-324）。prompt_version は trial_applicant → カスタム募集の `/interview/custom/<値>` → env の順（:61-71）。対象は論理削除なし・updated_at が 10 分以上前・試行 3 回未満・tutorial 以外。本番だけ作成日時 2026-10-20 JST 以降（:98-107）。応答待ちは 10 秒で打ち切り、応答が無くても「投げた」と記録（:36）。契機は分次ジョブ（`scripts/batch/minutely/interview-post-process.ts:10`）
  - API ごとの対象: generate はライト以外で session_evaluations が 0 件、evaluate_dialogue はライトで dialogue_evaluation が無い、interview_summary は有効な interview_summaries を持つ interview_reports が無い面接。本番の境界は 2026-10-20 00:00 JST
  - 起動は terras の Cloud Run Job（auto-submission-minutely、本番 10 分ごと）。ilink-gcp-infra には minutely ジョブが無い
- 終了 hook を呼ぶ画面は面接画面 8 種とプレゼン画面（ilink-frontend `src/components/contents/presentation-screen/presentation-screen.tsx:585`）
- company-web の手動再解析: 応募者向けは `POST /api/feedback_report/update/`（scene='feedback'、prompt_version は記録済み analysis_version → env → 'v1'）と、総合評価が有効な企業では `POST /api/v2/feedback_report/evaluate/overall/`（version='v1'）。企業向けは `PUT /api/interview_summary/update/`（enable_webhook false）（`src/components/features/interview-logs/hooks/use-reanalyze-feedback-report.hook.ts:25-52`、`use-reanalyze-interview-summary.hook.ts:17-29`）。「応募者向けレポートを開く」は生成 API を呼ばない
- external-api は feedback_reports / interview_summaries を DB から読むだけ。ai-backend 内部からの呼び出しは無く、CLI は開発用の負荷試験と、サービスクラスを直接使うローカル実行 3 本だけ。harutaka-workspace はアジェンダ生成と職種取得だけを呼ぶ。terras-gcp-infra に staging 向けの手動負荷試験がある
- ilink-frontend に用途の無いラッパー hook が 2 つ残っている（`src/hooks/use-feedback-report-api.ts:13`、`src/hooks/use-interview-summary-api.ts:13`）

企業別 feedback 設定の追加キー（111 設定を集計）:

- company_culture / competencies / job_information は momotaro だけ。FitAnalyzer が fit のプロンプト変数に入れる（無ければ空文字）。新経路も同じ読み方（`analyzers/fit_analyzer.py:27-31`、新経路 `:432-443`）
- score_labels / competency_section_mapping / enable_fit_analysis は techvibes だけで、**どれもコードから読まれていない**（既存・新経路とも）。fit を実行するかは `fit` キーの値の真偽で決まる（既存 `analyzer.py:110-123`）。新経路はキーの有無で判定するが、現在の設定に差が出る例は無い（`report_execution_service.py:130-138`）
  - techvibes は `fit` キーがあるので fit は動き、company_culture / competencies / job_information の 3 変数は空文字になる
- language（nttdata-force / socio-future / softbank-crew / toyota）は応答スキーマのファイルパスにだけ使う（`app/yaml/schema/{language}/feedback/{版}/`。存在するのは ja のみ）。プロンプトの言語や出力言語には使わない。新経路も同じ（`base_analyzer.py:193-197`）
  - 4 社とも値は ja で既定値と同じ。効くのは improvements / example_answers の構造化出力スキーマの選択だけ（`analyzers/base_analyzer.py:43-73, 193`）。新経路は既存 analyzer の `_create_llm_for_target` を使うので同じスキーマが選ばれる
- 新経路のブランチの base_analyzer には、release の c776f5f22（2026-10-07）で入った「default スキーマへのフォールバック」が無い。版名のスキーマが無いときにブランチ側は構造化出力をしない（ブランチ `base_analyzer.py:47-61`）
- momotaro / techvibes は既存経路では gpt-4o-mini だが、新経路では共通設定のモデルに変わる（論点 13 と同じ事象）
- 新経路で抜け落ちる追加キーは無い

## 実装済みの評価指標（D レーン、release/20261027、2026-10-17）

すべて release/20261027 にマージ済みで、release/20261215 へのバックマージも済み。

| リポジトリ | PR | 内容 |
|---|---|---|
| ilink-frontend | [#5901](https://github.com/jsontyper/ilink-frontend/pull/5901) | `interview_metric_evaluations` の migration |
| ilink-frontend | [#5903](https://github.com/jsontyper/ilink-frontend/pull/5903) | ai-backend の生成クライアントの再生成（評価指標 API の型を含む） |
| ilink-ai-backend | [#2460](https://github.com/jsontyper/ilink-ai-backend/pull/2460) | 同テーブルの SQLAlchemy モデル（`app/models/interview_metric_evaluation.py`） |
| ilink-ai-backend | [#2461](https://github.com/jsontyper/ilink-ai-backend/pull/2461) | 共通パイプライン（`app/services/evaluation_metric/pipeline.py`） |
| ilink-ai-backend | [#2462](https://github.com/jsontyper/ilink-ai-backend/pull/2462) | 指標 YAML と生成 API（`app/api/v1/interview_metric_evaluations.py`） |
| ilink-ai-backend | [#2463](https://github.com/jsontyper/ilink-ai-backend/pull/2463) | 評価軸の 1 軸 1 ファイル化、版を v4・指標名を整理 |
| ilink-ai-backend | [#2464](https://github.com/jsontyper/ilink-ai-backend/pull/2464) | LLM 出力の JSON Schema と score の範囲チェック |
| ilink-ai-backend | [#2465](https://github.com/jsontyper/ilink-ai-backend/pull/2465) | harutaka_live の aspect 47 個を axis に写す |
| ilink-ai-backend | [#2466](https://github.com/jsontyper/ilink-ai-backend/pull/2466) | 評価軸の出力に一言コメント short_comment を足す（プロンプトと schema） |
| ilink | [#3257](https://github.com/jsontyper/ilink/pull/3257) | サマリータブを既存データで作る |
| ilink | [#3258](https://github.com/jsontyper/ilink/pull/3258) | schema 同期 |
| ilink | [#3259](https://github.com/jsontyper/ilink/pull/3259) | サマリータブの E2E |
| ilink | [#3260](https://github.com/jsontyper/ilink/pull/3260) | 面談ログ README |
| ilink | [#3261](https://github.com/jsontyper/ilink/pull/3261) | サマリーの取得で 404 をリトライしない |
| ilink | [#3262](https://github.com/jsontyper/ilink/pull/3262) | ドロワーメニュー「評価指標を解析」 |
| ilink | [#3264](https://github.com/jsontyper/ilink/pull/3264) | 評価指標の読み取り API |
| ilink | [#3265](https://github.com/jsontyper/ilink/pull/3265) | サマリーの hooks（人物要約と評価軸グループを読み、解析後に取り直す） |
| ilink | [#3266](https://github.com/jsontyper/ilink/pull/3266) | サマリーの画面と E2E |
| ilink | [#3269](https://github.com/jsontyper/ilink/pull/3269) | 評価観点の見出しの下に罫線と注意文 |
| ilink | [#3270](https://github.com/jsontyper/ilink/pull/3270) | 点数を評価軸名のすぐ右に寄せる（#3269 のブランチにマージし、#3269 と一緒に release へ） |
| ilink | [#3271](https://github.com/jsontyper/ilink/pull/3271) | 話題行の中身を「AIの所見を見る」で開閉するアコーディオンに入れる |
| ilink | [#3273](https://github.com/jsontyper/ilink/pull/3273) | 一言コメント（short_comment）を出す |
| ilink | [#3274](https://github.com/jsontyper/ilink/pull/3274) | 要約の「・」の文をアコーディオンの外に出す |
| ilink | [#3276](https://github.com/jsontyper/ilink/pull/3276) | 応募者の発言に動画の時刻を付ける（対話ログとの照合） |
| ilink | [#3284](https://github.com/jsontyper/ilink/pull/3284) | サマリータブの先頭に AI 生成の注意書きを出す |
| ilink | [#3285](https://github.com/jsontyper/ilink/pull/3285) | 大見出しの下に罫線、人物要約の見出しを「人物像」にする |
| ilink | [#3286](https://github.com/jsontyper/ilink/pull/3286) | 話題行を評価観点の下の「アジェンダ毎の要約」に移す |
| ilink | [#3287](https://github.com/jsontyper/ilink/pull/3287) | 開閉ボタンを下矢印のアイコンだけにする |
| ilink | [#3288](https://github.com/jsontyper/ilink/pull/3288) | 評価観点の行の罫線をやめ、行送りを 52px にする |
| ilink | [#3289](https://github.com/jsontyper/ilink/pull/3289) | 時刻の再生ボタンをリンク色の 12px 太字にする |
| ilink | [#3292](https://github.com/jsontyper/ilink/pull/3292) | 開いた所見の文字の大きさをモックに合わせる（SummaryContent に size small） |
| ilink | [#3297](https://github.com/jsontyper/ilink/pull/3297) | サマリータブ先頭の注意書きの文字を評価観点の注意文と同じ 12px にする |
| ilink | [#3298](https://github.com/jsontyper/ilink/pull/3298) | 評価観点の注意文の文言を変える |
| ilink | [#3299](https://github.com/jsontyper/ilink/pull/3299) | 動画モーダルの状態を `playingChapter`（型 `PlayingChapter`）に改名する |

### 生成 API（ai-backend）

- `POST /api/interview_metric_evaluations/`。body は `session_id` / `user_id` / `metric_keys`（省略で config の全指標）/ `version`（省略で `v4`）
- `version` が `v<数字>` なら `app/yaml/evaluation_metric/{version}/config.yaml`、それ以外（企業名）なら `app/yaml/evaluation_metric/custom/{version}/config.yaml` を読む。ファイルが無ければ 422。`custom/` は現在 `.gitkeep` だけ
- 指標ごとに独立して実行し、指標ごとの status（completed / failed / skipped）と、全体の status（completed / partial_failed / failed）を返す。面接レポートが無ければ 404
- 保存: 1 report × 1 指標で有効な行は 1 つ。作り直すときは同じ report・指標の有効な行を論理削除してから入れる（1 トランザクション）。`analysis_version` には config のディレクトリ名（`v4` など）を入れる
- company-web は [#3262](https://github.com/jsontyper/ilink/pull/3262) のメニューから `metric_keys` と `version` を送らずに呼ぶ（v4 の全指標）
- company-web の読み取り API（[#3264](https://github.com/jsontyper/ilink/pull/3264)）: `GET /api/companies/{companyCode}/jobs/{jobCode}/interview-sessions/{sessionId}/interview-report/interview-metric-evaluations`。認可は quality-monitor と同じテナント突合（middleware がトークンの企業とパスの companyCode を突き合わせ、ルートで `findCompanyOrError` と `getInterviewSession` を確かめる。権限は GET の既定の EVALUATOR 以上）。共有リンクと ATS 閲覧ではサマリータブを描画しないので対象外

### 指標と評価軸（v4）

- 設定: `app/yaml/evaluation_metric/v4/config.yaml`。モデルは `gemini-3.7-flash-genai-oidc`（feedback / interview_summary の v4 と同じ）。プロンプトは同じディレクトリの `person_summary.yaml` / `overall_evaluation.yaml` / `axis.yaml`
- 指標（すべて scope は `cross_section`、target_sections 省略で挨拶・終わりなどを除く全セクション）:

| metric_key | 画面の部位 | 参照する評価軸 |
|---|---|---|
| `person_summary` | 人物要約 | なし。出力は `summary`（1〜2 文） |
| `overall_evaluation` | 回答の傾向 | `app/yaml/prompts/ja/overall_evaluation/` の specificity（具体性）/ consistency（一貫性）/ responsiveness（レスポンス） |
| `axis` | 自社の評価軸との適合 | `app/yaml/prompts/ja/axis/` の communication_concise（端的な会話力）/ communication_logical（論理的会話力）/ teamwork_ownership（当事者意識） |

- 評価軸ファイル: 1 軸 1 ファイル、名前は `<軸のキー>.v4.yaml`。`axis/` は harutaka_live の aspect（`app/yaml/harutaka_live/prompts/ja/aspect/`、47 個）をすべて写し、各レベル（S / A / B）に score（5 / 4 / 3）を足したもの。config から参照しているのは上の 3 つだけ
- パイプラインが評価軸から読むのは Title・Definition と、各レベルの score・detailed_criteria（無ければ criteria）。プロンプトには「評価軸名（満点）・定義・点数ごとの採点基準」として渡す
- 採点の目安（全評価軸に共通。プロンプトに記載）: 5〜3 点は各軸の採点基準に当てはまるとき、2 点は判断材料が少なく 3 点に当てはまるかも判断できないとき、1 点は判断材料が無いとき（測定不能）
- 出力（`overall_evaluation` / `axis`）: `axes` の配列で、各要素は `axis_name` / `score` / `max_score` / `reasoning` / `short_comment` / `evidence_quotes`。`short_comment` は点数と理由を 30 文字程度にまとめた一言で、schema で必須（[#2466](https://github.com/jsontyper/ilink-ai-backend/pull/2466)。版は v4 のまま）。保存前に `axis_name` と `max_score` を評価軸の定義（Title と score の最大値）で上書きし、定義の順に並べる
- 出力の JSON Schema: `app/yaml/schema/ja/evaluation_metric/v4/{person_summary,overall_evaluation,axis}.yaml`。schema では評価軸ごとの満点を縛れないので、保存前に score が 1〜満点の整数かを確かめ、外れたらその指標を失敗にする
- 旧名: [#2462](https://github.com/jsontyper/ilink-ai-backend/pull/2462) の時点では版が `v1`、指標名が `person_summary` / `response_tendency` / `company_axis` だった。この名前で dev に保存された行が残っている（evaluation_content のキーは `aspects`）
