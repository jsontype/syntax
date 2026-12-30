-- 다시 실행해도 되도록 먼저 지운다.
DROP TABLE IF EXISTS docs;

-- 1. 테이블
CREATE TABLE docs (
  id bigserial PRIMARY KEY,
  slug text NOT NULL UNIQUE,
  category text NOT NULL,
  content text NOT NULL,
  embedding vector(384),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 2. 벡터 인덱스 : 코사인 거리(<=>)로 찾으므로 vector_cosine_ops
CREATE INDEX idx_docs_embedding ON docs USING hnsw (embedding vector_cosine_ops);

-- 3. 필터 컬럼 인덱스
CREATE INDEX idx_docs_category ON docs (category);
