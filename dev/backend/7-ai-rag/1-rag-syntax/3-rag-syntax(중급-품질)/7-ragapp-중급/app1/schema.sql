-- 1. 확장을 켠다. (DB마다 한 번)
CREATE EXTENSION IF NOT EXISTS vector;

-- 2. 다시 실행해도 되도록 먼저 지운다.
DROP TABLE IF EXISTS chunks;

-- 3. 청크 테이블 : 출처, 내용, 벡터
CREATE TABLE chunks (
  id bigserial PRIMARY KEY,
  source text NOT NULL,
  content text NOT NULL,
  embedding vector(384) NOT NULL
);

-- 4. 인덱스 : 필터 컬럼에는 B-tree, 벡터 컬럼에는 HNSW(코사인)
CREATE INDEX chunks_source_idx ON chunks (source);
CREATE INDEX chunks_embedding_idx ON chunks USING hnsw (embedding vector_cosine_ops);
