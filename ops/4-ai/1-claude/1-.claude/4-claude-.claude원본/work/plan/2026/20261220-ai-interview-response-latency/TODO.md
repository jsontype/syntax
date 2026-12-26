# TODO

見出しは資料のフォルダの番号順。見出しの下は、資料のファイルごとに「目的（資料のパス）」と「やること」を並べている。

## 01.目標と定義を明確にする
- 測る区間と目標を決める（[01-kpi-definition/README.md](01-kpi-definition/README.md)）
  - [x] 測る区間を「言い終わり → 音が鳴る」で定義する
  - [x] 目標値を決める（中央値 1.5 秒前後・95% 点 2 秒以内・99% 点 5 秒以内）
  - [x] 現状と理想の処理の流れを図にし、現状の内訳を残す

## 02.計測の整理と調査

### 計測整理
- いま何が測れて、何が足りないかを整理する（[02-measurement/README.md](02-measurement/README.md)）
  - [x] 段ごとのデータ元と、KPI を測るのに足りないものを整理する
  - [ ] ⑥ 受け取りと再生の準備を直接測る方法を考える（いまは④〜⑥の実測から④⑤を引いた差し引きの値）

### 計測調査
- 言い終わりの時刻を取れるかを調べる（[02-measurement/research/speech-end-detection.md](02-measurement/research/speech-end-detection.md)）
  - [x] 無音の判定ができるか（言い終わりの時刻を取れるか）を調べる
  - [ ] 無音の判定の長さを測る方法を決める（推奨は画面で最後に声が出ていた時刻を記録する案）
- ① 音声認識のログを面接と紐付けられるかを調べる（[02-measurement/research/stt-log-linkage.md](02-measurement/research/stt-log-linkage.md)）
  - [x] 紐付けられるかを確認する（いまは紐付けられない）

### 週次の計測
- 週ごとの応答時間を集計する（[02-measurement/weekly-latency-report.sh](02-measurement/weekly-latency-report.sh)）
  - [x] スクリプトを書く（面接数・発話数・中央値・90/95/99% 点・最大・10 秒超・20 秒超）
  - [x] BigQuery で実行して確かめる
- 週ごとの記録を残す（[02-measurement/baseline.md](02-measurement/baseline.md)）
  - [x] 2026-12-07 の週を記録する
  - [ ] 2026-12-14 の週を、週が終わったあとに再実行して置き換える
  - [ ] それより前の週を集計して基準値を残す

### 計測対応（実装）
- ④⑤を面接ごとに分けて測れるようにする（[02-measurement/research/stt-log-linkage.md](02-measurement/research/stt-log-linkage.md)）
  - [ ] ④ 返答テキストの生成のログ行に、セッション ID・ターン・プロンプトの版を足す
  - [ ] ⑤ 音声合成のリクエストとログ行に、面接の ID を足す
- 無音の判定と ① を面接ごとに測れるようにする（[02-measurement/research/speech-end-detection.md](02-measurement/research/speech-end-detection.md)）
  - [ ] 言い終わりの時刻・発話終了の通知・確定した文字起こしの時刻を操作ログに載せる（測る方法を決めてから）
  - [ ] 音声認識の `endpointing_sensitivity` を試す（発話終了の早さに効くかを確かめる）
- 内訳の軸と ⑥ を測れるようにする（[02-measurement/README.md](02-measurement/README.md)）
  - [ ] LLM のモデル・プロンプトの版・ターンの種類を操作ログに載せる（値の渡し方を決めてから）
  - [ ] ⑥ 受け取りと再生の準備を直接測る値を操作ログに載せる（測る方法を決めてから）
- 全ターンを KPI の区間で集計できるようにする（[02-measurement/weekly-latency-report.sh](02-measurement/weekly-latency-report.sh)）
  - [ ] スマートフォン用の画面でも `user_speech_end` を送る
  - [ ] 集計の区間を KPI の区間に合わせる（上の時刻が操作ログに入ってから）

## 03.競合を調査する
- 競合の技術と、いまの方式との違いを整理する（[03-competitor-research/README.md](03-competitor-research/README.md)）
  - [x] 競合の技術を調べ、いまの方式との違いを整理する

## 04.課題の整理と調査

### 課題整理
- 課題ごとに KPI を置く（[04-issues-and-kpi-map/README.md](04-issues-and-kpi-map/README.md)）
  - [x] 処理の構造上減らせる待ちを課題に置き、KPI（段ごとの待ちの削減量）を決める
  - [ ] 話し終わりの判断を並列にすることを課題に置き、KPI を決める（KPI は未定）
  - [x] 10 秒超のケースを課題に置き、KPI（10 秒超の割合）を決める
  - [x] 20 秒超のケースを課題に置き、KPI（20 秒超の割合）を決める
  - [x] 録画のアップロードの詰まりを課題に置き、KPI を決める（返答まで 10 秒超・20 秒超のターンの割合）
  - [ ] 「言い切っていない」の判定を課題に置き、KPI を決める
  - [x] LLM の待ち時間（打ち切りと再試行）を課題に置き、KPI を決める（再試行・2 本目が出た呼び出しの割合と、10 秒超・20 秒超の呼び出しの割合）

### 課題調査
- 返答を先に作っておく（[04-issues-and-kpi-map/01-response-prefetch/README.md](04-issues-and-kpi-map/01-response-prefetch/README.md)）
  - [x] いまの処理の流れを実装から書き出す（[04-issues-and-kpi-map/01-response-prefetch/current-flow.md](04-issues-and-kpi-map/01-response-prefetch/current-flow.md)）
  - [x] 理想の構造が作れるかを調べる（[04-issues-and-kpi-map/01-response-prefetch/feasibility.md](04-issues-and-kpi-map/01-response-prefetch/feasibility.md)）
  - [x] 手段の全体像と、進めるステップを整理する（[04-issues-and-kpi-map/01-response-prefetch/roadmap.md](04-issues-and-kpi-map/01-response-prefetch/roadmap.md)）
  - [x] いまのリセット（reset: true）で、先に作った返答を捨てられるかを調べる（[04-issues-and-kpi-map/01-response-prefetch/feasibility.md](04-issues-and-kpi-map/01-response-prefetch/feasibility.md)）
  - [x] 捨てる仕組みは、いまのリセットに足す形にする（[04-issues-and-kpi-map/01-response-prefetch/design.md](04-issues-and-kpi-map/01-response-prefetch/design.md)）
  - [x] 最初の文から鳴らす（これまでのステップ 3）は対応しない（案として残す）（[04-issues-and-kpi-map/01-response-prefetch/roadmap.md](04-issues-and-kpi-map/01-response-prefetch/roadmap.md)）
  - [x] 決まっている発言を先に用意する（これまでのステップ 2）は、ステップとしては外す（案として残す）（[04-issues-and-kpi-map/01-response-prefetch/roadmap.md](04-issues-and-kpi-map/01-response-prefetch/roadmap.md)）
  - [x] 途中の文字起こしと確定の関係を実測する（[04-issues-and-kpi-map/01-response-prefetch/interim-results.md](04-issues-and-kpi-map/01-response-prefetch/interim-results.md)）
  - [x] 途中の文字起こしが約 5 秒おきになる原因を調べる（[04-issues-and-kpi-map/01-response-prefetch/interim-results.md](04-issues-and-kpi-map/01-response-prefetch/interim-results.md)）
  - [x] 音声認識のモデルは現時点では変えない。途中の文字起こしで作る案（これまでのステップ 2）は外す（案として残す）（[04-issues-and-kpi-map/01-response-prefetch/roadmap.md](04-issues-and-kpi-map/01-response-prefetch/roadmap.md)）
  - [ ] 決める: つなぎの音声を使うか（[04-issues-and-kpi-map/01-response-prefetch/roadmap.md](04-issues-and-kpi-map/01-response-prefetch/roadmap.md)）
  - [ ] 次のセクションへ移るターンを速くする部分を、10 秒超の課題の対応として残すかを決める（[04-issues-and-kpi-map/01-response-prefetch/roadmap.md](04-issues-and-kpi-map/01-response-prefetch/roadmap.md)）
  - [ ] 決める: 作り直しの保存までの短い間、応募者が聞いていない返答が DB と対話ログに載ることを許容するか（[04-issues-and-kpi-map/01-response-prefetch/design.md](04-issues-and-kpi-map/01-response-prefetch/design.md)）
  - [ ] 決める: 作り直したターンを品質モニタの集計から外したままにするか（[04-issues-and-kpi-map/01-response-prefetch/design.md](04-issues-and-kpi-map/01-response-prefetch/design.md)）
  - [ ] 決める: 全件ログに、捨てた返答の印を付けるか（[04-issues-and-kpi-map/01-response-prefetch/design.md](04-issues-and-kpi-map/01-response-prefetch/design.md)）
  - [ ] 確かめる: 競合の頻度・番号を送る時点で進めたときの画面への影響・全件ログの取り込み先・スマートフォン用とアルバイト用の画面のリセット（[04-issues-and-kpi-map/01-response-prefetch/feasibility.md](04-issues-and-kpi-map/01-response-prefetch/feasibility.md)）
- 話し終わりの判断を並列にする（[04-issues-and-kpi-map/02-turn-detection/README.md](04-issues-and-kpi-map/02-turn-detection/README.md)）
  - [x] いまの待ちを実測し、設計案を比べる（[04-issues-and-kpi-map/02-turn-detection/research.md](04-issues-and-kpi-map/02-turn-detection/research.md)・[04-issues-and-kpi-map/02-turn-detection/design.md](04-issues-and-kpi-map/02-turn-detection/design.md)）
  - [x] 並列で判断する設計に整理する（[04-issues-and-kpi-map/02-turn-detection/design.md](04-issues-and-kpi-map/02-turn-detection/design.md)）
  - [ ] 並列の判断で進めるか・T の既定値・設定の置き場を決める（[04-issues-and-kpi-map/02-turn-detection/design.md](04-issues-and-kpi-map/02-turn-detection/design.md)）
  - [ ] 言い切りの判定の結果で待ちを変えるかを決める（[04-issues-and-kpi-map/02-turn-detection/design.md](04-issues-and-kpi-map/02-turn-detection/design.md)）
- 10 秒超のケースを減らす（[04-issues-and-kpi-map/03-over-10s/README.md](04-issues-and-kpi-map/03-over-10s/README.md)）
  - [x] 原因を分ける（[04-issues-and-kpi-map/03-over-10s/research.md](04-issues-and-kpi-map/03-over-10s/research.md)）
- 20 秒超のケースを減らす（[04-issues-and-kpi-map/04-over-20s/README.md](04-issues-and-kpi-map/04-over-20s/README.md)）
  - [x] 原因を分ける（[04-issues-and-kpi-map/04-over-20s/research.md](04-issues-and-kpi-map/04-over-20s/research.md)）
- 録画のアップロードが返答の通信を詰まらせていないか確かめる（[04-issues-and-kpi-map/05-recording-upload-contention/README.md](04-issues-and-kpi-map/05-recording-upload-contention/README.md)）
  - [x] 実装と実ログを調べ、対応案を比べる（[04-issues-and-kpi-map/05-recording-upload-contention/research.md](04-issues-and-kpi-map/05-recording-upload-contention/research.md)）
  - [x] 対応を 3 つに決め、実装の設計を書く（[04-issues-and-kpi-map/05-recording-upload-contention/design.md](04-issues-and-kpi-map/05-recording-upload-contention/design.md)）
  - [ ] 面接の終了時に送り残した録画を待つ上限を決める（[04-issues-and-kpi-map/05-recording-upload-contention/design.md](04-issues-and-kpi-map/05-recording-upload-contention/design.md)）
  - [x] 録画の画質の段は映像 800 → 500 → 300 kbps にする（下限 300 kbps。音声は 128 kbps のまま）（[04-issues-and-kpi-map/05-recording-upload-contention/design.md](04-issues-and-kpi-map/05-recording-upload-contention/design.md)）
  - [x] 録画のチャンクは Base64 化のまま送る（外さない）（[04-issues-and-kpi-map/05-recording-upload-contention/design.md](04-issues-and-kpi-map/05-recording-upload-contention/design.md)）
  - [ ] 待ちが上限を超えたときに捨てるチャンク（古いもの・新しいもの）を決める（[04-issues-and-kpi-map/05-recording-upload-contention/design.md](04-issues-and-kpi-map/05-recording-upload-contention/design.md)）
  - [x] 段が変わったときと、面接の終了時の集計を操作ログに出す（対応に入れる）（[04-issues-and-kpi-map/05-recording-upload-contention/design.md](04-issues-and-kpi-map/05-recording-upload-contention/design.md)）
  - [x] ビットレートを下げる → 操作ログに出す → 1 本ずつ順に送る、の順に進める（ビットレートを先に入れて様子を見る）（[04-issues-and-kpi-map/05-recording-upload-contention/design.md](04-issues-and-kpi-map/05-recording-upload-contention/design.md)）
  - [ ] 1 本ずつ順に送る対応に進む条件と、様子を見る期間を決める（[04-issues-and-kpi-map/05-recording-upload-contention/design.md](04-issues-and-kpi-map/05-recording-upload-contention/design.md)）
  - [x] KPI は、返答まで 10 秒超・20 秒超のターンの割合にする（[04-issues-and-kpi-map/05-recording-upload-contention/design.md](04-issues-and-kpi-map/05-recording-upload-contention/design.md)）
  - [ ] 効果の比べ方（リリースの前後で比べるか）を決める（[04-issues-and-kpi-map/05-recording-upload-contention/design.md](04-issues-and-kpi-map/05-recording-upload-contention/design.md)）
- 「言い切っていない」と判定されて、余計に待っているターンを調べる（[04-issues-and-kpi-map/06-speech-sufficiency-check/README.md](04-issues-and-kpi-map/06-speech-sufficiency-check/README.md)）
  - [x] 実装と実ログを調べ、対応案を比べる（[04-issues-and-kpi-map/06-speech-sufficiency-check/research.md](04-issues-and-kpi-map/06-speech-sufficiency-check/research.md)）
  - [x] 半角ピリオドを言い切った扱いに直すと決める（[04-issues-and-kpi-map/06-speech-sufficiency-check/README.md](04-issues-and-kpi-map/06-speech-sufficiency-check/README.md)）
  - [x] 助詞・接続の形の判定は変えないと決める（[04-issues-and-kpi-map/06-speech-sufficiency-check/README.md](04-issues-and-kpi-map/06-speech-sufficiency-check/README.md)）
  - [ ] 判定を残すか・待ちの秒数・空の文字起こしの扱いを決める（[04-issues-and-kpi-map/06-speech-sufficiency-check/README.md](04-issues-and-kpi-map/06-speech-sufficiency-check/README.md)）
- LLM の待ち時間（打ち切りと再試行）を調整する（[04-issues-and-kpi-map/07-llm-timeout-retry/README.md](04-issues-and-kpi-map/07-llm-timeout-retry/README.md)）
  - [x] 実装と実ログを調べ、待ち方を比べる（[04-issues-and-kpi-map/07-llm-timeout-retry/research.md](04-issues-and-kpi-map/07-llm-timeout-retry/research.md)）
  - [x] 5 秒で 2 本目を並行に出す（[04-issues-and-kpi-map/07-llm-timeout-retry/README.md](04-issues-and-kpi-map/07-llm-timeout-retry/README.md)）
  - [x] 2 本目による呼び出しの増加（0.06% → 0.71%）は許容する（[04-issues-and-kpi-map/07-llm-timeout-retry/README.md](04-issues-and-kpi-map/07-llm-timeout-retry/README.md)）
  - [ ] 設定した秒数と、実際に打ち切られる時刻の対応を開発環境で確かめる（[04-issues-and-kpi-map/07-llm-timeout-retry/research.md](04-issues-and-kpi-map/07-llm-timeout-retry/research.md)）

### 課題対応（実装）
- 返答を先に作っておく（ステップ 1 を進める）（[04-issues-and-kpi-map/01-response-prefetch/roadmap.md](04-issues-and-kpi-map/01-response-prefetch/roadmap.md)）
  - [ ] ステップ 1: 遅れて届いた古い保存と対話ログのアップロードを弾く（バックエンド）（[04-issues-and-kpi-map/01-response-prefetch/design.md](04-issues-and-kpi-map/01-response-prefetch/design.md)）
  - [ ] ステップ 1: リクエスト番号を送る時点で進める（画面）（[04-issues-and-kpi-map/01-response-prefetch/design.md](04-issues-and-kpi-map/01-response-prefetch/design.md)）
  - [ ] ステップ 1: 聞き返し・無言と判定されたターンの巻き戻しの穴を直す（バックエンド）（[04-issues-and-kpi-map/01-response-prefetch/design.md](04-issues-and-kpi-map/01-response-prefetch/design.md)）
  - [ ] ステップ 1: 確定結果で先に送り、話し直しが来たらリセットで作り直して、④⑤⑥を②③と重ねる（[04-issues-and-kpi-map/01-response-prefetch/design.md](04-issues-and-kpi-map/01-response-prefetch/design.md)）
  - [ ] ステップ 1: 用意できた音声を画面で持ち、画面に残る待ちを外す
- 話し終わりの判断を並列にする（[04-issues-and-kpi-map/02-turn-detection/design.md](04-issues-and-kpi-map/02-turn-detection/design.md)）
  - [ ] 発話終了の検知と確定した文字起こしの時刻を記録し、操作ログに出す
  - [ ] 固定の待ちをやめ、発話終了の検知からの経過時間で確定する（並列の判断）
  - [ ] 言い切りの判定を、確定した文字起こしが届いた時点で並行に走らせる
  - [ ] 待ちの長さ（T）を募集ごとに設定できるようにする
- 10 秒超のケースを減らす（優先順）（[04-issues-and-kpi-map/03-over-10s/research.md](04-issues-and-kpi-map/03-over-10s/research.md)）
  - [ ] 次のセクションの最初の質問で、LLM を直列に呼ばない
  - [ ] 音声を分割して流す方式へ切り替える（返答を先に作っておく課題では、同じ方式を対応しない案に入れている。ここで進めるかは未決）
- 20 秒超のケースを減らす（優先順）（[04-issues-and-kpi-map/04-over-20s/research.md](04-issues-and-kpi-map/04-over-20s/research.md)）
  - [ ] 返答を待つ間に、表示かつなぎの発話を出す
  - [ ] 形態素解析の 8 往復を 1 回にまとめ、タイムアウトを付ける（8 往復は、「言い切っていない」の課題の「倒置の確認をやめる」と同じ箇所）
  - [ ] 音声を分割して流す方式へ切り替える、または音声合成の打ち切りを 20 秒より短くする（音声を分割して流す方式は、返答を先に作っておく課題では対応しない案に入れている。ここで進めるかは未決）
  - [ ] 画面が裏に回っていたターンを集計から外す
  - [ ] 120 秒超のターンを捨てずに件数を出す
- 録画のアップロードの詰まりを減らす（順に進める）（[04-issues-and-kpi-map/05-recording-upload-contention/design.md](04-issues-and-kpi-map/05-recording-upload-contention/design.md)）
  - [ ] ビットレート: 送信の送り始め・終わりを数える（動きは変わらない）
  - [ ] ビットレート: 段階表と判定の関数を足す（動きは変わらない）
  - [ ] ビットレート: チャンクの切れ目で段を決め、録画を作り直す
  - [ ] 操作ログ: 段が変わったときに操作ログへ出す
  - [ ] 操作ログ: 本数を数え、面接の終了時に集計を操作ログへ出す
  - [ ] 開発環境で上りを絞り、段の上げ下げ・画質・iPhone の Safari での動きを確かめる
  - [ ] リリース後に、段の動き・送信の遅れ・録画の欠落を見て、1 本ずつ送る対応に進むかを判断する
  - [ ] 1 本ずつ送る: 送信のキューを足し、録画を 1 本ずつ・優先度を下げて・打ち切りつきで送る
  - [ ] 1 本ずつ送る: 面接の終了時に、待ちのチャンクも送り終わるまで待つ
  - [ ] 1 本ずつ送る: 打ち切った本数・上限で捨てた本数を、終了時の集計に足す
  - [ ] リリース後に、送信の遅れと 10 秒超の割合を前後で比べる
- 「言い切っていない」の判定と待ちを直す（優先順）（[04-issues-and-kpi-map/06-speech-sufficiency-check/research.md](04-issues-and-kpi-map/06-speech-sufficiency-check/research.md)）
  - [ ] 判定の中身（どの条件で決まったか・文末の品詞・文字数）を操作ログに出す
  - [ ] 判定が 4.85 秒より長引いたあとに面接が止まる不具合を直す
  - [ ] 倒置の確認（形態素解析の 8 往復）をやめる
  - [ ] 半角ピリオドを文末の記号に足す
  - [ ] AI の発話中の応募者の声を測る（マイク音量の記録を AI の発話中と応募者の番に分ける）
  - [ ] 「言い切っていない」のあとの 4.85 秒の待ちと、言い切り判定の 5 秒固定待ちを、決めた値に変える（決めたあと）
  - [ ] 待つ間に返答を先に作る（返答を先に作っておく課題のステップ 1 のあと）
- LLM の待ち時間（打ち切りと再試行）を調整する（順に進める）（[04-issues-and-kpi-map/07-llm-timeout-retry/research.md](04-issues-and-kpi-map/07-llm-timeout-retry/research.md)）
  - [ ] 打ち切り・再試行のログに、モデル・呼び出しの種類・何秒で切れたかを出す
  - [ ] 打ち切りの秒数・再試行の回数・待ち・2 本目を出す秒数を、設定で変えられるようにする（既定値はいまのまま）
  - [ ] 5 秒で 2 本目を並行に出し、先に返ったほうを使う仕組みを入れる（既定は無効）
  - [ ] 開発環境・ステージングで有効にして、2 本目が出た回数と余計な呼び出しの割合を確かめる
  - [ ] 本番で 5 秒で有効にし、1 週間後に KPI を確かめる
  - [ ] 共通の関数を通らない LLM 呼び出しを通し、答えた要素の判定の待ちに上限を付ける
