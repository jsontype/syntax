import os

import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

# 1. 청크 : docs 폴더의 파일을 하나씩 읽어서 문단 단위로 자른다. 출처는 파일 이름에서 .txt 를 뗀 것이다.
rows = []
for name in sorted(os.listdir("docs")):
    source = name.removesuffix(".txt")
    with open(os.path.join("docs", name), encoding="utf-8") as f:
        for chunk in f.read().split("\n\n"):
            if chunk.strip():
                rows.append((source, chunk.strip()))

# 2. 임베딩 : 내용 앞에 출처를 붙여서 벡터로 바꾼다.
#    "보증 기간은 구매한 날부터 2년이다." 에는 제품 이름이 없다. 출처를 붙여야 어느 제품의 문단인지가 벡터에 들어간다.
model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vectors = list(model.embed([f"{source} {content}" for source, content in rows]))

# 3. 저장 : 테이블을 비우고 출처, 내용, 벡터를 같이 넣는다.
with psycopg.connect(DB_URL) as conn:
    conn.execute("TRUNCATE chunks RESTART IDENTITY")
    for (source, content), vector in zip(rows, vectors):
        conn.execute(
            "INSERT INTO chunks (source, content, embedding) VALUES (%s, %s, %s::vector)",
            (source, content, str(vector.tolist())),
        )

print(len(rows), "건 색인")
