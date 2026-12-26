# AI面接の STT 利用状況

作成日: 2026-12-17
最終更新: 2026-12-21
ステータス: 完了

## 概要

AI面接の音声認識（STT）がどこで設定され、どの設定パターンがどの程度使われているかの調査サマリ。2 部構成。

- 第 1 部：現在（2026-12-21 時点）の仕組みと利用状況
- 第 2 部：2026-12-17 時点の調査（VAD・STT v1 の削除前）。調査時点の記録としてそのまま残す

2026-12-17 の調査の後、wing-frontend から VAD と STT v1 を削除した（release/20270107 にマージ済み、本番は未反映）。

## 第 1 部：現在（2026-12-21 時点）

### 仕組み

コード（release/20270107）と、本番で動いているものが違う。

| | wing-frontend のブランチ | STT の決まり方 |
|---|---|---|
| 本番（entry / partner-b / jobsite-a） | main と同じ（`live_production_*` の `src/types/stt-version.ts` は main と同一） | 第 2 部の「STT の決まり方」のまま。v1・`stt=1`・VAD の処理が残る |
| 次のリリース（2027-01-07） | release/20270107 | 下記。v2 のみ |

release/20270107 の `src/types/stt-version.ts` の解決順。

1. クエリ `stt_ver=v2`
2. 環境変数 `NEXT_PUBLIC_STT_VER`（デプロイ単位）
3. いずれも無ければ v2

- `SttVersion` は `'v2'` のみ。`stt_ver=v1`・`stt=1`・env の `v1` は無効値として扱い、v2 になる
- 接続先は `/v2/ws/speech_recognition/stream`（Google STT V2 + Chirp 3、adaptation 辞書あり）
- VAD（ブラウザの Web Speech API ＋ MicVAD）は全て削除。プレゼン面接も STT で動く
- `sttVersion` の受け渡し・クエリ `stt_ver`・env は残した（版を増やすときに使う）

### 設定箇所

| 設定箇所 | 単位 | 現状 |
|---|---|---|
| `jobs.interview_url` のクエリ | 募集 | 下の「面接 URL のクエリ」 |
| `job_route_urls.url` のクエリ | 採用フローのステップ | 同上 |
| `NEXT_PUBLIC_STT_VER`（nest-gcp-infra / wing-gcp-infra の tfvars） | デプロイ単位 | entry dev/stg/prod = v2、jobsite-a prod/stg = v2、partner-b prod = 未設定（release/20270107 では既定で v2） |
| wing-frontend の config 直書き URL | 画面 | release/20270107 では `stt=1`・`stt_ver=v1` は無い。`stt_ver=v2` は残る |
| ai-backend `app/yaml/stt_adaptation/` | v2 | `common.yaml` ＋企業別 `city-ukiha` / `east-ntt` / `mixi`（変更なし） |

company-web に STT の設定 UI は無い。

### 残っているもの

| 対象 | 状態 |
|---|---|
| wing-frontend の本番反映 | 未。2027-01-07 のリリースで出る |
| wing-ai-backend の v1 エンドポイント `/ws/speech_recognition/stream` | 残っている（main・release/20270107 とも） |
| LB のパス `/ws/*`（jsontyper-network-platform の `service_list_*.json`） | 残っている |

ai-backend の v1 エンドポイントと LB の `/ws/*` は、フロントエンドが本番に出て v1 への接続 0 を数日確認してから撤去する。

### 利用状況

2026-12-21 に本番を読み取りのみで確認した。

#### 面接 URL のクエリ（DB、`jobs.interview_url` と `job_route_urls.url`）

| 環境 | `stt_ver=v1`（募集 / フロー） | `stt=1` の募集 | `stt_ver=v2`（募集 / フロー） |
|---|---:|---:|---:|
| entry | 0 / 0 | 0 | 11 / 16 |
| partner-b | 0 / 0 | 86 | 1 / 0 |
| jobsite-a | 0 / 0 | 85 | 0 / 0 |

- entry の `stt=1` は 2026-12-18 に外した
- partner-b・jobsite-a の `stt=1` が付く募集は利用されていないので対応しない

#### 実際の STT（action log、直近 30 日。〜2026-12-21）

| 環境 | v2 | v1 | VAD | 備考 |
|---|---:|---:|---:|---|
| entry | 10,265 セッション / 69 企業 | 709 セッション / 15 企業 | 0 | v1 の最後は 2026-12-18 04:54 JST |
| partner-b | 549 セッション | 0 | 0 | 最後のログは 2026-12-09。それ以降は面接のログが無い（理由は未確認） |
| jobsite-a | 3,851 セッション | 0 | 0 | |

entry の日別セッション数。

| 日付 | v1 | v2 |
|---|---:|---:|
| 12/11 | 12 | 311 |
| 12/12 | 18 | 332 |
| 12/13 | 19 | 610 |
| 12/14 | 29 | 2,752 |
| 12/15 | 17 | 2,210 |
| 12/16 | 19 | 174 |
| 12/17 | 22 | 142 |
| 12/18 | 0 | 157 |
| 12/19 | 0 | 109 |
| 12/20 | 0 | 182 |
| 12/21（途中） | 0 | 23 |

- 2026-12-18 以降、entry は全セッションが v2。partner-b・jobsite-a は 30 日間ずっと v2 のみ
- セッション数は社内アカウントを含む
- entry は BigQuery `nest_entry_interview_action_logs`、partner-b・jobsite-a は Cloud Logging（`jsonPayload.metadata.stt_version` があるログを `session_id` で数えた）

## 第 2 部：2026-12-17 時点の調査（VAD・STT v1 の削除前）

ここから下は 2026-12-17 時点の記録で、数字と記述は当時のまま。この時点の仕組み（指定なしは VAD、`stt=1` は v1 扱い、プレゼン面接は VAD 固定など）は、release/20270107 のコードには当てはまらない。「現状」「現行」は 2026-12-17 を指す。

### STT の決まり方

wing-frontend `src/types/stt-version.ts` の解決順。

1. クエリ `stt_ver=v1|v2`
2. クエリ `stt=1`（レガシー。v1 扱い）
3. 環境変数 `NEXT_PUBLIC_STT_VER`（デプロイ単位）
4. いずれも無ければ VAD（ブラウザの Web Speech API）

| パターン | 中身 |
|---|---|
| VAD | ブラウザの Web Speech API |
| STT v1 | Google STT V1（`latest_long`）。`/ws/speech_recognition/stream` |
| STT v2 | Google STT V2 + Chirp 3。`/v2/ws/speech_recognition/stream`。adaptation 辞書あり |

### 設定箇所

| 設定箇所 | 単位 | 現状 |
|---|---|---|
| `jobs.interview_url` のクエリ | 募集 | 下表 |
| `job_route_urls.url` のクエリ | 採用フローのステップ | 下表 |
| `NEXT_PUBLIC_STT_VER`（nest-gcp-infra / wing-gcp-infra の tfvars） | デプロイ単位 | entry dev/stg/prod = v2、jobsite-a prod/stg = v2、partner-b prod = 未設定（VAD） |
| wing-frontend の config 直書き URL | 画面 | partner-b 全質問・お試し名前入力 = `stt_ver=v2`、`jsontyper-part-time-trial-v1` = `stt=1` |
| ai-backend `app/yaml/stt_adaptation/` | v2 のみ | `common.yaml` ＋企業別 `city-ukiha` / `east-ntt` / `mixi` |

company-web に STT の設定 UI は無い。
プレゼン面接は版の指定によらず VAD 固定。

### 利用状況（entry-interview 本番）

#### 実際の STT（action log、直近 30 日）

| モード | セッション | 企業 |
|---|---:|---:|
| STT v2 | 10,282 | 69 |
| STT v1 | 763 | 15 |
| VAD | 0 | 0 |

#### 募集の設定（DB、`jobs.interview_url` ＋ AI面接パスの `job_route_urls.url` を募集単位で集約）

| 設定 | 募集（公開中） | 企業 | 90日で利用あり募集（企業） | 90日セッション | 実際 |
|---|---:|---:|---:|---:|---|
| 指定なし | 518（448） | 202 | 222（108） | 16,000 | env 既定で v2 |
| v1 指定（`stt=1` / `stt_ver=v1`） | 88（82） | 48 | 18（13） | 2,107 | v1 |
| v2 指定 | 9（9） | 6 | 7（5） | 4,602 | v2 |
| v1 指定＋指定なし混在 | 4（4） | 4 | 3（3） | 425 | URL 次第 |
| v2 指定＋指定なし混在 | 4（3） | 3 | 0 | 0 | v2 |

セッション数は社内アカウントを含む。

#### v1 固定で利用中の企業（90日）

momotaro / kusuri-aoki / nitto / customer-a / trans-cosmos / ines / alogi / aiu-university / jsontyper / palacehotel / r-recruit / city-city-a / solasto / lifedrink-company / kentaku / dlight

2026-04 の vtt-error（Edge）対策で `?stt=1` を付与した名残が中心。env 既定が v2 になった後も v1 のまま残っている。

#### v2 を明示している企業（90日）

solasto / nttdata-force / po-nippon-shinyaku / east-ntt / jsontyper-recruit（env 既定も v2 のため外しても挙動は同じ）

### 利用状況（partner-b / jobsite-a 本番、直近 30 日）

| 系統 | env `NEXT_PUBLIC_STT_VER` | 面接 URL のクエリ | 実際の STT（action log） |
|---|---|---|---|
| partner-b | 未設定 | 全導線（本編・模擬面接 `trial_*`・`/interview/trial`）に `stt_ver=v2` が付く（`questions.config.ts` 44 件・`enter-name-form.tsx`） | v2 664 セッション / v1 0 / VAD 0 |
| jobsite-a | v2 | 付かない（env で v2） | v2 3,844 セッション / v1 0 / VAD 0 |

partner-b は env 未設定だが、クエリ無しで面接画面に入る導線が無いため VAD にはならない。通常の面接画面（`vtt_mode` を出すログ）では、entry・partner-b・jobsite-a の全系統で VAD の利用は 0。

### VAD 固定の画面

プレゼン面接（wing-frontend `src/app/interview/presentation/**` の 3 ページ）は `stt_ver` を読まず、常に VAD（Web Speech API ＋ MicVAD）で動く。`vtt_mode` をログに出さないため上の集計には出ない。

| 企業 | セッション（直近 180 日、entry 本番） | 最終利用 |
|---|---:|---|
| br-campus | 81 | 2026-12-04 |
