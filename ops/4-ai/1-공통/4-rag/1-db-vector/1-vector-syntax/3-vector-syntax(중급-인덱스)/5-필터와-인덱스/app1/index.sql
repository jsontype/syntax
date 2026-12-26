-- 다시 실행해도 되도록 먼저 지운다. L2용 HNSW 인덱스 하나만 남긴다.
DROP INDEX IF EXISTS idx_big_ivf;
DROP INDEX IF EXISTS idx_big_hnsw_cosine;
DROP INDEX IF EXISTS idx_big_rare;
DROP INDEX IF EXISTS idx_big_category;
DROP INDEX IF EXISTS idx_big_hnsw;

CREATE INDEX idx_big_hnsw ON big_items USING hnsw (embedding vector_l2_ops);
