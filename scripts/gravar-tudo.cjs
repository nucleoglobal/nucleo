const {execFileSync}=require('node:child_process'),path=require('node:path');
const run=(script,args=[])=>execFileSync(process.execPath,[path.join(__dirname,script+'.cjs'),...args],{encoding:'utf8',stdio:['inherit','pipe','inherit']}).trim();
try{const portal=run('gravar-portal');console.log(run('filme',[portal]))}catch{process.exitCode=1}
