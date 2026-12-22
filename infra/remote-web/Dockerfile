# Build the existing AdminDesk Flutter web controller.
FROM ghcr.io/cirruslabs/flutter:3.24.5 AS build
WORKDIR /workspace
COPY . .
RUN git submodule update --init --recursive
WORKDIR /workspace/flutter
RUN flutter pub get
RUN flutter build web --release --base-href /

FROM nginx:1.27-alpine
COPY infra/remote-web/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /workspace/flutter/build/web/ /usr/share/nginx/html/
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/ || exit 1
