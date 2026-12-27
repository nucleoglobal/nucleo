import type {Provider} from "./integrations.ts";

export const integrationSpecs = {
  zap: {format:"VRSync XML",docs:"https://developers.grupozap.com/",group:true,xml:true},
  viva_real: {format:"VRSync XML",docs:"https://developers.grupozap.com/",group:true,xml:true},
  olx: {format:"VRSync XML",docs:"https://developers.grupozap.com/",group:true,xml:true},
  chaves_na_mao: {format:"XML Chaves na Mão",docs:"https://chavesnamao.github.io/xml-documentation/",group:false,xml:true},
  imovelweb: {format:"Especificação a confirmar",docs:null,group:false,xml:false},
} as const satisfies Record<Provider,{format:string;docs:string|null;group:boolean;xml:boolean}>;

export type IntegrationTestKind = "xml"|"leads"|"relatorio";
export function integrationTestPath(org:string,provider:Provider,kind:IntegrationTestKind){
  return "/api/integracoes/teste/"+encodeURIComponent(org)+"/"+encodeURIComponent(provider)+"/"+kind;
}
export function sampleXml(provider:Provider):string|null{
  const spec=integrationSpecs[provider];
  if(!spec.xml)return null;
  const header='<?xml version="1.0" encoding="UTF-8"?>\n<!-- AMOSTRA INTERNA NUCLEO: dados ficticios, nao homologada, nao enviar ao portal. -->\n';
  if(spec.group)return header+`<ListingDataFeed xmlns="http://www.vivareal.com/schemas/1.0/VRSync">
  <Header><Provider>Núcleo - teste</Provider></Header>
  <Listings>
    <Listing>
      <ListingID>TESTE-NUCLEO-001</ListingID>
      <Title>Apartamento fictício para teste</Title>
      <TransactionType>For Sale</TransactionType>
      <PublicationType>STANDARD</PublicationType>
      <Details>
        <PropertyType>Residential / Apartment</PropertyType>
        <Description>Exemplo estrutural. Não é um imóvel real.</Description>
        <ListPrice currency="BRL">450000</ListPrice>
        <LivingArea unit="square metres">70</LivingArea>
        <Bedrooms>2</Bedrooms>
        <Bathrooms>2</Bathrooms>
      </Details>
      <Location><Country abbreviation="BR">Brasil</Country><State abbreviation="PR">Paraná</State><City>Curitiba</City><Neighborhood>Centro</Neighborhood></Location>
    </Listing>
  </Listings>
</ListingDataFeed>\n`;
  return header+`<Document>
  <imoveis>
    <imovel>
      <referencia>TESTE-NUCLEO-001</referencia>
      <titulo>Apartamento fictício para teste</titulo>
      <transacao>V</transacao>
      <finalidade>RE</finalidade>
      <tipo>Apartamento</tipo>
      <valor>450000</valor>
      <estado>PR</estado>
      <cidade>Curitiba</cidade>
      <bairro>Centro</bairro>
      <descritivo>Exemplo estrutural. Não é um imóvel real.</descritivo>
    </imovel>
  </imoveis>
</Document>\n`;
}
// Deliberately not a production webhook schema. Accept only an exact synthetic
// event, never personal data or arbitrary provider payloads.
export function integrationTestEvent(kind:"leads"|"relatorio"){
  return {test:true,event:kind==="leads"?"lead_test":"report_test",id:"TESTE-NUCLEO-001"};
}
export function validIntegrationTestEvent(kind:"leads"|"relatorio",value:unknown){
  if(!value||typeof value!=="object"||Array.isArray(value))return false;
  const event=integrationTestEvent(kind);
  const data=value as Record<string,unknown>;
  return Object.keys(data).length===3&&data.test===event.test&&data.event===event.event&&data.id===event.id;
}
