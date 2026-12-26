---
allowed-tools: Read, Grep, Glob, Edit, Write
description: 会話中のフィードバックを振り返り、再発防止策を各スキルに記録する
---

# Levelup - 振り返りと再発防止策の記録

会話中にユーザーから受けた指摘・修正・注意を分析し、該当するスキルの `lessons-learned.md` に再発防止策として記録する。

## 実行手順

### 1. 振り返りスキルの読み込み

まず `.claude/skills/levelup/SKILL.md` を読み込み、記録のガイドラインを確認する。

### 2. 会話の振り返り

現在の会話を最初から遡り、以下を特定する：

- ユーザーからの**直接的な指摘**（「それは違う」「こうして」）
- **修正の要求**（コードや方針の修正）
- **注意・警告**（「気をつけて」「〜しないで」）
- **暗黙の却下**（提案を却下して別の方法を指示）
- **設計判断の背景**（なぜその方法を選ぶか）

### 3. 教訓の分類

フィードバックをドメインごとに分類する：

| ドメイン | 記録先 |
|---------|--------|
| フロントエンド | `.claude/skills/frontend/lessons-learned.md` |
| リリース戦略 | `.claude/skills/release-strategy/lessons-learned.md` |
| バグ調査 | `.claude/skills/interview-bug-investigation/lessons-learned.md` |
| QA | `.claude/skills/qa-review/lessons-learned.md` |
| セキュリティ | `.claude/skills/security-checklist/lessons-learned.md` |
| 横断的 | CLAUDE.md の「実装で注意された重要ポイント」 |

### 4. 既存の教訓を確認

記録先の `lessons-learned.md` を読み、重複がないか確認する。

### 5. 教訓を記録

以下の形式で `lessons-learned.md` に追記する：

```markdown
### [簡潔なタイトル]
- **日付**: YYYY-MM-DD
- **状況**: 何をしようとしていたか
- **指摘内容**: ユーザーから何を指摘されたか
- **正しいやり方**: どうすべきだったか
- **再発防止策**: 今後気をつけるべきルール
```

### 6. 報告

記録した内容をユーザーに報告する：

```
## Levelup 完了

### 記録した教訓
1. [ドメイン] タイトル — 記録先
2. ...

### 学んだこと（要約）
- ...
```

## 注意事項

- 重複する教訓は追記しない
- プロジェクト固有でない一般知識は記録しない
- 「もっと注意する」のような曖昧な教訓は避け、具体的なルールにする
- lessons-learned.md が存在しない場合は新規作成する
