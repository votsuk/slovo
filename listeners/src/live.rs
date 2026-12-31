//! The one endless sound that every phone hears, and the words that go with it.

use std::collections::VecDeque;
use std::num::NonZeroU32;
use std::sync::Mutex;
use std::time::Duration;

use axum::body::Bytes;
use mp3lame_encoder::{Bitrate, BuildError, Builder, Encoder, Mode, MonoPcm, Quality};
use tokio::sync::{broadcast, watch};
use tokio::time::Instant;

/// What the voices of Slovo make, and MP3 takes as it is.
pub const RATE: u64 = 24_000;
/// At 32 kbit/s every frame has 576 samples in 96 bytes.
const FRAME_BYTES: usize = 96;
/// Five frames, though the encoder hands out one more or less at times. Smaller pieces would cost more in packets than in sound.
const PIECE: usize = 5 * 576;
const PIECE_TIME: Duration = Duration::from_millis(PIECE as u64 * 1000 / RATE);
/// How far a phone may fall behind before it skips ahead: three seconds.
const PATIENCE: usize = 25;
/// What a phone gets at once, so that it begins to play soon.
pub const HEAD_START: usize = 8;

/// A piece of MP3, and which sample of the endless sound it begins with.
#[derive(Clone)]
pub struct Piece {
    pub from: u64,
    pub mp3: Bytes,
}

pub struct Live {
    waiting: Mutex<Waiting>,
    /// The last pieces, for whoever comes next.
    recent: Mutex<VecDeque<Piece>>,
    pieces: broadcast::Sender<Piece>,
    words: watch::Sender<String>,
    encoder: Mutex<Encoder>,
}

impl Live {
    pub fn new() -> Result<Self, BuildError> {
        let encoder = Builder::new()
            .ok_or(BuildError::NoMem)?
            .with_num_channels(1)?
            .with_mode(Mode::Mono)?
            .with_sample_rate(RATE as u32)?
            // By itself it would go down to 22 050, whose frames are not equally long.
            .with_output_sample_rate(NonZeroU32::new(RATE as u32))?
            .with_brate(Bitrate::Kbps32)?
            .with_quality(Quality::Good)?
            .with_to_write_vbr_tag(false)?
            .build()?;
        Ok(Self {
            waiting: Mutex::default(),
            recent: Mutex::default(),
            pieces: broadcast::Sender::new(PATIENCE),
            words: watch::Sender::default(),
            encoder: Mutex::new(encoder),
        })
    }

    /// Plays after everything said before, as the loudspeaker does.
    pub fn say(&self, words: String, samples: Vec<i16>) {
        self.waiting.lock().unwrap().0.push_back(Phrase {
            words: Some(words),
            samples: samples.into(),
        });
    }

    /// The service is over: nobody wants to hear what was still waiting.
    pub fn hush(&self) {
        self.waiting.lock().unwrap().0.clear();
        self.words.send_replace(String::new());
    }

    /// The last pieces and those to come.
    pub fn listen(&self, head_start: usize) -> (Vec<Piece>, broadcast::Receiver<Piece>) {
        let recent = self.recent.lock().unwrap();
        let from = recent.len().saturating_sub(head_start);
        (
            recent.range(from..).cloned().collect(),
            self.pieces.subscribe(),
        )
    }

    /// The words being said now; empty while there is no service.
    pub fn words(&self) -> watch::Receiver<String> {
        self.words.subscribe()
    }

    pub fn listening(&self) -> usize {
        self.pieces.receiver_count()
    }

    /// Where the endless sound is now, in samples.
    pub fn now(&self) -> u64 {
        self.recent
            .lock()
            .unwrap()
            .back()
            .map_or(0, |last| last.from + PIECE as u64)
    }

    /// Makes one piece after the other, exactly as fast as they are heard.
    pub async fn run(&self) {
        let mut due = Instant::now();
        let mut from = 0;
        let mut mp3 = Vec::new();
        loop {
            tokio::time::sleep_until(due).await;
            due = next(due, Instant::now());
            let mut sound = [0; PIECE];
            if let Some(words) = self.waiting.lock().unwrap().fill(&mut sound) {
                self.words.send_replace(words);
            }
            mp3.reserve(mp3lame_encoder::max_required_buffer_size(PIECE));
            // It fails only for a wrong buffer or no memory, and then this piece is left out.
            let _ = self
                .encoder
                .lock()
                .unwrap()
                .encode_to_vec(MonoPcm(&sound), &mut mp3);
            // Only whole frames, so that a phone can begin or skip at any piece.
            let whole = mp3.len() - mp3.len() % FRAME_BYTES;
            let piece = Piece {
                from,
                mp3: mp3.drain(..whole).collect(),
            };
            from += PIECE as u64;
            let mut recent = self.recent.lock().unwrap();
            if recent.len() == PATIENCE {
                recent.pop_front();
            }
            recent.push_back(piece.clone());
            let _ = self.pieces.send(piece);
        }
    }
}

/// When the piece after `due` is due. After a longer pause, as when the computer slept, nothing is
/// made up for: the phones would only fall behind.
fn next(due: Instant, now: Instant) -> Instant {
    if now.duration_since(due) > Duration::from_secs(1) {
        now + PIECE_TIME
    } else {
        due + PIECE_TIME
    }
}

struct Phrase {
    /// Until they were shown.
    words: Option<String>,
    samples: VecDeque<i16>,
}

/// The phrases that are not finished yet.
#[derive(Default)]
struct Waiting(VecDeque<Phrase>);

impl Waiting {
    /// Puts what comes next into `sound`, which is silent, and returns the words that begin there.
    fn fill(&mut self, sound: &mut [i16]) -> Option<String> {
        let mut words = None;
        let mut at = 0;
        while at < sound.len()
            && let Some(phrase) = self.0.front_mut()
        {
            words = phrase.words.take().or(words);
            let some = phrase.samples.len().min(sound.len() - at);
            for (to, sample) in sound[at..].iter_mut().zip(phrase.samples.drain(..some)) {
                *to = sample;
            }
            at += some;
            if phrase.samples.is_empty() {
                self.0.pop_front();
            }
        }
        words
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn phrases_follow_each_other_and_then_comes_silence() {
        let live = Live::new().unwrap();
        live.say("one".into(), vec![1; 3]);
        live.say("two".into(), vec![2; 3]);
        let mut waiting = live.waiting.lock().unwrap();
        let mut take = || {
            let mut sound = [0; 2];
            (waiting.fill(&mut sound), sound)
        };
        assert_eq!(take(), (Some("one".into()), [1, 1]));
        assert_eq!(take(), (Some("two".into()), [1, 2]));
        assert_eq!(take(), (None, [2, 2]));
        assert_eq!(take(), (None, [0, 0]));
    }

    #[test]
    fn nothing_is_said_after_the_end() {
        let live = Live::new().unwrap();
        live.say("one".into(), vec![1; 3]);
        live.words.send_replace("one".into());
        live.hush();
        let mut sound = [0; 2];
        assert_eq!(live.waiting.lock().unwrap().fill(&mut sound), None);
        assert_eq!((sound, live.words().borrow().as_str()), ([0, 0], ""));
    }

    #[test]
    fn a_late_piece_is_made_up_for_but_a_sleep_is_not() {
        let due = Instant::now();
        assert_eq!(
            next(due, due + Duration::from_millis(300)),
            due + PIECE_TIME
        );
        let woken = due + Duration::from_secs(60);
        assert_eq!(next(due, woken), woken + PIECE_TIME);
    }

    #[tokio::test(start_paused = true)]
    async fn the_sound_is_whole_frames_that_begin_anywhere() {
        let live = Live::new().unwrap();
        let noise = (0..9 * RATE as i64).map(|i| (i * i * 7919 % 20011 - 10005) as i16);
        live.say("noise".into(), noise.collect());
        let _ = tokio::time::timeout(Duration::from_secs(10), live.run()).await;
        let (recent, _) = live.listen(PATIENCE);
        assert_eq!(recent.len(), PATIENCE);
        for piece in &recent {
            for frame in piece.mp3.chunks(FRAME_BYTES) {
                assert_eq!(frame[..2], [0xff, 0xf3]);
            }
        }
        let bytes: usize = recent.iter().map(|piece| piece.mp3.len()).sum();
        assert!(bytes.abs_diff(PATIENCE * 5 * FRAME_BYTES) <= 5 * FRAME_BYTES);
        assert_eq!(live.now(), recent[PATIENCE - 1].from + PIECE as u64);
    }

    #[tokio::test(start_paused = true)]
    async fn a_phone_that_stops_reading_skips_ahead() {
        let live = Live::new().unwrap();
        let (_, mut pieces) = live.listen(0);
        let _ = tokio::time::timeout(Duration::from_secs(60), live.run()).await;
        assert!(matches!(
            pieces.try_recv(),
            Err(broadcast::error::TryRecvError::Lagged(_))
        ));
        let behind = live.now() - pieces.try_recv().unwrap().from;
        // The channel rounds its size up to a power of two.
        assert!(behind <= 5 * RATE, "{behind} samples behind");
    }
}
