# syntax=docker/dockerfile:1

# Stage 1: Install production dependencies into an isolated directory
FROM public.ecr.aws/lambda/python:3.12 AS builder

WORKDIR /build
COPY requirements.txt .

RUN python3 -m pip install --no-cache-dir --upgrade pip && \
    python3 -m pip install --no-cache-dir --no-compile -r requirements.txt --target /build/deps && \
    python3 -c "import pathlib, shutil; [shutil.rmtree(p) for p in pathlib.Path('/build/deps').rglob('__pycache__')]"

# Stage 2: Minimal AWS Lambda Python 3.12 runtime image
FROM public.ecr.aws/lambda/python:3.12

LABEL org.opencontainers.image.title="hello-api" \
      org.opencontainers.image.description="Hello World JSON API microservice on AWS Lambda" \
      org.opencontainers.image.source="https://github.com/pruthivn/Lambda_capstone"

COPY --from=builder /build/deps ${LAMBDA_TASK_ROOT}/
COPY app.py ${LAMBDA_TASK_ROOT}/

RUN python3 -m pip install --no-cache-dir --upgrade pip setuptools wheel && \
    chmod -R a+rX ${LAMBDA_TASK_ROOT}

CMD ["app.lambda_handler"]
