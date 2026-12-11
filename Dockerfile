FROM alpine:3.20

RUN apk add --no-cache \
    bash \
    coreutils \
    git \
    jq \
    tar \
    bats

WORKDIR /root/.awsvm
COPY . /root/.awsvm

ENV _AWSVM_ROOT=/root/.awsvm
ENV PATH="/root/.awsvm/bin:${PATH}"

ENTRYPOINT ["/root/.awsvm/bin/awsvm"]
CMD ["help"]
