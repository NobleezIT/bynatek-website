import Link from "next/link";
import type { ReactNode } from "react";
import { CustomerOperationError } from "@/lib/customers/rpc";
import type { AcademyReadOptions } from "@/lib/academy/reads";

export type DirectoryParams = Promise<Record<string, string | string[] | undefined>>;
export async function RecordDirectory<T extends { id: string }>({title, slug, searchParams, load, columns, toolbar}: {
  toolbar?: ReactNode;
  title: string; slug: string; searchParams: DirectoryParams;
  load: (options: AcademyReadOptions) => Promise<T[]>;
  columns: { label: string; render: (row: T) => ReactNode; width?: string; numeric?: boolean }[];
}) {
  const params = await searchParams;
  const raw = typeof params.page === "string" ? Number(params.page) : 1;
  const page = Number.isSafeInteger(raw) && raw >= 1 && raw <= 1000000 ? raw : 1;
  const size = 25;
  let rows: T[] = [];
  let failed = false;
  try { rows = await load({limit: size + 1, offset: (page - 1) * size}); }
  catch (error) { if (!(error instanceof CustomerOperationError)) throw error; failed = true; }
  const href = (p: number) => `/admin/academy/${slug}?page=${p}`;
  const control = "rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm focus-visible:outline-2 focus-visible:outline-secondary";
  return <main className="mx-auto max-w-[1600px] min-w-0 space-y-4">
    <header><Link href="/admin/academy" className="text-sm font-medium text-secondary underline underline-offset-4">Back to Academy</Link><h1 className="mt-3 text-2xl font-bold text-primary sm:text-3xl">{title}</h1><p className="mt-2 text-sm text-slate-500">Records within your authorised access scope.</p></header>
    {toolbar}
    <section className="rounded-xl border border-slate-200 bg-white @container min-w-0 p-3 shadow-sm sm:p-4">
      {failed ? <p role="alert" className="text-sm text-red-700">Unable to load records. Refresh and try again.</p> : rows.length === 0 ? <p className="py-6 text-sm text-slate-500">No records on this page.</p> : <><div className="hidden @4xl:block"><table className="w-full table-fixed text-left text-sm"><caption className="sr-only">{title}</caption><colgroup>{columns.map(c=><col key={c.label} style={{width:c.width}}/>)}</colgroup><thead className="bg-slate-50 text-slate-600"><tr>{columns.map(c=><th key={c.label} scope="col" className={`px-3 py-3 ${c.numeric?"text-right":""}`}>{c.label}</th>)}</tr></thead><tbody>{rows.slice(0,size).map(row=><tr key={row.id} className="border-b border-slate-200 align-top hover:bg-slate-50">{columns.map(c=><td key={c.label} className={`px-3 py-3 [overflow-wrap:anywhere] ${c.numeric?"text-right tabular-nums":""}`}>{c.render(row)}</td>)}</tr>)}</tbody></table></div><div className="grid gap-3 @4xl:hidden">{rows.slice(0,size).map(row=><dl key={row.id} className="min-w-0 rounded-lg border border-slate-200 p-3 space-y-2">{columns.map(c=><div key={c.label} className="grid grid-cols-[minmax(0,1fr)_minmax(0,2fr)] gap-2 text-sm"><dt className="text-slate-500">{c.label}</dt><dd className="min-w-0 [overflow-wrap:anywhere]">{c.render(row)}</dd></div>)}</dl>)}</div></>}
      {!failed && <nav aria-label={`${title} pages`} className="mt-5 flex flex-wrap items-center justify-between gap-3 text-sm"><span>Page {page} · {Math.min(rows.length,size)} {Math.min(rows.length,size)===1?"record":"records"}</span><div className="flex gap-2">{page > 1 && <Link className={control} href={href(page-1)}>Previous</Link>}{rows.length > size && page < 1000000 && <Link className={control} href={href(page+1)}>Next</Link>}</div></nav>}
    </section>
  </main>;
}
