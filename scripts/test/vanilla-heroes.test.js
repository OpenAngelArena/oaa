// Goes red when Valve adds a hero that OAA does not know about yet.
// kv-lib.js has a hand-written list of vanilla hero files, so before this test a new hero
// (Bex, Client 7020) was invisible to every other test, and it could not be picked because
// it was in no herolist.
// Fix: add the hero file URL to scripts/kv-lib.js and the hero to every herolist*.txt
// (plus heroes/<hero>.txt, npc_heroes_custom.txt, sparks.lua; see a recent hero like Largo).
const test = require('tape');
const request = require('request');
const fs = require('fs');
const path = require('path');

const NPC_HEROES = 'https://raw.githubusercontent.com/dotabuff/d2vpkr/refs/heads/master/dota/scripts/npc/npc_heroes.txt';
const npcDir = path.join(__dirname, '../../game/scripts/npc');
// Valve's base template and the demo-mode dummy are not pickable heroes
const NOT_HEROES = ['npc_dota_hero_base', 'npc_dota_hero_target_dummy'];

test('every vanilla hero is known to OAA', function (t) {
  request.get({ url: NPC_HEROES }, function (err, response, body) {
    t.notOk(err, 'fetched vanilla npc_heroes.txt');
    if (err) return t.end();
    const heroes = [];
    body.replace(/#base\s+"heroes\/(npc_dota_hero_\w+)\.txt"/g, function (m, hero) {
      if (!NOT_HEROES.includes(hero)) heroes.push(hero);
    });
    t.ok(heroes.length > 100, 'vanilla lists ' + heroes.length + ' hero files');

    const kvLib = fs.readFileSync(path.join(__dirname, '../kv-lib.js'), 'utf8');
    const herolists = fs.readdirSync(npcDir).filter(f => /^herolist.*\.txt$/.test(f));
    t.ok(herolists.length > 0, 'found ' + herolists.length + ' herolists');
    const lists = herolists.map(f => [f, fs.readFileSync(path.join(npcDir, f), 'utf8')]);

    heroes.forEach(function (hero) {
      t.ok(kvLib.includes('/heroes/' + hero + '.txt'), hero + ' is in the kv-lib.js vanilla hero URLs');
      lists.forEach(function ([file, text]) {
        t.ok(text.includes('"' + hero + '"'), hero + ' is in ' + file);
      });
    });
    t.end();
  });
});
