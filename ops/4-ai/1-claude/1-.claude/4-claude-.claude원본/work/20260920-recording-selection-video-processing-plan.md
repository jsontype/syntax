# 録画選考の動画処理（文字起こし・再生互換・要約）実装作業記録

作成日: 2026-09-20
最終更新: 2026-09-24
ステータス: 完了（実装はすべて `release/20260929` にマージ済み。残りは本番反映と、下の「残課題」）

## 概要

HARUTAKA v1 の「S3 に入る → MediaConvert が検知 → mp4 に変換 → 文字起こし」を、
ilink の現行 GCP 構成で組み直す。設計の全体像・図・判断の記録は artifact 側にある。

- 設計 artifact: https://claude.ai/artifact/BAWvB6JhL14hoJW1ao2aWM
- 移行調査（v1 側）: `.claude/work/20260403-migration-recording-screening.md`
- 本ファイルは artifact から「進め方」を切り出したもの。設計の根拠は artifact を参照する

### 結論（artifact より）

専用の動画変換サービス（MediaConvert 相当 / Transcoder API）は入れない。
ffmpeg を 2 用途で使い分ける ——
文字起こしのための音声抽出（使い捨て）と、再生のための条件付き正規化（期限付き保管）。
認識は既に使っている Speech-to-Text v2 に載せる。要約は ai-backend に同居させる。

新設インフラは、既存の ilink-frontend 分次バッチ（Cloud Run Job + Cloud Scheduler）への回収タスクの追加と、
正規化版を消す GCS ライフサイクルルールだけ。

## 決定事項（2026-09-19 確定）

| # | 決定 | 補足 |
|---|---|---|
| 1 | 録画は mp4 を第一候補にする | Firefox は MediaRecorder の mp4 非対応のため webm が残る。残りは決定 2 で拾う |
| 2 | アップロードは判定して必要なものだけ正規化 | 全件変換しない。原本は常に保管 |
| 3 | 正規化版は 3 ヶ月で自動削除 | GCS ライフサイクル。原本は残すので作り直せる |
| 4 | WebM の duration 問題も今回で直す | `videoLength` の送信 + 正規化 |
| 5 | 音声が US リージョンを通ることを許容する | AI 面接で既にそうなっており、新規に US へ出すわけではない |
| 6 | 10 分の上限は、アップロードの時点で弾く | v1 は受け付けてから対象外にしていた。提出できるのに結果だけ出ない状態を作らない |
| 7 | フィラー除去は v1 に合わせる | 文字起こしは原文と除去版の 2 列。企業画面は原文、LLM は除去版 |
| 8 | 要約の出し分けはしない | 全件要約する。企業設定のフラグは持たない。設問ごとは将来必要になったら列を足す |

## TODO管理

Phase 1・3〜8 は完了（すべて `release/20260929` にマージ済み）。未実施は Phase 2 の実測と実機確認、
それに本番反映。再生互換の判定条件と要約プロンプトの文面は Phase 2 を通すまで暫定。

### Phase 1: 録画の入口を直す（決定 1・4・6）— 完了

- [x] `ilink-frontend` の `src/utils/media-recorder.ts` の `mimeTypeCandidates` を mp4 優先に変える（[#5617](https://github.com/jsontyper/ilink-frontend/pull/5617)）
  - 既存の `DEFAULT_VIDEO_RECORDER_PRESET` は変えず、録画選考専用の `ENTRY_MOVIE_RECORDER_PRESET` を足した。
    AI 面接を含む 8 箇所の呼び出し元があり、アップロード経路が拡張子を `.webm` で決め打っているため
- [x] クライアントから `videoLength` を送る（録画・アップロードの両経路）（[#5618](https://github.com/jsontyper/ilink-frontend/pull/5618)）
- [x] 10 分の上限を入口で弾く（決定 6）（[#5619](https://github.com/jsontyper/ilink-frontend/pull/5619)）
  - `maxAnswerLength` は旧録画選考の募集編集画面からしか設定できず、採用フローの編集画面は常に null を書く。
    現状この設定は効かないが、旧画面が使われていないため許容した
- [x] 応募者画面の設問文を RichText で描画する（[#5641](https://github.com/jsontyper/ilink-frontend/pull/5641)）
- [ ] Chrome / Safari / Firefox の実機で 録画 → アップロード → 再生 を通す（決定 1 の回帰検証）
  - **未実施。** 応募者側は Cognito が要るため worktree から通せない
  - [x] ビットレート固定（video 800kbps / audio 128kbps）には触っていない

### Phase 2: 実測 — 疎通のみ完了

- [x] terras dev で実録画 → Speech-to-Text v2（`chirp_3`）の BatchRecognize を通す（パイプライン全段の疎通確認）
  - 初回はすべて失敗し、原因 2 つを直した（トラブルシューティングの問題 1・2）
  - #2202 のデプロイ後に録画を撮り直し、2026-09-24 に面談ログの録画選考タブで次の表示を確認した:
    文字起こし（425 文字）・質問に適切に回答しているか（適切）・回答の要約・面談向け深掘り質問 3 件・
    言語解析（具体性 3 / 論理性 3）。起動 → 文字起こし → 要約 → 企業画面の表示まで通っている
- [ ] 精度・所要時間・費用を記録する
- [ ] `ffprobe` で再生互換の判定条件を詰める（HEVC・インターレースの実ファイルで検証）
- [ ] Chirp 3 の出力にフィラーがどれだけ含まれるかを確認する（残課題「画面の文字起こしのフィラー」と対）

### Phase 3: スキーマ — 完了

- [x] 文字起こしテーブル・要約テーブル・再生用の列（`transcoder_status` / `playback_gcs_object_path`）を追加（[#5601](https://github.com/jsontyper/ilink-frontend/pull/5601)）
- [x] 回答系にスコープ列を追加（[#5630](https://github.com/jsontyper/ilink-frontend/pull/5630)）＋ それを書き込む API 対応（[#5632](https://github.com/jsontyper/ilink-frontend/pull/5632)）
- [x] `user_id` の索引を追加（[#5636](https://github.com/jsontyper/ilink-frontend/pull/5636)）
- [x] company-web へ同期（[#2762](https://github.com/jsontyper/ilink/pull/2762)）

### Phase 4: ai-backend — 完了

- [x] 非同期エンドポイントを足す（[#2187](https://github.com/jsontyper/ilink-ai-backend/pull/2187)）
- [x] 文字起こしのモデル（[#2190](https://github.com/jsontyper/ilink-ai-backend/pull/2190)）・GCS 処理とフィラー除去（[#2191](https://github.com/jsontyper/ilink-ai-backend/pull/2191)）・文字起こしサービス（[#2185](https://github.com/jsontyper/ilink-ai-backend/pull/2185)）
- [x] 判定と正規化（ffprobe → 必要なら mp4/H.264）（[#2186](https://github.com/jsontyper/ilink-ai-backend/pull/2186)）
  - 判定条件は HEVC / H.265 とインターレース。H.264 の mp4 と VP8/VP9/AV1 の webm は触らない
  - `-pix_fmt yuv420p` を固定する。10bit のまま H.264 にすると High 10 になり、変換したのに再生できない
  - **条件は実ファイルで未検証（Phase 2）。** `NORMALIZATION_RULES` に 1 つ足せば広げられる形にしてある
- [x] エンドポイントから 3 段（文字起こし → 要約 → 正規化）を実行する（[#2200](https://github.com/jsontyper/ilink-ai-backend/pull/2200)）
- [x] `chirp_3` で失敗する認識設定を直す（[#2202](https://github.com/jsontyper/ilink-ai-backend/pull/2202)）

### Phase 5: ilink-frontend からの結線 — 完了

- [x] 生成クライアント `EntryMovieAnalysisApi` を追加・再生成（[#5638](https://github.com/jsontyper/ilink-frontend/pull/5638) / [#5640](https://github.com/jsontyper/ilink-frontend/pull/5640)）
- [x] 回答保存の直後に ai-backend を呼ぶ（[#5637](https://github.com/jsontyper/ilink-frontend/pull/5637)）
- [x] 呼び出しが失敗しても回答の保存自体は成功させる
  - 依頼モジュールをモックせず境界の `fetch` だけ差し替えて担保。catch を `throw` に変えると
    テストが落ちることまで確認済み
- [x] 依頼のタイムアウトを 60 秒に延ばす（[#5642](https://github.com/jsontyper/ilink-frontend/pull/5642)）

### Phase 6: 回収とライフサイクル — 完了

- [x] ilink-frontend の分次バッチに回収タスク `entry-movie-analysis-recovery` を足す（[#5639](https://github.com/jsontyper/ilink-frontend/pull/5639)）
  - 拾うのは「文字起こし行が無い」と「pending/processing/failed で 30 分以上滞留」。
    直近 7 日・1 回 200 件・再試行上限 3。最終判断は ai-backend の `/recover/` が持つ
  - 当初は ai-backend 側に回収バッチを置く案（[#2195](https://github.com/jsontyper/ilink-ai-backend/pull/2195)、クローズ）だった
- [x] 分次バッチに `GENERATE_API_DOMAIN` を渡し、正規化版だけを消す GCS ライフサイクルルール（90 日）（[terras-gcp-infra#935](https://github.com/jsontyper/terras-gcp-infra/pull/935)）
- [x] 実体が消えてパスだけ残る状態の扱い → **参照前に存在確認**（[#2763](https://github.com/jsontyper/ilink/pull/2763)）
- [ ] 正規化・要約の失敗を再試行する
  - **未実装。** 受理判定は文字起こし行しか見ないため、文字起こしが `completed` なら後段が失敗していても
    `already_finalized` で弾かれる。残課題 1

### Phase 7: 企業画面 — 完了

- [x] 文字起こしと要約の行リソース API（[#2764](https://github.com/jsontyper/ilink/pull/2764)）
- [x] 面談ログの録画選考タブに文字起こしと要約を出す（[#2765](https://github.com/jsontyper/ilink/pull/2765)）
- [x] 再生は正規化版があればそちら、無ければ原本に署名（[#2763](https://github.com/jsontyper/ilink/pull/2763)）
- [x] 非同期前提の待ち時間表示（[#2765](https://github.com/jsontyper/ilink/pull/2765)）
  - 文言は v1 の `Storage#movie_status_message` に合わせた。行が無い場合と未知の status は「作成中」に倒す
- [x] 行間・文字サイズを面談ログドロワーのスケールに揃える（[#2775](https://github.com/jsontyper/ilink/pull/2775)）
- [x] terras の env を直す（[#2768](https://github.com/jsontyper/ilink/pull/2768) / [#2769](https://github.com/jsontyper/ilink/pull/2769) / [terras-gcp-infra#937](https://github.com/jsontyper/terras-gcp-infra/pull/937)）

### Phase 8: 要約 — 完了（文面は暫定）

- [x] 保存先と設問のモデル（[#2196](https://github.com/jsontyper/ilink-ai-backend/pull/2196)）・プロンプト v4（[#2197](https://github.com/jsontyper/ilink-ai-backend/pull/2197)）・サービス（[#2198](https://github.com/jsontyper/ilink-ai-backend/pull/2198)）・テスト（[#2188](https://github.com/jsontyper/ilink-ai-backend/pull/2188)）
- [x] 版の選択を DB から引く
  - 専用の列は足さず、`llm_model_version_masters.prompt_version` に
    `entry_movie_summary/<企業コード or default>/<版>` を詰める規約にした。
    **規約であってスキーマ上の制約ではない。** DB に 1 行も無くても `v4` に落ちて動く
- [x] 入力は「フィラー除去済みの文字起こし」と「設問文」の 2 つ
- [x] 出し分けフラグは実装しない（決定 8）
- [x] 募集内平均は保存せず `job_id + question_id` で都度集計する
- [ ] プロンプトの文面を実測に合わせて調整する（Phase 2 待ち）

### 本番反映 — 未実施

- [ ] terras-gcp-infra: `main` → `live_production_entry_interview` を反映する（2026-09-24 時点で live は main より遅れており #935〜#938 が未反映）
- [ ] `gcloud run jobs describe` で本番の minutely Job に `GENERATE_API_DOMAIN` が入ったことを確認する
- [ ] その後 ilink-frontend（回収バッチ入り）・ilink-ai-backend・ilink を本番へ出す

手順と順序は「本番反映の手順」の節。

## PR 一覧（すべてマージ済み）

### ilink-frontend（base はすべて `release/20260929`。#5634 のみ `main`）

| PR | 内容 |
|---|---|
| [#5601](https://github.com/jsontyper/ilink-frontend/pull/5601) | 解析結果テーブル 2 つと再生用の列を追加 |
| [#5630](https://github.com/jsontyper/ilink-frontend/pull/5630) | 回答系に応募者・企業・ステップのスコープ列を追加 |
| [#5632](https://github.com/jsontyper/ilink-frontend/pull/5632) | スコープ列を回答・セッションに書き込む |
| [#5634](https://github.com/jsontyper/ilink-frontend/pull/5634) | スコープ列に FK を付ける方針を prisma skill に残す |
| [#5636](https://github.com/jsontyper/ilink-frontend/pull/5636) | 解析結果テーブルに `user_id` の索引 |
| [#5637](https://github.com/jsontyper/ilink-frontend/pull/5637) | 回答動画の保存直後に解析を起動する |
| [#5638](https://github.com/jsontyper/ilink-frontend/pull/5638) | 解析エンドポイントの生成クライアントを追加 |
| [#5639](https://github.com/jsontyper/ilink-frontend/pull/5639) | 解析の取りこぼしを分次バッチで拾い直す |
| [#5640](https://github.com/jsontyper/ilink-frontend/pull/5640) | 生成クライアントを再生成し `job_id` を正式引数で渡す |
| [#5641](https://github.com/jsontyper/ilink-frontend/pull/5641) | 動画エントリーの設問文を RichText で描画する |
| [#5642](https://github.com/jsontyper/ilink-frontend/pull/5642) | 解析依頼のタイムアウトを 60 秒に延ばす |

入口の 3 本（[#5617](https://github.com/jsontyper/ilink-frontend/pull/5617) / [#5618](https://github.com/jsontyper/ilink-frontend/pull/5618) / [#5619](https://github.com/jsontyper/ilink-frontend/pull/5619)）も同じ `release/20260929` に入っている。

### ilink-ai-backend（base はすべて `release/20260929`）

| PR | 内容 |
|---|---|
| [#2190](https://github.com/jsontyper/ilink-ai-backend/pull/2190) | 文字起こしのモデル（DDL との不一致を修正） |
| [#2191](https://github.com/jsontyper/ilink-ai-backend/pull/2191) | 文字起こし用 GCS 処理とフィラー除去 |
| [#2185](https://github.com/jsontyper/ilink-ai-backend/pull/2185) | 文字起こしサービス（ffmpeg 抽出 → BatchRecognize → 保存） |
| [#2186](https://github.com/jsontyper/ilink-ai-backend/pull/2186) | 再生互換の判定と正規化 |
| [#2187](https://github.com/jsontyper/ilink-ai-backend/pull/2187) | 解析エンドポイント（起動と `/recover/`） |
| [#2192](https://github.com/jsontyper/ilink-ai-backend/pull/2192) | GCS の日付ベースオブジェクトキーの組み立てを 1 箇所に集約 |
| [#2193](https://github.com/jsontyper/ilink-ai-backend/pull/2193) | GCS 操作の例外契約を「本処理は送出・後始末は握り潰す」に整理 |
| [#2194](https://github.com/jsontyper/ilink-ai-backend/pull/2194) | 対話ログの在り処を DB に残し UTC 日付境界をまたいでも読めるようにする |
| [#2196](https://github.com/jsontyper/ilink-ai-backend/pull/2196) | 要約の保存先と設問のモデル |
| [#2197](https://github.com/jsontyper/ilink-ai-backend/pull/2197) | 要約・評価プロンプトを v4 として追加 |
| [#2198](https://github.com/jsontyper/ilink-ai-backend/pull/2198) | 回答を要約し評価するサービス |
| [#2188](https://github.com/jsontyper/ilink-ai-backend/pull/2188) | 要約・評価サービスのテスト |
| [#2199](https://github.com/jsontyper/ilink-ai-backend/pull/2199) | 対話ログの在り処の解決で呼び出し元のトランザクションを壊さない |
| [#2200](https://github.com/jsontyper/ilink-ai-backend/pull/2200) | エンドポイントから要約と正規化も実行する |
| [#2202](https://github.com/jsontyper/ilink-ai-backend/pull/2202) | `chirp_3` で失敗するのを直す（adaptation を外す） |

[#2195](https://github.com/jsontyper/ilink-ai-backend/pull/2195)（ai-backend 側の回収バッチ）はクローズ。回収は ilink-frontend の分次バッチ（#5639）に移した。

### ilink

| PR | base | 内容 |
|---|---|---|
| [#2762](https://github.com/jsontyper/ilink/pull/2762) | `release/20260929` | company-web へ schema 同期 |
| [#2763](https://github.com/jsontyper/ilink/pull/2763) | `release/20260929` | 再生に正規化版を使い、実体が無ければ原本へ |
| [#2764](https://github.com/jsontyper/ilink/pull/2764) | `release/20260929` | 文字起こしと要約の行リソース API |
| [#2765](https://github.com/jsontyper/ilink/pull/2765) | `release/20260929` | 録画選考タブに文字起こしと要約を出す |
| [#2767](https://github.com/jsontyper/ilink/pull/2767) | `main` | PR 言及の照合を URL のリポジトリで行う（作業中に見つけた hook の誤検知） |
| [#2768](https://github.com/jsontyper/ilink/pull/2768) | `release/20261027` | terras dev の `NEW_HARUTAKA_API_BASE_URL` を dev の Cloud Run に向ける |
| [#2769](https://github.com/jsontyper/ilink/pull/2769) | `release/20261027` | terras の Cognito 管理系 env と stg の新 harutaka API をテンプレートに入れる |
| [#2775](https://github.com/jsontyper/ilink/pull/2775) | `release/20260929` | 録画選考タブの行間と文字サイズを揃える |

### terras-gcp-infra（base はすべて `main`）

| PR | 内容 |
|---|---|
| [#935](https://github.com/jsontyper/terras-gcp-infra/pull/935) | 分次バッチに `GENERATE_API_DOMAIN` を渡し、正規化版 mp4 を 90 日で自動削除 |
| [#936](https://github.com/jsontyper/terras-gcp-infra/pull/936) | 本番 api / generate-api の CPU・メモリを実値に合わせる |
| [#937](https://github.com/jsontyper/terras-gcp-infra/pull/937) | company-web 系 Cloud Run の env を ilink のテンプレートと揃える |
| [#938](https://github.com/jsontyper/terras-gcp-infra/pull/938) | Speech-to-Text サービスエージェントに datalake バケットの読み書き権限（`modules/speech-service-agent`） |

## 確定した呼び出し契約

| 項目 | 値 |
|---|---|
| 起動 | `POST /api/v1/entry_movie/analysis/`（ilink-frontend の回答保存直後） |
| 回収 | `POST /api/v1/entry_movie/analysis/recover/`（ilink-frontend の分次バッチ） |
| ボディ | `{"user_entry_movie_answer_storage_id": "<uuid>"}` |
| 認証 | なし |
| 呼び出し側 | 生成クライアント `EntryMovieAnalysisApi`。起動はタイムアウト 60 秒で `await` する |
| 実行 | `run_analysis`: 文字起こし → 要約（文字起こしが `completed` / `no_speech` のときだけ）→ 正規化（常に） |
| 受理判定 | 文字起こし行だけを見る。`MAX_ATTEMPTS = 3`、`processing` の滞留判定 `STALE_THRESHOLD_MINUTES = 30` |
| 要約プロンプト | `app/yaml/entry_movie_summary/v4/`（v4 = gemini-3.5-flash-lite 世代）。企業別は `custom/` |
| LLM 出力 schema | `app/schemas/entry_movie_summary.py` |
| company-web の API | `jobs/[jobCode]/job-applicants/[jobApplicantId]/user-entry-movie-answer-{transcription,summary}` |

末尾スラッシュは必須（無いと 307 → 405）。ボディのキーに `storage_id` を使わないのは、
企業資産の `entry_movie_storages` と応募者の `user_entry_movie_answer_storages` の
どちらとも読めるため。

`company_id` / `job_id` / `user_id` は ai-backend 側が storage → answer → job と辿って埋める。
**`user_entry_movie_answers.company_id` は nullable で既存行は空なので引き元に使えない。**
`jobs.company_id` から 1 段辿る。

回収バッチの抽出条件（`MAX_ATTEMPTS` / `STALE_THRESHOLD_MINUTES` / 7 日 / 200 件）は ilink-frontend の
`src/services/batch/entry-movie-analysis-recovery.ts` に定数で持つ。ずれても最終判断は `/recover/` がするため
二重実行や上限超えにはならない。

## 本番反映の手順

**順序を守る。逆にすると minutely Job が毎分 exit 1 になる。**

1. terras-gcp-infra の `main` → `live_production_entry_interview` を反映し、apply させる
2. `gcloud run jobs describe` で本番の minutely Job の env に `GENERATE_API_DOMAIN` が入ったことを確認する
3. その後 ilink-frontend（回収バッチ入り）を本番へ出す。ilink-ai-backend・ilink も同じリリースで出す

分次バッチの Cloud Build は image を push するだけで、Job の env は書き換えない（消えない）。
env は terraform が入れるので、1 を先にしておけば 3 のデプロイで失われることは無い。

## 意思決定

### 応募者の保存待ちを許容する（非同期化・Cloud Tasks は見送り）

回答保存の直後に解析を `await` で起動する。ai-backend は受理判定だけして 202 を返し、重い処理は
バックグラウンドタスクで回すため、応募者が待つのは受理までの往復だけ。本番は generate-api が
`minScale=1` でコールドスタートを踏まない。キューを挟む構成（Cloud Tasks など）は運用の部品が増える割に
得るものが小さいので見送った。**本番利用開始後に web の POST latency を確認し、悪ければ見直す。**

### スコープ列には FK を張る

ER 図で線を引かないのは図の描き方の約束で、DB 制約の話ではない
（[ilink-frontend#5634](https://github.com/jsontyper/ilink-frontend/pull/5634) で `.claude/skills/prisma/SKILL.md` に明文化）。

### 回収は ilink-frontend の分次バッチに置く

ai-backend 側に Cloud Run Job を新設する案（[#2195](https://github.com/jsontyper/ilink-ai-backend/pull/2195)）は
クローズした。ilink-frontend には既に毎分動く分次バッチと Scheduler があり、タスクを 1 つ足すだけで済む。
ai-backend 側に置くと Job・Scheduler・image・terraform 変数（回収エンドポイントの URL）を新設することになる。

### `chirp_3` では単語タイムスタンプを残し adaptation を外す（#2202）

`chirp_3` は 2 つの併用を受け付けない。adaptation だけを残すと `words` が返らず区間情報が空になる。
外す adaptation の中身は共通辞書の 1 語だけで、録画選考で応募者が話す場面は少ない。

## トラブルシューティング

### 問題 1: 文字起こしが Speech サービスエージェントの権限不足で失敗する

**症状**: BatchRecognize が datalake バケットの音声を読めず、結果も書けない
**原因**: BatchRecognize は呼び出し元の SA ではなく Speech-to-Text のサービスエージェントで GCS にアクセスする。terras の各環境でエージェントにバケット権限が無かった
**解決策**: [terras-gcp-infra#938](https://github.com/jsontyper/terras-gcp-infra/pull/938)。エージェントの作成と付与を `modules/speech-service-agent` にまとめた

### 問題 2: `chirp_3` で word offsets と adaptation を併用すると失敗する

**症状**: BatchRecognize が `code=13 message=An internal error occurred.`。同じ設定を sync Recognize に送ると `404 Requested entity was not found.`
**原因**: `chirp_3` は `enable_word_time_offsets=True` と inline PhraseSet の `adaptation` を同時に受け付けない。**公式文書に記載が無い。** エラー文から原因は読み取れない
**解決策**: [#2202](https://github.com/jsontyper/ilink-ai-backend/pull/2202) で adaptation を外した（理由は意思決定の節）

### 問題 3: 正規化と要約がどこからも呼ばれていなかった

**症状**: 文字起こしは入るが要約の行も正規化版も作られない
**原因**: エンドポイントのバックグラウンドタスクが文字起こしだけを起動していた。各サービスは単体テストでは通っていた
**解決策**: [#2200](https://github.com/jsontyper/ilink-ai-backend/pull/2200) で `run_analysis` に 3 段をまとめた

### 問題 4: company-web の env が上書き合戦になる

**症状**: terraform で直した env がデプロイのたびに戻る（またはその逆）
**原因**: Cloud Build の `--env-vars-file` は env を全置換する。値の出どころが ilink のテンプレートと terraform の 2 つあり、片方にしか無い値は他方の反映で消える
**解決策**: テンプレートと terraform の両方に同じ値を入れる（[#2768](https://github.com/jsontyper/ilink/pull/2768) / [#2769](https://github.com/jsontyper/ilink/pull/2769) / [terras-gcp-infra#937](https://github.com/jsontyper/terras-gcp-infra/pull/937)）。terras dev の `NEW_HARUTAKA_API_BASE_URL` の向き先も #2768 で直した

### 問題 5: 本番 api / generate-api の CPU・メモリが terraform とずれていた

**症状**: terraform の定義と本番の実値が食い違っていた
**原因**: 本番の実値が terraform 外で変えられ、定義に戻っていなかった
**解決策**: [terras-gcp-infra#936](https://github.com/jsontyper/terras-gcp-infra/pull/936) で terraform を実値に合わせた

### 問題 6: 応募者画面の設問文がリッチテキストを反映しない

**症状**: 動画エントリーの設問文に装飾記法がそのまま出る
**解決策**: [ilink-frontend#5641](https://github.com/jsontyper/ilink-frontend/pull/5641) で RichText で描画

### 問題 7: 録画選考タブの行間が潰れる

**症状**: 折り返した本文の行どうしが詰まる
**原因**: jsontyper の Tailwind プリセットは `leading-*` を % で上書きしており、`leading-6` は 24px ではなく 100%
**解決策**: [#2775](https://github.com/jsontyper/ilink/pull/2775) で面談ログドロワーの 4 段スケールに揃えた

### 問題 8: terras-gcp-infra#933 の registry 設定が dev に apply されていなかった

**症状**: マージ済みの変更が dev に反映されていない
**原因**: `terraform-development.yml` と `terraform-production-entry-interview.yml` の `paths` に `modules/**` が無く、モジュールだけの変更では apply が走らない（`terraform-staging.yml` には有る）
**解決策**: development は 2026-09-24 にローカルから `terraform apply -target=module.registry.google_artifact_registry_repository.ai_solution_repo` で適用した（1 changed）。
production は `live_production_entry_interview` の反映時に入る。ワークフローの `paths` の修正は残課題 2

## 学習事項

- Speech-to-Text v2 の BatchRecognize は GCS へのアクセスをサービスエージェントで行う。呼び出し元の SA に権限を付けても足りない
- `chirp_3` の機能の組み合わせ制約は文書化されていない。新しい設定は sync Recognize の短い音声で先に実 API を叩くと、原因の読めないバッチのエラーを避けられる
- サービスを段ごとに PR に分けると「どこからも呼ばれていない」が単体テストでは見えない。結線の PR を最後に置き、エンドポイントからの経路をテストする
- Cloud Run の env は Cloud Build（全置換）と terraform の 2 経路から書かれる。片方だけ直すと次の反映で戻る
- terras の apply ワークフローはモジュールだけの変更では走らない環境がある。マージ後に plan / apply の実行を確認する

## 残課題（未着手の改善）

| # | 課題 | 補足 |
|---|---|---|
| 1 | 要約（と正規化）だけ失敗した行の再試行口が無い | 受理判定は文字起こし行だけを見るため、文字起こしが `completed` なら `already_finalized` で弾かれる |
| 2 | terras の apply ワークフローの `paths` に `modules/**` が無い | development と production-entry-interview。staging には有る |
| 3 | `cloudrun_scheduler` の `token_creator` が apply のたびに replace される | plan が毎回差分を出す |
| 4 | 企業側の再解析が JST 9 時（UTC 日付境界）をまたぐと部分ログを読む | company-web が `bucket_path` を明示で渡す形にする |
| 5 | 録画選考タブの評価タグが横幅いっぱいに伸びる | 表示の調整 |
| 6 | 画面の文字起こしにフィラーが残る | 決定 7 で企業画面は原文を出す。Phase 2 のフィラー量の確認と合わせて扱いを決める |
| 7 | dev の minutely スケジューラが PAUSED、staging に minutely Job が無い | dev / stg では回収が動かない |
| 8 | 回収バッチの `RECOVER_REQUEST_TIMEOUT_MS = 10s` がコールドスタートより短い | dev / stg（minScale=0）で初回が落ちる。本番は minScale=1 |
| 9 | Phase 2 の再生互換判定条件（HEVC・インターレース）の実ファイル検証 | `NORMALIZATION_RULES` を実測で詰める |
| 10 | 回収バッチの定数コメントが ai-backend に無い定数を指している | `RECOVERY_LOOKBACK_DAYS` / `RECOVERY_LIMIT` は #2187 で ai-backend から消えた |

## 未確定事項

| # | 項目 | 決め方 |
|---|---|---|
| 1 | 再生互換の判定条件 | `ffprobe` で実ファイルを見る。HEVC・インターレースを対象、H.264 の mp4 を対象外として始め、分布を見ながら足す |

ほかは決定済み。決定 1 はリリース前に Chrome / Safari / Firefox の実機確認が要る（Phase 1）。

## 参照情報

### ilink 側

- `ilink-ai-backend` `app/services/entry_movie/analysis.py` — `run_analysis` と受理の上限
- `ilink-ai-backend` `app/api/v1/entry_movie/analysis.py` — 起動と `/recover/`
- `ilink-ai-backend` `app/services/entry_movie/speech_recognizer.py` — `chirp_3` の認識設定
- `ilink-ai-backend` `app/services/entry_movie/summary_service.py` — 版の選択と要約
- `ilink-ai-backend` `docker/gcp/Dockerfile` — ffmpeg 導入済み
- `ilink-ai-backend` `app/core/settings.py` — `GCP_SPEECH_LOCATION = "us"`（Chirp 3）
- `ilink-frontend` `src/utils/media-recorder.ts` — 録画フォーマットの候補順
- `ilink-frontend` `src/libs/entry-movie/analysis.server.ts` — 保存直後の解析依頼
- `ilink-frontend` `src/services/batch/entry-movie-analysis-recovery.ts` / `scripts/batch/minutely/entry-movie-analysis-recovery.ts` — 回収バッチ
- `terras-gcp-infra` `modules/speech-service-agent` — Speech サービスエージェントの権限

### v1 側（出力契約の参照元）

- `HARUTAKA_Server` `db/schemas/entry_movie_gpt_results.schema` — 要約の出力項目
- `HARUTAKA_Server` `app/controllers/api/v1/gpt_inputs_controller.rb` — LLM への入力
- `HARUTAKA_Server` `app/models/storage.rb` — MediaConvert 起動と待ち時間の文言
- `HARUTAKA_Server` `app/services/amivoice_transcribe_service.rb` — v1 の STT 呼び出し
