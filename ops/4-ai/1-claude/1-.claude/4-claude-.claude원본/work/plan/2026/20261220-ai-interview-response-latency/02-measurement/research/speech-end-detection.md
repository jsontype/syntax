# 言い終わりの時刻と無音の判定

対象は v2/stt（`ilink-frontend` の `src/components/contents/interview-screen/v2/stt/`）を `stt_ver=v2`（Google STT v2・chirp_3）で使う経路。調査日 2026/12/20、両リポジトリの `origin/main` を読んだ結果。

## 結論

- 発話の終わりは Google STT v2 の音声活動イベント `SPEECH_ACTIVITY_END` で判定している。END を出すまでの無音の長さは公開されておらず、こちらでも指定していない。固定値としては扱えない
- 言い終わりの時刻はどこにも記録されていない。画面が END を受けた時刻も操作ログに出ていない。操作ログの `user_speech_end` は ① と ② が終わったターン確定の時刻
- 語ごとの時刻は chirp_3 のストリーミングでは使えない（公式に非対応）。音声認識の結果から言い終わりの時刻を直接取る手段はない
- 推奨は案 A（画面でマイクの音量から最後に声が出ていた時刻を持ち、操作ログに載せる）。v2/stt では音量をすでに 200ms おきに測っており、変更は 3 ファイルで済む
- 無音の判定を短くする設定 `endpointing_sensitivity` が公開の proto にある。いま使っている SDK（google-cloud-speech 2.33.0）には無い。END の出る早さに効くかは未確認

## 全体の流れ（シーケンス図）

### 通常の流れ

```mermaid
sequenceDiagram
    autonumber
    participant U as 応募者
    participant FE as 画面（v2/stt の hook）
    participant BE as バックエンド（音声認識の WebSocket）
    participant G as Google STT v2（chirp_3）
    participant S as 応募者側サーバー（/api/action-logs）
    participant L as 操作ログ

    Note over FE,BE: 音声認識の WebSocket は画面からバックエンドへ直接つなぐ（応募者側サーバーは中継しない）
    U->>FE: 話し始める
    loop 100ms ごと
        FE->>BE: audio（録音のチャンク）
        BE->>G: PCM に変換して送る
    end
    G-->>BE: SPEECH_ACTIVITY_BEGIN
    Note right of BE: ログ [STT-RECV] と [STT-VAD] event=SPEECH_ACTIVITY_BEGIN offset ts
    BE-->>FE: voice_activity（begin）
    FE->>S: user_speech_start
    S->>L: Cloud Logging へ出力
    G-->>BE: 途中結果（is_final=false）
    Note right of BE: ログ [STT-RECV] end_offset と [STT-RESULT] is_final=False ts
    BE-->>FE: recognition_result（途中結果）
    U->>FE: 言い終わる
    Note over U,FE: ここが KPI の始点（言い終わり）。記録なし
    Note over FE,G: 無音の判定。長さは Google の内部の値で未計測。この間も画面は音声を送り続ける
    G-->>BE: SPEECH_ACTIVITY_END（speech_event_offset 付き）
    Note right of BE: ログ [STT-RECV] と [STT-VAD] event=SPEECH_ACTIVITY_END offset ts
    BE-->>FE: voice_activity（end）。offset は送らない
    Note over FE: 発話終了の検知。コンソールに出すだけで操作ログには出ない<br/>タイマーを張る: VAD_END_CONFIRM_TIMEOUT_MS=2000 と VAD_FINAL_WAIT_LIMIT_MS=10000
    Note over FE,G: ① 確定した文字起こしを待つ
    G-->>BE: 確定結果（is_final=true、result_end_offset 付き）
    Note right of BE: ログ [STT-RECV] end_offset と [STT-RESULT] is_final=True ts
    BE-->>FE: recognition_result（is_final=true）
    Note over FE: ② 話し直しがないか待つ: VAD_FINAL_GRACE_MS=1000
    FE->>S: user_speech_end（ターン確定）
    S->>L: Cloud Logging へ出力
    Note over FE,L: ③ 以降: user_speech_check_start → user_speech_check_complete → vh_processing_start → vh_speaking_start
```

### 分岐（END を受けてからターン確定まで）

```mermaid
sequenceDiagram
    participant FE as 画面（v2/stt の hook）
    participant BE as バックエンド
    participant G as Google STT v2
    participant L as 操作ログ

    BE-->>FE: voice_activity（end）
    Note over FE: 2.0 秒のタイマー（VAD_END_CONFIRM_TIMEOUT_MS）と 10 秒の上限（VAD_FINAL_WAIT_LIMIT_MS）を張る
    alt a. 確定結果が END のあと 2.0 秒以内に届く（通常）
        BE-->>FE: recognition_result（is_final=true）
        Note over FE: タイマーを 1.0 秒（VAD_FINAL_GRACE_MS）に張り直す
        FE->>L: user_speech_end（確定結果の 1.0 秒後）
    else b. 確定結果が END より先に届いていた
        Note over FE: 確定結果の時点では待ちを張らない。END からの 2.0 秒がそのまま満了する
        FE->>L: user_speech_end（END の 2.0 秒後）
    else c. 2.0 秒たっても確定結果が届かない
        Note over FE: ターン確定を見送り、遅れて届く確定結果を待つ
        BE-->>FE: recognition_result（is_final=true、遅れて到着）
        FE->>L: user_speech_end（確定結果の 1.0 秒後）
    else d. END から 10 秒たっても確定結果が届かない
        Note over FE: 待ちを打ち切り、それまでの確定テキストでターン確定。あとから届く結果は捨てる
        FE->>L: user_speech_end（END の 10 秒後）
    end

    opt 待っている間に話し直した（a〜d のどこでも）
        G-->>BE: SPEECH_ACTIVITY_BEGIN
        BE-->>FE: voice_activity（begin）
        Note over FE: タイマーをすべて取り消す。user_speech_end は出さず、次の END からやり直す<br/>user_speech_start も出し直さない
    end

    opt バックエンドが補う場合（synthetic: true）
        G--xBE: ストリームが切れる（張り替えで復旧できるエラー、または致命的なエラー）
        Note right of BE: ログ [STT-SYNTH]
        BE-->>FE: 未確定の途中結果があれば recognition_result（is_final=true, synthetic=true）
        BE-->>FE: BEGIN を受けて END を受けていなければ voice_activity（end, synthetic=true）
        Note over BE: 張り替えのときは、新しいストリームで 3.0 秒 BEGIN が来ない場合だけ END を補う（SYNTHETIC_END_GRACE_SECONDS）
        Note over FE: 画面は synthetic を見ていない。通常の END・確定結果と同じに扱う
    end
```

## 時点と、時刻を持っているもの

| # | 時点 | 起きること | 時刻を持っているもの | 面接 ID が付くか |
|---|---|---|---|---|
| T0 | 発話の開始を検知 | 画面が `voice_activity（begin）` を受け、`user_speech_start` を出す | バックエンドのログ `[STT-VAD]`（ts と offset）、画面の時計（操作ログ） | 操作ログは ○、バックエンドは ×（conn_id だけ） |
| T1 | 言い終わり（KPI の始点） | 最後の声が出る | なし | — |
| T2 | Google が END を出す | `SPEECH_ACTIVITY_END` | Google の offset（`speech_event_offset`。イベントを出した時点の音声の位置） | × |
| T3 | バックエンドが END を受ける | `[STT-VAD]` を出し、画面へ送る | バックエンドのログ（ts と offset） | × |
| T4 | 画面が END を受ける | タイマーを張る | なし（コンソールだけ） | — |
| T5 | バックエンドが確定結果を受ける | `[STT-RECV]` `[STT-RESULT]` を出し、画面へ送る | バックエンドのログ（ts）、Google の offset（`result_end_offset`） | × |
| T6 | 画面が確定結果を受ける | 1.0 秒のタイマーに張り直す | なし（コンソールだけ） | — |
| T7 | ターン確定 | `user_speech_end` | 画面の時計（操作ログの `timestamp`・`interview_elapsed_ms`・`turn_elapsed_ms`） | ○ |
| T8 以降 | ③ 以降 | `user_speech_check_start` など | 画面の時計（操作ログ） | ○ |

区間ごとの測れる・測れない。

| 区間 | 段 | 測れるか | 使うもの |
|---|---|---|---|
| T1 → T3 | 無音の判定 | × | T1 を持つものがない |
| T2 → T3 | END の通知の遅れ | ○（面接 ID なし） | `[STT-VAD]` の offset と ts。中央値 0.36 秒（10% 点 0.30・90% 点 0.51。12/15 9〜21 時の 52,588 回。推定。[../../04-issues-and-kpi-map/02-turn-detection/research.md](../../04-issues-and-kpi-map/02-turn-detection/research.md) の「無音の判定の長さ」） |
| T3 → T5 | ① | ○（面接 ID なし） | `[STT-VAD]` と `[STT-RESULT]` の ts の差 |
| T4 → T7 | ① ＋ ② | × | 画面が T4 を操作ログに出していない |
| T6 → T7 | ② | 固定値 | 1.0 秒（分岐 b は END から 2.0 秒） |
| T7 → | ③ 以降 | ○ | 操作ログ |

## 無音の判定の長さについて分かったこと

| 項目 | 分かったこと | 出典 |
|---|---|---|
| END を出すまでの無音の長さ | 公開されていない。公式の説明は「検知したら実時間で送る」「対応する文字起こしの結果より先に届くことが多い」まで | [Voice activity events and timeouts](https://docs.cloud.google.com/speech-to-text/docs/voice-activity-events) |
| `voice_activity_timeout`（`speech_start_timeout`・`speech_end_timeout`） | ストリームを自動で閉じるまでの時間（500ms 超〜60 秒未満）。END を出す早さの設定ではない。時間は送った音声のバイト数で数える | 同上、[RPC リファレンス](https://docs.cloud.google.com/speech-to-text/docs/reference/rpc/google.cloud.speech.v2) |
| `endpointing_sensitivity` | 公開の proto の `StreamingRecognitionFeatures` にある。STANDARD（既定）・SHORT（1 文程度の短い発話向け）・SUPERSHORT（単語や一言向け）。説明は「結果の遅れを小さくしたい用途向け。品質が下がり、発話が複数に割れることがある」。秒数の記載はない | [cloud_speech.proto](https://github.com/googleapis/googleapis/blob/master/google/cloud/speech/v2/cloud_speech.proto) |
| chirp_3 での `endpointing_sensitivity` | chirp_3 のページの雑音除去の節に「STANDARD か SHORT を使って意図しない文字起こしを減らせる」とある。END のイベントの早さに効くかは書かれていない。RPC リファレンスのページにはこの項目が載っていなかった | [Chirp 3 のページ](https://docs.cloud.google.com/speech-to-text/docs/models/chirp-3) |
| いまの設定 | `interim_results=True` と `enable_voice_activity_events=True` だけ。`voice_activity_timeout` も `endpointing_sensitivity` も指定していない | `ilink-ai-backend: app/services/v2/speech_recognition_streaming.py:371-377` |
| 使っている SDK | google-cloud-speech 2.33.0 に固定（2025/6 公開。PyPI の最新は 2.41.0）。2.33.0 の定義に `endpointing_sensitivity` は無い。入ったのは 2.37.0（[../../04-issues-and-kpi-map/02-turn-detection/design.md](../../04-issues-and-kpi-map/02-turn-detection/design.md)） | `ilink-ai-backend: uv.lock:703-704`、[PyPI](https://pypi.org/project/google-cloud-speech/) |

## 言い終わりの時刻を測る方法の案

| 案 | 変更箇所 | 精度 | 手間 |
|---|---|---|---|
| A. 画面で最後に声が出ていた時刻を持ち、操作ログに載せる | `ilink-frontend` の 3 ファイル。`src/hooks/use-mic-level-meter.hook.ts`（しきい値を超えた最後の時刻を持つ）、v2/stt の hook（END を受けた時刻を持つ）、v2/stt の画面（`user_speech_end` に「言い終わり → END 受信」「END 受信 → ターン確定」のミリ秒を載せる） | 中。いまの計測は 200ms おきなので ±0.2 秒（間隔を縮めれば小さくなる）。しきい値は既存の値がなく、新しく決める必要がある。面接 ID が付き、③ 以降と同じ時計でつながる | 中（画面だけ。リリースが要る） |
| B. バックエンドのログの offset の差で出す | 変更なし。同じ `conn_id` で、END の `offset` から、その発話の確定結果の `end_offset` を引く | 低〜不明。chirp_3 は発話単位の時刻を自動で付けると公式にあるが、その終端が最後の声の位置かは書かれていない。面接 ID が付かない。**実ログで試した結果、差は常にほぼ 0（同じ値が入る）で、無音の長さは出せなかった**（[../../04-issues-and-kpi-map/02-turn-detection/research.md](../../04-issues-and-kpi-map/02-turn-detection/research.md) の「無音の判定の長さ」） | 小（クエリだけ） |
| C. バックエンドで音声そのものから最後の声の位置を出す | `ilink-ai-backend`。Google へ送る PCM の音量から最後の声の位置を持ち、END の `offset` との差をログに出す。面接 ID を付けるには接続開始のメッセージの変更も要る | 中〜高。Google と同じ音声の軸で比べられる。しきい値の問題は A と同じ | 大 |
| （不採用）語ごとの時刻を使う | — | chirp_3 のストリーミングは語ごとの時刻に非対応 | — |
| （不採用）設定値を固定値として扱う | — | 無音の長さは公開も設定もされていない | — |

### 推奨

案 A。理由は次のとおり。

- 語ごとの時刻が使えないと確認できたので、音声認識の結果から直接取る道はなくなった
- v2/stt は応募者のターンの間だけ音量を測る仕組みをすでに持っている。計測の追加ではなく、既存の計測に「最後に声が出ていた時刻」を足す変更で済む
- 同じログに「END 受信 → ターン確定」が載るので、分岐 b（END から 2.0 秒待つ）の頻度も面接単位で分かる

案 B は実ログで試し、差が常にほぼ 0 で使えないと分かった（[../../04-issues-and-kpi-map/02-turn-detection/research.md](../../04-issues-and-kpi-map/02-turn-detection/research.md) の「無音の判定の長さ」）。無音の判定の長さは、案 A のリリース後に初めて測れる。案 A のしきい値は、既存の `mic_level_summary`（応募者のターンごとの音量の最小・平均・最大）の実ログから決める。

## 確認できたこと／確認できなかったこと

### 確認できたこと

| 項目 | 結果 |
|---|---|
| END を出すまでの無音の長さが公開されているか | 公開されていない（公式ドキュメント・proto とも秒数の記載なし） |
| 無音の長さを設定できる項目 | 秒数で指定する項目はない。関係しうるのは `endpointing_sensitivity`（3 段階）だけで、いまの SDK 2.33.0 には無い |
| `result_end_offset` の定義 | 「音声の先頭から、この結果の終端までの時間」 |
| `speech_event_offset` の定義 | 「音声の先頭から、イベントを出した時点までの時間」 |
| chirp_3 のストリーミングで語ごとの時刻が使えるか | 使えない。`Recognize` と `BatchRecognize` だけ対応。発話単位の時刻はストリーミングだけで自動で付く |
| v2/stt の音量の計測 | 応募者のターンの間だけ、200ms おきに 2048 サンプルの RMS を測る。送るのはターン終了時の最小・平均・最大・件数だけ（1 秒未満の区間は送らない） |
| 共有の AudioContext が無い条件 | 画面の読み込み時に AudioContext の生成が例外になった場合だけ。v2/stt を使うページの親レイアウト（`v2/interview`・`v0/interview`）はどちらも共有の AudioContext を用意している |
| しきい値に使える既存の値 | マイクの音量に対するしきい値は無い。発話開始の判定の `volume > 10` は固定のダミー値 50 と比べているだけ |
| バックエンドが END を補う条件 | (1) 張り替えで復旧できるエラー（Aborted・OutOfRange・DeadlineExceeded・InternalServerError・ServiceUnavailable）でストリームが切れ、発話の途中で、張り替え後 3.0 秒 BEGIN が来ない (2) 致命的なエラー（復旧できないエラー、または連続 5 回の失敗）の直前で、発話の途中。どちらも未確定の途中結果があれば先に確定結果として補う。画面は `synthetic` を見ていない |
| 1/7 のリリースで操作ログの送信が止まるか | 止まる変更は見当たらない。`release/20270107` でも v2/stt の画面が出すイベントは同じ 22 か所。変わるのは送信の本文が Base64 になること（サーバーで元に戻す）と、`vtt_mode` が `stt` 固定になること |
| v2/stt を使うページ | `/v2/interview/custom/[company]/[sessionId]`（常に v2/stt）、`/v0/interview/trial/[sessionId]` と `/v0/interview/focused/[type]/[sessionId]`（`stt_ver` があるとき）。スマートフォンとタブレットは `/v2/interview/custom/` と `/v0/interview/trial` から別の画面へ振り分けられる |
| END の通知の遅れの分布 | 中央値 0.36 秒（10% 点 0.30・90% 点 0.51。12/15 9〜21 時の 52,588 回。推定）。[../../04-issues-and-kpi-map/02-turn-detection/research.md](../../04-issues-and-kpi-map/02-turn-detection/research.md) の「無音の判定の長さ」 |
| バックエンドが END を補った頻度 | 37 ターン（0.15%。12/15 9〜21 時）。[../../04-issues-and-kpi-map/02-turn-detection/research.md](../../04-issues-and-kpi-map/02-turn-detection/research.md) の「①・② と分岐」 |
| v2/stt で音声活動イベントが届く条件 | URL に `stt_ver=v2` が付いているとき。付いていないと v2/stt は STT v1 の WebSocket につなぎ、END のイベントは届かない |

### 確認できなかったこと

| 項目 | 理由 |
|---|---|
| END を出すまでの無音の実際の長さ | 未計測。公開されていない。案 B では出せなかった。実測には案 A が要る |
| `endpointing_sensitivity` が chirp_3 の END のイベントの早さに効くか | 公式に記載がない。SDK を上げて試す必要がある |
| `result_end_offset` の終端が最後の声の位置か | 公式の定義はそこまで書いていない |
| 共有の AudioContext が無い端末の割合、`mic_level_summary` の音量の分布 | 未計測 |
| 本番の募集の面接 URL が v2/stt のページで、`stt_ver=v2` が付いているか | URL は募集ごとの設定（DB）で決まり、コードからは分からない。参考資料では、計測した接続はすべて STT v2 だった |
| 参考資料の「操作ログの送信が止まる予定」が何を指していたか | 差分に該当する変更が見当たらない |

## 根拠

`ilink-frontend`（`origin/main`。v2/stt は `src/components/contents/interview-screen/v2/stt/`）

| 内容 | 場所 |
|---|---|
| 定数（2000・1000・10000） | `hooks/use-speech-to-text.hook.ts:21, 23, 27` |
| 10 秒の上限（分岐 d） | `hooks/use-speech-to-text.hook.ts:405-429` |
| ターン確定のタイマー（分岐 b・c） | `hooks/use-speech-to-text.hook.ts:432-461` |
| 確定結果を受けたときの処理（分岐 a） | `hooks/use-speech-to-text.hook.ts:501-547` |
| `voice_activity` の begin・end の処理 | `hooks/use-speech-to-text.hook.ts:615-646` |
| 録音のチャンク（100ms）と送信 | `hooks/use-speech-to-text.hook.ts:659, 894-917` |
| 音量の計測の開始・停止 | `hooks/use-speech-to-text.hook.ts:76, 1019-1021, 1082` |
| `user_speech_start`・`user_speech_end` | `interview-screen-client.tsx:349, 389` |
| ③ 以降のイベント | `interview-screen-client.tsx:471, 477, 521, 529` |
| `sttVersion` の既定値 `v1` | `interview-screen-client.tsx:104` |
| 音量の計測（200ms・RMS・送る内容） | `src/hooks/use-mic-level-meter.hook.ts:23, 25, 72-88, 93-115` |
| 共有の AudioContext | `src/app/providers/audio-context-provider.tsx:66-79`、`src/app/v2/interview/layout.tsx`、`src/app/v0/interview/layout.tsx` |
| 操作ログの時刻と面接 ID | `src/hooks/use-vh-dialogue-logger.hook.ts:62-92, 114-134` |
| WebSocket の接続先 | `src/libs/stt-websocket-url.ts:21-47`、`src/types/stt-version.ts` |
| v2/stt を使うページ | `src/app/v2/interview/custom/[company]/[sessionId]/page.tsx:35`、`src/app/v0/interview/trial/[sessionId]/page.tsx:33`、`src/app/v0/interview/focused/[type]/[sessionId]/page.tsx:33` |
| スマートフォンの振り分け | `src/middleware/mobile-interview-redirect.ts:6-19` |
| 1/7 のリリースとの差分 | `git diff origin/main origin/release/20270107 -- src/components/contents/interview-screen/v2/stt src/hooks/use-vh-dialogue-logger.hook.ts src/hooks/use-action-logger.hook.ts src/app/api/action-logs src/types/vh-dialogue-log.ts` |

`ilink-ai-backend`（`origin/main`）

| 内容 | 場所 |
|---|---|
| Google STT v2 の設定 | `app/services/v2/speech_recognition_streaming.py:344-377` |
| `[STT-RECV]`（end_offset） | `app/services/v2/speech_recognition_streaming.py:406-439` |
| `[STT-VAD]` と画面への `voice_activity` | `app/services/v2/speech_recognition_streaming.py:666-691` |
| `[STT-RESULT]` と画面への `recognition_result` | `app/services/v2/speech_recognition_streaming.py:693-730` |
| 張り替えで復旧できるエラー | `app/services/v2/speech_recognition_streaming.py:441-461` |
| 補う処理（`[STT-SYNTH]`・3.0 秒） | `app/services/v2/speech_recognition_streaming.py:87, 482-544` |
| 補う契機（張り替え・致命的なエラー） | `app/services/v2/speech_recognition_streaming.py:579-633` |
| 接続は `conn_id` だけで面接 ID を受け取らない | `app/api/v2/speech_recognition_streaming.py:89-129` |
| SDK の版 | `uv.lock:703-704` |

公式ドキュメント（2026/12/20 に読んだ）

- [Voice activity events and timeouts](https://docs.cloud.google.com/speech-to-text/docs/voice-activity-events)
- [Chirp 3 のページ](https://docs.cloud.google.com/speech-to-text/docs/models/chirp-3)
- [RPC リファレンス google.cloud.speech.v2](https://docs.cloud.google.com/speech-to-text/docs/reference/rpc/google.cloud.speech.v2)
- [cloud_speech.proto（googleapis）](https://github.com/googleapis/googleapis/blob/master/google/cloud/speech/v2/cloud_speech.proto)
- [google-cloud-speech（PyPI）](https://pypi.org/project/google-cloud-speech/)
