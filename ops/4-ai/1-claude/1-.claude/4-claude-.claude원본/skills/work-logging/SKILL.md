---
name: work-logging
description: |
  .claude/work/ への作業記録・実装計画ファイルの作成/更新ガイドライン。
  新機能の実装計画、段階的なバグ修正、調査記録、技術的意思決定を記録する時に自動的に使用。
  work/ と bug/ の使い分け、ファイル命名（YYYYMMDD-feature-name.md）、TODO/Phase 管理に関する場面で発動。
allowed-tools: Read, Grep, Glob, Write, Edit
---

# Work Logging Skill - 作業記録の作り方

`.claude/work/`（実装作業）と `.claude/bug/`（バグ記録）に記録を残すときのガイドライン。

## 1. いつ使うか / work と bug の使い分け

| ディレクトリ | 用途 | 特徴 |
|---|---|---|
| `.claude/work/` | 実装作業の管理 | 新機能の実装、段階的修正が必要な複雑なバグ、調査から実装まで含む総合作業、技術的意思決定。調査結果と実装方針を1ファイルに統合し、Phase 別 TODO で進捗を継続更新 |
| `.claude/bug/` | バグの記録・分析 | ユーザー報告バグ、GitHub Issue 管理、原因究明に特化（実装詳細は含まない）、簡単な修正で済むバグ。再現手順・エビデンス・正常/異常比較・根本原因 |

**判断基準:**
- 実装作業が伴う / 段階的計画が必要 / 進捗管理が必要 / 調査と実装の両方 → `.claude/work/`
- 記録・分析が主目的 / GitHub Issue 管理 / 原因究明重視 / 実装を伴わない → `.claude/bug/`

### ⚠️ 配置ルール

調査・実装計画ファイルを**リポジトリ直下に置かない**。必ず `.claude/work/` か `.claude/bug/` に置く。

- ❌ `INVESTIGATION_REPORT.md`（root） / `IMPLEMENTATION_PROPOSAL.md`（root）
- ✅ `.claude/work/YYYYMMDD-implementation-plan.md`
- ✅ `.claude/bug/YYYYMMDD-issue-description.md`

## 2. ファイル命名規則

```
YYYYMMDD-feature-name.md
```

例:
- `20260727-ai-interview-multi-step-design.md`
- `20260725-recruitment-flow-step-identity-design.md`
- `20260324-interview-logs-not-displayed.md`（`.claude/bug/`）

## 3. ドキュメント構造

### ヘッダー

```markdown
# [機能名] 実装作業記録

作成日: YYYY-MM-DD
最終更新: YYYY-MM-DD
ステータス: 計画中 | 実装中 | 完了 | 保留
```

### 概要

```markdown
## 概要

- 背景と目的を簡潔に記載
- 関連する GitHub Issue 番号
- 関連する要件定義書へのリンク
```

### TODO 管理（Phase 別）

```markdown
## TODO管理

### Phase 1: 基本実装
- [ ] タスク1の説明
- [ ] タスク2の説明
  - [ ] サブタスク2.1

### Phase 2: 拡張機能
- [ ] タスク3の説明
```

### 実装詳細

```markdown
## 実装詳細

### 変更ファイル一覧
- `services/company-web/src/components/features/xxx/xxx.tsx` - 変更内容の説明
- `services/company-web/src/libs/xxx.server.ts` - 変更内容の説明

### コード例
（重要な実装パターンのコード例）
```

### テスト・確認事項

```markdown
## テスト・確認事項

### 開発環境での確認
- [ ] 機能動作確認
- [ ] エラーハンドリング確認

### テストコマンド
（実行したコマンド）
```

### トラブルシューティング

```markdown
## トラブルシューティング

### 問題1: エラーの説明
**症状**: エラーメッセージや動作
**原因**: 技術的な原因
**解決策**: 実施した対処法
```

## 4. 記載のベストプラクティス

- **進捗管理**: チェックボックスで可視化。中断・保留は理由を明記。
- **コマンド記録**: 実行コマンドはコードブロックで残す。エラーが出たらメッセージも記録。
- **意思決定の記録**: なぜその実装方法を選んだか、代替案の却下理由、セキュリティ/パフォーマンスの考慮を明記。
- **参照情報**: 参考ドキュメント・関連 PR/Issue・既存コードの参照箇所（`file:line` 形式）をリンク。
- **人名を書かない**: 担当者は役割（エンジニア / QA など）や PR 番号で表す。

## 5. 避けるべきこと / Tips

避けるべきこと:
- **曖昧な記述**: ❌「うまくいかなかった」 → ✅「TypeError: Cannot read property 'x' of undefined at job-form.tsx:45」
- **コンテキスト不足**: ❌「エラーを修正」 → ✅「Prisma クエリで companyCode 検証が抜けており他社の募集が取得できた問題を修正」
- **更新忘れ**: 作業完了時はステータスを「完了」に、最終更新日を更新。未完了 TODO は理由を記載。

Tips:
- 作業した日は必ず更新する（日次更新）
- 重要なキーワードは見出しに含める（検索性）
- 他の開発者が同じ作業を再現できるレベルで記載（再現性）
- 新しく学んだことは「学習事項」セクションに残す
