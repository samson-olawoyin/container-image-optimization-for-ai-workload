# GPU/CUDA Image Optimization for AI Workloads

## Research and implementation report
## Date: December 7, 2026

### 1. Objective

Investigate Docker image optimization for GPU/CUDA-based AI inference workloads, focusing on:

NVIDIA CUDA base images.
Runtime versus development images.
Docker layer caching.
Multi-stage builds.
Model weight distribution.
Image size and container cold-start performance.

The implementation uses PyTorch and Hugging Face Transformers.

### 2. Key findings
CUDA base images
Image	Contents	Usage
base	CUDA runtime	Basic CUDA workloads
runtime	CUDA runtime and math libraries	Production inference
devel	Runtime plus development tools	Building and compiling

Recommendation: use CUDA devel for building and CUDA runtime for production.

Layer caching

Docker reuses build layers when their instructions and dependencies remain unchanged.

Recommended practices:

Install dependencies before copying application code.
Use BuildKit cache mounts.
Keep build contexts small.
Exclude model weights and datasets from unnecessary build contexts.
Use external caches in CI/CD.
Pin dependency versions.
Multi-stage builds

Use a development stage to install dependencies and a runtime stage to package only required artifacts.

Benefits:

Smaller production images.
Reduced development dependencies.
Better separation of build and runtime environments.
Easier production maintenance.
Model weight handling
Strategy	Benefits	Drawbacks
Bake-in	Predictable startup, self-contained deployment	Larger images
Mount	Independent model lifecycle, reusable storage	Requires provisioning
Lazy pull	Flexible model distribution, reduced initial transfer	Network and cache complexity

Recommendation: persistent model storage is a good default for production. Bake in small models where startup predictability is more important than image size.

### 3. Implementation

Reference stack:

Ubuntu 22.04
CUDA 12.4.1
Python 3.10
PyTorch 2.5.1
Transformers 4.46.3
sshleifer/tiny-gpt2

The optimized Dockerfile uses:

CUDA devel builder.
Python virtual environment.
BuildKit pip cache.
CUDA runtime production stage.
Application code copied independently.
Model baked into the image by default, configurable with the build argument `MODEL_ID`.
At runtime, `MODEL_PATH` can point to a mounted local model directory.

The inference example loads a Transformers causal language model and executes text generation on CUDA when available.

### 4. Before and after
Area	Baseline	Optimized
CUDA base	Devel	Runtime
Build	Single stage	Multi-stage
Dependencies	Reinstalled after changes	Cached
Model storage	Baked into image	External mount supported
Build context	Unrestricted	Excluded unnecessary artifacts
Production dependencies	Development tools included	Runtime-focused

Expected benefits include reduced production image size, improved incremental build times and less coupling between application and model releases.

Actual performance improvements must be established by running the benchmark.

### 5. Reproducible build

Build optimized image:

```bash
DOCKER_BUILDKIT=1 docker build -t cuda-inference:optimized .
```

Build baseline image:

```bash
docker build -f Dockerfile.baseline -t cuda-inference:baseline .
```

Check image size:

```bash
docker image ls cuda-inference
```

Check layers:

```bash
docker history cuda-inference:optimized
```


Build with BuildKit (the default reference model is baked in):

```bash
DOCKER_BUILDKIT=1 docker build -t cuda-inference:optimized .
docker build -f Dockerfile.baseline -t cuda-inference:baseline .
```

Run GPU inference:

```bash
docker run --rm --gpus all cuda-inference:optimized
```

Run with mounted model weights:

```bash
docker run --rm --gpus all -v "$PWD/models:/models:ro" -e MODEL_PATH=/models/tiny-gpt2 cuda-inference:optimized
```

### 6. Benchmark methodology

Measure:

Image size.
Image pull duration.
Container startup duration.
Model download duration.
Model loading duration.
First inference duration.
Total cold-start duration.
Warm inference duration.

Use identical GPU hardware, driver, model revision and generation parameters.

Run at least five trials per condition. Report median and p95 where appropriate.

Results
Metric	Baseline	Optimized
Image size	Not measured†	Not measured†
Image pull median (5 trials)	Not measured†	Not measured†
Container run median (5 trials)	Not measured†	Not measured†
Model loading	Printed per run; median not aggregated†	Printed per run; median not aggregated†
First inference median (5 trials)	Not measured†	Not measured†
Total cold-start (container run median)	Not measured†	Not measured†
Warm inference median (5 trials)	Not measured†	Not measured†

† Measurements could not be collected in the editing environment: the Docker CLI is present, but the Docker daemon is unavailable. Run `./benchmark.ps1` from PowerShell after building both images on a host with Docker. The helper removes and pulls each image for every pull trial, and reports medians for image size, pull, full container run, first inference and warm inference. For GPU results, run it on a host with NVIDIA Container Toolkit and the target GPU; the example falls back to CPU otherwise. The baseline downloads the model at container startup, so its run duration includes network model download while optimized startup uses baked model files. Pull trials are bounded by Docker's local cache and registry behavior and are not equivalent to a first pull from an empty machine.

Do not treat image pull time, model loading time and GPU initialization time as the same measurement.

### 7. Production recommendations
Use CUDA runtime images in production.
Use multi-stage builds.
Pin CUDA, Python and framework versions.
Use BuildKit cache mounts.
Keep model artifacts separate from application code.
Use persistent model volumes for frequently updated models.
Consider lazy pulling for large model catalogs.
Use immutable model revisions.
Prewarm models when first-request latency matters.
Monitor VRAM, GPU utilization and inference latency.
### 8. Conclusion

The most important optimization is separating build-time dependencies, application dependencies and model artifacts.

A multi-stage Docker build reduces unnecessary production dependencies. BuildKit caching improves rebuild efficiency. Separating model weights from the application image makes deployment and model updates more flexible.

The recommended production architecture is:

CUDA runtime + optimized Python environment + inference application + persistent model storage.

Benchmarking on the target GPU and deployment infrastructure is required before claiming numerical improvements.
