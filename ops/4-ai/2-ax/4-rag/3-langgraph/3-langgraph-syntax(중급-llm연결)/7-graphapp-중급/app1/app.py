import json
import operator
import os
import sys
from typing import Annotated, TypedDict

import anthropic
import numpy as np
from fastembed import TextEmbedding
from langgraph.checkpoint.memory import InMemorySaver
from langgraph.graph import StateGraph, START, END
from langgraph.types import Command, interrupt

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
MODEL = "claude-opus-5-5"

# 유사도가 이 값보다 낮은 문서는 버린다.
MIN_SCORE = 0.3

# 모델에 줄 지시문. 대화 도중에 바꾸지 않는다.
SYSTEM = """너는 쇼핑몰 고객센터 상담원이다.
규정은 search_policy로 찾아서 그 내용만으로 답한다. 주문은 get_order로 조회한다.
환불 요청을 받으면 주문과 규정을 먼저 확인하고, 규정에 맞을 때만 refund_order를 부른다.
도구로 확인하지 못한 것은 모른다고 답한다. 한두 문장으로 짧게 답한다."""

ORDER_ID = {"type": "string", "description": "주문번호. 예: 1001"}

# 1. 도구 정의 : 규정 검색, 주문 조회, 환불 실행. 도구 목록도 대화 도중에 바꾸지 않는다.
TOOLS = [
    {
        "name": "search_policy",
        "description": "쇼핑몰 규정 문서를 검색한다. 환불, 배송, 회원 등급에 관한 질문을 받으면 먼저 이 도구로 찾는다.",
        "input_schema": {
            "type": "object",
            "properties": {"query": {"type": "string", "description": "검색어. 예: 환불 가능 기간"}},
            "required": ["query"],
        },
    },
    {
        "name": "get_order",
        "description": "주문번호로 주문 한 건을 조회한다. 상품, 금액, 배송 상태, 구매 후 지난 날 수를 돌려준다.",
        "input_schema": {"type": "object", "properties": {"order_id": ORDER_ID}, "required": ["order_id"]},
    },
    {
        "name": "refund_order",
        "description": "주문 한 건을 환불 처리한다. 실제로 돈이 나가는 작업이다. 사용자가 환불을 분명히 요청했을 때만 쓴다.",
        "input_schema": {"type": "object", "properties": {"order_id": ORDER_ID}, "required": ["order_id"]},
    },
]

# 사람의 승인을 받아야 실행하는 도구
NEEDS_APPROVAL = {"refund_order"}

ORDERS = {
    "1001": {"item": "무선 키보드", "price": 59000, "status": "배송 완료", "days_since_purchase": 3},
    "1002": {"item": "모니터 받침대", "price": 32000, "status": "배송 완료", "days_since_purchase": 12},
    "1003": {"item": "마우스 패드", "price": 9000, "status": "배송 중", "days_since_purchase": 1},
}

# 2. API 키를 확인한다. 없으면 넣는 방법을 알려 주고 끝낸다.
if not os.environ.get("ANTHROPIC_API_KEY"):
    sys.exit(
        "ANTHROPIC_API_KEY 가 없다. 환경변수에 키를 넣고 다시 실행한다.\n"
        '  mac / linux        : export ANTHROPIC_API_KEY="발급받은 키"\n'
        '  Windows PowerShell : $env:ANTHROPIC_API_KEY="발급받은 키"'
    )

client = anthropic.Anthropic()  # 환경변수 ANTHROPIC_API_KEY 를 읽는다. 코드에 키를 적지 않는다.

# 3. 검색 준비 : search.py와 같다.
with open("doc.txt", encoding="utf-8") as f:
    chunks = [c.strip() for c in f.read().split("\n\n") if c.strip()]

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vectors = np.array(list(model.embed(chunks)))


def search(question, k=2):
    q = next(iter(model.embed([question])))
    scores = vectors @ q / (np.linalg.norm(vectors, axis=1) * np.linalg.norm(q))
    top = np.argsort(scores)[::-1][:k]
    return [(float(scores[i]), chunks[i]) for i in top]


# 4. 도구의 실체. 검색(RAG)도 도구 하나가 된다. 검색할지, 뭐라고 검색할지를 모델이 정한다.
def search_policy(query):
    found = [chunk for score, chunk in search(query) if score >= MIN_SCORE]
    return "\n---\n".join(found) if found else "관련 규정을 찾지 못했다."


def get_order(order_id):
    order = ORDERS.get(order_id)
    if order is None:
        return "주문을 찾을 수 없다."
    return json.dumps(order, ensure_ascii=False)


def refund_order(order_id):
    order = ORDERS.get(order_id)
    if order is None:
        return "주문을 찾을 수 없다."
    order["status"] = "환불 완료"
    return f"주문 {order_id} 을 환불 처리했다. 환불 금액 {order['price']}원"


TOOL_FUNCTIONS = {"search_policy": search_policy, "get_order": get_order, "refund_order": refund_order}


class State(TypedDict):
    messages: Annotated[list[dict], operator.add]
    stop_reason: str
    approved: bool


# 5. 노드와 분기는 앞 단계(승인 후 실행)와 같다.
def llm(state: State):
    response = client.messages.create(
        model=MODEL,
        max_tokens=16000,
        system=SYSTEM,
        tools=TOOLS,
        messages=state["messages"],
    )
    if response.stop_reason in ("end_turn", "tool_use") and response.content:
        content = response.to_dict()["content"]
    else:
        content = f"답을 만들지 못했다. (stop_reason: {response.stop_reason})"
    return {"messages": [{"role": "assistant", "content": content}], "stop_reason": response.stop_reason}


def approve(state: State):
    calls = [
        f"{block['name']}({block['input']})"
        for block in state["messages"][-1]["content"]
        if block["type"] == "tool_use" and block["name"] in NEEDS_APPROVAL
    ]
    answer = interrupt(f"{', '.join(calls)} 을 실행할까요? (y/n)")
    return {"approved": answer == "y"}


def tools(state: State):
    results = []
    for block in state["messages"][-1]["content"]:
        if block["type"] != "tool_use":
            continue
        result = {"type": "tool_result", "tool_use_id": block["id"]}
        if block["name"] in NEEDS_APPROVAL and not state.get("approved"):
            result["content"] = "관리자가 실행을 거절했다."
            result["is_error"] = True
        else:
            try:
                result["content"] = TOOL_FUNCTIONS[block["name"]](**block["input"])
            except Exception as error:
                result["content"] = f"도구 실행 실패: {error!r}"
                result["is_error"] = True
        # 진행 상황을 찍는다. 거절됐거나 실패한 도구는 그 내용도 같이 찍는다.
        print(f"  · {block['name']}({block['input']})" + (f" → {result['content']}" if result.get("is_error") else ""))
        results.append(result)
    return {"messages": [{"role": "user", "content": results}], "approved": False}


def route(state: State):
    if state["stop_reason"] != "tool_use":
        return END
    names = {block["name"] for block in state["messages"][-1]["content"] if block["type"] == "tool_use"}
    return "approve" if names & NEEDS_APPROVAL else "tools"


def text_of(message):
    content = message["content"]
    if isinstance(content, str):
        return content
    return "".join(block["text"] for block in content if block["type"] == "text")


builder = StateGraph(State)
builder.add_node("llm", llm)
builder.add_node("approve", approve)
builder.add_node("tools", tools)
builder.add_edge(START, "llm")
builder.add_conditional_edges("llm", route, ["approve", "tools", END])
builder.add_edge("approve", "tools")
builder.add_edge("tools", "llm")

# 6. 대화방 하나를 정해서 쓴다. 같은 thread_id라서 앞에서 한 말을 기억한다.
graph = builder.compile(checkpointer=InMemorySaver())
config = {"configurable": {"thread_id": "cli"}, "recursion_limit": 20}


def run(graph_input):
    for chunk in graph.stream(graph_input, config, stream_mode="updates"):
        if "__interrupt__" in chunk:
            return chunk["__interrupt__"][0].value
    return None


# 7. 질문을 입력받는다. 빈 줄을 입력하면 끝난다.
while True:
    question = input("질문> ").strip()
    if not question:
        break

    # 새 user 메시지 하나만 넣는다. 앞의 대화는 checkpointer가 붙여 준다.
    asked = run({"messages": [{"role": "user", "content": question}]})

    # 멈췄으면 사람에게 물어보고, 그 답으로 이어서 실행한다.
    while asked:
        asked = run(Command(resume=input(f"  {asked} ").strip()))

    print("  답:", text_of(graph.get_state(config).values["messages"][-1]))
