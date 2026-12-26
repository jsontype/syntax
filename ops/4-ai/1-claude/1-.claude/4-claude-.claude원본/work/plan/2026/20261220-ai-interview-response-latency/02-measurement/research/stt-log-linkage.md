# ① 音声認識のログと面接の紐付け

対象は v2/stt（PC 用の画面 `interview-screen/v2/stt` と、バックエンドの STT v2 の WebSocket）。v1・vad・mobile・ap は対象外。

調査日 2026-12-20。実装は `origin/main`（ilink-ai-backend `4e017c97a`、ilink-frontend `d9880b0e4`）と ilink-frontend `origin/release/20270107`（`ffaba13d8`）で確認。この調査では実際のログは見ていない。その後の実ログでの集計は [../../04-issues-and-kpi-map/02-turn-detection/research.md](../../04-issues-and-kpi-map/02-turn-detection/research.md)。

## 結論

**いまは紐付けられない。** ① を出しているバックエンドのログ行が持つ識別子は `conn_id` だけで、画面と操作ログが持つ `session_id` とは、どの時点でも同じ場所に並ばない。

- `conn_id` はバックエンドが WebSocket 接続ごとに振る 8 桁。画面には返していない
- `session_id` は画面と操作ログにあるが、音声認識の WebSocket には送っていない
- 共通するのは時刻だけ。時刻の突き合わせは理屈の上では可能だが、確実なキーにならない（後述）

足すものは 2 通り。案 A は `start` に `session_id` を載せてバックエンドが `conn_id` と並べて出す。案 B は画面が受けた時刻の差を操作ログに載せる。ターンの種類・モデル・プロンプトの版で分けるのが目的なら案 B が集計しやすい。

## 全体の流れ（シーケンス図）

1 ターン分。番号 (1)〜(8) は下の表と対応する。

```mermaid
sequenceDiagram
    autonumber
    participant FE as 画面（v2/stt の hook）
    participant NX as 応募者側サーバー（/api/action-logs）
    participant BE as バックエンド（音声認識の WebSocket）
    participant GG as Google STT
    participant BL as バックエンドのログ（Cloud Logging）
    participant OL as 操作ログ（BigQuery）

    Note over FE: 持っている識別子 session_id / user_id / request_id
    FE->>BE: WebSocket 接続（/v2/ws/speech_recognition/stream クエリなし）
    Note over BE: conn_id を振る（8 桁）画面には返さない
    FE->>NX: vtt_ws_open（session_id / user_id / stt_version）
    NX->>OL: 行を出力（受信時刻を付ける）
    FE->>BE: start（language_code / sample_rate のみ）
    BE->>BL: [STT-DEBUG] conn_id Client format
    BE->>GG: 認識ストリームを開く（chirp_3）
    BE-->>FE: status Recognition started

    loop 応募者が話している間（100ms ごと）
        FE->>BE: audio
        BE->>GG: 音声
        GG-->>BE: 途中結果
        BE->>BL: [STT-RECV] / [STT-RESULT] is_final=False（conn_id）
        BE-->>FE: recognition_result（途中）
    end

    GG-->>BE: SPEECH_ACTIVITY_END
    BE->>BL: [STT-VAD] conn_id event=SPEECH_ACTIVITY_END ts
    BE-->>FE: voice_activity（終了の通知）
    Note over GG,BL: ① はこの 2 行の ts の差
    GG-->>BE: 確定結果
    BE->>BL: [STT-RESULT] conn_id is_final=True ts
    BE-->>FE: recognition_result（確定）
    Note over BE,BL: ここまでの行にあるのは conn_id だけ<br/>session_id は無い

    Note over FE: ② 固定の 1.0 秒を待つ
    FE->>NX: user_speech_end（session_id / request_id）
    NX->>OL: 行を出力
    FE->>NX: user_speech_check_start / complete → vh_processing_start → vh_speaking_start
    NX->>OL: 行を出力
    Note over FE,OL: ここからの行にあるのは session_id だけ<br/>conn_id は無い
    FE->>BE: stop（接続は切らない）
```

接続の張り方。

- **1 面接 1 接続が基本。** 録音の準備ができた時点で 1 回つなぎ、面接中はつないだままにする。ターンごとに送るのは `start` と `stop` だけ
- バックエンドは `start` のたびに Google への認識ストリームを作り直す。`conn_id` は変わらない
- **張り直す条件**: pong が 3 回続けて返らない／バックエンドから fatal のエラーを受けた／接続が 10 秒たっても確立しない／正常終了（1000）以外で切れた（1 秒後に再接続）／ターン開始時に接続が開いていない。張り直すと `conn_id` が新しくなるので、1 面接に `conn_id` が複数付くことがある
- 音声認識の WebSocket は応募者側サーバー（Next.js）を通らない。外部の LB がパスでバックエンドへ振り分ける。応募者側サーバーを通るのは操作ログだけ

## ログ・イベントと識別子（表）

| # | ログ・イベント | 出す場所 | 持っている識別子 | 時刻の出どころ | ① の計測に使うか |
|---|---|---|---|---|---|
| (1) | `vtt_ws_open` | 画面 → 操作ログ | `session_id`・`user_id`・`stt_version` | 応募者側サーバーの受信時刻のみ（画面の時刻は入らない） | 使わない |
| (2) | `[STT-DEBUG] conn_id=… Client format`（`start` のたび） | バックエンド | `conn_id` | バックエンドの時計 | 使わない |
| (3) | `[STT-RECV]`（Google の応答 1 件ごと） | バックエンド | `conn_id` | バックエンドの時計（`ts`） | 使わない |
| (4) | `[STT-VAD] … event=SPEECH_ACTIVITY_END` | バックエンド | `conn_id` | バックエンドの時計（`ts`） | **使う（始点）** |
| (5) | `[STT-RESULT] … is_final=True` | バックエンド | `conn_id` | バックエンドの時計（`ts`） | **使う（終点）** |
| (6) | `user_speech_end` | 画面 → 操作ログ | `session_id`・`user_id`・`company_code`・`job_code`・`request_id` | 画面の時計（`timestamp`・経過ミリ秒）＋応募者側サーバーの受信時刻 | 使わない（② のあとに出る） |
| (7) | `user_speech_check_start` / `complete`、`vh_processing_start`、`vh_speaking_start` | 画面 → 操作ログ | (6) と同じ | (6) と同じ | 使わない（③・④〜⑥ 用） |
| (8) | `vtt_ws_close`、`WebSocket disconnected: conn_id=…` | 画面 → 操作ログ／バックエンド | 前者は `session_id`、後者は `conn_id` | それぞれの側の時計 | 使わない |

- (2)〜(5) と `[STT-PING]`・`[STT-AUDIO]`・`[STT-SYNTH]` を含め、音声認識のログ行はすべて `conn_id` だけを持つ
- `v2 streaming start: … prompt_version=…` の行には `conn_id` も無い。v2/stt の画面は `start` に `prompt_version` を載せていないので、値は常に `None`
- (4)(5) の書式は STT v2 を使うすべての画面で同じ。バックエンドのログだけでは v2/stt の画面の分に絞れない

## 面接と結び付ける方法（案 A・案 B。図のどこに何を足すか）

### 案 A: `start` に `session_id` を載せ、バックエンドが `conn_id` と並べて出す

図の `start` と、その直後のログ行に足す。

```mermaid
sequenceDiagram
    participant FE as 画面（v2/stt の hook）
    participant BE as バックエンド（音声認識の WebSocket）
    participant BL as バックエンドのログ（Cloud Logging）
    FE->>BE: start（language_code / sample_rate ＋ session_id ＋ request_id）
    BE->>BL: [STT-DEBUG] conn_id Client format ＋ session_id ＋ request_id
    Note over BL: conn_id と session_id が同じ行に並ぶ<br/>(4)(5) はこの行に conn_id で結合する
```

| リポジトリ | 変更箇所 | 内容 |
|---|---|---|
| ilink-frontend | v2/stt の hook の `start` メッセージ 2 か所（接続直後・ターン開始時） | `session_id` を足す（hook は `sessionId` を受け取り済み）。ターンまで分けるなら `request_id` も |
| ilink-ai-backend | `StreamingStartRequest` | `session_id`・`request_id` を任意の項目で足す |
| ilink-ai-backend | `start` 受信時のログ行 | `conn_id` と同じ行に出す |

- 任意の項目にすれば、バックエンドを先に出しても配信済みの画面は壊れない
- `request_id` を載せない場合、ターンは「同じ `conn_id` の中で、`start` の行から次の `start` の行まで」で区切り、面接の中の順番で操作ログと合わせることになる
- 集計はバックエンドのログと操作ログの結合が要る

### 案 B: 画面が受けた時刻の差を `user_speech_end` の metadata に載せる

図の「終了の通知」と「確定結果」を画面が受けた時刻を覚えておき、`user_speech_end` に足す。

```mermaid
sequenceDiagram
    participant BE as バックエンド（音声認識の WebSocket）
    participant FE as 画面（v2/stt の hook）
    participant OL as 操作ログ（BigQuery）
    BE-->>FE: voice_activity（終了の通知）
    Note over FE: 受信時刻を覚える
    BE-->>FE: recognition_result（確定）
    Note over FE: 受信時刻を覚える
    FE->>OL: user_speech_end ＋ 2 つの受信時刻の差（ミリ秒）
    Note over OL: session_id / request_id と ① が同じ行に並ぶ
```

| リポジトリ | 変更箇所 | 内容 |
|---|---|---|
| ilink-frontend | v2/stt の hook（`voice_activity` と確定結果の受信） | 受信時刻を保持し、発話終了のコールバックで差を渡す |
| ilink-frontend | v2/stt の画面（`user_speech_end` の送信） | metadata に差を載せる |

- バックエンドの変更もログの結合も要らない。③・④〜⑥ と同じ操作ログにそろう
- 値は画面に届いた時刻の差。バックエンドの値に、届くまでの通信の揺れが乗る
- 決めておくこと: 確定結果が終了の通知より先に届いたターン（差が負になる）、確定結果が届かず 10 秒で打ち切ったターン、バックエンドが補った通知（`synthetic: true`）の扱い

### 2 案の比較

| | 案 A | 案 B |
|---|---|---|
| 変更するリポジトリ | 2 つ | 1 つ |
| ① の値 | バックエンドで測った値（参考資料の 0.84 秒と同じ測り方） | 画面に届いた時刻の差 |
| 面接・ターンとの対応 | ログの結合で取る | 同じ行にある |
| 過去の値との連続性 | ある | 測り方が変わる |

前回からの変化: 2 案の中身は変わらない。操作ログが v2/stt では 1/7 のリリース後も続くことをコードで確かめたので、案 B の前提が 1 つ固まった。trace での結合が使えないことも確かめたので、足さずに済ませる道は時刻の突き合わせだけになった。

## ④⑤ のログについて（付記）

| 段 | 所要時間のログ | 面接 ID |
|---|---|---|
| ④ 返答テキストの生成（リクエスト全体） | `Response time of interview_response %d: %.2f seconds` | 無い（`requestIndex` だけ）。リクエストは `sessionId`・`userId`・`turn`・`promptVersion` を持つので、この行に足すだけで済む |
| ④ のうち LLM の呼び出し | `[PERFORMANCE] LLM call: chain=… sec, invoke=… sec, prompt_key=…` | 無い。面接もモデルも出ていない。同じ呼び出しの前後に `[PERFORMANCE] LLM input`・`LLM response` の行がある |
| ⑤ 音声合成 | `Response time of synthesize_speech: %.2f seconds`（v2 は `synthesize_speech(v2)`） | 無い。リクエスト自体が `speakMessage`・`speechOptions`・`promptVersion` しか持たないので、画面から `sessionId` を送る変更も要る |

## 確認できたこと／確認できなかったこと

### 確認できた（コードで）

| 項目 | 結果 |
|---|---|
| アプリのログ行に trace が付くか | **付かない。** 本番のロガーは `StructuredLogHandler`（google-cloud-logging 3.12.1）。このハンドラーが trace を入れるのは Flask・Django のリクエストか、OpenTelemetry の span が動いているときだけで、FastAPI のリクエストや WebSocket からは取らない。アプリ側にも trace のヘッダーを読む処理は無い。trace で WebSocket のリクエストログと結ぶことはできない（結べてもリクエストログに面接の ID は無い） |
| ④ の LLM の呼び出し時間のログ行 | `response_runtime.py` の `[PERFORMANCE] LLM call`。面接 ID は無い |
| 接続は 1 面接に何本か | 基本 1 本。ターンごとに `start` / `stop`。張り直しの条件は上のとおり |
| 音声認識の WebSocket に中継があるか | 応募者側サーバーは通らない（LB の振り分けだけ） |
| 1/7 のリリースで操作ログが止まるか | **v2/stt では止まらない。** `origin/main` と `origin/release/20270107` の差は、送信の本文を Base64 で包む変更（サーバーで元に戻してから出力）と、VAD 用の画面・イベントの削除だけ。v2/stt が送るイベントと、出力される行の形は変わらない |
| 時刻の突き合わせに使える値 | 下の表 |

時刻の突き合わせに使える値（どちらの側にも識別子の対応は無く、時刻だけで合わせる）。

| 合わせる単位 | バックエンドのログ | 操作ログ | ずれの要因 |
|---|---|---|---|
| 接続の開始 | その `conn_id` の最初の `Client format` の行 | `vtt_ws_open`（受信時刻のみ） | 操作ログの送信と到着の遅れ |
| ターンの開始 | 2 回目以降の `Client format` の行 | `vtt_start`（面接官の発話終了時） | 画面の時計のずれ、`start` の送信までの差 |
| ターンの終わり | `is_final=True` の行 | `user_speech_end` | 確定結果が終了の通知のあとなら ＋1.0 秒、先に届いていたら終了の通知から ＋2.0 秒。通信の遅れ |
| 接続の終了 | `WebSocket disconnected` の行 | `vtt_ws_close` | 画面を閉じたときは操作ログが出ないことがある |

同時刻にいくつあり得るかの考え方（推定。参考資料の 12/15 11〜13 時の数字から）。

- 発話終了の検知は 2 時間で 38,480 回、1 秒あたり約 5 回。1 つの時刻（前後 1 秒）だけでは候補が 10 件前後残る
- 1 接続のターンの時刻の並び（10〜20 点）がすべて同じずれで合う相手を探せば、候補は絞れる見込み。ただし画面の時計のずれが接続ごとに違うので、ずれを接続ごとに推定する処理が要る
- 張り直しで 1 面接が複数の `conn_id` に分かれる分と、操作ログが欠けた分は合わせにくい

### 確認できなかった

| 項目 | 理由 |
|---|---|
| 実際のログで trace が空であること | 未計測（行の書式と、面接 ID が無く `conn_id` で数えることは、その後の集計で確かめた。[../../04-issues-and-kpi-map/02-turn-detection/research.md](../../04-issues-and-kpi-map/02-turn-detection/research.md)） |
| 時刻の突き合わせで実際に何割が一意に決まるか | 未計測 |
| 1 面接あたりの `conn_id` の本数の実績（張り直しの頻度） | 未計測 |
| 本番で動いているリビジョンが `origin/main` と同じか | 実ログか、デプロイの記録が要る |
| 参考資料の「操作ログは 1/7 のリリース向けの変更で送信が止まる予定」が何を指していたか | v2/stt では止まらないことは確かめた。元の記述の対象（VAD 用の画面の削除を指した可能性）は、出どころを読めていない |

## 根拠

ilink-ai-backend（`origin/main` `4e017c97a`）

- `conn_id` を振る: `app/api/v2/speech_recognition_streaming.py:95`
- `start` で受け取る項目: `app/api/v2/speech_recognition_streaming.py:25-41`
- `start` 受信時のログ行と認識の作り直し: `app/api/v2/speech_recognition_streaming.py:118-138`、`app/services/transcription_session.py:50-70`
- `stop`・切断時のログ行: `app/api/v2/speech_recognition_streaming.py:194-204`・`214-222`
- `[STT-RECV]`: `app/services/v2/speech_recognition_streaming.py:430-439`
- `[STT-VAD]` と `voice_activity` の送信: `app/services/v2/speech_recognition_streaming.py:666-691`
- `[STT-RESULT]` と `recognition_result` の送信: `app/services/v2/speech_recognition_streaming.py:693-731`
- `prompt_version` の行（`conn_id` なし）: `app/services/v2/speech_recognition_streaming.py:163-167`
- 補った通知（`synthetic`）: `app/services/v2/speech_recognition_streaming.py:502-537`
- ロガー（`StructuredLogHandler`）: `app/core/logger/logger.py:22-39`、版は `pyproject.toml:31`
- HTTP のミドルウェア（trace を読まない）: `app/main.py:182-207`
- trace の取り方（ライブラリ）: `google/cloud/logging_v2/handlers/_helpers.py` の `get_request_data`（3.12.1。インストール済みのパッケージで確認）
- ④ の所要時間: `app/api/v1/interview_response.py:124-131`・`239-256`、リクエストの項目は同 `25-78`
- ④ の LLM の呼び出し時間: `app/services/virtual_human_service/response_strategy/runtime/response_runtime.py:254-272`・`291-299`
- ⑤ の所要時間: `app/api/v1/synthesize_speech.py:19-28`・`63-66`、`app/api/v2/synthesize_speech.py:25-34`・`70-73`

ilink-frontend（`origin/main` `d9880b0e4`）。hook は `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts`、画面は `src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx`

- 接続先（クエリなし・LB の振り分け）: `src/libs/stt-websocket-url.ts:21-47`、`src/types/stt-version.ts:27-28`
- 最初の接続: hook `944-946`
- `vtt_ws_open` と `start`: hook `338-394`
- ターン開始時の `start`: hook `1051-1070`
- `stop`（接続は維持）: hook `1127-1133`
- 張り直し: hook `322-335`（10 秒）、`363-382`（pong）、`681-692`（fatal）、`785-799`（切断後）、`1023-1049`（ターン開始時）
- 終了の通知と確定結果の受信、1.0 秒・2.0 秒・10 秒の待ち: hook `20-27`・`405-461`・`501-547`・`639-645`
- `user_speech_end` ほかの送信: 画面 `154-160`・`389`・`471-477`・`521-529`・`557`
- 操作ログの行の形: `src/hooks/use-vh-dialogue-logger.hook.ts:62-134`、`src/types/vh-dialogue-log.ts:202-231`
- `vtt_ws_open` / `vtt_ws_close` の中身: `src/hooks/use-stt-action-logger.hook.ts:86-114`、`src/hooks/use-action-logger.hook.ts:36-60`
- 応募者側サーバーでの出力: `src/app/api/action-logs/route.ts:172-202`
- ⑤ のリクエスト: `src/hooks/audio-hooks/use-voice-synthesis.hook.ts:91-117`

ilink-frontend（`origin/main` と `origin/release/20270107` `ffaba13d8` の差）

- 本文を Base64 で包む: `src/hooks/use-vh-dialogue-logger.hook.ts`・`src/hooks/use-action-logger.hook.ts`（`encodeJsonBody`）、`src/app/api/action-logs/route.ts`（`readJsonBody`）、`src/libs/request-encoding.ts`・`request-encoding.server.ts`（新規）
- v2/stt の画面と hook の差は引数の型と `vttMode` の固定だけ。イベントの送信箇所に差は無い
- `src/types/vh-dialogue-log.ts` から消えるのは `vad_lifecycle` と VAD 用の値だけ

数字の出どころ: [../../references/20261217-response-wait-breakdown.html](../../references/20261217-response-wait-breakdown.html)
