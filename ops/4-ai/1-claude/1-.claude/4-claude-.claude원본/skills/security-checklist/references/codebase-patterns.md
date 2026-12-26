# コードベース調査ガイド

セキュリティチェックシートの質問に回答する際に確認すべきコードの場所と検索パターン。

## Frontend (ilink-frontend)

### 認証関連

| 機能               | ファイルパス                              | 確認内容                         |
| ------------------ | ----------------------------------------- | -------------------------------- |
| NextAuth設定       | `src/app/api/auth/[...nextauth]/route.ts` | 認証プロバイダー、セッション管理 |
| ミドルウェア       | `src/middleware.ts`                       | 認証ガード、ルート保護           |
| 認証ガード         | `src/middleware/auth-guard.ts`            | トークン検証                     |
| サインアップ       | `src/app/api/auth/signup/route.ts`        | ユーザー登録、タイミング攻撃対策 |
| パスワード変更     | `src/app/api/change-password/route.ts`    | パスワード変更フロー             |
| パスワードリセット | `src/app/api/forgot-password/route.ts`    | リセットフロー                   |

### 暗号化・セキュリティ

| 機能               | ファイルパス                | 確認内容           |
| ------------------ | --------------------------- | ------------------ |
| セッショントークン | `src/libs/session-token.ts` | JWT署名 (HS256)    |
| Redis接続          | `src/libs/redis.ts`         | キャッシュ接続設定 |

### ログ機能

| 機能              | ファイルパス                          | 確認内容               |
| ----------------- | ------------------------------------- | ---------------------- |
| アクションログAPI | `src/app/api/action-logs/route.ts`    | Cloud Loggingへの送信  |
| ログフック        | `src/hooks/use-action-logger.hook.ts` | クライアント側ログ収集 |

### データベース

| 機能            | ファイルパス                      | 確認内容                 |
| --------------- | --------------------------------- | ------------------------ |
| Prismaスキーマ  | `prisma/schema.prisma`            | AlloyDB用スキーマ        |

### ファイルアップロード

| 機能               | ファイルパス                              | 確認内容               |
| ------------------ | ----------------------------------------- | ---------------------- |
| 履歴書アップロード | `src/app/api/upload-resume-file/route.ts` | GCS/S3へのアップロード |

---

## Backend (ilink-ai-backend)

### 認証・認可

| 機能         | ファイルパス                                   | 確認内容                 |
| ------------ | ---------------------------------------------- | ------------------------ |
| RBAC設定     | `app/core/rbac/`                               | Firebase認証、ロール管理 |
| 権限定義     | `app/core/rbac/permissions.yaml`               | 5段階ロール定義          |
| 認証依存性   | `app/core/rbac/dependencies.py`                | FastAPI依存性注入        |
| 認証サービス | `app/core/cognitive_services_authenticator.py` | Azure/AWS認証連携        |

### ログ機能

| 機能     | ファイルパス                      | 確認内容          |
| -------- | --------------------------------- | ----------------- |
| 対話ログ | `app/services/dialogue_logger.py` | GCSへのログ保存   |
| ログ設定 | `app/core/logger/logging.yaml`    | Cloud Logging統合 |

### CORS・セキュリティ

| 機能         | ファイルパス           | 確認内容                     |
| ------------ | ---------------------- | ---------------------------- |
| メインアプリ | `app/main.py`          | CORS設定、エラーハンドリング |
| 設定         | `app/core/settings.py` | 環境別設定                   |

---

## Infrastructure (ilink-gcp-infra, terras-gcp-infra)

### TLS/SSL

| 機能             | ファイルパス                      | 確認内容             |
| ---------------- | --------------------------------- | -------------------- |
| ロードバランサー | `modules/load-balancer/main.tf`   | HTTPS設定            |
| SSL証明書        | `modules/ssl_certificate/main.tf` | Google-managed証明書 |

### データベース暗号化

| 機能    | ファイルパス                    | 確認内容                   |
| ------- | ------------------------------- | -------------------------- |
| AlloyDB | `modules/alloy_db_init/main.tf` | 保存時暗号化、バックアップ |

### ネットワークセキュリティ

| 機能        | ファイルパス                  | 確認内容                          |
| ----------- | ----------------------------- | --------------------------------- |
| VPC         | `modules/network/main.tf`     | VPC、サブネット、ファイアウォール |
| Cloud Armor | `modules/cloud-armor/main.tf` | WAF、DDoS保護                     |

### シークレット管理

| 機能           | ファイルパス             | 確認内容              |
| -------------- | ------------------------ | --------------------- |
| Secret Manager | `modules/secret/main.tf` | APIキー、認証情報管理 |

### サービスアカウント

| 機能         | ファイルパス         | 確認内容 |
| ------------ | -------------------- | -------- |
| Cloud Run SA | `modules/sa/main.tf` | 権限設定 |

---

## 検索パターン

### 認証関連を調べる

```bash
grep -r "NextAuth\|Cognito\|Firebase" --include="*.ts" --include="*.py"
```

### 暗号化を調べる

```bash
grep -r "encrypt\|TLS\|SSL\|HS256" --include="*.ts" --include="*.tf"
```

### ログ機能を調べる

```bash
grep -r "action-log\|Cloud.*Logging\|dialogue_logger" --include="*.ts" --include="*.py"
```

### パスワードポリシーを調べる

```bash
grep -r "password\|PasswordPolicy" --include="*.ts" --include="*.py"
```
