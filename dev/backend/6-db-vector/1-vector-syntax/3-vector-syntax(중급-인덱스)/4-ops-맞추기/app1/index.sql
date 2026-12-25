-- 다시 실행해도 되도록 먼저 지운다. L2용 HNSW 인덱스 하나만 남긴다.
DROP INDEX IF EXISTS idx_big_ivf;
DROP INDEX IF EXISTS idx_big_hnsw;
DROP INDEX IF EXISTS idx_big_hnsw_cosine;

-- 1. L2 거리용 인덱스 (vector_l2_ops ↔ <->)
CREATE INDEX idx_big_hnsw ON big_items USING hnsw (embedding vector_l2_ops);
