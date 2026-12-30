import sys

import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")


def search(question, k=3):
    # 1. 질문을 임베딩한다. 저장할 때와 같은 모델을 쓴다.
    vector = str(next(iter(model.embed([question]))).tolist())

    # 2. 거리로 정렬해서 k개를 가져온다.
    with psycopg.connect(DB_URL) as conn:
        return conn.execute(
            """
            SELECT content, 1 - (embedding <=> %s::vector) AS similarity
            FROM docs
            ORDER BY embedding <=> %s::vector
            LIMIT %s
            """,
            (vector, vector, k),
        ).fetchall()


# 3. 결과를 출력한다.
question = sys.argv[1] if len(sys.argv) > 1 else "돈 돌려받을 수 있나요?"
print("질문:", question)
for content, similarity in search(question):
    print(round(similarity, 3), content)
