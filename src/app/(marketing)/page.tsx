import Link from "next/link";
import { ArrowRight } from "lucide-react";
import CallbackDemo from "@/components/marketing/CallbackDemo";

export default function Home() {
  return (
    <>
      <div className="max-w-[1240px] mx-auto px-5 sm:px-7 py-10 lg:py-24 grid lg:grid-cols-[1.15fr_1fr] gap-10 lg:gap-16 items-center">
        <section>
          <p className="text-xs font-bold tracking-widest uppercase text-accent-deep">For custom cabinet shops</p>
          <h1 className="text-[clamp(44px,6.1vw,86px)] font-extrabold leading-[1] tracking-tight mt-5">
            Know who to<br />call back <span className="text-accent-deep">today.</span>
          </h1>
          <p className="mt-6 max-w-lg text-lg sm:text-xl text-body">
            Save the customer, the cabinet work they want, and the day you promised to call. Open one list to see what’s overdue, due today, or coming up.
          </p>
          <div className="flex flex-wrap items-center gap-5 mt-8">
            <Link href="/sign-up" className="inline-flex items-center gap-3 bg-amber-500 hover:bg-amber-400 text-ink font-bold px-5 py-3.5 rounded-lg">
              Start free <ArrowRight className="w-4 h-4" />
            </Link>
            <Link href="/pricing" className="font-semibold py-3 hover:underline">Compare plans</Link>
          </div>
          <p className="mt-4 text-sm text-muted">Free for one owner. No credit card required.</p>
        </section>
        <CallbackDemo />
      </div>
      <section className="border-y border-line bg-surface">
        <div className="max-w-[1240px] mx-auto px-5 sm:px-7 py-14 grid md:grid-cols-3 gap-9">
          {[
            ["Take the call", "A builder needs mudroom cabinets. Add their number, the opening size, and a day to follow up in one entry."],
            ["Keep the job in sight", "Tap Call on your phone. Mark it done and the open inquiry stays visible until you give it a next step."],
            ["Record the decision", "Mark the inquiry won or lost so you can focus on customers who still need a follow-up."],
          ].map(([title, body], i) => (
            <div key={title}>
              <span className="font-mono text-sm text-accent-deep">0{i + 1}</span>
              <h2 className="font-bold text-2xl mt-2">{title}</h2>
              <p className="text-body mt-2">{body}</p>
            </div>
          ))}
        </div>
      </section>
      <section className="px-5 mt-16 text-center">
        <h2 className="font-bold text-4xl">Sharing estimates with a team?</h2>
        <p className="text-body my-4">Pro adds a shared pipeline, estimate history, and a list of jobs you’ve won.</p>
        <Link href="/contact?plan=Pro" className="inline-flex items-center gap-2 font-bold text-accent-deep py-3">Ask about Pro <ArrowRight className="w-4 h-4" /></Link>
      </section>
    </>
  );
}
