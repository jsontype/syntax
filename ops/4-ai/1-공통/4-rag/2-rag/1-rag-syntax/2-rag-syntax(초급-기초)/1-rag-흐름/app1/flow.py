import sys

# 1. 인덱싱 : 문서를 청크(조각)로 나눠서 저장해 둔다. (미리 한 번)
chunks = [
    "배송은 결제 후 2~3일이 걸린다.",
    "환불은 구매 후 7일 이내에만 가능하다.",
    "골드 등급부터 배송비가 무료다.",
]


# 2. 검색 : 질문과 가까운 청크를 찾는다. 여기서는 겹치는 글자 수로 흉내만 낸다.
def retrieve(question, k=1):
    letters = set(question) - set(" ?.,")
    ranked = sorted(chunks, key=lambda chunk: len(letters & set(chunk)), reverse=True)
    return ranked[:k]


# 3. 프롬프트 조립 : 찾은 청크를 질문 앞에 붙인다.
def build_prompt(question):
    context = "\n".join(retrieve(question))
    return f"[자료]\n{context}\n\n[질문]\n{question}"


# 4. 생성 : 이 프롬프트를 LLM에 보내면 답이 나온다. (5단계에서 한다)
question = sys.argv[1] if len(sys.argv) > 1 else "환불 되나요?"
print(build_prompt(question))
