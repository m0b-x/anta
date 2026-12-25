#!/usr/bin/env node
'use strict';
/**
 * ANTA SessionStart hook: says which tree a new session woke up in.
 *
 * Wired from .claude/settings.json for a session that starts, resumes or is
 * cleared (the `compact` source has its own text, after-compact.txt). What it
 * prints on stdout is added to the session's context, so it prints only what
 * a session cannot know without asking and gets wrong when it assumes: a
 * branch other than main, the record that names that branch, a linked
 * worktree, files someone left uncommitted. On a clean main it prints
 * nothing.
 *
 * It exists for work that runs over many sessions and several trees
 * (the `program` skill): a session that builds on the wrong branch, or in
 * another session's half-finished tree, costs more than every line here.
 *
 * Every path exits 0 and a failing git call is a line left out: a hook error
 * would be reported to the session on every start.
 *
 * The tests are session-context.test.js beside this file
 * (`node --test .claude/hooks` from frontend/anta).
 */

const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');

const TRUNKS = new Set(['main', 'master']);
const MAX_RECORDS = 3;

/**
 * The lines for a tree's state, or none when there is nothing worth saying.
 * `state`: branch (null when detached), head (short hash), dirty (count of
 * uncommitted paths), linked (a worktree beside the main checkout), records
 * (docs that name the branch, relative paths).
 */
function describe(state) {
  const { branch, head, dirty, linked, records } = state;
  const onTrunk = branch !== null && TRUNKS.has(branch);
  if (onTrunk && !dirty && !linked) return [];

  const lines = [];
  const where = branch === null ? `a detached HEAD at ${head}` : `branch ${branch}`;
  lines.push(
    `This session starts on ${where}` + (linked ? ', in a linked worktree (another checkout of this repository exists beside it).' : '.'),
  );
  if (dirty) {
    lines.push(
      `${dirty} path${dirty === 1 ? ' is' : 's are'} uncommitted here: find out whose work that is (git status -sb, the record's status line) before editing or committing; another session or an agent may be mid-slice.`,
    );
  }
  if (!onTrunk && branch !== null) {
    if (records.length) {
      lines.push(
        `Named in ${records.join(', ')}: read that record's status line and its "How to run this" section before anything else.`,
      );
    } else {
      lines.push('No record under docs/ names this branch: ask what it is for before building on it.');
    }
  }
  return lines;
}

function git(cwd, args) {
  try {
    return execFileSync('git', args, { cwd, encoding: 'utf8', timeout: 3000, stdio: ['ignore', 'pipe', 'ignore'] }).trim();
  } catch {
    return null;
  }
}

/** The docs that mention the branch by name, a record's status line or a program's workstream table. */
function recordsNaming(projectDir, branch) {
  const docs = path.join(projectDir, 'docs');
  let names;
  try {
    names = fs.readdirSync(docs).filter((name) => name.endsWith('.md')).sort();
  } catch {
    return [];
  }
  const found = [];
  for (const name of names) {
    try {
      if (fs.readFileSync(path.join(docs, name), 'utf8').includes(branch)) found.push(`docs/${name}`);
    } catch {
      // An unreadable doc is one record not listed.
    }
    if (found.length === MAX_RECORDS) break;
  }
  return found;
}

function read(projectDir) {
  const inside = git(projectDir, ['rev-parse', '--is-inside-work-tree']);
  if (inside !== 'true') return null;
  const name = git(projectDir, ['rev-parse', '--abbrev-ref', 'HEAD']);
  const branch = name === null || name === 'HEAD' ? null : name;
  const status = git(projectDir, ['status', '--porcelain']);
  const gitDir = git(projectDir, ['rev-parse', '--absolute-git-dir']);
  const commonDir = git(projectDir, ['rev-parse', '--path-format=absolute', '--git-common-dir']);
  return {
    branch,
    head: git(projectDir, ['rev-parse', '--short', 'HEAD']) || 'an unknown commit',
    dirty: status ? status.split('\n').filter(Boolean).length : 0,
    linked: Boolean(gitDir && commonDir && path.resolve(gitDir) !== path.resolve(commonDir)),
    records: branch !== null && !TRUNKS.has(branch) ? recordsNaming(projectDir, branch) : [],
  };
}

function main() {
  try {
    const state = read(process.env.CLAUDE_PROJECT_DIR || process.cwd());
    if (!state) return;
    const lines = describe(state);
    if (lines.length) process.stdout.write(lines.join('\n') + '\n');
  } catch {
    // Silence is the safe answer: the session starts as it always did.
  }
}

// Run as the hook it prints; required by its tests it only hands out the functions.
if (require.main === module) main();
else module.exports = { describe, recordsNaming };
