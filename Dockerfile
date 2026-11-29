FROM node:26-slim AS base
ENV PNPM_HOME="/pnpm"
ENV PATH="$PNPM_HOME:$PATH"
RUN npm i -g pnpm

FROM base AS runtime-base
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update && \
    apt-get install -y --no-install-recommends \
        curl \
        libnss3 \
        libatk1.0-0 \
        libatk-bridge2.0-0 \
        libcups2 \
        libxcomposite1 \
        libxdamage1 \
        libxrandr2 \
        libxss1 \
        libasound2 \
        libpangocairo-1.0-0 \
        libgtk-3-0 \
        ffmpeg \
        python3 \
        pipx && \
    pipx install yt-dlp && \
    rm -rf /var/lib/apt/lists/*
ENV PATH="/root/.local/bin:$PATH"

FROM base AS builder
WORKDIR /app
ARG APP_NAME
RUN npm i -g turbo
COPY . .
RUN turbo prune --scope=$APP_NAME --docker

# ---------- Install + build ----------
FROM base AS installer
WORKDIR /app
ARG APP_NAME
ENV YOUTUBE_DL_SKIP_DOWNLOAD=true
ENV YOUTUBE_DL_SKIP_PYTHON_CHECK=1

COPY --from=builder /app/tsconfig.json .
COPY --from=builder /app/out/json/ .
COPY --from=builder /app/out/pnpm-lock.yaml ./pnpm-lock.yaml

RUN --mount=type=cache,id=pnpm,target=/pnpm/store \
    pnpm install --frozen-lockfile

COPY --from=builder /app/out/full/ .
RUN pnpm build --filter=$APP_NAME...

# ---------- Final image ----------
FROM runtime-base AS runner
WORKDIR /app
ENV NODE_ENV=production
COPY --from=installer /app .

CMD ["pnpm", "start"]
