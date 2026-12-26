# 途中の文字起こし（途中結果）は、返答を先に作るのに使えるか

- 調査日: 2026-12-21。
- 実測は本番ログ（BigQuery）の読み取りだけ。対象は 2026-12-15 9〜21 時（JST）の、本番の音声認識 v2 の全接続。
- 実装は両リポの `origin/release/20270107`（ilink-ai-backend `a9c3bc717`、ilink-frontend `af8bc7323`）を読んだ。実装・設定の変更と、API への試験はしていない。
- 「実測」「計算」「第三者の報告」「推測」を分けて書いている。
- 用語: 途中結果＝`is_final: false` の認識結果、確定＝`is_final: true` の認識結果、END＝発話終了の検知（`SPEECH_ACTIVITY_END`）。
- 案の番号は [roadmap.md](roadmap.md)（案 3 ＝ 途中の文字起こしで作り、使い回す ＝ 手段 B・C・D。対応しない案）。

## 結論

- 途中結果は**約 5.2 秒おき**にしか届かない（実測。中央値 5.21 秒）。確定の 38.2% は、途中結果が 1 回も届かないまま確定している。
- 最後の途中結果が確定と同じ文字数だったのは、**確定の 4.8%**（ターンの最後の区切りだけなら **2.5%**）。文字数が同じでも文が同じとは限らないので、これは「途中結果で作った返答をそのまま採用できる割合」の**上限**。
- 約 5.2 秒おきは、こちらの実装のせいではない。音声認識のモデル（Google Speech-to-Text v2 の chirp_3）の作りとみている（第三者の実測 2 件と当社の実測が一致。Google の公式文書に「5 秒ごと」の記述は無い）。
- chirp_3 のまま、設定で途中結果を細かくする方法は見つからなかった。
- **いまのモデルのままでは、途中の文字起こしで作る案（案 3）は効果が出ない。** 進めるには、途中結果を細かく返す音声認識（別のモデルを並行で流す・モデルを切り替える・別サービス）が前提になる。
- この結果を受け、音声認識のモデルは現時点では変えず、途中の文字起こしで作る案は対応しない案に移した（[roadmap.md](roadmap.md#対応しない案)）。
- 音声認識のモデルかサービスを見直すときは、まず日本語の音声で、モデルごとの途中結果の間隔と、chirp_3 の確定との一致を手元で測る（[手元で確かめる手順](#手元で確かめる手順未実行)）。

## 実測: 途中結果と確定の関係

### 数え方

- ログ: バックエンドの `[STT-RESULT]`（認識結果 1 件ごと。文字数・確定かどうか・安定度・時刻）と `[STT-VAD]`（BEGIN・END）。文そのものは取り出していない（比べたのは文字数）。
- 件数: 接続 2,375、ターン 25,358、確定 59,432、途中結果 107,176、END 54,613。
- 区切り: 同じ接続で、直前の確定（またはターンの開始）の次から、その確定まで。1 区切りに確定は 1 件。
- 文字数が 0 の結果は除いた。
- 比較は文字数での代用。「文字数が同じ」は「一言一句同じ」の上限になる。

### 前提として分かったこと

- 1 つの応答に入る結果は、全件 1 件。
- 安定度（`stability`）は、途中結果・確定とも全件 0.0。chirp_3 は安定度を返していない（公式リファレンスでは、0.0 は「設定されなかった」ことを示す値）。画面の「安定度 0.8 以上」の分岐は、v2 では通らない。
- END のあと確定までに届いた途中結果は 0 件。END の時点で持っている途中結果が、その区切りの最後の途中結果になる。

### 途中結果の届き方

| | 10% 点 | 25% 点 | 中央値 | 75% 点 | 90% 点 | 件数 |
|---|---|---|---|---|---|---|
| 途中結果の間隔（同じ区切りの中） | 4.62 秒 | 5.10 | 5.21 | 5.31 | 5.51 | 70,431 |
| 最後の途中結果 → 確定 | — | 2.31 秒 | 3.71 | 5.17 | 6.13 | 36,711 |
| END → 確定（END があった区切り） | — | — | 0.83 秒 | — | — | 54,539 |

- 1 区切りあたりの途中結果の回数は、中央値 2 回・90% 点 6 回（1 回以上あった区切り）。
- 途中結果が 0 回の区切りは 22,721 件（確定の 38.2%）。

```mermaid
sequenceDiagram
    participant U as 応募者
    participant G as 音声認識（chirp_3）
    participant FE as 画面

    U->>G: 話す（音声は 100ms ごとに届く）
    G-->>FE: 途中結果（約 5.2 秒おき）
    G-->>FE: 途中結果
    Note over U: 話し終わる
    Note over G,FE: 最後の途中結果から確定まで 中央値 3.7 秒。この間、途中結果は届かない
    G-->>FE: END
    G-->>FE: 確定（END の 中央値 0.83 秒後。最後の途中結果より 中央値 17 字長い）
```

### 最後の途中結果と確定の文字数

割合の分母は、途中結果が 1 回以上あった区切り（36,711 件）。

| 確定の文字数 | 確定の件数 | 途中結果 0 回 | 分母 | 同じ | 確定が 1〜5 字長い | 6〜10 字長い | 11 字以上長い | 確定が短い |
|---|---|---|---|---|---|---|---|---|
| 〜20 字 | 15,972 | 15,321（95.9%） | 651 | 63.6% | 22.0% | 8.4% | 1.5% | 4.5% |
| 21〜50 字 | 14,411 | 5,672（39.4%） | 8,739 | 14.6% | 16.3% | 22.3% | 45.6% | 1.2% |
| 51〜100 字 | 14,843 | 1,266（8.5%） | 13,577 | 3.5% | 8.8% | 14.3% | 72.6% | 0.8% |
| 101 字〜 | 14,206 | 462（3.3%） | 13,744 | 5.0% | 2.8% | 7.3% | 84.4% | 0.3% |
| 全体 | 59,432 | 22,721（38.2%） | 36,711 | 7.8% | 8.6% | 13.5% | 69.3% | 0.8% |

- 確定の全件を分母にすると、文字数が同じなのは 2,861 件 ＝ **4.8%**。
- 確定 − 最後の途中結果の文字数は、中央値 17 字（25% 点 8・75% 点 28・90% 点 43）。1 字差は 1.2%、2 字差は 1.4%。
- 文字数が同じだった 2,861 件で、同じになってから確定までは 25% 点 0.89 秒・中央値 1.16・75% 点 2.38・90% 点 5.26。
- 欠けが 10 字以下（同じ ＋ 1〜5 字 ＋ 6〜10 字）は、途中結果があった区切りの約 30%、確定の全件に対して約 18%（計算）。「差が小さければ使い回す」（手段 D）で拾える範囲の上限の目安。

### ターンの最後の区切りと、それ以外

返答を作るのに効くのは、ターンの最後の区切り（その確定のあとに話し終わりが決まる）。

| | 確定の件数 | 途中結果 0 回 | 文字数が同じ | 同じになってから確定まで |
|---|---|---|---|---|
| ターンの最後の区切り | 21,958 | 9,992（45.5%） | 545（**2.5%**） | 中央値 0.91 秒・90% 点 1.24 |
| それ以外の区切り | 37,474 | 12,729（34.0%） | 2,316（6.2%） | — |

### END の時点

| | 件数 |
|---|---|
| 確定の前に END があった区切り | 54,539 |
| うち、END より前に途中結果があった | 36,711 |
| うち、END の時点の途中結果が確定と同じ文字数 | 2,861（5.2%） |
| END のあと確定までに届いた途中結果 | 0 |

### 読み取り

- 「END の時点の途中結果で先に送り、確定と同じなら採用する」（案 3 の流れ）は、当たる上限が確定の 4.8%、ターンの最後の区切りでは 2.5%。残りは捨てて作り直すので、費用だけ増える。
- 短い発話（〜20 字）は、95.9% が途中結果なしで確定する。長い発話は、最後の途中結果のあとに話した分（中央値 3.7 秒ぶん）が確定で足される。どちらも、途中結果が約 5 秒おきにしか届かないことから起きている。
- 途中結果を細かい単位で使う（手段 C）も、約 5 秒おきでは「細かい単位」にならない。

### 言えないこと

- 一言一句の一致、句読点を除いた一致、言い切りの形で終わっている回数（文がログに無い）。
- 12/15 の 1 日だけ。PC とスマートフォンは分けていない。

## 約 5.2 秒おきの原因

### こちらの実装が原因ではない

| 見たところ | 結果 | 場所（`origin/release/20270107`） |
|---|---|---|
| 画面が音声を送る間隔 | 100ms ごと（`MediaRecorder.start(100)`） | `ilink-frontend: src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:659`（`v2/ap` の `:650`、`v2/mobile-ap` の `:665` も同じ） |
| サーバーでの変換（ffmpeg） | 溜めない設定（`-fflags +nobuffer`・`-flush_packets 1`）。16kHz・100ms 単位で読み出す | `ilink-ai-backend: app/services/audio_transcoder.py:26,117,129,362` |
| Google への送信 | 100ms の音声を 1 つずつ、そのまま送る。まとめ送り・間引きは無い | `ilink-ai-backend: app/services/v2/speech_recognition_streaming.py:340-404` |
| Google からの受信 | 応答を 1 件ずつ、そのまま画面へ送る。途中結果を捨てる・間引く処理は無い | `同 :657-731` |
| ストリームの張り直し | エラーのときと、Google 側が閉じたときだけ。周期的な張り直しは無い | `同 :562-650` |
| 5 秒前後の定数 | ログの集計間隔（5.0 秒）、ffmpeg の後始末の上限（5.0 秒）、画面の「音声が止まった」の検知（5,000ms）。どれも途中結果の経路には無い | `同 :71`、`audio_transcoder.py:42`、`ilink-frontend: .../v2/stt/hooks/use-speech-to-text.hook.ts:42` |

- 音声認識の設定: モデル `chirp_3`、`ja-JP`、`interim_results=True`、`enable_voice_activity_events=True`、LINEAR16・16kHz・モノラル、内蔵のノイズ除去あり、`profanity_filter=True`、リージョンは `us`。`voice_activity_timeout` と `endpointing_sensitivity` は指定していない（`ilink-ai-backend: app/services/v2/speech_recognition_streaming.py:344-377`、`app/core/settings.py:99-105`）。
- ライブラリ: google-cloud-speech は 2.33.0 固定（`ilink-ai-backend: pyproject.toml:32`）。最新は 2.41.0。2.33.0 より後で増えたストリーミングの設定は `endpointing_sensitivity`（2.37.0）だけ。

### モデルの作りとみている根拠

- **第三者の報告 1**（VS Code 拡張 Voice Scribe の変更履歴）: chirp_3 は「更新の間隔 5,000ms・最初の文字まで約 5.6 秒」、モデルを `long` に替えると「更新の間隔 60ms・最初の文字まで約 0.85 秒」。「Chirp 系は、音声 約 5 秒ごとに 1 回しかストリーミングの結果を出さない」と書いている。リージョンは `eu`、言語は英語とチェコ語で、当社（`us`・日本語）と条件が違っても同じ周期。
- **第三者の報告 2**（LiveLingo のベンチマーク。2026-12-11 の再計測）: 遅延の中央値は chirp_3 が 4.6 秒、chirp_2 が 4.5 秒。
- **当社の実測**: 間隔がほぼ一定（10% 点 4.62 〜 90% 点 5.51 秒）、1 つの応答に結果は 1 件、END のあとに途中結果は届かない。
- **公式文書**: chirp_3 はストリーミングに対応（「ストリーミング・リアルタイムの音声向け」）とあるだけで、途中結果の頻度・遅延の記述は無い。公式のサンプルは `interim_results=False`。安定度は「0.0 は設定されなかったことを示す値」。
- Google が「Chirp 系は約 5 秒ごと」と書いた文書は見つかっていない（[確かめられなかったこと・気付いたこと](#確かめられなかったこと気付いたこと)）。

## 途中結果を細かく届かせる選択肢

| 案 | 途中結果の頻度の見込み | 変更量 | リスク・精度 | 費用 |
|---|---|---|---|---|
| A. chirp_3 のまま設定で変える | **変わらない見込み。** 頻度を変える設定は無い | — | `endpointing_sensitivity` は END のあとの確定を早める設定で、途中結果の頻度には効かない（google-cloud-speech 2.37.0 以上が必要） | 0 |
| B. 途中結果だけ別のモデル（`long`）を並行で流す | 約 60ms おき（第三者の報告。英語）。**日本語は未確認** | 中。同じ音声を 2 本目のストリームへ流し、途中結果だけ使う | 確定（chirp_3）と別のモデルなので、一言一句は一致しない。採用の判定を「完全一致」から変える必要がある。張り直し・失敗時の扱いが 2 本ぶんになる | 音声認識が約 2 倍（標準モデルの定価は 1 分 $0.016。chirp_3 の単価は未確認） |
| C. モデルを `long` に切り替える | B と同じ | 小。モデル名と、ノイズ除去の扱い | 精度が落ちるおそれ（上の拡張の変更履歴は、英語以外は chirp_3 のほうが明らかに正確と書いている）。内蔵のノイズ除去と END の出方が変わる。音声認識 v1 は `latest_long` だったので、近いモデルへ戻る形になる | 同じ程度（未確認） |
| C'. chirp_2 に切り替える | **改善しない見込み**（第三者の報告で 4.5 秒） | — | 日本語は `asia-southeast1` だけ | — |
| D. 別のサービスにする | [../../03-competitor-research/research.md](../../03-competitor-research/research.md) の範囲では、日本語で最初の途中結果まで MAI-Transcribe-2-Streaming 約 0.42 秒・ElevenLabs Scribe v2 Realtime 約 1.64 秒（他社の検証記事）。Deepgram Flux は日本語対応・話し終わりの検出 約 260ms | 大。音声認識の層の差し替え、END の検出、契約と個人情報の扱い | 面接の日本語音声での精度は未確認 | 未確認 |
| E. 途中結果に頼らない | — | — | END の時点で末尾だけ別に認識する形は、別のモデル・別の呼び出しになり、B と同じ不一致が残る。案としては出さない | — |

- **決めたこと**: 音声認識のモデルは現時点では変えない。下は、見直すときの進め方。
- 見直すときは、先に手元の計測で、(1) 日本語の `long` が数百 ms おきに途中結果を返すか、(2) `long` の途中結果・確定が chirp_3 の確定とどれだけ一致するか、を確かめる。細かく返るなら B、精度も許容できるなら C が候補になる。A と C' は見込みが無いので外す。
- B は、一致が低ければ採用できる割合が増えない。計測の前に実装へ進まない。
- 日本語（ja-JP）が使えるモデルとリージョン（公式の対応言語の表）: `us` と `eu` に chirp_3・long・short・telephony・telephony_short、`global` に long・short・telephony・telephony_short、`asia-southeast1` に chirp・chirp_2。

## 手元で確かめる手順（未実行）

開発環境の WebSocket はモデルが chirp_3 に固定されていて比べられないので、Google の API を直接呼ぶ小さなスクリプトで測る。

1. 公開の日本語音声（Common Voice の日本語、JSUT など）を 30〜60 秒ぶんつなぎ、16kHz・16bit・モノラルの PCM にする。
2. google-cloud-speech（v2）の `StreamingRecognize` を開く。設定は本番と同じにする（`interim_results=True`、`enable_voice_activity_events=True`、LINEAR16・16kHz）。
3. PCM を 100ms（3,200 バイト）ずつ、100ms 間隔で、実際の速さどおりに送る。
4. 応答ごとに、受け取った時刻・確定かどうか・文字数・安定度・`result_end_offset`・イベントの種類を記録する。
5. 同じ音声で、条件を替えて繰り返す。
   - chirp_3（`us`）。本番と同じ設定。
   - chirp_3（`us`）。ノイズ除去と adaptation を外す、送る単位を 20ms にする（設定のせいでないことの確認）。
   - `long`（`us`）、`short`（`us`）。
   - chirp_2（`asia-southeast1`）。
6. 比べる値: 途中結果の間隔の中央値、最初の途中結果までの時間、END から確定までの時間、`long` の最後の途中結果・確定と chirp_3 の確定の一致（文そのものを比べる。公開の音声なので文を扱える）。

- 権限: 開発用のプロジェクトで、Speech-to-Text の認識の権限（`roles/speech.client` 相当）と、手元の認証（ADC）。`us`・`asia-southeast1` を使うので、組織ポリシー（`gcp.resourceLocations`）の許可が要る。
- 費用の目安: 定価で 1 分 $0.016。1 分の音声を 10〜20 回で $0.2〜0.3 ほど。

## 出典

公式（Google）:

- Chirp 3 のモデルのページ（ストリーミング対応、`endpointing_sensitivity`、ノイズ除去、リージョン）: <https://docs.cloud.google.com/speech-to-text/docs/models/chirp-3>
- Chirp 2 のモデルのページ: <https://docs.cloud.google.com/speech-to-text/docs/models/chirp-2>
- v2 の RPC リファレンス（`interim_results`、`voice_activity_timeout`、安定度の 0.0 の意味）: <https://docs.cloud.google.com/speech-to-text/docs/reference/rpc/google.cloud.speech.v2>
- ストリーミング認識: <https://docs.cloud.google.com/speech-to-text/docs/streaming-recognize>
- 対応言語の表: <https://docs.cloud.google.com/speech-to-text/docs/speech-to-text-supported-languages>
- モデルの一覧: <https://docs.cloud.google.com/speech-to-text/docs/transcription-model>
- リリースノート: <https://docs.cloud.google.com/speech-to-text/docs/release-notes>
- 価格: <https://cloud.google.com/speech-to-text/pricing>
- Agent Assist での Chirp 3 の使い方（100ms の単位で、実際の速さで送る）: <https://docs.cloud.google.com/agent-assist/docs/transcription-with-chirp3>
- google-cloud-speech の変更履歴: <https://github.com/googleapis/google-cloud-python/blob/main/packages/google-cloud-speech/CHANGELOG.md>

第三者:

- Voice Scribe（VS Code 拡張）の変更履歴（chirp_3 は 5,000ms おき、`long` は 60ms おき）: <https://open-vsx.org/api/1vecera/voice-scribe/0.6.1/file/changelog.md>
- LiveLingo のベンチマーク（chirp_3 4.6 秒・chirp_2 4.5 秒）: <https://www.livelingo.io/research/benchmark-2026>
- LiveKit の issue 4804（chirp_3 は短い発話で約 2.4 秒。`voice_activity_timeout` はストリームを閉じる設定で、区切りの検出ではないという指摘）: <https://github.com/livekit/agents/issues/4804>

## 確かめられなかったこと・気付いたこと

- 「Chirp 系は約 5 秒ごとに結果を出す」という Google の公式の記述。検索結果の抜粋に、初代 Chirp の古いページの「ほかのモデルよりずっと大きな塊で音声を処理するので、真のリアルタイムの用途には向かないことがある」という文が出たが、その URL はいまは Chirp 3 のページに変わっていて、本文では確かめられなかった。
- chirp_3 が安定度を返さないと明記した公式文書（実測では全件 0.0）。
- 日本語の `long`・`short`（v2）の、途中結果の間隔、安定度が返るか、認識の精度、BEGIN・END の出方、内蔵のノイズ除去が使えるか。
- chirp_3 の v2 の単価（価格のページの標準モデルの欄にあるのは `chirp` だけ）。
- `asia-northeast1` で日本語が使えるモデル（対応言語の表に行が見当たらなかった）。
- 別のサービス（D）の、面接の日本語音声での精度と費用。
- 一言一句の一致（上の「言えないこと」）。
- 手元で確かめる手順は実行していない。
- 別件: 音声認識 v1 の経路のログに、発話の文を出す書式の行が残っている可能性がある（中身は読んでいない。v1 は削除の予定）。

## 使ったクエリ

BigQuery の読み取りだけ。スキャン量は各 約 2.48 GB。文は SELECT していない（文字数・確定かどうか・時刻・イベントの種類だけ）。

書式の確認（結果の種類ごとの件数、1 応答あたりの結果の数、安定度の値）:

```sql
WITH raw AS (
  SELECT JSON_VALUE(json_raw,'$.textPayload') tp
  FROM `jsontyper-logging-platform-prod.logging_app.raw_logs`
  WHERE event_timestamp >= '2026-12-15 00:00:00+00' AND event_timestamp < '2026-12-15 12:00:00+00'
    AND gcp_pj_id = 'terras-entry-interview-prod' AND service_name = 'api-entry-interview-production'
)
SELECT REGEXP_EXTRACT(tp, r'^\[STT-[A-Z]+\]') tag,
  REGEXP_EXTRACT(tp, r'is_final=(\w+)') f,
  REGEXP_EXTRACT(tp, r'results=(\d+)') results,
  REGEXP_EXTRACT(tp, r'event=(\w+)') ev,
  CASE WHEN REGEXP_CONTAINS(tp, r'stability=None') THEN 'None' WHEN REGEXP_CONTAINS(tp, r'stability=0\.0 ') THEN '0.0' WHEN REGEXP_CONTAINS(tp, r'stability=[\d.]+') THEN 'value' ELSE '-' END stab,
  COUNT(*) n, COUNTIF(REGEXP_CONTAINS(tp, r'transcript_len=0 ')) len0,
  COUNTIF(SAFE_CAST(REGEXP_EXTRACT(tp, r' ts=(\S+)') AS TIMESTAMP) IS NULL) ts_null
FROM raw WHERE STARTS_WITH(tp, '[STT-') AND NOT STARTS_WITH(tp,'[STT-AUDIO]') AND NOT STARTS_WITH(tp,'[STT-PING]')
GROUP BY 1,2,3,4,5 ORDER BY n DESC LIMIT 60
```

文字数の区分ごとの集計（途中結果の間隔、最後の途中結果と確定の文字数、END との関係）:

```sql
WITH raw AS (
  SELECT event_timestamp et, JSON_VALUE(json_raw,'$.textPayload') tp
  FROM `jsontyper-logging-platform-prod.logging_app.raw_logs`
  WHERE event_timestamp >= '2026-12-15 00:00:00+00' AND event_timestamp < '2026-12-15 12:00:00+00'
    AND gcp_pj_id = 'terras-entry-interview-prod' AND service_name = 'api-entry-interview-production'
),
ev AS (
  SELECT REGEXP_EXTRACT(tp, r'conn_id=(\w+)') conn,
    COALESCE(SAFE_CAST(REGEXP_EXTRACT(tp, r' ts=(\S+)') AS TIMESTAMP), et) ts,
    CASE WHEN STARTS_WITH(tp,'[STT-RESULT]') AND REGEXP_CONTAINS(tp, r'is_final=True') THEN 'final'
         WHEN STARTS_WITH(tp,'[STT-RESULT]') THEN 'interim'
         WHEN STARTS_WITH(tp,'[STT-VAD]') AND REGEXP_CONTAINS(tp, r'event=SPEECH_ACTIVITY_END') THEN 'end'
         WHEN STARTS_WITH(tp,'[STT-VAD]') AND REGEXP_CONTAINS(tp, r'event=SPEECH_ACTIVITY_BEGIN') THEN 'begin'
         WHEN STARTS_WITH(tp,'[STT-DEBUG]') AND REGEXP_CONTAINS(tp, r'Client format') THEN 'start' END kind,
    SAFE_CAST(REGEXP_EXTRACT(tp, r'transcript_len=(\d+)') AS INT64) len
  FROM raw WHERE STARTS_WITH(tp,'[STT-RESULT]') OR STARTS_WITH(tp,'[STT-VAD]') OR (STARTS_WITH(tp,'[STT-DEBUG]') AND REGEXP_CONTAINS(tp, r'Client format'))
),
ev2 AS (SELECT * FROM ev WHERE conn IS NOT NULL AND kind IS NOT NULL AND NOT (kind IN ('final','interim') AND IFNULL(len,0) = 0)),
seg AS (
  SELECT *, IFNULL(COUNTIF(kind IN ('final','start')) OVER (PARTITION BY conn ORDER BY ts, IF(kind='final',0,1)
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),0) seg_id
  FROM ev2
),
segi AS (
  SELECT *, TIMESTAMP_DIFF(ts, LAG(ts) OVER (PARTITION BY conn, seg_id ORDER BY ts), MILLISECOND) gap_all
  FROM seg WHERE kind='interim'
),
per AS (
  SELECT conn, seg_id,
    MAX(IF(kind='final', len, NULL)) final_len,
    MAX(IF(kind='final', ts, NULL)) final_ts,
    COUNTIF(kind='interim') interim_count,
    MAX(IF(kind='end', ts, NULL)) end_ts,
    MIN(IF(kind='interim', ts, NULL)) first_interim_ts,
    ARRAY_AGG(IF(kind='interim', STRUCT(ts, len), NULL) IGNORE NULLS ORDER BY ts) interims
  FROM seg GROUP BY 1,2
),
m AS (
  SELECT *,
    CASE WHEN final_len <= 20 THEN '1:-20' WHEN final_len <= 50 THEN '2:21-50' WHEN final_len <= 100 THEN '3:51-100' ELSE '4:101-' END bucket,
    interims[SAFE_OFFSET(ARRAY_LENGTH(interims)-1)].len last_len,
    interims[SAFE_OFFSET(ARRAY_LENGTH(interims)-1)].ts last_ts,
    (SELECT MIN(i.ts) FROM UNNEST(interims) i WHERE i.ts > IFNULL((SELECT MAX(j.ts) FROM UNNEST(interims) j WHERE j.len != final_len), TIMESTAMP '1970-01-01')) same_since,
    (SELECT AS STRUCT i.len, i.ts FROM UNNEST(interims) i WHERE i.ts <= end_ts ORDER BY i.ts DESC LIMIT 1) at_end
  FROM per WHERE final_len IS NOT NULL
),
q AS (SELECT [25,50,75,90] p),
a AS (
  SELECT IFNULL(bucket,'all') bucket, COUNT(*) n_final,
    COUNTIF(interim_count=0) no_interim,
    COUNTIF(interim_count>0) n,
    ROUND(SAFE_DIVIDE(COUNTIF(last_len = final_len), COUNTIF(interim_count>0)),3) same_len,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len-last_len BETWEEN 1 AND 5), COUNTIF(interim_count>0)),3) longer_1_5,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len-last_len BETWEEN 6 AND 10), COUNTIF(interim_count>0)),3) longer_6_10,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len-last_len > 10), COUNTIF(interim_count>0)),3) longer_11,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len < last_len), COUNTIF(interim_count>0)),3) shorter,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len-last_len = 1), COUNTIF(interim_count>0)),3) longer_1,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len-last_len = 2), COUNTIF(interim_count>0)),3) longer_2,
    APPROX_QUANTILES(IF(last_len=final_len, TIMESTAMP_DIFF(final_ts, same_since, MILLISECOND), NULL),100 IGNORE NULLS) lead_ms_p25_50_75_90,
    APPROX_QUANTILES(IF(interim_count>0, interim_count, NULL),100 IGNORE NULLS) interim_count_p50_90,
    APPROX_QUANTILES(TIMESTAMP_DIFF(final_ts, last_ts, MILLISECOND),100 IGNORE NULLS) last_to_final_ms_p25_50_75_90,
    APPROX_QUANTILES(TIMESTAMP_DIFF(final_ts, first_interim_ts, MILLISECOND),100 IGNORE NULLS) first_interim_to_final_ms_p50_90,
    -- END
    COUNTIF(end_ts IS NOT NULL AND end_ts <= final_ts) has_end,
    COUNTIF(end_ts <= final_ts AND at_end.len IS NOT NULL) has_end_and_interim_before,
    COUNTIF(end_ts <= final_ts AND at_end.len = final_len) same_at_end,
    COUNTIF(end_ts <= final_ts AND at_end.len = final_len AND last_len = final_len) same_at_end_and_last,
    COUNTIF(end_ts <= final_ts AND last_ts > end_ts) interim_after_end,
    APPROX_QUANTILES(IF(end_ts <= final_ts, TIMESTAMP_DIFF(final_ts, end_ts, MILLISECOND), NULL),100 IGNORE NULLS) end_to_final_ms,
    APPROX_QUANTILES(IF(end_ts <= final_ts AND at_end.len = final_len AND last_len = final_len, TIMESTAMP_DIFF(final_ts, end_ts, MILLISECOND), NULL),100 IGNORE NULLS) end_to_final_ms_when_same
  FROM m GROUP BY ROLLUP(bucket)
),
g AS (
  SELECT APPROX_QUANTILES(gap_all,100 IGNORE NULLS) gap_ms_p25_50_75_90, COUNT(gap_all) n_gap
  FROM segi WHERE kind='interim'
),
c AS (SELECT COUNT(DISTINCT conn) conns, COUNTIF(kind='start') starts, COUNTIF(kind='final') finals, COUNTIF(kind='interim') interims, COUNTIF(kind='end') ends FROM ev2)
SELECT 'a' k, TO_JSON_STRING(a) j FROM a
UNION ALL SELECT 'g', TO_JSON_STRING(g) FROM g
UNION ALL SELECT 'c', TO_JSON_STRING(c) FROM c
ORDER BY 1,2
```

ターンの最後の区切りかどうかでの集計:

```sql
WITH raw AS (
  SELECT event_timestamp et, JSON_VALUE(json_raw,'$.textPayload') tp
  FROM `jsontyper-logging-platform-prod.logging_app.raw_logs`
  WHERE event_timestamp >= '2026-12-15 00:00:00+00' AND event_timestamp < '2026-12-15 12:00:00+00'
    AND gcp_pj_id = 'terras-entry-interview-prod' AND service_name = 'api-entry-interview-production'
),
ev AS (
  SELECT REGEXP_EXTRACT(tp, r'conn_id=(\w+)') conn,
    COALESCE(SAFE_CAST(REGEXP_EXTRACT(tp, r' ts=(\S+)') AS TIMESTAMP), et) ts,
    CASE WHEN STARTS_WITH(tp,'[STT-RESULT]') AND REGEXP_CONTAINS(tp, r'is_final=True') THEN 'final'
         WHEN STARTS_WITH(tp,'[STT-RESULT]') THEN 'interim'
         WHEN STARTS_WITH(tp,'[STT-VAD]') AND REGEXP_CONTAINS(tp, r'event=SPEECH_ACTIVITY_END') THEN 'end'
         WHEN STARTS_WITH(tp,'[STT-VAD]') AND REGEXP_CONTAINS(tp, r'event=SPEECH_ACTIVITY_BEGIN') THEN 'begin'
         WHEN STARTS_WITH(tp,'[STT-DEBUG]') AND REGEXP_CONTAINS(tp, r'Client format') THEN 'start' END kind,
    SAFE_CAST(REGEXP_EXTRACT(tp, r'transcript_len=(\d+)') AS INT64) len
  FROM raw WHERE STARTS_WITH(tp,'[STT-RESULT]') OR STARTS_WITH(tp,'[STT-VAD]') OR (STARTS_WITH(tp,'[STT-DEBUG]') AND REGEXP_CONTAINS(tp, r'Client format'))
),
ev2 AS (SELECT * FROM ev WHERE conn IS NOT NULL AND kind IS NOT NULL AND NOT (kind IN ('final','interim') AND IFNULL(len,0) = 0)),
seg AS (
  SELECT *, IFNULL(COUNTIF(kind IN ('final','start')) OVER (PARTITION BY conn ORDER BY ts, IF(kind='final',0,1)
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),0) seg_id,
    COUNTIF(kind='start') OVER (PARTITION BY conn ORDER BY ts, IF(kind='final',0,1) ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) turn_id
  FROM ev2
),
segi AS (
  SELECT *, TIMESTAMP_DIFF(ts, LAG(ts) OVER (PARTITION BY conn, seg_id ORDER BY ts), MILLISECOND) gap_all
  FROM seg WHERE kind='interim'
),
per AS (
  SELECT conn, seg_id, MAX(IF(kind='final', turn_id, NULL)) turn_id,
    MAX(IF(kind='final', len, NULL)) final_len,
    MAX(IF(kind='final', ts, NULL)) final_ts,
    COUNTIF(kind='interim') interim_count,
    MAX(IF(kind='end', ts, NULL)) end_ts,
    MIN(IF(kind='interim', ts, NULL)) first_interim_ts,
    ARRAY_AGG(IF(kind='interim', STRUCT(ts, len), NULL) IGNORE NULLS ORDER BY ts) interims
  FROM seg GROUP BY 1,2
),
m AS (
  SELECT *,
    CASE WHEN final_len <= 20 THEN '1:-20' WHEN final_len <= 50 THEN '2:21-50' WHEN final_len <= 100 THEN '3:51-100' ELSE '4:101-' END bucket,
    interims[SAFE_OFFSET(ARRAY_LENGTH(interims)-1)].len last_len,
    interims[SAFE_OFFSET(ARRAY_LENGTH(interims)-1)].ts last_ts,
    (SELECT MIN(i.ts) FROM UNNEST(interims) i WHERE i.ts > IFNULL((SELECT MAX(j.ts) FROM UNNEST(interims) j WHERE j.len != final_len), TIMESTAMP '1970-01-01')) same_since,
    (SELECT AS STRUCT i.len, i.ts FROM UNNEST(interims) i WHERE i.ts <= end_ts ORDER BY i.ts DESC LIMIT 1) at_end
  FROM per WHERE final_len IS NOT NULL
),
m2 AS (SELECT * EXCEPT(bucket), IF(final_ts = MAX(final_ts) OVER (PARTITION BY conn, turn_id), 'last_in_turn', 'not_last') bucket,
  PERCENTILE_CONT(final_len - last_len, 0.5) OVER () dummy FROM m),
q AS (SELECT [25,50,75,90] p),
a AS (
  SELECT IFNULL(bucket,'all') bucket, COUNT(*) n_final,
    COUNTIF(interim_count=0) no_interim, APPROX_QUANTILES(IF(interim_count>0, final_len-last_len, NULL),100 IGNORE NULLS) added_chars, APPROX_QUANTILES(final_len,100) final_len_q,
    COUNTIF(interim_count>0) n,
    ROUND(SAFE_DIVIDE(COUNTIF(last_len = final_len), COUNTIF(interim_count>0)),3) same_len,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len-last_len BETWEEN 1 AND 5), COUNTIF(interim_count>0)),3) longer_1_5,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len-last_len BETWEEN 6 AND 10), COUNTIF(interim_count>0)),3) longer_6_10,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len-last_len > 10), COUNTIF(interim_count>0)),3) longer_11,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len < last_len), COUNTIF(interim_count>0)),3) shorter,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len-last_len = 1), COUNTIF(interim_count>0)),3) longer_1,
    ROUND(SAFE_DIVIDE(COUNTIF(final_len-last_len = 2), COUNTIF(interim_count>0)),3) longer_2,
    APPROX_QUANTILES(IF(last_len=final_len, TIMESTAMP_DIFF(final_ts, same_since, MILLISECOND), NULL),100 IGNORE NULLS) lead_ms_p25_50_75_90,
    APPROX_QUANTILES(IF(interim_count>0, interim_count, NULL),100 IGNORE NULLS) interim_count_p50_90,
    APPROX_QUANTILES(TIMESTAMP_DIFF(final_ts, last_ts, MILLISECOND),100 IGNORE NULLS) last_to_final_ms_p25_50_75_90,
    APPROX_QUANTILES(TIMESTAMP_DIFF(final_ts, first_interim_ts, MILLISECOND),100 IGNORE NULLS) first_interim_to_final_ms_p50_90,
    -- END
    COUNTIF(end_ts IS NOT NULL AND end_ts <= final_ts) has_end,
    COUNTIF(end_ts <= final_ts AND at_end.len IS NOT NULL) has_end_and_interim_before,
    COUNTIF(end_ts <= final_ts AND at_end.len = final_len) same_at_end,
    COUNTIF(end_ts <= final_ts AND at_end.len = final_len AND last_len = final_len) same_at_end_and_last,
    COUNTIF(end_ts <= final_ts AND last_ts > end_ts) interim_after_end,
    APPROX_QUANTILES(IF(end_ts <= final_ts, TIMESTAMP_DIFF(final_ts, end_ts, MILLISECOND), NULL),100 IGNORE NULLS) end_to_final_ms,
    APPROX_QUANTILES(IF(end_ts <= final_ts AND at_end.len = final_len AND last_len = final_len, TIMESTAMP_DIFF(final_ts, end_ts, MILLISECOND), NULL),100 IGNORE NULLS) end_to_final_ms_when_same
  FROM m2 GROUP BY ROLLUP(bucket)
),
g AS (
  SELECT APPROX_QUANTILES(gap_all,100 IGNORE NULLS) gap_ms_p25_50_75_90, COUNT(gap_all) n_gap
  FROM segi WHERE kind='interim'
),
c AS (SELECT COUNT(DISTINCT conn) conns, COUNTIF(kind='start') starts, COUNTIF(kind='final') finals, COUNTIF(kind='interim') interims, COUNTIF(kind='end') ends FROM ev2)
SELECT 'a' k, TO_JSON_STRING(a) j FROM a
UNION ALL SELECT 'g', TO_JSON_STRING(g) FROM g
UNION ALL SELECT 'c', TO_JSON_STRING(c) FROM c
ORDER BY 1,2
```
