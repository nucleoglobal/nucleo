// Separate shared condominium amenities from features inside the property.
// Stable labels: retain all original values for existing listings.
export const condominiumGroups=[
 {name:"Piscinas, spa e bem-estar",items:["piscina","piscina aquecida","piscina coberta","piscina infantil","piscina com raia","piscina de borda infinita","piscina externa","solário","deck molhado","spa","sauna","sauna seca","sauna úmida","hidromassagem","ofurô","sala de massagem","espaço de relaxamento","sala de beleza","sala de pilates","sala de yoga"]},
 {name:"Esportes e atividades",items:["academia","academia ao ar livre","quadra esportiva","quadra de tênis","quadra de beach tennis","quadra de padel","quadra de squash","quadra de areia","campo de futebol","pista de caminhada","pista de corrida","pista de skate","mini golfe","simulador de golfe","estúdio funcional","parede de escalada","pista de cooper","ciclovia"]},
 {name:"Lazer e convivência",items:["salão de festas","salão de festas infantil","salão de festas gourmet","espaço gourmet","churrasqueira coletiva","forno de pizza","wine bar","adega climatizada coletiva","pub","lounge","rooftop","terraço panorâmico","cinema","sala de jogos","sala de jogos eletrônicos","espaço teen","playground","brinquedoteca","playground coberto","biblioteca","sala de música","sala de estudos","espaço de convivência","espaço de eventos","espaço de piquenique","fire pit","praça interna"]},
 {name:"Natureza e pets",items:["jardim","jardim sensorial","bosque privativo","área verde","horta comunitária","pomar","lago ornamental","trilha ecológica","pet place","pet care","pet wash","parque para pets","espaço zen","redário"]},
 {name:"Segurança e acesso",items:["portaria 24 horas","portaria remota","controle de acesso","monitoramento por câmeras","segurança 24 horas","eclusa de segurança","reconhecimento facial","acesso biométrico","guarita","cerca elétrica","alarme perimetral","portão eletrônico","controle de visitantes","vaga para embarque e desembarque"]},
 {name:"Serviços e conveniência",items:["mercado interno","marketplace / minimercado","coworking","sala de reunião","espaço delivery","entregas e encomendas","locker inteligente","lavanderia coletiva","lavanderia self-service","concierge","serviço de recepção","serviço de manobrista","serviço de limpeza","serviço de manutenção","loja de conveniência","café","restaurante","espaço para funcionários"]},
 {name:"Estrutura, mobilidade e sustentabilidade",items:["elevador","elevador de serviço","elevador panorâmico","bicicletário","oficina de bicicletas","estacionamento para visitantes","vaga para motos","carregador para veículos elétricos","acessibilidade","gerador","energia solar","captação de água da chuva","reuso de água","coleta seletiva","compostagem","infraestrutura para internet","wi-fi nas áreas comuns","aquecimento central","depósito coletivo","lavador de veículos","hall social","entrada de serviço","escada pressurizada"]},
] as const;
export const condominiumAmenities:readonly string[]=condominiumGroups.flatMap(g=>[...g.items]);
export type CondominiumStatus="yes"|"no"|"unknown";
export function isCondominiumAmenity(v:unknown):v is string{return typeof v==="string"&&condominiumAmenities.includes(v);}
export function readCondominiumAmenities(form:FormData):string[]|null{
 const raw=form.getAll("condo_amenities");
 if(raw.length>condominiumAmenities.length||raw.some(v=>!isCondominiumAmenity(v)))return null;
 return [...new Set(raw as string[])];
}
// This field belongs to the public listing. Block obvious contact identifiers,
// markup and links. The literal content is never sent to an external model.
export function readCondominiumOther(form:FormData):string|null{
 const value=form.get("condo_other");
 if(value===null)return "";
 if(typeof value!=="string"||value.length>2000)return null;
 const normalized=value.replace(/\r\n?/g,"\n").trim();
 if(/[<>@\x00-\x08\x0b\x0c\x0e-\x1f\x7f]|https?:\/\/|www\.|(?:\d[ .()\/-]*){8}/i.test(normalized))return null;
 return normalized;
}
export function foldCondominium(value:string){return value.normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLocaleLowerCase("pt-BR");}
