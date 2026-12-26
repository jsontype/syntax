# QA確認観点の実例パターン (wing monorepo)

このファイルは、wing monorepo（company-web / external-api / infra）の典型的なQA確認観点パターンを収録しています。
URL は書き方の例です。実際に書く募集は、SKILL.md の Step 5「募集を DB で確かめる」の手順で確かめます。

## 環境の種類

| 環境 | 説明 | 使用場面 |
|------|------|----------|
| 企業管理画面（全環境） | company-web 全体 | 共通コンポーネント、認証、基盤変更 |
| 企業管理画面（個別ページ） | 特定ルートのみ | jobs/dashboard/edit、company-report 等 |
| ATS連携 | OAuth/ATS 連携 | `(ats)` ルート、external-api 経由のフロー |
| インフラ（QA環境） | development 環境 | `infra/environments/development` |
| インフラ（ステージング） | staging 環境 | `infra/environments/staging` |
| インフラ（本番環境） | production 環境 | `infra/environments/production` |

## パターン別の観点テンプレート

### パターン1: 企業管理画面 UI/UX 変更

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・Figmaに記載のデザインが反映されていること
・PC、モバイル端末で表示に問題がないこと
・既存のページに影響がないこと

▪️ URL
・QA環境：https://company.development.nest.tsubasa-dev.example/{該当ページ}
・本番環境：https://company.entry-interview.tsubasa.example/{該当ページ}
```

### パターン2: 募集ダッシュボード変更（`/jobs/[jobCode]/dashboard`）

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・タブ（applicants / interview-logs / agenda）が正常に動作すること
・応募者一覧/面接ログ/アジェンダの表示に問題がないこと
・既存の募集データで表示崩れがないこと

▪️ URL
・QA環境：https://company.development.nest.tsubasa-dev.example/jobs/{jobCode}/dashboard
・本番環境：https://company.entry-interview.tsubasa.example/jobs/{jobCode}/dashboard
```

### パターン3: 面接レポート変更（`/company-report/[sessionId]`）

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・レポートが正常に表示されること
・標準レポート / カスタムレポート（custom/{company}）の両方を確認
・既存セッションのレポートで表示崩れがないこと

▪️ URL
・QA環境：https://company.development.nest.tsubasa-dev.example/company-report/{sessionId}
・本番環境：https://company.entry-interview.tsubasa.example/company-report/{sessionId}
```

### パターン4: 募集編集（`/jobs/[jobCode]/edit`）

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・募集情報の編集・保存が正常に動作すること
・バリデーションが仕様通りに機能すること
・既存募集に影響がないこと

▪️ URL
・QA環境：https://company.development.nest.tsubasa-dev.example/jobs/{jobCode}/edit
・本番環境：https://company.entry-interview.tsubasa.example/jobs/{jobCode}/edit
```

### パターン5: ATS / OAuth 連携変更

```
▪️ 環境
・ATS連携（全環境）

▪️ 観点
・OAuth 候補者登録（/oauth/candidate）が正常に動作すること
・OAuth 経由のレポート表示（/oauth/report/{sessionId}）が正常であること
・既存連携先に影響がないこと
・トークン期限切れ時の挙動が適切であること
```

### パターン6: company-web BFF API 変更（`src/app/api/`）

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・API を呼び出すフロント画面で正常に表示・動作すること
・認証（getServerSession）が機能していること
・企業境界（companyCode）を越えてアクセスできないこと
・後方互換性が保たれていること

▪️ URL
・QA環境：{API を呼ぶページのURL}
・本番環境：{API を呼ぶページのURL}
```

### パターン7: external-api 変更

```
▪️ 環境
・ATS連携（全環境）

▪️ 観点
・ATS からのアクセストークン認証が成功すること
・期待通りのレスポンスがフロント側で利用できること
・後方互換性が保たれていること
・ログ・モニタリングに異常がないこと
```

### パターン8: 認証・ミドルウェア変更（`middleware.ts`, `auth.server.ts`）

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・各種ページにおける遷移・認証制御が正しく行われていること
・直リンクでログイン後のページに着地しないこと（未ログイン時のリダイレクト）
・API ルートの JWT 署名検証が機能していること
・PCとモバイルでの動作確認

▪️ URL
・QA環境：https://company.development.nest.tsubasa-dev.example/
・本番環境：https://company.entry-interview.tsubasa.example/
```

### パターン9: DB スキーマ同期（wing-frontend からの schema 反映）

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・wing-frontend の schema 変更が db:setup で company-web に正しく同期されていること
・実 DB のマイグレーション適用は wing-frontend 側で完了していること
・既存データの読み書きに問題がないこと
・新しいカラムを利用する画面/API が想定通り動作すること
```

### パターン10: インフラ変更（Terraform）

```
▪️ 環境
・{対象環境}

▪️ 観点
・terraform plan に想定外の差分がないこと
・apply 後の主要リソースが想定通り構成されていること（Cloud Run / AlloyDB / シークレット等）
・対象環境のアプリケーションが正常に起動・動作すること
・関連メトリクス・ログに異常がないこと

▪️ URL
・対象環境のスモークURL
```

### パターン11: 依存ライブラリ更新（Next.js, React, Prisma 等）

```
▪️ 環境
・企業管理画面（全環境）

▪️ 観点
・ビルドが成功すること
・主要画面（home / jobs / dashboard / company-report / oauth）が正常に表示されること
・認証フローが正常に機能すること
・コンソールエラー/警告が増えていないこと

▪️ URL
・QA環境：https://company.development.nest.tsubasa-dev.example/
・本番環境：https://company.entry-interview.tsubasa.example/
```

### パターン12: バグ修正

```
▪️ 環境
・{該当環境}

▪️ 観点
・報告された不具合の再現手順で正常動作すること
・修正による副作用がないこと
```

## 確認項目の共通パターン

### 必ず確認すべき項目
- 正常系の動作確認
- 異常系（エラー時）の動作確認
- 既存機能への無影響確認
- 権限制御（ログイン / 企業境界 / OAuth トークン）の確認

### 端末別確認
- PC（Chrome）
- モバイル（iPhone/Android）

### 環境別確認
- QA環境（development）での確認
- ステージング環境での確認（必要に応じて）
- 本番環境での確認（リリース後）
