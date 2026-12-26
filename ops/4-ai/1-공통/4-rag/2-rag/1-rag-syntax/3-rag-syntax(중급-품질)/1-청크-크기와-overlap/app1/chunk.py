import sys

import numpy as np
from fastembed import TextEmbedding

K = 2


# 1. 문장 단위로 나눈다. 마침표 뒤의 빈칸을 경계로 본다.
def split_sentences(text):
    return [s.strip() for s in text.replace(". ", ".\n").split("\n") if s.strip()]


# 2. 문장을 size 글자가 될 때까지 묶어서 청크를 만든다.
#    overlap 이 1 이면 다음 청크가 앞 청크의 마지막 문장부터 다시 시작한다.
def make_chunks(sentences, size, overlap=0):
    chunks, start = [], 0
    while start < len(sentences):
        end = start + 1
        while end < len(sentences) and len(" ".join(sentences[start : end + 1])) <= size:
            end += 1
        chunks.append(" ".join(sentences[start:end]))
        if end == len(sentences):
            break
        start = max(end - overlap, start + 1)
    return chunks


with open("doc.txt", encoding="utf-8") as f:
    sentences = split_sentences(f.read())

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
question = sys.argv[1] if len(sys.argv) > 1 else "뜯어 본 물건도 환불돼요?"
q = next(iter(model.embed([question])))
print("질문:", question)

# 3. 설정을 바꿔 가며 청크를 만들고, 질문과 가까운 청크 K개에 * 표시를 한다.
for size, overlap in [(30, 0), (80, 0), (80, 1), (300, 0)]:
    chunks = make_chunks(sentences, size, overlap)
    vectors = np.array(list(model.embed(chunks)))
    scores = vectors @ q / (np.linalg.norm(vectors, axis=1) * np.linalg.norm(q))
    top = set(np.argsort(scores)[::-1][:K].tolist())
    print()
    print(f"size={size} overlap={overlap} → 청크 {len(chunks)}개")
    for i, chunk in enumerate(chunks):
        mark = "*" if i in top else " "
        print(f"  {mark} {scores[i]:.3f} {chunk}")
