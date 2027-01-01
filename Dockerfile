# FreeLLMAPI v0.16.94 for Render free web service (Opurnota admin assistant).
ARG NODE_IMAGE=node:24.22.2-alpine3.24

FROM ${NODE_IMAGE} AS deps
RUN apk add --no-cache git python3 make g++
WORKDIR /app
RUN git clone --depth 1 --branch v0.16.94 https://github.com/tashfeenahmed/freellmapi.git . \
  && test "$(git rev-parse HEAD)" = "63b66f346e1ad9547f2f664bb3f660917e259292" \
  && rm -rf .git
# Unified /v1 key comes from APP_SECRET (Render disk is wiped on restart).
RUN sed -i "s|  return row.value;|  return process.env.FREEAPI_UNIFIED_API_KEY?.trim() \|\| row.value;|" server/src/db/index.ts \
  && grep -q "FREEAPI_UNIFIED_API_KEY" server/src/db/index.ts
# Pull in the semver-compatible security fixes from npm audit.
RUN npm audit fix --package-lock-only --ignore-scripts || true
RUN npm ci

FROM deps AS build
RUN npm run build

FROM deps AS prod-deps
RUN npm pkg delete devDependencies workspaces \
  && npm pkg set 'workspaces[0]=shared' 'workspaces[1]=server' \
  && npm ci --omit=dev \
  && mkdir -p /app/server/node_modules

FROM ${NODE_IMAGE} AS runtime
RUN apk upgrade --no-cache
WORKDIR /app
ENV NODE_ENV=production
ENV FREELLMAPI_INSTALL_METHOD=docker
COPY --from=prod-deps --chown=node:node /app/package.json /app/package-lock.json ./
COPY --from=prod-deps --chown=node:node /app/node_modules ./node_modules
COPY --from=prod-deps --chown=node:node /app/server/node_modules ./server/node_modules
COPY --from=build --chown=node:node /app/shared ./shared
COPY --from=build --chown=node:node /app/server/package.json ./server/package.json
COPY --from=build --chown=node:node /app/desktop/package.json ./desktop/package.json
COPY --from=build --chown=node:node /app/server/dist ./server/dist
COPY --from=build --chown=node:node /app/client/dist ./client/dist
COPY --chown=node:node start.mjs ./start.mjs
RUN mkdir -p /app/server/data && chown -R node:node /app/server/data
USER node
EXPOSE 10000
CMD ["node", "start.mjs"]
