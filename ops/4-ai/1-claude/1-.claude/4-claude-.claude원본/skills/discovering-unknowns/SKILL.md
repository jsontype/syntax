---
name: discovering-unknowns
description: 実装前後で unknowns（地図と現地のギャップ）を洗い出し、自己完結 HTML アーティファクトとして可視化するスキル。不慣れな領域の改修着手前、未経験分野の調査、設計方針の比較検討、UI モック確認、要件の曖昧性解消、既存実装のポート、実装計画のレビュー依頼、実装中の発見記録、シップ前の合意形成、マージ前の理解度確認（blindspot、unknowns、地図は現地ではない、設計比較、レビュー準備、HTML アーティファクト）で発動。
---

# Discovering Unknowns

中心原則: **The map is not the territory** — 計画と実装のギャップ（unknowns）は実装前に見つけるほど安く潰せる。成果物は Markdown の長文ダンプではなく、自己完結 HTML 1 ファイルのアーティファクトとして作る。

## 段階 × 状況 → パターン判断表

| 段階 | 状況 | パターン |
|---|---|---|
| 実装前 | 不慣れなモジュール・技術の改修に着手する前 | 01 Blindspot pass |
| 実装前 | 未経験分野の専門知識が必要で語彙がない | 02 Teach me my unknowns |
| 実装前 | UI/UX のビジュアル方向性が定まらない | 03 Four design directions |
| 実装前 | ワイヤーフレームから本実装前に配置・操作感を確定したい | 04 Mock before you wire |
| 実装前 | バグ修正・改善の打ち手が複数あり比較検討したい | 05 Brainstorm the intervention |
| 実装前 | 要件が曖昧でアーキテクチャに影響する疑問がある | 06 The interview |
| 実装前〜実装中 | 既存実装を別言語・別スタックにポートする | 07 Point at a reference |
| 計画レビュー時 | 実装計画をレビュアーに見せ直すべき箇所を即座に把握させたい | 08 The tweakable plan |
| 実装中 | 実装中の発見・計画とのズレを記録したい | 09 Implementation notes |
| 出荷前 | 新機能シップ前にステークホルダーの合意を得たい | 10 The buy-in doc |
| マージ前 | 大きな変更のマージ前に理解度を検証したい | 11 Change quiz |

## 出力規約（要点）

- 単一 `.html` 1 ファイルで完結。外部リクエストなし（CDN・外部フォント禁止、CSS/JS はインライン）。ライト・ダーク両対応
- コピペ用ブロック（プロンプト例・対策指示・sign-off 等）には Copy ボタンを付ける
- **必ず実ファイルを生成し、生成したパスを最終報告に書く**。「用意しました」と口頭で言うだけで実ファイルが存在しない状態は禁止
- 生成後は `open <path>` で開いてユーザーに見せる。チーム共有・継続更新したい場合は Artifact 化する（媒体の使い分けは guide 参照）

## やってはいけない逸脱（検証で実際に観測されたもの）

- **Markdown 版を並行生成しない**。「レビュアーが選べるように」は Markdown の壁への逆戻り。成果物は HTML 1 ファイルのみ
- **「概念として活用」で構造を崩さない**。パターンを選んだら guide の該当セクションにある情報構造・UI 要素（4 分類カード、クイズ、sign-off 等）に従う。構成要素を省くならその理由を成果物内に明記する
- 別のスキル（security-checklist 等）と併用する場合でも、成果物の形式はこのスキルの出力規約に従う（ダーク対応・Copy ボタンを省かない）
- **Copy ボタンの CSS だけ書いて `<button>` 要素を置かない**、は禁止。コピペ単位ごとに機能するボタンを実際に置き、`grep -c '<button'` で自己検証する
- **`<template>` でペイロードを保持したら `template要素.content.textContent` を読む**（`template要素.textContent` は仕様上常に空文字列。詳細は references）。空文字列がコピーされ「プレビュー不可な謎のもの」が貼り付けられる不具合として実際に発生した
- **`navigator.clipboard.writeText` 単独の Copy ボタンにしない**。Artifact のサンドボックス iframe では拒否され、ローカルでは動くのに Artifact 上で無反応になる不具合として実際に発生した。`execCommand('copy')` フォールバック＋成否の可視フィードバックをセットで入れる（詳細は references）

## 詳細は references を必ず読む

各パターンの目的・発動場面・情報構造・UI 要素・生成時の要点、および自己完結 HTML 規約の詳細、superpowers プラグインとの関係は、必ず [`references/html-artifacts-patterns.md`](references/html-artifacts-patterns.md) を読んでから作業する。このファイルへの内容の複製・要約転記はしない。一次情報は references 側にのみ置く。

過去の指摘・失敗は [lessons-learned.md](lessons-learned.md) を確認する。
