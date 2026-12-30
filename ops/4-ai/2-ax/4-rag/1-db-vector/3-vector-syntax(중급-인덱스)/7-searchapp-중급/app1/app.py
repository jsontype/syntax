import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

# 이 값보다 유사도가 낮으면 "관련 없음"으로 본다. 모델과 데이터에 따라 직접 정한다.
MIN_SIMILARITY = 0.2

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")


def search(conn, question, category=None, k=3):
    vector = str(next(iter(model.embed([question]))).tolist())

    # 카테고리가 있으면 WHERE를 붙인다. SQL 조각만 바꾸고, 값은 반드시 %s 파라미터로 넘긴다.
    where = "WHERE category = %s" if category else ""
    params = [vector] + ([category] if category else []) + [vector, k]

    rows = conn.execute(
        f"""
        SELECT category, content, 1 - (embedding <=> %s::vector) AS similarity
        FROM docs
        {where}
        ORDER BY embedding <=> %s::vector
        LIMIT %s
        """,
        params,
    ).fetchall()

    # 유사도가 낮은 결과는 버린다.
    return [row for row in rows if row[2] >= MIN_SIMILARITY]


with psycopg.connect(DB_URL) as conn:
    categories = [row[0] for row in conn.execute("SELECT DISTINCT category FROM docs").fetchall()]
    print("카테고리:", ", ".join(sorted(categories)))

    # "배송: 언제 와요?" 처럼 쓰면 그 카테고리 안에서만 찾는다. 빈 줄을 입력하면 끝난다.
    while True:
        line = input("질문> ").strip()
        if not line:
            break

        prefix, sep, rest = line.partition(":")
        if sep and prefix.strip() in categories:
            category, question = prefix.strip(), rest.strip()
        else:
            category, question = None, line

        results = search(conn, question, category)
        if not results:
            print("  관련 문서 없음")
        for category, content, similarity in results:
            print(f"  {similarity:.3f} [{category}] {content}")
