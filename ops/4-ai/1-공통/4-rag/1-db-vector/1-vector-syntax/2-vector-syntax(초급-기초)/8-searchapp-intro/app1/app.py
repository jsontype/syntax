import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")


def search(conn, question, k=3):
    vector = str(next(iter(model.embed([question]))).tolist())
    return conn.execute(
        """
        SELECT category, content, 1 - (embedding <=> %s::vector) AS similarity
        FROM docs
        ORDER BY embedding <=> %s::vector
        LIMIT %s
        """,
        (vector, vector, k),
    ).fetchall()


# 질문을 입력받아 검색 결과를 출력한다. 빈 줄을 입력하면 끝난다.
with psycopg.connect(DB_URL) as conn:
    while True:
        question = input("질문> ").strip()
        if not question:
            break
        for category, content, similarity in search(conn, question):
            print(f"  {similarity:.3f} [{category}] {content}")
