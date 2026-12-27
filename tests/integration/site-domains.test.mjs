import test from "node:test";
import assert from "node:assert/strict";
import {domainHostname,validDomain,verificationRecord,verificationValue,hasDomainProof,isPlatformHost} from "../../apps/web/src/lib/site-domains.ts";
test("domain must be a public hostname, not a URL, local address or malformed name",()=>{
 assert.equal(domainHostname(" WWW.SQUADRA.COM.BR. "),"www.squadra.com.br");
 for(const h of ["squadra.com.br","www.squadra.com.br","xn--domnio-1va.com.br"])assert.equal(validDomain(h),true);
 for(const h of ["https://squadra.com.br","192.168.0.1","localhost","foo.local","foo.internal","site.com:80","site.com/","-site.com","site-.com","site..com","foo.com\n"])assert.equal(validDomain(h),false,h);
});
test("DNS proof accepts only the exact challenge, including split TXT chunks",()=>{
 assert.equal(verificationRecord("www.squadra.com.br"),"_nucleo-verification.www.squadra.com.br");
 assert.equal(verificationValue("abc"),"nucleo-site=abc");
 assert.equal(hasDomainProof([["nucleo-site=","abc"]],"abc"),true);
 assert.equal(hasDomainProof([["nucleo-site=someone-else"]],"abc"),false);
 assert.equal(hasDomainProof([["prefix nucleo-site=abc"]],"abc"),false);
 assert.equal(isPlatformHost("pro.nucleo.com.br",["nucleo.com.br"]),true);
 assert.equal(isPlatformHost("fakenucleo.com.br",["nucleo.com.br"]),false);
});
