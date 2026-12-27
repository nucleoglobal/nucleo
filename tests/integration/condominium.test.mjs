import test from "node:test";
import assert from "node:assert/strict";
import {parseIntake} from "../../apps/web/src/lib/intake.ts";
import {descriptionFacts,renderDescriptions} from "../../apps/web/src/lib/listing-description.ts";
import {condominiumAmenities} from "../../apps/web/src/lib/condominium.ts";
import {readFileSync} from "node:fs";
function form(){const f=new FormData();for(const [k,v] of Object.entries({street:"Rua Privada",street_number:"100",city:"Curitiba",neighborhood:"Batel",uf:"PR",category:"apartment",purpose:"sale",bedrooms:"2",price:"500.000,00",condo_status:"yes",building_name:"Nome reservado"}))f.set(k,v);return f;}
const editorialPlan=order=>({order,commercial:{opening:"invitation",emphasis:"property_first",closing:"visit"},editorial:{opening:"location",emphasis:"condominium_first",closing:"details"}});
test("condominium selection persists independently of private features",()=>{
 const f=form();f.append("condo_amenities","piscina");f.append("condo_amenities","academia");f.append("condo_amenities","piscina");f.set("features","sacada");
 const d=parseIntake(f);assert.deepEqual(d.condo_amenities,["piscina","academia"]);assert.equal(d.building_name,"Nome reservado");assert.equal(d.features,"sacada");
 const facts=descriptionFacts(f);assert.ok(facts);const texts=renderDescriptions(facts,editorialPlan(facts.facts.map(x=>x.key)));
 for(const t of texts){assert.match(t,/condomínio[\s\S]*piscina/);assert.match(t,/academia/);assert.match(t,/sacada/);assert.doesNotMatch(t,/Nome reservado|Rua Privada/);}
});
test("unknown options, contradictory status and missing condominium name are rejected",()=>{
 const f=form();f.append("condo_amenities","<script>");assert.equal(parseIntake(f),null);assert.equal(descriptionFacts(f),null);
 const g=form();g.delete("building_name");assert.equal(parseIntake(g),null);
 g.set("condo_status","no");assert.ok(parseIntake(g));g.append("condo_amenities","piscina");assert.equal(parseIntake(g),null);
 const h=form();h.set("condo_status","unknown");h.delete("building_name");assert.ok(parseIntake(h));
});
test("SQL allowlist matches UI and projection includes only shared amenity values",()=>{
 const sql=readFileSync(new URL("../../supabase/migrations/20261225003700_expanded_condominium_amenities.sql",import.meta.url),"utf8");
 for(const v of condominiumAmenities)assert.ok(sql.includes("'"+v+"'"),v);
 assert.match(sql,/'condo_amenities',condo_amenities/);
 assert.doesNotMatch(sql,/'building_name',building_name/);
 assert.match(sql,/array_to_string\(e.condo_amenities/);
});
test("expanded catalogue and other public amenities survive generation without sending raw text to AI",()=>{
 const f=form();for(const value of ["marketplace / minimercado","sauna seca","spa","simulador de golfe","piscina de borda infinita"])f.append("condo_amenities",value);
 f.set("condo_other","Sala de degustação de vinhos\nPista de boliche");
 const d=parseIntake(f);assert.equal(d.condo_other,"Sala de degustação de vinhos\nPista de boliche");assert.equal(d.condo_amenities.length,5);
 const facts=descriptionFacts(f);assert.ok(facts);
 const result=renderDescriptions(facts,editorialPlan(facts.facts.map(x=>x.key)));
 for(const t of result){assert.match(t,/marketplace/);assert.match(t,/simulador de golfe/);assert.match(t,/Sala de degustação de vinhos/);assert.match(t,/Pista de boliche/);}
 const action=readFileSync(new URL("../../apps/web/src/app/painel/imoveis/description-actions.ts",import.meta.url),"utf8");
 assert.match(action,/f.key==="condo_other"\?"outras comodidades informadas pelo corretor"/);
 assert.equal(condominiumAmenities.length,134);
 for(const privateValue of ["Contato: casa@example.com","https://example.test","41 99999-9999","<script>"]){f.set("condo_other",privateValue);assert.equal(parseIntake(f),null);assert.equal(descriptionFacts(f),null);}
});
