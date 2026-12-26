# 競合調査（調査内容）

調査日: 2026-12-20。

- **事実**: 開いて読んだページに書いてあったこと。出典 URL を付けている。
- **推測**: ページに書いていないことを、こちらで推し量ったもの。必ず「推測」と書いている。
- 社内資料（[../references/](../references/) の 2 本）には競合の記述は無かった。

1 章は競合の AI 面接サービスが何をしているか、2 章は応答を速くする一般的な技術。調べた URL は末尾にすべて載せている。

## 1. 競合の AI 面接サービス

### 1-0. 全体のまとめ

| サービス | 速さの主張（公表値） | 実現方法として書いてあること | 基盤の手がかり |
|---|---|---|---|
| PeopleX AI面接（国内） | 「0秒レスポンス」。注記で「厳密には0秒ではなくコンマ数秒のタイムラグ」 | 話している最中から回答を並行して準備し、話し終えたらすぐ応答。応答時に文脈の整合性を確認。AI面接は「回答を終える」ボタンで話し終わりを明示 | 未公表。自社開発の対話モデル「Conversation AI」。社員ブログで WebSocket 利用・ストリーミング STT（MAI-Transcribe-2）の検証記事あり |
| Mercor（Monty・海外） | 話し終わり→最初の一語まで中央値 約 700ms（本文未読。検索結果の要約から） | Pipecat で全段ストリーミング。STT は常時流す。LLM の最初の 1 文で TTS を開始。ターン判定は smart-turn-v3 | Pipecat＋Daily WebRTC（同上） |
| Apna（インド・ElevenLabs 事例） | 平均 300ms 未満。合成音声の再生開始 約 150〜180ms | 段ごとの予算（入口 30・ASR+NLU 90・ロジック 40・検索 40・TTS 100ms）。ストリーミング TTS。地域ゲートウェイ | ElevenLabs TTS＋Blue Machines のオーケストレーション |
| micro1 Zara（海外） | 数字の公表なし | カスケード型（ストリーミング STT→LLM→TTS）。部品を差し替えて比較 | Google STT/Whisper × GPT-4.1/4o × OpenAI TTS/Cartesia（論文） |
| HireVue AI Interviewer（海外） | 数字の公表なし | 音声で双方向の面接（2026/6 発表） | 未公表（Hireguide の買収が元） |
| Alex（旧 Apriora・海外） | 数字の公表なし | リアルタイム双方向の面接（電話・ビデオ） | 未公表。G2 では「ペースが速すぎる・声が不自然」との声 |
| Maki People（海外・ElevenLabs 事例） | 「低遅延」とだけ | 面接の「ピンポン」に合わせて最適化 | ElevenLabs |
| Instawork（Vapi 事例）／AccioJob（Retell 事例） | 数字なし（「ピーク時も安定した遅延」） | 音声エージェント基盤に乗せている | Vapi／Retell |
| HR-LENS（国内・ヘイジョブ） | 速度の記述なし | 話し終わり後に短い相槌を返し、沈黙を埋める | 未公表 |
| SHaiN（国内） | 速度の記述なし | 相槌（受動的傾聴）。「AIは相手の話を遮らない」 | PKSHA の自然言語処理を搭載 |
| VARIETAS AI面接官／MiAI／Calaris（国内） | 速度の記述なし | 対話型の深掘り | 未公表 |

**数字を公表しているのは海外の Mercor（約 700ms）と Apna（300ms 未満）だけ**。国内で速さを打ち出したのは PeopleX だけで、それも数字は「コンマ数秒」。

---

### 1-1. PeopleX（PeopleX AI面接・AIロープレ・AI面談）

#### 何が速いと言っているか（事実）
- 2026/12/9 発表。「ユーザーが話し終えた後、AIが不自然な間を置くことなく応答する“0秒レスポンス”」。注記（※1）で「厳密には0秒ではなくコンマ数秒のタイムラグが生じますが」、体感ではほとんど間を感じない水準としている。
  出典: [PeopleX ニュース](https://peoplex.jp/news/20261209/)・[PR TIMES](https://prtimes.com/main/html/rd/p/000000337.000139786.html)・[日経（PR 転載）](https://www.nikkei.com/article/DGXZRSP716414_Z01C26A2000000/)
- 秒数は「コンマ数秒」以外の数字を出していない（測り方・中央値・パーセンタイルの記述なし）。

#### どう実現しているか（事実）
- 従来：「ユーザーの発話終了をAIが検知してから回答を生成していた」ため待ち時間があった。
- 新方式：「ユーザーの発話中からAIが並行して回答の準備を進め、ユーザーが話し終えると即時に応答を開始」。「回答時点で文脈の整合性を確認してから応答する」ので会話が噛み合わなくなることはないとしている。
  出典: [日経（PR 転載）](https://www.nikkei.com/article/DGXZRSP716414_Z01C26A2000000/)・[PR TIMES](https://prtimes.com/main/html/rd/p/000000337.000139786.html)
- **AI面接**：「回答を終える」ボタンを新設。応募者が押すまで AI は聞き役に徹する。
- **AIロープレ**：声が止まったかではなく**発言内容から**話すタイミングを判断。AI の発話中に質問・訂正を挟むと、検知して AI は即座に発言を止める（割り込み）。
  出典: [PeopleX ニュース](https://peoplex.jp/news/20261209/)・[PR TIMES](https://prtimes.com/main/html/rd/p/000000337.000139786.html)
- 同時に、同音異義語を文脈（直前の質問・会話の流れ・AI の返答）から判断して表記を決める仕組みを入れた。AI面接 4,000 発話のうち約 7〜8% に 1 か所以上の認識誤り、従来誤記されたとみられる 62 件のうち 56 件（約 9 割）を正しく変換。例「記者を志望しました」→「貴社を志望しました」。提供状況：AI面接は実装済み、AIロープレ・AI面談は近日提供。
- 使っている LLM・STT・TTS・音声基盤の名前は**どこにも書いていない**。会社概要は「独自LLM・MotherAI OS「Athena」搭載の「PeopleXプラットフォーム」」。

#### 基盤の手がかり（事実）
- 2025/9 から自社の対話モデルを「PeopleX Conversation API」として外部提供（ロボット・家電・アプリ向け）。[MONOist](https://monoist.itmedia.co.jp/mn/articles/2509/09/news015.html)
- ロープレ用の対話モデルは自社の「Conversation AI」が土台で、2026/5 に「Model Raccoon」に更新（抑揚・読み間違い軽減）。他社モデル名の記述なし。[PR TIMES](https://prtimes.com/main/html/rd/p/000000246.000139786.html)
- 人事特化 LLM を「自社環境で開発」中（シリーズA 54.5 億円、2026/9）。[THE BRIDGE](https://thebridge.jp/2026/09/peoplex-raises-series-a-to-develop-hr-llm-and-athena)。製品ページでは「人事特化ローカルLLM（Coming soon）」= 未リリース。[AI面接 製品ページ](https://peoplex.jp/ai-interview/)
- サンプル社47ブログ（Zenn）：
  - 音声エージェント入門の翻訳記事（2025/11）で「業務ではWebSocketを使っている」「PeopleXでは音声エージェントのサービスを開発しています」。カスケード型（STT→LLM→TTS）と speech-to-speech 型（OpenAI Realtime 等）を紹介し、後者は「本番利用にはまだ課題が多い」との原文を紹介。[Zenn](https://zenn.dev/peoplex_blog/articles/dc1ccfa43dca98)
  - 2026/10 に Microsoft **MAI-Transcribe-2-Streaming** と ElevenLabs Scribe v2 Realtime の日本語比較。話し終わってから確定結果まで MAI 約 0.22s・ElevenLabs 約 0.33s、最初の途中結果まで MAI 約 0.42s・ElevenLabs 約 1.64s（オフィス環境）。MAI はサーバー側 VAD が無く、クライアントが無音検出して commit を送る必要あり。どちらを本番で使っているかは書いていない。[Zenn](https://zenn.dev/peoplex_blog/articles/38169a03cca959)
- 求人票には技術スタックの記述なし。[HRMOS](https://hrmos.co/pages/peoplex/jobs/00)

#### 推測（いずれも推測）
- **「発話中から並行して回答を準備」＝途中の認識結果（interim）で返答を先に作り始め、話し終わりの確定文と食い違えば作り直す方式**と読める。LiveKit の「preemptive generation」（確定前に LLM を走らせ、文字起こしが変われば取り消す。既定で有効）と同じ発想。「文脈の整合性を確認してから応答」はこの食い違いチェックのことだと思われる。
- **「回答を終える」ボタンで、無音判定と話し直し待ちをまるごと消している**と思われる。押した瞬間に話し終わりが確定するので、無音を待つ時間（当社でいう STT 確定待ち 0.84s＋固定の話し直し待ち 1.0s に当たる部分）が要らない。先に作っておいた返答をすぐ流せば「コンマ数秒」になる。AI面接では「AIが話し終わりを誤判定して遮る」事故も防げる。
- ロープレは「発言内容から話すタイミングを判断」＝意味でのターン判定（OpenAI の semantic_vad、Pipecat smart-turn、LiveKit turn detector の類）。面接だけボタンにしたのは、長く話す・考えながら間を置く場面で誤判定を避けたいからだと思われる。
- 「コンマ数秒」は、返答の最初の音声（TTS の最初の塊）が出るまでの時間と思われる。全文生成→一括合成ではなく、文単位のストリーミング合成か、先に合成済みの音声を流している可能性が高い。
- STT は MAI-Transcribe-2-Streaming を検証しているので、採用候補か採用済みの可能性（確証なし）。WebSocket 利用の記述から、WebRTC 基盤（LiveKit/Daily）ではなく自前の WebSocket 経路の可能性がある（確証なし）。
- speech-to-speech（OpenAI Realtime・Gemini Live）を本番に使っているかは不明。自社ブログが「本番には課題が多い」と紹介していること、同音異義語の文字起こし改善を出していることから、**カスケード型（STT→LLM→TTS）のまま先読みで速くした**と見るのが自然。

---

### 1-2. Mercor（AI 面接官 Monty）

> 本文（https://www.mercor.com/blog/monty-engineering-deep-dive/ ・2026/3）は Cloudflare で 403 になり読めていない。以下は検索エンジンの結果要約に出た内容で、**本文で裏取りしていない**。

#### 何が速いと言っているか（検索結果の要約から）
- 応募者が黙ってから Monty の最初の一語まで**中央値 約 700ms**。内訳：ターン判定（smart-turn-v3・ONNX）中央値 約 150ms＋LLM 最初のトークン 約 350ms＋TTS 最初の音声 約 200ms。

#### どう実現しているか（検索結果の要約から）
- Daily 製のオープンソース音声 AI フレームワーク **Pipecat** で全段ストリーミング。Daily の WebRTC で音声配信・録画。
- STT は常時ストリームで流し続けるので追加の遅延なし。**TTS は LLM の最初の 1 文で開始**し、残りは生成しながら流す。
- 400ms の集約タイムアウトで話し終わりを拾う。応募者のマイクに漏れた Monty 自身の声を繰り返しているだけのターンを LLM の分類器で捨てる。
- 面接ごとにコンテナを分け、ウォームプールで起動遅延 200ms 未満。
- ターン判定は「早すぎると遮る・遅すぎるとラグに感じる」のトレードオフで調整。

#### 補足（事実）
- smart-turn v3 は音声から話し終わりを判定するモデル（約 8MB・CPU で 12ms／安価な AWS で 約 60ms）。**日本語に対応**（自社テストで正解率 96.76%）。Silero 等の VAD と併用。[Daily ブログ](https://www.daily.co/blog/announcing-smart-turn-v3-with-cpu-inference-in-just-12ms/)

#### 推測
- 当社の構成との差は「全文生成→一括合成」ではなく「最初の 1 文で合成開始」と「固定の無音待ちの代わりに話し終わり判定モデル」の 2 点が大きいと思われる。

---

### 1-3. Apna（インドの求職プラットフォーム・ElevenLabs の事例）

#### 何が速いと言っているか（事実）
- 150 万件超の AI 面接・750 万分超の音声で「<300 ms」の平均遅延。各返答の再生開始は「~150–180 ms」。人が「遅れ」ではなく「続いている」と感じる境目が約 300ms だから、と説明。[ElevenLabs ブログ（2025/11/7）](https://elevenlabs.io/blog/apna-interview-agents)

#### どう実現しているか（事実）
- 段ごとの予算：入口（エッジ）30ms／ASR＋NLU 90ms／ワークフロー・人格 40ms／文脈検索・評価 40ms／TTS 再生 100ms ＝ 約 300ms。
- オーケストレーションは Blue Machines。職種×企業ごとに RAG グラフ（約 5 億の小モデル）。ElevenLabs のストリーミング合成。地域ゲートウェイでルーティング。
- LLM の名前は書いていない。割り込みの扱いの記述なし。

#### 推測
- 模擬面接（練習用）であり、深い深掘り生成ではなく「次の質問を選ぶ」寄りの処理だから 300ms に収まっていると思われる（ASR＋NLU で 90ms は大規模 LLM の全文生成では無理）。数字はベンダー（ElevenLabs）の事例記事で、独立した計測ではない。

---

### 1-4. micro1（AI 面接官 Zara）

#### 事実
- micro1 と Stanford 等の論文（2025/8 v2）。Zara は本番運用中のカスケード型：**ストリーミング STT（応募者が話している最中に文字起こし）→ LLM → TTS**。部品は差し替え可能。比較した組み合わせ：Google STT/Whisper × GPT-4.1/GPT-4o/「Groq2」× OpenAI TTS/Cartesia。最も良かったのは Google STT＋GPT-4.1＋Cartesia。STT の影響が最も大きい。レイテンシの数値とターン判定の方式は書いていない。[arXiv 2507.16835v2](https://arxiv.org/html/2507.16835v2)
- 製品ページには音声・速度の記述なし。[micro1 Zara](https://micro1.ai/zara)

#### 推測
- 速さより認識精度（STT）を優先して部品を選んでいる。応答速度の打ち出しは無い。

---

### 1-5. HireVue（AI Interviewer）

#### 事実
- 2026/6/18 発表。音声で「dynamic, two-way voice interviews with every applicant 24/7」。3 月の Hireguide 技術・チーム買収後の最初の製品。モデル名・遅延の記述なし。[HireVue プレスリリース](https://www.hirevue.com/press-release/hirevue-launches-ai-interviewer)
- 英・西・仏・葡の 4 言語で適応的な深掘り。[Greenhouse ブログ（2026/12）](https://www.greenhouse.com/blog/best-ai-interview-agent-software)

---

### 1-6. Alex（旧 Apriora）

#### 事実
- 「real-time two-way interviews」をビデオ・電話・SMS・WhatsApp で。「録画型ではなく会話型」。遅延・割り込み・基盤の記述なし。[alex.com/llms.txt](https://www.alex.com/llms.txt)
- G2 のレビューとして「ペースが急ぎ足・声が不自然」との指摘がある（Greenhouse の記事が引用）。[Greenhouse ブログ](https://www.greenhouse.com/blog/best-ai-interview-agent-software)

#### 推測
- 速さを優先した結果、応募者が「せかされる」と感じている可能性。速さと「待ってくれる感」の両立が論点になる例。

---

### 1-7. その他の海外（音声エージェント基盤の利用例）

#### 事実
- **Maki People**：ElevenLabs が声の土台。「Low-Latency Performance：面接の“ping-pong”に最適化」。数字なし。[ElevenLabs ブログ（2026/2/13）](https://elevenlabs.io/blog/maki-people)
- **Instawork**：時給ワーカーの選考電話を Vapi で自動化（2025 年初に採用、約 30 日で本番）。「ピーク時も安定した遅延」とだけ。数字・部品名なし。[Vapi 事例](https://vapi.ai/blog/case-study-instawork)
- **AccioJob**：試験後に AI が電話して 5〜6 分の追加質問（Retell）。遅延の記述なし。[Retell 事例](https://www.retellai.com/case-study/how-acciojob-saw-a-70-reduction-in-false-positive-assessments-with-retell-ai)
- **Greenhouse Voice AI／HeyMilo／Braintrust AIR／Ribbon／Humanly** 等も音声の AI 面接を出しているが、遅延・基盤の記述はない。HeyMilo は G2 で「質問の飛ばし・遮り」の指摘。Ribbon は「回答タイミングの異常」をフラグにする。[Greenhouse ブログ](https://www.greenhouse.com/blog/best-ai-interview-agent-software)
- **Tenzo／Paradox**：Tenzo は遅延の公表なし（検索のみ、本文未読）。Paradox（Olivia）はチャット・SMS 中心で、音声の AI 面接は見当たらなかった（検索結果のみ）。

---

### 1-8. 国内のその他

#### HR-LENS（ヘイジョブ）（事実）
- 2026/11/1 から全企業に適用。「候補者が話し終えたあと、「ありがとうございます」「承知しました」などの短い相槌を返す」「話し終えてから面接官が話し始めるまでの間を相槌でつなぎ、不自然な沈黙ができにくいように」。速度・技術名の記述なし。通信が切れても途中の質問から再開。[PR TIMES（2026/10/30）](https://prtimes.com/main/html/rd/p/000000003.000186374.html)
- 推測：返答生成の待ちを「相槌」で隠す方式。本当の遅延は縮めずに体感を縮めている。

#### SHaiN（タレントアンドアセスメント）（事実）
- 2025/12/3 の新バージョンで PKSHA Technology の自然言語処理・機械学習モデルを搭載し、「傾聴の3ステップ」に基づく傾聴を強化。受動的傾聴では「なるほど」「はい」などの相づち。「AIは相手の話を遮らない」。発言は「即時にテキスト化」。応答の間・速度の記述なし。スマホで受検、面接は通常 45 分ほど。[JILPT ビジネス・レーバー・トレンド 2026年1・2月号](https://www.jil.go.jp/kokunai/blt/backnumber/2026/01_02/shuzai_01.html)
- 推測：これも相槌で間をつなぐ方向。速さを売りにはしていない。

#### VARIETAS（AI面接官 → TA Team）（事実）
- 2026/6/3 に「TA Team」（5 体の AI エージェント）へ刷新。累計 50 万回超の受検。AI面接官は「対話形式で面接を実施」とだけで、速度・音声・技術の記述なし。[PR TIMES](https://prtimes.com/main/html/rd/p/000000061.000079152.html)

#### MiAI（プロップス）／Calaris Assess／その他（事実）
- MiAI：回答に応じてその場で深掘り質問を生成、アバターと会話。Calaris：双方向の対話型。どちらも速度・技術の記述なし。[ITセレクト 製品一覧](https://www.itmedia.co.jp/itselect/ai-interview-tools/list/)
- 国内で「回答終了ボタン」相当を公表しているのは PeopleX だけだった（検索した範囲）。

---

### 1-9. 競合のやり方の分類（推測）

- 競合が速さを出している手は、大きく 4 つに分かれる。
  1. **話し終わりを早く確定させる**：ボタン（PeopleX AI面接）／意味でのターン判定モデル（Mercor・PeopleX ロープレ）。当社の「STT 確定待ち＋固定 1.0s の話し直し待ち」に当たる。
  2. **話している最中から返答を作る（先読み）**：PeopleX・LiveKit preemptive generation。当社の「Gemini で全文生成 3.1s」を話し終わり前に済ませる。
  3. **全文を待たずに流す（ストリーミング）**：最初の 1 文で TTS 開始（Mercor）、ストリーミング合成（Apna）。当社の「全文生成→一括合成→デコード」に当たる。
  4. **間を相槌で埋める**：HR-LENS・SHaiN。遅延自体は縮まないが体感を縮める。
- 「0秒」をうたえるのは 1＋2 の組み合わせ（ボタンで話し終わりが確定した時点で、返答がもう出来ている）だと思われる。


---

## 2. 応答を速くする技術

### 前提: 当社の段の呼び方

| 段 | 中身 | 今の所要 |
|---|---|---|
| 無音判定 | 応募者が黙ってから「話し終わった」とみなすまで | （別途） |
| ① | Google STT v2 chirp_3（us）の確定待ち | 0.84s |
| ② | 画面側の固定の話し直し待ち | 1.0s |
| ③ | 文末の形で発話が十分かを判定 | 0.19s |
| ④ | Gemini 3.5 Flash-Lite で回答評価＋次の質問を生成（全文そろってから返す） | 3.1s |
| ⑤ | Azure TTS で全文を一括合成 | 0.46s |
| ⑥ | 受け取り・デコード | 0.4s |

---

### 2-0. 基準になる数字（人の会話・業界の目安）

- **【事実】人の会話のターン間隔**: 10 言語のコーパスで、応答の開始位置は平均 +208ms、中央値 +100ms、最頻値 0ms。**日本語は最速で平均 +7ms**、デンマーク語が最遅で +469ms。どの言語もずれは平均から 250ms 以内（Stivers et al., PNAS 2009）。
  - 出典: https://pmc.ncbi.nlm.nih.gov/articles/PMC2705608
- **【事実】カスケード型（STT→LLM→TTS）の遅延の割り当て例（Twilio, 2025-11）**: STT（ターン検出を含む）350ms・LLM の TTFT 375ms・TTS の TTFB 100ms・各サービス間の受け渡し約 10ms。口から耳までのターン間隔は目標 1,115ms・上限 1,400ms。固定の無音閾値は 500ms 前後が既定値だとしている。LLM のストリーミングは必須、ターン検出を攻めすぎるのは後段をきれいに中断できる場合だけにする、とも書いている。
  - 出典: https://www.twilio.com/en-us/blog/developers/best-practices/guide-core-latency-ai-voice-agents
- **【事実】体感の閾値**: LLM で動く VR エージェントの研究では、遅延が 4 秒を超えると体験の質が落ちた。フィラー（つなぎの言葉や仕草）は応答が速く感じられる方向に効き、遅延が大きいほど効果が大きかった（CUI '25）。
  - 出典: https://arxiv.org/abs/2507.22352
- **【事実】外部から実測した比較（スペイン語の電話交渉, 2026-11）**: 内容のある応答が始まるまでの中央値は Pipecat 2,616ms、LiveKit 3,090ms、GPT-Live（OpenAI の音声→音声）2,444.8ms。GPT-Live は相手の発話の 800ms 後に話し始め、残り約 1,367ms は OpenAI との音声の往復だった。ツール呼び出しはどの構成でも 0.9〜1.1s 足した。既定設定の Pipecat/LiveKit は相槌（「ok」）をターンの終わりとして扱いがちだった。
  - 出典: https://arxiv.org/abs/2611.19118
- **【推測】** 当社の約 6 秒は、業界の目標（1.1〜1.4s）の 4〜5 倍。日本語は人どうしの間が特に短いので、遅れが目立ちやすい。

---

### 2-1. ターン検出（話し終わり判定）

#### 2-1-1. VAD の無音閾値（固定の時間待ち）
- **何か**: 一定時間の無音が続いたら話し終わりとみなす方式。今の②（固定 1.0s）がこれに当たる。
- **【事実】**
  - LiveKit の既定: `min_delay` 0.5s / `max_delay` 3.0s。VAD モードで実際に待つ時間は `max(VAD の無音, min_delay)`。マルチモーダルのターン検出器を使うと既定は 0.3s / 2.5s に下がる（https://docs.livekit.io/reference/agents/turn-handling-options/ ・ https://docs.livekit.io/agents/logic/turns/tuning/）。
  - Gemini Live の自動 VAD: `silenceDurationMs` はサーバー既定が約 800ms、推奨は 500〜800ms。短すぎると発話が分割され、長すぎると遅れる（https://aistudio.google.com/docs/live-api/capabilities）。
  - OpenAI Realtime の `server_vad` は `threshold`・`prefix_padding_ms`・`silence_duration_ms` を設定できる。ドキュメントの例は 0.5 / 300 / 500 だが、既定値とは書かれていない（https://developers.openai.com/api/docs/guides/realtime-vad）。
- **効く段**: 無音判定・②。
- **リスク**: 縮めるほど、考えながら話す応募者を途中で切ってしまう。面接は一回の発話が長く、考え込む間も入る。

#### 2-1-2. 意味的ターン検出（文脈・音調で「言い終えたか」を推定）

| 方式 | 中身 | 公表値・事実 | 日本語 |
|---|---|---|---|
| **LiveKit turn detector** | 現行はマルチモーダル版（v1 / v1-mini）。直前の AI の発話と、ユーザー音声の抑揚・ピッチ・リズムから終わりを推定する。テキスト版は非推奨で SDK 2.0 で削除予定 | テキスト版は 396MB・CPU で 1 ターン 50〜160ms。日本語の TPR 99.3%・TNR 88.80%。v1-mini は 1 インスタンス約 310〜340MB。推論が約 1 秒を超えるとターンを確定する。マルチモーダル版の精度の数値は無し（eot-bench へのリンクのみ） | ○（マルチモーダル版の 14 言語に日本語を含む） |
| **Pipecat Smart Turn v3（現行 v3.2）** | Whisper Tiny ベース・約 8M パラメータの音声モデル。VAD が無音を検出したときだけ、そのターンの音声全体（最大 8 秒）に対して走らせる | CPU 版は int8 で約 8MB。CPU で 12ms（c7a.2xlarge で 12.6ms、t3.medium で 94.8ms）、GPU で 3.3〜6.6ms。Pipecat Cloud の標準インスタンスで約 65ms。**日本語は正解率 96.76%（偽陽性 2.04%・偽陰性 1.20%、834 サンプル）**。OSS・ローカル実行 | ○（23 言語） |
| **Deepgram Flux** | STT モデル自体が話し終わりを判定する。`EagerEndOfTurn`（早めの合図）→ `TurnResumed`（続けて話した）→ `EndOfTurn`（確定）の 3 イベント | ターン終わりの検出は約 260ms。`eot_threshold` の既定 0.7、`eot_timeout_ms` の既定 5000。Eager を使うと LLM 呼び出しが 50〜70% 増えると明記 | ○ `flux-general-multi`（2026-04-29 GA の 10 言語に `ja` を含む） |
| **AssemblyAI Universal-Streaming / Universal-3.x** | 無音だけでは区切らず、間ができたら書き起こしを読んで言い終えたかを判断する。番号の途中などはターンを開いたままにする | `min_turn_silence` / `max_turn_silence` の既定: min_latency 128/640ms、balanced 128/1280ms、max_accuracy 512/1280ms。番号を考慮した区切りで 90 パーセンタイルが 0.83→1.64s に延びた（中央値は不変） | △ 確認したページに日本語の明記なし（別ページで言語の記述が食い違っている） |
| **OpenAI Realtime `semantic_vad`** | 言い終えた確率を分類器が出し、低ければタイムアウトまで待つ。`eagerness`: low / medium / high / auto（auto = medium） | eagerness ごとの最大待ち時間は公式ドキュメントに数値なし（「low 8s / medium 4s / high 2s」は確認できなかった） | 不明 |
| **Gemini Live の自動 VAD** | `startOfSpeechSensitivity` / `endOfSpeechSensitivity` / `prefixPaddingMs` / `silenceDurationMs`。VAD をオフにして、クライアントから `activityStart` / `activityEnd` を送ることもできる。開始はサーバー VAD、終了は手元の VAD で `audioStreamEnd` を送る「ハイブリッド」構成も記載 | 無音の既定は約 800ms | ○（ネイティブ音声モデルは 70 以上の言語） |
| **VAP（Voice Activity Projection, 京大 井上ら）** | 2 話者のステレオ音声から、この先の発話の有無を連続的に予測する | CPU でリアルタイムに動く（2024-01）。英・中・日の 3 言語で学習した多言語モデルは各単言語モデルと同等。単言語モデルは他言語に移らない（LREC-COLING 2024） | ○（研究段階） |

- 出典: https://docs.livekit.io/agents/build/turns/turn-detector/ ・ https://github.com/pipecat-ai/smart-turn ・ https://www.daily.co/blog/announcing-smart-turn-v3-with-cpu-inference-in-just-12ms/ ・ https://developers.deepgram.com/docs/flux/quickstart ・ https://deepgram.com/learn/introducing-flux-multilingual ・ https://www.assemblyai.com/docs/speech-to-text/universal-streaming/turn-detection ・ https://www.assemblyai.com/docs/voice-agents/best-practices ・ https://developers.openai.com/api/docs/guides/realtime-vad ・ https://aistudio.google.com/docs/live-api/capabilities ・ https://arxiv.org/abs/2403.06487 ・ https://arxiv.org/abs/2401.04868
- **効く段**: 無音判定・②・③。②（固定 1.0s）と③（文末判定 0.19s）を「音声ベースのターン検出（数十 ms）＋短い最小待ち（0.3s 前後）」に置き換える形になる。
- **【推測】** 日本語の数値が公表されているのは Smart Turn v3（96.76%）と LiveKit テキスト版（TPR 99.3% / TNR 88.8%）。Smart Turn は 8MB でローカル実行できるので、画面側（ブラウザで ONNX を動かす）にもサーバー側にも置ける。ただし学習データは一般の会話なので、面接の長い回答の途中の間で誤って確定しないかは自前データで確かめる必要がある。
- **リスク**: 誤って確定すると割り込みになる（面接では印象が悪い）。PeopleX が AI 面接では「回答を終える」ボタンを併用し、意味での判断は AI ロープレ側に使っていることから、面接では誤確定を嫌っていると読める（【推測】）。

#### 2-1-3. Google STT v2（chirp_3）の終わり検出と確定遅延 — 今の①
- **【事実】**
  - `StreamingRecognitionFeatures` には `enable_voice_activity_events`（音声区間イベントを返す）・`interim_results`（途中経過）・`voice_activity_timeout`（最後の音声イベントから一定時間でストリームを閉じる。音声区間イベントの有効化が必要）・`endpointing_sensitivity` がある（https://docs.cloud.google.com/python/docs/reference/speech/latest/google.cloud.speech_v2.types.StreamingRecognitionFeatures）。
  - `endpointing_sensitivity`: STANDARD（既定。短い無音を待って精度を上げるため確定が遅れる）/ SHORT（単文向けに待ちを縮める）/ SUPERSHORT（最低遅延。「発話の終わりを検出したら即確定」）。遅延を縮めるほど、話の途中の短い間で切れたり、発話が断片に分かれたりする（https://docs.cloud.google.com/speech-to-text/docs/models/chirp-3 ・ https://docs.cloud.google.com/python/docs/reference/speech/latest/google.cloud.speech_v2.types.StreamingRecognitionFeatures.EndpointingSensitivity）。
  - レスポンスの `results` には `is_final=true`（確定した部分）が 0〜1 個と、`is_final=false` の途中経過が並ぶ。`stability` は途中経過の変わりにくさ。`speech_event_offset` はイベントの時刻（https://docs.cloud.google.com/python/docs/reference/speech/latest/google.cloud.speech_v2.types.StreamingRecognizeResponse）。
  - chirp_3 は `StreamingRecognize` に対応し、global では使えず地域エンドポイントが必要。ja-JP の chirp_3 は対応言語表で **us と eu** に行があり、asia-southeast1 は chirp / chirp_2 のみ。asia-northeast1 の行は見当たらなかった（https://docs.cloud.google.com/speech-to-text/docs/speech-to-text-supported-languages）。
  - 確定遅延の具体的な ms はどの公式ページにも書かれていない。
- **効く段**: ①（SHORT / SUPERSHORT で確定待ちが縮む見込み）。途中経過は先読み（2-2）の入力になる。
- **【推測】** 今の 0.84s は STANDARD の無音待ちを含んでいる可能性が高い。SHORT にすると発話が細切れで確定するが、当社は②・③で後からつなぐので許容できるかもしれない。us リージョンなので日本からの往復も乗る（数値は未測定）。
- **リスク**: 断片化で③の判定が増える。SUPERSHORT は「一語の返事や短いコマンド向け」とされている。

---

### 2-2. 先読み・投機的生成（話し終わりの確定前に返答を作り、外れたら捨てる）

- **何か**: STT の確定文（または途中経過）が出た時点で LLM を走らせ、ターンが確定したらそのまま使う。続けて話されたら捨てて作り直す。01-kpi-definition の理想像と同じ形。
- **【事実】LiveKit Agents `preemptive_generation`**
  - 既定で有効。ターン確定の前、**final transcript が届いた時点**で LLM を走らせる。既定では TTS は待ち、`preemptive_tts=True` で TTS も先に走らせる（最も速いが、捨てたときの無駄が大きい）。
  - `on_user_turn_completed` でチャット文脈やツールが変わったら、先読み分を捨てて作り直す。
  - 既定値: `max_speech_duration` 10.0s（これより長い発話は先読みしない）、`max_retries` 3（1 ターンあたりの試行回数の上限）。
  - 「必ず遅延が減るとは限らない」ので計測で確かめるよう明記。長い発話（口述・語り）では捨てる確率が上がるので無効化を検討、とある。
  - 先読みと本番で LLM 呼び出しが 2 回とも課金された報告（issue #4219）に対し、メンテナー側は「完了した LLM リクエストは取り消せない」仕様だと回答して close。
  - 出典: https://docs.livekit.io/agents/logic/turns/tuning/ ・ https://docs.livekit.io/agents/build/speech/ ・ https://docs.livekit.io/reference/agents/turn-handling-options/ ・ https://github.com/livekit/agents/issues/4219
- **【事実】Deepgram Flux の Eager End-of-Turn**
  - `EagerEndOfTurn` で中程度の確信度の書き起こしを LLM に送って下書きを始め、`TurnResumed` で捨て、`EndOfTurn` で出す。最終の書き起こしは eager 時点のものと一致する。
  - 効果は「数百 ms」、複雑な LLM 構成では最後の 100〜200ms を削る程度。LLM 呼び出しは 50〜70% 増える。費用対策として、下書きは小さいモデルで作り、`EndOfTurn` で本番モデルを呼ぶ案が書かれている。
  - 出典: https://developers.deepgram.com/docs/flux/voice-agent-eager-eot
- **【事実】PeopleX（競合）**: 話している最中から返答を準備し、話し終えたら会話の流れに合うか確かめてから話す。AI 面接では「回答を終える」ボタンで聞き役を終える。「0秒レスポンス」と表現しているが、注記でコンマ数秒のずれがあると書いている（https://peoplex.jp/news/20261209/）。
- **効く段**: ④（3.1s）を、無音判定＋①〜③の待ちの裏に隠せる。`preemptive_tts` 相当まで進めれば⑤も隠せる。
- **【推測】**
  - 面接の回答は長いので、LiveKit の既定（10 秒超は先読みしない）のままだと大半の回答で効かない。当社は「話し直し待ち 1.0s の間に一度作っておく」形（無音を検出した時点で 1 回だけ走らせる）が合っていそう。そうすれば試行は 1 ターン 1〜2 回に収まる。
  - ④は回答の評価も兼ねているので、評価と次の質問を分けて、次の質問（声にする部分）だけを先読みする設計も考えられる。
- **リスク**: 費用（Deepgram は呼び出し +50〜70% と明記）。話し直されたときに捨てる処理（LLM・TTS・再生キューの取り消し）が必要。LLM の取り消しが課金を止めない点は LiveKit issue で確認済み。

---

### 2-3. ストリーミング（LLM トークン→文単位で TTS→少しずつ再生）

- **何か**: LLM の出力をトークンで受け取り、文（句）がそろったら TTS に渡し、音声チャンクを受け取りしだい再生する。「全部そろってから」をやめる。
- **【事実】LLM（Gemini 3.5 Flash-Lite）**
  - Artificial Analysis の測定: 最初の回答トークンまで 4.47s（思考時間を含む。Google の API）、出力速度 323 token/s。価格は入力 $0.30 / 出力 $2.50（100 万トークンあたり）、キャッシュ 90% 割引。リリースは 2026-07-21（https://artificialanalysis.ai/models/gemini-3-5-flash-lite）。
  - Gemini 3.5 Flash-Lite の thinking は既定で `minimal`（ほぼ思考なし・最低遅延）。完全オフはない。レイテンシを下げるには `max_output_tokens` を絞るより `thinking_level` を下げるよう推奨（https://aistudio.google.com/docs/thinking）。
  - 【推測】AA の 4.47s は長い入力の負荷での値。当社の 3.1s は「全文を返すまで」の時間なので、ストリーミングにすれば最初の 1 文はこれより早く出せる見込み（未計測）。
- **【事実】文単位の切り出し（Pipecat）**: TTS は既定で LLM トークンを文にまとめてから合成する（`TextAggregationMode.SENTENCE`）。文の区切りの判定は TTS の `language` 設定に従い、既定は英語。`TOKEN` モードはトークンをそのまま送るので速いが、文の文脈を失う。WebSocket の TTS が最も低遅延、HTTP の TTS（Azure・Google 等）はときどき遅延が跳ねる、と書いている（https://docs.pipecat.ai/guides/learn/text-to-speech）。
- **【事実】Azure TTS**
  - 遅延の指標は「first byte latency」（合成開始から最初の音声チャンクまで。文の長さに依存しない）と「finish latency」（全音声まで。文が長いほど伸びる）。
  - 低遅延化の推奨: ① 出力のストリーミング（最初のチャンクで再生を始める）、② 事前接続と `SpeechSynthesizer` の使い回し（WebSocket の TCP / TLS / upgrade を省く。「ユーザーが話し始めたら接続しておく」例がある）、③ 圧縮形式での転送（PCM 384kbps に対し MP3 48kbps など）、④ **入力テキストのストリーミング**（websocket v2 エンドポイント、`TextStream` で LLM の出力を逐次書き込む。SSML 非対応）。
  - 具体的な ms の公称値はない。
  - 出典: https://learn.microsoft.com/en-us/azure/ai-services/speech-service/how-to-lower-speech-synthesis-latency
- **【事実】ElevenLabs Flash v2.5**: 「75ms＋アプリとネットワークの遅延」で生成。v2.5 は日本語を含む 32 言語（2024-12-18）。ネットワークの往復は公衆網で 20〜200ms、再生側のバッファは 500ms が一般的、とある（https://elevenlabs.io/blog/meet-flash ・ https://elevenlabs.io/docs/eleven-api/concepts/latency）。
- **【事実】Gemini TTS**: 公式の初音までの時間の数値は見つからなかった。フォーラムでは Gemini 3.8 Flash-Lite TTS で約 2.1〜2.4s、Flash TTS で約 2.2〜2.7s（無料枠キー、2〜5 秒の短文）。返信では「有料枠は推論速度ではなくレート上限を上げるもの」で約 2s は想定内、リアルタイム用途には Live API を勧めている（https://discuss.ai.google.dev/t/gemini-3-8-flash-lite-tts-time-to-first-audio-for-live-phone-agents/198477）。
- **効く段**: ④（全文待ち→最初の 1 文で後段へ渡す）・⑤（全文一括→first byte）・⑥（全体のデコード→チャンク再生）。
- **【推測】** ⑤＋⑥（0.86s）は、ストリーミングと事前接続で「最初の 1 文の first byte＋往復 1 回」まで縮む余地が大きい。Gemini TTS は 2s 前後の報告があり、低遅延用途には向かない。
- **リスク**: 文の途中で区切ると日本語の抑揚が崩れる（Pipecat の文区切りは既定が英語なので、日本語の句点・読点の扱いを確かめる必要がある）。④の出力が「評価＋質問」の構造化データなら、声にする部分だけを先に流せる形にする必要がある。

---

### 2-4. フィラー・相槌でつなぐ

- **何か**: 本番の返答が間に合わないとき、「なるほど」「ありがとうございます」などを先に鳴らして無音を埋める。
- **【事実】Agora「Talking while waiting」**: `response_wait_ms`（既定 1500ms、範囲 100〜10000ms）を過ぎても本番の返答が出ないときだけ、フィラーを 1 ターンに 1 回まで鳴らす。本番の LLM リクエストは取り消さない。固定フレーズ（既定）と、直近の会話から生成するフレーズ（生成が間に合わなければ固定フレーズ）がある。先読みのターンではフィラーを鳴らさない（https://docs.agora.io/en/ai/build/shape-the-conversation/filler-words）。
- **【事実】LiveKit**: `session.say()` に合成済みの音声を渡せば TTS を飛ばせる（https://docs.livekit.io/agents/build/speech/）。
- **【事実】研究**: VR の LLM エージェントでは、フィラーで応答が速く感じられ、遅延が大きいほど効果が大きかった（https://arxiv.org/abs/2507.22352）。ConvFill（2025-11）は、端末上の小さな「talker」モデルがすぐに文脈に沿った応答を始め、裏で大きな「reasoner」の出力を取り込む方式。最前線モデルとの精度差は 6.3% 以内、n=18 のユーザー調査で有意に「反応が速い」と評価された（https://arxiv.org/abs/2511.07397）。
- **【事実】日本語の相槌**: J-Moshi のプレスリリースは、相槌（「そうですね」「なるほど」）は英語より日本語で多く、話しながら聞けない従来の AI には難しいと説明している（https://www.eurekalert.org/news-releases/1091207）。
- **効く段**: 体感の無音（最初の音が鳴るまで）。④〜⑥の実時間は変わらない。
- **【推測】** 面接では、固定のフィラー音声（事前に合成してキャッシュ）をターン確定直後に鳴らすだけで、最初の音までを数百 ms にできる。ただし毎回「なるほど」だと機械的に聞こえ、評価に関わる場面での相槌は肯定と受け取られる恐れがある。中立的な言葉（「ありがとうございます」等）を数種類用意して入れ替えるのが無難。
- **リスク**: 話し直されたときにフィラーが割り込みになる。フィラーと本番の返答の文がつながらない。

---

### 2-5. 音声→音声モデルとカスケード型の比較

- **【事実】Moshi（Kyutai, 2024-09）**: 自分と相手の音声を並行したストリームとして扱う全二重モデル。話者交代の区切りがなく、重なり・割り込み・相槌を扱える。遅延は理論値 160ms・実測 200ms。テキストトークンを先に予測する「inner monologue」で言語の質を上げている（https://arxiv.org/abs/2410.00037）。
- **【事実】J-Moshi（名古屋大 東中研, 2025-06 / Interspeech 2025）**: Moshi を日本語に適応した、初めての公開日本語全二重モデル。日本語の対話音声 約 6.7〜6.9 万時間で事前学習し、ステレオ対話 344 時間で微調整。日本語のベースラインより自然さ・有意味さで上回る。プレスリリースでは、実用には人の補助が必要で、水族館での実証ではオペレーターが代わる場面があったとしている（https://arxiv.org/abs/2506.02979 ・ https://www.eurekalert.org/news-releases/1091207）。
- **【事実】OpenAI gpt-realtime（2025-08-28）**: 1 つのモデルで音声を直接処理・生成するので遅延が減る、と説明（ms の数値なし）。Big Bench Audio 82.8%、MultiChallenge audio（指示追従）30.5%。音声 100 万トークンあたり入力 $32（キャッシュ $0.40）・出力 $64。非同期の関数呼び出し・SIP・リモート MCP・再利用できるプロンプトに対応。英数字の聞き取りが日本語などで改善（https://openai.com/index/introducing-gpt-realtime/）。開発者向けメモには、温度は GA 版で指定できずプロンプトで制御する、28,672 トークンを超えると古い発話から落とす、などがある（https://developers.openai.com/blog/realtime-api）。
- **【事実】Gemini Live**: ネイティブ音声モデル（gemini-live-1・gemini-4-live 等）は日本語を含む 70 以上の言語。割り込みを検出すると生成中の出力を捨て、`interrupted` を通知する。`thinkingLevel` で思考量を調整できる（https://aistudio.google.com/docs/live-api/capabilities）。
- **【事実】初音までの時間（Artificial Analysis の音声→音声ランキング, 2026-11 時点）**: Gemini 4 Live（High）0.41s、Gemini Live 1（High）0.55s、Gemini Live Duplex 1 0.58s、Gemini 3.8 Live 1.18s、GPT-Realtime-1.5 0.81s、GPT Realtime（2025-08）0.98s、GPT-Realtime-2（High）1.14s など（https://artificialanalysis.ai/speech-to-speech）。
- **【事実】実測の比較**: 2026-11 の論文では、GPT-Live とカスケード型（Pipecat）の差は 171.2ms で、信頼区間が 0 を含む（有意差なし）。音声→音声の主な遅れは事業者との音声の往復だった（https://arxiv.org/abs/2611.19118）。
- **効く段**: ①〜⑥をまとめて置き換える。
- **【推測】制御しやすさ**:
  - 当社の④は「回答の評価（企業別の評価軸 YAML）＋次の質問の生成」で、評価の結果を DB に残す。音声→音声モデルは声で返すことが主目的で、評価の構造化出力・プロンプトの版管理（config.vN）・企業別のカスタムを今のまま載せるのは難しい。評価は別に裏でテキスト LLM を回す二重構成になりやすい。
  - 面接官の声（Azure の固定の声・企業別の挨拶 wav）との整合も崩れる。
  - 現実的なのはカスケード型を残し、2-1〜2-4（ターン検出・先読み・ストリーミング・フィラー）で詰める方向。全二重（J-Moshi 等）は研究段階。
- **リスク**: 費用（音声トークンの単価が高い）、ブラックボックス化（評価の根拠を説明しにくい）、ベンダー固定。

---

### 2-6. 公表されている遅延の数字（まとめ）

| 項目 | 数字 | 出典 |
|---|---|---|
| 人の会話のターン間隔 | 平均 +208ms・中央値 +100ms・最頻値 0ms。日本語は平均 +7ms | Stivers 2009（PMC2705608） |
| カスケード型の目標（口から耳） | 1,115ms（上限 1,400ms） | Twilio 2025-11 |
| LLM の TTFT の目標 | 375ms（上限 750ms） | Twilio 2025-11 |
| TTS の TTFB の目標 | 100ms（上限 250ms） | Twilio 2025-11 |
| 体験が落ちる遅延 | 4 秒超 | arXiv 2507.22352 |
| Deepgram Flux のターン終わり検出 | 約 260ms | Deepgram docs |
| Smart Turn v3 の推論 | CPU 12ms〜94.8ms / GPU 3.3〜6.6ms | Daily blog |
| LiveKit ターン検出（テキスト版）の推論 | 50〜160ms | LiveKit docs |
| LiveKit の endpointing 既定 | 0.5〜3.0s（マルチモーダル検出器なら 0.3〜2.5s） | LiveKit docs |
| Gemini Live の無音既定 | 約 800ms | Gemini Live docs |
| AssemblyAI の無音（balanced） | 128ms〜1,280ms | AssemblyAI docs |
| Gemini 3.5 Flash-Lite | 最初の回答トークン 4.47s・323 token/s | Artificial Analysis |
| ElevenLabs Flash | 75ms＋ネットワーク | ElevenLabs blog |
| Gemini TTS（Flash-Lite） | 初音 2.1〜2.4s（フォーラムの報告。非公式） | Google AI forum |
| Moshi | 理論値 160ms・実測 200ms | arXiv 2410.00037 |
| 音声→音声の初音 | 0.41s（Gemini 4 Live）〜1.49s（GPT-4o Realtime 2024-12） | Artificial Analysis |
| 外部実測（電話・スペイン語） | Pipecat 2.6s / LiveKit 3.1s / GPT-Live 2.4s（中央値） | arXiv 2611.19118 |

---

### 2-7. 段ごとの効き方まとめ（【推測】）

| 段 | 効く技術 | 期待 |
|---|---|---|
| 無音判定・② | 音声ベースのターン検出（Smart Turn・LiveKit）＋短い最小待ち。面接では「回答を終える」ボタンを併用 | 1.0s の固定待ち → 0.3s 前後＋推論数十 ms |
| ① | `endpointing_sensitivity` SHORT。途中経過を先読みに使う | 0.84s から短縮（値は要計測） |
| ③ | ターン検出モデルに統合、または先読みと並行 | 0.19s を裏に隠す |
| ④ | 先読み（無音検出時に開始）＋ストリーミング＋ thinking minimal を確認 | 3.1s の大部分を待ちの裏に隠す |
| ⑤ | Azure のテキストストリーミング（websocket v2）・事前接続・使い回し・先読み TTS | 全文一括 → 最初の 1 文の first byte |
| ⑥ | チャンク再生・圧縮形式 | 全体のデコード待ちをなくす |
| 体感 | 合成済みのフィラーをターン確定直後に鳴らす | 最初の音までを数百 ms に |

---

## 調べた URL の一覧

実際に開いて読んだもの。

### 競合の AI 面接サービス

- [AI対話モデルのアップデート（0秒レスポンス）](https://peoplex.jp/news/20261209/)（PeopleX・2026/12/9・0秒レスポンスの仕組み、回答を終えるボタン、同音異義語の数字）
- [PeopleX、新AI対話モデルで“0秒レスポンス”と同音異義語の正しい認識を実現](https://prtimes.com/main/html/rd/p/000000337.000139786.html)（PR TIMES・2026/12/9 09:00・上と同内容。注記「コンマ数秒」、モデル名なし）
- [PeopleX、対話型AIサービスのAI対話モデルのアップデートを実施](https://www.nikkei.com/article/DGXZRSP716414_Z01C26A2000000/)（日本経済新聞 PR 転載・2026/12/9・「発話中から並行して回答の準備」「回答時点で文脈の整合性を確認」の原文）
- [【ニュース】PeopleXが新AI対話モデル発表 0秒応答と高精度化](https://note.com/natty_toucan386/n/n0e9d15f85c6b)（note 個人・2026/12/9・発表の要約。独自の技術情報なし）
- [PeopleX AI面接 製品ページ](https://peoplex.jp/ai-interview/)（PeopleX・日付なし・「人事特化ローカルLLM（Coming soon）」、速度の記述なし）
- [PeopleX AIロープレ 親密度機能](https://peoplex.jp/news/20261210)（PeopleX・2026/12/10・速度・割り込みの記述なし）
- [「PeopleX AIロープレ」、AI対話モデルを「Model Raccoon」にアップデート](https://prtimes.com/main/html/rd/p/000000246.000139786.html)（PR TIMES・2026/5/1・自社 Conversation AI が土台、他社モデル名なし）
- [自社製品にAI対話モデルを実装可能に PeopleXが外部提供を開始](https://monoist.itmedia.co.jp/mn/articles/2509/09/news015.html)（MONOist・2025/9/9・Conversation API の外部提供、遅延の記述なし）
- [人事AIのPeopleX、54億5,000万円調達 人事特化LLMと「Athena」を開発](https://thebridge.jp/2026/09/peoplex-raises-series-a-to-develop-hr-llm-and-athena)（THE BRIDGE・2026/9/7・人事特化 LLM を自社環境で開発）
- [音声AI & 音声エージェント図解入門](https://zenn.dev/peoplex_blog/articles/dc1ccfa43dca98)（PeopleX サンプル社47ブログ・2025/11/11・「業務ではWebSocket」、speech-to-speech は本番に課題）
- [「PeopleX AI面接」のLLMベースの多言語化戦略](https://zenn.dev/peoplex_blog/articles/edbc49d3bfe8d0)（PeopleX サンプル社47ブログ・2026/2/2・翻訳運用のみ、音声構成の記述なし）
- [MAI-Transcribe-2 の文字起こし性能を検証したら圧倒的だった](https://zenn.dev/peoplex_blog/articles/38169a03cca959)（PeopleX サンプル社47ブログ・2026/10/4・MAI と ElevenLabs のストリーミング STT 比較、確定 0.22s/0.33s）
- [PeopleX サンプル社47ブログ RSS](https://zenn.dev/p/peoplex_blog/feed)（Zenn・2026/12 時点の直近 20 記事のタイトル。音声関連は MAI-Transcribe-2 の 1 本のみ）
- [PeopleX サンプル社47ブログ トップ](https://zenn.dev/p/peoplex_blog)（Zenn・記事一覧は取得できず）
- [AI面接オープンポジション](https://hrmos.co/pages/peoplex/jobs/00)（PeopleX 求人・技術スタックの記述なし）
- [Evaluating STT × LLM × TTS Combinations for AI Interview Systems](https://arxiv.org/html/2507.16835v2)（micro1 ほか・2025/8/21・Zara のカスケード構成と部品比較、遅延の数値なし）
- [micro1 Zara](https://micro1.ai/zara)（micro1・音声・速度の記述なし）
- [Apna scales 7.5 million AI interview minutes using ElevenLabs](https://elevenlabs.io/blog/apna-interview-agents)（ElevenLabs・2025/11/7・<300ms、段ごとの遅延予算）
- [Maki People](https://elevenlabs.io/blog/maki-people)（ElevenLabs・2026/2/13・「低遅延」とだけ、数字なし）
- [Alex llms.txt](https://www.alex.com/llms.txt)（Alex/Apriora・リアルタイム双方向面接、遅延・基盤の記述なし）
- [Hirevue AI Interviewer Sets New Enterprise Standard](https://www.hirevue.com/press-release/hirevue-launches-ai-interviewer)（HireVue・2026/6/18・音声の双方向面接、遅延・モデルの記述なし）
- [Best AI interview agent software in 2026](https://www.greenhouse.com/blog/best-ai-interview-agent-software)（Greenhouse・2026/12/11・10 製品の比較、Alex・HeyMilo の G2 指摘）
- [How Mercor interviews engineers with its own AI](https://www.techinterview.org/post/3233477136/mercor-interview-guide/?format=md)（techinterview.org・2026/8/2・Monty・遅延の記述なし）
- [Instawork case study](https://vapi.ai/blog/case-study-instawork)（Vapi・日付なし（2025 年初採用）・選考電話、遅延の数字なし）
- [AccioJob case study](https://www.retellai.com/case-study/how-acciojob-saw-a-70-reduction-in-false-positive-assessments-with-retell-ai)（Retell・2026/12/19・試験後の AI 電話、遅延の記述なし）
- [AI面接「HR-LENS」の面接体験を刷新](https://prtimes.com/main/html/rd/p/000000003.000186374.html)（PR TIMES／ヘイジョブ・2026/10/30・話し終わり後の相槌で沈黙を埋める）
- [VARIETAS、「AI面接官」を「TA Team」へ刷新](https://prtimes.com/main/html/rd/p/000000061.000079152.html)（PR TIMES／VARIETAS・2026/6/3・速度・技術の記述なし）
- [科学的理論に基づく面接技法を学習したAIが、人よりも公平に採用面接を実施](https://www.jil.go.jp/kokunai/blt/backnumber/2026/01_02/shuzai_01.html)（JILPT・2026年1・2月号・SHaiN の相づち、PKSHA 搭載、「遮らない」）
- [AI面接ツールの製品一覧](https://www.itmedia.co.jp/itselect/ai-interview-tools/list/)（ITセレクト・国内 8 製品の一覧と対話型かどうか）
- [Turn-taking tuning](https://docs.livekit.io/agents/logic/turns/tuning.md)（LiveKit docs・preemptive generation と話し終わり待ちの既定値）
- [Announcing Smart Turn v3, with CPU inference in just 12ms](https://www.daily.co/blog/announcing-smart-turn-v3-with-cpu-inference-in-just-12ms/)（Daily・2025/9/11・音声での話し終わり判定、日本語対応）
- [Voice activity detection (VAD)](https://developers.openai.com/api/docs/guides/realtime-vad.md)（OpenAI docs・server_vad と semantic_vad、eagerness）
- [A Guide to Core Latency in AI Voice Agents (Cascaded Edition)](https://www.twilio.com/en-us/blog/developers/best-practices/guide-core-latency-ai-voice-agents)（Twilio・2025/11・カスケード型の遅延予算と短縮手法）
- [Google Cloud Next Tokyo セッション資料 D1-APP-06](https://services.google.com/fh/files/events/gcnttky25-d1-app-06.pdf)（Google・自社（JSONTYPER）の登壇資料。競合ではない。本文は画像で読み取れず）

### 応答を速くする技術

- [LiveKit Turn detector](https://docs.livekit.io/agents/build/turns/turn-detector/)（LiveKit 公式・日付なし・マルチモーダル検出器、14 言語に日本語、日本語 TPR/TNR、endpointing 既定）
- [LiveKit Turns overview](https://docs.livekit.io/agents/build/turns/)（LiveKit 公式・日付なし・ターン検出の選択肢、割り込み・誤割り込みの扱い）
- [LiveKit Turn handling options reference](https://docs.livekit.io/reference/agents/turn-handling-options/)（LiveKit 公式・日付なし・Endpointing / Preemptive / Interruption の既定値一覧）
- [LiveKit Speech](https://docs.livekit.io/agents/build/speech/)（LiveKit 公式・日付なし・preemptive_tts、破棄条件、say() で合成済み音声）
- [livekit/agents issue #4219](https://github.com/livekit/agents/issues/4219)（GitHub・先読みで LLM 2 回課金、完了リクエストは取り消せない仕様との回答）
- [pipecat-ai/smart-turn](https://github.com/pipecat-ai/smart-turn)（Daily/Pipecat・v3.2・23 言語に日本語、8MB、推論 10〜100ms、VAD との組み合わせ方）
- [Deepgram Flux quickstart](https://developers.deepgram.com/docs/flux/quickstart)（Deepgram 公式・Eager/Resumed/EndOfTurn、閾値の既定、約 260ms、LLM 呼び出し +50〜70%）
- [Deepgram Flux eager end-of-turn](https://developers.deepgram.com/docs/flux/voice-agent-eager-eot)（Deepgram 公式・投機的生成の流れ、数百 ms 削減、費用対策）
- [Introducing Flux Multilingual](https://deepgram.com/learn/introducing-flux-multilingual)（Deepgram・2026-04-29・10 言語に日本語）
- [AssemblyAI turn detection](https://www.assemblyai.com/docs/speech-to-text/universal-streaming/turn-detection)（AssemblyAI 公式・無音だけで区切らない、mode ごとの無音既定、番号を考慮した区切りの p90）
- [AssemblyAI voice agent best practices](https://www.assemblyai.com/docs/voice-agents/best-practices)（AssemblyAI 公式・推奨設定、LiveKit 側は min_delay 0 に）
- [Introducing gpt-realtime](https://openai.com/index/introducing-gpt-realtime/)（OpenAI・2025-08-28・ベンチマーク、価格、機能、日本語の英数字）
- [Developer notes on the Realtime API](https://developers.openai.com/blog/realtime-api)（OpenAI・idle_timeout、トランケーション、プロンプトの指針）
- [Gemini Live API capabilities](https://aistudio.google.com/docs/live-api/capabilities)（Google 公式・自動 VAD の設定、無音既定 約 800ms、手動 VAD、割り込み、70 以上の言語、thinkingLevel）
- [Gemini thinking](https://aistudio.google.com/docs/thinking)（Google 公式・3.5 Flash-Lite は既定 minimal、レイテンシの指針）
- [Google STT v2 streaming recognize](https://docs.cloud.google.com/speech-to-text/v2/docs/streaming-recognize)（Google 公式・gRPC のみ、25KB の制限、chirp_3 の例）
- [Chirp 3 model（v2 docs）](https://docs.cloud.google.com/speech-to-text/v2/docs/chirp_3-model)（Google 公式・ストリーミングの機能、endpointing_sensitivity、地域）
- [Chirp 3（docs/models）](https://docs.cloud.google.com/speech-to-text/docs/models/chirp-3)（Google 公式・機能の制限、SUPERSHORT は即確定、途中の間で切れる）
- [EndpointingSensitivity（Python reference）](https://docs.cloud.google.com/python/docs/reference/speech/latest/google.cloud.speech_v2.types.StreamingRecognitionFeatures.EndpointingSensitivity)（Google 公式・STANDARD / SHORT / SUPERSHORT の定義）
- [StreamingRecognitionFeatures（Python reference）](https://docs.cloud.google.com/python/docs/reference/speech/latest/google.cloud.speech_v2.types.StreamingRecognitionFeatures)（Google 公式・音声区間イベント、interim_results、voice_activity_timeout）
- [StreamingRecognizeResponse（Python reference）](https://docs.cloud.google.com/python/docs/reference/speech/latest/google.cloud.speech_v2.types.StreamingRecognizeResponse)（Google 公式・is_final / stability / speech_event_offset）
- [Speech-to-Text supported languages](https://docs.cloud.google.com/speech-to-text/docs/speech-to-text-supported-languages)（Google 公式・ja-JP の chirp_3 は us / eu に行あり）
- [How to lower speech synthesis latency](https://learn.microsoft.com/en-us/azure/ai-services/speech-service/how-to-lower-speech-synthesis-latency)（Microsoft・2026-12-16 更新・first byte の指標、ストリーミング、事前接続、圧縮、テキストストリーミング websocket v2）
- [Meet Flash](https://elevenlabs.io/blog/meet-flash)（ElevenLabs・2024-12-18・75ms＋ネットワーク、v2.5 は 32 言語）
- [ElevenLabs Understanding latency](https://elevenlabs.io/docs/eleven-api/concepts/latency)（ElevenLabs 公式・ネットワーク往復 20〜200ms、再生バッファ 500ms）
- [Gemini 3.8 Flash(-Lite) TTS time-to-first-audio（forum）](https://discuss.ai.google.dev/t/gemini-3-8-flash-lite-tts-time-to-first-audio-for-live-phone-agents/198477)（Google AI Developers Forum・初音 2.1〜2.7s の報告と返信）
- [Pipecat Text-to-Speech guide](https://docs.pipecat.ai/guides/learn/text-to-speech)（Pipecat 公式・文単位の集約、WebSocket と HTTP の TTS、単語タイムスタンプ）
- [Artificial Analysis: Gemini 3.5 Flash-Lite](https://artificialanalysis.ai/models/gemini-3-5-flash-lite)（Artificial Analysis・最初の回答トークン 4.47s、323 token/s、価格）
- [Artificial Analysis: Speech to Speech](https://artificialanalysis.ai/speech-to-speech)（Artificial Analysis・2026-11 時点・音声→音声モデルの初音と Big Bench Audio）
- [Agora: Talking while waiting](https://docs.agora.io/en/ai/build/shape-the-conversation/filler-words)（Agora 公式・フィラーの発火 1500ms、1 ターン 1 回、本番は取り消さない）
- [Stivers et al. 2009（PMC 全文）](https://pmc.ncbi.nlm.nih.gov/articles/PMC2705608)（PNAS・2009・ターン間隔、日本語 +7ms）
- [Moshi（arXiv 2410.00037）](https://arxiv.org/abs/2410.00037)（Kyutai・2024-09・全二重、160 / 200ms）
- [J-Moshi（arXiv 2506.02979）](https://arxiv.org/abs/2506.02979)（名古屋大・2025-06・日本語の全二重モデル、自然さ・有意味さ）
- [J-Moshi press release（EurekAlert）](https://www.eurekalert.org/news-releases/1091207)（名古屋大・2025-07-15・相槌、実用には人の補助が必要）
- [Multilingual VAP（arXiv 2403.06487）](https://arxiv.org/abs/2403.06487)（京大 井上ら・2024-03・英中日のターン予測、多言語モデルは単言語と同等）
- [Real-time VAP（arXiv 2401.04868）](https://arxiv.org/abs/2401.04868)（京大 井上ら・2024-01・CPU でリアルタイム）
- [Mitigating Response Delays…（arXiv 2507.22352）](https://arxiv.org/abs/2507.22352)（CUI '25・4 秒超で体験低下、フィラーの効果）
- [ConvFill（arXiv 2511.07397）](https://arxiv.org/abs/2511.07397)（2025-11・小さな talker と大きな reasoner でつなぐ）
- [Pipecat / LiveKit / GPT-Live の外部実測（arXiv 2611.19118）](https://arxiv.org/abs/2611.19118)（2026-11・中央値 2.4〜3.1s、相槌の誤検出）

### 開けなかった・本文を読んでいない URL

#### 競合の AI 面接サービス

- [Monty engineering deep dive](https://www.mercor.com/blog/monty-engineering-deep-dive/)（Mercor・2026/3）：WebFetch・curl とも Cloudflare で 403。アーカイブ経由の取得は自動チェックで止められたため実施せず。本文中の Mercor の記述は検索エンジンの要約に基づく（要裏取り）。ブラウザで開いて確認することを推奨。
- [ORICON プレスリリース 3027008](https://www.oricon.co.jp/pressrelease/3027008/)：403。PeopleX の PR TIMES 転載と思われる（未確認）。
- [ITreview PeopleX AI面接 レビュー](https://www.itreview.jp/products/peoplex-ai-interview/reviews?q%5Bs%5D=rank+desc)：503（Retry-After 3600）。
- [Vertex AI Live API streamed conversations](https://docs.cloud.google.com/vertex-ai/generative-ai/docs/live-api/streamed-conversations)：404。Gemini Live の自動 VAD 設定は未確認。
- 検索結果だけで本文を開いていないもの（結論には使っていない）：Tenzo（G2）、Paradox（G2・Final Round AI）、Calaris・MiAI の比較サイト、zaikei の PeopleX 転載。

#### 応答を速くする技術

- https://www.pnas.org/doi/10.1073/pnas.0903616106 — 403 Forbidden。同じ論文の PMC 全文で代わりに確認した。
- https://platform.openai.com/docs/guides/realtime-vad ・ https://ai.google.dev/gemini-api/docs/live-guide ・ https://ai.google.dev/gemini-api/docs/thinking ・ https://cloud.google.com/speech-to-text/v2/docs/* — 301 リダイレクト。転送先（上の一覧にあるもの）を読んだ。
- 検索結果に出ただけで本文を開いていないもの（本文の内容には使っていない）: AssemblyAI の多言語ストリーミングの告知、Deepgram の Flux 多言語プレスリリース、Gemini Live の遅延に関するフォーラム投稿（5〜6 秒の報告など）、xenospectrum の Gemini 4 Live の記事、Soniox / Deepgram / Netguru の遅延予算の記事、VAP の相槌予測（arXiv 2410.15929）。
