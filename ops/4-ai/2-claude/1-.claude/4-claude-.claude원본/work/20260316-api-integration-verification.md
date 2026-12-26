# 認証変更 本番環境検証ドキュメント

作成日: 2026-03-16

## 検証対象

認証の変更に関する本番環境での動作確認

## 検証環境

- 本番環境
- tsubasa管理画面: https://company.tsubasa.example/candidates
  - シークレットの作成はこちらから行う

---

## 0. 現状の動作確認

```sh
CLIENT_ID=
CLIENT_SECRET=
```

### 0-2. トークン取得 (GET)

```sh
curl -s "https://developers.entry-interview.tsubasa.example/api/v1/oauths/authorizations?client_id=${CLIENT_ID}&client_secret=${CLIENT_SECRET}"
```

- [x] GETでもアクセストークンが正常に返却されること

### 0-2b. DB確認（oauth_clients）

```sql
SELECT client_id, company_code, access_token, created_at, updated_at
FROM oauth_clients
WHERE client_id = '${CLIENT_ID}';
```

- [x] access_tokenがAPIレスポンスと一致すること
  - updated_atが更新されていることを確認

### 0-3. 求人一覧取得

```sh
curl -s -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  "https://developers.entry-interview.tsubasa.example/api/v1/oauths/jobs" | jq '.jobs | length'
```

- [x] 求人一覧が返却されること
  - 32件取得（company_code: jsontyper）

### 0-3b. CLIENT_ENTRY_ID取得（DB）

```sql
SELECT ja.applicant_id FROM job_applicants ja
JOIN jobs j ON ja.job_id = j.id
WHERE j.company_code = 'jsontyper'
  AND ja.applicant_id IS NOT NULL
  AND ja.deleted = false
LIMIT 1;
```

```sh
CLIENT_ENTRY_ID=
```

### 0-4. 候補者情報取得

```sh
curl -s -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  "https://developers.entry-interview.tsubasa.example/api/v1/oauths/job_candidates/${CLIENT_ENTRY_ID}" | jq 'keys'
```

- [x] 候補者情報が返却されること
  - report_submission_state: planned, company_report_url: null

### 0-5. 候補者閲覧画面

```
https://company.entry-interview.tsubasa.example/oauths/candidate?access_token={ACCESS_TOKEN}&client_entry_id={CLIENT_ENTRY_ID}
```

- [x] 候補者画面が正常に表示されること（提出済みステータスで確認）

---

## 1. API連携の変更

```sh
BASE_URL=https://developers.entry-interview.tsubasa.example
```

### 1-1. トークン取得 (POST /api/v1/oauths/authorizations)

```sh
curl -s -H "Accept: application/json" \
  -H "Content-Type: application/json" \
  -X POST -d "{\"client_id\":\"${CLIENT_ID}\",\"client_secret\":\"${CLIENT_SECRET}\"}" \
  "${BASE_URL}/api/v1/oauths/authorizations"
```

- [x] アクセストークンが正常に返却されること

### 1-2. トークン取得 (GET /api/v1/oauths/authorizations)

```sh
curl -s "${BASE_URL}/api/v1/oauths/authorizations?client_id=${CLIENT_ID}&client_secret=${CLIENT_SECRET}"
```

- [x] GETでもアクセストークンが正常に返却されること

### 1-3. 求人一覧取得 (GET /api/v1/oauths/jobs)

```sh
curl -s -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  "${BASE_URL}/api/v1/oauths/jobs" | jq '.jobs | length'
```

- [x] 取得したトークンで求人一覧が返却されること

### 1-4. 候補者情報取得 (GET /api/v1/oauths/job_candidates/${CLIENT_ENTRY_ID})

```sh
curl -s -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  "${BASE_URL}/api/v1/oauths/job_candidates/${CLIENT_ENTRY_ID}" | jq 'keys'
```

- [x] 取得したトークンで候補者情報が返却されること

### 1-5. 候補者閲覧画面 (ブラウザアクセス)

```
https://company.entry-interview.tsubasa.example/oauths/candidate?access_token=${ACCESS_TOKEN}&client_entry_id=${CLIENT_ENTRY_ID}
```

- [x] トークンとclient_entry_idを指定して候補者画面が正常に表示されること

---

## 2. 画面上の変更

- [x] tsubasa管理画面からシークレットの再作成が正常に行えること
- [x] 再作成後、APIでトークン取得が正常に動作すること

### 2-2. トークン取得 (GET /api/v1/oauths/authorizations)

```sh
curl -s "${BASE_URL}/api/v1/oauths/authorizations?client_id=${CLIENT_ID}&client_secret=${CLIENT_SECRET}"
```

- [x] GETでもアクセストークンが正常に返却されること
- [x] DBのaccess_tokenが更新されていること
- [x] 再発行後のトークンで求人一覧が取得できること（32件）
- [x] 再発行後のトークンで候補者閲覧画面が表示されること


---

## 3. 画面再発行後、GETでトークン取得する前の動作確認

画面で再発行済み（Access Token: 変更済み）
※ ACCESS_TOKENは旧トークンのまま検証する

### 3-1. 求人一覧取得

```sh
curl -s -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  "${BASE_URL}/api/v1/oauths/jobs" | jq '.jobs | length'
```

- [x] 旧トークンでは `Invalid or expired token` → 無効化されている
  - ※ DBのaccess_tokenは旧値のまま

### 3-2. 候補者情報取得

```sh
curl -s -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  "${BASE_URL}/api/v1/oauths/job_candidates/${CLIENT_ENTRY_ID}" | jq 'keys'
```

- [x] 旧トークンでは `Invalid or expired token` → 無効化されている

### 3-3. 候補者閲覧画面

```
https://company.entry-interview.tsubasa.example/oauths/candidate?access_token=${ACCESS_TOKEN}&client_entry_id=${CLIENT_ENTRY_ID}
```

- [x] 旧トークンでは「認証に失敗しました。」→ 無効化されている

---

## 検証結果・メモ

### お問い合わせ内容

上記検証を行い、再受検につきましては問題なく受検完了、結果閲覧まで確認できました。
一方トークン再発行を再度検証してみたのですが、遷移後「認証に失敗しました。」との表示となりました
トークン再発行後は最新のトークンで接続可能な認識なのですが、ご確認いただけますと幸いです。
下記URLで結果確認を行いましたので、お手数ですがご確認をお願いいたします。
(古いトークンでは接続ができるようでした)

①
https://company.entry-interview.tsubasa.example/oauths/candidate?access_token=${ACCESS_TOKEN}&client_entry_id=${CLIENT_ENTRY_ID_1}

②
https://company.entry-interview.tsubasa.example/oauths/candidate?access_token=${ACCESS_TOKEN}&client_entry_id=${CLIENT_ENTRY_ID_2}

### 検証から判明した事象

- 画面で再発行したトークン → 認証に失敗する
- DBに保存されている旧トークン → 接続できる
- 画面の再発行ではDBのaccess_tokenは更新されない
- 閲覧画面の認証はDBのaccess_tokenと照合している
- つまり、画面で再発行されたトークンとDBのトークンが不一致のため認証に失敗する

### お問い合わせ回答

> ご確認ありがとうございます
> ①
> ご認識の通り、tsubasa管理画面でAPI認証情報>client_id「再発行」を実行しましたが、
> 再発行したclient_idとclient_secretを用いて、i-webからauthorizationsを実行した認識です。
> ②
> developers.entry-interview.tsubasa.jpだとアクセストークンが返却されず、/api.tsubasa.jpで実行するとアクセストークンが返却されました。
>
> ```
> $ curl -s "https://developers.entry-interview.tsubasa.example/api/v1/oauths/authorizations?client_id=${NEW_CLIENT_ID}&client_secret=${CLIENT_SECRET}"
> {"detail":"Unregistered client_id"}
>
> $ curl -s "https://api.tsubasa.example/api/v1/oauths/authorizations?client_id=${NEW_CLIENT_ID}&client_secret=${CLIENT_SECRET}"
> {"access_token":"${ACCESS_TOKEN}"}
> ```

### 原因分析

- wing external-api（developers.entry-interview.tsubasa.example）はtsubasa API（api.tsubasa.example）へのプロキシ
- authorizations実行時にclient_idでwing側DBを検索し、取得したトークンを保存する
- tsubasa管理画面でclient_idを再発行すると、client_id自体が新しい値に変わる
- wing側DBには旧client_idしか登録されていないため、新client_idで`Unregistered client_id`になる
- tsubasa側でclient_idが変更された際にwing側DBを同期する仕組みがない

### 対応: wing側DBのclient_id更新

```sql
-- company_code一覧
SELECT client_id, company_code, updated_at
FROM oauth_clients
ORDER BY company_code;

-- 対象の現状確認
SELECT client_id, company_code, access_token, created_at, updated_at
FROM oauth_clients
WHERE company_code = 'humanage';

-- client_idを更新
UPDATE oauth_clients
SET client_id = '${NEW_CLIENT_ID}',
    access_token = NULL,
    updated_at = NOW()
WHERE client_id = '${OLD_CLIENT_ID}'
  AND company_code = 'humanage';
```
