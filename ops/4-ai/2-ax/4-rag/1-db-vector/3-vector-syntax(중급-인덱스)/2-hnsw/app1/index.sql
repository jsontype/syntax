-- 다시 실행해도 되도록 먼저 지운다.
DROP INDEX IF EXISTS idx_big_hnsw;

-- 1. HNSW 인덱스를 만든다. L2 거리(<->)로 찾을 것이므로 vector_l2_ops
CREATE INDEX idx_big_hnsw ON big_items USING hnsw (embedding vector_l2_ops);
