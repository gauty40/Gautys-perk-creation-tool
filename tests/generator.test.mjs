import fs from 'node:fs';import assert from 'node:assert/strict';import {createRequire} from 'node:module';import {fileURLToPath} from 'node:url';import path from 'node:path';import {buildProject,parsePerk,catalog,PATHS,DIRS,isScript,GPCT_FOOTER,stampPerkScript,text,authorScript,zipFiles,unzipFiles,savedSettingNames} from '../assets/generator.mjs';
const here=path.dirname(fileURLToPath(import.meta.url)),root=path.resolve(here,'..'),require=createRequire(import.meta.url),lua=require('../assets/vendor/luaparse.cjs');
const manifest=JSON.parse(fs.readFileSync(root+'/baselines/manifest.json'));const baseline=new Map(manifest.files.map(f=>[f.path,new Uint8Array(fs.readFileSync(root+'/'+f.url))]));const template=text(baseline.get('perk_template.gsc.template'));
const bundled=catalog(text(baseline.get(PATHS.lua)));
assert(!bundled.some(p=>p.id==='vitality'||p.name==='Vitality'));
assert(!baseline.has(DIRS.scripts+'perk_vitality.gsc'));
assert(!baseline.has(DIRS.lua+'bo7_vitality_icon_post.lua'));
assert(text(baseline.get('REMOVED_PERKS.txt')).includes(DIRS.scripts+'perk_vitality.gsc'));
assert.equal(bundled.find(p=>p.id==='twin_spirit')?.name,'Twin Shot');
const twin=parsePerk(text(baseline.get(DIRS.scripts+'perk_twin_spirit.gsc')));
assert.equal(twin.name,'Twin Shot');
assert.equal(twin.icon,'ui_icon_perks_twin_shot');
assert(baseline.has(DIRS.images+twin.icon+'.png'));
assert.equal(Buffer.from(baseline.get(DIRS.images+twin.icon+'.png')).subarray(0,8).toString('hex'),'89504e470d0a1a0a');
const bundledProject=buildProject(baseline);
assert(!bundledProject.perks.some(p=>p.id==='vitality'));
assert(!bundledProject.files.has(DIRS.scripts+'perk_vitality.gsc'));
assert.equal(bundledProject.perks.find(p=>p.id==='twin_spirit')?.name,'Twin Shot');
assert.deepEqual(bundledProject.files.get(DIRS.images+twin.icon+'.png'),baseline.get(DIRS.images+twin.icon+'.png'));
for(const [key,value] of bundledProject.files){if(!isScript(key)||key===PATHS.manager)continue;try{parsePerk(text(value),key);}catch{continue;}assert(text(value).trimEnd().endsWith(GPCT_FOOTER),key+' lacks footer');assert.equal(text(value).split(GPCT_FOOTER).length,2,key+' has duplicate footer');}
assert(!text(bundledProject.files.get(PATHS.manager)).includes(GPCT_FOOTER));
assert.equal(stampPerkScript(stampPerkScript('perk body\r\n')), 'perk body\r\n'+GPCT_FOOTER+'\r\n');
let source=template.replaceAll('template_perk','web_test').replace('def["code"] = 100;','def["code"] = 101;');const script={filename:'perk_web_test.gsc',source};
let result=buildProject(baseline,{scripts:[script]});assert.equal(result.perks.length,catalog(text(baseline.get(PATHS.lua))).length+1);lua.parse(text(result.files.get(PATHS.lua)),{luaVersion:'5.1'});assert(text(result.files.get(PATHS.manager)).includes('function cp_receive_generated_web_test( channel, value )'));assert(text(result.files.get(PATHS.manager)).includes('self cp_receive_generated_web_test( channel, menuitemindex )'));assert(savedSettingNames(text(result.files.get(PATHS.persist)),text(result.files.get(PATHS.manager))).includes('bo7_cp_off_web_test'));assert(![...result.files.keys()].some(k=>k.endsWith('mp_bo6_store.gsc')));assert(result.files.has(DIRS.scripts+'perk_web_test.gsc'));
assert(text(result.files.get(DIRS.scripts+'perk_web_test.gsc')).trimEnd().endsWith(GPCT_FOOTER));
let reapply=buildProject(result.files,{scripts:[script]});assert.equal(catalog(text(reapply.files.get(PATHS.lua))).filter(p=>p.id==='web_test').length,1);lua.parse(text(reapply.files.get(PATHS.lua)),{luaVersion:'5.1'});
assert.equal(text(reapply.files.get(DIRS.scripts+'perk_web_test.gsc')).split(GPCT_FOOTER).length,2);
let removed=buildProject(reapply.files,{remove:['web_test']});assert(!catalog(text(removed.files.get(PATHS.lua))).some(p=>p.id==='web_test'));assert(savedSettingNames(text(removed.files.get(PATHS.persist)),text(removed.files.get(PATHS.manager))).includes('bo7_cp_off_web_test'));lua.parse(text(removed.files.get(PATHS.lua)),{luaVersion:'5.1'});
let majorOnly=source.replaceAll('web_test','web_major').replace('= 101;','= 102;').replace(/^\/\/ @augment minor.*\r?\n/gm,'');let plain=source.replaceAll('web_test','web_plain').replace('= 101;','= 103;').replace(/^\/\/ @augment.*\r?\n/gm,'');let multi=buildProject(baseline,{scripts:[script,{source:majorOnly,filename:'perk_web_major.gsc'},{source:plain,filename:'perk_web_plain.gsc'}]});lua.parse(text(multi.files.get(PATHS.lua)),{luaVersion:'5.1'});assert(savedSettingNames(text(multi.files.get(PATHS.persist)),text(multi.files.get(PATHS.manager))).includes('bo7_cp_off_web_plain'));const allocatedMajor=/@coop_sync web_major (\d+)/.exec(text(multi.files.get(PATHS.manager)));assert(allocatedMajor);assert(![9000,10000,11000,12000,21000,23000,24000].includes(+allocatedMajor[1]));
assert.throws(()=>buildProject(baseline,{scripts:[{source:source.replace('= 101;','= 71;'),filename:'collision.gsc'}]}),/already used/);assert.throws(()=>buildProject(baseline,{scripts:[script,script]}),/Duplicate/);
const packed=zipFiles(multi.files),unpacked=await unzipFiles(packed.buffer);assert.equal(unpacked.size,multi.files.size);for(const[k,v]of multi.files)assert.deepEqual(new Uint8Array(Buffer.from(typeof v==='string'?v:v)),unpacked.get(k));
fs.mkdirSync(root+'/tests/generated',{recursive:true});for(const name of Object.values(PATHS)){fs.writeFileSync(root+'/tests/generated/'+path.basename(name),text(multi.files.get(name)));}fs.writeFileSync(root+'/tests/generated/perk_web_test.gsc',source);
console.log('PASS: add, reapply, remove, multi-perk, major-only/plain, reserved sync ranges, collision checks, Lua syntax and ZIP round trip.');

for(const existing of catalog(text(baseline.get(PATHS.lua)))){
 const removed=buildProject(baseline,{remove:[existing.id]});lua.parse(text(removed.files.get(PATHS.lua)),{luaVersion:'5.1'});
 const source=[...baseline].find(([key,value])=>key.endsWith('.gsc')&&key.includes('/perk_')&&(()=>{try{return parsePerk(text(value),key).id===existing.id;}catch{return false;}})());
 if(source){const updated=buildProject(baseline,{scripts:[{filename:source[0].split('/').pop(),source:text(source[1])}]});lua.parse(text(updated.files.get(PATHS.lua)),{luaVersion:'5.1'});}
}
const empty=buildProject(baseline,{remove:catalog(text(baseline.get(PATHS.lua))).map(p=>p.id)});lua.parse(text(empty.files.get(PATHS.lua)),{luaVersion:'5.1'});fs.writeFileSync(root+'/tests/generated/empty_manager.gsc',text(empty.files.get(PATHS.manager)));console.log('PASS: remove/reapply every bundled perk and remove all perks.');
const authored=authorScript(template,{id:'author_test',code:104,name:'Author Test',creator:'Someone',description:'A working example',price:2500});assert.equal(parsePerk(authored).code,104);assert.equal(parsePerk(authored).creator,'Someone');
for(const existing of catalog(text(baseline.get(PATHS.lua)))){
 const source=[...baseline].find(([key,value])=>key.endsWith('.gsc')&&key.includes('/perk_')&&(()=>{try{return parsePerk(text(value),key).id===existing.id;}catch{return false;}})());
 if(!source)continue;
 const before=text(baseline.get(PATHS.lua));const oldOffset=new RegExp('key = "'+existing.id+'",[\\s\\S]*?minorLootOffset = (\\d+)').exec(before);const oldRow=new RegExp('key = "'+existing.id+'",[\\s\\S]*?lootBase = (\\d+)').exec(before);
 const updated=buildProject(baseline,{scripts:[{filename:source[0].split('/').pop(),source:text(source[1])}]});
 const after=text(updated.files.get(PATHS.lua));const newRow=new RegExp('key = "'+existing.id+'",[\\s\\S]*?minorLootOffset = (\\d+), lootBase = (\\d+)').exec(after);
 if(oldRow&&newRow){const row=before.slice(before.indexOf('key = "'+existing.id+'",'));const until=row.indexOf('},');const localOffset=/minorLootOffset = (\d+)/.exec(row.slice(0,until));assert.equal(+newRow[1],localOffset?+localOffset[1]:5);assert.equal(+newRow[2],+oldRow[1]);}
}
console.log('PASS: author form metadata and existing perk loot-ID/offset preservation.');

const cherrySource=text(baseline.get(DIRS.scripts+"perk_electric_cherry.gsc"));const cherryReapply=buildProject(baseline,{scripts:[{filename:"perk_electric_cherry.gsc",source:cherrySource}]});assert(text(cherryReapply.files.get(PATHS.lua)).includes('icon = "ui_icons_perks_zm_electric_cherry_full", hudIcon = "ui_icons_perks_zm_electric_cherry"'));for(const project of [multi,empty,cherryReapply]){const ast=lua.parse(text(project.files.get(PATHS.lua)),{luaVersion:"5.1",scope:true});function visit(node){if(!node||typeof node!=="object")return;if(node.type==="Identifier"&&node.name==="AUGMENT_MINOR_OFFSET")assert.equal(node.isLocal,true);for(const value of Object.values(node))if(Array.isArray(value))value.forEach(visit);else if(value&&typeof value==="object")visit(value);}visit(ast);}console.log("PASS: Electric Cherry menu/HUD separation and scoped minor-offset fallback after generation/removal.");
// 23 extra perks (the co-op system's target is at least 15 more than the 8 originals): plain and with augments.
{const extra=[];for(let i=1;i<=23;i++){let s=template.replaceAll('template_perk','bulk_'+i).replace('def["code"] = 100;','def["code"] = '+(i<=20?i:40+i)+';');if(i%2)s=s.replace(/^\/\/ @augment.*\r?\n/gm,'');extra.push({filename:'perk_bulk_'+i+'.gsc',source:s});}
 const bulk=buildProject(baseline,{scripts:extra});const perks=catalog(text(bulk.files.get(PATHS.lua)));assert.equal(perks.length,catalog(text(baseline.get(PATHS.lua))).length+23);assert.equal(new Set(perks.map(p=>p.code)).size,perks.length);
 lua.parse(text(bulk.files.get(PATHS.lua)),{luaVersion:'5.1'});lua.parse(text(bulk.files.get(PATHS.persist)),{luaVersion:'5.1'});
 const names=savedSettingNames(text(bulk.files.get(PATHS.persist)),text(bulk.files.get(PATHS.manager)));const before=savedSettingNames(text(baseline.get(PATHS.persist)),text(baseline.get(PATHS.manager)));assert.deepEqual(names.slice(0,before.length),before);assert.equal(names.length,before.length+23+11);
 const manager=text(bulk.files.get(PATHS.manager));assert(!/purchase_custom_perk\( "bulk_/.test(manager));for(let i=2;i<=23;i+=2)assert(manager.includes('cp_receive_generated_bulk_'+i+'('));
 const again=buildProject(bulk.files,{scripts:extra});assert.equal(savedSettingNames(text(again.files.get(PATHS.persist)),text(again.files.get(PATHS.manager))).length,names.length);
 const gone=buildProject(bulk.files,{remove:['bulk_3']});assert.deepEqual(savedSettingNames(text(gone.files.get(PATHS.persist)),text(gone.files.get(PATHS.manager))),names);assert(!catalog(text(gone.files.get(PATHS.lua))).some(p=>p.id==='bulk_3'));}
assert(parsePerk(template.replaceAll('template_perk','high_code').replace('= 100;','= 2299;')).code===2299);assert.throws(()=>parsePerk(template.replaceAll('template_perk','too_high').replace('= 100;','= 2300;')),/1 to 2299/);
{const jugSource=[...baseline].find(([k])=>k===DIRS.scripts+'perk_jug2.gsc');const jug=buildProject(baseline,{scripts:[{filename:'perk_jug2.gsc',source:text(jugSource[1])}]});assert(text(jug.files.get(PATHS.manager)).includes('if (self.cp_jug2_major == 4) self.cp_jug2_major = 0;'),'Roo Brew route kept on reapply');assert.equal(text(jug.files.get(PATHS.manager)).split('// BEGIN GENERATED COOP jug2').length,2);
 const old=text(baseline.get(PATHS.manager)).replaceAll('\r\n','\n');const tort=buildProject(baseline,{scripts:[{filename:'perk_tortoise.gsc',source:text(baseline.get(DIRS.scripts+'perk_tortoise.gsc'))}]});const tm=text(tort.files.get(PATHS.manager));if(/function cp_receive_generated_tortoise/.test(old))assert(tm.includes('function cp_receive_generated_tortoise( channel, value )')&&tm.split('// BEGIN GENERATED COOP tortoise').length===2);}
console.log('PASS: 23 extra perks (codes, Lua syntax, append-only saved settings in step, no per-perk purchase branches, reapply and remove).');
