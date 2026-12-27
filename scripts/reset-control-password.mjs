import {execFileSync} from 'node:child_process';
import {createInterface} from 'node:readline/promises';
import {stdin,stdout} from 'node:process';
import {createClient} from '@supabase/supabase-js';
if (!stdin.isTTY) {console.error('Use um Terminal interativo.');process.exit(1)}
const exec=(program,args)=>execFileSync(program,args,{encoding:'utf8',stdio:['ignore','pipe','pipe'],env:{...process.env,SUPABASE_TELEMETRY_DISABLED:'1'}});
function secret(prompt){
 return new Promise((resolve,reject)=>{
  stdout.write(prompt);let value='';
  stdin.setRawMode(true);stdin.resume();stdin.setEncoding('utf8');
  function done(error){stdin.removeListener('data',onData);stdin.setRawMode(false);stdin.pause();stdout.write('\n');error?reject(error):resolve(value)}
  function onData(chunk){for(const char of chunk){if(char==='\u0003')return done(new Error('Cancelado'));if(char==='\r'||char==='\n')return done();if(char==='\u007f'||char==='\b'){value=[...value].slice(0,-1).join('');continue}if(char>=' '&&value.length<129)value+=char;}}
  stdin.on('data',onData);
 })
}
try {
 const output=exec('npx',['--no-install','supabase','status','-o','env']);
 const env=Object.fromEntries(output.split(/\r?\n/).map(line=>line.match(/^([A-Z_]+)=(?:"([^"]*)"|([^\s]+))$/)).filter(Boolean).map(m=>[m[1],m[2]??m[3]]));
 const url=env.API_URL,key=env.SERVICE_ROLE_KEY??env.SECRET_KEY;
 if(!url||!/^http:\/\/(127\.0\.0\.1|localhost):54321\/?$/.test(url)||!key)throw Error('Apenas Supabase LOCAL é aceito. Confira se está rodando.');
 const rows=exec('docker',['exec','supabase_db_nucleo','psql','-U','postgres','-d','postgres','-X','-A','-t','-F','\t','-v','ON_ERROR_STOP=1','-c','SELECT u.id, u.email FROM auth.users u JOIN nucleo.platform_owners p ON p.user_id = u.id WHERE p.enabled = true AND u.email_confirmed_at IS NOT NULL;']).trim().split('\n').filter(Boolean);
 if(rows.length!==1)throw Error('Não foi encontrada exatamente uma identidade de fundador habilitada. Nenhuma alteração foi feita.');
 const [id,email]=rows[0].split('\t');
 if(!/^[0-9a-f-]{36}$/i.test(id)||!email)throw Error('Identidade local inválida.');
 stdout.write('Fundador local: '+email+'\n');
 const rl=createInterface({input:stdin,output:stdout});
 const answer=await rl.question('Redefinir somente a senha desta conta, mantendo o autenticador? Digite ALTERAR: ');rl.close();
 if(answer.trim().toUpperCase()!=='ALTERAR')throw Error('Cancelado. Nenhuma alteração feita.');
 const password=await secret('Nova senha (mínimo 12 caracteres, não será exibida): ');
 if(password.length<12||password.length>128)throw Error('Senha inválida. Nenhuma alteração feita.');
 const repeat=await secret('Repita a nova senha: ');
 if(password!==repeat)throw Error('Senhas diferentes. Nenhuma alteração feita.');
 const client=createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false}});
 const {data,error}=await client.auth.admin.updateUserById(id,{password});
 if(error||data?.user?.id!==id)throw Error('O Supabase não confirmou a redefinição. Confira o ambiente local.');
 console.log('Senha redefinida. Entre com o mesmo e-mail e use o código do seu autenticador. Nenhuma configuração de MFA foi modificada.');
}catch(e){console.error(e.message==='Cancelado'?'Cancelado.':e.message);process.exitCode=1}
