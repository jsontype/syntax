-- 다시 실행해도 되도록 먼저 지운다.
DROP TABLE IF EXISTS docs;

-- 1. 테이블 만든다. 차원 수를 모델에 맞춘다. (이 모델은 384차원)
CREATE TABLE docs (
  id bigserial PRIMARY KEY,
  category text NOT NULL,
  content text NOT NULL,
  embedding vector(384)
);
