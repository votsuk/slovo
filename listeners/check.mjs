// Tries the built program as Slovo and the phones use it, through the real OpenTunnel:
//
//     node check.mjs PROGRAM [PHONES] [SECONDS]
import assert from "node:assert/strict"
import { spawn } from "node:child_process"
import { mkdtempSync, rmSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"

const [program, phones = "100", seconds = "60"] = process.argv.slice(2)
const folder = mkdtempSync(join(tmpdir(), "slovo-listeners-"))
const port = 18521
const sleep = ms => new Promise(done => setTimeout(done, ms))
const ask = (path, body = {}, headers = { "content-type": "application/json" }) =>
  fetch(`http://127.0.0.1:${port}${path}`, { method: "POST", headers, body: JSON.stringify(body) })
// GitHub shows these lines to everyone; its logs only to who is logged in.
const tell = text => console.log(process.env.GITHUB_ACTIONS ? `::notice title=${process.platform}::${text}` : text)

let helper
function start() {
  helper = spawn(program, [String(port), folder], { stdio: "inherit" })
}
async function open() {
  const begun = Date.now()
  let state = {}
  while (state.state !== "open") {
    assert(Date.now() - begun < 300_000, `not open after five minutes: ${JSON.stringify(state)}`)
    await sleep(200)
    state = await ask("/state").then(answer => answer.json(), () => state)
  }
  return { address: state.address, took: (Date.now() - begun) / 1000 }
}

/** What a phone gets in `ms`. */
async function listen(address, ms) {
  const phone = new AbortController()
  const pieces = []
  const begun = Date.now()
  let first
  setTimeout(() => phone.abort(), ms)
  try {
    const answer = await fetch(`${address}/sound`, { signal: phone.signal })
    assert.equal(answer.headers.get("content-type"), "audio/mpeg")
    for await (const piece of answer.body) {
      first ??= Date.now() - begun
      pieces.push(piece)
    }
  } catch (error) {
    if (error.name !== "AbortError") throw error
  }
  return { first, mp3: Buffer.concat(pieces) }
}

const tone = Buffer.alloc(24_000 * 2 * 3)
for (let i = 0; i < tone.length / 2; i++) tone.writeInt16LE(Math.round(8000 * Math.sin(i / 8)), i * 2)

try {
  start()
  const { address, took } = await open()
  tell(`a new address took ${took.toFixed(1)} s`)

  assert.match(await (await fetch(address)).text(), /Slovo, live in English/)
  for (const path of ["/say", "/hush", "/state", "/health", "/report"]) assert.equal((await fetch(address + path)).status, 404, path)
  assert.equal((await ask("/say", { words: "x", sound: "" }, { "content-type": "text/plain" })).status, 415)

  const words = await fetch(`${address}/words`)
  const lines = words.body.pipeThrough(new TextDecoderStream()).getReader()
  const said = Date.now()
  assert.equal((await ask("/say", { words: "Grace and peace", sound: tone.toString("base64") })).status, 204)
  assert.match((await lines.read()).value, /"begins":0(\.0)?,"lasts":3(\.0)?,"words":"Grace and peace"/)
  tell(`words reached a phone after ${Date.now() - said} ms`)
  await lines.cancel()

  // Whoever comes later reads it too, but not twice.
  const late = async headers => {
    const answer = await fetch(`${address}/words`, { headers })
    const reader = answer.body.pipeThrough(new TextDecoderStream()).getReader()
    const { value } = await Promise.race([reader.read(), sleep(2000).then(() => ({ value: "" }))])
    await reader.cancel()
    return value
  }
  const read = await late()
  assert.match(read, /Grace and peace/)
  assert.equal(await late({ "last-event-id": /id: ?(\d+)/.exec(read)[1] }), "")

  assert.equal((await ask("/hush")).status, 200)
  const { code } = await (await ask("/state")).json()
  assert(code.length > 20 && code.every(row => row.length === code.length))
  assert.match(await (await fetch(`${address}/poster`)).text(), /Scan this with your camera/)

  const { first, mp3 } = await listen(address, 5000)
  for (let at = 0; at + 1 < mp3.length; at += 96) assert.equal(mp3.readUInt16BE(at), 0xfff3, `no frame at ${at}`)
  assert(mp3.length > 14_000, `only ${mp3.length} bytes in five seconds`)
  tell(`the first sound came after ${first} ms`)

  const crowd = Promise.allSettled(Array.from({ length: +phones }, () => listen(address, seconds * 1000)))
  await sleep(seconds * 500)
  const { listening } = await (await ask("/state")).json()
  const got = await crowd
  // 4000 bytes a second, but for the time it takes to connect.
  const whole = got.filter(one => one.status === "fulfilled" && one.value.mp3.length > (seconds - 5) * 4000).length
  tell(`${listening} of ${phones} phones listened at once, and ${whole} heard everything for ${seconds} s`)
  assert.equal(whole, +phones, got.find(one => one.status === "rejected")?.reason)
  await sleep(2000)
  assert.equal((await (await ask("/state")).json()).listening, 0, "phones that left are still counted")

  helper.kill()
  await sleep(1000)
  start()
  const again = await open()
  assert.equal(again.address, address)
  tell(`after a restart the same address was back in ${again.took.toFixed(1)} s`)
} finally {
  helper.kill()
  await sleep(500)
  rmSync(folder, { recursive: true, force: true })
}
process.exit()
