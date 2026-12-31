// Plays a recorded service to the phones, as Slovo will: node trial.mjs PORT RUN
// RUN is a folder with english.wav and phrases.jsonl, which every service leaves behind.
import { readFileSync } from "node:fs"

const [port, run] = process.argv.slice(2)
const wav = readFileSync(`${run}/english.wav`)
const pcm = wav.subarray(wav.indexOf("data") + 8)
const phrases = readFileSync(`${run}/phrases.jsonl`, "utf8").trim().split("\n").map(JSON.parse).filter(p => !p.problem)
const byte = ms => Math.round(ms * 24) * 2
const post = (path, body) => fetch(`http://127.0.0.1:${port}${path}`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(body) })
const sleep = ms => new Promise(done => setTimeout(done, ms))

const first = phrases[0].times.play_start_ms
let shown = ""
setInterval(async () => {
  const state = JSON.stringify(await (await post("/state", {})).json())
  if (state !== shown) console.log(new Date().toLocaleTimeString(), shown = state)
}, 1000)
for (;;) {
  const begun = Date.now()
  for (const { english, times } of phrases) {
    await sleep(times.play_start_ms - first - (Date.now() - begun))
    await post("/say", { words: english, sound: pcm.subarray(byte(times.play_start_ms), byte(times.play_end_ms)).toString("base64") })
  }
}
