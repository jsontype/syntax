-- 1. 필터를 붙여서 찾는다. 'rare'는 1만 건 중 100건뿐이다.
--    planner는 벡터 인덱스를 안 쓰고, 100건을 걸러서 정확 검색을 한다.
EXPLAIN ANALYZE
SELECT id FROM big_items
WHERE category = 'rare'
ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
LIMIT 10;

-- 2. 벡터 인덱스를 억지로 쓰게 하고, 모자라도 더 뒤지지 않게 한다. (예전 버전의 동작)
SET enable_seqscan = off;
SET hnsw.iterative_scan = off;

EXPLAIN ANALYZE
SELECT id FROM big_items
WHERE category = 'rare'
ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
LIMIT 10;

-- 3. 모자라면 더 뒤지게 한다. (pgvector 1.0의 기본값)
SET hnsw.iterative_scan = strict_order;

EXPLAIN ANALYZE
SELECT id FROM big_items
WHERE category = 'rare'
ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
LIMIT 10;

RESET hnsw.iterative_scan;
RESET enable_seqscan;

-- 4. 해결책 A : 필터 컬럼에 B-tree 인덱스. 조건에 맞는 row만 읽어서 정확 검색을 한다.
CREATE INDEX idx_big_category ON big_items (category);

EXPLAIN ANALYZE
SELECT id FROM big_items
WHERE category = 'rare'
ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
LIMIT 10;

-- 5. 해결책 B : 부분(Partial) 벡터 인덱스. 자주 쓰는 조건 전용 벡터 인덱스를 만든다.
DROP INDEX idx_big_category;
CREATE INDEX idx_big_rare ON big_items USING hnsw (embedding vector_l2_ops) WHERE category = 'rare';

EXPLAIN ANALYZE
SELECT id FROM big_items
WHERE category = 'rare'
ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
LIMIT 10;
