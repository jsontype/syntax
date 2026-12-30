import os

import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

# 1. 청크 : docs 폴더의 파일을 하나씩 읽어서 문단 단위로 자른다.
#    청크마다 출처(파일 이름에서 .txt 를 뗀 것)를 같이 적어 둔다.
rows = []
for name in sorted(os.listdir("docs")):
    source = name.removesuffix(".txt")
    with open(os.path.join("docs", name), encoding="utf-8") as f:
        for chunk in f.read().split("\n\n"):
            if chunk.strip():
                rows.append((source, chunk.strip()))

# 2. 임베딩 : 청크의 내용을 벡터로 바꾼다.
model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vectors = list(model.embed([content for source, content in rows]))

# 3. 저장 : 출처, 내용, 벡터를 같이 넣는다.
with psycopg.connect(DB_URL) as conn:
    conn.execute("TRUNCATE chunks RESTART IDENTITY")
    for (source, content), vector in zip(rows, vectors):
        conn.execute(
            "INSERT INTO chunks (source, content, embedding) VALUES (%s, %s, %s::vector)",
            (source, content, str(vector.tolist())),
        )

print(len(rows), "건 색인")
