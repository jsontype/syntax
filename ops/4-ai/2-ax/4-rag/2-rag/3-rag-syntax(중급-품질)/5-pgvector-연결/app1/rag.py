import os
import sys

import anthropic
import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
LLM = "claude-opus-5-5"

SYSTEM = """[자료]에 있는 내용만으로 답한다.
자료에 없는 것은 추측하지 말고 '자료에 없음'이라고만 답한다.
답한 문장 끝에는 근거가 된 자료 번호를 [1]처럼 적는다."""

# 1. 질문을 임베딩할 모델. 색인할 때(index.py)와 같은 모델이어야 한다.
model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")


# 2. 검색 : 유사도 계산과 정렬을 DB가 한다. <=> 는 코사인 거리이고, 1 - 거리가 유사도다.
def retrieve(conn, question, k=3):
    vector = str(next(iter(model.embed([question]))).tolist())
    rows = conn.execute(
        """
        SELECT content, 1 - (embedding <=> %s::vector) AS similarity
        FROM chunks
        ORDER BY embedding <=> %s::vector
        LIMIT %s
        """,
        (vector, vector, k),
    ).fetchall()
    return [(similarity, content) for content, similarity in rows]


# 3. 프롬프트 조립 (초급과 같다)
def build_prompt(question, found):
    context = "\n".join(f"[{n}] {chunk}" for n, (score, chunk) in enumerate(found, 1))
    return f"[자료]\n{context}\n\n[질문]\n{question}"


# 4. 생성 (초급과 같다)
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


# 5. 질문을 받아 답과 근거를 출력한다. DB에는 검색할 때만 붙는다.
question = sys.argv[1] if len(sys.argv) > 1 else "카드로 낼 수 있어요?"
with psycopg.connect(DB_URL) as conn:
    found = retrieve(conn, question)
print("질문:", question)
if os.environ.get("ANTHROPIC_API_KEY"):
    print("답:", answer(question, found))
else:
    print("답: (ANTHROPIC_API_KEY 가 없어서 생성은 건너뛴다)")
print("근거:")
for n, (score, chunk) in enumerate(found, 1):
    print(f"  [{n}] {score:.3f} {chunk}")
