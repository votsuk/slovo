//! `slovo-listeners`: lets people hear the English on their own phones.
//!
//! Slovo runs it beside itself, as it runs `llama-server`, and hands it every phrase. It mixes the
//! phrases into one endless sound, serves that with a small web page, and holds the tunnel that
//! makes the page reachable from anywhere. Only the page goes through the tunnel; what Slovo asks
//! for is on another port, which only this computer can reach.
//!
//!     slovo-listeners PORT FOLDER [REPORTS]
//!
//! PORT is the one for Slovo, FOLDER keeps the key of the address, so that it stays the same.
//! REPORTS is a file for tests: the page then writes there how far behind each phone is.

mod code;
mod live;
mod pages;
mod tunnel;

use std::net::{Ipv4Addr, SocketAddr};
use std::sync::Arc;

use tokio::net::TcpListener;
use tokio::sync::watch;

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut words = std::env::args().skip(1);
    let (Some(port), Some(folder)) = (words.next(), words.next()) else {
        return Err("usage: slovo-listeners PORT FOLDER [REPORTS]".into());
    };
    let reports = words.next().map(Into::into);
    let own = TcpListener::bind(at(port.parse()?)).await?;
    let public = TcpListener::bind(at(0)).await?;
    let public_port = public.local_addr()?.port();

    let live = Arc::new(live::Live::new()?);
    let (tell, state) = watch::channel(tunnel::State::Opening);
    tokio::select! {
        done = axum::serve(own, pages::for_slovo(live.clone(), state.clone())) => done?,
        done = axum::serve(public, pages::for_phones(live.clone(), state, reports)) => done?,
        () = live.run() => {}
        () = tunnel::keep_open(folder.into(), public_port, tell) => {}
    }
    Ok(())
}

/// Never the network of the church: phones come through the tunnel.
fn at(port: u16) -> SocketAddr {
    (Ipv4Addr::LOCALHOST, port).into()
}
