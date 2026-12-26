# AI面接の返答速度改善

## 目的

応募者の体感を良くするための対応になります。応募者が話し終えてから AI 面接官が話し始めるまでの待ちを短くし、間を感じない自然な会話を実現するために、システム的なボトルネックを取り除くのが本プロジェクトの目的です。
また、返答時間を今後制御できるように、処理速度を上げるための対応です。

## 最終的なゴール

応募者が言い終えた瞬間に AI 面接官が話し始められる状態（「0 秒レスポンス」）。
話し終わりが決まった時点で、返答の音声がいつでも出せる状態になっていることを目指す。

## 当面の目標

言い終わりから AI 面接官の音が鳴るまで（区間の定義は [01-kpi-definition/](01-kpi-definition/)）を次の値にする。

| 指標 | 目標 |
|---|---|
| 中央値 | 1.5 秒前後 |
| 95% 点 | 2 秒以内 |
| 99% 点 | 5 秒以内 |

## ファイル構成

```
20261220-ai-interview-response-latency/
├── README.md                    目的・ゴール・目標・ファイル構成
├── TODO.md                      進め方と TODO
├── 01-kpi-definition/           測る区間と現状・理想
│   ├── README.md                理想の考え方・区間・現状と理想・現状の内訳
│   └── assets/                  図（HTML の元データと画像）
│       ├── current-pipeline.html / .png   現状の処理の流れ
│       └── ideal-pipeline.html / .png     理想の処理の流れ
├── 02-measurement/              計測
│   ├── README.md                計測方法
│   ├── assets/                  図（HTML の元データと画像）
│   │   └── pipeline-stages.html / .png   段の並び
│   ├── weekly-latency-report.sh 週次の集計スクリプト
│   ├── research/                調査（1 テーマ 1 ファイル）
│   │   ├── speech-end-detection.md  言い終わりの時刻と無音の判定の調査
│   │   └── stt-log-linkage.md       ① 音声認識のログと面接の紐付けの調査
│   ├── baseline.md              応答時間（全体）の週ごとの記録
│   └── breakdown/               内訳の週ごとの記録（1 ファイル 1 表）
│       ├── llm-model.md         LLM のモデル別
│       └── prompt-version.md    プロンプトの版別
├── 03-competitor-research/      競合の「0 秒レスポンス」の技術調査
│   ├── README.md                調査結果のサマリー
│   └── research.md              調査内容
├── 04-issues-and-kpi-map/       課題と KPI の対応（課題ごとに 1 フォルダ）
│   ├── README.md                課題の一覧と KPI の対応
│   ├── 01-response-prefetch/    返答を先に作っておく（設計と、作れるかの調査）
│   │   ├── README.md            目的と結論
│   │   ├── current-flow.md      いまの処理の流れ
│   │   ├── feasibility.md       作れるかの調査
│   │   ├── interim-results.md   途中の文字起こしは使えるか（実測・原因・選択肢）
│   │   ├── design.md            方式の案
│   │   ├── roadmap.md           手段の全体像と、進めるステップ
│   │   └── assets/              図（HTML の元データと画像）
│   │       ├── current-timeline.html / .png     いまの処理の流れ
│   │       ├── feasibility-stages.html / .png   段ごとに先へ進められるか
│   │       ├── plan-comparison.html / .png      いまと 3 つの案の比較
│   │       ├── methods-map.html / .png          手段の全体像
│   │       └── roadmap.html / .png              ステップごとの見込みと、理想形との差
│   ├── 02-turn-detection/       話し終わりの判断を並列にする
│   │   ├── README.md            目的・① と ②・いまの問題（直列）・対応（並列）・決めること
│   │   ├── research.md          いまの仕組みと実測
│   │   ├── design.md            並列の設計・実装の変更点・T の値と調整
│   │   └── assets/              図（HTML の元データと画像）
│   │       ├── wait-overview.html / .png       ① と ② が何か
│   │       ├── serial-vs-parallel.html / .png  いま（直列）と並列にした場合
│   │       ├── wait-distribution.html / .png   いまの待ちの分布
│   │       └── wait-simulation.html / .png     待ちを変えたときの待ちと話し直し率（シミュレーション）
│   ├── 03-over-10s/             10 秒超のケース
│   │   ├── README.md            目的と結論
│   │   ├── research.md          原因の調査（分類・根拠・対応案・クエリ）
│   │   └── assets/              図（HTML の元データと画像）
│   │       └── cause-breakdown.html / .png     原因の内訳
│   ├── 04-over-20s/             20 秒超のケース
│   │   ├── README.md            目的と結論
│   │   ├── research.md          原因の調査（分類・根拠・対応案）
│   │   └── assets/              図（HTML の元データと画像）
│   │       ├── cause-breakdown.html / .png     原因の内訳
│   │       └── llm-retry-timeline.html / .png  LLM の打ち切りと再試行の流れ
│   ├── 05-recording-upload-contention/  録画のアップロードが返答の通信を詰まらせている可能性
│   │   ├── README.md            目的と結論
│   │   ├── research.md          実装・実ログの検証・対応案・クエリ
│   │   ├── design.md            3 つの対応の実装設計
│   │   └── assets/              図（HTML の元データと画像）
│   │       ├── lag-and-slow-turns.html / .png  録画の送信の遅れ別の、10 秒超の割合
│   │       └── session-example.html / .png     1 面接の中の、送信の遅れと返答までの時間
│   ├── 06-speech-sufficiency-check/  「言い切っていない」と判定されて、余計に待っているターン
│   │   ├── README.md            目的・結論・文末の形ごとの内訳・対応・決めること
│   │   ├── research.md          判定の決まり・実測・シミュレーション・対応案・クエリ
│   │   └── assets/              図（HTML の元データと画像）
│   │       ├── excess-wait-breakdown.html / .png  判定の内訳と、余計に待ったターン（何件・何秒）
│   │       ├── judgment-outcome.html / .png  判定のあと、続きが来たかの内訳（文末の種類別）
│   │       └── wait-simulation.html / .png   待ちを変えたときの見込み（シミュレーション）
│   └── 07-llm-timeout-retry/    LLM の待ち時間（打ち切りと再試行）を調整する
│       ├── README.md            目的と結論
│       ├── research.md          いまの決まり・実測・シミュレーション・対応案・クエリ
│       └── assets/              図（HTML の元データと画像）
│           ├── llm-duration-by-model.html / .png  モデル別の所要時間と打ち切りの位置
│           └── wait-simulation.html / .png        待ち方を変えたときの 10 秒超・20 秒超（シミュレーション）
└── references/                  参考資料
    ├── 20261216-kikai-load-review.html
    └── 20261217-response-wait-breakdown.html
```
