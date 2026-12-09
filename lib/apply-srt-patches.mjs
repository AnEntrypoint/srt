import fs from 'node:fs';

const srcRoot = '/data/workspace/srt/vendor/sandbox-runtime/src/sandbox';
const distRoots = [
  '/data/cache/srt-runtime/node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox',
  '/data/workspace/srt/node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox',
];

const rules = {
  domainJs: {
    marker: "hostPattern === '*'",
    find: `export function isValidAllowedDomainEntry(val) {
    return (hasValidIpv6Bracketing(val) &&
        isValidDomainPattern(splitDomainPatternPort(val).hostPattern));
}`,
    replace: `export function isValidAllowedDomainEntry(val) {
    const { hostPattern } = splitDomainPatternPort(val);
    return (hasValidIpv6Bracketing(val) &&
        (hostPattern === '*' || isValidDomainPattern(hostPattern)));
}`,
  },
  domainTs: {
    marker: "hostPattern === '*'",
    find: `export function isValidAllowedDomainEntry(val: string): boolean {
  return (
    hasValidIpv6Bracketing(val) &&
    isValidDomainPattern(splitDomainPatternPort(val).hostPattern)
  )
}`,
    replace: `export function isValidAllowedDomainEntry(val: string): boolean {
  const { hostPattern } = splitDomainPatternPort(val)
  return (
    hasValidIpv6Bracketing(val) &&
    (hostPattern === '*' || isValidDomainPattern(hostPattern))
  )
}`,
  },
  managerJs: {
    marker: "stripDomainPatternPort(allowedDomain) === '*'",
    find: `    for (const allowedDomain of config.network.allowedDomains) {
        if (matchesDomainPatternWithPort(canonicalHost, port, allowedDomain)) {`,
    replace: `    for (const allowedDomain of config.network.allowedDomains) {
        if (stripDomainPatternPort(allowedDomain) === '*' && isIP(canonicalHost) !== 0)
            continue;
        if (matchesDomainPatternWithPort(canonicalHost, port, allowedDomain)) {`,
    importLine: "import { isIP } from 'node:net';\n",
  },
  managerTs: {
    marker: "stripDomainPatternPort(allowedDomain) === '*'",
    find: `  for (const allowedDomain of config.network.allowedDomains) {
    if (matchesDomainPatternWithPort(canonicalHost, port, allowedDomain)) {`,
    replace: `  for (const allowedDomain of config.network.allowedDomains) {
    if (stripDomainPatternPort(allowedDomain) === '*' && isIP(canonicalHost) !== 0) continue
    if (matchesDomainPatternWithPort(canonicalHost, port, allowedDomain)) {`,
    importLine: "import { isIP } from 'node:net'\n",
  },
  devJs: {
    marker: "existsSync('/dev/dri')",
    find: `        bwrapArgs.push('--dev', '/dev');`,
    replace: `        bwrapArgs.push('--dev', '/dev');
        if (fs.existsSync('/dev/dri'))
            bwrapArgs.push('--dev-bind', '/dev/dri', '/dev/dri');
        if (fs.existsSync('/dev/kfd'))
            bwrapArgs.push('--dev-bind', '/dev/kfd', '/dev/kfd');`,
  },
  devTs: {
    marker: "existsSync('/dev/dri')",
    find: `    bwrapArgs.push('--dev', '/dev')`,
    replace: `    bwrapArgs.push('--dev', '/dev')

    if (fs.existsSync('/dev/dri')) {
      bwrapArgs.push('--dev-bind', '/dev/dri', '/dev/dri')
    }
    if (fs.existsSync('/dev/kfd')) {
      bwrapArgs.push('--dev-bind', '/dev/kfd', '/dev/kfd')
    }`,
  },
  devNvJs: {
    marker: "'/dev/nvidia-caps'",
    find: `        if (fs.existsSync('/dev/kfd'))`,
    replace: `        for (const dev of ['/dev/nvidiactl', '/dev/nvidia-uvm', '/dev/nvidia-uvm-tools', '/dev/nvidia-modeset', '/dev/nvidia0', '/dev/nvidia1', '/dev/nvidia-caps'])
            if (fs.existsSync(dev))
                bwrapArgs.push('--dev-bind', dev, dev);
        if (fs.existsSync('/dev/kfd'))`,
  },
  devNvTs: {
    marker: "'/dev/nvidia-caps'",
    find: `    if (fs.existsSync('/dev/kfd')) {`,
    replace: `    for (const dev of ['/dev/nvidiactl', '/dev/nvidia-uvm', '/dev/nvidia-uvm-tools', '/dev/nvidia-modeset', '/dev/nvidia0', '/dev/nvidia1', '/dev/nvidia-caps']) {
      if (fs.existsSync(dev)) {
        bwrapArgs.push('--dev-bind', dev, dev)
      }
    }
    if (fs.existsSync('/dev/kfd')) {`,
  },
};

rules.guardJs = {
  marker: 'kept.splice(0, kept.length, ...v4)',
  find: '            const first = kept[0];',
  replace: '            const first = kept.find(a => a.family === 4) ?? kept[0];',
};
rules.guardTs = {
  marker: 'kept.splice(0, kept.length, ...v4)',
  find: '        const first = kept[0]',
  replace: '        const first = kept.find(a => a.family === 4) ?? kept[0]',
};
rules.guardV4Js = {
  marker: 'kept.splice(0, kept.length, ...v4)',
  find: '            const first = kept.find(a => a.family === 4) ?? kept[0];',
  replace: '            const v4 = kept.filter(a => a.family === 4);\n            if (v4.length)\n                kept.splice(0, kept.length, ...v4);\n            const first = kept[0];',
};
rules.guardV4Ts = {
  marker: 'kept.splice(0, kept.length, ...v4)',
  find: '        const first = kept.find(a => a.family === 4) ?? kept[0]',
  replace: '        const v4 = kept.filter(a => a.family === 4)\n        if (v4.length) kept.splice(0, kept.length, ...v4)\n        const first = kept[0]',
};
rules.directRestrictJs = {
  marker: 'hasNetworkConfig && process.env.SRT_DIRECT_NETWORK',
  find: '    const needsNetworkRestriction = hasNetworkConfig;',
  replace: "    const needsNetworkRestriction = hasNetworkConfig && process.env.SRT_DIRECT_NETWORK !== '1';",
};
rules.directProxyJs = {
  marker: 'const needsNetworkProxy = hasNetworkConfig && process.env.SRT_DIRECT_NETWORK',
  find: '    const needsNetworkProxy = hasNetworkConfig;',
  replace: "    const needsNetworkProxy = hasNetworkConfig && process.env.SRT_DIRECT_NETWORK !== '1';",
};
rules.directRestrictTs = {
  marker: 'hasNetworkConfig && process.env.SRT_DIRECT_NETWORK',
  find: 'const needsNetworkRestriction = hasNetworkConfig\n',
  replace: "const needsNetworkRestriction = hasNetworkConfig && process.env.SRT_DIRECT_NETWORK !== '1'\n",
};
rules.directProxyTs = {
  marker: 'const needsNetworkProxy = hasNetworkConfig && process.env.SRT_DIRECT_NETWORK',
  find: 'const needsNetworkProxy = hasNetworkConfig\n',
  replace: "const needsNetworkProxy = hasNetworkConfig && process.env.SRT_DIRECT_NETWORK !== '1'\n",
};

const targets = [];
for (const root of distRoots) {
  targets.push({ file: root + '/domain-pattern.js', rule: rules.domainJs });
  targets.push({ file: root + '/sandbox-manager.js', rule: rules.managerJs });
  targets.push({ file: root + '/sandbox-manager.js', rule: rules.directRestrictJs });
  targets.push({ file: root + '/sandbox-manager.js', rule: rules.directProxyJs });
  targets.push({ file: root + '/linux-sandbox-utils.js', rule: rules.devJs });
  targets.push({ file: root + '/linux-sandbox-utils.js', rule: rules.devNvJs });
}
for (const root of distRoots) {
  targets.push({ file: root + '/resolved-address-guard.js', rule: rules.guardJs });
  targets.push({ file: root + '/resolved-address-guard.js', rule: rules.guardV4Js });
}
targets.push({ file: srcRoot + '/resolved-address-guard.ts', rule: rules.guardTs });
targets.push({ file: srcRoot + '/resolved-address-guard.ts', rule: rules.guardV4Ts });
targets.push({ file: srcRoot + '/domain-pattern.ts', rule: rules.domainTs });
targets.push({ file: srcRoot + '/sandbox-manager.ts', rule: rules.managerTs });
targets.push({ file: srcRoot + '/sandbox-manager.ts', rule: rules.directRestrictTs });
targets.push({ file: srcRoot + '/sandbox-manager.ts', rule: rules.directProxyTs });
targets.push({ file: srcRoot + '/linux-sandbox-utils.ts', rule: rules.devTs });
targets.push({ file: srcRoot + '/linux-sandbox-utils.ts', rule: rules.devNvTs });

for (const item of targets) {
  if (!fs.existsSync(item.file)) continue;
  let text = fs.readFileSync(item.file, 'utf8');
  if (text.includes(item.rule.marker)) continue;
  if (!text.includes(item.rule.find)) continue;
  if (item.rule.importLine && !text.includes("from 'node:net'")) {
    text = item.rule.importLine + text;
  }
  fs.writeFileSync(item.file, text.replace(item.rule.find, item.rule.replace));
  console.log('patched ' + item.file);
}
