"use client";
import {useEffect,useRef,useState} from "react";
type Recognition={
 lang:string;interimResults:boolean;continuous:boolean;
 onresult:((event:{results:ArrayLike<ArrayLike<{transcript:string}>>})=>void)|null;
 onerror:((event:{error?:string})=>void)|null;onend:(()=>void)|null;
 start():void;stop():void;abort():void;
};
type VoiceWindow=Window&{SpeechRecognition?:new()=>Recognition;webkitSpeechRecognition?:new()=>Recognition};
export function VoiceSearch({onText,mode="search"}:{onText:(text:string)=>void;mode?:"search"|"site"}){
 const [listening,setListening]=useState(false),[notice,setNotice]=useState("");
 const ref=useRef<Recognition|null>(null);
 useEffect(()=>()=>{const r=ref.current;ref.current=null;if(r){r.onresult=null;r.onerror=null;r.onend=null;r.abort();}},[]);
 function voice(){
   if(ref.current){ref.current.stop();return;}
   const w=window as VoiceWindow;const C=w.SpeechRecognition??w.webkitSpeechRecognition;
   if(!C){setNotice("Voz indisponível neste navegador. Você pode digitar normalmente.");return;}
   const r=new C();ref.current=r;r.lang="pt-BR";r.continuous=false;r.interimResults=false;
   r.onresult=e=>{const message=e.results[0]?.[0]?.transcript?.trim();if(message){onText(message);setNotice(mode==="site"?"Revise o pedido e clique em Gerar proposta.":"Revise o texto e clique em buscar.");}};
   r.onerror=()=>{setNotice("Não foi possível reconhecer a voz. Confira a permissão do microfone ou use o texto.");setListening(false);};
   r.onend=()=>{if(ref.current===r)ref.current=null;setListening(false);};
   try{r.start();setListening(true);setNotice(mode==="site"?"Ouvindo… descreva como quer seu site.":"Ouvindo… fale o imóvel que procura.");}
   catch{ref.current=null;setListening(false);setNotice("Não foi possível iniciar o microfone.");}
 }
 return <><button className={"demo-voice"+(listening?" is-listening":"")} type="button" onClick={voice} aria-label={listening?"Parar gravação de voz":mode==="site"?"Descrever site por voz":"Pesquisar por voz"} aria-pressed={listening} title={mode==="site"?"Descrever site por voz":"Pesquisar por voz"}>
   <span className="demo-mic" aria-hidden="true"><i/></span><span className="demo-voice-text">{listening?"Parar":"Falar"}</span>
 </button>{notice&&<span className="demo-voice-notice" role="status">{notice}</span>}</>;
}
