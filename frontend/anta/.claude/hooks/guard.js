#!/usr/bin/env node
'use strict';
/**
 * ANTA PreToolUse guard: the CLAUDE.md non-negotiables that used to rest on
 * instruction alone, checked before the tool runs.
 *
 * Wired from .claude/settings.json for the file tools (Edit, Write,
 * MultiEdit, NotebookEdit) and the shells (Bash, PowerShell). Reads the hook
 * input on stdin; for a call that breaks a rule it prints a PreToolUse deny
 * decision whose reason reaches the model, otherwise it prints nothing.
 * Every path exits 0: a hook error is reported on every later tool call, so
 * a malformed input is a silent allow, never a crash.
 *
 * Rules:
 *  1. Generated Dart is never hand-edited: *.g.dart (build_runner) and
 *     lib/l10n/app_localizations*.dart (gen-l10n), whether through a file
 *     tool or through a shell redirect, copy or write cmdlet aimed at them.
 *  2. No in-place sed or perl (-i): a `perl -i` once emptied an ARB.
 *  3. `dart analyze lib`, never `flutter analyze` on the whole workspace.
 *  4. A commit takes named paths, and a sweep pulls another agent's
 *     half-built files into it: no sweeping `git add` (-A, --all, -u, `.`),
 *     no `git commit -a` and no `git commit ... .`. No `git add -f` either:
 *     what git ignores here is ignored on purpose (the signing keys, the
 *     Firebase config).
 *  5. `flutter test` and `dart test` never in the background: a runner that
 *     hangs on a timed-out test never exits, and the harness waits on it for
 *     hours (2026-10-30). The whole suite outruns one foreground call on
 *     Windows, so the message sends the caller to the `verify` skill's chunks.
 *  6. No AI attribution in a message a session writes into the history or
 *     onto GitHub (owner, 2026-12-05). A `git commit` (or merge, notes,
 *     revert, cherry-pick, commit-tree, an annotated tag) and a `gh pr`,
 *     `gh issue` or `gh release` that writes are refused when their own
 *     text, or a command before them in the same call (where a message
 *     variable or file is filled), holds an attribution line: a `...-by:`
 *     trailer naming Claude, a model or Anthropic, a "Generated with" or
 *     "Written by" line naming one, or a session link. Such a line starts a
 *     line of the message; a subject that only talks about trailers is not
 *     one. A command after them is not their message
 *     (`&& git log | grep ...`), and neither is an earlier search or filter.
 *     Not seen: a message file or variable that an earlier call filled, and
 *     a command that is not written out in the call's own text (a script a
 *     shell reads from stdin or from a file, `git rebase --exec`,
 *     `Start-Process`).
 *
 * Rules 1 to 5 read the command the simple way, cut at every separator and
 * blank. That also reads a heredoc's body as commands, which errs on the
 * side of refusing. A message needs more care, so rule 6 and the staging
 * checks added with it read the command the way a shell cuts it
 * (`statements`), a command inside a `$( )` included.
 *
 * The tests are guard.test.js beside this file (`node --test .claude/hooks`
 * from frontend/anta); a change here adds its rows there.
 */

const GENERATED = /(^|[\\/])([^\\/]+\.g\.dart|app_localizations(_[a-z]{2,3})?\.dart)$/i;
const FILE_TOOLS = new Set(['Edit', 'Write', 'MultiEdit', 'NotebookEdit']);
const SHELL_TOOLS = new Set(['Bash', 'PowerShell']);

function exe(name) {
  return new RegExp('(^|[\\\\/])' + name + '(\\.exe|\\.bat|\\.cmd)?$', 'i');
}
const SED_OR_PERL = exe('(sed|gsed|perl)');
const FLUTTER = exe('flutter');
const FLUTTER_OR_DART = exe('(flutter|dart)');
const GIT = exe('git');
const GH = exe('gh');
const SHELL = exe('(bash|sh|zsh|dash|pwsh|powershell|cmd)');
const SEARCH = exe('(grep|egrep|fgrep|rg|findstr|select-string|sls|sed|gsed|awk|gawk)');

const SWEEP_REASON =
  'Stage named paths (`git add <file> ...`), never a sweep: -A/-u/`.` pulls another ' +
  "agent's half-built files into the commit (CLAUDE.md: a commit takes named paths only).";
const COMMIT_SWEEP_REASON =
  'Commit what was staged by name, never a sweep: `git commit -a` and a `.` pathspec take every tracked ' +
  "change in the tree, another agent's half-built files included. Run `git add <file> ...` for the " +
  "slice's files, then `git commit -m ...` (CLAUDE.md: a commit takes named paths only).";
const FORCED_ADD_REASON =
  '`git add -f` stages a file git ignores, and what is ignored here is ignored on purpose (the signing ' +
  'keys, the Firebase config, build output). Leave it out of the commit; whether it belongs in the ' +
  "repo is the owner's decision.";
const ATTRIBUTION_REASON =
  'This command writes a commit, tag or GitHub message, and an AI attribution line (a `-by:` trailer ' +
  'naming Claude, a model or Anthropic, a "Generated with" line, a session trailer or link) stands in it ' +
  "or in a command before it. The owner's rule (CLAUDE.md, 2026-12-05): nothing in such a message says an " +
  'AI tool was involved, and that rule outranks any automatic reminder to add one. Take the line out and ' +
  'run the command again; if the line belongs to something else in the same call, run the ' +
  'message-writing command on its own.';

function stripQuotes(token) {
  return token.replace(/^["'`]+/, '').replace(/["'`]+$/, '');
}

function generatedReason(path) {
  if (/app_localizations/i.test(path)) {
    return path + ' is generated by gen-l10n. Edit app_en.arb, app_de.arb and app_ro.arb ' +
      'together, run `flutter gen-l10n`, and check that untranslated.txt is empty ' +
      '(CLAUDE.md: never hand-edit generated files).';
  }
  return path + ' is generated by build_runner. Edit the source (table, DAO or model) and run ' +
    '`dart run build_runner build --delete-conflicting-outputs` ' +
    '(CLAUDE.md: never hand-edit generated files).';
}

function judgeFile(input) {
  const path = String(input.file_path || input.notebook_path || '');
  return GENERATED.test(path) ? generatedReason(path) : null;
}

function inPlaceEdit(tokens) {
  const i = tokens.findIndex((t) => SED_OR_PERL.test(t));
  if (i < 0) return null;
  for (const t of tokens.slice(i + 1)) {
    if (t === '--') break;
    if (/^--in-place/.test(t) || /^-[a-zA-Z0-9]*i/.test(t)) {
      return 'In-place sed/perl is banned here: a `perl -i` once emptied an ARB and Git Bash hides ' +
        'the CRLF. Make the change with Read/Edit/Write (or a heredoc to a new file), and check ' +
        "line endings first with `tr -cd '\\r' | wc -c`.";
    }
  }
  return null;
}

function flutterAnalyze(tokens) {
  const i = tokens.findIndex((t) => FLUTTER.test(t));
  if (i < 0 || tokens[i + 1] !== 'analyze') return null;
  return 'Run `dart analyze lib` instead (CLAUDE.md: never `flutter analyze` on the whole workspace).';
}

const GIT_VALUE_OPTIONS = new Set(['-C', '-c', '--git-dir', '--work-tree', '--namespace', '--config-env', '--super-prefix']);

/** The git subcommand of a segment and its arguments, past git's own options (`-C dir`, `-c k=v`). */
function gitCall(tokens) {
  const g = tokens.findIndex((t) => GIT.test(t));
  if (g < 0) return null;
  let i = g + 1;
  while (i < tokens.length && tokens[i].startsWith('-')) i += GIT_VALUE_OPTIONS.has(tokens[i]) ? 2 : 1;
  return i < tokens.length ? { name: tokens[i], args: tokens.slice(i + 1) } : null;
}

function sweepPath(arg) {
  return arg === '.' || arg === './' || arg === '*' || arg === ':/' || arg === ':/.';
}

function sweepingAdd(tokens) {
  const call = gitCall(tokens);
  if (!call || call.name !== 'add') return null;
  const args = call.args;
  if (args.some((a) => a === '--dry-run' || /^-[a-zA-Z]*n/.test(a))) return null;
  const sweep = args.some((a) =>
    a === '--all' || a === '--update' || sweepPath(a) || /^-[a-zA-Z]*[Au]/.test(a));
  return sweep ? SWEEP_REASON : null;
}

function forcedAdd(words) {
  const call = gitCall(words);
  if (!call || call.name !== 'add') return null;
  const end = call.args.indexOf('--');
  const options = end < 0 ? call.args : call.args.slice(0, end);
  if (options.some((a) => a === '--dry-run' || /^-[a-zA-Z]*n/.test(a))) return null;
  return options.some((a) => a === '--force' || /^-[a-zA-Z]*f/.test(a)) ? FORCED_ADD_REASON : null;
}

const COMMIT_VALUE_OPTIONS = new Set([
  '--message', '--file', '--reuse-message', '--reedit-message', '--fixup', '--squash', '--author',
  '--date', '--template', '--cleanup', '--trailer', '--pathspec-from-file',
]);
// Short options of `git commit` that take a value: the letters after one in a cluster are that value.
const COMMIT_VALUE_LETTERS = 'mFCctuS';

function sweepingCommit(words) {
  const call = gitCall(words);
  if (!call || call.name !== 'commit') return null;
  const args = call.args;
  if (args.includes('--dry-run')) return null;
  for (let k = 0; k < args.length; k++) {
    const a = args[k];
    if (a === '--') return args.slice(k + 1).some(sweepPath) ? COMMIT_SWEEP_REASON : null;
    if (COMMIT_VALUE_OPTIONS.has(a)) {
      k += 1;
    } else if (a === '--all' || sweepPath(a)) {
      return COMMIT_SWEEP_REASON;
    } else if (/^-[a-zA-Z]/.test(a)) {
      for (let p = 1; p < a.length; p++) {
        if (a[p] === 'a') return COMMIT_SWEEP_REASON;
        if (COMMIT_VALUE_LETTERS.includes(a[p])) {
          // `-m "msg"`: the value is the next word; `-mmsg`, `-uall`: it is attached.
          if (p === a.length - 1 && 'mFCct'.includes(a[p])) k += 1;
          break;
        }
      }
    }
  }
  return null;
}

function generatedTarget(tokens) {
  const WRITERS = /^(tee|Set-Content|Out-File|Add-Content|Copy-Item|Move-Item|cp|mv|copy|move)$/i;
  const AFTER = /^(\d?>>?|-o|-Path|-FilePath|-LiteralPath|-Destination)$/i;
  const w = tokens.findIndex((t) => WRITERS.test(t));
  for (let k = 0; k < tokens.length; k++) {
    const t = tokens[k];
    const redirected = t.replace(/^\d?>>?/, '');
    if (redirected !== t && GENERATED.test(redirected)) return generatedReason(redirected);
    if (!GENERATED.test(t)) continue;
    if (k > 0 && AFTER.test(tokens[k - 1])) return generatedReason(t);
    if (w >= 0 && k > w) return generatedReason(t);
  }
  return null;
}

function backgroundSuite(segment, tokens, background) {
  const i = tokens.findIndex((t, k) => FLUTTER_OR_DART.test(t) && tokens[k + 1] === 'test');
  if (i < 0) return null;
  const launcher = tokens.slice(0, i).some((t) => /^(nohup|setsid|start|Start-Job|Start-Process)$/i.test(t));
  const trailingAmp = /(^|[^&])&\s*$/.test(segment);
  if (!background && !launcher && !trailingAmp) return null;
  return 'Never run `flutter test` in the background: a runner that hangs on a timed-out test never ' +
    'exits and the harness waits on it for hours (2026-10-30). Run it in the foreground, one run at ' +
    'a time on this tree, and never beside a QA `flutter run`. The whole suite no longer fits one ' +
    '600 s call on Windows: run it as the chunks the `verify` skill lists (section 3), each under ' +
    '`timeout 590`.';
}

const HEREDOC = /^<<-?[ \t]*(?:'([^'\n]*)'|"([^"\n]*)"|\\?([A-Za-z_][\w.-]*))/;

/**
 * The command cut into simple commands the way a shell cuts it: at `;`, `&&`,
 * `||`, `|`, `&`, a newline and the brackets of a command list, but not inside
 * quotes, a `$( )`, a heredoc or a here-string. Each carries its words with
 * the quotes taken off and where it starts and ends in the command, so a
 * message is read whole and a later command on the same line is not part of
 * it. A heredoc whose end line is missing is read as ordinary text.
 */
function statements(command, powershell) {
  const escape = powershell ? '`' : '\\';
  const out = [];
  // What is open at this point: `"`, `'`, or `(` for a `$( )` or an argument's parentheses.
  const nest = [];
  // Where each open parenthesis began, and what the outermost ones of this statement held:
  // a command can run in there (`hash=$(git commit-tree ...)`).
  const opened = [];
  let groups = [];
  let pending = [];
  let words = [];
  let word = null;
  let start = 0;
  let i = 0;
  const add = (text) => {
    word = word === null ? text : word + text;
  };
  const closeWord = () => {
    if (word !== null) words.push(word);
    word = null;
  };
  const closeStatement = (end) => {
    closeWord();
    if (words.length) out.push({ words, start, end, groups });
    words = [];
    groups = [];
    start = end;
  };
  const openGroup = (inside) => {
    nest.push('(');
    opened.push(inside);
  };
  const closeGroup = (end) => {
    nest.pop();
    const inside = opened.pop();
    if (!opened.length) groups.push({ from: inside, to: end });
  };
  const bodyLine = (from, to) => command.slice(from, to).replace(/\r$/, '').replace(/^\t+/, '');
  // Where the last line that reads a given text starts. It answers "this heredoc has no end
  // line" without a scan to the end of the command for each one that has none.
  let lastLine = null;
  const indexLines = () => {
    lastLine = new Map();
    for (let at = 0; at <= command.length;) {
      let lineEnd = command.indexOf('\n', at);
      if (lineEnd < 0) lineEnd = command.length;
      lastLine.set(bodyLine(at, lineEnd), at);
      at = lineEnd + 1;
    }
  };
  /** Moves past the bodies of the heredocs opened on the line that just ended. */
  const skipBodies = () => {
    if (lastLine === null) indexLines();
    for (const terminator of pending) {
      const last = lastLine.get(terminator);
      if (last === undefined || last < i) continue;
      let at = i;
      while (at < command.length) {
        let lineEnd = command.indexOf('\n', at);
        if (lineEnd < 0) lineEnd = command.length;
        const ends = bodyLine(at, lineEnd) === terminator;
        at = Math.min(lineEnd + 1, command.length);
        if (ends) {
          i = at;
          break;
        }
      }
    }
    pending = [];
  };
  while (i < command.length) {
    const c = command[i];
    const open = nest[nest.length - 1];
    let heredoc = null;
    if (open === "'") {
      if (c === "'") nest.pop();
      else add(c);
      i += 1;
    } else if (c === escape && i + 1 < command.length) {
      const next = command[i + 1];
      if (next === '\n') {
        i += 2;
      } else if (next === '\r' && command[i + 2] === '\n') {
        i += 3;
      } else {
        // Inside bash double quotes a backslash escapes only $ ` " and itself: "C:\Git\git.exe" keeps its own.
        if (!powershell && open === '"' && !'$`"\\'.includes(next)) add(c);
        add(next);
        i += 2;
      }
    } else if (open === '"') {
      if (c === '"') {
        nest.pop();
        i += 1;
      } else if (c === '$' && command[i + 1] === '(') {
        openGroup(i + 2);
        add('$(');
        i += 2;
      } else {
        add(c);
        i += 1;
      }
    } else if (c === "'" || c === '"') {
      const hereString = powershell && command[i - 1] === '@' && /^[ \t]*\r?\n/.test(command.slice(i + 1, i + 80));
      if (hereString) {
        const close = command.indexOf('\n' + c + '@', i);
        const end = close < 0 ? command.length : close + 3;
        add(command.slice(i, end));
        i = end;
      } else {
        nest.push(c);
        add('');
        i += 1;
      }
    } else if (c === '\n') {
      i += 1;
      if (pending.length) skipBodies();
      if (open === '(') add(' ');
      else closeStatement(i);
    } else if (c === ' ' || c === '\t' || c === '\r') {
      if (open === '(') add(c);
      else closeWord();
      i += 1;
    } else if (!powershell && c === '<' && command[i + 1] === '<' && command[i + 2] !== '<' && command[i - 1] !== '<' &&
      (heredoc = HEREDOC.exec(command.slice(i, i + 120))) !== null) {
      pending.push(heredoc[1] !== undefined ? heredoc[1] : heredoc[2] !== undefined ? heredoc[2] : heredoc[3]);
      if (open === '(') add(heredoc[0]);
      else closeWord();
      i += heredoc[0].length;
    } else if (c === '$' && command[i + 1] === '(') {
      openGroup(i + 2);
      add('$(');
      i += 2;
    } else if (c === '(') {
      // After a word it is an argument's parenthesis; at the start it opens a command list.
      if (open === '(' || word !== null || words.length) {
        openGroup(i + 1);
        add(c);
      }
      i += 1;
    } else if (c === ')') {
      if (open === '(') {
        closeGroup(i);
        add(c);
      } else {
        closeStatement(i);
      }
      i += 1;
    } else if (open === '(') {
      add(c);
      i += 1;
    } else if (c === ';' || c === '`') {
      // A backtick here is bash's (PowerShell's is its escape): a command substitution opens or closes.
      closeStatement(i);
      i += 1;
    } else if ((c === '|' || c === '&') && command[i - 1] !== '>' && command[i + 1] !== '>') {
      closeStatement(i);
      i += command[i + 1] === c ? 2 : 1;
    } else if ((c === '{' || c === '}') && word === null) {
      closeStatement(i);
      i += 1;
    } else if (c === '#' && word === null) {
      const lineEnd = command.indexOf('\n', i);
      i = lineEnd < 0 ? command.length : lineEnd;
    } else {
      add(c);
      i += 1;
    }
  }
  closeStatement(command.length);
  return out;
}

// The shapes of an attribution line, not the word: a message may have the
// Claude setup as its subject (`skills: the commit rule`), it may not credit a
// model as an author.
const SESSION_MARK = /noreply@anthropic\.com|claude-session:|claude\.ai\/code\/|claude\.com\/claude-code/i;
const CLAUDE = /\bclaude\b/i;
const MODEL = /\bclaude\b|\banthropic\b|\b(fable|opus|sonnet|haiku|mythos)\s+\d/i;
const VENDOR_OR_VERSION = /\banthropic\b|\b(fable|opus|sonnet|haiku|mythos)\s+\d/i;
const VENDOR_ADDRESS = /anthropic|@claude\.(ai|com)\b/i;
const ADDRESS = /^<[^<>\s]+@[^<>\s]+>/;

// Where a line of a message can start inside a command: at the start of a line, after a
// quote, after an escaped line break (`\n`, PowerShell's `n) or as the value of --trailer;
// then whatever is not a letter or a digit (blanks, a list mark, an emoji). A sentence that
// only mentions a trailer ("a Co-Authored-By: trailer naming Claude is refused") is not one.
const LINE_START = '(?:^|["\']|\\\\[nr]|`[nr]|--trailer[= ]+)[^"\'\\p{L}\\p{N}]*';
const TRAILER_KEY = new RegExp(LINE_START + '[a-z][a-z-]*-by\\s*[:=]', 'giu');
const MADE_WITH = new RegExp(
  LINE_START + '(?:generated|made|created|written|built|authored)\\s+(?:with|by|using)\\b', 'giu');
// A trailer's value is a name and an address, and the name comes at once, as the tool does
// after "Generated with": a model named further along the line is prose.
const VALUE = 120;
const NAME = 40;

/** What follows `from` on a line, up to the closing quote, an escaped line break or `length` characters. */
function following(line, from, length) {
  const text = line.slice(from, from + length).replace(/^\s*["']?/, '');
  const end = text.search(/["']|\\[nr]|`[nr]/);
  return end < 0 ? text : text.slice(0, end);
}

/** Whether a text holds an AI attribution line. */
function attributionIn(text) {
  if (SESSION_MARK.test(text)) return true;
  for (const line of text.split(/\r?\n/)) {
    if (!MODEL.test(line)) continue;
    for (const made of line.matchAll(MADE_WITH)) {
      if (MODEL.test(following(line, made.index + made[0].length, NAME))) return true;
    }
    for (const key of line.matchAll(TRAILER_KEY)) {
      const value = following(line, key.index + key[0].length, VALUE);
      const bracket = value.indexOf('<');
      const name = (bracket < 0 ? value : value.slice(0, bracket)).slice(0, NAME);
      const address = bracket < 0 ? '' : value.slice(bracket);
      if (VENDOR_OR_VERSION.test(name) || VENDOR_ADDRESS.test(address)) return true;
      // A person named Claude signs with an address of their own; a model has none.
      if (CLAUDE.test(name) && !ADDRESS.test(address)) return true;
    }
  }
  return false;
}

const GIT_MESSAGE_WRITERS = new Set(['commit', 'merge', 'notes', 'revert', 'cherry-pick', 'commit-tree']);
const GIT_READERS = new Set([
  'log', 'show', 'grep', 'diff', 'blame', 'shortlog', 'reflog', 'status', 'ls-files', 'rev-parse', 'rev-list',
  'cat-file', 'describe',
]);
const GH_WRITERS = new Map([
  ['pr', new Set(['create', 'edit', 'comment', 'review', 'merge', 'close', 'reopen'])],
  ['issue', new Set(['create', 'edit', 'comment', 'close', 'reopen'])],
  ['release', new Set(['create', 'edit'])],
]);

/** Whether a simple command writes a commit, tag or GitHub message. */
function writesMessage(words) {
  const call = gitCall(words);
  if (call) {
    if (GIT_MESSAGE_WRITERS.has(call.name)) return true;
    // A tag carries a message only when it is annotated or signed; `git tag -l` reads.
    return call.name === 'tag' && call.args.some((a) =>
      /^-[a-zA-Z]*[amsuF]/.test(a) || /^--(annotate|message|file|sign|local-user)\b/.test(a));
  }
  const g = words.findIndex((w) => GH.test(w));
  if (g < 0) return false;
  if (words[g + 1] === 'api') return words.slice(g + 2).some((w) => /^(-f|-F|--field|--raw-field|--input)(=|$)/.test(w));
  const verbs = GH_WRITERS.get(words[g + 1]);
  return verbs !== undefined && verbs.has(words[g + 2]);
}

// PowerShell's match and replace operators: what stands beside one is a pattern.
const PS_MATCH = /^-[ci]?(not)?(match|like|replace|split)$/i;

/** Whether a simple command only reads or filters: its text is something looked for, never a message. */
function searches(words, powershell) {
  if (powershell && words.some((w) => PS_MATCH.test(w))) return true;
  const first = words.find((w) => !/^\w+=/.test(w));
  if (first === undefined) return false;
  if (SEARCH.test(first)) return true;
  if (GIT.test(first)) {
    const call = gitCall(words);
    return call !== null && GIT_READERS.has(call.name);
  }
  return GH.test(first) && !writesMessage(words);
}

/** The command a shell is asked to run in its argument: `bash -c '...'`, `powershell -Command "..."`. */
function shellArgument(words) {
  const s = words.findIndex((w) => SHELL.test(w));
  if (s < 0) return null;
  for (let k = s + 1; k + 1 < words.length; k++) {
    if (/^(-l?c|-Command|\/c)$/i.test(words[k])) {
      return { command: words.slice(k + 1).join(' '), powershell: /(pwsh|powershell)/i.test(words[s]) };
    }
  }
  return null;
}

/** A statement's text without what its parentheses hold. */
function outside(command, start, end, groups) {
  let text = '';
  let at = start;
  for (const group of groups) {
    text += command.slice(at, group.from);
    at = group.to;
  }
  return text + command.slice(at, end);
}

/**
 * Rule 6 and the staging checks over a command. `seen.before` says whether an attribution
 * line already stands in a command before the one being read, where a message variable or
 * file is filled: what a search holds is looked for, never written. A command that runs
 * inside another (a `$( )`, an argument's parentheses, a shell's `-c`) is judged the same
 * way, two levels deep.
 */
function judgeStatements(command, powershell, depth, seen) {
  const nested = depth < 2;
  for (const { words, start, end, groups } of statements(command, powershell)) {
    const staging = sweepingAdd(words) || forcedAdd(words) || sweepingCommit(words);
    if (staging) return staging;
    const argument = nested ? shellArgument(words) : null;
    if (writesMessage(words)) {
      // Its message is all of its text, a `$( )` that builds it included.
      if (seen.before || attributionIn(command.slice(start, end))) return ATTRIBUTION_REASON;
    } else if (!seen.before && argument === null && !searches(words, powershell)) {
      // Of any other command the nested ones are judged on their own, below.
      seen.before = attributionIn(nested ? outside(command, start, end, groups) : command.slice(start, end));
    }
    if (!nested) continue;
    const inner = groups.map((group) => ({ command: command.slice(group.from, group.to), powershell }));
    if (argument !== null) inner.push(argument);
    for (const one of inner) {
      const reason = judgeStatements(one.command, one.powershell, depth + 1, seen);
      if (reason) return reason;
    }
  }
  return null;
}

function judgeShell(input, powershell) {
  const command = String(input.command || '');
  if (!command.trim()) return null;
  const background = input.run_in_background === true;
  for (const raw of command.split(/\|\||&&|\||;|\r?\n/)) {
    const segment = raw.trim();
    if (!segment) continue;
    const tokens = segment.split(/\s+/).map(stripQuotes).filter(Boolean);
    const reason = inPlaceEdit(tokens) || flutterAnalyze(tokens) || sweepingAdd(tokens) ||
      generatedTarget(tokens) || backgroundSuite(segment, tokens, background);
    if (reason) return reason;
  }
  return judgeStatements(command, powershell, 0, { before: false });
}

function judge(hook) {
  const tool = String(hook.tool_name || '');
  const input = hook.tool_input && typeof hook.tool_input === 'object' ? hook.tool_input : {};
  if (FILE_TOOLS.has(tool)) return judgeFile(input);
  if (SHELL_TOOLS.has(tool)) return judgeShell(input, tool === 'PowerShell');
  return null;
}

function main() {
  const chunks = [];
  process.stdin.on('data', (c) => chunks.push(c));
  process.stdin.on('end', () => {
    let reason = null;
    try {
      reason = judge(JSON.parse(Buffer.concat(chunks).toString('utf8')));
    } catch (_) {
      reason = null;
    }
    if (reason) {
      process.stdout.write(JSON.stringify({
        hookSpecificOutput: {
          hookEventName: 'PreToolUse',
          permissionDecision: 'deny',
          permissionDecisionReason: reason,
        },
      }));
    }
    process.exitCode = 0;
  });
}

// Run as the hook it reads stdin; required by its tests it only hands out the judgement.
if (require.main === module) main();
else module.exports = { judge };
