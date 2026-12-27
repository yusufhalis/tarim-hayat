# TarımHayat sitesi: uygulama + SEO geçidi. Kullanım: seo_gateway/README.md (depo kökünden derlenir).
# Yazıldığı bilgisayarda Docker yoktu; bu dosya henüz denenmedi.

FROM debian:bookworm-slim AS build
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils
# Depoda kullanılan sürüm (flutter --version).
ARG FLUTTER_VERSION=3.47.8
RUN git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git /flutter
ENV PATH="/flutter/bin:$PATH"
RUN flutter precache --web
WORKDIR /src
COPY . .
RUN flutter pub get --enforce-lockfile
# Herkese açık bağlantı ayarları; config/uretim.json yoksa derleme değişkenlerinden yazılır.
ARG SUPABASE_URL
ARG SUPABASE_KEY
RUN [ -z "$SUPABASE_URL" ] || printf '{"SUPABASE_URL": "%s", "SUPABASE_KEY": "%s"}\n' "$SUPABASE_URL" "$SUPABASE_KEY" > apps/web/config/uretim.json
RUN cd apps/web && flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/uretim.json
RUN mkdir /out && dart compile exe seo_gateway/bin/server.dart -o /out/server

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*
COPY --from=build /out/server /app/server
COPY --from=build /src/apps/web/build/web /app/web
COPY --from=build /src/apps/web/config/uretim.json /app/ayar.json
ENV HOST=0.0.0.0 WEB_ROOT=/app/web
EXPOSE 8080
USER nobody
ENTRYPOINT ["/app/server", "--config=/app/ayar.json"]
