type Feature="distribution"|"sites"|"description";
export function professionalModelRoute(feature:Feature,env:Record<string,string|undefined>){
 const dedicated=feature==="distribution"?env.FLOW_DISTRIBUTION_MODEL:feature==="description"?env.FLOW_DESCRIPTION_MODEL:env.FLOW_SITES_MODEL;
 if(dedicated)return {model:dedicated,priceFeature:feature};
 if(env.FLOW_OPENAI_MODEL)return {model:env.FLOW_OPENAI_MODEL,priceFeature:feature};
 // Site proposals use the same economical configured model as descriptions
 // when there is no dedicated model; keep request type and quota unchanged.
 if(feature==="sites"&&env.FLOW_DESCRIPTION_MODEL)return {model:env.FLOW_DESCRIPTION_MODEL,priceFeature:"description" as const};
 return {model:undefined,priceFeature:feature};
}
