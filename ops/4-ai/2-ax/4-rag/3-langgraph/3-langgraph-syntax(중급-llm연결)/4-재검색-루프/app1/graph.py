import os
import sys
from typing import TypedDict

import anthropic
import numpy as np
from fastembed import TextEmbedding
from langgraph.graph import StateGraph, START, END

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
MODEL = "claude-opus-5-5"

# 가장 가까운 문서의 유사도가 이 값보다 낮으면 "못 찾았다"로 본다. 모델과 문서에 따라 직접 정한다.
MIN_SCORE = 0.3

# 검색어를 고쳐 쓰는 횟수의 상한. 탈출 조건이다. 고칠 때마다 LLM을 한 번 부른다.
MAX_RETRY = 2

REWRITE_SYSTEM = """쇼핑몰 규정 문서를 찾을 검색어를 만든다.
질문을 규정 문서에 나올 법한 낱말로 바꿔 쓴다. (예: 환불, 배송, 회원 등급, 배송비)
검색어 한 줄만 답한다. 설명은 붙이지 않는다."""

ANSWER_SYSTEM = "[자료]에 있는 내용만으로 답한다. 자료에 없으면 '자료에 없음'이라고 답한다."

# 1. API 키를 확인한다. 없으면 넣는 방법을 알려 주고 끝낸다.
if not os.environ.get("ANTHROPIC_API_KEY"):
    sys.exit(
        "ANTHROPIC_API_KEY 가 없다. 환경변수에 키를 넣고 다시 실행한다.\n"
        '  mac / linux        : export ANTHROPIC_API_KEY="발급받은 키"\n'
        '  Windows PowerShell : $env:ANTHROPIC_API_KEY="발급받은 키"'
    )

client = anthropic.Anthropic()  # 환경변수 ANTHROPIC_API_KEY 를 읽는다. 코드에 키를 적지 않는다.

# 2. 검색 준비 : search.py와 같다.
with open("doc.txt", encoding="utf-8") as f:
    chunks = [c.strip() for c in f.read().split("\n\n") if c.strip()]

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vectors = np.array(list(model.embed(chunks)))


def search(question, k=2):
    q = next(iter(model.embed([question])))
    scores = vectors @ q / (np.linalg.norm(vectors, axis=1) * np.linalg.norm(q))
    top = np.argsort(scores)[::-1][:k]
    return [(float(scores[i]), chunks[i]) for i in top]


# 3. Claude를 한 번 부르고 글자만 꺼낸다. 거절하면 빈 문자열을 돌려준다.
def ask(system, user):
    response = client.messages.create(
        model=MODEL,
        max_tokens=16000,
        system=system,
        messages=[{"role": "user", "content": user}],
    )
    if response.stop_reason == "refusal":
        return ""
    return "".join(block.text for block in response.content if block.type == "text").strip()


class State(TypedDict):
    question: str  # 처음 질문. 바꾸지 않는다. 마지막에 답할 때 쓴다.
    query: str  # 검색어. rewrite가 고친다.
    docs: list[str]
    score: float  # 가장 가까운 문서의 유사도. 분기에서 본다.
    retry: int
    answer: str


# 4. 검색 : 찾은 문서와 함께 유사도도 State에 적는다.
def retrieve(state: State):
    found = search(state["query"])
    print(f"  retrieve : '{state['query']}' → 유사도 {found[0][0]:.3f}")
    return {"docs": [chunk for score, chunk in found], "score": found[0][0]}


# 5. 검색어 고치기 : 초급에서 말 바꾸기 표로 흉내 냈던 자리에 LLM이 들어간다.
def rewrite(state: State):
    query = ask(REWRITE_SYSTEM, f"질문: {state['question']}\n지금 검색어: {state['query']}") or state["query"]
    print(f"  rewrite  : '{state['query']}' → '{query}' (retry {state['retry'] + 1})")
    return {"query": query, "retry": state["retry"] + 1}


# 6. 생성 : 검색어(query)가 아니라 처음 질문(question)에 답한다.
def generate(state: State):
    context = "\n---\n".join(state["docs"])
    answer = ask(ANSWER_SYSTEM, f"[자료]\n{context}\n\n[질문]\n{state['question']}")
    return {"answer": answer or "모델이 답변을 거절했다."}


def give_up(state: State):
    return {"answer": "관련 문서를 찾지 못했습니다. 상담원에게 연결합니다."}


# 7. 분기 : LLM에게 묻지 않고 유사도 숫자로 정한다. 요금이 들지 않고 결과가 매번 같다.
def route(state: State):
    if state["score"] >= MIN_SCORE:
        return "generate"
    if state["retry"] >= MAX_RETRY:
        return "give_up"
    return "rewrite"


# 8. 그래프의 모양은 초급 3단계와 같다. 노드의 속만 진짜로 바뀌었다.
builder = StateGraph(State)
builder.add_node("retrieve", retrieve)
builder.add_node("rewrite", rewrite)
builder.add_node("generate", generate)
builder.add_node("give_up", give_up)
builder.add_edge(START, "retrieve")
builder.add_conditional_edges("retrieve", route, ["generate", "rewrite", "give_up"])
builder.add_edge("rewrite", "retrieve")
builder.add_edge("generate", END)
builder.add_edge("give_up", END)
graph = builder.compile()

# 9. 질문을 받아 실행한다. 처음에는 질문을 그대로 검색어로 쓴다.
question = sys.argv[1] if len(sys.argv) > 1 else "돈 돌려받고 싶어요"
print("질문:", question)
result = graph.invoke({"question": question, "query": question, "retry": 0}, {"recursion_limit": 20})
print("답:", result["answer"])
