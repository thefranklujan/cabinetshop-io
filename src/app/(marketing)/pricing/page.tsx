import Link from "next/link";
import { ArrowRight, Check } from "lucide-react";

export const metadata = {
  title: "Plans and pricing | CabinetShop.io",
  description: "Track cabinet inquiries and callbacks free as a shop owner. Ask about Pro for your team or Max for shop floor production.",
};

const plans = [
  {
    name: "Free",
    price: "$0",
    audience: "For the owner who handles callbacks.",
    features: ["One owner and shop settings", "Contacts and inquiry notes", "Follow-ups by due date", "Won and lost inquiries"],
  },
  {
    name: "Pro",
    price: "By inquiry",
    audience: "For a team sharing estimates and jobs.",
    features: ["Everything in Free", "Pipeline and estimate history", "Jobs won and completed", "Team invites and assigned callbacks"],
  },
  {
    name: "Max",
    price: "By inquiry",
    audience: "For crews managing production and installs.",
    features: ["Everything in Pro", "13-stage production board", "Materials, cut lists and purchase orders", "Shop time, scheduling and invoices"],
  },
];

export default function Pricing() {
  return (
    <div className="mx-auto max-w-[1240px] px-6 md:px-8">
      <header className="py-12 md:py-16">
        <p className="label text-accent-deep">Plans and pricing</p>
        <h1 className="mt-3 text-[clamp(40px,5.6vw,76px)] font-extrabold leading-none tracking-tight">
          Track callbacks <span className="text-accent-deep">for free.</span>
        </h1>
        <p className="mt-4 max-w-2xl text-lg text-body">
          New shops start on Free. No credit card required. For Pro or Max, tell us about your shop and ask about pricing and setup.
        </p>
      </header>
      <div className="grid gap-4 md:grid-cols-3">
        {plans.map(({ name, price, audience, features }) => {
          const free = name === "Free";
          return (
            <section key={name} className={`card flex flex-col p-6 ${free ? "border-amber-500" : ""}`}>
              <h2 className="text-2xl font-bold">{name}</h2>
              <p className="mt-2 text-body md:min-h-12">{audience}</p>
              <p className="my-6 font-display text-4xl font-bold">{price}</p>
              <ul className="flex-1 space-y-3 border-t border-line py-6 text-sm text-body">
                {features.map((feature) => (
                  <li key={feature} className="flex gap-2">
                    <Check className="mt-0.5 h-4 w-4 shrink-0 text-accent-deep" aria-hidden />
                    {feature}
                  </li>
                ))}
              </ul>
              <Link
                className={`btn min-h-[44px] justify-center ${free ? "btn-primary" : ""}`}
                href={free ? "/sign-up" : `/contact?plan=${name}`}
              >
                {free ? "Start free" : `Ask about ${name}`} <ArrowRight className="h-4 w-4" aria-hidden />
              </Link>
            </section>
          );
        })}
      </div>
      <p className="mt-8 max-w-2xl text-sm text-muted">
        Already a pilot shop? Your existing access stays the same.{" "}
        <Link href="/sign-in" className="font-semibold text-accent-deep underline">Sign in to your shop</Link>
      </p>
    </div>
  );
}
