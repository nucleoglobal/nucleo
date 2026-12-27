import {reputationPage,type ProfessionalReputation} from "../../lib/reputation";
import {valuationRoles,type Valuation} from "../../lib/valuation";
import {redirect} from "next/navigation";
import {authClient} from "../../lib/auth/server";
import {type Org,type Snapshot,type PortfolioResult,type PortfolioFilters,type PriceRequest,isUuid,parseBRL,categoryLabels,availabilityLabels,normalizePortfolioView} from "../../lib/panel";
import {isCredentialState,professionalStatus} from "../../lib/verification";
import {flowRoles,type FlowSnapshot} from "../../lib/flow";
import {selectFlowScope,type StructureSnapshot} from "../../lib/structure";
import {crmRoles,crmViewFor,crmFilterFor,type CrmResult,type CrmLead} from "../../lib/crm";
import {validMonth,type PerformanceSnapshot} from "../../lib/performance";
import {dealFilterFor,dealViewFor,dealPage,type DealQuery,type DealResult,type DealDetail,type DealCandidate,type DealPicker} from "../../lib/deals";
import {financeRoles,financeView,financeFilter,financeMonth,type FinanceQuery,type FinanceSnapshot,type FinanceDetail,type FinancePayout} from "../../lib/finance";
import type {SiteSnapshot} from "../../lib/agency-sites";
import type {IntegrationSnapshot} from "../../lib/integrations";
import type {ProfileNameStatus} from "../../lib/profile";
import {PanelUI} from "./panel-ui";
import {AuthShell} from "../auth/auth-shell";
export const dynamic="force-dynamic";
export default async function Page({searchParams}:{searchParams:Promise<{org?:string;tab?:string;scope?:string;view?:string;q?:string;purpose?:string;category?:string;availability?:string;member?:string;min?:string;max?:string;page?:string;crmView?:string;crmFilter?:string;crmQ?:string;crmMember?:string;crmPage?:string;perfScope?:string;perfMonth?:string;dealView?:string;dealFilter?:string;dealQ?:string;dealPage?:string;dealId?:string;dealLead?:string;dealItemPage?:string;dealPick?:string;dealLeadQ?:string;dealLeadPage?:string;finView?:string;finFilter?:string;finPage?:string;finDeal?:string;finMonth?:string;finQ?:string;crmLead?:string;noticePrice?:string;finAllocation?:string;reputationPage?:string}>}){
 const client=await authClient();
 if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();
 if(error||!user||!user.email_confirmed_at)redirect("/entrar");
 const organizations=await client.rpc("nucleo_my_organizations");
 if(organizations.error)return <AuthShell professional title="Espaço profissional" description="Não foi possível carregar as organizações."><p>Tente novamente em instantes.</p><a href="/conta">Voltar para minha conta</a></AuthShell>;
 const orgs=organizations.data as Org[];
 const query=await searchParams;
 if(!orgs.length)return <AuthShell professional title="Espaço profissional" description="Nenhuma organização ativa ou pendente associada à sua conta."><a href="/conta">Voltar para minha conta</a></AuthShell>;
 const selected=query.org===undefined?orgs[0]:isUuid(query.org)?orgs.find(o=>o.id===query.org):null;
 if(!selected)return <AuthShell professional title="Organização indisponível" description="Selecione uma organização à qual você pertence."><a href="/painel">Voltar ao painel</a></AuthShell>;
 const [result,verification,profileResult]=await Promise.all([client.rpc("nucleo_panel_snapshot",{p_org:selected.id}),selected.role==="owner"?client.rpc("nucleo_verification_status",{p_org:selected.id}):Promise.resolve(null),client.rpc("nucleo_profile_name_status")]);
 const identity=!profileResult.error&&profileResult.data?profileResult.data as ProfileNameStatus:null;
 const sidebarProfile=identity?{name:identity.name,hasPhoto:identity.has_photo}:null;
 const status=selected.role==="owner"?professionalStatus(verification&&!verification.error&&isCredentialState(verification.data?.state)?verification.data.state:null,selected):null;
 if(result.error||!result.data)return <AuthShell professional title="Espaço profissional" description="Não foi possível carregar o painel."><a href="/conta">Voltar para minha conta</a></AuthShell>;
 const filters:PortfolioFilters={view:normalizePortfolioView(query.view),q:(query.q??"").slice(0,200),purpose:["sale","rent"].includes(query.purpose??"")?query.purpose!:"",category:Object.hasOwn(categoryLabels,query.category??"")?query.category!:"",availability:Object.hasOwn(availabilityLabels,query.availability??"")?query.availability!:"",member:isUuid(query.member)?query.member:"",min:(query.min??"").slice(0,30),max:(query.max??"").slice(0,30),page:/^\d{1,6}$/.test(query.page??"")?Math.max(1,Number(query.page)):1};
 const min=filters.min?parseBRL(filters.min):null,max=filters.max?parseBRL(filters.max):null;
 const filterError=!!((filters.min&&min===null)||(filters.max&&max===null)||(min!==null&&max!==null&&min>max));
 let portfolio:PortfolioResult|null=null;
 if(query.tab==="inventory"&&!filterError){
  const list=await client.rpc("nucleo_shared_portfolio_search",{p_org:selected.id,p_view:filters.view,p_query:filters.q,p_purpose:filters.purpose||null,p_category:filters.category||null,p_availability:filters.availability||null,p_member:filters.member||null,p_min:min,p_max:max,p_page:filters.page});
  if(!list.error)portfolio=list.data as PortfolioResult;
 }
 const integrationAllowed=selected.role==="owner"|| (selected.role==="administrator"&&(await client.rpc("nucleo_integration_can_manage",{p_org:selected.id})).data===true);
 const requestedTab=query.tab;
 const initialTab=requestedTab==="reputation"&&crmRoles.includes(selected.role)?"reputation":requestedTab==="valuation"&&valuationRoles.includes(selected.role)?"valuation":requestedTab==="sites"&&integrationAllowed?"sites":requestedTab==="integrations"&&integrationAllowed?"integrations":requestedTab==="finance"&&financeRoles.includes(selected.role)?"finance":requestedTab==="deals"&&crmRoles.includes(selected.role)?"deals":requestedTab==="crm"&&crmRoles.includes(selected.role)?"crm":requestedTab==="inventory"?"inventory":requestedTab==="flow"&&flowRoles.includes(selected.role)?"flow":requestedTab==="team"&&flowRoles.includes(selected.role)?"team":requestedTab==="permissions"&&result.data.canManage?"permissions":"overview";
 const repPage=reputationPage(query.reputationPage);let reputation:ProfessionalReputation|null=null;
 if(initialTab==="reputation"){const r=await client.rpc("nucleo_reputation_professional",{p_org:selected.id,p_page:repPage});if(!r.error)reputation=r.data as ProfessionalReputation;}
 let valuations:Valuation[]=[];if(initialTab==="valuation"){const r=await client.rpc("nucleo_valuation_history",{p_org:selected.id});if(!r.error)valuations=r.data as Valuation[];}
 let sites:SiteSnapshot|null=null;
 if(initialTab==="sites"){const r=await client.rpc("nucleo_site_snapshot",{p_org:selected.id});if(!r.error)sites=r.data as SiteSnapshot;}
 let integrations:IntegrationSnapshot|null=null;
 if(initialTab==="integrations"){const r=await client.rpc("nucleo_integration_snapshot",{p_org:selected.id});if(!r.error)integrations=r.data as IntegrationSnapshot;}
 let performance:PerformanceSnapshot|null=null;
 if(initialTab==="overview"&&crmRoles.includes(selected.role)){
  const perfScope=typeof query.perfScope==="string"&&query.perfScope.length<=36?query.perfScope:null;
  const perfMonth=validMonth(query.perfMonth)?query.perfMonth+"-01":null;
  const perf=await client.rpc("nucleo_performance_snapshot",{p_org:selected.id,p_month:perfMonth,p_scope:perfScope});
  if(!perf.error)performance=perf.data as PerformanceSnapshot;
 }
 let flow:FlowSnapshot|null=null,structure:StructureSnapshot|null=null;
 if(initialTab==="flow"||initialTab==="team"){const s=await client.rpc("nucleo_structure_snapshot",{p_org:selected.id});if(!s.error)structure=s.data as StructureSnapshot;}
 const crmView=crmViewFor(selected.role,query.crmView),crmFilter=crmFilterFor(query.crmFilter),crmQ=(query.crmQ??"").slice(0,200),crmMember=isUuid(query.crmMember)?query.crmMember:"",crmPage=/^\d{1,6}$/.test(query.crmPage??"")?Math.max(1,Number(query.crmPage)):1;
 let crm:CrmResult|null=null,crmSelected:CrmLead|null=null;
 const crmLead=isUuid(query.crmLead)?query.crmLead:null;
 if(crmRoles.includes(selected.role)){

  if(initialTab==="crm"&&crmLead){const c=await client.rpc("nucleo_notification_lead",{p_org:selected.id,p_lead:crmLead});if(!c.error)crmSelected=c.data as CrmLead;}
  else if(initialTab==="crm"){const c=await client.rpc("nucleo_crm_search",{p_org:selected.id,p_view:crmView,p_filter:crmFilter,p_query:crmQ,p_member:crmMember||null,p_page:crmPage});if(!c.error)crm=c.data as CrmResult;}
 }
 const dealQuery:DealQuery={pick:query.dealPick==="1",leadQ:(query.dealLeadQ??"").slice(0,200),leadPage:dealPage(query.dealLeadPage),view:dealViewFor(selected.role,query.dealView),filter:dealFilterFor(query.dealFilter),q:(query.dealQ??"").slice(0,200),page:dealPage(query.dealPage),selected:isUuid(query.dealId)?query.dealId!:null,lead:isUuid(query.dealLead)?query.dealLead!:null,itemPage:dealPage(query.dealItemPage)};
 let deals:DealResult|null=null,dealDetail:DealDetail|null=null,dealCandidate:DealCandidate|null=null,dealPicker:DealPicker|null=null;
 if(initialTab==="deals"){
  const [list,detail,candidate]=await Promise.all([client.rpc("nucleo_deal_search",{p_org:selected.id,p_view:dealQuery.view,p_state:dealQuery.filter,p_query:dealQuery.q,p_page:dealQuery.page}),dealQuery.selected?client.rpc("nucleo_deal_detail",{p_org:selected.id,p_deal:dealQuery.selected,p_page:dealQuery.itemPage}):null,dealQuery.lead?client.rpc("nucleo_deal_candidate",{p_org:selected.id,p_lead:dealQuery.lead}):null]);
  if(dealQuery.pick){const leadList=await client.rpc("nucleo_crm_search",{p_org:selected.id,p_view:dealQuery.view,p_filter:"all",p_query:dealQuery.leadQ,p_member:null,p_page:dealQuery.leadPage});if(!leadList.error){const x=leadList.data as CrmResult;dealPicker={total:x.total,items:x.items.filter(l=>l.responsible_id).map(({id,name,listing_title,reference_code,responsible_name,purpose})=>({id,name,listing_title,reference_code,responsible_name,purpose}))};}}
  if(!list.error)deals=list.data as DealResult;if(detail&&!detail.error)dealDetail=detail.data as DealDetail;if(candidate&&!candidate.error)dealCandidate=candidate.data as DealCandidate;
 }
 const financeQuery:FinanceQuery={month:financeMonth(query.finMonth),q:(query.finQ??"").slice(0,200),view:financeView(query.finView),filter:financeFilter(query.finFilter),page:dealPage(query.finPage),deal:isUuid(query.finDeal)?query.finDeal!:null};
 let finance:FinanceSnapshot|null=null,financeDetail:FinanceDetail|null=null,commission:FinancePayout|null=null;
 const finAllocation=isUuid(query.finAllocation)?query.finAllocation:null;
 if(initialTab==="finance"){
  if(finAllocation){const x=await client.rpc("nucleo_notification_commission",{p_org:selected.id,p_allocation:finAllocation});if(!x.error)commission=x.data as FinancePayout;}
  const f=await client.rpc("nucleo_finance_snapshot",{p_org:selected.id,p_view:financeQuery.view,p_filter:financeQuery.filter,p_page:financeQuery.page,p_month:financeQuery.month?financeQuery.month+"-01":null,p_query:financeQuery.q});
  if(!f.error){finance=f.data as FinanceSnapshot;if(finance.view==="organization"&&financeQuery.deal){const detail=await client.rpc("nucleo_finance_detail",{p_org:selected.id,p_deal:financeQuery.deal});if(!detail.error)financeDetail=detail.data as FinanceDetail;}}
 }
 const noticePriceId=isUuid(query.noticePrice)?query.noticePrice:null;let noticePrice:PriceRequest|null=null;
 if(initialTab==="inventory"&&noticePriceId){const p=await client.rpc("nucleo_notification_price",{p_org:selected.id,p_request:noticePriceId});if(!p.error)noticePrice=p.data as PriceRequest;}
 const scope=selectFlowScope(query.scope,structure);
 if(initialTab==="flow"&&scope.allowed){const f=await client.rpc("nucleo_flow_scope_snapshot",{p_org:selected.id,p_team:scope.team});if(!f.error)flow=f.data as FlowSnapshot;}
 return <PanelUI reputation={reputation} repPage={repPage} valuations={valuations} key={selected.id+":"+initialTab+":"+(scope.team??"global")} sidebarProfile={sidebarProfile} sites={sites} integrationAllowed={integrationAllowed} integrations={integrations} finance={finance} financeDetail={financeDetail} financeQuery={financeQuery} deals={deals} dealQuery={dealQuery} dealDetail={dealDetail} dealCandidate={dealCandidate} dealPicker={dealPicker} performance={performance} crm={crm} crmLead={crmLead} crmSelected={crmSelected} noticePriceId={noticePriceId} noticePrice={noticePrice} finAllocation={finAllocation} commission={commission} crmView={crmView} crmFilter={crmFilter} crmQ={crmQ} crmMember={crmMember} crmPage={crmPage} flow={flow} structure={structure} flowScope={scope.team} flowScopeAllowed={scope.allowed} data={result.data as Snapshot} organizations={orgs} initialTab={initialTab} professionalStatus={status} portfolio={portfolio} filters={filters} filterError={filterError}/>;
}
