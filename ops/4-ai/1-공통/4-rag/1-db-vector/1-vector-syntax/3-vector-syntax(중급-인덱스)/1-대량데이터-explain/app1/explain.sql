-- 4. 데이터를 확인한다.
SELECT count(*) AS total, count(*) FILTER (WHERE category = 'rare') AS rare FROM big_items;

-- 5. 실행 계획을 본다. id 1번의 벡터와 가까운 5개를 찾는다.
EXPLAIN ANALYZE
SELECT id FROM big_items
ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
LIMIT 5;

-- 6. 정답(정확 검색 결과)을 적어 둔다. 뒤에서 인덱스 검색 결과와 비교한다.
SELECT array_agg(id) AS exact FROM (
  SELECT id FROM big_items
  ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
  LIMIT 10
) AS t;
