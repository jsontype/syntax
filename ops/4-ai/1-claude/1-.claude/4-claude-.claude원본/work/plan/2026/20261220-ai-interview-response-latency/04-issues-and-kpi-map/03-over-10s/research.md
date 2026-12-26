# 10 秒超のケース（10〜20 秒）の原因の調査

- 調査日: 2026-12-20。対象: 2026-12-07 の週と 2026-12-14 の週（12/20 途中まで）、v2/stt の画面
- 区間: `user_speech_end` → `vh_speaking_start`（③〜⑥）。週次スクリプトと同じ数え方
- 実装: ilink-frontend origin/main `d9880b0e4`、ilink-ai-backend origin/main `4e017c97a`
- 「実測」はログの集計値、「推定」はログとコードからの読み取り
- 20 秒超は [../04-over-20s/research.md](../04-over-20s/research.md)

## 結論

- 10〜20 秒は 2 週で **495 件**（発話の 0.80%）。**原因は 1 つではなく、4 つがほぼ同じ大きさで並ぶ。**
- 画面側の「待ち」が 3 割強: 「言い切っていない」と判定されたあとの **4.85 秒の待ち**（22%）と、言い切り判定の **5 秒固定待ち**（9%）。どちらも通常の処理 4〜6 秒に足されて 10 秒を少し超える。
- バックエンドの LLM が 3 割弱: **セクション移動で LLM を直列に 2 回呼ぶ**（16%）、**LLM の 1 回が 8〜20 秒かかる**（13%）。
- 残りの 3 割は **画面とサーバーの間が遅い**（31%）。バックエンドも中継も速いのに、画面側だけ数秒余計にかかる。少数の面接に集中する。応募者側の通信と推定。
- 負荷の高い時間に寄る傾向は無い。

## 分布（実測）

| 週 | 発話数 | 10〜20 秒 | 割合 | 面接数（うち 10 秒超あり） |
|---|---|---|---|---|
| 12/07 | 16,627 | 121 | 0.73% | 948（96） |
| 12/14（途中） | 45,304（※） | 374 | 0.83% | 2,528（272） |

※ 12/14 の週は今回の集計時点の値（[baseline.md](../../02-measurement/baseline.md) の記録時は 45,236 発話・2,524 面接）。10〜20 秒の 374 件と 20 秒超の 56 件を足した 430 件は、baseline.md の 10 秒超 430 件・20 秒超 56 件と一致。

### 面接あたりの偏り（10 秒超の全部。20 秒超を含む）

| 面接 1 件の中の 10 秒超の回数 | 12/07 の週 | 12/14 の週 |
|---|---|---|
| 0 回 | 852 面接 | 2,256 面接 |
| 1 回 | 70 | 213 |
| 2〜3 回 | 18 | 39 |
| 4 回以上 | 8 | 20 |

- 10 秒超のある面接の 7〜8 割は 1 回だけ（広く薄く出る）。
- 一方、4 回以上出た 28 面接が、10 秒超 575 件のうち 173 件（30%）を占める。この 28 面接の大半は下の「画面とサーバーの間が遅い」に入る。

### 時間帯・負荷

| 1 時間あたりの発話数 | 時間数 | 10〜20 秒の割合 | 20 秒超の割合 |
|---|---|---|---|
| 100 未満 | 168 | 0.77% | 0.22% |
| 100〜299 | 67 | 0.69% | 0.16% |
| 300〜999 | 20 | 0.60% | 0.07% |
| 1,000 以上 | 16 | 0.90% | 0.12% |

- 負荷が高い時間ほど増える、という関係は無い。
- 時刻別では 1〜6 時台が高い（1 時台 2.46%、6 時台 2.08%。昼は 0.5〜0.9%）。1 時台の大半は 12/15 1 時の 45 件（20 秒超を含む）で、そのうち 33 件は「画面とサーバーの間が遅い」に入る数件の面接。
- 日別では 12/08（1.62%）・12/09（1.12%）・12/15（1.06%）が高い。12/08〜09 は LLM の遅れ、12/15 は通信と言い切り判定の待ち。

### 面接の中の位置

| 位置 | 12/07 の週 | 12/14 の週 |
|---|---|---|
| 最初の 2 ターン | 0.38% | 0.51% |
| 前半 | 0.91% | 0.83% |
| 後半 | 0.60% | 0.88% |
| 最後の 2 ターン | 0.92% | 0.91% |

- 序盤だけ少ない。それ以外に目立つ偏りは無い。

## 原因の分類

![10〜20 秒のターンの原因の内訳](assets/cause-breakdown.png)

図の元データは [cause-breakdown.html](assets/cause-breakdown.html)。

1 ターンを次の時間に分けて、いちばん効いているもので分類した（1 ターン 1 分類）。

| 記号 | 区間 | 出どころ |
|---|---|---|
| 判定 | `user_speech_end` → `vh_processing_start` | 操作ログ |
| 生成 | バックエンドの `Response time of interview_response` | バックエンドのログ（利用者 ID と時刻で突き合わせ） |
| 生成以外 | `vh_processing_start` → `vh_speaking_start` から「生成」を引いた残り（往復の通信・音声合成・再生待ち） | 差し引き |

| # | 原因 | 件数 | 割合 | 12/07 週 | 12/14 週 | 中央値（判定 / 生成 / 生成以外） | 確度 |
|---|---|---|---|---|---|---|---|
| A | 画面とサーバーの間が遅い（生成以外が 3 秒以上） | 153 | 30.9% | 24 | 129 | 2.5 / 3.5 / 6.7 秒 | 場所は確認済み。理由（応募者側の通信）は推定 |
| B | 「言い切っていない」→ 4.85 秒待って強制開始 | 110 | 22.2% | 17 | 93 | 4.9 / 5.3 / 0.8 | 確認済み |
| C | セクション移動で LLM を直列に呼び、生成が 8 秒以上 | 78 | 15.8% | 28 | 50 | 0.2 / 9.8 / 0.9 | 確認済み（直列の回数は推定） |
| D | LLM の 1 回が遅い（生成 8〜20 秒） | 62 | 12.5% | 34 | 28 | 0.2 / 11.6 / 0.7 | 確認済み |
| E | 言い切り判定の 5 秒固定待ち | 46 | 9.3% | 5 | 41 | 6.5 / 3.3 / 0.8 | 推定（待ちの長さがコードの値と一致） |
| F | 突き合わせできず（バックエンドのログに該当なし） | 23 | 4.6% | 6 | 17 | — | 不明 |
| G | 画面が裏に回っていた | 8 | 1.6% | 2 | 6 | — | 確認済み（計測の都合） |
| H | 判定の往復が長い・各段が少しずつ長い | 15 | 3.0% | 5 | 10 | — | 推定 |
| | 合計 | 495 | | 121 | 374 | | |

- 12/07 の週は C・D（LLM）が 51%。12/14 の週は A・B・E（画面側）が 70%。週によって主因が入れ替わる。
- 重なり: A のうち 31 件は判定も 4.5 秒以上（E と重なる）。B のうち 93 件はセクション移動のターン（生成が 5 秒台）。

### 根拠

| # | 根拠（ログ） | 根拠（実装） |
|---|---|---|
| A | バックエンドの所要は通常（中央値 3.5 秒）。中継サーバー側の所要も通常（下の表）。なのに画面では生成以外が 3〜20 秒。153 件は 72 面接。20 秒超と合わせた 190 件は 79 面接で、うち 122 件は 3 回以上出た面接。190 件中 161 件が 12/14〜15 | 画面の HTTP にタイムアウトが無い: `ilink-frontend: src/components/features/v2/virtual-human-viewer/hooks/use-get-dialogue-request.hook.ts:147`。音声は約 120KB を Base64 の JSON で 1 回で返す |
| B | `user_speech_check_complete(is_sufficient=false)` → `user_speech_rejected` → 4.85 秒で `timer_fire(force_end)` → `vh_processing_force_start` の並び | `ilink-frontend: src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx:84`（`ENCOURAGING_SILENT_THRESHOLD_MS = 5000 - 150`）、`:400-410`、`:499-518` |
| C | `post_sub_status=start`（次のセクションの最初の質問）で生成が 8〜17 秒。LLM の 1 回は中央値 5.4 秒 | `ilink-ai-backend: app/services/dialogue_manager.py:886-897`、`app/services/virtual_human_service/response_strategy/main.py:163`。評価項目の選択が挟まると 3 回: `response_strategy/builder/prompt_context_builder.py:137-146` |
| D | `[PERFORMANCE] LLM call: invoke=` が 8〜19 秒で 1 行だけ。再試行の警告なし | `ilink-ai-backend: app/utils/llm_invoke.py:54`（1 回 20 秒まで待つ） |
| E | `user_speech_check_start` → `complete(is_sufficient=true)` が大半で 6〜7 秒。途中で `timer_fire(force_end)` が出るが何も起きない | `ilink-frontend: src/components/contents/interview-screen/hooks/use-speech-sufficiency-check.hook.ts:118-125,134-137`（80 文字以上で文末が助詞なら 5000 ミリ秒待つ）、`:47-63`（その前に形態素解析を最大 8 往復） |
| G | `page_visibility_change(hidden)` がターンの中か直前にある | うなづきの終了が画面の描画に連動: `ilink-frontend: src/components/shared/v2/vrm-viewer/hooks/use-vrm-viewer-controller.hook.ts:101-120` |

### サーバー側の所要時間（実測。2 週間の全リクエスト）

バックエンド（Cloud Run のリクエストログ、12/06 15:00 UTC 〜）:

| API | 件数 | 5 秒超 | 10 秒超 | 20 秒超 | 最大 |
|---|---|---|---|---|---|
| 返答の生成（200） | 107,419 | 6,783 | 211 | 66 | 36.6 秒 |
| 返答の生成（500） | 78 | 66 | 61 | 57 | 42.8 秒 |
| 音声合成（v1） | 98,320 | 10 | 1 | 0 | 15.0 秒 |
| 形態素解析 | 134,365 | 0 | 0 | 0 | 1.0 秒 |

中継サーバー（応募者側サーバーのリクエストログ。12/08・12/14・12/15 の 3 日）:

| API | 件数 | 99.9% 点 | 3 秒超 |
|---|---|---|---|
| 形態素解析 | 約 83,900 | 0.4〜1.1 秒 | 15 |
| 音声合成（v1） | 約 60,600 | 1.4〜1.7 秒 | 15 |

- 音声合成と形態素解析は、サーバー側ではほぼ遅れていない。画面で見える数秒の遅れは、サーバーを出たあと（か届く前）で起きている。
- LLM の 1 回の所要（`invoke=`）: 105,115 回のうち 8 秒超 238、10 秒超 172、20 秒超 65。

## 原因ごとの仕組み

### B: 「言い切っていない」→ 4.85 秒待つ

```mermaid
sequenceDiagram
    participant U as 応募者
    participant FE as 画面
    participant BE as バックエンド
    U->>FE: 話し終える（user_speech_end）
    FE->>BE: 形態素解析
    BE-->>FE: 文末が言い切りの形ではない
    Note over FE: 「言い切っていない」と判定（user_speech_rejected）
    Note over FE: 何もせず待つ。話し終わりから 4.85 秒で強制開始
    FE->>BE: 返答の生成（4〜6 秒）
    BE-->>FE: 返答
    FE->>U: 話し始める（合計 10〜12 秒）
```

- 待ちは「続きを話すかもしれない」ための猶予。話し出せば取り消される。
- 110 件のうち 93 件は、次のセクションに移るターン（生成が 2 回の直列で 5 秒台）と重なっている。待ち 4.85 秒 ＋ 生成 5.3 秒 ＋ 音声 0.8 秒 ≒ 11 秒。
- 「言い切っていない」と判定され、続きが来ないまま返答に進んだターン全体（2 週で約 920 件。[../06-speech-sufficiency-check/research.md](../06-speech-sufficiency-check/research.md) の数え方では 904 回）の 1 割強が 10 秒を超える。

### E: 言い切り判定の 5 秒固定待ち

- 発話が 80 文字以上で、文末が助詞、直前の文末から 10 文字以内のとき、「十分」と返す前に 5 秒待つ。
- その前に、文末が助詞のあいだ形態素解析を最大 8 回、1 回ずつ順に呼ぶ（50 ミリ秒待ち＋往復）。往復が 0.1〜0.2 秒なら 1〜2 秒。
- 合計 6〜7 秒 ＋ 通常の処理 4 秒 ≒ 10〜11 秒。
- この間、4.85 秒の強制開始タイマーも発火するが、判定中なので捨てられる。

### C・D: LLM

- C: セクションを終えるターンは、「評価つきの返答」→「次のセクションの最初の質問」と LLM を順に 2 回呼ぶ。1 回が 4〜5 秒かかると 8〜10 秒。
- D: 1 回の呼び出しが 8〜19 秒かかる。タイムアウトは 20 秒なので、その手前までは待ち続ける。12/08・12/09 に多い（62 件中 25 件）。モデル側の遅れと推定。

### A: 画面とサーバーの間が遅い

- バックエンドが返答を作り終えてから、画面が話し始めるまでに 3〜20 秒（通常は 0.6〜1 秒）。
- この間にあるのは、返答の受信 → 音声合成のリクエスト → 音声（約 120KB）の受信 → デコード → 再生待ち。
- サーバー側の音声合成は 0.5 秒で終わっている。残りは通信か画面の中。
- 同じ面接で、形態素解析の往復も遅い（判定が 1〜4 秒）。全部の通信が遅い面接、という形。
- 面接中は録画（画面と応募者の映像）を 10 秒ごとに送っている（`interview-screen-client.tsx:168,176`）。回線が細いと、この送信と返答の受信が取り合う可能性がある（推定。未確認）。

## 対応案

| 優先 | 対象 | 変更箇所 | 内容 | 見込める効果（2 週の件数） | リスク |
|---|---|---|---|---|---|
| 1 | B | `ilink-frontend: .../v2/stt/interview-screen-client.tsx:84` | 強制開始までの待ち（4.85 秒）を短くする、または待っている間に返答の生成を先に始める（[01-response-prefetch](../01-response-prefetch/README.md) の案と同じ仕組み） | 2 秒縮めると 110 件中 90 件が 10 秒未満になる | 続きを話す前に面接官が話し出す回数が増える。[06-speech-sufficiency-check](../06-speech-sufficiency-check/README.md) と [02-turn-detection](../02-turn-detection/README.md)（話し終わりの判断を並列にする）と一緒に決める |
| 2 | E | `ilink-frontend: .../hooks/use-speech-sufficiency-check.hook.ts:134-137` | 5 秒固定待ちを短くする（または無くす） | 46 件中 44 件が 10 秒未満。A と重なる 31 件にも効く | 長い発話の途中で区切られる回数が増える。② の 1.0 秒待ちと役割が重なるので、合わせて見直す |
| 3 | E・A | 同 `:47-63` | 形態素解析の 8 往復を、1 回の呼び出しにまとめる（文字起こしが変わったときだけ呼ぶ） | 判定の 1〜4 秒が 0.2 秒程度に。通信が遅い面接ほど効く | 小さい。判定の結果は変わらない |
| 4 | C | `ilink-ai-backend: app/services/dialogue_manager.py:886-897`、`response_strategy/main.py:112-123,163` | 次のセクションの最初の質問を固定文にする（設定済みなら LLM を呼ばない経路がある）、または 2 回の呼び出しを 1 回にまとめる | 78 件。B と重なる 93 件も 2〜3 秒縮む | 最初の質問が前の回答を受けた言い回しにならなくなる（固定文の場合） |
| 5 | D | `ilink-ai-backend: app/utils/llm_invoke.py:119-140` | 一定時間（例: 8 秒）返らなければ、同じ入力で 2 本目を並行に出し、先に返ったほうを使う。その後、5 秒で同じモデルに 2 本目を出すと決めた。効果と呼び出しの増加（0.06% → 0.71%。許容する）の見込みは [../07-llm-timeout-retry/README.md](../07-llm-timeout-retry/README.md) が新しい | 62 件。20 秒超の主因にも効く（[04-over-20s](../04-over-20s/research.md)） | LLM の費用が 0.2% ほど増える。8 秒は LLM 呼び出しの 99.8% 点 |
| 6 | A | `ilink-frontend: src/hooks/audio-hooks/use-voice-synthesis.hook.ts`、`src/types/tts-version.ts:45-46` | 音声を分割して流す方式（実装済みの `v2-streaming`）へ切り替える。最初の 1 文だけ届けば話し始められる。課題 1 では同じ方式（手段 E）を対応しない案に入れている（[../01-response-prefetch/roadmap.md](../01-response-prefetch/roadmap.md#対応しない案)）。ここで進めるかは未決 | 153 件のうち、音声の受信で遅れている分（内訳は未計測） | 声が変わる（Azure → Google）。先に下の計測を足して、どの往復が遅いかを確かめる |

## まだ分からないこと・足すべき計測

| 分からないこと | 足す計測 |
|---|---|
| A の遅れが、返答の受信・音声合成の送信・音声の受信・再生待ちのどれか | 定義だけあって使っていないイベントを出す: `vh_api_request` / `vh_api_response` / `vh_tts_start` / `vh_tts_complete`（`ilink-frontend: src/types/vh-dialogue-log.ts:26-29`）。出す場所は `use-get-dialogue-request.hook.ts:147` の前後と `use-voice-synthesis.hook.ts:134` の前後 |
| A が応募者側の回線か、録画の送信との取り合いか | 上のイベントに `navigator.connection` の `rtt` / `downlink` を載せる。録画チャンクの送信時間を記録する |
| C の直列の回数 | バックエンドのログに面接 ID とリクエスト番号を付ける（いまは同じインスタンスの他の面接のログと混ざる） |
| D が特定のプロンプト・入力の長さに偏るか | `[PERFORMANCE] LLM call` の行に入力トークン数とモデル名を載せる（いまは別の行） |
| F（23 件）の中身 | 利用者 ID が操作ログとバックエンドで一致しない面接がある。面接 ID での突き合わせに変える |
| 画面側のリクエスト失敗（`dialogue-request-error`） | BigQuery の表に入っていない（標準エラー側に出ていると推定）。エクスポートの対象を確かめる |

## 使ったクエリ

10 秒超と 20 秒超の調査で共通。BigQuery の使用量は 2 つの調査を合わせて約 34 GB（各クエリの見積もりの上限の合計。1 クエリ最大 3.9 GB）。個人情報の列は取っていない（面接 ID はハッシュの先頭 8 桁）。

実行は `bq --project_id=terras-entry-interview-prod query --use_legacy_sql=false "$(cat 共通.sql 個別.sql)"`。

### 共通（ターンの組み立て。[weekly-latency-report.sh](../../02-measurement/weekly-latency-report.sh) と同じ数え方）

```sql
WITH
  raw_events AS (
    SELECT
      jsonPayload.metadata.session_id AS session_id,
      jsonPayload.metadata.event_type AS event_type,
      SAFE_CAST(jsonPayload.metadata.timestamp AS TIMESTAMP) AS client_at,
      SAFE_CAST(jsonPayload.metadata.interview_elapsed_ms AS FLOAT64) AS elapsed_ms,
      MIN(timestamp) AS received_at
    FROM `terras-entry-interview-prod.terras_entry_interview_action_logs.run_googleapis_com_stdout_*`
    WHERE
      _TABLE_SUFFIX BETWEEN '20261205' AND '20261222'
      AND timestamp >= TIMESTAMP('2026-12-06', 'Asia/Tokyo')
      AND timestamp < TIMESTAMP('2026-12-22', 'Asia/Tokyo')
      AND jsonPayload.type = 'user-action'
      AND jsonPayload.action_type = 'vh-dialogue-event'
      AND jsonPayload.metadata.event_type IN ('user_speech_end', 'vh_speaking_start')
      AND jsonPayload.metadata.session_id IS NOT NULL
      AND NOT REGEXP_CONTAINS(IFNULL(jsonPayload.path, ''), r'/tutorial(/|$)')
    GROUP BY session_id, event_type, client_at, elapsed_ms
  ),
  sequenced_events AS (
    SELECT *,
      IFNULL(COUNTIF(event_type = 'vh_speaking_start') OVER (
          PARTITION BY session_id ORDER BY client_at, IF(event_type = 'vh_speaking_start', 1, 0)
          ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0) AS reply_index
    FROM raw_events WHERE client_at IS NOT NULL
  ),
  events_with_start AS (
    SELECT *, MAX(IF(event_type = 'user_speech_end', client_at, NULL)) OVER (PARTITION BY session_id, reply_index) AS start_at,
      MIN(IF(event_type = 'user_speech_end', client_at, NULL)) OVER (PARTITION BY session_id, reply_index) AS first_start_at,
      COUNTIF(event_type = 'user_speech_end') OVER (PARTITION BY session_id, reply_index) AS speech_end_count
    FROM sequenced_events
  ),
  turns AS (
    SELECT session_id, reply_index,
      ANY_VALUE(start_at) AS start_at,
      ANY_VALUE(first_start_at) AS first_start_at,
      ANY_VALUE(speech_end_count) AS speech_end_count,
      MAX(IF(event_type = 'user_speech_end' AND client_at = start_at, elapsed_ms, NULL)) AS start_elapsed_ms,
      MAX(IF(event_type = 'user_speech_end' AND client_at = start_at, received_at, NULL)) AS start_received_at,
      MAX(IF(event_type = 'vh_speaking_start', client_at, NULL)) AS end_at,
      MAX(IF(event_type = 'vh_speaking_start', elapsed_ms, NULL)) AS end_elapsed_ms,
      MAX(IF(event_type = 'vh_speaking_start', received_at, NULL)) AS end_received_at
    FROM events_with_start GROUP BY session_id, reply_index
  ),
  classified_turns AS (
    SELECT session_id, reply_index, start_at, first_start_at, speech_end_count, end_at, start_elapsed_ms, end_elapsed_ms,
      MAX(reply_index) OVER (PARTITION BY session_id) AS max_reply_index,
      IFNULL(end_received_at, start_received_at) AS received_at,
      DATE(IFNULL(end_received_at, start_received_at), 'Asia/Tokyo') AS jst_date,
      TIMESTAMP_DIFF(end_at, start_at, MILLISECOND) / 1000 AS seconds,
      CASE
        WHEN start_at IS NULL THEN '始点なし'
        WHEN end_at IS NULL THEN '終点なし'
        WHEN end_elapsed_ms < start_elapsed_ms THEN '再読み込みあり'
        WHEN end_at < start_at THEN '負の値'
        WHEN TIMESTAMP_DIFF(end_at, start_at, MILLISECOND) > 120 * 1000 THEN '長すぎる'
        ELSE 'ok'
      END AS status
    FROM turns WHERE start_at IS NOT NULL OR end_at IS NOT NULL
  ),
  ok_turns AS (
    SELECT *, DATE_TRUNC(jst_date, WEEK(MONDAY)) AS week,
      CASE WHEN seconds > 20 THEN 'c_over20' WHEN seconds > 10 THEN 'b_10to20' ELSE 'a_le10' END AS band
    FROM classified_turns
    WHERE status = 'ok' AND jst_date BETWEEN DATE '2026-12-07' AND DATE '2026-12-20'
  )
```

### 帯ごとの件数

```sql
SELECT FORMAT_DATE('%m-%d', week) week, band, COUNT(*) turns, COUNT(DISTINCT session_id) sessions,
 COUNTIF(speech_end_count>1) multi_speech_end
FROM ok_turns GROUP BY 1,2 ORDER BY 1,2
```

### 時間帯別・面接別・位置別・遅いターンの一覧

```sql
-- 時間帯別
SELECT FORMAT_TIMESTAMP('%m-%d %H', start_at, 'Asia/Tokyo') AS jst_hour, COUNT(*) turns, COUNT(DISTINCT session_id) sessions,
 COUNTIF(band='b_10to20') n10, COUNTIF(band='c_over20') n20, ROUND(APPROX_QUANTILES(seconds,100)[OFFSET(50)],2) p50, ROUND(APPROX_QUANTILES(seconds,100)[OFFSET(95)],2) p95
FROM ok_turns GROUP BY 1 ORDER BY 1

-- 面接あたりの回数
SELECT FORMAT_DATE('%m-%d', week) week, n_slow10, n_slow20, COUNT(*) sessions, SUM(turns) turns FROM (
 SELECT week, session_id, COUNT(*) turns, COUNTIF(seconds>10) n_slow10, COUNTIF(seconds>20) n_slow20 FROM ok_turns GROUP BY 1,2)
GROUP BY 1,2,3 ORDER BY 1,2,3

-- 面接の中の位置
SELECT FORMAT_DATE('%m-%d', week) week, CASE WHEN reply_index<=2 THEN '1_first2' WHEN reply_index>=max_reply_index-1 THEN '4_last2' WHEN reply_index <= max_reply_index/2 THEN '2_firsthalf' ELSE '3_secondhalf' END pos,
 COUNT(*) turns, COUNTIF(band='b_10to20') n10, COUNTIF(band='c_over20') n20
FROM ok_turns GROUP BY 1,2 ORDER BY 1,2

-- 遅いターンの一覧
SELECT SUBSTR(TO_HEX(SHA256(session_id)),1,8) sid, FORMAT_DATE('%m-%d', week) week, FORMAT_TIMESTAMP('%m-%d %H:%M:%S', start_at, 'Asia/Tokyo') AS jst_at, band, ROUND(seconds,2) seconds, reply_index, max_reply_index, ROUND(start_elapsed_ms/1000) elapsed_s,
 COUNT(*) OVER (PARTITION BY session_id) AS session_turns_all
FROM (SELECT *, 1 x FROM ok_turns) QUALIFY band != 'a_le10' ORDER BY jst_at
```

### 遅いターンの前後の操作ログ（イベントの並び）

```sql
, slow AS (
  SELECT *, SUBSTR(TO_HEX(SHA256(session_id)),1,8) AS sid FROM ok_turns WHERE seconds > 10
),
ev AS (
  SELECT
    COALESCE(jsonPayload.metadata.session_id, jsonPayload.metadata.sessionid) AS session_id,
    jsonPayload.action_type AS action_type,
    jsonPayload.metadata.event_type AS event_type,
    jsonPayload.metadata.event_subtype AS event_subtype,
    SAFE_CAST(jsonPayload.metadata.timestamp AS TIMESTAMP) AS client_at,
    jsonPayload.metadata.previous_state AS prev_state,
    jsonPayload.metadata.current_state AS cur_state,
    jsonPayload.metadata.metadata.timer_name AS timer_name,
    jsonPayload.metadata.metadata.timer_duration_ms AS timer_ms,
    jsonPayload.metadata.metadata.is_sufficient AS is_sufficient,
    jsonPayload.metadata.metadata.event_trigger AS event_trigger,
    jsonPayload.metadata.metadata.is_brief AS is_brief,
    jsonPayload.metadata.metadata.is_finished AS is_finished,
    jsonPayload.metadata.visibility_state AS visibility_state,
    jsonPayload.metadata.ws_close_code AS ws_close_code,
    jsonPayload.metadata.severity AS sev,
    jsonPayload.metadata.turn_number AS turn_number,
    jsonPayload.metadata.statuscode AS statuscode,
    jsonPayload.metadata.attempt AS attempt,
    jsonPayload.metadata.maxretries AS maxretries,
    REGEXP_EXTRACT(jsonPayload.metadata.url, r'/api/[a-zA-Z_\-/]+') AS api_url,
    jsonPayload.metadata.stt_version AS stt_version,
    jsonPayload.metadata.vtt_mode AS vtt_mode,
    jsonPayload.metadata.phase AS phase,
    jsonPayload.metadata.audio_type AS audio_type,
    jsonPayload.metadata.reason AS reason,
    jsonPayload.metadata.ended_reason AS ended_reason,
    REGEXP_EXTRACT(jsonPayload.path, r'^/(v\d+/[a-z\-]+/[a-z\-]+)') AS path_class,
    MIN(timestamp) AS received_at
  FROM `terras-entry-interview-prod.terras_entry_interview_action_logs.run_googleapis_com_stdout_*`
  WHERE _TABLE_SUFFIX BETWEEN '20261205' AND '20261222'
    AND jsonPayload.type = 'user-action'
    AND IFNULL(jsonPayload.metadata.event_type,'') NOT IN ('mic_level_summary','audio_env_snapshot','audio_sink_apply')
  GROUP BY 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28
)
SELECT s.sid, FORMAT_DATE('%m-%d', s.week) week, s.band, s.reply_index, s.max_reply_index, ROUND(s.seconds,2) seconds, s.speech_end_count,
  FORMAT_TIMESTAMP('%m-%d %H', s.start_at, 'Asia/Tokyo') AS jst_hour, ROUND(s.start_elapsed_ms/1000) AS start_elapsed_s,
  TIMESTAMP_DIFF(e.client_at, s.start_at, MILLISECOND) AS rel_ms,
  TIMESTAMP_DIFF(e.received_at, s.start_at, MILLISECOND) AS recv_rel_ms,
  e.* EXCEPT(session_id, client_at, received_at)
FROM slow s JOIN ev e ON e.session_id = s.session_id
  AND e.client_at BETWEEN TIMESTAMP_SUB(s.start_at, INTERVAL 20 SECOND) AND TIMESTAMP_ADD(s.end_at, INTERVAL 3 SECOND)
ORDER BY s.sid, s.reply_index, rel_ms
```

### バックエンドのログとの突き合わせ・サーバー側の所要時間（1 日ずつ。`__A__` / `__B__` を UTC の日付に置き換える）

共通の CTE の後ろにつなげる。1 日あたり 0.5〜3.9 GB。

```sql
, uid AS (
  SELECT jsonPayload.metadata.session_id AS session_id, ANY_VALUE(COALESCE(jsonPayload.metadata.user_id, jsonPayload.user_id)) AS user_id
  FROM `terras-entry-interview-prod.terras_entry_interview_action_logs.run_googleapis_com_stdout_*`
  WHERE _TABLE_SUFFIX BETWEEN '20261205' AND '20261222' AND jsonPayload.action_type = 'vh-dialogue-event'
    AND jsonPayload.metadata.event_type = 'vh_speaking_start' AND jsonPayload.metadata.session_id IS NOT NULL
  GROUP BY 1
),
slow AS (
  SELECT t.*, u.user_id, SUBSTR(TO_HEX(SHA256(t.session_id)),1,8) AS sid FROM ok_turns t JOIN uid u USING (session_id) WHERE seconds > 10
),
be0 AS (
  SELECT event_timestamp AS ts, severity, JSON_VALUE(json_raw,'$.textPayload') AS tp, SUBSTR(JSON_VALUE(json_raw,'$.labels.instanceid'),1,12) AS inst,
    JSON_VALUE(json_raw,'$.httpRequest.requestUrl') AS url,
    SAFE_CAST(JSON_VALUE(json_raw,'$.httpRequest.latency') AS FLOAT64) AS latency,
    SAFE_CAST(JSON_VALUE(json_raw,'$.httpRequest.status') AS INT64) AS status
  FROM `jsontyper-logging-platform-prod.logging_app.raw_logs`
  WHERE event_timestamp >= '__A__' AND event_timestamp < '__B__'
    AND gcp_pj_id = 'terras-entry-interview-prod' AND service_name = 'api-entry-interview-production'
),
be AS (
  SELECT * FROM be0 WHERE
       tp LIKE 'Response time of interview_response %'
    OR tp LIKE 'Response time of synthesize_speech%'
    OR tp LIKE 'interview_response params response: user_id=%'
    OR tp LIKE 'Duplicate request detected:%'
    OR tp LIKE '[PERFORMANCE] LLM call:%'
    OR tp LIKE '[PERFORMANCE] LLM model init:%'
    OR tp LIKE '[PERFORMANCE] CompetencyManager: invoke=%'
),
http AS (
  SELECT ts, REGEXP_EXTRACT(url, r'/api/((?:v2/)?(?:interview_response|synthesize_speech_stream|synthesize_speech|tokenize_text|interview_acknowledgement))') AS ep, latency, status
  FROM be0 WHERE url IS NOT NULL AND REGEXP_CONTAINS(url, r'interview_response|synthesize_speech|tokenize_text|interview_acknowledgement')
),
other AS (
  SELECT severity, REGEXP_REPLACE(REGEXP_REPLACE(SUBSTR(tp, 1, IF(severity IN ('WARNING','ERROR','CRITICAL'), 70, 30)), r'[0-9a-f]{8}-[0-9a-f-]{20,}', 'UUID'), r'[0-9]+', 'N') AS prefix
  FROM be0 WHERE tp IS NOT NULL AND NOT STARTS_WITH(tp, '[STT-') AND NOT STARTS_WITH(tp, 'interview_response params:') AND NOT STARTS_WITH(tp, 'reset_to_previous_state') AND NOT STARTS_WITH(tp, 'Request: ') AND NOT STARTS_WITH(tp, 'Response: ') AND NOT STARTS_WITH(tp, '[TTS-STREAM]') AND NOT STARTS_WITH(tp, 'Successfully ')
    AND (severity IN ('WARNING','ERROR','CRITICAL') OR REGEXP_CONTAINS(LOWER(SUBSTR(tp,1,200)), r'retry|retries|timeout|timed out|fallback|429|exhausted|deadline|unavailable'))
),
resp AS (
  SELECT ts, inst, REGEXP_EXTRACT(tp, r'user_id=([^,\s]+)') AS user_id, SAFE_CAST(REGEXP_EXTRACT(tp, r'request_index=(\d+)') AS INT64) AS request_index,
    REGEXP_EXTRACT(tp, r'post_sub_status=([^,]+)') AS post_sub_status, REGEXP_EXTRACT(tp, r'is_finished=([^,]+)') AS is_finished,
    tp LIKE 'Duplicate%' AS is_dup
  FROM be WHERE tp LIKE 'interview_response params response%' OR tp LIKE 'Duplicate%'
),
rt AS (
  SELECT ts, inst, SAFE_CAST(REGEXP_EXTRACT(tp, r'interview_response (\d+):') AS INT64) AS request_index, SAFE_CAST(REGEXP_EXTRACT(tp, r': ([0-9.]+) seconds') AS FLOAT64) AS response_time
  FROM be WHERE tp LIKE 'Response time of%'
),
resp_rt0 AS (
  SELECT r.ts, r.inst, r.user_id, r.request_index, r.post_sub_status, r.is_finished, r.is_dup, MAX(rt.response_time) AS response_time
  FROM resp r LEFT JOIN rt ON rt.inst = r.inst AND rt.request_index = r.request_index AND rt.ts BETWEEN TIMESTAMP_SUB(r.ts, INTERVAL 100 MILLISECOND) AND TIMESTAMP_ADD(r.ts, INTERVAL 100 MILLISECOND)
  GROUP BY 1,2,3,4,5,6,7
),
llm AS (
  SELECT ts, inst, SAFE_CAST(REGEXP_EXTRACT(tp, r'invoke=([0-9.]+)') AS FLOAT64) AS invoke_s, SAFE_CAST(REGEXP_EXTRACT(tp, r'init: ([0-9.]+) sec') AS FLOAT64) AS init_s,
    tp LIKE '%CompetencyManager%' AS is_cm
  FROM be WHERE tp LIKE '[PERFORMANCE]%'
)
, link AS (
SELECT s.sid, s.reply_index, s.band, ROUND(s.seconds,2) seconds,
  TIMESTAMP_DIFF(s.received_at, s.end_at, MILLISECOND) AS end_recv_minus_client_ms,
  TIMESTAMP_DIFF(r.ts, s.start_at, MILLISECOND) AS be_done_rel_ms, r.request_index, r.response_time, r.is_dup, r.post_sub_status, r.is_finished, r.inst,
  (SELECT AS STRUCT COUNTIF(invoke_s IS NOT NULL AND NOT is_cm) AS n_llm, ROUND(MAX(IF(NOT is_cm, invoke_s, NULL)),2) AS max_invoke, ROUND(SUM(IF(NOT is_cm, invoke_s, NULL)),2) AS sum_invoke, ROUND(MAX(IF(is_cm, invoke_s, NULL)),2) AS max_cm, ROUND(MAX(init_s),2) AS max_init
     FROM llm WHERE llm.inst = r.inst AND llm.ts BETWEEN TIMESTAMP_SUB(r.ts, INTERVAL CAST(IFNULL(r.response_time,0)*1000 AS INT64) MILLISECOND) AND r.ts).*,
  (SELECT COUNT(*) FROM rt WHERE rt.inst = r.inst AND rt.ts BETWEEN TIMESTAMP_SUB(r.ts, INTERVAL CAST(IFNULL(r.response_time,0)*1000 AS INT64) MILLISECOND) AND r.ts) AS n_resp_same_inst
FROM slow s LEFT JOIN resp_rt0 r ON r.user_id = s.user_id
  AND r.ts BETWEEN TIMESTAMP_SUB(s.start_at, INTERVAL 30 SECOND) AND TIMESTAMP_ADD(s.end_at, INTERVAL 30 SECOND)
WHERE s.start_at >= '__A__' AND s.start_at < '__B__'

)
SELECT 'link' AS kind, TO_JSON_STRING(l) AS payload FROM link l
UNION ALL
SELECT 'http', TO_JSON_STRING(t) FROM (
  SELECT FORMAT_TIMESTAMP('%m-%d', ts, 'Asia/Tokyo') AS d, ep, IF(status BETWEEN 200 AND 299, '2xx', CAST(status AS STRING)) AS status, COUNT(*) n,
    ROUND(APPROX_QUANTILES(latency,1000)[OFFSET(500)],2) p50, ROUND(APPROX_QUANTILES(latency,1000)[OFFSET(950)],2) p95, ROUND(APPROX_QUANTILES(latency,1000)[OFFSET(990)],2) p99, ROUND(MAX(latency),1) mx,
    COUNTIF(latency>1) gt1, COUNTIF(latency>3) gt3, COUNTIF(latency>5) gt5, COUNTIF(latency>8) gt8, COUNTIF(latency>10) gt10, COUNTIF(latency>15) gt15, COUNTIF(latency>20) gt20, COUNTIF(latency>30) gt30, COUNTIF(latency>60) gt60
  FROM http GROUP BY 1,2,3) t
UNION ALL
SELECT 'llm', TO_JSON_STRING(t) FROM (
  SELECT FORMAT_TIMESTAMP('%m-%d %H', ts, 'Asia/Tokyo') AS h, COUNT(*) n, COUNTIF(invoke_s>5) gt5, COUNTIF(invoke_s>8) gt8, COUNTIF(invoke_s>10) gt10, COUNTIF(invoke_s>15) gt15, COUNTIF(invoke_s>19.5) gt19_5, COUNTIF(invoke_s>20) gt20, COUNTIF(invoke_s>25) gt25, COUNTIF(invoke_s>30) gt30, COUNTIF(invoke_s>40) gt40, COUNTIF(invoke_s>60) gt60, ROUND(MAX(invoke_s),1) mx
  FROM llm WHERE invoke_s IS NOT NULL AND NOT is_cm GROUP BY 1) t
UNION ALL
SELECT 'llm_hist', TO_JSON_STRING(t) FROM (
  SELECT CAST(FLOOR(invoke_s*2)/2 AS STRING) AS bin, COUNT(*) n FROM llm WHERE invoke_s >= 8 AND NOT is_cm GROUP BY 1) t
UNION ALL
SELECT 'other', TO_JSON_STRING(t) FROM (SELECT severity, prefix, COUNT(*) n FROM other GROUP BY 1,2 ORDER BY n DESC LIMIT 60) t
```

### 中継サーバー側の所要時間（単独で実行。1 日ずつ）

```sql
WITH req AS (
  SELECT event_timestamp AS ts,
    REGEXP_EXTRACT(JSON_VALUE(json_raw, '$.httpRequest.requestUrl'), r'/api/(ai-backend/api/(?:v2/)?[a-z_]+|action-logs)') AS ep,
    SAFE_CAST(JSON_VALUE(json_raw, '$.httpRequest.latency') AS FLOAT64) AS latency,
    SAFE_CAST(JSON_VALUE(json_raw, '$.httpRequest.status') AS INT64) AS status
  FROM `jsontyper-logging-platform-prod.logging_app.raw_logs`
  WHERE event_timestamp >= '__A__' AND event_timestamp < '__B__'
    AND gcp_pj_id = 'terras-entry-interview-prod' AND service_name = 'web-entry-interview-production'
    AND REGEXP_CONTAINS(JSON_VALUE(json_raw, '$.httpRequest.requestUrl'), r'/api/(ai-backend/api/|action-logs)')
)
SELECT FORMAT_TIMESTAMP('%m-%d', ts, 'Asia/Tokyo') d, ep, IF(status BETWEEN 200 AND 299,'2xx',CAST(status AS STRING)) status, COUNT(*) n,
  ROUND(APPROX_QUANTILES(latency,1000)[OFFSET(500)],3) p50, ROUND(APPROX_QUANTILES(latency,1000)[OFFSET(950)],3) p95, ROUND(APPROX_QUANTILES(latency,1000)[OFFSET(990)],3) p99, ROUND(APPROX_QUANTILES(latency,1000)[OFFSET(999)],3) p999, ROUND(MAX(latency),1) mx,
  COUNTIF(latency>1) gt1, COUNTIF(latency>3) gt3, COUNTIF(latency>5) gt5, COUNTIF(latency>10) gt10, COUNTIF(latency>20) gt20, COUNTIF(latency>30) gt30, COUNTIF(latency>60) gt60
FROM req WHERE ep IS NOT NULL GROUP BY 1,2,3 HAVING n >= 3 ORDER BY 2,1,3
```

### 画面が裏に回っていたか

```sql
, slow AS (SELECT *, SUBSTR(TO_HEX(SHA256(session_id)),1,8) AS sid FROM ok_turns WHERE seconds > 10),
vis AS (
  SELECT jsonPayload.metadata.session_id AS session_id, timestamp AS client_at, jsonPayload.metadata.visibility_state AS st
  FROM `terras-entry-interview-prod.terras_entry_interview_action_logs.run_googleapis_com_stdout_*`
  WHERE _TABLE_SUFFIX BETWEEN '20261205' AND '20261222' AND jsonPayload.action_type='vh-dialogue-event' AND jsonPayload.metadata.event_type='page_visibility_change'
)
SELECT s.sid, s.reply_index, s.band, ROUND(s.seconds,1) seconds, COUNTIF(v.st='hidden' AND v.client_at >= TIMESTAMP_SUB(s.received_at, INTERVAL CAST(s.seconds*1000+3000 AS INT64) MILLISECOND)) AS hidden_in_turn, ARRAY_AGG(STRUCT(v.st, TIMESTAMP_DIFF(s.received_at, v.client_at, MILLISECOND)/1000 AS sec_before_end) ORDER BY v.client_at DESC LIMIT 1)[OFFSET(0)].*
FROM slow s JOIN vis v ON v.session_id = s.session_id AND v.client_at <= TIMESTAMP_ADD(s.received_at, INTERVAL 2 SECOND)
GROUP BY 1,2,3,4
```
