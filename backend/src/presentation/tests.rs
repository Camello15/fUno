//! Prueban la traducción a HTTP con el repositorio en memoria.

use std::sync::Arc;

use axum::{
    Router,
    body::Body,
    http::{Request, StatusCode},
};
use http_body_util::BodyExt;
use serde_json::{Value, json};
use tower::ServiceExt;

use crate::business::{RaceService, memory::InMemoryRaceRepository};

fn app() -> Router {
    super::router(RaceService::new(Arc::new(InMemoryRaceRepository::new())))
}

fn lap(id: u8, lap_ms: i64) -> Value {
    json!({
        "id": format!("00000000-0000-4000-8000-0000000000{id:02}"),
        "driver_id": "drv-01",
        "track_id": "trk-costa",
        "lap_ms": lap_ms,
        "recorded_at": "2026-01-01T12:00:00Z"
    })
}

async fn send(app: &Router, request: Request<Body>) -> (StatusCode, Value) {
    let response = app.clone().oneshot(request).await.unwrap();
    let status = response.status();
    let bytes = response.into_body().collect().await.unwrap().to_bytes();
    (status, serde_json::from_slice(&bytes).unwrap())
}

async fn post(app: &Router, uri: &str, body: Value) -> (StatusCode, Value) {
    let request = Request::post(uri)
        .header("content-type", "application/json")
        .body(Body::from(body.to_string()))
        .unwrap();
    send(app, request).await
}

async fn get(app: &Router, uri: &str) -> (StatusCode, Value) {
    send(app, Request::get(uri).body(Body::empty()).unwrap()).await
}

#[tokio::test]
async fn laps_maps_each_case_to_its_status() {
    let app = app();
    let cases = [
        (lap(1, 70_000), StatusCode::CREATED),
        (lap(1, 70_000), StatusCode::OK),
        (lap(1, 71_000), StatusCode::CONFLICT),
        (lap(2, 40_000), StatusCode::UNPROCESSABLE_ENTITY),
    ];
    for (body, expected) in cases {
        assert_eq!(post(&app, "/laps", body).await.0, expected);
    }
}

#[tokio::test]
async fn batch_returns_one_result_per_lap() {
    let laps = [lap(1, 70_000), lap(1, 70_000), lap(2, 5)];
    let (status, body) = post(&app(), "/sync/batch", json!({ "laps": laps })).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(body["results"][0]["status"], "accepted");
    assert_eq!(body["results"][1]["status"], "duplicate");
    assert_eq!(body["results"][2]["status"], "rejected");
    assert_eq!(body["results"][2]["reason"], "lap_too_fast");
}

#[tokio::test]
async fn leaderboard_cursor_round_trips() {
    let app = app();
    post(&app, "/laps", lap(1, 70_000)).await;
    let (status, body) = get(&app, "/leaderboard?track_id=trk-costa").await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(body["entries"][0]["points"], 25);

    let cursor = body["server_time"].as_str().unwrap();
    let uri = format!("/leaderboard?track_id=trk-andes&updated_after={cursor}");
    let (status, body) = get(&app, &uri).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(body["changed"], false);
}

#[tokio::test]
async fn malformed_requests_use_the_error_format() {
    let app = app();
    let (status, body) = post(&app, "/laps", json!({ "id": "x" })).await;
    assert!(status.is_client_error());
    assert_eq!(body["error"]["code"], "invalid_body");
    let (status, body) = get(&app, "/leaderboard").await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    assert_eq!(body["error"]["code"], "invalid_query");
}
