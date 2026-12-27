export const providers={zap:"ZAP Imóveis",viva_real:"Viva Real",imovelweb:"Imovelweb",chaves_na_mao:"Chaves na Mão",olx:"OLX"} as const;
export type Provider=keyof typeof providers;
export const publicationTierLabels={standard:"Anúncio normal",highlight:"Destaque",premium:"Super destaque"} as const;
export type TierKind=keyof typeof publicationTierLabels;
export const publicationTierKinds=["standard","highlight","premium"] as const satisfies readonly TierKind[];
export type Tier={kind:TierKind;label:string;slot_limit:number|null;used:number;selectable?:boolean};
export type Channel={id:string;provider:Provider;allow_staff_highlights?:boolean;tiers:Tier[];selected?:TierKind|null};
export type ListingChannels={can_select:boolean;channels:Channel[]};
export type ImportBatch={id:string;source:string;created_at:string;state:"preview"|"committed"|"cancelled";total:number;imported:number};
export type IntegrationSnapshot={owner:boolean;channels:Channel[];administrators:{id:string;name:string;enabled:boolean}[];batches:ImportBatch[]};
export type ImportDetail={id:string;source:string;state:ImportBatch["state"];counts:{total:number;ready:number;invalid:number;duplicate:number;imported:number;failed:number};rows:{row_number:number;external_ref:string;title:string;state:"ready"|"invalid"|"duplicate"|"imported"|"failed";message:string;listing_id:string|null}[]};
export const importRowLimit=1000;
export const importSizeLimit=5*1024*1024;
export function quotaValue(x:unknown):number|null|undefined{if(typeof x!=="string")return undefined;if(!x.trim())return null;if(!/^\d+$/.test(x)||!Number.isSafeInteger(Number(x))||Number(x)<1||Number(x)>2147483647)return undefined;return Number(x);}
export function validProvider(x:unknown):x is Provider{return typeof x==="string"&&Object.hasOwn(providers,x);}
