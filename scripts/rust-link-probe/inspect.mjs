import { readFileSync, writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const ideviceArchive = 'libidevice_ffi.a';
const geometryArchive = 'libelsepin_route_index_benchmark.a';
const geometryExports = ['_ep_index_create', '_ep_index_nearest', '_ep_index_destroy'];
const rustPanicSymbol = /rust_eh_personality|rust_begin_unwind|rust_panic_cleanup|rust_start_panic/;

export function prepareProject(project) {
  const existingLibraryPath = '          - "$(PROJECT_DIR)/Vendor/idevice"\n';
  const existingDeviceFlags = [
    '        OTHER_LDFLAGS[sdk=iphoneos*]:',
    '          - "$(inherited)"',
    '          - "-lidevice_ffi"',
    '          - "-lc++"',
    '          - "-lz"',
    '',
  ].join('\n');
  if (project.split(existingLibraryPath).length !== 2 || project.split(existingDeviceFlags).length !== 2) {
    throw new Error('project_settings_mismatch');
  }
  const extraFlags = ['-lelsepin_route_index_benchmark', ...geometryExports.map(symbol => `-Wl,-u,${symbol}`)];
  return project
    .replace(existingLibraryPath, `${existingLibraryPath}          - "$(PROJECT_DIR)/.build/rust-link-probe"\n`)
    .replace(existingDeviceFlags, `${existingDeviceFlags}${extraFlags.map(flag => `          - "${flag}"\n`).join('')}`);
}

export function verifyLinkMap(map) {
  const objectFiles = new Map();
  const liveSymbols = new Map([[ideviceArchive, new Set()], [geometryArchive, new Set()]]);
  let architecture;
  let section;

  for (const line of map.split(/\r?\n/)) {
    if (line.startsWith('# Arch:')) {
      architecture = line.slice('# Arch:'.length).trim();
    }
    if (line.startsWith('#')) {
      if (line.trimEnd().endsWith(':')) section = line.trimEnd();
      continue;
    }
    if (section === '# Object files:') {
      const entry = line.match(/^\s*\[\s*(\d+)\]\s+.*[/\\]([^/\\]+\.a)(?:\[\d+\])?\([^)]+\)\s*$/);
      if (entry) {
        const [, index, archive] = entry;
        objectFiles.set(index, archive);
      }
    }
    if (section === '# Symbols:') {
      const entry = line.match(/^\s*0x[\da-f]+\s+0x[\da-f]+\s+\[\s*(\d+)\]\s+(\S+)/i);
      if (entry) {
        const [, index, symbol] = entry;
        liveSymbols.get(objectFiles.get(index))?.add(symbol);
      }
    }
  }

  if (architecture !== 'arm64') throw new Error('unexpected_link_architecture');

  const idevice = liveSymbols.get(ideviceArchive);
  const geometry = liveSymbols.get(geometryArchive);
  if (!idevice.has('_idevice_error_free')) throw new Error('idevice_export_missing');
  if (!geometryExports.every(symbol => geometry.has(symbol))) throw new Error('geometry_export_missing');

  const countRuntimeSymbols = symbols => [...symbols].filter(symbol => rustPanicSymbol.test(symbol)).length;

  return {
    idevice_live_symbols: idevice.size,
    geometry_live_symbols: geometry.size,
    geometry_anchored_exports: geometryExports.length,
    idevice_panic_symbols: countRuntimeSymbols(idevice),
    geometry_panic_symbols: countRuntimeSymbols(geometry),
  };
}

export function summarizeBuildFailure(log) {
  const lines = log.split(/\r?\n/);
  return {
    duplicate_symbol_lines: lines.filter(line => /\bduplicate symbols?\b/i.test(line)).length,
    undefined_symbol_lines: lines.filter(line => /\bundefined symbols?\b/i.test(line)).length,
    rust_panic_symbol_lines: lines.filter(line => rustPanicSymbol.test(line)).length,
  };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [, , command, filename] = process.argv;
  try {
    const content = readFileSync(filename, 'utf8');
    if (command === 'prepare') {
      writeFileSync(filename, prepareProject(content));
    } else if (command === 'verify') {
      const metrics = verifyLinkMap(content);
      for (const [key, count] of Object.entries(metrics)) console.log(`${key}=${count}`);
      console.log('probe_status=passed');
    } else if (command === 'diagnostics') {
      const metrics = summarizeBuildFailure(content);
      for (const [key, count] of Object.entries(metrics)) console.log(`${key}=${count}`);
    } else {
      throw new Error('unknown_command');
    }
  } catch (error) {
    const fixedReasons = ['project_settings_mismatch', 'unexpected_link_architecture', 'idevice_export_missing', 'geometry_export_missing', 'unknown_command'];
    const reason = fixedReasons.includes(error.message) ? error.message : 'probe_io_error';
    console.error(`probe_check=failed reason=${reason}`);
    process.exitCode = 1;
  }
}
