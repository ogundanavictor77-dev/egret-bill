import type { Address } from "viem";
import { ReceiptText } from "lucide-react";
import { useState } from "react";
import { EgretBille3ceAbi, EgretBille3ceAddress } from "../contracts";
import { chain, publicClient } from "../lib/chain";
import { G, P, T, gd, many, same, who, SendLink, type Act, type Ctx, type Product, type View } from "../studio/kit";

const address = EgretBille3ceAddress[chain.id];
const load = (user: Address, at: bigint) => publicClient.readContract({ address: address!, abi: EgretBille3ceAbi, functionName: "look", args: [user, at], authorizationList: undefined });
type Data = Awaited<ReturnType<typeof load>>;
const item = (name: string, price: number, parts: number, paid: number) => ({ name, price: G(price), parts: BigInt(parts), paid: BigInt(paid) });
const sample: Data = { time: T, pages: 1n, bills: 12n, settled: G(38400), bill: { id: 12n, host: P(2), name: "Tobi’s birthday at Yellow Chilli", total: G(7200), paid: G(3600), payers: 3n, items: [item("Jollof and turkey", 1600, 1, 1), item("Seafood okro", 2000, 1, 0), item("Big suya platter", 2400, 4, 2), item("Zobo jug", 1200, 3, 2)] }, payments: [{ who: P(3), amount: G(2200), at: T - 600n }, { who: P(4), amount: G(1000), at: T - 300n }, { who: P(5), amount: G(400), at: T - 100n }], earlier: [] };

function Receipt({ d, locked, pay }: { d: Data; locked: boolean; pay: (counts: bigint[], due: bigint, after: () => void) => void }) {
  const [mine, setMine] = useState<number[]>([]), b = d.bill, due = b.items.reduce((n, it, i) => n + it.price / it.parts * BigInt(mine[i] ?? 0), 0n);
  const set = (i: number, n: number) => setMine(b.items.map((_, k) => k === i ? n : mine[k] ?? 0));
  return <div className="receipt"><h3>{b.name || "Your receipt"}</h3>{b.items.map((it, i) => <div className="item" key={i}><div><span>{it.name}</span><b>{gd(it.price)}</b></div><div className="parts">{Array.from({ length: Number(it.parts) }, (_, k) => { const paid = k < Number(it.paid), on = !paid && k < Number(it.paid) + (mine[i] ?? 0); return <button key={k} type="button" disabled={paid || locked} className={paid ? "paid" : on ? "mine" : ""} aria-pressed={on} onClick={() => set(i, on ? k - Number(it.paid) : k - Number(it.paid) + 1)}>{paid ? "Paid" : it.parts > 1n ? gd(it.price / it.parts) : on ? "Mine" : "I had this"}</button>; })}</div></div>)}
    {!b.items.length && <p>Items show here as they’re added.</p>}{b.items.length > 0 && <div className="item"><div><span>Total</span><b>{gd(b.total)}</b></div></div>}
    {due > 0n && <button type="button" className="first" onClick={() => pay(b.items.map((_, i) => BigInt(mine[i] ?? 0)), due, () => setMine([]))}>Pay my part, {gd(due)}</button>}</div>;
}

function view({ d, me, go }: Ctx<Data>): View {
  const b = d.bill, some = d.bills > 0n, host = some && same(b.host, me), done = some && b.total > 0n && b.paid === b.total;
  const start: Act = { label: "Start a bill", done: "Now add what you had", method: "startBill", fresh: true, fields: [{ key: "name", label: "What was it?", kind: "text", hint: "Tobi’s birthday" }], args: (f) => [f.text("name")] };
  return {
    scene: <Receipt key={b.id + "-" + b.items.map((i) => i.paid).join()} d={d} locked={host} pay={(counts, due, after) => go({ label: "Pay my part", done: "All square", method: "payMine", args: () => [b.id, counts, due], spend: due, after })} />,
    stats: [["Still to pay", gd(b.total - b.paid)], ["People paid", String(b.payers)], ["Settled, all time", gd(d.settled)]],
    title: !some ? "Got a receipt?" : done ? "Everyone’s square" : host ? (b.items.length ? "Send it round" : "Add the first item") : "Which ones were yours?", text: !some ? "If you paid for the table, start here." : done ? "That’s the whole bill. Start another any time." : host ? "You get each person’s part the moment they pay." : "Tap what you had on the receipt, then pay once.",
    acts: [host && !done && { label: "Add an item", done: "On the receipt", method: "addItem", fields: [{ key: "name", label: "Item", kind: "text", hint: "Suya platter" }, { key: "price", label: "Price (G$)", kind: "gd", hint: "1200" }, { key: "parts", label: "How many people shared it?", kind: "number", start: "1" }], args: (f) => [b.id, f.text("name"), f.gd("price"), f.int("parts")] }, (!some || done || !host || b.items.length > 0) && start],
    extra: host && b.items.length > 0 && !done && <section className="panel"><h2>Get paid back</h2><SendLink label="Send the receipt" text={b.name + ": tap what you had and pay your part."} url={location.href.split("#")[0] + "#no=" + b.id} /></section>,
    list: { title: "Who has paid", empty: "Nobody yet.", cards: [...d.payments.map((p, i) => ({ id: "p" + i, title: who(p.who, me), value: gd(p.amount), tag: "Paid", tone: "good" as const })), ...d.earlier.map((e) => ({ id: "e" + e.id, title: e.name, note: many(e.payers, "person", "people") + " paid", value: gd(e.total), bar: e.total ? Number(e.paid) / Number(e.total) : 0 }))] },
  };
}

export const product: Product<Data> = { address, abi: EgretBille3ceAbi, icon: ReceiptText, load, sample, view, picked: true,
  layout: [["table",["picture"]],["paper",["words","scene","stats","next","extra","list","how"]]],
  how: [
  "Whoever paid starts a bill and adds each item.",
  "For something you shared, say how many people had it.",
  "Everyone taps the parts they had and pays once.",
  "The G$ goes straight to the person who paid. Nothing is held here.",
  "The receipt shows what’s still missing, so nobody has to ask."
] };
