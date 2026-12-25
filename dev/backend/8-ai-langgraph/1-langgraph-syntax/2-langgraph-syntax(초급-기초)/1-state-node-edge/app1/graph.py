from typing import TypedDict

from langgraph.graph import StateGraph, START, END


# 1. State : 그래프 전체가 공유하는 데이터. 모든 노드가 여기서 읽고 여기에 쓴다.
class State(TypedDict):
    question: str
    category: str
    answer: str


# 2. Node : State를 받아서 "바뀐 부분만" dict로 돌려주는 함수
def classify(state: State):
    category = "환불" if "환불" in state["question"] else "기타"
    return {"category": category}


def reply(state: State):
    return {"answer": f"{state['category']} 문의로 접수했습니다."}


# 3. 그래프를 조립한다. 노드를 등록하고 Edge(화살표)로 잇는다.
builder = StateGraph(State)
builder.add_node("classify", classify)
builder.add_node("reply", reply)
builder.add_edge(START, "classify")
builder.add_edge("classify", "reply")
builder.add_edge("reply", END)

# 4. compile 해야 실행할 수 있는 그래프가 된다.
graph = builder.compile()

# 5. 실행한다. 처음 State를 넣으면 마지막 State가 나온다.
print(graph.invoke({"question": "환불 되나요?"}))
print(graph.invoke({"question": "영업시간이 어떻게 되나요?"}))

# 6. 그래프의 모양을 확인한다. 화살표를 하나씩 출력한다.
for edge in graph.get_graph().edges:
    print(edge.source, "→", edge.target)
