# 録画のアップロードが返答の通信を詰まらせていないかの調査

- 調査日: 2026-12-20。対象: 2026-12-07 の週と 2026-12-14 の週（12/20 途中まで）、v2/stt の画面
- 区間: `user_speech_end` → `vh_speaking_start`（③〜⑥）。週次スクリプトと同じ数え方
- 実装: ilink-frontend origin/main `d9880b0e4`（リリース前の変更は origin/release/20270107）
- 「実測」はログの集計値、「計算」は実装の値からの計算、「推定」はログとコードからの読み取り
- もとの課題: [../03-over-10s/research.md](../03-over-10s/research.md) と [../04-over-20s/research.md](../04-over-20s/research.md) の「画面とサーバーの間が遅い」

## 結論

- **録画の送信が遅れているときに、返答が遅くなっている（実測）。** 録画の送信が 10 秒以上遅れているターンは、半分以上（180 件中 105 件）が返答まで 10 秒を超える。遅れていないターンは 0.7%。
- **録画の送信が原因かどうかは、確かめられていない（推定）。** 「回線が細くなった結果、録画も返答も遅れた」でも同じ数字になる。ただし遅いターンの直前も、録画は 0.5〜0.9 Mbps 相当で届き続けている。回線は切れておらず、録画がその大半を使っている。
- **「いつも並列が多すぎる」わけではない（実測）。** 本番で送っているのは応募者の映像 1 本だけで、10 秒に 1 リクエスト。面接の 96.7% は同時に 1 本まで。
- **並列になるのは、回線が録画の量（0.93 Mbps）を運べなくなったとき。** 並列の本数に上限が無いので、送り終わらないうちに次が始まり、積み上がる。2 本以上が並列になった面接は 3.3%（136 件）、10 本以上は 0.6%（23 件）。
- 10 秒超の 575 件のうち、録画の送信が遅れていたのは 158 件（27%）。20 秒超の 80 件では 42 件（53%）。「画面とサーバーの間が遅い」の件数（190 件）とほぼ同じ大きさで、週ごとの増減も合う。
- 残りの 417 件（73%）は録画の送信が遅れていない。録画とは関係が無い。
- 次のリリースで録画の送信量が 1.33 倍になる変更が入っている（計算）。積み上がる面接が増える方向。

## 実装

### 録画と送信の流れ

| 項目 | いまの値 | 根拠 |
|---|---|---|
| 録るもの | 応募者のカメラの映像 ＋ マイクと面接官の音声（背景ぼかしの処理はコメントアウトされていて、ぼかし前の映像を録る）。画面の録画は本番では止めている | `ilink-frontend: src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx:167-176`、`src/components/contents/interview-screen/hooks/use-screen-recording.hook.ts:19`。2 週間に保存されたチャンク 422,031 本はすべて応募者の映像（実測） |
| 形式とビットレート | WebM（VP8 + Opus）。映像 800 kbps ＋ 音声 128 kbps ＝ 0.93 Mbps に固定 | `src/utils/media-recorder.ts:38-42` |
| チャンクの間隔 | 10 秒。10 秒ごとに録画を止めてすぐ始め直す（1 チャンクが 1 つの独立したファイル） | `src/components/contents/interview-screen/hooks/use-user-video-recording.hook.ts:147-154` |
| チャンクのサイズ | 約 1.16 MB（計算）。実測の中央値 1.17 MB（10% 点 1.11 MB、90% 点 1.20 MB） | サーバーのリクエストログ（12/15、117,127 件） |
| 送り方 | チャンクができるたびに、すぐ `POST /api/upload-video-chunk`（multipart）。1 チャンク 1 リクエスト | `interview-screen-client.tsx:227-233`、`src/components/contents/interview-screen/hooks/use-upload-video-chunk.hook.ts:16-29` |
| 送り先 | 自社の応募者側サーバー（返答系の API と同じホスト）。サーバーが受け切ってからストレージへ書く | `src/app/api/upload-video-chunk/route.ts:56-111` |
| 並列数の上限 | **無い。** 前のチャンクの送信が終わっていなくても、次の送信を始める | `use-upload-video-chunk.hook.ts:7-37`（キューも待ち合わせも無い） |
| タイムアウト | 無い | `src/libs/fetch.ts:106-117` |
| リトライ | 無い。失敗したチャンクは捨てる（コンソールに出すだけ） | `use-upload-video-chunk.hook.ts:34-36` |
| 優先度の指定 | 無い（`priority`・`keepalive` とも未指定） | `src/libs/fetch.ts:106-117` |
| 面接の終了時 | 最後のチャンクの送信開始を 1 秒待ち、送信中のものを最大 3 秒待って、動画の合成を呼ぶ。3 秒で終わらない分は待たない | `src/libs/interview-screen/pending-video-uploads.ts:1-2,15-22`、`src/components/contents/interview-screen/hooks/use-request-feedback-analytics.hook.ts:223` |

- 「溜めて一気に再送する」動きは無い。溜まるのは、送信中のリクエストがブラウザの中に並列で残るため。
- ビットレートの固定は、過去に同じ種類の問題（録画が上りの回線を使い切り、面接官の返答が止まる・動画の末尾が欠ける）が出たときの対応（`media-recorder.ts:29-34`）。量は減らしたが、並列の上限は付いていない。

### 面接中に走るほかの通信

すべて同じホスト（応募者側サーバー）へ向かう。

| 通信 | 向きと量 | 頻度 | 根拠 |
|---|---|---|---|
| 録画のチャンク | 上り 約 1.17 MB | 10 秒に 1 回（面接中ずっと） | 上の表 |
| 音声認識（WebSocket） | 上り。マイクの音声を 100 ミリ秒ごと（128 kbps 指定） | 応募者が話しているあいだ | `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:659,865`、`src/libs/stt-websocket-url.ts:32-38` |
| 言い切り判定（形態素解析） | 上り 約 3 KB・下り 小 | 1 ターンに 1〜8 回 | `src/components/contents/interview-screen/hooks/use-speech-sufficiency-check.hook.ts:20` |
| 返答の生成 | 上り 約 4 KB・下り 小 | 1 ターンに 1 回 | `src/components/features/v2/virtual-human-viewer/hooks/use-get-dialogue-request.hook.ts:147` |
| 音声合成 | 上り 約 3 KB・下り 約 120 KB | 1 ターンに 1 回 | `src/hooks/audio-hooks/use-voice-synthesis.hook.ts:109-119` |
| 操作ログ | 上り 約 3 KB（`sendBeacon`） | 1 面接で数百回 | `src/hooks/use-vh-dialogue-logger.hook.ts:72-84` |

- 上りの量は、録画が 0.93 Mbps、音声認識が最大 0.13 Mbps、ほかは合わせても数 kbps。**上りの 9 割近くが録画**（計算）。
- 画像解析・定期のハートビートは、面接中の画面からは送っていない（音声認識の WebSocket の中の ping だけ）。

### 取り合いが起きる仕組み

```mermaid
sequenceDiagram
    participant R as 録画（10 秒ごと）
    participant B as ブラウザの接続（1 本）
    participant S as 応募者側サーバー
    Note over R,S: 回線の上りが録画の量を運べているとき
    R->>B: チャンク 1（1.17 MB）
    B->>S: 1〜2 秒で送り終わる
    Note over B: 次のチャンクまで接続は空いている
    B->>S: 返答の生成（4 KB）
    S-->>B: 返答
    Note over R,S: 回線の上りが 0.93 Mbps を下回ったとき
    R->>B: チャンク 1
    R->>B: チャンク 2（1 が終わる前に開始）
    R->>B: チャンク 3（1・2 が終わる前に開始）
    Note over B: 送信中が 3 本。上りは録画で埋まり続ける
    B->>S: 返答の生成（録画のデータの後ろに並ぶ）
    S-->>B: 返答・音声（受け取りの確認も上りで待たされる）
    Note over B: 録画は 10 秒ごとに増え続け、送信中の本数に上限が無い
```

- **同じホスト・同じ接続（実測と推定）。** 録画・返答の生成・音声合成・形態素解析・操作ログは、すべて同じホストの `/api/...`。入口のロードバランサーのログでは、このホストへの接続は HTTP/3 か HTTP/2（実測。ログに残るのはエラー応答だけなので、割合は分からない）。どちらも 1 本の接続に全部のリクエストを載せる。
- **HTTP/2・HTTP/3 のとき（推定）。** 同時接続 6 本の制限には当たらない。代わりに、1 本の接続の送信枠と上りの帯域を、送信中の録画（N 本）と返答系のリクエストが分け合う。優先度は同じ（どちらも `fetch` の既定）。返答系の上りは数 KB と小さいが、先に送信バッファへ積まれた録画のデータの後ろに並ぶ。下りの音声（約 120 KB）も、受け取りの確認を上りで返すので、上りが埋まっていると遅れる。
- **HTTP/1.1 に落ちる環境のとき（計算）。** 同じホストへの同時接続は 6 本まで。録画が 6 本以上並列になると、返答系のリクエストは録画が 1 本終わるまで送信を始められない。10 本以上まで積み上がった面接が 2 週で 23 件ある（下の実測）。
- **詰まる条件（計算）。** 上りの回線が 0.93 Mbps（＋音声認識の 0.13 Mbps）を下回ると、10 秒で 1 チャンクを送り切れない。送信中の本数は 10 秒に 1 本のペースで増え、回線が戻るまで減らない。回線が録画の量の半分（約 0.5 Mbps）なら、1 分で 3 本、5 分で 15 本が並列に残る。
- **並列の本数が効く理由（推定）。** 送信中が N 本あるとき、返答系のリクエストが使える取り分は、公平に分けて 1/(N+1)。1 本なら半分、7 本なら 8 分の 1。直列（常に 1 本まで）にすれば、回線が細いときでも半分は残る。

## 実ログの検証

### 使えたログ・使えなかったログ

| ログ | 分かること | 使えたか |
|---|---|---|
| ストレージの監査ログ（チャンクの保存時刻。面接の ID と通し番号つき） | チャンクごとの「サーバーに届いた時刻」。10 秒おきの本来の時刻との差が、送信の遅れになる | 使えた。2 週間で 422,031 本・4,185 面接。操作ログの面接と 4,185 件すべて突き合わせできた |
| 操作ログ | ターンの開始と終了（画面の時計）、操作ログ自体が届くまでの遅れ | 使えた |
| 応募者側サーバーのリクエストログ | チャンクのサイズ、サーバー内の処理時間 | サイズは使えた。**所要時間は使えない**（中央値 0.10 秒・95% 点 0.20 秒・最大 4.2 秒で、回線の速さに関係なく一定。入口で受け切ってから渡されるので、応募者が送るのにかかった時間は入らない）。送信元も入口のアドレスになっていて、面接と結び付けられない |
| 入口のロードバランサーのログ | 応募者から見た所要時間、接続の種類 | エラー応答しか残っていない。接続の種類（HTTP/3・HTTP/2）だけ確認できた |
| 画面側の記録 | 送信の開始・完了・同時に送信中の本数 | 無い（本番ではコンソールの出力が消える） |

### 送信の遅れの出し方

- 面接ごとに、チャンクの通し番号 n と保存時刻 t から `t − 10 秒 × n` を出す。回線が運べていれば一定で、遅れるとその分だけ増える。
- 基準（遅れ 0）は、その面接の中でいちばん早く届いたチャンク。録画の作り直し（機器の切り替え・再読み込み）で基準がずれるので、「それより前の最小」と「それより後の最小」の両方から測り、小さいほうを採った。**遅れは控えめに出る**（面接の最初から最後まで遅い場合は、遅れが見えない）。
- 送信中の本数は直接は分からない。遅れ 10 秒ごとに 1 本増える、として読む（推定）。
- 画面の時計とサーバーの時計の差は、面接ごとに「操作ログがいちばん早く届いたときの差」で合わせた。

### 分かったこと 1: 面接の大半は並列にならない（実測）

| 同時に送信中の本数の最大（面接ごと） | 面接数 | 割合 |
|---|---|---|
| 1 本まで | 3,965 | 96.7% |
| 2〜4 本 | 84 | 2.0% |
| 5〜9 本 | 29 | 0.7% |
| 10 本以上 | 23 | 0.6% |

- 対象はチャンクが 6 本以上ある 4,101 面接。
- チャンク単位では、422,010 本のうち遅れ 10 秒以上は 2,148 本（0.5%）、60 秒以上は 811 本。
- 遅れは面接の一部の時間に出る。遅れのある面接（138 件）でも、遅れ 10 秒以上のチャンクは中央値で 5%。82 件は面接の終わりまでに解消している。

### 分かったこと 2: 遅れているターンほど、返答が遅い（実測）

![録画の送信の遅れ別の、返答まで 10 秒超のターンの割合](assets/lag-and-slow-turns.png)

図の元データは [lag-and-slow-turns.html](assets/lag-and-slow-turns.html)。
図の ① は遅れ 2 秒未満の行、② は遅れ 10 秒以上の 2 行の合計（180 件中 105 件）、③ は遅れ 2 秒以上の 4 行の合計（10 秒超 158 件。10 秒超の全 575 件の 27%）。

| そのターンのときの送信の遅れ | ターン数 | 10 秒超 | 割合 | うち 20 秒超 | 返答までの中央値 | 操作ログが届くまでの遅れ（中央値 / 90% 点） |
|---|---|---|---|---|---|---|
| 2 秒未満 | 61,229 | 417 | 0.7% | 38 | 4.1 秒 | 0.03 秒 / 0.1 秒 |
| 2〜5 秒 | 416 | 22 | 5.3% | 0 | 5.3 秒 | 0.1 秒 / 1.8 秒 |
| 5〜10 秒 | 211 | 31 | 14.7% | 3 | 6.0 秒 | 0.1 秒 / 3.8 秒 |
| 10〜30 秒 | 91 | 43 | 47.3% | 12 | 9.7 秒 | 11 秒 / 305 秒 |
| 30 秒以上 | 89 | 62 | 69.7% | 27 | 14.6 秒 | 108 秒 / 451 秒 |

- 遅れが大きいほど、10 秒超の割合が段階的に上がる。
- 遅れ 10 秒以上のターンでは、3 KB の操作ログが届くのにも 10 秒〜数分かかっている。小さなリクエストまで待たされている。
- **同じ面接の中で比べても同じ。** 遅れのある 138 面接で、遅れ 5 秒以上のターン（303 件）は 43.6% が 10 秒超（中央値 8.8 秒）。同じ面接の遅れ 2 秒未満のターン（1,369 件）は 3.4%（中央値 4.4 秒）。応募者の回線がずっと遅いのではなく、録画の送信が遅れている時間だけ返答が遅い。

### 分かったこと 3: 1 面接の中で、遅れと返答の時間が一緒に動く（実測）

![ある面接の例: 録画の送信の遅れと、返答までの時間](assets/session-example.png)

図の元データは [session-example.html](assets/session-example.html)。

- 録画の送信の遅れが 0 → 69 秒（約 7 本が並列）へ増えるあいだ、返答は 5.8 → 20.8 秒へ延びた。
- 遅れが増えているあいだも、録画は 16 秒に 1 本ほど届き続けている（約 0.6 Mbps）。回線は切れていない。
- 積み残しが無くなったあとは、同じ応募者・同じ回線で 1.5〜2.8 秒。

### 分かったこと 4: 「画面とサーバーの間が遅い」と大きさ・時期が合う（実測）

| | 12/07 の週 10〜20 秒 | 12/07 の週 20 秒超 | 12/14 の週 10〜20 秒 | 12/14 の週 20 秒超 | 合計 |
|---|---|---|---|---|---|
| 「画面とサーバーの間が遅い」に分類された件数（もとの調査） | 24 | 3 | 129 | 34 | 190 |
| 録画の送信が 5 秒以上遅れていた 10 秒超のターン（今回） | 16 | 4 | 78 | 38 | 136 |

- 2 つは別の方法で数えている（もとの調査はバックエンドの所要時間との差、今回は録画の保存時刻）。1 件ずつの突き合わせはしていない。
- 20 秒超では、ほぼ同じ件数。10〜20 秒では、6 割ほどにあたる。
- 録画の送信が 5 秒以上遅れていた 10 秒超の 136 件は 63 面接に集中する（もとの調査では 79 面接）。

### 分かったこと 5: 遅いターンの直前も、録画は届き続けている（実測）

録画の送信が 5 秒以上遅れていた 10 秒超の 136 件について、ターンの終わりまでの 60 秒間に届いたチャンクの数:

| 60 秒間に届いた本数 | 件数 | 録画が使っていた上りの帯域（計算） |
|---|---|---|
| 0 本 | 9 | 0（回線が止まっていた） |
| 1〜2 本 | 15 | 0.2〜0.3 Mbps |
| 3〜4 本 | 28 | 0.5〜0.6 Mbps |
| 5〜6 本 | 63 | 0.8〜0.9 Mbps |
| 7 本以上 | 21 | 1.1 Mbps 以上（積み残しを消化中） |

- 中央値は 0.78 Mbps。遅いターンの大半で、上りの回線は 0.5〜0.9 Mbps 出ていて、それを録画が使っている。
- 返答系の通信は、上り数 KB・下り 120 KB。0.5 Mbps が空いていれば 2〜3 秒で終わる量（計算）。

### 分かったこと 6: 録画の欠落も、遅れのある面接に寄る（実測）

- チャンクの通し番号の抜けは 568 本・59 面接（面接の 1.4%）。
- 送信が 10 秒以上遅れた 138 面接のうち 32 件（23%）に抜けがある。遅れの無い 4,047 面接では 27 件（0.7%）。
- リトライが無いので、送信に失敗したチャンクはそのまま欠ける。

### 仮説に合わない事実・確かめられていないこと

- **10 秒超の 73%（417 件）は、録画の送信が遅れていない。** LLM の遅れや画面の固定の待ちなど、録画と無関係の原因（[../03-over-10s/research.md](../03-over-10s/research.md)）。
- **録画の送信が 5 秒以上遅れていても、65%（391 件中 255 件）は 10 秒以内に返っている。** 遅れがあれば必ず遅くなる、ではない。
- **回線そのものが止まっていた例がある。** 136 件中 9 件は直前 60 秒に 1 本も届いていない。47 件は、直後に複数のチャンクがほぼ同時に届く（止まっていた回線が戻った形）。こうしたターンは、録画を止めても遅い。
- **原因と結果の向きは確かめられていない。** 「回線が細くなる → 録画も返答も遅れる」でも、上の数字は同じになる。録画の送信を止めたら返答が速くなるか、は、いまのログからは分からない。確かめるには、並列数に上限を付けた版と付けない版を比べる必要がある。
- **並列の本数は推定。** 保存時刻の遅れから読んでいて、画面側で数えた値ではない。
- **接続の種類の割合は分からない。** HTTP/1.1 の 6 本制限に当たった面接があるかは、確かめられていない。
- 参考: 入口のログに、録画の 1 リクエストが 1,521 秒かかって 503 になった記録が 1 件ある（HTTP/3）。

## 対応案

対応は次の 3 つ。下の表の 2 つと、動きを見るための計測として、段が変わったときと面接の終了時の集計を操作ログに出す対応。変更箇所・決まり・PR の分け方は [design.md](design.md)。進める順番は、ビットレートを下げる → 操作ログに出す → 1 本ずつ順に送る（[design.md](design.md) では対応 1 → 2 → 3）。ビットレートを下げる対応を先に入れて様子を見てから、1 本ずつ順に送る対応に進む。

| 対応 | 変更箇所 | 効果の見込み | リスク |
|---|---|---|---|
| 積み残しが増えたら、録画のビットレートを下げる | `src/utils/media-recorder.ts`、`use-user-video-recording.hook.ts:147-154`（次のチャンクから作り直す）、新規 `src/libs/interview-screen/recording-bitrate.ts` | 計算。回線が 0.93 Mbps を下回る面接でも、積み残しが増え続けなくなる（映像 300 kbps なら、Base64 化のあとで 0.57 Mbps で足りる） | 録画の画質が落ちる。動画の合成は全部を変換し直すので、ビットレートが途中で変わっても通る（[design.md](design.md)） |
| 録画の送信の優先度を下げ、1 本ずつ順に送る | 新規 `src/libs/interview-screen/video-upload-queue.ts`、`use-upload-video-chunk.hook.ts`、`src/libs/interview-screen/pending-video-uploads.ts` | 推定。録画の送信が 10 秒以上遅れているターン（2 週で 180 件・うち 10 秒超 105 件）で、返答系の取り分が 1/(N+1) から 1/2 以上へ。HTTP/1.1 の環境では接続の枯渇が無くなる（計算）。優先度の指定は Chrome 系・Safari 17.2 以降・Firefox 132 以降で効く（効き方は未計測） | 送信待ちのチャンクを画面のメモリに持つ（1 本 1.16 MB。上限 30 本）。これだけでは積み残しは減らない |

- 次のリリースの変更について: origin/release/20270107 以降、録画のチャンクを Base64 にして JSON で送る変更が入っている（`use-upload-video-chunk.hook.ts`、`src/libs/request-encoding.ts`）。送信量は 1.33 倍（1.16 MB → 約 1.55 MB。0.93 Mbps → 約 1.24 Mbps 相当）になる（計算）。いま 0.93〜1.24 Mbps の回線で足りている面接が、積み上がる側に回る。録画のチャンクも Base64 化のまま送るので、対応 1（ビットレート）の段は 1.33 倍の前提で作る（[design.md](design.md)）。

## 分からないこと・足すべき計測

| 分からないこと | 足す計測 |
|---|---|
| 録画の送信が、返答の遅れの原因か | ビットレートを下げる対応・1 本ずつ順に送る対応それぞれのリリースの前後で、下の KPI と補助の指標を比べる。面接の終了時の集計と、段が変わったときの記録を操作ログに出すので、送り終わっていない本数も見られる（[design.md](design.md) の「対応 2」） |
| 同時に送信中の本数（いまは推定） | 送信の開始時に、その時点の送信中の本数を記録する |
| 返答系のどの往復が待たされているか（返答の生成・音声合成・形態素解析） | 返答系のリクエストの開始・完了を操作ログに出す（[../03-over-10s/research.md](../03-over-10s/research.md) と共通） |
| 応募者の回線の速さ | 上の記録に `navigator.connection` の `rtt` / `downlink` を載せる。録画の送信の所要時間とサイズから、上りの実効速度も出せる |
| 接続の種類（HTTP/1.1 / 2 / 3）の割合 | 画面で `PerformanceResourceTiming.nextHopProtocol` を面接の開始時に 1 回記録する |
| 録画の欠落が、送信の失敗か、終了時の送り残しか | 送信の失敗と、終了時に残っていた本数を記録する |

## KPI

KPI は、返答まで 10 秒超・20 秒超のターンの割合（件数）。対応のリリースの前後で、減るかを見る。

| KPI | いまの値（2 週） | 注意 |
|---|---|---|
| 返答まで 10 秒超のターンの割合（件数） | 575 件（0.93%。計算: 575 / 62,036 ターン） | 73%（417 件）は録画の送信が遅れていないターンで、この対応では動かない |
| 返答まで 20 秒超のターンの割合（件数） | 80 件（0.13%。計算: 80 / 62,036 ターン） | 同上（38 件は録画の送信が遅れていない） |

補助として見る指標（KPI の動きが、録画の対応によるものかを確かめる）:

| 補助の指標 | いまの値（2 週） | 向いている点・注意 |
|---|---|---|
| 10 秒超・20 秒超のうち、録画の送信の遅れを伴う件数 | 10 秒超 158 件（27%）、20 秒超 42 件（53%） | KPI への寄与がそのまま見える。この対応で減らせる上限 |
| 録画の送信が 10 秒以上遅れている（並列になっている）ターンの割合 | 0.29%（62,036 件中 180 件） | いまのログで測れる。ビットレートを下げる対応の効果が直接出る。1 本ずつ順に送る対応では動かない |
| 録画の送信が遅れているターン（5 秒以上）のうち、返答まで 10 秒超の割合 | 34.8%（391 件中 136 件） | いまのログで測れる。1 本ずつ順に送る対応の効果が出る。件数が少なく週でぶれる |
| 録画の欠落がある面接の割合（守る指標） | 1.4%（4,185 面接中 59 件） | 対応で録画が欠けていないかを見る |

## 使ったクエリ

BigQuery の使用量は約 10.4 GB（各クエリの見積もりの上限の合計。試し打ちを含む。1 クエリ最大 3.2 GB）。個人情報の列は取っていない（面接の ID はハッシュの先頭 8 桁。利用者の ID・氏名・発話の本文・企業名は選んでいない）。

実行は `bq --project_id=terras-entry-interview-prod query --use_legacy_sql=false`。結果を面接ごとに並べ、「送信の遅れの出し方」の計算は手元で行った。

### チャンクの保存時刻（ストレージの監査ログ。2 週間で 1.3 GB）

```sql
WITH c AS (
  SELECT timestamp AS ts, protopayload_auditlog.methodName AS m,
    REGEXP_EXTRACT(protopayload_auditlog.resourceName, r'/objects/chunk-movie/(chunk-[a-z]+-movie)/') AS rtype,
    REGEXP_EXTRACT(protopayload_auditlog.resourceName, r'/objects/chunk-movie/chunk-[a-z]+-movie/[^/]+/[^/]+/([^/]+)/chunk-\d+\.webm$') AS sid_raw,
    SAFE_CAST(REGEXP_EXTRACT(protopayload_auditlog.resourceName, r'/chunk-(\d+)\.webm$') AS INT64) AS chunk_no
  FROM `jsontyper-logging-platform-prod.logging_audit.cloudaudit_googleapis_com_data_access`
  WHERE timestamp >= '2026-12-06 15:00:00' AND timestamp < '2026-12-20 15:00:00'
    AND resource.labels.project_id = 'terras-entry-interview-prod' AND resource.type = 'gcs_bucket'
    AND protopayload_auditlog.resourceName LIKE '%/objects/chunk-movie/%'
)
SELECT SUBSTR(TO_HEX(SHA256(sid_raw)),1,8) AS sid, rtype, UNIX_MILLIS(ts) AS saved_ms, chunk_no
FROM c WHERE m = 'storage.objects.create' AND sid_raw IS NOT NULL
```

### 操作ログのイベント（1 週間ずつ。0.3 GB）

```sql
SELECT SUBSTR(TO_HEX(SHA256(jsonPayload.metadata.session_id)),1,8) AS sid, jsonPayload.metadata.event_type AS et,
  UNIX_MILLIS(SAFE_CAST(jsonPayload.metadata.timestamp AS TIMESTAMP)) AS client_ms, UNIX_MILLIS(MIN(timestamp)) AS received_ms,
  ANY_VALUE(SAFE_CAST(jsonPayload.metadata.interview_elapsed_ms AS INT64)) AS elapsed_ms
FROM `terras-entry-interview-prod.terras_entry_interview_action_logs.run_googleapis_com_stdout_*`
WHERE _TABLE_SUFFIX BETWEEN '20261212' AND '20261221'
  AND timestamp >= '2026-12-13 15:00:00' AND timestamp < '2026-12-20 15:00:00'
  AND jsonPayload.type = 'user-action' AND jsonPayload.action_type = 'vh-dialogue-event'
  AND jsonPayload.metadata.session_id IS NOT NULL
  AND NOT REGEXP_CONTAINS(IFNULL(jsonPayload.path, ''), r'/tutorial(/|$)')
GROUP BY 1,2,3
```

- ターンの組み立ては [weekly-latency-report.sh](../../02-measurement/weekly-latency-report.sh) と同じ（`vh_speaking_start` ごとに、直前の最後の `user_speech_end` を始点。再読み込み・120 秒超は除く）。10〜20 秒が 496 件、20 秒超が 80 件で、もとの調査（495 件・80 件）と合う。

### 応募者側サーバーのリクエストログ（1 日。2.2 GB）

```sql
SELECT JSON_VALUE(json_raw,'$.httpRequest.protocol') AS protocol_s,
  SAFE_CAST(JSON_VALUE(json_raw,'$.httpRequest.status') AS INT64) AS status, COUNT(*) AS n,
  APPROX_QUANTILES(SAFE_CAST(JSON_VALUE(json_raw,'$.httpRequest.latency') AS FLOAT64), 20) AS latency_q,
  APPROX_QUANTILES(SAFE_CAST(JSON_VALUE(json_raw,'$.httpRequest.requestSize') AS INT64), 10) AS size_q
FROM `jsontyper-logging-platform-prod.logging_app.raw_logs`
WHERE event_timestamp >= '2026-12-15 00:00:00' AND event_timestamp < '2026-12-16 00:00:00'
  AND gcp_pj_id = 'terras-entry-interview-prod' AND service_name = 'web-entry-interview-production'
  AND JSON_VALUE(json_raw,'$.httpRequest.requestUrl') LIKE '%/api/upload-video-chunk%'
GROUP BY 1,2
```

### 入口のロードバランサーのログ（接続の種類。0.2 GB）

```sql
SELECT REGEXP_EXTRACT(JSON_VALUE(json_raw,'$.httpRequest.requestUrl'), r'https?://[^/]+(/api/[a-z\-]+|/)') AS path,
  JSON_VALUE(json_raw,'$.httpRequest.protocol') AS protocol_s, JSON_VALUE(json_raw,'$.httpRequest.status') AS status, COUNT(*) AS n
FROM `jsontyper-logging-platform-prod.logging_network.raw_logs`
WHERE event_timestamp >= '2026-12-01' AND gcp_pj_id = 'jsontyper-network-platform-prod' AND service_name = 'app.entry-interview.harutaka.jp'
GROUP BY 1,2,3 ORDER BY n DESC
```
