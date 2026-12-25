const test = require('node:test');
const assert = require('node:assert');
const { add } = require('./add');

test('add 는 두 수의 합을 돌려준다', () => {
  assert.strictEqual(add(2, 3), 5);
});
