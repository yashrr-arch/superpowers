/**
 * Unit tests for render-graphs.js pure functions.
 *
 * Tests extractDotBlocks, extractGraphBody, and combineGraphs
 * independent of graphviz (dot) availability.
 */

import assert from 'assert';
import path from 'path';
import { createRequire } from 'module';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);

const MODULE_PATH = path.join(__dirname, '../../skills/writing-skills/render-graphs.js');
const { extractDotBlocks, extractGraphBody, combineGraphs } = require(MODULE_PATH);

let passed = 0;
let failed = 0;

function test(name, fn) {
  try {
    fn();
    console.log(`  PASS: ${name}`);
    passed++;
  } catch (e) {
    console.log(`  FAIL: ${name}`);
    console.log(`    ${e.message}`);
    failed++;
  }
}

// ========== extractDotBlocks ==========
console.log('\n--- extractDotBlocks ---');

test('extracts a single dot block from markdown', () => {
  const md = 'Some text\n\n```dot\ndigraph Flow {\n  A -> B;\n}\n```\n\nMore text';
  const blocks = extractDotBlocks(md);
  assert.strictEqual(blocks.length, 1);
  assert.strictEqual(blocks[0].name, 'Flow');
  assert(blocks[0].content.includes('A -> B'));
});

test('extracts multiple dot blocks', () => {
  const md = [
    '# Title',
    '```dot',
    'digraph First {',
    '  A -> B;',
    '}',
    '```',
    'Middle text',
    '```dot',
    'digraph Second {',
    '  C -> D;',
    '}',
    '```',
  ].join('\n');
  const blocks = extractDotBlocks(md);
  assert.strictEqual(blocks.length, 2);
  assert.strictEqual(blocks[0].name, 'First');
  assert.strictEqual(blocks[1].name, 'Second');
});

test('returns empty array when no dot blocks exist', () => {
  const md = '# Title\n\nNo graphs here.\n\n```js\nconst x = 1;\n```\n';
  const blocks = extractDotBlocks(md);
  assert.strictEqual(blocks.length, 0);
});

test('falls back to graph_N name when digraph has no name', () => {
  const md = '```dot\n{\n  A -> B;\n}\n```\n';
  const blocks = extractDotBlocks(md);
  assert.strictEqual(blocks.length, 1);
  assert.strictEqual(blocks[0].name, 'graph_1');
});

test('handles digraph with underscored name', () => {
  const md = '```dot\ndigraph my_flow_chart {\n  rankdir=LR;\n  start -> end;\n}\n```\n';
  const blocks = extractDotBlocks(md);
  assert.strictEqual(blocks.length, 1);
  assert.strictEqual(blocks[0].name, 'my_flow_chart');
});

test('trims whitespace from extracted content', () => {
  const md = '```dot\n\n  digraph Trimmed {\n    A -> B;\n  }\n\n```\n';
  const blocks = extractDotBlocks(md);
  assert.strictEqual(blocks.length, 1);
  assert(blocks[0].content.startsWith('digraph'), 'Content should be trimmed');
  assert(!blocks[0].content.startsWith('\n'), 'Leading newline should be trimmed');
});

test('ignores non-dot code blocks', () => {
  const md = [
    '```javascript',
    'const x = "digraph NotThis { A -> B; }";',
    '```',
    '```dot',
    'digraph Real {',
    '  X -> Y;',
    '}',
    '```',
    '```python',
    'print("hello")',
    '```',
  ].join('\n');
  const blocks = extractDotBlocks(md);
  assert.strictEqual(blocks.length, 1);
  assert.strictEqual(blocks[0].name, 'Real');
});

// ========== extractGraphBody ==========
console.log('\n--- extractGraphBody ---');

test('extracts body from a digraph', () => {
  const dot = 'digraph Flow {\n  rankdir=LR;\n  A -> B;\n  B -> C;\n}';
  const body = extractGraphBody(dot);
  assert(body.includes('A -> B'), 'Should include nodes/edges');
  assert(!body.includes('rankdir'), 'Should strip rankdir');
});

test('returns empty string for non-digraph content', () => {
  const body = extractGraphBody('not a graph at all');
  assert.strictEqual(body, '');
});

test('strips rankdir lines from body', () => {
  const dot = 'digraph Test {\n  rankdir=TB;\n  A -> B;\n  rankdir = LR;\n  C -> D;\n}';
  const body = extractGraphBody(dot);
  assert(!body.match(/rankdir/), 'All rankdir lines should be removed');
  assert(body.includes('A -> B'));
  assert(body.includes('C -> D'));
});

test('handles digraph with attributes and subgraphs', () => {
  const dot = [
    'digraph Complex {',
    '  rankdir=TB;',
    '  node [shape=box];',
    '  A [label="Start"];',
    '  A -> B;',
    '  subgraph cluster_0 {',
    '    B -> C;',
    '  }',
    '}',
  ].join('\n');
  const body = extractGraphBody(dot);
  assert(body.includes('node [shape=box]'));
  assert(body.includes('A [label="Start"]'));
  assert(body.includes('subgraph cluster_0'));
});

test('handles empty digraph body', () => {
  const dot = 'digraph Empty {\n}';
  const body = extractGraphBody(dot);
  assert.strictEqual(body, '');
});

// ========== combineGraphs ==========
console.log('\n--- combineGraphs ---');

test('combines multiple blocks into a single digraph', () => {
  const blocks = [
    { name: 'Phase1', content: 'digraph Phase1 {\n  rankdir=LR;\n  A -> B;\n}' },
    { name: 'Phase2', content: 'digraph Phase2 {\n  rankdir=TB;\n  C -> D;\n}' },
  ];
  const combined = combineGraphs(blocks, 'test_skill');
  assert(combined.startsWith('digraph test_skill_combined {'), 'Should use skill name');
  assert(combined.includes('rankdir=TB'), 'Should set top-level rankdir');
  assert(combined.includes('compound=true'));
  assert(combined.includes('subgraph cluster_0'));
  assert(combined.includes('subgraph cluster_1'));
  assert(combined.includes('label="Phase1"'));
  assert(combined.includes('label="Phase2"'));
  assert(combined.includes('A -> B'));
  assert(combined.includes('C -> D'));
});

test('handles single block combination', () => {
  const blocks = [
    { name: 'Only', content: 'digraph Only {\n  X -> Y;\n}' },
  ];
  const combined = combineGraphs(blocks, 'single');
  assert(combined.includes('digraph single_combined'));
  assert(combined.includes('subgraph cluster_0'));
  assert(combined.includes('X -> Y'));
});

test('strips individual rankdir but sets global one', () => {
  const blocks = [
    { name: 'A', content: 'digraph A {\n  rankdir=LR;\n  X -> Y;\n}' },
  ];
  const combined = combineGraphs(blocks, 'test');
  const rankdirMatches = combined.match(/rankdir/g);
  assert.strictEqual(rankdirMatches.length, 1, 'Should have exactly one rankdir (the global one)');
  assert(combined.includes('rankdir=TB'), 'Global rankdir should be TB');
});

test('handles empty blocks array', () => {
  const combined = combineGraphs([], 'empty');
  assert(combined.includes('digraph empty_combined'));
});

// ========== Summary ==========
console.log(`\n--- Results: ${passed} passed, ${failed} failed ---`);
if (failed > 0) process.exit(1);
