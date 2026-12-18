// Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
// Run from the repository root with node tests/license.js.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const read = path => fs.readFileSync(path, 'utf8').replaceAll('\r\n', '\n');
const html = read('bridge.html');
const license = read('LICENSE');
const version = license.split('\n')[0].split(' ').pop();
for (const path of ['START HERE.txt', 'bridge.html', 'engine/LLR_Control.ps1']) {
    assert.ok(read(path).includes(version), path);
}
assert.equal(read('docs/bridge.html'), html);
assert.match(html, /<fieldset id="setup" disabled>/);
let change;
const elements = {
    terms: {}, setup: {disabled:true},
    agree: {addEventListener(event, fn) {assert.equal(event, 'change'); change = fn;}}
};
const ctx = {
    document: {getElementById: id => elements[id]},
    manual: {}, t: {value:'test-placeholder'}, p: {value:'8765'}
};
vm.runInNewContext(html.split('<script>')[1].split('</script>')[0], ctx);
assert.equal(elements.terms.textContent, license);
assert.equal(ctx.b(), null);
elements.agree.checked = true;
change();
assert.equal(elements.setup.disabled, false);
assert.ok(ctx.b().includes('test-placeholder'));
elements.agree.checked = false;
change();
assert.equal(elements.setup.disabled, true);
assert.equal(ctx.b(), null);
assert.equal(ctx.manual.hidden, true);
console.log('License and consent checks passed');
