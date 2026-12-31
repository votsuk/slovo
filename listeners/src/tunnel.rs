//! Keeps the page reachable from anywhere through OpenTunnel, whose servers see only encrypted data.

use std::path::PathBuf;
use std::time::Duration;

use opentunnel::{Client, ClientOptions, Storage};
use serde::Serialize;
use tokio::sync::watch;

/// The name of the key in the folder, and the first part of the address.
const NAME: &str = "slovo";
const TRY_AGAIN: Duration = Duration::from_secs(10);

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(tag = "state", rename_all = "lowercase")]
pub enum State {
    /// The first time there is no address yet, and getting one takes a minute.
    Opening,
    Open {
        address: String,
    },
    /// Nobody can listen now. It is tried again without being asked.
    Trouble {
        reason: String,
    },
}

/// Never ends.
pub async fn keep_open(folder: PathBuf, port: u16, tell: watch::Sender<State>) {
    let client = Client::new(ClientOptions {
        storage: Some(Storage::at(folder)),
        ..ClientOptions::default()
    });
    loop {
        let Err(error) = open(&client, port, &tell).await;
        tell.send_replace(State::Trouble {
            reason: error.to_string(),
        });
        tokio::time::sleep(TRY_AGAIN).await;
    }
}

/// Ends only when OpenTunnel itself gives up; a lost connection it brings back.
async fn open(
    client: &Client,
    port: u16,
    tell: &watch::Sender<State>,
) -> opentunnel::Result<std::convert::Infallible> {
    let identity = client.ensure(NAME).await?;
    let address = format!("https://{NAME}.{}", identity.hostname);
    let mut tunnel = client.connect(
        NAME,
        [(
            NAME.to_string(),
            format!("127.0.0.1:{port}").as_str().into(),
        )]
        .into(),
    )?;
    let mut status = tunnel.status_watch();
    let mirror = async {
        loop {
            let now = status.borrow_and_update().clone();
            if let Some(state) = state_of(now.state, &address, now.last_error) {
                tell.send_replace(state);
            }
            if status.changed().await.is_err() {
                std::future::pending::<()>().await;
            }
        }
    };
    tokio::select! {
        done = tunnel.wait() => {
            done?;
            Err(opentunnel::Error::Bridge("the tunnel closed".into()))
        }
        () = mirror => unreachable!(),
    }
}

/// Nothing when it only goes on trying, or the end tells more.
fn state_of(state: opentunnel::State, address: &str, error: Option<String>) -> Option<State> {
    match state {
        opentunnel::State::Connected => Some(State::Open {
            address: address.into(),
        }),
        opentunnel::State::Reconnecting => Some(State::Trouble {
            reason: error.unwrap_or_else(|| "the connection was lost".into()),
        }),
        opentunnel::State::Connecting
        | opentunnel::State::WaitingRoutes
        | opentunnel::State::Stopped => None,
    }
}
