import type { NextConfig } from "next";
const nextConfig:NextConfig={
 ...(process.env.NUCLEO_CHECK_BUILD==="1"?{distDir:".next-check"}:{}),
 poweredByHeader:false,
 reactStrictMode:true,
 experimental:{serverActions:{bodySizeLimit:"6mb"}},
 async headers(){return [{source:"/:path*",headers:[
 {key:"X-Content-Type-Options",value:"nosniff"},
 {key:"X-Frame-Options",value:"SAMEORIGIN"},
 {key:"Referrer-Policy",value:"strict-origin-when-cross-origin"},
 {key:"Permissions-Policy",value:"microphone=(self), camera=(), geolocation=()"},
 ]},...["/painel/:path*","/conta/:path*","/avaliar/:path*","/admin/:path*","/auth/:path*","/entrar","/cadastro","/recuperar-senha","/redefinir-senha","/demonstracao/:path*"].map(source=>({source,headers:[{key:"X-Robots-Tag",value:"noindex, nofollow"}]})),...(process.env.NODE_ENV==="development"?[{source:"/_next/static/:path*",headers:[{key:"Cache-Control",value:"no-store, max-age=0, must-revalidate"}]}]:[])]}
};
export default nextConfig;
