# 質問に Gemini 3.7 Flash を選ぶと、挨拶のあと面接が止まる

作成日: 2026-10-29
最終更新: 2026-10-29
ステータス: 進行中
起点: QA

## このファイルの役割

QA の報告から見つかった 2 つの問題の、環境・原因・修正の要否を置く。修正の論点は discussion、設計と SQL は plan に置く。正本はこのリポジトリ（ilink）で、ilink-ai-backend 側の文書は作らない。

- 問題 1: 質問に Gemini 3.7 Flash を選ぶと、挨拶のあと面接が止まる（ilink-ai-backend）
- 問題 2: テンプレートからアジェンダを作ると、画面に出る版と面接で使うモデルがずれる（company-web）。QA で「初期値の 3.7 Flash なら止まらない」のはこのずれのため

- 下流: `discussion/2026/20261029-gemini-37-flash-interview-stop.md`
- 関連: issue #2888（確認中に見つかった）、ilink-ai-backend PR #2513（問題 1）、PR #3462（問題 2）

## 環境・症状

- 発見日: 2026-10-29
- 環境: production・development（QA）
- 対象: 問題 1 は、質問に Gemini 3.7 Flash（v5）を選んだ募集。問題 2 は、テンプレートからアジェンダを作った募集のうち、v4 以外の行が選ばれた質問
- 表示されたエラー: `API request failed (attempt 1/3): AxiosError: Request failed with status code 500`（問題 1）。問題 2 はエラーなし

### 再現手順・再現性

問題 1

1. アジェンダの質問（ガクチカなど）の「生成AIのバージョン」で Gemini 3.7 Flash を選んで保存する
2. その募集で面接を受ける
3. 挨拶は出るが、次のターンから 500 になり、面接が進まない

再現率: 毎回（シーンの設定が v4 の場合）

問題 2

1. 採用フローで AI 面接のステップを作り、テンプレート（新卒など）からアジェンダを追加する
2. 各質問の「生成AIのバージョン」を見る。ガクチカは、QA では Gemini 3.7 Flash、本番では Gemini 2.5 Flash と出る（どの版が出るかは質問と環境で違う）
3. DB の `job_interview_sections.llm_model_version_id` を見る。どちらの環境も v4（Gemini 3.5 Flash-Lite）が入っている

再現率: 毎回

### 期待値と実挙動

| | 期待値 | 実挙動 |
|---|---|---|
| 問題 1: 3.7 Flash を選んだ質問 | 3.7 Flash で質問を作り、面接が進む | 3.7 Flash が受け付けない設定を渡して 400 になり、面接が止まる |
| 問題 2: 面接で使うプロンプト | 画面に出る版 | 画面に出る版（ずれていない） |
| 問題 2: 面接で使うモデル | 画面に出る版のモデル | 画面の版に関係なく Gemini 3.5 Flash-Lite |

### 原文

QA の報告:

> 申し訳ありません、現在本番環境にてSMBパッケージ対応の
> AI面接アジェンダのコンピテンシーを削除https://github.com/jsontyper/ilink/issues/2888
> を確認しようとし、記載の合った通り、gemini3.7flashをガクチカなどで設定して実施しようとしたのですが、
> 添付している画像の通り
> API request failed (attempt 1/3): AxiosError: Request failed with status code 500
> 等が頻発して面接が挨拶以降全く進まないことを確認しております。
> 確認したところQA環境でも同様の現象を確認しております。
> 生成AIのバージョンとしてgemini3.7flashを選ぶことができてしまいますが、まだこちらは確認が出来ない状態でしょうか。
> 今更の報告になり申し訳ありません、ご確認の程よろしくお願いいたします。

QA の追加の確認結果:

> 追加で調べて分かったことなんですが、こちら、QA環境だとAI面接のステップを作成し、新卒などのアジェンダを追加した時、初期値として、gemini3.7flashが選ばれているのですが、その状態だとエラーにならず面接が進められるようです。しかし、一度でも他のバージョンを選んでから再度gemini3.7flashを選ぶと、面接時にエラーが発生してしまうようです。しかし、本番では初期値がgemini2.5flashなため、後からgemini3.7flashを選ばなければならないため100％この現象が発生するものと思われます

原文の保管先: QA からの報告（担当エンジニアに共有されたもの）

## 事実

### タイムライン

問題 1 のログ（時刻は UTC）

| 時刻 | 環境 | 出来事 | 出典 |
|---|---|---|---|
| 2026-10-29 05:47〜05:48 | 本番 | `THINKING_LEVEL_MINIMAL` の 400 が 12 件 | api-entry-interview-production |
| 2026-10-29 05:54〜05:55 | QA | 同じ 400 が 6 件 | api-terras-development |
| 2026-10-29 06:06 | 本番 | 同じ 400 が 3 件（セッション bd604e97-1407-4186-bf4b-bd5bac95745d） | api-entry-interview-production |
| 2026-10-29 06:08〜06:09 | QA | 未編集の質問（モデル v4）の面接は全ターン成功 | api-terras-development |
| 2026-10-29 06:11〜06:12 | QA | 3.7 Flash に編集した質問の面接で、同じ 400 が 6 件 | api-terras-development |

本番のログの抜粋:

```
06:06:12.177 [InterviewContext] セクション別モデルを適用: section=gakuchika, model=gemini-3.7-flash-genai-oidc
06:06:12.178 InterviewContext: モデル名 = gemini-3.7-flash-genai-oidc, 温度 = 0.5, max_tokens = 2000, location = None, thinking_level = minimal, thinking_budget = None
06:06:12.181 [PERFORMANCE] ChatGoogleGenerativeAI init: model=gemini-3.7-flash, location=global, thinking_level=minimal
06:06:12.859 Unexpected error: ... Failed to invoke LLM chain
  google.genai.errors.ClientError: 400 INVALID_ARGUMENT. {'error': {'code': 400, 'message': 'Thinking level is unsupported: THINKING_LEVEL_MINIMAL', 'status': 'INVALID_ARGUMENT'}}
```

3 件ずつ並ぶのは、フロントが 3 回やり直すため。

問題 2 のコードと DB

| 日付 | 出来事 | 出典 |
|---|---|---|
| 2026-05-21 | 質問（`job_interview_sections`）にモデルの列が付く | commit e9baf13ea |
| 2026-06-16 | テンプレートからの一括作成で、既定のモデルを入れるようになる | commit 61390b66b |
| 2026-07-06 | 既定のモデルを Gemini 3 に変える | commit 993a3886c |
| 2026-08-22 | 既定のモデルを v4（Gemini 3.5 Flash-Lite）に変える | commit 2bbbed2c7 |
| 2026-10-27 | 本番に v5（Gemini 3.7 Flash）のモデルが入る | 本番 DB `llm_model_version_masters` |
| 2026-06-26〜07-02 | 本番で「v4 と出て 2.5 Flash で動く」質問が作られる（14 問） | 本番 DB |
| 2026-08-17〜10-29 | 本番で「v2 と出て 3.5 Flash-Lite で動く」質問が作られる（95 問） | 本番 DB |
| 2026-10-27〜10-29 | 本番で「v5 と出て 3.5 Flash-Lite で動く」質問が作られる（8 問） | 本番 DB |

QA の検証用の募集では、テンプレートで作った直後の質問はマスターの行が v5 でもモデルは v4 のままで、編集して保存した質問だけモデルが v5 になっていた。

本番 DB は `bq query`（`terras-entry-interview-prod` の `entry_interview_replica`）で読んだ。ずれている質問の件数は plan の SQL の「変更前」と同じ条件。そのほかの件数のクエリ:

```sql
-- 3.7 Flash（v5）を選んでいる質問
SELECT count(*), count(DISTINCT jic.job_id)
FROM job_interview_sections jis, job_interview_configs jic, jobs j, llm_model_version_masters l
WHERE jic.id = jis.job_interview_config_id AND j.id = jic.job_id AND l.id = jis.llm_model_version_id
  AND jis.deleted = false AND jic.deleted = false AND j.deleted = false AND l.prompt_version = 'v5';

-- モデルの列が空の質問（自己紹介・クロージングを除く）
SELECT count(*), count(DISTINCT jic.job_id)
FROM job_interview_sections jis, interview_section_masters ism, job_interview_configs jic, jobs j
WHERE ism.id = jis.section_master_id AND jic.id = jis.job_interview_config_id AND j.id = jic.job_id
  AND jis.deleted = false AND jic.deleted = false AND j.deleted = false AND ism.deleted = false
  AND COALESCE(ism.category, '') NOT IN ('opening', 'closing') AND jis.llm_model_version_id IS NULL;
```

### コード調査

問題 1（ilink-ai-backend。base は `origin/release/20261104`）

- `app/services/virtual_human_service/interview_context.py:315-317` 質問ごとのモデルが無ければ、作ってあるモデル（シーンのモデル）をそのまま使う
- `app/services/interview_config_resolver.py:357-367` DB の行のうち、間の質問だけを質問の一覧にする。自己紹介・クロージングの行のモデルは読まないので、挨拶は 315-317 行でシーンのモデルのまま動く（挨拶は止まらない）
- `app/services/virtual_human_service/interview_context.py:325` 質問のモデルがシーンのモデルと同じなら、作ってあるモデルをそのまま使う
- `app/services/virtual_human_service/interview_context.py:338` 違う場合は、シーンの面接官の設定をコピーしてモデル名だけ差し替える。`thinking_level` などはシーンの値が残る
- `app/yaml/interviews/*/config.v4.yaml` 57 件すべてで、面接官のモデルが Gemini 3.5 Flash-Lite、`thinking_level: minimal`
- `app/services/llm_models/gemini_genai_oidc_model.py:155-158` 渡された `thinking_level` は、モデルの既定値より優先される
- `app/services/llm_models/gemini_genai_oidc_model.py:104-110` 3.7 Flash の既定の `thinking_level` は `low`

問題 2（company-web。base は `origin/release/20261104`）

- `services/company-web/src/types/agenda.ts:401` テンプレートの項目を code だけでマスターの行に引き当てる。同じ code の行は版ごとにあるので、一覧で先に来た行になる
- `services/company-web/src/app/api/companies/[companyCode]/interview-section-masters/route.ts:59` マスター一覧の並びは category と code だけで、版の順は決めていない
- `services/company-web/src/components/contents/agenda/ai-interview/hooks/use-agendas.hook.ts:117` 旧画面も同じ引き当て
- `services/company-web/src/app/api/companies/[companyCode]/jobs/[jobCode]/interview-config/route.ts:324` 一括作成では、どの行を選んでもモデルは既定の値を入れる
- `services/company-web/src/components/features/agenda/recruitment-flow-contents/ai-interview-content/agenda-item-edit-form.tsx:127`、`services/company-web/src/components/features/agenda-item-form/agenda-item-form.tsx:187` 1 問ずつの追加・編集は、選んだ行のモデルを入れる（ずれない）
- ilink-ai-backend `app/services/interview_config_resolver.py:249` プロンプトの版はマスターの行（画面の版）から取る
- ilink-ai-backend `app/services/interview_config_resolver.py:276-281` モデルは質問のモデルの列から取る。モデルの行が削除・無効なら使わない

### 確定事実

- 問題 1: 質問のモデルがシーンのモデルと違うと、シーンの `thinking_level: minimal` がそのまま 3.7 Flash に渡り、400 になる
- 問題 1: 本番で 3.7 Flash を選んでいる質問は 12 問・3 募集（2026-10-29 時点）
- 問題 2: 画面に出る版とプロンプトは、同じマスターの行で決まる。モデルだけが別の列で決まる
- 問題 2: テンプレートから作ると、どの版の行が選ばれるかは質問と環境で違う（ガクチカは本番 v2、QA v5。本番でも v4・v5 の行が選ばれた質問がある）。モデルは常に既定の値が入る
- 問題 2: 1 問ずつの追加・編集ではずれない
- 問題 2: 本番でずれている質問は 117 問・65 募集・34 社（2026-10-29 時点。削除済みと自己紹介・クロージングを除く）
- ai-backend は、自己紹介・クロージングの行に保存したモデルを使わない。いつもシーンのモデルで動く
- QA で「初期値の 3.7 Flash なら止まらない」のは、初期値の質問が実際には 3.5 Flash-Lite（シーンと同じモデル）で動いていて、問題 1 の切り替えが起きないため

### 未確定事項

- 本番で 3.7 Flash を選んでいる 3 募集が、実際の顧客の募集か検証用か。顧客の募集なら、PR #2513 が本番に出るまで受けると止まる
- シーンの設定に `location: asia-northeast1` を持つもの（br-campus-solution の v2 など）で、質問に 3.5 Flash-Lite や 3.7 Flash を選んだときに動くか（ilink-ai-backend PR #2513 のレビューで出た懸念。確かめていない）
- 2026-06-26〜07-02 の 14 問と、2026-08-17〜08-22 に作られた分が、当時どの既定のモデルで作られたか。既定の変更（commit 993a3886c・2bbbed2c7）と、v3 を廃止したときの移行（`.claude/work/20260823-llm-generation-migration.md` の Step 1・Step 2）を本番で流したかを見れば確かめられる。修正には影響しない

## 原因

問題 1

質問ごとにモデルを切り替えるとき、シーンの面接官の設定をコピーしてモデル名だけ差し替えている。シーンの `thinking_level: minimal` は、シーンのモデル（3.5 Flash-Lite）用の値で、3.7 Flash は受け付けない。

問題 2

テンプレートから作るとき、質問の行とモデルを別々のルールで決めている。

- 質問の行: code だけで選ぶので、版が一覧の並びで決まる（質問と環境で違う）
- モデル: 選んだ行を見ずに、既定の値を入れる

プロンプトは行から、モデルは列から取るので、面接では「画面の版のプロンプト × 既定のモデル」で動く。

## 修正の要否

要。

- 影響: 問題 1 は本番 12 問・3 募集。問題 2 は本番 117 問・65 募集・34 社。内訳は plan の「対象」
- 論点: 問題 1 の直し方 / 問題 2 の直し方・テンプレートで使う版・既存のずれをどちらに合わせるか（discussion）
