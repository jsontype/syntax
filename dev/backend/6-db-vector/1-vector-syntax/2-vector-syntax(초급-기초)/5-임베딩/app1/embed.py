import numpy as np
from fastembed import TextEmbedding

# 1. 임베딩 모델을 불러온다. (처음 한 번은 모델 약 220MB를 내려받는다)
model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")

# 2. 문장을 벡터로 바꾼다.
sentences = [
    "환불은 구매 후 7일 이내에만 가능하다.",
    "산 물건을 돌려주고 돈을 받을 수 있는 기간은 일주일이다.",
    "배송은 결제 후 2~3일이 걸린다.",
    "오늘은 하늘이 맑고 바람이 시원하다.",
]
vectors = np.array(list(model.embed(sentences)))

# 3. 모양을 본다. (문장 수, 차원 수)
print(vectors.shape)
print(vectors[0][:5])


# 4. 코사인 유사도를 직접 계산한다. DB의 1 - (a <=> b) 와 같은 값이다.
def cosine(a, b):
    return float(a @ b / (np.linalg.norm(a) * np.linalg.norm(b)))


# 5. 첫 문장과 나머지 문장을 비교한다.
for sentence, vector in zip(sentences[1:], vectors[1:]):
    print(round(cosine(vectors[0], vector), 3), sentence)
