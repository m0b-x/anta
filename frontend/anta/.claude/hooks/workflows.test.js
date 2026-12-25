'use strict';
// Dry runs of the saved workflows in .claude/workflows/. Run from frontend/anta:
//   node --test .claude/hooks
//
// A workflow script only runs inside Claude Code, where each agent() is a paid
// model call. Here the script's globals are stand-ins, so its control flow, its
// argument handling and what it returns are checked for free. A new workflow
// gets its rows here; the test lives outside .claude/workflows/ so that the
// folder holds nothing but workflows.

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const DIR = path.join(__dirname, '..', 'workflows');
const AGENTS = path.join(__dirname, '..', 'agents');
const AsyncFunction = Object.getPrototypeOf(async function () {}).constructor;
const EXPORT = 'export const meta =';
const TIERS = new Set(['fable', 'opus', 'sonnet', 'haiku']);

const files = fs.readdirSync(DIR).filter((name) => name.endsWith('.js'));
const source = (name) => fs.readFileSync(path.join(DIR, name), 'utf8');

/**
 * Runs a workflow script against stand-in globals. `answer(prompt, opts)` is
 * what each agent() returns. Gives back the script's meta, every agent call,
 * the log lines and the return value.
 */
async function dryRun(name, args, answer) {
  const holder = {};
  const calls = [];
  const logs = [];
  const agent = async (prompt, opts = {}) => {
    calls.push({ prompt, opts });
    return answer(prompt, opts);
  };
  const settle = (thunk) => Promise.resolve().then(thunk).catch(() => null);
  const parallel = (thunks) => Promise.all(thunks.map(settle));
  const pipeline = (items, ...stages) =>
    Promise.all(
      items.map((item, index) => settle(async () => {
        let value = item;
        for (const stage of stages) value = await stage(value, item, index);
        return value;
      })),
    );
  const budget = { total: null, spent: () => 0, remaining: () => Infinity };
  const workflow = async () => {
    throw new Error('a dry run does not nest workflows');
  };
  const body = source(name).replace(EXPORT, 'const meta = __holder.meta =');
  const run = new AsyncFunction('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', 'budget', 'workflow', '__holder', body);
  const result = await run(agent, parallel, pipeline, () => {}, (line) => logs.push(line), args, budget, workflow, holder);
  return { meta: holder.meta, calls, logs, result };
}

const SURVEY_ARGS = {
  question: 'What would a macOS build need here?',
  finding: 'anything that assumes Android',
  areas: [
    { name: 'alerts', paths: ['lib/services/alert_*.dart', 'packages/alarm/**'], skill: 'calendar-events' },
    { name: 'backup', paths: ['lib/services/backup_service.dart'] },
  ],
};

function surveyAnswer(prompt, opts) {
  if (opts.agentType === 'explorer') return { uncovered: [{ path: 'lib/bloc/', holds: 'blocs' }] };
  return { verdict: `seen ${opts.label}`, findings: [], sharedFiles: [], unknowns: [] };
}

test('the folder holds at least the survey workflow', () => {
  assert.ok(files.includes('survey.js'));
});

for (const name of files) {
  test(`${name}: opens with a literal meta that names the file`, () => {
    const text = source(name);
    assert.ok(text.startsWith(EXPORT), 'a script must begin with `export const meta =`');
    const literal = text.slice(EXPORT.length, text.indexOf('\n}\n') + 2);
    const meta = new Function(`return (${literal})`)();
    assert.equal(meta.name, path.basename(name, '.js'));
    assert.ok(meta.description && !meta.description.includes('\n'));
    assert.doesNotMatch(literal, /\$\{|\.\.\.[\w$[({]/, 'meta is a pure literal: no interpolation, no spread');
  });

  test(`${name}: keeps to what a resume can replay`, () => {
    assert.doesNotMatch(source(name), /Date\.now\(|Math\.random\(|new Date\(\s*\)/);
    assert.doesNotMatch(source(name), /\brequire\(|\bimport\s/, 'a script has no filesystem and no modules');
  });
}

test('survey: one auditor per area and one coverage check, each on a named tier', async () => {
  const { meta, calls, logs, result } = await dryRun('survey.js', SURVEY_ARGS, surveyAnswer);
  const phases = meta.phases.map((phase) => phase.title);
  const roster = fs.readdirSync(AGENTS).map((name) => path.basename(name, '.md'));

  assert.equal(calls.length, SURVEY_ARGS.areas.length + 1);
  for (const { opts } of calls) {
    assert.ok(roster.includes(opts.agentType), `${opts.agentType} is not in .claude/agents`);
    assert.ok(TIERS.has(opts.model), 'a workflow agent names its model, or it takes the session\'s');
    assert.ok(phases.includes(opts.phase), `phase ${opts.phase} is missing from meta.phases`);
    assert.ok(opts.schema && opts.schema.type === 'object');
  }
  const audits = calls.filter(({ opts }) => opts.agentType === 'auditor');
  assert.deepEqual(audits.map(({ opts }) => opts.label), ['audit:alerts', 'audit:backup']);
  assert.match(audits[0].prompt, /What would a macOS build need here\?/);
  assert.match(audits[0].prompt, /Area skill to load first: calendar-events/);
  assert.match(audits[0].prompt, /stay inside yours: backup\./);
  assert.doesNotMatch(audits[1].prompt, /Area skill to load first/);

  assert.deepEqual(logs, []);
  assert.deepEqual(result.failed, []);
  assert.deepEqual(result.uncovered, [{ path: 'lib/bloc/', holds: 'blocs' }]);
  assert.deepEqual(result.areas.map((area) => area.audit.verdict), ['seen audit:alerts', 'seen audit:backup']);
});

test('survey: an auditor that dies is named, never passed off as an empty table', async () => {
  const { logs, result } = await dryRun('survey.js', SURVEY_ARGS, (prompt, opts) => {
    if (opts.label === 'audit:backup') throw new Error('terminal API error');
    if (opts.agentType === 'explorer') return null;
    return surveyAnswer(prompt, opts);
  });
  assert.deepEqual(result.failed, ['backup']);
  assert.equal(result.areas[1].audit, null);
  assert.equal(result.uncovered, null);
  assert.equal(logs.length, 2);
});

test('survey: takes its arguments as text, the way a slash command hands them over', async () => {
  const { calls } = await dryRun('survey.js', JSON.stringify(SURVEY_ARGS), surveyAnswer);
  assert.equal(calls.length, 3);
});

test('survey: refuses to start without a question, an area or a path', async () => {
  const none = () => assert.fail('no agent may start');
  await assert.rejects(dryRun('survey.js', undefined, none), /survey needs args/);
  await assert.rejects(dryRun('survey.js', { question: ' ', areas: SURVEY_ARGS.areas }, none), /survey needs args/);
  await assert.rejects(dryRun('survey.js', { question: 'q', areas: [] }, none), /survey needs args/);
  await assert.rejects(dryRun('survey.js', { question: 'q', areas: [{ name: 'x', paths: [] }] }, none), /survey needs args/);
});
