from typing import TypedDict

from langgraph.config import get_stream_writer
from langgraph.graph import StateGraph, START, END

DOCS = {
    "환불": "환불은 구매 후 7일 이내에만 가능하다.",
    "배송": "배송은 결제 후 2~3일이 걸린다.",
}
SYNONYMS = {"돈 돌려": "환불", "언제 와": "배송 언제 와"}
MAX_RETRY = 2


class State(TypedDict):
    question: str
    docs: list[str]
    retry: int
    answer: str


def retrieve(state: State):
    # custom 모드로 받을 값을 노드 안에서 직접 보낸다. 노드가 끝나기 전에도 보낼 수 있다.
    writer = get_stream_writer()
    writer(f"'{state['question']}' 검색 중")
    docs = [text for keyword, text in DOCS.items() if keyword in state["question"]]
    return {"docs": docs}


def rewrite(state: State):
    question = state["question"]
    for phrase, keyword in SYNONYMS.items():
        question = question.replace(phrase, keyword)
    return {"question": question, "retry": state["retry"] + 1}


def generate(state: State):
    return {"answer": "근거: " + state["docs"][0]}


def give_up(state: State):
    return {"answer": "관련 문서를 찾지 못했습니다. 상담원에게 연결합니다."}


def route(state: State):
    if state["docs"]:
        return "generate"
    if state["retry"] >= MAX_RETRY:
        return "give_up"
    return "rewrite"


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

inputs = {"question": "돈 돌려받고 싶어요", "retry": 0}

# 1. updates : 노드가 끝날 때마다 {노드 이름: 그 노드가 돌려준 값}이 온다.
print("[updates]")
for chunk in graph.stream(inputs, stream_mode="updates"):
    print(chunk)

# 2. values : 스텝이 끝날 때마다 그 시점의 State 전체가 온다. 맨 처음은 입력 그대로다.
print("[values]")
for chunk in graph.stream(inputs, stream_mode="values"):
    print(chunk)

# 3. custom : 노드 안에서 writer로 보낸 값만 온다.
print("[custom]")
for chunk in graph.stream(inputs, stream_mode="custom"):
    print(chunk)

# 4. 모드를 리스트로 주면 (모드, 값) 튜플로 온다.
print("[updates + custom]")
for mode, chunk in graph.stream(inputs, stream_mode=["updates", "custom"]):
    print(mode, ":", chunk)
