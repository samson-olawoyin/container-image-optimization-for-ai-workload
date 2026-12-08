import os
import time

import torch
from transformers import AutoModelForCausalLM, AutoTokenizer


def main() -> None:
    model_id = os.environ.get("MODEL_PATH", "sshleifer/tiny-gpt2")
    device = "cuda" if torch.cuda.is_available() else "cpu"
    print(f"Loading {model_id} on {device}...", flush=True)

    started = time.perf_counter()
    tokenizer = AutoTokenizer.from_pretrained(model_id)
    model = AutoModelForCausalLM.from_pretrained(model_id).to(device)
    print(f"Model loading: {time.perf_counter() - started:.3f}s", flush=True)

    inputs = tokenizer("The future of AI is", return_tensors="pt").to(device)
    with torch.inference_mode():
        first_started = time.perf_counter()
        output = model.generate(**inputs, max_new_tokens=30)
        if device == "cuda":
            torch.cuda.synchronize()
        print(f"First inference: {time.perf_counter() - first_started:.3f}s", flush=True)

        warm_started = time.perf_counter()
        output = model.generate(**inputs, max_new_tokens=30)
        if device == "cuda":
            torch.cuda.synchronize()
        print(f"Warm inference: {time.perf_counter() - warm_started:.3f}s", flush=True)

    print(tokenizer.decode(output[0], skip_special_tokens=True))


if __name__ == "__main__":
    main()
