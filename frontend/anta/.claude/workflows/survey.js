export const meta = {
  name: 'survey',
  description: 'One read-only auditor per area answers the same question; returns their findings tables and the paths no area covered',
  whenToUse:
    'The survey step of a program (a platform port, an app-wide migration), after the lead has listed the areas. Args: {"question": "...", "finding": "what counts as one (optional)", "areas": [{"name": "...", "paths": ["lib/..."], "skill": "area skill (optional)"}]}. Try it on one area before the whole list.',
  phases: [
    { title: 'Audit', detail: 'one auditor per area, read-only, side by side', model: 'opus' },
    { title: 'Coverage', detail: 'one explorer: the paths no area names', model: 'haiku' },
  ],
}

// `/survey {...}` may hand the arguments over as text.
const input = typeof args === 'string' ? JSON.parse(args) : args
const usable =
  input &&
  typeof input.question === 'string' &&
  input.question.trim() &&
  Array.isArray(input.areas) &&
  input.areas.length &&
  input.areas.every((a) => a && typeof a.name === 'string' && Array.isArray(a.paths) && a.paths.length)
if (!usable) {
  throw new Error('survey needs args {question, areas: [{name, paths: [...], skill?}], finding?}; every area names at least one path')
}

const AUDIT = {
  type: 'object',
  properties: {
    verdict: { type: 'string', description: 'The area in one sentence, as an answer to the question' },
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          where: { type: 'string', description: 'file:line' },
          there: { type: 'string', description: 'What is there: a quoted fragment of at most 120 characters' },
          needs: { type: 'string', description: 'What the question needs at that place' },
          effort: { type: 'string', enum: ['S', 'M', 'L'] },
          risk: { type: 'string', enum: ['data', 'behaviour', 'none'] },
          confidence: { type: 'string', enum: ['CONFIRMED', 'PLAUSIBLE'] },
        },
        required: ['where', 'needs', 'effort', 'risk', 'confidence'],
      },
    },
    sharedFiles: { type: 'array', items: { type: 'string' }, description: 'Files outside the area its work would have to touch' },
    unknowns: { type: 'array', items: { type: 'string' }, description: 'What reading could not decide, and what would decide it' },
    outside: { type: 'array', items: { type: 'string' } },
    notReached: { type: 'array', items: { type: 'string' } },
  },
  required: ['verdict', 'findings', 'sharedFiles', 'unknowns'],
}

const COVERAGE = {
  type: 'object',
  properties: {
    uncovered: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          path: { type: 'string' },
          holds: { type: 'string', description: 'What lives there, in a few words' },
        },
        required: ['path'],
      },
    },
  },
  required: ['uncovered'],
}

const names = input.areas.map((a) => a.name)

function auditPrompt(area) {
  const others = names.filter((name) => name !== area.name)
  return [
    `Audit the area "${area.name}" of the ANTA app against this question:`,
    '',
    input.question.trim(),
    '',
    `Paths of the area: ${area.paths.join(', ')}`,
    area.skill ? `Area skill to load first: ${area.skill}` : '',
    input.finding ? `What counts as a finding: ${input.finding}` : '',
    others.length ? `Other auditors are covering these areas at this moment, so stay inside yours: ${others.join(', ')}.` : '',
    'Your role file gives the shape of the answer; return it through the structured output.',
  ]
    .filter((line) => line !== '')
    .join('\n')
}

const coveragePrompt = [
  'A survey of the ANTA app has been split into areas, each a list of paths:',
  '',
  ...input.areas.map((a) => `- ${a.name}: ${a.paths.join(', ')}`),
  '',
  'List every directory under lib/ (two levels deep), every package under packages/, every platform folder (android, ios, macos, windows, linux, web), and tool/ and test_driver/ that NONE of these paths covers, with a few words on what it holds. A path covers a directory when it names it, a parent of it, or a glob that matches its files. Generated and build output does not count. Read-only: list and match, do not open source files.',
].join('\n')

if (input.areas.length > 12) log(`${input.areas.length} areas: they queue behind the workflow's concurrency cap, nothing is dropped`)

// The model and effort are given here on purpose: a workflow agent otherwise
// takes the session's model, and under a Fable lead that is twice the price.
const [coverage, ...audits] = await parallel([
  () => agent(coveragePrompt, { agentType: 'explorer', model: 'haiku', label: 'coverage', phase: 'Coverage', schema: COVERAGE }),
  ...input.areas.map((area) => () =>
    agent(auditPrompt(area), { agentType: 'auditor', model: 'opus', effort: 'medium', label: `audit:${area.name}`, phase: 'Audit', schema: AUDIT }),
  ),
])

const failed = names.filter((_, i) => !audits[i])
if (failed.length) log(`No table came back for: ${failed.join(', ')} - audit those again before planning from this`)
if (!coverage) log('The coverage check did not report: the list of uncovered paths is missing, not empty')

return {
  question: input.question.trim(),
  areas: input.areas.map((area, i) => ({ name: area.name, paths: area.paths, audit: audits[i] || null })),
  failed,
  uncovered: coverage ? coverage.uncovered : null,
}
