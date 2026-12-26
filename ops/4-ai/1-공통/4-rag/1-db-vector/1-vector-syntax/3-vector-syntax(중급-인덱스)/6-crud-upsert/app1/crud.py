import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")


def embed(text):
    return str(next(iter(model.embed([text]))).tolist())


# Create, Update : 없으면 넣고, 있으면 고친다. (upsert)
# 내용(content)과 임베딩(embedding)을 반드시 같이 바꾼다.
def upsert(conn, slug, category, content):
    conn.execute(
        """
        INSERT INTO docs (slug, category, content, embedding)
        VALUES (%s, %s, %s, %s::vector)
        ON CONFLICT (slug) DO UPDATE
        SET category = EXCLUDED.category,
            content = EXCLUDED.content,
            embedding = EXCLUDED.embedding,
            updated_at = now()
        """,
        (slug, category, content, embed(content)),
    )


# Delete
def delete(conn, slug):
    conn.execute("DELETE FROM docs WHERE slug = %s", (slug,))


# Read
def search(conn, question, k=2):
    vector = embed(question)
    return conn.execute(
        """
        SELECT slug, content, 1 - (embedding <=> %s::vector) AS similarity
        FROM docs
        ORDER BY embedding <=> %s::vector
        LIMIT %s
        """,
        (vector, vector, k),
    ).fetchall()


def show(conn, title, question):
    print(title, "/ 질문:", question)
    for slug, content, similarity in search(conn, question):
        print(f"  {similarity:.3f} {slug} : {content}")


with psycopg.connect(DB_URL) as conn:
    # 1. 추가
    upsert(conn, "refund-period", "환불", "환불은 구매 후 7일 이내에만 가능하다.")
    upsert(conn, "shipping-period", "배송", "배송은 결제 후 2~3일이 걸린다.")
    upsert(conn, "payment-method", "결제", "결제는 신용카드와 계좌이체를 지원한다.")
    show(conn, "1. 추가", "환불 기간이 어떻게 되나요?")

    # 2. 수정 : 같은 slug로 다시 넣는다. row 수는 그대로이고 내용과 임베딩이 바뀐다.
    upsert(conn, "refund-period", "환불", "환불은 구매 후 14일 이내에만 가능하다.")
    show(conn, "2. 수정", "환불 기간이 어떻게 되나요?")

    # 3. 삭제
    delete(conn, "refund-period")
    show(conn, "3. 삭제", "환불 기간이 어떻게 되나요?")

    # 4. 잘못된 수정 : content만 고치고 embedding을 그대로 두면, 옛 뜻으로 검색된다.
    conn.execute(
        "UPDATE docs SET content = %s WHERE slug = %s",
        ("포인트는 구매 금액의 1%가 적립된다.", "shipping-period"),
    )
    show(conn, "4. content만 수정", "배송은 며칠 걸리나요?")

    print("남은 문서 수 :", conn.execute("SELECT count(*) FROM docs").fetchone()[0])
