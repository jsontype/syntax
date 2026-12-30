import operator
from typing import Annotated, TypedDict

from langgraph.errors import InvalidUpdateError
from langgraph.graph import StateGraph, START, END


# 1. 같은 키(found)에 쓰는 노드 두 개
def search_faq(state):
    return {"found": ["FAQ: 환불은 구매 후 7일 이내"]}


def search_notice(state):
    return {"found": ["공지: 연휴 기간 배송 지연"]}


# 2. START에서 두 노드로 화살표를 둘 다 긋는다. → 두 노드가 같은 스텝에 같이 실행된다. (병렬)
def build(state_type):
    builder = StateGraph(state_type)
    builder.add_node("search_faq", search_faq)
    builder.add_node("search_notice", search_notice)
    builder.add_edge(START, "search_faq")
    builder.add_edge(START, "search_notice")
    builder.add_edge("search_faq", END)
    builder.add_edge("search_notice", END)
    return builder.compile()


# 3. reducer가 없는 State : 한 스텝에 값이 두 개 오면 어느 쪽을 남길지 정할 수 없다. → 에러
class Overwrite(TypedDict):
    found: list[str]


try:
    build(Overwrite).invoke({"found": []})
except InvalidUpdateError as error:
    print("InvalidUpdateError:", error)


# 4. reducer가 있는 State : 두 값을 이어 붙인다.
class Append(TypedDict):
    found: Annotated[list[str], operator.add]


print(build(Append).invoke({"found": []}))
