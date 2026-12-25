'use strict';
// Tests for session-context.js. Run from frontend/anta:
//   node --test .claude/hooks

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { describe, recordsNaming } = require('./session-context.js');

const clean = { branch: 'main', head: 'cb2c5a89', dirty: 0, linked: false, records: [] };

test('a clean main says nothing', () => {
  assert.deepEqual(describe(clean), []);
  assert.deepEqual(describe({ ...clean, branch: 'master' }), []);
});

test('uncommitted paths on main are announced, with the count', () => {
  const one = describe({ ...clean, dirty: 1 });
  assert.equal(one.length, 2);
  assert.match(one[0], /branch main\.$/);
  assert.match(one[1], /^1 path is uncommitted/);
  assert.match(describe({ ...clean, dirty: 4 })[1], /^4 paths are uncommitted/);
});

test('a feature branch names its record', () => {
  const lines = describe({ ...clean, branch: 'feature/30-macos-shell', records: ['docs/macos-program.md'] });
  assert.equal(lines.length, 2);
  assert.match(lines[0], /branch feature\/30-macos-shell\.$/);
  assert.match(lines[1], /docs\/macos-program\.md/);
  assert.match(lines[1], /How to run this/);
});

test('a branch no record names is said to be unexplained', () => {
  const lines = describe({ ...clean, branch: 'worktree-spike' });
  assert.match(lines[1], /^No record under docs\/ names this branch/);
});

test('a linked worktree is announced even on main', () => {
  const lines = describe({ ...clean, linked: true });
  assert.equal(lines.length, 1);
  assert.match(lines[0], /linked worktree/);
});

test('a detached HEAD gives the commit and asks for no record', () => {
  const lines = describe({ ...clean, branch: null, head: 'dfe9f776' });
  assert.deepEqual(lines, ['This session starts on a detached HEAD at dfe9f776.']);
});

test('recordsNaming finds the docs that hold the branch name, three at most', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'session-context-'));
  try {
    assert.deepEqual(recordsNaming(dir, 'feature/1-x'), []);
    fs.mkdirSync(path.join(dir, 'docs'));
    for (const name of ['a.md', 'b.md', 'c.md', 'd.md']) {
      fs.writeFileSync(path.join(dir, 'docs', name), '**Status: IN PROGRESS.** Branch `feature/1-x`.\n');
    }
    fs.writeFileSync(path.join(dir, 'docs', 'other.md'), 'Branch `feature/2-y`.\n');
    fs.writeFileSync(path.join(dir, 'docs', 'notes.txt'), 'feature/1-x\n');
    assert.deepEqual(recordsNaming(dir, 'feature/1-x'), ['docs/a.md', 'docs/b.md', 'docs/c.md']);
    assert.deepEqual(recordsNaming(dir, 'feature/2-y'), ['docs/other.md']);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});
