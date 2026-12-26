# 理想の構造が作れるか

いまの流れは [current-flow.md](current-flow.md)。読んだ版も同じ（壁 2 のリセットの節だけ、両リポの `origin/release/20270127`）。先に決まる発言・音声を置いておく口の確認は [roadmap.md](roadmap.md)（これを使う手段 G〜J は対応しない案）。

## 段ごとの判定

![段ごとに先へ進められるか](assets/feasibility-stages.png)

図の元データは [feasibility-stages.html](assets/feasibility-stages.html)。

- ②③ を ④ と重ねる形は作れる。捨てた返答は、いまあるリセット（`reset: true`）で取り消す。新しい API やテーブルは要らない。
- ただしリセットだけでは足りない。足すものは 3 つ: 遅れて届いた古い保存を弾く／対話ログのアップロードも同じ判定で止める／聞き返し・無言と判定されたターンの巻き戻しの穴を直す（壁 2）。
- 先に作ることで増える副作用は、LLM と音声合成の呼び出し回数（費用）、LLM の記録、全件ログに残る捨てた返答。
- 「④ を最初の文から返す」（壁 3）と ⑤ の文単位は、対応しない案（[roadmap.md](roadmap.md#対応しない案)）。調べた結果は事実として残している。
- 途中の文字起こしで ④ を先に始める形も、対応しない案（音声認識のモデルを現時点では変えないため）。調べた結果は事実として残している。

## 壁 1: ④ は応答の後に裏で状態を保存する

```mermaid
flowchart LR
    subgraph REQ["リクエストの処理中"]
        M["メモリ上の面接の状態<br/>履歴・対話ログ・状態の位置・ターン数<br/>観点の評価・聞き返しの回数"]
        C["LLM の呼び出し（Gemini 1〜2 回＋要素の判定 1 回）<br/>LLM の記録（Langfuse）"]
    end
    R(["応答を返す"])
    subgraph BG["応答を返した後のバックグラウンド処理"]
        D[("DB の interview_sessions<br/>状態の pickle と request_index")]
        S[("対話ログのファイル（GCS。全体を上書き）<br/>とその場所の DB への記録")]
    end
    M --> R --> D
    R --> S

    classDef stay fill:#fbe9dd,stroke:#c2571a,color:#17212c
    classDef gone fill:#e3f1ef,stroke:#0d7a6f,color:#17212c
    class D,S,C stay
    class M gone
```

| 色 | 捨てたときに |
|---|---|
| 緑（メモリ上の状態） | 保存しなければ残らない。DB から読んだ pickle を戻した、そのリクエストだけのオブジェクト |
| 橙（DB・対話ログ） | **残る。** いまは必ず保存する（対話ログは次の保存で上書きされるまで） |
| 橙（LLM の呼び出しと記録） | 残る（費用と記録） |

- ④ の経路に、処理の途中で DB へ書く箇所は見つからなかった（`app/services/virtual_human_service/` と `dialogue_manager.py` を `commit` / `db.add` で検索）。
- 評価レポート・面接の終了の通知・外部連携は、この呼び出しでは行わない（終了フラグは応答で返すだけ）。
- ④ は保存の直前までメモリの中だけで完結している。保存はバックグラウンド処理 2 つ（`interview_response.py:213-231`）だけなので、捨てた返答を消すには「次の保存で上書きする」か「保存させない」のどちらかで足りる。
- 根拠: `ilink-ai-backend: app/api/v1/interview_response.py:138-139,201-231`、`app/services/session_manager.py:49-67,184-200`、`app/services/dialogue_manager.py:459-531,533-549`、`app/services/llm_models/gemini_genai_oidc_model.py:317,335`

## 壁 2: 捨てた返答はリセットで取り消せるが、古い保存が後から上書きする

### いまのリセット

- 返答 API のリクエストに付く `reset: true` のこと。面接官が話し出す前に応募者が話し直すと、画面が次のリクエストに付ける。バックエンドはそのリクエストの冒頭で直前の 1 ターンを取り消してから、返答を作り直す。
- 専用の API は無い。次のリクエストの中でメモリ上の値を戻すだけなので、追加の往復も待ちも無い。
- 作り直しは同じターン番号・つないだ発話（元の発話＋続き）で送られる。画面は確定結果をターンの終わりまで連結して持っている。
- 巻き戻しの単位は直前の 1 ターンだけ（控えを 1 世代しか持たない）。同じターンを続けて何度も作り直すことはできる。
- `origin/main` と `release/20261222`・`20270107`・`20270127` のすべてにある（導入は 2024-10、直近の修正は 2026-12-03）。
- 根拠（`origin/release/20270127`）: `ilink-ai-backend: app/api/v1/interview_response.py:160-162`、`app/services/dialogue_manager.py:565-635`、`ilink-frontend: src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx:253-259,588-605`、`src/components/features/v2/virtual-human-viewer/hooks/use-get-dialogue-request.hook.ts:113`、`src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:524-532`

### 巻き戻るもの・戻らないもの

| 状態 | 戻るか | 補足 |
|---|---|---|
| LLM に渡す会話履歴 | 戻る | 末尾の 2 件を消す（`dialogue_manager.py:616-619`） |
| 対話ログ（レポートの入力になる本体） | 戻る | そのターンの応募者・面接官の行を消す（`:620-621`） |
| セクション・質問の位置、ターン数、セクションの開始時刻、終了フラグ | 戻る（通常のターン） | `:624-627,950-985`。次のセクションの追加ぶんも消す |
| 観点の質問回数・聞いた要素、コンピテンシーの進み | 戻る | `:607-611` |
| 聞き返し・無言などと判定されたターンの位置とターン数 | **戻らない** | ターン数が 1 つ進んだまま（`:517-519,624`） |
| 聞き返し・無言などの回数、「直前が聞き返しだったか」の記録 | **戻らない** | 戻す処理が無い（`app/services/virtual_human_service/response_strategy/for_special_request.py:44-54,128-137`） |
| 全件ログ（all_log）と、保存ごとのスナップショット | **戻らない** | 追記のみ。捨てた返答も残り、捨てた印は付かない（`app/services/dialogue_logger.py:75,255-265`） |
| DB の状態（pickle）と対話ログのファイル | 作り直しの保存までは捨てた返答のまま | 作り直しが保存されると上書きされる |
| LLM の費用と記録（Langfuse）、音声合成の費用 | **戻らない** | — |
| 画面の履歴表示 | 戻る | 前のリクエストの発話を差し替える（`ilink-frontend: src/components/contents/interview-screen/hooks/use-interview-history.hook.ts:67-69`） |

- 行番号は `ilink-ai-backend` の `origin/release/20270127`。
- 評価レポートには捨てた返答が入らない（入力の対話ログ本体から消えるため）。
- 品質モニタは `reset` 付きの行を集計から外す（`app/services/quality_monitor_service/analyzers/base_analyzer.py:279`）。`reset` が付くのは**作り直した側（採用された側）**の行なので、捨てる回数が増えると、モニタから外れるターンも増える。

### 足りない点: 古い保存が後から上書きする競合

捨てたリクエスト A がまだ処理中のうちに、作り直しのリクエスト B が届くと起きる。

```mermaid
sequenceDiagram
    participant FE as 画面（ブラウザ）
    participant BE as バックエンド
    participant DB as DB（面接の状態）

    FE->>BE: A（リクエスト番号 n）
    BE->>DB: 状態を読む
    Note over FE: 応募者が話し出す → A を捨てる（無視リスト）
    Note over FE: 番号は応答が返ったときにしか進めない → B も n
    FE->>BE: B（番号 n、reset: true）
    BE->>DB: 状態を読む（A の保存前）
    Note over BE: 戻す対象がないので、戻す処理は飛ばす（ここまでは正しい）
    BE-->>FE: B の返答（応募者が聞く）
    BE->>DB: B を保存
    BE-->>FE: A の返答（画面は無視）
    BE->>DB: A を保存（遅れて届く）
    Note over DB: 古い保存を弾く判定は「番号が小さいときだけ」。A も n なのですり抜ける
    Note over DB: 応募者が聞いていない A の返答が状態として残る
```

- いまも理屈の上では起きるが、B が出るまでに ①②③（約 2 秒）かかるのでまれ。先に作る形では、B が届く時点で A がまだ処理中のほうが普通になる（④ の中央値 3.1 秒からの推測。頻度は未計測）。
- つまり先に作る形の主な経路で要るのは、巻き戻しよりも「A の保存を負けさせること」。
- 保存が弾かれても、対話ログのアップロードは別の処理として走る（`interview_response.py:213-231`）。こちらにも順番の判定が無い。
- 保存の判定は「読んで比べて書く」の 3 手で、行のロックも無い（`session_manager.py:49-67`）。
- 進行中の HTTP リクエストを止める仕組みはない（無視リストで結果を捨てるだけ）。`AbortController` で止めても、バックエンドは同期の関数なので処理は最後まで走る。A の費用は残る。
- 画面側: 送信内容の作成と履歴への追加は ③ の後に 1 か所でやっている。先に作る形では「リクエストを送る」と「履歴に足す・状態を進める」を分ける必要がある。
- 画面側: 捨てる印（次のリクエストに `reset: true` を付ける印）は、割り込みの状態でしか立てない。話し直し待ちの間に捨てるときにも立てる必要がある。

### 足すもの

| 足すもの | 場所 | ねらい |
|---|---|---|
| リクエスト番号を、応答が返った時点ではなく送る時点で進める | 画面 | A が n、B が n+1 になり、A の遅れた保存が「番号が小さい」で弾かれる |
| 保存を 1 つの条件付き更新にし、弾かれたら対話ログのアップロードもしない | バックエンド | 古い保存と古いログが後から上書きしない |
| 聞き返し・無言と判定されたターンも、ターン数・回数・直前の判定を戻す | バックエンド | 捨てる回数が増えても、差が積もらない |

- 変更の中身と PR の分け方は [design.md](design.md)。
- それでも残るもの: A の保存から B の保存までの短い間、応募者が聞いていない返答が DB と対話ログに載る（この間に面接が切れると残る。いまも同じ）。全件ログには捨てた返答が残る。
- 根拠（`origin/release/20270127`）: `ilink-ai-backend: app/services/dialogue_manager.py:517-519,581-589,606-627`、`app/services/session_manager.py:57-65`、`app/api/v1/interview_response.py:116,213-231`、`ilink-frontend: src/components/features/v2/virtual-human-viewer/hooks/use-get-dialogue-request.hook.ts:111,182`、`src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx:494-497`

## 壁 3: ④ は評価が出るまで発言を使えるか決まらない

④ を最初の文から返す形（ストリーミング）は対応しない案。この節は、調べた結果として残している。

```mermaid
flowchart LR
    subgraph OUT["LLM の 1 回の出力（構造化出力の JSON。既定のスキーマの順）"]
        direction LR
        S1["発言<br/>interviewer_statement"] --> S2["評価<br/>focus_aspect・aspect_scores"]
    end
    S2 --> J{"評価を見て<br/>セクションを続けるか"}
    J -- 続ける --> U["発言を使う"]
    J -- 終える --> X["発言は捨てる<br/>次のセクションの最初の質問を別の呼び出しで作る"]
```

発言が先・評価が後なので、発言が出た時点では使うかどうかが決まっていない。そのままでは最初の文をすぐ返せない。

| 問い | 答え |
|---|---|
| SDK はストリーミングできるか | できる。LangChain の `ChatGoogleGenerativeAI`（Gemini）と OpenAI 系で、どちらも `stream` を持つ。いまは `chain.invoke` で全出力を待っている |
| 発言の後処理は | 全文に対して、記号の除去・禁止表現の除去と置換をしている。文単位に流すなら、文ごとに掛け直す |
| 返し方は | いまは JSON を 1 回で返す。中継は本文をそのまま流すので、チャンクで返す新しい API を足せば画面まで届く（音声のストリーミング API で実績あり） |

回避の案は 2 つ。どちらも試していない。

| 案 | 内容 | 懸念 |
|---|---|---|
| スキーマの順番を評価 → 発言に変える | 評価が出た時点で続けるかを決め、続けるなら発言を流す | 最初の文までの時間は評価の出力ぶん遅れる。プロンプトの版ごとのスキーマすべてに関わる。出力の順番が変わると発言の内容が変わる可能性がある（評価の品質の確認が要る） |
| 発言と評価を別の呼び出しに分ける | — | 構成の変更が大きい |

- Gemini がスキーマの並びどおりに出力するかは未確認（並びを指定する設定は見当たらない）。
- 根拠: `ilink-ai-backend: app/services/llm_models/gemini_genai_oidc_model.py:13`、`app/utils/llm_invoke.py:121`、`app/services/virtual_human_service/interview_context.py:307-323`、`app/yaml/schema/ja/interviewer_response.default.yaml`、`app/services/dialogue_manager.py:1024-1065,354-374`、`app/services/virtual_human_service/response_strategy/runtime/response_runtime.py:364-395`、`app/api/v2/synthesize_speech_stream.py:76-80`、`ilink-frontend: src/app/api/(ai-backend)/ai-backend/[...path]/route.ts:98-111`

## 途中の文字起こしは画面まで届いている

途中結果で ④ を先に始める形は対応しない案。この節は、調べた結果として残している。

```mermaid
flowchart LR
    G["Google の音声認識<br/>interim_results=True"] --> BE["バックエンド<br/>途中結果も is_final: false でそのまま送る"]
    BE --> FE["画面"]
    FE --> V["表示用の state<br/>途中結果はここだけ"]
    FE --> R["送信用の userMessageRef<br/>確定結果しか入れない"]
    R --> Q["④ のリクエスト"]
```

- そのままでは ④ に使えない。途中結果は「いまの区切りの分」だけで、それまでの確定分との連結も誤字の補正もしていない。`確定分 + 補正した途中結果` を画面で組み立てる必要がある。
- 途中結果を使わない理由が実装にある: 「途中結果は発話の一部しか含まないことがあるため、回答としては採用しない」。先に作るのに使う場合も、採用は確定結果と一致したときだけにする。
- 途中結果が届くのは約 5.2 秒おき（実測）。確定の 38.2% は、途中結果が 1 回も届かないまま確定する。最後の途中結果が確定結果と同じ文字数なのは、確定の 4.8%（ターンの最後の区切りでは 2.5%）。文字数での比較なので、一言一句の一致の上限（[interim-results.md](interim-results.md)）。
- 約 5.2 秒おきは音声認識のモデル（chirp_3）の作りとみていて、こちらの実装や設定では変えられない。途中結果で ④ を先に始めるには、途中結果を細かく返す音声認識（別のモデルを並行で流す・モデルを切り替える・別サービス）が前提になる。
- 根拠: `ilink-ai-backend: app/services/v2/speech_recognition_streaming.py:141-143,374,694-731`、`ilink-frontend: src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:410-411,521-532,604-608`

## ⑤ の文単位・ストリーミングは作れる

⑤ を文単位にして最初の文から鳴らす形は対応しない案。この節は、調べた結果として残している。

| 問い | 答え |
|---|---|
| v1（Azure）を文単位にできるか | できる。API は「テキストを渡すと音声が返る」だけで、状態を持たない。画面で文に区切って文ごとに呼べば、最初の文の音声だけ先に受け取れる。文をまたぐ抑揚は変わる可能性がある（未確認） |
| ストリーミングの合成はあるか | ある。Google の Chirp 3 HD のストリーミング合成を PCM のチャンクで返す API と、画面で 60 字以内の文に区切って順に取り、届いた分から鳴らす仕組みが実装済み。`tts_ver=v2-streaming` で切り替わる。声は Azure と別 |
| 合成を先に走らせて副作用はあるか | ない（同じテキストから同じ音声を返すだけ）。増えるのは合成の呼び出し回数 |

- いまの `v2-streaming` は、④ の全文が届いてから文に区切っている。④ がストリーミングになっていない間は、縮むのは ⑤ の後半だけ。
- 根拠: `ilink-ai-backend: app/services/speech_synthesis.py:104-178`、`app/services/v2/speech_synthesis_stream.py:47-151`、`ilink-frontend: src/hooks/audio-hooks/use-voice-synthesis.hook.ts:52-58`、`src/libs/streaming-tts-segmentation.ts`、`src/libs/streaming-tts-orchestrator.ts`、`src/components/shared/v2/vrm-viewer/hooks/animation/use-speech-animation.hook.ts:38-82`

## 未確認

- 応募者が確定結果の後 1.0 秒以内に話し直す割合（＝先に作った返答を捨てる割合）。その後に測れた（確定の 13〜14%。[../02-turn-detection/research.md](../02-turn-detection/research.md) の「話し直し」。作り直しは 1 ターンあたり約 0.34 回・計算。[roadmap.md](roadmap.md) のステップ 0）。
- 途中結果と確定結果の一言一句の一致（文字数が同じ割合は測れた。上の「途中の文字起こしは画面まで届いている」）。
- 日本語の音声で、`long` などのモデルが途中結果を返す間隔と、認識の精度。
- 約 5.2 秒おきが chirp_3 の作りだという、Google の公式の裏付け。
- LLM の最初の出力までの時間と、発言・評価それぞれの出力にかかる時間の内訳（いまは 1 回の呼び出しの合計 2.8 秒しか分かっていない）。
- Gemini の構造化出力をストリーミングしたとき、スキーマの並びどおりに出るか。
- 捨てたリクエストの処理中に作り直しが届く頻度（壁 2 の競合の頻度）。
- リクエスト番号を送る時点で進めたとき、画面のほかの処理（再生待ちの列の順番など）に影響しないか。
- 全件ログ（`logs/user_id=…/dt=…`）が分析基盤に取り込まれているか。
- 「言い直します」と判定されたターンを捨てたとき、履歴の末尾 2 件の削除が 1 つ前の正常な組を消さないか。
- スマートフォン用・アルバイト用の画面のリセット。同じ仕組みがあることは検索で見たが、中身は読んでいない。
- 面接の再開・再読み込みのときの状態の復元（作り直しの保存の前に切れた場合の見え方）。
- 企業別のスキーマ・アクションフローを使うセクション（返答を先に作って持っておく別の経路がある。`dialogue_manager.py:1028-1034`）で、同じ判定が成り立つか。リセットが深掘りの型の選択結果を消すことだけ確認した。
