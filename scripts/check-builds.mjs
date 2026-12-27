import {spawnSync} from 'node:child_process';
import {readFileSync, writeFileSync, existsSync, unlinkSync} from 'node:fs';
import {fileURLToPath} from 'node:url';

// Next also rewrites its generated type entry point, even with an isolated distDir.
// Restore it after the checks so the running development app keeps its own paths.
const root = fileURLToPath(new URL('../', import.meta.url));
const files = ['web', 'control'].map(app => {
  const path = new URL(`../apps/${app}/next-env.d.ts`, import.meta.url);
  return {path, content: existsSync(path) ? readFileSync(path) : null};
});
let status = 0;
try {
  for (const task of ['build', 'control:build']) {
    const result = spawnSync(process.platform === 'win32' ? 'npm.cmd' : 'npm', ['run', task], {
      cwd: root, stdio: 'inherit', env: {...process.env, NUCLEO_CHECK_BUILD: '1'},
    });
    if (result.error) throw result.error;
    if (result.status !== 0) { status = result.status ?? 1; break; }
  }
} finally {
  for (const {path, content} of files) {
    if (content !== null) writeFileSync(path, content);
    else if (existsSync(path)) unlinkSync(path);
  }
}
process.exitCode = status;
