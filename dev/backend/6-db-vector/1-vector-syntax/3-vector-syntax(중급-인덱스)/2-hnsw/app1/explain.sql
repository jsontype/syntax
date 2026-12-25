-- 2. 같은 쿼리의 실행 계획을 다시 본다. Seq Scan이 Index Scan으로 바뀐다.
EXPLAIN ANALYZE
SELECT id FROM big_items
ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
LIMIT 5;

-- 3. 인덱스 검색(근사) 결과
SELECT array_agg(id) AS approx FROM (
  SELECT id FROM big_items
  ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
  LIMIT 10
) AS t;

-- 4. 정확 검색 결과와 비교한다. 인덱스를 잠깐 끄면 정확 검색이 된다.
SET enable_indexscan = off;

SELECT array_agg(id) AS exact FROM (
  SELECT id FROM big_items
  ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
  LIMIT 10
) AS t;

RESET enable_indexscan;

-- 5. 검색 옵션 ef_search : 후보를 몇 개까지 들고 다닐지. 올리면 정확도↑ 속도↓ (기본 40)
SHOW hnsw.ef_search;
SET hnsw.ef_search = 100;

SELECT array_agg(id) AS approx_100 FROM (
  SELECT id FROM big_items
  ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
  LIMIT 10
) AS t;

RESET hnsw.ef_search;
