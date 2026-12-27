import test from "node:test";
import assert from "node:assert/strict";
import {newRule,simulate,matches,validRules,shadowedRules,buildFlowPreset,applyFlowPreset} from "../../apps/web/src/lib/flow.ts";
const a="00000000-0000-4000-8000-000000000161",b="00000000-0000-4000-8000-000000000162";
const members=[{id:a,name:"A",role:"agent"},{id:b,name:"B",role:"agent"}];
const scenario={purpose:"sale",source:"Portal",region:"Água Verde",category:"apartment",minute:600,creator:a};
const round={...newRule(),targets:[{id:a,weight:1},{id:b,weight:1}]};
test("Flow validates real eligible members and rejects invalid mode, duplicate or forged participant",()=>{
 assert.equal(validRules([round],members),true);
 assert.equal(validRules([{...round,targets:[{id:"00000000-0000-4000-8000-000000000163",weight:1}]}],members),false);
 assert.equal(validRules([{...round,targets:[{id:a,weight:1},{id:a,weight:1}]}],members),false);
 assert.equal(validRules([{...round,mode:"queue"}],members),false);
});
test("Flow weighted rotation and first matching rule take priority",()=>{
 const weighted={...round,targets:[{id:a,weight:3},{id:b,weight:1}]};
 assert.deepEqual(simulate([weighted],scenario,members).counts,{[a]:75,[b]:25});
 const own={...newRule("Carteira própria"),mode:"own",source:"Portal"};
 assert.deepEqual(simulate([own,weighted],scenario,members).counts,{[a]:100});
});
test("overnight, purpose, region and no eligible participant behave deterministically",()=>{
 const overnight={...round,start:1080,end:480,region:"Agua Verde"};
 assert.equal(matches(overnight,{...scenario,minute:60}),true);
 assert.equal(matches(overnight,scenario),false);
 assert.equal(matches({...overnight,purpose:"rent"},{...scenario,minute:60}),false);
 assert.equal(simulate([round],scenario,[]).queue,100);
 assert.deepEqual(simulate([round],scenario,[members[1]]).counts,{[b]:100});
});

test("Flow identifies unreachable rules covered by an earlier rule",()=>{
 const nighttime={...round,start:1080,end:480};
 assert.deepEqual(shadowedRules([round,nighttime]),[{rule:1,blockedBy:0}]);
 assert.deepEqual(shadowedRules([nighttime,{...round,start:480,end:1080}]),[]);
});

test("choosing a new base model replaces the draft rather than accumulating templates",()=>{
 const shift=applyFlowPreset([round],"shift",{},"replace");
 assert.equal(shift.length,2);
 assert.equal(shift[0].targets.length,0);
 assert.equal(shift[1].start,1080);
 const category=applyFlowPreset(shift,"category",{criterion:"apartment"},"replace");
 assert.equal(category.length,1);
 assert.equal(category[0].category,"apartment");
 assert.equal(shift.length,2);
});
test("a specific exception is explicit, single and prioritized before the general rule",()=>{
 const exception=applyFlowPreset([round],"purpose",{purpose:"rent"},"exception");
 assert.equal(exception.length,2);
 assert.equal(exception[0].purpose,"rent");
 assert.deepEqual(exception[1],round);
 assert.deepEqual(buildFlowPreset("shift",{start:1080,end:480},true).map(r=>[r.start,r.end]),[[1080,480]]);
 assert.equal(applyFlowPreset(exception,"region",{},"replace"),exception);
 assert.deepEqual(buildFlowPreset("category",{criterion:"invalid"}),[]);
 assert.deepEqual(buildFlowPreset("round",{},true),[]);
});
test("Flow team mode cannot use brokers as team IDs or be enabled in a team workspace",()=>{
 const team={id:"00000000-0000-4000-8000-000000000169",name:"Alfa"};
 const rule={...newRule(),mode:"team",targets:[{id:team.id,weight:1}]};
 assert.equal(validRules([rule],members,[team]),true);
 assert.equal(validRules([rule],members,[]),false);
 assert.equal(validRules([{...rule,targets:[{id:a,weight:1}]}],members,[team]),false);
});
