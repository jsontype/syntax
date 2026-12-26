-- 採用フローのステップ削除で取り残された job_entry_movie_configs のバックフィル（#2571）
--
-- 【重要】このファイルは手順書であり、自動実行しない。本番適用は人が判断する。
-- STEP 1 と STEP 2（数えるだけ）を先に流し、件数を見てから STEP 3 を実行するか決める。
--
-- 前提: 原因側の修正（ステップ削除時に config も論理削除する）が入っていること。
--       入っていないと、掃除したそばから新しい残骸が増える。


-- ============================================================
-- STEP 1: 残骸が何件あるかを数える（読み取りのみ）
-- ============================================================
-- 「残骸」= 削除済みのステップ行に束縛されたまま生きている config。
-- 募集単位の config（job_route_url_id IS NULL）は残骸ではないので必ず区別する。

SELECT
  count(*)                                                                      AS total,
  count(*) FILTER (WHERE c.job_route_url_id IS NOT NULL AND r.deleted = false)   AS bound_to_live_row,
  count(*) FILTER (WHERE c.job_route_url_id IS NULL)                            AS job_level,
  count(*) FILTER (WHERE c.job_route_url_id IS NOT NULL AND r.deleted = true)    AS orphaned
FROM job_entry_movie_configs c
LEFT JOIN job_route_urls r ON r.id = c.job_route_url_id
WHERE c.deleted = false;

-- bound_to_live_row + job_level + orphaned = total になることを確認する。


-- ============================================================
-- STEP 2: 残骸を「提出済み回答の有無」で割る（読み取りのみ）
-- ============================================================
-- 回答がぶら下がっている残骸を消すと、企業側のチャット回答・フォーム回答・チャットログ
-- （種別で config を引いている 3 画面）から、その回答が見えなくなる。
-- 回答 0 件の残骸を消しても、誰の画面からも何も消えない。

WITH orphan AS (
  SELECT c.id, c.flow_step_type, c.job_id
  FROM job_entry_movie_configs c
  JOIN job_route_urls r ON r.id = c.job_route_url_id
  WHERE c.deleted = false AND r.deleted = true
)
SELECT
  count(*)                                   AS orphan_total,
  count(*) FILTER (WHERE a.answer_count = 0) AS safe_to_delete,
  count(*) FILTER (WHERE a.answer_count > 0) AS has_answers
FROM orphan o
CROSS JOIN LATERAL (
  SELECT count(*) AS answer_count
  FROM user_entry_movie_answers ua
  JOIN entry_movie_questions q ON q.id = ua.entry_movie_question_id
  WHERE q.job_entry_movie_config_id = o.id AND ua.deleted = false
) a;

-- 内訳を 1 件ずつ見る場合（件数が多いときは省略してよい）
WITH orphan AS (
  SELECT c.id, c.flow_step_type, c.job_id, c.job_route_url_id
  FROM job_entry_movie_configs c
  JOIN job_route_urls r ON r.id = c.job_route_url_id
  WHERE c.deleted = false AND r.deleted = true
)
SELECT
  o.id AS config_id,
  o.flow_step_type,
  o.job_id,
  o.job_route_url_id,
  (SELECT count(*) FROM entry_movie_questions q
    WHERE q.job_entry_movie_config_id = o.id AND q.deleted = false) AS live_questions,
  (SELECT count(*) FROM user_entry_movie_answers ua
     JOIN entry_movie_questions q ON q.id = ua.entry_movie_question_id
    WHERE q.job_entry_movie_config_id = o.id AND ua.deleted = false) AS answers,
  -- 同じ募集・同じ種別に生きた config があるか（あると読み取りの乗っ取りが起きている）
  (SELECT count(*) FROM job_entry_movie_configs c2
     LEFT JOIN job_route_urls r2 ON r2.id = c2.job_route_url_id
    WHERE c2.job_id = o.job_id
      AND c2.deleted = false
      AND c2.flow_step_type = o.flow_step_type
      AND (c2.job_route_url_id IS NULL OR r2.deleted = false)) AS live_same_type_configs
FROM orphan o
ORDER BY o.id;


-- ============================================================
-- STEP 3: 回答 0 件の残骸だけを論理削除する（書き込み）
-- ============================================================
-- STEP 2 の safe_to_delete が 0 なら実行不要。
-- BEGIN 〜 COMMIT で囲み、各 UPDATE の件数を見てから COMMIT する。おかしければ ROLLBACK。
-- 回答がぶら下がる残骸（has_answers）はここでは触らない。業務判断のうえ別途対応する。

BEGIN;

CREATE TEMP TABLE orphan_config_ids ON COMMIT DROP AS
SELECT c.id
FROM job_entry_movie_configs c
JOIN job_route_urls r ON r.id = c.job_route_url_id
WHERE c.deleted = false
  AND r.deleted = true
  AND NOT EXISTS (
    SELECT 1
    FROM user_entry_movie_answers ua
    JOIN entry_movie_questions q ON q.id = ua.entry_movie_question_id
    WHERE q.job_entry_movie_config_id = c.id
      AND ua.deleted = false
  );

SELECT count(*) AS target_configs FROM orphan_config_ids;

-- 子から順に消す（選択肢 → 設問 → 設問グループ → config）

UPDATE entry_movie_question_choices ch
SET deleted = true, deleted_at = now()
FROM entry_movie_questions q
WHERE ch.entry_movie_question_id = q.id
  AND q.job_entry_movie_config_id IN (SELECT id FROM orphan_config_ids)
  AND ch.deleted = false;

UPDATE entry_movie_questions q
SET deleted = true, deleted_at = now()
WHERE q.job_entry_movie_config_id IN (SELECT id FROM orphan_config_ids)
  AND q.deleted = false;

UPDATE entry_movie_question_groups g
SET deleted = true, deleted_at = now()
WHERE g.job_entry_movie_config_id IN (SELECT id FROM orphan_config_ids)
  AND g.deleted = false;

UPDATE job_entry_movie_configs c
SET deleted = true, deleted_at = now()
WHERE c.id IN (SELECT id FROM orphan_config_ids)
  AND c.deleted = false;

-- 件数を確認してから
COMMIT;
-- 想定と違えば ROLLBACK;


-- ============================================================
-- STEP 4: 事後確認
-- ============================================================
-- STEP 1 を再実行し、orphaned が has_answers の件数まで減っていることを確認する。
-- job_route_url_id は外していないので、束縛は残ったままで正しい
-- （null にすると募集単位 config と区別できなくなり、募集複製でコピーされるようになる）。
