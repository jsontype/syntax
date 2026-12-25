from importlib.metadata import version
from typing import TypedDict

from langgraph.graph import StateGraph, START, END

# 1. 설치된 버전을 확인한다.
print("langgraph", version("langgraph"))


# 2. State : 그래프 전체가 공유하는 데이터의 모양
class State(TypedDict):
    text: str


# 3. Node : State를 받아서 바뀐 부분만 돌려주는 함수
def hello(state: State):
    return {"text": state["text"] + " langgraph"}


# 4. 그래프를 조립한다. START → hello → END
builder = StateGraph(State)
builder.add_node("hello", hello)
builder.add_edge(START, "hello")
builder.add_edge("hello", END)
graph = builder.compile()

# 5. 실행한다. 결과가 나오면 준비 끝이다.
print(graph.invoke({"text": "hello"}))
