import Link from "next/link";
import { ArrowRight } from "lucide-react";

export const metadata = {
  title: "About CabinetShop.io | Crafted Systems",
  description: "How a Houston cabinet shop shaped the way CabinetShop.io tracks inquiries, callbacks and production.",
};

export default function About() {
  return (
    <article className="mx-auto max-w-4xl px-6 pt-12 md:px-8 md:pt-16">
      <p className="label text-accent-deep">Our story · Houston, Texas</p>
      <h1 className="mt-3 text-[clamp(40px,5.6vw,76px)] font-extrabold leading-none tracking-tight">
        Built in a <span className="text-accent-deep">cabinet shop.</span>
      </h1>
      <div className="mt-8 max-w-2xl space-y-6 text-lg leading-relaxed text-body">
        <p>
          We ran our custom kitchen and cabinet business on a whiteboard, a stack of spreadsheets and a group text. The board told us what was in production. It was harder to see who was still waiting for a call.
        </p>
        <p>
          That’s why CabinetShop.io starts with a simple question. When you get back from a field measure, who do you owe a call?
        </p>
        <figure className="border-l-2 border-amber-500 pl-6">
          <blockquote className="font-display text-3xl font-bold leading-tight text-ink">
            “We built the tool we wished we had ten years ago.”
          </blockquote>
          <figcaption className="mt-3 text-sm text-muted">Frank Lujan, founder of Crafted &amp; Company</figcaption>
        </figure>
        <p>
          We make CabinetShop.io at Crafted Systems. A shop owner can keep contacts and callbacks together for free. For crews, we also build tools to track estimates, manage jobs and get cabinets through production.
        </p>
      </div>
      <div className="mt-8 flex flex-wrap gap-3">
        <Link href="/sign-up" className="btn btn-primary min-h-[44px]">
          Start free <ArrowRight className="h-4 w-4" aria-hidden />
        </Link>
        <Link href="/contact" className="btn min-h-[44px]">Talk to us</Link>
      </div>
    </article>
  );
}
