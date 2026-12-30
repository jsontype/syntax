import os
import sys

import anthropic
import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
LLM = "claude-opus-5-5"

SYSTEM = """[자료]에 있는 내용만으로 답한다.
자료마다 번호와 (출처)가 붙어 있다. 출처는 그 자료가 어느 문서에서 왔는지를 뜻한다.
자료에 없는 것은 추측하지 말고 '자료에 없음'이라고만 답한다.
답한 문장 끝에는 근거가 된 자료 번호를 [1]처럼 적는다."""

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")


# 1. 검색 : source 를 주면 WHERE 로 그 문서 안에서만 찾는다. (메타데이터 필터)
def retrieve(conn, question, k=3, source=None):
    vector = str(next(iter(model.embed([question]))).tolist())
    where = "WHERE source = %s" if source else ""
    params = [vector] + ([source] if source else []) + [vector, k]
    return conn.execute(
        f"""
        SELECT 1 - (embedding <=> %s::vector) AS similarity, source, content
        FROM chunks
        {where}
        ORDER BY embedding <=> %s::vector
        LIMIT %s
        """,
        params,
    ).fetchall()


# 2. 프롬프트 조립 : 자료마다 번호와 출처를 붙인다.
def build_prompt(question, found):
    context = "\n".join(f"[{n}] ({source}) {content}" for n, (score, source, content) in enumerate(found, 1))
    return f"[자료]\n{context}\n\n[질문]\n{question}"


# 3. 생성
def answer(question, found):
    client = anthropic.Anthropic()
    response = client.messages.create(
        model=LLM,
        max_tokens=16000,
        system=SYSTEM,
        messages=[{"role": "user", "content": build_prompt(question, found)}],
    )
    if response.stop_reason == "refusal":
        return "모델이 답변을 거절했다."
    return "".join(block.text for block in response.content if block.type == "text")


# 4. 질문과 출처(선택)를 받아 답과 근거를 출력한다.
#    $ python rag.py "질문"          → 전체에서 찾는다.
#    $ python rag.py "질문" ax-300   → ax-300 문서 안에서만 찾는다.
question = sys.argv[1] if len(sys.argv) > 1 else "보증 기간이 얼마예요?"
source = sys.argv[2] if len(sys.argv) > 2 else None
with psycopg.connect(DB_URL) as conn:
    found = retrieve(conn, question, source=source)
print(f"질문: {question} (출처 필터: {source or '없음'})")
if os.environ.get("ANTHROPIC_API_KEY"):
    print("답:", answer(question, found))
else:
    print("답: (ANTHROPIC_API_KEY 가 없어서 생성은 건너뛴다)")
print("근거:")
for n, (score, src, content) in enumerate(found, 1):
    print(f"  [{n}] {score:.3f} ({src}) {content}")
