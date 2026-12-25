import {execFileSync} from "node:child_process";
import {createInterface} from "node:readline/promises";
import {stdin,stdout} from "node:process";
if(!stdin.isTTY){console.error("Execute no Terminal interativo.");process.exit(1);}
const rl=createInterface({input:stdin,output:stdout});
try{
 console.log("Núcleo Control — habilitação inicial do fundador LOCAL.");
 console.log("Use exclusivamente uma conta Auth confirmada, separada e sem cadastro no portal. Não informe senha aqui.");
 const email=(await rl.question("E-mail administrativo criado no Supabase Studio: ")).trim().toLowerCase();
 if(email.length>254||!/^[a-z0-9._+%-]+@[a-z0-9.-]+\.[a-z]{2,}$/i.test(email))throw Error("E-mail inválido.");
 const answer=await rl.question("Confirma atribuir acesso de fundador a esta identidade LOCAL? Digite SIM: ");
 if(answer!=="SIM"){console.log("Cancelado.");process.exitCode=1;}
 else{
  const sql=`do $$ declare subject uuid; begin
   lock table nucleo.platform_owners in exclusive mode;
   select id into subject from auth.users where lower(email)='${email}' and email_confirmed_at is not null;
   if subject is null or exists(select 1 from nucleo.account_registrations where user_id=subject) or exists(select 1 from nucleo.organization_memberships where user_id=subject) then raise exception 'dedicated confirmed identity required'; end if;
   if exists(select 1 from nucleo.platform_owners where user_id<>subject) then raise exception 'founder already provisioned'; end if;
   if exists(select 1 from nucleo.platform_owners where user_id=subject and not enabled) then raise exception 'founder disabled'; end if;
   if not exists(select 1 from nucleo.platform_owners where user_id=subject) then
    insert into nucleo.platform_owners(user_id) values(subject);
    insert into nucleo.control_access_events(subject_id,operation) values(subject,'local_founder_bootstrap');
   end if;
  end $$;`;
  execFileSync("npx",["--no-install","supabase","db","query",sql],{stdio:["ignore","pipe","pipe"],env:{...process.env,SUPABASE_TELEMETRY_DISABLED:"1"}});
  console.log("Fundador local habilitado. Entre no Control e configure o autenticador.");
 }
}catch{console.error("Não foi possível habilitar. Verifique se a migração foi aplicada, o Supabase local está rodando, e se o e-mail é de uma conta confirmada sem vínculos. Nenhuma credencial foi exibida.");process.exitCode=1;}
finally{rl.close();}
