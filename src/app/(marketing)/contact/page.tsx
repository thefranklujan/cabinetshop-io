import { Mail, MapPin } from "lucide-react";
import ContactForm from "@/components/marketing/ContactForm";

export const metadata = { title: "Contact CabinetShop.io" };

export default function Contact({ searchParams }: { searchParams: { plan?: string | string[] } }) {
  const { plan } = searchParams;
  const inquiry = plan === "Pro" || plan === "Max" ? plan : undefined;

  return (
    <section className="max-w-[1240px] mx-auto px-5 sm:px-7 py-10 lg:py-24 grid lg:grid-cols-2 gap-8 lg:gap-16 items-start">
      <div>
        <span className="text-[11px] tracking-widest uppercase text-accent-deep font-bold">
          Contact CabinetShop.io
        </span>
        <h1 className="text-[clamp(40px,5.6vw,76px)] font-extrabold leading-none tracking-tight mt-4">
          {inquiry ? <>Ask about <span className="text-accent-deep">{inquiry}.</span></> : "How can we help?"}
        </h1>
        <p className="text-[18px] text-body mt-5 max-w-md">
          {inquiry
            ? "Tell us about your shop and what you need. Sending a question leaves your current plan unchanged."
            : "Ask about setting up your shop, comparing plans or getting help with your account."}
        </p>
        <div className="hidden lg:block mt-10 space-y-4 text-body">
          <a href="mailto:hello@cabinetshop.io" className="flex items-center gap-3 text-accent-deep hover:underline">
            <Mail className="w-5 h-5" /> hello@cabinetshop.io
          </a>
          <div className="flex items-center gap-3">
            <MapPin className="w-5 h-5" /> Houston, Texas
          </div>
        </div>
      </div>
      <ContactForm key={inquiry ?? "general"} plan={inquiry} />
    </section>
  );
}
