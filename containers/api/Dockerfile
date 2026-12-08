# Ruby 3.2 = bản Ruby nhúng trong SketchUp 2024–2026, để test lõi đúng môi trường.
FROM ruby:3.2-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential \
      libpq-dev \
      postgresql-client \
      zip \
      git \
    && rm -rf /var/lib/apt/lists/*

ENV BUNDLE_PATH=/bundle \
    BUNDLE_JOBS=4 \
    LANG=C.UTF-8

# Code được mount từ máy thật vào /app (xem docker-compose.yml), không COPY vào image.
WORKDIR /app/server

EXPOSE 4567
