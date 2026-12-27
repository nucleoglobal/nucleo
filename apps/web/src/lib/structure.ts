export type OrgTeam={id:string;name:string;manager_id:string|null;primary:boolean};
export type StructureMember={id:string;name:string;role:string;team_id:string|null};
export type StructureEvent={id:string;operation:string;target_id:string;old_value:Record<string,string|null>|null;new_value:Record<string,string|null>|null;occurred_at:string;actor:string};
export type StructureSnapshot={canManage:boolean;canSetRoles:boolean;teams:OrgTeam[];members:StructureMember[];events:StructureEvent[]};
export function selectFlowScope(requested:string|undefined,structure:StructureSnapshot|null):{allowed:boolean;team:string|null}{
 if(!structure)return {allowed:false,team:null};
 if(requested===undefined)return structure.canManage?{allowed:true,team:null}:structure.teams.length?{allowed:true,team:structure.teams[0].id}:{allowed:false,team:null};
 if(requested==="global")return {allowed:structure.canManage,team:null};
 return {allowed:structure.teams.some(t=>t.id===requested),team:requested};
}
