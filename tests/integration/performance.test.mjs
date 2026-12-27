import test from "node:test";
import assert from "node:assert/strict";
import {validMonth,rate,goalProgress,minutesLabel} from "../../apps/web/src/lib/performance.ts";
test("performance month validation rejects malformed date and unsupported ranges",()=>{
 for(const v of [null,undefined,"2026","2026-13","2026-00","1999-12","2101-01","2026-12-25",["2026-12"]])assert.equal(validMonth(v),false);
 assert.equal(validMonth("2026-12"),true);
});
test("empty sample is not presented as zero percent conversion",()=>{
 assert.equal(rate(0,0),null);
 assert.equal(rate(1,3),33.3);
 assert.equal(goalProgress(6,4),100);
 assert.equal(goalProgress(0,4),0);
 assert.equal(minutesLabel(null),"—");
});
