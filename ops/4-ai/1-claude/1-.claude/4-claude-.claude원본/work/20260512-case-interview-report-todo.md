# ケース面接 レポート対応 TODO

作成日: 2026-05-12
対象機能: ケース面接（br-campus 系）の応募者向け／企業向けレポート

## スコープ

- 本ドキュメントは **レポート関連の不具合・改修対応のみ** を対象とする
- 面接対話エンジン側（深掘り回数・aspect 判定など）は **別担当が対応** のため対象外

## リポジトリ分担早見表

| リポジトリ | 役割 | URL ホスト |
| --- | --- | --- |
| `ilink` | 企業向け Web（`services/company-web`）+ 外部 API（`services/external-api`） | `company.*` |
| `../ilink-frontend` | 応募者向け Web（Next.js 14）、3D アバター、応募者向け feedback-report | `app.*` |
| `../ilink-ai-backend` | AI 評価・発言抜粋生成・AI フィードバック生成・深掘り生成（FastAPI） | — |

凡例（各タスクに付与する **関連リポジトリ** タグ）:
- `ilink` = 企業向け Web 側の修正が必要
- `ilink-frontend` = 応募者向け Web 側の修正が必要
- `ilink-ai-backend` = AI バックエンド側（データ生成・整形）の修正が必要

## 参考 URL

### セッション1（事象詳細の起点）

- 応募者向けレポート: https://app.development.terras.harutaka-dev.jp/feedback-report/custom/br-campus/369456b6-92e9-4961-9d04-58d14c5dfd7e?company_code=br-campus&job_code=br-campus&questionGroupId=br-campus-case-interview-v1&applicantSummaryId=e5770d96-369b-4342-957c-e95007b8ef37

- 企業向けレポート: https://company.development.terras.harutaka-dev.jp/company-report/custom/br-campus/369456b6-92e9-4961-9d04-58d14c5dfd7e?company_code=br-campus&job_code=br-campus

### セッション2（別個体での参考）

- 応募者向けレポート: https://app.entry-interview.harutaka.jp/feedback-report/custom/br-campus/75e400c5-34fc-42a1-be36-4b132bd18638?company_code=br-campus&job_code=br-campus-1783ce8a-723d-4bdf-8c05-37f735fd0ea3&status=passwordChangeSuccessful&questionGroupId=br-campus-case-interview-v1&applicantSummaryId=80de315b-b7a9-457b-9d6e-d60cca2b6804
- 企業向けレポート: https://company.entry-interview.harutaka.ai/company-report/custom/br-campus/75e400c5-34fc-42a1-be36-4b132bd18638?company_code=br-campus&job_code=br-campus-1783ce8a-723d-4bdf-8c05-37f735fd0ea3

## TODO 一覧

### 1. [応募者向けレポート] レイアウトの修正 ✅ 完了

- **対応 PR**: [jsontyper/ilink-frontend#3972](https://github.com/jsontyper/ilink-frontend/pull/3972)（MERGED 2026-05-12）
- **変更ファイル**: `src/components/features/mirai/axis-section/axis-section.tsx`, `src/components/shared/mirai/axis-card/axis-card.tsx`
- **事象**: ケース面接の応募者向けレポートのレイアウトが、想定（未来就活レポート）のコンポーネント仕様になっていない
- **対象パス**: `/feedback-report/custom/br-campus/[sessionId]`
- **想定対応先**: `services/company-web/src/app/(entry)/feedback-report/custom/br-campus/` 配下のページ / コンテンツコンポーネント

#### 参考にすべきレポート（未来就活）

- https://app.interview-practice.mirai.harutaka.jp/v2/feedback-report/e2a66ca0-e788-4dc5-a3aa-a0dc3c4dcac3

#### ずれているポイント

1. **軸ごとの構成要素の外枠**
   - 現状: 角に丸みがついている／縁の色が白い
   - 修正: 角の丸み **不要**、縁の色も白以外（未来就活側の仕様に合わせる）

2. **お題目（セクション見出し）のスタイル**
   - 現状: 仕様と異なる
   - 未来就活の参考マークアップ:
     ```html
     <div class="flex-1 justify-start font-kosugi text-2xl font-normal leading-10 text-sky-600">総合評価</div>
     ```
   - 修正: フォント `font-kosugi`、サイズ `text-2xl`、ウェイト `font-normal`、行高 `leading-10`、色 `text-sky-600` に揃える

3. **「面接で見えたあなたの強み」「特に印象的だったポイント」「あなたの発言（抜粋）」の小見出し**
   - 現状: 仕様と異なる
   - 未来就活の参考マークアップ:
     ```html
     <div class="h-8 justify-center self-stretch text-lg font-medium leading-loose text-[#006EDA]">持続性を伝えるには？</div>
     ```
   - 修正: 高さ `h-8`、サイズ `text-lg`、ウェイト `font-medium`、行高 `leading-loose`、色 `text-[#006EDA]` に揃える

4. **「あなたの発言（抜粋）」のリスト表現**
   - 現状: 背景色付きのブロック表示
   - 修正:
     - **箇条書き** にする
     - 背景色は **不要**

### 2. [応募者向けレポート] 不足項目の追加 ✅ 再解析で 5 軸復活を確認

- **関連リポジトリ**: `ilink-frontend`（表示側） + `ilink-ai-backend`（評価軸データ生成側・**主因がここにあった**）
- **対応 PR（backend）**: [jsontyper/ilink-ai-backend#1610](https://github.com/jsontyper/ilink-ai-backend/pull/1610)（MERGED 2026-05-12T06:38:07Z）
- **事象**: 応募者向けレポートで表示すべき評価軸が、企業向けレポートと比べて欠落している／データが入っていない
- **対象パス**: `/feedback-report/custom/br-campus/[sessionId]`
- **判明した根本原因（PR #1610 調査結果）**:
  - `example_answers_analyzer` の Gemini レスポンスが **壊れた JSON**（unterminated string）を返していた
  - 二重サイレント連鎖: `_text_to_json` の JSONDecodeError キャッチ → `error_result` フォールバック → 後段で `KeyError: 'example_answer'` → 並列 except での `print` 握りつぶし
  - 結果として `competencyExplanations[]` の生成パイプラインで **想像力軸** が silent に脱落（セッション1）
  - `ratingScales[]` は competency analyzer の結果から直接組まれ（パース不要）、企業向けレポート側は 5 軸表示できていた → 「企業向けと応募者向けで差が出る」の正体
- **PR #1610 の修正内容**:
  - br-campus 限定で **structured output**（Gemini ネイティブ `json_schema` モード）を有効化
    - 対象 analyzer: `improvements_analyzer` / `example_answers_analyzer`
    - スキーマ: `app/yaml/schema/ja/feedback/br-campus/feedback_{improvements,example_answers}.yaml`
    - `BaseAnalyzer._create_llm_for_target` を `with_structured_output(method="json_schema", include_raw=True)` 経由で wrap、OpenAI 系は `strict=True`
  - 他ブランド（v1/v2 等）は YAML 不在 → 従来パスで動作（**副作用は br-campus 限定**）
  - 並列 except の `print` → `logging.error` で `session_id` / `section` / `competency` / `exc_info` を出力（欠落軸の運用検知が可能に）
  - リグレッションテスト 13 ケース追加
- **想定対応先**:
  - `ilink-ai-backend` 側: ✅ 対応済み（PR #1610）
  - `ilink-frontend` 側: 再解析後、表示側で受け取れているかの再現確認
- **再解析結果（2026-05-12, dev `369456b6-...`）**:
  - `docs/operations/recover_feedback_report.sh` 実行: `report_id: 9417`, `status: completed` (24.12 秒)
  - GCS `result_example_answers.json`: **「想像力」エントリ復活**、5 軸すべて存在
  - Cloud Logging: `improvements` / `example_answers` ともに **`structured_output = True` × 5 軸**
- **残作業**: prod セッション `75e400c5-...` の再解析・他ブランドへの structured output 横展開（PR #1610 備考の通り、YAML 追加だけで有効化可）

#### 期待される評価軸（企業向けレポート基準・5 軸）

1. 分析力・問題解決力
2. 論理的思考力
3. 想像力
4. 創造性
5. 意思決定力

#### セッション1（development / sessionId: `369456b6-...`）

- 応募者向けレポート（4 軸のみ・**「想像力」が欠落**）
  - 論理的思考力
  - 分析力・問題解決力
  - 創造性
  - 意思決定力
- 企業向けレポート（5 軸すべて表示・正常）
  - 分析力・問題解決力 / 論理的思考力 / 想像力 / 創造性 / 意思決定力

#### セッション2（production / sessionId: `75e400c5-...`）

- 応募者向けレポート（**見出しは出ているがデータが入っていない／3 軸分のみ**）
  - 想像力について
  - 分析力・問題解決力について
  - 意思決定力について
  - → 「論理的思考力」「創造性」の見出し自体がない
- 企業向けレポート（5 軸すべて表示・正常）

#### 切り分けポイント

- 応募者側のデータ取得 / 整形ロジックで評価軸がフィルタされている可能性
- 企業側と応募者側で参照しているデータソース or マッピングが異なる可能性
- セッション間で挙動が違う（development の 4 軸 vs production の 3 軸+データなし）ため、データ生成時点でのばらつきも要確認

### 3. [評価付き文字起こしタブ] セクションと AI フィードバックのズレ ✅ 解消確認

- **関連リポジトリ**: `ilink-ai-backend`（紐付けデータ生成側・**主因がここにあった**） + `ilink-frontend`（応募者向け表示側、現状は変更不要）
- **対応 PR（backend）**:
  - [ilink-ai-backend#1612](https://github.com/jsontyper/ilink-ai-backend/pull/1612) **MERGED** — プロンプト側 contract 明示（br-campus 限定）
  - [ilink-ai-backend#1613](https://github.com/jsontyper/ilink-ai-backend/pull/1613) **OPEN** — postprocessor 側の position-based 安全フォールバック
- **事象**: 評価付き文字起こしタブで、セクションごとの文字起こしと AI フィードバックが **1 つ後ろにずれている**（あるセクションの質問・回答に対して、**次のセクションの回答に対するフィードバック** が表示されている）
- **判明した根本原因（PR 調査結果）**:
  - LLM（Gemini 2.5 Flash）が response_relevance の `question_index` に
    - A: 面接記録中の `応募者A{N}:` の N（= `num_total_turns`）をそのまま使う
    - B: 配列上の通し番号 1, 2, 3 を使う
  - のどちらを返すかが **非決定的**
  - `postprocess_dialogue_evaluation` は前者 A を前提に `relevance_index[num_total_turns]` で評価を引いているため、LLM が B を返したセッション（br-campus）では紐付けが **+1 後ろにズレる**
- **PR #1612 の修正（MERGED）**:
  - `app/yaml/feedback/br-campus/feedback_response_relevance.yaml` のプロンプトと JSON Schema description に「`question_index` の値は `応募者A{N}:` の N をそのまま使う」旨を明示
  - 効果: LLM が contract に従えば既存ロジックでそのまま紐付く
  - スコープ: br-campus 1 ファイルのみ。他社展開は dev 検証後に判断
- **PR #1613 の修正（OPEN）**:
  - `postprocess_dialogue_evaluation` に **整合判定 + position-based zip フォールバック** を追加
  - 整合（協力的 LLM）→ 既存ロジック（DB 内容も変わらない、後方互換）
  - 不整合（連番出力など）→ section 順 × applicant 出現順で位置ベース zip
  - `_get_valid_sections` を `set()` → config の `sections` 順保持リストに変更（フォールバックの順序保証に必須、PR #1610 で revert されていた変更の再追加）
  - 15 ケースのリグレッションテスト追加
- **想定対応先**:
  - `ilink-ai-backend`: ✅ PR #1612 MERGED、🟡 PR #1613 OPEN
  - `ilink-frontend` / `ilink`: 変更不要見込み（API・DB 形状とも変わらない）
- **次のアクション**: PR #1612 だけでの再解析結果をユーザー側で確認 → 効果不足なら #1613 マージ後に再検証

#### 再解析（2026-05-12, dev `369456b6-...`）で発覚した副作用

`response_relevance` の解析が起動時に **`KeyError: 'N'`** で失敗:

```
2026-05-12T08:25:35.744853Z [ERROR] Task response_relevance analyze failed:
  session_id=369456b6-..., error='N'
KeyError: 'N'
  at base_analyzer.py:213 prompt = template.format(**input_variables)
```

- **原因仮説（要確認）**: PR #1612 で `feedback_response_relevance.yaml` に追記したプロンプト内に **`応募者A{N}:` という文字列**（`{N}` を「N 番目」の意味で書いた）が含まれているのではないか。Python の `str.format(**input_variables)` は `{N}` を変数参照として解釈するため、`N` がキーとして渡されていないと **KeyError** になる
- **想定修正**: `{N}` を **`{{N}}`** にエスケープ（または `応募者A_N:` などプレースホルダ非競合表記に変更）
- **本タスク（評価付き文字起こしのズレ）への影響**: response_relevance が失敗 → `relevance_index` が空 → `postprocess_dialogue_evaluation` で評価データが付かない可能性
  - **PR #1612 の本来の意図（contract 明示）が機能しないどころか response_relevance 出力自体が落ちる**ため、現在の再解析セッションでは Task 3 の検証ができない
- **検知できた理由**: PR #1610 で `_analyze_target` の except に `session_id` 付き `logging.error` を追加していたため、サイレント失敗にならず Cloud Logging で拾えた
- **取るべきアクション**:
  1. ilink-ai-backend で `feedback_response_relevance.yaml` 内の `{N}` を `{{N}}` にエスケープする follow-up PR を作る
  2. その PR をマージ後、再度 dev セッションで再解析して response_relevance が成功することを確認
  3. その後に Task 3 本体（フィードバックずれ）の検証を実施

#### 解消確認

backend 側の follow-up 対応後、ユーザーの再検証で評価付き文字起こしタブのズレが **解消** されたことを確認（2026-05-13）。

#### 具体例（参考セッション: 応募者向け `/feedback-report/custom/br-campus/75e400c5-...`）

**セクション 1（16:01〜16:02）— 自己紹介**

- AI 面接官:
  > こんにちは。本日、面接を担当する田中 美咲です。緊張せず、リラックスして話していただければと思います。よろしくお願いします。それでは、まず最初にお名前と大学名を教えていただけますでしょうか。
- 福田 遼平:
  > 九州大学から参りました福田良平と申します
- 表示されている AI フィードバック（**返答の適切さ: A**）:
  > 質問に対して、具体的なカフェの状況を想定し、売上向上策として外国人観光客をターゲットとしたマーケティング施策を提案できています。…
- → **本来は自己紹介への評価が出るべき** だが、**次のセクション（カフェ質問）への回答に対するフィードバック** が表示されている

**セクション 2（16:02〜16:04）— カフェ売上 2 倍**

- AI 面接官:
  > それでは面接を始めます。ふくださんには近所のカフェの売り上げを 2 倍にするにはどうしたらよいか、考えていただきたいと思います。…
- 福田 遼平:
  > 私の住んでいる墨田区の曳舟エリアの近くにあるカフェを想定して…外国人の観光客に対するマーケティング施策を提案させていただきます…
- 表示されている AI フィードバック（**返答の適切さ: A**）:
  > 外国人観光客の中でもファミリー層をターゲットとする理由を、客数増加と「ゆっくり休む場所」という需要の観点から説明できています。…
- → 「外国人観光客」の回答に対する評価ではなく、**さらに後ろのセクション（ファミリー層）への回答に対するフィードバック** が表示されている

#### 切り分けポイント

- 紐付けキー（インデックス / セクション ID）が何でマッピングされているか
- データ側のズレか、フロントのオフバイワンか（典型的な off-by-one の可能性）
- ズレの方向は **フィードバックが 1 つ後ろ（次セクション分）に来ている**

### 4. [評価レポート] 発言抜粋が出ない評価軸の対応 ✅ 再解析で example_answers の structured output 動作を確認

- **関連リポジトリ**: `ilink-ai-backend`（発言抜粋生成側・主軸） + `ilink-frontend` / `ilink`（表示側）
- **対応 PR（backend）**: [jsontyper/ilink-ai-backend#1610](https://github.com/jsontyper/ilink-ai-backend/pull/1610)（MERGED 2026-05-12T06:38:07Z、Task 2 と共通）
- **事象**: 一部の評価軸で発言の抜粋が表示されず、代わりに「該当する根拠が抽出できない、または発話量が乏しく評価できない。」が表示される
- **判明した根本原因**: Task 2 と同じく `example_answers_analyzer` の Gemini が壊れた JSON を返してフォールバックしていた。発言抜粋（quote）は `example_answers_analyzer` の出力に乗るため、JSON パース失敗時はその軸の発言抜粋が空 / プレースホルダになっていた
- **PR #1610 の修正適用範囲**: `example_answers_analyzer` も structured output 化済みのため、再解析で **「該当する根拠が抽出できない…」表示が出ていた軸** にも実データが乗る想定
- **想定対応先**:
  - `ilink-ai-backend`: ✅ 対応済み（PR #1610）
  - `ilink-frontend` / `ilink`: 再解析後に発言抜粋が出るかの再現確認
- **再解析結果（2026-05-12, dev `369456b6-...`）**:
  - Cloud Logging: `example_answers` の `structured_output = True` × 5 軸を確認
  - GCS `result_example_answers.json` で 5 軸すべて出力されることを確認（Task 2 と同検証）
- **残作業**: prod セッション `75e400c5-...` の再解析後、各軸の `quote` が実値で乗っていることを表示レイヤで確認

### 5. [企業向けレポート] 表示差異の修正

- **関連リポジトリ**: `ilink`（企業向け Web `services/company-web`・主軸） + `ilink-ai-backend`（評価軸データ生成側・要切り分け）
- **対象パス**: `/company-report/custom/br-campus/[sessionId]`
- **想定対応先**: `services/company-web/src/app/(entry)/company-report/custom/br-campus/` 配下

#### 5-1. drawer と企業向けレポートで表示がずれている問題（**最優先・最悪事象**）

- **関連リポジトリ**: `ilink`（drawer・company-report はどちらも `services/company-web` 配下）
- **事象**: ジョブダッシュボードの **drawer（interview-logs）** と **企業向けレポートページ** で、同一セッションなのに表示内容がずれている
- **比較対象 URL**:
  - drawer: `https://company.development.terras.harutaka-dev.jp/jobs/br-campus/dashboard/interview-logs?sessionId=369456b6-92e9-4961-9d04-58d14c5dfd7e&userId=61af3189-0861-41fb-896f-231828952916`
  - 企業向けレポート: `https://company.development.terras.harutaka-dev.jp/company-report/custom/br-campus/369456b6-92e9-4961-9d04-58d14c5dfd7e?company_code=br-campus&job_code=br-campus`
- **対応方針**: **まずは両者の表示差分の調査が必要**
  - どこがずれているか（評価軸 / スコア / 文言 / 抜粋 / 並び順 など）の特定
  - データソースが同じか、別の API / 別のクエリを叩いているか
  - 整形ロジックの差分があるか
- **想定対応先**:
  - `ilink` 側: drawer コンポーネント（`jobs/[jobCode]/dashboard/interview-logs`）と company-report ページの両方のデータ取得・表示ロジック比較

#### 5-2. 表示内容の整形（評価軸テーブル）

- **関連リポジトリ**: `ilink`（表示・主軸） + `ilink-ai-backend`（スコア値の生成・形式が変わる場合）
- **期待する表示**: 既存レポートと同様、評価軸を **テーブル形式** で並べる
- **構成例（5 軸版）**:
  ```markdown
  ## 評価軸

  | 分析力・問題解決力 | 論理的思考力 | 想像力 | 創造性 | 意思決定力 |
  | --- | --- | --- | --- | --- |
  | A | A | B | C | C |
  ```
- **参考（具体性込み・別パターン）**:
  ```
  具体性 / 分析力・問題解決力 / 論理的思考力 / 想像力 / 創造性 / 意思決定力
  C    / 3                / 3            / 2     / 1     / 1
  ```

#### 5-3. 「要約」「よかった点」「選考基本情報」を評価軸ごとの段落形式に変更

- **関連リポジトリ**: `ilink`（表示・コンポーネント変更のみで完結する想定）
- **現状**: 「要約」「よかった点」「選考基本情報」というタブ／セクション（**表形式**）で表示されている
- **修正**: 評価軸ごとの **段落形式（見出し階層構造）** に変更する
- **期待する構成**:

  ```markdown
  ## 論理的思考力

  ### 評価
  A

  ### 評価の理由
  〜

  ### 面接で見えたあなたの強み
  〜

  ### 特に印象的だったポイント
  〜

  ### あなたの発言
  - 〜
  - 〜
  - 〜
  ```

- **適用範囲**: 上記構成を **各評価軸ごとに繰り返し** 表示する（5 軸分）

## 進め方メモ

- 詳細情報（具体的なレイアウト崩れ箇所・不足項目・対象評価軸など）をユーザーから受領次第、各 TODO に追記する
- 調査着手時は br-campus のコンポーネント構成（`get-company-component.ts` の分岐）を起点に追う
- レポート系の共通実装は `services/company-web/src/components/contents/company-report/` / `feedback-report/` 周辺
