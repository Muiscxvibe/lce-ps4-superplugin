#!/usr/bin/env python3
"""Writes mod.json from scripts/lib/catalog.lua and the feature files (python3 -I tools/gen_manifest.py).
The config section lists every switch with its default, so `lce_modpack.py build` writes a commented config file."""
import json, os, re
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
cat = open(os.path.join(here, 'scripts', 'lib', 'catalog.lua'), encoding='utf-8').read()
updates = re.findall(r'\{id = "([a-z0-9_]+)", java = "([0-9.]+)", name = "([^"]+)"\}', cat)
features = re.findall(r'^\s*"([a-z0-9_]+/[a-z0-9_]+)",$', cat, re.M)
budget = dict((k, int(v)) for k, v in re.findall(r'(\w+) = (\d+)', cat[cat.index('C.BUDGET'):].split('\n')[0]))
config = {'backport.enabled': {'default': False, 'comment': 'Master switch. false = Backport registers nothing (README section 1)'}}
for uid, java, name in updates:
    config[f'update.{uid}'] = {'default': True, 'comment': f'Java {java} {name}'}
for path in features:
    src = open(os.path.join(here, 'scripts', 'updates', path + '.lua'), encoding='utf-8').read()
    fid = path.split('/')[1]
    title = re.search(r'title = "([^"]+)"', src).group(1)
    default = re.search(r'default = (true|false)', src).group(1) == 'true'
    config[f'feature.{fid}'] = {'default': default, 'comment': f'{title} ({path.split("/")[0]})'}
for k, v in budget.items():
    config[f'budget.{k}'] = {'default': v, 'min': 0, 'max': 1024, 'comment': f'Backport share of the shared SDK limit: {k}'}
config['ui.keybind'] = {'default': True, 'comment': 'Touch pad + R1 (hold) opens the settings screen'}
mod = {
    'format': 1, 'id': 'backport', 'name': 'Backport', 'version': '1.0.0', 'author': 'Flint & Steel',
    'target': 'CUSA00265-1.95',
    'description': 'Java Edition features from 1.14 to 26.3, opt-in: master switch off by default, toggles per update '
                   'and per feature (/backport or touch pad + R1).',
    'script_dir': 'scripts',
    'config': config,
}
with open(os.path.join(here, 'mod.json'), 'w', encoding='utf-8') as f:
    json.dump(mod, f, indent=1, ensure_ascii=False)
    f.write('\n')
print(len(config), 'config keys,', len(features), 'features')
