// Fail the build early if the actual pinned VROOM executable cannot run.
const {spawnSync} = require('node:child_process');
const result = spawnSync('/usr/local/bin/vroom', ['--version'], {encoding: 'utf8'});
if (result.error || result.status !== 0) {
  throw new Error(`Pinned VROOM runtime is unavailable:\n${result.error || result.stderr}`);
}
console.log(`Verified pinned VROOM runtime: ${result.stdout.trim()}`);
