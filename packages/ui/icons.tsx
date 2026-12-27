import type { SVGProps } from "react";

type Design = { line: string; accent?: string };
const designs = {
 overview:{line:"M5 15V5H15V15H5ZM19 5H27V12H19V5ZM5 19H15V27H5V19ZM19 16H27V27H19V16Z",accent:"M5 5H15L5 15Z"},
 inventory:{line:"M4 14L16 4L28 14M7 13V27H13V19H20V27H25V13",accent:"M16 4L28 14H21L12 8Z"},
 flow:{line:"M5 8H10L23 24H28M5 24H10L19 13M22 8H28M24 4L28 8L24 12",accent:"M3 6H7V10H3ZM3 22H7V26H3Z"},
 crm:{line:"M16 14A5 5 0 1 0 16 4A5 5 0 1 0 16 14ZM5 27V23Q5 18 16 18Q27 18 27 23V27H5Z",accent:"M19 18L27 23V27H19Z"},
 deals:{line:"M4 11L11 5H22L28 11L16 27L4 11ZM4 11H28M11 5L16 27L22 5",accent:"M16 27L22 11H28Z"},
 finance:{line:"M5 26H28M7 21V16H12V21M15 21V11H20V21M23 21V5H28V21",accent:"M23 5H28V21H23Z"},
 team:{line:"M12 4H20V12H12ZM4 21H12V29H4ZM20 21H28V29H20ZM16 12V17H8V21M16 17H24V21",accent:"M12 4H20L12 12Z"},
 reputation:{line:"M16 3L20 12L29 13L22 20L24 29L16 24L8 29L10 20L3 13L12 12Z",accent:"M16 3L20 12L29 13L16 16Z"},
 integrations:{line:"M13 12L18 7Q22 3 26 7Q30 11 26 15L21 20M19 20L14 25Q10 29 6 25Q2 21 6 17L11 12M12 20L20 12",accent:"M24 5L28 9L24 13Z"},
 sites:{line:"M4 5H28V27H4ZM4 11H28M8 15H15V23H8ZM19 16H24M19 20H24",accent:"M8 15H15V23H8Z"},
 bell:{line:"M6 23H26L23 19V12A7 7 0 0 0 9 12V19ZM13 27H19",accent:"M23 3H28V8H23Z"},
 permissions:{line:"M16 3L27 8V16Q27 24 16 29Q5 24 5 16V8ZM11 16L15 20L22 12",accent:"M16 3L27 8V16L16 10Z"},
 valuation:{line:"M4 13L16 3L28 13M7 12V27H25V12M10 22L15 17L19 20L24 13M19 13H24V18",accent:"M18 20L24 13V18Z"},
 organizations:{line:"M5 28V8L18 4V28M18 12H27V28M3 28H29M9 13H14M9 18H14M9 23H14M22 17H25M22 23H25",accent:"M5 8L18 4V10L5 14Z"},
 credentials:{line:"M6 4H26V28H6ZM10 10H22M10 15H16M10 21L14 25L23 17",accent:"M6 4H26V8H6Z"},
 flags:{line:"M4 6H21V23H4ZM11 23V28H28V11H21M8 12H17M8 17H17",accent:"M21 11H28V18H21Z"},
 audit:{line:"M8 4H24V28H8ZM12 10H20M12 15H20M12 20H20M12 25H16",accent:"M8 4H24V8H8Z"},
 mic:{line:"M16 20A4 4 0 0 0 20 16V8A4 4 0 0 0 12 8V16A4 4 0 0 0 16 20ZM7 15V16A9 9 0 0 0 25 16V15M16 25V29M12 29H20",accent:"M12 8H20V12H12Z"},
 arrow:{line:"M6 16H26M18 8L26 16L18 24"},
 external:{line:"M8 24L24 8M12 8H24V20",accent:"M20 8H24V12Z"},
 plus:{line:"M16 7V25M7 16H25"},
 clock:{line:"M16 4A12 12 0 1 0 16 28A12 12 0 1 0 16 4M16 9V16L22 19",accent:"M16 4A12 12 0 0 1 28 16L24 16A8 8 0 0 0 16 8Z"},
 route:{line:"M8 5V21Q8 27 14 27H26M4 9L8 5L12 9M22 23L26 27L22 31M8 15H20Q25 15 25 10V5",accent:"M22 3H28V9H22Z"},
 check:{line:"M6 16L13 23L26 9"},
 send:{line:"M16 26V6M8 14L16 6L24 14"},
 trash:{line:"M5 9H27M12 9V5H20V9M8 9L10 28H22L24 9M13 15V22M19 15V22"},
 square:{line:"M8 8H24V24H8Z",accent:"M8 8H24L8 24Z"},
 search:{line:"M14 4A10 10 0 1 0 14 24A10 10 0 1 0 14 4M21 21L28 28",accent:"M23 23L28 28L25 28L21 25Z"},
 filters:{line:"M5 10H11M19 10H27M5 22H19M25 22H27M11 6H19V14H11ZM19 18H25V26H19Z",accent:"M11 6H19V10H11ZM19 18H25V22H19Z"},
 heart:{line:"M16 27L6 17Q0 10 7 5Q12 2 16 9Q20 2 25 5Q32 10 26 17Z",accent:"M16 9Q20 2 25 5Q29 8 27 12L16 22Z"},
 sun:{line:"M16 9A7 7 0 1 0 16 23A7 7 0 1 0 16 9M16 3V6M16 26V29M3 16H6M26 16H29M7 7L9 9M23 23L25 25M25 7L23 9M9 23L7 25",accent:"M16 9A7 7 0 0 1 23 16H16Z"},
 moon:{line:"M23 23A12 12 0 0 1 10 4A12 12 0 1 0 28 20Q26 22 23 23Z",accent:"M10 4A12 12 0 0 0 23 23L18 25Q7 22 8 10Z"},
 pin:{line:"M16 29L7 17A10 10 0 1 1 25 17ZM16 9A4 4 0 1 0 16 17A4 4 0 1 0 16 9Z",accent:"M16 17L25 17L16 29Z"},
 edit:{line:"M5 27L7 19L23 3L29 9L13 25L5 27ZM20 6L26 12",accent:"M23 3L29 9L26 12L20 6Z"},
 upload:{line:"M5 21V28H27V21M16 23V4M8 12L16 4L24 12",accent:"M5 24H10V28H5Z"},
 menu:{line:"M6 9H26M6 16H21M6 23H26",accent:"M6 7H11V11H6ZM6 21H11V25H6Z"},
 close:{line:"M8 8L24 24M24 8L8 24"},
} satisfies Record<string, Design>;
export type NucleoIconName = keyof typeof designs;
export function NucleoIcon({name,size=20,filled=false,...props}:{name:NucleoIconName;size?:number;filled?:boolean}&Omit<SVGProps<SVGSVGElement>,"name">){
 const design:Design=designs[name];
 return <svg {...props} className={["nucleo-icon",props.className].filter(Boolean).join(" ")} aria-hidden="true" focusable="false" width={size} height={size} viewBox="0 0 32 32" fill="none">
  {design.accent&&!filled&&<path d={design.accent} fill="var(--nucleo-icon-accent, currentColor)" opacity=".68"/>}
  <path d={design.line} fill={filled?"currentColor":"none"} stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round"/>
 </svg>;
}
