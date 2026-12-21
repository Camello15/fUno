# El contexto es la raíz del repo: ahí están el workspace y Cargo.lock.
FROM rust:1.95-slim-bookworm AS build
WORKDIR /app
COPY Cargo.toml Cargo.lock ./
COPY backend backend
RUN cargo build --release --locked -p funo-backend

FROM debian:bookworm-slim
COPY --from=build /app/target/release/funo-backend /usr/local/bin/funo-backend
USER nobody
EXPOSE 8080
CMD ["funo-backend"]
