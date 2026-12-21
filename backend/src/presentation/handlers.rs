use axum::{
    Json,
    extract::{
        Query, State,
        rejection::{JsonRejection, QueryRejection},
    },
    http::StatusCode,
};

use super::{
    dto::{
        BatchRequest, BatchResponse, LapRequest, LapResult, LeaderboardQuery, LeaderboardResponse,
    },
    error::{ApiError, code},
};
use crate::business::{RaceService, Registration};

fn status_text(registration: Registration) -> &'static str {
    match registration {
        Registration::Accepted => "accepted",
        Registration::Duplicate => "duplicate",
    }
}

pub async fn create_lap(
    State(service): State<RaceService>,
    body: Result<Json<LapRequest>, JsonRejection>,
) -> Result<(StatusCode, Json<LapResult>), ApiError> {
    let Json(request) = body?;
    let id = request.id();
    let registration = service.register_lap(request.into()).await?;
    let status = match registration {
        Registration::Accepted => StatusCode::CREATED,
        Registration::Duplicate => StatusCode::OK,
    };
    let result = LapResult {
        id,
        status: status_text(registration),
        reason: None,
    };
    Ok((status, Json(result)))
}

pub async fn sync_batch(
    State(service): State<RaceService>,
    body: Result<Json<BatchRequest>, JsonRejection>,
) -> Result<Json<BatchResponse>, ApiError> {
    let Json(request) = body?;
    let ids: Vec<_> = request.laps.iter().map(LapRequest::id).collect();
    let laps = request.laps.into_iter().map(Into::into).collect();
    let outcomes = service.register_batch(laps).await?;
    let results = ids
        .into_iter()
        .zip(outcomes)
        .map(|(id, outcome)| match outcome {
            Ok(registration) => LapResult {
                id,
                status: status_text(registration),
                reason: None,
            },
            Err(error) => LapResult {
                id,
                status: "rejected",
                reason: Some(code(&error)),
            },
        })
        .collect();
    Ok(Json(BatchResponse { results }))
}

pub async fn leaderboard(
    State(service): State<RaceService>,
    query: Result<Query<LeaderboardQuery>, QueryRejection>,
) -> Result<Json<LeaderboardResponse>, ApiError> {
    let Query(query) = query?;
    let board = service
        .leaderboard(&query.track_id, query.updated_after)
        .await?;
    Ok(Json(board.into()))
}
