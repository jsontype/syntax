import sys
from typing import TypedDict

from langgraph.graph import StateGraph, START, END


class State(TypedDict):
    question: str
    category: str
    answer: str


# 1. 질문을 분류해서 State에 적어 둔다.
def classify(state: State):
    question = state["question"]
    if "환불" in question:
        return {"category": "refund"}
    if "배송" in question:
        return {"category": "shipping"}
    return {"category": "etc"}


# 2. 분류마다 답하는 노드를 따로 둔다.
def refund(state: State):
    return {"answer": "환불은 구매 후 7일 이내에만 가능합니다."}


def shipping(state: State):
    return {"answer": "배송은 결제 후 2~3일이 걸립니다."}


def fallback(state: State):
    return {"answer": "상담원에게 연결합니다."}


# 3. route : 노드가 아니다. State를 보고 "다음에 갈 노드의 이름"을 돌려주는 함수다.
def route(state: State):
    if state["category"] == "refund":
        return "refund"
    if state["category"] == "shipping":
        return "shipping"
    return "fallback"


builder = StateGraph(State)
builder.add_node("classify", classify)
builder.add_node("refund", refund)
builder.add_node("shipping", shipping)
builder.add_node("fallback", fallback)
builder.add_edge(START, "classify")

# 4. 조건부 Edge : classify가 끝나면 route를 부르고, 돌려준 이름의 노드로 간다.
#    세 번째 인자는 갈 수 있는 노드의 목록이다.
builder.add_conditional_edges("classify", route, ["refund", "shipping", "fallback"])

builder.add_edge("refund", END)
builder.add_edge("shipping", END)
builder.add_edge("fallback", END)
graph = builder.compile()

# 5. 질문을 받아 실행한다.
question = sys.argv[1] if len(sys.argv) > 1 else "환불 되나요?"
result = graph.invoke({"question": question})
print("질문:", question)
print("분류:", result["category"])
print("답:", result["answer"])
