-- 2. 실행 계획을 본다. Index Scan using idx_big_ivf 가 나온다.
EXPLAIN ANALYZE
SELECT id FROM big_items
ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
LIMIT 5;

-- 3. probes : 묶음 10개 중 몇 개를 뒤질지. 기본 -1 은 sqrt(lists) 를 뜻한다.
SHOW ivfflat.probes;

SELECT array_agg(id) AS probes_default FROM (
  SELECT id FROM big_items
  ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
  LIMIT 10
) AS t;

-- 4. probes = 1 : 가장 가까운 묶음 하나만 뒤진다. 빠르지만 많이 놓친다.
SET ivfflat.probes = 1;

SELECT array_agg(id) AS probes_1 FROM (
  SELECT id FROM big_items
  ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
  LIMIT 10
) AS t;

-- 5. probes = lists : 묶음을 전부 뒤진다. 정확 검색과 같아진다. (인덱스를 쓰는 의미가 없어진다)
SET ivfflat.probes = 10;

SELECT array_agg(id) AS probes_10 FROM (
  SELECT id FROM big_items
  ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
  LIMIT 10
) AS t;

RESET ivfflat.probes;
