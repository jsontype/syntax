from typing import TypedDict

from langgraph.errors import GraphRecursionError
from langgraph.graph import StateGraph, START


class State(TypedDict):
    count: int


# 1. 탈출 조건이 없는 루프를 일부러 만든다.
def step(state: State):
    print("  step", state["count"] + 1)
    return {"count": state["count"] + 1}


builder = StateGraph(State)
builder.add_node("step", step)
builder.add_edge(START, "step")
builder.add_edge("step", "step")  # 자기 자신으로 되돌아간다. END로 가는 길이 없다.
graph = builder.compile()

# 2. recursion_limit : 한 번의 실행에서 돌 수 있는 스텝 수의 상한. 넘으면 GraphRecursionError
try:
    graph.invoke({"count": 0}, {"recursion_limit": 5})
except GraphRecursionError as error:
    print("GraphRecursionError:", error)
