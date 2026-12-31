// Simulate state changes with the checked-in catalog. No network or hardware access.
const fs = require('node:fs')
const { spawnSync } = require('node:child_process')
const assert = require('node:assert/strict')
const path = require('node:path')
process.chdir(path.resolve(__dirname, '..'))
fs.mkdirSync('checks/feeds', { recursive: true })
require('./nodes.cjs')
for (const name of ['catalog.json', 'sources.json', 'feeds/ca.json', 'feeds/global0.json']) {
  fs.copyFileSync('roku/' + name, 'checks/' + name)
}
const shared = ['GuideData', 'ChannelScene', 'Home'].map(n => 'roku/components/' + n + '.brs')
const playback = 'roku/components/Playback.brs'
function verify(suite, files, expected) {
  const run = spawnSync(process.execPath, [require.resolve('brs/bin/cli.js'), '-r', 'checks', ...shared, ...files],
    { encoding: 'utf8', timeout: 120000, maxBuffer: 32 * 1024 * 1024 })
  if (run.error) throw run.error
  const log = [run.stdout, run.stderr].join('\n')
  fs.writeFileSync('checks/' + suite + '.log', log)
  const lines = log.split(/\r?\n/)
  const failures = lines.filter(line => /^FAIL|\bError\b/.test(line))
  assert.equal(run.status, 0, 'See checks/' + suite + '.log')
  assert.deepEqual(failures, [])
  assert.equal(lines.filter(line => line.startsWith('OK ')).length, expected)
  console.log(suite + ': ' + expected + ' checks passed')
}
verify('guide', [playback, 'tests/sim.brs'], 31)
// Replace the two device object constructors only in the scratch copy.
const source = fs.readFileSync(playback, 'utf8')
  .replace('agent = CreateObject("roHttpAgent")', 'agent = {SetCertificatesFile:noop1}')
  .replace('content = CreateObject("roSGNode","ContentNode")', 'content = {}')
fs.writeFileSync('checks/playback-double.brs', source)
fs.writeFileSync('checks/support.brs', fs.readFileSync('tests/sim.brs','utf8').split(/^sub main\(\)/m)[0])
verify('player', ['checks/playback-double.brs', 'checks/support.brs', 'tests/fake.brs'], 34)
