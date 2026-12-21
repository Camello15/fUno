use axum::{
    Json,
    extract::rejection::{JsonRejection, QueryRejection},
    http::StatusCode,
    response::{IntoResponse, Response},
};
use serde_json::json;

use crate::business::DomainError;

pub struct ApiError {
    status: StatusCode,
    code: &'static str,
    message: String,
}

/// Código estable para el cliente; el texto puede cambiar, esto no.
pub fn code(error: &DomainError) -> &'static str {
    match error {
        DomainError::LapTooFast { .. } => "lap_too_fast",
        DomainError::UnknownDriver => "unknown_driver",
        DomainError::UnknownTrack => "unknown_track",
        DomainError::IdConflict => "id_conflict",
        DomainError::InvalidBatchSize { .. } => "invalid_batch_size",
        DomainError::Repository(_) => "internal",
    }
}

impl From<DomainError> for ApiError {
    fn from(error: DomainError) -> Self {
        let status = match &error {
            DomainError::IdConflict => StatusCode::CONFLICT,
            DomainError::Repository(cause) => {
                // El detalle va al log; al cliente no se le cuenta cómo es la base.
                eprintln!("error de almacenamiento: {cause}");
                StatusCode::INTERNAL_SERVER_ERROR
            }
            _ => StatusCode::UNPROCESSABLE_ENTITY,
        };
        ApiError {
            status,
            code: code(&error),
            message: error.to_string(),
        }
    }
}

impl From<JsonRejection> for ApiError {
    fn from(rejection: JsonRejection) -> Self {
        ApiError {
            status: rejection.status(),
            code: "invalid_body",
            message: rejection.body_text(),
        }
    }
}

impl From<QueryRejection> for ApiError {
    fn from(rejection: QueryRejection) -> Self {
        ApiError {
            status: rejection.status(),
            code: "invalid_query",
            message: rejection.body_text(),
        }
    }
}

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        let body = json!({ "error": { "code": self.code, "message": self.message } });
        (self.status, Json(body)).into_response()
    }
}
