-- 다시 실행해도 되도록 먼저 지운다. HNSW 인덱스도 지워서 IVFFlat만 남긴다.
DROP INDEX IF EXISTS idx_big_hnsw;
DROP INDEX IF EXISTS idx_big_ivf;

-- 1. IVFFlat 인덱스를 만든다. lists = 묶음 개수 (row 1만 건 / 1000 = 10)
CREATE INDEX idx_big_ivf ON big_items USING ivfflat (embedding vector_l2_ops) WITH (lists = 10);
