import assert from 'node:assert/strict';
import test from 'node:test';
import { prepareProject, summarizeBuildFailure, verifyLinkMap } from './inspect.mjs';

const projectSettings = `        LIBRARY_SEARCH_PATHS:
          - "$(inherited)"
          - "$(PROJECT_DIR)/Vendor/idevice"
        OTHER_LDFLAGS:
          - "$(inherited)"
          - "-lidevice_ffi"
          - "-lc++"
          - "-lz"
        OTHER_LDFLAGS[sdk=iphoneos*]:
          - "$(inherited)"
          - "-lidevice_ffi"
          - "-lc++"
          - "-lz"
        SWIFT_INCLUDE_PATHS: "$(PROJECT_DIR)/Vendor/idevice"
`;

const linkMap = `# Path: /tmp/Elsepin Link/Locus
# Arch: arm64
# Object files:
[  0] linker synthesized
[  1] /tmp/Elsepin Link/Locus.o
[  2] /tmp/Elsepin Link/libidevice_ffi.a(idevice_ffi.o)
[  3] /tmp/Elsepin Link/libelsepin_route_index_benchmark.a(geometry.o)
# Sections:
# Address Size Segment Section
0x100010000 0x2000 __TEXT __text
# Symbols:
# Address Size File Name
0x100010010 0x10 [  2] _idevice_error_free
0x100010020 0x10 [  3] _ep_index_create
0x100010030 0x10 [  3] _ep_index_nearest
0x100010040 0x10 [  3] _ep_index_destroy
0x100010050 0x10 [  3] _rust_eh_personality
# Dead Stripped Symbols:
# Address Size File Name
<<dead>> 0x10 [  2] _rust_eh_personality
`;

test('appends only the probe library path and device flags', () => {
  const patched = prepareProject(projectSettings);
  const additions = [
    '          - "$(PROJECT_DIR)/.build/rust-link-probe"\n',
    '          - "-lelsepin_route_index_benchmark"\n',
    '          - "-Wl,-u,_ep_index_create"\n',
    '          - "-Wl,-u,_ep_index_nearest"\n',
    '          - "-Wl,-u,_ep_index_destroy"\n',
  ];
  let restored = patched;
  for (const addition of additions) {
    assert.equal(restored.split(addition).length, 2);
    restored = restored.replace(addition, '');
  }
  assert.equal(restored, projectSettings);
  assert.ok(patched.indexOf(additions[1]) > patched.indexOf('OTHER_LDFLAGS[sdk=iphoneos*]'));
  assert.throws(() => prepareProject(projectSettings.replace('-lz', '-lfoo').replace('-lz', '-lfoo')), /project_settings_mismatch/);
});

test('counts live symbols owned by each archive and tolerates CRLF', () => {
  assert.deepEqual(verifyLinkMap(linkMap.replaceAll('\n', '\r\n')), {
    idevice_live_symbols: 1,
    geometry_live_symbols: 4,
    geometry_anchored_exports: 3,
    idevice_panic_symbols: 0,
    geometry_panic_symbols: 1,
  });
});

test('accepts indexed archive members in the same link-map format', () => {
  const indexedMap = linkMap.replaceAll('.a(', '.a[12](');
  assert.deepEqual(verifyLinkMap(indexedMap), verifyLinkMap(linkMap));
});

test('rejects a live idevice export supplied by an app object', () => {
  const wrongOwner = linkMap.replace('[  2] _idevice_error_free', '[  1] _idevice_error_free');
  assert.throws(() => verifyLinkMap(wrongOwner), /idevice_export_missing/);
});

test('rejects a geometry export that appears only in the dead-stripped section', () => {
  const line = '0x100010040 0x10 [  3] _ep_index_destroy\n';
  const deadOnly = `${linkMap.replace(line, '')}${line}`;
  assert.throws(() => verifyLinkMap(deadOnly), /geometry_export_missing/);
});

test('rejects an absent geometry archive and a matching substring in an archive name', () => {
  for (const archive of ['unexpected.a', 'other-libelsepin_route_index_benchmark.a']) {
    assert.throws(() => verifyLinkMap(linkMap.replace('libelsepin_route_index_benchmark.a', archive)), /geometry_export_missing/);
  }
});

test('rejects an unexpected link architecture', () => {
  assert.throws(() => verifyLinkMap(linkMap.replace('arm64', 'x86_64')), /unexpected_link_architecture/);
});

test('summarizes linker failures with fixed counts', () => {
  const log = `duplicate symbol '_rust_eh_personality' in:
    /tmp/probe/private/path/idevice.o
ld: 1 duplicate symbol
Undefined symbols for architecture arm64:
  '_ep_index_create', referenced from:
clang: error: linker command failed with exit code 1
`;
  assert.deepEqual(summarizeBuildFailure(log), {
    duplicate_symbol_lines: 2,
    undefined_symbol_lines: 1,
    rust_panic_symbol_lines: 1,
  });
});
