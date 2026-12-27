import test from "node:test";
import assert from "node:assert/strict";
import {selectFlowScope} from "../../apps/web/src/lib/structure.ts";
const a={id:"team-a",name:"A",manager_id:null,primary:true};
const b={id:"team-b",name:"B",manager_id:null,primary:false};
test("global administrator sees global Flow, manager only allowed teams",()=>{
 const admin={canManage:true,canSetRoles:false,teams:[a,b],members:[],events:[]};
 const manager={...admin,canManage:false,teams:[a]};
 assert.deepEqual(selectFlowScope(undefined,admin),{allowed:true,team:null});
 assert.deepEqual(selectFlowScope(undefined,manager),{allowed:true,team:"team-a"});
 assert.deepEqual(selectFlowScope("global",manager),{allowed:false,team:null});
 assert.deepEqual(selectFlowScope("team-b",manager),{allowed:false,team:"team-b"});
 assert.deepEqual(selectFlowScope("team-b",admin),{allowed:true,team:"team-b"});
 assert.deepEqual(selectFlowScope(undefined,null),{allowed:false,team:null});
});
