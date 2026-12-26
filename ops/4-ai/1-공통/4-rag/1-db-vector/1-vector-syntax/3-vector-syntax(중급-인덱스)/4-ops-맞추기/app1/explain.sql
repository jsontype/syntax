-- 2. <-> 로 찾는다. 인덱스의 ops와 맞으므로 인덱스를 탄다.
EXPLAIN
SELECT id FROM big_items
ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1)
LIMIT 5;

-- 3. <=> 로 찾는다. 인덱스는 L2용인데 연산자는 코사인이라 인덱스를 못 탄다.
EXPLAIN
SELECT id FROM big_items
ORDER BY embedding <=> (SELECT embedding FROM big_items WHERE id = 1)
LIMIT 5;

-- 4. 코사인용 인덱스를 따로 만든다. (vector_cosine_ops ↔ <=>)
CREATE INDEX idx_big_hnsw_cosine ON big_items USING hnsw (embedding vector_cosine_ops);

-- 5. 다시 <=> 로 찾는다. 이번에는 코사인용 인덱스를 탄다.
EXPLAIN
SELECT id FROM big_items
ORDER BY embedding <=> (SELECT embedding FROM big_items WHERE id = 1)
LIMIT 5;

-- 6. DESC(먼 순서)로 정렬하면 인덱스를 못 탄다.
EXPLAIN
SELECT id FROM big_items
ORDER BY embedding <-> (SELECT embedding FROM big_items WHERE id = 1) DESC
LIMIT 5;

-- 7. 거리를 식 안에 넣어서 정렬해도 인덱스를 못 탄다. (1 - 거리 = 유사도로 정렬)
EXPLAIN
SELECT id FROM big_items
ORDER BY 1 - (embedding <=> (SELECT embedding FROM big_items WHERE id = 1)) DESC
LIMIT 5;
