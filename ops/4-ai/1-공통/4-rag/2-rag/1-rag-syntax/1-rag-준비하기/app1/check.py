import os
import sys

from fastembed import TextEmbedding

# 1. 임베딩 모델을 불러온다. (처음 한 번은 모델 약 220MB를 내려받는다)
model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vector = next(iter(model.embed(["준비됐나요?"])))
print("임베딩 : OK", vector.shape)

# 2. API 키가 있는지 본다. 값은 출력하지 않는다.
key = os.environ.get("ANTHROPIC_API_KEY")
print("API 키 :", "있음" if key else "없음 (생성 단계 전에 넣는다)")

# 3. --call 을 붙이면 Claude를 한 번 불러 본다. (요금이 조금 나온다)
if "--call" in sys.argv:
    if not key:
        sys.exit("ANTHROPIC_API_KEY 가 없어서 호출할 수 없다.")

    import anthropic

    client = anthropic.Anthropic()
    response = client.messages.create(
        model="claude-opus-5-5",
        max_tokens=16000,
        messages=[{"role": "user", "content": "한 문장으로 인사해 줘."}],
    )
    print("생성   :", "".join(b.text for b in response.content if b.type == "text"))
