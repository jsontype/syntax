-- 1. 확장을 켠다. (DB마다 한 번)
CREATE EXTENSION IF NOT EXISTS vector;

-- 2. 다시 실행해도 되도록 먼저 지운다.
DROP TABLE IF EXISTS chunks;

-- 3. 청크 테이블에 source(출처) 컬럼을 둔다. 청크가 어느 문서에서 왔는지 적는다.
CREATE TABLE chunks (
  id bigserial PRIMARY KEY,
  source text NOT NULL,
  content text NOT NULL,
  embedding vector(384) NOT NULL
);

-- 4. 필터에 쓰는 컬럼에는 일반 인덱스(B-tree)를 건다.
CREATE INDEX chunks_source_idx ON chunks (source);
