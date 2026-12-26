# 質問に Gemini 3.7 Flash を選ぶと面接が止まる件 設計・実装計画

作成日: 2026-10-29
最終更新: 2026-10-29
ステータス: 進行中

## このファイルの役割

問題 1（3.7 Flash で面接が止まる）と問題 2（テンプレートで作ると画面の版とモデルがずれる）の設計・実装 TODO と、既存データを揃える SQL を置く。

- 上流: `bug/2026/20261029-gemini-37-flash-interview-stop.md`、`discussion/2026/20261029-gemini-37-flash-interview-stop.md`
- 関連: ilink-ai-backend PR #2513、PR #3462
- 正本リポジトリ: ilink

## 前提

質問に 3.7 Flash を選ぶと面接が止まる（問題 1）。調べる中で、テンプレートから作ると画面の版とモデルがずれる問題（問題 2）も見つかった。両方を直し、問題 2 は既存データも揃える。

- 問題 1 は D-1 に従う
- 問題 2 の D-2・D-3・D-4 は責任者の確認待ち。この plan は担当の案で書いている。決定が変わったら作り直す
- スコープ外: 自己紹介・クロージングのモデル（ai-backend が使わない）、モデルの列が空の質問

## 設計

### 問題 1（ilink-ai-backend）

- `InterviewContext._resolve_model_for_section` で別のモデルに切り替えるときは、シーンの設定から `thinking_level` だけを外して渡す。切り替え先のモデルは自分の既定値を使う（3.7 Flash は `low`）
- `temperature`・`max_tokens`・`thinking_budget`・`location` は今までどおり引き継ぐ
- モデルが切り替わらない場合は変えない

### 問題 2（company-web）

- テンプレートから作るときは、各質問の v4 の行を使う（新しい画面・旧画面）。v4 の行が無い code は、新しい画面ではエラー、旧画面ではその質問を飛ばす（どちらも今の挙動のまま）（D-2・D-3 未決・担当の案）
- 一括作成（PUT `interview-config`）のモデルは今までどおり既定（v4）を入れる。行も v4 になるので、画面の版・プロンプト・モデルが揃う。選ばなかった案: 質問のモデルを選んだ行のモデルにする（テンプレートでは結果が同じなので変えない）
- 既存のずれは、SQL で質問のモデルを画面の版の行のモデルに書き換える（D-4 未決・担当の案）

## TODO

### Step 1: 3.7 Flash で止まらないようにする（ilink-ai-backend PR #2513、release/20261104）

- [x] `_resolve_model_for_section` でシーンの `thinking_level` を渡さない
- [x] pytest: `test_section_model_drops_scene_thinking_level` を追加。品質ゲート 7327 passed, 334 skipped
- [ ] QA: 質問に 3.7 Flash を選んだ募集で、面接が最後まで進むこと

### Step 2: テンプレートから作るときにずれないようにする（PR #3462、release/20261104）

- [x] company-web: テンプレートから作るとき、各質問の v4 の行を使う
- [x] vitest: 変更したテスト 3 ファイルと `interview-config/__tests__/route.test.ts`（`use-recruitment-flow-step.hook.test.ts` の 3 件は base でも落ちる既存の失敗）
- [x] 本番に、テンプレートで使う 9 つの code の v4 の行がそろっていること（2026-10-29 確認。9 行とも有効・モデル v4）
- [ ] QA に、同じ 9 つの v4 の行がそろっていること（未確認）
- [ ] QA: テンプレートから作った質問が v4（Gemini 3.5 Flash-Lite）と出て、DB のモデルも同じであること

### Step 3: 既存のずれを揃える（SQL）

- [ ] D-4 が決まる（「画面の版に合わせてモデルを変える」以外に決まったら、この Step は作り直す）
- [ ] dev で下の SQL を流す
- [ ] dev で、モデルが 2.5 Flash・3.7 Flash に変わった募集を 1 つずつ選び、面接が最後まで進むこと
- [ ] stg で下の SQL を流す
- [ ] 本番で下の SQL を流す

各環境の確認方法: 変更前の SELECT の件数を確かめてから COMMIT する（本番は「対象」の表と照らす）。COMMIT のあと、変更前の SELECT を流し直して 0 件になること。

## SQL: 質問のモデルを画面の版に揃える

dev・stg・本番で同じ SQL を使う。環境ごとに違う ID や値は入っていない。

### 実行の順番

D-4 が「画面の版に合わせてモデルを変える」に決まってから流す。

| 順 | 環境 | タイミング |
|---|---|---|
| 1 | dev | ilink-ai-backend PR #2513 と PR #3462 が dev に出たあと |
| 2 | stg | 2 つの PR が stg に出たあと |
| 3 | 本番 | 2 つの PR が本番に出たあと |

どの環境でも、2 つの PR がその環境に出てから流す。

- PR #2513 より前に流すと、3.7 Flash に変わる質問の募集で面接が止まる
- PR #3462 より前に流すと、そのあとテンプレートで作られた分がずれたまま残る。その場合は、PR が出たあとに同じ SQL をもう一度流す

### 対象（2026-10-29 時点・本番）

dev・stg の件数は、流すときに変更前の SELECT で確かめる。

画面に出る版とプロンプトは同じ版なのに、モデルだけ別の版のもので動いている質問。モデルを、画面に出る版のものに変える。

| 画面に出る版 | 使っているプロンプト | 今のモデル（ずれている） | 揃えたあとのモデル | 質問数 | 募集数 |
|---|---|---|---|---|---|
| v2（Gemini 2.5 Flash） | v2 | Gemini 3.5 Flash-Lite | Gemini 2.5 Flash | 95 | 61 |
| v4（Gemini 3.5 Flash-Lite） | v4 | Gemini 2.5 Flash | Gemini 3.5 Flash-Lite | 14 | 4 |
| v5（Gemini 3.7 Flash） | v5 | Gemini 3.5 Flash-Lite | Gemini 3.7 Flash | 8 | 4 |

合計 117 問・65 募集・34 社。

対象にしないもの:

- 自己紹介・クロージング。ai-backend は、この行に保存したモデルを使わない（いつもシーンのモデルで動く）
- モデルの列が空の質問（29 問・14 募集）。空のときはシーンのモデルで動く
- 削除済みのアジェンダ・質問・募集
- 無効・削除済みのマスターの質問（面接で出題されない）
- 変更後のモデルが無効・削除済みのもの（ai-backend がそのモデルを使わない）

### SQL

```sql
BEGIN;
-- 変更前
SELECT j.company_code, j.code AS job_code, ism.prompt_version AS display_version,
       cur.name AS current_model, tgt.name AS new_model, count(*)
FROM job_interview_sections jis, interview_section_masters ism, job_interview_configs jic, jobs j,
     llm_model_version_masters cur, llm_model_version_masters tgt
WHERE ism.id = jis.section_master_id
  AND jic.id = jis.job_interview_config_id
  AND j.id = jic.job_id
  AND cur.id = jis.llm_model_version_id
  AND tgt.id = ism.llm_model_version_id
  AND jis.deleted = false
  AND jic.deleted = false
  AND j.deleted = false
  AND ism.deleted = false
  AND ism.is_active = true
  AND tgt.deleted = false
  AND tgt.is_active = true
  AND COALESCE(ism.category, '') NOT IN ('opening', 'closing')
  AND jis.llm_model_version_id <> ism.llm_model_version_id
GROUP BY j.company_code, j.code, ism.prompt_version, cur.name, tgt.name
ORDER BY j.company_code, j.code;

UPDATE job_interview_sections jis
SET llm_model_version_id = ism.llm_model_version_id,
    updated_at = now()
FROM interview_section_masters ism, job_interview_configs jic, jobs j, llm_model_version_masters tgt
WHERE ism.id = jis.section_master_id
  AND jic.id = jis.job_interview_config_id
  AND j.id = jic.job_id
  AND tgt.id = ism.llm_model_version_id
  AND jis.deleted = false
  AND jic.deleted = false
  AND j.deleted = false
  AND ism.deleted = false
  AND ism.is_active = true
  AND tgt.deleted = false
  AND tgt.is_active = true
  AND COALESCE(ism.category, '') NOT IN ('opening', 'closing')
  AND jis.llm_model_version_id <> ism.llm_model_version_id;

-- 変更後（この UPDATE で変えた質問。now() はトランザクションの中で同じ値になる）
SELECT j.company_code, j.code AS job_code, ism.prompt_version AS display_version,
       cur.name AS current_model, count(*)
FROM job_interview_sections jis, interview_section_masters ism, job_interview_configs jic, jobs j,
     llm_model_version_masters cur
WHERE ism.id = jis.section_master_id
  AND jic.id = jis.job_interview_config_id
  AND j.id = jic.job_id
  AND cur.id = jis.llm_model_version_id
  AND jis.updated_at = now()
GROUP BY j.company_code, j.code, ism.prompt_version, cur.name
ORDER BY j.company_code, j.code;
-- COMMIT;
-- ROLLBACK;
```

## 参照

- ilink-ai-backend: `app/services/virtual_human_service/interview_context.py`（`_resolve_model_for_section`）、`tests/app/services/virtual_human_service/test_interview_context_section_model.py`
- company-web: `services/company-web/src/types/agenda.ts`（`findTemplateSectionMaster`）、`services/company-web/src/components/contents/agenda/ai-interview/hooks/use-agendas.hook.ts`
- 根拠の file:line は bug の「コード調査」
