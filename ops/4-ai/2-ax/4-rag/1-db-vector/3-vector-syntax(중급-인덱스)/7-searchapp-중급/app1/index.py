import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")

# 1. docs.txt를 읽는다. 한 줄이 "slug|카테고리|내용"
with open("docs.txt", encoding="utf-8") as f:
    rows = [line.strip().split("|", 2) for line in f if line.strip()]

with psycopg.connect(DB_URL) as conn:
    # 2. DB에 이미 있는 것과 비교해서, 새로 생겼거나 바뀐 문서만 고른다.
    existing = {
        slug: (category, content)
        for slug, category, content in conn.execute("SELECT slug, category, content FROM docs").fetchall()
    }
    changed = [row for row in rows if existing.get(row[0]) != (row[1], row[2])]

    # 3. 바뀐 문서만 임베딩해서 upsert 한다. (임베딩이 가장 비싼 작업이라 필요한 만큼만 한다)
    vectors = list(model.embed([content for slug, category, content in changed])) if changed else []
    for (slug, category, content), vector in zip(changed, vectors):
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
            (slug, category, content, str(vector.tolist())),
        )

    # 4. docs.txt에서 빠진 문서는 DB에서도 지운다.
    slugs = [slug for slug, category, content in rows]
    removed = [slug for slug in existing if slug not in slugs]
    for slug in removed:
        conn.execute("DELETE FROM docs WHERE slug = %s", (slug,))

print("추가·수정", len(changed), "건 / 삭제", len(removed), "건 / 그대로", len(rows) - len(changed), "건")
