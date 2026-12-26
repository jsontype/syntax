# 現在の実装状況サマリ

AI面接プロジェクトのセキュリティ実装状況をまとめたドキュメント。

## 実装状況一覧

| カテゴリ       | 機能                 | 状態       | 備考                               |
| -------------- | -------------------- | ---------- | ---------------------------------- |
| 通信暗号化     | TLS 1.2/1.3          | 対応済     | Google-managed SSL証明書           |
| 保存時暗号化   | AlloyDB              | 対応済     | Google管理キーで暗号化             |
| 保存時暗号化   | Redis転送中          | 未対応     | transit_encryption_mode = DISABLED |
| 認証           | ログイン認証         | 対応済     | NextAuth + Cognito                 |
| 認証           | MFA                  | 2026/3予定 | オプション機能として提供予定       |
| アクセス制限   | IPアドレス制限       | 2026/3予定 | -                                  |
| アクセス制限   | 端末制限             | 未対応     | -                                  |
| アカウント管理 | 個別ID管理           | 対応済     | メールアドレスベース               |
| アカウント管理 | パスワードポリシー   | 対応済     | 8-32文字、大文字必須               |
| アカウント管理 | アカウントロック     | 対応済     | Cognito機能                        |
| 権限管理       | RBAC                 | 対応済     | 5段階ロール（バックエンド）        |
| ログ機能       | アクションログ       | 内部対応済 | Cloud Logging送信                  |
| ログ機能       | ログダウンロード     | 2026/3予定 | 顧客向けUI未提供                   |
| データ保存     | ファイルアップロード | 対応済     | GCS                                |
| メール         | 任意メール送信       | 機能無し   | システム通知のみ                   |

---

## 詳細説明

### 1. 通信経路の暗号化

**実装状況**: 対応済み

- **TLSバージョン**: TLS 1.2 / 1.3
- **証明書**: Google-managed SSL証明書（自動更新）
- **ロードバランサー**: Google Cloud Load Balancer
- **HTTPS強制**: HTTP→HTTPSリダイレクト設定済み

**関連コード**:

- `modules/load-balancer/main.tf`
- `modules/ssl_certificate/main.tf`

---

### 2. 保存データの暗号化

**実装状況**: 対応済み（一部注意点あり）

#### AlloyDB (PostgreSQL 15)

- **保存時暗号化**: Google管理キーで暗号化
- **バックアップ暗号化**: 対応済み
- **継続的バックアップ**: 14日間のリカバリウィンドウ

#### Redis (Memorystore)

- **転送中暗号化**: **未対応** (`transit_encryption_mode = DISABLED`)
- **ネットワーク**: Private Service Accessで保護

**関連コード**:

- `modules/alloy_db_init/main.tf`
- `modules/memorystore/main.tf`

---

### 3. 認証機能

**実装状況**: 対応済み

#### フロントエンド

- **NextAuth.js** + **AWS Cognito**
- **認証プロバイダー**:
  - Credentials Provider（メール/パスワード）
  - Loginless Provider（セッショントークン）
  - OAuth Provider（Google Sign-in）
- **JWT署名**: HS256（NEXTAUTH_SECRET使用）
- **タイミング攻撃対策**: サインアップで200ms最小応答時間

#### バックエンド

- **Firebase認証**: RBAC実装
- **5段階ロール**:
  - SUPER_ADMIN (Level 100)
  - HR_MANAGER (Level 80)
  - HR_STAFF (Level 60)
  - EVALUATOR (Level 40)
  - GUEST (Level 20)

**関連コード**:

- `src/app/api/auth/[...nextauth]/route.ts`
- `app/core/rbac/permissions.yaml`

---

### 4. パスワードポリシー

**実装状況**: 対応済み

- **文字数**: 8文字以上32文字以内
- **文字種**: 半角英数、大文字必須
- **アカウントロック**: Cognito標準機能で対応

---

### 5. ログ機能

**実装状況**: 部分対応

#### 内部ログ（対応済み）

- **アクションログ**: Cloud Loggingへ送信
  - ページ遷移
  - ユーザーアクション
  - JavaScriptエラー
  - ブラウザ情報
- **対話ログ**: GCSに保存

#### 顧客向け機能（2026/3予定）

- **操作ログUI**: 未提供
- **ログダウンロード**: 未提供

**関連コード**:

- `src/app/api/action-logs/route.ts`
- `app/services/dialogue_logger.py`

---

### 6. 提供予定機能（2026年3月）

| 機能              | 詳細                                   |
| ----------------- | -------------------------------------- |
| IPアドレス制限    | 接続元IPの制限機能                     |
| 多要素認証（MFA） | オプションで認証コードによる二段階認証 |
| 操作ログ表示      | 顧客向けログ表示UI                     |
| ログダウンロード  | CSV/JSONでのログエクスポート           |

---

### 7. シークレット管理

**実装状況**: 対応済み

- **Google Cloud Secret Manager**: APIキー、認証情報を一元管理
- **管理対象**:
  - データベースパスワード
  - OpenAI APIキー
  - Azure認証情報
  - NextAuthシークレット
  - Cognito認証情報

**関連コード**:

- `modules/secret/main.tf`

---

### 8. ネットワークセキュリティ

**実装状況**: 対応済み

- **VPC**: カスタムVPC、サブネット分離
- **Private Service Connect**: AlloyDB、RedisはPSC経由
- **Cloud NAT**: 外部通信用NAT Gateway
- **Cloud Armor**: WAF、DDoS保護（基本ルール）
- **ファイアウォール**: HTTP/HTTPSのみ許可

**関連コード**:

- `modules/network/main.tf`
- `modules/cloud-armor/main.tf`

---

## 最終更新

- **更新日**: 2026年1月
- **確認バージョン**: ilink-gcp-infra, terras-gcp-infra の最新コミット
