import operator
from typing import Annotated, TypedDict

from langgraph.graph import StateGraph, START, END


# 1. reducer : (기존 값, 새 값)을 받아서 합친 값을 돌려주는 함수. 직접 만들 수도 있다.
def keep_max(old: int, new: int):
    return max(old, new)


# 2. Annotated[타입, reducer] 로 키마다 합치는 방법을 정한다.
class State(TypedDict):
    last: str                                 # reducer 없음 : 새 값으로 덮어쓴다.
    logs: Annotated[list[str], operator.add]  # 기존 리스트 + 새 리스트 : 뒤에 이어 붙인다.
    count: Annotated[int, operator.add]       # 기존 숫자 + 새 숫자 : 더한다.
    best: Annotated[int, keep_max]            # 직접 만든 reducer : 큰 값만 남긴다.


# 3. 두 노드가 같은 키 네 개에 값을 쓴다.
def first(state: State):
    return {"last": "first", "logs": ["first 실행"], "count": 1, "best": 70}


def second(state: State):
    return {"last": "second", "logs": ["second 실행"], "count": 1, "best": 30}


builder = StateGraph(State)
builder.add_node("first", first)
builder.add_node("second", second)
builder.add_edge(START, "first")
builder.add_edge("first", "second")
builder.add_edge("second", END)
graph = builder.compile()

# 4. 실행한다. 키마다 결과가 다르게 합쳐진다.
result = graph.invoke({"last": "", "logs": [], "count": 0, "best": 0})
for key, value in result.items():
    print(key, ":", value)
