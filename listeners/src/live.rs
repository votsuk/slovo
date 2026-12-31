//! The one endless sound that every phone hears, and the words that go with it.

use std::collections::VecDeque;
use std::num::NonZeroU32;
use std::sync::Mutex;
use std::time::{Duration, SystemTime};

use axum::body::Bytes;
use mp3lame_encoder::{Bitrate, BuildError, Builder, Encoder, Mode, MonoPcm, Quality};
use serde::Serialize;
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
/// How many phrases can still be read: about three hours.
const LINES: usize = 2000;

/// A piece of MP3, and which sample of the endless sound it begins with.
#[derive(Clone)]
pub struct Piece {
    pub from: u64,
    pub mp3: Bytes,
}

pub struct Live {
    speech: Mutex<Speech>,
    /// The last pieces, for whoever comes next.
    recent: Mutex<VecDeque<Piece>>,
    pieces: broadcast::Sender<Piece>,
    /// Told whenever there is a new line.
    news: watch::Sender<()>,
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
            speech: Mutex::new(Speech::new()),
            recent: Mutex::default(),
            pieces: broadcast::Sender::new(PATIENCE),
            news: watch::Sender::default(),
            encoder: Mutex::new(encoder),
        })
    }

    /// Plays after everything said before, as the loudspeaker does.
    pub fn say(&self, words: String, samples: Vec<i16>) {
        self.speech.lock().unwrap().say(words, samples);
        self.news.send_replace(());
    }

    /// The service is over: nobody wants to hear what was still waiting.
    pub fn hush(&self) {
        self.speech.lock().unwrap().hush();
        self.news.send_replace(());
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

    /// The lines after the one called `after`, with times as they are now, and what the last is called.
    pub fn lines(&self, after: u64) -> Option<(u64, Vec<Line>)> {
        self.speech.lock().unwrap().lines(after)
    }

    pub fn news(&self) -> watch::Receiver<()> {
        self.news.subscribe()
    }

    pub fn listening(&self) -> usize {
        self.pieces.receiver_count()
    }

    /// Where the endless sound is now, in samples.
    pub fn now(&self) -> u64 {
        self.speech.lock().unwrap().made
    }

    /// Makes one piece after the other, exactly as fast as they are heard.
    pub async fn run(&self) {
        let mut due = Instant::now();
        let mut mp3 = Vec::new();
        loop {
            tokio::time::sleep_until(due).await;
            due = next(due, Instant::now());
            let mut sound = [0; PIECE];
            let from = self.speech.lock().unwrap().fill(&mut sound);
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

/// A phrase to read, or the end of the service, which has no words: what comes after it was never said.
#[derive(Serialize, Debug, PartialEq)]
pub struct Line {
    pub words: String,
    /// In seconds from now. Less than zero when it has begun.
    pub begins: f64,
    pub lasts: f64,
}

/// What is said, on the clock of the endless sound.
struct Speech {
    /// Not in a piece yet.
    waiting: VecDeque<i16>,
    /// How many samples are in pieces.
    made: u64,
    /// What each line is called, its words, the sample it begins with and how many it has.
    lines: VecDeque<(u64, String, u64, u64)>,
    next: u64,
}

impl Speech {
    fn new() -> Self {
        let since = SystemTime::UNIX_EPOCH.elapsed().unwrap_or_default();
        Self {
            waiting: VecDeque::new(),
            made: 0,
            lines: VecDeque::new(),
            // Higher than before a restart, so that a page that was open all the time misses nothing.
            next: since.as_millis() as u64,
        }
    }

    fn say(&mut self, words: String, samples: Vec<i16>) {
        let from = self.made + self.waiting.len() as u64;
        if !words.is_empty() {
            self.add(words, from, samples.len() as u64);
        }
        self.waiting.extend(samples);
    }

    fn hush(&mut self) {
        self.waiting.clear();
        self.lines.retain(|(_, _, from, _)| *from < self.made);
        self.add(String::new(), self.made, 0);
    }

    fn add(&mut self, words: String, from: u64, samples: u64) {
        if self.lines.len() == LINES {
            self.lines.pop_front();
        }
        self.lines.push_back((self.next, words, from, samples));
        self.next += 1;
    }

    fn lines(&self, after: u64) -> Option<(u64, Vec<Line>)> {
        let seconds = |samples: f64| (samples / RATE as f64 * 100.0).round() / 100.0;
        let new = self.lines.iter().filter(|(name, ..)| *name > after);
        let lines: Vec<_> = new
            .map(|(_, words, from, samples)| Line {
                words: words.clone(),
                begins: seconds(*from as f64 - self.made as f64),
                lasts: seconds(*samples as f64),
            })
            .collect();
        (!lines.is_empty()).then(|| (self.next - 1, lines))
    }

    /// Puts what comes next into `sound`, which is silent, and returns which sample that begins with.
    fn fill(&mut self, sound: &mut [i16]) -> u64 {
        let some = self.waiting.len().min(sound.len());
        for (to, sample) in sound.iter_mut().zip(self.waiting.drain(..some)) {
            *to = sample;
        }
        self.made += sound.len() as u64;
        self.made - sound.len() as u64
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn line(words: &str, begins: f64, lasts: f64) -> Line {
        Line {
            words: words.into(),
            begins,
            lasts,
        }
    }

    #[test]
    fn phrases_follow_each_other_and_then_comes_silence() {
        let mut speech = Speech::new();
        speech.say("one".into(), vec![1; 3]);
        speech.say("two".into(), vec![2; 3]);
        let mut take = || {
            let mut sound = [0; 2];
            (speech.fill(&mut sound), sound)
        };
        assert_eq!(take(), (0, [1, 1]));
        assert_eq!(take(), (2, [1, 2]));
        assert_eq!(take(), (4, [2, 2]));
        assert_eq!(take(), (6, [0, 0]));
    }

    #[test]
    fn a_line_says_when_its_sound_begins_and_can_be_read_later() {
        let second = RATE as usize;
        let mut speech = Speech::new();
        let before = speech.next - 1;
        assert_eq!(speech.lines(0), None);
        speech.say("one".into(), vec![1; 2 * second]);
        speech.say("two".into(), vec![2; second]);
        let both = vec![line("one", 0.0, 2.0), line("two", 2.0, 1.0)];
        assert_eq!(speech.lines(before), Some((before + 2, both)));
        speech.fill(&mut vec![0; 5 * second]);
        speech.say("three".into(), vec![3; second]);
        let late = vec![line("two", -3.0, 1.0), line("three", 0.0, 1.0)];
        assert_eq!(speech.lines(before + 1), Some((before + 3, late)));
        assert_eq!(speech.lines(before + 3), None);
    }

    #[test]
    fn nothing_is_said_after_the_end_but_the_words_before_it_stay() {
        let mut speech = Speech::new();
        speech.say("one".into(), vec![1; 3]);
        speech.say("two".into(), vec![2; 3]);
        speech.fill(&mut [0; 2]);
        speech.hush();
        let mut sound = [0; 2];
        speech.fill(&mut sound);
        assert_eq!(sound, [0, 0]);
        let (_, lines) = speech.lines(0).unwrap();
        let words: Vec<_> = lines.iter().map(|line| line.words.as_str()).collect();
        assert_eq!(words, ["one", ""]);
    }

    #[test]
    fn only_the_oldest_lines_are_forgotten() {
        let mut speech = Speech::new();
        for i in 0..LINES + 5 {
            speech.say(i.to_string(), vec![]);
        }
        let (_, lines) = speech.lines(0).unwrap();
        assert_eq!((lines.len(), lines[0].words.as_str()), (LINES, "5"));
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
