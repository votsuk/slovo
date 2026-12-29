// Plays the sample and shows each word when it is heard. Without scripts the page shows every word
// and the browser's own player.
const lanes = document.querySelector(".lanes");
const audio = lanes.querySelector("audio");
const play = lanes.querySelector(".play");
const again = lanes.querySelector(".again");
const hint = lanes.querySelector(".hint");
const clock = lanes.querySelector(".clock");
const label = play.querySelector("span");
const words = [...lanes.querySelectorAll("[data-at]")].map((el) => ({ el, at: Number(el.dataset.at) }));
const total = Number(lanes.style.getPropertyValue("--total"));
const stamp = (ms) => `0:${String(Math.floor(ms / 1000)).padStart(2, "0")}`;
let frame = 0;

// Shows where the sample is, and keeps doing so while it plays. If it can't be played, everything is
// shown, as at the end.
function show() {
  const ms = audio.hidden ? audio.currentTime * 1000 : total;
  const playing = !audio.paused;
  const begun = playing || ms > 0;
  // Before the first press there is nothing to restart, and an arrow points at Play instead.
  again.hidden = !audio.hidden || !begun;
  hint.hidden = begun;
  lanes.classList.toggle("playing", playing);
  lanes.style.setProperty("--t", ms);
  for (const w of words) w.el.classList.toggle("on", ms >= w.at);
  label.textContent = playing ? "Pause" : "Play";
  clock.textContent = `${stamp(ms)} / ${stamp(total)}`;
  cancelAnimationFrame(frame);
  if (playing) frame = requestAnimationFrame(show);
}

function own(on) {
  audio.controls = !on;
  audio.hidden = on;
  for (const el of [play, clock]) el.hidden = !on;
  show();
}

// The click of the two buttons. It is ready before the first press, but browsers let a page make a
// sound only once something is pressed. Without it the buttons are silent and still work.
let click;
let speakers;
fetch("/sounds/click.wav")
  .then((file) => file.arrayBuffer())
  .then((bytes) => new OfflineAudioContext(1, 1, 48000).decodeAudioData(bytes))
  .then((sound) => (click = sound))
  .catch(() => {});

function press() {
  if (!click) return;
  speakers ??= new AudioContext();
  speakers.resume();
  const source = new AudioBufferSourceNode(speakers, { buffer: click });
  source.connect(speakers.destination);
  source.start();
}

const start = () => audio.play().catch(show);

for (const button of [play, again]) button.addEventListener("click", press);
play.addEventListener("click", () => (audio.paused ? start() : audio.pause()));
again.addEventListener("click", () => {
  audio.currentTime = 0;
  start();
});
for (const event of ["play", "pause", "seeked"]) audio.addEventListener(event, show);
// The browser's own player says what is wrong. Safari has to be told that nothing is playing.
audio.addEventListener("error", () => {
  audio.pause();
  own(false);
});

own(true);
