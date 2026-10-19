FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    HOST=0.0.0.0 \
    PORT=5000 \
    DOWNLOAD_DIR=/downloads \
    SEARCH_SIZE_PER_SOURCE=8 \
    PER_SOURCE_TIMEOUT=35

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates ffmpeg \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY README.md LICENSE MANIFEST.in requirements.txt setup.py ./
COPY musicdl ./musicdl
RUN pip install --no-cache-dir . "flask>=3.0,<4"

COPY examples/claudeai-modern-web-music-player ./web
WORKDIR /app/web

VOLUME ["/downloads"]
EXPOSE 5000

CMD ["python", "app.py"]
