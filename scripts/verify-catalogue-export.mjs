#!/usr/bin/env node
'use strict';
import fs from 'node:fs';
import path from 'node:path';
const root=path.resolve(process.cwd(),'docs','architecture','catalogue-export-2026-12-25');
const expected={
  "schemas": 2,
  "relations": 95,
  "columns": 1072,
  "constraints": 481,
  "policies": 118,
  "views": 25,
  "functions": 131,
  "indexes": 217,
  "triggers": 101,
  "tableGrants": 1846,
  "routineGrants": 379
};
const errors=[];
function read(file){const p=path.join(root,file);if(!fs.existsSync(p)){errors.push('Missing shard '+file);return null;}try{return JSON.parse(fs.readFileSync(p,'utf8'));}catch(e){errors.push('Invalid JSON '+file+': '+e.message);return null;}}
const core=read('catalogue-core.json'),ops=read('catalogue-operations-and-grants.json');
const fnShards=['01','02','03','04','05'].map(n=>read('catalogue-functions-'+n+'.json'));
const fns=fnShards.flatMap(x=>x&&Array.isArray(x.data)?x.data:[]);
function check(k,n){if(n!==expected[k])errors.push(k+': expected '+expected[k]+', found '+n);}
if(core&&ops&&fnShards.every(Boolean)){
  for(const s of [core,ops,...fnShards]){if(s.project_ref!=='ffpxqqwtxfffmvmacweo')errors.push('Project reference mismatch: '+s.section);if(s.captured_at!=='2026-12-25T07:17:17.453555+00:00')errors.push('Capture timestamp mismatch: '+s.section);}
  const d=core.data,o=ops.data,rels=new Set(d.tables.map(t=>t.schema+'.'+t.name));
  check('schemas',d.schemas.length);check('relations',d.tables.length);
  check('columns',d.tables.reduce((n,t)=>n+(t.columns||[]).length,0));
  check('constraints',d.constraints.length);check('policies',d.rls.length);check('views',d.views.length);
  check('functions',fns.length);check('indexes',o.indexes.length);check('triggers',o.triggers.length);
  check('tableGrants',o.table_grants.length);check('routineGrants',o.routine_execute_grants.length);
  for(const t of d.tables){if(!t.schema||!t.name||!Array.isArray(t.columns))errors.push('Malformed relation '+JSON.stringify(t).slice(0,100));const ord=t.columns.map(x=>x.ordinal);if(new Set(ord).size!==ord.length)errors.push('Duplicate ordinal '+t.schema+'.'+t.name);for(const x of t.columns)if(!x.name||!x.type||!x.udt||typeof x.nullable!=='boolean'||!Number.isInteger(x.ordinal))errors.push('Incomplete column metadata '+t.schema+'.'+t.name);}
  for(const x of [...d.constraints,...d.rls,...o.indexes,...o.triggers])if(!rels.has(x.schema+'.'+x.table))errors.push('Missing relation reference '+x.schema+'.'+x.table);
  for(const x of d.views)if(typeof x.definition!=='string'||!x.definition.trim()||typeof x.security_invoker!=='boolean')errors.push('Incomplete view '+x.schema+'.'+x.name);
  for(const x of fns)if(typeof x.definition!=='string'||!x.definition.startsWith('CREATE OR REPLACE FUNCTION')||!x.schema||!x.name)errors.push('Incomplete function '+x.schema+'.'+x.name);
  if(!o.storage||!Array.isArray(o.storage.buckets)||!Array.isArray(o.storage.object_policies))errors.push('Storage inventory incomplete');
}
if(errors.length){console.error('Catalogue export integrity check FAILED');for(const e of errors)console.error('- '+e);process.exit(1);}
console.log('Catalogue export integrity check passed.');
console.log('Verified: '+expected.relations+' relations, '+expected.columns+' columns, '+expected.constraints+' constraints, '+expected.policies+' policies, '+expected.views+' views, '+expected.functions+' functions, '+expected.indexes+' indexes, '+expected.triggers+' triggers.');
console.log('This checks snapshot consistency only; it is not a restore test or a substitute for original migration SQL.');
