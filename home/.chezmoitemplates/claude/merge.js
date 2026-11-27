// chezmoi passes the deployed ~/.claude/settings.json on stdin and writes
// what this prints. `managedTexts` (the dotfiles' settings: the base, then the
// hooks this machine gets) is defined by the modify_ script that includes
// this file; their lists are joined.
//
// Claude Code writes this file itself (/model, /effort, /config, plugins), so
// for each key: ~/.claude/settings.machine.json wins over the dotfiles, which
// win over Claude Code, and keys only Claude Code wrote stay. Objects merge
// key by key. A list in the machine file is added to the dotfiles' list of the
// same key; a list either of them sets replaces Claude Code's.
//
// Assumption: a key removed from the dotfiles or the machine file looks like
// one Claude Code wrote, so it stays until removed by hand.
const fs = require("fs");
const path = require("path");

/** Parse a settings file; an empty file counts as no settings. */
function parse(text, source) {
  if (text.trim() === "") return {};
  try {
    return JSON.parse(text);
  } catch (error) {
    throw new Error(`${source}: ${error.message}`);
  }
}

const isObject = (value) =>
  value !== null && typeof value === "object" && !Array.isArray(value);

/** The entries of both lists, in order, each once. */
function union(first, second) {
  const seen = new Set();
  return [...first, ...second].filter((entry) => {
    const identity = JSON.stringify(entry);
    if (seen.has(identity)) return false;
    seen.add(identity);
    return true;
  });
}

/** Merge one key's three values; the order of Claude Code's keys is kept. */
function merge(current, managed, machine) {
  const winner = machine !== undefined ? machine : managed;
  if (winner === undefined) return current;
  if (isObject(winner)) {
    const layer = (value) => (isObject(value) ? value : {});
    const [c, d, m] = [layer(current), layer(managed), layer(machine)];
    const merged = {};
    const keys = new Set([...Object.keys(c), ...Object.keys(d), ...Object.keys(m)]);
    for (const key of keys) merged[key] = merge(c[key], d[key], m[key]);
    return merged;
  }
  if (Array.isArray(machine) && Array.isArray(managed)) return union(managed, machine);
  return winner;
}

/** Join two of the dotfiles' fragments: objects merge, lists are joined. */
function combine(first, second) {
  if (isObject(first) && isObject(second)) {
    const joined = { ...first };
    for (const [key, value] of Object.entries(second)) joined[key] = combine(first[key], value);
    return joined;
  }
  if (Array.isArray(first) && Array.isArray(second)) return union(first, second);
  return second === undefined ? first : second;
}

const machinePath = path.join(process.env.HOME, ".claude", "settings.machine.json");
const managed = managedTexts
  .map((text, index) => parse(text, `dotfiles settings fragment ${index + 1}`))
  .reduce(combine, {});
const current = parse(fs.readFileSync(0, "utf8"), "settings.json");
const machine = fs.existsSync(machinePath)
  ? parse(fs.readFileSync(machinePath, "utf8"), machinePath)
  : {};

process.stdout.write(JSON.stringify(merge(current, managed, machine), null, 2) + "\n");
