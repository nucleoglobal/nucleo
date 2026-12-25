export const accountKinds = [
  {value:"consumer",label:"Quero comprar ou alugar",description:"Buscas, favoritos e contato com anunciantes."},
  {value:"independent",label:"Sou corretor autônomo",description:"Meu espaço profissional e meus imóveis."},
  {value:"company",label:"Represento uma imobiliária",description:"Imóveis, equipe e gestão da operação."},
] as const;
export type AccountKind = typeof accountKinds[number]["value"];
export function isAccountKind(value:unknown): value is AccountKind {
  return accountKinds.some(kind=>kind.value===value);
}
export function validRegistration(name:string,kind:unknown,org:string) {
  return name.trim().length>=2 && name.trim().length<=120 && isAccountKind(kind) &&
    (kind!=="company" || (org.trim().length>=2 && org.trim().length<=160));
}
