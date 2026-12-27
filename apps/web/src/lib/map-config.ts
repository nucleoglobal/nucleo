// Leaflet draws raster tiles. Only a public, origin-restricted key reaches the browser.
export function mapStyle():string|null{
 const key=process.env.NUCLEO_MAPTILER_PUBLIC_KEY;
 if(!key||! /^[A-Za-z0-9_-]{8,120}$/.test(key))return null;
 return "https://api.maptiler.com/maps/streets-v4/256/{z}/{x}/{y}.png?key="+encodeURIComponent(key);
}
