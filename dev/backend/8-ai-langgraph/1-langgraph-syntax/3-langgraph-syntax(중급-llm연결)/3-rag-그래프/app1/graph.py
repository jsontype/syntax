import os
import sys
from typing import TypedDict

import anthropic
import numpy as np
from fastembed import TextEmbedding
from langgraph.graph import StateGraph, START, END

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
MODEL = "claude-opus-5-5"

# 모델에 줄 지시문. 답하는 규칙을 적는다.
SYSTEM = "[자료]에 있는 내용만으로 답한다. 자료에 없으면 '자료에 없음'이라고 답한다."

# 1. API 키를 확인한다. 없으면 넣는 방법을 알려 주고 끝낸다.
if not os.environ.get("ANTHROPIC_API_KEY"):
    sys.exit(
        "ANTHROPIC_API_KEY 가 없다. 환경변수에 키를 넣고 다시 실행한다.\n"
        '  mac / linux        : export ANTHROPIC_API_KEY="발급받은 키"\n'
        '  Windows PowerShell : $env:ANTHROPIC_API_KEY="발급받은 키"'
    )

client = anthropic.Anthropic()  # 환경변수 ANTHROPIC_API_KEY 를 읽는다. 코드에 키를 적지 않는다.

# 2. 검색 준비 : search.py와 같다. 문서를 청크로 자르고 임베딩해 둔다.
with open("doc.txt", encoding="utf-8") as f:
    chunks = [c.strip() for c in f.read().split("\n\n") if c.strip()]

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vectors = np.array(list(model.embed(chunks)))


def search(question, k=2):
    q = next(iter(model.embed([question])))
    scores = vectors @ q / (np.linalg.norm(vectors, axis=1) * np.linalg.norm(q))
    top = np.argsort(scores)[::-1][:k]
    return [(float(scores[i]), chunks[i]) for i in top]


class State(TypedDict):
    question: str
    docs: list[str]
    answer: str


# 3. 검색 노드 : 초급에서 글자 검색으로 흉내 냈던 자리에 진짜 임베딩 검색이 들어간다.
def retrieve(state: State):
    return {"docs": [chunk for score, chunk in search(state["question"])]}


# 4. 생성 노드 : 찾은 문서를 [자료]로 붙여서 Claude에 보내고 답을 받는다.
def generate(state: State):
    context = "\n---\n".join(state["docs"])
    response = client.messages.create(
        model=MODEL,
        max_tokens=16000,
        system=SYSTEM,
        messages=[{"role": "user", "content": f"[자료]\n{context}\n\n[질문]\n{state['question']}"}],
    )
    if response.stop_reason == "refusal":
        return {"answer": "모델이 답변을 거절했다."}
    return {"answer": "".join(block.text for block in response.content if block.type == "text")}


# 5. 그래프의 모양은 초급 1단계와 같은 일직선이다. START → retrieve → generate → END
builder = StateGraph(State)
builder.add_node("retrieve", retrieve)
builder.add_node("generate", generate)
builder.add_edge(START, "retrieve")
builder.add_edge("retrieve", "generate")
builder.add_edge("generate", END)
graph = builder.compile()

# 6. 질문을 받아 실행한다. 노드가 끝날 때마다 그 노드가 State에 쓴 값을 출력한다.
question = sys.argv[1] if len(sys.argv) > 1 else "물건 받고 나서 돈 돌려받을 수 있나요?"
print("질문:", question)
for chunk in graph.stream({"question": question}, stream_mode="updates"):
    for name, update in chunk.items():
        print(name, ":", update)
