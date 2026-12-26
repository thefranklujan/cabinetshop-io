import Link from "next/link";
import { ArrowRight, CalendarDays, Contact, PhoneCall } from "lucide-react";

export const metadata = {
  title: "Callback tracking for cabinet shops | CabinetShop.io",
  description: "Save the request, schedule the callback and track the outcome. See what Free, Pro and Max include for custom cabinet shops.",
};

const steps = [
  {
    icon: Contact,
    title: "Save the inquiry",
    detail: "A homeowner wants a walnut kitchen with a separate price for the island. Save their number, the request and a date to call back in one step.",
  },
  {
    icon: CalendarDays,
    title: "Check your list",
    detail: "Open Follow-ups to see overdue, today’s and upcoming calls. If you left the date blank, the inquiry appears under “Needs a next step.”",
  },
  {
    icon: PhoneCall,
    title: "Make the call",
    detail: "Tap Call on your phone. If they’re waiting on drawings, schedule another call. Once they decide, mark the inquiry won or lost.",
  },
];

export default function Features() {
  return (
    <div className="mx-auto max-w-[1240px] px-6 md:px-8">
      <header className="py-12 md:py-16">
        <p className="label text-accent-deep">Included in Free</p>
        <h1 className="mt-3 max-w-3xl text-[clamp(40px,5.6vw,76px)] font-extrabold leading-none tracking-tight">
          From the first inquiry <span className="text-accent-deep">to a decision.</span>
        </h1>
        <p className="mt-4 max-w-2xl text-lg text-body">
          Keep your cabinet leads, notes and next calls together. Here’s how one kitchen inquiry moves through your list.
        </p>
        <Link href="/sign-up" className="btn btn-primary mt-6 min-h-[44px]">
          Start free <ArrowRight className="h-4 w-4" aria-hidden />
        </Link>
      </header>
      <ol className="grid gap-4 md:grid-cols-3">
        {steps.map(({ icon: Icon, title, detail }, index) => (
          <li key={title} className="card p-6">
            <div className="flex items-center justify-between text-accent-deep" aria-hidden>
              <Icon className="h-6 w-6" />
              <span className="font-mono text-sm">0{index + 1}</span>
            </div>
            <h2 className="mt-6 text-2xl font-bold">{title}</h2>
            <p className="mt-2 leading-relaxed text-body">{detail}</p>
          </li>
        ))}
      </ol>
      <section className="mt-12 grid gap-8 border-t border-line pt-12 md:grid-cols-3">
        <div>
          <h2 className="text-3xl font-bold">Working with a crew?</h2>
          <Link href="/pricing" className="mt-3 inline-flex items-center gap-2 font-semibold text-accent-deep">
            Compare plans <ArrowRight className="h-4 w-4" aria-hidden />
          </Link>
        </div>
        <div>
          <h3 className="text-xl font-bold">Pro for sales and jobs</h3>
          <p className="mt-2 text-body">
            Assign the next call to a teammate. Review estimate revisions in Pipeline and track won work in Jobs, separate from open quotes.
          </p>
        </div>
        <div>
          <h3 className="text-xl font-bold">Max for production</h3>
          <p className="mt-2 text-body">
            Follow each job through the 13-stage board. Check material stock, prepare cut lists, record shop hours and schedule installation.
          </p>
        </div>
      </section>
    </div>
  );
}
