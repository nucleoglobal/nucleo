import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
const read=p=>readFileSync(new URL("../../"+p,import.meta.url),"utf8");
test("professional workspace cannot fall into the old sidebar column",()=>{
 const component=read("apps/web/src/app/painel/panel-ui.tsx");
 assert.match(component,/professional professional-drawer[^>]*style=\{\{display:"block",width:"100%",minWidth:0\}\}/);
 assert.match(read("apps/web/src/app/globals.css"),/\.professional-drawer>\.panel-work\{width:100%;min-width:0;max-width:1600px;margin-inline:auto;grid-column:1\/-1\}/);
});
test("cover gallery has intrinsic thumbnail dimensions and responsive grid",()=>{
 const ui=read("apps/web/src/app/painel/sites/cover-ui.tsx"),css=read("apps/web/src/app/painel/sites/sites-ui.css");
 assert.match(ui,/width=\{192\} height=\{108\}/);
 assert.match(ui,/maxWidth:192,height:"auto",maxHeight:108/);
 assert.match(css,/grid-template-columns:repeat\(auto-fill,minmax\(min\(140px,100%\),1fr\)\)/);
 assert.match(css,/max-width:560px[^\n]*grid-template-columns:repeat\(2,minmax\(0,1fr\)\)/);
});
test("verification builds do not use active development output directories",()=>{
 assert.match(JSON.parse(read("package.json")).scripts.check,/node scripts\/check-builds\.mjs/);
 assert.match(read("scripts/check-builds.mjs"),/NUCLEO_CHECK_BUILD: '1'/);
 for (const app of ["web","control"]) assert.match(read("apps/"+app+"/next.config.ts"),/distDir:"\.next-check"/);
});
test("panorama explicitly layers its full width media behind the left search card",()=>{
 const renderer=read("apps/web/src/app/demonstracao/sites/site-gallery.tsx");
 assert.match(renderer,/import panorama from "\.\/panorama.module.css"/);
 assert.match(renderer,/model==="panorama"\?\{position:"absolute",inset:0,width:"100%",height:"100%"/);
 assert.match(renderer,/panorama\.card\} style=\{\{position:"relative",zIndex:2,width:"100%",maxWidth:520/);
 assert.match(renderer,/model==="panorama"\?\{position:"relative",display:"grid",gridTemplateColumns:"minmax\(0,1fr\)"/);
 const css=read("apps/web/src/app/demonstracao/sites/panorama.module.css");
 assert.match(css,/justify-items: start/);assert.match(css,/max-width:780px/);
});
test("institutional card has intrinsic responsive structure even with an older shared stylesheet",()=>{
 const ui=read("apps/web/src/app/demonstracao/sites/institutional-card.tsx");
 assert.match(ui,/import styles from "\.\/institutional\.module\.css"/);
 assert.match(ui,/className=\{styles\.card\} style=\{cardLayout\}/);
 assert.match(ui,/display:"flex",flexWrap:"wrap",alignItems:"center"/);
 assert.match(ui,/flex:"1 1 340px",minWidth:0,display:"flex",flexDirection:"column"/);
 assert.match(ui,/overflowWrap:"anywhere"/);
 assert.match(ui,/aspectRatio:"1.55 \/ 1"/);
 assert.match(ui,/src=\{"\/api\/site-logo\/"\+logoId\}/);
 const css=read("apps/web/src/app/demonstracao/sites/institutional.module.css");
 assert.match(css,/prefers-reduced-motion: reduce/);
});
test("only the visual business cards animate; contact panel stays static",()=>{
 const ui=read("apps/web/src/app/demonstracao/sites/institutional-card.tsx"),css=read("apps/web/src/app/demonstracao/sites/institutional.module.css");
 assert.match(ui,/aria-pressed=\{open\} onPointerEnter=/);
 assert.match(ui,/onPointerLeave=/);
 assert.match(ui,/transform:open\?"translateX\(-4%\) rotate\(-7deg\)"/);
 assert.match(ui,/transform:open\?"translateX\(4%\)"/);
 assert.doesNotMatch(css,/translateY|\.visual:hover \.front/);
 assert.doesNotMatch(css,/\.card:hover \.info/);
 assert.match(css,/\.visual:hover, \.visual:active, \.card > div \{[\s\S]*?transition: none !important/);
 assert.match(css,/prefers-reduced-motion: reduce/);
});
