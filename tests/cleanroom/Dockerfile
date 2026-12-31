# A bare machine for testing what a newcomer's agent can do with a public repo link.
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends build-essential cmake git curl ca-certificates python3 python3-venv sudo xz-utils unzip \
 && python3 -m venv /opt/colab && /opt/colab/bin/pip install --no-cache-dir google-colab-cli==0.7.5 && ln -s /opt/colab/bin/colab /usr/local/bin/colab \
 && rm -rf /var/lib/apt/lists/*
RUN useradd -m -u 1000 dev 2>/dev/null || usermod -l dev -d /home/dev -m ubuntu; echo 'dev ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/dev
USER dev
WORKDIR /home/dev
