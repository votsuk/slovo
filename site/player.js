// Plays the sample and lights each word when it is heard. The page works without this file: the
// words are all lit and the browser's own player is shown.
const lanes = document.querySelector(".lanes");
const audio = lanes.querySelector("audio");
const play = lanes.querySelector(".play");
const again = lanes.querySelector(".again");
const clock = lanes.querySelector(".clock");
const label = play.querySelector("span");
const words = [...lanes.querySelectorAll("[data-at]")].map((el) => ({ el, at: Number(el.dataset.at) }));
const total = Number(lanes.style.getPropertyValue("--total"));
const stamp = (ms) => `0:${String(Math.floor(ms / 1000)).padStart(2, "0")}`;

// `state` is "playing", "paused", or nothing when the sample is at rest with every word lit.
function show(state, ms) {
  if (state) lanes.dataset.state = state;
  else delete lanes.dataset.state;
  if (state) lanes.style.setProperty("--t", ms);
  else lanes.style.removeProperty("--t");
  for (const w of words) w.el.classList.toggle("on", ms >= w.at);
  label.textContent = state === "playing" ? "Pause" : "Play";
  again.disabled = !state;
  clock.textContent = `${stamp(state ? ms : 0)} / ${stamp(total)}`;
}

function follow() {
  if (audio.paused) return;
  show("playing", audio.currentTime * 1000);
  requestAnimationFrame(follow);
}

function start() {
  show("playing", audio.currentTime * 1000);
  audio.play().then(follow, () => show(undefined, 0));
}

play.addEventListener("click", () => {
  if (audio.paused) start();
  else audio.pause();
});
again.addEventListener("click", () => {
  audio.currentTime = 0;
  start();
});
audio.addEventListener("pause", () => {
  if (!audio.ended) show("paused", audio.currentTime * 1000);
});
audio.addEventListener("ended", () => {
  audio.currentTime = 0;
  show(undefined, 0);
});

audio.controls = false;
audio.hidden = true;
for (const el of [play, again, clock]) el.hidden = false;
show(undefined, 0);
