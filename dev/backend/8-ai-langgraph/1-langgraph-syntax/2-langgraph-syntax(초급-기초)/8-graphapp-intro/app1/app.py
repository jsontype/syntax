import operator
from typing import Annotated, TypedDict

from langgraph.checkpoint.memory import InMemorySaver
from langgraph.graph import StateGraph, START, END
from langgraph.types import Command, interrupt

DOCS = {
    "환불": "환불은 구매 후 7일 이내에만 가능하다.",
    "배송": "배송은 결제 후 2~3일이 걸린다.",
    "등급": "골드 등급부터 배송비가 무료다.",
}
SYNONYMS = {"돈 돌려": "환불", "언제 와": "배송 언제 와"}
MAX_RETRY = 2


class State(TypedDict):
    question: str
    intent: str
    docs: list[str]
    retry: int
    approved: bool
    answer: str
    history: Annotated[list[str], operator.add]  # 이 대화방에서 받은 질문. reducer로 쌓는다.


# 1. 분류 : "환불 신청"이 들어 있으면 환불 처리로, 아니면 문서 검색으로 보낸다. (조건부 Edge)
def classify(state: State):
    intent = "refund" if "환불 신청" in state["question"] else "search"
    return {"intent": intent, "history": [state["question"]]}


def route_intent(state: State):
    return "approve" if state["intent"] == "refund" else "retrieve"


# 2. 검색 : 못 찾으면 질문을 고쳐서 다시 찾는다. MAX_RETRY번을 고쳤으면 포기한다. (루프와 탈출 조건)
def retrieve(state: State):
    return {"docs": [text for keyword, text in DOCS.items() if keyword in state["question"]]}


def rewrite(state: State):
    question = state["question"]
    for phrase, keyword in SYNONYMS.items():
        question = question.replace(phrase, keyword)
    return {"question": question, "retry": state["retry"] + 1}


def generate(state: State):
    return {"answer": "근거: " + state["docs"][0]}


def give_up(state: State):
    return {"answer": "관련 문서를 찾지 못했습니다. 상담원에게 연결합니다."}


def route_docs(state: State):
    if state["docs"]:
        return "generate"
    if state["retry"] >= MAX_RETRY:
        return "give_up"
    return "rewrite"


# 3. 승인 : 환불은 사람이 허락해야 실행한다. (interrupt)
def approve(state: State):
    answer = interrupt("환불을 진행할까요? (y/n)")
    return {"approved": answer == "y"}


def route_approve(state: State):
    return "refund" if state["approved"] else "cancel"


def refund(state: State):
    return {"answer": "환불을 접수했습니다."}


def cancel(state: State):
    return {"answer": "환불을 취소했습니다."}


builder = StateGraph(State)
for name, node in [
    ("classify", classify),
    ("retrieve", retrieve),
    ("rewrite", rewrite),
    ("generate", generate),
    ("give_up", give_up),
    ("approve", approve),
    ("refund", refund),
    ("cancel", cancel),
]:
    builder.add_node(name, node)

builder.add_edge(START, "classify")
builder.add_conditional_edges("classify", route_intent, ["approve", "retrieve"])
builder.add_conditional_edges("retrieve", route_docs, ["generate", "rewrite", "give_up"])
builder.add_edge("rewrite", "retrieve")
builder.add_conditional_edges("approve", route_approve, ["refund", "cancel"])
for name in ["generate", "give_up", "refund", "cancel"]:
    builder.add_edge(name, END)

# 4. 대화방 하나를 정해서 쓴다. (checkpointer) recursion_limit도 config에 같이 넣는다.
graph = builder.compile(checkpointer=InMemorySaver())
config = {"configurable": {"thread_id": "cli"}, "recursion_limit": 20}


# 5. 그래프를 실행하면서 끝난 노드의 이름을 찍는다. (stream)
#    interrupt로 멈추면 물어본 말을 돌려주고, 끝까지 가면 None을 돌려준다.
def run(graph_input):
    for chunk in graph.stream(graph_input, config, stream_mode="updates"):
        for name, update in chunk.items():
            if name == "__interrupt__":
                return update[0].value
            print("  ·", name)
    return None


# 6. 질문을 입력받는다. 빈 줄을 입력하면 끝난다.
while True:
    question = input("질문> ").strip()
    if not question:
        break

    # 같은 대화방에는 앞 질문의 State가 남아 있다. 질문마다 새로 시작할 값은 입력에 같이 넣는다.
    asked = run({"question": question, "docs": [], "retry": 0})

    # 멈췄으면 사람에게 물어보고, 그 답으로 이어서 실행한다.
    while asked:
        asked = run(Command(resume=input(f"  {asked} ").strip()))

    state = graph.get_state(config).values
    print("  답:", state["answer"])
    print("  받은 질문:", len(state["history"]), "개")
