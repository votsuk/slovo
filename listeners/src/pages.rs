//! What the two ports answer.

use std::collections::HashMap;
use std::convert::Infallible;
use std::io::Write;
use std::path::PathBuf;
use std::sync::{Arc, Mutex};

use axum::body::Body;
use axum::extract::{DefaultBodyLimit, Query, State};
use axum::http::{HeaderMap, StatusCode, header};
use axum::response::sse::{Event, KeepAlive, Sse};
use axum::response::{Html, IntoResponse};
use axum::routing::{get, post};
use axum::{Json, Router};
use base64::Engine;
use futures_util::{Stream, StreamExt, stream};
use serde::Deserialize;
use serde_json::{Value, json};
use tokio::sync::{broadcast, watch};

use crate::live::{HEAD_START, Live, RATE};
use crate::{code, tunnel};

const FONT: &[u8] = include_bytes!("../../site/public/fonts/openmono-kinky-latin-400-normal.woff2");

/// For Slovo alone. Everything is a POST with JSON, which no web page may send here.
pub fn for_slovo(live: Arc<Live>, state: watch::Receiver<tunnel::State>) -> Router {
    Router::new()
        .route("/health", get(StatusCode::OK))
        .route("/say", post(say))
        .route(
            "/hush",
            post(async |State(live): State<Arc<Live>>, Json(_): Json<Value>| live.hush()),
        )
        .route(
            "/state",
            post(
                async move |State(live): State<Arc<Live>>, Json(_): Json<Value>| {
                    let state = state.borrow().clone();
                    let mut now = json!(state);
                    if let tunnel::State::Open { address } = state {
                        now["code"] = json!(code::rows(&address));
                    }
                    now["listening"] = json!(live.listening());
                    Json(now)
                },
            ),
        )
        // The longest phrase is far below a minute, which is 4 MB.
        .layer(DefaultBodyLimit::max(8 << 20))
        .with_state(live)
}

#[derive(Deserialize)]
struct Phrase {
    words: String,
    /// 24 kHz mono, 16 bits little-endian, in base64.
    sound: String,
}

async fn say(State(live): State<Arc<Live>>, Json(phrase): Json<Phrase>) -> StatusCode {
    let Ok(bytes) = base64::prelude::BASE64_STANDARD.decode(phrase.sound) else {
        return StatusCode::BAD_REQUEST;
    };
    live.say(
        phrase.words,
        bytes
            .as_chunks()
            .0
            .iter()
            .map(|two| i16::from_le_bytes(*two))
            .collect(),
    );
    StatusCode::NO_CONTENT
}

/// For everyone who has the address.
pub fn for_phones(
    live: Arc<Live>,
    state: watch::Receiver<tunnel::State>,
    reports: Option<PathBuf>,
) -> Router {
    let phones = Router::new()
        .route(
            "/",
            get((
                [(header::CACHE_CONTROL, "no-store")],
                Html(include_str!("page.html")),
            )),
        )
        .route(
            "/font.woff2",
            get((
                [
                    (header::CONTENT_TYPE, "font/woff2"),
                    (header::CACHE_CONTROL, "max-age=31536000"),
                ],
                FONT,
            )),
        )
        .route("/words", get(words))
        .route(
            "/poster",
            get(async move || match &*state.borrow() {
                tunnel::State::Open { address } => Ok(Html(code::poster(address))),
                _ => Err(StatusCode::SERVICE_UNAVAILABLE),
            }),
        );
    let trial = reports.map(|file| {
        Arc::new(Trial {
            file,
            begun: Mutex::default(),
        })
    });
    let phones = if let Some(trial) = trial.clone() {
        phones.route(
            "/report",
            post(
                async move |State(live): State<Arc<Live>>, Json(report): Json<Value>| {
                    trial.note(&live, report)
                },
            ),
        )
    } else {
        phones
    };
    phones
        .route(
            "/sound",
            get(
                async move |State(live): State<Arc<Live>>, Query(asked): Query<Asked>| {
                    sound(&live, &asked, trial.as_deref())
                },
            ),
        )
        .with_state(live)
}

/// Only read in a trial.
#[derive(Deserialize)]
struct Asked {
    id: Option<String>,
}

fn sound(live: &Live, asked: &Asked, trial: Option<&Trial>) -> impl IntoResponse + use<> {
    let (recent, pieces) = live.listen(HEAD_START);
    if let (Some(trial), Some(id)) = (trial, &asked.id) {
        let from = recent.first().map_or(live.now(), |first| first.from);
        trial.begun.lock().unwrap().insert(id.clone(), from);
    }
    let to_come = stream::unfold(pieces, async |mut pieces| {
        loop {
            match pieces.recv().await {
                Ok(piece) => return Some((piece, pieces)),
                Err(broadcast::error::RecvError::Lagged(_)) => {}
                Err(broadcast::error::RecvError::Closed) => return None,
            }
        }
    });
    let all = stream::iter(recent)
        .chain(to_come)
        .map(|piece| Ok::<_, Infallible>(piece.mp3));
    (
        [
            (header::CONTENT_TYPE, "audio/mpeg"),
            (header::CACHE_CONTROL, "no-store"),
        ],
        Body::from_stream(all),
    )
}

#[derive(Deserialize)]
struct Read {
    /// The last line that the page has.
    #[serde(default)]
    after: u64,
}

/// All that was said, and then every new line. A browser that connects again by itself names the last
/// line in a header.
async fn words(
    State(live): State<Arc<Live>>,
    Query(read): Query<Read>,
    headers: HeaderMap,
) -> Sse<impl Stream<Item = Result<Event, Infallible>>> {
    let last = headers.get("last-event-id");
    let last = last.and_then(|last| last.to_str().ok()?.parse().ok());
    let mut news = live.news();
    news.mark_changed();
    let from = (live, news, last.unwrap_or(read.after));
    let all = stream::unfold(from, async |(live, mut news, after)| {
        loop {
            news.changed().await.ok()?;
            if let Some((last, lines)) = live.lines(after) {
                let event = Event::default().id(last.to_string());
                let event = event.data(json!(lines).to_string());
                return Some((Ok(event), (live, news, last)));
            }
        }
    });
    Sse::new(all).keep_alive(KeepAlive::default())
}

/// How far behind each phone is, measured only in trials.
struct Trial {
    file: PathBuf,
    /// The sample that each phone began with.
    begun: Mutex<HashMap<String, u64>>,
}

impl Trial {
    fn note(&self, live: &Live, mut report: Value) -> StatusCode {
        let begun = report["id"]
            .as_str()
            .and_then(|id| self.begun.lock().unwrap().get(id).copied());
        if let (Some(begun), Some(at)) = (begun, report["at"].as_f64()) {
            let behind = live.now() as f64 - begun as f64 - at * RATE as f64;
            report["behind"] = json!((behind / RATE as f64 * 100.0).round() / 100.0);
        }
        let since = std::time::SystemTime::UNIX_EPOCH
            .elapsed()
            .unwrap_or_default();
        report["time"] = json!(since.as_secs());
        let written = std::fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(&self.file)
            .and_then(|mut file| writeln!(file, "{report}"));
        if written.is_ok() {
            StatusCode::NO_CONTENT
        } else {
            StatusCode::INTERNAL_SERVER_ERROR
        }
    }
}
