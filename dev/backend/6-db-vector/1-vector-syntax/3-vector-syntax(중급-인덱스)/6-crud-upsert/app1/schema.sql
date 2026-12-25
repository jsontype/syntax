-- 다시 실행해도 되도록 먼저 지운다.
DROP TABLE IF EXISTS docs;

-- 1. slug : 문서를 가리키는 고정 키. 같은 slug가 다시 오면 "수정"으로 본다.
CREATE TABLE docs (
  id bigserial PRIMARY KEY,
  slug text NOT NULL UNIQUE,
  category text NOT NULL,
  content text NOT NULL,
  embedding vector(384),
  updated_at timestamptz NOT NULL DEFAULT now()
);
