/**
 * Unit tests for the OpenCode superpowers plugin.
 *
 * Tests extractAndStripFrontmatter, normalizePath, config hook,
 * and message transform edge cases.
 */

import assert from 'assert';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PLUGIN_PATH = path.join(__dirname, '../../.opencode/plugins/superpowers.js');

const {
  extractAndStripFrontmatter,
  normalizePath,
  SuperpowersPlugin,
} = await import(new URL(`file://${PLUGIN_PATH}`).href);

let passed = 0;
let failed = 0;

async function test(name, fn) {
  try {
    await fn();
    console.log(`  PASS: ${name}`);
    passed++;
  } catch (e) {
    console.log(`  FAIL: ${name}`);
    console.log(`    ${e.message}`);
    failed++;
  }
}

// ========== extractAndStripFrontmatter ==========
console.log('\n--- extractAndStripFrontmatter ---');

await test('parses frontmatter with simple key-value pairs', () => {
  const input = '---\ntitle: My Skill\nversion: 1.0\n---\n# Body content';
  const result = extractAndStripFrontmatter(input);
  assert.strictEqual(result.frontmatter.title, 'My Skill');
  assert.strictEqual(result.frontmatter.version, '1.0');
  assert.strictEqual(result.content, '# Body content');
});

await test('returns empty frontmatter when no frontmatter present', () => {
  const input = '# Just a heading\n\nSome body text.';
  const result = extractAndStripFrontmatter(input);
  assert.deepStrictEqual(result.frontmatter, {});
  assert.strictEqual(result.content, input);
});

await test('strips surrounding quotes from frontmatter values', () => {
  const input = '---\nname: "Quoted Value"\nother: \'Single Quoted\'\n---\nBody';
  const result = extractAndStripFrontmatter(input);
  assert.strictEqual(result.frontmatter.name, 'Quoted Value');
  assert.strictEqual(result.frontmatter.other, 'Single Quoted');
});

await test('handles frontmatter with colons in values', () => {
  const input = '---\ntitle: Key: Value With Colon\n---\nBody';
  const result = extractAndStripFrontmatter(input);
  assert.strictEqual(result.frontmatter.title, 'Key: Value With Colon');
});

await test('handles empty frontmatter block', () => {
  const input = '---\n\n---\nBody after empty frontmatter';
  const result = extractAndStripFrontmatter(input);
  assert.strictEqual(result.content, 'Body after empty frontmatter');
});

await test('handles multi-line body after frontmatter', () => {
  const input = '---\nkey: val\n---\nLine 1\nLine 2\nLine 3';
  const result = extractAndStripFrontmatter(input);
  assert.strictEqual(result.content, 'Line 1\nLine 2\nLine 3');
});

await test('handles frontmatter with whitespace in keys and values', () => {
  const input = '---\n  spaced_key  :  spaced value  \n---\nBody';
  const result = extractAndStripFrontmatter(input);
  assert.strictEqual(result.frontmatter.spaced_key, 'spaced value');
});

// ========== normalizePath ==========
console.log('\n--- normalizePath ---');

await test('returns null for null input', () => {
  assert.strictEqual(normalizePath(null, '/home/user'), null);
});

await test('returns null for undefined input', () => {
  assert.strictEqual(normalizePath(undefined, '/home/user'), null);
});

await test('returns null for empty string', () => {
  assert.strictEqual(normalizePath('', '/home/user'), null);
});

await test('returns null for whitespace-only string', () => {
  assert.strictEqual(normalizePath('   ', '/home/user'), null);
});

await test('returns null for non-string input', () => {
  assert.strictEqual(normalizePath(123, '/home/user'), null);
});

await test('expands ~ to home directory', () => {
  const result = normalizePath('~', '/home/testuser');
  assert.strictEqual(result, '/home/testuser');
});

await test('expands ~/ prefix to home directory', () => {
  const result = normalizePath('~/configs/opencode', '/home/testuser');
  assert.strictEqual(result, '/home/testuser/configs/opencode');
});

await test('resolves relative paths to absolute', () => {
  const result = normalizePath('relative/path', '/home/user');
  assert(path.isAbsolute(result), 'Should return an absolute path');
});

await test('passes through absolute paths unchanged', () => {
  const result = normalizePath('/absolute/path', '/home/user');
  assert.strictEqual(result, '/absolute/path');
});

await test('trims whitespace from input', () => {
  const result = normalizePath('  /some/path  ', '/home/user');
  assert.strictEqual(result, '/some/path');
});

// ========== SuperpowersPlugin config hook ==========
console.log('\n--- Plugin config hook ---');

await test('adds skills path to config.skills.paths', async () => {
  const plugin = await SuperpowersPlugin({ client: {}, directory: '.' });
  const config = {};
  await plugin.config(config);
  assert(config.skills, 'Should create skills object');
  assert(Array.isArray(config.skills.paths), 'Should create paths array');
  assert(config.skills.paths.length > 0, 'Should add at least one path');
  assert(config.skills.paths[0].endsWith('skills'), 'Path should end with skills');
});

await test('does not duplicate skills path on repeated calls', async () => {
  const plugin = await SuperpowersPlugin({ client: {}, directory: '.' });
  const config = {};
  await plugin.config(config);
  const initialLen = config.skills.paths.length;
  await plugin.config(config);
  assert.strictEqual(config.skills.paths.length, initialLen, 'Should not add duplicate path');
});

await test('preserves existing skills config', async () => {
  const plugin = await SuperpowersPlugin({ client: {}, directory: '.' });
  const config = { skills: { paths: ['/existing/path'], other: true } };
  await plugin.config(config);
  assert(config.skills.paths.includes('/existing/path'), 'Should keep existing paths');
  assert.strictEqual(config.skills.other, true, 'Should preserve other config');
});

// ========== Message transform edge cases ==========
console.log('\n--- Message transform edge cases ---');

await test('skips transform when output has no messages', async () => {
  const plugin = await SuperpowersPlugin({ client: {}, directory: '.' });
  const transform = plugin['experimental.chat.messages.transform'];
  const output = { messages: [] };
  await transform({}, output);
  assert.strictEqual(output.messages.length, 0, 'Should not add messages');
});

await test('skips transform when no user message exists', async () => {
  const plugin = await SuperpowersPlugin({ client: {}, directory: '.' });
  const transform = plugin['experimental.chat.messages.transform'];
  const output = {
    messages: [{ info: { role: 'assistant' }, parts: [{ type: 'text', text: 'Hello' }] }],
  };
  await transform({}, output);
  assert.strictEqual(output.messages[0].parts.length, 1, 'Should not modify assistant message');
});

await test('skips transform when first user message has no parts', async () => {
  const plugin = await SuperpowersPlugin({ client: {}, directory: '.' });
  const transform = plugin['experimental.chat.messages.transform'];
  const output = {
    messages: [{ info: { role: 'user' }, parts: [] }],
  };
  await transform({}, output);
  assert.strictEqual(output.messages[0].parts.length, 0, 'Should not add parts to empty message');
});

await test('does not double-inject bootstrap on already-transformed messages', async () => {
  const plugin = await SuperpowersPlugin({ client: {}, directory: '.' });
  const transform = plugin['experimental.chat.messages.transform'];
  const output = {
    messages: [{
      info: { role: 'user' },
      parts: [
        { type: 'text', text: '<EXTREMELY_IMPORTANT>Already injected</EXTREMELY_IMPORTANT>' },
        { type: 'text', text: 'User prompt' },
      ],
    }],
  };
  const partsBefore = output.messages[0].parts.length;
  await transform({}, output);
  assert.strictEqual(output.messages[0].parts.length, partsBefore, 'Should not inject again');
});

// ========== Summary ==========
console.log(`\n--- Results: ${passed} passed, ${failed} failed ---`);
if (failed > 0) process.exit(1);
