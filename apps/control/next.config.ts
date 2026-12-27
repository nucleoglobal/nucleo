import type {NextConfig} from "next";
const config:NextConfig={
 ...(process.env.NUCLEO_CHECK_BUILD==="1"?{distDir:".next-check"}:{}),
 poweredByHeader:false,
 reactStrictMode:true,
 async headers(){return [{source:"/:path*",headers:[{key:"Cache-Control",value:"private, no-store"},{key:"X-Frame-Options",value:"DENY"},{key:"X-Content-Type-Options",value:"nosniff"},{key:"Referrer-Policy",value:"no-referrer"},{key:"X-Robots-Tag",value:"noindex, nofollow"}]}];}
};
export default config;
