import fs from 'node:fs';

const env = process.env;
const req = {
  instance: env.SRT_INSTANCE,
  hostHome: env.SRT_HOST_HOME,
  hostRuntimeDir: env.SRT_HOST_RUNTIME_DIR,
  xSocket: env.SRT_X_SOCKET,
  out: env.SRT_OUT,
  template: env.SRT_TEMPLATE,
  shareConfig: env.SRT_SHARE_CONFIG,
  devShare: env.SRT_DEV_SHARE === '1',
  devHome: env.SRT_DEV_HOME || '',
  homedir: env.SRT_HOMEDIR,
  allowedDomains: (env.SRT_ALLOWED_DOMAINS || '').split(',').map((s) => s.trim()).filter(Boolean),
};

const exists = (path) => {
  try {
    fs.accessSync(path);
    return true;
  } catch {
    return false;
  }
};

const addUnique = (list, path) => {
  if (path && !list.includes(path)) list.push(path);
};

const template = fs.readFileSync(req.template, 'utf8')
  .replaceAll('__INSTANCE__', req.instance)
  .replaceAll('__HOST_HOME__', req.hostHome)
  .replaceAll('__HOST_RUNTIME_DIR__', req.hostRuntimeDir)
  .replaceAll('__X_SOCKET__', req.xSocket);
const settings = JSON.parse(template);

addUnique(settings.filesystem.allowWrite, req.homedir);
if (req.devHome) addUnique(settings.filesystem.allowWrite, `/data/sandboxes/${req.devHome}/home`);

if (req.devShare) {
  const share = JSON.parse(fs.readFileSync(req.shareConfig, 'utf8'));
  for (const path of share.write) if (exists(path)) addUnique(settings.filesystem.allowWrite, path);
  for (const path of share.read) if (exists(path)) addUnique(settings.filesystem.allowRead, path);
  for (const domain of share.domains) addUnique(settings.network.allowedDomains, domain);
}

const denyWrite = (env.SRT_DENY_WRITE || '').split('\n').map((s) => s.trim()).filter(Boolean);
for (const path of denyWrite) addUnique(settings.filesystem.denyWrite, path);

for (const domain of req.allowedDomains) addUnique(settings.network.allowedDomains, domain);

if (env.SRT_OPEN_NETWORK !== '0') {
  addUnique(settings.network.allowedDomains, '*');
  settings.network.deniedResolvedAddresses = [
    '10.0.0.0/8',
    '172.16.0.0/12',
    '192.168.0.0/16',
    '100.64.0.0/10',
    'fc00::/7',
  ];
}

fs.writeFileSync(req.out, JSON.stringify(settings, null, 2) + '\n');
