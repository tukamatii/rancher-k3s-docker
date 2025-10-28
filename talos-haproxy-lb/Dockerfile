FROM gitlab.okbtsp.corp:443/oit/dependency_proxy/containers/alpine:3.22.1

RUN apk add --no-cache \
    haproxy \
    python3 \
    bash

SHELL [ "/bin/bash", "-c" ]

RUN ln -sf python3 /usr/bin/python && \
  echo "⏳ Setting up Python virtual environment..." && \
  python3 -m venv /opt/venv && \
  echo "✅ Python virtual environment created." && \
  source /opt/venv/bin/activate && \
  pip3 install --no-cache-dir PyYAML Jinja2

RUN mkdir -p /app /etc/haproxy /var/lib/haproxy

WORKDIR /app

# Запуск скрипта
ENTRYPOINT ["/bin/bash", "-c", "source /opt/venv/bin/activate && python entrypoint.py"]