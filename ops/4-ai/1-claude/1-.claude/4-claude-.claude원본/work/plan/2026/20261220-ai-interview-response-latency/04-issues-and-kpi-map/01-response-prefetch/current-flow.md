# いまの処理の流れ（実装から）

- 読んだ版: `ilink-frontend` origin/main `d9880b0e4`（12/18）、`ilink-ai-backend` origin/main `4e017c97a`（12/17）
- 対象: 標準の PC 画面（`InterviewScreenV2STT`、音声認識 v2・音声合成 v1）
- 段の名前と番号は [../../02-measurement/README.md](../../02-measurement/README.md) に合わせる

## 段が直列に並び、時間が足し算になる

![いまの処理の流れ（段が直列に並ぶ）](assets/current-timeline.png)

図の元データは [current-timeline.html](assets/current-timeline.html)。秒数の出典は [../../01-kpi-definition/README.md](../../01-kpi-definition/README.md) の「現状の内訳」。

- 無音の判定から ⑦ まで、すべての段が「前の段の完了」を合図に次を始める。
- 並行に走っているのは 2 つだけ: ④ の中の「要素に答えたかの判定」と、一部のセクションだけで使う相槌の生成。
- 話し終わりが決まった後の HTTP の往復は最少 3 回（③ 形態素解析・④ 返答・⑤ 音声合成）。

## 登場者ごとのやりとり

```mermaid
sequenceDiagram
    autonumber
    participant U as 応募者
    participant FE as 画面（ブラウザ）
    participant S as 応募者側サーバー（中継）
    participant BE as バックエンド
    participant G as Google の音声認識
    participant L as Gemini
    participant A as Azure の音声合成

    Note over FE,G: 音声認識は WebSocket 1 本（画面 ↔ バックエンド）を張ったまま。バックエンド ↔ Google は gRPC のストリーミング
    U->>FE: 話す
    loop 100 ミリ秒ごと
        FE->>BE: 音声
        BE->>G: 音声
        G-->>BE: 途中結果
        BE-->>FE: 途中結果（state に入れるだけで、使っていない）
    end
    U->>FE: 言い終わる

    Note over G: 無音の判定（無音の長さの指定はない）
    G-->>BE: 発話終了
    BE-->>FE: voice_activity（end）

    Note over FE: ① 確定した文字起こしを待つ（2.0 秒のタイマー）
    G-->>BE: 確定結果
    BE-->>FE: 確定結果（is_final）

    Note over FE: ② 話し直しがないか待つ（固定 1.0 秒。何も処理しない）
    Note over FE: 満了で onSpeechEnd（確定テキスト）

    Note over FE,BE: ③ 言い切りの判定
    FE->>S: POST tokenize_text
    S->>BE: 転送
    BE-->>FE: 形態素（MeCab）
    Note over FE: 文末の品詞で言い切りを判定。言い切りなら 50 ミリ秒待って「十分」

    Note over FE,L: ④ 返答テキストの生成
    FE->>S: POST interview_response
    S->>BE: 転送（セッションと所有者を確かめる）
    BE->>L: 評価と発言を 1 つの JSON で（1〜2 回）
    L-->>BE: 全出力
    BE-->>FE: 返答（JSON 全体）
    Note over BE: 応答を返した後に、状態の保存と対話ログのアップロード

    Note over FE,A: ⑤ 音声合成
    FE->>S: POST synthesize_speech
    S->>BE: 転送
    BE->>A: 全文を SSML で 1 回
    A-->>BE: 音声
    BE-->>FE: 音声（Base64 の JSON）

    Note over FE: ⑥ デコードして再生待ちの列へ。100 ミリ秒おきの監視が取り出す
    Note over FE: ⑦ うなづきの動きが残っていれば終わるまで待つ
    FE->>U: 音が鳴り始める
```

- HTTP はどれも ブラウザ → 応募者側サーバー（中継）→ バックエンド の 2 段を通る。中継は応答の本文をそのまま流す。
- ③ は文末が助詞のとき、追加で最大 7 往復ほど（最大 750 ミリ秒。50 ミリ秒ごとに形態素解析を呼び直す）。長い発話で文末が助詞のときは 5 秒待つ。通常のターンでは通らない。
- ④ は失敗時に 1 秒あけて最大 3 回。
- 相槌を出すセクション（アクションフローを使い、設定で有効なセクション）だけ、④ と同時に `POST /api/interview_acknowledgement` と相槌の音声合成が走る。
- 面接官の発話中は、WebSocket はつないだまま録音だけ止める。

## ④ の中身（バックエンド）

同期の関数で、1 リクエストの中で上から順に行う。

```mermaid
flowchart TD
    A["1. 面接の状態を DB から読む"] --> B{"2. reset が真か"}
    B -- 真 --> B2["状態を 1 ターン前へ戻す"] --> C
    B -- 偽 --> C{"3. 同じターン・同じ発話が記録済みか"}
    C -- 記録済み --> C2["記録済みの返答をそのまま返す"]
    C -- まだ --> D["4. 発話を履歴と対話ログに足す<br/>聞き返し・無言などの判定（ルール）"]
    D --> E["5. 状態を進める<br/>LLM を 1 回呼び、観点の評価と次の発言を 1 つの JSON で受け取る"]
    E --> F{"評価の結果<br/>セクションを続けるか"}
    F -- 続ける --> G["5 の発言をそのまま使う"]
    F -- 終える --> H["6. 次のセクションの最初の質問を<br/>別の LLM 呼び出しで作る（直列で 2 回目）"]
    G --> I["7. 面接官の発言を対話ログに足して応答を返す"]
    H --> I
    I --> J["8. 応答を返した後にバックグラウンドで<br/>状態の保存（DB の UPDATE）と対話ログのアップロード"]
```

- LLM は全出力を待つ同期呼び出し（`chain.invoke`。ストリーミングではない）。
- 「要素に答えたかの判定」は ④ と並行に走るが、結果を使うのは次のターンなのに、このターンの応答を返す前に完了を待っている。
- LLM の出力は構造化出力（`with_structured_output`、`method="json_schema"`）。既定のスキーマは `interviewer_statement`・`focus_aspect`・`aspect_scores` の順。

## すでにある「捨てる」仕組み

```mermaid
sequenceDiagram
    participant U as 応募者
    participant FE as 画面（ブラウザ）
    participant BE as バックエンド

    FE->>BE: 返答のリクエスト A
    U->>FE: ③ の判定中か ④〜⑥ の途中で話し出す
    Note over FE: A のリクエスト ID を無視リストに入れる
    BE-->>FE: A の返答
    Note over FE: 再生待ちの列から外す（鳴らさない）
    Note over BE: A は止まらない。最後まで作り、状態も保存する
    FE->>BE: 次のリクエスト B（reset: true）
    Note over BE: 履歴の最後の 2 件・対話ログのそのターン・状態の位置・ターン数を 1 つ戻してから処理する
```

## 図に出てこない待ち

| 待ち | 長さ | 補足 |
|---|---|---|
| 確定結果が `end` より先に届いていた場合の ① | 2.0 秒 | ① のタイマーがそのまま待ちになる |
| 話し終わり（`onSpeechEnd`）から再生を始めない時間 | 1.15 秒 | いまは ④ のほうが長いので表に出ていない |
| 再生待ちの列の監視 | 100 ミリ秒おき | 応募者が話していない・話し終わりから 1.15 秒たっている・うなづき中でない、を満たすと再生へ進む |
| ⑦ のうなづきの確認 | 16 ミリ秒おき | — |

## 根拠（実装の場所）

`client` = `ilink-frontend: src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx`、`stt-hook` = `ilink-frontend: src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts`。

| 対象 | 場所 |
|---|---|
| 画面の入口 | `ilink-frontend: src/app/v2/interview/custom/[company]/[sessionId]/page.tsx:1,35`、`src/app/v0/interview/trial/[sessionId]/page.tsx:33` |
| 音声認識の版（`stt_ver` か `NEXT_PUBLIC_STT_VER`。v2 は WebSocket `/v2/ws/speech_recognition/stream`） | `ilink-frontend: src/types/stt-version.ts:19-22`、`src/libs/stt-websocket-url.ts:46` |
| 音声合成の版（`tts_ver` か `NEXT_PUBLIC_TTS_VER`。既定は v1。`v2-streaming` も実装済みだが既定では使わない） | `ilink-frontend: src/types/tts-version.ts:13-17,45-46` |
| HTTP の中継（`/api/ai-backend/*`） | `ilink-frontend: src/hooks/api/use-backend-api-config.ts:30`、`src/app/api/(ai-backend)/ai-backend/[...path]/route.ts:52-111` |
| 無音の判定（`interim_results=True`・`enable_voice_activity_events=True`） | `ilink-ai-backend: app/services/v2/speech_recognition_streaming.py:371-377,679-690` |
| ① | `stt-hook:639-645`（`VAD_END_CONFIRM_TIMEOUT_MS = 2000`）、`stt-hook:501-547` |
| ② | `stt-hook:23`（`VAD_FINAL_GRACE_MS = 1000`）、`stt-hook:544-547`、`stt-hook:432-461`、取り消しは `stt-hook:618-628` |
| ③ | `client:400-401,469-477`、`ilink-frontend: src/components/contents/interview-screen/hooks/use-speech-sufficiency-check.hook.ts:20,10,47-63,130-136`、`ilink-ai-backend: app/api/v1/tokenize_text.py:74-78` |
| ④（画面） | `client:494-497,519-524`、`ilink-frontend: src/components/features/v2/virtual-human-viewer/components/vh-orchestrator.tsx:166-221`、`.../hooks/use-get-dialogue-request.hook.ts:147` |
| ④（バックエンド） | `ilink-ai-backend: app/api/v1/interview_response.py:115-267`、`app/services/session_manager.py:28-122,184-200`、`app/services/dialogue_manager.py:354-398,459-523,565-635,764-800,996-1065`、`app/services/virtual_human_service/response_strategy/runtime/response_runtime.py:194-308`、`app/utils/llm_invoke.py:121` |
| ④ の出力のスキーマ | `ilink-ai-backend: app/services/virtual_human_service/interview_context.py:307-323`、`app/yaml/schema/ja/interviewer_response.default.yaml` |
| ⑤ | `ilink-frontend: .../hooks/use-create-animation-request.hook.ts:144-157,70-85`、`src/hooks/audio-hooks/use-voice-synthesis.hook.ts:109-121`、`ilink-ai-backend: app/services/speech_synthesis.py:142-178` |
| ⑥ | `use-voice-synthesis.hook.ts:342-344`、`ilink-frontend: .../hooks/use-queue-monitoring.hook.ts:80-98`、`vh-orchestrator.tsx:93-128`、`client:85,395-398`（`SPEECH_END_DELAY_MS`） |
| ⑦ | `ilink-frontend: src/services/vrm-viewer/animation-manager.ts:154-166` |
| 相槌 | `vh-orchestrator.tsx:176-212`、`dialogue_manager.py:400-435` |
| 捨てる仕組み | `client:253-262,589-606`、`ilink-frontend: .../hooks/use-dialogue-request-queue.hook.ts:11-45`、`use-get-dialogue-request.hook.ts:113`、`dialogue_manager.py:602-627` |

## 未確認

- スマートフォン用の画面（`v2/mobile`・`v2/mobile-ap`）と企業別・アルバイト用（`v2/ap`）の画面。同じ形のログは出しているが、待ちの定数と流れは読んでいない。
- 音声認識 v1 の経路（`voice_activity` が届かず、`is_final` で即 `onSpeechEnd` になる。`stt-hook:548-557`）。② にあたる待ちがどこにあるかは見ていない。
- 中継（応募者側サーバー）の所有者確認が 1 往復あたり何ミリ秒かかるか。
- 本番で `NEXT_PUBLIC_TTS_VER` が設定されているか（参考資料では「全文を 1 回で合成」と確認済みなので v1 とみている）。
- ⑦ のうなづき待ちのほかに、発言の前に入るうなづき（`animation-manager.ts:172-190`）が通常の返答で動くか。
