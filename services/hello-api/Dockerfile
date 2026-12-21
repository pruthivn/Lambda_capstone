# syntax=docker/dockerfile:1

# Stage 1: Install production dependencies into an isolated directory
FROM public.ecr.aws/lambda/python:3.12 AS builder

WORKDIR /build
COPY requirements.txt .

RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir -r requirements.txt --target /build/deps && \
    find /build/deps -type d -name "__pycache__" -prune -exec rm -rf {} + && \
    find /build/deps -type f -name "*.pyc" -delete

# Stage 2: Minimal AWS Lambda Python 3.12 runtime image
FROM public.ecr.aws/lambda/python:3.12

LABEL org.opencontainers.image.title="hello-api" \
      org.opencontainers.image.description="Hello World JSON API microservice on AWS Lambda" \
      org.opencontainers.image.source="https://github.com/example/lambda-capstone"

COPY --from=builder /build/deps ${LAMBDA_TASK_ROOT}/
COPY app.py ${LAMBDA_TASK_ROOT}/

RUN chmod -R a+rX ${LAMBDA_TASK_ROOT}

CMD ["app.lambda_handler"]
