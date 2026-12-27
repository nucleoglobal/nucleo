// Brazilian numeric entry: integer digits represent whole reais/metres, not cents.
export function formatNumericEntry(value:string,decimals=2):string {
 const clean=value.replace(/[^\d,]/g,"");
 if(!clean)return "";
 const [whole,...fraction]=clean.split(",");
 const digits=whole.replace(/^0+(?=\d)/,"")||"0";
 const grouped=digits.replace(/\B(?=(\d{3})+(?!\d))/g,".");
 return decimals>0&&fraction.length?grouped+","+fraction.join("").slice(0,decimals):grouped;
}
export function finishNumericEntry(value:string,decimals=2,fixed=false):string {
 const formatted=formatNumericEntry(value,decimals);
 if(!formatted)return "";
 const [whole,fraction=""]=formatted.split(",");
 return fixed&&decimals>0?whole+","+fraction.padEnd(decimals,"0"):fraction?whole+","+fraction:whole;
}
export function parseBrazilianDecimal(value:string):number|null {
 const s=value.trim();
 if(!s)return null;
 if(/^(?:\d+|\d{1,3}(?:\.\d{3})+)(?:,\d{1,2})?$/.test(s))return Number(s.replaceAll(".","").replace(",","."));
 // Existing machine/API values may use a decimal dot, never a three-digit fractional part.
 if(/^\d+\.\d{1,2}$/.test(s))return Number(s);
 return null;
}
