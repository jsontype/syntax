# 「言い切っていない」の判定: 決まりと実測

- 調査日: 2026-12-20。対象: 2026-12-07 の週と 2026-12-14 の週（12/20 途中まで）、v2/stt の画面（[../03-over-10s/research.md](../03-over-10s/research.md) と同じ範囲）
- 実装: ilink-frontend origin/main `d9880b0e4`、ilink-ai-backend origin/main `4e017c97a`
- 2026-12-21 に ilink-frontend `origin/release/20270107`（`1a71c523e`）と見比べた。判定の hook（`hooks/use-speech-sufficiency-check.hook.ts`）と状態の遷移（`hooks/use-enhanced-conversation-state-machine.hook.ts`）は同じ。`v2/stt/interview-screen-client.tsx` は 159 行目より後ろが 1 行ずつ前にずれる（この資料の `:400-410` は release では `:399-409`）。形態素解析（ilink-ai-backend `app/api/v1/tokenize_text.py`）も `origin/release/20270107`（`a9c3bc717`）で同じ
- 「実測」は操作ログの集計値。「シミュレーション」は実測のログに待ちの長さだけを変えて当てはめた値。「推定」はログとコードからの読み取り
- 発話の本文は読んでいない。イベントの順序と時刻で数えた。文末の種類だけ、SQL の中で文末 1〜3 文字と文字数を取り出して件数で集計した

## 結論

- 「言い切っていない」の判定は、**8 割が当たっている**（実測）。判定 5,493 回のうち、AI が話し始める前に応募者が続きを話したのは 82.0%、続きが来ないまま AI が話し始めたのは 16.5%（904 回）。
- 「言い切った」の判定では、続きが来たのは 12.7%。同じ 2 秒以内で比べると 65% 対 11%。判定は続きの有無をよく見分けている。
- 判定は実質「音声認識が文末に句点を付けたか」で決まっている。「言い切った」の 99.4% は句点・疑問符・感嘆符で終わる。
- 誤りの候補（続きが来ないまま AI が話した 904 回）の内訳: 文末が助詞以外 497 回（55%）、文末が助詞 289 回（32%）、文字起こしが空 118 回（13%）。割合で見ると、空 55%・助詞以外 21%・助詞 10% の順に外れやすい。
- 応答時間への影響: 続きが来なかったターンは中央値 8.7 秒（通常 4.1 秒）。10 秒超 584 件のうち 129 件（22%）がこの待ち、84 件（14%）が 5 秒固定待ち。
- 待ちを 4.85 → 3 秒にすると、10 秒超は 129 → 38 件に減り、新たに遮るのは 2 週で 61 回（シミュレーション）。待つ間に返答を先に作れば、遮りを増やさずに中央値 8.7 → 4.9 秒。
- 判定とは別に、不具合が 3 つ見つかった: 判定が 4.85 秒より長引くと面接が止まる（2 週で 10 回）、倒置の確認の 8 往復は結果を使っていない、半角ピリオドが文末の記号に入っていない。

## 判定の決まり

### 流れ

```mermaid
flowchart TD
    A["ターン確定（user_speech_end）<br>同時に 4.85 秒のタイマーを張る"] --> B{"文字起こしが空か"}
    B -- "空" --> R["言い切っていない"]
    B -- "あり" --> C["形態素解析（1 往復）"]
    C --> D{"文末が助詞か"}
    D -- "助詞" --> E["倒置の確認<br>50 ミリ秒待ち＋形態素解析を最大 8 回<br>（結果は判定に使っていない）"]
    D -- "助詞以外" --> F
    E --> F{"どの形か"}
    F -- "句点など・終助詞・助動詞・「か」<br>「ください」・10 文字以上で「はい」" --> G["言い切った（50 ミリ秒待つ）"]
    F -- "80 文字以上・文末が助詞・<br>直前の文末から 10 文字以内" --> H["5 秒待ってから「言い切った」"]
    F -- "それ以外" --> R
    G --> P["④ 返答テキストの生成"]
    H --> P
    R --> W{"4.85 秒のタイマーまでに<br>応募者が話し出すか"}
    W -- "話し出す" --> S["続きを聞く<br>（文字起こしは前の分につながる）"]
    W -- "話し出さない" --> X["強制開始<br>同じ文字起こしで ④ へ"]
    P --> Q{"AI が話し始める前に<br>応募者が話し出すか"}
    X --> Q
    Q -- "話し出す" --> S
    Q -- "話し出さない" --> Z["AI が話し始める（録音を止める）"]
    S --> A
```

- 判定中（倒置の確認・5 秒待ちを含む）に応募者が話し出すと、判定の結果は捨てて続きを聞く。
- 5 秒待ちの間は 4.85 秒のタイマーが発火しても何も起きない（判定中のため）。
- 質問の種類・セクション・面接の種類による違いは無い（判定は文字起こしだけを受け取る）。
- 日本語が前提。言語の指定は判定に渡っていない。

### 条件

入力は「ターン確定時点の文字起こし」（文末の「、」と空白を除いたもの）と、その形態素解析の結果。

| 結果 | 条件（どれか 1 つ） | 待ち |
|---|---|---|
| 言い切った | 文末が `。？！?!` | 50 ミリ秒 |
| 言い切った | 文末の品詞が終助詞、または助動詞（です・ます など） | 50 ミリ秒 |
| 言い切った | 文末が助詞の「か」／「ください」で終わる／10 文字以上で「はい」で終わる | 50 ミリ秒 |
| 言い切った（5 秒固定待ち） | 80 文字以上、かつ文末が助詞、かつ直前の文末（終助詞・です・ます・でした・ました・でしょう・ましょう・はい・まあ）から 10 文字以内。上の条件より優先 | 5 秒 |
| 言い切っていない | 上のどれでもない（名詞・動詞の普通の形・つなぎ言葉・助詞で終わる、など） | なし。話し終わりから 4.85 秒で強制開始 |
| 言い切っていない | 文字起こしが空（形態素解析を呼ばない） | 同上。「...。」を送る（バックエンドは無言として扱う） |
| 言い切っていない | 形態素解析の呼び出しが失敗 | 同上 |

- 実測では「言い切った」の 99.4% が句点・疑問符・感嘆符で終わる。品詞の条件が効くのは、音声認識が文末に句点を付けなかったときだけ。
- 文末が助詞のときは、判定の前に「倒置の確認」が入る。50 ミリ秒待って形態素解析を呼び直す、を最大 8 回。呼び直した結果は判定に使っておらず、実際の働きは「約 1.1〜1.4 秒の待ち」。「か」で終わる言い切りも通る。

### 文末の形ごとの判定（例で確かめた）

説明用に作った文を、バックエンドと同じ辞書（MeCab・ipadic）に手元で通し、文末の語の品詞を上の条件に当てはめた（2026-12-21）。実際の発話は使っていない。句点が付かなかった場合の結果。

| 文末の形 | 例（作った文） | 文末の語と品詞 | 判定 |
|---|---|---|---|
| 丁寧な言い切り | 「〜と思います」「〜しました」「〜ないです」 | ます・た・です（助動詞） | 言い切った |
| 普通の形のうち助動詞で終わるもの | 「三年間続けた」「それが理由だ」「わからない」 | た・だ・ない（助動詞） | 言い切った |
| 終助詞 | 「〜ですね」「〜と思いますよ」「〜かな」 | ね・よ・な（終助詞） | 言い切った |
| 「か」「ください」 | 「よろしいですか」「〜してください」 | か（助詞）・ください | 言い切った |
| 接続の助詞 | 「〜と思っていて」「〜なんですけど」「〜だったので」「〜ですが」「〜ですし」 | て・けど・ので・が・し（助詞） | 言い切っていない（倒置の確認を通る） |
| そのほかの助詞 | 「その経験は」「課題を」「〜とか」「〜など」「〜かなと」 | は・を・とか・など・と（助詞） | 言い切っていない（倒置の確認を通る） |
| 動詞の途中の形 | 「〜と考えており」「練習を続け」 | おり・続け（動詞の連用形） | 言い切っていない |
| 動詞・形容詞の普通の形 | 「〜だと思う」「毎日練習している」「〜が難しい」「特にない」 | 思う・いる（動詞）、難しい・ない（形容詞） | 言い切っていない |
| 名詞 | 「私からは以上」「〜という感じ」「大学での研究」 | 以上・感じ・研究（名詞） | 言い切っていない |
| つなぎ言葉・あいづち | 「えっと」「あの」「〜です、え」「まあ」 | フィラー・感動詞 | 言い切っていない |
| 短い返事 | 「はい」「うん」「そうですね」 | 感動詞・フィラー（「そうですね」は 1 語のフィラーになる） | 言い切っていない（「はい」は 10 文字以上の文の終わりなら言い切った） |
| 半角ピリオド | 「以上です.」 | `.`（記号） | 言い切っていない |
| 長い回答のあとの助詞 | 「（80 文字以上）〜と思います。あとは」 | は（助詞）。直前の「ます」から 10 文字以内 | 5 秒固定待ちのあと言い切った |

- 「〜した」「〜だ」「〜ない（打ち消し）」は助動詞なので言い切ったになり、「〜と思う」「〜している」「〜が難しい」は動詞・形容詞なので言い切っていないになる。同じ普通の形でも結果が分かれる。
- 文の頭のつなぎの語（「それで」「なので」）は 1 語の接続詞になり、助詞ではない。倒置の確認も 5 秒固定待ちも通らず、言い切っていないになる。

### 定数と場所

パスは ilink-frontend の `src/components/contents/interview-screen/` から。

| 名前・処理 | 値 | 場所 |
|---|---|---|
| 文末の記号 `END_SYMBOLS` | `。？！?!`（半角ピリオドは無い） | `hooks/use-speech-sufficiency-check.hook.ts:8` |
| 文末から除く文字 | `、` と空白 | 同 `:9, 27-34` |
| 言い切りのあとの待ち `T_end` | 50 ミリ秒 | 同 `:10, 130-133` |
| 倒置の確認 | 上限 750・刻み 50（1 周で 2 回足すので 8 周） | 同 `:42-68`（二重の加算は `:53, 55`。戻り値は常に false で `:78` では使っていない） |
| 言い切りの条件 | 上の表 | 同 `:106-115` |
| 5 秒固定待ちの条件 | 80 文字・10 文字 | 同 `:118-125`（直前の文末の語は `:95`） |
| 5 秒固定待ち | 5000 ミリ秒 | 同 `:134-137` |
| 「言い切っていない」 | — | 同 `:139` |
| 空・失敗は「言い切っていない」 | — | `v2/stt/interview-screen-client.tsx:317, 332-335` |
| 強制開始までの待ち `ENCOURAGING_SILENT_THRESHOLD_MS` | 4850 ミリ秒（話し終わりが起点） | 同 `:84, 400-410` |
| 判定の開始・完了・棄却のログ | `user_speech_check_start` / `user_speech_check_complete(is_sufficient)` / `user_speech_rejected` | 同 `:471, 477, 499` |
| 判定後に応募者が話していたら続きを聞く | — | 同 `:480-492` |
| 強制開始 | 文字起こしが空なら「...。」 | 同 `:503-518` |
| 話し出したらタイマーを全部取り消す | — | 同 `:342-361` |
| 返答を作っている間に話し出したら返答を捨てる | — | 同 `:589-606` |
| AI が話し始めたら録音を止める | — | 同 `:527-541` |
| 判定中のタイマー発火は無視 | — | `hooks/use-enhanced-conversation-state-machine.hook.ts:102` |
| 形態素解析（MeCab） | 終助詞を含む語は「終助詞」、`。?？!！` は「終記号」、ほかは先頭の品詞 | ilink-ai-backend `app/api/v1/tokenize_text.py:37-70` |

### ログに出ているもの

| 知りたいこと | 出ているか |
|---|---|
| 判定の結果 | ○ `user_speech_check_complete` の `is_sufficient` |
| 判定にかかった時間 | ○ `user_speech_check_start` → `complete` |
| どの条件で決まったか（言い切り・5 秒固定待ち・それ以外・空） | × 画面のコンソールにだけ出ている（`hooks/use-speech-sufficiency-check.hook.ts:127`） |
| 文末の品詞・文字数 | × `transcript_length` は型にあるが使っていない（`src/types/vh-dialogue-log.ts:104`） |
| 続きが来たか | ○ 次の `user_speech_start` |
| 強制開始 | ○ `timer_fire(force_end)` → `vh_processing_force_start` |
| AI が話し始めたあとの応募者の声 | × 録音を止める。マイク音量の記録も v2/stt は AI の発話中を分けていない（`v2/stt/hooks/use-speech-to-text.hook.ts:76`） |

## 実測

### 数え方

- `user_speech_check_complete` 1 回を 1 件とする（2 週で 75,558 回・3,489 面接）。
- そのあと、`user_speech_start`（続き）と `vh_speaking_start`（AI の話し始め）のどちらが先かで分ける。
- 「文末が助詞／助詞以外／空」は、判定にかかった時間で分けた（推定）。空は形態素解析を呼ばないので 30 ミリ秒未満、助詞は 8 往復するので 0.7 秒以上、ほかは 1 往復。本文と突き合わせた 843 件で、助詞の組の 94%・空の組の 96% が本文の形と一致した。

### 「言い切っていない」のあと、続きは来たか

![「言い切っていない」と判定されたあと、続きは来たか](assets/judgment-outcome.png)

図の元データは [judgment-outcome.html](assets/judgment-outcome.html)。

| | 回数 | 判定中に続き | 待ちの間に続き | 返答を作る間に続き | 続きが来ないまま AI が話した | その他 |
|---|---|---|---|---|---|---|
| 「言い切っていない」の全部 | 5,493 | 2,187（39.8%） | 2,114（38.5%） | 204（3.7%） | **904（16.5%）** | 84（1.5%） |
| 文末が助詞 | 2,924 | 1,879（64.3%） | 628（21.5%） | 80（2.7%） | 289（9.9%） | 48 |
| 文末が助詞以外 | 2,353 | 308（13.1%） | 1,410（59.9%） | 102（4.3%） | 497（21.1%） | 36 |
| 文字起こしが空 | 216 | 0 | 76（35.2%） | 22（10.2%） | 118（54.6%） | 0 |
| 5 秒固定待ち（判定は「言い切った」） | 422 | 302（71.6%） | — | 19（4.5%） | 99（23.5%） | 2 |
| 比較:「言い切った」の全部 | 70,065 | 1,578（2.3%） | — | 7,255（10.4%） | 61,186（87.3%） | 46 |

- 「言い切っていない」は判定の 7.3%（12/07 の週 5.0%、12/14 の週 8.2%）。そのうち棄却（`user_speech_rejected`）まで進むのは 3,295 回（4.4%）で、残りは判定中に応募者が話し出している。
- 棄却された 3,295 回だけで見ると、待ちの間に続きが来たのは 64%、強制開始は 34%（1,124 回。うち 204 回は返答を作る間に続き）。
- 週による差は小さい（続きが来ないまま AI が話した割合は 16.0% と 16.6%）。
- 904 回は 646 面接に散らばる。3 回以上出た 43 面接で 200 回。

判定の全体から「余計に待った」ターンまでを 1 枚にした図（[README.md](README.md) の結論の図）:

![「言い切っていない」と判定され、余計に待ったターン](assets/excess-wait-breakdown.png)

図の元データは [excess-wait-breakdown.html](assets/excess-wait-breakdown.html)。「余計に待った」は、この資料の「続きが来ないまま AI が話した」904 回のこと。

### 続きは何秒後に来たか

話し終わりの確定（`user_speech_end`）から、続きの話し始め（`user_speech_start`）まで。

| 確定からの秒数 | 「言い切っていない」の全部 | 文末が助詞 | 文末が助詞以外 | 空 | 比較:「言い切った」 |
|---|---|---|---|---|---|
| 0.5 秒以内 | 31.3% | 35.0% | 29.5% | 2.8% | — |
| 1 秒以内 | 47.6% | 53.5% | 44.0% | 7.9% | 7.6% |
| 2 秒以内 | 65.3% | 73.0% | 60.3% | 17.1% | 11.1% |
| 3 秒以内 | 72.4% | 79.8% | 67.4% | 27.3% | 13.9% |
| 4 秒以内 | 76.0% | 83.1% | 71.2% | 32.4% | — |
| 4.85 秒以内 | 78.1% | 85.3% | 73.0% | 35.2% | — |

- 続きの大半は早く来る。続きが来た分のうち 8 割は 2 秒以内、9 割は 3 秒以内。
- 3 秒を過ぎてから 4.85 秒までに来る続きは、判定の 5.7%（312 回）。
- 「言い切った」の列は、AI が話し始めるまでの時間（中央値 4.1 秒）が短いので 3 秒までを載せた。

### 逆方向の誤り（「言い切った」のあとに続きが来た）

| 文字起こしの形（「言い切った」。本文と突き合わせた 50,928 件） | 件数 | 返答を作る間に続きが来た |
|---|---|---|
| 句点などで終わる・1〜9 文字 | 1,258 | 44.0% |
| 句点などで終わる・10〜29 文字 | 4,153 | 23.3% |
| 句点などで終わる・30〜79 文字 | 9,283 | 21.3% |
| 句点などで終わる・80 文字以上 | 35,952 | 7.5% |
| 句点などが無い（品詞で言い切りと判定） | 282 | 66.0% |

- [../02-turn-detection/research.md](../02-turn-detection/research.md) の「確定後の話し直し 14.3%」は、判定の結果を分けない合計。同じ期間（12/14〜12/18）を数え直すと 14.3%（判定中 5.1%・「言い切っていない」のあと 3.1%・返答を作る間 6.1%）で一致した。2 週の合計では 17.7%。
- 「言い切った」のあとに続きが来るのは 12.7%。短い文字起こしほど多い。句点が付いていても、10 文字未満は 4 割強が続く。
- 句点が無いのに言い切りと判定された 282 件は 3 分の 2 が続いている。文末は「で」（「ことで」など）・「や」・「り」・「な」が多い。形態素解析がこれらを助動詞と解析するため（推定）。件数は小さい（判定の 0.5%）。

### どんな文末が「続きが来ないまま AI が話した」を作っているか

強制開始まで進んだターンは、判定した文字起こしがそのままバックエンドに届く。そのログと突き合わせた（照合できたのは 904 回のうち 681 件・74%）。

| 文末の形（正規表現での分類。推定） | 件数 | 割合 |
|---|---|---|
| 助詞・接続の形（は・を・に・て・で・ので・けど など） | 256 | 37.6% |
| ひらがなで終わるその他（「え」「えっと」などのつなぎ言葉を含む） | 118 | 17.3% |
| 漢字で終わる（名詞で止める。「以上」を含む） | 95 | 14.0% |
| 文字起こしが空 | 92 | 13.5% |
| 英数字・記号で終わる（半角ピリオドを含む） | 65 | 9.5% |
| 動詞・形容詞の普通の形（る・う・た・い など） | 41 | 6.0% |
| カタカナで終わる | 12 | 1.8% |
| 句点あり（突き合わせのずれ） | 2 | 0.3% |

| 文字数 | 件数 | 割合 |
|---|---|---|
| 1〜9 文字（空の 92 件を含む） | 132 | 19.4% |
| 10〜29 文字 | 70 | 10.3% |
| 30〜79 文字 | 95 | 14.0% |
| 80 文字以上 | 384 | 56.4% |

文末 1〜3 文字の件数（強制開始まで進んだ 720 件。空と句点ありを除く。集計の単位ごとに 5 件未満は「その他」）:

| 文末 | 件数 |
|---|---|
| 「は」 | 58（うち「ては」12） |
| 「と」 | 49（うち「っと」12） |
| 「え」 | 48（うち「、え」24） |
| 半角ピリオド | 31 |
| 「で」 | 30 |
| 「て」 | 24（うち「して」8） |
| 同じ英字 3 文字 | 22 |
| 「に」 | 21 |
| 「り」 | 20 |
| 「を」「の」「し」「が」 | 14・13・13・13 |
| 「い」 | 12 |
| 「上」 | 11（「以上」11） |
| 「ま」「あ」 | 11・11 |
| その他（5 件未満） | 302 |

分かること:

- 文の途中の形（助詞・接続の形・つなぎ言葉）で止まったターンが 55%。判定が見ている形は「途中」で合っていて、応募者がそこで話をやめた（か、考えていた）。
- 文として終わっているのに「言い切っていない」になった候補は、名詞止め・動詞の普通の形・英数字や半角ピリオド終わりで約 31%（213 件。カタカナ終わり 12 件を含む。README.md は漢字・英数字や記号・普通の形の 3 行だけを足して 201 件・30% としている）。「〜です。以上」で終わる 11 件はその典型。
- 半角ピリオドで終わる 31 件は、文末の記号に半角ピリオドが無いため。
- 80 文字以上が 56%。文の途中に句点がある（一度は文を終えている）ものが 78%。
- 続きが来たターンについては、判定した時点の文字起こしが残らないので、文末の形ごとの「続きが来た割合」は出せない（下の「足すべき計測」）。

### 見つかった不具合

| # | 内容 | 件数（2 週） | 根拠 |
|---|---|---|---|
| 1 | 判定が 4.85 秒より長引いて「言い切っていない」になると、強制開始のタイマーはすでに発火して捨てられており、応募者が話し出すまで面接が進まない | 15 回。うち 10 回は次に話し出すまで 6〜361 秒止まった | 判定中のタイマー発火は無視される（`hooks/use-enhanced-conversation-state-machine.hook.ts:102`）。棄却のあとにタイマーを張り直す処理が無い（`v2/stt/interview-screen-client.tsx:494-501`） |
| 2 | 倒置の確認が形態素解析を最大 8 回呼ぶが、結果を使っていない | 文末が助詞の判定 約 4,400 回（「言い切っていない」2,924・「か」などの言い切り 1,055・5 秒固定待ち 422）。1 回あたり約 1.1〜1.4 秒 | `hooks/use-speech-sufficiency-check.hook.ts:61-62` で呼び直した結果は `:78` で捨てている。判定は最初の文字起こしで行う（`:106-125`） |
| 3 | 半角ピリオドで終わる文字起こしは、必ず「言い切っていない」になる | 強制開始まで進んだもので 31 件以上 | `hooks/use-speech-sufficiency-check.hook.ts:8` |

## 影響とシミュレーション

### 応答時間への影響（実測）

区間は `user_speech_end` → `vh_speaking_start`。AI が話し始めたターン 62,076 件。

| ターンの種類 | 件数 | 割合 | 中央値 | 90% 点 | 10 秒超 |
|---|---|---|---|---|---|
| 通常（言い切った） | 60,188 | 97.0% | 4.08 秒 | 6.19 | 207 |
| 「言い切っていない」→ 続きが来ず強制開始 | 902 | 1.5% | 8.72 秒 | 10.85 | 129（14.3%） |
| 5 秒固定待ち | 99 | 0.2% | 11.25 秒 | 20.76 | 84（85%） |
| 全体 | 62,076 | | 4.10 秒 | 6.50 | 584 |

- 全体の中央値・90% 点はほとんど動かさない（対象が 1.7%）。効くのは 10 秒超: 584 件のうち 129 件（22%）と 84 件（14%）。
- 強制開始のターンは通常より 4.6 秒遅い（中央値 8.72 − 4.08 秒）。確定から 4.85 秒は返答を作らず、通常のターンの判定（約 0.2 秒）がその中に入るため。判定にかかる時間（形態素解析 1 往復、文末が助詞なら 8 往復）は 4.85 秒に足されない。
- 10 秒超に占める割合は、強制開始と 5 秒固定待ちを合わせて 36%（213 / 584 件）。
- 追加の待ちの合計は、強制開始 902 × 4.85 秒 ≒ 73 分、5 秒固定待ち 99 × 5 秒 ≒ 8 分（2 週）。
- 続きが来た 4,505 回にとっては、待ちは必要な時間で、短くすると返答を捨てるか遮ることになる。

### 待ちを変えたときの見込み（シミュレーション）

![「言い切っていない」のあとの待ちを変えたときの見込み](assets/wait-simulation.png)

図の元データは [wait-simulation.html](assets/wait-simulation.html)。

| 確定から返答を作り始めるまで | 続きが来なかった 902 ターンの中央値 | 90% 点 | 10 秒超 | 作り始めた返答を捨てる | 新たに遮る |
|---|---|---|---|---|---|
| 4.85 秒（いま） | 8.72 秒 | 10.85 | 129 | 207（実測は 204） | 0（基準） |
| 4 秒 | 7.87 | 10.00 | 91 | 264 | +32 |
| 3 秒 | 6.87 | 9.00 | 38 | 433 | +61 |
| 2.5 秒 | 6.37 | 8.50 | 28 | 553 | +81 |
| 2 秒 | 5.87 | 8.00 | 21 | 775 | +107 |
| 1.5 秒 | 5.37 | 7.50 | 13 | 1,124 | +139 |
| 1 秒 | 4.87 | 7.00 | 12 | 1,676 | +180 |
| 0 秒（判定をやめる） | 3.87 | 6.00 | 6 | 4,162 | +309 |
| 4.85 秒のまま、待つ間に返答を先に作る | 4.9 | 6.7 | 10 | 2,311 | 0 |

- 仮定: 返答を作り始めてから AI が話し始めるまでは 3.9 秒で固定（実測の中央値）。応募者の話し方は待ちを変えても同じ。
- 「新たに遮る」は、続きが「待ち ＋ 3.9 秒」より後に来たターン。いまは AI が話す前に拾えている分だけを数えた。いまでも AI が話し始めたあとの応募者の声は記録が無く、その分は入っていない。
- 「捨てる」は、返答を作っている間に続きが来て、返答を捨てて聞き直す回数。応募者からは見えにくいが、LLM の費用と、捨てた返答が面接の状態に残りうる既知の問題（[../01-response-prefetch/feasibility.md](../01-response-prefetch/feasibility.md)）に当たる回数が増える。
- 判定をやめる（0 秒）と、返答を捨てる回数が 20 倍になり、新たに遮る回数も最大。判定は残したほうがよい。

文末の種類ごと（3 秒にした場合）:

| 文末 | 短くなるターン | 10 秒超 | 新たに遮る | 短くなるターンあたりの遮り |
|---|---|---|---|---|
| 助詞 | 288 | 44 → 11 | +28 | 10% |
| 助詞以外 | 497 | 83 → 25 | +27 | 5% |
| 空 | 117 | 2 → 2 | +6 | 5% |

- 短くするなら、助詞以外と空を先にするほうが割がよい。

5 秒固定待ち（422 回。続きが来たのは 321 回）:

| 5 秒の代わりに | 待ちの間に拾える続き（302 回のうち） | AI が話した 99 ターンの 10 秒超 |
|---|---|---|
| 5 秒（いま） | 294（確定から 5 秒以内） | 84 |
| 3 秒 | 269 | 42 |
| 2 秒 | 238 | 33 |

- 5 秒固定待ちは、倒置の確認（約 1.2 秒）のあとに 5 秒待つので、確定からは約 6.3 秒。「言い切っていない」の 4.85 秒より長い。

## 対応案

| 優先 | 案 | 変更箇所（ilink-frontend。行番号は `origin/main`） | 効果（2 週の件数） | リスク | 先に足す計測 |
|---|---|---|---|---|---|
| 1 | 判定の中身を操作ログに出す（どの条件で決まったか・文末の品詞・文字数・倒置の確認の回数） | `hooks/use-speech-sufficiency-check.hook.ts:144-167`、`v2/stt/interview-screen-client.tsx:477`、`src/types/vh-dialogue-log.ts:104-105` | 文末の種類ごとの「続きが来た割合」が出せる。下の案 5・6-b の前提 | なし（挙動は変えない） | — |
| 2 | 判定が長引いたあとに面接が止まる不具合を直す。棄却の時点でタイマーが発火済みなら、その場で強制開始する | `v2/stt/interview-screen-client.tsx:400-410, 494-501` | 10〜15 回の停止（6〜361 秒）がなくなる（実測） | 小さい | — |
| 3 | 倒置の確認の 8 往復をやめる | `hooks/use-speech-sufficiency-check.hook.ts:42-68, 78` | 「か」などの言い切り 1,055 回と 5 秒固定待ち 422 回が約 1.1 秒早くなる（推定）。形態素解析の呼び出しが 2 週で約 3 万回減る。通信が遅い面接の判定の長引き（[../04-over-20s/research.md](../04-over-20s/research.md) の E）がなくなる | 「か」で終わる言い切りのうち、確認の間に続きが来ていた 121 回（11.5%）は、返答を作ってから捨てる側に回る。「言い切っていない」側は 4.85 秒の待ちが残るので変わらない | — |
| 4 | 待つ間に返答を先に作る。棄却の時点で返答の生成を始め、4.85 秒までは再生しない。続きが来たら捨てる | `v2/stt/interview-screen-client.tsx:494-518`、再生を保留する口（[../01-response-prefetch/design.md](../01-response-prefetch/design.md) の案 1。捨てるのはいまのリセット） | 902 ターンの中央値 8.7 → 4.9 秒、10 秒超 129 → 10（シミュレーション）。遮りは増えない | 捨てる返答が約 2,100 回増える（LLM の呼び出しの +3.4%）。捨てた返答が状態に残りうる問題の修正が前提 | 返答を捨てた回数（`user_interrupt`。いまも取れる） |
| 5 | 待ちを短くする。文末が助詞以外・空を 3 秒に、5 秒固定待ちも 3 秒に | `v2/stt/interview-screen-client.tsx:84`、`hooks/use-speech-sufficiency-check.hook.ts:134-137` | 全部 3 秒なら 10 秒超 129 → 38、5 秒固定待ちは 84 → 42。助詞以外と空だけなら 85 → 27（シミュレーション） | 新たに遮る +61 回（助詞以外と空だけなら +33）、捨てる返答 +226 回（シミュレーション）。遮った回数は測れていない | 案 1（文末の種類で待ちを変えるため）と、AI の発話中の応募者の声（下） |
| 6-a | **対応する（決定）**: 半角ピリオドを文末の記号に足し、半角ピリオドで終わるときは言い切った扱いにする | `hooks/use-speech-sufficiency-check.hook.ts:8` | 半角ピリオド 31 件以上（実測） | 句点が半角ピリオドになる言語の面接で、文の途中の確定がピリオドで終わる回数は未計測 | — |
| 6-b | 未決: 「以上」などの名詞止めを言い切りにする。逆方向は、句点なしで「で・や・な」などで終わるものを言い切りにしない | `hooks/use-speech-sufficiency-check.hook.ts:106-115` | 「以上」11 件以上（実測）。名詞止め全体は最大 95 件、動詞の普通の形は最大 41 件（推定。続きが来る割合が未計測）。逆方向は約 280〜390 件が待ちに入る | 名詞止め・普通の形を言い切りにすると、文の途中の名詞でも進んでしまう。続きが来る割合が分からないまま広げない | 案 1 |
| 7 | 文字起こしが空のまま確定したターンの扱いを決める（待たずに無言として進む／短く待つ／そのまま） | `v2/stt/interview-screen-client.tsx:317, 503-518` | 216 回。続きが来ないまま AI が話した 118 回（実測） | 空の 45% は続きが来ている（声は出ていて、文字起こしが間に合っていない可能性）。待たないと遮る | 空になる理由（確定結果を待つ 10 秒の上限に当たった回数など）。[../02-turn-detection/design.md](../02-turn-detection/design.md) の計測と同じ |
| 8 | 判定の待ちを、話し終わりの待ち T（[../02-turn-detection/design.md](../02-turn-detection/design.md)）に吸収する。「言い切っていない形なら T を延ばす」とし、設定の置き場を同じにする | `v2/stt/hooks/use-speech-to-text.hook.ts` の待ちの計算（02-turn-detection の PR 2〜3 の後） | 待ちが 1 か所にまとまり、募集ごとに調整できる。効果は案 5 と同じ | 確定の前に形態素解析を呼ぶ形になる（確定結果ごとに 1 往復） | 02-turn-detection の計測 |

- 判定そのものをやめる案は取らない（上のシミュレーション）。
- 案 6-a・6-b についての決定（2026-12-21）:
  - **半角ピリオドで終わるときに「言い切っていない」になるのは誤った判定なので、直す。** 文末の記号 `END_SYMBOLS` に半角ピリオドを足す（案 6-a。下の PR 4）。
  - **助詞・接続の形で終わるターン（「〜と思っていて」「〜なんですけど」「〜だったので」）の判定は変えない。** この形で続きが来なかったのは 9.9%（289 / 2,924）で、9 割は続きを話すので、待つ判定は当たっている。言い切った扱いにすると、続きを話す 9 割を遮るか、返答を捨てることになる。
  - 名詞止め・普通の形・つなぎ言葉・逆方向（句点なしの「で・や・な」）は未決のまま（案 6-b）。案 1 のあとに決める。
  - 助詞・接続の形で終わって続きが来なかったターンの待ちは、判定ではなく案 4（待つ間に返答を先に作る）で縮める。案 5 は助詞を対象にしない。
- 案 4 と案 5 は同じ待ちを縮める別の手段。案 4 は遮りを増やさないが、[../01-response-prefetch/](../01-response-prefetch/README.md) のステップ 1 が要る。案 5 は定数の変更で出せるが遮りが増える。

## 実装の段取り

1 PR は 5 ファイル以下。挙動を変えない PR を先に出す。

| # | PR | 主なファイル（ilink-frontend） | 見える結果 |
|---|---|---|---|
| 1 | 判定の中身を `user_speech_check_complete` に載せる（条件の種類・文末の品詞・文字数・倒置の確認の回数） | `hooks/use-speech-sufficiency-check.hook.ts` とテスト、`v2/stt/interview-screen-client.tsx`、`src/types/vh-dialogue-log.ts` | BigQuery で文末の種類ごとに「続きが来た割合」が出る |
| 2 | 判定が長引いたあとに止まる不具合を直す | `v2/stt/interview-screen-client.tsx`（タイマーの発火済みを覚えて、棄却の時点で強制開始） | 停止がなくなる |
| 3 | 倒置の確認の 8 往復をやめる | `hooks/use-speech-sufficiency-check.hook.ts` とテスト | 文末が助詞の判定が約 0.2 秒になる |
| 4 | 半角ピリオドを文末の記号に足す | `hooks/use-speech-sufficiency-check.hook.ts` とテスト | 半角ピリオド終わりが言い切りになる |
| 5 | AI の発話中の応募者の声を測る。マイク音量の記録を AI の発話中と応募者の番に分ける（スマホ用の画面と同じ形） | `v2/stt/hooks/use-speech-to-text.hook.ts`、`v2/stt/interview-screen-client.tsx` | 強制開始のあとの AI の発話中に声が出ていたかを、通常のターンと比べられる |
| 6 | 待ちの長さを決めた値に変える（案 5）。文末の種類で分ける場合は PR 1 の値を使う | `v2/stt/interview-screen-client.tsx`、`hooks/use-speech-sufficiency-check.hook.ts` とテスト | 10 秒超が減る |
| 7 | 待つ間に返答を先に作る（案 4） | [../01-response-prefetch/roadmap.md](../01-response-prefetch/roadmap.md) のステップ 1 のあとに足す | 続きが来なかったターンが通常のターンと同じ速さになる |

- PR 1〜4 は決めることを待たずに出せる。PR 3 は判定の結果が変わるので、PR 1 を先に入れて前後を比べる。
- PR 4（半角ピリオド）は対応すると決まった（2026-12-21）。ほかの PR を待たずに、単独で先に出せる。ilink-frontend `origin/release/20270107` で確かめたこと:
  - 変更は 1 行。`hooks/use-speech-sufficiency-check.hook.ts:8` の `END_SYMBOLS`（`。？！?!`）に `.` を足す。使っているのは `:107` の 1 か所で、末尾の読点と半角スペースを除いた文字起こし（`:27-34`）の最後の 1 文字と比べる。
  - 影響は文末の 1 文字に限られる。文の途中のピリオドは判定に効かない。足したあとは、ピリオドで終わるときに「。」と同じく待たずに（50 ミリ秒で）言い切った扱いになる。5 秒固定待ちの条件（`:118-125`）は文末の品詞が助詞のときだけなので、変わらない。送る文字起こしも変わらない。
  - テスト: 同じフォルダの `use-speech-sufficiency-check.test.ts` に、文末の記号で言い切った扱いになることを確かめるテストは無い（あるのは、助動詞で終わる文・「か」で終わる文・ほかの助詞で終わる文）。半角ピリオドで終わる文が言い切った扱いになるテストを足す。変更は hook とテストの 2 ファイル。
  - 同じ hook の複製が 3 つある（`interview-screen-mobile/hooks/`・`presentation-screen/hooks/`・`tutorial-screen/hooks/`。どれも `:8` に同じ `END_SYMBOLS`、同じ形のテスト）。共有の hook は `interview-screen` の 5 つの画面（v1/stt・v2/stt・v2/ap・v2/mobile・v2/mobile-ap）が読み込む。共有の hook だけを直すと、この 5 つに効き、複製の 3 つはいまのまま。複製も直すなら hook とテストで 8 ファイルになるので、PR を分ける。
  - 残る確認: 句点が半角ピリオドになる言語の面接で、文の途中の確定がピリオドで終わる回数（未計測。言語は操作ログに無い）。
- 判定の hook は、`origin/main` では 10 の画面、`origin/release/20270107` では 8 の画面から読み込まれている（共有の 1 つと、画面ごとの複製。`git grep -l "use-speech-sufficiency-check.hook'" origin/main -- src`）。共有の hook を変えると v2/stt 以外にも効く。4.85 秒の定数は画面それぞれにあり（`origin/main` で 10）、変えるのは v2/stt だけにする。
- PR 6 は [../02-turn-detection/](../02-turn-detection/README.md) の待ち T と同じ議論なので、一緒に決める。

## KPI の候補

| KPI | 定義 | いま（2 週） | 取り方 |
|---|---|---|---|
| 「言い切っていない」のうち、続きが来ないまま AI が話した割合 | 上の表の「続きが来ないまま AI が話した」÷ 判定の回数 | 16.5%（助詞 9.9%・助詞以外 21.1%・空 54.6%） | 操作ログ（いまも取れる。文末の種類は PR 1 のあと正確になる） |
| 続きが来なかったターンの返答までの時間 | 強制開始のターンの `user_speech_end` → `vh_speaking_start` | 中央値 8.7 秒・90% 点 10.9 秒・10 秒超 129 件 | 操作ログ |
| 判定による追加の待ちの合計 | 強制開始の回数 × 待ち ＋ 5 秒固定待ちの回数 × 5 秒 | 73 分 ＋ 8 分 | 操作ログ |
| 「言い切っていない」の判定の割合 | `is_sufficient=false` ÷ 判定の回数 | 7.3% | 操作ログ |
| 見張る値: 返答を捨てた回数 | `user_interrupt` ÷ `user_speech_end` | 11.7% | 操作ログ |
| 見張る値:「言い切った」のあとに続きが来た割合 | 上の表 | 12.7% | 操作ログ |
| 見張る値: AI の発話中に応募者の声が出ていた割合 | 未定（PR 5 のあと決める） | 未計測 | PR 5 |

## 分からないこと・足すべき計測

| 分からないこと | 理由 | 足す計測 |
|---|---|---|
| 続きが来ないまま AI が話した 904 回のうち、本当に言い終わっていた割合 | AI が話し始めると録音を止める。黙って考えていた・言い直そうとしていた場合と区別できない。16.5% は「誤りの上限」 | PR 5（AI の発話中のマイク音量）。スピーカーの音の回り込みと混ざるので、通常のターンとの差で見る |
| 続きが来た 82% のうち、判定が無くても話し終えていたはずの割合 | 待たされたので話し足した、という場合がありうる。待ちが続きを引き出している分は分けられない | 待ちを変えた前後で、続きが来る割合が変わるかを見る |
| 文末の形ごとの「続きが来た割合」 | 続きが来たターンは、判定した時点の文字起こしが残らない。今回の助詞／助詞以外／空は判定の時間からの推定 | PR 1 |
| 文末の形の件数の正確さ | バックエンドのログとの突き合わせは 74%（利用者 ID と時刻で照合。混み合う時間は同じ番号のリクエストが重なり、照合できない）。12/20 のバックエンドのログは未着 | バックエンドのログに面接 ID を載せる（[../../02-measurement/research/stt-log-linkage.md](../../02-measurement/research/stt-log-linkage.md)） |
| シミュレーションの確かさ | 返答の生成を 3.9 秒で固定。待ちを変えても話し方は同じと仮定 | 値を変えて 1 週間の実測と比べる |
| スマホ用の画面 | `user_speech_end` を出していない | [../../TODO.md](../../TODO.md) の計測対応 |
| 文字起こしが空になる理由 | 画面の分岐がログに無い | 02-turn-detection の PR 1（確定の分岐を `user_speech_end` に載せる） |
| 英語の面接の件数 | 言語が操作ログに無い | PR 1 に言語を足す |

- 12/14 の週が判定の 7 割を占める（締切前のピーク）。
- 時刻は画面の時計。

## 使ったクエリ

BigQuery の使用量は約 17 GB（各クエリの見積もりの上限の合計。1 クエリ最大 4.6 GB）。読み取りだけ。氏名・メール・企業・発話の本文は取っていない（面接 ID はハッシュの先頭 8 桁）。

実行は `bq --project_id=terras-entry-interview-prod query --use_legacy_sql=false "$(cat 共通.sql 個別.sql)"`。

### 共通（イベントの並び）

```sql
WITH
  raw AS (
    SELECT
      jsonPayload.metadata.session_id AS session_id,
      jsonPayload.metadata.event_type AS event_type,
      SAFE_CAST(jsonPayload.metadata.timestamp AS TIMESTAMP) AS client_at,
      jsonPayload.metadata.metadata.timer_name AS timer_name,
      CAST(jsonPayload.metadata.metadata.is_sufficient AS STRING) AS is_sufficient,
      ANY_VALUE(COALESCE(jsonPayload.metadata.user_id, jsonPayload.user_id)) AS user_id,
      MIN(timestamp) AS received_at
    FROM `terras-entry-interview-prod.terras_entry_interview_action_logs.run_googleapis_com_stdout_*`
    WHERE
      _TABLE_SUFFIX BETWEEN '20261205' AND '20261222'
      AND timestamp >= TIMESTAMP('2026-12-06', 'Asia/Tokyo')
      AND timestamp < TIMESTAMP('2026-12-22', 'Asia/Tokyo')
      AND jsonPayload.type = 'user-action'
      AND jsonPayload.action_type = 'vh-dialogue-event'
      AND jsonPayload.metadata.event_type IN ('user_speech_start','user_speech_end','user_speech_check_start','user_speech_check_complete','user_speech_rejected','timer_fire','vh_processing_force_start','vh_processing_start','vh_speaking_start','user_interrupt')
      AND jsonPayload.metadata.session_id IS NOT NULL
      AND NOT REGEXP_CONTAINS(IFNULL(jsonPayload.path, ''), r'/tutorial(/|$)')
    GROUP BY 1,2,3,4,5
  ),
  ev AS (
    SELECT *,
      CASE event_type WHEN 'user_speech_start' THEN 0 WHEN 'user_speech_end' THEN 1 WHEN 'user_speech_check_start' THEN 2
        WHEN 'user_speech_check_complete' THEN 3 WHEN 'user_speech_rejected' THEN 4 WHEN 'timer_fire' THEN 5
        WHEN 'vh_processing_force_start' THEN 6 WHEN 'vh_processing_start' THEN 7 WHEN 'vh_speaking_start' THEN 8 ELSE 9 END AS rk
    FROM raw WHERE client_at IS NOT NULL
      AND DATE(received_at, 'Asia/Tokyo') BETWEEN DATE '2026-12-07' AND DATE '2026-12-20'
  ),
  seq AS (
    SELECT *,
      LAST_VALUE(IF(event_type='user_speech_end', client_at, NULL) IGNORE NULLS) OVER w_prev AS t_end,
      LAST_VALUE(IF(event_type='user_speech_check_start', client_at, NULL) IGNORE NULLS) OVER w_prev AS t_cs,
      LAST_VALUE(IF(event_type='user_speech_start', client_at, NULL) IGNORE NULLS) OVER w_prev AS t_prev_start,
      FIRST_VALUE(IF(event_type='user_speech_start', client_at, NULL) IGNORE NULLS) OVER w_next AS n_start,
      FIRST_VALUE(IF(event_type='user_speech_rejected', client_at, NULL) IGNORE NULLS) OVER w_next AS n_rej,
      FIRST_VALUE(IF(event_type='vh_processing_force_start', client_at, NULL) IGNORE NULLS) OVER w_next AS n_force,
      FIRST_VALUE(IF(event_type='vh_processing_start', client_at, NULL) IGNORE NULLS) OVER w_next AS n_proc,
      FIRST_VALUE(IF(event_type='vh_processing_start', received_at, NULL) IGNORE NULLS) OVER w_next AS n_proc_recv,
      FIRST_VALUE(IF(event_type='vh_speaking_start', client_at, NULL) IGNORE NULLS) OVER w_next AS n_speak
    FROM ev
    WINDOW w_prev AS (PARTITION BY session_id ORDER BY client_at, rk ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
           w_next AS (PARTITION BY session_id ORDER BY client_at, rk ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
  )
```

### 判定ごとの行（時刻の差だけ。0.4 GB）

```sql
SELECT SUBSTR(TO_HEX(SHA256(session_id)),1,8) AS sid, is_sufficient AS suff,
  FORMAT_DATE('%m-%d', DATE_TRUNC(DATE(received_at,'Asia/Tokyo'), WEEK(MONDAY))) AS week,
  UNIX_MILLIS(client_at) AS t_cc,
  TIMESTAMP_DIFF(client_at, t_end, MILLISECOND) AS d_end,           -- 確定 → 判定の完了
  TIMESTAMP_DIFF(client_at, t_cs, MILLISECOND) AS d_cs,             -- 判定にかかった時間
  TIMESTAMP_DIFF(client_at, t_prev_start, MILLISECOND) AS d_prev_start,
  TIMESTAMP_DIFF(n_start, client_at, MILLISECOND) AS n_start,
  TIMESTAMP_DIFF(n_rej, client_at, MILLISECOND) AS n_rej,
  TIMESTAMP_DIFF(n_force, client_at, MILLISECOND) AS n_force,
  TIMESTAMP_DIFF(n_proc, client_at, MILLISECOND) AS n_proc,
  TIMESTAMP_DIFF(n_speak, client_at, MILLISECOND) AS n_speak
FROM seq WHERE event_type='user_speech_check_complete'
```

この行を次の決まりで分けた（手元で集計）。

| 分類 | 決まり |
|---|---|
| 判定中に続き | `d_prev_start < d_end`（確定のあと、判定の完了より前に `user_speech_start`） |
| 棄却 | `suff=false` かつ `n_rej <= 50` |
| 待ちの間に続き | 棄却、かつ `n_start < n_force` かつ `n_start < n_speak` |
| 返答を作る間に続き | 強制開始（または「言い切った」で `n_proc <= 50`）のあと、`n_start < n_speak` |
| 続きが来ないまま AI が話した | 上のどれでもなく、`n_speak` がある |
| 文末の種類（推定） | `d_cs < 30` は空、`30 <= d_cs < 700` は助詞以外、`d_cs >= 700` は助詞。「言い切った」で `5000 <= d_cs < 8000` は 5 秒固定待ち |
| 続きが来た時刻（確定から） | 判定中は `d_end - d_prev_start`、それ以外は `d_end + n_start` |
| 返答までの時間 | `d_end + n_speak`（120 秒以下） |
| シミュレーション | 続きが来た時刻を c、待ちを W として、`c <= W` は拾える、`W < c <= W + 3900` は捨てる、`W + 3900 < c <= 4850 + 3900` は新たに遮る |

### 文末の形（バックエンドのログと突き合わせ。`__A__` / `__B__` を UTC の日付に置き換える。1 回 5 GB 以下になるよう日付を 5 つに分けた）

共通の CTE の後ろにつなげる。本文は出力しない（文字数・分類・文末 1〜3 文字の件数だけ）。

```sql
, far AS (SELECT TIMESTAMP '2100-01-01' AS inf),
turns AS (
  SELECT session_id, user_id, client_at AS t_cc, n_proc_recv AS req_recv,
    TIMESTAMP_DIFF(client_at, t_cs, MILLISECOND) AS check_ms,
    CASE
      WHEN is_sufficient='false' AND TIMESTAMP_DIFF(n_rej, client_at, MILLISECOND) <= 50
           AND n_force < IFNULL(n_start, inf) AND n_force <= IFNULL(n_speak, inf)
        THEN IF(IFNULL(n_start, inf) < IFNULL(n_speak, inf), 'forced_intr', 'forced_spoke')
      WHEN is_sufficient='true' AND TIMESTAMP_DIFF(n_proc, client_at, MILLISECOND) <= 50
           AND NOT IFNULL(t_prev_start > t_end, FALSE)
        THEN IF(IFNULL(n_start, inf) < IFNULL(n_speak, inf), 'suff_intr', 'suff_spoke')
    END AS grp
  FROM seq, far WHERE event_type='user_speech_check_complete'
),
be0 AS (
  SELECT event_timestamp AS ts, JSON_VALUE(json_raw,'$.textPayload') AS tp, JSON_VALUE(json_raw,'$.labels.instanceid') AS inst
  FROM `jsontyper-logging-platform-prod.logging_app.raw_logs`
  WHERE event_timestamp >= '__A__' AND event_timestamp < '__B__'
    AND gcp_pj_id = 'terras-entry-interview-prod' AND service_name = 'api-entry-interview-production'
),
req AS (
  SELECT ts, inst, SAFE_CAST(REGEXP_EXTRACT(tp, r'^interview_response params: (\d+) ') AS INT64) AS idx,
    REGEXP_REPLACE(REGEXP_EXTRACT(tp, r'(?s)^interview_response params: \d+ (.*) \S+ (?:True|False|None)$'), r'[、 ]+$', '') AS txt
  FROM be0 WHERE tp LIKE 'interview_response params: %'
),
resp AS (
  SELECT ts, inst, REGEXP_EXTRACT(tp, r'user_id=([^,\s]+)') AS user_id, SAFE_CAST(REGEXP_EXTRACT(tp, r'request_index=(\d+)') AS INT64) AS idx
  FROM be0 WHERE tp LIKE 'interview_response params response: %'
),
rr AS (
  SELECT p.user_id, q.ts AS req_ts, q.txt
  FROM resp p JOIN req q ON q.inst = p.inst AND q.idx = p.idx AND q.ts BETWEEN TIMESTAMP_SUB(p.ts, INTERVAL 60 SECOND) AND p.ts
  QUALIFY COUNT(*) OVER (PARTITION BY p.inst, p.idx, p.ts, p.user_id) = 1
),
m AS (
  SELECT t.session_id, t.t_cc, t.grp, t.check_ms, r.txt
  FROM turns t JOIN rr r ON r.user_id = t.user_id AND r.req_ts BETWEEN TIMESTAMP_SUB(t.req_recv, INTERVAL 5 SECOND) AND TIMESTAMP_ADD(t.req_recv, INTERVAL 15 SECOND)
  WHERE t.grp IS NOT NULL AND t.req_recv >= '__A__' AND t.req_recv < '__B__'
  QUALIFY ROW_NUMBER() OVER (PARTITION BY t.session_id, t.t_cc ORDER BY ABS(TIMESTAMP_DIFF(r.req_ts, t.req_recv, MILLISECOND))) = 1
),
feat AS (
  SELECT SUBSTR(TO_HEX(SHA256(session_id)),1,8) AS sid, UNIX_MILLIS(t_cc) AS t_cc, grp, check_ms, CHAR_LENGTH(txt) AS len,
    CASE
      WHEN txt IS NULL THEN 'parse_fail'
      WHEN txt IN ('...。', '...', '') THEN 'silent'
      WHEN REGEXP_CONTAINS(txt, r'[。？！?!]$') THEN 'punct'
      WHEN REGEXP_CONTAINS(txt, r'(はい|ええ|うん)$') THEN 'hai'
      WHEN REGEXP_CONTAINS(txt, r'(です|ます|でした|ました|でしょう|ましょう|ません|ください)(けど|が|ので)$') THEN 'desumasu_conj'
      WHEN REGEXP_CONTAINS(txt, r'(です|ます|でした|ました|でしょう|ましょう|ません|ください)(ね|よ|か|な|よね|かね)?$') THEN 'desumasu'
      WHEN REGEXP_CONTAINS(txt, r'(ね|よ|かな)$') THEN 'final_particle'
      WHEN REGEXP_CONTAINS(txt, r'[てで]$') THEN 'te'
      WHEN REGEXP_CONTAINS(txt, r'(ので|から|けど|けれども|けれど|のに|たり|だり|ながら|たら|なら|ば|が|し|と)$') THEN 'conj'
      WHEN REGEXP_CONTAINS(txt, r'(は|を|に|へ|も|の|や|とか|など|って|より|まで|か|な|さ)$') THEN 'particle'
      WHEN REGEXP_CONTAINS(txt, r'[ただ]$') THEN 'ta_da'
      WHEN REGEXP_CONTAINS(txt, r'[るうくすつぬむぶぐ]$') THEN 'plain_verb'
      WHEN REGEXP_CONTAINS(txt, r'い$') THEN 'i_adj'
      WHEN REGEXP_CONTAINS(txt, r'\p{Han}$') THEN 'kanji'
      WHEN REGEXP_CONTAINS(txt, r'[\p{Katakana}ー]$') THEN 'katakana'
      WHEN REGEXP_CONTAINS(txt, r'[0-9A-Za-z０-９Ａ-Ｚａ-ｚ]$') THEN 'alnum'
      WHEN REGEXP_CONTAINS(txt, r'\p{Hiragana}$') THEN 'hiragana_other'
      ELSE 'other' END AS cat,
    REGEXP_CONTAINS(txt, r'[。？！?!]') AS has_inner_punct,
    txt
  FROM m
)
SELECT 'row' AS kind, TO_JSON_STRING(STRUCT(sid, t_cc, grp, check_ms, len, cat, has_inner_punct)) AS payload FROM feat
UNION ALL
SELECT 'tail', TO_JSON_STRING(t) FROM (
  SELECT g, k, IF(n >= 5, tail, 'その他') AS tail, SUM(n) AS n FROM (
    SELECT IF(STARTS_WITH(grp,'forced'), 'forced', grp) AS g, k, RIGHT(txt, k) AS tail, COUNT(*) AS n
    FROM feat, UNNEST([1,2,3]) AS k
    WHERE cat NOT IN ('punct','silent','parse_fail') AND (STARTS_WITH(grp,'forced') OR check_ms < 4500)
    GROUP BY 1,2,3)
  GROUP BY 1,2,3) t
UNION ALL
SELECT 'meta', TO_JSON_STRING(t) FROM (
  SELECT t.grp, COUNT(*) n_turns, COUNTIF(m.t_cc IS NOT NULL) n_matched FROM turns t LEFT JOIN m ON m.session_id=t.session_id AND m.t_cc=t.t_cc
  WHERE t.grp IS NOT NULL AND t.req_recv >= '__A__' AND t.req_recv < '__B__' GROUP BY 1) t
```

- 照合できた割合: 強制開始のあと AI が話した 74%（681 / 920）、返答を作る間に続き 79%、「言い切った」73〜89%。
- 文末 1〜3 文字の「5 件未満はその他」は、分けて実行した日付の単位ごとに掛けている。
