-- 1. 확장을 켠다. (DB마다 한 번)
CREATE EXTENSION IF NOT EXISTS vector;

-- 2. 다시 실행해도 되도록 먼저 지운다.
DROP TABLE IF EXISTS chunks;

-- 3. 청크 테이블을 만든다. 차원 수를 임베딩 모델에 맞춘다. (이 모델은 384차원)
CREATE TABLE chunks (
  id bigserial PRIMARY KEY,
  content text NOT NULL,
  embedding vector(384) NOT NULL
);
