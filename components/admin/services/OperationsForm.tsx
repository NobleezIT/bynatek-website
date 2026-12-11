"use client";
import { AdminActionForm } from "@/components/admin/AdminActionForm";
import {useActionState,useState,type ReactNode} from "react";
import type {ServiceActionState} from "@/lib/services/types";
export function OperationsForm({action,fixed,children,label,back,submission=false,items=false,reversals=false}:{action:(v:unknown)=>Promise<ServiceActionState>;fixed:Record<string,unknown>;children?:ReactNode;label:string;back:string;submission?:boolean;items?:boolean;reversals?:boolean}){
 const [token,setToken]=useState("");
 const [state,submit,pending]=useActionState(async (_:ServiceActionState,data:FormData)=>{
 const v:Record<string,unknown>=Object.fromEntries(data.entries());
 if(items){v.items=data.getAll("item_description").map((description,i)=>({description,quantity:data.getAll("item_quantity")[i],unit_price:data.getAll("item_price")[i]}));}
 if(reversals){v.allocations=data.getAll("allocation_id").map((original_allocation_id,i)=>({original_allocation_id,amount:data.getAll("allocation_amount")[i]})).filter(x=>Number(x.amount)>0);}
 if(submission){const id=token||crypto.randomUUID();setToken(id);v.submission_id=id;}
 return action({...v,...fixed});
 },{});
 return (
  <AdminActionForm submit={submit} state={state} pending={pending} label={label} reloadHref={back}>
    {children}
  </AdminActionForm>
 );
}
export function Items({initial}:{initial:{description:string;quantity:string;unit_price:string}[]}){
 const [rows,setRows]=useState(initial.length?initial:[{description:"",quantity:"1",unit_price:"0"}]);
 return <div className="space-y-3"><h3 className="font-semibold">Quotation items</h3>{rows.map((r,i)=><div key={i} className="grid gap-2 rounded border p-3 sm:grid-cols-4">{([['description','Description','text'],['quantity','Quantity','number'],['unit_price','Unit price (NGN)','number']] as const).map(([k,l,t])=><label key={k} className="text-sm">{l}<input className="block w-full rounded border p-2" name={k==='description'?'item_description':k==='quantity'?'item_quantity':'item_price'} type={t} step={t==='number'?'0.01':undefined} min={t==='number'?0:undefined} required value={r[k]} onChange={e=>setRows(old=>old.map((x,j)=>j===i?{...x,[k]:e.target.value}:x))}/></label>)}<button type="button" disabled={rows.length===1} onClick={()=>setRows(old=>old.filter((_,j)=>j!==i))}>Remove</button></div>)}<button type="button" disabled={rows.length>=100} className="text-secondary underline" onClick={()=>setRows(old=>[...old,{description:"",quantity:"1",unit_price:"0"}])}>Add item</button></div>;
}
