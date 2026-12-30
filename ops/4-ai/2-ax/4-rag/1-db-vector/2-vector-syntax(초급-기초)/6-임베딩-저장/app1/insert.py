import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

DOCS = [
    ("환불", "환불은 구매 후 7일 이내에만 가능하다."),
    ("환불", "개봉한 상품은 환불할 수 없다."),
    ("배송", "배송은 결제 후 2~3일이 걸린다."),
    ("배송", "제주와 도서 지역은 배송이 2일 더 걸린다."),
    ("회원", "회원 등급은 실버, 골드, 플래티넘 세 가지다."),
    ("회원", "골드 등급부터 배송비가 무료다."),
]

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")

# 2. 내용을 임베딩한다. (여러 문장을 한꺼번에)
vectors = list(model.embed([content for category, content in DOCS]))

# 3. 벡터를 '[0.1, 0.2, ...]' 모양의 문자열로 바꿔서 넣는다.
with psycopg.connect(DB_URL) as conn:
    for (category, content), vector in zip(DOCS, vectors):
        conn.execute(
            "INSERT INTO docs (category, content, embedding) VALUES (%s, %s, %s::vector)",
            (category, content, str(vector.tolist())),
        )

print(len(DOCS), "건 저장")
