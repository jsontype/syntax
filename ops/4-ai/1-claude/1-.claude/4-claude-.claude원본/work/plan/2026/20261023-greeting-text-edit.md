# 開始の挨拶・締めのあいさつの編集 実装計画

作成日: 2026-10-23
最終更新: 2026-11-05
ステータス: 進行中

## このファイルの役割

issue #2892（開始時・終了時の挨拶文言を切り替えられるようにする）の設計と実装 TODO、既存データを書き換える SQL を置く。親 issue は #2887（【10月】SMBパッケージ対応）。事実は [research](../../research/2026/20261023-greeting-text-edit.md)、論点と決定は [discussion](../../discussion/2026/20261023-greeting-text-edit.md)。2026-11-04 のデザイン調整（discussion の論点 8〜12）の設計・TODO・SQL もここに置く。

## PR

| リポジトリ | PR | リリース |
|---|---|---|
| ilink | https://github.com/jsontyper/ilink/pull/3411 feat(company-web): 開始の挨拶・締めのあいさつを管理画面で編集できるようにする | release/20261104 |
| ilink-ai-backend | https://github.com/jsontyper/ilink-ai-backend/pull/2490 管理画面で編集した開始の挨拶・締めのあいさつがあればその文を話す | release/20261104 |
| ilink | https://github.com/jsontyper/ilink/pull/3536 feat(company-web): 挨拶の編集を「変数を挿入」から {} の文字を入れる入力欄にする | release/20261111 |
| ilink-ai-backend | https://github.com/jsontyper/ilink-ai-backend/pull/2543 挨拶の目印 {応募者名} を管理画面の表記に合わせて {応募者氏名} に改める（1 弾目） | release/20261111 |
| ilink-ai-backend | https://github.com/jsontyper/ilink-ai-backend/pull/2544 旧目印 {応募者名} の置き換えを外す（挨拶の目印改名の 2 弾目） | release/20261118 |

## SQL を実行する日

| 日付 | 環境 | SQL | タイミング |
|---|---|---|---|
| 11/04（実行済み） | 本番 | 開始の挨拶の固定文を空にする（全件） | release/20261104 の本番リリースの直前と直後 |
| 11/11 | 本番 | 保存済みの `{応募者名}` を `{応募者氏名}` に書き換える（全件） | 1 弾目の本番リリース（ilink #3536・ilink-ai-backend #2543）の直後 |
| 11/18 | 本番 | 保存済みの `{応募者名}` を `{応募者氏名}` に書き換える（全件・11/11 と同じ） | 2 弾目の本番リリース（ilink-ai-backend #2544）の直前 |
| 1 弾目を release/20261111 にマージし、release/20261215 に backmerge した日 | dev・staging | 保存済みの `{応募者名}` を `{応募者氏名}` に書き換える（全件） | 1 弾目が dev・staging に出たあと |
| ilink-ai-backend #2544 を release/20261118 にマージする日 | dev・staging | 保存済みの `{応募者名}` を `{応募者氏名}` に書き換える（全件・上と同じ） | #2544 を release/20261215 に backmerge する直前 |

dev・staging は、ai-backend が release/20261215 から出るため、本番より先に変わる。日付ではなく、マージと backmerge の時機で流す。

## 設計

### company-web（管理画面）

- 鉛筆ボタンは、`access_code` 付き かつ AI面接ステップの面接画面の行（`job_route_urls`）の URL に `tts_ver=v2-streaming` が付いているときだけ出す。環境変数は見ない
- `initial_question` が空の行は、今の yaml の文を目印つきで表示する（開始の挨拶は面接の種類ごとの文、締めのあいさつはマスタの既定の文）
- 保存すると、目印は `{応募者氏名}` などの文字のまま `initial_question` に入る（release/20261104 の形では `{応募者名}`）
- 挨拶の保存は、既存の 1 行更新の API（PUT `interview-config/[sectionId]`）を使う。アジェンダ全体を作り直す PUT はテンプレートからの新規作成時だけなので、挨拶の送り直しはしない
- アジェンダ v1 の画面も、開始の挨拶の行が空なら v2 と同じ目印つきの文を表示する（編集はさせない）
- 開始の挨拶の行に、マスタの置換文字列を固定値で埋めた文（`resolveSectionInitialQuestion`）を保存しないようにする。今は保存のたびに「田中美咲」の文が入り直す

### ai-backend（面接）

- `JobInterviewSection` のモデルに `initial_question` を足し、`InterviewConfigResolver` で先頭（開始）と末尾（締め）の行の値を読む
- 開始の挨拶: 値があれば、`greeting_*_start` の yaml の文の代わりにその文を使う。`{時間帯の挨拶}` → `{greeting}`、`{面接官名}` → `{interviewer_name}`、`{応募者名}` → 応募者名に置き換える
- 締めのあいさつ: 値があれば、`closing.yaml` で AI に作らせる代わりにその文を目印を置き換えて話す
- 値が無いとき（既存の募集すべて）は今までどおり

### デザイン調整（discussion の論点 8〜11）

- company-web: 入力欄は component-ui の Dropdown（変数を挿入）と TextArea にする。目印は文字のまま保存する
- company-web: 変数の挿入と、改行を含む文の貼り付けは `document.execCommand('insertText')` で入れ、ブラウザの「元に戻す」の履歴に残す。使えないブラウザでは値を直接入れる（その場合は元に戻せない）
- company-web: 改行は入れない。Enter を止め、貼り付けた文の改行は取り除く。日本語変換中の Enter は止めない
- company-web: 開始の挨拶の先頭の固定（`lockedLeadingKey`）を外し、開始・締めとも 3 つの変数を渡す
- ai-backend 1 弾目: `_fill_initial_question_placeholders` の置き換えキーを `{応募者氏名}` にし、`{応募者名}` も同じ値で置き換える
- ai-backend 2 弾目: `{応募者名}` の置き換えを外す

## 実装 TODO

- [x] company-web: 挨拶の欄のデザイン（鉛筆ボタン・チップの入力欄）
- [x] company-web: 鉛筆ボタンの表示条件（`access_code`・`tts_ver=v2-streaming`）
- [x] company-web: 開始・締めの保存（1 行更新の API）
- [x] company-web: アジェンダ v1 の画面で、空の開始の挨拶を目印つきの文で表示する
- [x] company-web: 開始の挨拶の行に固定文を保存しない（`interview-config/route.ts` の `resolveSectionInitialQuestion`）
- [x] ai-backend: `initial_question` を読み、開始・締めで値があればその文を話す
- [ ] dev で SQL を実行し、既存の募集の挨拶が変わらないことを確かめる
- [x] 本番で SQL を実行する（リリースの直前と直後。11/04 に実行済み）
- [ ] E2E: `tts_ver=v2-streaming` の募集で、書き換えた開始・締めの文を話すこと
- [x] company-web: 入力欄を「変数を挿入」と TextArea にし、目印を `{応募者氏名}` に改め、先頭の固定を外す（ilink #3536）
- [x] company-web: 変数の挿入と改行入りの貼り付けを Cmd+Z で戻せるようにする（ilink #3536）
- [x] ai-backend: 1 弾目（ilink-ai-backend #2543）
- [x] ai-backend: 2 弾目（ilink-ai-backend #2544）
- [x] ilink-ai-backend に release/20261118 を作る（release/20261112 から）
- [ ] 1 弾目の本番リリース（11/11）: ilink-ai-backend #2543 を先に（同時でも可）、ilink #3536 を出す
- [ ] `{応募者名}` を書き換える SQL を流す（「SQL を実行する日」の 4 回）
- [ ] 2 弾目の本番リリース（11/18）: ilink-ai-backend #2544 を出す
- [ ] discussion の論点 12（既定の文に `{時間帯の挨拶}` を自動で足す処理）を決める

## SQL: 開始の挨拶の固定文を空にする

### 実行の順番

company-web と ai-backend は同時にリリースする。リリースまでの切り替え用の処理は入れない。

| 順 | タイミング | 実行する SQL | 理由 |
|---|---|---|---|
| 1 | リリースの直前 | 全件 | リリース後に、既存の募集が固定文（「こんにちは」「田中美咲」）を話さないようにする |
| 2 | リリースの直後 | 全件（1 と同じ SQL） | 1 とリリースの間に、旧コードがテンプレートからのアジェンダ作成で入れた固定文を空にする |

### 全件

固定文が入っている開始の挨拶の行をすべて空にする。

```sql
BEGIN;
-- 変更前
SELECT j.company_code, j.code AS job_code, count(*)
FROM job_interview_sections jis, interview_section_masters ism, job_interview_configs jic, jobs j
WHERE ism.id = jis.section_master_id
  AND jic.id = jis.job_interview_config_id
  AND j.id = jic.job_id
  AND ism.category = 'opening'
  AND jis.initial_question LIKE 'こんにちは。本日、面接を担当する田中美咲です。%'
GROUP BY j.company_code, j.code
ORDER BY j.company_code, j.code;

UPDATE job_interview_sections jis
SET initial_question = NULL,
    updated_at = now()
FROM interview_section_masters ism, job_interview_configs jic, jobs j
WHERE ism.id = jis.section_master_id
  AND jic.id = jis.job_interview_config_id
  AND j.id = jic.job_id
  AND ism.category = 'opening'
  AND jis.initial_question LIKE 'こんにちは。本日、面接を担当する田中美咲です。%';

-- 変更後（0 件になること）
SELECT j.company_code, j.code AS job_code, count(*)
FROM job_interview_sections jis, interview_section_masters ism, job_interview_configs jic, jobs j
WHERE ism.id = jis.section_master_id
  AND jic.id = jis.job_interview_config_id
  AND j.id = jic.job_id
  AND ism.category = 'opening'
  AND jis.initial_question LIKE 'こんにちは。本日、面接を担当する田中美咲です。%'
GROUP BY j.company_code, j.code
ORDER BY j.company_code, j.code;
-- COMMIT;
-- ROLLBACK;
```

## SQL: 保存済みの `{応募者名}` を `{応募者氏名}` に書き換える

本番では 11/11（1 弾目の本番リリースの直後）と 11/18（2 弾目の本番リリースの直前）の 2 回流す。dev・staging は、1 弾目を release/20261215 に backmerge した日と、2 弾目を release/20261215 に backmerge する直前の 2 回流す。対象は、開始の挨拶・締めのあいさつの行（マスタの category が `opening` / `closing`）で、`initial_question` に `{応募者名}` を含む行。論理削除の行も書き換える（面接では読まれないので害は無い）。変更前の SELECT は `deleted` で分けて出す。

### 本番で流す順番

| 順 | 日付 | 実行すること | 理由 |
|---|---|---|---|
| 1 | 11/11 | 1 弾目を出す。ilink-ai-backend #2543 を先に（同時でも可）、ilink #3536 | #2543 は両方の目印を置き換える。管理画面が先に出ると、その間に保存された `{応募者氏名}` を今の ai-backend が文字のまま読む |
| 2 | 11/11（1 の直後） | SQL（全件） | 1 より前に流すと、今の本番の ai-backend は `{応募者氏名}` を置き換えず、文字のまま読む |
| 3 | 11/18（4 の直前） | SQL（全件・2 と同じ） | 2 のあと、手で `{応募者名}` と打って保存された挨拶も書き換える |
| 4 | 11/18 | 2 弾目（ilink-ai-backend #2544）を出す | 3 で `{応募者名}` が 0 件になってから、置き換えを外す |

3 の変更前の SELECT が 1 件以上なら、面接の最長時間ぶん空けてから 4 に進む。面接は開始時に締めの文を読み込んで持つため、3 より前に始まった面接は `{応募者名}` のままの文を持っている。

### 全件

```sql
BEGIN;
-- 変更前
SELECT j.company_code, j.code AS job_code, ism.category, jis.deleted, count(*)
FROM job_interview_sections jis, interview_section_masters ism, job_interview_configs jic, jobs j
WHERE ism.id = jis.section_master_id
  AND jic.id = jis.job_interview_config_id
  AND j.id = jic.job_id
  AND ism.category IN ('opening', 'closing')
  AND jis.initial_question LIKE '%{応募者名}%'
GROUP BY j.company_code, j.code, ism.category, jis.deleted
ORDER BY j.company_code, j.code, ism.category, jis.deleted;

UPDATE job_interview_sections jis
SET initial_question = REPLACE(jis.initial_question, '{応募者名}', '{応募者氏名}'),
    updated_at = now()
FROM interview_section_masters ism
WHERE ism.id = jis.section_master_id
  AND ism.category IN ('opening', 'closing')
  AND jis.initial_question LIKE '%{応募者名}%';

-- 変更後（0 件になること）
SELECT j.company_code, j.code AS job_code, ism.category, jis.deleted, count(*)
FROM job_interview_sections jis, interview_section_masters ism, job_interview_configs jic, jobs j
WHERE ism.id = jis.section_master_id
  AND jic.id = jis.job_interview_config_id
  AND j.id = jic.job_id
  AND ism.category IN ('opening', 'closing')
  AND jis.initial_question LIKE '%{応募者名}%'
GROUP BY j.company_code, j.code, ism.category, jis.deleted
ORDER BY j.company_code, j.code, ism.category, jis.deleted;
-- COMMIT;
-- ROLLBACK;
```

## 対象の企業・募集（2026-10-23 時点）

SQL の全件と同じ条件で引いたもの。

### 本番（127 企業・261 募集）

| 企業名 | 企業コード | 募集名 | 募集コード | 募集の状態 | アジェンダ |
|---|---|---|---|---|---|
| ANAビジネスソリューション株式会社 | `ana-group-abc` | オンライン登録面談 | `ana-group-abc-f4946dc3-3655-499f-8c4d-6639b86ea9f5` | 有効 | v1 |
| IQVIA ジャパン | `iqvia` | トライアル用 | `iqvia-0495351d-ec7e-4025-8f4d-1d0d5f349033` | 有効 | v1 |
| NECネットワーク・センサ株式会社 | `nec-com` | トライアル用 | `nec-com-04877edb-853a-4da2-bb5f-c30fc0ed90c3` | 有効 | v1 |
| NGK株式会社 | `ngk-co` | 2026年度 NGK Job Tour（DX系） | `ngk-co-e9d11511-1c5d-43ce-9c8c-410dc85e9e4b` | 有効 | v1 |
|  |  | 2026年度 NGK Job Tour（化学・材料系） | `ngk-co-649a5472-3d77-4b04-88b1-547a281af1f2` | 有効 | v1 |
|  |  | 2026年度 NGK Job Tour（機械・化学工学系） | `ngk-co-87e7419d-497d-4cb8-9ce1-ef835de0e163` | 有効 | v1 |
|  |  | 2026年度 NGK Job Tour（電気電子系） | `ngk-co-d9dcaa4a-7473-4ba3-8fc2-bf630c71809a` | 有効 | v1 |
|  |  | DXコース | `ngk-co-0093f8f4-b1ad-4222-ae92-b0c047ec257e` | 有効 | v1 |
| NGK株式会社 | `ngk-demo` | 2026年度 NGK Job Tour（化学・材料系） | `ngk-demo-dfce1098-1de8-4b48-9cfc-419916075a66` | 有効 | v1 |
|  |  | 2026年度 NGK Job Tour（機械・化学工学系） | `ngk-demo-20c24630-dd85-42dc-8f08-bedf89a3d1f4` | 有効 | v1 |
|  |  | デモ募集 | `ngk-demo-33af3304-1606-4658-9968-42c587c76281` | 有効 | v1 |
| NTN株式会社 | `ntn-co` | AI面接トライアル | `ntn-co-5d2225a6-6da0-402e-a6f8-15ced7871e29` | 有効 | v1 |
| NTTデータフォース株式会社 | `nttdata-force` | 標準設定環境 | `nttdata-force-4740cf09-ff63-4bf0-a389-289e980f799c` | 有効 | v1 |
| NTTデータフロンティア株式会社 | `nttd-fr` | AI面接トライアル | `nttd-fr-1d67a555-fd43-42da-a6a6-7b4619068458` | 有効 | v1 |
| SB OAI Japan合同会社 | `sb-oai` | AI面接 (デモ) | `sb-oai-962e79d0-2f21-48ed-864b-af7cdc837f3e` | 有効 | v2 |
|  |  | AI面接 (デモ) | `sb-oai-abd7ccbb-fe17-469f-8dc5-0d7592363f12` | 削除済み | v2 |
| SOMPOシステムズ株式会社 | `sompo-sys` | トライアル用 | `sompo-sys-e0fdd563-8fe3-45c0-9794-563b720d5bd1` | 有効 | v1 |
| JSONTYPER (スーパーライト) | `jsontyper-light` | スーパーライト(テスト) | `jsontyper-light-37fbca1b-80d3-4dba-85a6-8f26db64cfbe` | 有効 | v2 |
| JSONTYPER スーパーライトプラン | `jsontyper-ap` | アルバイト | `jsontyper-ap-b863e92d-cd47-414f-8389-28edad063103` | 有効 | v2 |
|  |  | アルバイト/パート採用（標準版） | `jsontyper-ap-13b969c3-103a-4e1c-99d0-1b7747456506` | 有効 | v2 |
|  |  | アルバイト/パート採用（簡易版） | `jsontyper-ap-4660a636-5c4d-4046-b178-e5a67c0afaf8` | 有効 | v2 |
|  |  | アルバイト/パート採用（詳細版） | `jsontyper-ap-5b05457e-d4ee-487c-a168-04e111ef5fdc` | 有効 | v2 |
|  |  | アルバイト・パート採用 | `jsontyper-ap-53089fa0-d376-498c-a8ba-b7e1c8fb709d` | 削除済み | v2 |
| JSONTYPER（スーパーライトプラン） | `jsontyper-superlight` | アルバイト | `jsontyper-superlight-1ff4b857-898e-4a20-9293-358b1267dd05` | 削除済み | v2 |
|  |  | アルバイト | `jsontyper-superlight-d47439fc-cad2-4ecc-958b-b51a289b72e8` | 有効 | v2 |
|  |  | アルバイト採用（標準版） | `jsontyper-superlight-d155f8f2-34c7-4ccf-8ce8-1934e1e74df5` | 有効 | v2 |
|  |  | アルバイト採用（簡易版） | `jsontyper-superlight-46fa2d10-a7fb-4273-8e17-958a61ffe180` | 有効 | v2 |
|  |  | アルバイト採用（詳細版） | `jsontyper-superlight-9bbad748-574a-4459-a46b-64caa37609c8` | 有効 | v2 |
| harutaka biz | `harutaka-biz` | 奥崎テスト0909 | `harutaka-biz-1ca8a7b7-45f6-47af-a916-7df0ff422872` | 有効 | v1 |
|  |  | 槙テスト | `harutaka-biz-909de6bf-65d6-4bec-8d19-3569f3c54ee3` | 有効 | v1 |
|  |  | 槙テスト（AP） | `harutaka-biz-322dd0ea-155a-4a95-a061-39f7350fc71c` | 有効 | v1 |
|  |  | 米倉テスト | `harutaka-biz-0ffe9a03-29f4-4c36-8292-027bbdde76bf` | 有効 | v1 |
|  |  | 金子テスト | `harutaka-biz-987bdd17-ba44-45e6-a989-359418473b1c` | 有効 | v1 |
| test-ide 社内確認用 | `test-ide` | テスト井出 | `test-ide-eae6c4cb-87a1-4e45-9f2c-fcd35c8ffb08` | 有効 | v2 |
|  |  | テスト井出2 | `test-ide-fc9d14b8-f427-4976-96ad-aa3810c26992` | 有効 | v2 |
|  |  | テスト井出3 | `test-ide-94ea3c4e-78a7-4f30-ae26-3261e56b8e29` | 有効 | v2 |
|  |  | テスト井出4 | `test-ide-cd839764-e4ca-43d3-bca4-236fdb11a784` | 有効 | v2 |
| test-sakuma20260916 | `test-sakuma20260916` | test | `test-sakuma20260916-63980c0e-a84c-458f-8c24-0f900da02400` | 有効 | v2 |
| jsontyper-dev-ia-full | `jsontyper-dev-ia-full` | テストAI面接 | `jsontyper-dev-ia-full-f3c74993-d110-4b0d-982c-b154ecabbc92` | 有効 | v1 |
| うきは市役所 | `city-ukiha` | 【事務A】令和８年度 [Ⅱ期]　うきは市職員採用試験 | `city-ukiha-2f45886f-9acf-4b8e-933b-30ffb3a0ef37` | 有効 | v1 |
|  |  | 【事務B(高校新卒枠）】令和８年度 [Ⅱ期]　うきは市職員採用試験 | `city-ukiha-f542fc2c-d410-4a97-8a73-07a7b833155b` | 有効 | v1 |
|  |  | 【事務D(障がい者枠）】令和８年度 [Ⅱ期]　うきは市職員採用試験 | `city-ukiha-2d2a993a-7d96-4e49-8e3f-d41ee85aa68b` | 有効 | v1 |
|  |  | 【土木技師】令和８年度 [Ⅱ期]　うきは市職員採用試験 | `city-ukiha-ebe78d44-6518-4e0e-80e2-c5899fa38b55` | 有効 | v1 |
| うきは市役所 | `ukiha` | 令和８年度 うきは市職員採用試験［Ⅱ期］ | `ukiha-857bf9b0-80be-482c-b415-dfdcf7a4ba33` | 有効 | v1 |
| ご紹介用サンプル企業 | `lmi-sales` | test | `lmi-sales-1d4d59aa-7336-47d3-b682-5d63c767f66a` | 有効 | v2 |
|  |  | サンプル AI面接 | `lmi-sales-7a3d0ada-fc78-49f4-914e-2ad4cefd837f` | 有効 | v2 |
|  |  | パーソナル検査 | `lmi-sales-113245fa-1d0f-4940-a0ba-8e1ba28a42ec` | 有効 | v2 |
|  |  | 初期選考_サンプル（仮） | `lmi-sales-e41762d2-3d00-4bfd-88af-aea1a34eae14` | 有効 | v2 |
|  |  | 初期選考パッケージ【サンプル】 | `lmi-sales-c348b12d-01aa-442e-b8e8-0aad8165fcbe` | 有効 | v2 |
| ご紹介用サンプル企業 (ATS連携用) | `lmi-ats-sales` | 初期選考_サンプル（仮） | `lmi-ats-sales-11510e27-60a3-454d-9058-74777ccdc006` | 有効 | v2 |
| アストラゼネカ株式会社 | `astrazeneca` | 新卒採用デモ | `astrazeneca-66114c71-4a9d-40a6-be28-e035c648add2` | 有効 | v1 |
| インフォコム株式会社 | `infocom` | 28卒採用選考 | `infocom-cd3f0ba7-bcf9-4902-86d0-62109aafbff5` | 有効 | v1 |
| エクスウェア株式会社 | `xware` | 新卒採用面接 | `xware-59c023ef-b30d-4688-9312-10f191c28886` | 有効 | v1 |
| エントリーポケット(デモ環境) | `baito-mynavi` | 募集② | `baito-mynavi-a12b16f9-80bd-4c94-8f90-7761d4870da3` | 有効 | v2 |
|  |  | 募集③ | `baito-mynavi-ab687e3f-f5d5-43b2-8ffd-c34c1089d258` | 有効 | v2 |
| エースセキュリティ株式会社 | `ace-as` | 【サンプル】アルバイト(コピー) | `ace-as-5ff254bc-1de1-478e-85e5-9d2bc0a420e9` | 削除済み | v2 |
|  |  | エースセキュリティー 警備員募集 | `ace-as-f6f80e07-940d-4d61-ad9a-5d3bc33da4eb` | 有効 | v2 |
| オリックス・ホテルマネジメント株式会社 | `orix-realestate` | AI面接トライアル | `orix-realestate-5d1fb2fe-7bac-4c60-8e3a-669fa1705612` | 有効 | v1 |
| オリックス株式会社 | `orix` | オリックス株式会社サンプル | `orix-91413c0f-ad4f-485e-9870-520006f277b7` | 有効 | v1 |
|  |  | デモ環境② | `orix-0c08ebe2-d6da-416d-9eaf-32c30a488b6d` | 有効 | v1 |
| カメイ株式会社 | `kamei` | トライアル用 | `kamei-1ac93d04-5331-47a1-b76d-9b310b980d6e` | 有効 | v1 |
| スカパーJSAT株式会社 | `sptvjsat` | 【2028年度新卒採用】新規事業立案2daysワークショップ・AI面接 | `sptvjsat-fa3e60ad-5bff-423d-b74d-31294f3dadee` | 有効 | v1 |
|  |  | 新規 | `sptvjsat-7fe25df4-8da6-4533-a6ef-856dcaaf1b00` | 有効 | v1 |
| ソフトバンク株式会社 | `softbank-crew` | TTP選考 | `softbank-crew-c95ce64c-04df-439c-85ec-1c426332358a` | 有効 | v2 |
|  |  | ＜2027年学卒＞一次面接 | `softbank-crew-3f56a194-4788-4ab7-b175-6038444c12ce` | 有効 | v2 |
| テイ・エス テック株式会社 | `tstech` | AI面接トライアル用 | `tstech-1f78ec5c-9067-451e-b966-e956e2989bc9` | 有効 | v1 |
| デモ環境(OEMパッケージ) | `demo-oem` | デモ環境① | `demo-oem-1abc3cad-182f-4361-872f-e5f87e35070b` | 有効 | v2 |
| トランスコスモス株式会社 | `trans-cosmos` | 模擬面接 | `trans-cosmos-41de6241-0102-41a4-9f45-c58d1ce9684c` | 削除済み | v1 |
| パナソニック株式会社 | `jp-panasonic` | AI面接 | `jp-panasonic-d8223e1c-28da-405a-bfb2-85c770d0f4aa` | 有効 | v1 |
|  |  | テスト① | `jp-panasonic-b98e8b0d-04b2-4420-8ea4-0958180dcb63` | 有効 | v1 |
|  |  | テスト② | `jp-panasonic-123b114b-a48c-4b6f-a6db-6beb2ab6ca81` | 有効 | v1 |
| ビズリーチ・キャンパス | `br-campus` | AI面談 | `br-campus-3d52c0ec-16d8-4baa-9501-6abba4fe7d1e` | 有効 | v1 |
| ピジョン株式会社 | `pigeon` | 2028年新卒　オープン（部門不問）コース（総合職） | `pigeon-efb6cf05-3827-43dc-8be5-91d845ab78be` | 有効 | v1 |
|  |  | 2028年新卒　営業部門コース（総合職） | `pigeon-f8b0666d-68bb-488f-a1f1-eae3ea6651e8` | 有効 | v1 |
|  |  | 2028年新卒　開発部門コース（総合職） | `pigeon-7c382f2e-cfc2-4f9a-b530-97e73bc7b86e` | 有効 | v1 |
| ブラザー工業株式会社 | `brother` | test | `brother-a44ca28f-d341-4a14-95fb-1da46ef217c9` | 有効 | v1 |
|  |  | ブラザー工業トライアル | `brother-60613ce4-9e9f-4200-a0a1-57bd551786cd` | 有効 | v1 |
| ポールトゥウィンテスト用・株式会社 | `ptw-prod-env001` | 1014作成初期選考 | `ptw-prod-env001-e858004e-a17e-46e7-9736-6d2f177f337e` | 有効 | v1 |
| マザーサンヤチヨ・オートモーティブシステムズ株式会社 | `yachiyo-motherson` | AI面接トライアル | `yachiyo-motherson-7f668e06-9cb7-41e2-8cb0-f6048cd0a860` | 有効 | v1 |
| マンパワーグループ株式会社 | `manpowergroup` | 中途トライアル用 | `manpowergroup-5571c879-2672-4d44-9118-b1af4d85d559` | 有効 | v1 |
|  |  | 新卒トライアル用 | `manpowergroup-3c36688c-9403-4bcc-a67c-295398c722be` | 有効 | v1 |
| メディアリンク株式会社 | `medialink-ml` | キャリア採用 | `medialink-ml-f511e133-4b1f-401d-bec6-054b12ea0a97` | 有効 | v1 |
| リコーリース株式会社 | `r-lease` | トライアル用 | `r-lease-4c89b9c4-c830-4736-9aaa-85b430357aff` | 有効 | v1 |
| 三井金属エンジニアリング株式会社 | `mesco` | AI面接トライアル | `mesco-c07b69de-e849-4eeb-bd38-08d697966e82` | 有効 | v2 |
| 三菱UFJニコス株式会社 | `cr-mufg` | AI面接 | `cr-mufg-c71ae45a-6e9e-43d7-bdc3-84bf015f3ce4` | 有効 | v1 |
| 三菱オートリース株式会社 | `mitsubishi-autolease` | AI面接トライアル利用 | `mitsubishi-autolease-c3353e43-4ce0-4f67-894f-666ea5911474` | 有効 | v1 |
|  |  | デモ | `mitsubishi-autolease-28fd60dc-39f0-49ab-9e36-dc2312b67f2f` | 有効 | v1 |
| 三菱鉛筆株式会社 | `mpuni` | AI面接トライアル | `mpuni-40ae91ea-4d27-41b1-8ab9-aca559ac3947` | 有効 | v1 |
| 伊藤忠ケミカルフロンティア株式会社 | `itcchem` | 【28卒】新卒採用 | `itcchem-4a8779d8-4b84-48fa-8e2c-a08f8aa78267` | 有効 | v1 |
| 伊藤忠ロジスティクス株式会社 | `itclogi` | テスト | `itclogi-ba1f4c8f-547f-4793-afc9-ebcb292bd554` | 有効 | v1 |
| 住友ベークライト株式会社 | `sumibe` | トライアル用 | `sumibe-8f6da42e-4f90-4219-8323-279c660623db` | 有効 | v1 |
| 住商メタルワン鋼管株式会社 | `mosctp` | 28卒総合職 | `mosctp-8d4abcdf-cca0-40ed-b3a4-057f60419f11` | 有効 | v1 |
| 北陸銀行 | `hokugin` | 中途採用 | `hokugin-7415d4fc-74c0-4962-801a-9528d374ad31` | 有効 | v1 |
| 古野電気株式会社 | `furuno` | トライアル | `furuno-ce0619bd-9b10-4e6a-9480-4f1dd7b8739c` | 有効 | v1 |
| 姫路市役所 | `city-himeji` | 新卒事務職採用（トライアル） | `city-himeji-5ab76cfe-82e3-4596-82dd-5c33974ac19d` | 有効 | v1 |
| 学校法人名城大学 | `meijo-u` | 2028年新卒　専任事務職員採用 | `meijo-u-095d76a1-f28d-4caa-98ef-2e2db54463fc` | 有効 | v1 |
| 宇部市役所 | `ube-city` | 宇部市職員採用試験 | `ube-city-09fc97ca-075b-4f3e-91c7-27743ea9d77e` | 有効 | v1 |
| 愛知工業大学 | `ait-ac` | AI面接練習 | `ait-ac-bbff3fc5-6017-4893-8ddb-39168519381b` | 有効 | v1 |
| 日亜化学工業株式会社 | `nichia` | AI面接トライアル（ESあり） | `nichia-ffb8b734-a27d-44cc-8a7e-12e0ff129e6d` | 有効 | v1 |
|  |  | AI面接トライアル（ESなし） | `nichia-e8c2bf75-912b-4511-831d-74b865faa7e7` | 有効 | v1 |
| 日本ハム株式会社 | `nippon-cc` | 2028年度　AI面接サービス | `nippon-cc-6b63f84a-0a76-4484-b1c2-94aaa3f514f0` | 有効 | v1 |
|  |  | AI面接 | `nippon-cc-573304af-fc51-4314-9aa8-9bff6be4bc8d` | 有効 | v1 |
|  |  | 【再受験用】2028年度　AI面接サービス | `nippon-cc-1be6dbff-5fb8-4acd-aeeb-bc4c524f196d` | 有効 | v1 |
|  |  | 研究職　2028年度　AI面接サービス | `nippon-cc-2840562b-9ac0-4b9c-a35c-130d76cb2976` | 有効 | v1 |
| 日本メディカルシステム株式会社 | `jmsys` | トライアル用 | `jmsys-fd858e54-2b1f-4d45-a441-aa1798385d8f` | 有効 | v1 |
| 日本情報産業株式会社 | `nii-co` | 新卒採用　AI面接 | `nii-co-0becc32d-35ee-4202-b5f4-c5bb31cfed67` | 削除済み | v1 |
|  |  | 新卒採用　AI面接 | `nii-co-72611550-7977-4364-bcdb-cfb5375f3d6d` | 有効 | v1 |
| 日本新薬株式会社 | `po-nippon-shinyaku` | 28卒AI面接（harutaka）トライアル | `po-nippon-shinyaku-17fcf275-d207-482a-b27d-c1f02668c992` | 有効 | v1 |
| 日本製鉄株式会社 | `nipponsteel` | 新卒採用 | `nipponsteel-c90e72d2-f5b9-4768-bc5e-157d7d4bf949` | 有効 | v1 |
| 日本郵船株式会社 | `nykgroup` | 【日本郵船】2026年インターンシップ | `nykgroup-c79cde70-4e90-4186-b5d7-9e31b1a8ff2b` | 有効 | v1 |
| 日東電工株式会社 | `nitto` | 【検証用】2026年度キャリア採用　事前面談 | `nitto-c2dc0a35-b2f8-40e1-8c43-5a1d45e39e41` | 有効 | v1 |
|  |  | 法務・コンプライアンス職　インターンシップ　AI面接 | `nitto-72c150bd-9f5a-4bac-a6ad-25a2a9dd2815` | 有効 | v1 |
| 旭化成株式会社 | `asahi-kasei` | AI面接トライアル | `asahi-kasei-55dd29a4-1855-4c6a-a13f-31ccfc81f07f` | 有効 | v1 |
| 村田機械株式会社 | `muratec` | 営業・スタッフ系コース　一次選考_9月募集 | `muratec-bdaeef7d-52ad-4348-9253-5567bad14a77` | 有効 | v1 |
| 東京センチュリー株式会社 | `tokyocentury` | AI面接【ベーシック編　10月開催】 | `tokyocentury-ad4ec3e4-a81e-40c4-a2b0-62393b1c585e` | 有効 | v1 |
|  |  | AI面接【ベーシック編　11月開催】 | `tokyocentury-865f1026-52e5-4e2c-ab90-94232df53d55` | 有効 | v1 |
|  |  | AI面接【ベーシック編　8月開催】 | `tokyocentury-2fcbcf4e-e813-4ead-9d89-b3ecb8fbbd9e` | 有効 | v1 |
|  |  | ※再受験用 AI面接【ベーシック編　10月開催】 | `tokyocentury-84d2fdca-371c-40aa-922d-2dccb35a0e7d` | 有効 | v1 |
| 東京貿易ホールディングス株式会社 | `tokyo-boeki` | トライアル用 | `tokyo-boeki-ebd3bba4-ddae-4d4b-aa78-2db24274c2d5` | 有効 | v1 |
| 東北電力株式会社／東北電力ネットワーク株式会社 | `tohoku-epco` | AIインタビュー(コピー) | `tohoku-epco-7a6755b2-afb7-42af-9c56-7a0ae15ea27e` | 有効 | v1 |
|  |  | 【事業戦略コース秋季オープンカンパニー】AIインタビュー | `tohoku-epco-8527a11c-69ed-4e3b-a970-55995a4f9ebb` | 有効 | v1 |
|  |  | 【事業戦略コース秋季オープンカンパニー】AIインタビュー | `tohoku-epco-d554fadd-0b01-4732-8c7a-f0d69863a526` | 有効 | v1 |
|  |  | 【事業戦略コース秋季オープンカンパニー】AIインタビュー(コピー) | `tohoku-epco-8d49a9f4-c902-4b9e-b9dd-0eab549346aa` | 有効 | v1 |
|  |  | 幹部社員との面談に向けたAIインタビュー | `tohoku-epco-6e9aa83e-a63a-430a-b50d-557b06bcd1a7` | 有効 | v1 |
| 東大阪市 | `city-higashiosaka` | デモ募集 | `city-higashiosaka-cb6222d1-dcd7-46d5-86ac-639568fb3231` | 有効 | v1 |
| 東映株式会社 | `toei` | テスト | `toei-c6169ca6-bcfd-436d-ba9e-850e1eee7cb7` | 有効 | v2 |
|  |  | 東映インターンシップ2028 | `toei-9874dbcb-8890-41ff-b8ce-74035be4e2ad` | 削除済み | v2 |
| 東洋大学 | `toyo` | AI面接練習 | `toyo-74346aa5-9da1-40e0-814b-624aa40691b5` | 有効 | v1 |
| 株式会社 赤ちゃん本舗 | `akachan` | トライアル用 | `akachan-5321203a-3545-4497-bbb4-c4c765c0cd3c` | 有効 | v1 |
| 株式会社ANAケータリングサービス | `anac` | トライアル用 | `anac-9fb92abb-15b3-4e4e-8577-03eac03d0dae` | 有効 | v1 |
|  |  | トライアル用（2項目） | `anac-10ea8729-b8aa-476e-a9ab-3e7904bdb07e` | 有効 | v1 |
| 株式会社Ballista | `ballista` | トライアル用 | `ballista-b5665ac0-8a4f-460e-b3ac-b31c96e7c72d` | 有効 | v1 |
| 株式会社JHAT | `jhat-m` | ホテルフロント職本選考 | `jhat-m-54713ed4-f297-4176-aa83-b6e112945583` | 有効 | v2 |
|  |  | ホテルフロント職本選考 | `jhat-m-ba82aec2-8bbe-4940-a769-589378c3781d` | 削除済み | v2 |
| 株式会社NTTデータ・ウィズ | `nttdata-with` | 28卒インターンシップ | `nttdata-with-9ec0c376-6e0b-40a8-8fff-1027e4dce8dc` | 有効 | v1 |
| 株式会社OKIソフトウェア | `oki-osk` | 経理用 | `oki-osk-a59f92ae-4e94-4dac-bdc3-190bfeb6ba73` | 有効 | v1 |
| 株式会社R4 | `r-4-co` | アルバイト募集(フォーム+AI面接) | `r-4-co-72572f7b-5e52-494b-84dc-c40b4f09babd` | 有効 | v2 |
|  |  | アルバイト募集(フォーム+AI面接)(コピー) | `r-4-co-feed8d81-0185-45f1-aa55-198d18c3688e` | 削除済み | v2 |
|  |  | アルバイト募集(動画説明会+フォーム+AI面接) | `r-4-co-31fb6a13-3ba6-4485-bc53-48f9ee515434` | 有効 | v2 |
|  |  | アルバイト募集(動画説明会+フォーム+AI面接)(コピー) | `r-4-co-91d811d3-416f-4e9d-aa8d-40fa5d70579d` | 削除済み | v2 |
|  |  | アルバイト募集(動画説明会+フォーム+AI面接)(コピー) | `r-4-co-9eb134a4-96dc-4cbd-8ed4-bfca9ba8017b` | 削除済み | v2 |
|  |  | アルバイト募集(動画説明会+フォーム+AI面接)(コピー)(コピー) | `r-4-co-2eea8b89-97fd-435d-9baa-da0f83a2de82` | 削除済み | v2 |
|  |  | アルバイト募集(動画説明会+フォーム+AI面接)(コピー)(コピー)(コピー) | `r-4-co-4ed17436-e21a-46a2-976a-c1fd252bb59f` | 削除済み | v2 |
|  |  | アルバイト募集(動画説明会+フォーム+AI面接)(コピー)(コピー)(コピー) | `r-4-co-efc7f47a-370b-479e-84e4-0497961c0e48` | 削除済み | v2 |
|  |  | アルバイト募集(動画説明会+フォーム+履歴書+AI面接) | `r-4-co-0bc5dde0-3ed3-4a23-b66c-b4832ab134b5` | 有効 | v2 |
| 株式会社R4 | `r-4career` | AI面接トライアル | `r-4career-9df76639-0d5e-42aa-9a17-132fefa62af0` | 有効 | v2 |
| 株式会社JSONTYPER (AI面接デモ環境) | `jsontyper` | 0817test_変更 | `jsontyper-f0604778-4fcc-41e8-9c1c-e3784c9f169f` | 有効 | v2 |
|  |  | L740_確認用 | `jsontyper-7edeb52a-3a39-4ca5-921f-220d1a1538e0` | 有効 | v2 |
|  |  | L750_データ・数値の扱い経験確認用 | `jsontyper-48cd7333-577a-401e-8000-0cdae5c25b77` | 有効 | v2 |
|  |  | QA_一問一答(gemini 3.5 flash-lite) | `jsontyper-83472be4-1c68-4b85-af01-48b4184bafdd` | 有効 | v2 |
|  |  | QA_新卒デフォルト(gemini 3.5 flash-lite) | `jsontyper-7d694bd4-2159-4133-888e-1487388b370a` | 有効 | v2 |
|  |  | QA_深掘り質問①(gemini 3.5 flash-lite) | `jsontyper-65b8b0e3-c91f-42ee-a25e-c6df0cb69d2e` | 有効 | v2 |
|  |  | QA_深掘り質問②(gemini 3.5 flash-lite) | `jsontyper-9dadabbf-ebf3-45e1-821f-4818c283fb61` | 有効 | v2 |
|  |  | QA_深掘り質問③(gemini 3.5 flash-lite) | `jsontyper-f89c932a-3d86-49f1-87bc-950a0d335715` | 有効 | v2 |
|  |  | QA未実施質問事項② | `jsontyper-39716966-e89e-4b11-97cc-ae3bface544f` | 有効 | v2 |
|  |  | QA未実施質問項目① | `jsontyper-c67ff253-ff70-46e5-ae25-88a26c8ca106` | 有効 | v2 |
|  |  | QA未実施質問項目③ | `jsontyper-2d2ba073-2344-4b60-9849-1d2e4bed1271` | 有効 | v2 |
|  |  | aaaa | `jsontyper-70093eef-23c3-41ba-a9e3-00db3f0b13da` | 有効 | v2 |
|  |  | hirokist テスト | `jsontyper-cb021f3b-4a40-44f7-960d-5b2174addb7b` | 有効 | v2 |
|  |  | test | `jsontyper-489e9743-3faa-47b9-b43b-91a34c4a977a` | 削除済み | v2 |
|  |  | test0826 | `jsontyper-d7e68eac-3e3d-4a63-8d09-0debb708e997` | 有効 | v2 |
|  |  | test0826(コピー) | `jsontyper-2ba92656-2ff6-4851-b4d6-3efefb51a49e` | 有効 | v2 |
|  |  | アジェンダ機能確認募集 | `jsontyper-bbda521e-d1d3-4f10-bad5-afaee140f855` | 有効 | v2 |
|  |  | アジェンダ機能確認募集_佐久間 | `jsontyper-f9c9828f-f2de-406a-9102-79df71c0dd58` | 有効 | v2 |
|  |  | デモ環境 | `jsontyper-87b97eda-8b6d-43b6-8c56-8160873e2070` | 有効 | v2 |
|  |  | 一問一答(gemini 3.5 flash-lite) | `jsontyper-3aedaaca-477b-4cfa-802c-8afd298450a6` | 有効 | v2 |
|  |  | 井出テスト | `jsontyper-f88bfe30-1411-4dbc-a59e-b29360dde068` | 有効 | v2 |
|  |  | 井出テストv2 | `jsontyper-0db61ecc-c769-4a40-9e7d-c0ed2aa1d843` | 有効 | v2 |
|  |  | 佐久間_新規募集作成 | `jsontyper-7d8db37d-1282-415f-872b-9adf1db4381f` | 有効 | v2 |
|  |  | 新卒デフォルト(gemini 3.5 flash-lite) | `jsontyper-1bad4ddc-acf2-4843-993e-d867f4f56516` | 削除済み | v2 |
|  |  | 新卒デフォルト(gemini 3.5 flash-lite) | `jsontyper-c2fc2790-eb50-407f-9782-cdcfce3584a6` | 有効 | v2 |
|  |  | 業界別質問QA（メーカー） | `jsontyper-8225c552-e674-4ebe-b94b-fa1670380216` | 有効 | v2 |
|  |  | 業界別質問（IT） | `jsontyper-13db7c28-0f5d-4568-8947-a2c9de9184b3` | 有効 | v2 |
|  |  | 業界別質問（金融） | `jsontyper-ccb1a74a-def1-4e5e-abe0-00222da6528c` | 有効 | v2 |
|  |  | 深掘り質問①(gemini 3.5 flash-lite) | `jsontyper-9186d308-5ac1-4946-a2b2-f9421f381e6e` | 有効 | v2 |
|  |  | 深掘り質問②(gemini 3.5 flash-lite) | `jsontyper-7b568e31-632a-45d4-b617-7930cb5e2fb1` | 有効 | v2 |
|  |  | 深掘り質問③(gemini 3.5 flash-lite) | `jsontyper-9fe3be66-f460-4b0a-8db9-9dc909444c6d` | 有効 | v2 |
| 株式会社JSONTYPER(jsontyperadmin) | `jsontyperadmin` | 261011 岩元 初期選考 非公開, 紐付けテスト | `jsontyperadmin-a1d8cf4a-06d9-47a7-b815-bcdc7fa93d7e` | 有効 | v2 |
|  |  | AI面接 (デモ) | `jsontyperadmin-3a9bb1a6-c888-4453-8002-11c962745c95` | 有効 | v2 |
|  |  | AI面接 (デモ) | `jsontyperadmin-821569c7-c674-4866-a68f-32b4fe7cc2d6` | 有効 | v2 |
|  |  | AI面接トライアル | `jsontyperadmin-eeefdb01-84d3-4e10-ac02-63e6fbd2832d` | 有効 | v2 |
|  |  | AI面接トライアル｜インターン選考 | `jsontyperadmin-35513288-72fb-4086-b897-eb81278801bc` | 有効 | v2 |
|  |  | 井出 テスト | `jsontyperadmin-a9e912b9-a690-4fa6-8f66-3d472bf62c95` | 有効 | v2 |
|  |  | 岩元 AI面接テスト | `jsontyperadmin-237b7a6c-74f9-4aeb-b4f4-50741969f832` | 有効 | v2 |
|  |  | 岩元 初期選考テスト | `jsontyperadmin-86788ac4-7e3b-49b3-8db1-661b70d78044` | 有効 | v2 |
|  |  | 岩元 初期選考テスト(コピー) | `jsontyperadmin-81ef929a-8720-4588-a5bc-f861cbe90be6` | 有効 | v2 |
|  |  | 岩元 初期選考テスト(コピー) | `jsontyperadmin-8ee80914-125b-4f50-88bb-34c8d824adc8` | 削除済み | v2 |
|  |  | 羽山テスト | `jsontyperadmin-930154fd-1b78-4ad0-a6f5-71ec81d9f1bd` | 有効 | v2 |
|  |  | 鈴木テスト | `jsontyperadmin-c21b2dd3-e93e-47f0-981a-4ec187febe11` | 削除済み | v2 |
|  |  | 鈴木テスト2026-09-09 | `jsontyperadmin-b3943f03-8103-4006-84d5-882cb48ce14e` | 有効 | v2 |
|  |  | 鈴木テスト2026-09-30 | `jsontyperadmin-527a514d-5493-4337-91eb-13f030f88832` | 有効 | v2 |
| 株式会社JSONTYPER（AI面接） | `jsontyper-ai-intv` | AI面接 デモ | `jsontyper-ai-intv-cbedab3a-a9f1-4f23-81bb-7dcdcab4ff41` | 削除済み | v1 |
|  |  | AI面接 デモ（2026/09/28〜） | `jsontyper-ai-intv-adf54f9f-2da3-413d-80fc-65dc0aaf1b13` | 削除済み | v1 |
|  |  | AI面接デモ | `jsontyper-ai-intv-c6d94e29-8514-41ed-a49c-4628a4ec191f` | 削除済み | v1 |
|  |  | aa | `jsontyper-ai-intv-0ef6e49f-f275-4648-b061-984990ed2823` | 削除済み | v1 |
|  |  | アジェンダ確認用 | `jsontyper-ai-intv-5065b7df-a2aa-422e-8c90-af0c19afbfeb` | 削除済み | v1 |
|  |  | テスト② | `jsontyper-ai-intv-f2a15770-3262-4a0d-9d18-a70f9f896e58` | 削除済み | v1 |
|  |  | テスト③ | `jsontyper-ai-intv-c0d021e3-d492-4515-bfd5-2643a3ddc909` | 削除済み | v1 |
|  |  | テストかわべ | `jsontyper-ai-intv-672c33b7-5f28-48c5-bbb0-244375ee85ed` | 削除済み | v1 |
|  |  | デモ_AI面接③ | `jsontyper-ai-intv-ee9e9374-d362-49f3-bf72-ea63f2ff17da` | 有効 | v1 |
|  |  | 新卒採用_AI面接① | `jsontyper-ai-intv-66cf57dd-b695-4f3e-ad29-0a2d8102db26` | 有効 | v1 |
|  |  | 新卒採用_AI面接② | `jsontyper-ai-intv-cd1dee98-3bea-4bb1-bdb0-0b0926cd53e0` | 有効 | v1 |
| 株式会社JSONTYPER（アルバイト向けデモ環境） | `jsontyper-part-time` | アルバイト・パート採用 | `jsontyper-part-time-19f5a253-7c2e-4725-870c-291b3f818aad` | 有効 | v2 |
|  |  | アルバイト・パート採用 | `jsontyper-part-time-ad2d66b5-b4e4-476f-a70c-44e266c236e4` | 有効 | v2 |
| 株式会社JSONTYPER（オペ） | `jsontyper-ope` | AI面接テスト | `jsontyper-ope-833a42cf-e3bf-41a1-96f1-f0654070cfc7` | 有効 | v1 |
| 株式会社JSONTYPER（撮影用） | `newspicks` | 一次面接 | `newspicks-636b1ad0-2eba-4fcd-b0ee-b8cc401ad842` | 有効 | v2 |
| 株式会社coly | `coly` | トライアル用 | `coly-b46568e9-e692-43a0-a96c-de0d0b84c78a` | 有効 | v1 |
| 株式会社アイネス | `ines` | キャリア採用 | `ines-85b5bc2d-fda9-4672-b3a2-85dd5270c41f` | 有効 | v1 |
|  |  | キャリア採用 | `ines-e2fca8f8-54ef-44cc-9fbc-28e4b0fb4cd0` | 削除済み | v1 |
|  |  | 履歴書深掘りデモ環境 | `ines-311b4289-adb3-4aba-8419-c2a095744d13` | 有効 | v1 |
| 株式会社アドバ | `adva` | アルバイト募集(フォーム+AI面接) | `adva-92d06e67-3f2f-45a7-8477-ac6fff4a6118` | 有効 | v1 |
|  |  | アルバイト募集(動画説明会+フォーム+AI面接) | `adva-7f8fedff-a84a-40bf-96af-bd85ab4dc1e0` | 有効 | v1 |
|  |  | アルバイト募集(動画説明会+フォーム+履歴書+AI面接) | `adva-9b09aa09-a6fd-4493-8ca4-32673c2254d3` | 有効 | v1 |
| 株式会社アピステ | `apiste` | 新卒採用デモ | `apiste-a0ea9f5d-b511-4c60-af49-13345d789bbf` | 有効 | v1 |
| 株式会社エイ・アイ・エス | `a-i-s` | ㈱エイ･アイ・エス採用面接 | `a-i-s-f2931825-c920-453d-a1db-23187ec1e345` | 有効 | v1 |
| 株式会社シーボン | `cbon` | 28卒新卒フェイシャリスト採用 | `cbon-4dea5359-7c20-478c-8ac0-45f80fc2c322` | 有効 | v1 |
| 株式会社センチュリーアンドカンパニー | `century-and` | デモ環境② | `century-and-fb70be2d-16a3-408a-98ea-fb6d5fd892ce` | 有効 | v1 |
|  |  | 登録面談② | `century-and-52a37775-f575-4fb5-a548-67278d393149` | 有効 | v1 |
| 株式会社ソディック | `sodick` | 中途採用 製造ポジション | `sodick-2abdbc1d-01ae-4f23-ae6d-8cdbd5702574` | 有効 | v1 |
|  |  | 新卒採用 | `sodick-c2e5d965-c01d-4999-b014-a1dcba67b24c` | 有効 | v1 |
| 株式会社タクミインフォメーションテクノロジー | `takumi-it` | トライアル用 | `takumi-it-1bc39c74-1ba8-433e-90b9-ca08f43984a4` | 有効 | v1 |
| 株式会社テクニカ | `kk-technica` | キャリア採用 AI面接 | `kk-technica-f64a45ee-f8b3-4e77-85dc-59efe1173b44` | 有効 | v1 |
| 株式会社テスト(アジェンダv2) | `test-takiuchi` | デモ環境 | `test-takiuchi-dce6123e-2ffb-4a6a-bc98-f13af264f847` | 有効 | v2 |
| 株式会社ディライト | `delight` | AI面接トライアル利用 | `delight-40af47bc-78ed-4d2e-89eb-1870cd6a08e5` | 有効 | v2 |
|  |  | 株式会社Delight採用面接 | `delight-7d9960f2-a932-4e8c-9280-28fc9c1d46d3` | 有効 | v2 |
| 株式会社トーコン | `tokon` | アルバイト募集(フォーム+AI面接) | `tokon-7cce6465-b1c2-45c0-a6ee-e27989755e6f` | 有効 | v1 |
|  |  | アルバイト募集(動画説明会+フォーム+AI面接) | `tokon-9d24ff55-6e3e-4c44-874a-2ad3e16b7518` | 有効 | v1 |
|  |  | アルバイト募集(動画説明会+フォーム+履歴書+AI面接) | `tokon-cdcb7303-25b4-4088-bf86-ab281b462db2` | 有効 | v1 |
| 株式会社トーコー | `metal-toko` | 2028年新卒採用　AI面接 | `metal-toko-4054493e-42fc-406e-8d61-658e64a87229` | 有効 | v1 |
|  |  | 中途採用　AI面接 | `metal-toko-fc276e02-aaab-48ae-b440-76327bf595cd` | 有効 | v1 |
| 株式会社パソナ | `pasona` | デモAI面接 | `pasona-54079d41-2212-4d03-8ed4-aea74d93d3eb` | 有効 | v1 |
| 株式会社パレスホテル | `palacehotel` | xx | `palacehotel-721ae20e-e456-466e-9bf1-864fc0bb4df0` | 有効 | v1 |
| 株式会社フジシール | `fujiseal` | トライアル用 | `fujiseal-c32e1dbb-a45b-44d6-84de-aa9a8dc18796` | 有効 | v1 |
| 株式会社フジタ | `fujita` | AI面接トライアル | `fujita-1b81a043-fdb1-4e8b-9e05-a32701517ec5` | 有効 | v1 |
| 株式会社プロローグホールディングス | `prolg` | アルバイト・パート採用（簡易版） | `prolg-eb349f41-e2ca-44ef-804c-011bd662f4f9` | 有効 | v2 |
|  |  | アルバイト・パート採用（通常版） | `prolg-159a9096-3793-4d39-a1ee-1839db0d5dfa` | 削除済み | v2 |
| 株式会社プロローグホールディングス | `prolg-career` | AI面接トライアル | `prolg-career-9c7597f5-2cd8-4944-b36c-7b33b98a1d1d` | 有効 | v1 |
| 株式会社マイナビ(新卒用) | `mynavi-newgrad` | AOL連携テスト(新卒) | `mynavi-newgrad-358591b1-c569-4c52-bd47-271faafc3860` | 有効 | v1 |
| 株式会社ライフドリンク カンパニー | `lifedrink-company` | 中途採用　募集 | `lifedrink-company-3f17d278-6a6f-44c9-b3d2-c3df158aeed9` | 有効 | v1 |
| 株式会社ラデックス | `rdx-co` | AI面接 | `rdx-co-cec13822-3450-4ed0-9938-fb43a82a107d` | 有効 | v1 |
| 株式会社リクルートホールディングス | `r-recruit` | harutaka AI面接デモ(コピー) | `r-recruit-1bc81386-a36d-47b4-a111-ee578f076c70` | 削除済み | v2 |
|  |  | 【マイページ有り】harutaka AI面接デモ | `r-recruit-5a651fc5-6e19-4ab6-aa4d-f58011a6ffa2` | 有効 | v2 |
| 株式会社リンクアンドモチベーション | `lmi-ne` | AI面接デモ環境 | `lmi-ne-29775ddc-8ff7-4e15-b046-56fec97fc411` | 有効 | v1 |
| 株式会社ロイヤリティマーケティング | `loyalty` | 2028年度新卒採用 | `loyalty-d12705d3-4a27-4956-8f60-b294b6d4d7b2` | 有効 | v1 |
| 株式会社中電シーティーアイ | `cti-co` | 2028年新卒採用 面接トレーニング | `cti-co-fa8a03fd-fcf5-4512-b055-558b4dc079df` | 有効 | v1 |
|  |  | 面接練習 | `cti-co-c14e2b1b-7c2f-4567-9628-bf8b15b43fb0` | 有効 | v1 |
| 株式会社京王エージェンシー | `keio-ag` | トライアル用 | `keio-ag-7b5d4105-a437-4beb-a816-616119066935` | 有効 | v1 |
| 株式会社共立メンテナンス | `dormy` | トライアル用 | `dormy-72799a93-a749-4761-abd7-c9ebce3507e5` | 有効 | v1 |
| 株式会社大創産業 | `daiso-sangyo` | AI面接 | `daiso-sangyo-1f8f3d16-b2eb-494c-bafd-d1ca5420cf12` | 有効 | v1 |
|  |  | AI面接(コピー) | `daiso-sangyo-c63f6828-688a-4875-8740-c1eb88b8e0cd` | 削除済み | v1 |
| 株式会社大和総研 | `dir-co` | AI面接トライアル用 | `dir-co-df71910b-92d9-4c1c-b406-64ad91538f13` | 有効 | v1 |
|  |  | AI面接トライアル用(コピー) | `dir-co-2add5f30-6787-4ee3-82be-f9553be1eb3c` | 削除済み | v1 |
| 株式会社大林組 | `obayashi` | AI面接トライアル | `obayashi-9e959f57-c8fe-4b6b-9e48-3cac67e143f3` | 有効 | v1 |
| 株式会社西松屋チェーン | `nishimatsuya` | AI面接(アジェンダ設定用) | `nishimatsuya-34483805-0c39-4ff6-9588-87554b4dd0a4` | 有効 | v1 |
| 水ing株式会社 | `swing-w` | 28卒執務系総合職_面接 | `swing-w-39d60530-1dbd-445e-9cfb-88d9c6044d5d` | 有効 | v1 |
| 河淳株式会社 | `kawajun` | 新卒採用 | `kawajun-0a135b8f-a1d1-44cb-96e0-7c08bb823407` | 有効 | v1 |
| 石光商事株式会社 | `ishimitsu` | 石光商事（株）　AI面接（面接練習用） | `ishimitsu-9d27815c-a657-4154-b07f-7c47bea5d796` | 有効 | v2 |
| 積水メディカル株式会社 | `sekisui` | 28卒 新卒採用 | `sekisui-e84062d5-1c70-4e01-80f5-e989e6cc04d2` | 有効 | v1 |
| 豊田通商株式会社 | `toyota-tsusho` | 28卒新卒 | `toyota-tsusho-24794546-3cc2-4531-a9ea-6fd4d05dddca` | 有効 | v1 |
| 郵船ロジスティクス株式会社 | `jp-yusen-logistics` | トライアル用 | `jp-yusen-logistics-eff3bedd-3f2e-4a66-940b-71f962527380` | 有効 | v1 |
| 鈴与株式会社 | `suzuyo` | 28卒本選考 | `suzuyo-a02622f9-1e8a-4bb2-811a-0af7fc474943` | 有効 | v1 |

### stg（7 企業・29 募集）

| 企業名 | 企業コード | 募集名 | 募集コード | 募集の状態 | アジェンダ |
|---|---|---|---|---|---|
| harutaka stg-biz | `harutaka-stgbiz` | 下田 | `harutaka-stgbiz-3f101022-855b-468c-b103-b7008845ad22` | 有効 | v1 |
|  |  | 中村test | `harutaka-stgbiz-4174e81e-73e7-4f9c-94e1-73ab8d43f632` | 有効 | v1 |
|  |  | 中橋テスト | `harutaka-stgbiz-518687a7-6873-4263-bf29-9d7efba3faa5` | 有効 | v1 |
| ogawa test用 | `ogawa` | recruitment-flow-session test | `ogawa-74d3b77e-9e54-420a-af59-20e27bda4182` | 有効 | v2 |
| test-furuya20260917 | `test-furuya20260917` | AI面接確認用 | `test-furuya20260917-f4265a6c-02f5-471f-b6af-efd8a156ae9b` | 有効 | v2 |
|  |  | AI面接確認用_2 | `test-furuya20260917-7f211ab2-c8b2-47a6-be4a-dde6414640a5` | 有効 | v2 |
|  |  | AI面接確認用_3 | `test-furuya20260917-365fd940-fd3e-415b-9adb-fcc6f2e887d8` | 有効 | v2 |
|  |  | TEST | `test-furuya20260917-1486cd09-8dce-48c4-8e90-0afc67d770c7` | 削除済み | v2 |
|  |  | TEST | `test-furuya20260917-5699aabd-e3fe-467a-8f10-ea45c984f51f` | 有効 | v2 |
|  |  | TEST | `test-furuya20260917-fbcd4128-0fcc-464b-b78a-bbff6b05bf83` | 有効 | v2 |
|  |  | TEST2 | `test-furuya20260917-447851e1-3518-4cda-91be-759cf410a106` | 削除済み | v2 |
|  |  | TEST_No.1 | `test-furuya20260917-a7eb56eb-3f41-45e8-aec5-6330fff24985` | 有効 | v2 |
|  |  | TEST２ | `test-furuya20260917-cf9cf961-df0b-409d-adff-4d8d5332da68` | 有効 | v2 |
|  |  | 動画説明会編集用 | `test-furuya20260917-4a84d783-1968-4d58-88ba-803c902f2f48` | 有効 | v2 |
|  |  | 動画説明会編集用 | `test-furuya20260917-9df83899-a23f-4713-9601-352acda74483` | 有効 | v2 |
|  |  | 応募者編集用 | `test-furuya20260917-7017c864-f75e-40e4-add4-3bd0200ace5c` | 有効 | v2 |
| test-jono20260917 | `test-jono20260917` | jono_テスト20260917 | `test-jono20260917-44adc24c-a550-436f-b08b-2c3cacaa2c96` | 有効 | v2 |
|  |  | jono_テスト20260924（応募用） | `test-jono20260917-a0c4d2ce-848c-4704-8bd4-ac2fcd98c2fa` | 有効 | v2 |
|  |  | テスト_応募用9/24 | `test-jono20260917-3861a159-f923-4060-ac4d-fe489284549e` | 削除済み | v2 |
|  |  | テスト用A | `test-jono20260917-c2a10f90-44b8-4ade-b9ed-f502698b4bd3` | 削除済み | v2 |
|  |  | テスト用A(コピー) | `test-jono20260917-a638b028-4f4e-473b-8b28-abac80529bfe` | 有効 | v2 |
|  |  | テスト用A(コピー) | `test-jono20260917-cc102bf3-831b-4104-a5b2-93ac57023334` | 削除済み | v2 |
|  |  | テスト用B（自由編集） | `test-jono20260917-c4f05261-8601-4037-8323-a4c30630e542` | 有効 | v2 |
|  |  | 動画説明会テスト用 | `test-jono20260917-9b95e8da-2c87-40c1-88ed-639a39c40295` | 有効 | v2 |
| 株式会社JSONTYPER (AI面接デモ環境) | `jsontyper` | 録画選考テスト用 | `jsontyper-7bd38eda-5992-4b94-b8fd-f8fe3d1713bf` | 有効 | v2 |
| 株式会社JSONTYPER (Staging) | `jsontyper-staging` | 福島_test_20260819 | `jsontyper-staging-47f66bdf-eec2-4949-8294-caa51977b6a9` | 有効 | v1 |
| 株式会社JSONTYPER(jsontyperadmin) | `jsontyperadmin` | FY26_技術職採用（kwj） | `jsontyperadmin-a8f9cc29-e7f3-472e-b7ac-21d82c9f403f` | 有効 | v2 |
|  |  | Murakami初期選考 | `jsontyperadmin-469580d2-b38b-4d6e-8499-f225dd97d3b4` | 有効 | v2 |
|  |  | 庄埜テスト用 初期選考募集 | `jsontyperadmin-ed2d8334-0e9c-4003-a8ed-586ec8da83db` | 有効 | v2 |

### dev（21 企業・98 募集）

| 企業名 | 企業コード | 募集名 | 募集コード | 募集の状態 | アジェンダ |
|---|---|---|---|---|---|
| JSONTYPER (スーパーライト) | `jsontyper-light` | sakumaテスト | `jsontyper-light-2575c77c-660c-4f7e-838b-9c808faa8207` | 有効 | v2 |
|  |  | テスト | `jsontyper-light-79df12be-dfe8-4545-aad6-ad26a3444d8c` | 有効 | v2 |
|  |  | テスト | `jsontyper-light-d5307c74-1326-4cc9-816f-7e80c0226150` | 有効 | v2 |
|  |  | テスト ① | `jsontyper-light-7d43818f-664b-49d4-9e7d-e517aea834d9` | 有効 | v2 |
| hirokistデモ企業 | `hirokist` | AI面接テスト | `hirokist-b3344bcf-10dd-4d4e-8504-e7513643a5ad` | 有効 | v2 |
|  |  | チャットテスト | `hirokist-663f28b5-294b-4a9d-a20e-c5794919c48c` | 有効 | v2 |
|  |  | 録画選考テスト | `hirokist-c7539da8-2d9b-4e1c-ba37-773350695267` | 有効 | v2 |
| lmi 社内確認用 | `test-lmi` | LMIパッケージ | `test-lmi-e4949e41-a99c-4205-b1d8-1ea7de97826a` | 削除済み | v2 |
|  |  | WEB適性検査 | `test-lmi-75499cff-aeb2-422f-8b7c-7d5a6621b278` | 有効 | v2 |
|  |  | ライト | `test-lmi-5a21b4fb-bff2-4675-a0af-ead78a9a00cc` | 削除済み | v2 |
| ogawa test | `ogawa` | recruiment-flow-session test | `ogawa-3cc24cde-1866-4d35-ad8e-ac51e8542893` | 有効 | v2 |
|  |  | recruitment-flow-session test2 | `ogawa-4e185ff6-7a67-4f08-8288-7edcbfa43a0c` | 有効 | v2 |
|  |  | test | `ogawa-df40a263-11f7-4e0a-9cd5-d61fd27b4f3c` | 有効 | v2 |
| test-furuya20260916 | `test-furuya20260916` | L769用 | `test-furuya20260916-297f7363-d970-4ccc-9ac3-c1aababe81fc` | 有効 | v2 |
| test-sakuma20260916 | `test-sakuma20260916` | test | `test-sakuma20260916-88df2d20-04e0-4131-9a1e-2c9ecf198c71` | 削除済み | v2 |
|  |  | test | `test-sakuma20260916-b5d2b782-0807-4b4a-9390-eaace54ff8ba` | 削除済み | v2 |
|  |  | test | `test-sakuma20260916-c354213f-5841-4a50-a6f2-b1913f15a0df` | 削除済み | v2 |
|  |  | test(ライト) | `test-sakuma20260916-d0002e8c-9f91-4248-abd1-aa2bc6fbee11` | 削除済み | v2 |
| エントリーポケット(デモ環境) | `baito-mynavi` | アルバイト募集(チャット+AI面接) | `baito-mynavi-5c90c8de-2bc7-4a21-a84a-c3b3b80dc8c8` | 有効 | v2 |
|  |  | アルバイト募集(動画説明会+チャット+AI面接) | `baito-mynavi-0e8b2d7b-2222-4026-a5b9-a9cc3169ba65` | 有効 | v2 |
|  |  | アルバイト募集(動画説明会+チャット+履歴書+AI面接) | `baito-mynavi-0dec5fad-29a0-4f32-ad3c-1cbdd7c583ed` | 有効 | v2 |
|  |  | アルバイト募集(動画説明会+チャット+履歴書+AI面接) | `baito-mynavi-592eadf0-37dd-46f8-b84e-a70a2f68127b` | 削除済み | v2 |
|  |  | テスト | `baito-mynavi-15cd72e8-d0c9-4983-aecf-f9b465e232de` | 有効 | v2 |
|  |  | テスト | `baito-mynavi-e2668f00-4442-4bba-aa47-44b32da139d2` | 有効 | v2 |
| ソフトバンク株式会社 | `softbank-crew` | 一次面接 | `softbank-crew-1b1f20e1-22c1-4ff4-806e-9be6fd8b1b67` | 有効 | v2 |
| 三菱UFJニコス | `cr-mufg` | AI面接 | `cr-mufg-222b904e-ade8-4e24-92a1-d9d9eebcbef4` | 有効 | v2 |
| 井出 v2 テスト | `ide-v2` | 井出 v2 テスト募集 | `ide-v2-acae3eb3-c59a-475e-9ee2-cfa23da3008b` | 有効 | v2 |
| 株式会社N (アルバイト/パート) | `nishimatsuya-ap` | AI面接テスト (条件確認付き) | `nishimatsuya-ap-v3` | 有効 | v2 |
|  |  | チュートリアル確認用 | `nishimatsuya-ap-f148faa9-eb6d-4be1-8850-665b5e57cd7b` | 有効 | v2 |
|  |  | テスト | `nishimatsuya-ap-322f7dd1-5488-475d-858a-a3a35b4f1098` | 有効 | v2 |
|  |  | 佐久間テスト | `nishimatsuya-ap-9ae3caa0-564d-4475-b7d0-965b12c80929` | 有効 | v2 |
|  |  | 小川　動作確認用 | `nishimatsuya-ap-8e0e8ab6-a9c4-497b-adaf-18ecec65cda0` | 有効 | v2 |
| 株式会社R4 | `r-4-co` | test | `r-4-co-fd85f15e-e26c-4ec7-8e42-097f434c6c3a` | 削除済み | v2 |
|  |  | アルバイト募集(フォーム+AI面接) | `r-4-co-805b5079-9ded-4cb4-9419-8041085e31dc` | 有効 | v2 |
|  |  | アルバイト募集(動画説明会+フォーム+AI面接) | `r-4-co-5bd9d8e1-b00f-4320-affe-1a130b7d8869` | 有効 | v2 |
|  |  | アルバイト募集(動画説明会+フォーム+履歴書+AI面接) | `r-4-co-aa51feeb-5522-4b6f-bec9-57e0dc4c8627` | 有効 | v2 |
|  |  | アルバイト募集(動画説明会+フォーム+履歴書+AI面接)(コピー) | `r-4-co-607da0b8-bfc6-4d69-b54c-c6b840e6ed36` | 有効 | v2 |
| 株式会社JSONTYPER | `jsontyper` | AI面接テスト | `jsontyper-d52557bc-19dc-43db-89f7-f49d98373eb2` | 有効 | v2 |
|  |  | AI面接（ガクチカ、強み、挫折した経験）_深掘り3-5回 | `jsontyper-b39614e2-a329-485f-a352-7ecf093df366` | 有効 | v2 |
|  |  | AI面接（中途デフォルト）_深掘り3-5回 | `jsontyper-6c015588-c1b7-4851-b578-cd2cf5574a07` | 有効 | v2 |
|  |  | L740_アジェンダ確認 | `jsontyper-b09ce36d-2ec3-42a8-9d86-badeed9de9ce` | 有効 | v2 |
|  |  | L740確認用 | `jsontyper-e9fd3f5a-ee8a-437e-881a-6a8ddf41edb2` | 有効 | v2 |
|  |  | L769確認用 | `jsontyper-5d20f79f-cdff-4acf-8836-d0c17eac7af4` | 有効 | v2 |
|  |  | QA_L750_データ・数値の扱い経験確認用募集 | `jsontyper-e4dbea94-e02e-43ad-8cd7-34c0dda806d2` | 有効 | v2 |
|  |  | QA_一問一答(gemini 3.5 flash-lite) | `jsontyper-3069d982-9ba6-4a6c-9507-39ff0ee27d72` | 削除済み | v2 |
|  |  | QA_一問一答(gemini 3.5 flash-lite) | `jsontyper-78d1cdc5-7056-4c90-89de-c0d5c80fb486` | 有効 | v2 |
|  |  | QA_新卒デフォルト(gemini 3.5 flash-lite) | `jsontyper-cec1c3d2-1087-413f-a4a6-ba8f9073631d` | 有効 | v2 |
|  |  | QA_深掘り質問①(gemini 3.5 flash-lite) | `jsontyper-c78cc5ef-9005-4b8c-9e59-e2cacf9e4c05` | 有効 | v2 |
|  |  | QA_深掘り質問②(gemini 3.5 flash-lite) | `jsontyper-d5e8072c-32d1-469a-b688-09aa5b639157` | 有効 | v2 |
|  |  | QA_深掘り質問③(gemini 3.5 flash-lite) | `jsontyper-7e68264a-e9be-4576-adef-55926609c081` | 有効 | v2 |
|  |  | ogawa test | `jsontyper-76401d99-42ec-44c1-b97b-261001b65720` | 有効 | v2 |
|  |  | でも | `jsontyper-89f168ae-8805-4c3c-a270-de3e31a7e09a` | 削除済み | v2 |
|  |  | アジェンダtest | `jsontyper-a1a77760-d962-4134-b08c-7145f160cd91` | 削除済み | v2 |
|  |  | アジェンダtest(コピー) | `jsontyper-82984f02-d9e2-4daf-ad0c-9fed6203fcd7` | 削除済み | v2 |
|  |  | アジェンダテスト佐藤 | `jsontyper-82b0c19c-acaf-4a4b-86cc-76956e81c5ca` | 有効 | v2 |
|  |  | アジェンダテスト２ | `jsontyper-532e8a62-028c-4709-85a0-eec831bb85fb` | 有効 | v2 |
|  |  | アジェンダ確認用 | `jsontyper-a7bb8709-3ab5-4363-a65d-7d38082e8e4a` | 有効 | v2 |
|  |  | デモ | `jsontyper-ca24aa7f-f70b-49e2-8227-b6638447dc0d` | 削除済み | v2 |
|  |  | デモ撮影用 | `jsontyper-d01eefa5-8529-4574-ba34-722e10d55b92` | 有効 | v2 |
|  |  | 佐久間アジェンダテスト② | `jsontyper-9820ad72-8014-4bf5-80c9-9618c179781a` | 有効 | v2 |
|  |  | 佐藤 テスト | `jsontyper-8d39c85b-71c4-460d-ac7a-9498c84f5459` | 有効 | v2 |
|  |  | 招待コード入場（メール照合あり） | `jsontyper-4573dab0-830e-47b4-b490-dd802eac181e` | 有効 | v2 |
|  |  | 招待コード入場（メール照合なし） | `jsontyper-b523d125-88fc-4dd3-897c-7c13f517a030` | 有効 | v2 |
|  |  | 新規AI面接 | `jsontyper-a9657ee1-211e-437f-b1a2-d6fd83c5c01e` | 有効 | v2 |
|  |  | 日本ハムキャリアコンサルティング株式会社_検証用 | `jsontyper-4cd4aef4-f1dd-445b-8506-ab9c37ecc4c4` | 有効 | v2 |
| 株式会社JSONTYPER(jsontyperadmin) | `jsontyperadmin` | 1問1答 テスト | `jsontyperadmin-b365af2e-8d9d-4355-89fb-58bb66ed2411` | 有効 | v2 |
|  |  | AI面接デモ(コピー) | `jsontyperadmin-bc7f8492-f9c1-43c0-a77a-e1cfe0ec9f9f` | 有効 | v2 |
|  |  | QA未実施質問事項② | `jsontyperadmin-5ca755b5-c64d-4c31-90d8-a96ddd05b57a` | 有効 | v2 |
|  |  | QA未実施質問項目① | `jsontyperadmin-95dbeae2-f2bf-4abb-ac60-1c06a801b4be` | 有効 | v2 |
|  |  | QA未実施質問項目③ | `jsontyperadmin-dec7f9f6-03e7-498f-ac68-c7afc39f19df` | 有効 | v2 |
|  |  | xxx | `jsontyperadmin-3b823f6d-0262-4212-8e4f-a2dbc673bf6b` | 有効 | v2 |
|  |  | よこたテスト1008 | `jsontyperadmin-b521ca10-2b7e-42fe-99d0-1dc43aea215b` | 有効 | v2 |
|  |  | キャリア採用 | `jsontyperadmin-af36c5ec-1986-432a-9570-984e2ed99c64` | 有効 | v2 |
|  |  | チャットのテスト | `jsontyperadmin-d3bc1a3d-b3f9-48ef-b76a-087948a7f624` | 有効 | v2 |
|  |  | チャットテスト | `jsontyperadmin-99245d80-90f7-4f74-ae41-1f1e488ddbd3` | 有効 | v2 |
|  |  | テストAI面接 | `jsontyperadmin-6dec5183-b938-4dc0-9c8c-a76aa0ed7ad9` | 有効 | v2 |
|  |  | テスト中村 | `jsontyperadmin-dd2f87c4-9433-4f1f-a00e-6b2b3133b62d` | 有効 | v2 |
|  |  | ファイルアップロードのテスト | `jsontyperadmin-01a14ef9-7281-43f5-acce-aa7e22f5ddc6` | 有効 | v2 |
|  |  | 募集②アルバイト募集(動画説明会+チャット+AI面接) | `jsontyperadmin-0e0e3a9d-45c7-4edc-9c65-512fd323739a` | 有効 | v2 |
|  |  | 応募テスト | `jsontyperadmin-4838839e-4d03-44d0-b7c0-1ba4fbbfe6f8` | 有効 | v2 |
| 株式会社JSONTYPER（AI面接） | `jsontyper-ai-intv` | AI面接 | `jsontyper-ai-intv` | 有効 | v1 |
|  |  | test | `jsontyper-ai-intv-2af3e023-dc29-4f97-9557-d9a7b44a00b4` | 削除済み | v1 |
| 株式会社アドバ | `adva` | アルバイト募集(フォーム+AI面接) | `adva-33426515-6848-4f69-a3c8-ce65996c2e50` | 有効 | v1 |
|  |  | アルバイト募集(動画説明会+フォーム+AI面接) | `adva-89da7c1d-b662-4830-8a85-a2b32080f9d0` | 有効 | v1 |
|  |  | アルバイト募集(動画説明会+フォーム+履歴書+AI面接) | `adva-c2b6fe4c-494d-4a20-97e1-4b1095dab525` | 有効 | v1 |
| 株式会社アピステ | `apiste` | 新卒採用デモ | `apiste-0c1fa9a5-39d2-45b7-ad64-47c9cd7fb34d` | 有効 | v1 |
| 株式会社ソラスト | `solasto` | 【E2E】ソラスト v2 アジェンダ確認用 | `solasto-7451b21a-f6a9-4e37-b344-e239202222a8` | 有効 | v1 |
| 株式会社トーコン | `tokon` | アルバイト募集(フォーム+AI面接) | `tokon-82d5f715-45d9-4a1d-8ee3-e1b0f924f177` | 有効 | v1 |
|  |  | アルバイト募集(動画説明会+フォーム+AI面接) | `tokon-a2168954-f76e-4879-b8ab-11f9673e0669` | 有効 | v1 |
|  |  | アルバイト募集(動画説明会+フォーム+履歴書+AI面接) | `tokon-3cb72371-9587-4256-9440-3f2d7f2a5316` | 有効 | v1 |
| 株式会社リクルート | `r-recruit` | AI面接 (管理画面設定) | `r-recruit-71acf298-f8be-4c13-bae1-4c132faf67b4` | 有効 | v2 |
|  |  | harutaka AI面接デモ (2028/08/07~) | `r-recruit-8d2a4a89-0a7a-4339-8991-0359bdf60d38` | 有効 | v2 |
|  |  | harutaka AI面接デモ (2028/08/07~)(コピー) | `r-recruit-7d52f12b-b0b7-4dba-9e0c-2c315bc71398` | 有効 | v2 |
| 濱崎ライトプランテスト | `hamasaki-lightplan` | 標準版 | `hamasaki-lightplan-d39a7c7e-0e13-4571-9c8e-375b300ad748` | 有効 | v2 |
|  |  | 標準版２ | `hamasaki-lightplan-cccd093c-9135-4044-a181-594f3a7ba1e2` | 有効 | v2 |
|  |  | 簡易版 | `hamasaki-lightplan-83a83e52-f3b6-470e-9fd2-308cf0c424d5` | 有効 | v2 |
|  |  | 詳細版 | `hamasaki-lightplan-c1c3583f-cbaa-4a05-99c3-8942849d9f29` | 有効 | v2 |
|  |  | 詳細版２ | `hamasaki-lightplan-685c01c7-005f-49a3-a3e7-9154d007a4cb` | 有効 | v2 |
