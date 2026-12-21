// Protocol-level test with a mock StikDebug debugserver. Run: node Tests/test_jit_script.js
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const root = path.join(__dirname, '..');
const script = fs.readFileSync(path.join(root, 'Resources/LuxeJIT.js'), 'utf8');
const extension = fs.readFileSync(path.join(root, 'Resources/UniversalJIT26Extension.js'), 'utf8');
const le = n => { const b = Buffer.alloc(8); b.writeBigUInt64LE(BigInt(n)); return b.toString('hex'); };
const brk = immediate => { const b = Buffer.alloc(4); b.writeUInt32LE((0xd4200000 | (immediate << 5)) >>> 0); return b.toString('hex'); };
const pc = 0x100000000n;
const extAddr = 0x200000000n;
const address = 0x123456789abcden; // exercise more than 40 address bits
const events = [
  { imm: 0x69, x0: 0x4000n, x1: 0n, x16: 0n }, // readiness probe
  { imm: 0xf00d, x0: extAddr, x1: BigInt(Buffer.byteLength(extension)), x16: 2n },
  { imm: 0xf00d, x0: 1n, x1: 0n, x16: 3n }, // detach after allocation
  { imm: 0x69, x0: 0x4000n, x1: 0n, x16: 0n }, // JVM allocation
];
const commands = [], prepared = [];
let current;
function send_command(cmd) {
  commands.push(cmd);
  if (cmd.startsWith('vAttach;')) return 'OK';
  if (cmd === 'c') {
    current = events.shift();
    assert.ok(current, 'unexpected continue');
    return `T05thread:1;20:${le(pc)};10:${le(current.x16)};00:${le(current.x0)};01:${le(current.x1)};`;
  }
  if (cmd === `m${pc.toString(16)},4`) return brk(current.imm);
  if (cmd.startsWith(`m${extAddr.toString(16)},`)) return Buffer.from(extension).toString('hex');
  if (cmd === '_M4000,rx') return address.toString(16);
  return 'OK';
}
vm.runInNewContext(script, {
  get_pid: () => 42, send_command, log: () => {},
  prepare_memory_region: (addr, len) => { prepared.push([addr, len]); return 'OK'; },
}, { timeout: 1000 });
assert.equal(events.length, 0);
assert.ok(commands.includes('P0=E0000069;thread:1;'), 'probe must return the expected sentinel');
assert.deepEqual(prepared, [[address, 0x4000n]]);
assert.ok(commands.includes(`P0=${le(address)};thread:1;`), 'allocated address must be returned intact');
assert.equal(commands.at(-1), 'D');
console.log('StikDebug custom JIT protocol test passed');
