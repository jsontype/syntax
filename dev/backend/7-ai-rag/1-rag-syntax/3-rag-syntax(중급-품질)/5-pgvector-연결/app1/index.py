import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

# 1. 청크 : docs.txt를 문단 단위로 자른다.
with open("docs.txt", encoding="utf-8") as f:
    chunks = [c.strip() for c in f.read().split("\n\n") if c.strip()]

# 2. 임베딩 : 청크를 벡터로 바꾼다.
model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vectors = list(model.embed(chunks))

# 3. 저장 : 테이블을 비우고 청크와 벡터를 같이 넣는다. numpy 배열이 하던 일을 DB가 맡는다.
with psycopg.connect(DB_URL) as conn:
    conn.execute("TRUNCATE chunks RESTART IDENTITY")
    for chunk, vector in zip(chunks, vectors):
        conn.execute(
            "INSERT INTO chunks (content, embedding) VALUES (%s, %s::vector)",
            (chunk, str(vector.tolist())),
        )

print(len(chunks), "건 색인")
