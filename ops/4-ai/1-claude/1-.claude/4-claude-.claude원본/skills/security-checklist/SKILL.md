---
name: security-checklist
description: |
  AI面接プロジェクトのセキュリティチェックシートを記入するスキル。
  「セキュリティチェック」「チェックシート記入」「security checklist」などで発動。
  CSVファイルの質問に対し、過去回答と現在の実装状況を元に回答を生成。
  新規のセキュリティチェックシートCSVを受け取り、回答を埋める。
---

# Security Checklist

AI面接プロジェクトのセキュリティチェックシートを記入するためのスキル。

## ワークフロー

1. **CSV読み込み**: 新規のセキュリティチェックシートCSVを解析
2. **質問分析**: カテゴリと質問内容を特定
3. **過去回答参照**: [past-answers.md](references/past-answers.md) から類似質問の回答を取得
4. **コード調査**: [codebase-patterns.md](references/codebase-patterns.md) に基づき実装状況を確認
5. **回答生成**: 過去回答と現在の実装状況を組み合わせて回答を生成

## 出力形式

ユーザーの要望に応じて選択:

### テキスト出力

各質問と回答をMarkdownテーブルで表示。

### CSV出力

回答済みCSVファイルを `.claude/security-checklists/` に保存。
ファイル名: `セキュリティチェック_YYYYMMDD_filled.csv`

## カテゴリ別対応

### 【1】業務リスク対策

- データ保管期間、廃棄証明、代替策、保障規定
- 主に運用ポリシーに関する質問
- 参照: [past-answers.md](references/past-answers.md)

### 【2】システムリスク対策

- 暗号化、認証、ログ管理など技術的な質問
- コードベース調査が必要
- 参照: [codebase-patterns.md](references/codebase-patterns.md), [security-implementation.md](references/security-implementation.md)

### 【3】その他機能確認

- データ保存、メール機能など
- 機能の有無を確認
- 参照: [security-implementation.md](references/security-implementation.md)

### 【4】ユーザ管理方法

- アカウント追加/削除フロー
- 運用担当者情報
- 参照: [past-answers.md](references/past-answers.md)

## 対応するチェックシート形式

### 形式1: セキュリティチェック

- カテゴリ: 業務リスク対策、システムリスク対策、機能確認、ユーザ管理
- 参照: [past-answers.md](references/past-answers.md)

### 形式2: AI確認リスト

- カテゴリ: 個人情報・データ管理（同意取得、保管期間、第三者提供、セキュリティ対策、情報漏洩対応）、ITの対策（入力制御、LLM制御、出力制御、ログ）、人・組織の対策
- 参照: [ai-checklist-answers.md](references/ai-checklist-answers.md)

### 形式3: 情報システム外部サービスチェックシート

- カテゴリ: 事業所・事業、サービス基本特性、サポート内容、契約、情報システムセキュリティ、ハウジング環境
- 項目数: 41項目
- 参照: [past-answers.md](references/past-answers.md)

## 回答時の注意点

### 文体・表現

1. **技術用語を避ける**: 先方（顧客）が確認する書類のため、専門用語は使わない
   - ❌ GCS、Cloud Logging、Sentry、Slack
   - ✅ クラウドストレージ、ログ収集、エラー監視、即時通知
2. **丁寧な敬語**: 「〜しております」「〜の設定としております」
3. **企業固有情報を含めない**: 特定の顧客名や運用担当者名は記載しない

### 内容

1. **提供予定機能**: 「2026年3月までに提供予定」の機能は明記する
2. **オプション機能**: オプションで追加可能な機能は括弧書きで補足
3. **未対応機能**: 「現時点では提供しておりません」と明記
4. **不明な項目**: ユーザーに確認し、それでも不明な場合は保留としてスキップする
5. **LLMプロバイダー**: OpenAI社、Google社（Azure OpenAIではない）

## リソース

### references/

- [past-answers.md](references/past-answers.md) - セキュリティチェック回答テンプレート
- [ai-checklist-answers.md](references/ai-checklist-answers.md) - AI確認リスト回答テンプレート
- [codebase-patterns.md](references/codebase-patterns.md) - コードベース調査ガイド
- [security-implementation.md](references/security-implementation.md) - 現在の実装状況サマリ

### CSV格納場所

`.claude/security-checklists/` - 過去・新規のセキュリティチェックシートCSV

### 再発防止策

- [lessons-learned.md](lessons-learned.md) - 過去の失敗と再発防止策（チェック時に必ず確認）
