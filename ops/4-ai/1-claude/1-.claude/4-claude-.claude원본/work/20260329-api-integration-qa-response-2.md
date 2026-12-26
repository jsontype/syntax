# API連携に関する追加確認事項への回答

## 前提事項

- 先方にはAPI仕様書 v1（2025/10/29版）を提供済み
- 現在の最新版は v5（2026/02/25版）であり、APIパスやHOST URL等に変更あり
- 前回回答（2026/03/11）の継続質問

---

## 回答案

### ① job_code について

#### a. job_codeの概念

job_codeは「求人」を識別するユニークコードです。1つのjob_codeが1つの求人（募集ポジション）に対応します。例えば「2026年度 新卒採用」「中途採用 エンジニア」といった単位で1つのjob_codeが割り当てられます。

#### b. データのライフサイクル

- **作成**: harutaka管理画面より求人を作成する際に設定されます。
- **変更**: job_code自体は作成後に変更されません。求人の有効/無効の切り替え（is_active）や利用期間（start_date / end_date）の設定は管理画面から可能です。
- **削除**: 論理削除方式です。管理画面から求人を削除した場合、APIからは参照不可となります。

#### c. 想定される運用フロー

harutaka管理画面にて、企業のご担当者様が求人を作成・管理いただく運用を想定しております。API連携開始前にharutaka管理画面で求人を作成し、そのjob_codeをATS側に連携いただく流れとなります。なお、求人一覧取得API（`GET /api/v1/oauths/jobs`）を使用して、現在有効なjob_codeの一覧をプログラム的に取得することも可能です。

---

### ② 事業者コード について

#### a. 事業者コードの概念

事業者コードはATS事業者を識別するコードです。ATS事業者単位で1つ割り当てられます（契約単位ではありません）。

#### b. どのように決定・提供されるか

事業者コードは弊社側で発行し、ATS事業者様にご提供いたします。連携開始時に個別にお伝えいたしますので、貴社向けの事業者コードは別途ご案内させていただきます。

---

### ③ company_code について

#### a. company_codeの概念

はい、ご認識の通りです。company_codeはharutaka利用企業単位の識別子です。1つの企業（harutakaのご契約企業）に対して1つのcompany_codeが割り当てられます。

#### b. どのように決定・提供されるか

company_codeは企業がharutakaを契約する際に決定されます。harutaka管理画面からの直接確認に加え、認証API（`POST /api/v1/oauths/authorizations`）で取得したaccess_tokenを使用して求人一覧API（`GET /api/v1/oauths/jobs`）を呼び出すことで、レスポンスに含まれるcompany_codeから確認することも可能です。

---

### ④ 往路POST と POST /api/v1/job_candidates の関係

仕様書に記載の2つのPOSTは、**異なる連携方式（公募 / 事前応募者登録）** に対応しています。

AI面接では、応募者の受検方式として以下の2つをご用意しております。

- **公募方式**: ATS画面から応募者のブラウザを直接AI面接へリダイレクトさせる方式です。往路POSTを使用します。
- **事前応募者登録方式**: ATS側のサーバーからAPIで候補者を事前登録し、受検用URLを取得して応募者に別途案内する方式です。`POST /api/v1/oauths/job_candidates` を使用します。

#### a. 本番の連携フローでは往路POSTのみで完結するか

**公募方式の場合は、往路POST（ブラウザリダイレクト方式）のみで連携フローは完結します。** ATS側の画面から応募者のブラウザを往路POSTでリダイレクトさせることで、ATS側で管理するclient_entry_idとAI面接側のユーザーIDの紐付け、およびAI面接画面への遷移が一括で行われます。

一方、**事前に応募者を登録して対応する方式の場合は、`POST /api/v1/oauths/job_candidates` を使用します。** この場合、APIのレスポンスで受検用URL（`interview_url`）が返却されますので、そのURLを応募者に別途ご案内いただく流れとなります。

#### b. POST /api/v1/oauths/job_candidates はどのような用途・場面で使用するものか

`POST /api/v1/oauths/job_candidates` は**事前応募者登録方式（サーバー間連携）**で使用するAPIです。ATS側のサーバーから候補者情報（name, email, client_entry_id, job_code）を送信して事前登録を行い、レスポンスで受検用URLを取得します。取得したURLは、ATS事業者様から応募者へ別途ご案内いただく運用となります。

まとめると、**公募方式（往路POST）と事前応募者登録方式（API POST）の2つの連携パターン**をご用意しております。貴社の運用に合わせていずれかをお選びいただけます。

---

### ⑤ 同一client_entry_idでの再POST時の動作

**b. 既存データの返却（冪等性あり）** となります。

同一の候補者（企業 × 事業者コード × client_entry_id の組み合わせ）が既に登録されている場合、エラーにはならず、既存の登録データ（interview_url等）をそのまま返却します。

ただし、**応募者の受験状況によって動作が異なります**。該当のuser_idで既にAI面接が提出済みの場合は、同じ受検用URLにアクセスしても再受験はできません。再受験が必要な場合は別途ご相談ください。

---

### ⑥ client_entry_id の採番ルール

以下の制約がございます。

#### a. 文字数の上限・下限

- **上限**: 255文字
- **下限**: 1文字以上（空文字不可）

#### b. その他のフォーマット制約

- 文字種の制約はございません。英数字、ハイフン、アンダースコア等をご利用いただけます。
- **数値での採番も問題ございません。** RPM側で数値を採番される場合はそのままご利用いただけます。
- 同一企業・同一事業者内でユニークである必要があります。

---

## 調査結果

### 調査対象ファイル

| ファイル | 内容 |
|---------|------|
| `services/external-api/docs/api-spec/20251029_AI面接_外部連携API.md` | 先方提供済みAPI仕様書 (v1) |
| `services/external-api/docs/api-spec/20260225_AI面接_外部連携API.md` | 最新API仕様書 (v5) |
| `services/external-api/app/api/v1/oauths/job_candidates.py` | 候補者管理APIエンドポイント |
| `services/external-api/app/services/job_candidates/main.py` | 候補者サービスロジック |
| `services/external-api/app/models/job.py` | Jobモデル（job_codeの定義） |
| `services/external-api/app/models/job_applicant.py` | JobApplicantモデル（client_entry_idの定義） |
| `services/external-api/app/models/temporary_ats_session.py` | TemporaryAtsSessionモデル（事前登録セッション） |
| `services/external-api/app/models/oauth_client.py` | OauthClientモデル（company_codeマッピング） |

### 各回答の論拠

#### ① job_code

- `Job.code`: `Column(String(191), unique=True, nullable=False)` — DB上で一意制約あり（`services/external-api/app/models/job.py:32`）
- 求人検索ロジック: `Job.code == job_code AND deleted = False AND is_active = True` でフィルタ（`services/external-api/app/services/job_candidates/main.py:241-256`）
- v5仕様書の求人一覧レスポンス例に `"job_code": "job001"`, `"title": "2026年度 新卒採用"` 等が記載（`20260225_AI面接_外部連携API.md:200-219`）
- `is_active`フラグと`UsagePeriod`（利用期間）リレーションにより有効/無効・期間管理が可能

#### ② 事業者コード

- v5仕様書記載: `POST https://app.entry-interview.harutaka.jp/{事業者コード}?company_code=xxx&job_code=yyy`（`20260225_AI面接_外部連携API.md:259`）
- コード上では`ats_integration`に対応。現在AOL連携では `ats_integration = "aol"` を固定値として使用（`services/external-api/app/api/v1/oauths/job_candidates.py:96`）
- 面接URL生成: `{APP_URL}/{ats_integration}?company_code={company_code}&job_code={job_code}`（`services/external-api/app/services/job_candidates/main.py:284-285`）

#### ③ company_code

- `OauthClient`モデル: `client_id → company_code` のマッピングを管理（`services/external-api/app/models/oauth_client.py:25-29`）
- `Company`テーブルの`code`カラムへの外部キー制約あり
- 認証フロー: access_token → OauthClient検索 → company_code取得 → TokenPayloadに格納（`services/external-api/app/core/auth.py`）
- 求人一覧APIレスポンスに`company_code`フィールド含む（v5仕様書`20260225_AI面接_外部連携API.md:191`）

#### ④ 往路POST と POST /api/v1/job_candidates の関係

- 2つの連携方式に対応:
  - **公募方式**: 往路POST（ブラウザリダイレクト）→ 応募者が直接AI面接へ遷移
  - **事前応募者登録方式**: `POST /api/v1/oauths/job_candidates`（サーバー間API）→ 受検用URLを返却し、別途応募者に案内
- v1仕様書（先方提供済み）:
  - 「往路：応募者情報の送付」セクションにブラウザリダイレクト方式（公募）を記載（`20251029_AI面接_外部連携API.md:190-204`）
  - 「疎通確認の手引き」セクションに `POST /api/v1/job_candidates` のcurl例を記載（`20251029_AI面接_外部連携API.md:251-264`）
- 実装: `POST /api/v1/oauths/job_candidates` は事前応募者登録APIとして実装済み。`registration_type='pre_registered'`として保存（`services/external-api/app/services/job_candidates/main.py:122`）
- 公募方式は`registration_type='open'`、事前登録方式は`registration_type='pre_registered'`で管理（`temporary_ats_session.py:44-45`）

#### ⑤ 同一client_entry_idでの再POST時の動作

- docstring明記: 「同一の候補者（企業 x ATS x client_entry_id）が既に登録されている場合は、既存データを返却します（冪等性）」（`job_candidates.py:80-81`）
- 実装: `_find_existing_pre_registered_session()` で既存の有効セッションを検索し、存在すれば既存データを返却（`services/external-api/app/services/job_candidates/main.py:96-104`）
- DBユニーク制約: `(company_code, ats_integration, compound_id, registration_type)` の組み合わせで一意（`temporary_ats_session.py:49-55`）

#### ⑥ client_entry_id の採番ルール

- `JobApplicant.applicant_id`: `Column(String(255), nullable=False)` — 最大255文字（`job_applicant.py:32`）
- `TemporaryAtsSession.compound_id`: `Column(String(255), nullable=False)` — 最大255文字（`temporary_ats_session.py:28`）
- `JobCandidateCreateRequest.client_entry_id`: `str`型のみ、バリデーション制約なし（`job_candidates.py:42`）
- 文字種制約: Pydanticスキーマ・モデル定義ともに正規表現等の制約なし。任意の文字列を受付可能
