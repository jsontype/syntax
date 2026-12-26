# 生成AI世代の廃止に伴うアジェンダの移行手順

作成日: 2026-08-23
最終更新: 2026-08-23
ステータス: 実施中（dev の一部募集で Step 1 を適用済み）

生成AI世代（`prompt_version`）をマスターから論理削除したあと、**その世代を参照している
既存のAI面接アジェンダを生存世代へ寄せる**ための SQL 手順書。

世代を廃止するたびに使う想定の作業手順。適用範囲と実施記録は
`.claude/work/20260822-r-4-co-light-plan-qa.md` 側に残す。

対象環境（development / staging / production）の AlloyDB（PostgreSQL）に接続して実行する。
DB 接続情報は各環境の Secret Manager / インフラ設定に従う。

## この手順が必要になるとき

`interview_section_masters` または `llm_model_version_masters` の行を論理削除したとき。
アプリ側に既存データを移行する仕組みが無いため、**廃止した世代を指すアジェンダは
そのまま取り残される**。

`getDefaultLlmModelVersionId()`（`libs/llm-model-versions.server.ts`）は呼ばれた時点の
既定世代を引くだけで、過去に作られたセクションを遡って更新しない。そのため世代を廃止する
たびに、廃止前に作られた募集が取り残される。

## 前提: 2 種類の参照と、廃止時の挙動の違い

`job_interview_sections` は世代に関わる参照を 2 つ持ち、**廃止されたときの ai-backend の
扱いが違う**。

| カラム | 参照先 | 参照先が削除済みのときの挙動 | 気づけるか |
| --- | --- | --- | --- |
| `section_master_id` | `interview_section_masters` | `interview_config_resolver.py` が `continue` で**その設問ごと除外**する | 管理画面には表示されるので気づきにくい |
| `llm_model_version_id` | `llm_model_version_masters` | `_extract_section_model_name` が `None` を返し、**面接全体の既定モデルへフォールバック**する | 動作するため気づけない |

前者は**応募者に質問が出題されなくなる**ため復旧の緊急度が高い。
後者は動作するが、**同じ面接の中で設問ごとに使う LLM が変わる**（混在する）。

管理画面側の GET（`getInterviewConfig`）は join したマスターの `deleted` を見ないため、
**どちらも画面表示では検出できない**。

### 画面操作では直しきれない

管理画面のアジェンダ編集で世代を選び直すと `section_master_id` と `llm_model_version_id` の
両方が更新されるが、次の 2 つは画面から手が出せない。

- **固定枠（自己紹介・クロージング）**: 編集ボタンが出ない
  （`ai-interview-editor.tsx` の `onEdit` が `isFixedSection` で `undefined` になる）
- **廃止世代を指す設問**: 世代の選択肢はマスター一覧（生存行のみ）から作るため 0 件になり、
  プルダウンが `isDisabled` のまま固定される

このため本手順の SQL で一括更新する。

## Step 0: 影響範囲の確認

移行先は**現在の既定世代**（`src/types/llm-model-version.ts` の
`DEFAULT_LLM_PROMPT_VERSION`）。以下の SQL は `'v4'` を移行先とする例なので、
既定世代が変わったら置き換える。

**0-1 に出た行が Step 1 の対象、0-3 に出た行が Step 2 の対象**で、そこに出なければ
その Step の対応は不要。ただし 0-1 / 0-3 は**マスターの生存だけを見ている**ため、
これに出てこなくても次の 2 つは別途確認する。

| 確認 | なぜ 0-1 / 0-3 では出ないか |
| --- | --- |
| 0-5（YAML の実在） | マスターは生存しているため。YAML が無いと面接が 500 で始まらない |
| 0-4（移行先の有無） | Step 1 の JOIN が成立せず、対象から黙って漏れるため |

なお ai-backend は `deleted` と `is_active` の**両方**で除外する
（`interview_config_resolver.py` の `master.deleted or not master.is_active`）。
そのため以下のクエリも両方を条件に入れている。`is_active = false` だけの行を見落とすと
同じ症状を取りこぼす。

### 0-1. 廃止世代を指す設問の件数（Step 1 の対象）

```sql
SELECT
  m.code,
  m.prompt_version,
  count(*)                    AS section_count,
  count(DISTINCT c.job_code)  AS job_count
FROM job_interview_sections s
JOIN job_interview_configs c ON c.id = s.job_interview_config_id
JOIN interview_section_masters m ON m.id = s.section_master_id
WHERE s.deleted = false
  AND c.deleted = false
  AND (m.deleted = true OR m.is_active = false)
GROUP BY m.code, m.prompt_version
ORDER BY section_count DESC;
```

ここに出た件数がそのまま「面接で出題されていない設問」の数になる。

### 0-2. 影響を受ける企業・募集の一覧

0-1 の内訳。**公開中（`is_active = true`）の募集を先頭に並べる**。そこが実際に応募者へ
質問が出題されていない箇所なので、対応の優先度が高い。

```sql
SELECT
  co.name          AS company_name,
  j.company_code,
  co.feature_plan,
  j.title          AS job_title,
  c.job_code,
  j.is_active      AS job_published,
  count(*)         AS affected_sections,
  string_agg(m.name || '（' || m.prompt_version || '）', ', ' ORDER BY s.sort_order)
                   AS affected_sections_detail
FROM job_interview_sections s
JOIN job_interview_configs c ON c.id = s.job_interview_config_id
JOIN jobs      j  ON j.id  = c.job_id
JOIN companies co ON co.id = j.company_id
JOIN interview_section_masters m ON m.id = s.section_master_id
WHERE s.deleted = false
  AND c.deleted = false
  AND j.deleted = false
  AND co.deleted = false
  AND (m.deleted = true OR m.is_active = false)
GROUP BY co.name, j.company_code, co.feature_plan, j.title, c.job_code, j.is_active
ORDER BY j.is_active DESC, affected_sections DESC, co.name, j.title;
```

件数が多く「どの企業から対応するか」を決める必要があるときは、企業単位で畳む。

```sql
SELECT
  co.name AS company_name,
  j.company_code,
  co.feature_plan,
  count(DISTINCT c.job_code) AS affected_jobs,
  count(DISTINCT c.job_code) FILTER (WHERE j.is_active) AS published_jobs,
  count(*) AS affected_sections
FROM job_interview_sections s
JOIN job_interview_configs c ON c.id = s.job_interview_config_id
JOIN jobs      j  ON j.id  = c.job_id
JOIN companies co ON co.id = j.company_id
JOIN interview_section_masters m ON m.id = s.section_master_id
WHERE s.deleted = false
  AND c.deleted = false
  AND j.deleted = false
  AND co.deleted = false
  AND (m.deleted = true OR m.is_active = false)
GROUP BY co.name, j.company_code, co.feature_plan
ORDER BY published_jobs DESC, affected_sections DESC, co.name;
```

`companies` は `co.id = j.company_id` で結合する。`companies.code` には unique 制約が無く、
論理削除された同じ code の行が残りうるため、`company_code` で結合すると重複して数える。

`j.deleted` / `co.deleted` を除外しているので、**削除済みの募集・企業は出ない**。
過去に作られて使われていない募集まで移行する必要はないという判断。全体像を見たいときは
この 2 条件を外す。

### 0-3. 廃止モデルを指す設問の件数（Step 2 の対象）

```sql
SELECT
  lv.prompt_version,
  lv.model_name,
  count(*)                    AS section_count,
  count(DISTINCT c.job_code)  AS job_count
FROM job_interview_sections s
JOIN job_interview_configs c ON c.id = s.job_interview_config_id
JOIN llm_model_version_masters lv ON lv.id = s.llm_model_version_id
WHERE s.deleted = false
  AND c.deleted = false
  AND (lv.deleted = true OR lv.is_active = false)
GROUP BY lv.prompt_version, lv.model_name
ORDER BY section_count DESC;
```

### 0-4. 移行先が存在しない code の洗い出し

移行先の世代が無い `code` は Step 1 の JOIN が成立せず**対象外になる**（更新されない）。
企業別プロンプト（`company_code` 付き）は対応する汎用世代を持たないことが多い。

```sql
SELECT DISTINCT m.code, m.company_code, m.prompt_version
FROM job_interview_sections s
JOIN job_interview_configs c ON c.id = s.job_interview_config_id
JOIN interview_section_masters m ON m.id = s.section_master_id
WHERE s.deleted = false
  AND c.deleted = false
  AND (m.deleted = true OR m.is_active = false)
  AND NOT EXISTS (
    SELECT 1
    FROM interview_section_masters m4
    WHERE m4.code = m.code
      AND m4.company_code IS NOT DISTINCT FROM m.company_code
      AND m4.prompt_version = 'v4'
      AND m4.deleted = false
      AND m4.is_active = true
  );
```

ここに出た組み合わせは**個別対応が必要**。マスターを追加するか、別の生存世代へ寄せるかを
判断する。移行先は次の 0-5 で YAML の実在を確認した世代にすること。

### 0-5. ai-backend に YAML が無い世代の洗い出し

**Step 0-1 に出てこなくても対応が必要なケース。** マスターが生存していても、ai-backend に
対応する YAML（`app/yaml/sections/{code}/config.{prompt_version}.yaml`）が無い世代を
指していると、**面接開始時の最初のリクエストが 500 になる**
（`section_transition_manager.py` が try/except なしで読み、`FileNotFoundError` が
そのまま伝播する）。設問が 1 つ消えるのではなく面接自体が始まらない。

DB だけでは判定できないため、使用中の組み合わせを列挙して ai-backend 側で突き合わせる。

```sql
SELECT DISTINCT m.code, m.prompt_version
FROM job_interview_sections s
JOIN job_interview_configs c ON c.id = s.job_interview_config_id
JOIN interview_section_masters m ON m.id = s.section_master_id
WHERE s.deleted = false
  AND c.deleted = false
  AND m.deleted = false
  AND m.is_active = true
ORDER BY m.code, m.prompt_version;
```

CSV（ヘッダーなし・カンマ区切り）で受け取る。

```bash
psql -A -F, -t -f used-sections.sql > used-sections.csv
```

ilink-ai-backend のルートで突き合わせる。

```bash
while IFS=, read -r code version; do
  [ -f "app/yaml/sections/${code}/config.${version}.yaml" ] || echo "MISSING: ${code} ${version}"
done < used-sections.csv
```

`MISSING` が出た組み合わせは、その募集で**面接が開始できない**。YAML を追加するか、
YAML が実在する世代へ寄せる。汎用世代（v1〜v4）を持たず企業別プロンプトしか無い code が
あるため、寄せ先は code ごとに確認する。

## Step 1: 設問の消失を止める（`section_master_id`）

同じ `code` / `company_code` の生存世代へ寄せる。**廃止世代を明示せず「削除済みを指す行」を
対象にする**ので、どの世代を廃止した場合でもそのまま使える。

範囲を絞って試すときは `c.job_code IN (...)` を付ける。

```sql
BEGIN;

UPDATE job_interview_sections AS s
SET section_master_id = m_new.id,
    updated_at        = now()
FROM interview_section_masters AS m_old,
     interview_section_masters AS m_new,
     job_interview_configs     AS c
WHERE s.section_master_id = m_old.id
  AND (m_old.deleted = true OR m_old.is_active = false)
  AND m_new.code = m_old.code
  AND m_new.company_code IS NOT DISTINCT FROM m_old.company_code
  AND m_new.prompt_version = 'v4'
  AND m_new.deleted = false
  AND m_new.is_active = true
  AND c.id = s.job_interview_config_id
  AND s.deleted = false
  AND c.deleted = false
  -- 範囲を絞る場合のみ
  -- AND c.job_code IN ('<jobCode>', '<jobCode>')
;

-- 件数が Step 0-1 と一致することを確認してから COMMIT（違えば ROLLBACK）
COMMIT;
```

`depth_mode` / `depth_min` / `depth_max` と `sort_order` は**意図的に更新しない**。
深掘りなし（`count` の 0〜0）の設定と表示順をそのまま保つ。

## Step 2: モデルの混在を解消（`llm_model_version_id`）

**この Step は面接で実際に使われるモデルが変わる。** Step 1（設問の復旧）とは性質が違うため、
実行前に QA と合意する。件数が多い場合は企業単位で段階的に流す。

```sql
BEGIN;

UPDATE job_interview_sections AS s
SET llm_model_version_id = lv_new.id,
    updated_at           = now()
FROM llm_model_version_masters AS lv_old,
     llm_model_version_masters AS lv_new,
     job_interview_configs     AS c
WHERE s.llm_model_version_id = lv_old.id
  AND (lv_old.deleted = true OR lv_old.is_active = false)
  AND lv_new.prompt_version = 'v4'
  AND lv_new.deleted = false
  AND lv_new.is_active = true
  AND c.id = s.job_interview_config_id
  AND s.deleted = false
  AND c.deleted = false
  -- 範囲を絞る場合のみ
  -- AND c.job_code IN ('<jobCode>', '<jobCode>')
;

-- 件数が Step 0-3 と一致することを確認してから COMMIT
COMMIT;
```

固定枠（自己紹介・クロージング）も対象に含まれる。画面から直せないのはこの部分なので、
**固定枠を残したくなければ SQL で実行する必要がある**。

## Step 3: 検証

### 3-1. 廃止世代への参照が残っていないこと

Step 0-1 / 0-3 のクエリを再実行し、**0 件**になることを確認する
（Step 0-4 で個別対応が必要と判定した分は残る）。

### 3-2. 募集単位での確認

```sql
SELECT
  c.job_code,
  s.sort_order,
  m.code,
  m.prompt_version,
  m.deleted            AS master_deleted,
  lv.prompt_version    AS llm_version,
  lv.deleted           AS llm_deleted,
  s.depth_mode, s.depth_min, s.depth_max
FROM job_interview_sections s
JOIN job_interview_configs c ON c.id = s.job_interview_config_id
JOIN interview_section_masters m ON m.id = s.section_master_id
LEFT JOIN llm_model_version_masters lv ON lv.id = s.llm_model_version_id
WHERE c.job_code IN ('<jobCode>')
  AND s.deleted = false
  AND c.deleted = false
ORDER BY c.job_code, s.sort_order;
```

`master_deleted` と `llm_deleted` が全行 `false` になり、深掘り設定と表示順が
更新前と変わっていないことを確認する。

### 3-3. E2E による確認

管理画面側の設定は読み取り専用の E2E でも検証できる。

```bash
cd services/company-web
E2E_BASE_URL=<対象環境の管理画面URL> \
  npm run e2e -- src/e2e/specs/flows/default/light-plan-template.reader.spec.ts
```

「アジェンダの各項目が生存しているセクションマスターを指している」が PASS すれば
Step 1 は完了している。

## 注意事項

- **id を直接書かない。** `interview_section_masters` / `llm_model_version_masters` の `id` は
  autoincrement で環境ごとに値が違う。本手順の SQL がすべて `prompt_version` で引いているのは
  このため。同じ SQL を dev / staging / production でそのまま使える
- **必ずトランザクションで囲み、更新件数を Step 0 の件数と突き合わせてから COMMIT する**
- 移行先の世代は、ai-backend に対応する YAML が実在するものを選ぶ。
  `app/yaml/sections/{code}/config.{prompt_version}.yaml` が無い世代を指すと面接が
  開始時に 500 で落ちる
- 世代を廃止する PR には、本手順に相当するマイグレーションを同梱するのが望ましい。
  後追いで SQL を打つ運用では、廃止のたびに同じ取り残しが起きる
