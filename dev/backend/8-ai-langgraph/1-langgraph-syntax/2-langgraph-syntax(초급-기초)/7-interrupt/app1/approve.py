import sys
from typing import TypedDict

from langgraph.checkpoint.memory import InMemorySaver
from langgraph.graph import StateGraph, START, END
from langgraph.types import Command, interrupt


class State(TypedDict):
    order_id: str
    approved: bool
    result: str


# 1. interrupt(값) : 그래프가 여기서 멈추고, 값이 호출한 쪽으로 넘어간다.
#    재개하면 interrupt()가 사람의 답을 돌려주면서 이어진다.
def approve(state: State):
    print("  approve 시작")
    answer = interrupt(f"주문 {state['order_id']} 을 환불할까요? (y/n)")
    print("  approve 재개, 받은 답:", answer)
    return {"approved": answer == "y"}


def route(state: State):
    return "refund" if state["approved"] else "cancel"


def refund(state: State):
    return {"result": f"주문 {state['order_id']} 환불 완료"}


def cancel(state: State):
    return {"result": "환불하지 않음"}


builder = StateGraph(State)
builder.add_node("approve", approve)
builder.add_node("refund", refund)
builder.add_node("cancel", cancel)
builder.add_edge(START, "approve")
builder.add_conditional_edges("approve", route, ["refund", "cancel"])
builder.add_edge("refund", END)
builder.add_edge("cancel", END)

# 2. 멈춘 자리를 저장해 둬야 이어서 실행할 수 있다. → checkpointer와 thread_id가 필요하다.
graph = builder.compile(checkpointer=InMemorySaver())
config = {"configurable": {"thread_id": "order-1001"}}

# 3. 실행한다. interrupt에서 멈추고 돌아온다. 결과의 __interrupt__ 에 넘긴 값이 들어 있다.
print("[1] 실행")
result = graph.invoke({"order_id": "1001"}, config)
print("멈춤:", result["__interrupt__"][0].value)
print("next:", graph.get_state(config).next)

# 4. 사람의 답을 Command(resume=값)에 담아, 같은 thread_id로 다시 부른다.
answer = sys.argv[1] if len(sys.argv) > 1 else "y"
print("[2] 재개 :", answer)
result = graph.invoke(Command(resume=answer), config)
print(result)
print("next:", graph.get_state(config).next)
