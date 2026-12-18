// Copyright (c) 2026 ishesensei. Personal use only. See LICENSE.
"use strict";
const fs = require("node:fs");
const acorn = require("acorn");
const scope = require("eslint-scope");

function analyze(text) {
    const tree = acorn.parse(text, {ecmaVersion: 2022, ranges: true, locations: true,
        sourceType: "script", allowHashBang: true});
    const result = scope.analyze(tree, {ecmaVersion: 2022, sourceType: "script",
        optimistic: true, ignoreEval: true});
    const defined = new Set();
    for (const block of result.scopes) {
        for (const variable of block.variables) {
            if (variable.defs.length) defined.add(variable.name);
        }
    }
    // Launcher globals are supplied by Android. Compare unresolved reads with
    // both previous revisions instead of rejecting every external reference.
    const reads = new Map();
    for (const ref of result.globalScope.through) {
        if (!ref.isRead()) continue;
        const id = ref.identifier;
        if (!reads.has(id.name)) reads.set(id.name, []);
        reads.get(id.name).push(id.loc.start.line);
    }
    return {defined, reads};
}

const input = JSON.parse(fs.readFileSync(0, "utf8"));
const base = analyze(input.base);
const live = input.base === input.live ? base : analyze(input.live);
const candidate = analyze(input.candidate);
const broken = [], external = [];
for (const [name, lines] of candidate.reads) {
    const before = live.reads.get(name) || [];
    if (lines.length <= before.length) continue;
    const item = {name, lines: lines.slice(0, 8)};
    if (live.defined.has(name) || base.defined.has(name)) broken.push(item);
    else if (!before.length) external.push(item);
}
process.stdout.write(JSON.stringify({broken, external}));
