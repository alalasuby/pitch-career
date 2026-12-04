import { readFile, writeFile } from 'node:fs/promises';

const fromProject = path => new URL(`../${path}`, import.meta.url);
const [template, balance] = await Promise.all([
  readFile(fromProject('preview/index.template.html'), 'utf8'),
  readFile(fromProject('assets/game_balance.json'), 'utf8'),
]);
const data = JSON.stringify(JSON.parse(balance)).replaceAll('<', '\\u003c');
await writeFile(fromProject('pitch-career.html'), template.replace('/* GAME_BALANCE */', () => data));
