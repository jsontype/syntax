import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")

# 1. docs.txt를 읽는다. 한 줄이 "카테고리|내용"
with open("docs.txt", encoding="utf-8") as f:
    rows = [line.strip().split("|", 1) for line in f if line.strip()]

# 2. 내용을 임베딩한다.
vectors = list(model.embed([content for category, content in rows]))

# 3. 테이블을 비우고 다시 채운다. (색인 = 검색할 수 있게 미리 넣어 두는 작업)
with psycopg.connect(DB_URL) as conn:
    conn.execute("TRUNCATE docs RESTART IDENTITY")
    for (category, content), vector in zip(rows, vectors):
        conn.execute(
            "INSERT INTO docs (category, content, embedding) VALUES (%s, %s, %s::vector)",
            (category, content, str(vector.tolist())),
        )

print(len(rows), "건 색인")
